# SPDX-License-Identifier: 0BSD
import json
import unittest

import admission
import check
import encounters
import recipes
from test_author_flow import virtual_files


def sheet(*rows):
    return json.dumps({"schema": 1, "license": "CC0-1.0", "residents": list(rows)}).encode()


class EncounterTests(unittest.TestCase):
    home = recipes.LIB / "next/alder_run"
    path = home / "encounters.json"
    first = {"slot": 4, "area": "Office", "at": [15.6, 0, 3.54], "state": "seated",
             "chance": 100, "yaw": 90}

    def test_strict_sheet(self):
        for field, value in [("slot", 0), ("slot", 256), ("area", ""), ("state", "unknown"),
                             ("at", [0, 0]), ("at", [1, .2, 0]), ("at", [float("nan"), 0, 0]),
                             ("chance", 0), ("chance", 101), ("chance", True), ("yaw", -181),
                             ("actor", "fake")]:
            with self.subTest(field=field), virtual_files({self.path: sheet(dict(self.first, **{field:value}))}):
                with self.assertRaises(ValueError):
                    encounters.sheet(self.home)
        for rows in ([], [self.first, self.first], [dict(self.first, slot=i+1) for i in range(17)]):
            with virtual_files({self.path: sheet(*rows)}), self.assertRaises(ValueError):
                encounters.sheet(self.home)

    def test_peaceful_intent(self):
        for reason in ("", " ", None, True, 5):
            data = {"schema": 1, "license": "CC0-1.0", "peaceful": reason}
            with virtual_files({self.path: json.dumps(data).encode()}), self.assertRaises(ValueError):
                encounters.sheet(self.home)
        both = dict(json.loads(sheet(self.first)), peaceful="Boat landing")
        with virtual_files({self.path: json.dumps(both).encode()}), self.assertRaises(ValueError):
            encounters.sheet(self.home)

    def test_footprint(self):
        prefab = (self.home / "building.tres").read_bytes()
        for pos,why in (([0, 1, 0],"supported"), ([-12.5, 0, -1.5],"intersects blocks"),
                        ([-14, 0, 1.6],"truck"), ([15.6, 0, 3.1],"overlaps another")):
            plan = {"residents": [self.first, dict(self.first, at=pos, slot=2)]}
            with self.subTest(pos=pos), self.assertRaisesRegex(ValueError, why):
                encounters.check_space(plan, prefab, self.home)

    def test_binding_fingerprint_and_cache(self):
        items = recipes.inputs(check.catalogue()[0])
        spec = next(s for s, _, name in items if name == "next/alder_run")
        key = self.home/"site.gd"
        second = dict(self.first, slot=1, state="awake", at=[-4.35, 0, 4.2])
        with virtual_files({self.path: sheet(self.first, second)}):
            a = recipes.outputs(items)
        with virtual_files({self.path: sheet(second, self.first)}):
            b = recipes.outputs(items)
        self.assertEqual(a, b)
        with virtual_files({self.path: sheet(second, dict(self.first, chance=35))}):
            c = recipes.outputs(items)
        self.assertNotEqual(admission.fingerprint(spec,self.home,a), admission.fingerprint(spec,self.home,c))
        self.assertEqual([p for p in a if a[p] != c[p]], [key])
        self.assertEqual(a[key].split(b'"digest":')[1].splitlines()[0],
                         c[key].split(b'"digest":')[1].splitlines()[0])

    def test_preview_of_unpublished_binding(self):
        import io
        import runtime_review
        import zipfile
        site = self.home/"site.gd"
        disabled = site.read_bytes().replace(b"const ENABLED = true", b"const ENABLED = false")
        paths = {site: disabled, self.home/"encounters.preview.json": sheet(self.first)}
        from unittest.mock import patch
        rows = check.catalogue()[0]
        with virtual_files(paths), patch.object(check, "catalogue", return_value=(rows, 9)):
            with zipfile.ZipFile(io.BytesIO(runtime_review.encounter_preview(self.home))) as pack:
                candidate = pack.read(site.relative_to(recipes.ROOT).as_posix())
            self.assertIn(b"const ENABLED = true", candidate)
            self.assertIn(b'"area":"Office"', candidate)
            self.assertEqual(site.read_bytes(), disabled)

    def test_private_sheet_is_separate(self):
        items = recipes.inputs(check.catalogue()[0])
        key = self.home/"site.gd"
        fixture = {self.home/"encounters.preview.json": sheet(dict(self.first, area="Preview"))}
        with virtual_files(fixture):
            self.assertNotIn(b'"area":"Preview"', recipes.outputs(items)[key])
            self.assertIn(b'"area":"Preview"', recipes.outputs(items,preview_encounters=True)[key])
