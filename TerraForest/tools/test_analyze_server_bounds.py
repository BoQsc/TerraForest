# SPDX-License-Identifier: 0BSD
"""Adversarial and generated checks for the offline server timing bounds. No local captures."""
import base64
import hashlib
import json
import random
import unittest
import zlib

import analyze_server_bounds as report
from test_analyze_fixed_simulation import fake_receipt, raw_row, schema


def packed(raw):
    return dict(sha256=hashlib.sha256(raw).hexdigest(),
                table=base64.b64encode(zlib.compress(raw)).decode())


def loop_data(rows):
    return dict(version=1, names=report.PHASES, **packed(json.dumps(rows).encode()))


def sample():
    clock = report.Clock(11, 10, 112, 145, 147, 190, 195, 197, 250, 0, 0, 0)
    row = dict(tick=11, frame=10, server_stamps=(2456, 2460, 2957, 2968), server_qpc=501)
    current = [11, 10, 155, 65, 80, 0, 0, 0, 0, 0, 8]
    following = [12, 11, 200, 80, 110, 1, 2, 3, 4, 5, 6]
    return clock, row, current, following, (1000, 1000)


class Transfer(unittest.TestCase):
    def test_strict_calibration_and_profile_modes(self):
        manifest = fake_receipt()
        manifest['command'][1:1] = ['--ignore-error-breaks', '--remote-debug', 'tcp://127.0.0.1:5533']
        manifest['result']['simulation_jobs'] = dict(loops={})
        manifest['command'].extend(['--fixed-jobs', '--server-brackets'])
        validate = report.fixed.validate_receipt
        self.assertTrue(validate(manifest, brackets=True)[1])
        for options in ({}, dict(calibration=True), dict(calibration=True, brackets=True)):
            with self.assertRaises(ValueError):
                validate(manifest, **options)
        manifest['command'].insert(-2, '--fixed-calibration')
        self.assertTrue(validate(manifest, calibration=True, brackets=True)[1])
        with self.assertRaises(ValueError):
            validate(manifest, brackets=True)
        del manifest['result']['simulation_jobs']['loops']
        with self.assertRaises(ValueError):
            validate(manifest, brackets=True, calibration=True)

    def test_short_control_cannot_replace_observation(self):
        data = bytes(report.fixed.ROW.size * sum(report.fixed.CALIBRATION.values()))
        record = packed(data)
        meta = dict(schema(), control=True, length=len(data), sha256=record['sha256'])
        lines = ['FIXED_SIMULATION passed=true', 'FIXED_DATA ' + json.dumps(meta),
                 'FIXED_ROWS 0 ' + record['table']]
        self.assertEqual(report.fixed.decode(lines, calibration=True)[1], data)
        with self.assertRaises(ValueError):
            report.fixed.decode(lines)

    def test_rows_preserve_exact_stamp_pairs_and_final_mask(self):
        row = raw_row()
        row[-9], row[-2] = 4, 8
        parsed = report.fixed.decode_row(row, 10_000_000)
        self.assertEqual(parsed['server_stamps'], (1001, 1006, 1101, 1106))
        self.assertEqual(parsed['server_qpc'], 100)
        self.assertEqual(report.dispatch(parsed)[:3], [1, '0x8', '0 to 1'])
        for mask in (-1, 0, 3, 1 << 64):
            with self.assertRaises(ValueError):
                report.dispatch(dict(parsed, server_mask=mask))

    def test_chunk_sequence_hash_and_length(self):
        t = sample()[0]
        record = packed(report.FORMAT.pack(*t))
        tag = 'SERVER_BOUNDS ' + json.dumps(dict(v=1, count=1, sha256=record['sha256']))
        a, b = 'SERVER_TIMES 0 ' + record['table'][:8], 'SERVER_TIMES 8 ' + record['table'][8:]
        self.assertEqual(report.clocks([tag, a, b], 1), [t])
        for lines in ([tag, a], [tag, b, a], [tag, tag, a, b], [tag, a, a, b], [tag, a, b + 'AAAA'],
                      [tag.replace(record['sha256'], '0' * 64), a, b]):
            with self.assertRaises(ValueError):
                report.clocks(lines, 1)
        with self.assertRaises(ValueError):
            report.clocks([tag, a, b], 2)

    def test_cadence_missing_last_flush_and_layout(self):
        _, _, a, b, _ = sample()
        good = loop_data([a, b])
        self.assertEqual(report.loops(good, 11, 11)[12], b)
        for data in (loop_data([a]), loop_data([b, a]), loop_data([a, a]),
                     dict(good, names=report.PHASES[::-1]), dict(good, version=2)):
            with self.assertRaises(ValueError):
                report.loops(data, 11, 11)
        for field, value in ((0, 15), (1, 12), (2, 100), (3, -1), (6, True), (7, 0.9), (10, 111)):
            broken = b.copy()
            broken[field] = value
            with self.subTest(field=field), self.assertRaises(ValueError):
                report.loops(loop_data([a, broken]), 11, 11)

    def test_sections_cannot_go_stale(self):
        text = report.section('table', 'ok')
        self.assertEqual(report.check_doc(dict(table='ok'), text), 1)
        for changed in ('', text * 2, text.replace('ok', 'wrong'), text + '<!-- /bounds -->'):
            with self.assertRaises(ValueError):
                report.check_doc(dict(table='ok'), changed)


