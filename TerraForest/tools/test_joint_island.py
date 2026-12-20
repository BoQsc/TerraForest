# SPDX-License-Identifier: 0BSD
"""Offline negative checks on the island selection, accounting and wake protocol."""
from copy import deepcopy
import json
import unittest

import read_joint_island as island
import run_joint_piles as trial


def sample():
    rows = [
        [5, 120, 112, 8, 0, 0, 3, 5, 0, 2, 1, 5, .012, .023, 19, [15]*8, 1, 0, .03, .12],
        [727, 17, 14, 3, 2, 2, 2, 3, 3, 1, 0, 0, .001, .02, 2, [15, 2]+[0]*6, 0, 0, .01, .01],
        [728, 30, 28, 2, 0, 0, 1, 4, 0, 1, 0, 0, .002, .01, 3, [15, 15]+[0]*6, 0, 0, .02, .01],
        [967, 120, 112, 8, 0, 0, 1, 6, 0, 1, 0, 0, .002, .02, 6, [15]*8, 0, 0, .02, .01]]
    t = dict.fromkeys((*island.COUNTS, *island.VALUES), 0)
    t.update({k: sum(row[i] for row in rows) for i, k in enumerate(island.SUMS, 1)})
    t.update(version=3, active=1, fault=0, fault_frame=0, spaces=1089, bound=1082, frames=4,
             first=5, last=967, partial_frames=1, first_partial=727, last_partial=727, after_partial=2,
             peak_active=120, union_actors=255, islands=4, velocity=64, position=32, split=24,
             passes=7, stalled=1, backtracks=3, factors=48, angles=672, rotations=9, pairs=70,
             points=127, same=8, cross=8, plane=2, vertices=630, limits=4, plane_min=-.12, plane_max=0.,
             slop=.02, gap_out=.012, depth_out=.023, pair_out=.03, angle_out=.12, gain=.014,
             smallest=.25, ns=[1, 4, 5, 21, 19], bytes=255888, scratch=104112,
             guard=dict(seen=30, deep=5, vertices=60, pairs=1, points=3, ground=0, ns=40,
                        depth=.448, excess=.44))
    return rows, t


def log(rows, t):
    return 'TF_JOINT '+json.dumps(t)+'\nTF_CONTACT_HISTORY '+json.dumps(rows)+'\n'


class IslandTests(unittest.TestCase):
    def test_partial_record_and_nested_clocks(self):
        rows, t = sample()
        text = log(rows, t)+'PHYSICAL_PARTIAL [722,727,6,"Head",1]\n'
        data = dict(steps=1082, cases=[1, 2, 3], failure=[])
        self.assertEqual(trial.telemetry(text, 'partial_island'), t)
        island.check_run(text, t, 'partial_island', 'ground_pile', data)
        self.assertRaises(ValueError, island.check_run, text, t, 'island', 'ground_pile', data)
        self.assertRaises(ValueError, island.check_run, log(rows, t), t, 'partial_island', 'ground_pile', data)
        repeat = deepcopy(t)
        repeat['ns'][0] += 5
        repeat['guard']['ns'] += 3
        self.assertEqual(island.traversal_data(repeat), island.traversal_data(t))
        repeat['guard']['points'] -= 1
        self.assertNotEqual(island.traversal_data(repeat), island.traversal_data(t))

    def test_reject_bad_counts_or_numerics(self):
        rows, t = sample()
        for field in ('velocity', 'position', 'split', 'frames', 'passes', 'edges', 'partial', 'last',
                      'self', 'ground', 'stalled', 'gap_out', 'angle_out', 'linear_error', 'drift',
                      'fault', 'after_partial', 'unresolved', 'downward', 'free_ends'):
            with self.subTest(field=field):
                self.assertRaises(ValueError, trial.telemetry, log(rows, t | {field:t[field]+1}), 'island')
        for k, v in [('points', 5), ('excess', .001), ('ns', -1), ('depth', float('nan'))]:
            self.assertRaises(ValueError, trial.telemetry, log(rows, t | {'guard':t['guard'] | {k:v}}), 'island')

    def test_no_phantom_participants(self):
        for i, value in [(0, 5), (1, 16), (4, 3), (6, 0), (12, .09), (14, 0), (15, [17]+[0]*7)]:
            rows, t = sample()
            rows[1][i] = value
            self.assertRaises(ValueError, trial.telemetry, log(rows, t), 'island')

    def test_control_cannot_contain_treatment(self):
        rows, t = sample()
        self.assertRaises(ValueError, trial.telemetry, log(rows, t), 'control')
        t.update(dict.fromkeys((*island.COUNTS, *island.VALUES), 0))
        t.update(active=0, plane_min=0, guard=dict.fromkeys(t['guard'], 0), ns=[0]*5)
        self.assertEqual(trial.telemetry('TF_JOINT '+json.dumps(t), 'control'), t)
        t['guard']['seen'] = 1
        self.assertRaises(ValueError, trial.telemetry, 'TF_JOINT '+json.dumps(t), 'partial_control')

    def test_incomplete_or_wrong_protocol(self):
        for room, private, protocol in [('pile', True, 'island_wake'), ('pile', False, 'island'),
                                        ('ground_pile', True, 'coupled')]:
            self.assertRaises(ValueError, trial.batch, room, private, [], protocol)


if __name__ == '__main__':
    unittest.main()
