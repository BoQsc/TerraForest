# SPDX-License-Identifier: 0BSD
import unittest
from unittest.mock import patch

import stage_runtime
import places_review_storage as storage
from run_godot_check import command_for, loading_experiment_limits, planned_report_bytes


class PrivateReview(unittest.TestCase):
    def command(self, mode):
        folder = storage.REPORTS / "20261230T120100000001Z"
        render = mode in storage.RENDER
        args = ["--places-mode="+mode, "--places-profile="+"d"*32, "--lab-exclusive-runtime", "--lab-runtime-watch"]
        if render:
            args.append("--isolated-render")
        args.extend(storage.sprint_flags(mode,"Places_"+"d"*16))
        args.extend(storage.STARTUP_MODES.get(mode,[]))
        return command_for("godot", storage.REGRESSION.get(mode,"places_integration"), folder, args, headless=not render)[0]

    def test_content_allowance_is_local_to_this_development_check(self):
        default = storage.ceilings()
        with storage.allowance("place.next.alder_run", "interact"):
            self.assertEqual(storage.ceilings(), (68378153+40*storage.M,
                             2196743815+768*storage.M, 57959237+203206637+288*storage.M))
            with storage.allowance("place.next.hollow_yew", "interact"):
                self.assertEqual(storage.ceilings(), default)
            self.assertNotEqual(storage.ceilings(), default)
        self.assertEqual(storage.ceilings(), default)
        with storage.allowance("place.next.alder_run", "recreate"):
            self.assertEqual(storage.ceilings()[2], 57959237+203206637+288*storage.M)
        with storage.allowance("place.next.alder_run", "travel"):
            self.assertEqual(storage.ceilings(), default)

    def test_junction_space_only_on_alder_run_connection_captures(self):
        for identity, mode in (("place.next.alder_run", "resume"), ("place.next.alder_run", "create"),
                               ("place.next.hollow_yew", "resume")):
            with storage.allowance(identity, mode):
                reports, scratch, worlds = storage.ceilings()
            with storage.allowance(identity, mode, connection_views=True):
                extra = 12*storage.M if identity == "place.next.alder_run" and mode == "resume" else 0
                self.assertEqual(storage.ceilings(), (reports + extra, scratch, worlds))

    def test_isolation(self):
        for mode, budget in {**storage.HEADLESS, **storage.RENDER}.items():
            cmd = self.command(mode)
            self.assertEqual(planned_report_bytes(cmd), budget[0]*storage.M)
            self.assertEqual(storage.request(cmd)["profile"], storage.PROFILES / ("d"*32))
            self.assertEqual(storage.request(cmd)["scratch_bytes"], budget[1]*storage.M)
            self.assertEqual(storage.request(cmd)["world_bytes"], budget[2]*storage.M)
            self.assertIsNone(storage.request(cmd+["--extra"]))
            self.assertIsNone(storage.request(cmd[0:1]+["--windowed"]+cmd[1:]))
            display = "--headless" if mode in storage.HEADLESS else "--isolated-render"
            self.assertIsNone(storage.request([v for v in cmd if v != display]))
            self.assertIsNone(storage.request(cmd[:-1]))

    def test_startup_modes_are_exclusive(self):
        for mode, flags in storage.STARTUP_MODES.items():
            cmd = self.command(mode)
            for name in storage.STARTUP_MODES:
                if mode != name:
                    changed = [v.replace("--places-mode="+mode,"--places-mode="+name) for v in cmd]
                    self.assertIsNone(storage.request(changed))
            self.assertIsNone(storage.request(cmd+["--generation-input-benchmark"]))

    def test_prod_regressions_cannot_borrow_profiles(self):
        for mode, script in storage.REGRESSION.items():
            cmd=self.command(mode)
            self.assertTrue(storage.claimed(cmd))
            self.assertIsNotNone(storage.request(cmd))
            for bad in ([v.replace(script+".gd","places_integration.gd") for v in cmd],
                        [v.replace("user://"+script+"_","user://places_integration_") for v in cmd],
                        [v.replace("--places-mode="+mode,"--places-mode=compat") for v in cmd]):
                self.assertIsNone(storage.request(bad))
            other=[v for v in cmd if not v.startswith("--places-")]
            self.assertFalse(storage.claimed(other))
            self.assertIsNone(storage.request(other))

    def test_readonly_trip_is_bound_to_the_inspection(self):
        import argparse
        import runtime_review
        p = argparse.ArgumentParser()
        runtime_review.setup(p)
        selection = p.parse_args(["place.next.one","travel","--config","release","--snapshot"])
        prior = dict(mode="inspect",created_with_site=True,config="release",world_digest="unchanged")
        runtime_review.check_snapshot(selection,prior,"unchanged")
        for bad in (None,dict(prior,mode="generate"),dict(prior,config="debug"),
                    dict(prior,created_with_site=False),dict(prior,world_digest=None)):
            with self.assertRaises(ValueError):
                runtime_review.check_snapshot(selection,bad,"unchanged")
        with self.assertRaises(ValueError):
            runtime_review.check_snapshot(selection,prior,"changed")
        selection.mode = "inspect"
        runtime_review.check_snapshot(selection,prior,"unchanged")
        selection.mode = "resume"
        with self.assertRaises(ValueError):
            runtime_review.check_snapshot(selection,prior,"unchanged")
        selection.config = "installed"
        for config in ("landscape", "installed"):
            inspected = dict(prior,config=config)
            runtime_review.check_snapshot(selection,inspected,"unchanged")
            with self.assertRaises(ValueError):
                runtime_review.check_snapshot(selection,inspected,"different")
        with self.assertRaises(ValueError):
            runtime_review.check_snapshot(selection,prior,"unchanged")

    def test_edit_observation_is_only_an_exact_prediction(self):
        import runtime_review
        prior = dict(utc="before", identity="one", seed=123, generator=38, recipe="island",
                     profile="1234", slot="Places_1234", created_with_site=True)
        result = dict(private_desktop=True, runtime_slot=dict(qualified=True), changed=[], diagnostics=[],
                      live_storage=dict(reason=""), exit_code=1, passed=False, timed_out=False, cancelled=False)
        change = dict(prior, utc="after", source="before", mode="damage", result=result)
        target = dict(asset="lamp", salvage=2)
        obs = dict(private_profile=True, stages=dict(complete=True), removed=target, repaired=target,
                   loaded=dict(lamp=4), expected=dict(lamp=4), failures=["activation changed placement lamp"])
        self.assertEqual(runtime_review.observed_edit(change,obs,prior), target)
        for record, observed in [(dict(change,source="other"),obs),(dict(change,profile="other"),obs),
                (dict(change,result=dict(result,diagnostics=["unexpected"])),obs),
                (change,dict(obs,failures=["unrelated"])), (change,dict(obs,loaded=dict(lamp=3))),
                (change,dict(obs,removed=None)),(change,dict(obs,stages={}))]:
            with self.assertRaises(ValueError):
                runtime_review.observed_edit(record,observed,prior)

    def test_sprints_cannot_select_another_save_or_cadence(self):
        for mode in storage.SPRINTS:
            cmd=self.command(mode)
            self.assertIsNotNone(storage.request(cmd))
            for bad in ([v.replace("Places_"+"d"*16,"Places_"+"a"*16) for v in cmd],
                        [v.replace("uncapped","gameplay") for v in cmd],
                        [v for v in cmd if v!="--lab-sprint-jump"],
                        cmd + ["--lab-building-front"]):
                self.assertIsNone(storage.request(bad))

    def test_existing_profile_forecast(self):
        for mode, mib in storage.WARM_SCRATCH.items():
            cmd = self.command(mode)
            with patch.object(storage, "warm_profile", return_value=True):
                warm = storage.request(cmd)
            with patch.object(storage, "warm_profile", return_value=False):
                cold = storage.request(cmd)
            self.assertEqual(warm["scratch_bytes"], mib * storage.M)
            self.assertLess(warm["scratch_bytes"], cold["scratch_bytes"])
            self.assertEqual(warm["world_bytes"], cold["world_bytes"])
            self.assertEqual(warm["report_bytes"], cold["report_bytes"])
        for mode in ("plan", "generate", "create", "survey", "replay"):
            with patch.object(storage, "warm_profile", return_value=True) as inspect:
                self.assertIsNotNone(storage.request(self.command(mode)))
                inspect.assert_not_called()

    def test_forecast_requires_owned_published_cache(self):
        key = "a"*32
        path = storage.PROFILES / key
        from pathlib import Path
        from types import SimpleNamespace
        with patch.object(storage, "ordinary_ancestors"), patch.object(Path, "is_file", return_value=True), \
                patch.object(Path, "read_text", return_value=key) as owner, \
                patch.object(Path, "is_dir", return_value=True), \
                patch.object(Path, "stat", return_value=SimpleNamespace(st_size=1)) as data, \
                patch.object(storage, "_subtree", return_value=(192*storage.M, 2)) as cache:
            self.assertTrue(storage.warm_profile(path))
            self.assertFalse(storage.warm_profile(storage.FIXTURES/key))
            self.assertFalse(storage.warm_profile(storage.PROFILES/"invalid"))
            cache.return_value = (192*storage.M-1, 2)
            self.assertFalse(storage.warm_profile(path))
            cache.return_value = (192*storage.M, 2)
            data.return_value.st_size = 0
            self.assertFalse(storage.warm_profile(path))
            data.return_value.st_size = 1
            owner.return_value = "b"*32
            self.assertFalse(storage.warm_profile(path))

    def test_wrong_profile_or_slot_fails_closed(self):
        cmd = self.command("create")
        for marker, replacement in (("--temporary", "--continue-last"), ("--world-slot=", "--world-slot=real"),
                                    ("--places-profile=", "--places-profile=.."),
                                    ("--check-evidence-dir=", "--check-evidence-dir=reports"),
                                    ("--derived-cache=", "--derived-cache=user://derived_046"),
                                    ("--lab-runtime-watch", "--no-audio"),
                                    ("--places-mode=", "--places-mode=plan")):
            with self.subTest(marker=marker):
                self.assertIsNone(storage.request([replacement if v.startswith(marker) else v for v in cmd]))

    def test_independent_caps(self):
        with patch.object(storage, "totals", return_value=(17, 91)), \
                patch.object(storage, "profile_worlds", return_value=345), \
                patch.object(storage, "usage", return_value={"reports":117,"scratch":391}):
            budget = loading_experiment_limits(self.command("generate"))
            self.assertEqual(budget["reports"], 100+96*storage.M)
            self.assertEqual(budget["scratch"], 300+2304*storage.M)
            self.assertEqual(budget["owned_worlds"], 57959237+256*storage.M-345)
            self.assertEqual(budget["compiler_cache"], 4535549571+320*storage.M)

    def test_cumulative_reserve_including_worlds(self):
        gate = {"limits":{"owned_worlds":188*storage.M},"bytes":{"owned_worlds":44*storage.M}}
        with patch.object(storage, "totals", return_value=(8*storage.M, 768*storage.M)), \
                patch.object(storage, "profile_worlds", return_value=112*storage.M) as used:
            guard = storage.LiveBudget(gate)
            self.assertEqual(guard.world_room, 256*storage.M)
            self.assertEqual(guard.reason, "")
            used.return_value = 233*storage.M
            guard.refresh()
            self.assertIn("worlds", guard.reason)

    def test_stops_before_budget(self):
        gate = {"limits":{"owned_worlds":256*storage.M},"bytes":{"owned_worlds":0}}
        for label, totals in [("reports", (95, 1200)), ("scratch", (35,2264))]:
            with patch.object(storage, "totals", return_value=tuple(x*storage.M for x in totals)), \
                    patch.object(storage, "profile_worlds", return_value=0):
                self.assertIn(label, storage.LiveBudget(gate).reason)

    def test_share_only_matching_verified_libraries(self):
        from pathlib import Path
        from types import SimpleNamespace
        plans = [SimpleNamespace(output=Path(key), signatures={"unit.cpp":"live"})
                 for key in ("world", "blocks", "terrain")]
        def row(match, owner=None):
            return {"sources":{"unit.cpp": "live" if match else "stale"}, "owner":owner}
        retained = {
            "new": {"world":row(True,"first"), "blocks":row(False), "terrain":row(False)},
            "old": {"world":row(True), "blocks":row(True), "terrain":row(False)}}
        with patch.object(stage_runtime, "receipt_for", side_effect=lambda key,_: retained[key]), \
                patch.object(stage_runtime, "verified_library",
                             side_effect=lambda rec,name,key:Path(rec["owner"] or key)/name) as verify:
            matches = stage_runtime.matching_targets(plans, ["new", "old"])
            self.assertEqual({k:v["owner"] for k,v in matches.items()}, {"world":"first", "blocks":"old"})
            self.assertEqual(verify.call_count, 2)
            self.assertEqual(list(stage_runtime.matching_targets(plans, ["new"])), ["world"])
            verify.side_effect = ValueError("unverified")
            with self.assertRaisesRegex(ValueError, "unverified"):
                stage_runtime.matching_targets(plans, ["new"])

    def test_key_covers_each_configuration(self):
        from types import SimpleNamespace
        plans = [SimpleNamespace(addon=addon, target=target, signatures={"unit.cpp":"one"})
                 for addon in stage_runtime.ADDONS for target in stage_runtime.TARGETS]
        original = stage_runtime.key(plans)
        self.assertEqual(original, stage_runtime.key(reversed(plans)))
        for p in plans:
            p.signatures["unit.cpp"]="two"
            self.assertNotEqual(original, stage_runtime.key(plans))
            p.signatures["unit.cpp"]="one"


if __name__ == "__main__":
    unittest.main()
