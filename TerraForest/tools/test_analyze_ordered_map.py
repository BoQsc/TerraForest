# SPDX-License-Identifier: 0BSD
"""Synthetic regressions for stock avoidance identity and query boundaries."""
from copy import deepcopy
import unittest

import analyze_ordered_map as m
from test_analyze_world_resources import run as baseline


def samples(f):
    result = []
    last = [0, 0]
    for i, events in enumerate(m.b.rows(f['events'], 8, 120), 1):
        for lane in (0, 1):
            frame = events[0]
            key = 2 if lane and i >= 32 else 1
            handle = key << 32
            stage = 5
            if i in (40, 41, 42, 97, 98, 99) or (lane and i in (32, 33)):
                stage = 0
            elif i in (1, 43, 100) or (lane and i == 34):
                stage = 1
                last[lane] = frame
            elif i in (54, 55, 56):
                stage = 2
            active = handle if stage else 0
            result += [i, lane, key, handle, active, last[lane], frame if stage > 1 else 0, stage,
                       frame-1 if stage == 5 else 0, active if stage == 5 else 0, frame if stage else 0,
                       active] + [0]*24
    return result


def run(i=0, ordered=True, deep=True, load='pressure', *, cold=False):
    r = baseline(i, True, deep, load, cold=cold)
    r.update(mode=('deep-' if deep else '') + ('owned' if ordered else 'reference'),
             pin=m.FROZEN, case='separate')
    f = r['data']['first_turn']
    f.update(ordered=ordered, invert=False, short_orders=True, replay=True,
             map_owned=ordered, map_us=int(ordered), queries=[])
    if deep:
        f['agents'] = samples(f)
    for t in (21, 23, 25, 27, 29):
        fence = f['finished'][(t-1)*10:]
        f['queries'] += [t, fence[0]+1, fence[2]+2, fence[2]+3, 5, 0, 0, 0, 0, 2]
    r['trace'], r['spans'] = m.validate(r['data'], load, r['mode'], r['case'])
    return r


class Delivery(unittest.TestCase):
    def test_receipt_digest_uses_the_signal_vector_in_lane_order(self):
        rows = m.actors(run()['data']['first_turn'])
        initial = m.answer_hash(rows)
        rows[68] = (*rows[68][:27], 0, 0, 1, *rows[68][30:])
        self.assertNotEqual(initial, m.answer_hash(rows))
        self.assertNotEqual(m.answer_hash(rows), m.answer_hash(rows[:68]+rows[68:70][::-1]+rows[70:]))

    def test_consumption_is_per_pool_generation_and_adjacent_frame(self):
        f = run()['data']['first_turn']
        rows = m.actors(f)
        self.assertEqual(len(rows), 240)
        self.assertEqual(rows[71][8:10], rows[69][10:12])
        self.assertEqual(rows[63][4], 0)
        self.assertEqual(rows[67][4], 2 << 32)
        for t, lane, field in [(1, 0, 6), (32, 1, 2), (33, 1, 11), (34, 1, 4), (34, 1, 5),
                               (35, 1, 7), (35, 1, 10), (36, 1, 8), (36, 1, 9), (36, 1, 18),
                               (40, 0, 15), (43, 0, 8), (54, 0, 24), (57, 0, 12), (100, 1, 10)]:
            with self.subTest(t=t, lane=lane, field=field), self.assertRaises(ValueError):
                changed = deepcopy(f)
                changed['agents'][(2*(t-1)+lane)*m.AUDIT+field] += 1
                m.actors(changed)

    def test_no_rounding_away_a_one_bit_change(self):
        f = run()['data']['first_turn']
        for field in (15, 21, 27, 30, 33):
            with self.subTest(field=field), self.assertRaises(ValueError):
                changed = deepcopy(f)
                changed['agents'][69*m.AUDIT+field] = 1
                m.actors(changed)
        for value in (0x7f800000, -0x800000, 0x7fc00000, 1 << 32):
            with self.assertRaises(ValueError):
                changed = deepcopy(f)
                changed['agents'][69*m.AUDIT+15] = changed['agents'][69*m.AUDIT+30] = value
                m.actors(changed)

    def test_response_must_precede_motion_and_match_the_failed_copy(self):
        d = run()['data']
        a = d['first_turn']
        reverse = deepcopy(a)
        reverse['events'][34*8+1] = 21
        with self.assertRaises(ValueError):
            m.difference(a, reverse)
        r = reverse['agents']
        for j in (0, 2):
            r[69*36+21+j] = r[69*36+27+j] = r[71*36+18+j] = 4
            r[71*36+24+j] = r[71*36+33+j] = r[73*36+12+j] = 2
        witness = m.difference(a, reverse)
        self.assertEqual(witness[1]['consumed'], (4, 0, 4))
        r[67*36+15] = r[67*36+30] = 1
        with self.assertRaises(ValueError):
            m.difference(a, reverse)
        m.check_copy(d, d)
        for field in ('answers', 'digest', 'snapshot_hash'):
            with self.assertRaises(ValueError):
                copy = deepcopy(d)
                (copy['first_turn'] if field == 'answers' else copy)[field] = '7'*64
                m.check_copy(d, copy)

    def test_vertical_settling_while_waiting_does_not_authorize_travel(self):
        f = run()['data']['first_turn']
        r = f['agents']
        r[69*36+7:69*36+10] = [3, 0, 0]
        r[69*36+25] = r[69*36+34] = r[71*36+13] = 1
        m.actors(f)
        r[69*36+24] = r[69*36+33] = r[71*36+12] = 1
        with self.assertRaises(ValueError):
            m.actors(f)


