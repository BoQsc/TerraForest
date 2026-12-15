# SPDX-License-Identifier: 0BSD
import os
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

from development_storage import LIMITS
from storage_footprint import footprint, project_group, scan, stream_size


class FootprintTests(unittest.TestCase):
    def setUp(self):
        tree = tempfile.TemporaryDirectory()
        self.addCleanup(tree.cleanup)
        self.base = Path(tree.name)
        self.root = self.base/'TerraForest'
        self.root.mkdir()

    def file(self, name, size):
        p = self.base/name
        p.parent.mkdir(parents=True, exist_ok=True)
        p.write_bytes(b'a'*size)

    def test_grouping_is_disjoint_and_read_only(self):
        for n, length in [('TerraForest/reports/retained_artifacts/chunks/a', 12),
                          ('TerraForest/reports/test_cache_registry/run.json', 4),
                          ('TerraForest/.build/zig-local-cache/o/a', 9),
                          ('TerraForest/.build/native/script', 1),
                          ('TerraForest/.build/other', 3),
                          ('TerraForest/.godot/test', 6), ('TerraForest/dist/game', 1),
                          ('.git/objects/pack/x', 11), ('game/worlds/private.trw', 14),
                          ('game/run/cache', 17), ('game/other/unknown', 9), ('tool/source_assets/item', 22)]:
            self.file(n, length)
        before = set(self.base.rglob('*'))
        with patch('storage_footprint.shutil.disk_usage') as disk:
            disk.return_value.free = 5 * 2**30
            result = footprint(self.root, self.base/'game', self.base/'tool')
        self.assertEqual('warning', result['space']['project']['status'])
        self.assertTrue(result['complete'])
        areas = result['areas']
        self.assertEqual(4, areas['project']['groups']['reports']['logical'])
        self.assertEqual(LIMITS['archive']-12, areas['project']['groups']['archive']['remaining_logical'])
        self.assertEqual(10, areas['project']['groups']['compiler_cache']['logical'])
        self.assertEqual(3, areas['project']['groups']['scratch']['logical'])
        self.assertEqual(11, areas['.git']['groups']['all']['logical'])
        self.assertEqual(17, areas['game']['groups']['registered test caches']['logical'])
        self.assertFalse(areas['game']['groups']['worlds']['warning'])
        self.assertEqual(22, areas['tools']['groups']['source_assets']['logical'])
        self.assertEqual(109, sum(g['logical'] for a in areas.values() for g in a['groups'].values()))
        self.assertEqual(before, set(self.base.rglob('*')))

    def test_links_and_errors_are_reported(self):
        self.file('TerraForest/a', 5)
        with patch('storage_footprint.stream_size', side_effect=OSError('inaccessible')):
            self.assertEqual(1, scan(self.root, project_group)['errors'])
        with patch('storage_footprint.os.lstat') as info:
            info.return_value.st_mode = 0o040000
            info.return_value.st_file_attributes = 0x400
            self.assertEqual(dict(errors=0, skipped_links=1, groups={}), scan(self.root, project_group))

    @unittest.skipUnless(os.name == 'nt', 'Windows compressed streams')
    def test_high_word_and_errors(self):
        from types import SimpleNamespace
        def size(path, high):
            high._obj.value = 2
            return 7
        def error(path, high):
            import ctypes
            ctypes.set_last_error(5)
            return 0xffffffff
        sparse = SimpleNamespace(st_file_attributes=0x200)
        with patch('storage_footprint.compressed_size', side_effect=size):
            self.assertEqual(2*2**32+7, stream_size('x', sparse))
        with patch('storage_footprint.compressed_size', side_effect=error):
            with self.assertRaises(OSError):
                stream_size('x', sparse)
