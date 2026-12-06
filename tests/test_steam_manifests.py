"""Check that each SteamPipe app maps the packaged depot into its install root."""

from pathlib import Path
import shlex
import unittest


TEMPLATES = Path(__file__).resolve().parents[1] / "tools" / "steampipe"


def read_manifest(filename):
    # The templates use the quoted keys, values, and nested blocks of Valve KeyValues.
    tokens = iter(shlex.split((TEMPLATES / filename).read_text(encoding="utf-8")))

    def block():
        values = {}
        for key in tokens:
            if key == "}":
                break
            value = next(tokens)
            values[key] = block() if value == "{" else value
        return values

    return block()["AppBuild"]


class SteamManifestTests(unittest.TestCase):
    def test_depot_mappings(self):
        clients = {"<WINDOWS_DEPOT_ID>": "windows", "<MACOS_DEPOT_ID>": "macos",
                   "<LINUX_DEPOT_ID>": "linux"}
        server = {"<LINUX_SERVER_DEPOT_ID>": "linux-server"}
        for filename, app, mappings in (
            ("client.vdf", "<CLIENT_APP_ID>", clients),
            ("dedicated-server.vdf", "<DEDICATED_SERVER_TOOL_APP_ID>", server),
        ):
            with self.subTest(manifest=filename):
                manifest = read_manifest(filename)
                self.assertEqual(manifest["AppID"], app)
                self.assertEqual(manifest["Preview"], "1")
                self.assertEqual(manifest["ContentRoot"], "../depots")
                self.assertEqual(manifest["Depots"], {
                    depot_id: {"FileMapping": {"LocalPath": f"{folder}/*", "DepotPath": ".",
                                               "Recursive": "1"}}
                    for depot_id, folder in mappings.items()
                })
