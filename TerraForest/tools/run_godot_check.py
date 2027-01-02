# SPDX-License-Identifier: 0BSD
"""Run a repository check with a fresh derived-cache path and retained provenance.

This is cache isolation, not a filesystem sandbox. Tests must still protect saves.
"""
import argparse
from contextlib import ExitStack
import datetime
import hashlib
import json
import re
import subprocess
import time
import uuid
from pathlib import Path

import godot_process
from godot_process import render_isolation as _render_isolation
from play_checkpoint import revision_metadata
from run import ROOT, parse_args
from cache_retention import finalize_cache
from resource_limits import ResourceMonitor, require_free_space
from development_storage import admit, register_worlds, LIMITS
import places_studio_storage
import yew_review_storage
import places_review_storage
from maintain_homestead_captures import fixed_simulation_check, gait_frame_check, vehicle_view_check


SURVIVOR_SOURCE_MODES = ("--rig-source-control", "--rig-source-stage", "--rig-source-review", "--rig-source-check",
                         "--rig-source-framing", "--rig-source-motion")


def humanoid_rig_check(command):
    if not temporary_player_check(command, "res://tests/humanoid_rig.gd") or "--" not in command:
        return False
    engine, args = command[:command.index("--")], command[command.index("--") + 1:]
    modes = [a for a in args if not a.startswith(("--world-slot=", "--derived-cache=", "--check-evidence-dir="))]
    if "--review-staged" in modes:
        return ("--headless" not in engine and len(modes) == 4 and set(modes) ==
                {"--temporary", "--isolated-render", "--rig-source-framing", "--review-staged"})
    reference = next((arg for arg in modes if re.fullmatch(r"--rig-after=[0-9]{8}T[0-9]{12}Z", arg)), None)
    return ("--headless" not in engine and len(modes) == len(set(modes))
            and set(modes) in ({"--temporary", "--isolated-render", mode}
                               for mode in ("--rig-control", "--rig-trial", "--rig-views", "--rig-motion",
                                            "--rig-before", "--rig-route", "--rig-tour", "--rig-actors",
                                            "--rig-arms", "--rig-arm-views", *SURVIVOR_SOURCE_MODES, reference)))


ENCOUNTER_MODES = ("--civilian-before", "--civilian-actions", "--civilian-encounter", "--civilian-chase")
IMPACT_FILMS = ("--civilian-drag-hits", "--civilian-limp-hits", "--civilian-lab-film")
IMPACT_MODES = ("--civilian-impact-control", "--civilian-impact", "--civilian-poses",
                "--civilian-lab-control", "--civilian-lab", *IMPACT_FILMS)
TURN_MODES = ("--civilian-turn-before", "--civilian-turns", "--civilian-turn-film")
LIMB_MODES = ("--civilian-limb-before", "--civilian-limbs", "--civilian-limb-film",
              "--civilian-limb-sheet", "--civilian-limb-lab")
FORCE_MODES = ("--civilian-force-before", "--civilian-force", "--civilian-force-film",
               "--civilian-force-sheet", "--civilian-force-lab")
WEIGHT_MODES = ("--civilian-weight-before", "--civilian-weight", "--civilian-weight-film",
                "--civilian-weight-posture-before", "--civilian-weight-posture", "--civilian-weight-posture-sheet",
                "--civilian-weight-posture-pair")
REACH_MODES = ("--civilian-reach-before", "--civilian-reach")
DRIVE_MODES = ("--civilian-drive", "--civilian-drive-before", "--civilian-drive-sheet")
CROUCH_TOOL_MODES = ("--civilian-surfaces-crouch", "--civilian-surfaces-crouch-sheet",
                     "--civilian-surfaces-crouch-view")
STANCE_MODES = ("--civilian-surfaces-crouch-poses-base", "--civilian-surfaces-crouch-poses",
                "--civilian-surfaces-crouch-poses-pick", "--civilian-surfaces-crouch-poses-axe",
                "--civilian-surfaces-crouch-poses-film")
DIAGONAL_MODES = tuple("--civilian-surfaces-axe-wrist-diagonal" + suffix for suffix in
                       ("-original", "", "-sheet", "-grip", "-film", "-load", "-load-ref",
                        "-load-sheet", "-load-grip", "-load-film", "-load-angle"))
SHOVEL_MODES = tuple("--civilian-surfaces-axe-spade" + suffix for suffix in
                     ("-ref", "", "-sheet", "-grip", "-film", "-guards", "-head"))
WRIST_MODES = tuple("--civilian-surfaces-axe-wrist" + suffix for suffix in
                    ("-ref", "", "-sheet", "-film", "-guards", "-chop", "-pick", "-preview"))
AXE_MODES = tuple("--civilian-surfaces-axe" + suffix for suffix in
                  ("-base", "", "-sheet", "-grip", "-film", "-guards", "-framing"))
HAND_POSE_MODES = tuple("--civilian-surfaces-hands" + suffix for suffix in
                        ("-base", "", "-sheet", "-contact", "-third"))
BODY_MODES = ("--civilian-surfaces-body-base", "--civilian-surfaces-body",
              "--civilian-surfaces-body-depth", "--civilian-surfaces-body-depth-sheet",
              "--civilian-surfaces-body-sheet", "--civilian-surfaces-body-film")
SURFACE_MODES = ("--civilian-surfaces-before", "--civilian-surfaces", "--civilian-surfaces-sheet",
                 "--civilian-surfaces-drive", "--civilian-surfaces-repeat", "--civilian-surfaces-repeat-sheet")
FLOW_MODES = ("--civilian-flow", "--civilian-flow-before", "--civilian-flow-film", "--civilian-flow-sheet")
HAFT_MODES = ("--civilian-haft", "--civilian-haft-before", "--civilian-haft-film",
              "--civilian-haft-sheet", "--civilian-haft-grip")
ARC_MODES = ("--civilian-arc", "--civilian-arc-before", "--civilian-arc-film",
             "--civilian-arc-tools", "--civilian-arc-sheet", "--civilian-arc-grip")
MELEE_MODES = ("--civilian-melee-before", "--civilian-melee", "--civilian-melee-sheet")
PICK_MODES = ("--civilian-pick-before", "--civilian-pick", "--civilian-pick-grip",
              "--civilian-pick-sheet", "--civilian-pick-film")
VOICE_MODES = ("--civilian-voice-before", "--civilian-voice", "--civilian-voice-film")
HATCHET_MODES = ("--civilian-hatchet-before", "--civilian-hatchet", "--civilian-hatchet-film",
                 "--civilian-hatchet-sheet", "--civilian-hatchet-grip", "--civilian-hatchet-contact",
                 "--civilian-hatchet-detail")
HANDLING_MODES = ("--civilian-handling-before", "--civilian-handling", "--civilian-handling-film",
                  "--civilian-handling-sheet", "--civilian-handling-hands", "--civilian-handling-contact")


def infected_civilian_check(command):
    if not temporary_player_check(command, "res://tests/infected_civilian.gd") or "--" not in command:
        return False
    engine, args = command[:command.index("--")], command[command.index("--") + 1:]
    modes = [a for a in args if not a.startswith(("--world-slot=", "--derived-cache=", "--check-evidence-dir="))]
    return ("--headless" not in engine and "--gpu-profile" not in command and len(modes) == 3
            and set(modes) in ({"--temporary", "--isolated-render", mode}
                               for mode in ("--civilian-control", "--civilian-a", "--civilian-preview",
                                            "--civilian-motion", *ENCOUNTER_MODES, *IMPACT_MODES, *TURN_MODES,
                                            *LIMB_MODES, *FORCE_MODES, *WEIGHT_MODES, *HANDLING_MODES, *HATCHET_MODES,
                                            *VOICE_MODES, *REACH_MODES, *MELEE_MODES, *PICK_MODES, *ARC_MODES,
                                            *HAFT_MODES, *FLOW_MODES, *DRIVE_MODES, *SURFACE_MODES, *CROUCH_TOOL_MODES,
                                            *STANCE_MODES, *BODY_MODES, *HAND_POSE_MODES, *AXE_MODES, *WRIST_MODES, *DIAGONAL_MODES, *SHOVEL_MODES)))


def hollow_yew_bytes(command):
    if "--" not in command:
        return 0
    engine, args = command[:command.index("--")], command[command.index("--")+1:]
    if engine.count("--path") != 1 or engine[-1] == "--path" or {"--main-pack","--gpu-profile"}.intersection(engine):
        return 0
    path = Path(engine[engine.index("--path")+1]).resolve()
    if path != ROOT.resolve() and path.parent != (ROOT/".build/block_capacity/hollow_yew").resolve():
        return 0
    if path == ROOT.resolve() and temporary_player_check(command,"res://tests/hollow_yew_generate.gd"):
        modes=[a for a in args if not a.startswith(("--world-slot=", "--derived-cache=", "--check-evidence-dir="))]
        if modes in (["--temporary","--yew-generate"],["--temporary","--yew-control"],
                     ["--temporary","--yew-mounted-control"]) and "--headless" in engine:
            return 1024*1024
        return 0
    if path == ROOT.resolve() and temporary_player_check(command,"res://tests/hollow_yew_publish.gd"):
        modes=[a for a in args if not a.startswith(("--world-slot=", "--derived-cache=", "--check-evidence-dir="))]
        if modes==["--temporary","--yew-batch"] and "--headless" in engine:
            return 1024*1024
        return 0
    if path == ROOT.resolve() and temporary_player_check(command,"res://tests/hollow_yew_game.gd"):
        modes=[a for a in args if not a.startswith(("--world-slot=", "--derived-cache=", "--check-evidence-dir="))]
        if modes==["--temporary","--yew-readonly"] and "--headless" in engine:
            return 1024*1024
        if modes==["--temporary","--yew-readonly","--isolated-render"] and "--windowed" in engine:
            return 5*1024*1024
        return 0
    allowed = ["res://tests/generation_buildings.gd", "res://tests/hollow_yew_native.gd", "res://tests/hollow_yew_bench.gd", "res://tests/hollow_yew_world.gd"]
    if path!=ROOT.resolve():
        allowed=[str(ROOT/s.removeprefix("res://")) for s in allowed]
    modes = [a for a in args if not a.startswith(("--world-slot=", "--derived-cache=", "--check-evidence-dir="))]
    if not any(temporary_player_check(command,s) for s in allowed):
        return 0
    if allowed[1] in command and "--headless" in engine and modes in (
            ["--temporary","--baseline"],["--temporary","--region"],["--temporary","--island"]):
        return 2*2**20
    if allowed[3] in command:
        if path!=ROOT.resolve() and "--windowed" in engine and modes[:2]==["--temporary","--isolated-render"] and len(modes)==3 and re.fullmatch(r"--reopen-yew=\d{8}T\d{12}Z",modes[2]):
            return 4*2**20
        if path!=ROOT.resolve() and "--headless" in engine and len(modes)==2 and modes[0]=="--temporary" and (
                modes[1]=="--save-yew" or re.fullmatch(r"--reopen-yew=\d{8}T\d{12}Z",modes[1])):
            return 512 * 1024
        return 0
    if allowed[2] in command and "--headless" in engine and len(modes)==2 and modes[0]=="--temporary" and re.fullmatch(r"--legacy=\d{8}T\d{12}Z",modes[1]):
        return 512 * 1024
    if allowed[1] in command and "--headless" in engine and (modes==["--temporary","--create"] or
            len(modes)==2 and modes[0]=="--temporary" and re.fullmatch(r"--restore=\d{8}T\d{12}Z",modes[1])):
        return 12*2**20 if modes[-1]=="--create" else 2*2**20
    if "--headless" in engine and modes == ["--temporary"]:
        return 512 * 1024
    return 0


def _pick_yew_fixture_bytes():
    # The pick study cannot allocate scratch. Only count the independent
    # fixture already on disk, bounded by its own approved allowance.
    from development_storage import _subtree
    fixture = ROOT / ".build/block_capacity/hollow_yew"
    if not fixture.is_dir() or fixture.resolve() != fixture:
        return 0
    return min(_subtree(fixture, reject_links=True)[0], 384 * 2**20)


def _survivor_landscape_reports():
    # Same starting total, separate isolated landscape allowance. Count
    # only receipts from that study which are still present on disk.
    from development_storage import _subtree
    total = 0
    for folder in (ROOT / "reports/checks").glob("20261229T*Z"):
        if folder.name < "20261229T080910570113Z" or folder.resolve() != folder:
            continue
        try:
            receipt = folder / "run.json"
            if receipt.is_symlink() or receipt.stat().st_size > 256*1024:
                continue
            command = json.loads(receipt.read_bytes()).get("command", [])
            if "res://tests/hollow_yew_game.gd" in command and "--isolated-render" in command and hollow_yew_bytes(command):
                total += _subtree(folder, reject_links=True)[0]
        except (OSError, ValueError):
            continue
    return min(total, 24 * 2**20)


def asset_check_bytes(command):
    """Bounded asset tests. Each registered mode has a fixed set of captures."""
    if "--" not in command:
        return 0
    engine, args = command[:command.index("--")], command[command.index("--")+1:]
    modes = [a for a in args if a != "--lab-exclusive-runtime" and not a.startswith(
        ("--world-slot=", "--derived-cache=", "--check-evidence-dir=", "--experience-source="))]
    if (temporary_player_check(command, "res://tests/bake_weapon_action.gd") and "--headless" in engine
            and sorted(modes) in (["--temporary"], ["--publish", "--temporary"])):
        return 2 * 2**20
    if (temporary_player_check(command, "res://tests/clyoan_saved.gd") and "--windowed" in engine
            and sorted(modes) in [sorted(["--temporary", "--isolated-render", "--weapon-check=world", *extra])
                                  for extra in ([], ["--korven"])]):
        # Read-only world, at most five bounded JPEGs and a preference fixture.
        return 8 * 2**20
    if (temporary_player_check(command, "res://tests/clyoan_motion.gd") and "--windowed" in engine
            and sorted(modes) in [sorted(["--temporary", "--isolated-render", *extra]) for extra in ([], ["--measure"])]):
        # Eight 800 x 450 JPEGs and a fixed presentation replay, no saved world.
        return 6 * 2**20
    for test, flag in (("asset_presentations", "--baseline"), ("bake_assets", "--publish")):
        if not temporary_player_check(command, f"res://tests/{test}.gd"):
            continue
        if test == "bake_assets" and modes == ["--temporary"] and "--headless" in engine:
            return 2 * 2**20
        if "--windowed" in engine and sorted(modes) in [sorted(["--temporary", "--isolated-render", *extra]) for extra in ([], [flag])]:
            return 4 * 2**20
    return 0


def clyoan_source_bytes(command):
    """Source GLBs are opened directly. No import cache, build or save fixture."""
    if "--" not in command or not temporary_player_check(command, "res://tests/clyoan_sources.gd"):
        return 0
    engine, args = command[:command.index("--")], command[command.index("--")+1:]
    modes = [a for a in args if not a.startswith(("--world-slot=", "--derived-cache=", "--check-evidence-dir="))]
    if modes == ["--temporary"] and "--headless" in engine:
        return 512 * 1024
    if modes == ["--temporary", "--isolated-render"] and "--windowed" in engine:
        return 2 * 2**20
    return 0


