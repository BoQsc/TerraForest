# SPDX-License-Identifier: 0BSD
"""Run the same two controls and three paired comparisons for any compiled Place."""
import argparse
import cost_review
from play_review import GENERATORS
from recipes import require
import runtime_review as runner
from review_metrics import ROUTE_ORDER

# Each phase uses the normal protected child and a new receipt. Compare the
# entire interval afterward so a failed run cannot disappear from a pair.
ORDER = "AAABABAB"
NATIVE = {"placement": "structures/prefab_transaction.cpp",
          "scatter": "world_runtime/place_grounds.cpp"}


def setup(parser):
    parser.add_argument("identity")
    parser.add_argument("mode", choices=("compat", "providers", "fixtures", "catalogue", *NATIVE, "replay", "validate", "limits"))
    parser.add_argument("--config", choices=("release", "debug"), default="debug")
    parser.add_argument("--recipe", choices=GENERATORS, help="Regional preset for validate")
    parser.add_argument("--seed", type=int, help="Generation seed for validate (default 1703)")
    parser.add_argument("--reference", action="store_true", help="Use installed native libraries as the validate control")
    parser.add_argument("--bench-core", type=int, help="Optional logical core for CPU-only benchmarks")
    parser.add_argument("--control-build", help="Retained build before a native change")
    parser.add_argument("--providers", choices=("existing", "counted", "world"))
    parser.add_argument("--support", choices=("existing", "revised"))
    parser.add_argument("--checkpoints", nargs=2, metavar=("BEFORE", "AFTER"), help="Earlier pre-library checkpoints")
    parser.add_argument("--inspections", nargs=2, metavar=("BEFORE", "AFTER"),
                        help="Read-only trips through two runner-owned saves of the same Place")
    parser.add_argument("--route-msaa", choices=(4,8), type=int,
                        help="Override multisampling on both read-only checkpoints")
    parser.add_argument("--source", help="Successful private replay profile with a warm graphics cache")
    parser.add_argument("--preview", action="store_true", help="Print all launches without running Godot")


def commands(args):
    control = args.control_build
    replay = args.mode == "replay"
    generation = args.mode == "validate"
    if generation:
        require(args.recipe and args.config=="debug" and args.bench_core is None,
                "Generation needs --recipe and two debug readers on the normal CPU set")
        require(args.seed is None or 0<=args.seed<=2147483647,"Invalid generation seed")
    else:
        require(args.recipe is None and args.seed is None and not args.reference,
                "--recipe, --seed and --reference apply only to validate")
    require(bool(control) == (args.mode in NATIVE or args.mode in ("catalogue","limits")), "Supply a control build only for a native pair")
    archived = args.checkpoints is not None
    ordinary = args.inspections is not None
    require(archived + ordinary == int(replay) and bool(args.source) == archived,
            "Choose --inspections, or --checkpoints with the original warm --source, for replay only")
    require(args.mode != "providers" or args.providers is None, "Registration varies between provider runs")
    require(args.bench_core is None or not replay and 0 <= args.bench_core < 64, "Use a logical CPU for CPU checks only")
    require(archived or args.route_msaa is None, "Multisampling is only available on a legacy replay")
    if replay:
        pair = args.inspections if ordinary else args.checkpoints
        require(pair[0] != pair[1], "Select distinct route variants")
    commands = []
    for phase in (ROUTE_ORDER if replay else ORDER):
        before = phase == "A"
        config = "reference" if args.mode=="compat" and before else args.config
        if generation and before:
            config = "reference" if args.reference else "library"
        job = [args.identity, "travel" if ordinary else args.mode, "--config", config]
        if generation:
            job += ["--recipe", args.recipe, "--generator", str(GENERATORS[args.recipe]),
                    "--seed", str(args.seed if args.seed is not None else 1703)]
        if args.mode=="limits":
            # Use a known buildable plateau for the full-width positive test.
            # Steeper regions legitimately decline the same footprint.
            job += ["--recipe", "island", "--generator", str(GENERATORS["island"]), "--seed", "1703"]
        if args.support:
            job += ["--support", args.support]
        if args.providers:
            job += ["--providers", args.providers]
        if args.bench_core is not None:
            job += ["--bench-core", str(args.bench_core)]
        if args.mode=="providers":
            job += ["--providers", "existing" if before else "world"]
        elif args.mode=="fixtures":
            job += ["--object-profiles", "original" if before else "compiled"]
        elif args.mode=="limits" and before:
            job += ["--control-build", control]
            for name in cost_review.LIMIT_SOURCES:
                job += ["--changed-native", name]
        elif args.mode=="catalogue" and before:
            # One schema header is part of every structures TU's build key.
            job += ["--control-build", control]
            for name in cost_review.catalogue_sources():
                job += ["--changed-native", name]
        elif args.mode in NATIVE and before:
            job += ["--control-build", control, "--changed-native", NATIVE[args.mode]]
        elif ordinary:
            job += ["--source", args.inspections[0 if before else 1], "--snapshot"]
        elif archived:
            job += ["--checkpoint", args.checkpoints[0 if before else 1], "--source", args.source]
            if args.route_msaa is not None:
                job += ["--route-msaa",str(args.route_msaa)]
        commands.append(job)
    return commands


