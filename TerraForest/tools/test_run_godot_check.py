# SPDX-License-Identifier: 0BSD
"""Exercise isolation arguments and process failures without launching a world."""
import sys
import tempfile
import unittest
from unittest.mock import patch
from pathlib import Path
from run_godot_check import command_for, execute, verify_pack_native, planned_report_bytes, retain_object_captures
from run_godot_check import survivor_study_bake, arm_studio_bytes, loading_experiment_limits, LIMITS


class CheckLauncherTests(unittest.TestCase):
    def test_clyoan_in_memory_review(self):
        from run_godot_check import clyoan_source_bytes
        base = ["--script", "res://tests/clyoan_sources.gd", "--", "--temporary", "--check-evidence-dir=a"]
        headless = ["godot", "--headless", *base]
        review = ["godot", "--windowed", *base, "--isolated-render"]
        self.assertEqual(planned_report_bytes(headless), 512 * 1024)
        self.assertEqual(planned_report_bytes(review), 2 * 2**20)
        for invalid in (review[:-1], headless + ["--isolated-render"], review + ["--publish"],
                        headless[:-1], ["godot", "--fullscreen", *base]):
            self.assertFalse(clyoan_source_bytes(invalid))

    def test_clyoan_motion_review_scope(self):
        from run_godot_check import asset_check_bytes
        base = ["godot", "--windowed", "--script", "res://tests/clyoan_motion.gd",
                "--", "--temporary", "--check-evidence-dir=a", "--isolated-render"]
        for extra in ([], ["--measure"]):
            self.assertEqual(planned_report_bytes(base + extra), 6 * 2**20)
        for invalid in (base[:-1], base + ["--publish"], base + ["--script", "extra.gd"],
                        [base[0], "--headless", *base[2:]]):
            self.assertFalse(asset_check_bytes(invalid))

    def test_infected_civilian_storage_scope(self):
        from run_godot_check import infected_civilian_check
        cmd = ["godot", "--script", "res://tests/infected_civilian.gd", "--", "--temporary",
               "--check-evidence-dir=a", "--isolated-render"]
        allowed = dict(LIMITS, scratch=2571842061, reports=4335192426 + 4 * 2**20)
        for mode, kib in (("--civilian-control", 96), ("--civilian-a", 96), ("--civilian-preview", 448),
                          ("--civilian-motion", 1504)):
            self.assertTrue(infected_civilian_check(cmd + [mode]))
            self.assertEqual(loading_experiment_limits(cmd + [mode]), allowed)
            self.assertEqual(planned_report_bytes(cmd + [mode]), kib * 1024)
        for mode, kib in (("--civilian-before", 96), ("--civilian-actions", 96), ("--civilian-encounter", 2656),
                          ("--civilian-chase", 320)):
            self.assertTrue(infected_civilian_check(cmd + [mode]))
            self.assertEqual(loading_experiment_limits(cmd + [mode]),
                             dict(LIMITS, scratch=2578364378, reports=4339074119 + 8 * 2**20))
            self.assertEqual(planned_report_bytes(cmd + [mode]), kib * 1024)
            self.assertFalse(infected_civilian_check(cmd + [mode, "--civilian-preview"]))
        for mode, kib in (("--civilian-impact-control", 96), ("--civilian-impact", 96),
                          ("--civilian-lab-control", 96), ("--civilian-lab", 96), ("--civilian-lab-film", 2400),
                          ("--civilian-poses", 512), ("--civilian-drag-hits", 2656), ("--civilian-limp-hits", 2656)):
            self.assertTrue(infected_civilian_check(cmd + [mode]))
            self.assertEqual(loading_experiment_limits(cmd + [mode]),
                             dict(LIMITS, scratch=2578364378, reports=4346392306 + 12 * 2**20))
            self.assertEqual(planned_report_bytes(cmd + [mode]), kib * 1024)
            self.assertFalse(infected_civilian_check(cmd + [mode, "--civilian-actions"]))
        for suffix, kib in (("-original", 160), ("", 160), ("-sheet", 700), ("-film", 3260), ("-grip", 1760),
                            ("-load", 160), ("-load-ref", 160), ("-load-sheet", 700),
                            ("-load-film", 6160), ("-load-grip", 1760), ("-load-angle", 1210)):
            mode = "--civilian-surfaces-axe-wrist-diagonal" + suffix
            self.assertTrue(infected_civilian_check(cmd + [mode]))
            with patch("run_godot_check._pick_yew_fixture_bytes", return_value=266913268):
                self.assertEqual(loading_experiment_limits(cmd + [mode]),
                                 dict(LIMITS, reports=4579686962 + 29179699 + 10241763 + (8 + 6) * 2**20,
                                      scratch=2908625013 + 266913268, compiler_cache=4236922703))
            self.assertEqual(planned_report_bytes(cmd + [mode]), kib * 1024)
            self.assertFalse(infected_civilian_check(cmd + [mode, "--civilian-surfaces-axe"]))
        for suffix, kib in (("-ref", 160), ("", 160), ("-sheet", 1140), ("-film", 2580), ("-head", 400), ("-grip", 1120), ("-guards", 160)):
            mode = "--civilian-surfaces-axe-spade" + suffix
            self.assertTrue(infected_civilian_check(cmd + [mode]))
            self.assertEqual(loading_experiment_limits(cmd + [mode]),
                             dict(LIMITS, reports=4531852103 + 24340309 + 33339 + 10239689 + 12 * 2**20, scratch=2908625013 + 265787992, compiler_cache=4535549571 + 320 * 2**20))
            self.assertEqual(planned_report_bytes(cmd + [mode]), kib * 1024)
            self.assertFalse(infected_civilian_check(cmd + [mode, "--civilian-surfaces-axe"]))
        for suffix, kib in (("-ref", 160), ("", 160), ("-sheet", 1824), ("-film", 5344),
                            ("-preview", 840), ("-pick", 160), ("-chop", 160), ("-guards", 160)):
            mode = "--civilian-surfaces-axe-wrist" + suffix
            self.assertTrue(infected_civilian_check(cmd + [mode]))
            self.assertEqual(loading_experiment_limits(cmd + [mode]),
                             dict(LIMITS, reports=4521218512 + 12 * 2**20, scratch=2908625013, compiler_cache=4535549571))
            self.assertEqual(planned_report_bytes(cmd + [mode]), kib * 1024)
            self.assertFalse(infected_civilian_check(cmd + [mode, "--civilian-surfaces-axe"]))
        for suffix, kib in (("-base", 96), ("", 96), ("-sheet", 936), ("-grip", 936), ("-film", 3616), ("-guards", 96), ("-framing", 400)):
            mode = "--civilian-surfaces-axe" + suffix
            self.assertTrue(infected_civilian_check(cmd + [mode]))
            self.assertEqual(loading_experiment_limits(cmd + [mode]),
                             dict(LIMITS, reports=4511075350 + 10 * 2**20, scratch=2866741507 + 41883506, compiler_cache=4535549571))
            self.assertEqual(planned_report_bytes(cmd + [mode]), kib * 1024)
            self.assertFalse(infected_civilian_check(cmd + [mode, "--civilian-surfaces"]))
        for suffix in ("-base", "", "-sheet", "-contact", "-third"):
            mode = "--civilian-surfaces-hands" + suffix
            self.assertTrue(infected_civilian_check(cmd + [mode]))
            self.assertEqual(loading_experiment_limits(cmd + [mode]),
                             dict(LIMITS, reports=4500064393 + 2 * 2**20, scratch=2866741507, compiler_cache=4535549571))
            self.assertEqual(planned_report_bytes(cmd + [mode]), (608 if suffix == "-sheet" else 96) * 1024)
            self.assertFalse(infected_civilian_check(cmd + [mode, "--civilian-surfaces"]))
        for suffix, kib in (("-base", 96), ("", 96), ("-depth", 96), ("-depth-sheet", 640),
                            ("-sheet", 640), ("-film", 3104)):
            mode = "--civilian-surfaces-body" + suffix
            self.assertTrue(infected_civilian_check(cmd + [mode]))
            self.assertEqual(loading_experiment_limits(cmd + [mode]),
                             dict(LIMITS, scratch=2602579680 + 256 * 2**20, reports=4487724854 + 1999486 + 10 * 2**20,
                                  compiler_cache=4411254360 + 192 * 2**20))
            self.assertEqual(planned_report_bytes(cmd + [mode]), kib * 1024)
            self.assertFalse(infected_civilian_check(cmd + [mode, "--civilian-surfaces"]))
        for suffix, kib in (("-base", 96), ("", 96), ("-pick", 1056), ("-axe", 1056), ("-film", 2256)):
            mode = "--civilian-surfaces-crouch-poses" + suffix
            self.assertTrue(infected_civilian_check(cmd + [mode]))
            self.assertEqual(loading_experiment_limits(cmd + [mode]),
                             dict(LIMITS, scratch=2578364378 + 24215302, reports=4475074798 + 2633177 + 10 * 2**20,
                                  compiler_cache=4411254360))
            self.assertEqual(planned_report_bytes(cmd + [mode]), kib * 1024)
            self.assertFalse(infected_civilian_check(cmd + [mode, "--civilian-surfaces"]))
        for mode, kib in (("--civilian-surfaces-crouch", 96), ("--civilian-surfaces-crouch-sheet", 608),
                          ("--civilian-surfaces-crouch-view", 608)):
            self.assertTrue(infected_civilian_check(cmd + [mode]))
            self.assertEqual(loading_experiment_limits(cmd + [mode]),
                             dict(LIMITS, scratch=2578364378, reports=4460256560 + 11533407 + 4 * 2**20))
            self.assertEqual(planned_report_bytes(cmd + [mode]), kib * 1024)
            self.assertFalse(infected_civilian_check(cmd + [mode, "--civilian-surfaces"]))
        for mode, kib in (("--civilian-surfaces-before", 96), ("--civilian-surfaces", 96),
                          ("--civilian-surfaces-repeat", 96), ("--civilian-surfaces-repeat-sheet", 608),
                          ("--civilian-surfaces-drive", 96), ("--civilian-surfaces-sheet", 608)):
            self.assertTrue(infected_civilian_check(cmd + [mode]))
            self.assertEqual(loading_experiment_limits(cmd + [mode]),
                             dict(LIMITS, scratch=2578364378, reports=4450890387 + 2864776 + 3316561 + 1122915 + 3 * 2**20))
            self.assertEqual(planned_report_bytes(cmd + [mode]), kib * 1024)
            self.assertFalse(infected_civilian_check(cmd + [mode, "--civilian-drive"]))
        for mode, kib in (("--civilian-drive-before", 96), ("--civilian-drive", 96), ("--civilian-drive-sheet", 608)):
            self.assertTrue(infected_civilian_check(cmd + [mode]))
            self.assertEqual(loading_experiment_limits(cmd + [mode]),
                             dict(LIMITS, scratch=2578364378, reports=4438040432 + 4183813 + 6215624 + 2 * 2**20))
            self.assertEqual(planned_report_bytes(cmd + [mode]), kib * 1024)
            self.assertFalse(infected_civilian_check(cmd + [mode, "--civilian-flow"]))
        for mode, kib in (("--civilian-flow-before", 96), ("--civilian-flow", 96),
                          ("--civilian-flow-sheet", 608), ("--civilian-flow-film", 864)):
            self.assertTrue(infected_civilian_check(cmd + [mode]))
            self.assertEqual(loading_experiment_limits(cmd + [mode]),
                             dict(LIMITS, scratch=2578364378, reports=4432886936 + 5 * 2**20))
            self.assertEqual(planned_report_bytes(cmd + [mode]), kib * 1024)
            self.assertFalse(infected_civilian_check(cmd + [mode, "--civilian-haft"]))
        for mode, kib in (("--civilian-haft-before", 96), ("--civilian-haft", 96),
                          ("--civilian-haft-sheet", 608), ("--civilian-haft-grip", 608),
                          ("--civilian-haft-film", 2496)):
            self.assertTrue(infected_civilian_check(cmd + [mode]))
            self.assertEqual(loading_experiment_limits(cmd + [mode]),
                             dict(LIMITS, scratch=2578364378, reports=4421895881 + 8 * 2**20))
            self.assertEqual(planned_report_bytes(cmd + [mode]), kib * 1024)
            self.assertFalse(infected_civilian_check(cmd + [mode, "--civilian-arc"]))
        for mode, kib in (("--civilian-arc-before", 96), ("--civilian-arc", 96),
                          ("--civilian-arc-sheet", 608), ("--civilian-arc-grip", 608),
                          ("--civilian-arc-film", 4320), ("--civilian-arc-tools", 3424)):
            self.assertTrue(infected_civilian_check(cmd + [mode]))
            self.assertEqual(loading_experiment_limits(cmd + [mode]),
                             dict(LIMITS, scratch=2578364378, reports=4411027484 + 10 * 2**20))
            self.assertEqual(planned_report_bytes(cmd + [mode]), kib * 1024)
            self.assertFalse(infected_civilian_check(cmd + [mode, "--civilian-pick"]))
        for mode, kib in (("--civilian-pick-before", 96), ("--civilian-pick", 96),
                          ("--civilian-pick-sheet", 608), ("--civilian-pick-grip", 608),
                          ("--civilian-pick-film", 3552)):
            self.assertTrue(infected_civilian_check(cmd + [mode]))
            self.assertEqual(loading_experiment_limits(cmd + [mode]),
                             dict(LIMITS, scratch=2578364378, reports=4404856497 + 8 * 2**20))
            self.assertEqual(planned_report_bytes(cmd + [mode]), kib * 1024)
            self.assertFalse(infected_civilian_check(cmd + [mode, "--civilian-melee"]))
        for mode, kib in (("--civilian-melee-before", 96), ("--civilian-melee", 96),
                          ("--civilian-melee-sheet", 288)):
            self.assertTrue(infected_civilian_check(cmd + [mode]))
            self.assertEqual(loading_experiment_limits(cmd + [mode]),
                             dict(LIMITS, scratch=2578364378, reports=4398154844 + 2**20))
            self.assertEqual(planned_report_bytes(cmd + [mode]), kib * 1024)
            self.assertFalse(infected_civilian_check(cmd + [mode, "--civilian-hatchet-film"]))
        for mode in ("--civilian-reach-before", "--civilian-reach"):
            self.assertTrue(infected_civilian_check(cmd + [mode]))
            self.assertEqual(loading_experiment_limits(cmd + [mode]),
                             dict(LIMITS, scratch=2578364378, reports=4397926493 + 512 * 1024))
            self.assertEqual(planned_report_bytes(cmd + [mode]), 96 * 1024)
            self.assertFalse(infected_civilian_check(cmd + [mode, "--civilian-voice-film"]))
        for mode, kib in (("--civilian-voice-before", 96), ("--civilian-voice", 96),
                          ("--civilian-voice-film", 4352)):
            self.assertTrue(infected_civilian_check(cmd + [mode]))
            self.assertEqual(loading_experiment_limits(cmd + [mode]),
                             dict(LIMITS, scratch=2578364378, reports=4394008529 + 5 * 2**20))
            self.assertEqual(planned_report_bytes(cmd + [mode]), kib * 1024)
            self.assertFalse(infected_civilian_check(cmd + [mode, "--civilian-hatchet"]))
        for mode, kib in (("--civilian-hatchet-before", 96), ("--civilian-hatchet", 96),
                          ("--civilian-hatchet-sheet", 608), ("--civilian-hatchet-grip", 608),
                          ("--civilian-hatchet-film", 3552), ("--civilian-hatchet-contact", 1248),
                          ("--civilian-hatchet-detail", 248)):
            self.assertTrue(infected_civilian_check(cmd + [mode]))
            self.assertEqual(loading_experiment_limits(cmd + [mode]),
                             dict(LIMITS, scratch=2578364378, reports=4387794761 + 6 * 2**20))
            self.assertEqual(planned_report_bytes(cmd + [mode]), kib * 1024)
            self.assertFalse(infected_civilian_check(cmd + [mode, "--civilian-handling"]))
        for mode, kib in (("--civilian-handling-before", 96), ("--civilian-handling", 96),
                          ("--civilian-handling-sheet", 608), ("--civilian-handling-hands", 608),
                          ("--civilian-handling-film", 8288), ("--civilian-handling-contact", 1632)):
            self.assertTrue(infected_civilian_check(cmd + [mode]))
            self.assertEqual(loading_experiment_limits(cmd + [mode]),
                             dict(LIMITS, scratch=2578364378, reports=4376122265 + 12 * 2**20))
            self.assertEqual(planned_report_bytes(cmd + [mode]), kib * 1024)
            self.assertFalse(infected_civilian_check(cmd + [mode, "--civilian-weight"]))
        for mode, kib in (("--civilian-weight-before", 96), ("--civilian-weight", 96),
                          ("--civilian-weight-film", 2400), ("--civilian-weight-posture-before", 96),
                          ("--civilian-weight-posture", 96), ("--civilian-weight-posture-sheet", 352),
                          ("--civilian-weight-posture-pair", 352)):
            self.assertTrue(infected_civilian_check(cmd + [mode]))
            self.assertEqual(loading_experiment_limits(cmd + [mode]),
                             dict(LIMITS, scratch=2578364378, reports=4372829036 + 4 * 2**20))
            self.assertEqual(planned_report_bytes(cmd + [mode]), kib * 1024)
            self.assertFalse(infected_civilian_check(cmd + [mode, "--civilian-force"]))
        for mode, kib in (("--civilian-force-before", 96), ("--civilian-force", 96),
                          ("--civilian-force-film", 2400), ("--civilian-force-sheet", 544), ("--civilian-force-lab", 96)):
            self.assertTrue(infected_civilian_check(cmd + [mode]))
            self.assertEqual(loading_experiment_limits(cmd + [mode]),
                             dict(LIMITS, scratch=2578364378, reports=4364652316 + 8 * 2**20))
            self.assertEqual(planned_report_bytes(cmd + [mode]), kib * 1024)
            self.assertFalse(infected_civilian_check(cmd + [mode, "--civilian-limbs"]))
        for mode, kib in (("--civilian-limb-before", 96), ("--civilian-limbs", 96),
                          ("--civilian-limb-film", 2400), ("--civilian-limb-sheet", 544), ("--civilian-limb-lab", 96)):
            self.assertTrue(infected_civilian_check(cmd + [mode]))
            self.assertEqual(loading_experiment_limits(cmd + [mode]),
                             dict(LIMITS, scratch=2578364378, reports=4361034154 + 6 * 2**20))
            self.assertEqual(planned_report_bytes(cmd + [mode]), kib * 1024)
            self.assertFalse(infected_civilian_check(cmd + [mode, "--civilian-turns"]))
        for mode, kib in (("--civilian-turn-before", 96), ("--civilian-turns", 96), ("--civilian-turn-film", 2400)):
            self.assertTrue(infected_civilian_check(cmd + [mode]))
            self.assertEqual(loading_experiment_limits(cmd + [mode]),
                             dict(LIMITS, scratch=2578364378, reports=4358477552 + 4 * 2**20))
            self.assertEqual(planned_report_bytes(cmd + [mode]), kib * 1024)
            self.assertFalse(infected_civilian_check(cmd + [mode, "--civilian-lab"]))
        for bad in (cmd[:-1], ["--headless"] + cmd, cmd + ["--civilian-control"],
                    cmd + ["--extra"], cmd[0:2] + ["res://tests/other.gd"] + cmd[3:]):
            self.assertFalse(infected_civilian_check(bad + ["--civilian-a"]))
            self.assertIsNone(loading_experiment_limits(bad + ["--civilian-a"]))

    @patch("run_godot_check._survivor_landscape_reports", return_value=32768)
    def test_isolated_humanoid_limits(self, landscape):
        from run_godot_check import humanoid_rig_check
        cmd = ["godot", "--script", "res://tests/humanoid_rig.gd", "--", "--temporary",
               "--check-evidence-dir=a", "--isolated-render"]
        for suffix in ("control", "stage", "review", "check", "motion", "framing"):
            args = cmd + ["--rig-source-" + suffix]
            self.assertTrue(humanoid_rig_check(args))
            self.assertFalse(humanoid_rig_check(args + ["--rig-trial"]))
            self.assertEqual(humanoid_rig_check(args + ["--review-staged"]), suffix == "framing")
            self.assertEqual(loading_experiment_limits(args),
                             dict(LIMITS, reports=4681139031 + 18 * 2**20 + 32768, scratch=3176656215 + 256 * 2**20))
            self.assertEqual(planned_report_bytes(args), {"review": 3072, "motion": 12416, "framing": 320}.get(suffix, 192) * 1024)
        allowed = dict(LIMITS, scratch=2537322456 + 16 * 2**20, reports=4333115542 + 3 * 2**20)
        for mode in ("--rig-views", "--rig-motion", "--rig-before",
                     "--rig-after=20261227T231414309605Z"):
            self.assertTrue(humanoid_rig_check(cmd + [mode]))
            self.assertEqual(loading_experiment_limits(cmd + [mode]), allowed)
            self.assertEqual(planned_report_bytes(cmd + [mode]), 96 * 1024)
        for mode in ("--rig-control", "--rig-trial", "--rig-route", "--rig-tour", "--rig-actors",
                     "--rig-arms", "--rig-arm-views"):
            self.assertTrue(humanoid_rig_check(cmd + [mode]))
            self.assertEqual(planned_report_bytes(cmd + [mode]), 96 * 1024)
            self.assertEqual(loading_experiment_limits(cmd + [mode]),
                             dict(LIMITS, scratch=2553740728 + 24 * 2**20, reports=4334292378 + 6 * 2**20))
            self.assertFalse(humanoid_rig_check(cmd + [mode, "--rig-trial"]))
        for bad in ("--rig-after", "--rig-after=../", "--rig-after=20261227T231414309605Z/.."):
            self.assertFalse(humanoid_rig_check(cmd + [bad]))
        for invalid in [cmd[:-1], cmd + ["--rig-control"], cmd + ["--other"],
                        ["--headless"] + cmd, cmd[0:2]+["res://tests/other.gd"]+cmd[3:]]:
            self.assertFalse(humanoid_rig_check(invalid + ["--rig-views"]))
            self.assertIsNone(loading_experiment_limits(invalid + ["--rig-views"]))

    def test_stair_replay(self):
        from run_godot_check import world_hands_check
        base = ["godot", "--script", "res://tests/world_player_actions.gd", "--", "--temporary",
                "--check-evidence-dir=a", "--isolated-render", "--world-hands"]
        slot = "--stair-snapshot=Test_Slot"
        cell = "--stair-cell=105:23:567"
        for control in ("--addon-defaults", "--lab-study-survivor"):
            command = base + [control]
            self.assertTrue(world_hands_check(command + [slot, cell]))
            for flags in ([slot], [cell], [slot, cell, cell], [slot, cell, "--world-frames"],
                          ["--stair-snapshot=../a", cell], [slot, "--stair-cell=1:2"]):
                self.assertFalse(world_hands_check(command + flags))
            self.assertFalse(world_hands_check(["godot", "--headless"] + command[1:] + [slot, cell]))

    def test_world_hands(self):
        study = ["godot", "--script", "res://tests/world_player_actions.gd", "--", "--temporary",
                 "--check-evidence-dir=a", "--isolated-render", "--lab-study-survivor", "--world-hands"]
        allowed = dict(LIMITS, scratch=2424276047 + 32 * 2**20, reports=4314629325 + 12 * 2**20)
        for flags in ([], ["--blocked-lab"], ["--world-frames"], ["--tree-only"],
                      ["--items-only"], ["--bucket-only"], ["--traversal-only"], ["--yard-only"],
                      ["--yard-only", "--pose-control"], ["--clearance-only"],
                      ["--clearance-only", "--pose-control", "--world-frames"]):
            self.assertEqual(loading_experiment_limits(study + flags), allowed)
            self.assertEqual(planned_report_bytes(study + flags), 512 * 1024)
        grip = study + ["--supply-grip"]
        elevated = dict(allowed, scratch=allowed["scratch"] + 12 * 2**20)
        rest = dict(elevated, scratch=elevated["scratch"] + 16 * 2**20)
        for flags in (["--yard-only"], ["--yard-only", "--world-frames"], ["--items-only"],
                      ["--items-only", "--world-frames"], ["--yard-only", "--grip-movie", "--world-frames"]):
            self.assertEqual(loading_experiment_limits(grip + flags), elevated)
            self.assertEqual(planned_report_bytes(grip + flags), 512 * 1024)
            self.assertEqual(loading_experiment_limits(grip + flags + ["--rest-grip"]), rest)
            self.assertEqual(planned_report_bytes(grip + flags + ["--rest-grip"]), 512 * 1024)
            self.assertNotEqual(loading_experiment_limits(study + flags + ["--rest-grip"]), rest)
        for flags in ([], ["--tree-only"], ["--yard-only", "--items-only"],
                      ["--yard-only", "--grip-movie"], ["--items-only", "--grip-movie", "--world-frames"]):
            self.assertNotEqual(loading_experiment_limits(grip + flags), elevated)
            self.assertNotEqual(loading_experiment_limits(grip + flags + ["--rest-grip"]), rest)
        for invalid in (["--headless"] + study, study + ["--gpu-profile"], study + ["--world-hands"],
                        study + ["--world-frames", "--blocked-lab"], study + ["--yard-review"],
                        study + ["--bucket-only", "--yard-only"], study + ["--blocked-lab", "--yard-only"],
                        study + ["--pose-control"], study + ["--yard-only", "--world-frames", "--pose-control"],
                        study + ["--clearance-only", "--items-only"], study + ["--pose-control", "--tree-only"],
                        [v for v in study if v not in {"--temporary", "--isolated-render"}]):
            self.assertNotEqual(loading_experiment_limits(invalid), allowed)
        for name in ("toolbelt_cycle", "drop_key_standard", "first_person_protection",
                     "first_person_parity", "first_person_world"):
            replay = ["godot", "--script", "res://tests/" + name + ".gd", "--", "--temporary",
                      "--check-evidence-dir=a", "--world-hands", "--isolated-render"]
            self.assertEqual(loading_experiment_limits(replay + ["--no-captures"]), allowed)
            self.assertNotEqual(loading_experiment_limits(replay), allowed)
            self.assertNotEqual(loading_experiment_limits(replay + ["--no-captures", "--world-frames"]), allowed)
        for name in ("physical_item_drops", "universal_item_drop", "player_survival", "trade_all_items",
                     "player_view_selection", "character_calibration", "player_feel_trial",
                     "attack_animation_timing", "attack_durability"):
            self.assertEqual(loading_experiment_limits(["godot", "--headless", "--script", "res://tests/" + name + ".gd",
                "--", "--temporary", "--check-evidence-dir=a", "--world-hands"]), allowed)

    def test_addon_defaults(self):
        base = ["godot", "--script", "res://tests/world_player_actions.gd", "--", "--temporary",
                "--check-evidence-dir=a", "--isolated-render", "--world-hands", "--addon-defaults"]
        allowed = dict(LIMITS, scratch=2528423220 + 12 * 2**20, reports=4328602037 + 10 * 2**20)
        yard = ["--supply-grip", "--grip-review", "--yard-only"]
        world = ["--supply-grip", "--items-only"]
        control = ["--lab-study-survivor", "--rest-grip", "--grip-fit", "--bread-grip"]
        for flags in ([], ["--tree-only"], ["--clearance-only"], ["--traversal-only"], ["--bucket-only"],
                      yard, world, yard + control, world + control, yard + ["--world-frames"], world + ["--world-frames"]):
            self.assertEqual(loading_experiment_limits(base + flags), allowed)
        for flags in (["--world-frames"], ["--headless"], ["--grip-fit"], ["--addon-defaults"], ["--gpu-profile"],
                      world + ["--yard-only"], yard + ["--grip-movie"], control + world + ["--world-frames"]):
            self.assertNotEqual(loading_experiment_limits(base + flags), allowed)
        for flag in ("--temporary", "--isolated-render", "--world-hands", "--addon-defaults"):
            self.assertNotEqual(loading_experiment_limits([v for v in base if v != flag] + yard), allowed)
        for test in ("player_view_selection", "character_calibration", "player_feel_trial", "trade_all_items"):
            headless = ["godot", "--headless", "--script", "res://tests/" + test + ".gd", "--",
                        "--temporary", "--check-evidence-dir=a", "--world-hands", "--addon-defaults"]
            self.assertEqual(loading_experiment_limits(headless), allowed)
            self.assertNotEqual(loading_experiment_limits(headless + ["--world-frames"]), allowed)

    def test_grip_review(self):
        study = ["godot", "--script", "res://tests/world_player_actions.gd", "--", "--temporary",
                 "--check-evidence-dir=a", "--isolated-render", "--lab-study-survivor", "--world-hands",
                 "--supply-grip", "--rest-grip", "--bread-grip", "--grip-review"]
        allowed = dict(LIMITS, scratch=2498117452 + 48 * 2**20, reports=4326652459 + 8 * 2**20)
        for replay in ("--yard-only", "--items-only"):
            for extra in ([], ["--grip-fit"], ["--world-frames"], ["--grip-fit", "--world-frames"]):
                args = study + [replay] + extra
                self.assertEqual(loading_experiment_limits(args), allowed)
                self.assertEqual(planned_report_bytes(args), 512 * 1024)
        for flag in study[6:]:
            args = [v for v in study if v != flag]
            self.assertNotEqual(loading_experiment_limits(args + ["--yard-only"]), allowed)
        for extra in ([], ["--yard-only", "--items-only"], ["--bucket-only"], ["--yard-only", "--headless"],
                      ["--yard-only", "--world-frames", "--grip-movie"], ["--items-only", "--grip-fit", "--gpu-profile"]):
            self.assertNotEqual(loading_experiment_limits(study + extra), allowed)

    def test_third_actions(self):
        study = ["godot", "--script", "res://tests/character_calibration.gd", "--", "--temporary",
                 "--check-evidence-dir=a", "--isolated-render", "--yard-review", "--survivor",
                 "--study-survivor", "--third-actions"]
        allowed = dict(LIMITS, scratch=2407651580 + 18 * 2**20, reports=4313550255 + 2 * 2**20)
        for flags, size in (([], 10), (["--proof"], 1), (["--no-captures"], 0),
                            (["--no-captures", "--first-actions"], 0), (["--no-captures", "--expect-blocked"], 0)):
            self.assertEqual(arm_studio_bytes(study + flags), size * 2**20)
            self.assertEqual(planned_report_bytes(study + flags), 128 * 1024)
            self.assertEqual(loading_experiment_limits(study + flags), allowed)
        for invalid in (["--headless"] + study, study + ["--crouch-study"], study + ["--no-captures", "--proof"],
                        study + ["--first-actions"], study + ["--expect-blocked"], study + ["--proof", "--proof"],
                        [a for a in study if a != "--isolated-render"]):
            self.assertNotEqual(loading_experiment_limits(invalid), allowed)

    def test_crouch_study(self):
        study = ["godot", "--script", "res://tests/character_calibration.gd", "--", "--temporary",
                 "--check-evidence-dir=a", "--isolated-render", "--yard-review", "--survivor",
                 "--study-survivor", "--crouch-study"]
        allowed = dict(LIMITS, scratch=2383201570 + 24 * 2**20, reports=4312434905 + 2 * 2**20)
        for flags, size in (([], 8), (["--proof"], 2), (["--no-captures"], 0)):
            for mode in ([], ["--original-crouch"]):
                command = study + mode + flags
                self.assertEqual(arm_studio_bytes(command), size * 2**20)
                self.assertEqual(planned_report_bytes(command), 96 * 1024)
                self.assertEqual(loading_experiment_limits(command), allowed)
        cuffs = study + ["--cuff-review"]
        self.assertEqual(arm_studio_bytes(cuffs), 256 * 1024)
        self.assertEqual(loading_experiment_limits(cuffs), allowed)
        for invalid in (cuffs + ["--proof"], cuffs + ["--no-captures"], cuffs + ["--original-crouch"],
                        ["--headless"] + study, study + ["--hands-05b"], study + ["--proof", "--no-captures"],
                        study + ["--proof", "--proof"], study + ["--gait-regression"], study[:-1],
                        [a for a in study if a != "--isolated-render"]):
            self.assertNotEqual(loading_experiment_limits(invalid), allowed)

    def test_empty_hand_review(self):
        study = ["godot", "--script", "res://tests/character_calibration.gd", "--", "--temporary",
                 "--check-evidence-dir=a", "--isolated-render", "--yard-review", "--survivor",
                 "--study-survivor", "--hands-05b"]
        idle = study + ["--standing-hands"]
        self.assertEqual(arm_studio_bytes(idle), 256 * 1024)
        self.assertEqual(planned_report_bytes(idle), 65536)
        self.assertEqual(loading_experiment_limits(idle), dict(
            LIMITS, scratch=2227050767 + 2**20, reports=4298811690 + 192 * 1024))
        for other in (idle + ["--proof"], idle + ["--thumb-study"], idle + ["--index-study"],
                      idle + ["--standing-hands"], idle + ["--abilities"], ["--standing-hands"] + study,
                      [a for a in idle if a != "--isolated-render"]):
            self.assertNotEqual((loading_experiment_limits(other) or LIMITS)["scratch"], 2227050767 + 2**20)
        tools = study + ["--tool-study"]
        tool_limits = dict(LIMITS, scratch=2357488629 + 32 * 2**20, reports=4311085598 + 3 * 2**20)
        for flags, mb in (([], 16), (["--proof"], 2), (["--no-captures"], 0),
                          (["--carry-only", "--no-captures"], 0), (["--carry-only", "--proof"], 2)):
            self.assertEqual(loading_experiment_limits(tools + flags), tool_limits)
            self.assertEqual(arm_studio_bytes(tools + flags), mb * 2**20)
            self.assertEqual(planned_report_bytes(tools + flags), 96 * 1024)
        for other in (tools + ["--hatchet-study"], tools + ["--carry-only"], tools + ["--compact"],
                      tools + ["--no-captures", "--proof"], study + ["--carry-only", "--proof"],
                      [a for a in tools if a != "--isolated-render"], tools + ["--tool-study"]):
            self.assertNotEqual(loading_experiment_limits(other), tool_limits)
        hatchet = study + ["--hatchet-study"]
        pitch = hatchet + ["--pitch-study"]
        pitch_limits = dict(LIMITS, scratch=2356348056 + 3 * 2**20, reports=4310589844 + 768 * 1024)
        for flag, kib in (("--proof", 512), ("--no-captures", 0)):
            self.assertEqual(loading_experiment_limits(pitch + [flag]), pitch_limits)
            self.assertEqual(arm_studio_bytes(pitch + [flag]), kib * 1024)
            self.assertEqual(planned_report_bytes(pitch + [flag]), 65536)
        for other in (pitch, pitch + ["--compact"], pitch + ["--proof", "--compare-05b"],
                      pitch + ["--no-captures", "--proof"], study + ["--pitch-study", "--proof"],
                      [a for a in pitch if a != "--isolated-render"] + ["--proof"]):
            self.assertNotEqual(loading_experiment_limits(other), pitch_limits)
        grip_limits = dict(LIMITS, scratch=2312139846 + 24 * 2**20, reports=4305153296 + 2 * 2**20)
        thumb_limits = dict(LIMITS, scratch=2352022003 + 6 * 2**20, reports=4309830867 + 2**20)
        for extra, kib in (([], 8192), (["--compact"], 4096), (["--proof"], 512), (["--no-captures"], 0),
                           (["--compare-05b"], 16384), (["--compare-05b", "--proof"], 1024)):
            self.assertEqual(arm_studio_bytes(hatchet + extra), kib * 1024)
            self.assertEqual(planned_report_bytes(hatchet + extra), 65536)
            expected = thumb_limits if extra in (["--proof"], ["--no-captures"]) else grip_limits
            self.assertEqual(loading_experiment_limits(hatchet + extra), expected)
        for invalid in (hatchet + ["--punch-study"], hatchet + ["--proof", "--no-captures"],
                        hatchet + ["--compact", "--proof"], hatchet + ["--compact", "--no-captures"],
                        hatchet + ["--compare-05b", "--compact"], hatchet + ["--compare-05b", "--no-captures"],
                        study + ["--compare-05b"], study + ["--punch-study", "--compare-05b"],
                        ["--compare-05b"] + hatchet, hatchet + ["--compare-05b", "--compare-05b"],
                        study + ["--compact"], study + ["--punch-study", "--compact"],
                        hatchet + ["--hatchet-study"], hatchet + ["--thumb-study"],
                        [a for a in hatchet if a != "--isolated-render"], ["--hatchet-study"] + study):
            self.assertNotEqual(loading_experiment_limits(invalid), grip_limits)
            self.assertNotEqual(loading_experiment_limits(invalid), thumb_limits)
            self.assertEqual(arm_studio_bytes(invalid), 0)
        controls = study + ["--punch-study", "--no-captures"]
        self.assertEqual(arm_studio_bytes(controls), 0)
        self.assertEqual(planned_report_bytes(controls), 65536)
        for invalid in (study + ["--no-captures"], controls + ["--proof"], controls + ["--index-study"]):
            self.assertNotEqual((loading_experiment_limits(invalid) or LIMITS)["scratch"], 2227752471 + 5 * 2**20)
        for flags, kib in (([], 5632), (["--proof"], 512)):
            command = study + flags
            punch = command + ["--punch-study"]
            self.assertEqual(arm_studio_bytes(punch), (256 if flags else 1664) * 1024)
            self.assertEqual(planned_report_bytes(punch), 65536)
            self.assertEqual(loading_experiment_limits(punch), dict(
                LIMITS, scratch=2227752471 + 5 * 2**20, reports=4298869079 + 384 * 1024))
            for other in (punch + ["--thumb-study"], punch + ["--standing-hands"], punch + ["--punch-study"],
                          punch + ["--index-study"], punch + ["--abilities"], ["--punch-study"] + command,
                          [a for a in punch if a != "--isolated-render"]):
                self.assertNotEqual((loading_experiment_limits(other) or LIMITS)["scratch"], 2227752471 + 5 * 2**20)
            self.assertEqual(arm_studio_bytes(command), kib * 1024)
            self.assertEqual(planned_report_bytes(command), 65536)
            self.assertEqual(loading_experiment_limits(command), dict(
                LIMITS, scratch=2205490621 + 16 * 2**20, reports=4297962496 + 512 * 1024))
            index = command + ["--index-study"]
            thumb = command + ["--thumb-study"]
            self.assertEqual(arm_studio_bytes(thumb), (256 if flags else 640) * 1024)
            self.assertEqual(planned_report_bytes(thumb), 65536)
            self.assertEqual(loading_experiment_limits(thumb), dict(
                LIMITS, scratch=2224842482 + 3 * 2**20, reports=4298604282 + 256 * 1024))
            for other in (thumb + ["--thumb-study"], thumb + ["--index-study"], thumb + ["--abilities"],
                          study[:-1] + ["--thumb-study"], ["--thumb-study"] + study,
                          [a for a in thumb if a != "--isolated-render"]):
                self.assertNotEqual((loading_experiment_limits(other) or LIMITS)["scratch"], 2224842482 + 3 * 2**20)
            self.assertEqual(arm_studio_bytes(index), (512 if flags else 1024) * 1024)
            self.assertEqual(loading_experiment_limits(index), dict(
                LIMITS, scratch=2221948109 + 3 * 2**20, reports=4298314411 + 256 * 1024))
            for other in (index + ["--index-study"], index + ["--abilities"],
                          study[:-1] + ["--index-study"], ["--index-study"] + study):
                self.assertNotEqual((loading_experiment_limits(other) or LIMITS)["scratch"], 2221948109 + 3 * 2**20)
        for other in (study + ["--t-pose"], study + ["--hands-05b"], study + ["--proof=no"],
                      study + ["--abilities"], [a for a in study if a != "--isolated-render"],
                      study[:-1], ["--hands-05b"] + study[:-1]):
            self.assertNotEqual((loading_experiment_limits(other) or LIMITS)["scratch"], 2205490621 + 16 * 2**20)

    def test_anatomy_allowance(self):
        command = ["godot", "--script", "res://tests/character_calibration.gd", "--", "--temporary",
                   "--check-evidence-dir=fixture", "--isolated-render", "--yard-review", "--survivor",
                   "--t-pose", "--study-survivor", "--anatomy-review"]
        for extra, mib in (([], 3), (["--proof"], 1), (["--control-only"], 0)):
            self.assertEqual(arm_studio_bytes(command + extra), mib * 2**20)
            self.assertEqual(planned_report_bytes(command + extra), 96 * 1024)
            self.assertEqual(loading_experiment_limits(command + extra),
                             dict(LIMITS, reports=LIMITS["reports"] + 521468 + 2**20,
                                  scratch=LIMITS["scratch"] + 21873722 + 8 * 2**20))
        close = command + ["--anatomy-details"]
        self.assertEqual(arm_studio_bytes(close), 1280 * 1024)
        self.assertEqual(arm_studio_bytes(close + ["--proof"]), 240 * 1024)
        self.assertEqual(loading_experiment_limits(close), loading_experiment_limits(command))
        joints = command + ["--anatomy-joints"]
        self.assertEqual(arm_studio_bytes(joints), 352 * 1024)
        self.assertEqual(arm_studio_bytes(joints + ["--proof"]), 68 * 1024)
        self.assertEqual(loading_experiment_limits(joints), loading_experiment_limits(command))
        for conflict in ("--anatomy-details", "--control-only", "--anatomy-joints"):
            self.assertIsNone(loading_experiment_limits(joints + [conflict]))
        upper = command + ["--anatomy-upper"]
        shoulder = upper + ["--anatomy-deltoid"]
        inherited = loading_experiment_limits(upper)
        triceps = shoulder + ["--anatomy-triceps"]
        axilla = upper + ["--anatomy-axilla"]
        ridge = axilla + ["--anatomy-ridge"]
        rim = ridge + ["--anatomy-rim"]
        walk = upper + ["--anatomy-walk"]
        girdle = upper + ["--anatomy-girdle"]
        for variant in (girdle, girdle + ["--original-girdle"]):
            for extra, kib in (([], 640), (["--proof"], 128)):
                self.assertEqual(arm_studio_bytes(variant + extra), kib * 1024)
                self.assertEqual(planned_report_bytes(variant + extra), 96 * 1024)
                limits = loading_experiment_limits(variant + extra)
                self.assertEqual(limits["scratch"], 2183512907 + 2 * 2**20)
                self.assertEqual(limits["reports"], 4297070902 + 384 * 1024)
                for category in ("scratch", "reports"):
                    self.assertLess(limits[category], loading_experiment_limits(walk)[category])
        combined = girdle + ["--anatomy-walk"]
        face = girdle + ["--face-fit"]
        for extra, kib in (([], 1792), (["--proof"], 384)):
            limits = loading_experiment_limits(face + extra)
            self.assertEqual(limits["scratch"], 2195383298 + 3 * 2**20)
            self.assertEqual(limits["reports"], 4297594528 + 256 * 1024)
            self.assertEqual(arm_studio_bytes(face + extra), kib * 1024)
            self.assertEqual(planned_report_bytes(face + extra), 48 * 1024)
            refined = face + ["--refine"] + extra
            self.assertEqual(loading_experiment_limits(refined), limits)
            self.assertEqual(arm_studio_bytes(refined), (256 if extra else 896) * 1024)
            self.assertEqual(planned_report_bytes(refined), 36 * 1024)
            restored = face + ["--restore-face"] + extra
            limits = loading_experiment_limits(restored)
            self.assertEqual(limits["scratch"], 2197973515 + 2**20)
            self.assertEqual(limits["reports"], 4297829811 + 192 * 1024)
            self.assertEqual(arm_studio_bytes(restored), (160 if extra else 640) * 1024)
            self.assertEqual(planned_report_bytes(restored), 40 * 1024)
            gaze = restored + ["--torso-gaze"]
            limits = loading_experiment_limits(gaze)
            self.assertEqual(limits["scratch"], 2198605760 + 8 * 2**20)
            self.assertEqual(limits["reports"], 4297890121 + 128 * 1024)
            self.assertEqual(arm_studio_bytes(gaze), (512 if extra else 7168) * 1024)
            self.assertEqual(planned_report_bytes(gaze), 40 * 1024)
        gaze = face + ["--restore-face", "--torso-gaze"]
        for invalid in (face + ["--torso-gaze"], gaze + ["--torso-gaze"], gaze + ["--refine"],
                        gaze[:-1] + ["--torso-gaze=1"], gaze + ["--anatomy-walk"]):
            self.assertIsNone(loading_experiment_limits(invalid))
        for invalid in (combined + ["--face-fit"], girdle + ["--face-fit=1"], upper + ["--face-fit"],
                        girdle + ["--restore-face"], face + ["--restore-face=1"], face + ["--refine", "--restore-face"],
                        face + ["--restore-face", "--restore-face"], combined + ["--restore-face"],
                        girdle + ["--refine"], face + ["--refine=1"], face + ["--refine", "--refine"],
                        face + ["--joint-fit"], face + ["--face-fit"]):
            self.assertIsNone(loading_experiment_limits(invalid))
        posture = combined + ["--posture"]
        self.assertEqual(loading_experiment_limits(posture), loading_experiment_limits(combined))
        self.assertEqual(planned_report_bytes(posture), 48 * 1024)
        self.assertEqual(arm_studio_bytes(posture), 3520 * 1024)
        self.assertEqual(arm_studio_bytes(posture + ["--proof"]), 512 * 1024)
        fitted = posture + ["--joint-fit"]
        for extra, kib in (([], 4480), (["--proof"], 512)):
            limits = loading_experiment_limits(fitted + extra)
            self.assertEqual(limits["scratch"], 2190670520 + 6 * 2**20)
            self.assertEqual(limits["reports"], 4297492774 + 256 * 1024)
            self.assertEqual(arm_studio_bytes(fitted + extra), kib * 1024)
            self.assertEqual(planned_report_bytes(fitted + extra), 48 * 1024)
        for invalid in (combined + ["--joint-fit"], posture + ["--joint-fit=1"], fitted + ["--joint-fit"]):
            self.assertIsNone(loading_experiment_limits(invalid))
        for invalid in (girdle + ["--posture"], walk + ["--posture"], combined + ["--posture=true"]):
            self.assertIsNone(loading_experiment_limits(invalid))
        for extra, kib in (([], 3520), (["--proof"], 512)):
            self.assertEqual(arm_studio_bytes(combined + extra), kib * 1024)
            self.assertEqual(planned_report_bytes(combined + extra), 64 * 1024)
            limits = loading_experiment_limits(combined + extra)
            self.assertEqual(limits["scratch"], 2185229654 + 7 * 2**20)
            self.assertEqual(limits["reports"], 4297271749 + 256 * 1024)
            for category in ("scratch", "reports"):
                self.assertLess(limits[category], loading_experiment_limits(walk)[category])
        for invalid in (command + ["--anatomy-girdle"], upper + ["--anatomy-girdle=1"],
                        ["godot", "--anatomy-girdle"] + upper[1:], combined + ["--original-girdle"],
                        combined + ["--control-only"], combined + ["--anatomy-rim"],
                        girdle + ["--original-girdle=1"], upper + ["--original-girdle"]):
            self.assertIsNone(loading_experiment_limits(invalid))
        rim_limits = loading_experiment_limits(rim)
        for extra, kib in (([], 7168), (["--proof"], 384)):
            self.assertEqual(arm_studio_bytes(walk + extra), kib * 1024)
            self.assertEqual(planned_report_bytes(walk + extra), 96 * 1024)
            self.assertEqual(loading_experiment_limits(walk + extra),
                             dict(rim_limits, scratch=rim_limits["scratch"] + 12 * 2**20,
                                  reports=rim_limits["reports"] + 512 * 1024))
        for invalid in (command + ["--anatomy-walk"], upper + ["--anatomy-walk=true"],
                        ["godot", "--anatomy-walk"] + upper[1:], walk + ["--anatomy-walk"],
                        rim + ["--anatomy-walk"], walk + ["--control-only"]):
            self.assertIsNone(loading_experiment_limits(invalid))
        previous = loading_experiment_limits(ridge)
        for extra, kib in (([], 64), (["--proof"], 24)):
            self.assertEqual(arm_studio_bytes(rim + extra), kib * 1024)
            self.assertEqual(planned_report_bytes(rim + extra), 96 * 1024)
            self.assertEqual(loading_experiment_limits(rim + extra),
                             dict(previous, scratch=previous["scratch"] + 192 * 1024,
                                  reports=previous["reports"] + 192 * 1024))
        for invalid in (axilla + ["--anatomy-rim"], ridge + ["--anatomy-rim=true"],
                        ["godot", "--anatomy-rim"] + ridge[1:],
                        rim + ["--anatomy-rim"], rim + ["--anatomy-rear"]):
            self.assertIsNone(loading_experiment_limits(invalid))
        base = loading_experiment_limits(axilla)
        for extra, kib in (([], 104), (["--proof"], 24)):
            self.assertEqual(arm_studio_bytes(ridge + extra), kib * 1024)
            self.assertEqual(planned_report_bytes(ridge + extra), 96 * 1024)
            self.assertEqual(loading_experiment_limits(ridge + extra),
                             dict(base, scratch=base["scratch"] + 192 * 1024,
                                  reports=base["reports"] + 96 * 1024))
        for invalid in (upper + ["--anatomy-ridge"], axilla + ["--anatomy-ridge=true"],
                        ["godot", "--anatomy-ridge"] + axilla[1:],
                        ridge + ["--anatomy-ridge"], ridge + ["--anatomy-rear"]):
            self.assertIsNone(loading_experiment_limits(invalid))
        prior = loading_experiment_limits(triceps)
        for extra, kib in (([], 104), (["--proof"], 24)):
            self.assertEqual(arm_studio_bytes(axilla + extra), kib * 1024)
            self.assertEqual(planned_report_bytes(axilla + extra), 96 * 1024)
            self.assertEqual(loading_experiment_limits(axilla + extra),
                             dict(prior, scratch=prior["scratch"] + 256 * 1024,
                                  reports=prior["reports"] + 192 * 1024))
        for invalid in (command + ["--anatomy-axilla"], upper + ["--anatomy-axilla=true"],
                        ["godot", "--anatomy-axilla"] + upper[1:]):
            self.assertIsNone(loading_experiment_limits(invalid))
        for flag in ("--anatomy-rear", "--anatomy-contours", "--control-only", "--anatomy-triceps",
                     "--anatomy-axilla", "--anatomy-deltoid"):
            self.assertIsNone(loading_experiment_limits(axilla + [flag]))
        for extra, kib in (([], 112), (["--proof"], 24)):
            self.assertEqual(arm_studio_bytes(triceps + extra), kib * 1024)
            self.assertEqual(loading_experiment_limits(triceps + extra),
                             dict(inherited, scratch=inherited["scratch"] + 512 * 1024))
        self.assertIsNone(loading_experiment_limits(upper + ["--anatomy-triceps"]))
        self.assertIsNone(loading_experiment_limits(shoulder + ["--anatomy-triceps=true"]))
        self.assertIsNone(loading_experiment_limits(["godot", "--anatomy-triceps"] + shoulder[1:]))
        for flag in ("--anatomy-rear", "--anatomy-contours", "--control-only", "--anatomy-triceps"):
            self.assertIsNone(loading_experiment_limits(triceps + [flag]))
        for extra, kib in (([], 160), (["--proof"], 32)):
            self.assertEqual(arm_studio_bytes(shoulder + extra), kib * 1024)
            self.assertEqual(loading_experiment_limits(shoulder + extra),
                             dict(inherited, scratch=inherited["scratch"] + 256 * 1024))
        self.assertIsNone(loading_experiment_limits(command + ["--anatomy-deltoid"]))
        self.assertIsNone(loading_experiment_limits(upper + ["--anatomy-deltoid=true"]))
        self.assertIsNone(loading_experiment_limits(["godot", "--anatomy-deltoid"] + upper[1:]))
        for flag in ("--anatomy-contours", "--control-only", "--anatomy-rear", "--anatomy-joints",
                     "--anatomy-details", "--anatomy-deltoid"):
            self.assertIsNone(loading_experiment_limits(shoulder + [flag]))
        rear = upper + ["--anatomy-rear"]
        for extra, kib in (([], 68), (["--proof"], 20)):
            self.assertEqual(arm_studio_bytes(rear + extra), kib * 1024)
            self.assertEqual(loading_experiment_limits(rear + extra), loading_experiment_limits(upper))
        self.assertIsNone(loading_experiment_limits(command + ["--anatomy-rear"]))
        for flag in ("--anatomy-contours", "--control-only", "--anatomy-rear", "--anatomy-joints", "--anatomy-details"):
            self.assertIsNone(loading_experiment_limits(rear + [flag]))
        contours = upper + ["--anatomy-contours"]
        for extra, kib in (([], 476), (["--proof"], 96)):
            self.assertEqual(arm_studio_bytes(contours + extra), kib * 1024)
            self.assertEqual(loading_experiment_limits(contours + extra), loading_experiment_limits(upper))
        self.assertIsNone(loading_experiment_limits(command + ["--anatomy-contours"]))
        for extra in ("--control-only", "--anatomy-joints", "--anatomy-details", "--anatomy-contours"):
            self.assertIsNone(loading_experiment_limits(contours + [extra]))
        for extra, kib in (([], 960), (["--proof"], 180), (["--control-only"], 0)):
            self.assertEqual(arm_studio_bytes(upper + extra), kib * 1024)
            self.assertEqual(loading_experiment_limits(upper + extra),
                             dict(loading_experiment_limits(command),
                                  scratch=LIMITS["scratch"] + 21873722 + 10 * 2**20))
        for conflict in (["--anatomy-joints"], ["--anatomy-details"], ["--anatomy-upper"],
                         ["--control-only", "--proof"], ["--arm-review"]):
            self.assertIsNone(loading_experiment_limits(upper + conflict))
        for extra in (["--gait-study"], ["--arm-review"], ["--proof", "--control-only"],
                      ["--anatomy-details", "--control-only"], ["--anatomy-details", "--motion-review"],
                      ["--proof", "--proof"], ["other.gd"], ["--bake-survivor"]):
            self.assertIsNone(loading_experiment_limits(command + extra))

    def test_isolated_stair_review_budget(self):
        args = ["godot", "--script", "res://tests/character_calibration.gd", "--", "--temporary",
                "--check-evidence-dir=fixture", "--isolated-render", "--yard-review"]
        self.assertEqual(planned_report_bytes(args), 2**20)
        self.assertEqual(planned_report_bytes(args + ["--survivor"]), 2**20)
        arms = args + ["--survivor", "--t-pose", "--study-survivor", "--arm-review"]
        self.assertEqual(arm_studio_bytes(arms), 32*2**20)
        knees = arms[:-1] + ["--knee-review"]
        motion = arms[:-1] + ["--motion-review"]
        self.assertEqual(planned_report_bytes(motion), 80*1024)
        self.assertEqual(arm_studio_bytes(motion), 3800*1024)
        gait = motion + ["--gait-study"]
        approved = dict(LIMITS, reports=LIMITS['reports'] + 2*2**20, scratch=LIMITS['scratch'] + 32*2**20)
        for variant in (gait, gait + ["--no-captures"], gait + ["--motion-action=walk"]):
            self.assertEqual(loading_experiment_limits(variant), approved)
            self.assertEqual(planned_report_bytes(variant), 160*1024)
        self.assertEqual(arm_studio_bytes(gait), 12*2**20)
        self.assertEqual(arm_studio_bytes(gait + ["--no-captures"]), 0)
        for invalid in (motion, gait + ["other.gd"], gait + ["--arm-review"], gait + ["--bake-survivor"],
                        gait + ["--motion-action=up", "--no-captures"], arms + ["--gait-study"]):
            self.assertIsNone(loading_experiment_limits(invalid))
        single = motion + ["--motion-action=down"]
        self.assertEqual(planned_report_bytes(single), 56*1024)
        self.assertEqual(arm_studio_bytes(single), 1320*1024)
        self.assertEqual(arm_studio_bytes(single + ["--motion-action=up"]), 0)
        self.assertEqual(arm_studio_bytes(motion + ["--motion-action=invalid"]), 0)
        for extra in ("--no-captures", "--arm-preview", "--plant-review", "--knee-review", "other.gd"):
            self.assertEqual(arm_studio_bytes(motion + [extra]), 0)
            self.assertGreater(planned_report_bytes(motion + [extra]), 80*1024)
        self.assertEqual(arm_studio_bytes(knees), 26*2**20)
        self.assertEqual(arm_studio_bytes(knees + ["--arm-preview"]), 5*2**20)
        self.assertEqual(arm_studio_bytes(knees + ["--no-captures"]), 0)
        plant = knees + ["--plant-review"]
        self.assertEqual(planned_report_bytes(plant), 128*2**10)
        self.assertEqual(arm_studio_bytes(plant), 8*2**20+64*2**10)
        self.assertEqual(arm_studio_bytes(plant + ["--arm-preview"]), 2*2**20+64*2**10)
        self.assertEqual(arm_studio_bytes(plant + ["--no-captures"]), 0)
        self.assertEqual(planned_report_bytes(knees), 256*2**10)
        for invalid in [knees[:-1], knees + ["--bake-survivor"], knees + ["other.gd"], knees + ["--gpu-profile"]]:
            self.assertEqual(arm_studio_bytes(invalid), 0)
            self.assertGreater(planned_report_bytes(invalid), 256*2**10)
        self.assertEqual(planned_report_bytes(arms), 512*2**10)
        self.assertEqual(planned_report_bytes(arms + ["--no-captures"]), 512*2**10)
        self.assertEqual(planned_report_bytes(arms[:-1]), 2**20)
        self.assertEqual(planned_report_bytes(args + ["--abilities", "--no-captures"]), 512*2**10)
        self.assertEqual(planned_report_bytes(args + ["--abilities"]), 2**20)
        self.assertEqual(planned_report_bytes(args + ["--no-captures"]), 2**20)
        self.assertEqual(planned_report_bytes(args + ["--abilities", "--no-captures", "--t-pose"]), 2**20)
        for invalid in (arms[:-1], arms + ["--no-captures"], arms + ["other.gd"], arms + ["--check-evidence-dir=other"]):
            self.assertEqual(arm_studio_bytes(invalid), 0)
        self.assertEqual(planned_report_bytes(args[:-2] + ["--headless", "--bake-survivor"]), 6*2**20)
        refresh = args[:-2] + ["--headless", "--bake-survivor", "--refresh-neck"]
        self.assertEqual(planned_report_bytes(refresh), 11*2**19)
        self.assertGreater(planned_report_bytes(refresh + ["other.gd"]), 6*2**20)
        study = args[:-2] + ["--headless", "--bake-survivor", "--study-survivor"]
        self.assertTrue(survivor_study_bake(study))
        self.assertEqual(planned_report_bytes(study), 512*2**10)
        self.assertEqual(planned_report_bytes(study + ["--refresh-knees"]), 256*2**10)
        self.assertGreater(planned_report_bytes(study[:-1] + ["--refresh-knees"]), 256*2**10)
        for invalid in [study + ["other.gd"], study + ["--gpu-profile"], study[:-1]]:
            self.assertFalse(survivor_study_bake(invalid))
            self.assertGreaterEqual(planned_report_bytes(invalid), 6*2**20)
        for invalid in (args + ["other.gd"], args + ["--check-evidence-dir=other"], args[:-1]):
            self.assertGreater(planned_report_bytes(invalid), 2**20)

    def test_player_view_review_is_a_single_read_only_fixture(self):
        args = ["godot", "--script", "res://tests/player_view_compare.gd", "--", "--temporary",
                "--check-evidence-dir=fixture", "--isolated-render", "--view-review"]
        self.assertEqual(planned_report_bytes(args), 2 * 2**20)
        for invalid in (args + ["other.gd"], args + ["--check-evidence-dir=other"],
                        args[:4] + args[5:], ["godot", "--", *args[1:]]):
            self.assertGreater(planned_report_bytes(invalid), 2 * 2**20)

    def test_vehicle_checks_only_claim_their_own_isolated_files(self):
        import json
        from maintain_homestead_captures import candidates
        with tempfile.TemporaryDirectory() as work:
            root = Path(work).resolve()
            for family, files in (("model_distance", ["distance.json", "distance.png"]),
                                  ("vehicle_horizon", ["vehicle_horizon.json"])):
                first = root / "reports" / "checks" / (family + "0")
                for i in range(6):
                    folder = first.with_name(family + str(i))
                    folder.mkdir(parents=True)
                    args = ["godot", "--script", "res://tests/" + family + ".gd", "--",
                            "--temporary", "--isolated-render", "--check-evidence-dir=" + str(folder)]
                    if family == "model_distance":
                        args.append("--inspect-distance")
                    self.assertEqual(planned_report_bytes(args), 4 * 2**20)
                    for invalid in (args + ["--view-output=elsewhere"], args + ["second.gd"],
                                    args + ["--headless"], args + ["--check-evidence-dir=other"],
                                    [a for a in args if a != "--isolated-render"]):
                        self.assertGreater(planned_report_bytes(invalid), 4 * 2**20)
                    if i == 1:
                        args.append("--view-output=elsewhere")
                    if i == 2:
                        (folder / ".retain").touch()
                    result = dict(exit_code=0, private_desktop=i != 3, isolated_render=True)
                    (folder / "run.json").write_text(json.dumps(dict(command=args, result=result)), encoding="utf-8")
                    for name in ["console.log", *files, "notes.txt"]:
                        (folder / name).touch()
                self.assertEqual(candidates(root, only_family=family), [(first, ("console.log", *files))])

    def test_isolated_gait_frame_digests_have_no_screenshot_files(self):
        script = "res://tests/zombie_alert.gd"
        base = ["godot", "--script", script, "--", "--temporary", "--isolated-render"]
        valid = base + ["--gait-frame-digests"]
        self.assertEqual(planned_report_bytes(valid), 512 * 2**10)
        for args in (base, valid + ["other.gd"], valid + ["--review-output=frames"],
                     valid + ["--script"], valid[:5] + valid[6:],
                     ["godot", "--headless"] + valid[1:], ["godot", "--"] + valid[1:]):
            self.assertGreater(planned_report_bytes(args), 512 * 2**10)

    def test_only_owned_gait_logs_are_eligible_for_retention(self):
        import json
        from maintain_homestead_captures import candidates
        with tempfile.TemporaryDirectory() as work:
            root = Path(work).resolve()
            first = root / "reports" / "checks" / "0"
            for index in range(6):
                folder = first.with_name(str(index))
                folder.mkdir(parents=True)
                args = ["godot", "--script", "res://tests/zombie_alert.gd", "--", "--temporary",
                        "--isolated-render", "--gait-frame-digests", "--check-evidence-dir=" + str(folder)]
                if index == 1:
                    args.append("--review-output=other")
                if index == 2:
                    (folder / ".retain").touch()
                result = dict(exit_code=0, private_desktop=index != 3, isolated_render=True)
                (folder / "run.json").write_text(json.dumps(dict(command=args, result=result)), encoding="utf-8")
                (folder / "console.log").touch()
                (folder / "preview.png").touch()
            self.assertEqual(candidates(root, only_family="zombie_alert"), [(first, ("console.log",))])

    def test_district_cost_budget_requires_one_temporary_headless_script(self):
        script = "res://tests/terrain_contact_cost.gd"
        command = ["godot", "--headless", "--script", script, "--"]
        valid = command + ["--temporary"]
        self.assertEqual(planned_report_bytes(valid), 2**20)
        for args in (command, valid + ["other.gd"], valid + ["--isolated-render"],
                     valid + ["--script"], ["godot", "--", *valid[1:]], valid[2:]):
            self.assertGreater(planned_report_bytes(args), 2**20)

    def test_mouse_checks_reserve_logs_only_for_a_single_temporary_fixture(self):
        for name in ("focus_return", "loading_mouse_ownership"):
            command = ["godot", "--script", f"res://tests/{name}.gd", "--"]
            self.assertGreater(planned_report_bytes(command), 512 * 2**10)
            self.assertEqual(planned_report_bytes(command + ["--temporary"]), 512 * 2**10)
            self.assertGreater(planned_report_bytes(command + ["--temporary", "another.gd"]), 512 * 2**10)
        wheel = ["godot", "--script", "res://tests/player_action_hover.gd", "--",
                 "--temporary", "--isolated-render", "--check-evidence-dir=fixture"]
        self.assertEqual(planned_report_bytes(wheel + ["--no-captures"]), 512 * 2**10)
        self.assertGreater(planned_report_bytes(wheel), 512 * 2**10)
        self.assertGreater(planned_report_bytes(wheel + ["--no-captures", "another.gd"]), 512 * 2**10)

    def test_water_logs_keep_the_receipt_separate_from_shared_reports(self):
        for name in ('water_edit_cancellation', 'water_contact_volume', 'water_volume_scale'):
            command = ['godot', '--script', f'res://tests/{name}.gd', '--', '--water-log-only']
            self.assertGreater(planned_report_bytes(command), 2 * 2**20)
            self.assertEqual(planned_report_bytes(command + ['--temporary']), 2 * 2**20)
            self.assertEqual(planned_report_bytes(command + ['--temporary', 'other.gd']), 256 * 2**20)
            self.assertEqual(planned_report_bytes(command + ['--temporary', '--gpu-profile']), 18 * 2**20)

    def test_item_review_allowances(self):
        for mode in ("--headless", "--isolated-render"):
            command = ["godot", "--script", "res://tests/item_presentation.gd", mode]
            self.assertEqual(planned_report_bytes(command), 2 * 2**20)
        command = ["godot", "--script", "res://tests/item_hold_integration.gd", "--headless"]
        self.assertEqual(planned_report_bytes(command), 512 * 2**10)
        for test in ("player_survival", "trade_scrap"):
            command = ["godot", "--script", "res://tests/" + test + ".gd", "--headless"]
            self.assertEqual(planned_report_bytes(command), 512 * 2**10)

    def test_in_memory_cover_checks(self):
        for test in ('town_signs', 'ground_cover_stream', 'ground_cover_retirement', 'ground_cover_reuse'):
            command = ['godot', '--script', f'res://tests/{test}.gd']
            self.assertEqual(planned_report_bytes(command), (2 if test == 'ground_cover_reuse' else 256) * 2**20)
            self.assertEqual(planned_report_bytes(command + ['--headless']), 2 * 2**20)
            self.assertEqual(planned_report_bytes(command + ['--headless', '--gpu-profile']), 18 * 2**20)
            self.assertEqual(planned_report_bytes(command + ['--headless', 'other.gd']), 256 * 2**20)

    def test_browser_report_bounds(self):
        servers = ["godot", "--script", "res://tests/server_directory.gd", "--", "--server-preview"]
        browser = ["godot", "--headless", "--script", "res://tests/world_browser_responsiveness.gd"]
        self.assertEqual(planned_report_bytes(servers), 768 * 2**10)
        self.assertEqual(planned_report_bytes(browser), 512 * 2**10)
        self.assertEqual(planned_report_bytes(["godot", "--script", browser[-1], "--", "--measure-quit"]), 128 * 2**10)
        self.assertEqual(planned_report_bytes(browser + ["--", "--measure-first-ui"]), 8 * 2**20)

    def test_player_checks_are_log_only_when_headless(self):
        for name in ("player_replication", "player_prediction", "player_resync", "player_presentation", "player_notices",
                     "coop_controls", "coop_construction", "coop_gathering", "coop_inventory", "coop_world_catchup",
                     "coop_world_catchup_stream", "coop_world_replay",
                     "physical_item_drops", "universal_item_drop", "carried_objects", "audio_runtime", "px9_world",
                     "server_directory", "game_session_controls", "game_session_transport", "world_collision_clock"):
            script = f"res://tests/{name}.gd"
            self.assertEqual(planned_report_bytes(["godot", "--headless", "--script", script]), 512 * 2**10)
            self.assertEqual(planned_report_bytes(["godot", "--script", script]), 256 * 2**20)

    def test_fixed_simulation_is_a_single_headless_temporary_replay(self):
        command = ["godot", "--headless", "--fixed-fps", "60", "--script",
                   "res://tests/fixed_simulation_cost.gd", "--", "--temporary",
                   "--lab-exclusive-runtime", "--lab-runtime-watch", "--fixed-simulation"]
        self.assertEqual(planned_report_bytes(command), 6 * 2**20)
        self.assertEqual(planned_report_bytes(command + ["--fixed-jobs"]), 6 * 2**20)
        self.assertEqual(planned_report_bytes(command + ["--gpu-profile"]), 22 * 2**20)
        for flag in ("--headless", "--fixed-fps", "--temporary", "--fixed-simulation",
                     "--lab-runtime-watch", "--lab-exclusive-runtime"):
            with self.subTest(missing=flag):
                self.assertEqual(planned_report_bytes([v for v in command if v != flag]), 256 * 2**20)
        for extra in (["other.gd"], ["--script", "unrelated"], ["--isolated-render"]):
            self.assertEqual(planned_report_bytes(command + extra), 256 * 2**20)

    def test_crowd_diagnostic_report_bounds(self):
        command = ["godot", "--script", "res://tests/zombie_pressure.gd", "--", "--isolated-render"]
        self.assertEqual(planned_report_bytes(command), 256 * 2**20)
        self.assertEqual(planned_report_bytes(["godot", "--headless", "--script", command[2]]), 2 * 2**20)
        self.assertEqual(planned_report_bytes(command + ["--crowd-fps"]), 2 * 2**20)
        self.assertEqual(planned_report_bytes(command + ["--crowd-fps", "other.gd"]), 256 * 2**20)
        self.assertEqual(planned_report_bytes(command + ["--crowd-fps", "--gpu-profile"]), 18 * 2**20)
        images = command + ["--crowd-fps", "--view-batch-images"]
        self.assertEqual(planned_report_bytes(images), 4 * 2**20)
        self.assertEqual(planned_report_bytes(images + ["--gpu-profile"]), 20 * 2**20)
        self.assertEqual(planned_report_bytes(images + ["other.gd"]), 256 * 2**20)
        self.assertEqual(planned_report_bytes(command + ["--view-batch-images"]), 256 * 2**20)

    def test_isolated_input_report_bounds(self):
        self.assertEqual(planned_report_bytes(["godot", "--script", "res://tests/build_stamp.gd"]), 512 * 2**10)
        belt = ["godot", "--script", "res://tests/toolbelt_cycle.gd", "--", "--isolated-render"]
        drop = ["godot", "--script", "res://tests/drop_key_standard.gd", "--", "--isolated-render"]
        self.assertEqual(planned_report_bytes(belt), 512 * 2**10)
        self.assertEqual(planned_report_bytes(["godot", "--script", "res://tests/game_session_controls.gd", "--", "--isolated-render"]), 512 * 2**10)
        self.assertEqual(planned_report_bytes(["godot", "--script", "res://tests/game_session_controls.gd", "--", "--isolated-render", "--hud-preview"]), 672 * 2**10)
        self.assertEqual(planned_report_bytes(drop + ["--no-captures"]), 512 * 2**10)
        self.assertEqual(planned_report_bytes(drop), 24 * 2**20)

    def test_texture_handoff_and_headless_content_have_bounded_output(self):
        self.assertEqual(planned_report_bytes(["--script","res://tests/render_texture_handoff.gd"]),512*2**10)
        self.assertEqual(planned_report_bytes(["--headless","--script","res://tests/content_models.gd"]),512*2**10)
        self.assertEqual(planned_report_bytes(["--script","res://tests/content_models.gd"]),256*2**20)

    def test_failed_process_observer_cannot_pass(self):
        class Observer:
            def close(self):
                return {'passed': False, 'exit_code': 2}
        with tempfile.TemporaryDirectory() as directory:
            result = execute([sys.executable, '-c', "print('DONE')"], Path(directory),
                             5, 'DONE', process_observer=lambda process, folder:Observer())
        self.assertFalse(result['passed'])

    def test_owned_process_observer_closes_after_success_and_timeout(self):
        for timeout, body in [(5, "print('DONE')"), (.1, "import time;time.sleep(10)")]:
            calls = []
            class Observer:
                def close(self):
                    calls.append('closed')
                    return {'closed': True}
            def started(process, folder):
                calls.append(process.pid)
                self.assertIsNone(process.poll())
                return Observer()
            with tempfile.TemporaryDirectory() as directory:
                result = execute([sys.executable, '-c', body], Path(directory), timeout,
                                 'DONE', process_observer=started)
            self.assertEqual(len(calls), 2)
            self.assertEqual(calls[-1], 'closed')
            self.assertEqual(result['process_observer'], {'closed': True})

    def test_model_coverage_proof_has_narrow_output_forecast(self):
        command=["godot","--script","res://tests/static_placements.gd"]
        self.assertEqual(planned_report_bytes(command+["--readiness-cache-proof-only"]),512*2**10)
        self.assertEqual(planned_report_bytes(command),256*2**20)

    def test_sleeper_cost_probe_has_bounded_output(self):
        self.assertEqual(planned_report_bytes(['godot','--script','res://tests/zombie_sleeper_runtime.gd','--admission-cost-only']), 512 * 2**10)

    def test_walking_gpu_control_has_bounded_post_route_output(self):
        command = ["godot", "--script", "res://tests/walking_performance.gd"]
        self.assertEqual(planned_report_bytes(command), 2 * 2**20)
        self.assertEqual(planned_report_bytes(command + ["--lab-barrel-render-control"]), 4 * 2**20)
        for control in ("--lab-model-draw-cost-control", "--lab-material-share-cost-control", "--lab-spatial-model-cost-control"):
            self.assertEqual(planned_report_bytes(command + [control]), 4 * 2**20)
        self.assertEqual(planned_report_bytes(command + ["--gpu-profile"]), 18 * 2**20)
        self.assertEqual(planned_report_bytes(command + ["--lab-stack-sample"]), 10 * 2**20)
        self.assertEqual(planned_report_bytes(command + ["--lab-stack-sample", "--gpu-profile"]), 26 * 2**20)
        early = ["godot", "--script", "res://tests/vegetation_transitions.gd"]
        self.assertEqual(planned_report_bytes(early + ["--gpu-profile"]), 28 * 2**20)

    def test_vegetation_handoff_capture_bounds(self):
        lab = ["godot", "--script", "res://tests/vegetation_final_handoffs.gd"]
        self.assertEqual(planned_report_bytes(lab), 12 * 2**20)
        self.assertEqual(planned_report_bytes(lab + ["--smoke"]), 2**20)
        walk = ["godot", "--script", "res://tests/vegetation_gameplay.gd"]
        self.assertEqual(planned_report_bytes(walk), 20 * 2**20)
        self.assertEqual(planned_report_bytes(walk + ["--cover-lod-review", "--seamless-review"]), 12 * 2**20)

    def test_grand_capture_archival_waits_for_idle_but_preserves_real_failures(self):
        with patch("maintain_homestead_captures.maintain", side_effect=OSError("Maintenance requires idle gameplay/builds: player")):
            result = retain_object_captures()
        self.assertTrue(result["pending"])
        self.assertIn("player", result["reason"])
        with patch("maintain_homestead_captures.maintain", side_effect=OSError("archive checksum mismatch")):
            with self.assertRaises(OSError):
                retain_object_captures()

    def test_report_growth_is_declared_only_for_audited_checks(self):
        self.assertEqual(planned_report_bytes(["godot", "--script", "res://tests/house_furnishings.gd"]), 32 * 2**20)
        self.assertEqual(planned_report_bytes(["godot", "--headless", "--script", "res://tests/house_furnishings.gd"]), 8 * 2**20)
        self.assertEqual(planned_report_bytes(["godot", "--script", "res://tests/house_population_world.gd"]), 16 * 2**20)
        self.assertEqual(planned_report_bytes(["godot", "--script", "res://tests/homestead_generated_world.gd"]), 24 * 2**20)
        self.assertEqual(planned_report_bytes(["godot", "--script", "res://tests/world_browser_responsiveness.gd"]), 8 * 2**20)
        self.assertEqual(planned_report_bytes(["godot", "--headless", "--script", "res://tests/furnished_capture.gd"]), 2 * 2**20)
        self.assertEqual(planned_report_bytes(["godot", "--script", "res://tests/zombie_render_mesh.gd"]), 16 * 2**20)
        self.assertEqual(planned_report_bytes(["godot", "--headless", "--script", "res://tests/zombie_render_mesh.gd"]), 2 * 2**20)
        self.assertEqual(planned_report_bytes(["godot", "--headless", "--script", "res://tests/zombie_geometry_bake.gd"]), 2 * 2**20)
        self.assertEqual(planned_report_bytes(["godot", "--headless", "--script", "res://tests/zombie_mesh_bake.gd"]), 2 * 2**20)
        self.assertEqual(planned_report_bytes(["godot", "--headless", "--script", "res://tests/original_size_drops.gd"]), 2 * 2**20)
        self.assertEqual(planned_report_bytes(["godot", "--script", "res://tests/original_size_drops.gd"]), 256 * 2**20)
        self.assertEqual(planned_report_bytes(["godot", "--script", "res://tests/water_mesh_worker.gd"]), 16 * 2**20)
        self.assertEqual(planned_report_bytes(["godot", "--script", "res://tests/water_contact_clip.gd"]), 16 * 2**20)
        self.assertEqual(planned_report_bytes(["godot", "--script", "res://tests/unknown.gd"]), 256 * 2**20)
        self.assertEqual(planned_report_bytes(["godot", "--script", "res://tests/building_materials.gd"]), 64 * 2**20)
        self.assertEqual(planned_report_bytes(["godot", "--script", str(Path("tests/water_barrel_world.gd").resolve())]), 40 * 2**20)
        self.assertEqual(planned_report_bytes(["godot", "--headless", "--script", "res://tests/water_static_editing.gd"]), 2 * 2**20)
        self.assertEqual(planned_report_bytes(["godot", "--headless", "--script", "res://tests/water_equilibrium_scope.gd"]), 2 * 2**20)
        brush = ["godot", "--script", "res://tests/water_player_world.gd", "--authoring-captures"]
        self.assertEqual(planned_report_bytes(brush), 56 * 2**20)
        self.assertEqual(planned_report_bytes(brush + ["--water-load-only"]), 24 * 2**20)
        release = ["TerraForest.exe", "--", "--water-qualification-driver=res://qualification/water_player_world.gd"]
        self.assertEqual(planned_report_bytes(release + ["--blast-only-timing", "--lossless-shore-views"]), 23 * 2**20)
        self.assertEqual(planned_report_bytes(release + ["--blast-only-timing"]), 40 * 2**20)
        self.assertEqual(planned_report_bytes(release + ["--water-object-contact", "--water-no-captures"]), 28 * 2**20)
        self.assertEqual(planned_report_bytes(release + ["--water-object-contact", "--water-no-captures", "--lossless-shore-views"]), 12 * 2**20)
        self.assertEqual(planned_report_bytes(release + ["--water-load-only", "--authoring-cut-angles"]), 20 * 2**20)

    def test_near_band_capture_admission(self):
        self.assertEqual(planned_report_bytes(["godot", "--script", "res://tests/vegetation_shadow_bands.gd"]), 3 * 2**20)
        self.assertEqual(planned_report_bytes(["godot", "--script", "res://tests/vegetation_gameplay.gd", "--near-bands-review"]), 8 * 2**20)

    def test_pack_rejects_missing_or_mismatched_external_libraries(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            with self.assertRaises(ValueError):
                verify_pack_native(root)
            source = root / "addons/structures/bin/native.dll"
            packaged = root / "dist/addons/structures/bin/native.dll"
            source.parent.mkdir(parents=True)
            source.write_bytes(b"current")
            with self.assertRaises(ValueError):
                verify_pack_native(root)
            packaged.parent.mkdir(parents=True)
            packaged.write_bytes(b"old")
            with self.assertRaises(ValueError):
                verify_pack_native(root)
            packaged.write_bytes(source.read_bytes())
            self.assertEqual(len(verify_pack_native(root)), 1)

    def test_fresh_cache_and_override_rejection(self):
        first, cache = command_for("godot", "cache_eviction_world", Path("reports"), [])
        second, other = command_for("godot", "cache_eviction_world", Path("reports"), [])
        self.assertNotEqual(cache, other)
        self.assertTrue(cache.startswith("user://cache_eviction_world_"))
        self.assertIn("--derived-cache=" + cache, first[first.index("--")+1:])
        self.assertIn("--check-evidence-dir=reports", first[first.index("--")+1:])
        self.assertIn("--temporary", second)
        for flag in ["--derived-cache=user://terrain_cache", "--derived-cache", "--no-derived-cache",
                     "--world-slot=world", "--snapshot-readonly", "--temporary", "--check-evidence-dir=elsewhere", "--"]:
            with self.subTest(flag=flag), self.assertRaises(ValueError):
                command_for("godot", "cache_eviction_world", Path("reports"), [flag])
        with self.assertRaises(ValueError):
            command_for("godot", "../demo/world", Path("reports"), [])

    def run_process(self, source, timeout=5):
        with tempfile.TemporaryDirectory() as directory:
            return execute([sys.executable, "-c", source], Path(directory), timeout, "DONE")

    def test_success_requires_completion_and_no_engine_errors(self):
        self.assertTrue(self.run_process("print('DONE')")["passed"])
        for source in ["print('unrelated')", "print('DONE');print('SCRIPT ERROR: fixture')",
                       "print('DONE');raise SystemExit(3)", "print('DONE');print('FAIL gate')"]:
            with self.subTest(source=source):
                self.assertFalse(self.run_process(source)["passed"])

    def test_timeout_and_missing_executable_are_retained_failures(self):
        result = self.run_process("import time;print('DONE',flush=True);time.sleep(10)", .1)
        self.assertTrue(result["timed_out"])
        self.assertFalse(result["passed"])
        with tempfile.TemporaryDirectory() as directory:
            result = execute([str(Path(directory)/"missing.exe")], Path(directory), 1, "DONE")
        self.assertIsNotNone(result["launch_error"])
        self.assertFalse(result["passed"])

    def test_old_and_counted_object_leak_warnings_fail(self):
        for warning in ["WARNING: ObjectDB instances leaked at exit",
                        "WARNING: 1 ObjectDB instance was leaked at exit",
                        "WARNING: 3 ObjectDB instances were leaked at exit"]:
            with self.subTest(warning=warning):
                result = self.run_process("print('DONE');print(" + repr(warning) + ")")
                self.assertFalse(result["passed"])
                self.assertIn(warning, result["diagnostics"])

    def test_engine_log_errors_override_successful_console(self):
        with tempfile.TemporaryDirectory() as directory:
            folder = Path(directory)
            (folder/"engine.log").write_text("ERROR: native failure\n", encoding="utf-8")
            result = execute([sys.executable, "-c", "print('DONE')"], folder, 5, "DONE")
        self.assertFalse(result["passed"])


if __name__ == "__main__":
    unittest.main()