def loading_experiment_limits(command):
    if places_studio_storage.planned(command):
        return places_studio_storage.limits()
    if places_review_storage.review_bytes(command):
        return places_review_storage.limits()
    if yew_review_storage.review_bytes(command):
        return yew_review_storage.limits()
    if hollow_yew_bytes(command):
        landscape = "--isolated-render" in command and temporary_player_check(command, "res://tests/hollow_yew_game.gd")
        reports = 4681139031+24*2**20 if landscape else 4595668838+32*2**20
        return dict(LIMITS, reports=reports, scratch=2908625013+384*2**20,
                    compiler_cache=4535549571+320*2**20, owned_worlds=57959237+256*2**20)
    if places_workshop_bytes(command) or places_library_bytes(command):
        return dict(LIMITS, reports=4521120194 + 16 * 2**20, scratch=2908625013 + 64 * 2**20, compiler_cache=4535549571)
    if cemetery_terrain_bytes(command):
        return dict(LIMITS, reports=4511088998 + 12 * 2**20, scratch=2866741507 + 96 * 2**20, compiler_cache=4535549571)
    if cemetery_review_bytes(command):
        return dict(LIMITS, reports=4500074694 + 12 * 2**20, scratch=2866741507, compiler_cache=4535549571)
    if block_capacity_bytes(command):
        return dict(LIMITS, reports=4487657410+12*2**20, scratch=2602579680+256*2**20,
                    compiler_cache=4411254360+192*2**20)
    if infected_civilian_check(command):
        if any(mode in command for mode in DIAGONAL_MODES):
            # Count independent ranged reports and Hollow Yew receipts/fixture separately.
            return dict(LIMITS, reports=4579686962 + 29179699 + 10241763 + (8 + 6) * 2**20,
                        scratch=2908625013 + _pick_yew_fixture_bytes(), compiler_cache=4236922703)
        if any(mode in command for mode in SHOVEL_MODES):
            # Separate Hollow Yew through 182500808152Z, building and ranged-weapons receipts.
            # The shovel can reserve reports only, no scratch, builds or worlds.
            return dict(LIMITS, reports=4531852103 + 24340309 + 33339 + 10239689 + 12 * 2**20, scratch=2908625013 + 265787992, compiler_cache=4535549571 + 320 * 2**20)
        if any(mode in command for mode in WRIST_MODES):
            return dict(LIMITS, reports=4521218512 + 12 * 2**20, scratch=2908625013, compiler_cache=4535549571)
        if any(mode in command for mode in AXE_MODES):
            # Existing block_capacity/terrain survey only. No axe scratch allocation.
            return dict(LIMITS, reports=4511075350 + 10 * 2**20, scratch=2866741507 + 41883506, compiler_cache=4535549571)
        if any(mode in command for mode in HAND_POSE_MODES):
            return dict(LIMITS, reports=4500064393 + 2 * 2**20, scratch=2866741507, compiler_cache=4535549571)
        if any(mode in command for mode in BODY_MODES):
            # The concurrent block-capacity job owns the existing scratch and
            # compiler limits. This check reserves only reports and no world.
            return dict(LIMITS, scratch=2602579680 + 256 * 2**20, reports=4487724854 + 1999486 + 10 * 2**20,
                        compiler_cache=4411254360 + 192 * 2**20)
        if any(mode in command for mode in STANCE_MODES):
            # Existing Town & Yard compilation only. No build or cache growth here.
            return dict(LIMITS, scratch=2578364378 + 24215302, reports=4475074798 + 2633177 + 10 * 2**20,
                        compiler_cache=4411254360)
        if any(mode in command for mode in CROUCH_TOOL_MODES):
            # Only the 32 separately funded building pair images (141658272015Z).
            return dict(LIMITS, scratch=2578364378, reports=4460256560 + 11533407 + 4 * 2**20)
        if any(mode in command for mode in SURFACE_MODES):
            # Fixed measured city receipts and separately funded Town & Yard
            # JPEGs only. The contact series keeps its original 3 MiB.
            return dict(LIMITS, scratch=2578364378, reports=4450890387 + 2864776 + 3316561 + 1122915 + 3 * 2**20)
        if any(mode in command for mode in DRIVE_MODES):
            # Count the separately funded city-block and material receipts
            # apart from the 2 MiB pickaxe series. See DEVELOPMENT_RETENTION.md.
            return dict(LIMITS, scratch=2578364378, reports=4438040432 + 4183813 + 6215624 + 2 * 2**20)
        if any(mode in command for mode in FLOW_MODES):
            return dict(LIMITS, scratch=2578364378, reports=4432886936 + 5 * 2**20)
        if any(mode in command for mode in HAFT_MODES):
            return dict(LIMITS, scratch=2578364378, reports=4421895881 + 8 * 2**20)
        if any(mode in command for mode in ARC_MODES):
            return dict(LIMITS, scratch=2578364378, reports=4411027484 + 10 * 2**20)
        if any(mode in command for mode in PICK_MODES):
            return dict(LIMITS, scratch=2578364378, reports=4404856497 + 8 * 2**20)
        if any(mode in command for mode in MELEE_MODES):
            return dict(LIMITS, scratch=2578364378, reports=4398154844 + 2**20)
        if any(mode in command for mode in REACH_MODES):
            return dict(LIMITS, scratch=2578364378, reports=4397926493 + 512 * 1024)
        if any(mode in command for mode in VOICE_MODES):
            return dict(LIMITS, scratch=2578364378, reports=4394008529 + 5 * 2**20)
        if any(mode in command for mode in HATCHET_MODES):
            return dict(LIMITS, scratch=2578364378, reports=4387794761 + 6 * 2**20)
        if any(mode in command for mode in HANDLING_MODES):
            return dict(LIMITS, scratch=2578364378, reports=4376122265 + 12 * 2**20)
        if any(mode in command for mode in WEIGHT_MODES):
            return dict(LIMITS, scratch=2578364378, reports=4372829036 + 4 * 2**20)
        if any(mode in command for mode in FORCE_MODES):
            return dict(LIMITS, scratch=2578364378, reports=4364652316 + 8 * 2**20)
        if any(mode in command for mode in LIMB_MODES):
            return dict(LIMITS, scratch=2578364378, reports=4361034154 + 6 * 2**20)
        if any(mode in command for mode in TURN_MODES):
            return dict(LIMITS, scratch=2578364378, reports=4358477552 + 4 * 2**20)
        if any(mode in command for mode in IMPACT_MODES):
            return dict(LIMITS, scratch=2578364378, reports=4346392306 + 12 * 2**20)
        if any(mode in command for mode in ENCOUNTER_MODES):
            return dict(LIMITS, scratch=2578364378, reports=4339074119 + 8 * 2**20)
        # Approved 4 MiB cumulative report allowance, no scratch growth.
        return dict(LIMITS, scratch=2571842061, reports=4335192426 + 4 * 2**20)
    if humanoid_rig_check(command):
        if any(m in command for m in SURVIVOR_SOURCE_MODES):
            # Survivor impact, joint, and material captures. One replaceable stage.
            return dict(LIMITS, reports=4681139031 + 18 * 2**20 + _survivor_landscape_reports(),
                        scratch=3176656215 + 256 * 2**20)
        # The integration also replays the original log-only control and trial.
        if any(m in command for m in ("--rig-control", "--rig-trial", "--rig-route", "--rig-tour", "--rig-actors",
                                      "--rig-arms", "--rig-arm-views")):
            return dict(LIMITS, scratch=2553740728 + 24 * 2**20, reports=4334292378 + 6 * 2**20)
        # Combined ceiling for both controls, live skeleton and matched lab renders.
        return dict(LIMITS, scratch=2537322456 + 16 * 2**20, reports=4333115542 + 3 * 2**20)
    if world_hands_check(command):
        if "--addon-defaults" in command:
            return dict(LIMITS, scratch=2528423220 + 12 * 2**20, reports=4328602037 + 10 * 2**20)
        if "--grip-review" in command:
            # One approval for the entire multi-item comparison, controls included.
            return dict(LIMITS, scratch=2498117452 + 48 * 2**20, reports=4326652459 + 8 * 2**20)
        if "--bread-grip" in command:
            # Fixed intake for the isolated 05B bread mount and its matching control.
            return dict(LIMITS, scratch=2486824519 + 10 * 2**20, reports=4324895524 + 2 * 2**20)
        # The right-hand grip review shares the original reports ceiling.
        capture_limit = 60 if "--rest-grip" in command else 44 if "--supply-grip" in command else 32
        return dict(LIMITS, scratch=2424276047 + capture_limit * 2**20, reports=4314629325 + 12 * 2**20)
    if third_actions_check(command):
        return dict(LIMITS, scratch=2407651580 + 18 * 2**20, reports=4313550255 + 2 * 2**20)
    if crouch_study_check(command):
        # Shared ceiling for the third-person comparison, including controls.
        return dict(LIMITS, scratch=2383201570 + 24 * 2**20, reports=4312434905 + 2 * 2**20)
    if hand_pose_check(command):
        if "--tool-study" in command:
            # One shared allowance across the isolated action study and controls.
            return dict(LIMITS, scratch=2357488629 + 32 * 2**20, reports=4311085598 + 3 * 2**20)
        if "--hatchet-study" in command:
            if "--pitch-study" in command:
                # Matched first-person pitch checks only. All runs share the cap.
                return dict(LIMITS, scratch=2356348056 + 3 * 2**20, reports=4310589844 + 768 * 1024)
            # Only isolated stills and measurements for the fitted thumb shape.
            if "--compare-05b" not in command and {"--proof", "--no-captures"}.intersection(command):
                return dict(LIMITS, scratch=2352022003 + 6 * 2**20, reports=4309830867 + 2**20)
            # Palm-first grip study only. All fits and playback share the intake limit.
            return dict(LIMITS, scratch=2312139846 + 24 * 2**20, reports=4305153296 + 2 * 2**20)
        if "--punch-study" in command:
            return dict(LIMITS, scratch=2227752471 + 5 * 2**20, reports=4298869079 + 384 * 1024)
        if "--standing-hands" in command:
            return dict(LIMITS, scratch=2227050767 + 2**20, reports=4298811690 + 192 * 1024)
        if "--thumb-study" in command:
            # Thumb-base UV study. Count the rejected preview against the same cap.
            return dict(LIMITS, scratch=2224842482 + 3 * 2**20,
                        reports=4298604282 + 256 * 1024)
        if "--index-study" in command:
            return dict(LIMITS, scratch=2221948109 + 3 * 2**20,
                        reports=4298314411 + 256 * 1024)
        # 05B only, fixed to measured usage at study intake.
        return dict(LIMITS, scratch=2205490621 + 16 * 2**20,
                    reports=4297962496 + 512 * 1024)
    if anatomy_check(command):
        if "--torso-gaze" in command:
            # Approved at intake only for the uncapped torso animation.
            return dict(LIMITS, scratch=2198605760 + 8 * 2**20,
                        reports=4297890121 + 128 * 1024)
        if "--restore-face" in command:
            # Approved at intake for the survivor likeness restoration only.
            return dict(LIMITS, scratch=2197973515 + 2**20,
                        reports=4297829811 + 192 * 1024)
        if "--face-fit" in command:
            # Approved only for the paired projection and material study.
            return dict(LIMITS, scratch=2195383298 + 3 * 2**20,
                        reports=4297594528 + 256 * 1024)
        if "--joint-fit" in command:
            # Approved close-ups of the jaw and elbows only. Fixed at intake.
            return dict(LIMITS, scratch=2190670520 + 6 * 2**20,
                        reports=4297492774 + 256 * 1024)
        if "--anatomy-girdle" in command and "--anatomy-walk" in command:
            # Combined fitting review uses only the approved remainder of
            # the walk ceiling, measured before its first outline check.
            return dict(LIMITS, scratch=2185229654 + 7 * 2**20,
                        reports=4297271749 + 256 * 1024)
        if "--anatomy-girdle" in command:
            # Share the unused walk allowance. Freeze the measured starting
            # usage so re-running the review cannot raise either ceiling.
            return dict(LIMITS, scratch=2183512907 + 2 * 2**20,
                        reports=4297070902 + 384 * 1024)
        # The additional 2 MiB is restricted to the upper body study.
        # All reservations are cumulative, including pinned evidence.
        scratch_mib = 10 if "--anatomy-upper" in command else 8
        # Each successive study retains the earlier captures in its ceiling.
        shoulder = 256 * 1024 if "--anatomy-deltoid" in command else 0
        if "--anatomy-triceps" in command:
            shoulder += 256 * 1024
        reports = LIMITS['reports'] + 521468 + 2**20
        if "--anatomy-walk" in command:
            # Cumulative ceiling above the last (rim) study.
            shoulder = (3 * 256 + 2 * 192) * 1024 + 12 * 2**20
            reports += (192 + 96 + 192 + 512) * 1024
        if "--anatomy-axilla" in command:
            shoulder = 3 * 256 * 1024
            reports += 192 * 1024
            if "--anatomy-ridge" in command:
                shoulder += 192 * 1024
                reports += 96 * 1024
                if "--anatomy-rim" in command:
                    shoulder += 192 * 1024
                    reports += 192 * 1024
        return dict(LIMITS, reports=reports,
                    scratch=LIMITS['scratch'] + 21873722 + scratch_mib * 2**20 + shoulder)
    # Approved 2026-12-22 for the lab survivor gait review alone. These
    # are cumulative ceilings, independent of the number of captures.
    if "--gait-study" in command and knee_studio_check(command, motion=True):
        return dict(LIMITS, reports=LIMITS['reports'] + 2 * 2**20,
                    scratch=LIMITS['scratch'] + 32 * 2**20)
    if town_yard_integration_bytes(command):
        return dict(LIMITS, reports=4474857534 + 12 * 2**20, scratch=2578364378 + 192 * 2**20,
                    compiler_cache=4283347507 + 128 * 2**20)
    if town_yard_building_bytes(command):
        return dict(LIMITS, reports=4460156096 + 16 * 2**20, scratch=2578364378)
    if town_yard_review_bytes(command):
        return dict(LIMITS, reports=4455048815 + 6 * 2**20, scratch=2578364378)
    if city_review_bytes(command):
        if {"--city-finish-b5-control", "--city-finish-b6-draft", "--city-finish-b6",
                "--city-finish-travertine"}.intersection(command):
            # Approved 4 MiB across the Concept B texture trial and controls.
            return dict(LIMITS, reports=4450190267 + 4 * 2**20, scratch=2578364378)
        if {"--city-finish-noise", "--city-finish-previous", "--city-finish-stock",
                "--city-finish-draft", "--city-finish"}.intersection(command):
            # Approved 8 MiB total for the three matched native material sets.
            return dict(LIMITS, reports=4443325840 + 8 * 2**20, scratch=2578364378)
        if {"--city-block-control", "--city-block-stock", "--city-block-draft", "--city-block"}.intersection(command):
            # Approved 8 MiB total for native structure review. No scratch growth.
            return dict(LIMITS, reports=4437123546 + 8 * 2**20, scratch=2578364378)
        if {"--city-object-noise", "--city-object-before", "--city-object-draft", "--city-object"}.intersection(command):
            # Approved 10 MiB combined for all isolated object comparisons.
            return dict(LIMITS, reports=4427179831 + 10 * 2**20, scratch=2578364378)
        if {"--city-study-control", "--city-study-draft", "--city-study"}.intersection(command):
            # Approved remaining 4 MiB across all second-pass checks, 2026-12-28.
            return dict(LIMITS, reports=4421150103 + 4 * 2**20, scratch=2578364378)
        if "--city-entrance" in command or "--city-entrance-draft" in command:
            # Approved remaining share of the building review, including retries.
            return dict(LIMITS, reports=4411007095 + 6 * 2**20, scratch=2578364378)
        # 2026-12-28. All six designs and all attempts share one 12 MiB allowance.
        return dict(LIMITS, reports=4398598414 + 12 * 2**20, scratch=2578364378)
    # Explicit maintainer approval, 2026-12-02: +8 MiB reports for this loading
    # experiment only. Other check families retain their normal report cap.
    if "res://tests/forest_startup.gd" in command or "--startup-pipeline-probe" in command or ("res://tests/startup_benchmark.gd" in command and "--benchmark-complete-load" in command):
        return dict(LIMITS, reports=LIMITS['reports'] + 8 * 2**20)
    return None

# These audited checks write small logs/JSON and at most eleven diagnostic PNGs. Their
# evidence remains in the owning run directory; they do not allocate exports.
# This declares planned growth, not a change to any storage category limit.
BOUNDED_WATER_REPORTS = {
    "water_render_pages",
    "px9_handgun", "water_patch", "water_patch_contacts", "water_structure_cache", "water_static_editing", "water_region_io",
    "water_region_retirement", "water_map_identity", "ocean_residency", "water_snapshot_cost",
    "water_player_world", "water_publication_scale", "water_local_surface", "water_equilibrium_scope", "water_ocean_equilibrium",
    "water_region_store", "water_region_transfer", "water_storage_snapshot", "water_streaming_save",
    "water_equilibrium_replay", "water_equilibrium", "water_mesh_worker", "water_material_surface", "water_surface_topology",
    "water_surface_continuity", "water_pool_topology", "water_contact_volume", "water_contact_visual", "water_contact_clip",
    "boulder_horizon_native", "launcher_world_flow", "block_pager", "combat_remote_world", "water_blast_terrain", "water_blast_settling", "water_barrel_world", "water_implicit_proof", "block_solid_samples",
}

# Export's audited contract suite emits small logs, except eight 1536x1536
# RGB material sheets (under 64 MiB even before PNG compression).
BOUNDED_CONTRACT_REPORTS = {
    "generated_region", "terrain_block_contract", "terrain_block_catalog", "building_expansion",
    "building_expansion_pack", "production_building_catalog", "door_dimensions",
}

IN_MEMORY_COVER_CHECKS = {
    'res://tests/ground_cover_stream.gd', 'res://tests/ground_cover_retirement.gd',
    'res://tests/town_signs.gd',
}

