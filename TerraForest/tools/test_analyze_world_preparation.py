# SPDX-License-Identifier: 0BSD
"""Offline invariants for first use, catch-up turns and population changes."""
from copy import deepcopy
import unittest
from unittest.mock import patch

import analyze_world_preparation as x
from test_analyze_world_draw import data as draw_data


def receipt(frame, us, *, peak=0, misses=0):
    return [frame, us, 750 - us, max(peak, us), misses, 0, 0, 0, us, *([0]*7), 1, *([0]*15)]


def fixture(side, deep, load):
    pressure = load == 'pressure'
    d = draw_data(True, deep, load)
    h = d['handoff']
    h['draw'] = 9
    if side:
        d.update(static_work=x.STATIC.copy(), digest=x.WORLD)
        if pressure:
            p = d['publication']
            p['work'][4:] = [0, 459]
            if deep:
                p.update(audit='b'*64, bursts=[v for burst in x.WARM.values() for v in burst])
    q = d['preparation'] = dict(
        trial=side, released=True, requests=int(side), avoidance=2*int(side),
        independent=[50, 100, 0, 0, -12, 1], catalogue_us=3*int(pressure),
        rows=[], guest=[0]*240, joined=[0]*120,
    )
    if deep:
        if pressure:
            q.update(exhausted=[1, 0, 0], canceled=True)
        q['independent_proof'] = [144, 46, 'b7d9b89204f53101e6fb41659079a0a4e96df00b95379897905ce9400193143d']
        h['corridors'] = [
            ['walk', 'a'*64, 3*int(side), [2, 0]], ['two', 'b'*64, 0, [4, 0]],
            ['provider', 'c'*64, 0, [2, 324]], ['blocked', 'd'*64, 0, [1, 0]],
            ['coverage', 'e'*64, 3*int(side), [3, 0]],
        ]
    definitions, visits = ((4, 256) if pressure else (3, 6)) if side else (0, 0)
    q['receipt'] = [9, 20, 730, 20, 0, definitions, visits, int(side), 16, 0, 0, 0, 0, 0, 2, 2,
                    1, 0, 0, 0, 0, 0, 1 + int(pressure), 1, 0, 0, 0, 0, 0, 0, definitions, 0]
    frames = d['samples'][1:96*27:27] + h['fresh'][1::26]
    previous = q['receipt']
    for i, frame in enumerate(frames, 1):
        for turn, now in ([(0, frame - 1), (i, frame)] if i == 97 else [(i, frame)]):
            active = int(turn not in x.SUSPENDED)
            us = [0, 2, active, active, 0, 1, 0, 0]
            counters = us + list(x.calls(turn, pressure, side)) + list(x.units(turn, pressure, side))
            if previous[0] == now:
                counters = [a + b for a, b in zip(counters, previous[8:], strict=True)]
            total = sum(counters[:8])
            previous = [now, total, 750 - total, 20, 0, definitions, visits, int(side)] + counters
            if turn == 0:
                q['duplicate'] = previous
            else:
                q['rows'].extend(previous)
                if side:
                    q['joined'][turn - 1] = x.JOINED.get(turn, 0)
                if not active and turn <= 96:
                    d['draw_cost']['rows'][19*(turn - 1) + 17] = 0
    return d


def run(i=0, side=True, deep=True, load='pressure'):
    d = fixture(side, deep, load)
    mode = ('deep-' if deep else '') + ('owned' if side else 'reference')
    trace, spans = x.validate(d, load, mode)
    return dict(id=str(i + 100), start=2*i + 1, end=2*i + 2, data=d, trace=trace, spans=spans,
                rss=1000, private=2000, pin=x.FROZEN, mode=mode, load=load)


