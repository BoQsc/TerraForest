# SPDX-License-Identifier: 0BSD
"""Offline physical ownership, completion and quarantine checks."""
from copy import deepcopy
import unittest

import analyze_world_resources as m
from test_analyze_first_turn import run as baseline


def run(i=0, demand=True, deep=True, load='pressure', *, cold=False):
    r = baseline(i, False, deep, load, cold=cold)
    r.update(mode=('deep-' if deep else '') + ('owned' if demand else 'reference'), pin=m.FROZEN)
    d = r['data']
    h, f = d['handoff'], d['first_turn']
    f.update(demand=demand, finished=[], slots=[])
    if demand:
        h.update(before=[int(not cold), 0, 0], after=[1, 1, 1])
        if deep:
            f['local'] = [243, 13, 13, 230, 230, 0, 15, 14]
            f['guest'] = [267, 14, 14, 253, 253, 0, 18, 16]
    for e in m.b.rows(f['events'], 8, 120):
        f['finished'] += [e[0], e[7], e[7], 8, 0, 0, 0, 0, 0, 2] if e[1] else [0]*10
    previous = [0, 0]
    enters, exits = [0, 0], [0, 0]
    for t in range(121):
        for j in (0, 1):
            active = int(t > 0 and t not in m.prep.SUSPENDED and (not j or t not in (32, 33)))
            enters[j] += int(active > previous[j])
            exits[j] += int(active < previous[j])
            previous[j] = active
            if deep or t in m.TIMED:
                n = int(bool(t) or not cold)
                f['slots'] += ([4, n, active, active, n, enters[j], exits[j], 0, n] if demand else
                               [4, 4, 4 if t or not j else 0, active, 0, 0, 0, 0, 0])
    if load == 'pressure' and deep:
        f.update(contacts=[0, 495, 0, 0, 495, 495], growth=[])
        for active, adds, drops in [(4, 4, 0), (0, 4, 4), (4, 8, 4)]:
            f['growth'] += ([4, 4, active, active, 4, adds, drops, 0, 4] if demand else
                            [4, 4, 4, active, 0, 0, 0, 0, 0])*2
    m.validate(d, load, r['mode'])
    return r


class PhysicalOwners(unittest.TestCase):
    def test_calendar_and_exhaustion(self):
        for load in ('small', 'pressure'):
            base = run(demand=False, load=load)['data']
            trial = run(load=load, cold=True)['data']
            m.first.compare(base, trial)
            for d, demand, n in [(base, False, 960), (trial, True, 226)]:
                slots = m.owners(d, load, demand)
                self.assertEqual(sum(r[2]+r[11] for r in slots[1:]), n)
                self.assertEqual(sum(r[3]+r[12] for r in slots[1:]), 226)
            trial['first_turn']['slots'][0:18] = run(load=load)['data']['first_turn']['slots'][0:18]
            with self.assertRaises(ValueError):
                m.owners(trial, load, True)

    def test_incomplete_reservation_cannot_claim_a_helper(self):
        d = run(cold=True)['data']
        d['first_turn']['slots'][9:18] = [4, 1, 0, 0, 1, 0, 0, 0, 1]
        d['handoff']['before'] = [1, 0, 0]
        m.validate(d, 'pressure', 'deep-owned')
        d['preparation']['avoidance'] = 2
        with self.assertRaises(ValueError):
            m.owners(d, 'pressure', True)

    def test_reject_early_entry_late_withdrawal_or_unowned_body(self):
        for demand in (False, True):
            d = run(demand=demand)['data']
            for slot in (0, 9):
                for i in (0, 1, 32, 34, 41, 43, 97, 100, 120):
                    for j in range(9):
                        cells = d['first_turn']['slots']
                        pos = 18*i+slot+j
                        cells[pos] += 1
                        with self.assertRaises(ValueError, msg=str((demand, i, j))):
                            m.owners(d, 'pressure', demand)
                        cells[pos] -= 1

    def test_reject_changed_capacity_hit_or_occupant(self):
        d = run()['data']
        for field in ('growth', 'contacts'):
            cells = d['first_turn'][field]
            for i in range(len(cells)):
                cells[i] += 1
                with self.assertRaises(ValueError, msg=field + str(i)):
                    m.owners(d, 'pressure', True)
                cells[i] -= 1
        with self.assertRaises(ValueError):
            m.owners(d, 'small', True)

    def test_timing_has_no_shadow_work_or_capacity_audit(self):
        trial = run(deep=False)['data']
        deep = run()['data']
        for key in ('local', 'contacts', 'growth', 'slots'):
            parsed = deepcopy(trial)
            parsed['first_turn'][key] = deep['first_turn'][key]
            with self.assertRaises(ValueError, msg=key):
                m.validate(parsed, 'pressure', 'owned')
        with self.assertRaises(ValueError):
            m.validate(deep, 'pressure', 'deep-reference')


