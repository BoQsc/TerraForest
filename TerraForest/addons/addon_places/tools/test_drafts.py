# SPDX-License-Identifier: 0BSD
"""Authoring fixtures use real block records without creating a save."""
import copy
from pathlib import Path
import unittest

import author
import recipes

FOLDER = "test/kiosk"
ID = "place.test.kiosk"
SOURCE = "addons/addon_places/" + FOLDER + "/building.tres"
ROW = {"reader": "prefab", "key": "kiosk", "source": SOURCE, "title": "Kiosk"}


def kiosk():
    # Two textures, an open +Z face, four posts and a cap. No custom props
    # or burial data. The source is not an entry in the game library.
    cells = [(x, -1, z, 0x800) for x in range(-3, 3) for z in range(-3, 2)]
    cells += [(x, y, z, 1) for x in (-3, 2) for z in (-3, 1) for y in range(3)]
    cells += [(x, 3, z, 1) for x in range(-3, 3) for z in range(-3, 2)]
    records = ", ".join(str(k) for row in cells for k in row)
    data = ('[gd_resource type="NativeBlockPrefab" format=3]\n\n[resource]\n'
            'resource_name = "Kiosk"\nrecords = PackedInt32Array(' + records + ')\n').encode()
    return data


def cellar():
    # A sealed test room checks soil and air ownership, not gameplay access.
    # Native cube floor and roof, perimeter walls and a separate surface walk.
    cells = [(x, y, z, 1) for x in range(-3, 3) for y in range(-7, -1) for z in range(-5, 1)
             if y in (-7, -2) or x in (-3, 2) or z in (-5, 0)]
    cells += [(x, -1, z, 0x800) for x in range(-2, 2) for z in range(2, 5)]
    records = ", ".join(str(k) for row in cells for k in row)
    data = ('[gd_resource type="NativeBlockPrefab" format=3]\n\n[resource]\n'
            'resource_name = "Cellar"\nrecords = PackedInt32Array(' + records + ')\n').encode()
    spec = author.draft("place.test.cellar", "Cellar", data, 7998)
    spec["terrain"].update(cuts=[[-4.125, .125, -6.125, 2.125, 4.35]],
                           cover={"roof_top_y": -1, "lower_floor_y": -6,
                                  "roof_xz": [[-3, -5, 3, 1]], "clear_floor_xz": [[-2, -4, 2, 0]],
                                  "expected_cells": 36})
    return spec, data


class Drafts(unittest.TestCase):
    def test_industrial_pad_is_wide_but_roads_and_excavations_stay_bounded(self):
        # A workshop floor running from -47 to +47 needs room for both margins.
        prefab = kiosk().replace(b"(-3, -1, -3,", b"(-47, -1, -3,", 1).replace(
                b"2, -1, 1, 2048", b"46, -1, 1, 2048", 1)
        spec = author.draft(ID, "Factory", prefab, 7999)
        profile = recipes.validate(ID, ROW, spec, Path())
        self.assertEqual((profile[3], profile[10]), (48, 3))
        self.assertIsNone(recipes.stock_assets(spec, prefab))
        with self.assertRaisesRegex(ValueError, "96 m"):
            author.draft(ID, "Outside", prefab.replace(b"(-47,", b"(-48,", 1), 7999)
        for group, index, value in (("pad",3,49), ("pad",3,17.25), ("pad",0,-4.25),
                                    ("approach",3,17), ("pad",0,-96)):
            terrain = copy.deepcopy(spec["terrain"])
            terrain[group][index] = value
            with self.subTest(group=group,value=value), self.assertRaises(ValueError):
                recipes.terrain_profile(terrain)
        underground, _ = cellar()
        underground["terrain"]["pad"][3] = 48
        underground["terrain"]["cuts"][0][3] = 17
        with self.assertRaisesRegex(ValueError, "Cut"):
            recipes.terrain_profile(underground["terrain"])

    def test_supported_words(self):
        for valid in (1, 0x800, 0x806, 0x4017, 0x8001, 0xe000, 0xfffe):
            self.assertTrue(recipes.stock_word(valid), valid)
        for invalid in (-1, 0, 8, 0x807, 0xa000, 0xe007, 0xffff, 0x10000):
            self.assertFalse(recipes.stock_word(invalid), invalid)
