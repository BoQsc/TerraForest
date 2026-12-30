# SPDX-License-Identifier: 0BSD
"""Compare optional Place placement across actual regional recipes, without creating slots."""
import argparse
import json

import check
import play_review
import recipes
import review_batch
import runtime_review as runner

require = recipes.require


def setup(parser):
    parser.add_argument("identity")
    parser.add_argument("--recipe", choices=play_review.GENERATORS, help="Omit to run all supported presets")
    parser.add_argument("--seed", type=int, help="Omit to use all seeds declared by this Place")
    parser.add_argument("--preview", action="store_true", help="List checks without starting the game")
    parser.add_argument("--diagnose-layout", action="store_true", help="Compare rejected original layouts too. Exits 2 for an unavailable region")
    parser.add_argument("--separate", action="store_true", help="Run each seed in separate processes, including earlier receipts")
    parser.add_argument("--receipts", nargs="+", help="Review complete, ordered control/control/candidate triples")


def cases(spec, recipe, seed):
    presets = play_review.GENERATORS
    values = review_batch.seeds({"sites":[spec["id"]]}) if seed is None else [seed]
    require(values and all(type(i) is int and 0 <= i <= 2147483647 for i in values), "Invalid review seeds")
    scenarios = [(name, gen, i) for name,gen in presets.items() if recipe in (None,name)
                 and gen >= spec["minimum_generator"] for i in values]
    require(scenarios, "No supported preset for this Place")
    return scenarios


def requested(args, spec):
    """Expand only validated authoring cases. An output cannot choose its own coverage."""
    if not args.survey_case:
        return []
    require(args.mode=="survey" and args.config in ("library","debug") and not args.source
            and 2<=len(args.survey_case)<=9, "Group two to nine private uncached surveys")
    result = []
    for key in args.survey_case:
        name, sep, seed = key.partition("/")
        require(sep and name in play_review.GENERATORS and seed.isascii() and seed.isdecimal()
                and len(seed)<=10 and str(int(seed))==seed,"A survey case needs recipe/seed")
        row = cases(spec,name,int(seed))[0]
        require(row not in result, "Duplicate survey case")
        result.append(row)
    require(result[0] == (args.recipe,args.generator,args.seed), "Survey group must begin with the primary scenario")
    return result


def group(items, separate):
    size = 1 if separate else 9
    return [items[i:i+size] for i in range(0,len(items),size)]


def unpack(info, data, batch):
    stamp = info["utc"]
    attempt = [list(v) for v in batch] if len(batch)>1 else []
    require(info.get("survey_cases",[]) == attempt and info["mode"] == data["mode"] == "survey"
            and not data["failures"] and "repeat" not in data, f"{stamp}: wrong survey selection")
    require((info["recipe"],info["generator"],info["seed"])==batch[0], f"{stamp}: wrong primary scenario")
    if "authoring" in data:
        cold = data["authoring"]
        require(type(cold["inputs"]) is int and cold["inputs"]>4 and cold["us"]>0
                and len(cold["sha256"])==64 and all(ch in "0123456789abcdef" for ch in cold["sha256"]),
                f"{stamp}: invalid survey resources")
        info = dict(info,authoring_identity=(cold["inputs"],cold["sha256"]))
    if not attempt:
        require("cases" not in data and not data["first"]["cache_hit"], f"{stamp}: expected one cold plan")
        return [(info,data["first"])]
    rows = data.get("cases",[])
    require(len(rows)==len(batch) and "first" not in data, f"{stamp}: missing or extra plan")
    output = []
    for case, (recipe,version,seed) in zip(rows,batch,strict=True):
        require(case.get("scenario")==[recipe,version,seed] and not case["plan"]["cache_hit"],
                f"{stamp}: wrong case or hot cache")
        output.append((dict(info,recipe=recipe,generator=version,seed=seed),case["plan"]))
    return output


def read(stamp, batch):
    info = runner.source_receipt(stamp)
    result = info["result"]
    require(result["passed"] and result["private_desktop"] and result["runtime_slot"]["qualified"]
            and not result["changed"] and not result["resources"]["exceeded"]
            and not result["live_storage"]["reason"], f"{stamp}: disqualified survey")
    data = json.loads((runner.storage.REPORTS / stamp / "results.json").read_bytes())
    return unpack(info, data, batch)


