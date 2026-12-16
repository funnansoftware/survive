"""Check selective template installation offline, including a corrupt response."""

import hashlib
import importlib.util
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch
import zlib


SCRIPT = Path(__file__).resolve().parents[1] / ".github/actions/setup-godot/install.py"
spec = importlib.util.spec_from_file_location("installer", SCRIPT)
installer = importlib.util.module_from_spec(spec)
spec.loader.exec_module(installer)


class GodotInstallerTests(unittest.TestCase):
    def test_target_sets(self):
        targets = installer.TARGETS
        self.assertEqual(targets["android"], ("android_debug.apk",))
        self.assertEqual(set(targets["linux"] + targets["web"]),
                         {"linux_release.x86_64", "web_nothreads_release.zip"})
        self.assertEqual(set(targets["steam"]),
                         set(targets["linux"] + targets["macos"] + targets["windows"]))
        self.assertEqual(set(installer.TEMPLATES), {name for files in targets.values() for name in files})

    def test_byte_ranges_and_integrity(self):
        with tempfile.TemporaryDirectory() as directory:
            work = Path(directory)
            root = work / "templates"
            name = "linux_release.x86_64"
            output = root / f"{installer.VERSION}.stable" / name
            encoder = zlib.compressobj(wbits=-zlib.MAX_WBITS)
            data = encoder.compress(b"linux binary") + encoder.flush()
            start = 100
            end = start + len(data) - 1
            pin = (start, end, hashlib.sha256(data).hexdigest())

            def download(command, check):
                self.assertTrue(check)
                self.assertEqual(command[command.index("--range") + 1], f"{start}-{end}")
                self.assertEqual(command[command.index("--max-filesize") + 1], str(len(data)))
                Path(command[command.index("--output") + 1]).write_bytes(data)

            with patch.dict(installer.TEMPLATES, {name: pin}), \
                    patch.object(installer.subprocess, "run", side_effect=download) as curl:
                installer.install_templates(root, work, ["linux", "linux"])
                self.assertEqual(curl.call_count, 1)
                self.assertEqual(output.read_bytes(), b"linux binary")
                self.assertEqual({p.name for p in output.parent.iterdir()}, {name, "version.txt"})
                data = bytes(len(data))
                with self.assertRaisesRegex(ValueError, "SHA-256"):
                    installer.install_templates(root, work, ["linux"])
                self.assertEqual(output.read_bytes(), b"linux binary")
