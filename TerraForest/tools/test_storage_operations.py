# SPDX-License-Identifier: 0BSD
"""Exercise shared admission, concurrent owners and crash recovery on private trees."""
import contextlib
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import time
import unittest
from unittest.mock import patch

import development_storage as storage
from storage_operations import DAY, JOURNAL, outstanding, recover, reserve
from storage_registry import pin_data, registry


class Operations(unittest.TestCase):
    def setUp(self):
        tree = tempfile.TemporaryDirectory()
        self.addCleanup(tree.cleanup)
        self.root = Path(tree.name).resolve()
        free = patch('resource_limits.shutil.disk_usage')
        free.start().return_value.free = 100*storage.GIB
        self.addCleanup(free.stop)

    def test_pool_borrowing_exact_boundary_and_hard_fences(self):
        used = dict.fromkeys(storage.POLICY, 0)
        used.update(reports=5*storage.GIB, scratch=6*storage.GIB)
        used['archive'] = storage.POOL_BYTES - sum(used.values()) - 1
        with patch.object(storage, 'usage', return_value=used):
            result = storage.admit(self.root, 1, world_bytes=0)
            self.assertEqual(result['capacity']['pool_remaining'], 0)
            self.assertTrue(result['capacity']['maintenance_due'])
            raised = dict.fromkeys(storage.POLICY, 100*storage.GIB)
            with self.assertRaisesRegex(storage.BudgetExceeded, 'pool'):
                storage.admit(self.root, 2, world_bytes=0, limits=raised)
            for k in ('archive', 'compiler_cache', 'import_cache', 'owned_worlds'):
                used.update(dict.fromkeys(storage.POLICY, 0))
                used[k] = storage.POLICY[k]+1
                with self.assertRaisesRegex(storage.BudgetExceeded, k):
                    storage.admit(self.root, 0, world_bytes=0, limits=raised)

    def test_watermarks_and_legacy_mutations(self):
        used = dict.fromkeys(storage.POLICY, 0)
        used['scratch'] = (storage.POOL_BYTES*85+99)//100
        self.assertTrue(storage.capacity(used)['maintenance_due'])
        used['scratch'] -= 1
        self.assertFalse(storage.capacity(used)['maintenance_due'])
        self.assertEqual(storage.capacity(used)['target_bytes'], storage.POOL_BYTES*75//100)
        with patch.dict(storage.LIMITS, reports=100*storage.GIB):
            self.assertEqual(storage.POOL_BYTES, 16*storage.GIB+448*2**20)
            self.assertEqual(storage.TOTAL_BYTES, 25*storage.GIB+448*2**20)

    def test_exception_cleanup_and_preflight_counts_reservations(self):
        with self.assertRaisesRegex(RuntimeError, 'cancelled'):
            with reserve(self.root, owner='example', scratch_bytes=12, report_bytes=10) as op:
                path = op.stage(b'input', '.zip')
                self.assertEqual(outstanding(self.root)['reserved']['scratch'], 12)
                with self.assertRaises(ValueError):
                    op.stage(b'data' * 3)
                with self.assertRaises(ValueError):
                    op.stage(b'bad', '/../bad')
                planned = storage.admit(self.root, 1, world_bytes=0)
                self.assertEqual(planned['free_space']['planned_bytes'], 23)
                raise RuntimeError('cancelled')
        self.assertFalse(path.exists())
        self.assertTrue(op.summary['released'])
        self.assertEqual(op.summary['removed_bytes'], 5)
        self.assertFalse(outstanding(self.root)['operations'])

    def test_no_unknown_changed_pinned_or_linked_file_is_retired(self):
        with reserve(self.root, owner='example', scratch_bytes=32) as op:
            changed = op.stage(b'abc')
            changed.write_bytes(b'xyz')
            linked = op.stage(b'held')
            os.link(linked, self.root/'outside')
            unknown = op.folder/'unknown'
            unknown.write_bytes(b'mine')
            safe = op.stage(b'expire')
        self.assertFalse(safe.exists())
        self.assertTrue(op.summary['pending'])
        self.assertEqual(outstanding(self.root)['reserved']['scratch'], 0)
        with reserve(self.root, owner='pin', scratch_bytes=32) as other:
            held = other.stage(b'review')
            (held.parent/'.retain').write_bytes(pin_data('owner','manual review','after review'))
        with patch('maintain_performance_artifacts.no_game_processes'):
            recover(self.root, time.time()+10*DAY)
        for path in (changed, linked, unknown, held):
            self.assertTrue(path.is_file())
        self.assertEqual(registry(self.root, now=time.time()+9*DAY)['pin_counts'], {'overdue':1})

    def test_live_lock_protects_old_reservation_and_hard_cap_blocks_competitor(self):
        with reserve(self.root, owner='owner', scratch_bytes=storage.TEMPORARY_BYTES) as op:
            live = op.stage(b'data')
            with patch('maintain_performance_artifacts.no_game_processes'):
                self.assertEqual(recover(self.root, time.time()+2*DAY), [])
            with patch('storage_upkeep.automatic', return_value={}), self.assertRaisesRegex(storage.BudgetExceeded, 'temporary'):
                with reserve(self.root, owner='another', scratch_bytes=1):
                    self.fail('unexpected second admission')
            self.assertTrue(live.exists())
        self.assertFalse(live.exists())

    def test_real_child_exit_recovers_only_after_a_day(self):
        # The child has a real OS lease. Simulate loss without running an engine.
        program = """
import os, sys
from storage_operations import reserve
with reserve(sys.argv[1], owner='test child', scratch_bytes=1024) as op:
    print(op.stage(b'crash input'), flush=True)
    os._exit(0)
"""
        result = subprocess.run([sys.executable, '-B', '-c', program, str(self.root)],
                                cwd=Path(__file__).parent, check=True, capture_output=True, text=True)
        path = Path(result.stdout.strip())
        self.assertTrue(path.exists())
        self.assertEqual(outstanding(self.root)['reserved']['scratch'], 1024)
        with patch('maintain_performance_artifacts.no_game_processes'):
            self.assertEqual(recover(self.root, time.time()+DAY-100), [])
            receipt = recover(self.root, time.time()+DAY+1)
        self.assertEqual(receipt[0]['removed_bytes'], 11)
        self.assertFalse(path.exists())
        self.assertFalse(outstanding(self.root)['operations'])

    def test_invalid_receipt_blocks_admission_and_preserves_user_bytes(self):
        folder = self.root/JOURNAL
        folder.mkdir(parents=True)
        path = folder/('a'*32+'.json')
        path.write_text('{}')
        with self.assertRaises(ValueError):
            storage.admit(self.root, 0, world_bytes=0)
        self.assertEqual(path.read_text(), '{}')

    def test_exit_stack_releases_after_nonlocal_exit(self):
        with contextlib.ExitStack() as stack:
            result = storage.admit(self.root, 1, world_bytes=0, lifecycle=stack, owner='check')
            self.assertFalse(result['operation']['released'])
            self.assertEqual(len(outstanding(self.root)['operations']), 1)
        self.assertTrue(result['operation']['released'])

    def test_pressure_attempts_one_idle_pass_then_measures_again(self):
        large = dict.fromkeys(storage.POLICY, 0)
        large['reports'] = storage.POOL_BYTES
        small = dict.fromkeys(storage.POLICY, 0)
        with patch.object(storage, 'usage', side_effect=[large,small]), \
                patch('storage_upkeep.automatic', return_value={'done':True}) as maintain:
            with reserve(self.root, owner='pressure', report_bytes=1) as op:
                self.assertTrue(op.receipt['maintenance']['pressure']['done'])
        maintain.assert_called_once_with(self.root, pressure=True)


if __name__ == '__main__':
    unittest.main()
