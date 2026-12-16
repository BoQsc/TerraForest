# SPDX-License-Identifier: 0BSD
"""Offline invariants for the M2 engine and scheduler timeline."""
from collections import Counter
import json
from random import Random
from pathlib import Path
from types import SimpleNamespace
from unittest import mock
import unittest

import analyze_engine_job_clock as audit
import engine_job_records as rec
from test_analyze_fixed_simulation import fake_receipt


def example(**changes):
    j = dict.fromkeys(rec.Job._fields, 0)
    j.update(id=1, tick=1, name=rec.tag('FindCollisions'), task=27, pool_lane=3, winner=3,
             Born=1860, QueueCall=1861, Enqueued=1863, QueueReturn=1865, Dequeued=1867,
             AtWrapper=1869, Claim=1874, BodyDone=1895, Finished=1896, SignalBegin=1897,
             SignalEnd=1898, BeforeLock=1901, LockEnter=1903, LockExit=1909, AfterLock=1910,
             Released=1912, PoolDone=1915, JoinBegin=1920, QuickReturn=1922, JoinEnd=1926,
             named_us=3)
    j.update(changes)
    return rec.Job(**j)


def frame(tick):
    return rec.Frame(tick, 1, *(tick*1000 + i*33 for i in range(len(rec.PHASES))))


def packet(j=None, n=1, flags=0, clipped=0, switches=42, tids=None):
    j = j or example()
    header = rec.HEADER.pack(rec.MAGIC, 100000000, rec.CLOCK, 1, ord('A'), n, 1, 1, 2, 0,
                             flags, clipped, 1200, 240, rec.LANES, *(tids or range(1, 14)), 0, 0, 0)
    def sweep(first, count):
        return rec.SWEEP.pack(1, *(v for i in range(rec.LANES)
                                  for v in (first + 2*i, count, 1, 2 if not i else 5, 255 if not i else 6)))
    return (header + b''.join(rec.FRAME.pack(*frame(i+1)) for i in range(n))
            + rec.TICKET.pack(*j[1:]) + rec.SLICE.pack(1, 0, 1812, 1932, 0)
            + sweep(1500, 41) + sweep(1800, switches) + rec.FOOTER.pack(rec.MAGIC))


class Evidence(unittest.TestCase):
    def make_receipt(self):
        m = fake_receipt()
        pin = m['fixed_inputs']
        pin['engine'] = m['engine_sha256'] = '8'*64
        m['mode'] = 'A'
        pin['observation'] = dict(reference=audit.fixed.ENGINE, launcher='c'*64,
                                  build=dict(engine=pin['engine'], marker='a'*64))
        m['command'][1:1] = ['--ignore-error-breaks', '--remote-debug', 'tcp://127.0.0.1:6001']
        m['command'].extend(['--fixed-jobs', '--server-brackets', '--engine-job-clock=A'])
        m['result']['simulation_jobs'] = {'loops': {}}
        key = audit.sha(json.dumps(pin, sort_keys=True).encode())
        m['result']['launch_inputs'] = dict(sha256=key, scheme=audit.fixed.QUIET)
        return m

    def test_only_explicit_private_observer(self):
        m = self.make_receipt()
        verify = audit.fixed.validate_receipt
        with self.assertRaises(ValueError):
            verify(m, brackets=True, job_clock='A')
        with mock.patch.object(audit.fixed, 'OBSERVATION_ENGINE', '8'*64):
            self.assertTrue(verify(m, brackets=True, job_clock='A')[1])
            for bad in (dict(), dict(brackets=True), dict(job_clock='A'),
                        dict(brackets=True, job_clock='B'), dict(brackets=True, job_clock='A', timeline='A'),
                        dict(brackets=True, job_clock='A', calibration=True)):
                with self.assertRaises(ValueError):
                    verify(m, **bad)
            m['command'][-1] = '--engine-job-clock=C'
            with self.assertRaises(ValueError):
                verify(m, brackets=True, job_clock='A')

    def test_archive_has_one_verified_member(self):
        raw = packet()
        key = audit.sha(raw)
        info = dict(manifest='a'*64, bytes=len(raw), sha256=key)
        provenance = dict(kind='simulation-engine-ownership', receipt='receipt', mode='B', inputs='pin')
        item = dict(path='ownership.bin', sha256=key, bytes=len(raw), chunks=[key])
        record = dict(provenance=provenance, directories=[], files=[item])
        store = SimpleNamespace(get=lambda _: raw)
        with mock.patch.object(rec, 'digest', return_value=info['manifest']), \
                mock.patch.object(rec, 'load_manifest', return_value=record), \
                mock.patch.object(rec, 'Store', return_value=store):
            self.assertEqual(raw, rec.archived(Path('receipt'), info, 'B', 'pin'))
            with self.assertRaises(ValueError):
                rec.archived(Path('receipt'), info, 'A', 'pin')
            with self.assertRaises(ValueError):
                rec.archived(Path('receipt'), info, 'B', 'other')
            store.get = lambda _: raw[:-1]+b'!'
            with self.assertRaises(ValueError):
                rec.archived(Path('receipt'), info, 'B', 'pin')


