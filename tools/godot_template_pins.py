"""Print installer pins from a previously verified standard Godot template archive."""

import hashlib
from pathlib import Path
import runpy
import struct
import sys
import zipfile


def template_pin(archive, source, name):
    member = archive.getinfo("templates/" + name)
    if member.compress_type != zipfile.ZIP_DEFLATED:
        raise ValueError(f"Expected a DEFLATE stream for {name}")
    # The local header's extra fields can differ from the central directory's.
    source.seek(member.header_offset + 26)
    name_length, extra_length = struct.unpack("<HH", source.read(4))
    start = source.tell() + name_length + extra_length
    source.seek(start)
    digest = hashlib.sha256()
    left = member.compress_size
    while left:
        chunk = source.read(min(left, 1024 * 1024))
        if not chunk:
            raise ValueError(f"Truncated template: {name}")
        digest.update(chunk)
        left -= len(chunk)
    return start, start + member.compress_size - 1, digest.hexdigest()


if __name__ == "__main__":
    installer = Path(__file__).resolve().parents[1] / ".github/actions/setup-godot/install.py"
    targets = runpy.run_path(str(installer))["TARGETS"]
    with zipfile.ZipFile(sys.argv[1]) as archive, open(sys.argv[1], "rb") as source:
        print("#", archive.read("templates/version.txt").decode().strip())
        for name in sorted({item for members in targets.values() for item in members}):
            start, end, sha = template_pin(archive, source, name)
            prefix = f'    "{name}": ('
            print(f'{prefix}{start}, {end},')
            print(f'{" " * len(prefix)}"{sha}"),')
