# SPDX-License-Identifier: 0BSD
"""Offline invariants for the navigator support comparison."""
from copy import deepcopy
import unittest

import analyze_support_replay as support


def stream(extended=True, physical=False):
    data = dict(requests=100, passes=3, edits=2, global_edits=1, initial_entries=0,
                overflow=False, ok=True, hits=30, errors=0, empty=1, repeat_from_seed=0,
                trace_bytes=34308096, sort_bytes=400, table_bytes=3145728,
                misses=dict(zip(support.CAUSES, (20, 10, 12, 0, 8, 2, 18))),
                answer_changes=dict(zip(support.CAUSES, (0, 0, 0, 0, 4, 1, 0))),
                key_order='abc', answers='876', decisions='a', trials=[])
    if extended:
        data.update(scoped_policies=1, real_casts=physical, history_bytes=452, occupied=25,
                    repeat_distances=[11, 12, 17, 0])
    for i, mode in enumerate((1, 1) + (1, 4, 1, 16)*3 if extended else support.ORDER):
        gained, lost, probes = {1:(0, 0, 100), 4:(8, 1, 301), 16:(11, 0, 100)}[mode]
        row = dict(ways=4 if mode == 4 else 1, hits=30+gained-lost, gained=gained, lost=lost,
                   slot_errors=0, probes=probes, writes=70, changed=0, cycles=99+i,
                   cpu_us=0, wall_ns=1000+i)
        if extended:
            row.update(history=16 if mode == 16 else 0, casts=100-row['hits'] if physical else 0,
                       checks=15 if mode == 16 else 0)
        data['trials'].append(row)
    return data


class ReplayTests(unittest.TestCase):
    def test_controls_and_adjacent_pairs(self):
        for extended in (False, True):
            result = support.audit(stream(extended))
            self.assertEqual(result['comparison']['net_hits'], 7)
            self.assertEqual(result['comparison']['fewer_casts_percent'], 10)
            self.assertEqual(result['comparison']['timing']['cycles']['extra'], [1]*3)
            self.assertEqual('history' in result, extended)
        self.assertEqual(result['history']['net_hits'], 11)
        self.assertEqual(result['history']['timing']['cycles']['direct'], [103, 107, 111])

    def test_incomplete_streams(self):
        for patch in (dict(errors=1), dict(overflow=True), dict(hits=31), dict(answers=''),
                      dict(requests=100.), dict(repeat_distances=[40, 0, 0, 1]), dict(occupied=0),
                      dict(history_bytes=800), dict(global_edits=0), dict(sort_bytes=0),
                      dict(scoped_policies=2), dict(passes=0)):
            with self.subTest(patch=patch), self.assertRaises(ValueError):
                support.audit({**stream(), **patch})
        for row, patch in ((0, dict(gained=1)), (3, dict(lost=2)), (4, dict(ways=4)),
                           (5, dict(history=0)), (5, dict(checks=0)), (5, dict(slot_errors=1)),
                           (7, dict(writes=69)), (0, dict(cycles=0)), (0, dict(changed=1))):
            data = stream()
            data['trials'][row].update(patch)
            with self.subTest(row=row, patch=patch), self.assertRaises(ValueError):
                support.audit(data)
        data = stream()
        data['trials'] = data['trials'][:8]
        with self.assertRaises(ValueError):
            support.audit(data)

    def test_real_cast_scope(self):
        data = stream(physical=True)
        self.assertEqual(support.audit(data, physical=True)['history']['work'][16]['casts'], 59)
        with self.assertRaises(ValueError):
            support.audit(data)
        data['trials'][5]['casts'] = 0
        with self.assertRaises(ValueError):
            support.audit(data, physical=True)
        with self.assertRaises(ValueError):
            support.audit(stream(), physical=True)

    def test_answer_divergence_is_visible(self):
        data = stream()
        for row in data['trials']:
            if row['history']:
                row['changed'] = 1
        self.assertFalse(support.audit(data)['history']['matches_recorded_answers'])

    def test_scoped_comparison_keeps_controls_and_records_divergence(self):
        data = stream()
        pairs = data['scoped_pairs'] = deepcopy(data['trials'][4:6] * 3)
        for row in pairs[1::2]:
            row.update(scoped=True, gained=12, hits=42, changed=1)
        result = support.audit(data)
        self.assertFalse(result['scoped']['matches_recorded_answers'])
        self.assertEqual(result['scoped']['net_hits'], 12)
        self.assertEqual(result['history']['net_hits'], 11)
        with self.assertRaises(ValueError):
            support.audit(dict(data, scoped_policies=0))
        pairs[3].pop('scoped')
        with self.assertRaises(ValueError):
            support.audit(data)
        pairs.pop()
        with self.assertRaises(ValueError):
            support.audit(data)

    def test_against_planner(self):
        plan = dict(ticks=3, totals=dict(support_rays=100, support_cache_hits=30, support_raycasts=70))
        self.assertEqual(support.audit(stream(), plan)['casts'], 70)
        for k in plan['totals']:
            bad = deepcopy(plan)
            bad['totals'][k] += 1
            with self.assertRaises(ValueError):
                support.audit(stream(), bad)
        with self.assertRaises(ValueError):
            support.audit(stream(), dict(plan, ticks=2))

    def test_pair_keeps_operations_and_order(self):
        left = dict(check='one', engine='a', native='b', test='c', replay=support.audit(stream()))
        right = deepcopy(left)
        with self.assertRaises(ValueError):
            support.paired(left, right)
        right['check'] = 'two'
        right['replay']['passes'] += 2
        support.paired(left, right)
        for key in ('key_order', 'answers', 'decisions'):
            bad = deepcopy(right)
            bad['replay'][key] += 'f'
            with self.assertRaises(ValueError):
                support.paired(left, bad)
        right['native'] = 'other'
        with self.assertRaises(ValueError):
            support.paired(left, right)

    def test_budget_subtracts_only_nested_planning_cost(self):
        trace = dict(columns='callbacks_us tail_us open_probe_us planning_us plan_support_us plan_route_work_limit'.split(),
                     rows=[[4000, 200, 150, 1000, 700, 48], [2800, 200, 0, 0, 0, 12]])
        result = support.pressure(trace)
        self.assertEqual(result['limit_48']['without_planner_support']['median_us'], 3350)
        self.assertEqual(result['all']['without_entire_planner']['over_3ms'], 1)
        trace['rows'][0][4] = 1001
        with self.assertRaises(ValueError):
            support.pressure(trace)

    def test_control_variation_is_local_to_each_process(self):
        data = stream(physical=True)
        for row in data['trials']:
            row['cycles'] = 95 if row['history'] else 100
        data['trials'][0]['cycles'] = 110
        first = support.audit(stream())
        first['physical_prefix'] = support.audit(data, physical=True)
        left = dict(check='one', engine='a', native='b', test='c', replay=first)
        right = deepcopy(left)
        right['check'] = 'two'
        data['trials'][0]['cycles'] = 100
        right['replay']['physical_prefix'] = support.audit(data, physical=True)
        result = support.fixed_summary([left, right])['history']
        self.assertEqual(result['cycles']['improved'], 6)
        self.assertEqual(result['cycles']['above_control_gap'], 3)
        self.assertEqual(result['cycles']['reduction_percent'], 5)
        self.assertIsNone(result['cpu_us']['reduction_percent'])
        for bad in ([left], [left, right, right]):
            with self.assertRaises(ValueError):
                support.fixed_summary(bad)


if __name__ == '__main__':
    unittest.main()