class Records(unittest.TestCase):
    def test_roundtrip(self):
        r = rec.Trace(packet(), 'A')
        self.assertEqual((rec.HEADER.size, rec.TICKET.size, rec.SWEEP.size), (136, 152, 160))
        self.assertEqual(r.jobs(1), [example()])
        self.assertEqual(r.joining(1), r.jobs(1))
        self.assertEqual(r.spans[1][0].type, 'Space')
        self.assertEqual(r.reads(1, 3)[1], rec.Reading(1806, 42, 1, 5, 6))

    def test_actual_join_tick(self):
        j = example(JoinBegin=3621, QuickReturn=3622, JoinEnd=3628)
        r = rec.Trace(packet(j, n=3), 'A')
        self.assertEqual(r.jobs(1), [j])
        self.assertEqual(r.joining(1), [])
        self.assertEqual(r.joining(3), [j])
        self.assertEqual(r.jobs(3), [])

    def test_incomplete_or_wrong_format(self):
        buf = packet()
        for bad in (buf[:-1], buf + b'!', buf[:-8] + bytes(8), buf[:12], packet(flags=32),
                    packet(clipped=1), packet(switches=40), packet(tids=[3]*13)):
            with self.assertRaises(ValueError):
                rec.Trace(bad, 'A')
        with self.assertRaises(ValueError):
            rec.Trace(buf, 'C')

    def test_sweep_must_fit_the_tagged_armed_tick(self):
        data = bytearray(packet(n=2))
        # Moving only the tick label preserves query and switch ordering.
        second = len(data) - rec.FOOTER.size - rec.SWEEP.size
        data[second:second+4] = (2).to_bytes(4, 'little')
        with self.assertRaisesRegex(ValueError, 'outside its clock window'):
            rec.Trace(data, 'A')

    def test_schedule(self):
        for tick in (1, 15, 31, 32, 63, 64, 2034):
            self.assertEqual(rec.armed('A', tick) + rec.armed('B', tick), 1)
            self.assertEqual(rec.armed('C', tick), 1)
        self.assertEqual([rec.armed('A', x) for x in (31, 32, 63, 64)], [1, 0, 0, 1])

    def test_main_wins_before_insertion(self):
        j = example(winner=0, MainTry=1861, Claim=1862, BodyDone=1905, Finished=1906,
                    SignalBegin=1907, SignalEnd=1908, MainReturn=1911, named_us=0)
        rec.validate_job(j)
        with self.assertRaises(ValueError):
            rec.validate_job(j._replace(MainTry=0, MainReturn=0))

    def test_worker_wins_raced_attempt(self):
        rec.validate_job(example(MainTry=1873, MainReturn=1876))

    def test_bad_trace(self):
        for j in (example(pool_lane=2), example(BodyDone=1870), example(SignalBegin=0),
                  example(Claim=1866), example(creator=255), example(JoinEnd=0), example(Notify=1916),
                  example(QuickReturn=0), example(QuickReturn=1911), example(Dequeued=1854),
                  example(named_us=16), example(LockExit=1902), example(DelayBegin=1880)):
            with self.subTest(job=j), self.assertRaises(ValueError):
                rec.validate_job(j)

    def test_signal_can_precede_wait(self):
        j = example(JoinBegin=1913, WaitBegin=1919, Notify=1916, WaitEnd=1922, QuickReturn=0)
        rec.validate_job(j)
        with self.assertRaises(ValueError):
            rec.validate_job(j._replace(Notify=1923))

    def test_calibration_only(self):
        job = example(tick=133, delay=1, DelayBegin=1877, DelayEnd=1890)
        rec.validate_job(job)
        with self.assertRaises(ValueError):
            rec.validate_job(job._replace(delay=2))
        with self.assertRaises(ValueError):
            rec.Trace(packet(job), 'A')


