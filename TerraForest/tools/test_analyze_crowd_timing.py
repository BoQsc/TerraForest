# SPDX-License-Identifier: 0BSD
import json
import unittest

from analyze_crowd_timing import analyze


class CrowdTiming(unittest.TestCase):
    def setUp(self):
        self.record = {
            "fixture_unchanged": True,
            "result": {
                "passed": True,
                "resources": {"sample_intervals": [
                    {"utc_start_s": t, "interval_s": dt, "process_cpu_ms": cpu, "system_busy_percent": busy}
                    for t, dt, cpu, busy in [(10.1, .2, 200, 95), (10.6, .5, 400, 40),
                                             (12, 1, 200, 25), (12.2, .5, 100, 85)]]},
                "process_observer": {"observer_unix_s": 9,
                                     "samples": [[999, 300], [1000, 1000], [2000, 1400], [3000, 500]]}
            }
        }
        m = dict(count=50, island=True, tracing_frames=True, frames=100, ticks=120,
                 over_58=100, missed_draws=0, cap=60, profiling=False, elapsed_ms=2000,
                 draws_by_steps=[0, 90, 0, 10])
        self.lines = ["CROWD_TIME 50 10 10000 4", "CROWD_METRICS " + json.dumps(m)]
        for offset in (0, 50):
            self.lines.extend([f"CROWD_FRAME 50 {offset} " + json.dumps([[1]*45 + [3]*5, [8802]*50]),
                               f"CROWD_INTERVALS_US 50 {offset} " + json.dumps([20000]*50)])

    def test_complete_intervals_and_window_boundaries(self):
        data = analyze(self.record, self.lines)
        self.assertEqual(data["fps"], 50)
        self.assertEqual(data["simulation_hz"], 60)
        self.assertEqual(data["draws_with_3plus_ticks"], 10)
        self.assertEqual(data["gpu_monitor_p95_ms"], 8.802)
        self.assertEqual(data["gpu_median_mhz"], 1200)
        self.assertEqual(data["cpu_sampled_s"], 1.5)
        self.assertEqual(data["game_cpu_pct"], 10)
        self.assertEqual(data["other_cpu_est_pct"], 20)

    def test_late_window_crosses_chunk_boundary(self):
        self.lines[-1] = "CROWD_INTERVALS_US 50 50 " + json.dumps([20000]*49 + [120000])
        self.lines[1] = self.lines[1].replace('"elapsed_ms": 2000', '"elapsed_ms": 2100')
        data = analyze(self.record, self.lines)
        self.assertEqual(data["slowest_60_fps"], 46.15)
        self.assertEqual(data["p99_ms"], 20)
        self.assertEqual(data["worst_ms"], 120)

    def test_bucket_edges(self):
        a, b = analyze(self.record, self.lines, by_second=True)["seconds"]
        self.assertEqual((a["draws"], b["draws"]), (50, 50))
        self.assertEqual((a["ticks"], b["ticks"]), (60, 60))
        self.assertEqual((a["gpu_median_mhz"], b["gpu_median_mhz"]), (1000, 1400))

    def test_optional_telemetry(self):
        self.record["result"].pop("process_observer")
        self.record["result"].pop("resources")
        data = analyze(self.record, self.lines)
        self.assertNotIn("gpu_median_mhz", data)
        self.assertNotIn("game_cpu_pct", data)

    def test_bad_trace(self):
        for bad in [self.lines[:-1], self.lines + self.lines[:1],
                    [line.replace("FRAME 50 50 ", "FRAME 50 49 ") for line in self.lines],
                    [line.replace("FRAME 50 ", "FRAME 49 ") for line in self.lines],
                    [line.replace("[1, 1,", "[0, 2,") for line in self.lines]]:
            with self.assertRaises(ValueError):
                analyze(self.record, bad)

    def test_reject_failed_or_modified_fixture(self):
        self.record["fixture_unchanged"] = False
        with self.assertRaises(ValueError):
            analyze(self.record, self.lines)
        self.record["fixture_unchanged"] = True
        self.record["result"]["passed"] = False
        with self.assertRaises(ValueError):
            analyze(self.record, self.lines)


if __name__ == "__main__":
    unittest.main()
