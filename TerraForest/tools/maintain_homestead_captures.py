# SPDX-License-Identifier: 0BSD
"""Cold-retain Homestead previews and required G-input UI captures, two ready per family."""
import argparse
import json
from pathlib import Path

from development_storage import admit
from maintain_performance_artifacts import ROOT, no_game_processes, owned_lease
from retained_artifacts import Store, archive, confined, digest, retire
from storage_operations import unpinned

TERRAIN_CHECKS = {
    "generation_earthworks_startup": ("console.log", "engine.log"),
    "terrain_contact_cost": ("console.log", "engine.log"),
    "terrain_contact_runtime": ("console.log", "engine.log", "deck.jpg"),
    "terrain_contact_walk": ("console.log", "engine.log", "deck.jpg"),
    "terrain_contact_repair": ("console.log", "engine.log"),
    "terrain_contact_migration": ("console.log", "engine.log"),
}

FAMILIES = {
    "clyoan_motion": ("console.log", "engine.log", *(f"{item}_{tick}.jpg" for item in (8, 9) for tick in (32, 143, 145, 204))),
    "clyoan_saved": ("console.log", "engine.log", "idle.jpg", "aim.jpg", "fire.jpg", "reload.jpg", "third.jpg", "selection.cfg"),
    "asset_presentations": ("console.log", "engine.log", "actors.jpg", "drops.jpg", "icon8.png", "icon9.png"),
    "bake_assets": ("console.log", "engine.log"),
    "bake_weapon_action": ("console.log", "engine.log"),
    "vehicle_prototype": ("console.log", "engine.log", "result.json", "original_8.png", "compact_8.png", "original_40.png", "compact_40.png", "original_180.png", "compact_180.png"),
    "world_props": ("console.log", "engine.log", "cost.json", "parked.jpg", "closed.jpg", "moving.jpg", "open.jpg", "lid.jpg"),
    "clyoan_sources": ("console.log", "engine.log", "clyoan.jpg"),
    "zombie_alert": ("console.log", "engine.log"),
    **TERRAIN_CHECKS,
    "fixed_simulation_cost": ("console.log", "engine.log"),
    "zombie_pressure": ("console.log", "engine.log", "view_0_9.jpg", "view_0_20.jpg", "view_2_9.jpg", "view_2_20.jpg"),
    "navigation_support_cache": ("console.log", "engine.log"),
    "focus_return": ("console.log", "engine.log"),
    "loading_mouse_ownership": ("console.log", "engine.log"),
    "player_action_hover": ("console.log", "engine.log"),
    "water_equilibrium_scope": ("console.log", "engine.log"),
    "water_edit_cancellation": ("console.log", "engine.log"),
    "water_contact_volume": ("console.log", "engine.log"),
    "water_volume_scale": ("console.log", "engine.log"),
    "static_lod_cache": ("console.log", "engine.log"),
    "vehicle_horizon": ("console.log", "engine.log", "vehicle_horizon.json"),
    "model_distance": ("console.log", "engine.log", "distance.json", "distance.png"),
    "ground_cover_reuse": ("console.log", "engine.log", "cover_reference.jpg", "cover_trial.jpg"),
    "static_placements": ("console.log", "engine.log", "readiness_cache.json"),
    "forest_startup": ("console.log", "engine.log"),
    "render_bake": ("console.log", "engine.log"),
    "loading_timer": ("console.log", "engine.log"),
    "startup_resources": ("console.log", "engine.log"),
    "zombie_sleeper_runtime": ("console.log", "engine.log"),
    "walking_performance": ("vulkan_draw.bin", "performance_lab.html", "shadow_reference.jpg", "shadow_candidate.jpg", "cover_reference.jpg", "cover_candidate.jpg", "walking.frames.zlib", "material_cluster_reference.jpg", "material_cluster_candidate.jpg", "gpu_pbr_0_0.jpg", "gpu_pbr_0_1.jpg", "gpu_pbr_1_0.jpg", "gpu_pbr_1_1.jpg", "walking.json", "stacks.jsonl", "stack_request.json", "stack_ready.json", "stack_start.json", "stack_stop.json", "stack_done.json", "walking_performance.gd", "source_identity.json", "model_draw_baseline.jpg", "model_draw_candidate.jpg", "barrel_render_view.jpg", "barrel_occlusion_reference.jpg"),
    "vegetation_shadow_bands": ('baseline_6.jpg', 'baseline_30.jpg', 'baseline_near.png', 'proxy_projection.gdshaderinc', 'filtered_grass.gdshader', 'filtered_fern.gdshader', 'filtered_stone.gdshader', 'baseline_filtered_grass.gdshader', 'baseline_filtered_fern.gdshader', 'baseline_filtered_stone.gdshader', 'projection-source.json', 'projection_bounds_6.jpg', 'projection_bounds_30.jpg', 'projection_bounds_near.png', 'projection_guard_6.jpg', 'projection_guard_30.jpg', 'projection_guard_near.png', 'proxy_off_6.jpg', 'proxy_off_30.jpg', 'proxy_off_near.png', 'near_motion.frames', 'shadow_bands.json', 'vegetation_shadow_bands.gd', 'current_6.jpg', 'current_30.jpg', 'distance_off_6.jpg', 'distance_off_30.jpg', 'lod_shadow_off_6.jpg', 'lod_shadow_off_30.jpg', 'cover_shadows_off_6.jpg', 'cover_shadows_off_30.jpg', 'all_shadows_off_6.jpg', 'all_shadows_off_30.jpg', 'repeat_6.jpg', 'repeat_30.jpg', 'current_near.png', 'distance_off_near.png', 'cover_shadows_off_near.png'),
    "vegetation_final_handoffs": ("transition.frames", "handoffs.json", "handoff_analysis.json", "handoff_review.png", "grass_filtered.png", "grass_horizon.png", "fern_filtered.png", "flower_filtered.png", "stone_filtered.png", "grass_shadow.png", "fern_shadow.png", "vegetation_handoffs.gd", "vegetation_final_handoffs.gd"),
    "vegetation_handoffs": ("transition.frames", "handoffs.json", "handoff_analysis.json", "handoff_review.png", "grass_filtered.png", "grass_horizon.png", "fern_near.png", "fern_filtered.png", "bush_near.png", "flower_near.png", "stone_near.png", "twig_near.png", "woody_near.png", "bush_outer.png", "twig_outer.png", "woody_outer.png", "opaque_lod_fade.gd", "vegetation_handoffs.gd"),
    "vegetation_near_transitions": ("transition.frames", "transition.json", "source_context.png", "dither6_context.png", "tagged_context.png", "vegetation_near_transitions.gd", "transition_analysis.json", "transition_review.webp", "transition_review.png"),
    "vegetation_transitions": ("transition.frames", "transition.json", "transition_context.png", "vegetation_transitions.gd", "transition_analysis.json", "transition_review.webp", "transition_review.png"),
    "vegetation_fullframe": ("archive_recovery.json","near_difference.png","near_context.png","page_witness.png","near_fade_24.png","near_fade.mp4","interference.json","stone_corrected_24.png","stone_fade_24.png","stone_corrected.mp4","stone_fade.mp4","bounded_interpolants_24.png","bounded_interpolants.mp4","bounded_witness_24.png",'vegetation_fullframe.gd', 'vegetation_fullframe.json', 'run_vegetation_fullframe.py', 'woodland.gdshader', 'analysis.json', 'baseline.mp4', 'bounded_edge.mp4', 'baseline_0.png', 'baseline_24.png', 'bounded_edge_0.png', 'bounded_edge_24.png', 'invalid_witness_0.png', 'invalid_witness_24.png', 'no_cover_0.png', 'no_cover_24.png', 'impulses_0.png', 'impulses_24.png'),
    "vegetation_lab": ("stone_filtered.gdshader","filtered_detail.gd","filtered_stone.gdshader", "detail_speckles.gd", "stone_present.png", "stone_removed.png", "flower_present.png", "flower_removed.png", "lab.json", "lab.frames", "interference.live.json", "interference.live.pending", "context.jpg", "field.png", "field_no_grass.png", "fern_present.png", "fern_removed.png", "vegetation_lab.gd", "vegetation_lab.json", "vegetation_stability.gd", "grass_filtered.gd", "fern_filtered.gd", "filtered_fern.gd", "filtered_fern.gdshader", "woodland_mesh.gd", "woodland.gdshader", "filtered_grass.gd", "filtered_grass.gdshader", "ground_cover.gd", "interference.json", "analysis.json", "review.webp"),
    "vegetation_gameplay": ("archive_recompression.json","fullframe-parser.log","fullframe-parser.json","gameplay.mp4","gameplay_0.png","gameplay_24.png","run_vegetation_fullframe.py","motion-review.png","motion-review.jpg","filtered_detail.gd","filtered_stone.gdshader", "vegetation_gameplay.json", "vegetation_gameplay.gd", "vegetation_capture.gd", "fern_filtered.gd", "filtered_fern.gd", "filtered_fern.gdshader", "start.png", "walking.png", "end.png", "gameplay.frames", "motion.webp", "analysis.json", "interference.json"),
    "metropolis_recipe": ("map.png", "browser.png"),
    "vegetation_reconstruction": (
        'vegetation_reconstruction.json',
        'driver.gd',
        'saved_view.png',
        'motion.webp',
        'route.webp',
        'analysis.json', 'grass_filtered.gd', 'grass_filtered.gdshader',
        'filtered_grass.gd', 'filtered_grass.gdshader',
        'source_enabled.png', 'baseline_route.frames', 'filtered_route.frames',
        'surface_before.png', 'surface_after.png',
        'surface_before.jpg', 'surface_after.jpg',
        'near_baseline.png', 'near_filtered.png',
        'filtered_still.png', 'filtered_end.png', 'filtered.frames',
        'early_opaque_still.png', 'early_opaque_end.png', 'early_opaque.frames',
        'attribution_baseline.png',
        'attribution_no_specular.png',
        'attribution_no_backlight.png',
        'attribution_no_white_flowers.png',
        'attribution_no_colored_flowers.png',
        'attribution_no_stones.png',
        'attribution_no_grass.png',
        'attribution_no_cover.png',
        'attribution_no_texture.png',
        'attribution_no_ferns.png', 'attribution_no_bushes.png', 'attribution_no_twigs.png',
        'attribution_no_opaque_grass.png', 'attribution_no_filtered_grass.png',
        'baseline_still.png',
        'baseline_end.png',
        'baseline.frames',
        'taa_msaa_still.png',
        'taa_msaa_end.png',
        'taa_msaa.frames',
        'taa_only_still.png',
        'taa_only_end.png',
        'taa_only.frames',
    ),
    "vegetation_causes": (
        'vegetation_causes.json', 'driver.gd', 'world_lod_tags.png',
        'world_far_lod_moderate.png', 'world_far_lod_moderate_end.png', 'world_far_lod_early.png',
        'world_far_lod_early_end.png', 'world_baseline.jpg', 'mask_low_0_0.png',
        'mask_low_0_15.png', 'mask_low_1_0.png', 'mask_low_1_15.png',
        'mask_low_3_0.png', 'mask_low_3_15.png', 'mask_near_0_0.png',
        'mask_near_0_15.png', 'mask_near_1_0.png', 'mask_near_1_15.png',
        'mask_near_3_0.png', 'mask_near_3_15.png', 'mask_eight_0_0.png',
        'mask_eight_0_15.png', 'mask_eight_1_0.png', 'mask_eight_1_15.png',
        'mask_eight_3_0.png', 'mask_eight_3_15.png', 'mask_three_0_0.png',
        'mask_three_0_15.png', 'mask_three_1_0.png', 'mask_three_1_15.png',
        'mask_three_3_0.png', 'mask_three_3_15.png', 'world_baseline_end.png',
        'world_no_grass.png', 'world_no_grass_end.png', 'world_no_fade.png',
        'world_no_fade_end.png', 'world_no_texture.png', 'world_no_texture_end.png',
        'world_no_shadow_reception.png', 'world_no_shadow_reception_end.png', 'world_flat_grass.png',
        'world_flat_grass_end.png', 'world_full_detail.png', 'world_full_detail_end.png',
    ),
    "grand_buildings": ("courtyard_flats.bin", "grand_cathedral.bin", "street_tower.bin", "grand_buildings.json", "cathedral_sleepers.bin",
                        "courtyard_flats_exterior.png", "courtyard_flats_interior.png", "courtyard_flats_plan.png",
                        "grand_cathedral_exterior.png", "grand_cathedral_interior.png", "grand_cathedral_basement.png",
                        "street_tower_exterior.png", "street_tower_interior.png", "street_tower_plan.png"),
    "vegetation_stability": ("vegetation_stability.json", "synthetic_before.frames", "synthetic_after.frames",
                             "world_before.frames", "world_after.frames", "synthetic_motion.webp", "world_motion.webp",
                             "synthetic_before.jpg", "synthetic_after.jpg", "world_before.jpg", "world_after.jpg",
                             "trial_shader.gdshader", "driver.gd"),
    "vegetation_shading": ("vegetation_shading.json", "baseline.png", "corrected.png", "baseline_repeat.png",
                           "motion_0_before.png", "motion_0_after.png", "motion_1_before.png", "motion_1_after.png",
                           "motion_2_before.png", "motion_2_after.png"),
    "startup_loading": ("ready.png", "result.json"),
    "full_launch": ("first_ui.png", "first_ui.json"),
    "world_browser_responsiveness": ("first_ui.png", "first_ui.json"),
    "server_directory": ("console.log", "engine.log", "servers.jpg"),
    "build_stamp": ("console.log", "engine.log", "build_stamp.png"),
    "player_navigation": ("console.log", "engine.log", "quit.jpg"),
    "world_destinations_scene": ("console.log", "engine.log", "world_destination_guide.png", "world_destinations_menu.png"),
    "item_presentation": ("console.log", "engine.log", "hands.jpg", "drops.jpg"),
    "item_hold_integration": ("console.log", "engine.log"),
    "play_spikes": ("console.log", "engine.log", "frames.bin", "stages.jsonl", "capture.json", "done.json"),
    "player_survival_ui": ("console.log", "engine.log", "offer.jpg"),
    "hud_packages": ("console.log", "engine.log", "classic.jpg", "survival.jpg", "preferences/preferences.json",
                     "preferences/installation.lock", "addons/.tf_installation.lock"),
    "homestead_pack": ("homestead_01.png",),
    "homestead_02_pack": ("homestead_02.png",),
    "homestead_03_pack": ("homestead_03.png",),
    "homestead_04_pack": ("homestead_04.png",),
    "homestead_05_pack": ("homestead_05.png",),
    "homestead_06_pack": ("homestead_06.png",),
    "homestead_07_pack": ("homestead_07.png",),
    "homestead_08_pack": ("homestead_08.png",),
    "homestead_09_pack": ("homestead_09.png",),
    "homestead_10_pack": ("homestead_10.png",),
    "outdoor_01_pack": ("outdoor_01.png",),
    "homestead_mansion": ("mansion_exterior.png", "mansion_plan.png", "mansion_salon.png", "mansion_dining.png", "mansion_bedroom.png", "mansion_workshop.png"),
    "homestead_generated_world": ("arrival.png", "house_interior.png", "cottage_interior.png", "outdoor_yard.png", "inspection.json"),
    "house_population_world": ("outdoors.png", "outdoor_publication.json"),
    "house_furnishings": ("cottage.png", "house.png", "apartments.png", "furnishings.bin", "house_furnishings.json"),
    "object_system_world": ("object_names.png", "outdoor_storage.png", "object_density.png", "object_state.bin", "object_performance.json"),
    "object_rendering_world": ("names_on_out.png", "names_on_return.png", "object_rendering.json"),
    "model_horizon": ("fixture.trw", "result.json"),
    "object_pack_render_mesh": ("pack_render_mesh.gd", "source_materials.png", "combined_materials.png", "lod_source.png", "lod_render.png", "render_mesh.json"),
    "zombie_render_mesh": ("zombie_source.png", "zombie_combined.png", "zombie_render_mesh.json"),
    "drop_key_standard": ("backpack.png", "player_settings.png"),
    "developer_vehicle_spawn": ("spawn_catalog.jpg", "spawn_pack.jpg", "bag_catalog.jpg", "shapes_catalog.jpg", "bag_middle.jpg", "bag_bottom.jpg", "shapes_bottom.jpg", "spawn_bottom.jpg", "nearby_vehicle.png", "failure.png"),
}


