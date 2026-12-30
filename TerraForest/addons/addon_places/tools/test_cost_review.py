# SPDX-License-Identifier: 0BSD
import copy
from pathlib import Path
from types import SimpleNamespace
import unittest

import cost_review as review
import stage_runtime


def sample(provider):
    libraries = {addon:"res://"+addon for addon in stage_runtime.ADDONS}
    record = dict(utc="test", engine="same", seed=3, generator=38, recipe="island", identity="one",
                  marker=7200, config="debug", mode="providers", support=None, enabled=True,
                  libraries=libraries, build="same", inputs={addon: "same" for addon in libraries},
                  providers=provider, result={"resources":{"peak_private_commit_bytes": 1001}})
    stats = dict(samples=[[2000,3100000,15625,100]], peak_bytes=2200, archive_limit=4095,
                 next_accepted=provider=="counted", normal_calls=127)
    return record, stats


def batch():
    return [sample("existing" if k=="A" else "counted") for k in "AAABABAB"]


class CostReviewTests(unittest.TestCase):
    def test_input_pairs_preserve_order_and_counts(self):
        order="AA"+"ABBA"*3
        waves=[dict(arm=k, window=[100*i,100*i+90],paths="same",delivery_us=65,
                    thread_cycles=34,render_cycles=20,completed=3,started=3,peak_pending=1,
                    models=5,textures=3,surface_reads=14,lod_calls=4,remaining=2,ok=True,retained_bytes=9)
               for i,k in enumerate(order)]
        costs=[dict(elapsed_us=90,cpu_us=[70,80],cycles=[30,41]) for _ in waves]
        stats=dict(rows=waves,authoring=9,cpu_window=[0,len(waves)*100])
        observer=dict(passed=True,loader=dict(waves=costs))
        record=dict(mode="inputio",input_pairs=True,utc="test",prefetch="constant",config="reference",
                    enabled=False,result=dict(process_observer=observer))
        self.assertIn("B-A 6",review.describe([(record,stats)]))
        for bad in (dict(arm="B"),dict(textures=2),dict(paths="other"),dict(window=[3,40])):
            changed=[dict(waves[0],**bad),*waves[1:]]
            with self.assertRaises(ValueError):
                review.describe([(record,dict(stats,rows=changed))])

    def test_inventory_separates_instances_from_unique_shapes_and_pages(self):
        record = dict(utc="test",mode="inspect",created_with_site=True,identity="one",recipe="island",
                      seed=42,generator=38,removed={"asset":"lamp"})
        block = dict(cells=16,below_origin=12,shapes={"Cube":14,"Lintel":2},words=3,attachments=5)
        index = dict(indexed=True,seed=42,generator=38,pages=324,regions=115,samples=1327104)
        counts = dict(marker="gate",prefab=block,loaded={"lamp":4},expected={"lamp":4},
                      terrain_inventory=index,places=12,roads=100,models=25)
        text = review.describe([(record,counts)])
        self.assertIn("2 shapes",text)
        self.assertIn("16 block cells",text)
        self.assertIn("4 live instances",text)
        self.assertIn("1,327,104 stored sample positions",text)
        for changes in (dict(prefab=dict(block,words=1)),dict(prefab=dict(block,cells=17)),
                        dict(loaded={"lamp":3}),dict(terrain_inventory=dict(index,samples=10)),
                        dict(terrain_inventory=dict(index,seed=0))):
            with self.assertRaises(ValueError):
                review.describe([(record,dict(counts,**changes))])
        with self.assertRaises(ValueError):
            review.describe([(record,counts)]*2)
        old = dict(record, created_with_site=False, removed=None)
        counts.pop("prefab")
        counts.pop("terrain_inventory")
        self.assertIn("no indexed terrain",review.describe([(old,counts)]))

    def test_batch_totals_are_reported_per_place(self):
        samples = [[v, 700.0,12,100] for v in (800,850,12,6,24,7,18,9)]
        self.assertEqual(review.per_place(samples,"AAABABAB",12),
                         "A 1.000–2.000 | B 0.500–0.750 ms per Place (median batch / 12)")
        for n in (False,0,-1):
            with self.assertRaises(ValueError):
                review.per_place(samples,"AAABABAB",n)

    def test_catalogue_only_omits_empty_optional_owners(self):
        rows=batch()
        for record, stats in rows:
            a = record["providers"]=="existing"
            record.update(mode="catalogue", control_build="base" if a else None, providers=None,
                          build="base" if a else "sparse", changed_native=review.catalogue_sources() if a else [])
            stats.update(sparse=not a,mandatory=136,optional=18,expected="legacy",cases=[])
            for kind in ("absent","present","paged"):
                omit = not a and kind=="absent"
                stats["cases"].append(dict(kind=kind,legacy=omit,full=kind,actual="legacy" if omit else kind,
                    frozen=512,owners=136 if omit else 154,records=18*int(kind=="present"),
                    nonresident=18*int(kind=="paged"),samples=stats["samples"]))
        self.assertIn("paged |",review.describe(rows))
        for index, key, wrong in ((0,"actual","absent"), (1,"legacy",True), (2,"owners",136),(2,"nonresident",0)):
            changed = copy.deepcopy(rows)
            changed[-1][1]["cases"][index][key] = wrong
            with self.assertRaises(ValueError):
                review.describe(changed)

    def test_strict_order(self):
        for bad in ["AAABAB", "AAABABABA","AABABABA","AAABABAA","ABABABAB"]:
            with self.assertRaises(ValueError):
                review.check_order(bad)
        self.assertIn("AAABABAB", review.describe(batch()))

    def test_changed_input_or_lost_work(self):
        for field in ("engine", "seed", "identity", "config", "inputs", "generator"):
            rows = batch()
            rows[5][0][field] = {} if field == "inputs" else None
            with self.assertRaises(ValueError):
                review.describe(rows)
        rows = batch()
        rows[-1][1]["normal_calls"] = 126
        with self.assertRaises(ValueError):
            review.describe(rows)

    def test_compatibility_compares_all_legacy_bytes(self):
        rows = batch()
        for record, stats in rows:
            control = record["providers"] == "existing"
            record.update(mode="compat",providers=None,config="reference" if control else "debug",
                          libraries={} if control else record["libraries"])
            stats.update(stock_turns=4,ordinary=45056,words=45056 if control else 49664,
                         batch_sha="same",classic_sha="same",batch_size=1102,
                         archives={k:k for k in ("1234" if control else "12346")},
                         round_trip=[[20,30,1,1,6,6,8]])
        self.assertIn("legacy round trip",review.describe(rows))
        for _,stats in rows:
            stats.update(courses=dict(sha="small",size_bytes=83,edits=45056,samples=stats["round_trip"]),
                         stage_cycles=dict(dense=[[10,10,10]], sparse=[[8,15,7]]))
        self.assertIn("median thread cycles per batch",review.describe(rows))
        rows[-1][1]["stage_cycles"]["sparse"][0][1] = 14
        with self.assertRaises(ValueError):
            review.describe(rows)
        rows[-1][1]["stage_cycles"]["sparse"][0][1] = 15
        rows[-1][1]["archives"]["3"]="changed"
        with self.assertRaises(ValueError):
            review.describe(rows)

    def test_cover_cells_match_root_identity_and_keep_controls(self):
        rows = batch()
        for record, stats in rows:
            control = record["providers"] == "existing"
            record.update(mode="scatter", providers="counted", build="old" if control else "new",
                          changed_native=["world_runtime/place_grounds.cpp"] if control else [],
                          control_build="old" if control else None)
            cell = dict(stones=2, repeats=24, rows=8, missing=0, cleared=0, origin=52,
                        input="untrimmed", expected="expected", hash="expected", samples=stats["samples"])
            stats.update(merged=not control, scatter=[dict(cell, cleared=6, origin=0, missing=int(control),
                         rows=8+int(control), hash="prior" if control else "expected"), cell])
        self.assertIn("cell 52", review.describe(rows))
        for key in ["hash", "input", "expected", "rows", "stones", "missing"]:
            trial = copy.deepcopy(rows)
            trial[5][1]["scatter"][1][key] = 123
            with self.assertRaises(ValueError):
                review.describe(trial)

    def test_must_match_every_model_snapshot(self):
        rows = batch()
        for record, stats in rows:
            control = record["providers"] == "existing"
            record.update(mode="placement", providers="counted", build="old" if control else "new",
                          changed_native=["structures/prefab_transaction.cpp"] if control else [],
                          control_build="old" if control else None)
            stats.update(cells=10, models=7, obstacles=["test"],
                         matrix=[dict(bindings=18, copies=12, sha256="match", costs=stats["samples"])])
        self.assertIn("AAABABAB", review.describe(rows))
        changed = copy.deepcopy(rows)
        changed[-1][1]["matrix"][0]["sha256"] = "different"
        with self.assertRaisesRegex(ValueError, "snapshots"):
            review.describe(changed)
        rows[-1][0]["changed_native"] = ["other/file.cpp"]
        with self.assertRaisesRegex(ValueError, "native inputs"):
            review.describe(rows)

    def test_reuse_needs_exact_signatures(self):
        plans = [SimpleNamespace(addon="structures", output=Path("test.dll"), signatures={"a.cpp":"old"})]
        rows = {"test.dll": {"sources":{"a.cpp":"old"}}}
        self.assertEqual(stage_runtime.source_delta(plans,rows),set())
        rows["test.dll"]["sources"]={"a.cpp":"new","b.cpp":"new"}
        self.assertEqual(stage_runtime.source_delta(plans, rows), {"structures/a.cpp","structures/b.cpp"})
        for value in ("../runtime", "X"*20, "a"*21):
            with self.assertRaises(ValueError):
                stage_runtime.receipt_for(value, plans)
