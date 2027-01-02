# SPDX-License-Identifier: 0BSD
"""Read-only contract checks. The test kiosk exists only in memory or a private review pack."""
import copy
import json
from pathlib import Path
import unittest
from unittest.mock import patch

import admission
import author
import check
import recipes

from test_drafts import FOLDER, ID, SOURCE, ROW, kiosk, cellar


def fixture_entry(key):
    if key == "cellar":
        spec, source = cellar()
    else:
        recipes.require(key == "kiosk", "Unknown test entry")
        source = kiosk()
        spec = author.draft(ID, "Kiosk", source, 7999)
    folder = "test/" + key
    root = "addons/addon_places/" + folder + "/"
    row = dict(reader="prefab", key=key, source=root + "building.tres", title=spec["label"])
    profile = recipes.validate(spec["id"], row, spec, recipes.LIB / folder)
    files = {row["source"]: source, root+"site.gd": recipes.script(spec, profile, False)}
    compiled = recipes.stock_assets(spec, source)
    if compiled:
        files[root+"site.tres"] = compiled
    return (spec, row, folder), files


def fixture():
    return fixture_entry("kiosk")[1]


class TestPlaces(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.rows = check.catalogue()[0]
        cls.items = recipes.inputs(cls.rows)
        cls.spec, cls.row, cls.folder = next(item for item in cls.items if item[0]["id"] == "place.next.hollow_yew")

    def test_planted_tree_limits_and_identity(self):
        terrain = {"approach": [8, 18, 0, 1.5, 6, 5]}
        land = {"groves": [[-14, 16, 12], [15, 16, 13]], "trees": [[0, -5, 16, .6], [255, 7, 18, 1.1]]}
        recipes.validate_trees(land, terrain)
        for bad in ([], [[256, -5, 16, .6]], [land["trees"][0]] * 2, [[1, -3, 18, 3]],
                    [[1, 2, 16, .7]], [[1, 37, 5, .8]]):
            with self.subTest(bad=bad), self.assertRaises(ValueError):
                recipes.validate_trees(dict(land, trees=bad), terrain)

    def test_landscape_preview_retains_separately_validated_start(self):
        spec, row, folder = next(item for item in self.items if "start" in item[0])
        home = recipes.LIB / folder
        preview = copy.deepcopy(spec)
        recipes.validate_landscape_preview(home, row, preview)
        self.assertEqual(preview, spec)
        with self.assertRaisesRegex(ValueError, "unknown"):
            recipes.validate(spec["id"], row, spec, home)
        preview["start"]["id"] = "alien.bedroom"
        with self.assertRaises(ValueError):
            recipes.validate_landscape_preview(home, row, preview)

    def test_start_requires_floor_facing_and_owned_id(self):
        spec, row, folder = next(item for item in self.items if item[1]["key"] == "bracken_house")
        data = (recipes.LIB / folder / "building.tres").read_bytes()
        start = spec["start"]
        recipes.validate_start(start, row["key"], data)
        self.assertIn(b'"start":', recipes.script(spec, recipes.terrain_profile(spec["terrain"]), False))
        for bad in (dict(id="alder_run.office"), dict(shelter=1), dict(default="yes"),
                    dict(feet=[0, 40, 0]), dict(feet=[-6, 6, -9]), dict(feet=[1, 2.4, 0]),
                    dict(look_at=start["feet"]), dict(look_at=[0, 0, float("nan")])):
            with self.subTest(bad=bad), self.assertRaises(ValueError):
                recipes.validate_start({**start, **bad}, row["key"], data)

    def test_loft_alternatives_and_starting_stacks(self):
        spec, row, folder = next(item for item in self.items if item[1]["key"] == "bracken_house")
        data = (recipes.LIB / folder / "building.tres").read_bytes()
        start = spec["start"]
        self.assertEqual(start["id"], "bracken_house.loft")
        self.assertTrue(start["default"])
        self.assertEqual(start["feet"][1], 14)
        self.assertEqual(start["belt"], [[8, 229, 1], [9, 214, 1], [0, 601, 5]])
        old = start["alternatives"][0]
        self.assertEqual(old["id"], "bracken_house.bedroom")
        recipes.validate_start(dict(old, schema=1, license="CC0-1.0", default=True), row["key"], data)
        for bad in (dict(id=start["id"]), dict(feet=[2, 14, -4]), dict(default=True),
                    dict(belt=[]), dict(id="another.house")):
            with self.subTest(bad=bad), self.assertRaises(ValueError):
                recipes.validate_start(dict(start, alternatives=[dict(old, **bad)]), row["key"], data)
        for belt in ([], [[0, 0, 2]], [[-1, 601, 1]], [[10, 601, 1]], [[8, 229, 1], [8, 601, 5]],
                     [[0, 601, 1], [9, 601, 1]], [[0, 601, 0]], [[True, 214, 1]]):
            with self.subTest(belt=belt), self.assertRaises(ValueError):
                recipes.validate_start(dict(start, belt=belt), row["key"], data)

    def test_single_pickups_and_wall_support(self):
        spec, _, folder = next(item for item in self.items if item[1]["key"] == "bracken_house")
        data = (recipes.LIB / folder / "building.tres").read_bytes()
        shovel = spec["pickups"][0]
        recipes.validate_pickups([shovel, dict(item=229, at=[0, 14, -10])], data, 8)
        for bad in (dict(turn=1), dict(lean=35), dict(item=229), dict(at=[2, 14, -12.93]), dict(at=[0, 14, -12.88]),
                    dict(at=[2, 14, -4]), dict(at=[2, 22, -5]), dict(at=[-2, 14, -7])):
            with self.subTest(bad=bad), self.assertRaises(ValueError):
                recipes.validate_pickups([dict(shovel, **bad)], data, 8)
        with self.assertRaises(ValueError):
            recipes.validate_pickups([shovel, shovel], data, 8)

    def test_surface(self):
        data = kiosk()
        recipe = author.draft(ID, "Kiosk", data, 7999)
        profile = recipes.validate(ID, ROW, recipe, Path())
        self.assertEqual(profile, [-4, 3, 0, 4, 8, 0, 6, 2, 12, 0, 3, 8, 0, 6])
        self.assertEqual(len(recipes.prefab(data)[2]), 72)
        self.assertEqual(fixture(), fixture())
        site = fixture()[SOURCE.replace("building.tres", "site.gd")]
        self.assertNotIn(b"hollow_yew", site)
        self.assertNotIn(b"models", site)
        self.assertIn(b"const ENABLED = false", site)
        both = recipes.bindings(self.items+[(recipe, ROW, FOLDER)])
        self.assertIn(b'"id":"place.test.kiosk"', both)
        self.assertNotIn(b"SITE_7999", recipes.bindings(self.items))
        self.assertEqual(both.count(b'"id":'), len(self.items)+1)

    def test_ordinary_covered_source(self):
        spec, source = cellar()
        asset = recipes.stock_assets(spec, source)
        self.assertEqual(asset, recipes.stock_assets(spec, source.replace(b"\n", b"\r\n")))
        self.assertIn(b"covered_cells = PackedInt32Array(-3, -2, -5, -2", asset)
        self.assertNotIn(b"covered_cells", source)
        (entry, files) = fixture_entry("cellar")
        self.assertIn(b"/cellar/site.tres", files[entry[1]["source"].replace("building.tres", "site.gd")])
        self.assertEqual(len(recipes.prefab(source)[2]), 164)
        self.assertEqual(asset, files[entry[1]["source"].replace("building.tres", "site.tres")])
        wrong = [
            (b"-3, -2, -5, 1,", b"-3, -2, -5, 2,"),
            (b"-3, -2, -5, 1,", b""),
            (b"-2, -7, -4, 1,", b""),
            (b"-3, -2, -5, 1,", b"-3, -2, -5, 1, -3, -1, -5, 1,")]
        for old, replacement in wrong:
            with self.subTest(cell=old, replacement=replacement), self.assertRaises(ValueError):
                recipes.stock_assets(spec, source.replace(old, replacement))
        for field, value in [("roof_top_y", 0), ("lower_floor_y", -35), ("roof_xz", [[0, 0, 0, 0]]),
                             ("clear_floor_xz", [[-2, -4, 3, 2]]), ("expected_cells", 37)]:
            data = copy.deepcopy(spec["terrain"])
            data["cover"][field] = value
            with self.subTest(field=field), self.assertRaises(ValueError):
                recipes.terrain_profile(data)

    def test_ordinary_survey_budget_and_materials(self):
        import covered
        with self.assertRaisesRegex(ValueError, "survey budget"):
            recipes.terrain_profile({"pad": [-64, 1, 0, 16, 8, 6], "approach": [0, 96, 0, 16, 8, 6]})
        for word in (1, 9, 121, 0x800, 0x87e, 0x4000, 0x407f):
            self.assertTrue(covered.full_cube(word))
        for word in (0, 2, 128, 0x807, 0x880, 0x4080, 0x8001, 0xe000):
            self.assertFalse(covered.full_cube(word))

    def test_combined_index_matches_private_selection(self):
        import io
        import review_pack
        import zipfile
        identity = self.spec["id"]
        request = review_pack.select([identity], 1703, 35, kiosk=True, cellar=True)
        self.assertEqual(request["sites"], [identity])
        buf = io.BytesIO()
        with zipfile.ZipFile(buf, "w") as archive:
            review_pack.pack(archive, request)
        with zipfile.ZipFile(buf) as archive:
            lib = "addons/addon_places/"
            needed = archive.read(lib + "runtime/world_index.gd")
            self.assertIn(b"SITE_7998", needed)
            self.assertIn(b"SITE_7999", needed)
            expected = json.loads(archive.read(lib+"test/request.json"))
            self.assertEqual(expected["sites"], [identity, "place.test.cellar", "place.test.kiosk"])
            for folder in (self.folder, "test/cellar", "test/kiosk"):
                self.assertIn(b"const ENABLED = true", archive.read(lib+folder+"/site.gd"))
            self.assertEqual(len(set(archive.namelist())), len(archive.namelist()))
            self.assertIn(lib+"test/cellar/site.tres", archive.namelist())
            self.assertNotIn(lib+"test/kiosk/site.tres", archive.namelist())
        self.assertNotIn(b"SITE_7998", (recipes.LIB/"runtime/world_index.gd").read_bytes())

    def test_review_ownership(self):
        path = recipes.LIB / self.folder
        approved = (path/"site.tres").read_bytes().replace(b"\r\n", b"\n")
        generated = recipes.compact(self.row["review"], self.spec["terrain"])
        self.assertEqual(recipes.door_pairs.compile_pairs(generated, self.spec), approved)
        # Motion changes attach to the same source model list and block record.
        self.assertEqual(generated.partition(b"model_attachments =")[0], approved.partition(b"model_attachments =")[0])
        data = copy.deepcopy(self.spec["terrain"])
        data["cover"]["expected_cells"] += 1
        with self.assertRaisesRegex(ValueError, "roof cell|roof ownership"):
            recipes.compact(self.row["review"], data)

    def test_reject_conflicts(self):
        base = author.draft(ID, "Kiosk", kiosk(), self.spec["marker"])
        rows = {**self.rows, ID: ROW}
        target = recipes.LIB / FOLDER / "world.json"
        files = {path: path.read_bytes() for path in recipes.LIB.glob("*/*/world.json")}
        files[target] = json.dumps(base).encode()
        original = Path.read_bytes
        with patch.object(Path, "glob", return_value=files.keys()), patch.object(Path, "read_bytes", autospec=True,
                   side_effect=lambda p: files[p] if p in files else original(p)):
            with self.assertRaisesRegex(ValueError, "Duplicate"):
                recipes.inputs(rows)

    def test_reject_invalid_geometry_or_automatic_admission(self):
        bad = [
            ("id", "place.next.other"), ("minimum_generator", 17), ("marker", True), ("marker", 7999.0),
            ("world_generation_enabled", True), ("label", ""), ("terrain.pad", [1, 0, 0, 2, 8, 6]),
            ("terrain.approach", [20, 27, 0, 2, 8, 6]), ("terrain.cuts", []),
            ("terrain.cuts", [{"steps": 64, "first": [-2, 0, -1, 1, 2]}]),
            ("terrain.cuts", [[-3, 0, -1, 1, float("nan")]]),
            ("landscape.anchors", ["nonexistent"]), ("lights", [["other", [0, 0, 1], "000000", 1, 1, False]]),
            ("no_shadow", ["bad_kind"]), ("materials", {"gray": ["../../art", 2]})]
        for key, value in bad:
            data = copy.deepcopy(self.spec)
            path = data
            for part in key.split(".")[:-1]:
                path = path[part]
            path[key.split(".")[-1]] = value
            with self.subTest(field=key), self.assertRaises(ValueError):
                recipes.validate(self.spec["id"], self.row, data, recipes.LIB / self.folder)

    def test_optional_camera_observer_is_local(self):
        data = json.loads((recipes.LIB / self.folder / "review.json").read_bytes())
        data.pop("observer", None)
        recipes.validate_review(data)
        recipes.validate_review(dict(data,observer=[0,5,-2]))
        for bad in ([2,1], None, [True,2,3], [0,97,0], [1,2,float("nan")]):
            with self.assertRaises(ValueError):
                recipes.validate_review(dict(data,observer=bad))

    def test_only_recipe_views_in_real_game(self):
        data = json.loads((recipes.LIB / self.folder / "review.json").read_bytes())
        valid = [view[0] for view in data["views"]]
        for names in [[], ["omitted"], valid[:8], [valid[0]]*2]:
            with self.assertRaisesRegex(ValueError, "distinct in-game"):
                recipes.validate_review(dict(data, in_game=names))
        recipes.validate_review(dict(data, in_game=valid[:2]))

    def test_check_native_fixture_limits_before_launch(self):
        data = copy.deepcopy(self.spec)
        name = data["lights"][0][0]
        def validate(attachment):
            data["lights"] = [attachment]
            recipes.validate(self.spec["id"], self.row, data, recipes.LIB / self.folder)
        good = [name, [0, 0, 4], "fff0ff", 8, 16, True]
        validate(good)
        for key, value in ((1, [3,0,3]), (2, 1), (3, 8.001), (4, 16.01), (4, 0), (5, 1)):
            trial = copy.deepcopy(good)
            trial[key] = value
            with self.subTest(field=key), self.assertRaises(ValueError):
                validate(trial)
        with self.assertRaisesRegex(ValueError, "six fields"):
            validate(good[:-1])

    def test_reject_unowned_cells(self):
        source = kiosk()
        for bad in (source.replace(b"[resource]", b'[resource]\nscript = "bad"'),
                    source.replace(b"PackedInt32Array(", b"PackedInt32Array(-3, -1, -3, 1, "),
                    source.replace(b"PackedInt32Array(", b"PackedInt32Array(1, ")):
            with self.assertRaises(ValueError):
                recipes.prefab(bad)
        with self.assertRaisesRegex(ValueError, "Pad"):
            recipes.fits(recipes.prefab(source)[2], [-3, 2, 0, 2, 6, 3])

    def test_admission_is_separate_and_bound_to_the_assets(self):
        home = recipes.LIB / self.folder
        files = recipes.outputs(self.items)
        decision = admission.describe(self.spec, home, files)
        self.assertFalse(admission.approved(decision, decision, recipes.ROOT))
        claim = dict(decision, world_generation_enabled=True)
        with self.assertRaisesRegex(ValueError, "evidence"):
            admission.approved(claim, decision, recipes.ROOT)
        files[home / "site.gd"] += b"changed"
        stale = admission.describe(self.spec, home, files)
        with self.assertRaisesRegex(ValueError, "runtime assets"):
            admission.approved(claim, stale, recipes.ROOT)

    def test_camera_and_waypoint_contract(self):
        review = json.loads((recipes.LIB / self.folder / "review.json").read_bytes())
        recipes.validate_review(review)
        for key, wrong in [("seeds", [1703, 1703]), ("views", [review["views"][0]] * 2),
                           ("views", [["../escape", [0, 1, 0], [1, 0, 0], 70]]),
                           ("views", [["gate_pair", [0, 1, 0], [1, 0, 0], 70]]),
                           ("interior", [[1, 2]]), ("approach", [[0, 0, 0]])]:
            with self.subTest(key=key), self.assertRaises(ValueError):
                recipes.validate_review({**review, key: wrong})

if __name__ == "__main__":
    unittest.main()