class Timing(unittest.TestCase):
    def test_bounds_and_complements(self):
        r = report.bound(*sample())
        self.assertEqual((r['end_min'], r['end_max']), (175, 184))
        self.assertEqual((r['before_min'], r['before_max']), (294, 393))
        self.assertEqual((r['after_min'], r['after_max']), (108, 207))
        self.assertEqual((r['transition_min'], r['transition_max']), (1, 10))
        self.assertEqual((r['post_min'], r['post_max']), (28, 37))
        self.assertEqual((r['flush'], r['two']), (8, 15))

    def test_independent_integer_search_rejects_an_optimistic_bound(self):
        t, row, a, b, origin = sample()
        record = dict(report.bound(t, row, a, b, origin), clock=t._asdict())
        candidates, pairs = report.enumerate_clocks(record)
        self.assertEqual(candidates, 44)
        self.assertEqual(pairs, 45)
        for key in ('end_min', 'end_max', 'transition_min', 'transition_max'):
            with self.subTest(key=key), self.assertRaises(ValueError):
                report.enumerate_clocks(dict(record, **{key: record[key] - 1}))

    def test_current_flush_following_step_and_no_job_subtraction(self):
        t, row, a, b, origin = sample()
        a[5] = 70
        b[10] = 105
        b[5] = 20
        row.update(job_sum=40000, largest_job=39000)
        r = report.bound(t, row, a, b, origin)
        self.assertEqual((r['end_min'], r['end_max']), (181, 184))
        self.assertEqual(r['two'], 34)
        b[5] += 4
        with self.assertRaises(ValueError):
            report.bound(t, row, a, b, origin)

    def test_monotonicity_identity_and_impossible_intervals(self):
        t, row, a, b, origin = sample()
        for change in (dict(tick=9), dict(frame=90), dict(a=0), dict(b1=119), dict(h0=189),
                       dict(h1=256), dict(z=260), dict(start=10), dict(slot=1)):
            with self.subTest(change=change), self.assertRaises(ValueError):
                report.bound(t._replace(**change), row, a, b, origin)
        for changed in ([16, *b[1:]], [12, 10, *b[2:]]):
            with self.assertRaises(ValueError):
                report.bound(t, row, a, changed, origin)
        with self.assertRaises(ValueError):
            report.bound(t, row, a, b, (5000, 5000))

    def test_delay_requires_an_independent_bound(self):
        t, row, a, b, origin = sample()
        t = t._replace(c=t.c + 1600, h0=t.h0 + 1600, h1=t.h1 + 1600, z=t.z + 1600,
                       slot=2, start=148, stop=1748)
        row.update(server_stamps=(2456, 2460, 18957, 18968), server_qpc=16501)
        a[2] += 1600
        a[4] += 1600
        self.assertGreaterEqual(report.bound(t, row, a, b, origin, 2)['post_min'], 1600)
        for bad in (dict(stop=1776), dict(start=146), dict(stop=149), dict(slot=0)):
            with self.assertRaises(ValueError):
                report.bound(t._replace(**bad), row, a, b, origin, 2)

    def test_one_clock_origin_for_every_native_read(self):
        t, row, *_ = sample()
        low, high = report.clock_origin([(t, row)])
        self.assertLessEqual(low, 1000)
        self.assertGreaterEqual(high, 1000)
        shifted = tuple(v + 100 for v in row['server_stamps'])
        with self.assertRaises(ValueError):
            report.clock_origin([(t, row), (t, dict(row, server_stamps=shifted))])
        for stamps in ((2456, 2455, 2957, 2968), (2456, 2512, 2957, 2968),
                       (2456, 2460, 2957, 3050), (2456, 2460, 2958, 2968)):
            with self.assertRaises(ValueError):
                report.clock_origin([(t, dict(row, server_stamps=stamps))])

    def test_quantization_contains_actual_end_for_generated_timelines(self):
        # Construct absolute ticks first. Reveal only the same floored fields as the engine.
        rng = random.Random(610003)
        origin = 2**43 + 3
        samples = []
        truth = []
        for tick in range(1, 1001):
            times = [tick * 100000]
            for _ in range(20):
                times.append(times[-1] + rng.choice((0, 1, 9, 10, 11, rng.randrange(2000))))
            (start, begin, flush, a, b0, q0, q1, b1, step, end, process, c, h0, q2, q3,
             h1, z, finish, stop, _, _) = [x // 10 for x in times]
            clock = report.Clock(tick, tick, a, b0, b1, c, h0, h1, z, 0, 0, 0)
            stamps = tuple(origin + times[j] for j in (5, 6, 13, 14))
            row = dict(tick=tick, frame=tick, server_stamps=stamps, server_qpc=stamps[2]-stamps[0])
            samples.append((clock, row))
            current = [tick, tick, stop-start, finish-process, end-begin, 0, 0, 0, 0, 0, flush-begin]
            following = [tick+1, tick+1, 2000, 0, 2000, step-b1, 0, 0, 0, 0, 0]
            truth.append((current, following, times[9]-times[5], times[13]-times[9], process-end))
        interval = report.clock_origin(samples)
        self.assertEqual(interval, (origin, origin))
        for (t, row), (a, b, before, after, transition) in zip(samples, truth, strict=True):
            result = report.bound(t, row, a, b, interval)
            for name, actual in (('before', before), ('after', after), ('transition', transition)):
                self.assertLessEqual(result[name+'_min'], actual)
                self.assertGreaterEqual(result[name+'_max'], actual)
            self.assertEqual(result['before_min'] + result['after_max'], row['server_qpc'])
            self.assertEqual(result['before_max'] + result['after_min'], row['server_qpc'])


class Counterfactuals(unittest.TestCase):
    def test_strict_positions_reject_mismatch_and_skip_configuration(self):
        def fixture():
            row = dict.fromkeys(('corpse active remaining bones awake residents contacts routes scans '
                                 'rays sweeps damage_milli').split(), 0)
            rows = {k: [dict(row, action='tick')] for k in report.fixed.LENGTHS}
            rows['fixed'][0]['action'] = 'gap'
            return dict(rows=rows)

        a, b = fixture(), fixture()
        b['rows']['fixed'][0]['action'] = 'configure'
        matched = dict(report.strict_positions([a, b]))
        self.assertNotIn('fixed/0', matched)
        self.assertNotIn('ordinary/0', matched)
        self.assertIn('bare/0', matched)
        for key in ('contacts', 'active', 'action'):
            b = fixture()
            b['rows']['bare'][0][key] = 1
            with self.assertRaises(ValueError):
                list(report.strict_positions([a, b]))

    def test_opening_span_and_post_interval_use_the_same_tick(self):
        def row(index, post, opening, closing):
            return dict(index=index, tick=index, action='tick',
                        clock=dict(b0=100, b1=100+opening, h0=5000, h1=5000+closing),
                        server_qpc=20000, after_min=1000, after_max=9000, width=8000,
                        before_min=11000, before_max=19000, post_min=post, post_max=post+10,
                        transition_min=0, transition_max=1, flush=2, largest_job=5, job_sum=7,
                        server_mask=0, server_switches=0, server_cpu_start=1, server_cpu_end=1,
                        server_cycles=89, pool_cycles=90)

        rows = [row(0, 1000, 12, 72), row(1, 1200, 2, 4)]
        out = report.focus([dict(label='T', rows=dict(bare=rows))])
        self.assertIn('| T | 12 | 72 | 1200 | 1210 | 1 | 2 |', out['markers'])
        self.assertIn('1200–1210', out['cases'])
        self.assertIn('5 / 7', out['counters'])

    def test_exact_budget_and_one_tick_excess(self):
        def sample_row(elapsed):
            row = dict.fromkeys(report.fixed.PHASES, 0)
            row.update(tick=elapsed, service=800, scene=100, server=elapsed/10, server_qpc=elapsed,
                       step=900+elapsed/10, before_min=0, before_max=elapsed,
                       after_min=0, after_max=elapsed)
            return row

        exact, over = sample_row(28000), sample_row(28001)
        tables = report.split_budget([dict(label='test', rows=dict(bare=[exact, over]))])
        self.assertIn('| test | 2 | 3700.1 | 0 | 0 | 0 | 1 | 1 | 28001 | -0.1000 |', tables['budget'])
        self.assertIn('bare/1', tables['misses'])
        self.assertNotIn('bare/0', tables['misses'])


if __name__ == '__main__':
    unittest.main()
