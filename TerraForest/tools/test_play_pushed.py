# SPDX-License-Identifier: 0BSD
import hashlib
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

import play_pushed as play


class PushedGameTests(unittest.TestCase):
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
            with self.assertRaisesRegex(OSError, "game.gd"):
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
