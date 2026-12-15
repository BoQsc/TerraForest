# SPDX-License-Identifier: 0BSD
import math
import unittest
from unittest.mock import patch

import compare_sprint_positions as sprint


def frame(number, x=0, elapsed=10000, draw=5000, **changes):
    record = dict(frame=number, position=(x, 0., 0.), steps=1, phase=1, grounded=1, yaw=0.,
                  elapsed=elapsed, segments=dict(process_callbacks=elapsed-draw, draw=draw),
                  draw_calls=40, primitives=400, draw_cycles=300, process_cycles=200,
                  terrain_queued=0, pipeline_draw=0, pipeline_specialization=2)
    record.update(changes)
    return record


class SprintPositions(unittest.TestCase):
    def test_require_same_leg_grounding_heading_and_one_step(self):
        a = [frame(1, yaw=math.tau-.005), frame(2, steps=2)]
        b = [frame(10, steps=0), frame(11, phase=0), frame(12, grounded=0),
             frame(13, yaw=.02), frame(14, position=(0, .2, 0))]
        self.assertEqual(sprint.mutual(a, b), [(.2, a[0], b[-1])])

    def test_only_mutual_nearest_with_earlier_frame_winning_ties(self):
        a = [frame(1, -1), frame(2, .5), frame(3, -.5)]
        b = [frame(8, 0), frame(7, 0)]
        self.assertEqual(sprint.mutual(a, b), [(.5, a[1], b[1])])
        with self.assertRaisesRegex(ValueError, 'No reciprocal'):
            sprint.compare(sprint.mutual(a, b), .25)

    def test_partition_and_signed_differences_in_either_order(self):
        pairs = [(0., frame(1, elapsed=16393), frame(2, elapsed=16394, draw_cycles=301)),
                 (.5, frame(3, elapsed=19000, draw=9000), frame(4, elapsed=10000)),
                 (.3, frame(5, elapsed=22000), frame(6, elapsed=18000)),
                 (.1, frame(7), frame(8)), (.6, frame(9), frame(10))]
        result = sprint.compare(pairs, .5)
        self.assertEqual(result['pairs'], 4)
        for key in ('both_late', 'neither_late', 'first_only', 'second_only'):
            self.assertEqual(result[key], 1)
        self.assertEqual(result['both_over_10ms'], 2)
        diff = result['late_minus_on_time']
        self.assertEqual(diff['mean_us'], 4500.5)
        self.assertEqual(diff['mean_us'], sum(diff['segments_us'].values()))
        self.assertEqual(diff['more_cycles'], dict(draw_cycles=1, process_cycles=0))
        self.assertEqual(diff['segments_us']['draw'], 2000)

    def test_optimistic_recombination_is_separate_from_observed_pairs(self):
        c = sprint.compare([(0., frame(1, elapsed=11000), frame(2, elapsed=12500, draw=7500))], .25)
        self.assertEqual(c['both_over_10ms'], 1)
        self.assertEqual(c['mean_best_parts_us'], 10000)
        self.assertEqual(c['best_parts_over_10ms'], 0)
        self.assertIsNone(c['late_minus_on_time'])
        self.assertIsNone(c['both_late_process_us'])

    def test_route_counts_all_steps(self):
        rows = [frame(1, elapsed=18000, steps=0), frame(2, elapsed=16394, terrain_queued=1),
                frame(3, elapsed=20000, steps=2, pipeline_draw=1)]
        result = sprint.route(rows)
        self.assertEqual(result['late'], 3)
        self.assertEqual(result['late_empty_queue'], 2)
        self.assertEqual(result['one_tick_over_10ms'], 1)
        self.assertEqual(result['counters']['pipeline_draw'], [0, 1])

    def test_cover_counts_do_not_charge_nested_times_twice(self):
        batches = [dict(process_us=125, selection_us=25, cleanup_us=15, upload_us=50)
                   for _ in range(9)]
        for batch in batches[:2]:
            batch['selection_us'] = 10
        meta = dict(worst_frame_details=[dict(frame=1, frame_ms=17.6, cover_batches=batches)])
        rows = [frame(1, elapsed=17600)]
        c = sprint.cover_tail(meta, rows)
        self.assertEqual(c['seven_or_more'], {10: 1, 25: 1, 50: 0})
        self.assertEqual(c['at_25us']['at_least_1ms'], 1)
        self.assertEqual(c['at_25us']['totals_us']['process_us'], 1125)
        self.assertEqual(c['still_late_with_free_cover'], 1)
        self.assertEqual(c['other']['frames'], 0)
        self.assertIsNone(sprint.cover_tail({}, rows))

    def test_cover_rejects_partial_or_impossible_snapshots(self):
        batch = dict(process_us=25, selection_us=25, cleanup_us=0, upload_us=0)
        snap = dict(frame=1, frame_ms=17, cover_batches=[batch]*8)
        meta = dict(worst_frame_details=[snap])
        rows = [frame(1, elapsed=17000)]
        with self.assertRaisesRegex(ValueError, 'Missing batch'):
            sprint.cover_tail(meta, rows)
        snap['cover_batches'].append(batch)
        with self.assertRaisesRegex(ValueError, 'Incomplete'):
            sprint.cover_tail(meta, rows + [frame(2, elapsed=18000)])
        batch['upload_us'] = 5
        with self.assertRaisesRegex(ValueError, 'Invalid nested'):
            sprint.cover_tail(meta, rows)
        batch['process_us'] = 1500
        with self.assertRaisesRegex(ValueError, 'enclosing'):
            sprint.cover_tail(meta, rows)

    def test_reject_self_different_save_site_or_phase(self):
        a = dict(save_sha256='save', slot='world', sha256='a', route='r',
                 phases=[dict(id=1, label='approach')])
        b = dict(a, sha256='b')
        sprint.check_identity(a, b)
        for other in (a, dict(b, save_sha256='other'), dict(b, landmark=dict(id=2)),
                      dict(b, phases=[dict(id=1, label='retreat')]), dict(b, slot='')):
            with self.assertRaises(ValueError):
                sprint.check_identity(a, other)

    @patch.object(sprint, 'analyze')
    def test_reject_bad_inputs_before_pairing(self, gate):
        gate.return_value = dict(valid=False, errors=['test failure'])
        with self.assertRaisesRegex(ValueError, 'test failure'):
            sprint.prepare({}, [])
        gate.return_value = dict(valid=True)
        with self.assertRaisesRegex(ValueError, 'diagnostic sprint'):
            sprint.prepare(dict(diagnostic=False), [])
        meta = dict(diagnostic=True, sprint_jump=True, pacing='uncapped', columns=[], physics_frames=3,
                    presentation=dict(renderer='forward_plus'))
        with self.assertRaisesRegex(ValueError, 'Incomplete diagnostic'):
            sprint.prepare(meta, [])
        meta['columns'] = list(frame(0))
        with self.assertRaisesRegex(ValueError, 'Tick counts'):
            sprint.prepare(meta, [])


if __name__ == '__main__':
    unittest.main()
