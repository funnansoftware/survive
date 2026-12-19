"""Exercise the imported game in separate server and client processes."""

import os
from pathlib import Path
import socket
import subprocess
import tempfile
import time
import unittest


ROOT = Path(__file__).resolve().parents[1]
GODOT = os.environ.get("SURVIVE_TEST_GODOT")
LOOPBACK = "127.0.0.1"


@unittest.skipUnless(GODOT, "Run tools/ci.py test to import the game and supply Godot")
class SessionBootTests(unittest.TestCase):
    def setUp(self):
        scratch = tempfile.TemporaryDirectory()
        self.addCleanup(scratch.cleanup)
        self.logs = Path(scratch.name)

    def start(self, role, frames, *args):
        command = [GODOT, "--headless", "--path", ROOT, "--log-file", self.logs / f"{role}.log",
                   "--max-fps", "30", "--quit-after", str(frames), "--", *args]
        env = dict(os.environ, SURVIVE_CI_SMOKE="1")
        with (self.logs / f"{role}.out").open("wb") as output:
            process = subprocess.Popen(command, stdout=output, stderr=subprocess.STDOUT, env=env)
        self.addCleanup(self.stop, process)
        return process

    @staticmethod
    def stop(process):
        if process.poll() is None:
            process.kill()
            process.wait(timeout=5)

    def messages(self, role):
        return "\n".join(path.read_text(encoding="utf-8", errors="replace")
                         for path in self.logs.glob(f"{role}.*"))

    def test_refused_join(self):
        # Reserve a port without listening so no other process can accept the join.
        with socket.socket() as reserved:
            reserved.bind((LOOPBACK, 0))
            client = self.start("client", 450, "--join", LOOPBACK, "--port", str(reserved.getsockname()[1]))
            client.wait(timeout=20)
        output = self.messages("client")
        self.assertEqual(client.returncode, 1, output)
        self.assertIn("SESSION failed", output)
        self.assertIn("SESSION stopped", output)
        self.assertNotIn("SESSION ready", output)
        self.assertNotIn("ERROR:", output)

    def test_server_and_client_boot(self):
        with socket.socket() as listener:
            listener.bind((LOOPBACK, 0))
            port = str(listener.getsockname()[1])

        server = self.start("server", 150, "--server", "--port", port, "--bind", LOOPBACK)
        deadline = time.monotonic() + 20
        while "SESSION ready mode=server authority=true" not in self.messages("server"):
            if server.poll() is not None or time.monotonic() >= deadline:
                self.fail("Server did not become ready\n" + self.messages("server"))
            try:
                server.wait(timeout=0.05)
            except subprocess.TimeoutExpired:
                pass

        client = self.start("client", 45, "--join", LOOPBACK, "--port", port)
        # Keep a second client connected across server shutdown.
        observer = self.start("observer", 450, "--join", LOOPBACK, "--port", port)
        for role, process in (("client", client), ("server", server)):
            try:
                process.wait(timeout=20)
            except subprocess.TimeoutExpired:
                self.fail(f"{role} did not exit\n" + self.messages(role))
            output = self.messages(role)
            self.assertEqual(process.returncode, 0, output)
            self.assertNotIn("ERROR:", output)
            self.assertIn("SESSION stopped", output)
        self.assertIn("SESSION ready mode=client authority=false", self.messages("client"))
        observer.wait(timeout=15)
        output = self.messages("observer")
        self.assertEqual(observer.returncode, 1, output)
        self.assertIn("SESSION ready mode=client authority=false", output)
        self.assertIn("SESSION failed Server disconnected", output)
        self.assertIn("SESSION stopped", output)
        self.assertNotIn("authority=true", output)
        self.assertNotIn("ERROR:", output)