PLAYER_LOG_CHECKS = {
    "res://tests/place_starts.gd", "res://tests/wakeup_runtime.gd",
    "res://tests/player_feel_trial.gd", "res://tests/player_view_selection.gd",
    "res://tests/character_calibration.gd",
    "res://tests/world_clock.gd", "res://tests/world_collision_clock.gd",
    "res://tests/coal_mine.gd", "res://tests/expedition_plan.gd",
    "res://tests/trader_road_journey.gd", "res://tests/trader_ride_state.gd",
    "res://tests/package_lifecycle.gd",
    "res://tests/player_replication.gd", "res://tests/player_prediction.gd", "res://tests/player_resync.gd",
    "res://tests/player_presentation.gd", "res://tests/player_notices.gd", "res://tests/coop_controls.gd",
    "res://tests/quest_offers.gd", "res://tests/door_reinforcement.gd", "res://tests/trader_ride_payment.gd",
    "res://tests/location_capture.gd", "res://tests/location_reset_plan.gd",
    "res://tests/location_reset_runtime.gd",
    "res://tests/coop_construction.gd", "res://tests/coop_gathering.gd", "res://tests/coop_inventory.gd",
    "res://tests/coop_world_catchup.gd", "res://tests/coop_world_catchup_stream.gd",
    "res://tests/coop_world_replay.gd",
    "res://tests/physical_item_drops.gd", "res://tests/universal_item_drop.gd", "res://tests/carried_objects.gd",
    "res://tests/player_survival.gd", "res://tests/trade_scrap.gd",
    "res://tests/audio_runtime.gd", "res://tests/px9_world.gd",
    "res://tests/server_directory.gd", "res://tests/game_session_controls.gd", "res://tests/game_session_transport.gd",
}


def in_memory_cover_check(command):
    scripts = [arg for arg in command if str(arg).endswith('.gd')]
    # This fixture compares both viewports in memory and only writes the
    # aggregate result to the normal logs, including in graphical mode.
    if scripts == ['res://tests/ground_cover_reuse.gd']:
        return True
    return '--headless' in command and len(scripts) == 1 and scripts[0] in IN_MEMORY_COVER_CHECKS


def mouse_log_check(command):
    scripts = [arg for arg in command if str(arg).endswith(".gd")]
    if scripts == ["res://tests/player_action_hover.gd"]:
        return ("--" in command and "--no-captures" in command[command.index("--")+1:]
                and temporary_player_check(command, scripts[0]))
    return "--temporary" in command and len(scripts) == 1 and scripts[0] in {
        "res://tests/focus_return.gd", "res://tests/loading_mouse_ownership.gd"}


def district_cost_check(command):
    engine = command[:command.index("--")] if "--" in command else command
    script = "res://tests/terrain_contact_cost.gd"
    return (command.count("--temporary") == 1 and command.count("--script") == 1
            and "--headless" in engine and "--isolated-render" not in command
            and [arg for arg in command if str(arg).endswith(".gd")] == [script]
            and "--script" in engine and script in engine
            and engine.index(script) == engine.index("--script") + 1)


def places_workshop_bytes(command):
    """In-memory workshop, optional three 512 KiB captures, logs and receipt."""
    if "--" not in command or not temporary_player_check(command, "res://tests/places_library.gd"):
        return 0
    engine = command[:command.index("--")]
    if engine.count("--path") != 1 or engine[-1] == "--path" or {"--main-pack", "--gpu-profile"}.intersection(engine):
        return 0
    if Path(engine[engine.index("--path") + 1]).resolve() != ROOT.resolve():
        return 0
    args = [a for a in command[command.index("--") + 1:]
            if not a.startswith(("--world-slot=", "--derived-cache=", "--check-evidence-dir="))]
    if "--headless" in engine and args in (["--temporary"], ["--temporary", "--control"]):
        return 384 * 1024
    if "--windowed" in engine and "--headless" not in engine and args == ["--temporary", "--isolated-render"]:
        return 2 * 2**20
    return 0


def places_library_bytes(command):
    """Local receipt scope for the site fixture and the unchanged authoring suite."""
    if "--" not in command:
        return 0
    engine, args = command[:command.index("--")], command[command.index("--")+1:]
    if "--headless" not in engine or "--main-pack" in engine or "--gpu-profile" in engine:
        return 0
    if temporary_player_check(command, str(ROOT / "tests/places_hollow_yew.gd")):
        controls = [a for a in args if not a.startswith(("--world-slot=", "--derived-cache=", "--check-evidence-dir="))]
        fixture = ROOT / ".build/block_capacity/terrain/80067e135769fbfe1859"
        if controls==["--temporary"] and engine.count("--path")==1 and Path(engine[engine.index("--path")+1]).resolve()==fixture.resolve():
            return 768*1024
        return 0
    if engine.count("--path") != 1 or Path(engine[engine.index("--path")+1]).resolve() != ROOT.resolve():
        return 0
    modes = [a for a in args if not a.startswith(("--world-slot=", "--derived-cache=", "--check-evidence-dir="))]
    if temporary_player_check(command, "res://tests/building_authoring.gd") and modes == ["--temporary"]:
        return 512 * 1024
    return 0


def temporary_player_check(command, script):
    engine = command[:command.index("--")] if "--" in command else command
    return (command.count("--temporary") == 1 and command.count("--script") == 1
            and [arg for arg in command if str(arg).endswith(".gd")] == [script]
            and "--script" in engine and script in engine
            and engine.index(script) == engine.index("--script") + 1
            and sum(arg.startswith("--check-evidence-dir=") for arg in command) == 1)


def cemetery_terrain_bytes(command):
    """Only the isolated in-memory terrain survey, with no user world."""
    script = str(ROOT / "tests/cemetery_terrain.gd")
    if "--" not in command or not temporary_player_check(command, script):
        return 0
    engine, args = command[:command.index("--")], command[command.index("--")+1:]
    if "--headless" not in engine or {"--gpu-profile", "--main-pack"}.intersection(engine) or engine.count("--path") != 1:
        return 0
    project = Path(engine[engine.index("--path")+1]).resolve()
    if project.parent != (ROOT / ".build/block_capacity/terrain").resolve() or len(project.name)!=20 or any(c not in "0123456789abcdef" for c in project.name):
        return 0
    modes = [a for a in args if not a.startswith(("--world-slot=", "--derived-cache=", "--check-evidence-dir="))]
    return 512 * 1024 if modes == ["--temporary"] else 0


def cemetery_review_bytes(command):
    """Use only the existing isolated trial project and in-memory cemetery."""
    script = str(ROOT / "tests/cemetery_review.gd")
    if "--" not in command or not temporary_player_check(command, script):
        return 0
    engine, args = command[:command.index("--")], command[command.index("--")+1:]
    if {"--gpu-profile", "--main-pack"}.intersection(engine) or engine.count("--path") != 1:
        return 0
    if Path(engine[engine.index("--path")+1]).resolve() != (ROOT / ".build/block_capacity/fixtures/339bf5349a9129850458").resolve():
        return 0
    modes = sorted(a for a in args if not a.startswith(("--world-slot=", "--derived-cache=", "--check-evidence-dir=")))
    if "--headless" in engine and modes == ["--temporary"]:
        return 256*1024
    if "--windowed" in engine and modes == ["--isolated-render", "--temporary"]:
        return (256+6*480)*1024
    return 0


def block_capacity_bytes(command):
    """Only the disposable, in-memory block fixture. No main-project launches."""
    script = str(ROOT / "tests/block_capacity.gd")
    if "--" not in command or "--path" not in command or not temporary_player_check(command, script):
        return 0
    engine, args = command[:command.index("--")], command[command.index("--")+1:]
    if {"--gpu-profile", "--main-pack"}.intersection(engine) or engine.count("--path") != 1:
        return 0
    project = Path(engine[engine.index("--path")+1]).resolve()
    if project.parent != (ROOT / ".build/block_capacity/fixtures").resolve() or not re.fullmatch(r"[a-f0-9]{20}", project.name):
        return 0
    modes = sorted(a for a in args if not a.startswith(("--world-slot=", "--derived-cache=", "--check-evidence-dir=")))
    if "--headless" in engine and modes == ["--temporary"]:
        return 256*1024
    if "--windowed" in engine and modes == ["--isolated-render", "--temporary"]:
        return (256+2*384)*1024
    return 0


def town_yard_integration_bytes(command):
    """Bounded catalogue bake, controls and in-memory block contracts."""
    if "--" not in command:
        return 0
    engine, args = command[:command.index("--")], command[command.index("--")+1:]
    if {"--gpu-profile", "--main-pack"}.intersection(engine):
        return 0
    modes = sorted(a for a in args if not a.startswith(("--world-slot=", "--derived-cache=", "--check-evidence-dir=")))
    if "--headless" in engine and modes == ["--temporary"]:
        if any(temporary_player_check(command, "res://tests/" + script + ".gd") for script in
               ("construction_inventory", "building_expansion", "building_expansion_pack",
                "town_yard_contract", "bake_town_yard")):
            return 320 * 1024
    if modes == ["--building-native", "--isolated-render", "--temporary"]:
        return town_yard_building_bytes(command)
    if "--windowed" in engine and temporary_player_check(command, "res://tests/town_yard_integrated.gd"):
        if modes == ["--isolated-render", "--temporary", "--ty-before"]:
            return 192 * 1024
        if modes == ["--isolated-render", "--temporary", "--ty-after"]:
            return (256 + 3 * 384) * 1024
    return 0


def town_yard_building_bytes(command):
    """Fixed catalogue locations, one preview strip or four matched captures per finish."""
    if "--" not in command or not temporary_player_check(command, "res://tests/town_yard_buildings.gd"):
        return 0
    engine, args = command[:command.index("--")], command[command.index("--")+1:]
    modes = [a for a in args if not a.startswith(("--world-slot=", "--derived-cache=", "--check-evidence-dir="))]
    if ("--windowed" not in engine or {"--gpu-profile", "--headless", "--main-pack"}.intersection(engine)
            or len(modes) != 3 or not {"--isolated-render", "--temporary"}.issubset(modes)):
        return 0
    if "--building-native" in modes:
        return 384 * 1024  # Seven in-memory placements, hashes and metrics only.
    if "--building-layout" in modes:
        return (192 + 16 * 48) * 1024
    if "--building-pairs" in modes:
        return (384 + 32 * 384) * 1024
    if any(f"--building-pair={n}" in modes for n in range(8)):
        return (160 + 4 * 384) * 1024
    return 0


def town_yard_review_bytes(command):
    """In-memory block palette review. No external layer or world arguments."""
    if "--" not in command or not temporary_player_check(command, "res://tests/town_and_yard.gd"):
        return 0
    engine, args = command[:command.index("--")], command[command.index("--")+1:]
    modes = [a for a in args if not a.startswith(("--world-slot=", "--derived-cache=", "--check-evidence-dir="))]
    if ("--windowed" not in engine or {"--gpu-profile", "--headless", "--main-pack"}.intersection(engine)
            or len(modes) != 3 or not {"--isolated-render", "--temporary"}.issubset(modes)):
        return 0
    if "--pack-review" in modes:
        return (192 + 9 * 384) * 1024
    if "--pack-verify" in modes:
        return (192 + 3 * 384) * 1024
    return 0


def city_review_bytes(command):
    """Only the isolated in-memory city comparison, with no external inputs."""
    if "--" not in command or not temporary_player_check(command, "res://tests/city_redesign.gd"):
        return 0
    engine, args = command[:command.index("--")], command[command.index("--")+1:]
    modes = [a for a in args if not a.startswith(("--world-slot=", "--derived-cache=", "--check-evidence-dir="))]
    if ("--windowed" not in engine or {"--gpu-profile", "--headless", "--main-pack"}.intersection(engine)
            or len(modes) != 3 or not {"--temporary", "--isolated-render"}.issubset(modes)):
        return 0
    for mode, pictures in (("--city-reference", 0), ("--city-reference-views", 24), ("--city-neighbours", 18),
                           ("--city-entrance-draft", 2), ("--city-entrance", 6),
                           ("--city-study-control", 1), ("--city-study-draft", 3), ("--city-study", 9),
                           ("--city-object-noise", 0), ("--city-object-before", 18),
                           ("--city-object-draft", 7), ("--city-object", 21),
                           ("--city-block-control", 0), ("--city-block-stock", 1),
                           ("--city-block-draft", 5), ("--city-block", 15),
                           ("--city-finish-noise", 0), ("--city-finish-previous", 12),
                           ("--city-finish-b5-control", 0), ("--city-finish-b6-draft", 4), ("--city-finish-b6", 12),
                           ("--city-finish-travertine", 6),
                           ("--city-finish-stock", 12), ("--city-finish-draft", 4), ("--city-finish", 12)):
        if mode in modes:
            return (192 + pictures * 160) * 1024
    return 0


def player_view_compare_check(command):
    return temporary_player_check(command, "res://tests/player_view_compare.gd")


WORLD_HAND_CONTROLS = (
    "physical_item_drops", "universal_item_drop", "player_survival", "trade_all_items",
    "player_view_selection", "character_calibration", "player_feel_trial",
    "attack_animation_timing", "attack_durability",
)


def world_hands_check(command):
    """Single temporary gameplay replay or one of its existing log-only controls."""
    if "--world-hands" not in command or "--" not in command:
        return False
    engine, args = command[:command.index("--")], command[command.index("--")+1:]
    if set(engine) & {"--world-hands", "--bread-grip", "--grip-review", "--grip-fit", "--addon-defaults"} or "--gpu-profile" in command:
        return False
    flags = [arg.split("=", 1)[0] for arg in args]
    if len(flags) != len(set(flags)):
        return False
    required = {"--temporary", "--world-hands"}
    extra = {arg for arg in args if not arg.startswith(
        ("--world-slot=", "--derived-cache=", "--check-evidence-dir="))}
    if not required <= extra:
        return False
    modes = extra - required
    if any(arg.startswith("--stair-") for arg in modes):
        study = {arg for arg in modes if arg.startswith("--stair-")}
        return ("--headless" not in engine and temporary_player_check(command, "res://tests/world_player_actions.gd")
                and modes - study in ({"--isolated-render", "--addon-defaults"}, {"--isolated-render", "--lab-study-survivor"})
                and len(study) == 2
                and any(re.fullmatch(r"--stair-snapshot=[A-Za-z0-9_]{1,64}", arg) for arg in study)
                and any(re.fullmatch(r"--stair-cell=[0-9]{1,4}:[0-9]{1,3}:[0-9]{1,4}", arg) for arg in study))
    if "--addon-defaults" in modes:
        modes.remove("--addon-defaults")
        if "--headless" in engine:
            return not modes and any(temporary_player_check(command, f"res://tests/{test}.gd")
                                     for test in ("player_view_selection", "character_calibration", "player_feel_trial", "trade_all_items"))
        if "--isolated-render" not in modes or not temporary_player_check(command, "res://tests/world_player_actions.gd"):
            return False
        modes.remove("--isolated-render")
        if "--shovel-only" in modes:
            return modes - {"--world-frames"} == {"--shovel-only"}
        if "--lab-study-survivor" in modes:
            # Explicit, unchanged comparison against the same hand and action settings.
            controls = {"--lab-study-survivor", "--rest-grip", "--grip-fit", "--bread-grip"}
            return controls <= modes and modes - controls in ({"--items-only", "--supply-grip"},
                                                               {"--yard-only", "--supply-grip", "--grip-review"})
        if "--world-frames" in modes:
            return modes - {"--world-frames"} in ({"--yard-only", "--supply-grip", "--grip-review"},
                                                  {"--items-only", "--supply-grip"})
        return modes in (set(), {"--items-only", "--supply-grip"}, {"--yard-only", "--supply-grip", "--grip-review"},
                         {"--clearance-only"}, {"--tree-only"}, {"--traversal-only"}, {"--bucket-only"})
    if "--headless" in engine:
        return not modes and any(temporary_player_check(command, f"res://tests/{test}.gd")
                                 for test in WORLD_HAND_CONTROLS)
    if modes == {"--isolated-render", "--no-captures"}:
        return any(temporary_player_check(command, f"res://tests/{test}.gd")
                   for test in ("toolbelt_cycle", "drop_key_standard", "first_person_protection",
                                "first_person_parity", "first_person_world"))
    if not temporary_player_check(command, "res://tests/world_player_actions.gd"):
        return False
    base = {"--isolated-render", "--lab-study-survivor"}
    if not base <= modes:
        return False
    extra = modes - base
    if "--grip-review" in extra:
        required_grip = {"--supply-grip", "--rest-grip", "--bread-grip", "--grip-review"}
        return (required_grip <= extra and
                extra - required_grip - {"--world-frames", "--grip-fit"} in ({"--yard-only"}, {"--items-only"}))
    if "--bread-grip" in extra:
        required_grip = {"--supply-grip", "--rest-grip", "--bread-grip"}
        return (required_grip <= extra and
                extra - required_grip - {"--world-frames"} in ({"--yard-only"}, {"--items-only"}))
    if "--supply-grip" in extra:
        extra.discard("--rest-grip")
        if "--grip-movie" in extra:
            return extra == {"--supply-grip", "--grip-movie", "--yard-only", "--world-frames"}
        return extra - {"--world-frames", "--supply-grip"} in ({"--yard-only"}, {"--items-only"})
    if "--blocked-lab" in extra:
        return extra - {"--blocked-lab"} in (set(), {"--items-only"})
    if "--pose-control" in extra:
        return extra == {"--yard-only", "--pose-control"} or extra - {"--world-frames"} == {"--clearance-only", "--pose-control"}
    return extra - {"--world-frames"} in (set(), {"--tree-only"}, {"--items-only"}, {"--traversal-only"},
                                        {"--bucket-only"}, {"--yard-only"}, {"--clearance-only"})


