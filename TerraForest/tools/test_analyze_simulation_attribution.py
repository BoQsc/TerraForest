# SPDX-License-Identifier: 0BSD
import base64
import hashlib
import json
import struct
import unittest
import zlib

import analyze_simulation_attribution as report
from test_runtime_scorecard import sample
from runtime_scorecard import validate


def packed(data, key):
    return {key: base64.b64encode(zlib.compress(data)).decode(), 'sha256': hashlib.sha256(data).hexdigest()}


class AttributionTests(unittest.TestCase):
    def test_only_the_physics_survey_accepts_and_requires_runtime_sampling(self):
        receipt, meta = sample('flats', detailed=True)
        cmd = receipt['command']
        cmd[cmd.index('--lab-tick-detail=bodies')] = '--lab-tick-detail=physics'
        with self.assertRaises(ValueError):
            validate(receipt, meta, 'flats', True, tick_detail='physics')
        cmd.append('--lab-runtime-watch')
        validate(receipt, meta, 'flats', True, tick_detail='physics')
        cmd[cmd.index('--lab-tick-detail=physics')] = '--lab-tick-detail=owners'
        with self.assertRaises(ValueError):
            validate(receipt, meta, 'flats', True, tick_detail='owners')

    def test_core_allowance_uses_enclosing_time_including_observer(self):
        event = dict(joint=900, models_us=100, scene_us=400, server_us=200,
                     player=500, actors=100, world_other=50, doors=25, combat=125,
                     other_callbacks_us=200, boundary=2100, step=4700)
        case = dict(events=[event])
        table = report.budget_table([case, case])
        self.assertIn('excluding probes µs | 2,000 | 2,000 |', table)
        self.assertIn('with probes µs | -100 | -100 |', table)
        self.assertIn('only boundary probes | 0 | 0 |', table)
        with self.assertRaises(ValueError):
            report.budget_table([case, dict(events=[dict(event, step=4701)])])

    def test_spare_bound_never_uses_future_or_first_residents(self):
        rows = [dict(roster_delta=v) for v in (None,1,-1,-1,0,1,1)]
        self.assertEqual(report.reuse_bound(rows, 0), dict(potential=0, fresh=3, overflow=2, left=0))
        self.assertEqual(report.reuse_bound(rows, 1), dict(potential=1, fresh=2, overflow=1, left=0))
        self.assertEqual(report.reuse_bound(rows, 2), dict(potential=2, fresh=1, overflow=0, left=0))
        self.assertEqual(report.reuse_bound([dict(roster_delta=-3)], 2)['left'], 2)
        with self.assertRaises(ValueError):
            report.reuse_bound(rows, -1)

    def test_only_decreases_receive_free_scene_work_in_sensitivity_check(self):
        rows = [dict(tick=i, residents=n, body_ticks=b, joint=2100, rest_scene_us=1000,
                     scene_us=1200, server_us=200, after_models_us=3200,
                     scene_switches=0, residual=3300)
                for i,(n,b) in enumerate([(12,9),(12,12),(11,11),(12,11)])]
        admission = dict(id=678, loading=False, admitted=True, full_coverage=True)
        record = report.lifecycle(rows, [admission])
        self.assertEqual([r['roster_delta'] for r in rows], [None,0,-1,1])
        self.assertEqual([r['after_models_and_retirements_us'] for r in rows], [3200,3200,2000,3200])
        self.assertEqual(record['level']['count'], 1)
        self.assertEqual(record['falls']['over'], 1)
        self.assertEqual(record['other_count_gaps'], 1)
        self.assertEqual(record['remaining']['blockers'], 3)
        self.assertEqual(record['optimistic']['free'], 0)
        self.assertEqual(record['two_spares']['potential'], 1)
        with self.assertRaises(ValueError):
            report.lifecycle(rows, [dict(admission, loading=True)])
        with self.assertRaises(ValueError):
            report.lifecycle(rows, [admission]*512)

    def test_limit_is_taken_on_one_step(self):
        rows = [dict(tick=2, joint=7000, cost=1500), dict(tick=3, joint=2000, cost=2875)]
        limit = report.tightest(rows, 'cost')
        self.assertEqual(limit, dict(tick=3, joint=2000, other=2875, free=125,
                                     blockers=0, reduction=93.75))
        limit = report.tightest(rows+[dict(tick=4, joint=100, cost=3001)], 'cost')
        self.assertEqual(limit['blockers'], 1)
        self.assertIsNone(limit['reduction'])
        with self.assertRaises(ValueError):
            report.tightest([dict(tick=1, joint=0, cost=1)], 'cost')

    def test_clocks_keep_route_edges_and_missing_event_data(self):
        samples = [[i*1000, clk, 30, 50, bits, 1, True] for i, clk, bits in [
            (0, 100, 4), (1, 1500, 5), (2, 2000, None), (3, 2200, 1), (4, 2230, 0), (5, 600, 4)]]
        record = dict(result=dict(process_observer=dict(samples=samples)))
        meta = dict(start_ticks_us=10**6, requested_seconds=3)
        ok = report.clock_details(record, meta, [2000,2100,2200], 3000)
        self.assertEqual((ok['count'], ok['raw_mhz'], ok['idle'], ok['power_limit'], ok['missing']),
                         (4, [1500,2230], 2, 1, 1))
        self.assertTrue(ok['stable'])
        self.assertFalse(report.clock_details(record, meta, [2000,2100,2201], 3000)['stable'])
        with self.assertRaises(ValueError):
            report.clock_details(record, meta, None, 3000)

    def test_source_age_revision_and_post_capture_check(self):
        codes = dict.fromkeys(('run_walking_lab.py','run_godot_check.py','runtime_slot.py',
                               'analyze_walking_performance.py','performance_lab.py'), 'digest')
        pin = dict(ac=1, power_plan=report.QUIET, source_write_ns=10**9, inventory='i',
                   engine='e', revision='r', save='s', adapter='GPU, driver', tools=codes)
        result = dict(launch_inputs=pin, passed=True, engine_started_unix_s=361,
                      resources=dict(exceeded=False, within_sampled_limits=True),
                      runtime_slot=dict(periodic_sampling=True, borrowed_reservation=True, qualified=True),
                      process_observer=dict(columns=['elapsed_ms','MHz','W','C','event_bits','ac','quiet'],
                                            samples=[[0,2010,30,50,0,1,True]]))
        rec = dict(simulation_inputs=pin, result=result, simulation_after=pin, source_unchanged=True, tool_sha256=codes,
                   source_identity_sha256='i', engine_sha256='e', revision='r', jobs_after=[],
                   command=['game','--ignore-error-breaks','--remote-debug','tcp://127.0.0.1:42'])
        meta = dict(save_sha256='s', presentation=dict(adapter='GPU'))
        self.assertEqual(report.check_pins(rec, meta), pin)
        for changes in (dict(simulation_after={}), dict(source_unchanged=False), dict(revision='other'),
                        dict(tool_sha256=dict(codes, **{'run_godot_check.py':'changed'})),
                        dict(result=dict(result, resources=dict(exceeded=True, within_sampled_limits=False))),
                        dict(jobs_after=['another']), dict(result=dict(result, engine_started_unix_s=360.99)),
                        dict(command=rec['command'][:3]+['tcp://10.0.0.1:42'])):
            with self.assertRaises(ValueError):
                report.check_pins(dict(rec, **changes), meta)

    def test_pair_requires_same_inputs_and_order(self):
        a = dict(result=dict(route='saved', receipt='a', identity='i'), pin={'source':'one'},
                 engine_start=1, engine_end=2)
        b = dict(result=dict(route='flats', receipt='b', identity='i'), pin={'source':'one'},
                 engine_start=3, engine_end=4)
        report.verify_pair([a,b])
        for cases in ([b,a], [b], [a,a], [a,dict(b, engine_start=1.5)], [a,dict(b, pin={'source':'two'})]):
            with self.assertRaises(ValueError):
                report.verify_pair(cases)

    def test_digest_length_and_compression_limits(self):
        data = b'abcd'
        record = packed(data, 'block')
        self.assertEqual(report.unpack(record, 'block', 100, 4), data)
        for obj, cap, length in ((record, 2, 4), (record, 100, 3), (dict(record, sha256=''), 100, 4),
                                 (dict(record, block=base64.b64encode(zlib.compress(data)+b'!')), 100, 4)):
            with self.assertRaises(ValueError):
                report.unpack(obj, 'block', cap, length)

    def test_phase_rows_reject_incomplete_groups(self):
        def sample(count, time):
            values = [0]*len(report.COLUMNS)
            values[:4] = [42, time, time, count]
            data = struct.pack('<'+'q'*len(values), *values)
            return dict(columns=report.COLUMNS, groups_missing=0, active_models=209, model_groups=2,
                        max_models_us=700, **packed(data, 'i64le_zlib'))
        valid = sample(2, 700)
        self.assertEqual(report.decode_phases(valid, 1)[0]['tick'], 42)
        for row in (sample(1, 700), sample(2, -11), sample(2, 711),
                    dict(valid, groups_missing=1), dict(valid, columns=report.COLUMNS[1:])):
            with self.assertRaises(ValueError):
                report.decode_phases(row, 1)
        with self.assertRaises(ValueError):
            report.decode_phases(valid, 2)

    def test_jobs_preserve_multi_step_order(self):
        def data(rows):
            return dict(names=['FindCollisions'], first=7, last=9, ticks=3, maximum_flushes=2,
                        **packed(json.dumps(rows).encode(), 'zlib_base64'))
        rows = [[7, 42, 42, 23], [8, 42, 42, 24], [9, 45, 45, 13]]
        self.assertEqual(report.decode_jobs(data(rows))[0], rows)
        for broken in (rows[:-1], list(reversed(rows)), rows[:2]+[[9, 44, 45, 13]],
                       rows[:2]+[[9, 45, 45, -1]], [[*x[:3],0] for x in rows]):
            with self.assertRaises(ValueError):
                report.decode_jobs(data(broken))

    def test_complete_remainder_and_non_overlapping_clocks(self):
        tick = dict(tick=12, residents=12, body_ticks=12, world_start_us=30, world_us=1230,
                    doors_start_us=2100, close_probe_us=2000, tail_us=1210, tail_cycles=900)
        part = dict(unassigned=1000, actors=60, player=300, world_other=120, doors=40,
                    combat=80, residual=2810)
        extra = dict(tick=12, models_us=750, models_between_us=740, stats_probe_us=600,
                     queue_us=120, timers_us=10, rest_scene_us=230, server_us=850,
                     scene_cycles=280, server_cycles=620)
        result = report.check_partition(tick, part, extra)
        self.assertEqual(result['other_callbacks_us'], 250)
        self.assertEqual(result['scene_us'], 360)
        self.assertEqual(result['after_models_and_server_us'], 1210)
        for key, value in (('tick',11), ('models_us',1001), ('models_between_us',751),
                           ('stats_probe_us',2001), ('server_us',8500), ('scene_cycles',281)):
            with self.subTest(key=key), self.assertRaises(ValueError):
                report.check_partition(tick, part, dict(extra, **{key:value}))
        with self.assertRaises(ValueError):
            report.check_partition(tick, dict(part, residual=2809), extra)


if __name__ == '__main__':
    unittest.main()
