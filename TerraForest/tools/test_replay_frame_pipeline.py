# SPDX-License-Identifier: 0BSD
import unittest
from unittest.mock import patch
from pathlib import Path

import replay_frame_pipeline as schedule


def packet(before, update, draw, diagnostic=False):
    stages = dict(process_to_draw=update, draw=draw)
    if diagnostic:
        stages.update(physics_callbacks=before//2, before_other=before-before//2)
    else:
        stages.update(before_process=before)
    return dict(elapsed=before+update+draw, segments=stages)


class PipelineTests(unittest.TestCase):
    def test_equal_packets_charge_startup_drain_and_age(self):
        frames = [packet(4000, 2000, 8000)] * 61
        result = schedule.pipeline_replay(frames)
        baseline = result['serial']['interval']
        self.assertEqual(baseline['elapsed_us'], 61*14000)
        self.assertEqual(baseline['over_10ms'], 61)
        partial = result['before_process']['interval']
        self.assertEqual(partial['elapsed_us'], 14000 + 60*10000)
        self.assertEqual(partial['over_10ms'], 1)
        full = result['full']
        self.assertEqual(full['interval']['elapsed_us'], 14000 + 60*8000)
        self.assertEqual(full['interval']['frames'], 61)
        self.assertEqual(full['interval']['median'], 8000)
        self.assertAlmostEqual(full['interval']['slowest_60_fps'], 60e6/(14000+59*8000))
        self.assertEqual(full['packet_age_us']['p95'], 16000)
        self.assertEqual(result['delayed']['packet_age_us']['p95'], 14000)
        self.assertEqual(result['delayed']['interval'], full['interval'])

    def test_start_delay_only_sees_finished_draw_and_previous_preparation(self):
        # First draw ends at 15. Second ends at 17. On the third packet,
        # the previous preparation of 4 and completed draw of 10 imply a
        # wait of 6 even though the in-flight second draw only takes 2.
        frames = [packet(3,2,10), packet(3,1,2), packet(7,1,5)]
        r = schedule.pipeline_replay(frames)
        self.assertEqual(r['full']['interval']['elapsed_us'], 28)
        self.assertEqual(r['delayed']['interval']['elapsed_us'], 34)
        self.assertEqual(r['full']['packet_age_us']['max'], 15)

    def test_overhead_is_charged_on_every_handoff_only(self):
        ordinary = [packet(4500, 1000, 6000)] * 64
        detailed = [packet(4500, 1000, 6000, True)] * 64
        base = schedule.pipeline_replay(ordinary)
        actual = schedule.pipeline_replay(ordinary, 250)
        self.assertEqual(actual, schedule.pipeline_replay(detailed, 250))
        self.assertEqual(base['serial'], actual['serial'])
        for key in ('full', 'before_process', 'delayed'):
            self.assertEqual(actual[key]['interval']['elapsed_us'] - base[key]['interval']['elapsed_us'], 64*250)

    def test_fixed_tick_rate_does_not_scale_up_with_draws(self):
        r = schedule.fixed_rate_demand([packet(6000, 2100, 8200)],
                                      dict(observed_mean_nonstep_us=10600, mean_step_us=4500))
        self.assertEqual(r['step_equivalent_us'], 2700)
        self.assertEqual(r['serial_us'], 13300)
        self.assertEqual(r['overlap_or_removal_needed_us'], 3300)
        self.assertEqual(r['remaining_after_perfect_step_overlap_us'], -600)
        self.assertEqual(r['remaining_after_perfect_prep_overlap_us'], 1800)
        with self.assertRaises(ValueError):
            schedule.fixed_rate_demand([packet(1,1,20)], dict(observed_mean_nonstep_us=5))

    def test_reject_corrupt_or_paced_capture(self):
        for bad in (-1, 0.1, True):
            with self.assertRaises(ValueError):
                schedule.pipeline_replay([packet(1,1,1)], bad)
        with self.assertRaises(ValueError):
            schedule.pipeline_replay([])
        with self.assertRaises(ValueError):
            schedule.pipeline_replay([packet(5000, -1, 2000)])
        with patch.object(schedule, 'read_run', return_value=({'pacing':'capped'}, [])), \
                patch.object(schedule, 'analyze', return_value={'valid':True}), self.assertRaises(ValueError):
            schedule.replay_capture(Path('fixture'))

    def test_receipt_reconciliation_rejects_repeated_frame_and_mismatched_time(self):
        cols = ['frame', 'frame_ms', 'before_process_ms', 'process_to_draw_ms', 'draw_ms']
        data = [[100, 8, 2, 1, 5], [101, 9, 3, 1, 5]]
        meta = dict(pacing='uncapped', diagnostic=False, columns=cols)
        gate = dict(valid=True, seconds=.017, over_61fps_budget=0)
        with patch.object(schedule, 'read_run', return_value=(meta, data)), \
                patch.object(schedule, 'analyze', return_value=gate):
            folder = Path('fixture')
            self.assertEqual(schedule.replay_capture(folder)['serial']['interval']['frames'], 2)
            gate['seconds'] = .019
            with self.assertRaises(ValueError):
                schedule.replay_capture(folder)
            gate['seconds'] = .017
            data[1][0] = 100
            with self.assertRaises(ValueError):
                schedule.replay_capture(folder)


if __name__ == '__main__':
    unittest.main()
