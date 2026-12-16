"""Exercise the real image-selection script against a temporary Git tree and fake GHCR."""

import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest


SCRIPT = Path(__file__).resolve().parents[1] / ".github/actions/devcontainer/image.sh"
INPUTS = (".devcontainer/Dockerfile", ".devcontainer/Dockerfile.dockerignore",
          ".github/actions/setup-godot/install.py")
REPOSITORY = "ghcr.io/funnansoftware/survive-devcontainer"
DIGEST = "sha256:" + "a" * 64
PINNED = f"{REPOSITORY}@{DIGEST}"

# Only pushed tags become visible to later inspections, including the next job.
DOCKER = r"""#!/usr/bin/env bash
set -eu
echo "$*" >> calls
case "$1" in
    login) cat >/dev/null ;;
    buildx)
        [[ $2 == imagetools && $3 == inspect ]]
        if [[ ${DENIED:-} == yes ]]; then
            echo "ERROR: $4: 401 Unauthorized (request id e404ff)" >&2
            exit 1
        fi
        if ! grep -Fxq "$4" registry; then
            echo "ERROR: $4: not found" >&2
            exit 1
        fi
        echo "Name:   $4"
        echo "Digest: $DIGEST" ;;
    push) echo "$2" >> registry ;;
    build|pull|logout) ;;
    *) exit 2 ;;
esac
"""


@unittest.skipUnless(sys.platform.startswith("linux") and shutil.which("bash") and shutil.which("git"),
                     "Container jobs use Bash and Git on Linux")
class DevcontainerTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        # Keep runner credentials, checkout paths and global Git settings out of the fixture.
        self.env = dict(PATH=f"{self.root}:{os.environ['PATH']}", HOME=str(self.root),
                        GIT_CONFIG_NOSYSTEM="1")
        docker = self.root / "docker"
        docker.write_text(DOCKER)
        docker.chmod(0o755)
        (self.root / "registry").touch()
        self.git("init", "-q")
        for name in INPUTS:
            self.change(name)

    def git(self, *args):
        subprocess.run(["git", *args], check=True, cwd=self.root, env=self.env)

    def change(self, name):
        path = self.root / name
        path.parent.mkdir(parents=True, exist_ok=True)
        with path.open("a") as stream:
            stream.write("# change\n")
        self.git("add", name)
        self.git("-c", "user.name=Test", "-c", "user.email=test@example.org", "commit", "-qm", name)

    def invoke(self, mode="publish", target="linux", success=True, **overrides):
        calls, output = self.root / "calls", self.root / "output"
        calls.write_text("")
        output.write_text("")
        env = dict(self.env, TARGET=target,
                   GITHUB_REPOSITORY="FunnanSoftware/Survive", GITHUB_OUTPUT=str(output),
                   GITHUB_REF="refs/heads/main", GITHUB_EVENT_NAME="push", IMAGE_REF="",
                   GITHUB_ACTOR="tester", GHCR_TOKEN="fake", DIGEST=DIGEST)
        env.update(overrides)
        result = subprocess.run(["bash", SCRIPT, mode], cwd=self.root, env=env,
                                text=True, capture_output=True, timeout=15)
        self.assertEqual(result.returncode == 0, success, result.stdout + result.stderr)
        self.commands = [line.split() for line in calls.read_text().splitlines()]
        self.operations = [c[0] for c in self.commands if c[0] in ("build", "push", "pull")]
        return output.read_text().splitlines()

    def test_publish_once_per_runtime_and_inputs(self):
        self.assertIn(f"image={PINNED}", self.invoke())
        self.assertEqual(self.operations, ["build", "push"])
        self.change("world/field.gd")
        self.assertIn(f"image={PINNED}", self.invoke(target="web"))
        self.assertEqual(self.operations, [])
        self.invoke(target="steam")
        self.assertEqual(self.operations, ["build", "push"])
        self.assertIn("RUNTIME=steam", next(c for c in self.commands if c[0] == "build"))
        for name in INPUTS:
            with self.subTest(changed=name):
                self.change(name)
                self.invoke()
                self.assertEqual(self.operations, ["build", "push"])

    def test_package_pulls_exact_digest(self):
        self.assertIn(f"image={PINNED}", self.invoke("pull", IMAGE_REF=PINNED))
        self.assertEqual(self.operations, ["pull"])
        self.assertTrue(any(c[0] == "pull" and PINNED in c for c in self.commands))
        for ref in ("", f"{REPOSITORY}:latest", f"ghcr.io/other/pkg@{DIGEST}"):
            with self.subTest(ref=ref):
                self.invoke("pull", IMAGE_REF=ref, success=False)
                self.assertEqual(self.operations, [])

    def test_pull_request_builds_only_missing_images_locally(self):
        output = self.invoke("pull", GITHUB_EVENT_NAME="pull_request")
        self.assertEqual(self.operations, ["build"])
        build = next(c for c in self.commands if c[0] == "build")
        self.assertIn("image=" + build[build.index("--tag") + 1], output)
        self.invoke()
        output = self.invoke("pull", target="web", GITHUB_EVENT_NAME="pull_request")
        self.assertIn(f"image={PINNED}", output)
        self.assertEqual(self.operations, ["pull"])

    def test_untrusted_events_and_registry_failures_cannot_publish(self):
        for case in (dict(GITHUB_EVENT_NAME="pull_request"), dict(GITHUB_REF="refs/heads/feature"),
                     dict(DENIED="yes")):
            with self.subTest(case=case):
                self.invoke(success=False, **case)
                self.assertEqual(self.operations, [])
