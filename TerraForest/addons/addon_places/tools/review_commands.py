# SPDX-License-Identifier: 0BSD
"""Private native review commands for the Places authoring CLI."""
import json
import sys
import check
import recipes

ACTIONS = ("stage", "play", "survey", "benchmark", "integrate", "verify", "compare", "travel", "audit", "cost", "status")


def setup(sub):
    verify = sub.add_parser("verify", help="Repeat the original multi-site fixture with its optional local banks adapter")
    verify.add_argument("identities", nargs="*", help="Stable Place IDs. Omit for a stock fixture check with --kiosk or --cellar.")
    verify.add_argument("--build", help="Pin a verified private runtime. Otherwise match the current sources.")
    inputs = verify.add_mutually_exclusive_group()
    inputs.add_argument("--seed", type=int, default=1703)
    inputs.add_argument("--all-seeds", action="store_true", help="Run each seed in the selected review recipes once")
    verify.add_argument("--recorded", action="store_true", help="Check the latest matching receipts only. Never launch Godot.")
    verify.add_argument("--generator", type=int, default=35)
    verify.add_argument("--kiosk", action="store_true", help="Add an in-memory stock surface test beside the selection")
    verify.add_argument("--cellar", action="store_true", help="Include a disposable stock buried room in the same check")
    compare = sub.add_parser("compare", help="Verify matched game captures and print a local interactive comparison link")
    compare.add_argument("identity")
    compare.add_argument("captures", nargs="+", help="Revised report folders, in order. Include full captures before partial updates.")
    travel = sub.add_parser("travel", help="Read the complete series between two recorded Place trips")
    travel.add_argument("identity")
    travel.add_argument("first", help="First original trip directory")
    travel.add_argument("last", help="Last trip directory, inclusive")
    cost = sub.add_parser("cost", help="Compare protected operation or motion series over an inclusive receipt range")
    cost.add_argument("identity")
    cost.add_argument("first")
    cost.add_argument("last", nargs="?", help="Omit for one inspection or journey")
    audit = sub.add_parser("audit", help="Compare signed generation outputs from two controls and staged runs")
    audit.add_argument("identity")
    audit.add_argument("receipts", nargs="+", help="Successful validate receipt names, oldest first")
    status = sub.add_parser("status", help="Show the latest local evidence and changes since each check")
    status.add_argument("identity")
    status.add_argument("--recipe", choices=("expedition","island","metropolis"))
    status.add_argument("--seed", type=int)
    stage = sub.add_parser("stage", help="Build and verify private debug and release libraries without installing them")
    stage.add_argument("--reuse", help="Retained build key to share verified, unchanged libraries")
    play = sub.add_parser("play", help="Verify a Place through the normal browser, switches, gameplay and reload")
    if len(sys.argv)>1 and sys.argv[1] == "play":
        import play_review
        play_review.setup(play)
    survey = sub.add_parser("survey", help="Compare maps across a Place's seeds and supported recipes without saves")
    if len(sys.argv)>1 and sys.argv[1] == "survey":
        import survey_review
        survey_review.setup(survey)
    benchmark = sub.add_parser("benchmark", help="Run two controls and three alternating Places comparisons")
    if len(sys.argv)>1 and sys.argv[1] == "benchmark":
        import benchmark as driver
        driver.setup(benchmark)
    integration = sub.add_parser("integrate", help="Check ordinary world creation and restoration in a private profile")
    if len(sys.argv)>1 and sys.argv[1] == "integrate":
        import runtime_review
        runtime_review.setup(integration)


def run(args):
    # Load runner dependencies only for the requested operation.
    if args.action == "stage":
        import stage_runtime
        return stage_runtime.stage(args.reuse)
    if args.action == "play":
        import play_review
    elif args.action == "survey":
        import survey_review
    elif args.action == "benchmark":
        import benchmark as driver
    if args.action in ("play","survey","benchmark"):
        # Reuse only unchanged, watched subtrees between launches.
        # Each individual job still admits its own budget and acquires
        # and releases profiling ownership independently.
        from storage_scan_session import scan_session
        with scan_session():
            if args.action == "play":
                return play_review.run(args)
            if args.action == "survey":
                return survey_review.run(args)
            return driver.run(args)
    if args.action == "integrate":
        import runtime_review
        return runtime_review.run(args)
    if args.action == "verify":
        import review_pack
        return review_pack.run(args)
    rows, _ = check.catalogue()
    if args.action in ("compare", "travel", "audit", "cost"):
        for spec, _, folder in recipes.inputs(rows):
            if spec["id"] == args.identity:
                if args.action == "cost":
                    import cost_review
                    print(cost_review.describe(cost_review.series(spec["id"], args.first, args.last or args.first)))
                elif args.action == "audit":
                    import generation_comparison
                    print(generation_comparison.report(spec, args.receipts))
                elif args.action == "travel":
                    import travel
                    print(travel.report(folder, args.first, args.last))
                else:
                    import comparison
                    print(comparison.link(spec, folder, args.captures))
                return
        raise ValueError(f"No world recipe for {args.identity}")
    if args.action == "status":
        import review_status
        items = recipes.inputs(rows)
        for spec, _, folder in items:
            if spec["id"] == args.identity:
                print(review_status.describe(items, spec, recipes.LIB / folder, args.recipe, args.seed))
                return
        raise ValueError(f"No world recipe for {args.identity}")
