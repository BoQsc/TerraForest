# SPDX-License-Identifier: 0BSD
"""Canonical build/profile exclusion, without compiling or launching Godot."""
import os
from pathlib import Path
import tempfile
import threading
import unittest
from unittest.mock import patch

import build_native
from runtime_slot import RuntimeSlot


@unittest.skipUnless(os.name=='nt','Windows native file leases')
class NativeBuildProfileTests(unittest.TestCase):
    def setUp(self):
        self.directory=tempfile.TemporaryDirectory()
        self.addCleanup(self.directory.cleanup)
        self.root=Path(self.directory.name)
        (self.root/'reports').mkdir()

    def slot(self):return RuntimeSlot(self.root,exclusive=True,timeout=2,interval=.01)

    def test_build_waits_for_profile_and_then_releases_both_leases(self):
        entered=threading.Event()
        with patch.object(build_native,'ROOT',self.root):
            def build():
                with build_native.build_lease():entered.set()
            with self.slot():
                worker=threading.Thread(target=build);worker.start()
                self.assertFalse(entered.wait(.1))
            worker.join(2)
            self.assertTrue(entered.is_set())
            self.assertFalse(worker.is_alive())
            with self.slot():pass

    def test_active_build_blocks_a_new_profile(self):
        entered,release=threading.Event(),threading.Event()
        with patch.object(build_native,'ROOT',self.root):
            def build():
                with build_native.build_lease():
                    entered.set();release.wait(2)
            worker=threading.Thread(target=build);worker.start()
            self.assertTrue(entered.wait(1))
            try:
                with self.assertRaises(OSError):
                    with RuntimeSlot(self.root,exclusive=True,timeout=.1,interval=.01):pass
            finally:release.set();worker.join(2)
            self.assertFalse(worker.is_alive())
            with self.slot():pass

    def test_build_failure_releases_profile(self):
        with patch.object(build_native,'ROOT',self.root):
            with self.assertRaisesRegex(ValueError,'build failed'):
                with build_native.build_lease():raise ValueError('build failed')
            with self.slot():pass


if __name__=='__main__':unittest.main()