PLAYER_LOGS = {
    name: ("console.log", "engine.log") for name in (
        "package_lifecycle",
        "shutdown_save_ordering", "async_save_barriers",
        "player_survival", "trade_scrap",
        "toolbelt_cycle", "coop_controls", "coop_inventory", "coop_gathering", "coop_construction",
        "coop_world_catchup", "coop_world_catchup_stream", "coop_world_replay",
        "player_replication", "player_prediction", "player_resync", "player_presentation", "player_notices",
        "carried_objects", "universal_item_drop", "physical_item_drops", "drop_key_standard",
        "game_session_controls", "game_session_transport",
        "world_collision_clock",
        "player_view_compare", "player_feel_trial", "player_view_selection", "character_calibration", "humanoid_rig",
        "coal_mine", "expedition_plan",
        "trader_road_journey", "trader_ride_state",
    )
}
PLAYER_LOGS["game_session_controls"] += ("server_hud.jpg",)
IMPACT_MEDIA = {"--civilian-poses": "poses.jpg", "--civilian-lab-film": "lab.mp4",
                "--civilian-arc-film": "swings.mp4", "--civilian-arc-tools": "rack.mp4",
                "--civilian-arc-sheet": "swings.jpg", "--civilian-arc-grip": "axe-grip.jpg",
                "--civilian-haft-film": "haft.mp4", "--civilian-haft-sheet": "haft.jpg",
                "--civilian-haft-grip": "hands-haft.jpg",
                "--civilian-flow-film": "handling-flow.mp4", "--civilian-flow-sheet": "handling-flow.jpg",
                "--civilian-drive-sheet": "pick-drive.jpg",
                "--civilian-surfaces-sheet": "surfaces.jpg",
                "--civilian-surfaces-repeat-sheet": "repeat.jpg",
                "--civilian-surfaces-crouch-sheet": "crouch-tools.jpg",
                "--civilian-surfaces-crouch-view": "crouch-look-down.jpg",
                "--civilian-surfaces-crouch-poses-pick": "crouch-pickaxe.jpg",
                "--civilian-surfaces-crouch-poses-axe": "crouch-axe.jpg",
                "--civilian-surfaces-crouch-poses-film": "crouch-poses.mp4",
                "--civilian-surfaces-axe-framing": "axe-lift.jpg",
                "--civilian-surfaces-axe-sheet": "axe-views.jpg",
                "--civilian-surfaces-axe-grip": "axe-grip.jpg",
                "--civilian-surfaces-axe-film": "axe-views.mp4",
                "--civilian-surfaces-hands-sheet": "hand-poses.jpg",
                "--civilian-surfaces-body-sheet": "pick-views.jpg",
                "--civilian-surfaces-body-depth-sheet": "pick-views.jpg",
                "--civilian-surfaces-body-film": "pick-views.mp4",
                "--civilian-pick-film": "pickaxe.mp4", "--civilian-pick-sheet": "pickaxe.jpg",
                "--civilian-pick-grip": "pick-grip.jpg", "--civilian-melee-sheet": "melee.jpg",
                "--civilian-handling-film": "handling.mp4", "--civilian-handling-sheet": "handling.jpg",
                "--civilian-handling-hands": "hands.jpg",
                "--civilian-handling-contact": "contact.mp4",
                "--civilian-hatchet-film": "hatchet.mp4", "--civilian-hatchet-sheet": "hatchet.jpg",
                "--civilian-hatchet-grip": "grip.jpg",
                "--civilian-hatchet-contact": "hatchet-contact.mp4",
                "--civilian-hatchet-detail": "hatchet-detail.mp4",
                "--civilian-turn-film": "turns.mp4",
                "--civilian-weight-film": "weight.mp4",
                "--civilian-weight-posture-sheet": "posture.jpg",
                "--civilian-weight-posture-pair": "stance.jpg",
                "--civilian-limb-film": "crawl.mp4", "--civilian-limb-sheet": "crawl.jpg",
                "--civilian-force-film": "impacts.mp4", "--civilian-force-sheet": "impacts.jpg",
                "--civilian-drag-hits": "drag-hits.mp4",
                "--civilian-limp-hits": "limp-hits.mp4"}