class Lifetime(unittest.TestCase):
    def setUp(self):
        self.j = example(tick=232, winner=0, delay=2, Born=200, AtWrapper=300, DelayBegin=500,
                         DelayEnd=25500, PoolDone=26000, JoinBegin=30500, JoinEnd=32000)
        self.windows = {232: [], 233: [], 234: [], 235: []}
        self.trace = SimpleNamespace(mode='C', pulses=(2, 1, 3), job=lambda i: self.j,
                                     at=lambda t: 232+t//10000, threads=tuple(range(100, 113)),
                                     frames={q: SimpleNamespace(armed=True, ProcessSignalDone=(q-231)*10000)
                                             for q in self.windows}, joins={235: [1]},
                                     readings_in=self.query)

    def query(self, tick, lane, start, stop):
        self.assertEqual(lane, 3)
        return rec.inside(self.windows[tick], start, stop)

    @staticmethod
    def batch(first, n, state=5):
        return [rec.Reading(first+100*i, 9, 3, state, 4 if state==5 else 255) for i in range(n)]

    def test_follow_through_join_without_counting_post_return(self):
        self.windows[232] = self.batch(1900, 7)
        self.windows[234] = self.batch(20100, 8) + self.batch(25100, 4, 1)
        self.windows[235] = self.batch(30500, 5, 1)
        v = audit.follow_delay(self.trace, self.j)
        self.assertEqual((v['first'], v['returned'], v['done'], v['joined']), (232, 234, 234, 235))
        self.assertEqual(v['pieces'], [(232, 7, 7, 0), (233, 0, 0, 0), (234, 8, 8, 0)])
        self.assertEqual((v['tid'], v['lane'], v['count'], v['hits'], v['passed']), (103, 3, 15, 15, True))
        self.assertFalse(audit.state_summary(self.windows[232], 500, 25500, 5, 70)['passed'])

    def test_trim_once_and_preserve_minimum_and_ratio(self):
        self.windows[232] = self.batch(1502, 15)
        self.windows[234] = self.batch(24000, 6, 1)
        # First lookup straddles the opening edge. Last lookup ends at the closing edge.
        v = audit.follow_delay(self.trace, self.j)
        self.assertEqual((v['count'], v['hits'], v['passed']), (20, 14, True))
        self.windows[232].pop()
        self.assertFalse(audit.follow_delay(self.trace, self.j)['passed'])
        self.windows[232] = self.batch(1550, 14)
        self.windows[234] = []
        self.assertFalse(audit.follow_delay(self.trace, self.j)['passed'])

    def test_delay_can_start_after_birth_and_precede_done(self):
        self.j = self.j._replace(DelayBegin=10060, DelayEnd=22200, PoolDone=31200)
        self.windows[232] = self.batch(1800, 10)
        self.windows[233] = self.batch(19100, 9)
        self.windows[234] = self.batch(20001, 7)
        v = audit.follow_delay(self.trace, self.j)
        self.assertEqual((v['first'], v['returned'], v['done'], v['joined']), (233, 234, 235, 235))
        self.assertEqual(v['count'], 16)
        self.assertEqual(v['repeat'], 797)

    def test_reject_incomplete_or_cross_wired_controls(self):
        for j in (self.j._replace(task=28), self.j._replace(pool_lane=4), self.j._replace(delay=1)):
            with self.assertRaises(ValueError):
                audit.follow_delay(self.trace, j)
        self.trace.frames[233].armed = False
        with self.assertRaises(ValueError):
            audit.follow_delay(self.trace, self.j)
        self.trace.frames[233].armed = True
        self.trace.joins.clear()
        with self.assertRaises(ValueError):
            audit.follow_delay(self.trace, self.j)
        self.trace.joins = {235: [1]}
        self.j = self.j._replace(JoinEnd=0)
        with self.assertRaises(ValueError):
            audit.follow_delay(self.trace, self.j)

    def test_indexed_reader_matches_full_decoder_at_both_edges(self):
        trace = rec.Trace(packet(), 'A')
        for lane in (0, 3, 12):
            all_reads = trace.reads(1, lane)
            for x in [0, 1500, 1505, 1524, 1800, 1805, 1824, 1900]:
                for y in [x, x+1, 1901]:
                    self.assertEqual(list(trace.readings_in(1, lane, x, y)), rec.inside(all_reads, x, y))
        self.assertEqual(list(trace.readings_in(2, 3, 0, 2000)), [])
        with self.assertRaises(ValueError):
            list(trace.readings_in(1, 13, 0, 2000))


