# SPDX-License-Identifier: 0BSD
import json
from pathlib import Path
import unittest
from unittest.mock import patch

import footprint
import recipes
from test_author_flow import command


class PlaceSizes(unittest.TestCase):
    def test_identifies_generated_cache_owners(self):
        for suffix, key in (("runtime/version/binary.dll", "runtime_builds"),
                            ("session/owner.json","check_files"),
                            ("profiles/own/owner","other_profile_files")):
            self.assertEqual(footprint.category(Path(suffix)), key)
        for folder in ("worlds", "terrain_cache", "cartography", "generation_plans", "shader_cache", "vulkan"):
            key = "graphics_caches" if folder in ("shader_cache", "vulkan") else folder
            name = Path("profiles/own/Godot/app_userdata/TerraForest")/folder/"a"/"b"
            self.assertEqual(footprint.category(name), key)

    def test_only_reads_one_package_and_our_private_tree(self):
        with patch.object(footprint, "sizes", side_effect=[{"site.tres": 41}, {"runtime_builds": 376}]) as count:
            out = json.loads(command("footprint", "place.next.hollow_yew"))
            self.assertEqual([x.args[0] for x in count.call_args_list],
                             [recipes.LIB/"next/hollow_yew", recipes.ROOT/".build/places_integration"])
            self.assertEqual((out["place_folder_bytes"],out["all_places_private_scratch_bytes"]), (41,376))
        with patch.object(footprint, "sizes") as count, self.assertRaisesRegex(SystemExit, "No Place registered"):
            command("footprint", "place.next.unknown")
        count.assert_not_called()