VOICE_MEDIA = ("zombie-a.mp4", "zombie-a.wav", "zombie-a.mp3")
PLAYER_LOGS["infected_civilian"] = PLAYER_LOGS["humanoid_rig"] + VOICE_MEDIA + (
    "civilian.jpg", "drag.mp4", "encounter.mp4", "chase.jpg", *IMPACT_MEDIA.values())
PLAYER_LOGS["player_view_selection"] += ("view-test.cfg",)
PLAYER_LOGS["player_view_compare"] += ("original.jpg", "calibrated.jpg", "player.jpg")
PLAYER_LOGS["character_calibration"] += ("stairs.jpg", "ladder.jpg", "pool.jpg", "rack.jpg", "h01-t-pose.jpg",
                                          "survivor-t-pose.jpg", "hands.jpg", "look-down.jpg", "third.jpg",
                                          "survivor-eyes.webp")


def gait_frame_check(command):
    if command.count("--") != 1 or command.count("--script") != 1 or command.count("--temporary") != 1:
        return False
    engine = command[:command.index("--")]
    options = command[command.index("--")+1:]
    script = "res://tests/zombie_alert.gd"
    return ("--temporary" in options and "--isolated-render" in options
            and "--gait-frame-digests" in options and "--headless" not in engine
            and not any(str(arg).startswith("--review-output") for arg in options)
            and [arg for arg in command if str(arg).endswith(".gd")] == [script]
            and "--script" in engine and script in engine
            and engine.index(script) == engine.index("--script") + 1)