class Windows(unittest.TestCase):
    def test_state_counts_match_reference_over_mixed_windows(self):
        random = Random(1703)
        for _ in range(160):
            rows = []
            end = switches = 0
            for _ in range(random.randrange(100)):
                switches += random.choice((0, 0, 0, 1))
                width = random.choice((0, 3, 10, 240, 241, 400, 65534))
                end += random.choice((0, 50, 200, 480, 481)) + width
                rows.append(rec.Reading(end, switches, width, random.choice((1, 2, 5, 5)),
                                        random.choice((0, 5, 5, 13, 255))))
            for state in (2, 5):
                expected = (len(rows), sum(s.state == state for s in rows),
                            sum(s.state == 1 for s in rows), rec.longest(rows, state),
                            dict(Counter(s.reason for s in rows if s.state == 5)))
                self.assertEqual(audit.count_states((tuple(s) for s in rows), state), expected)

    def test_inspection_requires_complete_query(self):
        rows = [rec.Reading(end, 0, width, 2, 255)
                for end, width in ((69998, 3), (70025, 65535), (70025, 25), (70026, 20))]
        self.assertEqual(rec.inside(rows, 70000, 70025), rows[2:3])

    def test_repeat_separations(self):
        a = rec.Reading(1000, 10, 5, 1, 255)
        b, c = a._replace(end=1240), a._replace(end=1480)
        self.assertEqual(rec.longest([a, b, c], 1), 475)
        self.assertEqual(rec.longest([a, b, c], 2), 0)
        for new in (b._replace(state=3), b._replace(switches=12), b._replace(width=250),
                    b._replace(end=1481)):
            self.assertEqual(rec.longest([a, new], 1), 0)

    def test_heart_of_control(self):
        rows = [rec.Reading(1000+i*200, 15, 10, 2, 255) for i in range(25)]
        self.assertTrue(audit.state_summary(rows, 0, 6000, 2, 65)['passed'])
        self.assertFalse(audit.state_summary(rows[:14], 0, 6000, 2, 65)['passed'])
        self.assertFalse(audit.state_summary(rows, 0, 6000, 5, 70)['passed'])

    def test_wide_gap_does_not_create_continuous_ready_time(self):
        values = [rec.Reading(end, 11, 5, 1, 255) for end in (228, 490, 121000, 121240)]
        self.assertEqual(rec.longest(values, 1), 257)
        self.assertEqual(rec.longest(values, 5), 0)

    def test_ready_sequence(self):
        reads = [rec.Reading(end, count, 10, state, 6 if state == 5 else 255)
                 for end, count, state in ((1000, 3, 5), (1240, 3, 1), (1480, 3, 1), (1720, 4, 2))]
        found = list(audit.wake_sequences(reads, 900, 2000))
        self.assertEqual(found, [(230, 990, 1240, 1470, 1720, 2, 'Running', 6)])
        self.assertEqual(list(audit.wake_sequences(reads, 900, 1500))[0][6], 'Return')
        self.assertEqual(list(audit.wake_sequences(reads[1:], 900, 2000)), [])
        self.assertEqual(list(audit.wake_sequences(reads[:-1], 900, 2200)), [])
        self.assertEqual(list(audit.wake_sequences([reads[0]._replace(switches=2), *reads[1:]], 900, 2000)), [])

    def test_half_open_union(self):
        outer = [rec.Span(1, 'Acquire', 5, 15, 1), rec.Span(1, 'Acquire', 19, 23, 1)]
        values = [(0, 6), (7, 9), (8, 20), (10, 13)]
        self.assertEqual(audit.union(values), 19)
        self.assertEqual(audit.overlap(outer, values), 10)
        self.assertEqual(audit.overlap(outer, [(0, 28)]), 14)
        self.assertEqual(audit.overlap(outer, [(0, 5), (15, 19), (23, 100)]), 0)
        with self.assertRaises(ValueError):
            audit.union([(100, 99)])

    def test_common_integer_clock(self):
        f = SimpleNamespace(PhysLo=10, PhysHi=15, PhysicsScript=20, PhysicsSignal=30,
                            EndLo=50, EndHi=55, ProcLo=70, ProcHi=75,
                            ProcessScript=80, ProcessSignal=90, ProcessSignalDone=110)
        row = dict(clock=dict(a=2, c=8, z=12), end_min=4, end_max=6, physics=4, process=5, gap=2)
        self.assertTrue(audit.feasible(row, f, 10000, 10000))
        self.assertFalse(audit.feasible(dict(row, physics=5), f, 10000, 10000))
        self.assertFalse(audit.feasible(dict(row, gap=1), f, 10000, 10000))
        self.assertFalse(audit.feasible(row, f, 10000, 10020))


