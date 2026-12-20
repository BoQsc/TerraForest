# SPDX-License-Identifier: 0BSD
"""Offline first-use, physical publication and completion checks."""
from copy import deepcopy
import unittest

import analyze_first_turn as m
from test_analyze_world_preparation import run as prepared


def run(i=0, side=True, deep=True, load='pressure', *, cold=False):
    r = prepared(i, True, deep, load)
    r.update(mode=('deep-' if deep else '') + ('owned' if side else 'reference'), pin=m.FROZEN)
    d, rows = r['data'], r['trace']
    h = d['handoff']
    h['admission_faults'] = 3
    f = d['first_turn'] = dict(first=side, nearby=False, answers=m.ANSWERS, map_owned=side,
                               map_us=int(side), events=[], registration=[])
    if cold:
        q = d['preparation']
        q.update(avoidance=0, requests=0)
        h['prepare'][0] = 7800
        q['receipt'][:7] = [9, 751, -1, 751, 1, 0, 0]
        q['receipt'][8] += 731
        q['receipt'][30] = 0
        for seq in (q['duplicate'], q['rows']):
            for t in range(0, len(seq), 32):
                seq[t+3:t+7] = [751, 1, 0, 0]
        d.update(digest=m.scene.WORLD, static_work=list(m.b.STATIC_WORK))
        if load == 'pressure':
            p = d['publication']
            p['work'] = [sum(col) for col in zip(*m.draw.EVENTS.values())]
            if deep:
                p['bursts'] = [v for burst in m.draw.EVENTS.values() for v in burst]
    fresh = m.b.rows(h['fresh'], 26, 24)
    for t, row in enumerate(list(rows[:96])+fresh, 1):
        order = m.callback_order(t)
        x = row[10] + (55 if t <= 96 else 0)
        f['events'] += [row[0], order] + ([x, 20, 0, 3, 5, x+1] if order else [0]*6)
    count = (16 if load == 'pressure' else 2) if side and not cold else 0
    parts = {0: 0, 2: 6, 16: 62}[count]
    live = 0
    for t, (n, k) in zip(m.WATCH, m.LIVE[load], strict=True):
        used, claimed = (count, parts) if t else (0, 0)
        if count == 16 and t in (1, 2):
            used, claimed = 12, 46
        if t and n != f['registration'][-4]:
            live += 2
        f['registration'] += [count, parts, used, claimed, count-used, 0, int(bool(count)), n, k, live, live//2]
    if deep:
        f['guest'] = [267, 14, 14, 253, 253, 0, 18, 16] if side else [267, 0, 0, 0, 0, 0, 18, 16]
        f['local'] = [243, 13, 13, 230, 230, 0, 15, 14] if side else [243, 0, 0, 0, 0, 0, 15, 14]
        if load == 'pressure':
            f['withdrawal'] = [3, 1, 2, 0, 2, True] if side else [0, 0, 0, 0, 2, True]
    m.validate(d, load, r['mode'])
    return r


class Completion(unittest.TestCase):
    def test_exact_partition_and_suspension(self):
        sample = m.costs(run())
        rows = sample['answers']
        self.assertEqual(len([s for s in rows if s]), 114)
        self.assertIsNone(rows[39])
        self.assertIsNone(rows[96])
        self.assertEqual((rows[0]['answer'], rows[0]['tail']), (55, 45))
        self.assertEqual((rows[0]['answer_cycles'], rows[0]['tail_cycles']), (20, 30))
        self.assertEqual(rows[0]['tail_switches'], 1)
        self.assertIsNone(rows[99]['tail_switches'])
        self.assertEqual(rows[99]['tail_cycles'], 10)
        self.assertEqual(sample['metrics']['startup.answered.tail'], (93*45+21, 114))
        self.assertEqual(sample['metrics']['startup.active.completion'][1], 120)

    def test_reject_other_turn_or_unbounded_read(self):
        r = run()
        for i, v in [(0, 8), (1, 12), (2, r['trace'][0][10]-1), (3, 51), (4, 2), (5, -1),
                     (6, -1), (7, r['trace'][0][11]+1), (8*31+1, 21), (8*39+3, 1),
                     (8*96+1, 1), (8*99+3, 31)]:
            d = deepcopy(r['data'])
            d['first_turn']['events'][i] = v
            with self.assertRaises(ValueError, msg=str(i)):
                m.completion(d, r['trace'], r['spans'])

    def test_wrong_owner_or_velocity(self):
        d = run()['data']
        for field, value in [('first', False), ('nearby', True), ('answers', 'a'*64),
                             ('map_us', 0), ('map_us', 3), ('map_owned', False)]:
            other = deepcopy(d)
            other['first_turn'][field] = value
            with self.assertRaises(ValueError, msg=field):
                m.validate(other, 'pressure', 'deep-owned')
        d['handoff']['admission_faults'] = -1
        with self.assertRaises(ValueError):
            m.validate(d, 'pressure', 'deep-owned')


class PhysicalWork(unittest.TestCase):
    def test_immutable_live_calendar(self):
        for load in ('small', 'pressure'):
            base = m.costs(run(load=load, side=False))
            trial = m.costs(run(load=load))
            self.assertEqual(base['registration'], trial['registration'])
            self.assertEqual(base['reserved'], 0)
            self.assertEqual(trial['reserved'], 16 if load == 'pressure' else 2)
            self.assertEqual(trial['metrics']['startup.first.with_detached'], (30, 1))
            self.assertEqual(trial['metrics']['startup.first.space'], (10, 1))

    def test_reject_body_or_cost_understatement(self):
        r = run()
        for index in (*range(11), *(11+j for j in (2, 3, 4, 5, 6, 7, 8, 10)), 88+9):
            d = deepcopy(r['data'])
            d['first_turn']['registration'][index] += 3
            with self.assertRaises(ValueError, msg=str(index)):
                m.registration(d, r['trace'], 'pressure', True)

    def test_reject_missed_support_or_cleanup(self):
        d = run()['data']
        for key in ('local', 'guest', 'withdrawal'):
            for i in range(len(d['first_turn'][key])):
                other = deepcopy(d)
                other['first_turn'][key][i] += 1
                with self.assertRaises(ValueError, msg=key+str(i)):
                    m.planning(other, 'pressure', True)
        light = run(deep=False)['data']
        light['first_turn']['local'] = d['first_turn']['local']
        with self.assertRaises(ValueError):
            m.planning(light, 'pressure', True)

    def test_combined_opening_is_only_a_lower_bound(self):
        r = run(load='small')
        total = m.costs(r)['metrics']['shared.admit_first'][0]
        r['data']['handoff']['prepare'][0] += 15000-total
        cost = m.costs(r)
        self.assertEqual(cost['startup_excess'], 0)
        self.assertGreater(cost['combined'][9]['total'], 7500)
        r['data']['handoff']['prepare'][0] += 1
        self.assertEqual(m.costs(r)['startup_excess'], 1)

    def test_expired_optional_work_keeps_full_service_and_cost(self):
        for load in ('small', 'pressure'):
            base = run(load=load, side=False)
            for side in (True, False):
                trial = run(load=load, side=side, cold=True)
                m.compare(base['data'], trial['data'])
                s = m.costs(trial)
                self.assertEqual(s['reserved'], 0)
                admission = s['combined'][9]
                self.assertGreater(admission['total'], m.draw.ALLOWANCE)
                self.assertEqual(admission['book'], 7510)
                with self.assertRaises(ValueError):
                    m.prep.validate(trial['data'], load, 'deep-owned')
                with self.assertRaises(ValueError):
                    m.validate(trial['data'], load, 'deep-reference' if side else 'deep-owned')

    def test_reject_unexplained_or_incomplete_cold_work(self):
        r = run(cold=True)
        for key in ('avoidance', 'requests'):
            d = deepcopy(r['data'])
            d['preparation'][key] = 3
            with self.assertRaises(ValueError):
                m.validate(d, 'pressure', 'deep-owned')
        d = deepcopy(r['data'])
        d['preparation']['receipt'][1:5] = [749, 1, 749, 0]
        d['preparation']['receipt'][8] -= 2
        with self.assertRaisesRegex(ValueError, 'Unproven cold'):
            m.validate(d, 'pressure', 'deep-owned')
        for field in ('joined', 'rows'):
            d = deepcopy(r['data'])
            d['preparation'][field][0] -= 1
            with self.assertRaises(ValueError):
                m.validate(d, 'pressure', 'deep-owned')
        d = deepcopy(r['data'])
        d['first_turn']['registration'][11+7] -= 1
        with self.assertRaises(ValueError):
            m.validate(d, 'pressure', 'deep-owned')


class PairedEvidence(unittest.TestCase):
    def test_nearby_only_valid_with_alternate_evidence(self):
        r = run(load='small')
        d = r['data']
        d['first_turn']['nearby'] = True
        with self.assertRaises(ValueError):
            m.nearby(d, 'deep-owned')
        d['digest'], d['snapshot_hash'], d['first_turn']['answers'], *edit = m.NEAR
        d['handoff']['edit'][4:] = edit
        m.nearby(d, 'deep-owned')
        d['handoff']['support'][10] += 1
        with self.assertRaises(ValueError):
            m.nearby(d, 'deep-owned')
        d['handoff']['support'][10] -= 1
        with self.assertRaises(ValueError):
            m.costs(r)
        with self.assertRaises(ValueError):
            m.validate(d, 'small', 'deep-owned')

    def test_reconcile_complete_series(self):
        controls = [prepared(i, True, False) for i in range(2)]
        deep = [run(i+2, i >= 2, cold=i == 0) for i in range(4)]
        pairs = [run(i+6, side == 'owned', False, cold=i == 4)
                 for i, side in enumerate(m.b.SERIES['pairs'])]
        result = m.reconcile(controls, deep, pairs)
        self.assertEqual(result['trial']['answered'], 570)
        self.assertEqual(result['trial']['unsplit'], 30)
        self.assertEqual(result['trial']['draws'], 480)
        self.assertEqual(len(result['trial']['late_draws']), 1)
        self.assertTrue(result['audits'][0]['cold'])
        self.assertEqual(result['metrics']['startup.answered.tail']['candidate'], (93*45+21)/114)
        with self.assertRaises(ValueError):
            m.reconcile(controls, deep, pairs[1:])
        for key, bad in [('mode', 'reference'), ('pin', 'b'*64), ('load', 'small'), ('start', 1)]:
            invalid = deepcopy(pairs)
            invalid[3][key] = bad
            with self.assertRaises(ValueError, msg=key):
                m.reconcile(controls, deep, invalid)
        pairs[-1]['data']['first_turn']['answers'] = 'a'*64
        with self.assertRaises(ValueError):
            m.reconcile(controls, deep, pairs)

    def test_late_turn_keeps_whole_envelope(self):
        r = run(deep=False)
        row = list(r['trace'][0])
        row[13] += 30000
        r['trace'][0] = tuple(row)
        s = m.costs(r)
        event, = s['events']
        self.assertEqual(event['total'], 31000)
        self.assertEqual(event['answer'] + event['tail'], event['completion'])
        self.assertEqual(event['other'] + event['answer'] + event['charged'], 31000)
        self.assertEqual(event['inspection'] + event['signal'], event['total'])


if __name__ == '__main__':
    unittest.main()
