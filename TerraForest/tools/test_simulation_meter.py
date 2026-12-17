# SPDX-License-Identifier: 0BSD
"""Offline self-tests for the local M2 measurement harness."""
import unittest

from analyze_simulation_attribution import decode_jobs
from simulation_job_frames import JobFrames


def report_frame(frame, values):
    return [frame, *[0]*5, 1, 'physics_3d', 2*len(values),
            *[item for v in values for item in ('FindCollisions', v)], 0]


class SimulationMeterTests(unittest.TestCase):
    def test_delayed_catch_up_and_drain(self):
        reader = JobFrames()
        for tick in (14, 15):
            reader.consume('tfstep:flush', [42, tick])
        reader.consume('servers:profile_frame', report_frame(42, [42e-6, 13e-6]))
        reader.consume('tfstep:range', [13, 14])
        reader.consume('servers:profile_total', [])
        rows, _ = decode_jobs(reader.report())
        self.assertEqual(rows, [[13, 42, 42, 42], [14, 42, 42, 13]])

    def test_tick_window_excludes_warmup_and_drain(self):
        reader = JobFrames()
        for frame, tick in ((40, 10), (41, 11), (42, 12)):
            reader.consume('tfstep:flush', [frame, tick])
            reader.consume('servers:profile_frame', report_frame(frame, [tick / 1e6]))
        reader.consume('tfstep:range', [10, 10])
        reader.consume('tfstep:flush', [43, 13])
        reader.consume('servers:profile_total', [])
        rows, names = decode_jobs(reader.report())
        self.assertEqual((rows, names), ([[10, 41, 41, 11]], ['FindCollisions']))

    def test_ambiguous_jobs_cannot_be_split_across_ticks(self):
        for labels in (('A', 'B'), ('A', 'A', 'A', 'A'), ('A', 'B', 'B', 'A')):
            with self.subTest(labels=labels):
                reader = JobFrames()
                for tick in (14, 15):
                    reader.consume('tfstep:flush', [42, tick])
                frame = report_frame(42, [12e-6] * len(labels))
                frame[9:-1:2] = labels
                with self.assertRaises(ValueError):
                    reader.consume('servers:profile_frame', frame)

    def test_incomplete_or_wrong_draw_is_rejected(self):
        for emitted, last in ((41, 13), (42, 14)):
            with self.subTest(emitted=emitted, last=last):
                reader = JobFrames()
                reader.consume('tfstep:flush', [42, 14])
                reader.consume('tfstep:range', [13, last])
                with self.assertRaises(ValueError):
                    reader.consume('servers:profile_frame', report_frame(emitted, [1e-6]))
                    decode_jobs(reader.report())

    def test_malformed_server_record_is_rejected(self):
        for index, value in ((6, 17), (8, 3), (9, ''), (10, 22), (11, 1)):
            with self.subTest(index=index):
                reader = JobFrames()
                reader.consume('tfstep:flush', [42, 14])
                frame = report_frame(42, [1e-6])
                frame[index] = value
                with self.assertRaises(ValueError):
                    reader.consume('servers:profile_frame', frame)

    def test_unmeasured_missing_or_out_of_order_flush_fails(self):
        for ticks, values in (([], [1e-6]), ([2,3],[1e-6]), ([2,4],[1e-6,2e-6]),
                              ([2],[float('nan')]), ([2],[-1e-6])):
            reader = JobFrames()
            for tick in ticks:
                reader.consume('tfstep:flush', [42, tick])
            with self.assertRaises(ValueError):
                reader.consume('servers:profile_frame', report_frame(42, values))
        reader = JobFrames()
        reader.consume('tfstep:range', [1,2])
        reader.consume('tfstep:flush', [42,3])
        with self.assertRaises(ValueError):
            reader.consume('servers:profile_total', [])
        with self.assertRaises(ValueError):
            reader.report()


if __name__ == '__main__':
    unittest.main()