def miniature():
    axis = 10_000_000
    f = rec.Frame(1, 1, *(1000+i*100 for i in range(len(rec.PHASES))))
    j = example()
    j = j._replace(**{k: getattr(j, k)+965 for k in rec.MARKS if getattr(j, k)})
    parts = [('DeleteItem', 2320, 2360, 8), ('DeleteItem', 2365, 2380, 9), ('Space', 2801, 2881),
             ('PreSolve', 2802, 2804), ('Solve', 2805, 2868), ('Barrier', 2810, 2865),
             ('Acquire', 2830, 2855, 1), ('PostSolve', 2870, 2880), ('Reclaim', 2882, 2899)]
    spans = [rec.Span(1, k, a, b, arg[0] if arg else 0) for k, a, b, *arg in parts]
    def reads(tick, lane=0):
        return [rec.Reading(end, 24, 1, 2 if lane == 3 else 5, 255 if lane == 3 else 6)
                for end in (2843, 2850)]
    trace = SimpleNamespace(origin=axis, frames={1: f}, jobs=lambda _: [j], joining=lambda _: [j],
                            job=lambda i: j, spans={1: spans}, reads=reads, by_tick={1: [1]},
                            joins={1: [1]}, late={}, threads=tuple(range(100, 113)))
    times = (1810, 1820, 1830, 1840, 1950, 2050, 2150, 2250, 2350, 2370, 2650, 3850)
    marks = tuple((axis + x, axis + x+1) for x in times)
    r = dict(block='empty', index=0, action='tick', tick=1, corpse=0, markers=marks,
             server_stamps=marks[10]+marks[11], server_mask=0, server_switches=0,
             server_cpu_start=4, server_cpu_end=4, server_cycles=120, server_qpc=1200,
             pool_cycles=407, before_min=650, before_max=750, scene=(2650-2150)/10,
             timer=(0, 0), jobs={'FindCollisions': 3}, step=(3850-1810)/10)
    r.update(zip(audit.fixed.PHASES, [(y-x)/10 for x, y in zip(times, times[1:])], strict=True))
    return trace, r


