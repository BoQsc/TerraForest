# SPDX-License-Identifier: 0BSD
import copy
import hashlib
import json
import unittest

import check_assets as c


def data(value):
    return json.dumps(value).encode()


class AssetChecks(unittest.TestCase):
    def test_indexed_lfs_uses_exact_staged_asset(self):
        blob = b"reviewed model"
        pointer = (f"version https://git-lfs.github.com/spec/v1\noid sha256:{hashlib.sha256(blob).hexdigest()}\n"
                   f"size {len(blob)}\n").encode()
        def git(*args):
            self.assertEqual(args[-1], ":TerraForest/actor.glb")
            return pointer if args[0] == "show" else resolved
        resolved = blob
        self.assertEqual(c.indexed_asset("actor.glb", git), blob)
        for resolved in (pointer, blob[:-1], b"x" * len(blob)):
            with self.assertRaisesRegex(ValueError, "mismatched"):
                c.indexed_asset("actor.glb", git)

    def setUp(self):
        self.row = dict(source="res://authoring/oak.glb", builder="rigid", item=1,
                        roles={}, license="CC0-1.0", notice="res://authoring/NOTICE.md")
        self.assets = {"oak": self.row}
        self.files = {name: b"content" for name in c.RECIPE | {
            "authoring/oak.glb", "authoring/NOTICE.md", c.OUT+"oak.res", c.OUT+"catalog.res"}}
        self.files["docs/deprecations.json"] = data(dict(entries=[]))

    def publish(self):
        self.files[c.CATALOG] = data(dict(schema=1, assets=self.assets))
        receipt = {"inputs": {}, "outputs": {}}
        for name, blob in self.files.items():
            if name in [c.RECEIPT,"docs/deprecations.json"]:
                continue
            group = "outputs" if name.startswith(c.OUT) else "inputs"
            receipt[group]["res://"+name] = hashlib.sha256(blob).hexdigest()
        self.files[c.RECEIPT] = data(receipt)

    def verify(self):
        return c.verify(self.files.__getitem__)

    def test_generic_asset_and_changed_input_or_output(self):
        self.publish()
        self.assertEqual(self.verify(), (1, 2))
        for name in ("authoring/oak.glb", "tools/asset_pipeline.gd", c.OUT+"oak.res"):
            with self.subTest(name=name):
                self.files[name] = b"changed"
                with self.assertRaisesRegex(ValueError, "stale"):
                    self.verify()
                self.files[name] = b"content"

    def test_distinct_non_item_and_published_adapter(self):
        del self.row["item"]
        self.row.update(builder="published", roles={"placed": "res://addons/forest/tree.scn"})
        del self.files[c.OUT+"oak.res"]
        self.files["addons/forest/tree.scn"] = b"tree"
        self.row["approved"] = dict(source=hashlib.sha256(b"content").hexdigest(),
                                    placed=hashlib.sha256(b"tree").hexdigest())
        self.publish()
        self.assertEqual(self.verify(), (1, 1))

    def test_seated_output_covers_body_and_lod_recipe(self):
        self.assets = {"character.survivor": self.row}
        del self.files[c.OUT + "oak.res"]
        self.row.update(builder="published", seated=True, roles={"body": "res://addons/body.res"},
                        approved={key: hashlib.sha256(b"content").hexdigest() for key in ("body", "source")})
        self.files.update({name: b"content" for name in c.SEAT_INPUTS | {"addons/body.res"}})
        self.files[c.OUT+"character.survivor.seated.res"] = b"seated"
        self.publish()
        self.assertEqual(self.verify(), (1, 2))
        for name in [*c.SEAT_INPUTS, c.OUT+"character.survivor.seated.res"]:
            previous = self.files[name]
            self.files[name] = b"changed"
            with self.assertRaisesRegex(ValueError, "stale"):
                self.verify()
            self.files[name] = previous
        self.row["roles"]["seated"] = "res://addons/body.res"
        self.publish()
        with self.assertRaisesRegex(ValueError, "seated meshes"):
            self.verify()

    def test_duplicate_identity(self):
        self.assets["another"] = copy.deepcopy(self.row)
        self.publish()
        with self.assertRaisesRegex(ValueError, "duplicate"):
            self.verify()

    def test_reserved_and_overlapping_products(self):
        for key in ("catalog", "shared_pickups", "oak.icon"):
            self.row["icon"] = True
            self.assets[key] = dict(self.row, item=2)
            self.publish()
            with self.assertRaisesRegex(ValueError, "colliding output"):
                self.verify()
            del self.assets[key]

    def test_retirement(self):
        self.files["docs/deprecations.json"] = data(dict(entries=[
            dict(status="retired", paths=["TerraForest/authoring/Oak.glb"])]))
        self.publish()
        with self.assertRaisesRegex(ValueError, "deprecated"):
            self.verify()

    def test_missing_approval_and_output(self):
        self.row["roles"]["first_person"] = "res://addons/view.scn"
        self.publish()
        with self.assertRaisesRegex(ValueError, "fit approval"):
            self.verify()
        self.row["roles"].clear()
        self.row["icon"] = True
        self.publish()
        with self.assertRaisesRegex(ValueError, "outputs"):
            self.verify()

    def test_no_shadowed_generated_role_or_unreviewed_rig(self):
        self.row.update(drop=True, roles={"drop": "res://addons/forest/tree.res"})
        self.publish()
        with self.assertRaisesRegex(ValueError, "duplicate role"):
            self.verify()
        self.row.update(roles={"action_rig": "res://addons/forest/tree.scn"})
        self.publish()
        with self.assertRaisesRegex(ValueError, "unverified rig"):
            self.verify()

    def test_shared_drop_output_and_recipe(self):
        self.row.update(drop=True)
        for name in (c.OUT+"oak.icon.res", c.OUT+"shared_pickups.res", "tools/pickup_meshes.gd"):
            self.files[name] = b"mesh"
        self.publish()
        self.assertEqual(self.verify(), (1, 4))
        self.files["tools/pickup_meshes.gd"] = b"changed"
        with self.assertRaisesRegex(ValueError, "stale"):
            self.verify()

    def test_procedural_recipe_uses_named_source(self):
        self.row.update(builder="supply", item=229, source="res://tools/pickup_meshes.gd")
        self.files["tools/pickup_meshes.gd"] = self.files.pop("authoring/oak.glb")
        self.files[c.OUT+"shared_pickups.res"] = b"batch"
        self.publish()
        self.assertEqual(self.verify(), (1, 3))
        self.row.update(item=999)
        self.publish()
        with self.assertRaisesRegex(ValueError, "invalid supply"):
            self.verify()

    def test_input_paths(self):
        for value in ("res://../user", "res://./tree", "res://C:/tree", "user://x", "res:///tree"):
            with self.assertRaises(ValueError):
                c.path(value)


if __name__ == "__main__":
    unittest.main()
