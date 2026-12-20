"""Exercise the deployment sequence with an in-memory SSH/SFTP stand-in."""
import io
from pathlib import Path
import unittest
from unittest.mock import MagicMock, patch

import deploy_server as server


class LocalChecks(unittest.TestCase):
    def test_missing_files_never_contact_remote(self):
        with patch.object(Path, "is_file", return_value=False), patch.object(server, "getpass") as password, \
                patch.object(server, "deploy") as switch, patch("sys.argv", ["deploy_server.py"]):
            with self.assertRaisesRegex(ValueError, "Missing"):
                server.main()
        password.assert_not_called()
        switch.assert_not_called()

    def test_local_only(self):
        with patch.object(server, "validate", return_value={}) as verify, patch.object(server, "deploy") as switch, \
                patch("sys.argv", ["deploy_server.py", "--check-only"]):
            server.main()
        verify.assert_called_once_with(server.EXPORT)
        switch.assert_not_called()

    def test_wrong_executable_or_release(self):
        elf = b"\x7fELF\x02\x01" + bytes(12) + b"\x3e\x00"
        with patch.object(Path, "is_file", return_value=True), patch.object(Path, "stat"), \
                patch.object(Path, "read_text", return_value="0  server/ajoke.x86_64"), \
                patch.object(Path, "read_bytes", return_value=elf), \
                patch.object(Path, "open", side_effect=[io.BytesIO(b"MZ"), io.BytesIO(elf)]):
            with self.assertRaisesRegex(ValueError, "Linux"):
                server.validate(server.EXPORT)
            with self.assertRaisesRegex(ValueError, "checksum"):
                server.validate(server.EXPORT)


class Deployment(unittest.TestCase):
    def setUp(self):
        self.files = {installed: (Path(local), "expected") for local, installed in server.ARTIFACTS.items()}
        self.ssh = MagicMock()
        self.sftp = self.ssh.open_sftp.return_value.__enter__.return_value
        self.sftp.listdir.return_value = list(self.files)
        self.commands = []
        self.failure = ""
        self.digest = "expected"

    def remote(self, ssh, command):
        self.assertIs(ssh, self.ssh)
        self.commands.append(command)
        if self.failure and command.startswith(self.failure):
            self.failure = ""
            raise RuntimeError("simulated command failure")
        return self.digest if command.startswith("sha256sum ") else ""

    def execute(self):
        with patch.object(server, "run", side_effect=self.remote), patch.object(server.time, "sleep"):
            server.deploy(self.ssh, self.files)

    def test_existing_installation(self):
        self.execute()
        commands = [cmd.split()[0] if not cmd.startswith("systemctl ") else cmd.split()[1] for cmd in self.commands]
        self.assertEqual(commands, ["mkdir", "mkdir", "sha256sum", "sha256sum", "chmod", "cp", "cp",
                                    "stop", "mv", "mv", "start", "is-active"])
        self.assertEqual([call.args[0] for call in self.sftp.put.call_args_list], list(server.ARTIFACTS))
        for name in self.files:
            self.assertTrue(any(c.startswith("mv ") and c.endswith("/" + name) for c in self.commands))

    def test_fresh_installation(self):
        self.sftp.listdir.return_value = []
        self.execute()
        self.assertFalse(any(c.startswith("systemctl stop") for c in self.commands))
        self.assertTrue(self.commands[-1].startswith("systemctl is-active"))

    def test_bad_upload_or_incomplete_install_never_stops_service(self):
        self.sftp.listdir.return_value = ["game_server.pck"]
        with self.assertRaisesRegex(RuntimeError, "Incomplete"):
            self.execute()
        self.sftp.listdir.return_value = list(self.files)
        self.sftp.put.side_effect = OSError("disk full")
        with self.assertRaises(OSError):
            self.execute()
        self.sftp.put.side_effect = None
        self.digest = "unexpected"
        with self.assertRaisesRegex(RuntimeError, "verification"):
            self.execute()
        self.assertFalse(any(c.startswith(("systemctl", "mv ")) for c in self.commands))

    def test_recover_both_files_and_check_old_service(self):
        for failure in ["mv ", "systemctl start", "systemctl is-active"]:
            with self.subTest(failure=failure):
                self.commands.clear()
                self.failure = failure
                with self.assertRaisesRegex(RuntimeError, "previous version restored"):
                    self.execute()
                for name, command in zip(self.files, self.commands[-4:-2]):
                    self.assertTrue(command.startswith("cp -p ") and "/old-" + name in command)
                    self.assertTrue(command.endswith("/" + name))
                self.assertTrue(self.commands[-2].startswith("systemctl start"))
                self.assertTrue(self.commands[-1].startswith("systemctl is-active"))