def yard_review_check(command):
    return ("--isolated-render" in command and "--yard-review" in command
            and temporary_player_check(command, "res://tests/character_calibration.gd"))


def third_actions_check(command):
    if "--third-actions" not in command or "--" not in command or not yard_review_check(command):
        return False
    engine, args = command[:command.index("--")], command[command.index("--")+1:]
    required = {"--temporary", "--isolated-render", "--yard-review", "--study-survivor",
                "--survivor", "--third-actions"}
    optional = {"--no-captures", "--proof", "--first-actions", "--expect-blocked"}
    flags = [arg.split("=", 1)[0] for arg in args]
    return (not set(engine).intersection(required | optional | {"--gpu-profile", "--headless"})
            and len(flags) == len(set(flags)) and required <= set(args)
            and set(flags).intersection(optional) in (set(), {"--proof"}, {"--no-captures"},
                    {"--no-captures", "--first-actions"}, {"--no-captures", "--expect-blocked"})
            and set(args) - {arg for arg in args if arg.startswith(
                ("--world-slot=", "--derived-cache=", "--check-evidence-dir="))} <= required | optional)


def crouch_study_check(command):
    if "--crouch-study" not in command or "--" not in command or not yard_review_check(command):
        return False
    engine, args = command[:command.index("--")], command[command.index("--")+1:]
    required = {"--temporary", "--isolated-render", "--yard-review", "--study-survivor",
                "--survivor", "--crouch-study"}
    optional = {"--proof", "--no-captures", "--original-crouch", "--gait-regression", "--cuff-review"}
    flags = [arg.split("=", 1)[0] for arg in args]
    return (not set(engine).intersection(required | optional | {"--gpu-profile", "--headless"})
            and len(flags) == len(set(flags)) and required <= set(args)
            and not {"--proof", "--no-captures"} <= set(flags)
            and ("--cuff-review" not in flags or set(flags).intersection(optional) == {"--cuff-review"})
            and ("--gait-regression" not in flags or
                 ("--no-captures" in flags and "--original-crouch" not in flags))
            and set(args) - {arg for arg in args if arg.startswith(
                ("--world-slot=", "--derived-cache=", "--check-evidence-dir="))} <= required | optional)


def hand_pose_check(command):
    if "--hands-05b" not in command or "--" not in command or not yard_review_check(command):
        return False
    engine, args = command[:command.index("--")], command[command.index("--")+1:]
    required = {"--temporary", "--isolated-render", "--yard-review", "--study-survivor",
                "--survivor", "--hands-05b"}
    flags = [arg.split("=", 1)[0] for arg in args]
    studies = {"--index-study", "--thumb-study", "--standing-hands", "--punch-study", "--hatchet-study", "--tool-study"}
    optional = studies | {"--proof", "--no-captures", "--compact", "--compare-05b", "--pitch-study", "--carry-only"}
    return (not set(engine).intersection(required | optional | {"--gpu-profile", "--headless"})
            and ("--carry-only" not in flags or ("--tool-study" in flags
                 and bool({"--proof", "--no-captures"}.intersection(flags))))
            and ("--pitch-study" not in flags or ("--hatchet-study" in flags
                 and bool({"--proof", "--no-captures"}.intersection(flags))
                 and "--compare-05b" not in flags))
            and ("--compare-05b" not in flags or ("--hatchet-study" in flags
                 and not {"--compact", "--no-captures"}.intersection(flags)))
            and ("--compact" not in flags or ("--hatchet-study" in flags
                 and not {"--proof", "--no-captures"}.intersection(flags)))
            and ("--no-captures" not in flags or (
                bool({"--punch-study", "--hatchet-study", "--tool-study"}.intersection(flags)) and "--proof" not in flags))
            and len(studies.intersection(flags)) <= 1
            and not {"--standing-hands", "--proof"} <= set(flags)
            and len(flags) == len(set(flags)) and required <= set(args)
            and set(args) - {arg for arg in args if arg.startswith(
                ("--world-slot=", "--derived-cache=", "--check-evidence-dir="))} <= required | optional)


def anatomy_check(command):
    if not yard_review_check(command) or "--" not in command or "--gpu-profile" in command:
        return False
    args = command[command.index("--")+1:]
    flags = [arg.split("=", 1)[0] for arg in args]
    study_flags = {"--anatomy-deltoid", "--anatomy-triceps", "--anatomy-axilla", "--anatomy-ridge", "--anatomy-rim",
                   "--anatomy-walk", "--anatomy-girdle", "--original-girdle", "--posture", "--joint-fit", "--face-fit",
                   "--refine", "--restore-face", "--torso-gaze"}
    if study_flags.intersection(command[:command.index("--")]):
        return False
    if "--joint-fit" in flags and "--joint-fit" not in args:
        return False
    if "--face-fit" in flags and "--face-fit" not in args:
        return False
    if "--refine" in flags and "--refine" not in args:
        return False
    if "--restore-face" in flags and "--restore-face" not in args:
        return False
    if "--torso-gaze" in flags and "--torso-gaze" not in args:
        return False
    if "--anatomy-girdle" in flags and not {"--anatomy-girdle", "--anatomy-upper"} <= set(args):
        return False
    if "--original-girdle" in flags and "--original-girdle" not in args:
        return False
    if "--posture" in flags and "--posture" not in args:
        return False
    if "--anatomy-walk" in flags and not {"--anatomy-walk", "--anatomy-upper"} <= set(args):
        return False
    if "--anatomy-rim" in flags and not {"--anatomy-ridge", "--anatomy-rim"} <= set(args):
        return False
    if "--anatomy-ridge" in flags and not {"--anatomy-upper", "--anatomy-axilla", "--anatomy-ridge"} <= set(args):
        return False
    if "--anatomy-axilla" in flags and not {"--anatomy-upper", "--anatomy-axilla"} <= set(args):
        return False
    if "--anatomy-triceps" in flags and "--anatomy-triceps" not in args:
        return False
    if "--anatomy-deltoid" in flags and not {"--anatomy-upper", "--anatomy-deltoid"} <= set(args):
        return False
    required = {"--temporary", "--check-evidence-dir", "--isolated-render", "--yard-review",
                "--survivor", "--t-pose", "--study-survivor", "--anatomy-review"}
    return (len(flags) == len(set(flags)) and required <= set(flags)
            and set(flags) - required - {"--world-slot", "--derived-cache"}
            in (set(), {"--control-only"}, {"--proof"}, {"--anatomy-details"},
                {"--anatomy-details", "--proof"}, {"--anatomy-joints"},
                {"--anatomy-joints", "--proof"}, {"--anatomy-upper"},
                {"--anatomy-upper", "--proof"}, {"--anatomy-upper", "--control-only"},
                {"--anatomy-upper", "--anatomy-contours"},
                {"--anatomy-upper", "--anatomy-contours", "--proof"},
                {"--anatomy-upper", "--anatomy-rear"},
                {"--anatomy-upper", "--anatomy-rear", "--proof"},
                {"--anatomy-upper", "--anatomy-walk"},
                {"--anatomy-upper", "--anatomy-walk", "--proof"},
                {"--anatomy-upper", "--anatomy-girdle"},
                {"--anatomy-upper", "--anatomy-girdle", "--proof"},
                {"--anatomy-upper", "--anatomy-girdle", "--face-fit"},
                {"--anatomy-upper", "--anatomy-girdle", "--face-fit", "--proof"},
                {"--anatomy-upper", "--anatomy-girdle", "--face-fit", "--refine"},
                {"--anatomy-upper", "--anatomy-girdle", "--face-fit", "--refine", "--proof"},
                {"--anatomy-upper", "--anatomy-girdle", "--face-fit", "--restore-face"},
                {"--anatomy-upper", "--anatomy-girdle", "--face-fit", "--restore-face", "--proof"},
                {"--anatomy-upper", "--anatomy-girdle", "--face-fit", "--restore-face", "--torso-gaze"},
                {"--anatomy-upper", "--anatomy-girdle", "--face-fit", "--restore-face", "--torso-gaze", "--proof"},
                {"--anatomy-upper", "--anatomy-girdle", "--original-girdle"},
                {"--anatomy-upper", "--anatomy-girdle", "--original-girdle", "--proof"},
                {"--anatomy-upper", "--anatomy-girdle", "--anatomy-walk"},
                {"--anatomy-upper", "--anatomy-girdle", "--anatomy-walk", "--proof"},
                {"--anatomy-upper", "--anatomy-girdle", "--anatomy-walk", "--posture"},
                {"--anatomy-upper", "--anatomy-girdle", "--anatomy-walk", "--posture", "--proof"},
                {"--anatomy-upper", "--anatomy-girdle", "--anatomy-walk", "--posture", "--joint-fit"},
                {"--anatomy-upper", "--anatomy-girdle", "--anatomy-walk", "--posture", "--joint-fit", "--proof"},
                {"--anatomy-upper", "--anatomy-axilla"},
                {"--anatomy-upper", "--anatomy-axilla", "--proof"},
                {"--anatomy-upper", "--anatomy-axilla", "--anatomy-ridge"},
                {"--anatomy-upper", "--anatomy-axilla", "--anatomy-ridge", "--proof"},
                {"--anatomy-upper", "--anatomy-axilla", "--anatomy-ridge", "--anatomy-rim"},
                {"--anatomy-upper", "--anatomy-axilla", "--anatomy-ridge", "--anatomy-rim", "--proof"},
                {"--anatomy-upper", "--anatomy-deltoid"},
                {"--anatomy-upper", "--anatomy-deltoid", "--proof"},
                {"--anatomy-upper", "--anatomy-deltoid", "--anatomy-triceps"},
                {"--anatomy-upper", "--anatomy-deltoid", "--anatomy-triceps", "--proof"}))


def knee_studio_check(command, *, motion=False):
    if not yard_review_check(command) or "--" not in command or "--gpu-profile" in command:
        return False
    flags = {arg.split("=", 1)[0] for arg in command[command.index("--")+1:]}
    required = {"--temporary", "--check-evidence-dir", "--isolated-render", "--yard-review",
                "--survivor", "--t-pose", "--study-survivor"}
    if motion:
        required.add("--motion-review")
        if "--gait-study" in command:
            required.add("--gait-study")
            if "--no-captures" in command:
                required.add("--no-captures")
                if "--motion-action" in flags:
                    return False
        if "--motion-action" in flags:
            names = [arg for arg in command[command.index("--")+1:] if arg.startswith("--motion-action=")]
            if len(names) != 1 or names[0].split("=", 1)[1] not in ("walk", "crouch", "up", "down"):
                return False
            required.add("--motion-action")
        return required <= flags <= required | {"--world-slot", "--derived-cache"}
    required.add("--knee-review")
    return required <= flags <= required | {"--world-slot", "--derived-cache", "--arm-preview", "--no-captures", "--plant-review"}


def arm_studio_bytes(command):
    if third_actions_check(command):
        if "--no-captures" in command:
            return 0
        return (1 if "--proof" in command else 10) * 2**20
    if crouch_study_check(command):
        if "--cuff-review" in command:
            return 256 * 1024
        if "--no-captures" in command:
            return 0
        return (2 if "--proof" in command else 8) * 2**20
    if hand_pose_check(command):
        if "--tool-study" in command:
            if "--no-captures" in command:
                return 0
            return (2 if "--proof" in command else 16) * 2**20
        if "--hatchet-study" in command:
            if "--compare-05b" in command:
                return (1 if "--proof" in command else 16) * 2**20
            if "--no-captures" in command:
                return 0
            if "--compact" in command:
                return 4096 * 1024
            return (512 if "--proof" in command else 8192) * 1024
        if "--punch-study" in command:
            if "--no-captures" in command:
                return 0
            return (256 if "--proof" in command else 1664) * 1024
        if "--standing-hands" in command:
            return 256 * 1024
        if "--thumb-study" in command:
            return (256 if "--proof" in command else 640) * 1024
        if "--index-study" in command:
            return (512 if "--proof" in command else 1024) * 1024
        return (512 if "--proof" in command else 5632) * 1024
    if anatomy_check(command):
        if "--torso-gaze" in command:
            return (512 if "--proof" in command else 7168) * 1024
        if "--restore-face" in command:
            return (160 if "--proof" in command else 640) * 1024
        if "--face-fit" in command:
            if "--refine" in command:
                return (256 if "--proof" in command else 896) * 1024
            return (384 if "--proof" in command else 1792) * 1024
        if "--joint-fit" in command:
            return (512 if "--proof" in command else 4480) * 1024
        if "--control-only" in command:
            return 0
        if "--anatomy-details" in command:
            return (240 if "--proof" in command else 1280) * 1024
        if "--anatomy-joints" in command:
            return (68 if "--proof" in command else 352) * 1024
        if "--anatomy-upper" in command:
            if "--anatomy-girdle" in command and "--anatomy-walk" in command:
                return (512 if "--proof" in command else 3520) * 1024
            if "--anatomy-girdle" in command:
                return (128 if "--proof" in command else 640) * 1024
            if "--anatomy-walk" in command:
                return (384 if "--proof" in command else 7168) * 1024
            if "--anatomy-rim" in command:
                return (24 if "--proof" in command else 64) * 1024
            if "--anatomy-axilla" in command:
                return (24 if "--proof" in command else 104) * 1024
            if "--anatomy-deltoid" in command:
                if "--anatomy-triceps" in command:
                    return (24 if "--proof" in command else 112) * 1024
                return (32 if "--proof" in command else 160) * 1024
            if "--anatomy-rear" in command:
                return (20 if "--proof" in command else 68) * 1024
            if "--anatomy-contours" in command:
                return (96 if "--proof" in command else 476) * 1024
            return (180 if "--proof" in command else 960) * 1024
        return (1 if "--proof" in command else 3) * 2**20
    if knee_studio_check(command, motion=True):
        if "--gait-study" in command:
            return 0 if "--no-captures" in command else 12 * 2**20
        if any(arg.startswith("--motion-action=") for arg in command[command.index("--")+1:]):
            return 1320 * 1024  # One full-length action and its manifest.
        return 3800 * 1024  # Cumulative hard limit on the four loops, still and receipt manifest.
    if knee_studio_check(command):
        if "--no-captures" in command:
            return 0
        if "--plant-review" in command:
            # Two sheets, up to three compressed WebPs and a bounded JSON manifest.
            return (2 if "--arm-preview" in command else 8) * 2**20 + 64 * 2**10
        return (5 if "--arm-preview" in command else 26) * 2**20  # Two sheets, manifest and three 7 MiB loops.
    if (yard_review_check(command) and "--arm-review" in command
            and "--no-captures" not in command and "--t-pose" in command):
        return 32 * 2**20  # Two sheets, walking strip, looping WebP and receipt in .build.
    return 0


def survivor_study_bake(command):
    return ("--bake-survivor" in command and "--study-survivor" in command
            and "--headless" in command and "--gpu-profile" not in command
            and temporary_player_check(command, "res://tests/character_calibration.gd"))


