# SPDX-License-Identifier: 0BSD
"""Exercise seed ordering and the recorded-only workflow entirely in memory."""
import io
import json
import sys
import unittest
import zipfile
from contextlib import redirect_stdout, redirect_stderr
from unittest.mock import Mock, patch
import author
import review_pack
import recipes
import review_batch as batch
from test_author_flow import virtual_files


class ReviewBatch(unittest.TestCase):
    def test_historical_adapter_is_optional(self):
        with patch.dict(sys.modules, yew_banks=None), patch.object(sys, "path", list(sys.path)):
            with self.assertRaisesRegex(ValueError, "survey <id> --preview"):
                review_pack.run(None)

    def test_command_is_read_only_or_stops_at_first_failed_seed(self):
        adapter, builder = Mock(), Mock()
        builder.matched_build.return_value = "native"
        identity = "place.test.example"
        selection = dict(sites=[identity], fixtures=["kiosk"], seed=1703, generator=35)
        args = ["author.py", "verify", identity, "--kiosk", "--all-seeds"]
        with patch.dict(sys.modules, yew_banks=adapter, yew_banks_build=builder), \
             patch.object(sys, "path", list(sys.path)), patch.object(review_pack, "select", return_value=selection), \
             patch.object(batch, "recorded", return_value=0) as recorded, redirect_stdout(io.StringIO()):
            with patch.object(sys, "argv", args+["--recorded"]):
                self.assertEqual(author.main(), 0)
            recorded.assert_called_once_with(adapter, [dict(selection, seed=i) for i in (1703,42,0)], "native")
            adapter.main.assert_not_called()
            with patch.object(sys, "argv", args+["--seed","42"]), redirect_stderr(io.StringIO()):
                with self.assertRaises(SystemExit):
                    author.main()
            adapter.main.side_effect = [0,1]
            with patch.object(sys, "argv", args):
                self.assertEqual(author.main(), 1)
            self.assertEqual([call.kwargs["request"]["seed"] for call in adapter.main.call_args_list], [1703,42])

    def test_only_stock_workshop_inputs(self):
        with self.assertRaisesRegex(ValueError, "Choose a Place"):
            review_pack.select([], 1703, 35)
        request = review_pack.select([], 1703, 35, kiosk=True, cellar=True)
        self.assertEqual(request["sites"], [])
        self.assertEqual(batch.seeds(request), [1703,42,0])
        body = io.BytesIO()
        with zipfile.ZipFile(body, "w") as archive:
            review_pack.pack(archive, request)
        with zipfile.ZipFile(body) as archive:
            base = "addons/addon_places/"
            self.assertTrue(all(path.startswith(base+"test/") or path==base+"runtime/world_index.gd"
                                for path in archive.namelist()))
            index = archive.read(base+"runtime/world_index.gd")
            self.assertNotIn(b"hollow_yew", index)
            self.assertIn(b"const DETAILS = false", index)
            self.assertEqual(index.count(b'"id":'), 2)
            payload = json.loads(archive.read(base+"test/request.json"))
            self.assertEqual(payload["sites"], ["place.test.cellar", "place.test.kiosk"])

    def test_seed_union_and_default(self):
        files = {recipes.LIB/"test/one/review.json": b'{"seeds":[7,5]}',
                 recipes.LIB/"test/two/review.json": b'{"seeds":[5,8]}'}
        with virtual_files(files):
            values = batch.seeds({"sites": ["place.test.one", "place.test.two", "place.test.three"]})
        self.assertEqual(values, [7,5,8,1703,42,0])

    def test_newest_failure_is_preserved(self):
        root = recipes.ROOT/"reports/imaginary_places"
        request = {"sites": ["place.next.test"], "fixtures": [], "seed": 1, "generator": 35}
        def log(key, passed, build="build"):
            return json.dumps(dict(utc=key, places=request, build=build, mode="places",
                                   result={"passed": passed})).encode()
        files = {root/"1/run.json": log("1", True), root/"2/run.json": log("2", False),
                 root/"3/run.json": log("3", True, "other")}
        with virtual_files(files):
            info = batch.latest(root, r"\d", [request], "build")[0]
            self.assertEqual(info["utc"], "2")
            with self.assertRaisesRegex(ValueError, "latest private check"):
                batch.check_result(info, {}, request)
            for changed in (dict(request, seed=2), dict(request, generator=36), dict(request, fixtures=["kiosk"])):
                with self.assertRaisesRegex(ValueError, "No matching"):
                    batch.latest(root, r"\d", [request, changed] if changed["seed"] != 1 else [changed], "build")

    def test_skipped_road_is_reported(self):
        request = {"sites": ["place.next.test"], "fixtures": [], "seed": 42}
        info = {"utc": "test", "result": {"passed": True, "private_desktop": True,
                                         "changed": [], "runtime_slot": {"qualified": True}}}
        site = {"marker": 7300, "turns": [0,1,2,3], "deck": {"ok": True, "flat": 0.0, "probes": 2},
                "street": {"ok": True, "skipped": "Insufficient clearance"}}
        summary = {"ok": True, "published": 1, "skipped": 1, "cells": 123, "edits": 2,
                   "sites": {"place.next.test": site}}
        data = {"mode":"places", "failures":0, "pipeline":summary}
        self.assertIn("STREET NOT TESTED", batch.check_result(info, data, request)[1])
        summary["skipped"] = 0
        with self.assertRaisesRegex(ValueError, "Partial publication"):
            batch.check_result(info, data, request)


if __name__ == "__main__":
    unittest.main()
