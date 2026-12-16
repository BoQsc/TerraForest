# SPDX-License-Identifier: 0BSD
"""Adversarial tests for the offline timeline. No Windows, local receipts or engine required."""
import hashlib
import json
import random
import unittest

import analyze_simulation_timeline as a
from test_analyze_fixed_simulation import fake_receipt, raw_row
from test_analyze_server_bounds import packed, sample


def stream(*, first=0, flags=1, n=2, clip=0, entry=(0, 3, 5, 0, 0, 0, 0),
           change=(10, 4, 6, 4097, 0, 30, 80)):
    return (a.HEADER.pack(9, 100, 110, 150, *([0]*16), flags, first, n, clip)
            + a.SWEEP.pack(*entry) + a.SWEEP.pack(*change))


def control(trial, *, run=True, sleep=False, worker=True):
    # Three 4.5 ms intervals with clocked readings of the main and one worker.
    notes = (200, 45200, 45400, 90400, 90500, 90600, 90700, 136000,
             90800, 12, 135800, 0, 0, 0, 0, 0)
    reads = []
    for i in range(120, 136000, 240):
        main = int((i < 45200 and run) or (45200 <= i < 90500 and sleep))
        work = int(i > 90800 and worker)
        reads.append(a.Read(i, i+1, i+5, main + (work << 12), 0, main*45, work*18))
    return a.Block(-trial, 70, 90, 136020, notes, True, 0, reads)


def fixture():
    t, r, current, following, origin = sample()
    r.update(a.bounds.bound(t, r, current, following, origin))
    markers = tuple((2170+i*28, 2172+i*28) for i in range(10)) + ((2456, 2460), (2957, 2968))
    block = a.Block(11, 2130, 2270, 3510, (2173, 2190) + (0,)*14, True, 0, [])
    r.update(clock=t._asdict(), markers=markers, action='tick', trace=block, index=0, block='bare',
             server_cycles=120, pool_cycles=220, step=(2957-2170)/10, scene=(2456-2338)/10)
    r.update({k: (y[0]-x[0])/10 for k, x, y in zip(a.fixed.PHASES, markers, markers[1:])})
    a.clock_events(r, origin)
    a.validate_record(r, block, 'A')
    a.reconcile(r)
    return r


class Format(unittest.TestCase):
    def test_receipt_requires_calibration_and_observation_separation(self):
        m = fake_receipt()
        r = m['result']
        m['fixed_inputs']['timeline'] = dict(key='a'*64, files={'timeline.dll': 'b'*64})
        encoded = json.dumps(m['fixed_inputs'], sort_keys=True).encode()
        r['launch_inputs']['sha256'] = hashlib.sha256(encoded).hexdigest()
        r['simulation_jobs'] = dict(loops={})
        m['command'][1:1] = ['--ignore-error-breaks', '--remote-debug', 'tcp://127.0.0.1:6301']
        m['command'].extend(['--fixed-jobs', '--server-brackets', '--worker-timeline=A'])
        validate = a.fixed.validate_receipt
        self.assertTrue(validate(m, brackets=True, timeline='A')[1])
        for options in (dict(timeline='A'), dict(brackets=True), dict(brackets=True, timeline='B'),
                        dict(brackets=True, timeline='A', calibration=True)):
            with self.assertRaises(ValueError):
                validate(m, **options)
        m['command'][-1] = '--worker-timeline=C'
        with self.assertRaises(ValueError):
            validate(m, brackets=True, timeline='C')
        m['command'].insert(-3, '--fixed-calibration')
        self.assertTrue(validate(m, brackets=True, calibration=True, timeline='C')[1])

    def test_unpack_and_hash(self):
        raw = stream()
        record = packed(raw)
        info = dict(sha256=record['sha256'], mode='A', count=1, length=len(raw), slow=1200, quick=240, v=1)
        header = 'WORKER_TIMELINE ' + json.dumps(info)
        x, y = 'WORKER_SWEEPS 0 '+record['table'][:7], 'WORKER_SWEEPS 7 '+record['table'][7:]
        log = '\n'.join([header, x, y]).encode()
        self.assertEqual(a.worker_blocks(log, 'A', 1)[0].reads,
                         [a.Read(100, 103, 108, 0, 0, 0, 0), a.Read(118, 122, 128, 4097, 0, 30, 80)])
        for bad in ([header, y, x], [header, x, x, y], [header, header, x, y],
                    [header.replace(record['sha256'], '1'*64), x, y],
                    [header.replace('1200', '1201'), x, y]):
            with self.assertRaises(ValueError):
                a.worker_blocks('\n'.join(bad).encode(), 'A', 1)
        for label in ('C', 'B'):
            with self.assertRaises(ValueError):
                a.worker_blocks(log, label, 1)

    def test_size_ownership_and_scan_bounds(self):
        raw = stream()
        for bad in (raw[:-1], raw + bytes(a.SWEEP.size), stream(n=1), stream(first=1),
                    stream(flags=0), stream(flags=2), stream(n=2049), stream(clip=1), stream(clip=2),
                    stream(change=(45, 4, 6, 0, 0, 0, 0))):
            with self.assertRaises(ValueError):
                a.decode_sweeps(bad, 1)
        for n in (0, 2, 2057):
            with self.assertRaises(ValueError):
                a.decode_sweeps(raw, n)

    def test_invalid_counter_transitions(self):
        for bits in [(1, 0, 0, 0), (1, 1, 2, 0), (0, 0, 0, 8), (2, 0, 1, 1),
                     (8192, 0, 0, 1), (2, 0, 0, 0)]:
            with self.assertRaises(ValueError):
                a.decode_sweeps(stream(change=(1, 2, 3, *bits)), 1)
        with self.assertRaises(ValueError):
            a.decode_sweeps(stream(entry=(1, 2, 3, 1, 0, 2, 0)), 1)

    def test_native_markers_survive_reader(self):
        r = a.fixed.decode_row(raw_row(), 10_000_000)
        self.assertEqual(r['markers'], tuple((i*100+1, i*100+6) for i in range(12)))