def fixed_simulation_check(command):
    """Only the fixed, temporary replay reads the saved input into memory."""
    script = "res://tests/fixed_simulation_cost.gd"
    return ({"--headless", "--temporary", "--fixed-fps", "--fixed-simulation",
             "--lab-exclusive-runtime", "--lab-runtime-watch"}.issubset(command)
            and "--isolated-render" not in command and command.count("--script") == 1
            and [arg for arg in command if str(arg).endswith(".gd")] == [script]
            and command.index(script) == command.index("--script") + 1)


def vehicle_view_check(command):
    """Only direct, isolated checks writing to their own evidence folder."""
    engine = command[:command.index("--")] if "--" in command else command
    folders = [arg.split("=", 1)[1] for arg in command if arg.startswith("--check-evidence-dir=")]
    outputs = [arg.split("=", 1)[1] for arg in command if arg.startswith("--view-output=")]
    if (len(folders) != 1 or not folders[0] or outputs and outputs != folders
            or command.count("--temporary") != 1 or command.count("--isolated-render") != 1
            or "--headless" in command or command.count("--script") != 1 or "--script" not in engine):
        return False
    scripts = [arg for arg in command if str(arg).endswith(".gd")]
    return (len(scripts) == 1 and scripts[0] in {"res://tests/model_distance.gd", "res://tests/vehicle_horizon.gd"}
            and scripts[0] in engine and engine.index(scripts[0]) == engine.index("--script") + 1)