class EngineWindows(unittest.TestCase):
    def test_inclusive_vehicle_split_and_counts(self):
        r = run(deep=False)
        outcome = m.costs(r)
        self.assertEqual(len(outcome['queries']), 5)
        for part in outcome['queries']:
            self.assertEqual(part['query_read'], 1)
            self.assertEqual(part['before'] + part['after'], part['remaining'])
            self.assertEqual(part['before_cycles'] + part['after_cycles'], part['caller'])
            self.assertEqual(part['answer'] + part['flush'] + part['remaining'], part['completion'])
            self.assertEqual(part['to_signal'] + part['inspection'], part['total'])
        self.assertEqual(outcome['metrics']['turn25.total'], (outcome['steps'][24]['total'], 1))
        self.assertEqual(outcome['metrics']['vehicle.before'][1], 5)

    def test_wrong_signal_or_unowned_counter_cannot_be_charged(self):
        r = run(deep=False)
        f, trace = r['data']['first_turn'], r['trace']
        for field, value in [(0, 27), (1, trace[24][0]), (2, 1), (3, trace[24][11]+1),
                             (4, 9), (5, 1), (6, 1), (7, -1), (8, 2), (9, -1)]:
            with self.subTest(field=field), self.assertRaises(ValueError):
                bad = deepcopy(f)
                bad['queries'][20+field] = value
                m.queries(bad, trace)
        with self.assertRaises(ValueError):
            m.queries(dict(f, queries=f['queries'][:-10]), trace)
        for field in (0, 1, 2):
            with self.subTest(field=field), self.assertRaises(ValueError):
                wrong = list(trace)
                i = 24 if field == 2 else 25
                row = list(wrong[i])
                row[field] += 1
                wrong[i] = tuple(row)
                m.queries(f, wrong)

    def test_live_and_audit_cannot_enter_timings(self):
        r = run(deep=False)
        for field, value in [('agents', []), ('first', True), ('demand', False), ('ordered', False),
                             ('invert', True), ('replay', False), ('short_orders', False),
                             ('map_owned', False), ('answers', '1'*64)]:
            with self.subTest(field=field), self.assertRaises(ValueError):
                bad = deepcopy(r['data'])
                bad['first_turn'][field] = value
                m.validate(bad, r['load'], r['mode'], r['case'])
        for bad in (dict(r, case='long'), dict(r, case='live'), run()):
            with self.assertRaises(ValueError):
                m.costs(bad)

    def test_reversal_does_not_relax_ordinary_callback_checks(self):
        r = run()
        d = r['data']
        d['first_turn']['events'][34*8+1] = 21
        with self.assertRaises(ValueError):
            m.owners.intervals(d, r['trace'], r['spans'])
        m.owners.intervals(d, r['trace'], r['spans'], reverse=True)
        d['first_turn']['events'][35*8+1] = 21
        with self.assertRaises(ValueError):
            m.owners.intervals(d, r['trace'], r['spans'], reverse=True)


class Schedules(unittest.TestCase):
    def test_controls_five_pairs_and_fixed_audits(self):
        controls = [baseline(i, True, False) for i in range(2)]
        deep = [run(i+2, mode.endswith('owned')) for i, mode in enumerate(m.PROOF)]
        pairs = [run(i+6, side == 'owned', False, cold=i in (4, 5)) for i, side in enumerate(m.b.SERIES['pairs'])]
        result = m.reconcile(controls, deep, pairs)
        self.assertEqual(len(result['metrics']['turn25.total']['savings']), 5)
        self.assertEqual(len(result['trial']['vehicle']), 5)
        self.assertEqual(len(result['original']['turn25']), 2)
        self.assertEqual(result['allocation'][0]['measurements']['turn25.total'][0],
                         result['matched'][0]['reference']['total'])
        self.assertEqual([r['cold'] for r in result['allocation']], [False, True, False, False, False])
        self.assertEqual([r['turn'] for r in result['matched']], [25]*5)
        with self.assertRaises(ValueError):
            m.reconcile(controls, deep, pairs[:4]+[run(10, True, False)]+pairs[5:])
        self.assertEqual(result['metrics']['turn25.total']['clears'], 0)
        for changes in (dict(pin=m.RECORDED), dict(case='long'), dict(load='small'),
                        dict(mode='owned'), dict(start=deep[-1]['end']-1)):
            with self.assertRaises(ValueError):
                m.reconcile(controls, deep, [dict(pairs[0], **changes), *pairs[1:]])
        with self.assertRaises(ValueError):
            m.reconcile(controls, deep, pairs[:-1])
        deep[2]['data']['first_turn']['agents'][69*36+15] = 1
        with self.assertRaises(ValueError):
            m.reconcile(controls, deep, pairs)

    def test_matching_movement_cannot_hide_different_work(self):
        group = [run(i, mode.endswith('owned')) for i, mode in enumerate(m.PROOF)]
        group[2]['data']['preparation']['rows'][25] -= 1
        report = m.observed(group)
        self.assertFalse(report['timed'])
        self.assertFalse(report['observations'][2]['service'])
        self.assertTrue(report['observations'][2]['same_actors'])
        with self.assertRaises(ValueError):
            m.observed(group[:-1])


if __name__ == '__main__':
    unittest.main()
