# SPDX-License-Identifier: 0BSD
"""Exercise the real pre-commit hook in a small disposable Git repository."""
import os
from pathlib import Path
import shutil
import stat
import subprocess
import sys
import unittest

from staged_runtime import ROOT, temporary_build
from work_recovery import PREFIX


class Recovery(unittest.TestCase):
    def command(self, *args, fail=False):
        run = subprocess.run(args, cwd=self.repo, env=self.env, capture_output=True)
        self.assertEqual(run.returncode != 0, fail, (args, run.stdout, run.stderr))
        return run.stdout

    def git(self, *args, **kwargs):
        return self.command("git", "--literal-pathspecs", *args, **kwargs)

    def recover(self, *args, **kwargs):
        return self.command(sys.executable, "-B", ROOT / "tools/work_recovery.py", *args, **kwargs)

    def keys(self):
        output = self.git("for-each-ref", "--format=%(refname)", PREFIX)
        return [s[len(PREFIX):] for s in output.decode().splitlines()]

    def writable_objects(self):
        # Git for Windows marks loose objects read-only.
        if os.name == "nt":
            for path in (self.repo / ".git/objects").rglob("*"):
                if path.is_file() and not path.is_symlink() and path.stat().st_nlink == 1:
                    path.chmod(stat.S_IWRITE | stat.S_IREAD)

    def setUp(self):
        self.env = {k: v for k, v in os.environ.items() if not k.startswith("GIT_")}
        self.env["GIT_CONFIG_GLOBAL"] = os.devnull
        self.repo = self.folder / self._testMethodName
        self.repo.mkdir()
        self.addCleanup(self.writable_objects)
        self.git("init", "-q", "-b", "master")
        for key, value in [("user.email", "test@example.invalid"), ("user.name", "Fixture"),
                           ("core.hooksPath", ".githooks"), ("core.autocrlf", "false")]:
            self.git("config", key, value)
        hook = self.repo / ".githooks/pre-commit"
        hook.parent.mkdir()
        shutil.copy(ROOT.parent / ".githooks/pre-commit", hook)
        hook.chmod(0o755)
        tools = self.repo / "TerraForest/tools"
        tools.mkdir(parents=True)
        shutil.copy(ROOT / "tools/work_recovery.py", tools)
        self.failure = self.repo / "reject"
        (tools / "test_godot_launch_policy.py").write_text(
            "import sys, pathlib\nassert sys.argv[1:] == ['--staged']\n"
            "sys.exit(9 if pathlib.Path('reject').is_file() else 0)\n")
        self.mine = self.repo / "my [file].txt"
        self.mine.write_bytes(b"old\n")
        (self.repo / "other").write_bytes(b"original\n")
        self.git("add", "--", self.mine.name, "other")
        self.git("commit", "-qm", "base")
        self.base = self.git("rev-parse", "HEAD").strip().decode()
        (self.repo / "other").write_bytes(b"separate staged edit\n")
        self.git("add", "--", "other")
        self.index = self.git("write-tree")

    def test_partial_commit(self):
        self.mine.write_bytes(b"new\n")
        self.failure.touch()
        for _ in range(2):
            self.git("commit", "--only", "-qm", "rejected", "--", self.mine.name, fail=True)
            self.assertEqual(self.git("rev-parse", "HEAD").strip().decode(), self.base)
            self.assertEqual(self.git("write-tree"), self.index)
        key, = self.keys()
        self.assertIn(key.encode(), self.recover("list"))
        self.assertIn(b"1 file changed", self.recover("show", key))
        self.assertEqual(self.git("show", PREFIX + key + ":work/other"), b"original\n")
        self.assertEqual(self.git("show", PREFIX + key + ":work/" + self.mine.name), b"new\n")
        self.mine.write_bytes(b"later\n")
        self.recover("apply", key, fail=True)
        self.assertEqual(self.mine.read_bytes(), b"later\n")
        self.mine.write_bytes(b"old\n")
        self.recover("check", key)
        self.assertEqual(self.mine.read_bytes(), b"old\n")
        self.recover("apply", key)
        self.assertEqual(self.mine.read_bytes(), b"new\n")
        self.assertEqual(self.git("write-tree"), self.index)
        self.failure.unlink()
        self.git("commit", "--only", "-qm", "accepted", "--", self.mine.name)
        self.assertEqual(self.git("diff", "--cached", "--name-only"), b"other\n")
        self.assertEqual(self.keys(), [key])
        self.assertEqual(self.git("rev-list", "--all", "--count"), b"2\n")

    def test_files(self):
        binary = self.repo / "new.bin"
        content = bytes(range(256))
        binary.write_bytes(content)
        self.mine.unlink()
        self.recover("save", "files", "--reason", "review", "--files", binary.name, self.mine.name)
        key, = self.keys()
        self.assertEqual(self.git("write-tree"), self.index)
        self.assertIn(b"2 files changed", self.recover("show", key))
        self.mine.write_bytes(b"old\n")
        binary.unlink()
        self.git("fsck", "--no-progress")
        self.recover("apply", key)
        self.assertEqual(binary.read_bytes(), content)
        self.assertFalse(self.mine.exists())
        self.assertEqual(self.git("write-tree"), self.index)
        self.recover("save", "bad", "--reason", "directory", "--files", ".", fail=True)
        self.recover("save", "../bad", "--reason", "invalid", "--staged", fail=True)
        self.recover("save", "bad", "--reason", "empty", "--tree", "HEAD", "--base", "HEAD", fail=True)
        self.assertEqual(self.keys(), [key])

    def test_staged_only(self):
        (self.repo / "other").write_bytes(b"unstaged followup\n")
        self.recover("save", "staged", "--staged", "--reason", "check")
        key, = self.keys()
        self.assertEqual(self.git("show", PREFIX + key + ":work/other"), b"separate staged edit\n")
        self.assertEqual((self.repo / "other").read_bytes(), b"unstaged followup\n")
        self.assertEqual(self.git("write-tree"), self.index)
        self.recover("save", "staged", "--base", self.base, "--tree",
                     self.index.decode().strip(), "--reason", "same")
        self.assertEqual(self.keys(), [key])


if __name__ == "__main__":
    with temporary_build("checks/work_recovery_tests", 8) as Recovery.folder:
        result = unittest.main(verbosity=2, exit=False).result
    sys.exit(0 if result.wasSuccessful() else 1)
