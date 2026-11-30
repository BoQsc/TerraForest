# SPDX-License-Identifier: 0BSD
import json
from pathlib import Path
import tempfile
import unittest
import zipfile

from addon_package import ROOT, package_closure, prepared_files, source_files, write_zip
from development_storage import admit


class PackageTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.admission = admit(ROOT, report_bytes=0, scratch_bytes=128*1024, world_bytes=0)

    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(dir=ROOT / '.build', prefix='addon_workflow_')
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)

    def package(self, name, requires=None):
        folder = self.root / 'addons' / name
        folder.mkdir(parents=True)
        (folder / 'module.json').write_text(json.dumps({'id': name, 'requires': requires or {}}))
        return folder

    def test_manifest_closure_and_one_literal_helper_do_not_pull_whole_legacy_domain(self):
        base = self.package('tf_base')
        pack = self.package('addon_example', {'tf_base': {'min': '1.0.0'}})
        helper = self.root / 'addons/legacy/helper.gd'; helper.parent.mkdir()
        helper.write_text('extends RefCounted\n')
        (helper.parent / 'unrelated.gd').write_text('extends Node\n')
        (pack / 'entry.gd').write_text('extends "res://addons/legacy/helper.gd"\n')
        (pack / 'entry.gd.uid').write_text('uid://synthetic')
        files = source_files(self.root, ['addon_example'])
        self.assertIn(base / 'module.json', files)
        self.assertIn(helper, files)
        self.assertIn(pack / 'entry.gd.uid', files)
        self.assertNotIn(helper.parent / 'unrelated.gd', files)
        (pack / 'new.gd').write_text('extends Node\n')
        self.assertIn(pack / 'new.gd', source_files(self.root, ['addon_example']))

    def test_missing_and_duplicate_identities_are_rejected_and_cycles_terminate(self):
        self.package('tf_base', {'addon_example': {}})
        self.package('addon_example', {'tf_base': {}})
        self.assertEqual(len(package_closure(self.root, ['addon_example'])), 2)
        with self.assertRaises(ValueError): package_closure(self.root, ['missing'])
        duplicate = self.package('addon_duplicate') / 'module.json'
        duplicate.write_text('{"id":"tf_base"}')
        with self.assertRaises(ValueError): package_closure(self.root, ['tf_base'])

    def test_literal_resource_cannot_escape_source_root(self):
        folder = self.package('addon_example')
        (folder / 'entry.gd').write_text('extends "res://../project.godot"\n')
        # Escaping paths are rejected even when they point at a real file.
        with self.assertRaises(ValueError):
            from addon_package import ordinary
            ordinary(self.root.parent / 'project.godot', self.root)

    def test_prepared_nested_texture_paths_are_portable_and_source_bytes_unchanged(self):
        folder = self.package('addon_example')
        tiles = folder / 'tiles'; tiles.mkdir()
        image = tiles / 'clay.svg'; image.write_text('<svg/>')
        cache = self.root / '.godot/imported/clay.ctex'; cache.parent.mkdir(parents=True)
        cache.write_bytes(b'fixture texture payload')
        Path(str(image) + '.import').write_text('[remap]\npath="res://.godot/imported/clay.ctex"\n')
        model = folder / 'models/model.tres'; model.parent.mkdir()
        original = '[ext_resource type="Texture2D" uid="uid://old" path="../tiles/clay.svg" id="1"]\n'
        model.write_text(original)
        files = prepared_files(self.root, folder)
        prepared = next(name for name in files if name.endswith('.ctex'))
        self.assertEqual(files[prepared], cache.read_bytes())
        self.assertIn(('../' + prepared).encode(), files['models/model.tres'])
        self.assertNotIn(b'uid://old', files['models/model.tres'])
        self.assertNotIn('tiles/clay.svg', files)
        self.assertFalse(any(name.endswith('.import') for name in files))
        self.assertEqual(model.read_text(), original)
        self.assertEqual(image.read_text(), '<svg/>')
        provenance = json.loads(files['PREPARED_ASSETS.json'])['textures'][0]
        self.assertEqual(provenance['source'], 'tiles/clay.svg')
        first = self.root / 'one.zip'; second = self.root / 'two.zip'
        write_zip(first, folder.name, files); write_zip(second, folder.name, files)
        self.assertEqual(first.read_bytes(), second.read_bytes())
        with zipfile.ZipFile(first) as zipped:
            self.assertEqual(zipped.read(folder.name + '/' + prepared), cache.read_bytes())

    def test_unprepared_non_texture_import_is_refused(self):
        folder = self.package('addon_example')
        (folder / 'model.glb').write_bytes(b'synthetic')
        (folder / 'model.glb.import').write_text('[remap]\npath="res://.godot/imported/model.scn"\n')
        with self.assertRaisesRegex(ValueError, 'Bake non-texture'):
            prepared_files(self.root, folder)


if __name__ == '__main__':
    unittest.main()