def check_inspections(args):
    """Check both independent inputs before starting any of the eight trips."""
    import json
    from types import SimpleNamespace
    wanted = SimpleNamespace(mode="travel",config=args.config)
    common = None
    sources = set()
    for stamp in args.inspections:
        row = runner.source_receipt(stamp)
        require(row["identity"]==args.identity and row["mode"]=="inspect" and row["result"]["passed"],
                "Both snapshots need successful inspections of the selected Place")
        profile = row["profile"]
        slot,_ = runner.browser_slot("travel",profile,row,args.config)
        files = runner.world_files(profile,slot)
        runner.check_snapshot(wanted,row,runner.native.hash_record(files))
        # Keep the original receipt seal, including the slot prefix, but
        # two differently named copies cannot count as two designs.
        content = runner.native.hash_record({name[len(slot):]:value for name,value in files.items()})
        require(content not in sources, "The two inputs describe an identical saved world")
        sources.add(content)
        data = json.loads((runner.storage.REPORTS/stamp/"results.json").read_bytes())
        key = ([row[k] for k in ("engine","seed","generator","recipe","marker")],
               [data[k] for k in ("navigation","places","roads","loaded","marker","basis")],
               data.get("opened",{}), data.get("removed"))
        require(common is None or key==common, "Different region, site orientation, saved props or door state")
        common = key


def run(args, *, replay_conditions=None):
    require(replay_conditions is None or args.mode=="replay" and not args.preview,
            "External measurements require a protected replay")
    parser = argparse.ArgumentParser()
    runner.setup(parser)
    jobs = commands(args)
    progress = None
    if args.mode=="replay" and not args.preview:
        if args.inspections:
            require(replay_conditions is None, "Use ordinary conditions for a saved-world trip")
            check_inspections(args)
        from trip_cost import ReplayProgress
        progress = ReplayProgress()
    stamps = []
    for phase, job in zip(ROUTE_ORDER if args.mode=="replay" else ORDER, jobs, strict=True):
        step = parser.parse_args(job)
        print(phase, "integrate", *job, flush=True)
        if args.preview:
            continue
        proof = runner.execute_review(step, replay_conditions=replay_conditions)
        stamps.append(proof["utc"])
        require(proof["result"]["passed"], f"Stopped on failed receipt {stamps[-1]}")
        if progress is not None:
            rows = cost_review.series(args.identity,stamps[-1],stamps[-1])
            progress.accept(phase,*rows[0])
    if stamps:
        if args.mode=="validate":
            import check
            import recipes
            import generation_comparison
            spec = next(s for s,_,_ in recipes.inputs(check.catalogue()[0]) if s["id"]==args.identity)
            print("Review again with author.py audit", args.identity, *stamps)
            print(generation_comparison.report(spec,stamps,strict=True))
            return 0
        print("Review again with author.py cost", args.identity, stamps[0], stamps[-1])
        rows = cost_review.series(args.identity, stamps[0], stamps[-1])
        require([r["utc"] for r,_ in rows] == stamps, "Another matching run occurred inside the interval")
        print(cost_review.describe(rows))
    return 0
