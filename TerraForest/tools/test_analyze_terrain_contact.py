# SPDX-License-Identifier: 0BSD
"""Offline controls for the terrain comparison reader. No engine or saved world."""
import json
import unittest
from unittest.mock import MagicMock, patch

import analyze_terrain_contact as contact


ORDER = [0, 0, 0, 1, 1, 0]
SITES = ("mine", "lake_40", "lake_52")


def read(records, rendered=False, exit_code=0, script="terrain_contact_runtime", flags=()):
    mode = "--isolated-render" if rendered else "--headless"
    command = ["godot", "--script", f"res://tests/{script}.gd", "--temporary", mode, *flags]
    status = dict(passed=True, exit_code=exit_code, private_desktop=True, runtime_slot=dict(qualified=True))
    folder = MagicMock()
    (folder / "run.json").read_text.return_value = json.dumps(
        dict(command=command, result=status, isolated_render=rendered))
    prefix = "CONTACT_VIEW " if rendered else "RUNTIME_SITE "
    lines = [prefix + json.dumps(row) for row in records] + ["RUNTIME_CONTACT sites=3 failures=0"]
    with patch.object(contact, "read_check_console", return_value="\n".join(lines).encode()):
        return list(contact.analyze(folder))


def sites():
    return [dict(label=label, samples=2, counts=[[1] * 7, [1] * 7],
                 history=[[v, 90 - v, 4, 50, 2, 24, -16] for v in ORDER * 8]) for label in SITES]