def planned_report_bytes(command):
    if asset_check_bytes(command):
        return asset_check_bytes(command)
    if clyoan_source_bytes(command):
        return clyoan_source_bytes(command)
    if places_studio_storage.planned(command):
        return places_studio_storage.planned(command)
    if places_review_storage.review_bytes(command):
        return places_review_storage.review_bytes(command)
    if yew_review_storage.review_bytes(command):
        return yew_review_storage.review_bytes(command)
    if hollow_yew_bytes(command):
        return hollow_yew_bytes(command)
    if places_workshop_bytes(command):
        return places_workshop_bytes(command)
    if places_library_bytes(command):
        return places_library_bytes(command)
    if cemetery_terrain_bytes(command):
        return cemetery_terrain_bytes(command)
    if cemetery_review_bytes(command):
        return cemetery_review_bytes(command)
    if block_capacity_bytes(command):
        return block_capacity_bytes(command)
    if infected_civilian_check(command):
        if any(mode in command for mode in DIAGONAL_MODES):
            extra = next((size for suffix, size in (("-sheet", 540), ("-grip", 1600), ("-film", 3100),
                                                   ("-load-sheet", 540), ("-load-grip", 1600), ("-load-film", 6000),
                                                   ("-load-angle", 1050))
                          if "--civilian-surfaces-axe-wrist-diagonal" + suffix in command), 0)
            return (160 + extra) * 1024
        if any(mode in command for mode in SHOVEL_MODES):
            extra = next((size for suffix, size in (("-sheet", 980), ("-grip", 960), ("-film", 2420), ("-head", 240))
                          if "--civilian-surfaces-axe-spade" + suffix in command), 0)
            return (160 + extra) * 1024
        if any(mode in command for mode in WRIST_MODES):
            extra = 0
            if "--civilian-surfaces-axe-wrist-sheet" in command:
                extra = 1664
            if "--civilian-surfaces-axe-wrist-preview" in command:
                extra = 680
            if "--civilian-surfaces-axe-wrist-film" in command:
                extra = 5184
            return (160 + extra) * 1024
        if "--civilian-surfaces-axe-framing" in command:
            return (304 + 96) * 1024
        if "--civilian-surfaces-axe-film" in command:
            return (3520 + 96) * 1024
        if "--civilian-surfaces-axe-sheet" in command or "--civilian-surfaces-axe-grip" in command:
            return (840 + 96) * 1024
        if "--civilian-surfaces-hands-sheet" in command:
            return (512 + 96) * 1024
        if "--civilian-surfaces-body-film" in command:
            return (3008 + 96) * 1024
        if "--civilian-surfaces-body-sheet" in command or "--civilian-surfaces-body-depth-sheet" in command:
            return (544 + 96) * 1024
        if "--civilian-surfaces-crouch-poses-film" in command:
            return (2160 + 96) * 1024
        if any(m in command for m in ("--civilian-surfaces-crouch-poses-pick", "--civilian-surfaces-crouch-poses-axe")):
            return (960 + 96) * 1024
        if "--civilian-arc-film" in command:
            return (4224 + 96) * 1024
        if "--civilian-arc-tools" in command:
            return (3328 + 96) * 1024
        if "--civilian-arc-sheet" in command or "--civilian-arc-grip" in command:
            return (512 + 96) * 1024
        if any(m in command for m in ("--civilian-drive-sheet", "--civilian-surfaces-sheet",
                                      "--civilian-surfaces-repeat-sheet", "--civilian-surfaces-crouch-sheet",
                                      "--civilian-surfaces-crouch-view")):
            return (512 + 96) * 1024
        if "--civilian-flow-film" in command:
            return (768 + 96) * 1024
        if "--civilian-haft-film" in command:
            return (2400 + 96) * 1024
        if any(mode in command for mode in ("--civilian-haft-sheet", "--civilian-haft-grip", "--civilian-flow-sheet")):
            return (512 + 96) * 1024
        if "--civilian-pick-film" in command:
            return (3456 + 96) * 1024
        if "--civilian-pick-sheet" in command or "--civilian-pick-grip" in command:
            return (512 + 96) * 1024
        if "--civilian-melee-sheet" in command:
            return (192 + 96) * 1024
        if "--civilian-voice-film" in command:
            return (3456 + 576 + 224 + 96) * 1024
        if "--civilian-hatchet-film" in command:
            return (3456 + 96) * 1024
        if "--civilian-hatchet-contact" in command:
            return (1152 + 96) * 1024
        if "--civilian-hatchet-detail" in command:
            return (152 + 96) * 1024
        if "--civilian-hatchet-sheet" in command or "--civilian-hatchet-grip" in command:
            return (512 + 96) * 1024
        if "--civilian-handling-film" in command:
            return (8192 + 96) * 1024
        if "--civilian-handling-contact" in command:
            return (1536 + 96) * 1024
        if "--civilian-handling-sheet" in command or "--civilian-handling-hands" in command:
            return (512 + 96) * 1024
        if "--civilian-weight-posture-sheet" in command or "--civilian-weight-posture-pair" in command:
            return (256 + 96) * 1024
        if "--civilian-limb-sheet" in command or "--civilian-force-sheet" in command:
            return (448 + 96) * 1024
        if any(mode in command for mode in ("--civilian-lab-film", "--civilian-turn-film",
                                            "--civilian-limb-film", "--civilian-force-film", "--civilian-weight-film")):
            return (2304 + 96) * 1024
        if any(mode in command for mode in IMPACT_FILMS):
            return (2560 + 96) * 1024
        if "--civilian-poses" in command:
            return (416 + 96) * 1024
        if "--civilian-chase" in command:
            return (224 + 96) * 1024
        if "--civilian-encounter" in command:
            return (2560 + 96) * 1024
        if "--civilian-motion" in command:
            return (1408 + 96) * 1024
        return (448 if "--civilian-preview" in command else 96) * 1024
    if humanoid_rig_check(command):
        if any(m in command for m in SURVIVOR_SOURCE_MODES):
            if "--rig-source-framing" in command:
                return 320 * 1024
            if "--rig-source-motion" in command:
                return 12416 * 1024
            return (3072 if "--rig-source-review" in command else 192) * 1024
        return 96 * 1024
    if world_hands_check(command):
        return 512 * 1024
    if third_actions_check(command):
        return 128 * 1024
    if crouch_study_check(command):
        return 96 * 1024
    if hand_pose_check(command):
        if "--tool-study" in command:
            return 96 * 1024
        return 64 * 1024
    if anatomy_check(command):
        if "--torso-gaze" in command:
            return 40 * 1024
        if "--restore-face" in command:
            return 40 * 1024
        if "--refine" in command:
            # Two matched sheets. Both successful reports (including
            # the manifest and engine log) used under 20 KiB each.
            return 36 * 1024
        if "--posture" in command or "--face-fit" in command:
            return 48 * 1024  # Focused checks skip the detailed torso measurements.
        if "--anatomy-girdle" in command and "--anatomy-walk" in command:
            return 64 * 1024
        return 96 * 1024
    if knee_studio_check(command, motion=True):
        if "--gait-study" in command:
            return 160 * 1024
        if any(arg.startswith("--motion-action=") for arg in command[command.index("--")+1:]):
            return 56 * 1024  # The complete set used 34 KiB in the check receipt and two logs.
        return 80 * 1024  # Brief pose log, no benchmarks. The longer stair check measured 55 KiB.
    if knee_studio_check(command):
        if "--plant-review" in command:
            return 128 * 2**10  # Two short logs plus the receipt. Full stair review measured 55 KiB.
        return 256 * 2**10  # Compact console, engine log and receipt. All studio media go to scratch.
    if survivor_study_bake(command):
        if "--refresh-knees" in command:
            return 256 * 2**10  # Reimport from the verified knee control's GLB. Same 6 MiB reservation.
        return 512 * 2**10  # Receipt and logs. The candidate library lives in .build.
    if "--bake-survivor" in command:
        if not temporary_player_check(command, "res://tests/character_calibration.gd"):
            return 256 * 2**20  # Never fall through to a log-only reservation for a bake.
        if "--refresh-neck" in command and "--gpu-profile" not in command:
            return 11 * 2**19  # Existing <=5.25 MiB library, bounded shader replacement and receipt.
        return 6 * 2**20  # Two lossless textures, compressed face and detail maps, joint meshes and logs.
    if yard_review_check(command) and "--gpu-profile" not in command:
        # The arm studio writes media only to its separately admitted
        # scratch directory. The ability test can skip its three JPEGs.
        args = command[command.index("--")+1:] if "--" in command else []
        if ({"--arm-review", "--t-pose", "--survivor"}.issubset(args)
                or ("--t-pose" not in command and {"--abilities", "--no-captures"}.issubset(args))):
            return 512 * 2**10  # Same receipt and log budget as the study bake.
        return 2**20  # Up to 512 KiB of yard or mannequin previews, logs and receipt.
    if player_view_compare_check(command) and "--gpu-profile" not in command:
        return 2 * 2**20  # Read-only world, up to three 300 KiB JPEGs, logs and receipt.
    pack_bytes = town_yard_integration_bytes(command) or town_yard_building_bytes(command) or town_yard_review_bytes(command)
    if pack_bytes:
        return pack_bytes
    city_bytes = city_review_bytes(command)
    if city_bytes:
        return city_bytes
    if "res://tests/server_directory.gd" in command and "--server-preview" in command:
        return 768 * 2**10  # One capped 384 KiB browser JPEG and the normal control logs.
    if "--gpu-profile" in command:
        return 16 * 2**20 + planned_report_bytes([arg for arg in command if arg != "--gpu-profile"])
    if gait_frame_check(command):
        return 512 * 2**10  # Eight in-memory frame digests, logs and receipt.
    if vehicle_view_check(command):
        return 4 * 2**20  # Fixed frame counters, small comparison sheet and two logs.
    if district_cost_check(command):
        return 2**20  # Two small logs and the receipt.
    if fixed_simulation_check(command):
        return 6 * 2**20  # Two bounded logs and an optional compressed job table.
    if mouse_log_check(command):
        return 512 * 2**10  # Temporary scenes, assertions and receipt only.
    if in_memory_cover_check(command):
        return 2 * 2**20  # In-memory fixtures with assertion logs only.
    if "res://tests/item_presentation.gd" in command:
        return 2 * 2**20  # In-memory rig, logs and up to 1 MiB of contact sheets.
    if "--headless" in command and "res://tests/item_hold_integration.gd" in command:
        return 512 * 2**10  # In-memory equip and action checks only.
    if "res://tests/build_stamp.gd" in command:
        return 512 * 2**10  # Logs, settings fixture and at most one 192 KiB HUD crop.
    if "res://tests/play_spikes.gd" in command:
        return 2 * 2**20  # 8,192 temporary rows, stage labels and logs.
    if "res://tests/hud_packages.gd" in command:
        return (1 if "--headless" in command else 6) * 2**20  # Two bounded JPEGs, logs and fixture preferences.
    if "res://tests/player_survival_ui.gd" in command:
        return 2 * 2**20  # In-memory HUD, a bounded trader crop and logs.
    if "res://tests/render_texture_handoff.gd" in command:
        return 512 * 2**10  # In-memory immutable-image handoff; bounded logs only.
    if "res://tests/content_models.gd" in command and "--headless" in command:
        return 512 * 2**10  # Native in-memory content lifecycle; no captures/world.
    if "res://tests/forest_startup.gd" in command:
        return 512 * 2**10  # In-memory forest preparation lifecycle/equivalence; no media/world.
    if "res://tests/static_placements.gd" in command and "--readiness-cache-proof-only" in command:
        return 512 * 2**10  # In-memory model coverage/invalidation/cost controls; logs and JSON only.
    if "res://tests/startup_benchmark.gd" in command and "--benchmark-no-captures" in command:
        return 512 * 2**10  # Read-only full loading clocks and counters; no media/world.
    if any(test in command for test in ("res://tests/render_bake.gd", "res://tests/render_bake_package.gd")):
        return 512 * 2**10  # Native in-memory/source-bake comparisons; logs only.
    if "res://tests/developer_vehicle_spawn.gd" in command:
        return (2 if any(flag in command for flag in ("--headless", "--catalog-only", "--no-captures")) else 16) * 2**20  # UI-only renders share a 1.5 MiB image ceiling; no saved worlds.
    if "res://tests/text_input_focus.gd" in command and "--headless" in command:
        return 2 * 2**20  # In-memory UI input checks; logs and receipt only.
    if "res://tests/toolbelt_cycle.gd" in command:
        return 512 * 2**10  # HUD and isolated session input, logs and receipt only.
    if "res://tests/game_session_controls.gd" in command and "--isolated-render" in command:
        if "--hud-preview" in command:
            return 672 * 2**10  # One additional 160 KiB crop with synthetic messages.
        return 512 * 2**10  # Read-only checkpoint and input events, no image output.
    if "--headless" in command and any(test in command for test in PLAYER_LOG_CHECKS):
        return 512 * 2**10  # In-memory bodies, replication and HUD controls, no captures.
    if "res://tests/boats_proof.gd" in command and "--isolated-render" in command and "--crew-preview" in command and not any(arg.startswith("--boats-") for arg in command):
        return 672 * 2**10  # In-memory boat plus one 160 KiB crew view.
    if "--headless" in command and "res://tests/boats_proof.gd" in command and not any(arg.startswith("--boats-") for arg in command):
        return 512 * 2**10  # In-memory boat, seat and save checks without the optional restart archive.
    if "res://tests/drop_key_standard.gd" in command and "--no-captures" in command:
        return 512 * 2**10  # Actual gameplay input on an isolated desktop; logs only.
    if "res://tests/loading_timer.gd" in command or ("res://tests/startup_resources.gd" in command and "--generation-inputs-only" in command):
        return 512 * 2**10  # In-memory operation clocks/resource I/O; no capture or saved world.
    if "res://tests/zombie_sleeper_runtime.gd" in command and "--admission-cost-only" in command:
        return 512 * 2**10  # Four in-memory actor/sleeper timings, no captures.
    if crowd_diagnostic(command):
        if '--view-batch-images' in command:
            return 4 * 2**20  # Four <=448 KiB comparison previews and logs.
        return 2 * 2**20  # Bounded draw intervals in logs or one headless pressure trace.
    if any(test in command for test in ("res://tests/terrain_planner.gd", "res://tests/navigation_support_cache.gd")):
        return 512 * 2**10  # In-memory equivalence/cost checks; logs and JSON only.
    if "res://tests/startup_resources.gd" in command and "--render-preparation-only" in command:
        return 512 * 2**10  # Bounded in-memory render reuse assertions.
    if "res://tests/inhabited_island.gd" in command and any(flag in command for flag in ("--compare-plans", "--startup-native-probe", "--startup-pipeline-probe", "--planning-native-probe")):
        return 512 * 2**10  # In-memory native probe or retained-plan comparison; bounded logs.
    if any(test in command for test in ("res://tests/water_map_identity.gd", "res://tests/generation_maps.gd")):
        return 512 * 2**10  # In-memory native/cache contracts; logs and receipt only.
    if "res://tests/island_ecology.gd" in command:
        return 8 * 2**20  # One 1080p read-only ecology view and bounded logs; no saved world.
    if "res://tests/generation_lab.gd" in command:
        return (8 if "--capture-lab" in command else 4) * 2**20
    if "res://tests/static_lod_cache.gd" in command:
        return 512 * 1024
    if "res://tests/walking_performance.gd" in command:
        lab_bytes = 512 * 1024 if "--performance-lab" in command else 0
        return lab_bytes + ((4 if "--lab-barrel-render-control" in command or "--lab-model-shadow-control" in command or "--lab-model-draw-cost-control" in command or "--lab-material-share-cost-control" in command or "--lab-spatial-model-cost-control" in command else 2) + (16 if "--gpu-profile" in command else 0) + (8 if "--lab-stack-sample" in command else 0)) * 2**20
    if "res://tests/vegetation_shadow_bands.gd" in command:
        return 3 * 2**20  # <=2.5 MiB near-ground controls, compact motion and metadata; no world.

    if "res://tests/vegetation_final_handoffs.gd" in command:
        return (1 if "--smoke" in command else 12) * 2**20

    if "res://tests/vegetation_gameplay.gd" in command and "--near-bands-review" in command:
        return 8 * 2**20  # Bounded 3.2-second stationary/moving full-frame review; zero new worlds.
    if "res://tests/vegetation_gameplay.gd" in command and any(flag in command for flag in ("--cover-lod-review", "--near-bands-review")):
        return 12 * 2**20  # All 192 raw measurements; 9 MiB bounded review media plus metadata.
    if any(script in command for script in ("res://tests/vegetation_near_transitions.gd", "res://tests/vegetation_handoffs.gd")):
        return 12 * 2**20  # Near-LOD counterfactuals, fixed resident objects; no world.
    if "res://tests/vegetation_transitions.gd" in command:
        return 12 * 2**20  # Bounded resident-object lab; no saved world.
    if "res://tests/vegetation_fullframe.gd" in command:
        return 20 * 2**20
    if "res://tests/vegetation_lab.gd" in command:
        return 20 * 2**20  # <=16 MiB lab data, 3 MiB previews and logs; no world copy.
    if "res://tests/vegetation_gameplay.gd" in command:
        return 20 * 2**20  # <=16 MiB captures, 3 MiB preview, timing rows/logs; read-only source.
    if "res://tests/vegetation_reconstruction.gd" in command:
        if "--surface-parity-only" in command:
            return 10 * 2**20  # <=8 MiB bounded parity images, snapshots and logs; no motion previews.
        return 20 * 2**20  # <=16 MiB images/frames, 3 MiB preview, metadata/logs; read-only save.
    if "res://tests/vegetation_causes.gd" in command:
        return 12 * 2**20  # <=8 MiB diagnostic images, bounded JSON/logs; no saved world.
    if "res://tests/vegetation_stability.gd" in command:
        return 16 * 2**20  # <=5 MiB lossless crops, 6 MiB previews, 3 MiB stills, metadata/logs; no world copy.
    if any(str(value) == "res://tests/vegetation_shading.gd" for value in command):
        return 24 * 2**20  # Driver caps nine encoded frames at 20 MiB; no saved world.
    scripts = {Path(str(arg)).name for arg in command if str(arg).endswith(".gd")}
    if scripts in ({"native_scatter.gd"}, {"vegetation_groves.gd"}):
        return 512 * 2**10  # Native in-memory compatibility/packet checks; no saved world.
    if scripts == {"inhabited_island.gd"}:
        return 2 * 2**20  # Native recipe, terrain lattice, bounded site/preview data; no saved world.
    if scripts == {"player_navigation.gd"} and "--quit-feedback" in command:
        return 2 * 2**20  # Temporary menu exit, one capped 256 KiB JPEG, logs and receipt.
    if scripts in ({"async_save_barriers.gd"}, {"generation_mesh_handoff.gd"}, {"shutdown_save_ordering.gd"}):
        return 8 * 2**20  # Self-cleaning native archive/shutdown fixtures under the run receipt.
    if scripts == {"approved_large_house.gd"} and "--headless" in command:
        return 6 * 2**20  # Two bounded native terrain/plan fixtures and logs; no saved world.
    if scripts == {"generation_earthworks.gd"} and "--metropolis-plan-only" in command:
        return 34 * 2**20  # One bounded 32 MiB compiled plan plus assertions and timing rows.
    if len(scripts) == 1 and scripts <= {"native_world_publication.gd", "generation_maps.gd", "generation_earthworks.gd", "terrain_generation_staging.gd", "generation_survey_equivalence.gd", "extensive_lakes.gd", "world_inspector.gd", "world_inspector_native.gd", "generation_buildings.gd", "generation_contact_policy.gd", "terrain_block_contract.gd", "terrain_block_catalog.gd", "production_building_catalog.gd"}:
        return 2 * 2**20  # Native/cold-plan assertions and JSON; no saved world or captures.
    if scripts == {"production_buildings.gd"} and "--metropolis" in command:
        if "--no-captures" in command: return 8 * 2**20  # Same rendered checks/frame waits, JSON/logs and tiny inventory fixtures only.
        if "--lake-captures-only" in command: return 32 * 2**20  # Named first-play/lake images; every functional assertion remains.
        return (16 if "--restore-production" in command else 160) * 2**20  # Restore has one counter view; creation/interact include site views.
    if scripts == {"metropolis_recipe.gd"}:
        return (16 if "--browser-capture" in command else 2) * 2**20  # 1920x1080 browser, 256-square map, JSON/logs; no world.
    if scripts == {"grand_buildings_world.gd"}:
        return 2 * 2**20  # Read-only normal construction catalog assertions; no capture or saved world.
    if scripts in ({"outdoor_support_batches.gd"}, {"cached_world_plan.gd"}, {"startup_resources.gd"}, {"generation_saved_equivalence.gd"}):
        return 2 * 2**20  # Bounded assertions and logs; no new saved world or image.
    if scripts == {"world_browser_responsiveness.gd"}:
        if "--measure-quit" in command:
            return 128 * 2**10  # Real window, simulated preview worker, logs only.
        if "--headless" in command and "--measure-first-ui" not in command:
            return 512 * 2**10  # Log only. The tiny synthetic catalog removes its own files.
        return 8 * 2**20  # One 1080p RGB browser image, small timing JSON and logs.
    if scripts in ({"region_world_archive.gd"}, {"model_region_store.gd"}):
        return 24 * 2**20  # Bounded native sidecars: receipt-owned region fixture or self-cleaning model tree.
    if scripts == {"model_horizon.gd"}:
        if "--startup-pressure" in command: return 16 * 2**20  # Bounded 100000-record archived bootstrap, no saved world.
        if "--headless" in command: return 512 * 2**10  # Tiny archive fixture; dense models remain in memory.
        return 2 * 2**20  # Small receipt-owned native fixture and result JSON; large density case stays in memory.
    if scripts == {"object_pack_render_mesh.gd"} and "--headless" in command:
        return 512 * 2**10  # Native/reference buffers stay in memory; receipt and compact fingerprints only.
    if scripts in ({"object_pack_render_mesh.gd"}, {"zombie_render_mesh.gd"}):
        return (2 if "--headless" in command else 16) * 2**20  # Four 1152x768 pack sheets or two 1024x1536 rig sheets, plus a small summary.
    if scripts == {"object_rendering_world.gd"}:
        return 32 * 2**20  # Two 1080p PNGs, <=8 MiB cadence, logs; read-only source, no saved world/export.
    if scripts == {"object_system_world.gd"}:
        return 32 * 2**20  # Three 1080p PNGs, <=4 MiB native fixture, small timing JSON; no world/export.
    if "--headless" in command and scripts == {"furnished_capture.gd"}:
        return 2 * 2**20  # Small owned prefab-library roundtrip; exact temporary files removed by the driver.
    if scripts == {"homestead_generated_world.gd"}:
        return 24 * 2**20  # Three RGB 1080p views and small receipts; requested player save is retained.
    if scripts == {"house_population_world.gd"}:
        return 16 * 2**20  # One 1080p PNG and bounded outdoor publication JSON; no saved world.
    if scripts == {"house_furnishings.gd"}:
        return (8 if "--headless" in command else 32) * 2**20  # Three 1080p pictures, <=4 MiB fixture and small JSON/log.
    if scripts == {"homestead_mansion.gd"}:
        return (2 if "--headless" in command else 64) * 2**20  # Six bounded views; no saved world/export.
    if scripts == {"grand_buildings.gd"}:
        if "--bake-only" in command or any(str(arg).startswith("--restore-from=") for arg in command):
            return 2 * 2**20  # Assertions/logs only; baked source assets are outside report storage.
        return (8 if "--headless" in command else 32) * 2**20  # Three <=1 MiB snapshots, nine 1280x720 RGB views, logs; no world/export.
    if scripts in ({"object_pack_registry.gd"}, {"object_pack_storage.gd"}, {"object_system_restore.gd"}):
        return 2 * 2**20  # Manifest/registration assertions; no images or world.
    if scripts in ({"homestead_pack.gd"}, {"homestead_02_pack.gd"}, {"homestead_03_pack.gd"}, {"homestead_04_pack.gd"}, {"homestead_05_pack.gd"}, {"homestead_06_pack.gd"}, {"homestead_07_pack.gd"}, {"homestead_08_pack.gd"}, {"homestead_09_pack.gd"}, {"homestead_10_pack.gd"}, {"outdoor_01_pack.gd"}):
        return (2 if "--headless" in command else 16) * 2**20  # Logs or one bounded contact sheet; no saved world/export.
    if "--headless" in command and scripts == {"structure_exclusion_paging.gd"}:
        return 2 * 2**20  # Tiny owned archive fixture, assertion log, JSON and receipt.
    if "--headless" in command and len(scripts) == 1 and scripts <= {
        "zombie_residency_lifecycle.gd", "zombie_rest_support.gd", "zombie_ragdoll_reactivation.gd",
        "zombie_geometry_cache.gd", "zombie_geometry_bake.gd", "zombie_mesh_bake.gd",
        "corpse_restore_cost.gd", "zombie_corpse_walk.gd", "zombie_collision_cloud.gd", "zombie_awareness.gd", "px9_handgun.gd",
        "static_placements.gd", "door_animation.gd"
    }:
        return 2 * 2**20  # Lifecycle assertions and bounded timing rows only.
    if scripts == {"physics_residency_world.gd"}:
        return (17 if "--capture-replay-view" in command else 16) * 2**20  # Optional capped 1 MiB post-route framebuffer; no worlds/exports.
    if (scripts == {"manual_save_ordering.gd"} or
            (scripts == {"terrain_placement_preview.gd"} and any(flag in command for flag in ("--measure-hand-edits", "--no-preview-captures")))):
        return 2 * 2**20  # Log and receipt only; the hand-edit route exits before captures.
    if "--authoring-cut-angles" in command and "--water-load-only" in command and "--authoring-captures" not in command and any(Path(str(value)).name == "water_player_world.gd" for value in command):
        # Four 1280 x 720 RGBA PNGs use less than 15 MiB even with uncompressed
        # scanlines. This route exits after the cut, four pictures and logs.
        return 20 * 2**20
    if "--authoring-captures" in command and any(Path(str(value)).name == "water_player_world.gd" for value in command):
        # Two additional 1080p frames on top of the normal route allowance.
        return 16 * 2**20 + planned_report_bytes([arg for arg in command if arg != "--authoring-captures"])
    if "--water-object-contact" in command and "--water-no-captures" in command and scripts == {"water_player_world.gd"}:
        # The encoded object views share a 10 MiB ceiling and retain the original pixels.
        return (12 if "--lossless-shore-views" in command else 28) * 2**20
    if ("--water-load-only" in command or "--water-no-captures" in command) and any(Path(str(value)).name == "water_player_world.gd" for value in command):
        return 8 * 2**20  # One loaded-world capture plus bounded logs/JSON.
    if "--water-contact-only" in command and any(Path(str(value)).name == "water_barrel_world.gd" for value in command):
        # This route exits after two 1080p RGBA captures, the log and receipt.
        return 24 * 2**20
    if "--lossless-shore-views" in command and "--blast-only-timing" in command and scripts == {"water_player_world.gd"}:
        return 23 * 2**20  # Driver enforces 21 MiB of full-resolution lossless frames, plus logs.
    if any(Path(str(value)).name in {"water_barrel_world.gd", "water_player_world.gd"} for value in command):
        return 40 * 2**20  # Captures plus an at-most-8-MiB terrain failure snapshot.
    scripts = [str(value) for value in command if str(value).endswith(".gd")]
    if ("--water-log-only" in command and "--temporary" in command and len(scripts) == 1
            and scripts[0] in {"res://tests/water_edit_cancellation.gd", "res://tests/water_contact_volume.gd",
                                "res://tests/water_volume_scale.gd"}):
        return 2 * 2**20  # Receipt and logs only. No shared JSON or image captures.
    if "--headless" in command and len(scripts) == 1 and Path(scripts[0]).stem in {
        "universal_item_drop", "physical_item_drops", "original_size_drops", "drop_key_standard", "water_static_editing", "water_equilibrium_scope"
    }:
        return 2 * 2**20  # Headless variants write only the check log and receipt.
    if scripts == ["res://tests/mining_saved_target.gd"] and "--excavation-review" in command:
        return 32 * 2**20  # Six 1080p JPEGs, log and receipt. No video or terrain dump.
    if len(scripts) == 1 and Path(scripts[0]).stem == "drop_key_standard":
        return 24 * 2**20  # Two 1080p screenshots in the owning check directory.
    if len(scripts) == 1 and Path(scripts[0]).stem in {"terrain_edit_recovery", "location_reset_batch", "terrain_field_patch", "terrain_region_cache"}:
        return 16 * 2**20  # Headless edit transactions write logs and a run receipt.
    if len(scripts) == 1 and Path(scripts[0]).stem == "building_materials":
        return 64 * 2**20
    if len(scripts) == 1 and Path(scripts[0]).stem in BOUNDED_WATER_REPORTS | BOUNDED_CONTRACT_REPORTS:
        return 16 * 2**20
    return 256 * 2**20


