# SPDX-License-Identifier: 0BSD
import unittest

import capacity
import recipes


class SourceBudget(unittest.TestCase):
    def setUp(self):
        self.items = []
        self.files = {}
        for folder, count, enabled in (("live", 2, True), ("west", 1, False), ("east", 2, False)):
            spec = dict(id=folder, lights=[["lamp_" + str(i)] for i in range(count)])
            self.items.append((spec, {"key":folder}, folder))
            self.files[recipes.LIB / folder / "site.gd"] = b"const ENABLED = " + (b"true" if enabled else b"false")
        self.base = ["light_" + str(i) for i in range(5)]

    def plan(self, *names):
        return capacity.plan(self.items, recipes.LIB, self.files, self.base, names)

    def test_selected_and_parked(self):
        self.assertEqual(self.plan()["remaining"],57)
        full = self.plan("live","west")
        self.assertEqual((full["used"],full["remaining"]), (8,56))
        capacity.require_fit(full)
        self.assertEqual(full["sites"]["west"], ["west/lamp_0/v1"])
        self.assertNotIn("east", full["sites"])

    def test_overflow_unknown_and_duplicate(self):
        capacity.require_fit(self.plan("east"))
        self.base += ["external_"+str(i) for i in range(56)]
        full = self.plan("west")
        self.assertEqual((full["used"],full["remaining"]), (64,0))
        capacity.require_fit(full)
        with self.assertRaisesRegex(ValueError, "65/64.*east"):
            capacity.require_fit(self.plan("east"))
        for names in (("unknown",),("live","live")):
            with self.assertRaises(ValueError):
                self.plan(*names)
        self.base.append("west/lamp_0/v1")
        with self.assertRaises(ValueError):
            self.plan("west")

    def test_survey_and_reader_requirements_are_specific_to_the_selection(self):
        for spec, _, _ in self.items:
            half = 48 if spec["id"] == "west" else 16
            spec["terrain"] = {"pad":[-24,24,0,half,8,6], "approach":[23,33,0,3,8,6]}
        original = capacity.preview(self.plan(), self.items)
        self.assertEqual(list(original["pads"]), ["live"])
        self.assertFalse(original["pads"]["live"]["requires_wide_pad"])
        expanded = capacity.preview(self.plan("west"), self.items)
        pad = expanded["pads"]["west"]
        self.assertEqual((pad["width_m"], pad["depth_m"], pad["survey_points"]), (96,48,5026))
        self.assertEqual(pad["survey_remaining"], 3166)
        self.assertTrue(pad["requires_wide_pad"])
        self.assertFalse(expanded["requires_more_sources"])
        self.assertTrue(capacity.preview(self.plan("east"), self.items)["requires_more_sources"])
        self.assertEqual(expanded["active_light_limit"], 4)

    def test_bundled_sources_are_discoverable(self):
        entries = capacity.bundled(recipes.ROOT)
        self.assertIn("terraforest.room_lamp.v1", entries)
        self.assertIn("packs/homestead_02/lamp/v1", entries)
        self.assertEqual(len(entries),len(set(entries)))
        self.assertLessEqual(len(entries),capacity.SOURCE_LIMIT)
