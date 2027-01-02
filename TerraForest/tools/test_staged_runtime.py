# SPDX-License-Identifier: 0BSD
"""Verify the asset sharing boundary without a game, export or player save."""
from contextlib import ExitStack
import os
from pathlib import Path
import unittest
from unittest.mock import patch

import staged_runtime as staging


class SharedInputs(unittest.TestCase):
    def setUp(self):
        stack = ExitStack()
        self.addCleanup(stack.close)
        self.source = self.folder / self._testMethodName
        self.name = "assets/data/terrain.res"
        self.asset = self.source / self.name
        self.asset.parent.mkdir(parents=True)
        self.asset.write_bytes(b"a" * staging.MIB)
        stack.enter_context(patch.object(staging, "ROOT", self.source))
        stack.enter_context(patch.object(staging, "tree", return_value="candidate"))

    def test_only_complete_clean_folders(self):
        names = [self.name]
        self.assertEqual(staging.asset_folders(names, set())[1], set(names))
        self.assertFalse(staging.asset_folders(names, set(names))[1])
        extra = self.asset.with_name("untracked.gd")
        extra.write_text("pass")
        self.assertFalse(staging.asset_folders(names, set())[1])
        names.append(extra.relative_to(self.source).as_posix())
        self.assertFalse(staging.asset_folders(names, set())[1])

    @unittest.skipUnless(os.name == "nt", "Windows directory sharing")
    def test_verify_and_cleanup(self):
        for name in ("extension_list.cfg", "global_script_class_cache.cfg", "uid_cache.bin"):
            (self.source / ".godot").mkdir(exist_ok=True)
            (self.source / ".godot" / name).write_bytes(b"fixture")
        layout = ([self.name], set())
        aliases = staging.asset_folders(*layout)
        view = self.source / "view"
        link = view / "assets/data"
        with ExitStack() as cleanup:
            runtime = staging.Runtime(view)
            runtime.prepare(False, layout, cleanup, aliases, 0)
            self.assertTrue(link.is_junction())
            self.assertTrue(self.asset.samefile(view / self.name))
            self.asset.write_bytes(b"changed")
            with self.assertRaisesRegex(ValueError, "input changed"):
                runtime.verify()
            self.asset.with_name("late.res").touch()
            with self.assertRaisesRegex(ValueError, "Shared verification inputs changed"):
                runtime.verify()
        self.assertFalse(os.path.lexists(link))
        self.assertEqual(self.asset.read_bytes(), b"changed")


if __name__ == "__main__":
    with staging.temporary_build("checks/shared_runtime_tests", 4) as SharedInputs.folder:
        result = unittest.main(verbosity=2, exit=False).result
    raise SystemExit(0 if result.wasSuccessful() else 1)
