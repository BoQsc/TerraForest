# SPDX-License-Identifier: 0BSD
"""Compare whole, ordered Places integration series by work and identity."""
from collections import defaultdict
import json
from statistics import median

import runtime_review as review
from recipes import require
from retained_artifacts import ordinary_ancestors


def series(identity, first, last):
    """Include *every* attempt for the same operation between the two receipts."""
    marker = review.source_receipt(first)
    mode = marker["mode"]
    require(marker["identity"] == identity and (first < last or
            first == last and mode in ("travel","replay","inspect","inputio")), "Invalid review interval")
    folder = review.storage.REPORTS
    out = []
    for path in sorted(folder.iterdir()):
        if not first <= path.name <= last or not path.is_dir():
            continue
        ordinary_ancestors(path)
        # A partial receipt cannot prove that the run was unrelated.
        record = json.loads((path / "run.json").read_bytes())
        if record["identity"] != identity or record["mode"] != mode:
            continue
        stamp = path.name
        record = review.source_receipt(stamp)
        result = record["result"]
        require(result["passed"] and result["private_desktop"] and result["runtime_slot"]["qualified"]
                and not result["changed"] and not result["resources"]["exceeded"]
                and not result["live_storage"]["reason"], f"{stamp}: disqualified run")
        stats = json.loads((path / "results.json").read_bytes())
        require(stats["mode"] == mode and not stats["failures"], f"{stamp}: incomplete output")
        out.append((record, stats))
    require(out and out[-1][0]["utc"] == last, "Invalid end of series")
    return out