class DrawCounter(unittest.TestCase):
    def test_exact_limit_and_first_crossing_only(self):
        full = receipt(30, 750)
        over = receipt(30, 753, misses=1)
        over[16] = 2
        more = receipt(30, 770, misses=1)
        more[16] = 3
        self.assertEqual(x.delta(full, None, 30)[0], 750)
        self.assertEqual(x.delta(over, full, 30)[0], 3)
        self.assertEqual(x.delta(more, over, 30)[0], 17)
        self.assertEqual(x.delta(receipt(31, 1, peak=770, misses=1), more, 31)[0], 1)
        more[4] = 2
        with self.assertRaises(ValueError):
            x.delta(more, over, 30)

    def test_wrong_counter_frame_or_sign(self):
        for index in (0, 1, 2, 3, 4, 8, 16):
            row = receipt(22, 280)
            row[index] -= 1
            with self.assertRaises(ValueError, msg=str(index)):
                x.delta(row, None, 22)
        with self.assertRaises(ValueError):
            x.delta(receipt(21, 300), receipt(22, 280), 21)

    def test_no_reset_in_catch_up(self):
        with self.assertRaises(ValueError):
            x.delta(receipt(22, 100, peak=600), receipt(22, 600), 22)

    def test_nested_markers_and_shared_deadline(self):
        owners = dict(resident=80, settlement=40, guest=30, publish=100, focus=25, input=10, spent=699)
        turns = [(dict(turn=t, draw=15, collision=cost), owners) for t, cost in ((43, 3400), (44, 1101))]
        ledger = x.charge((8, 2000), 450, 85, turns)
        self.assertEqual(ledger[8], dict(admission=3300, turns=[], total=3300))
        self.assertEqual(ledger[15], dict(admission=0, turns=[43, 44], resident=1600, settlement=800,
                                       guest=600, collision=4501, book=6990, total=7501))

    def test_service_calendar(self):
        self.assertEqual(x.units(43, True, True)[1:4], (12, 1, 1))
        self.assertEqual(x.units(44, True, True)[4], 135)
        self.assertEqual(x.calls(44, True, True)[4:], (1, 3, 0, 1))
        self.assertEqual(x.calls(44, True, False)[4:], (0, 3, 0, 2))
        self.assertEqual(x.units(55, False, True)[1:4], (0, 11, 11))
        self.assertEqual(x.units(34, False, True)[1:4], (0, 0, 1))
        for tick in (40, 41, 42, 97, 98, 99):
            self.assertEqual(x.calls(tick, False, True)[2:4], (0, 0))
        self.assertEqual(x.units(100, False, True)[1:4], (10, 1, 1))


