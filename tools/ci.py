#!/usr/bin/env python3
"""Import, test, export and package Survive with the headless Godot CLI."""

import argparse
import json
import os
from pathlib import Path
import platform
import re
import shutil
import stat
import subprocess
import sys
import tempfile
import zipfile


ROOT = Path(__file__).resolve().parents[1]
PRESETS = {
    "android": ("Android", "survive.apk"),
    "linux": ("Linux", "survive.x86_64"),
    "windows": ("Windows Desktop", "survive.exe"),
    "macos": ("macOS", "Survive.app"),
    "web": ("Web", "index.html"),
    "linux-server": ("Linux Dedicated Server", "survive-server.x86_64"),
}


def run_godot(executable, args, scratch, env=None):
    # Godot can report script/import failures while returning status zero.
    log = scratch / "godot.log"
    log.unlink(missing_ok=True)
    command = [str(executable), "--headless", "--log-file", str(log), *map(str, args)]
    print("+", subprocess.list2cmdline(command), flush=True)
    result = subprocess.run(command, text=True, encoding="utf-8", errors="replace",
                            stdout=subprocess.PIPE, stderr=subprocess.STDOUT, env=env, timeout=600)
    print(result.stdout, end="")
    messages = result.stdout
    if log.is_file():
        messages += "\n" + log.read_text(encoding="utf-8", errors="replace")
    errors = [line for line in messages.splitlines() if "ERROR:" in line]
    if result.returncode or errors:
        raise RuntimeError(f"Godot returned {result.returncode}. " + "\n".join(errors[:10]))
    return messages


def smoke(executable, args, scratch, fixture, expect_server=False):
    marker = scratch / "scene-ready.txt"
    marker.unlink(missing_ok=True)
    env = dict(os.environ, SURVIVE_CI_SMOKE="1")
    if fixture:
        env["SURVIVE_CI_READY_FILE"] = str(marker)
    messages = run_godot(executable, [*args, "--quit-after", "8"], scratch, env)
    if expect_server and "SESSION ready mode=server authority=true" not in messages:
        raise RuntimeError("The dedicated server did not start the authoritative field")
    if fixture and (not marker.is_file() or marker.read_text().strip() != "ready"):
        raise RuntimeError("The exported or source fixture did not load its main scene")


def add_notices(directory):
    for name in ("LICENSE", "NOTICE", "third-party/Godot-COPYRIGHT.txt"):
        dest = directory / name
        dest.parent.mkdir(exist_ok=True)
        shutil.copy2(ROOT / name, dest)


def export_android(godot, project, preset, exported, scratch):
    # Keep CI settings separate from the developer's Godot preferences.
    sdk = os.environ.get("ANDROID_HOME") or os.environ.get("ANDROID_SDK_ROOT")
    java = os.environ.get("JAVA_HOME")
    if not sdk or not java:
        raise RuntimeError("Set ANDROID_HOME and JAVA_HOME to package Android on Linux")
    signer = Path(sdk) / "build-tools" / "36.1.0" / "apksigner"
    if not signer.is_file():
        raise RuntimeError('Install the required Android SDK build tools with sdkmanager "build-tools;36.1.0"')
    config = scratch / "config"
    settings = config / "godot" / "editor_settings-4.8.tres"
    settings.parent.mkdir(parents=True)
    settings.write_text(
        '[gd_resource type="EditorSettings" format=3]\n\n[resource]\n'
        f'export/android/java_sdk_path = {json.dumps(java)}\n'
        f'export/android/android_sdk_path = {json.dumps(sdk)}\n',
        encoding="utf-8",
    )
    env = dict(os.environ, XDG_CONFIG_HOME=str(config))
    run_godot(godot, ["--path", project, "--export-debug", preset, exported], scratch, env)
    subprocess.run([signer, "verify", "--verbose", exported], check=True)
    with zipfile.ZipFile(exported) as apk:
        abis = {path.split("/")[1] for path in apk.namelist() if path.startswith("lib/")}
        if abis != {"arm64-v8a"} or "lib/arm64-v8a/libgodot_android.so" not in apk.namelist():
            raise RuntimeError(f"Expected an ARM64 phone APK, found {sorted(abis)}")
    # Only incremental adb installs use the separate v4 signature.
    exported.with_suffix(".apk.idsig").unlink(missing_ok=True)


def export_target(godot, project, target, output, scratch, fixture):
    preset, filename = PRESETS[target]
    output.mkdir(parents=True)
    exported = output / filename
    if target == "android":
        export_android(godot, project, preset, exported, scratch)
    else:
        run_godot(godot, ["--path", project, "--export-release", preset, exported], scratch)
    executable = exported
    if target == "macos":
        binaries = list((exported / "Contents" / "MacOS").glob("*"))
        if len(binaries) != 1 or not (exported / "Contents" / "Info.plist").is_file():
            raise RuntimeError("Incomplete macOS application bundle")
        executable = binaries[0]
    if not executable.is_file() or not executable.stat().st_size:
        raise RuntimeError(f"Missing export: {executable}")
    if target == "windows" and not (output / "survive.pck").is_file():
        raise RuntimeError("Missing Windows project data")
    if target == "web":
        for suffix in (".js", ".pck", ".wasm"):
            if not exported.with_suffix(suffix).stat().st_size:
                raise RuntimeError(f"Empty Web export file: {suffix}")
        with exported.with_suffix(".wasm").open("rb") as wasm:
            if wasm.read(4) != b"\x00asm":
                raise RuntimeError("Invalid WebAssembly module")
    host = {"Linux": "linux", "Darwin": "macos", "Windows": "windows"}.get(platform.system())
    native = host == target or (host == "linux" and target == "linux-server")
    if target.startswith("linux"):
        native = native and platform.machine().lower() in {"x86_64", "amd64"}
    if native:
        smoke(executable, [], scratch, fixture, expect_server=target == "linux-server" and project == ROOT)
    add_notices(output)


