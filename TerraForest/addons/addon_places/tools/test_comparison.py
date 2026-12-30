# SPDX-License-Identifier: 0BSD
"""Evidence checks without starting Godot, writing receipts or needing fixtures."""
import hashlib
import io
from pathlib import Path
import unittest
from unittest.mock import patch, Mock

import comparison

CONTROL, FIRST, UPDATE, BASE, REVISED = (f"20261229T{i:012d}Z" for i in range(5))
FAMILY = Path("reports/fixture")
HOME = "addons/addon_places/test/chapel"
ANGLES = ("entry", "from_above")


class GalleryTests(unittest.TestCase):
    def setUp(self):
        sections = {k: (1, k) for k in ("structures", "world_recipe_v1", "generated_region")}
        world = {"sections": sections, "region_index": "region"}
        self.records = {(BASE, "fullbase"): ({}, world), (REVISED, "fullgrade"): ({}, world.copy())}
        self.files = {}
        for stamp, angles in ((CONTROL, ANGLES), (FIRST, ANGLES), (UPDATE, [ANGLES[1]])):
            earlier = stamp == CONTROL
            row = dict(region_index="region", viewpoints={name: ["pose", 62] for name in ANGLES},
                       views={}, models=2, props=5)
            run = dict(utc=stamp, files={HOME + "/world.json": "fixture"}, photos={}, engine="engine",
                       world=BASE if earlier else REVISED, before=CONTROL, pairs=angles)
            self.records[stamp, "before" if earlier else "after"] = run, row
            for name in angles:
                for view in ([name] if earlier else [name, name + "_pair"]):
                    buf = (stamp + view).encode()
                    self.files[FAMILY / stamp / (view+".jpg")] = buf
                    digest = hashlib.sha256(buf).hexdigest()
                    run["photos"][view] = digest
                    row["views"][view] = dict(size="(1920, 1080)" if name == view else "(3840, 1080)",
                                              bytes=len(buf), **{"hash": digest})
                if not earlier:
                    path = (FAMILY / CONTROL / (name+".jpg")).as_posix()
                    run["files"][path] = self.records[CONTROL, "before"][0]["photos"][name]

    def read(self, *stamps):
        def fake(path):
            data = self.files[path]
            file = Mock()
            file.stat.return_value.st_size = len(data)
            file.open.return_value = io.BytesIO(data)
            return file
        with patch.object(comparison, "local", fake), \
             patch.object(comparison, "read", lambda folder, key, mode: self.records[key, mode]):
            return comparison.assemble(FAMILY, list(stamps), HOME, ANGLES)

    def test_patch_updates_only_the_selected_view(self):
        self.assertEqual(self.read(FIRST, UPDATE), (CONTROL, {"entry": FIRST, "from_above": UPDATE}))

    def test_no_missing_or_out_of_order_views(self):
        for stamps in ((UPDATE,), (UPDATE, FIRST), (FIRST, FIRST), ("../other",)):
            with self.assertRaises(ValueError):
                self.read(*stamps)

    def test_mismatched_fov_or_engine(self):
        after, views = self.records[UPDATE, "after"]
        views["viewpoints"]["entry"][1] = 65
        with self.assertRaises(ValueError):
            self.read(FIRST, UPDATE)
        views["viewpoints"]["entry"][1] = 62
        after["engine"] = "different"
        with self.assertRaises(ValueError):
            self.read(FIRST, UPDATE)

    def test_wrong_region(self):
        self.records[REVISED, "fullgrade"][1]["region_index"] = "other"
        with self.assertRaises(ValueError):
            self.read(FIRST)

    def test_tampered_photo(self):
        key = FAMILY / FIRST / "entry_pair.jpg"
        self.files[key] = self.files[key][::-1]
        with self.assertRaises(ValueError):
            self.read(FIRST)

    def test_pair_must_have_used_this_baseline(self):
        key = (FAMILY / CONTROL / "entry.jpg").as_posix()
        self.records[FIRST, "after"][0]["files"][key] = "different"
        with self.assertRaises(ValueError):
            self.read(FIRST)


if __name__ == "__main__":
    unittest.main()
