# SPDX-License-Identifier: 0BSD
"""Negative controls: a single hitch or invalid capture must never pass."""
import unittest
import tempfile
import io
import sys
from contextlib import redirect_stderr
from pathlib import Path
from unittest.mock import patch
from analyze_walking_performance import analyze


class WalkingGateTests(unittest.TestCase):
    def test_identity_follows_harness_dependencies_and_ignores_unloaded_checks(self):
        import run_walking_lab
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder);(root/'tests').mkdir();(root/'addons').mkdir()
            (root/'tests/walking_performance.gd').write_text('extends "res://tests/helper.gd"')
            (root/'tests/helper.gd').write_text('extends SceneTree')
            (root/'tests/unrelated.gd').write_text('extends SceneTree')
            (root/'addons/game.gd').write_text('extends Node')
            paths = b'tests/walking_performance.gd\0tests/helper.gd\0tests/unrelated.gd\0addons/game.gd\0'
            with patch.object(run_walking_lab,'ROOT',root), patch.object(run_walking_lab.subprocess,'check_output',return_value=paths):
                baseline = run_walking_lab.identity()
                (root/'tests/unrelated.gd').write_text('changed unloaded check')
                self.assertEqual(baseline,run_walking_lab.identity())
                (root/'tests/helper.gd').write_text('changed loaded helper')
                self.assertNotEqual(baseline,run_walking_lab.identity())
                baseline = run_walking_lab.identity()
                (root/'addons/game.gd').write_text('changed game code')
                self.assertNotEqual(baseline,run_walking_lab.identity())
                (root/'addons/game.gd').write_text('load("res://tests/" + name)')
                self.assertIn('tests/unrelated.gd',run_walking_lab.identity())
                (root/'addons/game.gd').write_text('@tool\nextends EditorPlugin\nvar helper=load("res://tests/"+name)')
                self.assertNotIn('tests/unrelated.gd',run_walking_lab.identity())

    def test_stack_sampler_refuses_unbounded_route_or_isolated_process(self):
        import run_walking_lab
        for args in [[], ['--visible-render','--seconds','60'], ['--visible-render','--look-around']]:
            with patch.object(sys, 'argv', ['run_walking_lab.py','--stack-sample',*args]), redirect_stderr(io.StringIO()):
                with self.assertRaises(SystemExit) as result:
                    run_walking_lab.main()
            self.assertEqual(result.exception.code, 2)

    def test_quiet_profile_requires_explicit_render_diagnostics(self):
        import run_walking_lab
        with patch.object(sys, 'argv', ['run_walking_lab.py', '--quiet-render-profile']), redirect_stderr(io.StringIO()):
            with self.assertRaises(SystemExit) as result:
                run_walking_lab.main()
        self.assertEqual(result.exception.code, 2)

    def test_runtime_identity_includes_uncommitted_binary_resources(self):
        import run_walking_lab
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            (root/'actor.res').write_bytes(b'new render bake')
            with patch.object(run_walking_lab, 'ROOT', root), patch.object(run_walking_lab.subprocess, 'check_output', return_value=b'actor.res\0'):
                before = run_walking_lab.identity()
                (root/'actor.res').write_bytes(b'changed render bake')
                self.assertNotEqual(before, run_walking_lab.identity())
                self.assertIn('actor.res', before)

    def test_identity_excludes_unreferenced_authoring_but_follows_loaded_inputs(self):
        import run_walking_lab
        with tempfile.TemporaryDirectory() as folder:
            root=Path(folder)
            for name in ['addons','authoring','tests','docs']:(root/name).mkdir()
            (root/'addons/game.gd').write_text('extends Node')
            (root/'addons/catalog.json').write_text('{"version":1}')
            (root/'authoring/shape.tres').write_text('source mesh')
            (root/'authoring/other.tres').write_text('other source')
            (root/'docs/status.json').write_text('{"draft":1}')
            (root/'tests/walking_performance.gd').write_text('extends SceneTree')
            paths=b'addons/game.gd\0addons/catalog.json\0authoring/shape.tres\0authoring/other.tres\0docs/status.json\0tests/walking_performance.gd\0'
            with patch.object(run_walking_lab,'ROOT',root),patch.object(run_walking_lab.subprocess,'check_output',return_value=paths):
                before=run_walking_lab.identity()
                self.assertNotIn('authoring/shape.tres',before)
                self.assertNotIn('docs/status.json',before)
                (root/'authoring/shape.tres').write_text('changed unused source')
                self.assertEqual(before,run_walking_lab.identity())
                (root/'addons/catalog.json').write_text('{"version":2}')
                self.assertNotEqual(before,run_walking_lab.identity())
                (root/'addons/game.gd').write_text('const MESH=preload("res://authoring/shape.tres")')
                self.assertIn('authoring/shape.tres',run_walking_lab.identity())
                self.assertNotIn('authoring/other.tres',run_walking_lab.identity())
                (root/'addons/game.gd').write_text('var folder=DirAccess.open("res://authoring/")')
                self.assertIn('authoring/other.tres',run_walking_lab.identity())

    def fixture(self):
        columns = ['frame','end_us','frame_ms','phase','invalid','cap','vsync','recorder_us']
        rows = [[n, (n+1)*10000, 10, 0, 0, 0, 0, 8] for n in range(3000)]
        meta = dict(columns=columns, frames=len(rows), failures=[], overflow=False,
                    pacing='uncapped', diagnostic=False, requested_seconds=30,
                    presentation=dict(viewport=[1920,1080], render_scale=1, headless=False),
                    travelled_m=100, phases=[dict(id=0, label='walk', first=0, end=len(rows))])
        return meta, rows

    def test_missing_or_contended_runtime_slot_cannot_qualify_new_capture(self):
        import hashlib,json,struct,zlib
        from analyze_walking_performance import read_run
        with tempfile.TemporaryDirectory() as folder:
            root=Path(folder);meta,rows=self.fixture()
            raw=b''.join(struct.pack('<'+'d'*len(row),*row) for row in rows)
            meta.update(schema=1,raw_bytes=len(raw),sha256=hashlib.sha256(raw).hexdigest())
            (root/'walking.json').write_text(json.dumps(meta))
            (root/'walking.frames.zlib').write_bytes(zlib.compress(raw))
            for slot,expected in [({},False),({'exclusive':True,'qualified':False},False),({'exclusive':True,'qualified':True},True)]:
                receipt=dict(source_unchanged=True,runtime_isolation_required=True,result=dict(passed=True,runtime_slot=slot),jobs_after={'ProcessId':999})
                (root/'run.json').write_text(json.dumps(receipt))
                self.assertEqual(analyze(*read_run(root))['capacity_qualification_pass'],expected)

    def test_clean_route(self):
        self.assertTrue(analyze(*self.fixture())['capacity_qualification_pass'])

    def test_one_hitch_is_critical_even_with_excellent_p99(self):
        meta, rows = self.fixture()
        rows[-1][2] = 50;rows[-1][1] += 40000
        result = analyze(meta, rows)
        self.assertTrue(result['valid'])
        self.assertEqual(result['critical_frames'], 1)
        self.assertEqual(result['cadence_ms']['p99'], 10)
        self.assertFalse(result['capacity_qualification_pass'])

    def test_61_budget_and_headroom_are_stricter_than_60(self):
        for value in (14, 16.5):
            meta, rows = self.fixture()
            rows[-1][2] = value;rows[-1][1] += (value-10)*1000
            result = analyze(meta, rows)
            self.assertEqual(result['critical_frames'], 0)
            self.assertFalse(result['capacity_qualification_pass'])
            self.assertEqual(result['route_61fps_pass'], value < 16)

    def test_invalid_or_missing_data_cannot_pass(self):
        for change in ('overflow','death','gap','cap','duration','phase'):
            meta, rows = self.fixture()
            if change == 'overflow':meta['overflow'] = True
            if change == 'death':rows[5][4] = 1
            if change == 'gap':rows[5][0] += 2
            if change == 'cap':rows[5][5] = 60
            if change == 'duration':meta['requested_seconds'] = 60
            if change == 'phase':meta['phases'][0]['end'] -= 1
            result = analyze(meta, rows)
            self.assertFalse(result['valid'], change)
            self.assertFalse(result['capacity_qualification_pass'], change)

    def test_nan_is_rejected(self):
        meta, rows = self.fixture();rows[3][2] = float('nan')
        with self.assertRaises(ValueError):analyze(meta, rows)

    def test_resolution_and_clock_corruption_are_rejected(self):
        meta, rows = self.fixture();meta['presentation']['render_scale'] = .5
        self.assertFalse(analyze(meta, rows)['valid'])
        meta, rows = self.fixture();rows[100][1] += 1000
        self.assertFalse(analyze(meta, rows)['valid'])

    def test_diagnostics_cannot_qualify_capacity(self):
        meta, rows = self.fixture();meta['diagnostic'] = True
        self.assertFalse(analyze(meta, rows)['capacity_qualification_pass'])

    def test_gameplay_pacing_is_valid_but_never_capacity_evidence(self):
        meta, rows = self.fixture();meta['pacing'] = 'gameplay'
        for row in rows:row[5] = 60;row[6] = 1
        result = analyze(meta, rows)
        self.assertTrue(result['valid'])
        self.assertFalse(result['capacity_qualification_pass'])
        rows[10][6] = 0
        self.assertFalse(analyze(meta, rows)['valid'])

    def test_unknown_pacing_cannot_be_accepted_as_61_cap(self):
        meta, rows = self.fixture();meta['pacing'] = 'typo'
        for row in rows:row[5] = 61
        self.assertFalse(analyze(meta, rows)['valid'])

    def test_completed_renderer_markers_match_absolute_draw_interval(self):
        meta, rows = self.fixture()
        meta['diagnostic'] = True
        meta['columns'].append('draw_ms')
        for row in rows:row.append(4)
        meta['start_ticks_us'] = 1000000
        meta['render_marker_frames'] = [dict(available=True, observed_process_frame=12,
            device_frame=7, begin_cpu_us=1106500, end_cpu_us=1109500,
            largest_cpu_gaps=[dict(begin_cpu_us=1106500,cpu_us=3000,after='Scene',before='Sky'),
                              dict(begin_cpu_us=1105000,cpu_us=2000,after='Outside',before='Scene')])]
        result = analyze(meta, rows)
        marker = result['render_markers']
        self.assertEqual(marker['unmatched_gaps'], 1)
        self.assertEqual(len(marker['largest_cpu_gaps']), 1)
        self.assertEqual(marker['largest_cpu_gaps'][0]['frame'], 10)
        self.assertEqual(marker['largest_cpu_gaps'][0]['reported_in_frame'], 12)
        self.assertFalse(result['capacity_qualification_pass'])

    def test_action_capture_cannot_pass_without_actual_actions(self):
        meta, rows = self.fixture();meta['actions_requested'] = True
        self.assertFalse(analyze(meta, rows)['valid'])
        meta['actions'] = dict(mining=dict(contacts=2, published=True, settled=True),
                               explosion=dict(placed=True, shots=2, explosions=1, settled=True))
        self.assertFalse(analyze(meta, rows)['valid'])
        meta['phases'] = [dict(id=i, label=label, first=i*750, end=(i+1)*750)
                          for i, label in enumerate(('mining', 'mining_recovery', 'barrel_fire', 'explosion_recovery'))]
        for n, row in enumerate(rows):row[3] = n//750
        self.assertTrue(analyze(meta, rows)['capacity_qualification_pass'])
        meta['actions']['mining']['settled'] = False
        self.assertFalse(analyze(meta, rows)['valid'])
        meta['actions']['mining']['settled'] = True
        meta['actions']['explosion']['explosions'] = 0
        self.assertFalse(analyze(meta, rows)['valid'])


if __name__ == '__main__':
    unittest.main()
