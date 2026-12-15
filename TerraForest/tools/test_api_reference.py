# SPDX-License-Identifier: 0BSD
"""Identity/cache checks complement real Godot reflection/lifecycle regressions."""
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

from development_storage import admit
from generate_api_reference import ROOT, digest, identity, reference, valid_generation


class ReferenceTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.admission = admit(ROOT, report_bytes=0, scratch_bytes=65536, world_bytes=0)

    def setUp(self):
        # Tiny synthetic inputs only, removed by TemporaryDirectory after exit.
        self.temp = tempfile.TemporaryDirectory(prefix='api_reference_test_', dir=ROOT / '.build')
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.package = self.root / 'addons/test_package'
        self.package.mkdir(parents=True)
        (self.package / 'module.json').write_text('{"schema":2,"api":2,"id":"test"}')
        (self.root / 'tools').mkdir()
        for name in ('generate_api_reference.py', 'generate_api_reference.gd'):
            (self.root / 'tools' / name).write_text('# synthetic identity input')

    def test_add_change_remove_source_automatically_changes_identity(self):
        original = identity(self.root)[0]
        script = self.package / 'new_api.gd'
        script.write_text('extends RefCounted\nfunc sail(): pass\n')
        added, _, request = identity(self.root)
        self.assertNotEqual(original, added)
        self.assertIn('res://addons/test_package/new_api.gd', request['scripts'])
        script.write_text('extends RefCounted\nfunc dock(): pass\n')
        changed = identity(self.root)[0]
        self.assertNotEqual(added, changed)
        script.unlink()
        self.assertEqual(original, identity(self.root)[0])

    def test_missing_stale_and_tampered_outputs_rejected(self):
        folder = self.root / 'output'; folder.mkdir()
        key, inputs, _ = identity(self.root)
        self.assertFalse(valid_generation(folder, key, inputs))
        for name in ('api.json', 'reference.md'): (folder / name).write_text('derived output')
        receipt = {'status': 'Ready', 'identity': key, 'inputs': inputs,
                   'outputs': {name: digest(folder / name) for name in ('api.json', 'reference.md')}}
        (folder / 'receipt.json').write_text(json.dumps(receipt))
        self.assertTrue(valid_generation(folder, key, inputs))
        self.assertFalse(valid_generation(folder, 'wrong build', inputs))
        self.assertFalse(valid_generation(folder, key, {'sources': {}}))
        (folder / 'reference.md').write_text('manual edits are not canonical')
        self.assertFalse(valid_generation(folder, key, inputs))

    def test_reference_uses_same_model_as_machine_output(self):
        model = {'types': {'3': 'float'}, 'native': [], 'headers': [], 'scripts': [{
            'path': 'boats.gd', 'base': 'RefCounted', 'methods': [{'name': 'sail',
            'args': [{'name': 'speed', 'type': 3}], 'return': {'type': 3}, 'stability': 'public'}],
            'properties': [], 'signals': [{'name': 'docked'}], 'constants': {'CAPACITY': 17}, 'comments': []}]}
        text = reference(model)
        self.assertIn('sail(speed: float) -> float', text)
        self.assertIn('docked', text)
        self.assertIn('CAPACITY = 17', text)
        model['scripts'][0]['methods'][0]['name'] = 'navigate'
        self.assertNotIn('sail(', reference(model))
        self.assertIn('navigate(', reference(model))

    def test_normal_source_launch_prepares_reference_before_engine_launch(self):
        import run
        calls = []
        index = self.root / 'startup_index.json'
        def launch(command):
            calls.append(command[command.index('--script') + 1] if '--script' in command else 'game')
            return 0

        with patch('generate_api_reference.ensure', side_effect=lambda engine: calls.append('reference')), \
                patch('build_startup_index.TARGET', index), \
                patch('build_startup_index.build', return_value='{}\n'), \
                patch.object(run.godot_process, 'call', side_effect=launch), \
                patch.object(run.subprocess, 'call', side_effect=launch):
            self.assertEqual(run.main(['--godot', 'synthetic-engine.exe']), 0)
        self.assertEqual(index.read_text(encoding='utf-8'), '{}\n')
        self.assertEqual(calls, ['reference', 'res://tools/ensure_render_bake.gd',
                                 'res://tools/ensure_item_icons.gd', 'game'])


    def test_bound_scene_automatically_adds_actual_legacy_domain_definitions(self):
        host = self.root / 'demo/world.gd'; host.parent.mkdir()
        domain = self.root / 'addons/legacy/domain.gd'; domain.parent.mkdir()
        domain.write_text('extends RefCounted\nfunc place(): pass\n')
        host.write_text('extends Node\nvar domain=preload("res://addons/legacy/domain.gd").new()\nfunc _ready(): context.bind_scene(self)\n')
        key, _, request = identity(self.root)
        self.assertIn('res://demo/world.gd', request['scripts'])
        self.assertIn('res://addons/legacy/domain.gd', request['scripts'])
        domain.write_text('extends RefCounted\nfunc place(): pass\nfunc erase(): pass\n')
        self.assertNotEqual(key, identity(self.root)[0])
        host.write_text('extends Node\n')
        self.assertNotIn('res://addons/legacy/domain.gd', identity(self.root)[2]['scripts'])

    def test_local_scene_and_script_dependencies_are_identity_bound_without_member_lists(self):
        script = self.package / 'entry.gd'; script.write_text('extends RefCounted\nfunc show(): return load("ui/panel.tscn")\n')
        scene = self.package / 'ui/panel.tscn'; scene.parent.mkdir()
        scene.write_text('[gd_scene format=3]\n[ext_resource type="Script" path="panel.gd" id="1"]\n')
        helper = scene.parent / 'panel.gd'; helper.write_text('extends Control\nfunc open(): pass\n')
        key, inputs, request = identity(self.root)
        self.assertIn('res://addons/test_package/ui/panel.gd', request['scripts'])
        self.assertIn('addons/test_package/ui/panel.tscn', inputs['sources'])
        helper.write_text('extends Control\nfunc open(): pass\nfunc close(): pass\n')
        self.assertNotEqual(key, identity(self.root)[0])

    def test_lazy_resource_cycle_terminates_and_external_paths_cannot_expand_reference_scope(self):
        script = self.package / 'entry.gd'
        script.write_text('extends RefCounted\nfunc show(): return load("panel.tscn")\n# "res://../outside.gd"\n')
        scene = self.package / 'panel.tscn'; scene.write_text('[gd_scene format=3]\n[ext_resource type="Script" path="entry.gd" id="1"]\n')
        _, inputs, request = identity(self.root)
        self.assertEqual(request['scripts'].count('res://addons/test_package/entry.gd'), 1)
        self.assertFalse(any('outside' in name for name in inputs['sources']))


if __name__ == '__main__':
    unittest.main()
