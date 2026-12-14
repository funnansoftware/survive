"""Install the pinned standard Godot editor and desktop, web and Android export templates."""

import argparse
import hashlib
import os
from pathlib import Path
import platform
import shutil
import subprocess
import tempfile
import zipfile


VERSION = "4.7.2"
TAG = f"{VERSION}-stable"
PREFIX = f"Godot_v{TAG}_"
# SHA-256 digests from github.com/godotengine/godot-builds/releases/tag/4.7.2-stable.
ASSETS = {
    "export_templates.tpz": "f298490b8d44d934be425a5a65a51bf15f422428b229a06a6e11d9ffea248011",
    "linux.x86_64.zip": "cadd3204e728a35d3f13adb7fd0d7902636b79f6b95c40c265eb73b6c35329e4",
    "linux.arm64.zip": "5dd0d86405cf7e8adf79fb6377b38ba682a2846cb378ffe5364f38c01ad29b9d",
    "macos.universal.zip": "c58a24e31d720be9d62f60cb5627c4e695fb72f21b0cfe1bc9ccaa9a3b3ba63e",
    "win64.exe.zip": "731980f9608d61333e5baf54a2ef17210acc7a538446c0cb9969f002aca1e953",
}


def download(asset, work):
    filename = PREFIX + asset
    url = f"https://github.com/godotengine/godot-builds/releases/download/{TAG}/{filename}"
    archive = work / filename
    subprocess.run(
        ["curl", "--fail", "--location", "--retry", "3", "--silent", "--show-error",
         "--output", str(archive), url],
        check=True,
    )
    digest = hashlib.sha256()
    with archive.open("rb") as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b""):
            digest.update(chunk)
    if digest.hexdigest() != ASSETS[asset]:
        raise ValueError(f"Unexpected SHA-256 for {filename}: {digest.hexdigest()}")
    return archive


def copy_member(archive, name, destination, executable=False):
    with archive.open(name) as source, destination.open("wb") as output:
        shutil.copyfileobj(source, output)
    if executable:
        destination.chmod(0o755)


def install_editor(system, bin_dir, work):
    bin_dir.mkdir(parents=True, exist_ok=True)
    if system == "Darwin":
        archive = download("macos.universal.zip", work)
        # ditto preserves the app bundle's executable permissions and symlinks.
        subprocess.run(["ditto", "-x", "-k", str(archive), str(bin_dir)], check=True)
        link = bin_dir / "godot"
        target = Path("Godot.app/Contents/MacOS/Godot")
        if not link.is_symlink() or link.readlink() != target:
            link.symlink_to(target)
    elif system == "Windows":
        with zipfile.ZipFile(download("win64.exe.zip", work)) as archive:
            copy_member(archive, PREFIX + "win64.exe", bin_dir / "godot.exe")
            copy_member(archive, PREFIX + "win64_console.exe", bin_dir / "godot_console.exe")
    elif system == "Linux":
        arch = {"x86_64": "x86_64", "aarch64": "arm64"}[platform.machine()]
        with zipfile.ZipFile(download(f"linux.{arch}.zip", work)) as archive:
            copy_member(archive, PREFIX + f"linux.{arch}", bin_dir / "godot", executable=True)
    else:
        raise ValueError(f"Unsupported host: {system}")


def template_root(system):
    if system == "Darwin":
        return Path.home() / "Library/Application Support/Godot/export_templates"
    if system == "Windows":
        return Path(os.environ["APPDATA"]) / "Godot/export_templates"
    return Path(os.environ.get("XDG_DATA_HOME", Path.home() / ".local/share")) / "godot/export_templates"


def install_templates(root, work):
    destination = root / f"{VERSION}.stable"
    destination.mkdir(parents=True, exist_ok=True)
    # Skip unused templates, including the Android Gradle source archive.
    with zipfile.ZipFile(download("export_templates.tpz", work)) as archive:
        for member in archive.namelist():
            path = Path(member)
            if path.parent.as_posix() != "templates" or member.endswith("/"):
                continue
            name = path.name
            if name.startswith(("web_", "linux_", "windows_")) or name in (
                "android_debug.apk", "macos.zip", "icudt_godot.dat", "version.txt"
            ):
                copy_member(archive, member, destination / name, executable=name.startswith("linux_"))
    if (destination / "version.txt").read_text().strip() != f"{VERSION}.stable":
        raise ValueError("Unexpected export template version")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bin-dir", required=True, type=Path)
    parser.add_argument("--template-dir", type=Path)
    args = parser.parse_args()
    host = platform.system()
    with tempfile.TemporaryDirectory() as temporary:
        install_editor(host, args.bin_dir, Path(temporary))
        install_templates(args.template_dir or template_root(host), Path(temporary))