def compare(identity, case, rows):
    require(len(rows)==3, "Need two controls and a candidate")
    recipe, version, seed = case
    records = [r for r,_ in rows]
    original, repeat, trial = [v for _,v in rows]
    require([r["config"] for r in records] == ["library","library","debug"] and
            [r["enabled"] for r in records] == [False,False,True], "Wrong site selections")
    keys = ("build","engine","libraries","inputs","marker","support","providers","changed_native")
    for record in records:
        require(record.get("authoring_identity")==records[0].get("authoring_identity"),
                "Survey authoring inputs changed")
        require((record["identity"],record["recipe"],record["generator"],record["seed"]) ==
                (identity,recipe,version,seed), "Different scenario")
        require(all(record[key]==records[0][key] for key in keys), "Survey inputs changed")
    if any("layout_refusal" in data for _,data in rows):
        require(all(r.get("diagnose_layout") is True for r in records),
                "A failed regional layout cannot pass ordinary survey")
        reason = original.get("layout_refusal",{})
        required = {"reason","attempts","street_candidates","road_rejections","lot_rejections",
                    "best_missing","grid_rejections"}
        require(set(reason)==required and reason["reason"].endswith("No complete terrain-fitting layout in bounded search")
                and all(v=={"cache_hit":False,"layout_refusal":reason} for _,v in rows),
                "Regional layout refusal differs between the two controls and the candidate")
        return "Unavailable with or without the Place | "+reason["reason"]
    require(original["digest"]==repeat["digest"] and not original["fit"] and not repeat["fit"],
            "Unstable control or an existing marker")
    for label in ("ordinary","roads","lake_audit"):
        require(original[label]==repeat[label]==trial[label], "Changed original "+label)
    fit = trial["fit"]
    require(bool(fit) != bool(trial["skipped"]), "Expected either a placement or a reason")
    for label in ("places","buildings"):
        require(original[label]==repeat[label] and trial[label]==original[label]+int(bool(fit)),
                "Inconsistent "+label)
    if fit:
        require(fit["ok"] and fit["rotation"] in range(4) and fit["attempts"]>0,
                "Invalid placement result")
        return (f"{fit['entrance']} | turn {fit['rotation']} | attempts {fit['attempts']} | "
                f"cut {fit['max_cut']:.2f} m | fill {fit['max_fill']:.2f} m")
    return "Skipped | "+trial["skipped"]


def run(args):
    catalogue = check.catalogue()[0]
    spec = next((s for s,_,_ in recipes.inputs(catalogue) if s["id"]==args.identity), None)
    require(spec is not None, "Select a compiled Place")
    jobs = cases(spec,args.recipe,args.seed)
    parser = argparse.ArgumentParser()
    runner.setup(parser)
    batches = group(jobs,args.separate)
    if args.receipts:
        require(not args.preview and len(args.receipts)==3*len(batches) and
                sorted(set(args.receipts))==args.receipts, "Supply every receipt once in execution order")
    unavailable = 0
    for index, batch in enumerate(batches):
        name, version, seed = batch[0]
        stamps = []
        for config in ("library","library","debug"):
            job = [args.identity, "survey", "--recipe",name, "--generator",str(version),
                   "--seed",str(seed), "--config",config]
            if args.diagnose_layout:
                job.append("--diagnose-layout")
            if len(batch)>1:
                for scenario,_,number in batch:
                    job.extend(["--survey-case",scenario+"/"+str(number)])
            if args.preview:
                print("integrate",*job)
            elif not args.receipts:
                proof = runner.execute_review(parser.parse_args(job))
                require(proof["result"]["passed"], "Failed survey "+proof["utc"])
                stamps.append(proof["utc"])
        if args.preview:
            continue
        if args.receipts:
            stamps = args.receipts[3*index:3*index+3]
        print("Receipts",*stamps,flush=True)
        arms = [read(stamp,batch) for stamp in stamps]
        for case,rows in zip(batch,zip(*arms,strict=True),strict=True):
            require(all(r.get("diagnose_layout",False)==args.diagnose_layout for r,_ in rows),
                    "Do not mix layout diagnostics with ordinary surveys")
            outcome = compare(args.identity,case,rows)
            info = rows[-1][1]
            if "layout_refusal" in info:
                unavailable += 1
            suffix = " | "+str(info["roads"])+" road entries" if "roads" in info else ""
            print(case[0],case[1],"seed",case[2],"|",outcome+suffix,flush=True)
    if unavailable:
        print("Unbuildable regions",unavailable,"of",len(jobs),"| No placement or acceptance for these cases.")
        return 2
    return 0