def archive_tree(directory, target):
    # Preserve Unix executable permissions and framework symlinks in Steam depots.
    with zipfile.ZipFile(target, "w", compression=zipfile.ZIP_DEFLATED) as archive:
        for path in sorted(directory.rglob("*")):
            name = path.relative_to(directory).as_posix()
            if path.is_symlink():
                info = zipfile.ZipInfo(name)
                info.create_system = 3
                info.external_attr = (stat.S_IFLNK | 0o777) << 16
                archive.writestr(info, os.readlink(path))
            elif path.is_file():
                info = zipfile.ZipInfo.from_file(path, name)
                if path.suffix == ".x86_64" or path.parent.name == "MacOS":
                    info.create_system = 3
                    info.external_attr = (stat.S_IFREG | 0o755) << 16
                info.compress_type = zipfile.ZIP_DEFLATED
                with path.open("rb") as source, archive.open(info, "w") as dest:
                    shutil.copyfileobj(source, dest)


def network_probe(godot, scratch):
    """Export only the transport experiment with the game's real presets."""
    project = scratch / "probe"
    shutil.copytree(ROOT / "tests" / "network", project / "network")
    shutil.copy2(ROOT / "export_presets.cfg", project)
    settings = (ROOT / "project.godot").read_text(encoding="utf-8")
    # The standalone #6 experiment supplies its own peer and has no game services.
    settings = re.sub(r"(?ms)^\[autoload\].*?(?=^\[|\Z)", "", settings)
    settings, count = re.subn(r"(?m)^run/main_scene=.*$", 'run/main_scene="res://network/probe.tscn"', settings)
    if count != 1:
        raise RuntimeError("Expected one main scene in project.godot")
    (project / "project.godot").write_text(settings, encoding="utf-8")
    for asset in ("icon.svg", "ui/field.fnt", "ui/field.png"):
        dest = project / "art" / asset
        dest.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(ROOT / "art" / asset, dest)
    run_godot(godot, ["--path", project, "--import"], scratch)
    # Keep the previous pair intact if either export fails.
    staging = scratch / "exports"
    for target in ("linux-server", "web"):
        export_target(godot, project, target, staging / target, scratch, False)
    (staging / ".gdignore").touch()
    shutil.copytree(staging, ROOT / "dist" / "probe", dirs_exist_ok=True)
    print("Network probe exported to dist/probe/")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="command", required=True)
    commands.add_parser("test")
    commands.add_parser("probe", help="Export the standalone WebSocket experiment")
    package = commands.add_parser("package")
    package.add_argument("target", choices=["android", "linux", "windows", "macos", "web", "steam"])
    args = parser.parse_args()
    godot = os.environ.get("GODOT_EXE") or shutil.which("godot")
    if not godot:
        parser.error("Install Godot or set GODOT_EXE to the editor binary")

    with tempfile.TemporaryDirectory(prefix="survive-ci-") as work:
        scratch = Path(work)
        if args.command == "probe":
            network_probe(godot, scratch)
            return
        fixture = not (ROOT / "project.godot").is_file()
        project = ROOT
        if fixture:
            print("Validating the workflow fixture; no game project exists yet.", flush=True)
            project = scratch / "fixture"
            shutil.copytree(ROOT / "tests" / "ci_fixture", project,
                            ignore=shutil.ignore_patterns(".gdignore", ".godot"))
            shutil.copy2(ROOT / "export_presets.cfg", project)
        run_godot(godot, ["--path", project, "--import"], scratch)
        if args.command == "test":
            smoke(godot, ["--path", project], scratch, fixture)
            subprocess.run([sys.executable, "-B", "-m", "unittest", "discover",
                            "-s", str(ROOT / "tests"), "-p", "test_*.py"], check=True,
                           env=dict(os.environ, SURVIVE_TEST_GODOT=str(godot)) if not fixture else None)
            if (project / "tests" / "run.gd").is_file():
                run_godot(godot, ["--path", project, "--script", "res://tests/run.gd"], scratch)
            return

        contents = scratch / "package"
        if args.target == "steam":
            for target in ("windows", "macos", "linux", "linux-server"):
                export_target(godot, project, target, contents / "depots" / target, scratch, fixture)
            shutil.copytree(ROOT / "tools" / "steampipe", contents / "steampipe")
        else:
            export_target(godot, project, args.target, contents, scratch, fixture)
        directory = ROOT / "dist" / args.target
        directory.mkdir(parents=True, exist_ok=True)
        name = "survive-workflow-check" if fixture else "survive"
        output = directory / f"{name}-{args.target}.zip"
        # Keep a previous successful package intact when a subsequent run fails.
        with tempfile.TemporaryDirectory(dir=directory) as staging:
            pending = Path(staging) / output.name
            archive_tree(contents, pending)
            os.replace(pending, output)
        print(f"Packaged {output.relative_to(ROOT)}")


if __name__ == "__main__":
    try:
        main()
    except (OSError, RuntimeError, subprocess.TimeoutExpired) as error:
        sys.exit(str(error))