def single_check(command, result, script):
    # Extra payloads belong to one temporary check and one recorded mode.
    # Paths after Godot's separator can name a fixture's base script.
    engine = command[:command.index("--")] if "--" in command else command
    rendered = "--isolated-render" in command
    return (engine.count("--script") == command.count("--script") == command.count("--temporary") == 1
            and [arg for arg in engine if arg.endswith(".gd")] == [script]
            and command.count("--headless") + command.count("--isolated-render") == 1
            and sum(arg.startswith("--check-evidence-dir=") for arg in command) == 1
            and result.get("private_desktop") is True
            and result.get("isolated_render") is rendered)


def candidates(root=ROOT, keep_ready=2, player_logs=False, only_family=None, *, successful_only=False):
    families = PLAYER_LOGS if player_logs else FAMILIES
    if only_family is not None:
        families = {only_family: families[only_family]}
    ready = {family: [] for family in families}
    for receipt in sorted((root / "reports/checks").glob("*/run.json")):
        try:
            run = json.loads(receipt.read_text(encoding="utf-8"))
        except FileNotFoundError:
            # A completed check can archive its private directory after the
            # scan. Without its receipt this pass cannot claim any of it.
            continue
        command = run.get("command", [])
        if successful_only and (run.get('result', {}).get('passed') is not True
                                or run['result'].get('exit_code') != 0):
            continue
        if run.get("result", {}).get("exit_code") is None or "--script" not in command or "--temporary" not in command:
            continue
        index = command.index("--script") + 1
        if index >= len(command):
            continue
        script = command[index]
        family = Path(script).stem
        if family not in families or script != "res://tests/" + family + ".gd":
            continue
        if family in {"world_props", "vehicle_prototype", "clyoan_sources", "clyoan_saved", "clyoan_motion", "asset_presentations", "bake_assets", "bake_weapon_action"} and not single_check(command, run["result"], script):
            continue
        if family == "zombie_alert" and not (gait_frame_check(command) and single_check(command, run["result"], script)):
            continue
        if family == "player_action_hover" and not ("--no-captures" in command and single_check(command, run["result"], script)):
            continue
        if family == "fixed_simulation_cost" and not fixed_simulation_check(command):
            continue
        if family in {"navigation_support_cache", "zombie_pressure", "fixed_simulation_cost"}:
            # One protected run owns one script, one mode and one evidence directory.
            if (command.count("--script") != 1
                    or [arg for arg in command if arg.endswith(".gd")] != [script]
                    or command.count("--headless") + command.count("--isolated-render") != 1
                    or sum(arg.startswith("--check-evidence-dir=") for arg in command) != 1):
                continue
        if family == "navigation_support_cache" and not {"--headless", "--support-lab"}.issubset(command):
            continue
        if family == "zombie_pressure":
            headless_view = ({"--headless", "--crowd-steps"}.issubset(command)
                             and any(k in command for k in ("--view-batch-lab", "--spacing-lab", "--intent-lab")))
            rendered_view = {"--isolated-render", "--crowd-fps", "--view-batch-images"}.issubset(command)
            if not (headless_view or rendered_view):
                continue
        if family == "water_equilibrium_scope" and "--wide-capacity" not in command:
            continue
        if family == "static_lod_cache" and not {"--ordered-admission", "--isolated-render"}.issubset(command):
            continue
        if family in {"model_distance", "vehicle_horizon"} and not (vehicle_view_check(command) and single_check(command, run["result"], script)):
            continue
        if family == "ground_cover_reuse" and not {"--cover-fidelity", "--isolated-render"}.issubset(command):
            continue
        if family in {"water_edit_cancellation", "water_contact_volume", "water_volume_scale"} and "--water-log-only" not in command:
            continue
        if player_logs:
            if family == "infected_civilian" and (not single_check(command, run["result"], script)
                                                  or "--isolated-render" not in command):
                continue
            if family in {"player_view_compare", "player_view_selection", "character_calibration", "player_feel_trial", "humanoid_rig"}:
                if not single_check(command, run["result"], script):
                    continue
            if family == "drop_key_standard" and "--no-captures" not in command:
                continue
            isolated_controls = family in {"game_session_controls", "player_view_compare", "humanoid_rig", "infected_civilian"} and "--isolated-render" in command
            if family == "character_calibration" and {"--isolated-render", "--yard-review"}.issubset(command):
                isolated_controls = True
            if not isolated_controls and family not in ("toolbelt_cycle", "drop_key_standard") and "--headless" not in command:
                continue
        if family == "static_placements" and "--readiness-cache-proof-only" not in command:
            continue  # Only the bounded in-memory coverage proof owns this lifecycle.
        if family == "player_navigation" and "--quit-feedback" not in command:
            continue  # Regular navigation captures have their own evidence directory.
        if family == "zombie_sleeper_runtime" and "--admission-cost-only" not in command:
            continue  # Only the bounded in-memory admission probe owns this lifecycle.
        folder = confined(receipt.parent, root / "reports/checks")
        if "--check-evidence-dir=" + str(folder) not in command:
            continue
        if any((folder / pin).exists() for pin in (".retain", "RETAIN_READY", "homestead.archive.json")):
            continue
        members = tuple(name for name in families[family] if (folder / name).is_file())
        if family in {"clyoan_sources", "clyoan_saved", "clyoan_motion", "asset_presentations"} and "--isolated-render" not in command:
            members = tuple(name for name in members if name.endswith(".log"))
        if family == "infected_civilian" and "--civilian-preview" not in command:
            members = tuple(name for name in members if name != "civilian.jpg")
        if family == "infected_civilian" and "--civilian-motion" not in command:
            members = tuple(name for name in members if name != "drag.mp4")
        if family == "infected_civilian" and "--civilian-encounter" not in command:
            members = tuple(name for name in members if name != "encounter.mp4")
        if family == "infected_civilian" and "--civilian-chase" not in command:
            members = tuple(name for name in members if name != "chase.jpg")
        if family == "infected_civilian":
            if "--civilian-voice-film" not in command:
                members = tuple(name for name in members if name not in VOICE_MEDIA)
            members = tuple(name for name in members if all(
                name != filename or flag in command for flag, filename in IMPACT_MEDIA.items()))
        if family == "character_calibration":
            previews = ("ladder.jpg", "pool.jpg", "rack.jpg") if "--abilities" in command else ("stairs.jpg",)
            if "--t-pose" in command:
                previews = ("survivor-t-pose.jpg",) if "--survivor" in command else ("h01-t-pose.jpg",)
                if {"--survivor", "--eye-motion"}.issubset(command) and not {"--eyes", "--full-face"}.issubset(command):
                    previews = ("survivor-eyes.webp",)
            elif "--survivor" in command and "--abilities" not in command:
                previews = ("hands.jpg", "look-down.jpg", "third.jpg")
            if not {"--yard-review", "--isolated-render"}.issubset(command):
                previews = ()
            members = tuple(name for name in members if not name.endswith((".jpg", ".webp")) or name in previews)
        if family == "player_view_compare" and not {"--view-review", "--isolated-render"}.issubset(command):
            members = tuple(name for name in members if not name.endswith(".jpg"))
        if family == "model_distance" and "--inspect-distance" not in command:
            members = tuple(name for name in members if name != "distance.png")
        if family in TERRAIN_CHECKS:
            if not single_check(command, run["result"], script):
                continue
            review = ((family == "terrain_contact_runtime" and "--boundary-review" in command)
                      or (family == "terrain_contact_walk" and "--saved-floor-review" in command))
            if not review or "--isolated-render" not in command:
                members = tuple(name for name in members if name != "deck.jpg")
        if family == "walking_performance" and "vulkan_draw.bin" in members:
            if "--lab-vulkan-draw" not in command:
                members = tuple(name for name in members if name != "vulkan_draw.bin")
            elif (not single_check(command, run["result"], script) or "--isolated-render" not in command
                  or not isinstance(run.get("vulkan_draw"), dict)
                  or run["vulkan_draw"].get("trace_sha256") != digest(confined(folder / "vulkan_draw.bin", folder))):
                continue  # Preserve the whole draw if its trace cannot be verified.
        if family == "zombie_pressure" and not rendered_view:
            members = tuple(name for name in members if name.endswith(".log"))
        if family == "game_session_controls" and "--hud-preview" not in command:
            members = tuple(name for name in members if name != "server_hud.jpg")
        if family == "world_browser_responsiveness" and "--measure-quit" in command:
            members = tuple(name for name in ("console.log", "engine.log") if (folder / name).is_file())
        if family == "server_directory" and "--server-preview" not in command:
            members = tuple(name for name in members if name != "servers.jpg")
        if family == "build_stamp" and "--headless" in command:
            members = tuple(name for name in members if name != "build_stamp.png")
        if family == "hud_packages" and "--isolated-render" not in command:
            members = tuple(name for name in members if not name.endswith(".jpg"))
        if family == "item_presentation" and "--isolated-render" not in command:
            members = tuple(name for name in members if not name.endswith(".jpg"))
        if family == "player_survival_ui" and "--isolated-render" not in command:
            members = tuple(name for name in members if name != "offer.jpg")
        if members:
            ready[family].append((folder, members))
    if player_logs or only_family is not None:
        return [entry for entries in ready.values() for entry in entries[:-keep_ready]]
    for receipt in sorted((root / "reports/startup_optimization").glob("loading_*/run.json"), key=lambda p: p.parent.name.rsplit("_", 1)[-1]):
        run = json.loads(receipt.read_text(encoding="utf-8"))
        command = run.get("command", [])
        folder = confined(receipt.parent, root / "reports/startup_optimization")
        if successful_only and (run.get('result', {}).get('passed') is not True
                                or run['result'].get('exit_code') != 0):
            continue
        if (run.get("result", {}).get("exit_code") is None or
                "res://tests/startup_benchmark.gd" not in command or
                "--benchmark-output=" + str(folder) not in command or
                "--benchmark-profile" not in command or
                any(flag in command for flag in ("--benchmark-generate", "--benchmark-normal-load"))):
            continue
        if any((folder / pin).exists() for pin in (".retain", "RETAIN_READY", "homestead.archive.json")):
            continue
        members = tuple(name for name in FAMILIES["startup_loading"] if (folder / name).is_file())
        if members:ready["startup_loading"].append((folder, members))
    return [entry for entries in ready.values() for entry in entries[:-keep_ready]]