def retain_object_captures():
    from maintain_homestead_captures import maintain
    try:
        return maintain(apply=True)
    except OSError as error:
        writer_busy = str(error) == "World is in use: " + str(ROOT / "reports/retained_artifacts/writer")
        if not writer_busy and not str(error).startswith("Maintenance requires idle gameplay/builds:"):
            raise
        # Never stop a player session or compress evidence during gameplay.
        # Admission still applies. The next idle invocation retries this receipt-owned lifecycle.
        return {"pending": True, "reason": str(error), "retry": "Next idle object-capture maintenance"}


def crowd_diagnostic(command):
    scripts = [arg for arg in command if str(arg).endswith(".gd")]
    return scripts == ["res://tests/zombie_pressure.gd"] and ("--crowd-fps" in command or "--headless" in command)


def verify_pack_native(root=ROOT):
    def hashes(folder):
        return {str(path.relative_to(folder)): hashlib.sha256(path.read_bytes()).hexdigest()
                for path in sorted((folder / "addons").glob("*/bin/*.dll"))}
    source = hashes(root)
    if not source or source != hashes(root / "dist"):
        raise ValueError("External test scripts resolve native libraries from the project; re-export matching dist libraries before packaged validation")
    return source


def command_for(engine, test, folder, extra, headless=True, persistent=False):
    if not re.fullmatch(r"[a-z][a-z0-9_]{0,63}", test):
        raise ValueError("Test must be a simple repository test name")
    if not (ROOT / "tests" / (test + ".gd")).is_file():
        raise ValueError("Repository test does not exist")
    reserved = {"--derived-cache", "--no-derived-cache", "--temporary",
                "--snapshot-readonly", "--world-slot", "--check-evidence-dir"}
    if any(arg.split("=", 1)[0] in reserved or arg == "--" for arg in extra):
        raise ValueError("Cache and temporary-world options belong to this launcher")
    if persistent and test != "water_static_compound":
        raise ValueError("Persistent mode is restricted to the isolated water compound-save check")
    token = uuid.uuid4().hex
    cache = f"user://{test}_{token}"
    command = [str(engine), "--path", str(ROOT), "--log-file", str(folder / "engine.log"),
               *(["--headless"] if headless else ["--fullscreen", "--resolution", "1920x1080"]),
               "--max-fps", "60", "--script", f"res://tests/{test}.gd", "--",
               *([f"--world-slot=water_compound_check_{token}"] if persistent else ["--temporary", f"--world-slot=check_{token}"]), f"--derived-cache={cache}", f"--check-evidence-dir={folder}", *extra]
    return command, cache


def execute(command, folder, timeout, required_text, cancel_requested=None, require_resource_budget=False, isolated_render=None, process_observer=None, pre_launch=None):
    isolated_render = _render_isolation(command, isolated_render)
    game_process = any(name in Path(str(command[0])).name.lower() for name in ("godot", "terraforest"))
    if not game_process:
        return _execute_in_slot(command, folder, timeout, required_text, cancel_requested, require_resource_budget, isolated_render, process_observer, pre_launch)
    from runtime_slot import RuntimeSlot
    slot = RuntimeSlot(ROOT, exclusive="res://tests/walking_performance.gd" in command or "--lab-exclusive-runtime" in command or "--benchmark-complete-load" in command or "--startup-pipeline-probe" in command, continuous="--lab-runtime-watch" in command)
    try:
        with slot, ExitStack() as storage:
            result = _execute_in_slot(command, folder, timeout, required_text, cancel_requested, require_resource_budget, isolated_render, process_observer, pre_launch, slot.launch, storage)
    except OSError as error:
        result = dict(timed_out=False, launch_error=str(error), cancelled=False, exit_code=None, passed=False)
    result['runtime_slot'] = slot.stats
    return result