class ContactReaderTests(unittest.TestCase):
    def test_district_cost_requires_all_eight_unchanged_fields(self):
        order = ORDER + ORDER[2:] + [0, 1]
        rows = [[mode, 10, 90, 0, 100, 64, 0, 123] for mode in order]
        records = [dict(label=f"{kind}_{seed}", pages=[42, 42, 0, 0], rows=rows)
                   for kind in ("neighborhood", "civic", "city", "expansion") for seed in (42, 1703)]

        def results():
            lines = ["DISTRICT_ROWS geometry=ok", "CONTACT_COST comparisons=8 changed=0 failures=0"]
            lines += ["COST_RECORD " + json.dumps(row) for row in records]
            return list(contact.costs(lines, []))

        self.assertEqual(8, len(results()))
        records[0]["pages"][-1] = 1
        with self.assertRaisesRegex(ValueError, "terrain changed"):
            results()
        records[0] = records[-1]
        with self.assertRaisesRegex(ValueError, "repeated district"):
            results()

    def test_controls_and_both_pair_orders(self):
        rows = [[0, 10], [0, 14], [0, 10], [1, 7], [1, 9], [0, 8]]
        summary = contact.differences(rows, 1)
        self.assertEqual(summary["paired_deltas"], [-3, 1])
        self.assertEqual(summary["absolute_controls"], [4])
        self.assertEqual(summary["median_delta"], -1)
        with self.assertRaises(ValueError):
            contact.differences(rows[:4] + rows[2:4], 1)

    def test_receipt_must_identify_one_successful_temporary_check(self):
        for options in (dict(script="other"), dict(exit_code=1), dict(flags=["--isolated-render"]),
                        dict(flags=["--script", "other.gd"])):
            with self.subTest(options=options), self.assertRaises(ValueError):
                read(sites(), **options)

    def test_complete_floor_sweeps_and_signed_memory_changes(self):
        rows = read(sites())
        self.assertEqual([r["site"] for r in rows], list(SITES))
        self.assertEqual(rows[0]["sweeps"], 48)
        self.assertEqual(rows[0]["stream_cycles"]["paired_deltas"], [-1] * 16)
        self.assertEqual(rows[0]["retained_bytes"]["baseline_median"], -16)
        for column, value in ((0, True), (1, -3), (2, float("nan")), (5, 23)):
            data = sites()
            data[1]["history"][4][column] = value
            with self.subTest(column=column), self.assertRaises(ValueError):
                read(data)

    def test_lost_round_or_column_is_not_a_shorter_run(self):
        data = sites()
        del data[1]["history"][-6:]
        with self.assertRaises(ValueError):
            read(data)
        data = sites()
        data[1]["history"][1].pop()
        with self.assertRaises(ValueError):
            read(data)

    def test_view_pairs_need_distinct_cameras(self):
        batch = [[100, 50, 2, 32, 8000]] * 18
        views = [dict(label=label, camera=view, size="(1024, 640)",
                      history=[[v, batch] for v in ORDER * 3]) for label in SITES for view in ("a", "b")]
        result = read(views, rendered=True)
        self.assertEqual(len(result), 6)
        self.assertFalse(result[0]["clocks"]["comparable"])
        views[0] = views[1]
        with self.assertRaises(ValueError):
            read(views, rendered=True)

    def test_tail_windows_never_bridge_batches(self):
        def frame(us):
            return [100, 50, 2, 32, us]

        history = [[0, [frame(16000)] * 30], [0, [frame(20001)] * 30], [1, [frame(20000)] * 60]]
        a, b = contact.frame_tails(history)
        self.assertIsNone(a["worst_60_us"])
        self.assertEqual((a["above_16ms"], a["above_20ms"]), (30, 30))
        self.assertEqual((b["worst_60_us"], b["above_20ms"]), (20000, 0))

    def test_clock_coverage_is_limited_to_each_measured_window(self):
        windows = [[0, 1000, 1300], [1, 1300, 1600]]
        history = [[0, []], [1, []]]
        samples = dict(observer_unix_s=1, samples=[[i, 900] for i in range(0, 600, 100)] + [[600, 20]])
        self.assertTrue(contact.view_clocks(samples, windows, history)["comparable"])
        samples["samples"][2][1] = 550
        self.assertFalse(contact.view_clocks(samples, windows, history)["comparable"])
        samples["samples"].pop(2)
        self.assertIn("Insufficient", contact.view_clocks(samples, windows, history)["reason"])
        windows[0][2] += 1
        with self.assertRaises(ValueError):
            contact.view_clocks(samples, windows, history)

    def test_owner_costs_keep_work_and_timing_separate(self):
        def line(tag, fields, **meta):
            return tag + " " + json.dumps(dict(rows=[[v] + [10 - v] * fields for v in ORDER], **meta))

        labels = ["tile_1", "tile_2", "tile_4"]
        records = [line("BOUNDARY_STREAM", 4, label=label, work=[[5], [5]]) for label in labels]
        records.extend([line("BOUNDARY_PUBLISH", 5, work=[5], hash="same"),
                        line("STAGE_COST", 8, counts=[[1], [1]]),
                        line("BOUNDARY_PLAN_COST", 4, work=[[5], [5]], hash=["a", "b"]),
                        line("BOUNDARY_REPLAY", 8, work=[[5], [5]], hash=["a", "b"]),
                        "BOUNDARY_FULL failures=0"])
        flags = ["--plan-pairs", "--stage-world", "--publish-jobs", "--mesh-pairs", "--bake-pairs"]
        results = list(contact.costs(records, flags))
        self.assertEqual(len(results), 7)
        self.assertEqual(results[-1]["published_cycles"]["median_delta"], -1)
        records[1] = line("BOUNDARY_STREAM", 4, label="tile_2", work=[[5], [4]])
        with self.assertRaises(ValueError):
            list(contact.costs(records, flags))

    def test_allocation_observations_do_not_imply_timing(self):
        heap = [[1] * 5, [3] * 5]
        row = dict(work=[[1], [1]], hash=["a", "b"], heap=heap, rows=[[v, 3, 5, 1, 0] for v in ORDER])
        flags = ["--compare-world", "--bake-pairs", "--allocations"]
        lines = ["BOUNDARY_REPLAY " + json.dumps(row), "BOUNDARY_FULL failures=0"]
        result, = contact.costs(lines, flags)
        self.assertEqual(result["heap"], heap)
        self.assertNotIn("bake_cycles", result)
        heap[0][0] = -1
        with self.assertRaises(ValueError):
            contact.check_heap(heap)


if __name__ == "__main__":
    unittest.main()
