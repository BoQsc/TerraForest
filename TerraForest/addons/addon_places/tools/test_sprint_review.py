# SPDX-License-Identifier: 0BSD
import copy
import unittest

import runtime_review
import sprint_review as sprint


class ProtectedSprint(unittest.TestCase):
    def test_landmark_before_a_graphical_run(self):
        for recipe, sites in (("expedition",None),("island",[]),("metropolis",[3001,3002])):
            with self.assertRaisesRegex(ValueError,"Foundry Court"):
                runtime_review.validate_route("flats",dict(recipe=recipe),dict(landmarks=sites))
        runtime_review.validate_route("sprint",dict(recipe="expedition"),{})
        runtime_review.validate_route("flats",dict(recipe="island"),dict(landmarks=[3000]))
        runtime_review.validate_route("flats",dict(recipe="metropolis"),{})  # Pre-inventory receipt

    def test_exact_movement_and_occlusion(self):
        for mode, name in (("sprint","saved"), ("flats","flats")):
            data=dict(slot="Places_1",save_sha256="hash",requested_seconds=30,pacing="uncapped",
                      route_start=name,sprint_jump=True,diagnostic=False,building_front=mode=="flats",
                      occlusion_policy=dict(requested=False,first_mismatch_frame=-1),
                      block_occlusion=dict(enabled=False,published=0),terrain_occlusion=dict(uploads=0))
            sprint.verify(data,mode,"Places_1","hash")
            sprint.verify(dict(data,block_occlusion={}),mode,"Places_1","hash")
            for malformed in (None,{"enabled":False},{"published":0}):
                with self.assertRaises(ValueError):
                    sprint.verify(dict(data,block_occlusion=malformed),mode,"Places_1","hash")
            for key, wrong in (("slot","other"),("save_sha256","other"),("route_start","trader"),
                    ("sprint_jump",False),("building_front",mode!="flats"),("pacing","gameplay"),
                    ("diagnostic",True),("requested_seconds",1)):
                with self.assertRaises(ValueError):
                    sprint.verify({**data,key:wrong},mode,"Places_1","hash")
            for system, key in (("block_occlusion","enabled"),("block_occlusion","published"),
                    ("terrain_occlusion","uploads"),("occlusion_policy","requested"),
                    ("occlusion_policy","first_mismatch_frame")):
                changed=copy.deepcopy(data)
                changed[system][key]=1
                with self.assertRaises(ValueError):
                    sprint.verify(changed,mode,"Places_1","hash")
