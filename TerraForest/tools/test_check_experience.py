# SPDX-License-Identifier: 0BSD
"""Offline tests. No games, writable worktrees, saves or generated logs."""
import copy
import datetime as dt
import contextlib
import io
import json
from pathlib import Path
import unittest
from unittest.mock import patch

import check_experience as x


class ExperienceTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.reg = x.read_registry(None)
        cls.files, _ = x.snapshot(False)
        cls.paths = x.validate(cls.reg, cls.files)

    def test_role_coverage(self):
        for role in x.ROLES:
            broken = copy.deepcopy(self.reg)
            for key, row in broken["contracts"].items():
                if key.startswith(role + "."):
                    row["priority"] = "P2"
            with self.assertRaisesRegex(ValueError, "no automated P0"):
                x.validate(broken, self.files)

    def test_duplicate_keys_are_rejected(self):
        with self.assertRaisesRegex(ValueError, "duplicate registry"):
            json.loads('{"player.flight":1,"player.flight":2}', object_pairs_hook=x.unique_fields)

    def test_explicit_fallback_must_prove_the_same_outcomes(self):
        broken = copy.deepcopy(self.reg)
        broken["probes"]["session_original"]["expect"].pop()
        with self.assertRaisesRegex(ValueError, "same outcomes"):
            x.validate(broken, self.files)
        flags = ["--script", "res://tests/game_session_controls.gd", "--"]
        for variant in ("game_session_controls", "session_authority", "session_original"):
            self.assertEqual(x.driver(dict(command=flags+x.extras(variant))), variant)

    def test_cross_role_impact_and_deletions(self):
        hits = x.impact(self.reg, self.paths, {"addons/player_runtime/session_menu.gd"})
        self.assertTrue({"player.flight", "admin.authority", "developer.belt"} <= hits)
        self.assertIn("admin.roles", x.impact(self.reg, self.paths, {"addons/addon_game_session/removed.gd"}))
        self.assertFalse(x.impact(self.reg, self.paths, {"docs/PLAYER_VIEWS.md"}))

    def test_full_session_rejects_truncation_even_with_all_markers(self):
        for variant in ("game_session_controls", "session_original"):
            spec = self.reg["probes"][variant]
            floor = spec["min_assertions"]
            self.assertGreaterEqual(floor, 257)
            lines = [*spec["expect"], spec["marker"]]
            lines += [f"PASS other {i}" for i in range(floor - len(lines))]
            self.assertFalse(x.inspect_log(spec, "\n".join(lines))["missing"])
            self.assertTrue(x.inspect_log(spec, "\n".join(lines[:-1]))["missing"])
        reduced = copy.deepcopy(self.reg)
        for variant in ("game_session_controls", "session_original"):
            reduced["probes"][variant]["min_assertions"] -= 1
        with self.assertRaisesRegex(ValueError, "lost coverage"):
            x.parity(self.reg, reduced)

    def test_replacement_does_not_remove_contract_or_weaken_expectations(self):
        self.assertEqual(x.parity(self.reg, self.reg), set())
        for edit in ("delete", "downgrade", "area", "probe", "driver", "assertion", "mode", "path"):
            reg = copy.deepcopy(self.reg)
            row = reg["contracts"]["player.flight"]
            probe = reg["probes"]["player_action_hover"]
            if edit == "delete":
                del reg["contracts"]["player.flight"]
            elif edit == "downgrade":
                row["priority"] = "P2"
            elif edit == "area":
                row["areas"].pop()
            elif edit == "probe":
                row["probes"].clear()
            elif edit == "driver":
                reg["contracts"]["player.continue"]["review"]["drivers"].pop()
            elif edit == "assertion":
                probe["expect"].pop()
            elif edit == "mode":
                probe["mode"] = "headless"
            else:
                reg["areas"]["input"].pop()
            with self.subTest(edit=edit), self.assertRaises(ValueError):
                x.parity(self.reg, reg)

    def test_missing_driver_and_broken_review(self):
        files = self.files.copy()
        del files["tests/player_action_hover.gd"]
        with self.assertRaisesRegex(ValueError, "missing probe"):
            x.validate(self.reg, files)
        files = self.files.copy()
        del files["tests/game_session_restart.gd"]
        with self.assertRaisesRegex(ValueError, "review"):
            x.validate(self.reg, files)

    def test_scoped_signatures(self):
        def signature(changed):
            return x.signature(self.reg, self.paths, dict(self.files, **changed), "player_action_hover")
        base = signature({})
        self.assertEqual(base, signature({"docs/PLAYER_VIEWS.md": "x"}))
        for path in ("tests/player_action_hover.gd", "addons/player_runtime/session_menu.gd",
                     "addons/addon_character_calibration/player_view.gd", "demo/world.gd"):
            self.assertNotEqual(base, signature({path: "x"}))

    def test_partial_stage_uses_index(self):
        with patch.object(x, "names", side_effect=[["100644 abc 0\tfile.gd"], ["file.gd"]]) as commands:
            files, changed = x.snapshot(True)
            self.assertEqual(files, {"file.gd": "abc"})
            self.assertEqual(changed, {"file.gd"})
            self.assertIn("--cached", commands.call_args.args)
            self.assertIn("--no-renames", commands.call_args.args)
        with patch.object(x, "git", return_value=b'{"version":123}') as command:
            self.assertEqual(x.read_registry(""), {"version": 123})
            command.assert_called_once_with("show", ":./" + x.REGISTRY)

    def test_review_is_bound_to_inputs(self):
        reg = copy.deepcopy(self.reg)
        key = "multiplayer.devices"
        def review(files):
            return x.reviews(reg, self.paths, files)[key]
        initial = review(self.files)
        self.assertEqual(initial["state"], "review")
        reg["contracts"][key]["review"]["verified"] = {
            "source": initial["source"], "reviewer": "test", "evidence": "docs/COOP_TWO_COMPUTER_VALIDATION.md"}
        self.assertEqual(review(self.files)["state"], "passed")
        changed = dict(self.files, **{"addons/addon_game_session/session_service.gd": "new"})
        self.assertEqual(review(changed)["state"], "stale")

    def test_required_outcomes_and_failure_lines(self):
        spec = {"marker": "DONE", "expect": ["PASS first", "PASS second"]}
        self.assertEqual(x.inspect_log(spec, "PASS first\nDONE")["missing"], ["PASS second"])
        for bad in ["FAIL something", "ERROR: something", "DONE failures=2", 'DONE {"failures":1}']:
            self.assertTrue(x.inspect_log(spec, bad)["errors"])
        self.assertEqual(x.inspect_log(spec, "PASS first\nPASS second\nDONE failures=0"),
                         {"assertions": 2, "missing": [], "errors": []})

    def test_protected_results(self):
        spec = self.reg["probes"]["session_authority"]
        now = dt.datetime(2026, 12, 31)
        command = ["--script", "res://tests/game_session_controls.gd", "--", "--temporary",
                   "--isolated-render", "--snapshot-readonly", *x.extras("session_authority"), x.TAG+"abc"]
        data = dict(command=command, utc=now.strftime(x.STAMP), required_text=spec["marker"],
                    packaged=False, persistent=False, isolated_render=True, headless=False,
                    fixture_unchanged=True, native_sha256={"lib": "binary"},
                    result=dict(passed=True, exit_code=0, private_desktop=True, required_text_found=True))
        log = dict(missing=[], errors=[])
        def check(d, proof=log):
            return x.verdict(d, "session_authority", spec, "abc", now, {"lib": "binary"}, proof)
        self.assertEqual(check(data), "passed")
        self.assertEqual(check(data, None), "blocked")
        self.assertEqual(check(dict(data, archive=True), None), "archived")
        self.assertEqual(check(data, dict(log, missing=["denial"])), "failed")
        self.assertEqual(check(dict(data, native_sha256={})), "stale")
        self.assertEqual(check(dict(data, command=command[:-1])), "stale")
        self.assertEqual(check(dict(data, command=command+["--player-view=original"])), "blocked")
        self.assertEqual(check(dict(data, utc=(now-dt.timedelta(days=8)).strftime(x.STAMP))), "stale")
        for field in ("fixture_unchanged", "headless", "isolated_render", "persistent", "packaged"):
            self.assertEqual(check(dict(data, **{field: not data[field]})), "blocked")
        with patch.object(x.os, "name", "nt"):
            self.assertEqual(check(dict(data, result=dict(data["result"], private_desktop=False))), "blocked")
        self.assertEqual(check(dict(data, result=dict(data["result"], diagnostics=["FAIL"]))), "failed")
        self.assertEqual(check(dict(data, result={})), "blocked")
        self.assertNotEqual(x.driver(data), "game_session_controls")

    def test_latest_failure_beats_older_pass(self):
        now = dt.datetime(2026, 12, 31)
        data = dict(command=["--script", "res://tests/coop_controls.gd", x.TAG+"abc"],
                    result={"passed": True}, utc=now.strftime(x.STAMP))
        history = [dict(data, result={"passed": False}),
                   dict(data, utc=(now-dt.timedelta(minutes=1)).strftime(x.STAMP))]
        with patch.object(x, "verdict", side_effect=["failed", "stale"]), \
             patch.object(Path, "read_text", return_value=""), \
             patch.object(x, "inspect_log", return_value={"errors": [], "missing": [], "assertions": 1}):
            info = x.evidence(self.reg, {"coop_controls": "abc"}, history, {}, now)["coop_controls"]
        self.assertTrue(info["regressed"])
        self.assertEqual(info["state"], "failed")

    def test_open_review_cannot_count_as_pass(self):
        key = "multiplayer.devices"
        report = x.dashboard(self.reg["contracts"], {key}, {}, {key: {"state": "review"}})
        self.assertEqual(report["roles"]["multiplayer"]["passed"], 0)
        self.assertEqual(report["contracts"][key], "review")

    def test_history_keeps_a_blocked_attempt_and_the_previous_failure(self):
        def receipt(time, result):
            return dict(utc=time, command=["--script", "res://tests/coop_inventory.gd"], result=result)
        history = [receipt("today", {}), receipt("yesterday", {"exit_code": 1}),
                   receipt("earlier", {"exit_code": 0, "passed": True})]
        info = x.audit_history(self.reg, history)["coop_inventory"]
        self.assertEqual(info["latest"], "blocked")
        self.assertEqual(info["completed"], "failed")
        self.assertEqual(info["last_passed"], "earlier")

    def gate(self, changed, *options):
        output = io.StringIO()
        with patch.object(x, "read_registry", return_value=self.reg), \
             patch.object(x, "snapshot", return_value=(self.files.copy(), set(changed))), \
             patch.object(x, "receipts", return_value=[]), \
             patch.object(x, "native_hashes", return_value={}), \
             contextlib.redirect_stdout(output):
            result = x.main(["--staged", "--json", *options])
        return result, json.loads(output.getvalue())

    def test_hook_refuses_missing_proof_but_allows_unrelated_docs(self):
        self.assertEqual(self.gate(["docs/PLAYER_VIEWS.md"])[0], 0)
        result, info = self.gate(["addons/player_runtime/session_menu.gd"])
        self.assertEqual(result, 1)
        self.assertEqual(info["contracts"]["player.flight"], "missing")
        self.assertIn("session_authority", info["probes"])
        self.assertEqual(self.gate(["addons/player_runtime/storage.gd"])[0], 1)
        self.assertEqual(self.gate([], "--release")[0], 1)

    def test_new_role_file_needs_registration(self):
        name = "addons/player_runtime/new_capability.gd"
        with patch.dict(self.files, {name: "new"}):
            code, info = self.gate([name])
        self.assertEqual(code, 1)
        self.assertEqual(info["unregistered"], [name])

    def test_multiplayer_is_per_runtime_file_even_with_other_passing_probes(self):
        player_only = "addons/player_runtime/new_player_action.gd"
        covered = "addons/player_runtime/bullet_holes.gd"

        def passes(reg, wanted, *args):
            return {p: {"state": "passed"} for p in wanted}

        reg = copy.deepcopy(self.reg)
        reg["areas"]["local_action"] = [player_only]
        reg["contracts"]["player.flight"]["areas"].append("local_action")
        with patch.object(self, "reg", reg), patch.dict(self.files, {player_only: "new"}), \
                patch.object(x, "evidence", side_effect=passes):
            code, info = self.gate([covered, player_only], "--id", "multiplayer.projectile_surfaces")
        self.assertEqual(code, 1)
        self.assertEqual(info["multiplayer_gaps"], [player_only])
        self.assertNotIn(player_only, info["unmapped"])
        self.assertEqual(info["contracts"]["player.flight"], "passed")
        self.assertIn("projectile_rejoin", info["probes"])

    def test_multiplayer_review_or_optional_probe_cannot_cover_a_path(self):
        name = "addons/tf_authoring/authoring_session.gd"
        for edit in ({"probes": []}, {"priority": "P2"}):
            reg = copy.deepcopy(self.reg)
            reg["contracts"]["multiplayer.workshop"].update(edit)
            self.assertEqual(x.multiplayer_gaps(reg, self.paths, {name}), [name])

    def test_multiplayer_plan_catches_new_packages_and_both_sides_of_renames(self):
        new = {"addons/new_owner/native/ability.cpp", "demo/scene.tscn",
               "addons/new_owner/module.json", "mods/other/trigger.gd", "addons/other/bin/owner.dll"}
        old = "addons/addon_game_session/retired.gd"
        with patch.dict(self.files, {p: "new" for p in new}):
            code, plan = self.gate(new | {old}, "--plan")
        self.assertEqual(code, 0)
        self.assertEqual(plan["multiplayer_gaps"], sorted(new))
        self.assertIn("multiplayer.join", plan["affected"])
        self.assertEqual(self.gate(["demo/deleted.gd"])[0], 1)
        self.assertEqual(self.gate(["docs/notes.md", "tools/editor.py", "addons/other/README.md",
                                    "tests/helper.gd", "addons/other/script.gd.uid"])[0], 0)

    def test_deleted_exact_path_retests_surviving_multiplayer_owner(self):
        old = copy.deepcopy(self.reg)
        key = "multiplayer.workshop"
        old["areas"]["workshop"].append("addons/tf_authoring/old_native.cpp")
        path = old["areas"]["workshop"][-1]
        new = copy.deepcopy(self.reg)
        for row in new["contracts"].values():
            if "workshop" in row["areas"]:
                row["decision"] = "Approved migration to the native authoring document"
        self.assertIn(key, x.parity(old, new))
        self.assertEqual(x.multiplayer_gaps(new, self.paths, {path}, {path}, old), [])
        self.assertEqual(x.multiplayer_gaps(new, self.paths, {path}, set(), old), [path])

    def test_recent_features_select_their_multiplayer_probes(self):
        for path, key, probe in [
                ("addons/addon_places/next/bracken_house/site.gd", "places", "coop_world_catchup"),
                ("addons/world_ecosystem/world_ecosystem.gd", "places", "coop_world_replay"),
                ("addons/tf_authoring/authoring_session.gd", "workshop", "layout_world"),
                ("addons/stillwood/mixer.gd", "audio", "stillwood"),
                ("addons/player_runtime/player_actions.gd", "permissions", "session_authority"),
                ("addons/player_runtime/tool_view.gd", "gathering", "coop_gathering"),
                ("addons/addon_character_calibration/anatomy/world_actions.gd", "gathering", "coop_gathering"),
                ("addons/characters/runtime/remote_avatar.gd", "presentation", "session_original"),
                ("addons/addon_character_calibration/anatomy/survivor_display.gd", "remote_tools", "human_presentations"),
                ("tests/coop_fixture_world.gd", "remote_tools", "human_presentations"),
                ("tests/coop_join_client.gd", "remote_tools", "human_presentations"),
                ("addons/player_runtime/trader_counter.gd", "merchant", "trader_ride_payment"),
                ("addons/world_runtime/material_pickups.gd", "items", "coop_pickups"),
                ("addons/addon_game_session/session_service.gd", "join", "game_session_transport"),
                ("addons/characters/runtime/zombie_a.gd", "zombie_contacts", "zombie_commitment"),
                ("addons/player_runtime/window_damage.gd", "projectile_surfaces", "projectile_rejoin")]:
            with self.subTest(path=path):
                self.assertIn(path, self.files)
                self.assertEqual(x.multiplayer_gaps(self.reg, self.paths, {path}), [])
                contract = "multiplayer." + key
                self.assertIn(contract, x.impact(self.reg, self.paths, {path}))
                self.assertIn(probe, self.reg["contracts"][contract]["probes"])


if __name__ == "__main__":
    unittest.main()