class PreparationChecks(unittest.TestCase):
    def test_both_sizes_and_audits(self):
        for load in ('small', 'pressure'):
            for deep in (True, False):
                a, d = (run(0, side, deep, load) for side in (False, True))
                x.compare(a['data'], d['data'])
                self.assertEqual(len(x.costs(d)['combined']), 96)
                for data in (a['data'], d['data']):
                    self.assertEqual([sum(pool) for pool in x.service(data)], [47, 24, 25])

    def test_audit_and_timing_are_separate(self):
        d = fixture(True, False, 'pressure')
        for k in ('independent_proof', 'exhausted', 'canceled'):
            altered = deepcopy(d)
            altered['preparation'][k] = True
            with self.assertRaises(ValueError, msg=k):
                x.validate(altered, 'pressure', 'owned')

    def test_coincidence_of_misses_is_reported_once(self):
        sample = x.costs(run())
        row = sample['combined'][sample['steps'][42]['draw']]
        self.assertEqual(row['turns'], [43, 44])
        row.update(book=7500, total=7501)
        result = x.report([sample], [0])
        self.assertEqual(result['draws'], 96)
        self.assertEqual(result['combined_deadline']['count'], 120)
        self.assertEqual(result['late_draws'], result['overlap'])
        self.assertFalse(result['late_book'])

    def test_prepared_resources_and_release(self):
        for k, value in [('trial', False), ('released', False), ('requests', 0), ('avoidance', 1),
                        ('canceled', False), ('exhausted', [1, 1, 1]), ('independent_proof', [144, 45, '2'*64])]:
            d = fixture(True, True, 'pressure')
            d['preparation'][k] = value
            with self.assertRaises(ValueError, msg=k):
                x.validate(d, 'pressure', 'deep-owned')

    def test_hidden_or_double_billed_admission(self):
        for k, pos in [('receipt', 5), ('receipt', 6), ('receipt', 7), ('receipt', 22),
                      ('receipt', 30), ('independent', 0), ('independent', 1), ('duplicate', 17)]:
            d = fixture(True, True, 'pressure')
            d['preparation'][k][pos] = 0
            with self.assertRaises(ValueError, msg=k + str(pos)):
                x.validate(d, 'pressure', 'deep-owned')
        d = fixture(True, True, 'small')
        d['preparation']['catalogue_us'] = 1
        with self.assertRaises(ValueError):
            x.validate(d, 'small', 'deep-owned')

    def test_lost_work_and_false_join(self):
        for i, col in [(1, 25), (34, 27), (44, 20), (55, 26), (100, 25), (119, 27)]:
            d = fixture(True, False, 'pressure')
            d['preparation']['rows'][(i - 1)*32 + col] -= 1
            with self.assertRaises(ValueError):
                x.validate(d, 'pressure', 'owned')
        for i in (0, 1, 42, 99):
            d = fixture(True, False, 'pressure')
            d['preparation']['joined'][i] += 1
            with self.assertRaises(ValueError):
                x.validate(d, 'pressure', 'owned')

    def test_terrain_contacts_and_same_burst_order(self):
        for k in ('membership', 'contact'):
            a = fixture(False, True, 'pressure')
            d = fixture(True, True, 'pressure')
            d['draw_cost'][k] = 'a'*64
            with self.assertRaises(ValueError):
                x.compare(a, d)
        d = fixture(True, True, 'pressure')
        copy = deepcopy(d)
        copy['publication']['audit'] = 'f'*64
        with self.assertRaises(ValueError):
            x.compare(d, copy)

    def test_no_reuse_across_obstacle_caller_or_callback(self):
        for index in (1, 2, 3):
            d = fixture(True, True, 'pressure')
            d['handoff']['corridors'][index][2] = 1
            with self.assertRaises(ValueError):
                x.validate(d, 'pressure', 'deep-owned')
        a = fixture(False, True, 'small')
        d = fixture(True, True, 'small')
        d['handoff']['corridors'][0][1] = '5'*64
        with self.assertRaises(ValueError):
            x.compare(a, d)

    def test_missing_pool_or_out_of_scope_charges(self):
        for k in ('rows', 'guest', 'duplicate', 'joined', 'receipt', 'independent'):
            d = fixture(True, False, 'small')
            d['preparation'][k].pop()
            with self.assertRaises(ValueError):
                x.validate(d, 'small', 'owned')
        d = fixture(True, False, 'small')
        d['preparation']['guest'][0] = 20
        with self.assertRaises(ValueError):
            x.validate(d, 'small', 'owned')

    def test_missing_sessions_or_unpinned_build(self):
        with patch.object(x.draw, 'archived', return_value=({'previous':['101']}, [])):
            with self.assertRaises(ValueError):
                x.series('101', 'original', 'small', None)
        with patch.object(x.draw, 'archived', return_value=({}, [x.b.MARK])), \
                patch.object(x.scene, 'session', return_value='f'*64):
            with self.assertRaises(ValueError):
                x.read('101', [], 'pressure', 'owned', None)
        with self.assertRaises(ValueError):
            x.reconcile([], [], [])

    def test_setup_transfer_respects_both_draws(self):
        step = dict(resident_planning=4000, actor_planning=400, collision=2239)
        owners = dict(resident=487, settlement=57, guest=241, search=86)
        model = x.first_use(3443, step, owners)
        self.assertEqual(model['observed'], 10089)
        self.assertEqual(model['earlier_if_moved'], 6033)
        self.assertEqual(model['live_if_moved'], 7499)
        self.assertEqual(model['margin_if_moved'], 1)
        self.assertEqual(x.first_use(5000, step, owners)['margin_if_moved'], -90)
        owners.update(resident=1)
        with self.assertRaises(ValueError):
            x.first_use(3443, step, owners)

    def test_step_excludes_credit_from_other_turns(self):
        step = dict(turn=16, total=31336, to_signal=30146, collision=514, completion=25586)
        owners = dict(resident=25, settlement=2, guest=3, spent=640)
        residual = x.residual(step, owners)
        self.assertEqual(residual['charged'], 814)
        self.assertEqual(residual['outside'], 30522)
        self.assertEqual(residual['before_inspection'], 29332)

    def test_combined_deadline_includes_floor(self):
        r = run()
        r['data']['handoff']['fresh'][-5] += 30000
        # Isolate the calculation from the independent interval-order check.
        report = x.report([x.costs(r)], [0])
        self.assertEqual(report['full']['over'], 0)
        self.assertEqual(report['combined_deadline']['over'], 1)
        self.assertEqual(report['step_overruns'][0]['turn'], 120)

    def test_service_is_per_turn(self):
        for side in (True, False):
            d = fixture(side, False, 'small')
            resident, local, guest = x.service(d)
            self.assertEqual(resident[42:44], [12, 0])
            self.assertEqual(local[42:44], [1, 0])
            self.assertEqual(guest[42:44], [1, 0])
            self.assertEqual(guest[54:56], [11, 0])
            self.assertEqual(guest[96:100], [0, 0, 0, 1])

    def test_admission_is_included_only_once(self):
        r = run()
        s = x.costs(r)
        self.assertEqual(s['metrics']['shared.admission'], (280, 1))
        self.assertEqual(s['metrics']['shared.admit_step'], (280 + s['steps'][0]['total'], 1))
        total = sum(row['total'] for row in s['steps'] + s['fresh'])
        total += r['data']['publication']['setup'][0] + 200 + 50 + 300
        self.assertEqual(s['metrics']['shared.load_and_run'], (total, 1))

    def test_prepared_shapes_do_not_change_attachment_count(self):
        a = fixture(False, True, 'pressure')
        for col in (0, 1, 2, 3, 4, 5):
            d = fixture(True, True, 'pressure')
            d['publication']['work'][col] += 1
            with self.assertRaises(ValueError):
                x.compare(a, d)

    def test_keeps_older_policy_strict(self):
        for load in ('small', 'pressure'):
            d = fixture(True, True, load)
            with self.assertRaises(ValueError):
                x.draw.validate(d, load, 'deep-owned')
            with self.assertRaises(ValueError):
                x.validate(d, load, 'not-owned')
            d['static_work'] = x.b.STATIC_WORK.copy()
            with self.assertRaises(ValueError):
                x.validate(d, load, 'deep-owned')

    def test_independent_sequence_requires_fixed_order_and_build(self):
        controls = [run(i, True, False) for i in range(2)]
        for control in controls:
            control['pin'] = x.draw.FROZEN
        deep = [run(2 + i, i >= 2) for i in range(4)]
        pairs = [run(6 + i, m == 'owned', False) for i, m in enumerate(x.b.SERIES['pairs'])]
        self.assertEqual(x.reconcile(controls, deep, pairs)['trial']['draws'], 480)
        changed = deepcopy(pairs)
        changed[2]['pin'] = '0'*64
        with self.assertRaises(ValueError):
            x.reconcile(controls, deep, changed)
        changed = deepcopy(pairs)
        changed[2]['mode'] = 'owned'
        with self.assertRaises(ValueError):
            x.reconcile(controls, deep, changed)
        pairs[3]['start'] = pairs[2]['start']
        with self.assertRaises(ValueError):
            x.reconcile(controls, deep, pairs)


if __name__ == '__main__':
    unittest.main()
