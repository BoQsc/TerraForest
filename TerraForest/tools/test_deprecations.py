# SPDX-License-Identifier: 0BSD
"""Check deprecation lifecycle, lookup and coverage of the original asset family."""
import json
import re
import unittest
from unittest.mock import patch

import deprecations as registry


def read(path):
    return json.loads((registry.ROOT / "TerraForest" / path).read_bytes())


class RegisterTests(unittest.TestCase):
    def setUp(self):
        self.data = read("docs/deprecations.json")
        self.entries = registry.validate(self.data, lambda p: (registry.ROOT / p).is_file())
        self.by_id = {row["id"]: row for row in self.entries}

    def test_scoped_search(self):
        def ids(term):
            return {e["id"] for e in registry.search(self.entries, term)}
        self.assertEqual(ids("ranger"), {"ranger-rifle", "ranger-vehicle"})
        self.assertEqual(ids(r"TerraForest\addons\tf_ranger\assets\Vehicle.parked.res"), {"ranger-vehicle"})
        self.assertEqual(ids("res://mods/bg5_runtime/door_frame.glb"), {"bg5-door"})
        self.assertEqual(ids("addons/tf_ranger/assets/Vehicle.glb.import"), {"ranger-vehicle"})
        self.assertEqual(ids("furniture/shelf/v1"), {"bg5-shelf"})
        self.assertEqual(ids("VORAN"), {"px9"})
        self.assertFalse(ids("addons/house_lights/assets/room_lamp.glb"))
        self.assertFalse(ids("addons/structures/packs/homestead_10/models/dining_chair.tres"))

    def test_history_and_evidence(self):
        entry = self.by_id["px9"]
        missing = entry["paths"][0]
        with self.assertRaisesRegex(ValueError, "missing paths"):
            registry.validate(self.data, lambda p: p != missing)
        entry["status"] = "retired"
        registry.validate(self.data, lambda p: p != missing)
        with self.assertRaisesRegex(ValueError, "missing evidence"):
            registry.validate(self.data, lambda p: p != entry["evidence"][0])
        with self.assertRaisesRegex(ValueError, "stable IDs"):
            registry.validate(self.data, lambda p: True, ["lost"])

    def test_invalid_records(self):
        for field, value in [("id", "ranger-rifle"), ("status", "done"), ("since", "invalid"),
                             ("evidence", []), ("paths", ["../outside"]), ("remaining", " ")]:
            with self.subTest(field=field), self.assertRaises(ValueError):
                data = read("docs/deprecations.json")
                next(e for e in data["entries"] if e["id"] == "px9")[field] = value
                registry.validate(data, lambda p: True)

    def test_only_new_literal_dependencies_warn(self):
        diff = ('+++ b/props.gd\n'
                '-load("res://mods/bg5_runtime/table.glb")\n'
                '+load("res://mods/bg5_runtime/door_leaf.glb")\n'
                '+load("res://mods/bg5_runtime/door_frame.glb")\n'
                '+var key = "furniture/shelf/v1"\n')
        self.assertEqual(registry.added_references(self.entries, diff), {"bg5-door": {"props.gd"}})

    def test_staged_check_uses_index(self):
        register = json.dumps(self.data)
        # Include every other registered file so the missing indexed weapon
        # is tested independently of entry order and other retirements.
        missing = self.by_id["px9"]["paths"][0]
        files = {path for row in self.entries for field in ("paths", "successors", "evidence")
                 for path in row.get(field, ())}
        files.remove(missing)
        index = "\0".join([registry.REGISTER, *sorted(files)])
        with patch.object(registry, "git", side_effect=[index, registry.REGISTER,
                                                       register, register]):
            with self.assertRaisesRegex(ValueError, "px9 missing paths file: " + re.escape(missing)):
                registry.staged()

    def test_bg5_consumers_and_derivatives(self):
        bake = read("mods/bg5_runtime/bake.json")
        recipe = read("authoring/bg5/runtime_recipe.json")
        for asset in recipe["assets"]:
            name = asset["name"]
            entry = self.by_id["bg5-" + name.split("_")[0]]
            if entry["status"] == "retired":
                continue
            expected = {"TerraForest/authoring/bg5/" + asset["source"]}
            output = bake["assets"][name]
            expected.add(output["glb"].replace("res://", "TerraForest/"))
            if "prefab" in output:
                prefab = output["prefab"].replace("res://", "TerraForest/")
                expected.add(prefab)
                expected.update("TerraForest/" + path for path in re.findall(
                    r'path="res://(addons/structures/textures/bg5/[^"]+\.png)"',
                    (registry.ROOT / prefab).read_text()))
            if name == "door_leaf":
                motion = read("addons/structures/door_animation/provenance.json")
                expected.add(motion["output"].replace("res://", "TerraForest/"))
            self.assertFalse(expected.difference(entry["paths"]))

    def test_retired_world_art_is_absent(self):
        for name in ("bg5-door", "bg5-table", "bg5-chair", "bg5-shelf", "bg5-chest", "ranger-vehicle"):
            entry = self.by_id[name]
            self.assertEqual(entry["status"], "retired")
            for path in entry["paths"]:
                for suffix in ("", ".import"):
                    self.assertFalse((registry.ROOT / (path + suffix)).exists(), path + suffix)
        self.assertEqual(read("mods/bg5_runtime/door.objects.json")["replacements"][0]["visual"],
                         {"source": "builtin:wooden_door"})

    def test_clyoan_migrations(self):
        catalog = read("authoring/clyoan/catalog.json")
        sources = {"TerraForest/" + m["path"] for p in catalog["packages"]
                   if p["folder"] in ("vehicles", "props") for m in p["models"]}
        linked = {path for e in self.entries if e["id"].startswith("bg5-") or e["id"] == "ranger-vehicle"
                  for path in e["successors"]}
        separate = {path for path in sources if "/IRONVAULT-M420/" in path}
        self.assertEqual(len(separate), 2)
        self.assertEqual(sources - separate, {p for p in linked if "/authoring/clyoan/" in p})
        self.assertIn("TerraForest/addons/structures/props/chest.res", self.by_id["bg5-chest"]["successors"])


if __name__ == "__main__":
    unittest.main()
