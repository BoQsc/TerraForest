# SPDX-License-Identifier: 0BSD
"""Run the standard Places review through separately admitted Godot processes.

The previous successful receipt identifies the private browser profile. No
filesystem paths, slot names, DLLs or scripts come from authoring data.
"""
import argparse
import json

import check
import recipes
import runtime_review as runner

require = recipes.require
GENERATORS = runner.GENERATORS


def setup(parser):
    parser.add_argument("identity")
    parser.add_argument("--config", choices=("installed", "debug", "release"), default="installed")
    parser.add_argument("--source", help="Existing private creation or continuation receipt")
    parser.add_argument("--recipe", choices=GENERATORS)
    parser.add_argument("--seed", type=int)
    parser.add_argument("--views", action="store_true", help="Take the recipe's in-game pictures")
    parser.add_argument("--legacy-return", action="store_true",
                        help="Save a private pre-Places world twice, then reopen in the installed game")
    parser.add_argument("--motion", action="store_true", help="Record a full approach and return with six stills")
    parser.add_argument("--tools", action="store_true", help="Exercise the declared damage target in this test world")
    parser.add_argument("--preview", action="store_true", help="Print steps and storage allowances without launching")
    parser.add_argument("--support", choices=("existing","revised"), help="Staged attachment control")
    parser.add_argument("--providers", choices=("existing","counted","world"), help="Staged component control")


def sequence(args, prior, recipe):
    if args.legacy_return:
        require(prior and prior.get("config")=="installed" and prior.get("created_with_site") is False
                and args.config!="installed", "Need an installed legacy control and a staged configuration")
    if args.config == "installed":
        require(not args.providers and not args.support, "Installed checks forbid overrides")
    if prior:
        require(prior["identity"] == args.identity and "created_with_site" in prior, "Need a Places browser receipt")
        require(args.seed in (None, prior["seed"]) and args.recipe in (None, prior["recipe"]),
                "A continuation must use the recorded world")
        if not prior["created_with_site"]:
            require(not (args.tools or args.views or args.motion), "No site visits on a pre-Places world")
            return ["inspect"]*3 if args.legacy_return else ["inspect"]
    stages = [] if prior else ["plan", "generate"]
    stages.extend(["switch","switch","interact"])
    if args.views:
        stages.append("resume")
    if args.motion:
        stages.append("travel")
    if args.tools:
        require(recipe.get("damage"), "Declare a reachable damage target in review.json")
        stages.append("damage")
    stages.append("inspect")
    return stages


def command(args, mode, seed, recipe, generator, receipt, *, returning=False):
    parser = argparse.ArgumentParser()
    runner.setup(parser)
    argv = [args.identity, mode, "--config","installed" if returning else args.config, "--seed",str(seed),
            "--recipe",recipe,"--generator",str(generator)]
    for name,value in (("--support",args.support),("--providers",args.providers),("--source",receipt)):
        if value and (not returning or name=="--source"):
            argv += [name,value]
    if mode == "resume":
        argv.append("--preview-map")
    if mode == "travel":
        argv.append("--motion-stills")
    return parser.parse_args(argv)


def audit(results, seen, mode):
    if mode=="plan":
        require(results["first"]["fit"] and results["repeat"]["cache_hit"],
                "No eligible street or reusable plan. Inspect the survey before creating a world")
        return
    for name in ("navigation","places","roads","models","marker"):
        require(results[name] == seen.setdefault(name, results[name]), f"Changed {name} during {mode}")
    link = results.get("road_connection")
    if link is not None:
        require(link.get("state") in ("connected", "intentional"),
                "Missing road connection - " + link.get("reason", "check access"))
        require(link["state"] != "intentional" or bool(link.get("reason", "").strip()),
                "Explain the intentionally disconnected entrance")
    if mode=="switch":
        require(results["library_at_start"] != results["library_at_exit"], "Library toggle failed")
    if mode=="interact":
        require(results["ticks"] > 0 and results["route"], "No on-foot round trip")
    if mode=="damage":
        require(results.get("repaired"), "The tool did not reach its target")
    if mode=="resume":
        require(results.get("pictures"), "No in-game views")
        require(results.get("preview",{}).get("marker")==results["marker"], "Browser and saved entrance differ")
        require(not results.get("wild_cover",{}).get("blocked"), "Wild roots on the approach")


def legacy_audit(original, results, returning):
    for name in ("navigation","places","roads","marker"):
        require(results[name]==original[name], "Legacy world changed "+name)
    if returning:
        require(results["models"]==original["models"],"Original catalogue did not come back")
    else:
        require(results["models"]>=original["models"],"Lost a registered model")
    surfaces=results["surfaces"]
    require(surfaces["compiled"]==len(surfaces["present"]) and
            (surfaces["present"] or surfaces["loaded"]==surfaces["base"]), "Unexpected terrain shader")
    if original.get("surfaces"):
        require(original["surfaces"]["loaded"]==surfaces["loaded"], "Terrain finish changed on old world")


def run(args):
    rows = check.catalogue()[0]
    choices = [(s, recipes.LIB / name) for s, _, name in recipes.inputs(rows) if s["id"] == args.identity]
    require(len(choices)==1, "Choose one compiled Place")
    spec, home = choices[0]
    plan = home / "review.json"
    recipe = json.loads(plan.read_bytes()) if plan.is_file() else {}
    first = args.source
    prior = runner.source_receipt(first) if first else None
    stages = sequence(args, prior, recipe)
    region = prior["recipe"] if prior else args.recipe or "island"
    seed = prior["seed"] if prior else args.seed if args.seed is not None else recipe.get("seeds",[1703])[0]
    version = prior["generator"] if prior else GENERATORS[region]
    require(0 <= seed <= 2147483647 and version >= spec["minimum_generator"], "Unsupported seed or generator")
    if not prior and args.config=="installed":
        require(b"const ENABLED = true" in (home/"site.gd").read_bytes(),
                "World admission pending. Use a staged configuration to evaluate this candidate")
    display=stages[:-1]+["inspect (installed)"] if args.legacy_return else stages
    print(f"{spec['label']} | {args.config} | {region} {version} | seed {seed} | " + " -> ".join(display))
    if args.preview:
        for step in stages:
            limits = (runner.storage.HEADLESS | runner.storage.RENDER)[step]
            print(f"{step} | reserve per launch in MiB for reports / scratch / worlds {limits}")
        return 0
    seen = {}
    if prior:
        result = json.loads((runner.storage.REPORTS / first / "results.json").read_bytes())
    if prior and prior["created_with_site"]:
        audit(result, seen, "source")
        require(not result.get("removed") or not args.tools, "This test world already contains a removal")
    for index,mode in enumerate(stages):
        returning=args.legacy_return and index+1==len(stages)
        step = command(args, mode, seed, region, version, first, returning=returning)
        proof = runner.execute_review(step)
        if not proof["result"]["passed"]:
            print("Stopped at", mode, proof["utc"])
            return 1
        first = proof["utc"]
        runner.source_receipt(first)
        data = json.loads((runner.storage.REPORTS / first / "results.json").read_bytes())
        if data.get("prefab"):
            design=data["prefab"]
            print(f"{len(design['shapes'])} distinct shapes in {design['cells']} cells "
                  f"({design['below_origin']} below the origin), {design['attachments']} authored props")
        if prior and not prior["created_with_site"]:
            legacy_audit(result, data, returning)
        if not returning:
            audit(data, seen, mode)
    print("Completed review", first, "in private storage. Review the evidence before admission.")
    return 0