def _execute_in_slot(command, folder, timeout, required_text, cancel_requested=None, require_resource_budget=False, isolated_render=False, process_observer=None, pre_launch=None, launch=None, storage=None):
    started = time.monotonic()
    result = {"timed_out": False, "launch_error": None, "cancelled": False,
              "isolated_render": isolated_render}
    log_path = folder / "console.log"
    monitor = None
    observer = None
    game_process = any(name in Path(str(command[0])).name.lower() for name in ("godot", "terraforest"))
    with log_path.open("w", encoding="utf-8") as output:
        try:
            if game_process:
                require_free_space(ROOT)
                world_bytes = 0 if ("res://tests/startup_resources.gd" in command and "--render-preparation-only" in command) or any(test in command for test in ("res://tests/model_horizon.gd", "res://tests/object_pack_render_mesh.gd", "res://tests/water_map_identity.gd", "res://tests/native_scatter.gd", "res://tests/vegetation_groves.gd", "res://tests/island_ecology.gd", "res://tests/generation_lab.gd", "res://tests/inhabited_island.gd", "res://tests/static_lod_cache.gd", "res://tests/walking_performance.gd", "res://tests/vegetation_final_handoffs.gd", "res://tests/vegetation_shadow_bands.gd", "res://tests/vegetation_handoffs.gd", "res://tests/vegetation_near_transitions.gd", "res://tests/vegetation_fullframe.gd", "res://tests/vegetation_transitions.gd", "res://tests/generation_mesh_handoff.gd", "res://tests/async_save_barriers.gd", "res://tests/native_world_publication.gd", "res://tests/region_world_archive.gd", "res://tests/model_region_store.gd", "res://tests/generation_maps.gd", "res://tests/generation_earthworks.gd", "res://tests/terrain_generation_staging.gd", "res://tests/generation_survey_equivalence.gd", "res://tests/vegetation_lab.gd", "res://tests/vegetation_gameplay.gd", "res://tests/extensive_lakes.gd", "res://tests/outdoor_support_batches.gd", "res://tests/world_inspector.gd", "res://tools/world_inspector_native.gd", "res://tests/generation_buildings.gd", "res://tests/approved_large_house.gd", "res://tests/generation_contact_policy.gd", "res://tests/terrain_block_contract.gd", "res://tests/terrain_block_catalog.gd", "res://tests/production_building_catalog.gd", "res://tests/vegetation_reconstruction.gd", "res://tests/vegetation_causes.gd", "res://tests/vegetation_shading.gd", "res://tests/vegetation_stability.gd", "res://tests/grand_buildings.gd", "res://tests/grand_buildings_world.gd", "res://tests/metropolis_recipe.gd")) else 128 * 2**20
                if any(test in command for test in ("res://tests/build_stamp.gd", "res://tests/hud_packages.gd", "res://tests/player_survival_ui.gd", "res://tests/play_spikes.gd")):
                    world_bytes = 0  # In-memory UI or a temporary, cache-free world.
                if "res://tests/world_browser_responsiveness.gd" in command and "--measure-quit" in command:
                    world_bytes = 0
                if "res://tests/server_directory.gd" in command:
                    world_bytes = 0  # Synthetic directory and loopback ENet only.
                if hollow_yew_bytes(command):
                    world_bytes = 0
                if asset_check_bytes(command):
                    world_bytes = 0
                if "res://tests/clyoan_sources.gd" in command:
                    if not clyoan_source_bytes(command):
                        raise ValueError("Use a temporary headless or isolated Clyoan source check")
                    world_bytes = 0
                if yew_review_storage.SCRIPT in command:
                    if not yew_review_storage.review_bytes(command):
                        raise ValueError("Invalid Hollow Yew bank review")
                    world_bytes = 0
                if places_workshop_bytes(command):
                    world_bytes = 0
                if places_library_bytes(command):
                    world_bytes = 0
                if cemetery_terrain_bytes(command):
                    world_bytes = 0
                elif any(str(arg).endswith("cemetery_terrain.gd") for arg in command):
                    raise ValueError("Invalid isolated terrain project")
                if cemetery_review_bytes(command):
                    world_bytes = 0
                elif any(str(arg).endswith("cemetery_review.gd") for arg in command):
                    raise ValueError("Cemetery review requires the pinned trial project")
                if block_capacity_bytes(command):
                    world_bytes = 0
                elif any(str(arg).endswith("block_capacity.gd") for arg in command):
                    raise ValueError("Block capacity checks require the dedicated isolated fixture")
                if town_yard_integration_bytes(command):
                    world_bytes = 0
                elif any(s in command for s in ("res://tests/town_yard_integrated.gd", "res://tests/bake_town_yard.gd",
                                                 "res://tests/town_yard_contract.gd")):
                    raise ValueError("Unexpected Town & Yard integration check mode")
                if "res://tests/town_yard_buildings.gd" in command:
                    if not isolated_render or not town_yard_building_bytes(command):
                        raise ValueError("Town & Yard building comparisons require isolated temporary capture")
                    world_bytes = 0
                if "res://tests/town_and_yard.gd" in command:
                    if not isolated_render or not town_yard_review_bytes(command):
                        raise ValueError("Town & Yard requires an isolated temporary pack review")
                    world_bytes = 0
                if "res://tests/city_redesign.gd" in command:
                    if not isolated_render or not city_review_bytes(command):
                        raise ValueError("City redesign requires a single isolated temporary comparison")
                    world_bytes = 0
                if "res://tests/forest_startup.gd" in command:
                    world_bytes = 0
                if vehicle_view_check(command):
                    world_bytes = 0  # In-memory fleet, no save or generated world.
                if gait_frame_check(command):
                    world_bytes = 0  # Three in-memory actors and one camera.
                if district_cost_check(command):
                    world_bytes = 0  # In-memory district bakes only.
                if fixed_simulation_check(command):
                    world_bytes = 0  # Read-only archive decode and in-memory rigs.
                if "res://tests/render_texture_handoff.gd" in command:
                    world_bytes = 0
                if "res://tests/content_models.gd" in command and "--headless" in command:
                    world_bytes = 0
                # These drivers use a read-only snapshot or in-memory fixtures;
                # neither allocates a saved-world clone.
                if "res://tests/startup_benchmark.gd" in command and "--benchmark-no-captures" in command:
                    world_bytes = 0
                if any(test in command for test in ("res://tests/render_bake.gd", "res://tests/render_bake_package.gd")):
                    world_bytes = 0
                if "res://tests/loading_timer.gd" in command or ("res://tests/startup_resources.gd" in command and "--generation-inputs-only" in command):
                    world_bytes = 0
                if any(test in command for test in ("res://tests/item_presentation.gd", "res://tests/item_hold_integration.gd")):
                    world_bytes = 0
                if "res://tests/zombie_sleeper_runtime.gd" in command and "--admission-cost-only" in command:
                    world_bytes = 0
                if crowd_diagnostic(command):
                    world_bytes = 0  # In-memory moving target, arena and real zombie rigs.
                if any(test in command for test in ("res://tests/zombie_render_mesh.gd", "res://tests/zombie_geometry_bake.gd")):
                    world_bytes = 0  # In-memory reference/derived character rigs only.
                if any(test in command for test in ("res://tests/water_player_world.gd", "res://tests/terrain_planner.gd", "res://tests/navigation_support_cache.gd", "res://tests/zombie_residency_lifecycle.gd", "res://tests/corpse_restore_cost.gd", "res://tests/px9_handgun.gd", "res://tests/static_placements.gd", "res://tests/door_animation.gd")):
                    world_bytes = 0
                if any(test in command for test in ("res://tests/text_input_focus.gd", "res://tests/toolbelt_cycle.gd", "res://tests/developer_vehicle_spawn.gd", "res://tests/universal_item_drop.gd", "res://tests/physical_item_drops.gd", "res://tests/drop_key_standard.gd")):
                    world_bytes = 0  # Audited in-memory fixtures; no saved world or clone.
                if "res://tests/boats_proof.gd" in command and "--crew-preview" in command and not any(arg.startswith("--boats-") for arg in command):
                    world_bytes = 0
                if "res://tests/game_session_controls.gd" in command and "--isolated-render" in command:
                    world_bytes = 0
                if player_view_compare_check(command) or yard_review_check(command):
                    world_bytes = 0
                if mouse_log_check(command) or in_memory_cover_check(command) or ("--headless" in command and any(test in command for test in PLAYER_LOG_CHECKS)):
                    world_bytes = 0
                extra = {"scratch_bytes": 17 * 2**20} if "--blackridge-store-check" in command else {}
                if places_studio_storage.SCRIPT in command:
                    if not places_studio_storage.planned(command):
                        raise ValueError("Invalid Places studio request")
                    world_bytes = 0
                if places_review_storage.claimed(command):
                    review = places_review_storage.request(command)
                    if not review or review["report"] != folder:
                        raise ValueError("Invalid Places integration request")
                    extra = places_review_storage.reservation(review)
                    world_bytes = extra.pop("world_bytes")
                if "res://tests/infected_civilian.gd" in command:
                    if not infected_civilian_check(command):
                        raise ValueError("Infected civilian requires one isolated temporary mode")
                    world_bytes = 0
                if "res://tests/humanoid_rig.gd" in command:
                    if not humanoid_rig_check(command):
                        raise ValueError("Humanoid rig requires a temporary isolated control, trial or views")
                    world_bytes = 0
                    if "--rig-source-stage" in command:
                        extra["scratch_bytes"] = 256 * 2**20
                    elif "--rig-views" in command or "--rig-motion" in command:
                        extra["scratch_bytes"] = 3 * 2**20
                    elif "--rig-before" in command:
                        extra["scratch_bytes"] = 128 * 1024
                    elif "--rig-tour" in command:
                        extra["scratch_bytes"] = 8 * 2**20
                    elif "--rig-arm-views" in command:
                        extra["scratch_bytes"] = 4 * 2**20
                    elif any(arg.startswith("--rig-after=") for arg in command):
                        extra["scratch_bytes"] = 1920 * 1024
                if "--world-hands" in command or "res://tests/world_player_actions.gd" in command:
                    if not world_hands_check(command):
                        raise ValueError("World hands require a temporary isolated gameplay replay or a log-only control")
                    if "--world-frames" in command:
                        capture_mib = 1 if "--clearance-only" in command else 4 if "--yard-only" in command else 6
                        if "--supply-grip" in command and "--grip-movie" not in command:
                            capture_mib = 2 if "--rest-grip" in command and "--yard-only" in command else 1
                        if "--grip-review" in command and "--yard-only" in command:
                            capture_mib = 6 if "--addon-defaults" in command else 12
                        extra["scratch_bytes"] = capture_mib * 2**20
                if asset_check_bytes(command) and "--publish" in command:
                    extra["scratch_bytes"] = 16 * 2**20
                if survivor_study_bake(command):
                    extra["scratch_bytes"] = extra.get("scratch_bytes", 0) + 6 * 2**20
                if "--knee-review" in command and not knee_studio_check(command):
                    raise ValueError("Knee studio requires the isolated study review and no other capture modes")
                if "--motion-review" in command and not knee_studio_check(command, motion=True):
                    raise ValueError("Full-body motion requires its isolated study review alone")
                if "--anatomy-review" in command and not anatomy_check(command):
                    raise ValueError("Anatomy review requires its isolated study check alone")
                if {"--hands-05b", "--index-study", "--thumb-study", "--standing-hands", "--punch-study", "--hatchet-study", "--compare-05b", "--pitch-study", "--tool-study", "--carry-only"}.intersection(command) and not hand_pose_check(command):
                    raise ValueError("05B requires the isolated human yard review alone")
                if {"--crouch-study", "--original-crouch", "--gait-regression", "--cuff-review"}.intersection(command) and not crouch_study_check(command):
                    raise ValueError("Third-person crouch requires its isolated study review alone")
                if {"--third-actions", "--first-actions", "--expect-blocked"}.intersection(command) and not third_actions_check(command):
                    raise ValueError("Third-person actions require their isolated study review alone")
                if any(flag in command for flag in ("--arm-review", "--knee-review", "--motion-review", "--anatomy-review", "--hands-05b", "--crouch-study", "--third-actions")):
                    extra["scratch_bytes"] = extra.get("scratch_bytes", 0) + arm_studio_bytes(command)
                result['development_storage'] = admit(
                    ROOT, report_bytes=extra.pop("report_bytes", planned_report_bytes(command)), world_bytes=world_bytes,
                    limits=loading_experiment_limits(command), lifecycle=storage, owner=str(folder), **extra)
            if any(str(arg).startswith('--lab-run-id=') for arg in command) and '--lab-visual-only' not in command and '--lab-wait-idle' not in command:
                # Admission/retention can take time. Recheck immediately before
                # launch rather than racing a job that started during preflight.
                from run_vegetation_lab import active_render_jobs
                jobs = active_render_jobs()
                jobs = [jobs] if isinstance(jobs, dict) else jobs
                if jobs and '--lab-wait-launch' in command:
                    print('GAMEPLAY_WAIT_RENDER_SLOT', file=output, flush=True)
                    deadline = time.monotonic() + 180
                    quiet_since = None
                    while time.monotonic() < deadline:
                        jobs = active_render_jobs()
                        jobs = [jobs] if isinstance(jobs, dict) else jobs
                        if jobs:
                            quiet_since = None
                        elif quiet_since is None:
                            quiet_since = time.monotonic()
                        elif time.monotonic() - quiet_since >= 6:
                            break
                        time.sleep(2)
                    else:
                        raise OSError('Gameplay launch still waiting for a quiet render slot; no engine started')
                if jobs:
                    raise OSError('Vegetation launch deferred: another job started during preflight: ' + json.dumps(jobs))
            def spawn():
                nonlocal started
                if pre_launch is not None:
                    result['launch_inputs'] = pre_launch()
                result['preflight_seconds'] = time.monotonic() - started
                started = time.monotonic()  # Slot/admission waits are not engine startup timing.
                result['engine_started_unix_s'] = time.time()
                child_options = {}
                if places_review_storage.claimed(command):
                    child_options["env"] = places_review_storage.environment(command, folder)
                return godot_process.start(command, cwd=ROOT, stdout=output, stderr=subprocess.STDOUT,
                                           isolated_render=isolated_render, **child_options)
            process = launch(spawn) if launch is not None else spawn()
            result["pid"] = process.pid
            result["private_desktop"] = getattr(process, "private_desktop", False) is True
            try:
                if process_observer is not None:
                    observer = process_observer(process, folder)
                if game_process:
                    monitor = ResourceMonitor(process.pid)
                deadline = started + timeout
                while process.poll() is None:
                    if cancel_requested is not None and cancel_requested():
                        result["cancelled"] = True
                        process.kill()
                        break
                    if monitor:
                        monitor.sample()
                    remaining = deadline - time.monotonic()
                    if remaining <= 0: raise subprocess.TimeoutExpired(command, timeout)
                    try: process.wait(timeout=min(0.2, remaining))
                    except subprocess.TimeoutExpired: pass
                result["exit_code"] = process.wait()
            except subprocess.TimeoutExpired:
                process.kill()
                result["exit_code"] = process.wait()
                result["timed_out"] = True
            finally:
                # Only the child represented by this owned Popen handle is stopped.
                if process.poll() is None:
                    process.kill()
                    process.wait()
                if monitor:
                    result["resources"] = monitor.report()
                    monitor.close()
                if observer is not None:
                    result['process_observer'] = observer.close()
                result['engine_ended_unix_s'] = time.time()
                if hasattr(process, "close"):process.close()
        except OSError as error:
            result.update(exit_code=None, launch_error=str(error))
    log = log_path.read_text(encoding="utf-8", errors="replace")
    engine_log = folder / "engine.log"
    diagnostic_text = log + ("\n" + engine_log.read_text(encoding="utf-8", errors="replace")
                             if engine_log.exists() else "")
    result["diagnostics"] = sorted(set(re.findall(
        r"(?m)^\s*(?:SCRIPT ERROR:|ERROR:|FAIL\b|WARNING: (?:[0-9]+ )?ObjectDB instances? (?:(?:was|were) )?leaked)[^\r\n]*",
        diagnostic_text)))
    result["required_text_found"] = required_text in log
    result["elapsed_seconds"] = time.monotonic() - started
    for name, check in result.get("resources", {}).get("checks", {}).items():
        if check["status"] in ("warning", "exceeded"):
            print(f"RESOURCE_BUDGET {name}: {check['status']} ({check['bytes'] / 2**30:.2f} GiB)", flush=True)
    result["passed"] = (result["exit_code"] == 0 and not result["timed_out"]
                        and not result["cancelled"] and not result["diagnostics"] and result["required_text_found"]
                        and result.get("process_observer", {}).get("passed", True)
                        and not result.get("resources", {}).get("exceeded", False))
    if require_resource_budget and not result.get("resources", {}).get("within_sampled_limits", False):
        result["passed"] = False
        result["resource_gate"] = "Complete process RAM/VRAM telemetry within limits was required"
    try:
        if game_process:
            register_worlds(command, folder, ROOT)
    except (OSError, ValueError) as error:
        result['world_budget_registry_error'] = str(error)
        result['passed'] = False
    try:
        if places_review_storage.claimed(command):
            # The runner has its own APPDATA tree. Retain every private cache
            # with that profile, outside the user's temporary-cache registry.
            result["cache_retention"] = {"managed": False, "reason": "Private Places profile retained"}
        else:
            result["cache_retention"] = finalize_cache(command, result["passed"])
    except (OSError, ValueError) as error:
        result["cache_retention"] = {"error": str(error), "retained": True}
    return result