def maintain(apply=False, root=ROOT, keep_ready=2, player_logs=False, only_family=None):
    if keep_ready not in (1, 2):
        raise ValueError("Keep one or two ready captures per family")
    selected = candidates(root, keep_ready, player_logs, only_family)
    result = dict(keep_ready=keep_ready, candidates=[str(folder) for folder, _ in selected], reclaimed_bytes=0, manifests=[])
    if not apply or not selected:
        return result
    # These scoped receipts have short filenames and one reference
    # per MiB chunk. The verified store charges the chunks separately.
    planned = 1024 * 1024
    if player_logs or only_family in TERRAIN_CHECKS or only_family in {"build_stamp", "hud_packages", "player_survival_ui"}:
        planned = sum(8192 + sum(512 * ((folder / name).stat().st_size // 2**20 + 1)
                                  for name in members) for folder, members in selected)
    admit(root, report_bytes=planned, world_bytes=0)
    no_game_processes()
    with owned_lease(root / "reports/retained_artifacts/writer", root):
        store = Store(root / "reports/retained_artifacts/chunks")
        sizes = [confined(folder/name, root).stat().st_size for folder, members in selected for name in members]
        with store.batch(sizes, len(selected)):
            for folder, members in selected:
                no_game_processes()
                if not unpinned(folder, root):
                    continue
                kind = "completed-player-check-logs" if player_logs else "completed-object-check-captures"
                record = archive(folder, list(members), folder / "homestead.archive.json", store,
                                 dict(kind=kind, run_sha256=digest(folder / "run.json")))
                if not unpinned(folder, root):
                    raise ValueError('Newly pinned capture retained')
                result["reclaimed_bytes"] += retire(record, store, folder)
                result["manifests"].append(str(folder / "homestead.archive.json"))
    return result


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--apply", action="store_true")
    parser.add_argument("--player-logs", action="store_true", help="Only completed log-only player checks")
    parser.add_argument("--keep-ready", type=int, choices=(1, 2), default=2)
    args = parser.parse_args()
    print(json.dumps(maintain(args.apply, keep_ready=args.keep_ready, player_logs=args.player_logs), indent=2))
