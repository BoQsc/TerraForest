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


def tick_capture(counts, bodies=True):
    meta, rows = capture([18000] * len(counts))
    keys = ('sample tick open_us callbacks_us open_probe_us close_probe_us tail_us '
            'host_us actors_us player_us body_us body_ticks residents planning_us '
            'movement_us intent_us guard_us motion_us population_us').split()
    ticks = []
    for sample, count in enumerate(counts):
        rows[sample][-1] = count
        rows[sample][4:7] = [1 + count * 4, 2, 15 - count * 4]
        rows[sample][7] = count * 3
        for i in range(count):
            ticks.append([sample, len(ticks)+20, 1000+i*4000, 3000, 20, 100, 900,
                          1000, 80, 200, 1500 if bodies else 0, int(bodies), 1, 100,
                          500 if bodies else 0, 500 if bodies else 0, 200 if bodies else 0, 180, 90])
    meta.update(actor_body_profile=bodies, tick_trace=dict(columns=keys, rows=ticks, bodies=bodies,
                                                           ticks=len(ticks), overflow=0))
    return meta, rows


class TestBudget(unittest.TestCase):
    def test_tick_breakdown_keeps_all_steps_and_closes_at_the_next_boundary(self):
        meta, rows = tick_capture([0, 1, 2, 3])
        result = budget.account(meta, rows)['tick_work']
        self.assertEqual(result['ticks'], 6)
        self.assertEqual(result['single']['ticks'], 1)
        self.assertEqual(result['single_late']['ticks'], 1)
        self.assertEqual(result['first_of_multiple']['ticks'], 2)
        self.assertEqual(result['catch_up']['ticks'], 3)
        self.assertEqual(result['single']['other_callbacks_us']['mean'], 200)
        self.assertEqual(result['catch_up']['step_wall_us']['mean'], 4000)
        self.assertIsNone(result['fixed_60hz'])
        meta, rows = tick_capture([1], bodies=False)
        single = budget.account(meta, rows)['tick_work']['single']
        self.assertNotIn('movement_us', single)
        self.assertEqual(single['other_callbacks_us']['mean'], 1700)

    def test_tick_allowance_preserves_simulation_rate_and_checks_the_final_window(self):
        meta, rows = tick_capture([1] * 61)
        rows[-1][4] += 1
        rows[-1][6] -= 1
        meta['tick_trace']['rows'][-1][6] += 1000
        result = budget.account(meta, rows)['tick_work']['fixed_60hz']
        self.assertEqual((result['first_tick'], result['last_tick']), (21, 80))
        self.assertEqual(result['worst_60_steps_us'], 241000)
        self.assertAlmostEqual(result['observed_mean_nonstep_us'], 14000 - 1000 / 61)
        self.assertEqual(result['worst_remaining_100fps_us'], 7590)
        self.assertAlmostEqual(result['worst_remaining_61fps_reserve_us'], 559000 / 61)
        self.assertEqual(result['all_steps']['over_3ms'], 61)
        self.assertEqual(result['busiest_steps']['over_4ms'], 1)
        self.assertEqual(result['busiest_steps']['over_5ms'], 0)
        self.assertEqual(result['busiest_steps']['excluding_probes_planning_population_over_4ms'], 1)
        rows[-1][4] -= .7
        rows[-1][6] += .7
        meta['tick_trace']['rows'][-1][6] -= 700
        pressure = budget.account(meta, rows)['tick_work']['fixed_60hz']['busiest_steps']
        self.assertEqual(pressure['over_4ms'], 1)
        self.assertEqual(pressure['excluding_probes_planning_population_over_4ms'], 0)

    def test_rejects_lost_ticks_overlaps_double_charges_and_misplaced_tails(self):
        for column, value in [('sample', 2), ('tick', 24), ('open_us', 5200),
                              ('callbacks_us', 3100), ('tail_us', 899), ('host_us', 1600),
                              ('population_us', 901), ('close_probe_us', -1), ('body_ticks', 2), ('body_us', .5),
                              ('intent_us', 1501), ('guard_us', 501)]:
            meta, rows = tick_capture([2])
            trace = meta['tick_trace']
            trace['rows'][1][trace['columns'].index(column)] = value
            with self.subTest(column=column), self.assertRaises(ValueError):
                budget.account(meta, rows)
        for field, value in [('overflow', 1), ('bodies', False), ('ticks', 1), ('ticks', 2.0), ('columns', ['tick'])]:
            meta, rows = tick_capture([2])
            meta['tick_trace'][field] = value
            with self.subTest(field=field), self.assertRaises(ValueError):
                budget.account(meta, rows)
        meta, rows = tick_capture([1, 0])
        meta['diagnostic'] = False
        with self.assertRaises(ValueError):
            budget.account(meta, rows)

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