class Completion(unittest.TestCase):
    def test_exact_return_to_signal_and_no_marker_on_suspension(self):
        sample = m.costs(run(deep=False))
        answers = sample['answers']
        self.assertEqual(len([s for s in answers if s]), 114)
        self.assertEqual((answers[0]['flush'], answers[0]['remaining']), (1, 44))
        self.assertEqual((answers[0]['flush_cycles'], answers[0]['caller']), (22, 8))
        self.assertIsNone(answers[39])
        self.assertIsNone(answers[96])
        self.assertEqual(answers[99]['remaining'], 0)
        self.assertEqual(sample['metrics']['resources.answered.remaining'], (93*44, 114))
        self.assertEqual(answers[24]['signal'], 'physics')
        self.assertEqual(answers[25]['signal'], 'process')
        self.assertEqual(answers[99]['signal'], 'floor')
        for key, n in [('physics', 24), ('process', 69), ('floor', 21)]:
            self.assertEqual(sample['metrics']['resources.'+key+'.remaining'][1], n)

    def test_reject_early_late_wrong_thread_counts_or_missing(self):
        r = run()
        d, trace, spans = r['data'], r['trace'], r['spans']
        cells = d['first_turn']['finished']
        for pos, bad in [(0, 0), (1, cells[1]-1), (2, cells[1]-1), (2, trace[0][11]+1),
                         (3, 31), (4, 2), (5, trace[0][25]+1), (6, trace[0][23]+1),
                         (7, trace[0][26]+1), (8, -1), (9, -1), (390, 1), (961, 1), (993, 11)]:
            old, cells[pos] = cells[pos], bad
            with self.assertRaises(ValueError, msg=str(pos)):
                m.intervals(d, trace, spans)
            cells[pos] = old
        cells.pop()
        with self.assertRaises(ValueError):
            m.intervals(d, trace, spans)

    def test_distinct_setup_and_no_catalogue_double_charge(self):
        r = run()
        d = r['data']
        h = d['handoff']
        s = m.costs(r)
        all_turns = s['steps'] + s['fresh']
        opening = sum(h[k][0] for k in ('fixture', 'prepare')) + d['preparation']['independent'][0]
        opening += d['publication']['setup'][0]
        expected = opening + sum(t['total'] for t in all_turns) + h['dispose'][0]
        self.assertEqual(s['metrics']['resources.windows.total'], (expected, 1))
        self.assertEqual(s['metrics']['resources.opening.total'], (opening, 1))
        self.assertIn('resources.suspended.completion', s['metrics'])

    def test_over_budget_is_never_reclassified(self):
        r = run(deep=False)
        trace = list(r['trace'])
        row = list(trace[0])
        row[11:14] = [v+31000 for v in row[11:14]]
        trace[0] = tuple(row)
        r['trace'] = trace
        sample = m.costs(r)
        result = m.report([sample], [0])
        self.assertEqual(result['remainder']['over'], 1)
        self.assertEqual(result['after_read']['over'], 1)
        self.assertEqual(result['combined_deadline']['over'], 1)
        self.assertEqual(result['events'][0]['after_answer']['remaining'], 31044)


