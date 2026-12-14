# SPDX-License-Identifier: 0BSD
import unittest
from unittest.mock import patch
from pathlib import Path

import analyze_frame_budget as budget


def capture(durations):
    columns = 'frame end_us frame_ms phase before_process_ms process_to_draw_ms draw_ms physics_callbacks_ms process_callbacks_ms after_process_ms physics_steps'.split()
    meta = dict(columns=columns, diagnostic=True,
                phases=[dict(label='turn',first=0,end=len(durations))])
    end = 0
    rows = []
    for i, dt in enumerate(durations):
        end += dt
        rows.append([100+i, end, dt/1000, 0, 4, 2, (dt-6000)/1000, 3, 1.5, 0.5, 1])
    return meta, rows


class TestBudget(unittest.TestCase):
    def test_exact_threshold_and_bursts(self):
        meta, rows = capture([16393,16394,16394,16393,20000])
        rows[2][-1] = 2
        q = budget.account(meta, rows)
        self.assertEqual(q['route']['late'], 3)
        self.assertAlmostEqual(q['route']['excess_ms'], 52.788-3000/61)
        self.assertEqual(q['bursts'], dict(episodes=2, isolated=1, longest=2, first_frame=101,last_frame=102))
        self.assertEqual(q['multiple_after_late'], 1)
        self.assertEqual(q['sequence']['first_late']['frames'], 2)
        self.assertEqual(q['sequence']['continuing_late']['frames'], 1)
        self.assertEqual(q['sequence']['in_budget']['frames'], 2)
        self.assertEqual(q['worst_frames_us'][0]['frame'], 104)
        self.assertEqual(q['physics_steps']['multiple']['late'], 1)
        self.assertIsNone(q['slowest_60'])
        self.assertEqual(q['phases'][0]['summary'], q['route'])

    def test_disjoint_intervals_and_independent_bounds(self):
        meta, rows = capture([17000,23000,23000,35000])
        rows[2][4:7] = [16,2,5]
        rows[3][4:7] = [16,2,17]
        q = budget.account(meta, rows)['route']
        self.assertEqual(q['already_over'], dict(draw=1, outside_draw=1, both=1, combined=1))
        self.assertAlmostEqual(sum(x['mean'] for x in q['stages_ms'].values()), q['mean_ms'])
        self.assertEqual(q['stages_ms']['physics_callbacks']['mean'], 3)
        self.assertEqual(q['stages_ms']['before_other']['mean'], 7)

    def test_non_profiled_never_invents_physics(self):
        meta, rows = capture([10000]+[16000]*61)
        meta['diagnostic'] = False
        for row in rows:
            row[7:] = [0]*4
        q = budget.account(meta, rows)
        self.assertNotIn('physics_steps', q)
        self.assertEqual(q['slowest_60']['first'], 101)
        self.assertEqual(q['slowest_60']['last'], 160)
        self.assertEqual(q['route']['over_reserve'], 61)
        self.assertEqual(q['bursts']['longest'], 0)
        self.assertIsNone(q['route']['stages_ms']['draw']['late_mean'])

    def test_invalid_breakdown_fails_closed(self):
        for index, value in [(6,10.01),(7,5),(8,1),(9,-1),(10,0),(10,1.5)]:
            with self.subTest(index=index):
                meta, rows = capture([16000])
                rows[0][index] = value
                with self.assertRaises(ValueError):
                    budget.account(meta, rows)

    def test_owner_samples_exclude_unmeasured_frames(self):
        meta, rows = capture([15000,19000])
        meta['worst_frame_details'] = [dict(frame=101, process_callbacks=dict(categories_us={'root':510}))]
        q = budget.account(meta, rows)
        self.assertEqual(q['callback_samples']['process_callbacks'], dict(sampled_frames=1,mean_ms={'root':.51}))
        meta['worst_frame_details'][0]['frame'] = 9999
        with self.assertRaises(ValueError):
            budget.account(meta, rows)

    def test_preserves_existing_gate(self):
        with patch.object(budget,'read_run',return_value=capture([15000])), \
             patch.object(budget,'analyze',return_value={'valid':False,'errors':['gap']}):
            with self.assertRaisesRegex(ValueError, 'gap'):
                budget.report(Path('test'))

    def test_no_silent_phase_replacement(self):
        meta, rows = capture([14000,19000])
        meta['phases'] = [dict(label='turn',first=i,end=i+1) for i in range(2)]
        phases = budget.account(meta, rows)['phases']
        self.assertEqual([p['summary']['late'] for p in phases], [0,1])

    def test_motion_uses_measured_positions_and_excludes_first_frame(self):
        meta, rows = capture([19000,14000,18000,18000])
        meta['columns'].extend(['x','z'])
        for row, point in zip(rows, [[0,0],[.0005,0],[.0005,.001],[1,.001]]):
            row.extend(point)
        q = budget.account(meta, rows)['xz_displacement']
        self.assertEqual(q['no_predecessor'], 1)
        self.assertEqual(q['unchanged']['frames'], 1)
        self.assertEqual(q['moved']['late'], 2)

    def test_first_frame_has_no_known_predecessor(self):
        meta, rows = capture([19000,14000,19000])
        rows[0][-1] = rows[2][-1] = 2
        result = budget.account(meta, rows)
        self.assertEqual(result['physics_steps']['multiple']['frames'], 2)
        self.assertEqual(result['multiple_with_predecessor'], 1)
        self.assertEqual(result['multiple_after_late'], 0)
        self.assertEqual(result['bursts']['isolated'], 2)
