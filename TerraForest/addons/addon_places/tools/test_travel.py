# SPDX-License-Identifier: 0BSD
"""Exercise the same route reader for two independent workshop sites, in memory."""
import hashlib
import json
from pathlib import Path
import unittest
from unittest.mock import patch
import zlib

import travel
from test_author_flow import virtual_files

FOLDER = travel.recipes.ROOT / "reports" / "example_places"
HOME = "addons/addon_places/test/cabin"


def stamp(n):
    return f"20261229T{n:012d}Z"


def timeline(limit=60):
    def lap(i):
        return dict(first_ms=i*1000, last_ms=(i+1)*1000, limit=limit if i<4 else 0, sync=int(i<4),
                    cycles=100, thread_us=2, frame_usec=[16667]*60,
                    **{k: [2]*60 for k in ("cpu", "gpu", "draws", "triangles")})
    data = {"gameplay": [lap(i) for i in range(4)], "uncapped": [lap(i) for i in range(4,8)]}
    raw = json.dumps(data).encode()
    code = zlib.compress(raw)
    return code, dict(bytes=len(raw), packed=len(code), sha256=hashlib.sha256(code).hexdigest())


class Trips(unittest.TestCase):
    def setUp(self):
        self.files = {}
        self.paths = {}
        for i, variant in enumerate("AABABABA"):
            mode = "newroute" if variant=="B" else "oldroute"
            name = stamp(i)
            blob, motion = timeline()
            samples = [[j*1000, 2450] for j in range(8)]
            info = dict(utc=name, mode=mode, world=stamp(10+int(variant=="B")), bindings=variant, engine="game",
                        files={p:"ok" for p in (HOME+"/world.json", "demo/world.tscn","demo/world.gd","demo/controller.gd",
                              "addons/addon_places/tools/route_capture.gd","addons/addon_places/tools/site_review.gd")},
                        result=dict(runtime_slot=dict(qualified=True, periodic_sampling=True), passed=True,
                                    process_observer=dict(passed=True,samples=samples), private_desktop=True, changed=[],
                                    motion_sha256=motion["sha256"]))
            result = dict(mode=mode, failures=0, motion=motion, region_index="same", route_sha="path", models=2, props=12)
            self.paths[i] = info, result
            self.files[FOLDER/name/"route.deflate"] = blob
        for i, mode in enumerate(("fullbase","fullgrade"), 10):
            info = dict(mode=mode, utc=stamp(i), result=dict(passed=True,private_desktop=True,changed=[]))
            result = dict(mode=mode,failures=0,region_index="same",
                          sections=dict(generated_region="map",structures="stock",world_recipe_v1="test"))
            self.paths[i] = info, result

    def summarize(self, start=0, end=7, place="test/cabin"):
        for i,pair in self.paths.items():
            for value,name in zip(pair, ("run.json","results.json")):
                self.files[FOLDER/stamp(i)/name] = json.dumps(value).encode()
        stat = Path.stat
        def size(p, *args, **kwargs):
            if p in self.files and p.name == "route.deflate":
                return type("Metadata", (), dict(st_size=len(self.files[p])))()
            return stat(p, *args, **kwargs)
        with virtual_files(self.files), patch.object(Path, "stat", size):
            return travel.report(place, FOLDER/stamp(start), FOLDER/stamp(end))

    def test_complete_order_and_stable_clocks(self):
        report = self.summarize()
        self.assertEqual(report.count("AABABABA | alternating True | clocks matched True"), 2)
        self.assertEqual(report.count("B-A pair 3"), 2)
        self.assertIn("Inconclusive timing", self.summarize(end=6))
        self.paths[2][0]["result"]["process_observer"]["samples"] = []
        self.assertIn("Inconclusive timing", self.summarize())

    def test_unrelated_site_and_failed_trip(self):
        with self.assertRaisesRegex(ValueError, "Both endpoints"):
            self.summarize(place="test/shop")
        self.paths[4][0]["result"]["passed"] = False
        with self.assertRaisesRegex(ValueError, "failed"):
            self.summarize()

    def test_reject_unequal_work(self):
        for index, field in ((2, "route_sha"), (4, "models"), (3, "region_index")):
            key = self.paths[index][1]
            with patch.dict(key,{field:"different"}), self.assertRaisesRegex(ValueError,"Different engine"):
                self.summarize()
        with patch.dict(self.paths[11][1]["sections"], {"structures":"other"}), self.assertRaisesRegex(ValueError,"structures"):
            self.summarize()
        self.paths[6][0]["bindings"] = "changed"
        with self.assertRaisesRegex(ValueError, "Mixed versions"):
            self.summarize()

    def test_changed_cadence(self):
        blob, record = timeline(30)
        self.files[FOLDER/stamp(5)/"route.deflate"] = blob
        self.paths[5][0]["result"]["motion_sha256"] = record["sha256"]
        self.paths[5][1]["motion"] = record
        with self.assertRaisesRegex(ValueError, "VSync"):
            self.summarize()


if __name__ == "__main__":
    unittest.main()