def check_order(phases):
    order = "".join(phases)
    require(len(order) >= 8 and order[:2] == "AA" and order[2:] == "AB" * ((len(order)-2)//2),
            f"Need two repeats followed by at least three complete, alternating pairs. Got {order}")
    return order


def counters(rows):
    require(rows and all(len(v)>=4 and min(v[:2]) > 0 and v[2]>=0 for v in rows),
            "No timed CPU work")
    return [median(v[0] for v in rows)/1000, median(v[1] for v in rows)/1e6,
            sum(v[2] for v in rows)/1000, max(v[3] for v in rows)]


LIMIT_SOURCES = ["structures/resident_lights.cpp", "volumetric_terrain/core.cpp",
                 "world_runtime/generation_earthworks.cpp"]


def catalogue_sources():
    return sorted("structures/"+p.name for p in (review.ROOT / "addons/structures/native").glob("*.cpp"))


def per_place(samples, phases, copies):
    require(type(copies) is int and copies>0, "Invalid placement count")
    pairs = ((run[0]/copies, phase) for run,phase in zip(samples[2:],phases[2:],strict=True))
    values = list(pairs)
    def span(arm):
        elapsed = [t for t,k in values if k==arm]
        return f"{min(elapsed):.3f}–{max(elapsed):.3f}"
    return f"A {span('A')} | B {span('B')} ms per Place (median batch / {copies})"


def inspection(record, stats):
    """Keep authoring counts, live prop instances and whole-save samples separate."""
    stamp = record["utc"]
    lines = [f"{record['identity']} | {record['recipe']} seed {record['seed']} | "
             f"generator {record['generator']} | {stamp}"]
    if record["created_with_site"]:
        block = stats["prefab"]
        shapes = block["shapes"]
        cells = block["cells"]
        require(shapes and all(isinstance(k, str) and k and type(n) is int and n>0 for k,n in shapes.items())
                and cells==sum(shapes.values()) and len(shapes)<=block["words"]<=cells
                and 0<=block["below_origin"]<=cells, "Invalid native shape counts")
        models = stats["loaded"]
        placed = sum(models.values())
        require(models==stats["expected"] and all(type(n) is int and n>=0 for n in models.values())
                and placed+int(bool(record.get("removed")))==block["attachments"], "Missing placed models")
        lines.extend([f"Prefab at {stats['marker']} | {cells:,} block cells, {block['below_origin']:,} below the local origin",
                      f"{len(shapes)} shapes, {block['words']} distinct encoded blocks including finishes and poses",
                      " | ".join(f"{key} {count:,}" for key,count in sorted(shapes.items(),key=lambda x:(-x[1],x[0]))),
                      f"Objects | {block['attachments']:,} authored attachments, {placed:,} live instances"])
    else:
        require("prefab" not in stats, "A world created without the Place contains its prefab")
        lines.append("The saved region predates this Place or was created without it.")
    lines.append(f"Whole region | {stats['places']:,} markers, {stats['roads']:,} road entries, "
                 f"{stats['models']:,} registered model types")
    field = stats.get("terrain_inventory")
    if field and field.get("indexed"):
        pages = field["pages"]
        require(field["seed"]==record["seed"] and field["generator"]==record["generator"]
                and type(pages) is int and 0<=field["regions"]<=pages and field["samples"]==pages*4096,
                "Invalid or unrelated terrain index")
        lines.append(f"Saved terrain | {pages:,} pages across {field['regions']:,} regions, "
                     f"{field['samples']:,} stored sample positions")
        lines.append("These totals describe storage across the map. Frame cost is measured during travel.")
    else:
        lines.append("This inspection has no indexed terrain count.")
    return "\n".join(lines)


def preparation(record, stats):
    """Report each application of the original and revised cold queues."""
    observed = record["result"]["process_observer"]
    windows = observed["loader"]["waves"]
    rows = stats["rows"]
    order = "AA"+"ABBA"*3
    require(record.get("input_pairs") and record["config"]=="reference" and not record["enabled"]
            and observed["passed"] and stats["authoring"]>4 and len(windows)==len(rows)==len(order)
            and "".join(v["arm"] for v in rows)==order, "Expected two original waves and six input pairs")
    core = record.get("bench_core")
    if core is not None:
        require(observed["benchmark"]["measured_mask"]==1 << core, "Wrong input benchmark core")
    common = tuple(rows[0][key] for key in ("paths","models","lod_calls","surface_reads","textures"))
    lines = [f"Original A, {record['prefetch']} B | {record['utc']} | "
             + ("normal scheduling" if core is None else f"CPU {core}"),
             f"{stats['authoring']} retained inputs | {common[1]} prepared meshes | {common[2]} LOD calls | "
             f"{common[3]} surface reads | {common[4]} textures per wave | {common[0][:12]}",
             "CPU bounds in ms and total cycles in millions cover all threads. Mesh work is part of the main thread.",
             "Arm | CPU ms low/high | M cycles low/high | main M | mesh M | elapsed ms | delivery ms | models left | retained MiB"]
    start, end = stats["cpu_window"]
    samples = []
    for row, poll in zip(rows, windows, strict=True):
        a,b = row["window"]
        require(row["ok"] and tuple(row[k] for k in ("paths","models","lod_calls","surface_reads","textures"))==common
                and row["models"]+4==stats["authoring"] and row["surface_reads"]>0 and row["lod_calls"]>0
                and row["started"]==row["completed"]==row["textures"]>0 and 0<=row["remaining"]<=row["models"]
                and 0<row["peak_pending"]<=4 and start<=a<b<=end and poll["elapsed_us"]==b-a
                and 0<row["delivery_us"]<=b-a+2000 and 0<row["render_cycles"]<=row["thread_cycles"]
                and 0<poll["cpu_us"][0]<=poll["cpu_us"][1] and 0<poll["cycles"][0]<=poll["cycles"][1],
                "Missing or inconsistent delivery work")
        start = b
        low, high = (v/1e3 for v in poll["cpu_us"])
        c1, c2 = (v/1e6 for v in poll["cycles"])
        delivery, elapsed = row["delivery_us"]/1000, (b-a)/1000
        lines.append(f"{row['arm']} | {low:.2f}/{high:.2f} | {c1:.2f}/{c2:.2f} | "
                     f"{row['thread_cycles']/1e6:.2f} | {row['render_cycles']/1e6:.2f} | "
                     f"{elapsed:.2f} | {delivery:.2f} | {row['remaining']} | {row['retained_bytes']/2**20:.3f}")
        samples.append((low,high,c1,c2,elapsed,delivery))
    lines.append("Signed deltas | CPU ms range | M cycles range | elapsed ms | delivery ms")
    def delta(tag,x,y):
        return (f"{tag} | {y[0]-x[1]:+.2f} to {y[1]-x[0]:+.2f} | {y[2]-x[3]:+.2f} to "
                f"{y[3]-x[2]:+.2f} | {y[4]-x[4]:+.2f} | {y[5]-x[5]:+.2f}")
    lines.append(delta("repeat A",*samples[:2]))
    for i in range(2,len(rows),2):
        pair = samples[i:i+2]
        if order[i]=="B":
            pair.reverse()
        lines.append(delta(f"B-A {i//2}",*pair))
    return "\n".join(lines)


def describe(rows):
    mode = rows[0][0]["mode"]
    if mode == "inputio":
        require(len(rows)==1 and rows[0][0].get("input_pairs"), "Supply one paired preparation receipt")
        return preparation(*rows[0])
    if mode == "inspect":
        require(len(rows)==1,"Supply a single inspection receipt")
        return inspection(*rows[0])
    if mode in ("replay", "travel"):
        import trip_cost
        return trip_cost.describe(rows)
    require(mode in ("providers", "placement", "fixtures", "scatter", "compat", "catalogue", "limits"), "Choose a timed Places operation")
    common, phases, costs = {}, [], defaultdict(list)
    archive_times, archive_cycles = defaultdict(list), defaultdict(list)
    for record, stats in rows:
        stamp = record["utc"]
        def same(name, value):
            require(common.setdefault(name, value) == value, f"{stamp}: unmatched {name}")

        same("scenario", [record[k] for k in ("engine", "seed", "generator", "recipe", "identity",
             "marker", "mode", "support")])
        same("CPU placement",record.get("bench_core"))
        if record.get("bench_core") is not None:
            measured = record["result"]["process_observer"]["benchmark"]
            require(measured["measured_mask"]==1 << record["bench_core"], f"{stamp}: wrong benchmark core")
        if mode != "compat":
            same("configuration", (record["config"],record["enabled"]))
        same("driver and assets", {k:v for k,v in record["inputs"].items()
             if not k.startswith(".build/places_integration/runtime/")})
        binaries = {name: record["inputs"][path.removeprefix("res://")] for name, path in record["libraries"].items()}
        is_reference = mode == "compat" and record["config"]=="reference"
        require(len(binaries)==(0 if is_reference else len(review.native.ADDONS)), f"{stamp}: missing runtime")
        if mode == "compat":
            phase = "A" if is_reference else "B"
            if phase=="B":
                same("configuration", record["config"])
            require(stats["stock_turns"]==4 and stats["ordinary"] == 45056
                    and stats["words"] == (45056 if is_reference else 49664), f"{stamp}: incomplete catalogue")
            require(set(stats["archives"]) == (set("1234") if is_reference else set("12346")),
                    f"{stamp}: unexpected archive versions")
            same("archives", [stats["archives"][key] for key in "1234"])
            same("transactions", stats.get("edits"))
            same("coordinate checks", stats.get("boundaries"))
            same("stage coverage", "stage_cycles" in stats)
            same("work", (stats["ordinary"],stats["classic_sha"],stats["batch_sha"],stats["batch_size"],
                           len(stats["round_trip"])))
            require(all(len(s)==7 and sum(s[4:])==s[0] for s in stats["round_trip"]), "Incomplete archive times")
            costs["legacy round trip"].append(counters(stats["round_trip"]))
            same("sparse fixture", "courses" in stats)
            if "courses" in stats:
                detail = stats["courses"]
                same("sparse", (detail["sha"],detail["size_bytes"],detail["edits"]))
                require(detail["edits"]==stats["ordinary"] and 44 < detail["size_bytes"] < stats["batch_size"]
                        and len(detail["samples"])==len(stats["round_trip"]) and
                        all(len(s)==7 and sum(s[4:])==s[0] for s in detail["samples"]), "Invalid sparse archive")
                costs["sparse round trip"].append(counters(detail["samples"]))
                for name, samples in (("dense",stats["round_trip"]),("sparse",detail["samples"])):
                    for index, stage in enumerate(("edit","encode","restore"),4):
                        archive_times[name+" "+stage].append(median(s[index] for s in samples))
                    if "stage_cycles" in stats:
                        ticks = stats["stage_cycles"][name]
                        require(len(ticks)==len(samples) and all(len(row)==3 and min(row)>0 and sum(row)==s[1]
                                for s,row in zip(samples,ticks)), "Incomplete archive stage counters")
                        for index, stage in enumerate(("edit","encode","restore")):
                            archive_cycles[name+" "+stage].append(median(row[index] for row in ticks))
        elif mode == "placement":
            phase = "A" if record["control_build"] else "B"
            same("registration", record["providers"])
            changes = list(record["changed_native"])
            require(changes == (["structures/prefab_transaction.cpp"] if phase=="A" else []),
                    f"{stamp}: unmatched native inputs")
            same("other libraries", {k:v for k,v in binaries.items() if k != "structures"})
            same("work", (stats["cells"], stats["models"], stats["obstacles"]))
            same("snapshots", [(item["bindings"], item["copies"], item["sha256"],
                 len(item["costs"])) for item in stats["matrix"]])
            for entry in stats["matrix"]:
                costs[str(entry["bindings"])].append(counters(entry["costs"]))
        elif mode == "scatter":
            phase = "A" if record["control_build"] else "B"
            # First trial corrected a missing layer. The next trial folds
            # that same filter into assembly. Its control already clears
            # the full lane. Compare complete ID and transform streams.
            assembly = "combined" in stats
            same("assembly trial", assembly)
            require(stats["merged"] == (assembly or phase == "B") and
                    (not assembly or stats["combined"] == (phase == "B")),
                    f"{stamp}: wrong cover implementation")
            same("registration", record["providers"])
            changes = list(record["changed_native"])
            require(changes == (["world_runtime/place_grounds.cpp"] if phase=="A" else []),
                    f"{stamp}: unmatched native inputs")
            same("other libraries", {k:v for k,v in binaries.items() if k != "world_runtime"})
            cells = stats["scatter"]
            require(len(cells) >= 2 and any(c["cleared"] for c in cells) and any(not c["cleared"] for c in cells),
                    f"{stamp}: missing lane or distant control")
            same("work", [(c["origin"],c["stones"],c["rows"]-c["missing"],c["cleared"],c["repeats"],
                           len(c["samples"])) for c in cells])
            same("input and target", [(c["input"], c["expected"]) for c in cells])
            same("observed "+phase, [(c["hash"],c["missing"]) for c in cells])
            require(any(c["missing"] > 0 for c in cells) == (not assembly and phase=="A"),
                    f"{stamp}: unexpected coverage")
            if assembly:
                same("outputs", [c["hash"] for c in cells])
                same("direct", [len(c["direct"]) for c in cells])
                require(all(c["direct"] for c in cells if c["cleared"]), f"{stamp}: incomplete merge timing")
            for c in cells:
                require(0 <= c["missing"] <= c["cleared"] and
                        (c["missing"] == 0) == (c["hash"] == c["expected"]), f"{stamp}: cover identity drift")
                costs["cell "+str(c["origin"])].append(counters(c["samples"]))
                if c.get("direct"):
                    costs["isolated "+str(c["origin"])].append(counters(c["direct"]))
        elif mode == "catalogue":
            phase = "A" if record["control_build"] else "B"
            require(stats["sparse"] == (phase=="B") and list(record["changed_native"]) ==
                    (catalogue_sources() if phase=="A" else []), f"{stamp}: wrong schema or native inputs")
            same("other libraries", {k:v for k,v in binaries.items() if k != "structures"})
            same("registration", record["providers"])
            same("work", (stats["mandatory"], stats["optional"], stats["expected"]))
            same("cold", "first_save" in stats)
            if "first_save" in stats:
                require(stats["resident_base"]==(stats["mandatory"]+2)//3,"Original occupants missing")
                same("startup",len(stats["first_save"]))
                costs["configure and first save"].append(counters(stats["first_save"]))
            require([v["kind"] for v in stats["cases"]]==["absent","present","paged"], "Missing catalogue stage")
            for v in stats["cases"]:
                kind = v["kind"]
                omit = kind=="absent" and phase=="B"
                require(v["records"]==stats.get("resident_base",0)+(stats["optional"] if kind=="present" else 0)
                        and v["nonresident"]==(stats["optional"] if kind=="paged" else 0),
                        f"{stamp}: wrong instance or paged region counts")
                same(kind, (v["full"],v["records"],v["nonresident"],v["frozen"],len(v["samples"])))
                require(v["legacy"] == omit and v["actual"]==(stats["expected"] if omit else v["full"])
                        and v["owners"]==stats["mandatory"]+(0 if omit else stats["optional"]),
                        f"{stamp}: wrong optional payload")
                costs[kind].append(counters(v["samples"]))
        elif mode == "limits":
            phase = "A" if record["control_build"] else "B"
            require(record["changed_native"]==(LIMIT_SOURCES if phase=="A" else [])
                    and stats["wide"]==stats["extended"]==(phase=="B"), f"{stamp}: capacity mismatch")
            same("work", (stats["surface"],stats["light_ids"],stats["survey_points"],stats["operations"]))
            same("player runtime",binaries["player_runtime"])
            for job in ("pad","lamps"):
                require(len(stats[job])==5, "Incomplete capacity check")
                costs[job].append(counters(stats[job]))
            if phase=="B":
                same("new site", (stats["wide_surface"],stats["wide_count"],stats["fixture_count"]))
        elif mode == "fixtures":
            same("libraries", binaries)
            phase = {"original":"A","compiled":"B"}.get(record["object_profiles"])
            require(phase is not None and bool(stats["missing"]) == (phase=="A"), f"{stamp}: wrong category")
            same("registration", record["providers"])
            same("metadata", stats["definitions"])
            same("work", (len(stats["definitions"]), stats["definitions_per_sample"], len(stats["samples"])))
            same("coverage "+phase, (stats["missing"],stats["damage_checks"]))
            costs["objects"].append(counters(stats["samples"]))
        else:
            same("libraries", binaries)
            phase = {"existing":"A","counted":"B","world":"B"}.get(record["providers"])
            require(phase is not None and stats["next_accepted"] == (phase=="B"), f"{stamp}: admission result")
            if record["providers"] == "world":
                require(len(stats.get("capacity", {})) == 9 and all(v is True for v in stats["capacity"].values()),
                        "Missing mixed-owner coverage")
            same("work", (stats["archive_limit"], stats["normal_calls"], len(stats["samples"])))
            require(stats["normal_calls"] == 127*len(stats["samples"]), "Missing registration")
            costs["127"].append(counters(stats["samples"]))

        same("implementation "+phase, (record["build"], binaries, record["providers"], record.get("object_profiles")))
        phases.append(phase)
        costs["peaks"].append([stats["peak_bytes"]/2**20,record["result"]["resources"]["peak_private_commit_bytes"]/2**20])
    order = check_order(phases)
    require(common["implementation A"] != common["implementation B"], "Same implementation")
    lines = [mode + " | " + order + " | " + str(common["work"]),
             "Per run, median elapsed ms / median million thread cycles / total thread ms / max bytes"]
    if mode=="placement":
        cells, props, _ = common["work"]
        overview = [f"Block and prop placement only | {cells} cells | {props} objects per Place",
                    "Earthworks, texture loading and drawing are separate measurements."]
        for item in rows[0][1]["matrix"]:
            key=str(item["bindings"])
            overview.append(f"{key} registered model types | "+per_place(costs[key],phases,item["copies"]))
        lines = overview + lines
    for size, samples in costs.items():
        require(len(samples) == len(rows), f"Missing or duplicate {size} samples")
        if size == "peaks":
            lines.append("Godot static / process private peaks, MiB")
        lines.append(size+" | "+" | ".join("/".join(f"{n:.3f}" for n in sample) for sample in samples))
        if size == "peaks":
            continue
        noise = abs(samples[0][1] - samples[1][1])
        reductions = [a[1]-b[1] for a,b in zip(samples[2::2],samples[3::2],strict=True)]
        lines.append(f"  cycles (M) | repeat spread {noise:.3f} | A minus B "
                     + ", ".join(f"{v:.3f}" for v in reductions))
    for values, units in ((archive_times, "elapsed microseconds"),(archive_cycles, "thread cycles")):
        if not values:
            continue
        lines.append(f"Archive stages, median {units} per batch")
        for stage, samples in values.items():
            require(len(samples) == len(rows), f"Missing {stage} samples")
            spread = abs(samples[0]-samples[1])
            changes = [a-b for a,b in zip(samples[2::2],samples[3::2],strict=True)]
            lines.append(f"{stage} | {samples} | repeat spread {spread} | A minus B {changes}")
    return "\n".join(lines)
