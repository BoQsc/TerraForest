# SPDX-License-Identifier: 0BSD
import argparse
import copy
import unittest

import play_review as play
import trip_cost

ID = "place.next.example"


def selected(*options):
    parser = argparse.ArgumentParser()
    play.setup(parser)
    return parser.parse_args([ID, *options])


class PlayReviewTests(unittest.TestCase):
    def test_creation_defaults_and_old_receipts_are_distinct(self):
        def resolve(mode="survey",source=None,*options):
            parser=argparse.ArgumentParser()
            play.runner.setup(parser)
            args=parser.parse_args([ID,mode,"--config","reference",*options])
            play.runner.scenario(args,source)
            return args.recipe,args.generator,args.seed
        self.assertEqual(resolve(),("expedition",33,1703))
        self.assertEqual(resolve("survey",None,"--recipe","metropolis"),("metropolis",33,1703))
        self.assertEqual(resolve("survey",None,"--recipe","island"),("island",38,1703))
        prior=dict(recipe="metropolis",generator=35,seed=0)
        self.assertEqual(resolve("inspect",prior),("metropolis",35,0))
        self.assertEqual(resolve("inspect",prior,"--seed","42"),("metropolis",35,42))
        self.assertEqual(resolve("rotations"),("expedition",35,1703))
        self.assertEqual(resolve("replay"),("expedition",35,1703))

    def test_phase_totals_must_reconstruct_the_whole_measurement(self):
        lap = dict(frame_usec=[5000,7000],phases=[1200,2700,1100,12,17,28,1, 2000,3000,2000,13,16,24,2],
                   cycles=112,phase_cycles=110,ticks=3)
        info = trip_cost.phase_report([lap,lap])
        self.assertEqual(info["physics_ticks"],6)
        self.assertEqual(info["mean"]["ms"],[1.6,2.85,1.55])
        self.assertEqual(info["longest"]["pose"],1)
        for changes in (dict(ticks=0),dict(cycles=100),dict(phase_cycles=108),
                        dict(phases=lap["phases"][:-1]),dict(frame_usec=[4999,7000])):
            with self.assertRaises(ValueError):
                trip_cost.phase_report([lap, dict(lap,**changes)])
        with self.assertRaises(ValueError):
            trip_cost.ReplayProgress().accept("A",{"phase_timing":True},{})

    def test_return_to_installed_reader(self):
        old=dict(identity=ID, recipe="island",seed=0,created_with_site=False,config="installed")
        args=selected("--legacy-return","--config","release","--support","revised","--providers","world")
        self.assertEqual(play.sequence(args,old,{}),["inspect"]*3)
        for bad in (None,dict(old,created_with_site=True),dict(old,config="release")):
            with self.assertRaises(ValueError):
                play.sequence(args,bad,{})
        with self.assertRaises(ValueError):
            play.sequence(selected("--legacy-return"),old,{})
        step=play.command(args,"inspect",0,"island",38,"fresh",returning=True)
        self.assertEqual((step.config,step.source,step.support,step.providers),("installed","fresh",None,None))
        original=dict(navigation="a",places=17,roads=3608,models=136,marker="absent")
        test=dict(original,models=154,surfaces=dict(base="hash",loaded="hash",present=[],compiled=0))
        play.legacy_audit(original,test,False)
        play.legacy_audit(original,dict(test,models=136),True)
        with self.assertRaises(ValueError):
            play.legacy_audit(original,test,True)
        for bad in (dict(test,roads=3607),dict(test,models=135),
                    dict(test,surfaces=dict(test["surfaces"],loaded="other"))):
            with self.assertRaises(ValueError):
                play.legacy_audit(original,bad,False)

    def test_private_browser_preserves_control_slots(self):
        profile="0123456789abcdef"*2
        slot, none = play.runner.browser_slot("generate",profile,None,"debug")
        self.assertEqual(none,"")
        prior = dict(slot=slot, created_with_site=True)
        other, retained = play.runner.browser_slot("recreate",profile,prior,"installed")
        self.assertNotEqual(other,slot)
        self.assertEqual(retained,slot)
        self.assertEqual(play.runner.browser_slot("inspect",profile,dict(prior,slot=other),"installed"),
                         (other,slot))
        for bad in [None, dict(prior,slot="Other"), dict(prior,created_with_site=False), dict(prior,slot=other)]:
            with self.assertRaises(ValueError):
                play.runner.browser_slot("recreate",profile,bad,"installed")

        second=dict(prior,slot=other,sibling=slot)
        third=play.runner.browser_slot("recreate",profile,second,"landscape")
        self.assertEqual(third,(slot+"_3",slot))
        self.assertEqual(play.runner.browser_slot("resume", profile, dict(second,slot=third[0]), "installed"), third)
        for previous in [dict(second,slot=third[0]),dict(second,sibling="other"),dict(prior,slot=slot+"_4")]:
            with self.assertRaises(ValueError):
                play.runner.browser_slot("recreate",profile,previous,"landscape")

    def test_browser_and_restoration(self):
        stages = play.sequence(selected("--views","--motion","--tools"),None,{"damage":{"destroy":True}})
        self.assertEqual(stages, ["plan","generate","switch","switch","interact","resume","travel","damage","inspect"])
        current = dict(identity=ID, recipe="island",seed=0,created_with_site=True)
        self.assertEqual(play.sequence(selected(),current,{}),["switch","switch","interact","inspect"])
        current["created_with_site"] = False
        self.assertEqual(play.sequence(selected(),current,{}),["inspect"])
        for args in (["--views"], ["--seed","2"], ["--recipe","expedition"], ["--motion"], ["--tools"]):
            with self.assertRaises(ValueError):
                play.sequence(selected(*args),current,{})
        with self.assertRaises(ValueError):
            play.sequence(selected("--tools"),None,{})
        with self.assertRaises(ValueError):
            play.sequence(selected("--support","revised"),None,{})
        with self.assertRaises(ValueError):
            play.sequence(selected(),dict(current,identity=ID+"2"),{})

    def test_launcher_reuses_the_protected_parser(self):
        s = selected("--config","debug","--providers","counted","--support","revised")
        self.assertTrue(play.command(s,"resume",42,"island",38,"source").preview_map)
        step = play.command(s,"travel",42,"island",38,"source")
        self.assertEqual((step.config,step.motion_stills,step.seed,step.generator,step.source),
                         ("debug",True,42,38,"source"))
        self.assertEqual(step.providers,"counted")
        self.assertEqual(step.support,"revised")
        self.assertFalse(play.command(s,"inspect",42,"island",38,"source").motion_stills)

    def test_walk_alone_does_not_prove_a_road_surface(self):
        visit = dict(navigation="a",places=8,roads=22,models=101,marker="here",ticks=12,route=[1])
        for bad in ({"state":"missing","reason":"water"}, {"state":"intentional","reason":""}):
            with self.assertRaises(ValueError):
                play.audit(dict(visit,road_connection=bad), {}, "interact")
        for ok in ({"state":"intentional","reason":"Boat access"}, {"state":"connected","kind":"driveway"}):
            play.audit(dict(visit,road_connection=ok), {}, "interact")

    def test_unchanged_world_and_no_untested_steps(self):
        seen = {}
        basics = dict(navigation="a",places=8,roads=22,models=101,marker="(2, 4, -1)")
        play.audit(basics,seen,"source")
        for changed in basics.keys():
            with self.assertRaises(ValueError):
                play.audit({**basics,changed:"drift"},seen,"inspect")
        with self.assertRaises(ValueError):
            play.audit({"first":{"fit":{}}},seen,"plan")
        with self.assertRaises(ValueError):
            play.audit(dict(basics, pictures=["gate"], preview={"marker":basics["marker"]},
                            wild_cover={"blocked":[5]}),seen,"resume")
        with self.assertRaises(ValueError):
            play.audit(dict(basics, pictures=["gate"], preview={"marker":"different"}),seen,"resume")

    def test_both_cadences_must_be_comparable_before_next_launch(self):
        def samples(rates=(2100,2150,2200)):
            return {"gameplay":(rates,{}),"uncapped":((2000,2050,2100),{})}
        first=trip_cost.check_clocks("a",samples())
        self.assertEqual(trip_cost.check_clocks("b",samples(),first),first)
        with self.assertRaisesRegex(ValueError,"gameplay GPU clocks"):
            trip_cost.check_clocks("first",samples((1750,2150,2235)))
        with self.assertRaisesRegex(ValueError,"gameplay GPU clocks"):
            trip_cost.check_clocks("b",samples((2445,2500,2520)),first)
        missing=samples()
        missing["uncapped"]=((),{})
        with self.assertRaisesRegex(ValueError,"uncapped GPU clocks"):
            trip_cost.check_clocks("b",missing)
        with self.assertRaises(ValueError):
            trip_cost.check_clocks("partial",{})

    def test_cost_per_frame_uses_total_work_and_all_laps(self):
        laps=[dict(frame_usec=[12500,12500,33000],thread_us=30000,cycles=72_000_000),
              dict(frame_usec=[16667],thread_us=6000,cycles=12_000_000)]
        self.assertEqual(trip_cost.per_frame(laps),
                         dict(thread_ms_per_frame=9,million_cycles_per_frame=21,
                              thread_ms=36,cycles=84))
        with self.assertRaises(ValueError):
            trip_cost.per_frame([])

    def test_camera_pair_is_frozen_per_inspection(self):
        args = dict(utc="test",mode="travel",engine="one",seed=3,generator=35,recipe="expedition",identity=ID,
                    marker=7400,config="release",providers=None,support=None,enabled=True,build="sdk",
                    snapshot=True,read_only_world="one",source="receipt1",profile="private1",inputs={})
        data = dict(quality=[1920,1080,1,1],coverage={"owners":12},models=130,foliage=17,route_sha="arc",
                    navigation="digest",places=13,roads=431,marker="here",basis="north",loaded={"prop":13})
        other=dict(args,read_only_world="two",source="receipt2",profile="private2")
        common={}
        for arm in "AAABBAAB":
            self.assertEqual(trip_cost.same_scenario(common,args if arm=="A" else other,
                             data if arm=="A" else dict(data,foliage=12)),arm)
        for changes in (dict(source="third"),dict(profile="private3"),dict(read_only_world="two"),
                        dict(read_only_world="another"),dict(source=""),dict(seed=7)):
            with self.assertRaises(ValueError):
                trip_cost.same_scenario(copy.deepcopy(common),dict(args,**changes),data)
        for changes in (dict(navigation="other"),dict(opened={"a":1}),dict(basis="west"),
                        dict(loaded={"prop":12}),dict(route_sha="hill"),dict(foliage=3)):
            with self.assertRaises(ValueError):
                trip_cost.same_scenario(copy.deepcopy(common),args,dict(data,**changes))

    def test_route_comparison_preserves_all_common_inputs(self):
        args = dict(utc="test",mode="replay",engine="one",seed=3,generator=35,recipe="expedition",identity=ID,
                    marker=7400,config="debug",providers=None,support=None,enabled=True,build="sdk",
                    inputs={"script":"same",".build/yew_banks/control":"value"},
                    checkpoint={"groups":{"generated_region":"yes","structures":"yes","world_recipe_v1":"yes",
                                "terrain":"different allowed"},"marker":[1,2,3],"phase":"A","props":3})
        data = dict(quality=[1920,1080,1,1],coverage={"owners":12},models=130,instances=[1,2,3],
                    props=3,foliage=17,route_sha="arc")
        common = {}
        self.assertEqual(trip_cost.same_scenario(common,args,data),"A")
        still = dict(health=100, deaths=0, position="(0,0,0)")
        watched = dict(data,actor_before=still,actor_after=still)
        same = {}
        self.assertEqual(trip_cost.same_scenario(same,args,watched),"A")
        for changed in (dict(still,health=90),dict(still,deaths=1)):
            with self.assertRaisesRegex(ValueError,"damaged"):
                trip_cost.same_scenario(same,args,dict(watched,actor_after=changed))
        with self.assertRaisesRegex(ValueError,"observer position"):
            trip_cost.same_scenario(same,args,dict(watched,actor_before=dict(still, position="changed")))
        trial = copy.deepcopy(args)
        trial["checkpoint"]["phase"]="B"
        trial["checkpoint"]["groups"]["terrain"]="revised"
        self.assertEqual(trip_cost.same_scenario(common,trial,dict(data,foliage=5)),"B")
        for key in ["coverage","models","route_sha","instances","props"]:
            with self.assertRaises(ValueError):
                trip_cost.same_scenario(common,args,{**data,key:None})
        for key in ["structures","generated_region","world_recipe_v1"]:
            other=copy.deepcopy(args)
            other["checkpoint"]["groups"][key] = "changed"
            with self.assertRaises(ValueError):
                trip_cost.same_scenario(common,other,data)
        with self.assertRaises(ValueError):
            trip_cost.same_scenario(common,args,dict(data,quality=[1280,720,1,1]))
