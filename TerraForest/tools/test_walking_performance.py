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
    def test_mask_publications_overlap_and_clip_at_last_draw(self):
        from analyze_walking_performance import canopy_publications
        rows = [[10, 4], [19, 9], [17, 7], [12, 6], [11, 5], [21, 14]]
        index = dict(frame_ms=0, draw_ms=1)
        events = [[1, 7, 0, 0], [2, 8, 0, 16], [5, 9, 0, 0]]
        result = canopy_publications(events, rows, index)
        self.assertEqual(result['publications'], 3)
        self.assertEqual(result['update_and_next']['frames'], 4)
        self.assertEqual(result['update_and_next']['over_61fps_budget'], 3)
        self.assertEqual(result['update_and_next']['draw_ms']['max'], 14)
        self.assertEqual(result['other']['frames'], 2)
        self.assertIsNone(canopy_publications([], rows, index)['update_and_next']['draw_ms'])
        for bad in ([[-1]], [[6]], [[1], [1]], [[2], [1]]):
            with self.assertRaises(ValueError):
                canopy_publications(bad, rows, index)

    def test_mask_and_crossing_partitions_explain_every_frame_once(self):
        from analyze_walking_performance import canopy_publications
        index = dict(x=0, z=1, end_us=2, frame_ms=3, draw_ms=4)
        # A mask spans the crossing. Another publication follows the
        # 100 ms window, and the final one has no successor.
        rows = [[1, 0, 10000, 10, 4], [1, 0, 21000, 11, 5], [33, 0, 38000, 17, 8],
                [33, 0, 118000, 80, 5], [33, 0, 138000, 20, 6], [33, 0, 152000, 14, 7]]
        events = [[1, 50], [4, 51], [5, 52]]
        groups = canopy_publications(events, rows, index)['by_crossing']
        self.assertEqual({k: v['frames'] for k, v in groups.items()},
                         dict(neither=1, mask_only=3, crossing_only=1, both=1))
        self.assertEqual(groups['both']['over_61fps'], 1)
        self.assertEqual(groups['mask_only']['median_draw_ms'], 6)
        self.assertEqual(groups['mask_only']['over_reserve'], 2)
        self.assertEqual(sum(v['over_61fps'] for v in groups.values()), 3)
        self.assertEqual(sum(v['excess_10ms'] for v in groups.values()), 92)
        self.assertNotIn('by_crossing', canopy_publications(events, rows, index, overflow=1))
        for incomplete in ([[1], [4]], [[1, 50], [4, 52]], [[1, 50], [4, 50]]):
            self.assertNotIn('by_crossing', canopy_publications(incomplete, rows, index))
        with self.assertRaises(ValueError):
            canopy_publications([[]], rows, index)
        with self.assertRaises(ValueError):
            canopy_publications(events, rows, index, -1)
        empty = canopy_publications([], rows, index)['by_crossing']
        self.assertEqual(empty['crossing_only']['frames'], 2)
        self.assertIsNone(empty['both']['median_draw_ms'])

    def test_crossings_include_boundary_and_restart_without_double_counting(self):
        from analyze_walking_performance import cell_crossings
        index = dict(x=0,z=1,end_us=2,frame_ms=3)
        rows = [[-0.1,31,10000,10],[0,32,30000,20],[1,33,50000,20],
                [-0.1,31,70000,20],[-1,31,169999,99.999],[-2,31,170000,.001]]
        c = cell_crossings(rows,index)
        self.assertEqual((c['crossings'],c['crossings_with_miss']), (2,2))
        self.assertEqual((c['inside']['frames'], c['inside']['late']), (4,4))
        self.assertEqual((c['outside']['frames'],c['outside']['late']), (2,0))
        self.assertEqual([x['frames'] for x in c['frames_since_crossing'][:4]], [2,2,1,0])
        self.assertEqual(cell_crossings(rows[:1],index)['crossings'],0)
        self.assertIsNone(cell_crossings(rows,{}))

    def test_project_keeps_streamed_occlusion_off(self):
        # Catch both the project default and feature overrides on machines
        # that cannot run the GPU walking lab. The lab checks the live viewport.
        project = (Path(__file__).resolve().parents[1] / 'project.godot').read_text(encoding='utf-8')
        self.assertNotRegex(
            project,
            r'(?m)^\s*(?:rendering/)?occlusion_culling/use_occlusion_culling(?:\.[^=\s]+)?\s*=\s*(?:true|1)\b',
            'Streamed occluders caused scene-wide rebuilds during travel. See docs/WORLD_RENDERING_CONTRACT.md.')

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

    def test_settlement_turn_requires_saved_sprint_and_its_own_route(self):
        import run_walking_lab
        valid = ['--start', 'saved', '--sprint-jump']
        for args in [[], ['--start', 'saved'], ['--sprint-jump'], valid+['--actions'],
                     valid+['--look-around'], valid+['--model-owner-control'], valid+['--stack-sample']]:
            with self.subTest(args=args), redirect_stderr(io.StringIO()):
                with self.assertRaises(SystemExit) as result:
                    run_walking_lab.main(['--settlement-turn', *args])
                self.assertEqual(result.exception.code, 2)

    def test_sweep_and_shadow_flags_need_the_matching_route_and_probe(self):
        import run_walking_lab
        route = ['--start', 'saved', '--sprint-jump', '--seconds', '30']
        for flags in (['--turn-sweeps'], ['--turn-sweeps', *route, '--seconds', '60'],
                      ['--shadow-owners', *route, '--settlement-turn'],
                      ['--shadow-owners', *route, '--render-gpu-stages', '--quiet-render-profile']):
            with self.subTest(flags=flags), redirect_stderr(io.StringIO()):
                with patch.object(run_walking_lab, '_run') as launch, self.assertRaises(SystemExit) as result:
                    run_walking_lab.main(flags)
                self.assertEqual(result.exception.code, 2)
                launch.assert_not_called()

    def test_rolling_window_counts_last_frame_and_respects_phase_boundaries(self):
        from analyze_walking_performance import slowest_60
        index = dict(frame=0, end_us=1, draw_calls=2, x=3, frame_ms=4)
        rows = [[100+i, 10_000*(i+1), -1, -3, 10] for i in range(61)]
        self.assertIsNone(slowest_60(rows[:59], index))
        self.assertEqual(slowest_60(rows, index)['first_frame'], 100)
        rows[-1][1] += 150_000
        rows[-1][4] += 150
        self.assertEqual(slowest_60(rows, index), dict(first_frame=101, last_frame=160, fps=80, mean={'x':-3}))
        meta, rows = self.sprint_fixture()
        report = analyze(meta, rows)
        self.assertEqual(report['slowest_60']['first_frame'], 0)
        self.assertEqual(report['phases']['retreat_2']['slowest_60']['first_frame'], 1000)
        self.assertEqual(report['phases']['retreat_2']['slowest_60']['fps'], 100)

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

    def test_throughput_does_not_hide_hitches(self):
        meta, rows = self.fixture()
        targets = analyze(meta, rows)['frame_targets']
        self.assertTrue(targets['throughput_100fps_pass'])
        self.assertTrue(targets['design_10ms_pass'])
        self.assertTrue(targets['stable_61fps_pass'])
        # Same exact 100 FPS average, with two adjacent 61 FPS misses.
        for i, t in enumerate([17, 17, 3, 3]):
            rows[i][2] = t
            rows[i][1] = sum(r[2] for r in rows[:i+1]) * 1000
        result = analyze(meta, rows)
        t = result['frame_targets']
        self.assertTrue(result['valid'])
        self.assertTrue(t['throughput_100fps_pass'])
        self.assertFalse(t['stable_61fps_pass'])
        self.assertFalse(t['design_10ms_pass'])
        self.assertEqual(t['over_61fps'], dict(count=2, longest_run=2))
        self.assertEqual(result['phases']['walk']['over_100fps_budget'], 2)

    def test_design_reserve_and_floor_have_independent_boundaries(self):
        for us, expected in [(10000, (True, True, True)), (10001, (False, True, True)),
                             (13114, (False, True, True)), (13115, (False, False, True)),
                             (16393, (False, False, True)), (16394, (False, False, False))]:
            meta, rows = self.fixture()
            rows[-1][2] = us / 1000
            rows[-1][1] += us - 10000
            result = analyze(meta, rows)
            targets = result['frame_targets']
            self.assertEqual((targets['design_10ms_pass'], targets['reserve_pass'],
                              targets['stable_61fps_pass']), expected, us)
            self.assertEqual(targets['reserve_pass'], result['capacity_qualification_pass'])

    def test_targets_do_not_qualify_diagnostic_capped_or_invalid_runs(self):
        for mode in ('diagnostic', 'cap61', 'gameplay', 'overflow'):
            meta, rows = self.fixture()
            if mode in ('diagnostic', 'overflow'):
                meta[mode] = True
            else:
                meta['pacing'] = mode
                for row in rows:
                    row[5:7] = [61, 0] if mode == 'cap61' else [60, 1]
            t = analyze(meta, rows)['frame_targets']
            self.assertFalse(t['eligible'], mode)
            self.assertFalse(any(value for key, value in t.items() if key.endswith('_pass')), mode)

    def test_reducing_one_side_preserves_the_other_and_never_qualifies_a_run(self):
        from analyze_walking_performance import frame_targets
        index = dict(frame_ms=0, before_process_ms=1, process_to_draw_ms=2, draw_ms=3)
        rows = [[10, 4, 1, 5], [10, 4, 2, 4], [20, 1, 2, 17], [17, 7, 5, 5]]
        target = frame_targets(rows, index, True)
        self.assertEqual(target['one_side_5ms']['before_draw'],
                         dict(over_10ms=1, over_reserve=1, over_61fps=1, mean_ms=12.25))
        self.assertEqual(target['one_side_5ms']['draw'],
                         dict(over_10ms=1, over_reserve=1, over_61fps=1, mean_ms=11.25))
        self.assertEqual(target['over_61fps']['count'], 2)
        self.assertFalse(target['stable_61fps_pass'])
        self.assertNotIn('one_side_5ms', frame_targets(rows, index, False))

    def test_host_allowances_are_disjoint_and_require_all_phase_times(self):
        from analyze_walking_performance import frame_targets
        index = dict(frame_ms=0, before_process_ms=1, process_to_draw_ms=2, draw_ms=3)
        rows = [[10, 4, 1, 5], [10, 4, 2, 4], [10, 3, 1, 6], [18, 8, 1, 9]]
        result = frame_targets(rows, index, True)
        self.assertEqual(result['host_split_5ms'], dict(within_both=1, before_only=1, draw_only=1, both_over=1))
        self.assertEqual(result['within_10ms_over_one_half'], 2)
        self.assertEqual(result['longest_section_over_61fps']['draw_ms'], 1)
        self.assertEqual(result['excluding_process_to_draw'], dict(over_10ms=1, over_61fps=1))
        rows[-1] = [18, 8, 2, 8]
        self.assertEqual(frame_targets(rows, index, True)['longest_section_over_61fps']['tie'], 1)
        rows[-1] = [18, 8.0005, 1.9995, 8]
        self.assertNotIn('host_split_5ms', frame_targets(rows, index, True))
        rows[-1][2] = -1
        self.assertNotIn('host_split_5ms', frame_targets(rows, index, True))

    def test_publication_estimator_cannot_see_the_next_spike(self):
        from analyze_walking_performance import publication_replay
        history = [(4750, 5000)] * 60
        self.assertEqual(publication_replay(history)['decisions'], 0)
        spike = publication_replay(history + [(4750, 5100)])
        self.assertEqual(spike['could_fit'], 0)
        for policy in spike['policies'].values():
            self.assertEqual(policy, dict(granted=1, over_budget=1, new_misses=1))
        # A previous spike blocks the max policy, but p95 still fits exactly.
        more = publication_replay(history + [(4750, 5500), (4750, 5000)])
        self.assertEqual(more['could_fit'], 1)
        self.assertEqual(more['policies']['recent_max']['granted'], 1)
        self.assertEqual(more['policies']['recent_p95'], dict(granted=2, over_budget=1, new_misses=0))

    def test_read_only_target_check_preserves_existing_analysis(self):
        import analyze_walking_performance as gate
        from contextlib import redirect_stdout
        with tempfile.TemporaryDirectory() as folder, redirect_stdout(io.StringIO()):
            analysis = Path(folder) / 'walking_analysis.json'
            analysis.write_text('original')
            meta, rows = self.fixture()
            with patch.object(sys, 'argv', ['analyze', '--targets', folder]), \
                    patch.object(gate, 'read_run', return_value=(meta, rows)):
                self.assertEqual(gate.main(), 0)
                rows[-1][2] += .001
                rows[-1][1] += 1
                self.assertEqual(gate.main(), 2)
                meta['diagnostic'] = True
                self.assertEqual(gate.main(), 1)
            self.assertEqual(analysis.read_text(), 'original')

    def sprint_fixture(self):
        meta, rows = self.fixture()
        meta.update(sprint_jump=True, jump_presses=6, phases=[])
        meta['columns'].extend(['x', 'y', 'z', 'yaw', 'grounded', 'speed'])
        for leg in range(6):
            first = leg * 500
            label = ('retreat_' if leg % 2 == 0 else 'approach_') + str(leg // 2 + 1)
            meta['phases'].append(dict(id=leg, label=label, first=first, end=first+500))
            for n, row in enumerate(rows[first:first+500]):
                row[3] = leg
                airborne = 10 < n < 60
                row.extend([0, int(airborne), (500-n if leg % 2 else n)*.09, 0, int(not airborne), 9])
        return meta, rows

    def test_sprint_route_requires_real_travel_and_landed_jumps(self):
        meta, rows = self.sprint_fixture()
        self.assertTrue(analyze(meta, rows)['valid'])
        for field, value in [('grounded', 1), ('speed', 5.5), ('z', 0)]:
            changed = [r.copy() for r in rows]
            for r in changed:
                r[meta['columns'].index(field)] = value
            self.assertFalse(analyze(meta, changed)['valid'])

    def turn_fixture(self, sweeps=False):
        import math
        meta, rows = self.sprint_fixture()
        meta.update(settlement_turn=True, route_start='saved', requested_seconds=62 if sweeps else 38,
                    turn_sweeps=sweeps)
        self.assertFalse(analyze(meta, rows)['valid'])
        phases = [(6, 'settlement_return', 200), (7, 'settlement_turn', 800)]
        if sweeps:
            phases.extend([(8, 'turn_reverse', 800), (9, 'turn_repeat', 800), (10, 'turn_reverse_repeat', 800)])
        for i, label, count in phases:
            first = len(rows)
            for n in range(count):
                j = len(rows)
                z, yaw = (n*.05, 0) if i == 6 else (10, math.tau*n/count)
                if i in (8, 10):
                    yaw = math.tau - yaw
                rows.append([j, (j+1)*10000, 10, i, 0, 0, 0, 8, 0, 0, z, yaw, 1, 5])
            meta['phases'].append(dict(id=i, label=label, first=first, end=len(rows)))
        meta['frames'] = len(rows)
        return meta, rows

    def test_settlement_turn_checks_travel_duration_and_angle(self):
        import math
        meta, rows = self.turn_fixture()
        self.assertTrue(analyze(meta, rows)['valid'])
        for field in ('z', 'yaw'):
            changed = [r.copy() for r in rows]
            for row in changed[3000:]:
                row[meta['columns'].index(field)] = 0
            self.assertFalse(analyze(meta, changed)['valid'])
        rows = rows[:-20]
        meta['frames'] = meta['phases'][-1]['end'] = len(rows)
        rows[-1][meta['columns'].index('yaw')] = math.tau
        self.assertIn('Incomplete settlement turn', analyze(meta, rows)['errors'])

    def test_turn_sweeps_require_same_spot_and_alternating_full_turns(self):
        meta, rows = self.turn_fixture(True)
        self.assertTrue(analyze(meta, rows)['valid'])
        for key in ('x', 'z', 'yaw'):
            changed = [r.copy() for r in rows]
            changed[4300][meta['columns'].index(key)] += .2
            self.assertFalse(analyze(meta, changed)['valid'])
        yaw = meta['columns'].index('yaw')
        for row, ref in zip(rows[4000:4800], rows[3200:4000]):
            row[yaw] = ref[yaw]
        self.assertFalse(analyze(meta, rows)['valid'])
        meta, rows = self.turn_fixture(True)
        meta['phases'].pop()
        self.assertFalse(analyze(meta, rows)['valid'])

    def test_shadow_controls_require_restoration_and_do_not_time_absent_passes(self):
        from analyze_walking_performance import frozen_shadow_cost
        columns = ['device', 'gpu_ns', 'omni_ns', 'sun_spot_ns', 'opaque_ns', 'draws', 'primitives']
        windows = [dict(owner=name, pixels=dict(max=0),
                        samples=[[24*i+n, 9000000, -1 if i == 1 else 1200000, 90000, 3000000, 120, 4000]
                                 for n in range(24)]) for i, name in enumerate(('full', 'grass', 'full'))]
        trace = dict(columns=columns, windows=windows)
        first, control, last = frozen_shadow_cost(trace)
        self.assertTrue(control['restored'])
        self.assertEqual(first['omni_ms']['median'], 1.2)
        self.assertIsNone(control['omni_ms'])
        windows[2]['pixels']['max'] = 1
        self.assertFalse(frozen_shadow_cost(trace)[1]['restored'])
        windows[2]['pixels']['max'] = 0
        windows[2]['samples'][0][-1] += 1
        self.assertFalse(frozen_shadow_cost(trace)[1]['restored'])
        windows[2]['samples'][0][0] -= 1
        with self.assertRaises(ValueError):
            frozen_shadow_cost(trace)

    def test_turn_markers_use_original_draw_and_count_missing_frames(self):
        from analyze_walking_performance import turn_render_matches
        index = dict(frame=0, end_us=1, draw_ms=2, frame_ms=3, yaw=4)
        rows = [[9, 10000, 8, 10, 0], [10, 42000, 30, 32, -1], [11, 53000, 9, 11, 0]]
        first = [9, 101, -1, False, 0, 0, 3000, 10000, 7000000]
        peak = [10, 102, 23500, True, 4, 600, 14000, 42000, 8200000]
        trace = dict(columns=['frame','device','split_gap_us','next_light','lights','light_us',
                              'begin_us','end_us','gpu_ns'], rows=[peak, first], overflow=0)
        meta = dict(diagnostic=True, turn_sweeps=True, start_ticks_us=1000, turn_markers=trace,
                    phases=[{}]*7 + [dict(label='turn', first=0, end=3)])
        result = turn_render_matches(meta, rows, index)
        turn = result['phases']['turn']
        self.assertEqual((result['matched'], result['unmatched'], turn['split_to_light']), (2,1,1))
        self.assertEqual((turn['split_over_2ms'], turn['peak_split']['after_ms']), (1, 1))
        self.assertEqual(turn['peak_split']['gpu_ms'], 8.2)
        for field, value in [(0,9), (1,101), (2,28001), (3,1), (4,0), (5,-1),
                             (6,12999), (7,43001), (8,-1)]:
            bad = peak.copy()
            bad[field] = value
            trace['rows'] = [first, bad]
            with self.assertRaises(ValueError):
                turn_render_matches(meta, rows, index)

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

    def test_late_render_matches_preserve_misses_outside_the_longest_draws(self):
        meta, rows = self.fixture()
        meta.update(diagnostic=True, start_ticks_us=1000000)
        meta['columns'].append('draw_ms')
        for row in rows:
            row.append(4)
        for row in rows[-2:]:
            row[2] = 20
            row[1] = rows[row[0]-1][1] + 20000
        columns = ['process_frame','device_frame','begin_cpu_us','end_cpu_us',
                   'gpu_span_ns','largest_cpu_gap_us','after','before']
        late = [2998, 820, 30996500, 30999500, 7400000, 1100, 'Scene', 'Sky']
        meta['late_render_matches'] = dict(columns=columns, rows=[late], overflow=1)
        result = analyze(meta, rows)
        self.assertTrue(result['valid'])
        self.assertFalse(result['capacity_qualification_pass'])
        timing = result['late_render_matches']
        self.assertEqual((timing['matched'], timing['unmatched'], timing['overflow']), (1, 1, 1))
        self.assertEqual(timing['gpu_span_ms']['max'], 7.4)
        self.assertEqual(timing['cpu_draw_ms']['before']['max'], .5)
        self.assertEqual(timing['cpu_draw_ms']['inside']['max'], 3)
        self.assertEqual(timing['cpu_draw_ms']['after']['max'], .5)
        self.assertEqual(timing['gpu_over_budget'], 0)
        self.assertEqual(result['over_61fps_budget'], 2)
        second = [2999, 821, 31016500, 31019500, 17000000, 2200, 'Scene', 'Sky']
        meta['late_render_matches'].update(rows=[late, second], overflow=0)
        joined = analyze(meta, rows)['late_render_matches']
        self.assertEqual(joined['gpu_over_budget'], 1)
        self.assertEqual(joined['peaks']['gpu_span']['frame'], 2999)
        self.assertEqual(joined['peaks']['cpu_gap']['ms'], 2.2)
        self.assertEqual(joined['peaks']['after_markers']['device_frame'], 820)
        for bad in ([late, late], [late, [2999, 820, *second[2:]]],
                    [[2999, *late[1:]]], [[2998, 820, 30995000, *late[3:]]]):
            with self.subTest(rows=bad), self.assertRaises(ValueError):
                meta['late_render_matches']['rows'] = bad
                analyze(meta, rows)

    def test_late_draw_preserves_time_outside_device_markers(self):
        meta, rows = self.fixture()
        meta.update(diagnostic=True, start_ticks_us=1000000)
        meta['columns'].append('draw_ms')
        for row in rows:
            row.append(4)
        row = rows[-1]
        row[1] = rows[-2][1] + 35000
        row[2], row[-1] = 35, 31
        begin = meta['start_ticks_us'] + row[1] - 31000
        meta['late_render_matches'] = dict(
            columns=['process_frame', 'device_frame', 'begin_cpu_us', 'end_cpu_us',
                     'gpu_span_ns', 'largest_cpu_gap_us', 'after', 'before'],
            rows=[[row[0], 991, begin + 10, begin + 3310, 7400000, 500, 'Scene', 'Sky']],
            overflow=0)
        result = analyze(meta, rows)['late_render_matches']
        self.assertEqual(result['cpu_draw_ms']['after']['max'], 27.69)
        self.assertEqual(result['peaks']['after_markers']['ms'], 27.69)
        self.assertEqual(result['peaks']['after_markers']['gpu_span_ms'], 7.4)
        self.assertEqual(result['cpu_draw_ms']['inside']['max'], 3.3)
        self.assertEqual(result['cpu_draw_ms']['before']['max'], .01)
        self.assertEqual(result['after_over_budget'], 1)
        self.assertEqual(result['gpu_over_budget'], 0)
        self.assertEqual(result['largest_cpu_gap_ms']['max'], .5)
        meta['late_render_matches']['rows'].clear()
        empty = analyze(meta, rows)['late_render_matches']
        self.assertIsNone(empty['cpu_draw_ms']['after'])
        self.assertEqual(empty['peaks'], {})
        self.assertEqual(empty['after_over_budget'], 0)

    def test_late_render_matches_keep_turn_after_512_misses(self):
        from analyze_walking_performance import late_render_matches
        columns = ['process_frame','device_frame','begin_cpu_us','end_cpu_us',
                   'gpu_span_ns','largest_cpu_gap_us','after','before']
        frames = [[n, 20., (n+1)*20000, 10.] for n in range(600)]
        markers = [[n, 5000+n, end-10000, end-1000, 7000000, 500, 'Scene', 'Sky']
                   for n, _, end, _ in frames]
        markers[-1][5:] = [8700, 'Cull', 'Light']
        meta = dict(start_ticks_us=0, diagnostic=True,
                    late_render_matches=dict(columns=columns, rows=markers, overflow=0))
        index = dict(frame=0, frame_ms=1, end_us=2, draw_ms=3)
        report = late_render_matches(meta, frames, index)
        self.assertEqual((report['matched'], report['unmatched']), (600, 0))
        peak = report['peaks']['cpu_gap']
        self.assertEqual((peak['frame'], peak['after'], peak['before'], peak['ms']), (599, 'Cull', 'Light', 8.7))
        meta['late_render_matches']['rows'] = [markers[0]] * 4097
        with self.assertRaisesRegex(ValueError, 'Invalid late render diagnostic'):
            late_render_matches(meta, frames, index)

    def test_draw_work_compares_only_similar_nearby_frames(self):
        from analyze_walking_performance import compare_draw_work
        names = ('frame', 'draw_ms', 'draw_cycles', 'draw_calls', 'primitives')
        index = {name: i for i, name in enumerate(names)}
        rows = [[n, 6, 100, 1000, 100000] for n in range(50)]
        rows[1][1:3] = [25, 106]
        rows[5][1:3] = [11, 176]
        rows[10][1:3] = [9, 125]
        rows[20][1:3] = [40, -1]
        rows[30][3] = 1200
        rows[40][4] = 120000
        result = compare_draw_work(rows, index, {1, 5, 10, 20, 30, 40, 49})
        self.assertEqual((result['comparable'], result['unavailable']), (4, 3))
        self.assertEqual(result['slow_draws'], 3)
        self.assertEqual((result['higher_cycles'], result['similar_cycles'], result['intermediate_cycles']), (1, 1, 1))
        self.assertEqual(result['worst_draw_excess'], dict(frame=1, excess_ms=19, cycle_ratio=1.06))
        self.assertEqual(compare_draw_work(rows, {}, {1})['unavailable'], 1)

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
