# SPDX-License-Identifier: 0BSD
from contextlib import contextmanager, redirect_stdout
import hashlib
import io
import os
from pathlib import Path
import subprocess
import tempfile
import unittest
from unittest.mock import patch

import play_pushed as play


class GitDiscoveryTests(unittest.TestCase):
    def setUp(self):
        play.git_executable.cache_clear()
        self.addCleanup(play.git_executable.cache_clear)

    def test_explicit_path_takes_precedence_and_is_reused(self):
        exe = Path("Development tools/git.exe").absolute()
        with patch.object(play.shutil, "which", return_value=str(exe)) as which, \
                patch.object(play.subprocess, "check_output") as run:
            play.git("rev-parse", "HEAD")
            play.git("ls-tree", "HEAD")
        which.assert_called_once_with("git.exe")
        run.assert_called_with([exe, "--no-optional-locks", "ls-tree", "HEAD"], cwd=play.ROOT)

    def test_explorer_uses_newest_installed_desktop_git_without_changing_path(self):
        with tempfile.TemporaryDirectory() as temp, \
                patch.dict(os.environ, {"LOCALAPPDATA": temp, "PATH": ""}, clear=True), \
                patch.object(play.shutil, "which", return_value=None):
            desktop = Path(temp) / "GitHubDesktop"
            for version in ("3.9.0", "3.10.0"):
                exe = desktop / f"app-{version}/resources/app/git/cmd/git.exe"
                exe.parent.mkdir(parents=True)
                exe.touch()
            (desktop / "app-3.11.0").mkdir()
            self.assertEqual(play.git_executable(), exe)
            self.assertEqual(os.environ["PATH"], "")

    def test_missing_git_explains_how_to_launch(self):
        with patch.object(play.shutil, "which", return_value=None), \
                patch.object(play, "git_candidates", return_value=[]), \
                patch.object(play.sys, "argv", ["play_pushed.py"]), \
                patch.object(play.sys, "stderr", new_callable=io.StringIO) as errors:
            self.assertEqual(play.main(), 1)
        self.assertIn("Git for Windows", errors.getvalue())
        self.assertNotIn("Traceback", errors.getvalue())

    def test_missing_tracking_ref_never_substitutes_working_files(self):
        with redirect_stdout(io.StringIO()), \
                patch.object(play, "git_executable", return_value=Path("git.exe")), \
                patch.object(play, "git", side_effect=subprocess.CalledProcessError(128, "git")) as command, \
                patch.object(play.sys, "argv", ["play_pushed.py"]), \
                patch.object(play.sys, "stderr", new_callable=io.StringIO) as errors:
            self.assertEqual(play.main(), 1)
        command.assert_called_once_with("rev-parse", "--verify", "refs/remotes/origin/master^{commit}")
        self.assertIn("fetch origin", errors.getvalue())


class PushedGameTests(unittest.TestCase):
    def test_edit_during_preparation_retries_once_with_the_same_revision(self):
        events = []

        @contextmanager
        def prepare(rev, check):
            events.append((rev, check))
            try:
                if len(events) == 1:
                    raise play.InputsChanged("Changed")
                yield "ready"
            finally:
                events.append("released")

        with redirect_stdout(io.StringIO()), patch.object(play, "git_executable", return_value="git.exe"), \
                patch.object(play, "git", return_value=b"pinned\n") as command, \
                patch.object(play, "prepare_view", prepare):
            with self.assertRaisesRegex(play.InputsChanged, "after launch"):
                with play.game_view(check=True) as receipt:
                    self.assertEqual(receipt, "ready")
                    raise play.InputsChanged("after launch")
        command.assert_called_once()
        self.assertEqual(events, [("pinned", True), "released", ("pinned", True), "released"])

    def test_only_differing_files_are_materialized(self):
        names = ["project.godot", "addons/models/bin/models.dll", "addons/models/model.gd",
                 "addons/world/main.gd", "demo/worlds.gd"]
        tree = b"".join(f"100644 blob abcd 1\t{name}\0".encode() for name in names)
        dirty = {Path("addons/models/bin/models.dll"), Path("addons/world/local.gd")}
        with patch.object(play, "git", return_value=tree):
            entries, verify = play.plan("rev", dirty, [])
        self.assertEqual(entries[Path("addons/models/bin/models.dll")][0], "blob")
        self.assertEqual(entries[Path("addons/models/model.gd")][0], "link")
        self.assertNotIn(Path("addons/world/local.gd"), entries)
        self.assertEqual(entries[Path("demo")][0], "junction")
        self.assertIn(Path("demo/worlds.gd"), verify)
        self.assertFalse(any(parent in entries for p in entries for parent in p.parents))

    def test_verification_uses_bytes_and_extension_list(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            (root / ".godot").mkdir()
            listing = root / ".godot/extension_list.cfg"
            listing.write_bytes(b"res://world.gdextension\n")
            data = {Path("game.gd"): b"x\r\n", Path("world.gdextension"): b"world"}
            expected = {}
            for path, content in data.items():
                (root / path).write_bytes(content)
                expected[path] = hashlib.sha1(b"blob %d\0" % len(content) + content, usedforsecurity=False).hexdigest()
            self.assertEqual(play.verify_runtime(root, expected), 2)
            (root / "game.gd").write_bytes(b"x\n")
            with self.assertRaisesRegex(play.InputsChanged, "game.gd"):
                play.verify_runtime(root, expected)
            listing.write_bytes(b"res://other.gdextension\n")
            with self.assertRaisesRegex(OSError, "extension list"):
                play.verify_runtime(root, expected)

    def test_cleanup_refuses_replaced_entries_and_outside_paths(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp).resolve()
            view = root / "view"
            view.mkdir()
            source = root / "source"
            source.write_bytes(b"kept")
            link = view / "link"
            link.hardlink_to(source)
            with patch.object(play, "VIEW", view):
                with self.assertRaises(OSError):
                    play.remove_owned(source, source.stat().st_ino, False)
                with self.assertRaises(OSError):
                    play.remove_owned(link, -1, False)
                play.remove_owned(link, link.stat().st_ino, False)
            self.assertFalse(link.exists())
            self.assertEqual(source.read_bytes(), b"kept")
