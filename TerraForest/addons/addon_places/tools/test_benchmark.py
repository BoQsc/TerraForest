# SPDX-License-Identifier: 0BSD
import argparse
import unittest
from unittest.mock import MagicMock, patch
import json

import benchmark
import cost_review
import runtime_review


def plan(*words):
    front, child = argparse.ArgumentParser(), argparse.ArgumentParser()
    benchmark.setup(front)
    runtime_review.setup(child)
    return [child.parse_args(job) for job in
            benchmark.commands(front.parse_args(["place.next.fixture", *words]))]


class BenchmarkCommands(unittest.TestCase):
    def test_lot_and_source_coverage(self):
        for arm,job in zip("AAABABAB",plan("limits","--control-build","retained"),strict=True):
            self.assertEqual(job.mode,"limits")
            self.assertEqual((job.recipe,job.generator,job.seed),("island",38,1703))
            self.assertEqual(job.control_build,"retained" if arm=="A" else None)
            self.assertEqual(job.changed_native,cost_review.LIMIT_SOURCES if arm=="A" else [])

    def test_equal_ordinary_work(self):
        for mode, option, args, pair in (
                ("compat", "config", [], ("reference","debug")),
                ("fixtures", "object_profiles", [], ("original","compiled")),
                ("providers", "providers", [], ("existing","world")),
                ("placement", "control_build", ["--control-build","retained"], ("retained",None)),
                ("scatter", "control_build", ["--control-build","retained"], ("retained",None))):
            with self.subTest(mode=mode):
                rows = plan(mode, *args, "--bench-core","4")
                self.assertEqual(len(rows),8)
                self.assertEqual([getattr(row,option) for row in rows], [pair[int(i)] for i in "00010101"])
                for row in rows:
                    self.assertEqual(row.bench_core, 4)
                    self.assertEqual(row.identity, "place.next.fixture")
                    self.assertEqual(row.mode, mode)
                    self.assertEqual(row.changed_native, [benchmark.NATIVE[mode]] if row.control_build else [])

    def test_complete_generation_preserves_seed_and_debug_abi(self):
        for extra, control in [([], "library"), (["--reference"], "reference")]:
            jobs = plan("validate","--recipe","island","--seed","0",*extra)
            for phase, job in zip("AAABABAB",jobs,strict=True):
                self.assertEqual((job.recipe,job.generator,job.seed),("island",38,0))
                self.assertEqual(job.config,control if phase=="A" else "debug")
                self.assertIsNone(job.source)
                self.assertIsNone(job.bench_core)
        self.assertEqual(plan("validate","--recipe","metropolis")[0].seed,1703)
        for args in [["validate"],["compat","--recipe","island"],["providers","--reference"],
                     ["validate","--recipe","island","--bench-core","4"],
                     ["validate","--recipe","island","--config","release"]]:
            with self.assertRaises(ValueError):
                plan(*args)

    def test_catalogue_header_controls(self):
        rows = plan("catalogue", "--control-build", "before")
        shared = cost_review.catalogue_sources()
        self.assertIn("structures/structures_snapshot.cpp", shared)
        self.assertEqual(len(shared), len(set(shared)))
        for phase, row in zip("AAABABAB",rows,strict=True):
            self.assertEqual(row.control_build, "before" if phase=="A" else None)
            self.assertEqual(row.changed_native,shared if phase=="A" else [])

    def test_cache_and_checkpoints(self):
        rows = plan("replay","--checkpoints","a","b","--source","profile","--config","release")
        self.assertEqual("".join(row.checkpoint for row in rows), "aaabbaab")
        self.assertTrue(all(row.source=="profile" and row.config=="release" and row.bench_core is None
                            for row in rows))

    def test_common_inspected_world_pair_uses_two_readers(self):
        rows = plan("replay","--inspections","a","b","--config","release")
        self.assertEqual("".join(row.source for row in rows), "aaabbaab")
        self.assertTrue(all(row.mode=="travel" and row.snapshot and row.config=="release" and
                            row.identity=="place.next.fixture" and not row.checkpoint for row in rows))
        for args in [("replay","--inspections","a","b","--source","profile"),
                     ("replay","--inspections","a","b","--checkpoints","a","b","--source","profile"),
                     ("replay","--inspections","a","a"),("compat","--inspections","a","b"),
                     ("replay","--inspections","a","b","--route-msaa","4")]:
            with self.assertRaises(ValueError):
                plan(*args)

    def test_snapshot_identity_is_checked_before_launch(self):
        identity="place.next.fixture"
        args = argparse.Namespace(identity=identity,config="release",inspections=("a","b"))
        rows, saved = {}, {}
        data = dict(navigation="map",places=8,roads=22,loaded={"chair":2},
                    marker="1,2,3",basis="north",opened={"door":1})
        for letter in args.inspections:
            profile=letter*32
            slot="Places_"+profile[:16]
            files={slot+".trw":"shared",slot+".trw.regions/page":"page"+letter}
            saved[profile]=files
            rows[letter]=dict(profile=profile,slot=slot,mode="inspect",config="release",
                          result={"passed":True},created_with_site=True,identity=identity,
                          world_digest=runtime_review.native.hash_record(files),
                          engine="engine",seed=0,generator=38,recipe="island",marker="entry")
        reports=MagicMock()
        read=(reports / "a" / "results.json").read_bytes
        read.return_value=json.dumps(data).encode()
        with patch.object(runtime_review.storage,"REPORTS",reports), \
                patch.object(runtime_review,"source_receipt",rows.__getitem__), \
                patch.object(runtime_review,"world_files",lambda p,s:saved[p]):
            benchmark.check_inspections(args)
            read.side_effect=[json.dumps(d).encode() for d in (data,dict(data,opened={}))]
            with self.assertRaisesRegex(ValueError,"door state"):
                benchmark.check_inspections(args)
            read.side_effect=None
            candidate=rows["b"]
            files=saved[candidate["profile"]]
            files[candidate["slot"]+".trw.regions/page"]="pagea"
            with self.assertRaisesRegex(ValueError,"unchanged inspection"):
                benchmark.check_inspections(args)
            candidate["world_digest"]=runtime_review.native.hash_record(files)
            with self.assertRaisesRegex(ValueError,"identical saved world"):
                benchmark.check_inspections(args)

    def test_unchanged_replay_quality(self):
        rows = plan("replay","--checkpoints","a","b","--source","profile","--route-msaa","8")
        self.assertTrue(all(row.route_msaa==8 for row in rows))
        with self.assertRaises(ValueError):
            plan("fixtures","--route-msaa","4")

    def test_invalid_profiles(self):
        for words in [("compat","--source","profile"), ("fixtures","--control-build","secret"),
                      ("providers","--providers","counted"), ("placement",), ("scatter",),
                      ("replay","--checkpoints","a","a","--source","cache"),
                      ("replay","--checkpoints","a","b","--source","cache","--bench-core","4")]:
            with self.subTest(words=words), self.assertRaises(ValueError):
                plan(*words)

    def test_external_conditions_always_close(self):
        class Controller:
            state = "ready"
            def acquire(self):
                self.state="active"
            def release(self):
                self.state="closed"
            def receipt(self):
                return {"restored":self.state=="closed"}

        guard=Controller()
        def execute(start):
            start()
            self.assertEqual(guard.state,"active")
            return {"passed":True}
        result=runtime_review.measure_replay(execute,guard)
        self.assertTrue(result["passed"] and result["replay_conditions"]["restored"])
        def fail(start):
            start()
            raise OSError("no launch")
        with self.assertRaisesRegex(OSError,"no launch"):
            runtime_review.measure_replay(fail,guard)
        self.assertEqual(guard.state,"closed")
        plain={"passed":False}
        self.assertIs(runtime_review.measure_replay(lambda prepare:plain if prepare is None else {},None),plain)
        with self.assertRaisesRegex(ValueError,"ordinary protected replays"):
            runtime_review.execute_review(argparse.Namespace(mode="inspect"),replay_conditions=guard)

    def test_failed_control_aborts_series(self):
        front = argparse.ArgumentParser()
        benchmark.setup(front)
        args = front.parse_args(["place.next.example","compat"])
        with patch.object(runtime_review, "execute_review", return_value={"utc":"bad", "result":{"passed":False}}) as launch, \
                patch("builtins.print"), self.assertRaisesRegex(ValueError,"bad"):
            benchmark.run(args)
        self.assertEqual(launch.call_count,1)

    def test_no_dropped_runs(self):
        for order in ["AAABAB", "AAABABBA", "AABBABAB", "AAABABABA"]:
            with self.subTest(order=order), self.assertRaises(ValueError):
                cost_review.check_order(order)
        self.assertEqual(cost_review.check_order(list(benchmark.ORDER)),"AAABABAB")