class Sampling(unittest.TestCase):
    def test_three_known_windows_are_distinct(self):
        result = a.calibrate([control(i) for i in (1, 2, 3)])
        self.assertEqual(len(result), 3)
        self.assertEqual(result[0][0][2], result[0][0][3])
        self.assertEqual(result[0][1][3], 0)
        self.assertEqual(result[0][2][2], result[0][2][4])
        self.assertIn('4500', a.joins(dict(known=[control(1)])))
        for key in (dict(sleep=True), dict(run=False), dict(worker=False)):
            a.calibrate([control(1, **key), control(2), control(3)])
            with self.assertRaises(ValueError):
                a.calibrate([control(1, **key), control(2), control(3, **key)])
        for change in (dict(tick=-2), dict(clipped=1), dict(enabled=False),
                       dict(notes=control(1).notes[:9]+(0,)+control(1).notes[10:])):
            with self.assertRaises(ValueError):
                a.calibrate([control(1)._replace(**change), control(2), control(3)])

    def test_no_interpolation_or_reversals(self):
        r = [a.Read(i, i+1, i+3, 0, 0, 0, 0) for i in (1, 11, 21, 31, 41)]
        self.assertEqual(a.inside(r, 2, 33), [(r[1], r[2])])
        r[2] = r[2]._replace(backward=8)
        pairs = a.inside(r, 1, 44)
        self.assertEqual(len(pairs), 3)
        self.assertEqual([x.scans for x in a.plateaus(pairs)], [2, 3])
        self.assertFalse(a.inside(r, 10, 24))
        self.assertEqual(a.longest([]).scans, 0)

    def test_break_sparse_flat_and_exclude_outer_reads(self):
        r = [a.Read(i, i+1, i+3, 0, 0, 0, 0) for i in (0, 10, 20, 200, 210, 220)]
        r[1] = r[1]._replace(changed=4096, pool=70)
        r[-1] = r[-1]._replace(changed=2, pool=1)
        pairs = a.inside(r, 0, 223)
        self.assertEqual(a.longest(pairs), a.Flat(1, 220, 6, 180, 2048, 70))
        self.assertEqual(a.longest(pairs, cadence=10).ticks, 19)
        self.assertEqual(a.longest(pairs, cadence=10, all_threads=True).ticks, 7)
        r[1] = r[1]._replace(end=21)
        self.assertFalse(a.longest(a.inside(r[:2], 0, 21), cadence=10).scans)

    def test_nested_counters_and_partial_scans(self):
        r = fixture()
        reads = [a.Read(i, i+1, i+8, 3, 0, 120, 220) for i in (2459, 2500, 2949, 2951+10)]
        r['trace'] = r['trace']._replace(reads=reads)
        a.reconcile(r)
        self.assertEqual(r['inner'], (1, 120, 220))
        for key in ('server_cycles', 'pool_cycles'):
            with self.assertRaises(ValueError):
                a.reconcile(dict(r, **{key: r[key]-1}))
        with self.assertRaises(ValueError):
            a.reconcile(dict(r, trace=r['trace']._replace(clipped=1, reads=reads[:2])))


