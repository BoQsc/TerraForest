# SPDX-License-Identifier: 0BSD
"""Check receipt ownership and pin boundaries without retiring real evidence."""
import hashlib
import json
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

from maintain_homestead_captures import FAMILIES, PLAYER_LOGS, candidates, maintain


class PreviewOwnership(unittest.TestCase):
    def test_only_isolated_clyoan_check_owns_the_sheet(self):
        family = "clyoan_sources"
        headless = self.recorded_check(0, family, "--headless")
        rendered = self.recorded_check(1, family, "--isolated-render")
        self.recorded_check(2, family, "--isolated-render", "--script", "extra.gd")
        self.recorded_check(3, family, "--headless").joinpath(".retain").touch()
        self.recorded_check(4, family, "--headless")
        self.recorded_check(5, family, "--isolated-render")
        self.assertEqual(candidates(self.root, only_family=family),
                         [(headless, ("console.log", "engine.log")), (rendered, FAMILIES[family])])

    def test_publisher_captures_need_an_isolated_single_check(self):
        family = "asset_presentations"
        rendered = self.recorded_check(0, family, "--isolated-render")
        headless = self.recorded_check(1, family, "--headless")
        self.recorded_check(2, family, "--isolated-render", "--script", "extra.gd")
        self.recorded_check(3, family, "--isolated-render").joinpath("RETAIN_READY").touch()
        self.recorded_check(4, family, "--isolated-render")
        self.recorded_check(5, family, "--isolated-render")
        self.assertEqual(candidates(self.root, only_family=family),
                         [(rendered, FAMILIES[family]), (headless, ("console.log", "engine.log"))])

    def test_motion_review_only_owns_fixed_frames(self):
        family = "clyoan_motion"
        rendered = self.recorded_check(0, family, "--isolated-render", "--measure")
        rendered.joinpath("other.jpg").write_bytes(b"unrelated")
        self.recorded_check(1, family, "--isolated-render", "--script", "extra.gd")
        self.recorded_check(2, family, "--isolated-render")
        self.recorded_check(3, family, "--isolated-render")
        self.assertEqual(candidates(self.root, only_family=family), [(rendered, FAMILIES[family])])
        self.assertEqual(len([s for s in FAMILIES[family] if s.endswith(".jpg")]), 8)

    def test_only_yard_reviews_own_stair_image(self):
        family = "character_calibration"
        with patch.dict(FAMILIES, {family: PLAYER_LOGS[family]}):
            preview = self.recorded_check(0, family, "--isolated-render", "--yard-review")
            timing = self.recorded_check(1, family, "--headless")
            self.recorded_check(2, family, "--isolated-render", "--yard-review", "--script", "extra.gd")
            trial = self.recorded_check(3, family, "--isolated-render", "--yard-review", "--abilities")
            portrait = self.recorded_check(4, family, "--isolated-render", "--yard-review", "--t-pose")
            model = self.recorded_check(5, family, "--isolated-render", "--yard-review", "--survivor")
            human = self.recorded_check(6, family, "--isolated-render", "--yard-review", "--survivor", "--t-pose")
            eyes = self.recorded_check(7, family, "--isolated-render", "--yard-review", "--survivor", "--t-pose", "--eye-motion")
            blinks = self.recorded_check(8, family, "--isolated-render", "--yard-review", "--survivor",
                                         "--t-pose", "--eye-motion", "--full-face", "--eyes")
            self.recorded_check(9, family, "--headless")
            self.recorded_check(10, family, "--headless")
        self.assertEqual(candidates(self.root, player_logs=True, only_family=family),
                         [(preview, ("console.log", "engine.log", "stairs.jpg")),
                          (timing, ("console.log", "engine.log")),
                          (trial, ("console.log", "engine.log", "ladder.jpg", "pool.jpg", "rack.jpg")),
                          (portrait, ("console.log", "engine.log", "h01-t-pose.jpg")),
                          (model, ("console.log", "engine.log", "hands.jpg", "look-down.jpg", "third.jpg")),
                          (human, ("console.log", "engine.log", "survivor-t-pose.jpg")),
                          (eyes, ("console.log", "engine.log", "survivor-eyes.webp")),
                          (blinks, ("console.log", "engine.log", "survivor-t-pose.jpg"))])

    def test_only_isolated_view_reviews_own_previews(self):
        family = "player_view_compare"
        with patch.dict(FAMILIES, {family: PLAYER_LOGS[family]}):
            preview = self.recorded_check(0, family, "--isolated-render", "--view-review")
            timing = self.recorded_check(1, family, "--isolated-render")
            self.recorded_check(2, family, "--isolated-render", "--view-review", "--script", "extra.gd")
            self.recorded_check(3, family, "--headless")
            self.recorded_check(4, family, "--isolated-render")
        self.assertEqual(candidates(self.root, player_logs=True, only_family=family),
                         [(preview, PLAYER_LOGS[family]), (timing, ("console.log", "engine.log"))])

    def test_disappearing_receipt_cannot_claim_files_or_block_other_checks(self):
        family = "terrain_contact_runtime"
        folders = [self.recorded_check(n, family, "--headless") for n in range(4)]
        receipts = [folder / "run.json" for folder in folders]
        receipts[0].unlink()
        with patch.object(Path, "glob", return_value=iter(receipts)):
            self.assertEqual([(folders[1], ("console.log", "engine.log"))],
                             candidates(self.root, only_family=family))
        self.assertTrue((folders[0] / "console.log").is_file())
        receipts[0].write_text("{", encoding="utf-8")
        with self.assertRaises(json.JSONDecodeError):
            candidates(self.root, only_family=family)

    def test_scoped_contact_archive_reserves_each_receipt_before_writing(self):
        family = "terrain_contact_runtime"
        folders = [self.recorded_check(n, family, "--headless") for n in range(4)]
        (folders[0] / "engine.log").write_bytes(b"x" * 2**20)
        with patch("maintain_homestead_captures.admit", side_effect=OSError("stop")) as gate:
            with self.assertRaisesRegex(OSError, "stop"):
                maintain(apply=True, root=self.root, only_family=family)
        gate.assert_called_once_with(self.root, report_bytes=2 * 8192 + 5 * 512, world_bytes=0)
        self.assertTrue(all((folder / "console.log").is_file() for folder in folders))
        self.assertFalse(any((folder / "homestead.archive.json").exists() for folder in folders))

    def test_only_the_fixed_headless_replay_owns_its_completed_logs(self):
        family = "fixed_simulation_cost"
        flags = ["--headless", "--fixed-fps", "60", "--fixed-simulation",
                 "--lab-exclusive-runtime", "--lab-runtime-watch"]
        folders = []
        for i in range(9):
            folder = self.preview(i, family, exit_code=None if i == 8 else 0)
            path = folder / "run.json"
            run = json.loads(path.read_text())
            run["command"] += flags
            if i < 3:
                run["command"].remove(("--temporary", "--fixed-simulation", "--headless")[i])
            if i == 3:
                run["command"].append("other.gd")
            path.write_text(json.dumps(run))
            folders.append(folder)
        (folders[4] / ".retain").touch()
        (folders[5] / "other.log").touch()
        self.assertEqual([(folders[5], ("console.log", "engine.log"))],
                         candidates(self.root, only_family=family))

    def test_ambiguous_diagnostic_receipts_never_claim_files(self):
        for family, flags in (
            ("zombie_pressure", ["--crowd-fps", "--isolated-render", "--view-batch-images"]),
            ("navigation_support_cache", ["--headless", "--support-lab"]),
        ):
            for index, extra in enumerate((
                ["--script", "res://tests/other.gd"],
                ["--check-evidence-dir=elsewhere"],
                ["--headless" if "--isolated-render" in flags else "--isolated-render"],
                [], [],  # Two valid newer receipts fill the ready slots.
            )):
                folder = self.preview(10 * len(flags) + index, family)
                path = folder / 'run.json'
                run = json.loads(path.read_text())
                run["command"] += flags + extra
                path.write_text(json.dumps(run))
            self.assertEqual([], candidates(self.root, only_family=family))

    def test_only_isolated_view_images_are_owned(self):
        flags = ['--isolated-render', '--crowd-fps', '--view-batch-images']
        folders = []
        for i in range(6):
            folder = self.preview(i, 'zombie_pressure', exit_code=int(i==3))
            receipt = folder / 'run.json'
            run = json.loads(receipt.read_text())
            run['command'] += [flag for j, flag in enumerate(flags) if j != i]
            receipt.write_text(json.dumps(run))
            folders.append(folder)
        self.assertEqual([(folders[3], FAMILIES['zombie_pressure'])],
                         candidates(self.root, only_family='zombie_pressure'))

    def test_only_completed_opt_in_headless_view_logs(self):
        self.headless_replay('--view-batch-lab')

    def test_only_completed_opt_in_headless_spacing_logs(self):
        self.headless_replay('--spacing-lab')

    def test_only_completed_opt_in_headless_intent_logs(self):
        self.headless_replay('--intent-lab')

    def test_only_completed_opt_in_support_logs(self):
        family = 'navigation_support_cache'
        folders = []
        for i in range(7):
            folder = self.preview(i, family, exit_code=None if i == 6 else 0)
            path = folder / 'run.json'
            run = json.loads(path.read_text())
            run['command'] += [flag for j, flag in enumerate(('--headless', '--support-lab')) if i != j]
            path.write_text(json.dumps(run))
            folders.append(folder)
        (folders[2] / '.retain').touch()
        self.assertEqual([(folders[3], ('console.log', 'engine.log'))],
                         candidates(self.root, only_family=family))

    def headless_replay(self, flag):
        folders = []
        flags = ['--headless', '--crowd-steps', flag]
        for i in range(8):
            folder = self.preview(i, 'zombie_pressure', exit_code=None if i == 7 else 0)
            path = folder / 'run.json'
            run = json.loads(path.read_text())
            run['command'] += [flag for j, flag in enumerate(flags) if j != i]
            path.write_text(json.dumps(run))
            folders.append(folder)
        (folders[3]/'RETAIN_READY').touch()
        self.assertEqual([(folders[4], ('console.log','engine.log'))],
                         candidates(self.root, only_family='zombie_pressure'))

    def test_mouse_checks_rotate_completed_logs_by_family(self):
        for i, family in enumerate(("loading_mouse_ownership", "focus_return")):
            folders = [self.preview(i*10+n, family) for n in range(4)]
            (folders[0] / "RETAIN_READY").touch()
            self.preview(i*10+4, family, exit_code=None)
            self.assertEqual([(folders[1], ("console.log", "engine.log"))],
                             candidates(self.root, only_family=family))

    def test_only_isolated_ordered_cover_captures(self):
        self.check_cover_rotation('static_lod_cache', '--ordered-admission')

    def test_only_isolated_cover_fidelity_captures(self):
        self.check_cover_rotation('ground_cover_reuse', '--cover-fidelity')

    def check_cover_rotation(self, family, flag):
        folders = []
        for n in range(7):
            folder = self.preview(n, family, exit_code=None if n == 6 else int(n == 3))
            receipt = folder / 'run.json'
            run = json.loads(receipt.read_text())
            if n != 0:
                run['command'].append('--isolated-render')
            if n != 1:
                run['command'].append(flag)
            receipt.write_text(json.dumps(run))
            folders.append(folder)
        (folders[2] / '.retain').touch()
        files = ('console.log', 'engine.log')
        if family == 'ground_cover_reuse':
            files += ('cover_reference.jpg', 'cover_trial.jpg')
            for name in files[2:]:
                (folders[3]/name).write_bytes(b'owned')
        self.assertEqual([(folders[3], files)],
                         candidates(self.root, only_family=family))

    def test_only_dedicated_water_logs_are_candidates(self):
        names = ('water_equilibrium_scope', 'water_edit_cancellation', 'water_contact_volume', 'water_volume_scale')
        for i, family in enumerate(names):
            self.preview(10*i, family)
            for n in range(1, 5):
                folder = self.preview(10*i+n, family)
                receipt = folder / 'run.json'
                run = json.loads(receipt.read_text())
                run['command'].append('--wide-capacity' if i == 0 else '--water-log-only')
                receipt.write_text(json.dumps(run))
                if n == 1:
                    (folder / '.retain').touch()
            expected = self.root / 'reports/checks' / f'{10*i+2:03}'
            self.assertEqual([(expected, ('console.log', 'engine.log'))],
                             candidates(self.root, only_family=family))

    def test_only_isolated_item_reviews_own_sheets(self):
        logs = ("console.log", "engine.log")
        for n in range(4):
            folder = self.preview(n, "item_presentation")
            receipt = folder / "run.json"
            run = json.loads(receipt.read_text())
            run["command"].append("--headless" if n == 0 else "--isolated-render")
            receipt.write_text(json.dumps(run))
        checks = self.root / "reports/checks"
        self.assertEqual([(checks / "000", logs), (checks / "001", logs + ("hands.jpg", "drops.jpg"))],
                         candidates(self.root, only_family="item_presentation"))

    def test_quit_feedback_only_owns_dedicated_runs(self):
        self.preview(0, "player_navigation")
        for n in range(1, 4):
            folder = self.preview(n, "player_navigation")
            receipt = folder / "run.json"
            run = json.loads(receipt.read_text())
            run["command"].append("--quit-feedback")
            receipt.write_text(json.dumps(run))
        self.assertEqual([(self.root / "reports/checks/001", ("console.log", "engine.log", "quit.jpg"))],
                         candidates(self.root, only_family="player_navigation"))

    def test_build_stamp_only_owns_rendered_crop(self):
        headless, rendered, _, _ = [self.preview(n, "build_stamp") for n in range(4)]
        receipt = headless / "run.json"
        run = json.loads(receipt.read_text())
        run["command"].append("--headless")
        receipt.write_text(json.dumps(run))
        logs = ("console.log", "engine.log")
        for n in range(4, 7):
            self.preview(n, "server_directory")
        self.assertEqual([(headless, logs), (rendered, logs + ("build_stamp.png",))],
                         candidates(self.root, only_family="build_stamp"))

    def test_browser_quit_owns_logs_only(self):
        logs = ("console.log", "engine.log")
        for n in range(3):
            folder = self.preview(n, "world_browser_responsiveness")
            receipt = folder / "run.json"
            run = json.loads(receipt.read_text())
            run["command"].append("--measure-quit")
            receipt.write_text(json.dumps(run))
            for name in logs:
                (folder / name).write_bytes(b"fixture")
        self.assertEqual([(self.root / "reports/checks/000", logs)], candidates(self.root))

    def test_server_directory_only_owns_declared_preview(self):
        ordinary, rendered, _, _ = [self.preview(n, "server_directory") for n in range(4)]
        receipt = rendered / "run.json"
        run = json.loads(receipt.read_text())
        run["command"].append("--server-preview")
        receipt.write_text(json.dumps(run))
        logs = ("console.log", "engine.log")
        self.assertEqual([(ordinary, logs), (rendered, logs + ("servers.jpg",))], candidates(self.root))

    def test_session_hud_only_owns_declared_preview(self):
        folders = []
        for n in range(4):
            folder = self.root / "reports/checks" / f"{n:03}"
            folder.mkdir(parents=True)
            for name in PLAYER_LOGS["game_session_controls"]:
                (folder / name).write_bytes(b"fixture")
            command = ["godot", "--temporary", "--script", "res://tests/game_session_controls.gd",
                       "--check-evidence-dir=" + str(folder), "--isolated-render"]
            if n == 1:
                command.append("--hud-preview")
            (folder / "run.json").write_text(json.dumps({"command": command, "result": {"exit_code": 0}}))
            folders.append(folder)
        self.assertEqual([(folders[0], ("console.log", "engine.log")),
                          (folders[1], ("console.log", "engine.log", "server_hud.jpg"))],
                         candidates(self.root, player_logs=True))

    def test_player_logs_are_separate_from_images_and_keep_pins_and_two_ready(self):
        folders = []
        for n in range(6):
            folder = self.preview(n, "drop_key_standard", exit_code=None if n == 1 else 0)
            for name in PLAYER_LOGS["drop_key_standard"]:
                (folder / name).write_bytes(b"fixture")
            if n:
                receipt = folder / "run.json"
                run = json.loads(receipt.read_text())
                run["command"].append("--no-captures")
                receipt.write_text(json.dumps(run))
            folders.append(folder)
        (folders[2] / "RETAIN_READY").touch()
        self.assertEqual([(folders[3], ("console.log", "engine.log"))], candidates(self.root, player_logs=True))
        self.assertTrue((folders[0] / "backpack.png").exists())

    def test_model_coverage_logs_require_the_bounded_proof_flag(self):
        unowned=self.preview(0,"static_placements")
        folders=[self.preview(n,"static_placements") for n in (1,2,3)]
        for folder in folders:
            receipt=folder/'run.json';run=json.loads(receipt.read_text())
            run['command'].append('--readiness-cache-proof-only');receipt.write_text(json.dumps(run))
        self.assertEqual([(folders[0],("console.log","engine.log","readiness_cache.json"))],candidates(self.root))
        self.assertTrue((unowned/'console.log').exists())

    def test_actor_admission_logs_require_the_bounded_probe_flag(self):
        unowned = self.preview(0, "zombie_sleeper_runtime")
        folders = [self.preview(n, "zombie_sleeper_runtime") for n in (1, 2, 3)]
        for folder in folders:
            receipt = folder / "run.json"
            run = json.loads(receipt.read_text())
            run["command"].append("--admission-cost-only")
            receipt.write_text(json.dumps(run))
        self.assertEqual([(folders[0], ("console.log", "engine.log"))], candidates(self.root))
        self.assertTrue((unowned / "console.log").exists())

    def test_one_ready_keeps_newest_and_preserves_pins(self):
        first = self.preview(1, "grand_buildings")
        pinned = self.preview(2, "grand_buildings")
        (pinned / ".retain").write_text("comparison evidence")
        latest = self.preview(3, "grand_buildings")
        self.assertEqual([first], [folder for folder, _ in candidates(self.root, keep_ready=1)])
        self.assertTrue((latest / "grand_buildings.json").exists())

    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory()
        self.addCleanup(self.temporary.cleanup)
        self.root = Path(self.temporary.name)

    def preview(self, number, family="homestead_pack", **result):
        folder = self.root / "reports/checks" / f"{number:03}"
        folder.mkdir(parents=True)
        for image in FAMILIES[family]:
            (folder / image).write_bytes(b"retained fixture")
        run = {"command": ["godot", "--temporary", "--script", f"res://tests/{family}.gd", "--check-evidence-dir=" + str(folder)],
               "result": {"exit_code": 0, **result}}
        (folder / "run.json").write_text(json.dumps(run), encoding="utf-8")
        return folder

    def recorded_check(self, number, family, *flags, **result):
        folder = self.preview(number, family, private_desktop=True,
                              isolated_render="--isolated-render" in flags, **result)
        path = folder / "run.json"
        run = json.loads(path.read_text())
        run["command"].extend(flags)
        path.write_text(json.dumps(run), encoding="utf-8")
        return folder

    def test_only_the_recorded_terrain_check_owns_logs_and_deck(self):
        for i, family in enumerate(("generation_earthworks_startup", "terrain_contact_cost",
                                    "terrain_contact_runtime", "terrain_contact_walk",
                                    "terrain_contact_repair", "terrain_contact_migration")):
            mode = "--isolated-render" if family == "terrain_contact_walk" else "--headless"
            self.recorded_check(10*i, family, mode, "--script", "res://tests/other.gd")
            self.recorded_check(10*i+1, family, mode, "--check-evidence-dir=other")
            self.recorded_check(10*i+2, family, "--headless", "--isolated-render")
            self.recorded_check(10*i+3, family, mode, exit_code=None)
            self.recorded_check(10*i+4, family, mode).joinpath(".retain").touch()
            valid = self.recorded_check(10*i+5, family, mode)
            self.recorded_check(10*i+6, family, mode)
            self.recorded_check(10*i+7, family, mode)
            self.assertEqual([(valid, ("console.log", "engine.log"))],
                             candidates(self.root, only_family=family), family)
        for i, (family, flag) in enumerate((("terrain_contact_runtime", "--boundary-review"),
                                             ("terrain_contact_walk", "--saved-floor-review"))):
            draw = self.recorded_check(100+10*i, family, "--isolated-render", flag)
            for n in (1, 2):
                self.recorded_check(100+10*i+n, family, "--isolated-render", flag)
            folders = dict(candidates(self.root, only_family=family))
            self.assertEqual(folders[draw], ("console.log", "engine.log", "deck.jpg"))
            self.assertEqual(sum("deck.jpg" in items for items in folders.values()), 1)

    def test_walk_accepts_the_recorded_base_script_as_data(self):
        family = "terrain_contact_walk"
        flags = ("--", "--isolated-render", "--lab-base-script", "res://tests/vegetation_gameplay.gd")
        owned = self.recorded_check(0, family, *flags)
        self.recorded_check(1, family, *flags)
        self.recorded_check(2, family, *flags)
        self.assertEqual([(owned, ("console.log", "engine.log"))],
                         candidates(self.root, only_family=family))

    def test_walking_trace_requires_a_matching_isolated_draw(self):
        family = "walking_performance"
        flags = ("--isolated-render", "--lab-vulkan-draw")
        plain = self.recorded_check(0, family, "--isolated-render")
        invalid = self.recorded_check(1, family, *flags)
        headless = self.recorded_check(2, family, "--headless", flags[1])
        valid = self.recorded_check(3, family, *flags)
        for folder in (plain, invalid, headless, valid):
            path = folder / "run.json"
            run = json.loads(path.read_text())
            checksum = hashlib.sha256((folder / "vulkan_draw.bin").read_bytes()).hexdigest()
            run["vulkan_draw"] = {"trace_sha256": "0"*64 if folder == invalid else checksum}
            path.write_text(json.dumps(run), encoding="utf-8")
        self.preview(4, family)
        self.preview(5, family)
        selected = dict(candidates(self.root, only_family=family))
        self.assertIn("walking_performance.gd", selected[plain])
        self.assertEqual([f for f, members in selected.items() if "vulkan_draw.bin" in members], [valid])
        self.assertNotIn(invalid, selected)

    def test_two_ready_per_capture_family(self):
        first = self.preview(1)
        self.preview(2); self.preview(3)
        self.preview(4, "homestead_02_pack"); self.preview(5, "homestead_02_pack")
        third_pack = self.preview(6, "homestead_03_pack")
        self.preview(7, "homestead_03_pack"); self.preview(8, "homestead_03_pack")
        fourth_pack = self.preview(9, "homestead_04_pack")
        self.preview(10, "homestead_04_pack"); self.preview(11, "homestead_04_pack")
        input_run = self.preview(12, "drop_key_standard")
        self.preview(13, "drop_key_standard"); self.preview(14, "drop_key_standard")
        fifth_pack = self.preview(15, "homestead_05_pack")
        self.preview(16, "homestead_05_pack"); self.preview(17, "homestead_05_pack")
        sixth_pack = self.preview(18, "homestead_06_pack")
        self.preview(19, "homestead_06_pack"); self.preview(20, "homestead_06_pack")
        seventh_pack = self.preview(21, "homestead_07_pack")
        self.preview(22, "homestead_07_pack"); self.preview(23, "homestead_07_pack")
        eighth_pack = self.preview(24, "homestead_08_pack")
        self.preview(25, "homestead_08_pack"); self.preview(26, "homestead_08_pack")
        ninth_pack = self.preview(27, "homestead_09_pack")
        self.preview(28, "homestead_09_pack"); self.preview(29, "homestead_09_pack")
        tenth_pack = self.preview(30, "homestead_10_pack")
        self.preview(31, "homestead_10_pack"); self.preview(32, "homestead_10_pack")
        outdoor = self.preview(33, "outdoor_01_pack")
        self.preview(34, "outdoor_01_pack"); self.preview(35, "outdoor_01_pack")
        mansion = self.preview(36, "homestead_mansion")
        self.preview(37, "homestead_mansion"); self.preview(38, "homestead_mansion")
        object_world = self.preview(39, "object_system_world")
        self.preview(40, "object_system_world"); self.preview(41, "object_system_world")
        object_rendering = self.preview(42, "object_rendering_world")
        self.preview(43, "object_rendering_world"); self.preview(44, "object_rendering_world")
        model_horizon = self.preview(45, "model_horizon")
        self.preview(46, "model_horizon"); self.preview(47, "model_horizon")
        render_mesh = self.preview(48, "object_pack_render_mesh")
        self.preview(49, "object_pack_render_mesh"); self.preview(50, "object_pack_render_mesh")
        zombie_render = self.preview(51, "zombie_render_mesh")
        self.preview(52, "zombie_render_mesh"); self.preview(53, "zombie_render_mesh")
        house_world = self.preview(54, "house_population_world")
        self.preview(55, "house_population_world"); self.preview(56, "house_population_world")
        house_layout = self.preview(57, "house_furnishings")
        self.preview(58, "house_furnishings"); self.preview(59, "house_furnishings")
        selected = candidates(self.root)
        self.assertEqual([first, third_pack, fourth_pack, fifth_pack, sixth_pack, seventh_pack, eighth_pack, ninth_pack, tenth_pack, outdoor, mansion, house_world, house_layout, object_world, object_rendering, model_horizon, render_mesh, zombie_render, input_run], [folder for folder, _ in selected])
        self.assertEqual(("backpack.png", "player_settings.png"), selected[-1][1])

    def test_browser_image_and_timings_retire_together_after_two_ready(self):
        first = self.preview(1, "world_browser_responsiveness")
        self.preview(2, "world_browser_responsiveness")
        self.assertEqual([], candidates(self.root))
        self.preview(3, "world_browser_responsiveness")
        self.assertEqual([(first, ("first_ui.png", "first_ui.json"))], candidates(self.root))

    def test_requested_player_world_is_outside_capture_retirement(self):
        first = self.preview(1, "homestead_generated_world")
        self.preview(2, "homestead_generated_world"); self.preview(3, "homestead_generated_world")
        receipt = first / "created_world.json"
        receipt.write_text(json.dumps({"slot": "Homestead_Valley", "user_requested_playable_world": True}))
        selected = candidates(self.root)
        self.assertEqual([first], [folder for folder, _ in selected])
        self.assertNotIn("created_world.json", selected[0][1])
        self.assertNotIn("Homestead_Valley.trw", selected[0][1])
        self.assertTrue(receipt.is_file())

    def test_full_launch_uses_its_own_two_ready_capture_family(self):
        first = self.preview(1, "full_launch")
        self.preview(2, "full_launch"); self.preview(3, "full_launch")
        self.preview(4, "world_browser_responsiveness")
        self.assertEqual([(first, ("first_ui.png", "first_ui.json"))], candidates(self.root))

    def test_pins_are_not_ordinary_ready(self):
        pinned = self.preview(1); (pinned / ".retain").write_text("rejected witness")
        first = self.preview(2); self.preview(3); self.preview(4)
        self.assertEqual([first], [folder for folder, _ in candidates(self.root)])

    def test_loading_captures_keep_latest_two_without_retiring_source_worlds(self):
        folders = []
        for number, label in enumerate(("before", "after", "after", "before", "after", "after")):
            folder = self.root / "reports/startup_optimization" / f"loading_{label}_{number:03}"
            folder.mkdir(parents=True);folders.append(folder)
            for name in ("ready.png", "result.json", "source.trw"):(folder / name).write_bytes(b"fixture")
            command = ["godot", "--script", "res://tests/startup_benchmark.gd", "--benchmark-profile", "--benchmark-output=" + str(folder)]
            if number == 3:command[-1] = "--benchmark-output=elsewhere"
            if number == 4:command.append("--benchmark-normal-load")
            if number == 5:(folder / ".retain").touch()
            (folder / "run.json").write_text(json.dumps({"command": command, "result": {"exit_code": 0}}))
        self.assertEqual([(folders[0], ("ready.png", "result.json"))], candidates(self.root))
        self.assertTrue(all((folder / "source.trw").exists() for folder in folders))

    def test_incomplete_and_unowned_captures_survive(self):
        manual = self.preview(0)
        record = json.loads((manual / "run.json").read_text())
        record["command"].remove("--temporary")
        (manual / "run.json").write_text(json.dumps(record))
        self.preview(1, exit_code=None)
        unowned = self.preview(2)
        record = json.loads((unowned / "run.json").read_text())
        record["command"][-1] = "--check-evidence-dir=elsewhere"
        (unowned / "run.json").write_text(json.dumps(record))
        self.preview(3); self.preview(4)
        self.assertEqual([], candidates(self.root))


if __name__ == "__main__":
    unittest.main()