class Join(unittest.TestCase):
    def setUp(self):
        self.trace, self.row = miniature()

    def attach(self):
        audit.align(self.row, self.trace)
        audit.validate_spans(self.row, self.trace)
        audit.summarize_jobs(self.row, self.trace)
        return self.row['cost']

    def test_actor_work_counters_survive_scheduler_join(self):
        self.row['sweeps'] = 7
        self.attach()
        self.assertEqual(self.row['sample_count'], 2)
        self.assertEqual(self.row['sweeps'], 7)

    def test_accounting(self):
        c = self.attach()
        self.assertEqual((c['project'], c['scene'], c['window']), (140, 700, 1200))
        self.assertEqual((c['Acquire'], c['acquire_body'], c['acquire_queue'], c['acquire_rest']),
                         (25, 16, 2, 7))
        self.assertEqual(c['step_3d'], 100)
        self.assertEqual(c['joins'], 6)
        self.assertEqual((c['sync'], c['lock_acquire_overlap']), (25, 0))
        self.assertEqual(c['full'], 2040)
        self.assertEqual(c['wider'], 2850)
        self.assertEqual(self.row['n']['quick'], 1)
        self.assertEqual(self.row['n']['waits'], 0)

    def test_aligned_sweep_and_inspector(self):
        self.attach()
        run = dict(label='A', trace=self.trace, rows={'empty': [self.row]},
                   names={rec.tag('FindCollisions'): 'FindCollisions'})
        self.assertEqual(audit.state_stats(run)['paired'][2], 2)
        data = audit.inspect(run, 1, job=1, reads=True)
        self.assertEqual(data['lanes'][3][0][0], 2843-1810)
        self.assertEqual(data['jobs'][0]['marks']['Claim'], 2839-1810)
        self.assertEqual(data['phase']['Step3'], 2800-1810)
        with self.assertRaises(ValueError):
            audit.inspect(run, 1, job=2)
        with self.assertRaises(ValueError):
            audit.inspect(run, 2)

    def test_reject_inconsistent_completion(self):
        self.row['before_min'] = 751
        self.row['before_max'] = 839
        with self.assertRaises(ValueError):
            self.attach()

    def test_reject_inconsistent_switches(self):
        self.trace.reads = lambda tick: [rec.Reading(t, i, 1, 2, 255)
                                         for i, t in enumerate((2842, 2849))]
        with self.assertRaises(ValueError):
            self.attach()

    def test_reject_foreign_deletion(self):
        self.trace.spans[1].pop(0)
        with self.assertRaises(ValueError):
            self.attach()

    def test_nested_span(self):
        self.trace.spans[1][6] = rec.Span(1, 'Acquire', 2809, 2855, 1)
        with self.assertRaises(ValueError):
            self.attach()

    def test_budget_has_no_double_credit(self):
        c = self.attach()
        tests = audit.budget(c)
        self.assertEqual(tests['eighth'], 140 + 8*(700+1200))
        self.assertEqual(tests['eighth_no_sync'], tests['eighth'] - 8*25)
        self.assertEqual(tests['eighth_no_3d'], tests['eighth'] - 8*100)
        with self.assertRaises(ValueError):
            audit.budget(dict(c, sync=101))

    def test_calibration_stop_is_not_a_pass(self):
        known = [dict(passed=True)] * 3
        pulses = [dict(passed=v) for v in (True, False, False)]
        control = dict(trace=object(), label='C', rows=dict(empty=[]))
        with mock.patch.object(audit, 'trials', return_value=known), \
                mock.patch.object(audit, 'injected', return_value=pulses):
            self.assertEqual(audit.stopped(control), (known, pulses))
            with self.assertRaisesRegex(ValueError, 'scheduler calibration'):
                audit.gate(control)
            with mock.patch.object(audit, 'gate', return_value=(known, pulses)):
                with self.assertRaisesRegex(ValueError, 'must reject'):
                    audit.stopped(control)

    def test_inner_submission_is_not_added_to_body(self):
        self.attach()
        j = example(QueueCall=8000, Enqueued=19000, QueueReturn=19100, Claim=20000,
                    BodyDone=22000, submitter=0)
        enclosing = example(id=2, Claim=7900, BodyDone=19800, winner=0)
        self.trace.jobs = lambda _: [j, enclosing]
        run = dict(label='C', trace=self.trace, rows={'empty': [self.row]},
                   names={rec.tag('FindCollisions'): 'FindCollisions'})
        line = audit.submission_table(run).splitlines()[-1]
        self.assertIn('| 2 | FindCollisions | 1190 | 1100 | 10 |', line)
        self.assertEqual(self.row['cost']['full'], 2040)

    def test_neighbours_do_not_infer_wakeups(self):
        reads = [rec.Reading(end, switches, width, 2, 255)
                 for end, switches, width in [(9, 10, 1), (12, 11, 3), (18, 12, 1),
                                               (21, 12, 2), (25, 13, 1)]]
        self.assertEqual(audit.neighbours(reads, 10, 20), (9, 24, 3))
        self.assertEqual(audit.neighbours(reads, 1, 25), (None, None, None))
        censored = [rec.Reading(70000, 13, 65535, 2, 255)]
        self.assertEqual(audit.neighbours(censored, 70000, 70100), (None, None, None))

    def test_signal_is_a_marker_even_with_a_sample_gap(self):
        self.attach()
        self.trace.reads = lambda tick: []
        self.row['parts']['Acquire'] = [rec.Span(1, 'Acquire', 1810, 11810, 1)]
        run = dict(label='C', trace=self.trace, rows={'empty': [self.row]})
        line = audit.edge_table(run).splitlines()[-1]
        self.assertIn('| 1 | acquire | – | 0 | 1 | 105.3 | 1000 |', line)
        self.assertTrue(line.endswith('| – | – | 0 | 0 | 0 |'), line)

    def test_stale_report(self):
        block = audit.section('key', 'abc')
        self.assertEqual(audit.check_doc({'key': 'abc'}, block), 1)
        for text in ('', block*2, block.replace('abc', 'a')):
            with self.assertRaises(ValueError):
                audit.check_doc({'key': 'abc'}, text)


if __name__ == '__main__':
    unittest.main()
