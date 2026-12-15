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


def frozen_pages(geometry=False):
    stages = [0,1,2,2,1,0,1,2,0,0,2,1]
    windows = []
    counts = [[50, 500], [40, 430], [35, 385]]
    for i, stage in enumerate(stages):
        elapsed = 9000 - stage*500
        rows = [[elapsed, 6000, 7000] for _ in range(48)]
        begin = 1000000 * i
        windows.append(dict(reduced=stage, counts=counts[stage][:], stable=True, pixels=True,
                            samples=rows, window_us=[begin, begin+48*elapsed]))
    offsets = [(0,.1),(.12,0),(0,-.5),(-.12,.6),(0,1.5),(0,0)] if geometry else [(0,.1),(.5,0),(0,-.5),(0,0)]
    nearby = [dict(yaw_rad=y, right_m=x, restored=True, identical=True, combined_identical=True,
                   before=counts[0], trial=counts[1], both=counts[2]) for x,y in offsets]
    trial = dict(windows=windows, nearby=nearby, reference=True, valid=True,
                 columns=['wall_us','cpu_us','gpu_us'], counts=counts[0])
    if geometry:
        trial['barriers'] = dict(same_revision=True)
    return trial


class TestBudget(unittest.TestCase):
    def test_player_exit_uses_fixed_anchor_and_includes_last_incomplete_period(self):
        points = [(0,0,0), (.1,0,0), (.15,.15,0), (.18,0,0), (.18,.16,0)]
        result = budget.position_lifetime(points, .15)
        self.assertEqual(result['refreshes'], 3)
        self.assertEqual(result['single_draw'], 2)
        self.assertAlmostEqual(result['mean_draws'], 5/3)
        self.assertEqual(budget.position_lifetime([(0,0,0)]*7, .15)['at_least_seven'], 1)
        for bad in ([], [(1,2)], [(0,0,float('nan'))]):
            with self.assertRaises(ValueError):
                budget.position_lifetime(bad, .15)

    def test_draw_sensitivity_never_credits_more_than_the_actual_draw(self):
        examples = [(10001, 1), (17400, 1000), (17393, 8000), (21394, 5000)]
        frames = [dict(elapsed=t, segments=dict(draw=d)) for t,d in examples]
        result = budget.draw_sensitivity(frames)
        self.assertEqual(result['faster_1ms'], dict(over_10ms=3, late=2))
        self.assertEqual(result['draw_at_most_5ms'], dict(over_10ms=4, late=2))
        self.assertEqual(result['free_draw'], dict(over_10ms=2, late=2))

    def test_page_passes_keep_mismatches_and_separate_clocks(self):
        trial = frozen_pages()
        trial['nearby'][0]['combined_identical'] = False
        result = budget.page_passes(trial, [[200,2400], [12500,300]])
        self.assertEqual(result['approx_MHz'], [2400])
        self.assertEqual(result['combined_mismatches'], 1)
        self.assertEqual(result['color_mismatches'], 0)
        self.assertEqual(result['original']['samples'], 192)
        self.assertEqual(result['original']['wall_us']['median'], 9000)
        self.assertEqual(result['color']['wall_us']['p95'], 8500)
        self.assertEqual(result['combined']['wall_us']['window_medians'], [8000]*4)
        self.assertEqual(result['combined']['gpu_us']['max'], 7000)
        geometry = frozen_pages(True)
        self.assertEqual(budget.page_passes(geometry)['poses'], 6)
        self.assertEqual(budget.page_passes(geometry)['method'], 'prop')
        geometry['barriers']['from_eye'] = True
        self.assertEqual(budget.page_passes(geometry)['method'], 'camera')

    def test_reject_incomplete_or_unstable_frozen_windows(self):
        for field, value in [('stable',False), ('pixels', False), ('samples', []),
                             ('counts', [34, 385]), ('reduced', 1), ('window_us', [0, 8])]:
            trial = frozen_pages()
            trial['windows'][3][field] = value
            with self.subTest(field=field), self.assertRaises(ValueError):
                budget.page_passes(trial)
        for field, value in [('restored',False),('yaw_rad', .2), ('identical', None), ('combined_identical', False)]:
            trial = frozen_pages(True)
            trial['nearby'][0][field] = value
            with self.subTest(field=field), self.assertRaises(ValueError):
                budget.page_passes(trial)
        trial = frozen_pages(True)
        trial['barriers']['same_revision'] = False
        with self.assertRaises(ValueError):
            budget.page_passes(trial)

    def test_native_recalculation_requires_the_same_work_and_exact_answers(self):
        trial = frozen_pages(True)
        trial['barriers'].update(from_eye=True, native=True, stable=True, capped=False,
                                 different=0, tested=100, native_us=list(range(1,65)))
        with self.assertRaises(ValueError):
            budget.page_passes(trial)
        for w in trial['windows']:
            if w['reduced']==2:
                w['counts'] = trial['nearby'][0]['trial']
        for view in trial['nearby']:
            view['both'] = view['trial']
        result = budget.page_passes(trial)
        self.assertEqual(result['method'], 'native')
        self.assertEqual(result['native_us']['median'], 32.5)
        self.assertEqual(result['native_us']['p95'], 61)
        for key, value in [('stable',False), ('capped',True), ('different',1), ('tested',0), ('native_us',[1])]:
            with self.subTest(key=key), self.assertRaises(ValueError):
                budget.page_passes(dict(trial, barriers={**trial['barriers'], key: value}))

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

    def test_planner_queries_are_separate_from_guards_and_reconcile_per_step(self):
        meta, rows = tick_capture([0, 1, 2])
        trace = meta['tick_trace']
        names = ['plan_'+k for k in budget.PLAN_FIELDS]
        trace['columns'].extend(names)
        default = dict.fromkeys(budget.PLAN_FIELDS, 0)
        for i, r in enumerate(trace['rows']):
            r[trace['columns'].index('planning_us')] = 850
            data = dict(default, route_work=12 if i==0 else i, route_work_limit=12 if i==0 else 48,
                        planning_thread_cycles=4000, planning_us=800, support_us=400,
                        readiness_us=200, support_rays=50, support_cache_hits=20, support_raycasts=30)
            r.extend(data[k] for k in budget.PLAN_FIELDS)
        report = budget.account(meta, rows)['tick_work']['planning']
        self.assertEqual(report['all']['totals']['support_raycasts'], 90)
        self.assertEqual(report['all']['mean_us']['remainder_us'], 200)
        self.assertEqual(report['all']['cycles_per_unit'], 800)
        self.assertEqual(report['by_limit']['12']['count_limit'], 1)
        self.assertEqual(report['by_limit']['48']['at_least_750us_below_limit'], 2)
        for k, val in [('support_rays', 51), ('route_work', 49), ('route_work_limit', 17),
                       ('planning_us', 851), ('clearance_us', 204), ('planning_thread_cycles', 0)]:
            i = trace['columns'].index('plan_'+k)
            original = trace['rows'][2][i]
            trace['rows'][2][i] = val
            with self.assertRaises(ValueError):
                budget.account(meta, rows)
            trace['rows'][2][i] = original
        trace['columns'][-1] = 'unrecognized'
        with self.assertRaises(ValueError):
            budget.account(meta, rows)

    def test_resident_budget_includes_negative_values_and_partial_rosters(self):
        rows = [dict(host_us=1000, body_us=1000, open_probe_us=30, close_probe_us=70,
                     step_wall_us=duration, body_ticks=active, residents=6,
                     awareness_us=150, planning_us=250, population_us=100, resident_ready_us=400,
                     movement_us=400, animation_us=200, guard_us=200)
                for duration, active in ((3100, 6), (4100, 6), (5101, 5))]
        limits = budget.resident_allowance(rows)
        self.assertEqual(set(limits), {'all', '6'})
        self.assertEqual(limits['6']['ticks'], 2)
        self.assertEqual(limits['6']['median_cut_percent'], 25)
        self.assertEqual(limits['all']['median_available_us'], 1000)
        self.assertEqual(limits['all']['impossible'], 1)
        self.assertEqual(limits['all']['p05_available_us'], -1)
        self.assertAlmostEqual(limits['all']['p95_cut_percent'], 100.05)
        self.assertEqual(limits['6']['keeping_motion_animation_guard'], dict(median_us=2300, over_3ms=0))
        self.assertEqual(limits['6']['also_keeping_planning_readiness'], dict(median_us=2950, over_3ms=1))
        empty = dict(rows[0], host_us=0, body_us=0, body_ticks=0, movement_us=0,
                     animation_us=0, guard_us=0, planning_us=0, awareness_us=0, population_us=0)
        del empty['resident_ready_us']
        self.assertIsNone(budget.resident_allowance([empty])['all']['median_cut_percent'])
        self.assertIsNone(budget.resident_allowance([empty])['all']['also_keeping_planning_readiness'])
        for bad in (dict(rows[0], resident_ready_us=501), dict(rows[0], guard_us=450)):
            with self.assertRaises(ValueError):
                budget.resident_allowance([bad])
        with self.assertRaises(ValueError):
            budget.resident_allowance([dict(rows[0], step_wall_us=500)])

    def test_decision_bounds_charge_each_tick_once_and_keep_zero_step_draws(self):
        meta, rows = tick_capture([0, 1, 2])
        report = budget.account(meta, rows)['tick_work']
        self.assertIsNone(report['decision_sensitivity'])
        trace = meta['tick_trace']
        trace['columns'].extend(['awareness_us', 'animation_us'])
        for r in trace['rows']:
            r.extend([380, 500])
        result = budget.account(meta, rows)['tick_work']['decision_sensitivity']
        self.assertEqual((result['ticks'], result['frames']), (3, 3))
        cases = result['scenarios']
        self.assertEqual(cases['probes']['mean_step_us'], 3880)
        self.assertEqual(cases['and_awareness']['mean_step_us'], 3500)
        self.assertEqual(cases['and_movement_animation']['draws_late_61'], 2)
        last = cases['and_body_intent']
        self.assertEqual(last['mean_step_us'], 2000)
        self.assertEqual(last['draws_late_61'], 1)
        self.assertEqual(last['longest_draw_us'], 18000)
        self.assertEqual(last['draws_over_reserve'], 3)
        for invalid in ([811, 500], [380, 501]):
            trace['rows'][0][-2:] = invalid
            with self.assertRaises(ValueError):
                budget.account(meta, rows)

    def test_tick_allowance_preserves_simulation_rate_and_checks_the_final_window(self):
        meta, rows = tick_capture([1] * 61)
        rows[-1][4] += 1
        rows[-1][6] -= 1
        meta['tick_trace']['rows'][-1][6] += 1000
        result = budget.account(meta, rows)['tick_work']['fixed_60hz']
        self.assertEqual((result['first_tick'], result['last_tick']), (21, 80))
        self.assertEqual(result['worst_60_steps_us'], 241000)
        self.assertEqual(result['step_wall_us'], dict(median=4000, p95=4000, p99=5000, max=5000))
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
