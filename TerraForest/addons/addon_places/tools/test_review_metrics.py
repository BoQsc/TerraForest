# SPDX-License-Identifier: 0BSD
"""Check timing reductions without creating a world or capturing a frame."""
import hashlib
import json
import unittest
import zlib
import review_metrics as metrics


def lap(ticks):
    return {"frame_usec": ticks, **{key: [1.0]*len(ticks) for key in ("cpu", "gpu", "draws", "triangles")}}


class RouteCost(unittest.TestCase):
    def test_windows_do_not_bridge_teleports(self):
        ticks = [10000]*30 + [30000]*30
        result = metrics.frames([lap(ticks), lap(ticks[::-1])])
        self.assertEqual((result["count"], result["worst60"], result["over20"]), (120, 20, 60))
        self.assertEqual(result["p99"], 30)
        self.assertEqual((result["worst_lap"], result["worst_start"]), (0, 0))
        self.assertEqual((result["peak_lap"], result["peak_frame"]), (0, 30))

    def test_isolated_stall_can_differ_from_the_slowest_window(self):
        ticks = [12000]*100
        ticks[-1] = 45000
        result = metrics.frames([lap([19000]*100), lap(ticks)])
        self.assertEqual((result["worst_lap"], result["worst_start"]), (0, 0))
        self.assertEqual((result["peak_lap"], result["peak_frame"], result["max"]), (1, 99, 45))

    def test_find_the_last_possible_window(self):
        ticks = [12000]*7+[21000]*60
        result = metrics.frames([lap([19000]*67), lap(ticks)])
        self.assertEqual((result["worst_lap"], result["worst_start"], result["worst60"]), (1, 7, 21))

    def test_keep_deadline_misses(self):
        ticks = [16393, 16394]*30
        result = metrics.frames([lap(ticks)])
        self.assertEqual((result["late"], result["over20"]), (30, 0))

    def test_missing_interval_or_work_is_invalid(self):
        for bad in (lap([20000]*59), lap([0]*60), dict(lap([10000]*60), cpu=[1]*59)):
            with self.assertRaises(ValueError):
                metrics.frames([bad])

    def test_clocks_cover_both_spread_and_offset(self):
        self.assertFalse(metrics.comparable_clocks((), (1, 1, 1)))
        self.assertFalse(metrics.comparable_clocks((2000, 2100, 1950), (2000, 2100, 2140)))
        self.assertFalse(metrics.comparable_clocks((2000, 2100, float("nan")), (2000, 2100, 2140)))
        self.assertFalse(metrics.comparable_clocks((2000, 2300, 2450), (2250, 2300, 2400)))
        self.assertFalse(metrics.comparable_clocks((2100, 2100, 2100), (2450, 2450, 2450)))
        self.assertTrue(metrics.comparable_clocks((2300, 2410, 2500), (2300, 2390, 2510)))

    def test_partial_or_unmatched_runs_never_clear_the_clock_check(self):
        cost = metrics.frames([lap([17000]*60)])
        stable = (2340, 2450, 2520)
        data = {i: (value=="B", stable, cost) for i, value in enumerate("AABABABA")}
        self.assertTrue(metrics.compare_series(data)["matched"])
        self.assertFalse(metrics.compare_series({i: row for i, row in data.items() if i<7})["matched"])
        self.assertFalse(metrics.compare_series({**data, 0:(False, (1800,2320,2520), cost)})["matched"])
        self.assertFalse(metrics.compare_series({**data, 6:(True, (), cost)})["matched"])
        self.assertFalse(metrics.compare_series({**data, 5:data[6], 6:data[5]})["matched"])

    def test_balanced_protocol_and_sparse_clock_data(self):
        cost = metrics.frames([lap([17000]*60)])
        turns = {i: (k=="B",(2300,2410,2500),cost) for i,k in enumerate("AAABBAAB")}
        full = metrics.compare_series(turns)
        self.assertTrue(full["balanced"] and full["matched"])
        self.assertFalse(metrics.compare_series({**turns,4:turns[5],5:turns[4]})["balanced"])
        self.assertFalse(metrics.compare_series({**turns,4:(True,(1900,2100,2300),cost)})["matched"])
        windows = [(0,5000),(6000,10000)]
        samples = [[i,2340] for i in range(0,10000,1000)]
        self.assertEqual(metrics.clocks({"samples":samples},windows),(2340,2340,2340))
        for bad in [samples[:6], samples[:1]+samples[3:], samples[::-1], samples+[[9950,float("nan")]],
                    samples+[[9950,0]], samples+[samples[-1]]]:
            self.assertFalse(metrics.clocks({"samples":bad},windows))

    def test_misses_are_measured_at_exact_budgets_and_reset_per_lap(self):
        ticks=[10000,10001,13114,13115,16393,16394,16666,16667]
        data=metrics.deadlines([lap(ticks),lap(ticks[::-1])])
        for key,count in (("10ms",7),("capacity",5),("61Hz",3),("60Hz",1)):
            self.assertEqual(data["miss_"+key],count*2)
            self.assertEqual(data["streak_"+key],count)

    def test_lossless_dual_timeline(self):
        def sample(i):
            return dict(lap([15000+i]*60), limit=60 if i<4 else 0, sync=int(i<4),
                        first_ms=i*1000, last_ms=(i+1)*1000)
        data = {"gameplay": [sample(i) for i in range(4)], "uncapped": [sample(i) for i in range(4,8)]}

        def compress(groups):
            raw = json.dumps(groups).encode()
            blob = zlib.compress(raw)
            return blob, dict(bytes=len(raw), packed=len(blob), sha256=hashlib.sha256(blob).hexdigest())
        blob, record = compress(data)
        self.assertEqual(metrics.load_route(blob, record), data)
        with self.assertRaises(ValueError):
            metrics.load_route(blob[::-1], record)
        with self.assertRaises(ValueError):
            metrics.load_route(blob, dict(record, bytes=record["bytes"]-1))
        data["uncapped"][1]["sync"] = 1
        with self.assertRaises(ValueError):
            metrics.load_route(*compress(data))
        data["uncapped"][1]["sync"] = 0
        data["gameplay"][0]["last_ms"] = 1001
        with self.assertRaises(ValueError):
            metrics.load_route(*compress(data))

    def test_time_order_and_real_repeats(self):
        a = metrics.frames([lap([17000]*60)])
        b = metrics.frames([lap([16000]*60)])
        good = (2380, 2450, 2510)
        runs = {3: (True, good, b), 2: (False, good, a), 1: (False, good, a), 4: (False, good, a)}
        check = metrics.compare_series(runs)
        self.assertEqual(check["order"], "AABA")
        self.assertEqual(check["noise"]["p95"], 0)
        self.assertEqual(check["pairs"][0]["delta"]["p95"], -1)
        self.assertEqual(check["pairs"][0]["delta"]["late"], -60)
        self.assertTrue(check["pairs"][0]["clocks"])
        self.assertFalse(metrics.compare_series({**runs, 4: runs[3]})["pairs"])


if __name__ == "__main__":
    unittest.main()