class Alignment(unittest.TestCase):
    def test_complementary_schedule_and_disposal(self):
        r = fixture()
        b = r['trace']
        a.validate_record(dict(r, index=32), b, 'B')
        for change in (dict(tick=12), dict(focus=2220), dict(enabled=False), dict(close=2967)):
            with self.assertRaises(ValueError):
                a.validate_record(r, b._replace(**change), 'A')
        with self.assertRaises(ValueError):
            a.validate_record(dict(r, index=32), b, 'A')
        notes = b.notes[:2] + (2201, 2404, 2408, 2431) + (0,)*10
        retire = dict(r, action='retire', trace=b._replace(notes=notes))
        a.validate_record(retire, retire['trace'], 'A')
        self.assertEqual(a.exit_times(retire), (10, 4, 14))
        with self.assertRaises(ValueError):
            a.validate_record(r, retire['trace'], 'A')
        with self.assertRaises(ValueError):
            a.exit_times(dict(r, trace=b._replace(notes=notes[:5]+(0,)*11)))

    def test_join_cannot_change_slots(self):
        r = dict(fixture(), block='fixed', worker_wait_us=2)
        b = r['trace']
        notes = b.notes[:6] + (2191, 2192, 15, 1, 3010, 3012, 2, 3020, 3040, 18)
        a.validate_record(r, b._replace(notes=notes), 'A')
        with self.assertRaises(ValueError):
            a.validate_record(dict(r, block='ordinary'), b._replace(notes=notes), 'A')
        for index, value in ((6, 2150), (8, 0), (9, 3), (10, 2930), (12, 0), (13, 3037)):
            bad = list(notes)
            bad[index] = value
            with self.assertRaises(ValueError):
                a.validate_record(r, b._replace(notes=bad), 'A')

    def test_partition_process_and_deadline(self):
        r = fixture()
        self.assertEqual(a.timeline(r)[-3:], [['through', 286, 580], ['uncertain', 580, 679],
                                             ['after', 679, 787]])
        self.assertEqual(r['process_range'], (185, 190))
        self.assertEqual(r['events']['process_start'], (2850, 2909))
        a.bounds.enumerate_clocks(r, r['process_range'])
        with self.assertRaises(ValueError):
            a.bounds.enumerate_clocks(r, (186, 190))
        with self.assertRaises(ValueError):
            a.windows(dict(r, after_max=r['after_max']-1))
        with self.assertRaises(ValueError):
            a.clock_events(r, (5000, 5000))
        c = dict(r['cost'], full=30000, project=0, scene=28646, window=1354)
        d = dict(c, full=30003, scene=28649)
        for k in a.fixed.PHASES:
            r[k+'_cycles'] = r[k+'_switches'] = 1
        tables = a.debt_tables([dict(label='B', rows=dict(bare=[dict(r, cost=c), dict(r, cost=d)]))])
        self.assertIn('| B | 2 | 1 | 0 | 1 | 0 | 0 | 1 | 0 | 0 |', tables['debt'])
        self.assertIn('-0.3000', tables['misses'])

    def test_generated_absolute_timelines(self):
        rng = random.Random(160261)
        origin = 2**43 + 6
        for tick in range(1, 501):
            v = [tick*10_000]
            for _ in range(21):
                v.append(v[-1]+rng.choice((0, 1, 8, 9, 10, 11, rng.randrange(200))))
            (start, begin, flush, callback, _, b0, _, _, b1, step, end, process, c, h0, _, _,
             h1, z, _, finish, stop, _) = [x//10 for x in v]
            t = a.bounds.Clock(tick, tick, callback, b0, b1, c, h0, h1, z, 0, 0, 0)
            q = tuple(origin+v[i] for i in (6, 7, 14, 15))
            r = dict(tick=tick, frame=tick, server_stamps=q, server_qpc=q[2]-q[0], clock=t._asdict(),
                     trace=a.Block(tick, origin+v[4], 0, origin+v[18], (), True, 0, []),
                     markers=((0, 0),)*10 + (q[:2], q[2:]))
            frame = [tick, tick, stop-start, finish-process, end-begin, 0, 0, 0, 0, 0, flush-begin]
            next_frame = [tick+1, tick+1, 2000, 0, 2000, step-b1, 0, 0, 0, 0, 0]
            offsets = a.bounds.clock_origin([(t, r)])
            r.update(a.bounds.bound(t, r, frame, next_frame, offsets))
            a.clock_events(r, offsets)
            a.bounds.enumerate_clocks(r, r['process_range'])
            for (lo, hi), i in zip(r['events'].values(), (1, 3, 10, 11, 12, 17), strict=True):
                self.assertLessEqual(lo, origin+v[i])
                self.assertGreaterEqual(hi, origin+v[i])

    def test_inspection_and_document_validation(self):
        run = dict(label='C', known=[control(1)], rows={})
        self.assertNotIn('reads', a.inspect(run, -1))
        result = a.inspect(run, -1, True)
        self.assertEqual(result['intervals'][0], ['busy', 0, 45000])
        self.assertEqual(result['reads'][0][:3], [-80, -79, -75])
        with self.assertRaises(ValueError):
            a.inspect(run, 0)
        text = a.section('joined', 'ok')
        self.assertEqual(a.check_doc(dict(joined='ok'), text), 1)
        for invalid in ('', text*2, text.replace('ok', 'old'), text+'<!-- /timeline -->'):
            with self.assertRaises(ValueError):
                a.check_doc(dict(joined='ok'), invalid)


if __name__ == '__main__':
    unittest.main()
