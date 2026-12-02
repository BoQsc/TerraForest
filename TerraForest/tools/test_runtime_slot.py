# SPDX-License-Identifier: 0BSD
"""Real Windows lock interleavings; no game, build, save or external messages."""
from pathlib import Path
from types import SimpleNamespace
import os
import tempfile
import threading
import time
import unittest
from unittest.mock import patch

from runtime_slot import RuntimeSlot


@unittest.skipUnless(os.name == 'nt', 'Windows native file leases')
class RuntimeSlotTests(unittest.TestCase):
    def setUp(self):
        self.folder = tempfile.TemporaryDirectory()
        self.addCleanup(self.folder.cleanup)
        self.root = Path(self.folder.name)
        (self.root/'reports').mkdir()

    def slot(self, exclusive=False):
        return RuntimeSlot(self.root, exclusive=exclusive, timeout=2, interval=.01)

    def test_existing_standard_launch_waits_for_profile_at_spawn_boundary(self):
        started = threading.Event()
        with self.slot() as standard:
            with self.slot(True):
                thread = threading.Thread(target=lambda: standard.launch(started.set))
                thread.start()
                self.assertFalse(started.wait(.1))
            thread.join(1)
        self.assertTrue(started.is_set())
        self.assertFalse(thread.is_alive())

    def test_new_standard_admission_waits_for_profile(self):
        admitted = threading.Event()
        def standard():
            with self.slot():
                admitted.set()
        with self.slot(True):
            thread = threading.Thread(target=standard);thread.start()
            self.assertFalse(admitted.wait(.1))
        thread.join(1)
        self.assertTrue(admitted.is_set())
        self.assertFalse(thread.is_alive())

    def test_profile_cannot_enter_during_standard_process_creation(self):
        creating, release, profiled = threading.Event(), threading.Event(), threading.Event()
        def factory():
            creating.set();release.wait(1)
        def standard():
            with self.slot() as slot:slot.launch(factory)
        def profile():
            with self.slot(True):profiled.set()
        first = threading.Thread(target=standard);first.start()
        self.assertTrue(creating.wait(1))
        second = threading.Thread(target=profile);second.start()
        self.assertFalse(profiled.wait(.1))
        release.set();first.join(1);second.join(1)
        self.assertTrue(profiled.is_set())

    def test_execution_borrows_early_reservation_without_releasing_it(self):
        launched=threading.Event()
        with patch('runtime_slot.runtime_processes',return_value=[{'pid':123,'name':'Godot Engine.exe'}]):
            with self.slot(True):
                with self.slot(True) as execution:execution.launch(lambda:SimpleNamespace(pid=123))
                self.assertTrue(execution.stats['borrowed_reservation'])
                self.assertTrue(execution.stats['qualified'])
                def standard():
                    with self.slot() as slot:slot.launch(launched.set)
                thread=threading.Thread(target=standard);thread.start()
                self.assertFalse(launched.wait(.1))
            thread.join(1)
        self.assertTrue(launched.is_set())

    def test_exception_releases_profile(self):
        with self.assertRaisesRegex(ValueError, 'test cleanup'):
            with self.slot(True):raise ValueError('test cleanup')
        with self.slot() as slot:slot.launch(lambda: None)

    def test_ordinary_nested_check_borrows_profile_without_unlocking_it(self):
        launched=threading.Event()
        with patch('runtime_slot.runtime_processes',return_value=[]):
            with self.slot(True):
                with self.slot() as nested:
                    self.assertTrue(nested.borrowed)
                    self.assertTrue(nested.exclusive)
                    nested.launch(lambda:SimpleNamespace(pid=123))
                def outside():
                    with self.slot() as ordinary:ordinary.launch(launched.set)
                thread=threading.Thread(target=outside);thread.start()
                self.assertFalse(launched.wait(.1))
            thread.join(1)
        self.assertTrue(launched.is_set())
        self.assertFalse(thread.is_alive())

    def test_overlapping_engine_or_build_invalidates_qualification(self):
        for rows, qualified in [([{'pid':123,'name':'Godot Engine.exe'}],True),
                                ([{'pid':123,'name':'Godot Engine.exe'},{'pid':456,'name':'Godot Engine.exe'}],False),
                                ([{'pid':123,'name':'Godot Engine.exe'},{'pid':789,'name':'zig.exe'}],False)]:
            with patch('runtime_slot.runtime_processes',return_value=rows):
                with self.slot(True) as slot:
                    slot.launch(lambda:SimpleNamespace(pid=123))
                    deadline = time.monotonic()+1
                    while not slot.stats['samples'] and time.monotonic()<deadline:time.sleep(.005)
            self.assertEqual(slot.stats['qualified'],qualified)
            self.assertGreater(slot.stats['samples'],0)

    def test_unavailable_ownership_telemetry_does_not_qualify(self):
        with patch('runtime_slot.runtime_processes',side_effect=OSError('unavailable')):
            with self.slot(True) as slot:
                slot.launch(lambda:SimpleNamespace(pid=123))
                deadline = time.monotonic()+1
                while not slot.stats['samples'] and time.monotonic()<deadline:time.sleep(.005)
        self.assertFalse(slot.stats['qualified'])
        self.assertEqual(slot.stats['errors'],['unavailable'])

    def test_steam_engine_blocks_archival(self):
        from maintain_performance_artifacts import no_game_processes
        with patch('runtime_slot.runtime_processes',return_value=[{'pid':123,'name':'Godot Engine.exe'}]):
            with self.assertRaisesRegex(OSError,'Maintenance requires idle'):no_game_processes()
        with patch('runtime_slot.runtime_processes',return_value=[]):no_game_processes()


if __name__ == '__main__':
    unittest.main()