class Evidence(unittest.TestCase):
    def test_reject_incomplete_paired_evidence(self):
        originals = [baseline(i, False, False) for i in range(2)]
        deep = [run(i+2, i >= 2) for i in range(4)]
        pairs = [run(i+6, mode == 'owned', False, cold=i == 4) for i, mode in enumerate(m.b.SERIES['pairs'])]
        result = m.reconcile(originals, deep, pairs)
        self.assertEqual(result['trial']['answered'], 570)
        self.assertEqual(result['trial']['unsplit'], 30)
        self.assertEqual(result['trial']['draws'], 480)
        self.assertEqual(len(result['trial']['late_draws']), 1)
        self.assertEqual(result['metrics']['resources.answered.remaining']['candidate'], 93*44/114)
        with self.assertRaises(ValueError):
            m.reconcile(originals, deep, pairs[1:])
        for key, bad in [('mode', 'reference'), ('pin', 'b'*64), ('load', 'small'), ('start', 1)]:
            invalid = deepcopy(pairs)
            invalid[3][key] = bad
            with self.assertRaises(ValueError, msg=key):
                m.reconcile(originals, deep, invalid)

    def test_same_turn_pair_retains_all_failures_once(self):
        originals = [baseline(i, False, False) for i in range(2)]
        deep = [run(i+2, i >= 2) for i in range(4)]
        pairs = [run(i+6, mode == 'owned', False) for i, mode in enumerate(m.b.SERIES['pairs'])]
        for idx in (2, 3, 4):
            trace = list(pairs[idx]['trace'])
            row = list(trace[24])
            row[11:14] = [v+31000 for v in row[11:14]]
            trace[24] = tuple(row)
            pairs[idx]['trace'] = trace
        result = m.reconcile(originals, deep, pairs)
        self.assertEqual(len(result['matched']), 2)
        self.assertEqual(result['reference']['combined_deadline']['over'], 1)
        self.assertEqual(result['trial']['combined_deadline']['over'], 2)
        second = result['matched'][1]
        self.assertEqual(second['turn'], 25)
        self.assertEqual(second['reference']['id'], pairs[5]['id'])
        self.assertEqual(second['trial']['id'], pairs[4]['id'])
        self.assertEqual(second['trial']['split']['remaining'], 31044)

    def test_nearby_failure_only_records_the_two_unchanged_references(self):
        refs = [run(i, demand=False, load='small') for i in range(2)]
        for r in refs:
            d = r['data']
            d['first_turn']['nearby'] = True
            d['digest'], d['snapshot_hash'], d['first_turn']['answers'], *edit = m.first.NEAR
            d['handoff']['edit'][4:] = edit
        with self.assertRaises(ValueError):
            m.nearby_failure(refs)
        d['digest'] = d['snapshot_hash'] = d['first_turn']['answers'] = 'f'*64
        d['ticks'][35:] = ['d'*64]*(m.b.N-35)
        d['stores'][2] = 'd'*64
        d['motion'][3] += 0.00005
        d['handoff']['edit'][4:] = ['e'*64]*2
        fail = m.nearby_failure(refs)
        self.assertFalse(fail['qualified'])
        self.assertEqual(fail['ticks'], list(range(36, 97)))
        with self.assertRaises(ValueError):
            m.validate(d, 'small', 'deep-reference', close=True)
        for key, value in [('demand', True), ('nearby', False), ('first', True)]:
            d['first_turn'][key] = value
            with self.assertRaises(ValueError, msg=key):
                m.nearby_failure(refs)
            d['first_turn'][key] = not value


if __name__ == '__main__':
    unittest.main()
