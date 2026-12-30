# SPDX-License-Identifier: 0BSD
"""Offline contract between a Place, the native grove packet and the private preview."""
import io
import json
import unittest
import zipfile

import recipes
import runtime_review

HOME = recipes.LIB / "next/alder_run"


class WoodlandTests(unittest.TestCase):
    def setUp(self):
        self.spec = json.loads((HOME / "world.json").read_bytes())
        self.planting = json.loads((HOME / "landscaping.json").read_bytes())
        self.drive = dict(self.planting, driveway=True)

    def test_road_notice_distinguishes_omission_from_choice(self):
        for spec in ({}, {"landscape":{"trail":False, "finish":True}}):
            self.assertIn("MISSING", recipes.connection_notice(spec))
        reason = "Reach the fishing camp by boat"
        message = recipes.connection_notice({"no_road": reason})
        self.assertIn("INTENTIONALLY DISCONNECTED", message)
        self.assertIn(reason, message)
        self.assertIn("REQUIRED trail", recipes.connection_notice({"landscape":{"trail":True,"finish":True}}))
        for bad in ({"no_road":" "}, {"no_road":False}, {"no_road":"Foot only", "landscape":self.drive},
                    {"landscape":dict(self.drive,trail=True)}, {"landscape":dict(self.drive,finish=False)},
                    {"landscape":dict(self.planting,driveway=1)}):
            with self.assertRaises(ValueError):
                recipes.connection(bad)

    def test_driveway_requires_live_mask_and_shared_finish(self):
        design = {"landscape":self.drive}
        path = HOME/"ground.preview.txt"
        surface = recipes.validate_finish(path if path.exists() else HOME/"ground.gdshaderinc")
        self.assertEqual(recipes.connection(design, surface),"driveway")
        for bad in (surface.replace("plot_access","fixed"),surface.replace("plot_road","fake"),
                    surface.replace("place_driveway","legacy")+" // place_driveway(p,plot_road,plot_drive,w)"):
            with self.assertRaises(ValueError):
                recipes.connection(design,bad)

    def test_native_constraints(self):
        validate = lambda v: recipes.validate_groves(v, terrain=self.spec["terrain"])
        validate(self.planting["groves"])
        validate([[-33, 1, 4], [80, -48, 64]])
        for bad in ([], [1, 2, 3], [[False, 50, 5]], [[40, 4, 3]], [[-65, 48, 65]],
                    [[40, 1.5, 6]], [[40, 0, 9], [40, 0, 10]], [[-97, -28, 4]],
                    [[0, 11, 6]], [[8, 41, 12]], [[6, 14, 4]]):
            with self.subTest(bad=bad), self.assertRaises(ValueError):
                validate(bad)

    def test_whole_world_capacity(self):
        def row(n):
            return ({"landscape": {"groves": [[36, -4, 7]] * n}}, {}, "")
        self.assertEqual(recipes.grove_budget([row(15), row(17), ({}, {}, "")]), 32)
        with self.assertRaises(ValueError):
            recipes.grove_budget([row(16), row(17)])

    def test_groves_avoid_depot_working_space(self):
        boxes = json.loads((HOME/"reservations.json").read_bytes())["clearances"]
        boxes.append({"min": [-18, 0, -11], "size": [36, 1, 22]})
        for x, z, radius in self.planting["groves"]:
            for box in boxes:
                x0, _, z0 = box["min"]
                sx, _, sz = box["size"]
                dx, dz = max(x0-x, 0, x-x0-sx), max(z0-z, 0, z-z0-sz)
                self.assertGreaterEqual(dx*dx+dz*dz, radius*radius)

    def test_every_orientation_anchor_recovers_the_same_forward_axis(self):
        import runpy
        author = runpy.run_path(str(HOME/"author.py"))
        scene, _ = author["design"]()
        gate = self.spec["terrain"]["approach"][0]
        distance = self.planting["min_distance"]
        for kind in self.planting["anchors"]:
            anchors = [(t[9], gate-t[11]) for m, t in scene.parts if m == kind]
            self.assertTrue(any(abs(x) <= 1.5 and z >= distance for x, z in anchors))
            self.assertFalse(any(abs(z) <= 1.5 and abs(x) >= distance for x, z in anchors))
            self.assertFalse(any(abs(x) <= 1.5 and z <= -distance for x, z in anchors))

    def test_denser_forest_keeps_a_clear_approach(self):
        # A low bias in the meadow used to leave sightlines open all the way
        # through the original three small groves. Check the footprint before
        # spending a new island on the native scatter.
        groups = self.planting["groves"]
        for x_min, z_min in [(-64,-30), (26,-30), (-19,-64)]:
            samples = [(x,z) for x in range(x_min,x_min+38,2) for z in range(z_min,z_min+40,2)]
            hits = sum(any((x-a)**2+(z-b)**2 <= (r-4)**2 for a,b,r in groups) for x,z in samples)
            self.assertGreater(hits, .82*len(samples))
        for x,z,r in groups:
            distance = max(abs(x)-3,0)**2 + max(10-z,0,z-42)**2
            self.assertGreaterEqual(distance,r*r)

    def test_preview_bake_requires_a_studio_receipt(self):
        for stamp in ("", "other", "../20261230T120100000001Z"):
            with self.assertRaises(ValueError):
                runtime_review.planting_preview(HOME,stamp,b"")

    def test_preview_only_supplies_compiled_bindings(self):
        original = (HOME/"site.gd").read_bytes()
        with zipfile.ZipFile(io.BytesIO(runtime_review.landscape_preview(HOME))) as pack:
            expected = ["landscape.gd", "site.gd", "world_index.gd"]
            preview = HOME/"ground.preview.txt"
            if preview.exists():
                expected.append("ground.gdshaderinc")
                self.assertEqual(pack.read("addons/addon_places/next/alder_run/ground.gdshaderinc"), preview.read_bytes())
            self.assertEqual(sorted(name.split("/")[-1] for name in pack.namelist()), sorted(expected))
            candidate = pack.read("addons/addon_places/next/alder_run/site.gd")
            self.assertIn(b"const ENABLED = true", candidate)
            self.assertIn(b'"groves":', candidate)
            self.assertIn(b'"driveway":true', candidate)
        self.assertEqual((HOME/"site.gd").read_bytes(), original)
        with self.assertRaises(ValueError):
            runtime_review.bundle("landscape", HOME, None, None, replay={"injected": b"x"})
