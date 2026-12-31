# SPDX-License-Identifier: 0BSD
"""Exercise the daily local pass on miniature trees. No real outputs or services."""
from contextlib import ExitStack
import json
import os
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

from retained_artifacts import Store, archive, digest, restore
from storage_operations import JOURNAL
import storage_upkeep as upkeep
import development_storage


class Maintenance(unittest.TestCase):
    def setUp(self):
        stack = ExitStack()
        self.addCleanup(stack.close)
        self.root = Path(stack.enter_context(tempfile.TemporaryDirectory())).resolve()
        stack.enter_context(patch.object(upkeep, 'idle'))
        stack.enter_context(patch.object(upkeep, 'no_game_processes'))
        stack.enter_context(patch('maintain_performance_artifacts.no_game_processes'))

    def put(self, name, data):
        path = self.root/name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(data)
        return path

    def capture(self, i, passed=True):
        folder = self.put(f'reports/checks/{i}/console.log', b'my evidence').parent
        command = ['--headless', '--temporary', '--script', 'res://tests/player_survival.gd',
                   '--check-evidence-dir=' + str(folder)]
        self.put(folder/'run.json', json.dumps(dict(command=command,
                 result=dict(exit_code=0, passed=passed))).encode())
        return folder

    def test_only_eligible_logs_rotate_and_restore(self):
        folders = [self.capture(i, i!=0) for i in range(5)]
        self.put(folders[2]/'RETAIN_READY', b'pin')
        unknown = self.put('reports/unowned/old.tmp', b'keep')
        before = list(self.root.rglob('*'))
        dry = upkeep.maintain(self.root)
        self.assertEqual(list(self.root.rglob('*')), before)
        self.assertEqual(dry['candidates'], {'archive first':1})
        result = upkeep.maintain(self.root, apply=True)
        self.assertEqual(result['rotation']['manifests'], 1)
        self.assertEqual([i for i,f in enumerate(folders) if (f/'console.log').exists()], [0,2,3,4])
        self.assertTrue(all((f/'run.json').exists() for f in folders))
        self.assertTrue(unknown.exists())
        restore(folders[1]/'homestead.archive.json', Store(self.root/'reports/retained_artifacts/chunks'),
                self.root/'restored')
        self.assertEqual((self.root/'restored/console.log').read_bytes(), b'my evidence')
        self.assertEqual(upkeep.maintain(self.root, apply=True)['rotation'], {})
        self.assertTrue((self.root/JOURNAL/'maintenance.json').exists())

    def test_keeps_two_packages_and_pinned_builds(self):
        for i in range(4):
            path = self.put(f'.build/render_bake_package/{i}/runtime.pck', b'package')
            receipt = self.put(path.parent/'receipt.json', json.dumps(dict(schema=1, completed=True,
                family='render_bake_package', files={'runtime.pck':digest(path)})).encode())
            os.utime(receipt, (100+i, 100+i))
        self.put('.build/render_bake_package/0/.retain', b'pinned')
        result = upkeep.maintain(self.root, apply=True)
        self.assertEqual(result['rotation']['loose_bytes_archived'], 7)
        self.assertEqual(sorted(p.parent.name for p in self.root.rglob('runtime.pck')), ['0','2','3'])

    def test_busy_or_incomplete_scans_never_rotate(self):
        paths = [self.capture(i)/'console.log' for i in range(3)]
        with patch.object(upkeep, 'idle', side_effect=OSError('busy')):
            self.assertIn('busy', upkeep.automatic(self.root, pressure=True)['deferred'])
        with patch.object(upkeep, 'registry', return_value={'complete': False, 'errors':['missing']}):
            with self.assertRaisesRegex(OSError, 'Incomplete'):
                upkeep.maintain(self.root, apply=True)
        self.assertTrue(all(p.exists() for p in paths))

    def test_latest_failure_does_not_displace_a_ready_success(self):
        folders = [self.capture(i, i!=3) for i in range(4)]
        result = upkeep.maintain(self.root, apply=True)
        self.assertEqual(result['rotation']['manifests'], 1)
        self.assertEqual([i for i,f in enumerate(folders) if (f/'console.log').exists()], [1,2,3])

    def test_pin_changed_after_selection_is_honored(self):
        folders = [self.capture(i) for i in range(3)]
        entries = upkeep.registry(self.root, verify=True)['candidates']
        self.put('reports/checks/.retain', b'hold')
        self.assertEqual(list(upkeep.rotation(self.root, entries)), [])
        self.assertTrue((folders[0]/'console.log').exists())

    def test_peak_includes_archive_and_manifest_before_removal(self):
        path = self.put('reports/old/file', b'retain me')
        store = Store(self.root/'reports/retained_artifacts/chunks')
        with patch.object(development_storage, 'POOL_BYTES', 32768+20), \
                self.assertRaisesRegex(development_storage.BudgetExceeded, 'pool'):
            archive(path.parent, ['file'], path.parent/'manifest.json', store, {})
        self.assertEqual(path.read_bytes(), b'retain me')
        self.assertFalse((path.parent/'manifest.json').exists())
        self.assertFalse(store.path.exists())

    def test_remove_expired_cache_only(self):
        old = self.put('.build/zig-local-cache/h/'+'a'*32+'.txt', b'old')
        recent = self.put('.build/zig-local-cache/h/'+'b'*32+'.txt', b'new')
        os.utime(old, (10,10))
        self.assertEqual(upkeep.maintain(self.root, apply=True)['caches']['removed_bytes'], 3)
        self.assertFalse(old.exists())
        self.assertTrue(recent.exists())


if __name__ == '__main__':
    unittest.main()