def blackridge_identity(slot):
    """Fingerprint one owner-selected save, including its sidecars."""
    import check_workshop_variant as guard
    from check_building_addon import protected
    prior = guard.PROTECTED_SLOT
    try:
        guard.PROTECTED_SLOT = slot
        return {k:v for k,v in protected(full=True).items() if k.startswith('worlds/'+slot+'.')}
    finally:
        guard.PROTECTED_SLOT = prior


def main(argv=None, *, runtime=None, distribution=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("test", help="tests/<name>.gd")
    parser.add_argument("--godot")
    display = parser.add_mutually_exclusive_group()
    display.add_argument("--headless", action="store_true", help="No window, private desktop on Windows (default)")
    display.add_argument("--visible-render", action="store_true", help="Explicitly allow a window on the interactive desktop")
    display.add_argument("--isolated-render", action="store_true", help="Render on a private Windows desktop separate from keyboard focus and without cursor write access")
    parser.add_argument("--pack", action="store_true", help="Installed resource pack with matching native libraries")
    parser.add_argument("--executable", action="store_true", help="Installed game executable and pack")
    parser.add_argument("--gpu-profile", action="store_true", help="Write Godot's GPU pass timings to the retained log")
    parser.add_argument("--render-thread", choices=("safe", "separate"), help="Diagnostic engine rendering-thread override, recorded in the receipt")
    parser.add_argument("--persistent", action="store_true", help="Unique disposable save slot; water_static_compound only")
    parser.add_argument("--blackridge-readonly", metavar="SLOT", help="Inspect an authorized local island instead of the pinned Blackridge fixture")
    parser.add_argument("--timeout", type=float, default=90)
    parser.add_argument("--require", required=True, help="Successful completion text in console output")
    parser.add_argument("--dry-run", action="store_true")
    # Test-specific arguments must follow the explicit separator.
    import sys
    values = list(sys.argv[1:] if argv is None else argv)
    split = values.index("--") if "--" in values else len(values)
    args = parser.parse_args(values[:split])
    if not 0 < args.timeout <= 600 or not args.require.strip():
        parser.error("Use a positive timeout up to 600 seconds and nonempty completion text")
    config, _ = parse_args(["--godot", args.godot] if args.godot else [])
    packaged = args.pack or args.executable
    project = ROOT if runtime is None else runtime.path
    dist = ROOT / "dist" if distribution is None else distribution.path
    if distribution is not None:
        if not args.executable or args.visible_render or args.persistent:
            parser.error("Use temporary protected executable checks on isolated builds")
        distribution.verify()
    if runtime is not None:
        runtime.verify()
        if args.visible_render or args.persistent or packaged:
            parser.error("Use temporary protected source checks on the mounted index")
    args.headless = not (args.isolated_render or args.visible_render)
    if args.gpu_profile and args.headless:
        parser.error("GPU pass timing requires a rendered run")
    engine = ((ROOT if distribution is None else dist) / "TerraForest.exe") if args.executable else Path(config.godot).resolve()
    native_hashes = (distribution.native() if distribution else verify_pack_native()) if packaged else None
    if not engine.is_file():
        parser.error("Godot executable does not exist")
    stamp = datetime.datetime.now(datetime.timezone.utc).strftime("%Y%m%dT%H%M%S%fZ")
    folder = ROOT / "reports" / "checks" / stamp
    if args.test == "places_studio":
        if packaged or args.visible_render or args.persistent or args.gpu_profile:
            parser.error("Use a protected source run for the Places studio")
        folder = places_studio_storage.REPORTS / stamp
    try:
        command, cache = command_for(engine, args.test, folder, values[split+1:], args.headless, args.persistent)
    except ValueError as error:
        parser.error(str(error))
    island_crowd = args.test == "zombie_pressure" and "--crowd-island" in command
    if island_crowd and (not args.isolated_render or "--crowd-fps" not in command or not crowd_diagnostic(command) or packaged):
        parser.error("Island crowd requires the isolated source crowd diagnostic")
    if args.blackridge_readonly is not None:
        slot = args.blackridge_readonly
        if (not re.fullmatch(r'[A-Za-z_][A-Za-z_0-9]{0,47}', slot) or slot.startswith("combined_stage_")
                or args.test != "game_session_controls" or not args.isolated_render or packaged
                or "--blackridge-preview" not in command or "--temporary" not in command
                or set(values[split+1:]) - {"--lab-exclusive-runtime", "--blackridge-preview", "--blackridge-store-check", "--hud-preview"}
                or ("--blackridge-store-check" in command and "--hud-preview" not in command)):
            parser.error("Use an existing local slot with only the isolated temporary Blackridge preview")
        expected = blackridge_identity(slot)
        root_key = "worlds/"+slot+".trw"
        if root_key not in expected:
            parser.error("Unknown Blackridge save")
        fixture = dict(slot=slot, readonly=True, members=len(expected), root_sha256=expected[root_key])
        command = [arg for arg in command if not arg.startswith("--world-slot=")]
        command.extend(["--snapshot-readonly", "--world-slot="+slot])
    elif args.test == "game_session_controls" or island_crowd:
        if "--hud-preview" in command and not args.isolated_render:
            parser.error("HUD preview requires --isolated-render")
        from check_shared_building import fixture_selection
        from check_building_addon import protected
        from check_game_session import FIXTURE
        with fixture_selection(FIXTURE) as (fixture, expected):
            prefix = "worlds/" + fixture["slot"] + "."
            if {k:v for k,v in protected(full=True).items() if k.startswith(prefix)} != expected:
                parser.error("Pinned session fixture differs from its creation receipt")
        command = [arg for arg in command if not arg.startswith("--world-slot=")]
        command.extend(["--snapshot-readonly", "--world-slot=" + fixture["slot"]])
    if args.gpu_profile:
        command.insert(1, "--gpu-profile")
    if args.render_thread:
        command[1:1] = ["--render-thread", args.render_thread]
    if runtime is not None:
        command[command.index("--path")+1] = str(project)
    if packaged:
        command[command.index("--path")+1] = str(dist)
        if distribution is None:
            command[command.index("--script")+1] = str(ROOT / "tests" / (args.test+".gd"))
            command[1:1] = ["--main-pack", str(dist / "TerraForest.pck")]
        else:
            # Windows templates use the neighboring PCK and its embedded
            # qualification entry. Never reach out to a source driver.
            for option in ("--path", "--script"):
                i = command.index(option)
                del command[i:i+2]
            command.extend(["--performance-qualification", distribution.drivers[args.test]])
    if args.isolated_render:
        command[command.index("--fullscreen")] = "--windowed"
        command.append("--isolated-render")
    details = dict(packaged=packaged, executable=args.executable, command=command, cache=cache, utc=stamp, timeout=args.timeout,
                   required_text=args.require, headless=args.headless, persistent=args.persistent,
                   scope="Fresh derived-cache argument; test code must honor it. Not save isolation or a sandbox.",
                   cache_retained=None, **revision_metadata())
    if packaged:
        details["pack_sha256"] = hashlib.sha256((dist / "TerraForest.pck").read_bytes()).hexdigest()
        details["matched_pack_native_sha256"] = native_hashes
    details["engine_sha256"] = hashlib.sha256(engine.read_bytes()).hexdigest()
    details["test_sha256"] = hashlib.sha256((project / "tests" / (args.test+".gd")).read_bytes()).hexdigest()
    details["native_sha256"] = {str(p.relative_to(project)): hashlib.sha256(p.read_bytes()).hexdigest()
                               for p in sorted((project / "addons").glob("*/bin/*.dll"))}
    if runtime is not None:
        details["index_tree"] = runtime.tree
    if distribution is not None:
        details["index_tree"] = distribution.tree
        details["native_sha256"] = native_hashes
    if args.dry_run:
        print(json.dumps(details, indent=2))
        return 0
    if args.test in {"water_barrel_world", "water_player_world"}:
        from maintain_water_captures import maintain
        maintain(apply=True)
    if args.test == "physics_residency_world":
        from maintain_physics_captures import maintain
        maintain(apply=True)
    if args.test == "zombie_sleeper_runtime" and "--admission-cost-only" in command:
        retain_object_captures()
    if args.test == "static_placements" and "--readiness-cache-proof-only" in command:
        retain_object_captures()
    # A log-only input check owns no screenshots. Leave existing captures
    # to the next idle image run while players have the game open.
    log_only = ((args.test == "drop_key_standard" and "--no-captures" in command) or
                (args.test == "world_browser_responsiveness" and
                 ("--measure-quit" in command or (args.headless and "--measure-first-ui" not in command))))
    if args.test in {"vegetation_handoffs", "vegetation_final_handoffs", "vegetation_shadow_bands", "vegetation_near_transitions", "vegetation_transitions", "vegetation_fullframe", "vegetation_lab", "vegetation_gameplay", "metropolis_recipe", "vegetation_reconstruction", "vegetation_causes", "vegetation_stability", "homestead_pack", "homestead_02_pack", "homestead_03_pack", "homestead_04_pack", "homestead_05_pack", "homestead_06_pack", "homestead_07_pack", "homestead_08_pack", "homestead_09_pack", "homestead_10_pack", "outdoor_01_pack", "homestead_mansion", "grand_buildings", "house_furnishings", "house_population_world", "homestead_generated_world", "world_browser_responsiveness", "object_system_world", "object_rendering_world", "object_pack_render_mesh", "zombie_render_mesh", "model_horizon", "drop_key_standard"}:
        from maintain_homestead_captures import maintain
        if args.test in {"object_pack_render_mesh", "grand_buildings", "metropolis_recipe", "vegetation_handoffs", "vegetation_final_handoffs", "vegetation_shadow_bands", "vegetation_near_transitions", "vegetation_transitions", "vegetation_fullframe", "vegetation_lab", "vegetation_gameplay"}:
            details["capture_retention_before"] = retain_object_captures()
        elif not log_only:
            maintain(apply=True)
    if args.test == "places_studio":
        places_studio_storage.reserve(command)
    folder.mkdir(parents=True)
    manifest = folder / "run.json"
    manifest.write_text(json.dumps(details, indent=2)+"\n", encoding="utf-8")
    details["isolated_render"] = args.isolated_render
    options = {}
    if ((args.test == "zombie_pressure" and "--crowd-timeline" in command)
            or (args.test == "projectile_surface_cost" and "--shot-pairs" in command)
            or args.test == "world_player_actions"
            or ((crouch_study_check(command) or third_actions_check(command)) and "--no-captures" in command)):
        from performance_lab import ClockSamples
        options["process_observer"] = ClockSamples
    isolation = None if args.headless else args.isolated_render
    details["result"] = execute(command, folder, args.timeout, args.require, isolated_render=isolation, **options)
    if runtime is not None:
        runtime.verify()
    if distribution is not None:
        distribution.verify()
    if args.test == "game_session_controls" or island_crowd:
        if args.blackridge_readonly is not None:
            unchanged = blackridge_identity(fixture["slot"]) == expected
        else:
            with fixture_selection(FIXTURE):
                unchanged = {k:v for k,v in protected(full=True).items() if k.startswith(prefix)} == expected
        details.update(fixture=fixture, fixture_unchanged=unchanged)
        if not unchanged:
            details["result"]["passed"] = False
            details["result"]["diagnostics"].append("Pinned fixture changed during the session test")
    retention = details["result"].get("cache_retention", {})
    details["cache_retained"] = retention.get("retained", retention.get("retained_bytes", 0) > 0) if retention.get("managed") or retention.get("error") else None
    manifest.write_text(json.dumps(details, indent=2)+"\n", encoding="utf-8")
    water_logs = (
        (args.test == "water_equilibrium_scope" and "--wide-capacity" in command)
        or (args.test in {"water_edit_cancellation", "water_contact_volume", "water_volume_scale"}
            and "--water-log-only" in command)
    )
    if (water_logs or mouse_log_check(command) or district_cost_check(command) or gait_frame_check(command)
            or (args.test == "navigation_support_cache" and "--support-lab" in command)
            or (args.test == "zombie_pressure" and any(flag in command for flag in
                    ("--view-batch-lab", "--view-batch-images", "--spacing-lab", "--intent-lab")))
            or args.test in {"build_stamp", "hud_packages", "player_survival_ui", "play_spikes", "clyoan_sources",
                             "item_presentation", "item_hold_integration"}
            or infected_civilian_check(command)
            or (args.test == "player_navigation" and "--quit-feedback" in command)):
        from maintain_homestead_captures import maintain
        try:
            details["capture_retention_after"] = maintain(apply=True, only_family=args.test,
                                                          player_logs=infected_civilian_check(command))
        except (OSError, ValueError) as error:
            details["capture_retention_after"] = {"pending": True, "reason": str(error)}
        manifest.write_text(json.dumps(details, indent=2)+"\n", encoding="utf-8")
    if args.test == "developer_vehicle_spawn" or vehicle_view_check(command):
        details["capture_retention_after"] = retain_object_captures()
        manifest.write_text(json.dumps(details, indent=2)+"\n", encoding="utf-8")
    if args.test in {"water_barrel_world", "water_player_world"}:
        maintain(apply=True)
    if args.test == "zombie_sleeper_runtime" and "--admission-cost-only" in command:
        retain_object_captures()
    if args.test == "physics_residency_world":
        maintain(apply=True)
    if args.test in {"vegetation_handoffs", "vegetation_final_handoffs", "vegetation_shadow_bands", "vegetation_near_transitions", "vegetation_transitions", "vegetation_fullframe", "vegetation_lab", "vegetation_gameplay", "metropolis_recipe", "vegetation_reconstruction", "vegetation_causes", "vegetation_stability", "homestead_pack", "homestead_02_pack", "homestead_03_pack", "homestead_04_pack", "homestead_05_pack", "homestead_06_pack", "homestead_07_pack", "homestead_08_pack", "homestead_09_pack", "homestead_10_pack", "outdoor_01_pack", "homestead_mansion", "grand_buildings", "house_furnishings", "house_population_world", "homestead_generated_world", "world_browser_responsiveness", "object_system_world", "object_rendering_world", "object_pack_render_mesh", "zombie_render_mesh", "model_horizon", "drop_key_standard"}:
        if args.test in {"object_pack_render_mesh", "grand_buildings", "metropolis_recipe", "vegetation_handoffs", "vegetation_final_handoffs", "vegetation_shadow_bands", "vegetation_near_transitions", "vegetation_transitions", "vegetation_fullframe", "vegetation_lab", "vegetation_gameplay"}:
            details["capture_retention_after"] = retain_object_captures()
            manifest.write_text(json.dumps(details, indent=2)+"\n", encoding="utf-8")
            if details["capture_retention_after"].get("pending"):
                print("Capture archival pending: gameplay/builds are active; receipts and output retained.")
        elif not log_only:
            maintain(apply=True)
    if args.test == "static_placements" and "--readiness-cache-proof-only" in command:
        details["capture_retention_after"] = retain_object_captures()
        manifest.write_text(json.dumps(details, indent=2)+"\n", encoding="utf-8")
    if args.test in {"loading_timer", "startup_resources", "render_bake", "forest_startup"}:
        try:
            details["capture_retention_after"] = retain_object_captures()
        except (OSError,ValueError) as error:
            details["capture_retention_after"] = {"pending":True,"reason":str(error),"retry":"Next admitted idle console-capture maintenance"}
        manifest.write_text(json.dumps(details, indent=2)+"\n", encoding="utf-8")
    if args.test=="render_bake_package":
        from maintain_render_bake_packages import maintain as retain_render_packages
        try:
            details['package_retention']=retain_render_packages()
        except (OSError,ValueError) as error:
            details['package_retention']={'pending':True,'reason':str(error),'retry':'Next idle source-free package check'}
        manifest.write_text(json.dumps(details,indent=2)+'\n',encoding='utf-8')
    operation = details["result"].get("development_storage", {}).get("operation")
    if operation:
        from retained_artifacts import tree_bytes
        try:
            ready = tree_bytes(folder)
        except (OSError, ValueError):
            ready = 'unmeasured'
        print(f"STORAGE reserved={operation['reserved_bytes']} report_bytes={ready} "
              f"temporary_removed={operation['removed_bytes']} pending={len(operation['pending'])} "
              f"released={operation['released']}", flush=True)
    print(("PASS " if details["result"]["passed"] else "FAIL ") + str(folder), flush=True)
    return 0 if details["result"]["passed"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
