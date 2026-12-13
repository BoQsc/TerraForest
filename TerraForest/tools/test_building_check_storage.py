# SPDX-License-Identifier: 0BSD
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

from maintain_building_checks import TEXTURES, ensure_output_directory, maintain
from retained_artifacts import Store, digest, restore
from check_building_standards import prepare, fingerprint, fixture_candidates


class BuildingStorageTests(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.root = Path(temporary.name)
        self.textures = self.root / TEXTURES
        self.textures.mkdir(parents=True)
        self.source = {'assets': []}
        for i in range(8):
            path = self.textures / f't{i}.trtex'
            path.write_bytes(bytes([i]))
            self.source['assets'].append({'name': f't{i}', '512': dict(
                path='res://' + path.relative_to(self.root).as_posix(), sha256=digest(path))})
        (self.textures / 'provenance.json').write_text(json.dumps(self.source))
        self.sheets = []
        self.fixtures = []
        for i in range(6):
            folder = self.root / f'reports/building_expansion/materials_101_{i}'
            folder.mkdir(parents=True)
            self.sheets.append(folder)
            prefix = 'res://' + folder.relative_to(self.root).as_posix()
            assets = []
            for item in self.source['assets']:
                name = item['name'] + '_repeat.png'
                (folder / name).write_bytes(b'sheet')
                assets.append({'repeat_image': prefix + '/' + name})
            (folder / 'result.json').write_text(json.dumps(dict(source=self.source, failures=0, assets=assets)))
            stamp = f'20261001T00000000000{i}Z'
            project = self.root / '.build' / ('building_contract_release_' + stamp)
            (project / TEXTURES).mkdir(parents=True)
            for path in self.textures.glob('*.trtex'):
                (project / TEXTURES / path.name).write_bytes(path.read_bytes())
            receipt = self.root / 'reports/building_standards' / stamp / 'run.json'
            receipt.parent.mkdir(parents=True)
            rows = [dict(test=test + '_release', passed=True, command=[
                'godot', '--path', str(project), '--script', f'res://tests/{test}.gd'])
                for test in ('terrain_block_contract', 'building_expansion')]
            receipt.write_text(json.dumps(dict(passed=i != 0, results=rows)))
            self.fixtures.append((project, receipt))
        (folder.parent / 'latest_materials.json').write_text(json.dumps({'folder': prefix}))

    def test_only_exact_receipted_duplicates_and_two_ready(self):
        (self.sheets[0] / '.retain').touch()
        (self.sheets[1] / 't0_repeat.png').write_bytes(b'changed')
        (self.fixtures[1][1].parent / 'RETAIN_READY').touch()
        (self.fixtures[2][0] / TEXTURES / 't0.trtex').write_bytes(b'changed')
        other = self.fixtures[3][0] / 'other.bin'
        other.write_bytes(b'preserve')
        plan = maintain(self.root, legacy=True)
        self.assertFalse((self.root / 'reports/retained_artifacts').exists())
        self.assertEqual(plan, dict(selected=dict(sheets=2, textures=1), retired_bytes=0))
        with patch('maintain_building_checks.no_game_processes'):
            result = maintain(self.root, apply=True, legacy=True)
        self.assertEqual(result['retired_bytes'], 88)
        self.assertEqual(other.read_bytes(), b'preserve')
        self.assertEqual(maintain(self.root, legacy=True)['selected'], dict(sheets=0, textures=0))
        for i, folder in enumerate(self.sheets):
            self.assertEqual((folder / 't0_repeat.png').exists(), i not in (2, 3))
            self.assertEqual((self.fixtures[i][0] / TEXTURES / 't0.trtex').exists(), i != 3)
        store = Store(self.root / 'reports/retained_artifacts/chunks')
        for i in (2, 3):
            dest = self.root / f'inspect{i}'
            restore(self.sheets[i] / 'sheets.archive.json', store, dest)
            self.assertEqual((dest / 't0_repeat.png').read_bytes(), b'sheet')
        self.assertEqual(len(list(store.path.rglob('*.z'))), 9)

    def test_fresh_checkout_lease_directories(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            with self.assertRaises(ValueError):
                ensure_output_directory(root, '../elsewhere')
            for name in ('.build', 'reports/retained_artifacts'):
                self.assertEqual(ensure_output_directory(root, name), root / name)
                self.assertTrue(ensure_output_directory(root, name).is_dir())

    def test_receipt_mismatch_latest_pin_and_refused_admission(self):
        project, receipt = self.fixtures[1]
        receipt.write_text(receipt.read_text().replace(project.name, 'other_project'))
        (self.sheets[0].parent / 'latest_materials.json').write_text(json.dumps(
            {'folder': 'res://' + self.sheets[0].relative_to(self.root).as_posix()}))
        self.assertEqual(maintain(self.root, legacy=True)['selected'], dict(sheets=3, textures=2))
        with patch('maintain_building_checks.admit', side_effect=OSError('full')), self.assertRaises(OSError):
            maintain(self.root, apply=True, legacy=True)
        self.assertFalse(list(self.root.rglob('*.archive.json')))
        self.assertEqual(len(list(self.root.rglob('*.png'))), 48)

    def test_hash_reuse_source_change_retention_and_tampering(self):
        projects = []
        for i in range(3):
            stamp = f'20261202T10000000000{i}Z'
            data = {'project.godot': b'config', 'lib/test.dll': bytes([i])}
            project, files, hit = prepare(self.root, stamp, data)
            self.assertFalse(hit)
            projects.append(project)
            report = self.root / 'reports/building_standards' / stamp / 'run.json'
            report.parent.mkdir()
            key = fingerprint(files)
            report.write_text(json.dumps(dict(passed=True, release_fixture=dict(key=key, project=str(project)))))
            (project.parent / 'fixture.json').write_text(json.dumps(dict(
                family='building_contract', key=key, files=files, run=stamp, run_sha256=digest(report))))
            self.assertEqual(prepare(self.root, stamp, data), (project, files, True))
        keep = fixture_candidates(self.root)
        self.assertEqual([b.base for b in keep], [projects[0]])
        with patch('maintain_building_checks.no_game_processes'):
            maintain(self.root, apply=True, fixtures=keep)
        self.assertFalse((projects[0] / 'lib/test.dll').exists())
        self.assertTrue((projects[1] / 'lib/test.dll').is_file())
        (project / 'lib/test.dll').write_bytes(b'changed')
        with self.assertRaisesRegex(ValueError, 'inputs changed'):
            prepare(self.root, stamp, data)
        report.write_text('{}')
        with self.assertRaisesRegex(ValueError, 'ownership differs'):
            fixture_candidates(self.root)
