# SPDX-License-Identifier: 0BSD
import unittest

if __package__:
    from .compare_coop_walk import measurements
else:
    from compare_coop_walk import measurements


class WalkAnalysis(unittest.TestCase):
    def test_exact_window(self):
        row = measurements([16_000] * 60)
        self.assertEqual(row["slowest_60_fps"], 62.5)
        self.assertEqual(row["slowest_60_end_draw"], 60)

    def test_hitch_straddling_fixed_windows(self):
        gaps = [10_000] * 59 + [50_000, 50_000] + [10_000] * 59
        row = measurements(gaps)
        self.assertAlmostEqual(row["slowest_60_fps"], 60_000_000/680_000)
        self.assertEqual(row["slowest_60_end_draw"], 61)
        self.assertEqual(row["over_33ms"], 2)
        self.assertEqual(row["p95_ms"], 10)
        self.assertEqual(row["p99_ms"], 50)

    def test_last_window_and_strict_thresholds(self):
        row = measurements([20_000] * 59 + [33_333, 33_334])
        self.assertEqual(row["slowest_60_end_draw"], 61)
        self.assertEqual(row["over_20ms"], 2)
        self.assertEqual(row["over_33ms"], 1)

    def test_no_partial_or_invalid_samples(self):
        for gaps in ([], [20_000]*59, [1]*59+[0], [1]*60+[-1]):
            with self.assertRaises(ValueError):
                measurements(gaps)


if __name__ == "__main__":
    unittest.main()
