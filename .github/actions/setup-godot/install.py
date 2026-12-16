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
import zlib


VERSION = "4.8"
TAG = f"{VERSION}-stable"
PREFIX = f"Godot_v{TAG}_"
# Standard editor assets from github.com/godotengine/godot-builds/releases/tag/4.8-stable.
ASSETS = {
    "linux.x86_64.zip": "df6cc1aa1dab73ae61bfe9607a4cbcd8e9d8312f1c2792bc7234c2c3bb3b8893",
    "linux.arm64.zip": "0d9b5588338eec74d190e0b48f2c5667a67dbfc6571be2ef1372a1363fdda8eb",
    "macos.arm64.zip": "dfeed8673bc0795672fd895cec7ec0b0a7fe11185b1bff75cfe9883af6f1868a",
    "macos.x86_64.zip": "257f25b6b488a922db01ada7bb417284d77b8655cde27bb7f52a2835db39fdde",
    "win64.exe.zip": "a7e86c1dcbf8a1846f5f26c3d35a2bdd222459b5fc74c52f13f4422941e38001",
}

# Godot distributes templates in one ZIP. Fetch just the selected members,
# as the editor does. Pin the inclusive byte ranges and SHA-256 of the raw
# DEFLATE streams so CI can verify them before decompressing anything.
TEMPLATE_URL = (f"https://downloads.godotengine.org/?version={VERSION}&flavor=stable"
                "&slug=export_templates.tpz&platform=templates")
TEMPLATES = {
    "android_debug.apk": (85, 120123575,
                          "e9e9b8efaa76f0702546c6b371b8e2ee412ea20cddbb87d905916daab2086dd4"),
    "linux_release.x86_64": (818517778, 848789083,
                             "8186b76855a3be93d1e0a02610a7fc349004223b1aed1640b9dbe65cfa4ccba9"),
    "macos.zip": (848789161, 967003618,
                  "394e3f83dd92f04ab2d14dba66b5c8b2a06b1af71a2a0183209ed06f3f1f938b"),
    "web_nothreads_release.zip": (1123487587, 1133176437,
                                  "e6cd2139e0957639c4c173b858ec4a02b11da182778628b41f45df3814969e04"),
    "windows_release_x86_64.exe": (1313683759, 1351034594,
                                   "fb10a7ce8db077dfc50e344eb49544dd1a40bfa62cca638813d3892a4f8b2fe1"),
}
TARGETS = {
    "android": ("android_debug.apk",),
    "linux": ("linux_release.x86_64",),
    "macos": ("macos.zip",),
    "web": ("web_nothreads_release.zip",),
    "windows": ("windows_release_x86_64.exe",),
    "steam": ("linux_release.x86_64", "windows_release_x86_64.exe", "macos.zip"),
}


def fetch(url, archive, expected, *options):
    print(f"Downloading {archive.name}", flush=True)
    subprocess.run(
        ["curl", "--fail", "--location", "--retry", "3", "--silent", "--show-error",
         *options, "--output", str(archive), url],
        check=True,
    )
    digest = hashlib.sha256()
    with archive.open("rb") as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b""):
            digest.update(chunk)
    if digest.hexdigest() != expected:
        raise ValueError(f"Unexpected SHA-256 for {archive.name}: {digest.hexdigest()}")
    return archive


def download(asset, work):
    filename = PREFIX + asset
    url = f"https://github.com/godotengine/godot-builds/releases/download/{TAG}/{filename}"
    return fetch(url, work / filename, ASSETS[asset])


def copy_member(archive, name, destination, executable=False):
    with archive.open(name) as source, destination.open("wb") as output:
        shutil.copyfileobj(source, output)
    if executable:
        destination.chmod(0o755)


def install_editor(system, bin_dir, work):
    bin_dir.mkdir(parents=True, exist_ok=True)
    if system == "Darwin":
        archive = download(f"macos.{platform.machine()}.zip", work)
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


def install_templates(root, work, targets):
    destination = root / f"{VERSION}.stable"
    destination.mkdir(parents=True, exist_ok=True)
    for name in sorted({member for target in targets for member in TARGETS[target]}):
        start, end, expected = TEMPLATES[name]
        archive = fetch(TEMPLATE_URL, work / (name + ".deflate"), expected,
                        "--range", f"{start}-{end}", "--max-filesize", str(end - start + 1))
        decoder = zlib.decompressobj(-zlib.MAX_WBITS)
        output = destination / name
        with archive.open("rb") as source, output.open("wb") as template:
            for chunk in iter(lambda: source.read(1024 * 1024), b""):
                template.write(decoder.decompress(chunk))
        if not decoder.eof or decoder.unused_data:
            raise ValueError(f"Invalid template stream for {name}")
        if name.startswith("linux_"):
            output.chmod(0o755)
        archive.unlink()
    (destination / "version.txt").write_text(f"{VERSION}.stable\n", encoding="utf-8")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bin-dir", required=True, type=Path)
    parser.add_argument("--template-dir", type=Path)
    parser.add_argument("--target", nargs="+", choices=TARGETS, required=True,
                        help="Package targets to install, e.g. linux web or steam")
    args = parser.parse_args()
    host = platform.system()
    with tempfile.TemporaryDirectory() as temporary:
        install_editor(host, args.bin_dir, Path(temporary))
        install_templates(args.template_dir or template_root(host), Path(temporary), args.target)
