# SPDX-License-Identifier: 0BSD
import copy
import unittest

import recipes
import review_inputs


class PlayableProfiles(unittest.TestCase):
    def test_build_vs_damage(self):
        spec = {"models": {"pole":["Street light","metal",120],
                           "headstone":["Round headstone","concrete",140],
                           "gate":["Gate","wood",100]}, "paired_doors":{"gate":0.86}}
        original = copy.deepcopy(spec)
        profiles = recipes.fixture_profiles("garden",spec)
        self.assertEqual(profiles["pole"],["Street light","metal",120,"other","garden/pole/v1"])
        self.assertEqual(profiles["headstone"],["Round headstone","concrete",140,"stone","garden/headstone/v1"])
        self.assertEqual(profiles["gate_right"],["Gate","wood",100,"wood","garden/gate_right/v1"])
        self.assertEqual(original, spec)

    def test_tool_contact_bounds(self):
        data = {"schema":1,"license":"CC0-1.0","seeds":[7],"views":[["front",[1,2,3],[0,1,1],65]],
                "approach":[],"interior":[[0,0,3]],"return":[],
                "damage":{"at":[0,0,3],"model":"pole","aim":[2.7,1.4,3],"destroy":True}}
        recipes.validate_review(data)
        for key,value in (("at",[0,0,2]), ("model","../missing"), ("aim",[3.51,1.52,3]), ("destroy",1)):
            case = copy.deepcopy(data)
            case["damage"][key] = value
            with self.assertRaises(ValueError):
                recipes.validate_review(case)

    def test_world_capacity_and_legacy_setup_are_reproducible(self):
        for name, profiles in (("addons/tf_runtime/engine/save_store.gd", review_inputs.PROVIDERS),
                               ("addons/world_runtime/world_persistence.gd", review_inputs.RECEIVER)):
            data = (recipes.ROOT/name).read_bytes()
            original = review_inputs.bind(data, profiles, "existing")
            host = review_inputs.bind(original, profiles, "world")
            self.assertNotEqual(original, host)
            self.assertIn(b"register_world_components(", host)
            for option in profiles:
                variant = review_inputs.bind(host, profiles, option)
                self.assertEqual(review_inputs.bind(variant, profiles, "existing"), original)
            with self.assertRaises(ValueError):
                review_inputs.bind(data+data, profiles, "existing")

    def test_control_binding_is_reversible(self):
        data = (recipes.LIB/"runtime/recipe.gd").read_bytes()
        original = review_inputs.bind(data,review_inputs.OBJECTS,"original")
        compiled = review_inputs.bind(original,review_inputs.OBJECTS,"compiled")
        self.assertNotEqual(original,compiled)
        self.assertEqual(compiled,data.replace(b"\r\n",b"\n"))
        with self.assertRaises(ValueError):
            review_inputs.bind(compiled+compiled,review_inputs.OBJECTS,"original")
