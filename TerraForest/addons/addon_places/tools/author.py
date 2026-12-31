# SPDX-License-Identifier: 0BSD
"""Author, compile and review Places with the protected game runner."""
import argparse
import json
import sys
import admission
import capacity
import check
import recipes
import encounters


def draft(identity, title, source, marker):
    _, _, cells = recipes.prefab(source)
    recipes.require(all(recipes.stock_word(word) for word in cells.values()), "Invalid surface block")
    left, right = min(x for x, _, _ in cells), max(x for x, _, _ in cells)+1
    rear, front = min(z for _, _, z in cells), max(z for _, _, z in cells)+1
    width = max(3, -left+1, right+1)
    recipes.require(width <= capacity.PAD_HALF_WIDTH,
                    f"Recenter the building within the {2*capacity.PAD_HALF_WIDTH} m lot width, including margins")
    # Keep one metre beyond each wall, including the front walk.
    return {"schema": 1, "license": "CC0-1.0", "id": identity, "revision": 1, "marker": marker,
            "label": title, "description": title, "minimum_generator": 29,
            "terrain": {"pad": [rear-1, front+1, 0, width, 8, 6],
                        "approach": [front, front+10, 0, 3, 8, 6]}}


def start(args):
    prefix, group, key = args.identity.split(".")
    library = recipes.LIB
    groups = {r["id"] for r in check.read(library / "index.json")["groups"]}
    recipes.require(prefix == "place" and group in groups and recipes.KEY.fullmatch(key),
                    "Use place.<collection>.<key> in an indexed collection")
    folder = library / group / key
    target = folder / "world.json"
    building = folder / "building.tres"
    recipes.require(folder.resolve() == folder and building.resolve() == building and building.is_file(),
                    f"Supply the script-free prefab at {building}")
    recipes.require(not target.exists() and not target.is_symlink() and not (folder / "site.gd").exists()
                    and not (folder / "site.tres").exists(),
                    "A recipe already owns this folder")
    index = library / group / "index.json"
    recipes.require(index.resolve() == index, "Invalid collection path")
    rows = check.read(index)
    old = next((r for r in rows if r["key"] == key), None)
    if old is not None:
        recipes.require(old["reader"] == "prefab" and old["source"] == building.relative_to(recipes.ROOT).as_posix(),
                        "This entry is already owned by a different reader")
        row = old
    else:
        recipes.require(args.title and len(rows) < 128, "New entries require --title and a free collection slot")
        row = dict(key=key, title=args.title, reader="prefab", source=building.relative_to(recipes.ROOT).as_posix())
    existing = [check.read(p) for p in library.glob("*/*/world.json")]
    markers = {item["marker"] for item in existing}
    recipes.require(len(existing) < 32 and key not in {item["id"].split(".")[-1] for item in existing},
                    "Duplicate model namespace or full site catalogue")
    marker = args.marker if args.marker is not None else next(i for i in range(7200, 8000) if i not in markers)
    recipes.require(marker not in markers, f"Marker {marker} already in use")
    spec = draft(args.identity, row["title"], building.read_bytes(), marker)
    recipes.validate(args.identity, row, spec, folder)
    print(f"{args.identity} - {recipes.connection_notice(spec)}", file=sys.stderr)
    print(f"{args.identity} - {encounters.notice(None)}", file=sys.stderr)
    text = json.dumps(spec, indent=2, ensure_ascii=False) + "\n"
    if not args.write:
        print("Preview only. Review +Z orientation, pad dimensions, gate and marker text before building.")
        print(text)
        return
    with target.open("x", encoding="utf-8", newline="\n") as stream:
        stream.write(text)
    if old is None:
        rows.append(row)
        index.write_text(json.dumps(rows, indent=2, ensure_ascii=False)+"\n", encoding="utf-8", newline="\n")
    print(f"Drafted {target}. Edit it, then use author.py build --write. Spawning remains off.")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest="action", required=True)
    sub.add_parser("footprint", help="Separate one Place folder from all private test storage, in bytes").add_argument("identity")
    slots = sub.add_parser("capacity", help="Project shared light sources for active sites and optional drafts")
    slots.add_argument("identities", nargs="*", help="Include these candidates alongside all active Places")
    new = sub.add_parser("new", help="Derive the initial pad and approach from a local building.tres")
    new.add_argument("identity")
    new.add_argument("--title")
    new.add_argument("--marker", type=int)
    new.add_argument("--write", action="store_true", help="Add recipe and any missing generation index row")
    sub.add_parser("encounters", help="List encounter slots, empty decisions and omissions for all world recipes")
    sub.add_parser("connections", help="List road requirements, missing links and off-road reasons for all world recipes")
    sub.add_parser("check", help="Check all sources and detect stale compiled assets")
    build = sub.add_parser("build", help="Verify or regenerate the runtime registry and compact prefabs")
    build.add_argument("--write", action="store_true", help="Write changed generated sources")
    sub.add_parser("show", help="Inspect one entry and its world recipe").add_argument("identity")
    sub.add_parser("scope", help="Identify changed Places systems and checks for one design").add_argument("identity")
    sub.add_parser("candidate", help="Print the asset fingerprint and a disabled decision template").add_argument("identity")
    sub.add_parser("list", help="List all generations and their runtime recipes")
    # The standalone workshop can author and validate recipes before any
    # native bridge is installed. Expose private checks only with their runner.
    review = (recipes.LIB / "tools/review_commands.py").is_file()
    if review:
        import review_commands
        review_commands.setup(sub)
    args = parser.parse_args()
    try:
        if review and args.action in review_commands.ACTIONS:
            return review_commands.run(args)
        if args.action == "new":
            return start(args)
        writing = args.action == "build" and args.write
        if args.action == "encounters":
            items = recipes.inputs(check.catalogue(verify_recipes=False)[0])
            missing = False
            for spec, _, folder in items:
                home = recipes.LIB / folder
                plan = encounters.sheet(home)
                print(f"{spec['id']} - {encounters.notice(plan)}")
                missing |= plan is None
                if (home/"encounters.preview.json").exists():
                    print(f"{spec['id']} (preview only) - {encounters.notice(encounters.sheet(home, True))}")
            recipes.outputs(items)
            recipes.outputs(items, preview_encounters=True)
            return int(missing)
        if args.action == "connections":
            # Make omissions visible even when the changed design has stale bindings.
            rows, _ = check.catalogue(verify_recipes=False)
            missing = False
            for spec, row, folder in recipes.inputs(rows):
                print(f"{spec['id']} - {recipes.connection_notice(spec)}")
                preview = recipes.preview_connection(recipes.LIB / folder, row, spec)
                if preview:
                    print(f"{spec['id']} (preview only) - {preview}")
                missing |= recipes.connection(spec) == "missing"
            return int(missing)
        rows, groups = check.catalogue(build=writing)
        if args.action in ("build", "check"):
            for spec, _, folder in recipes.inputs(rows):
                print(f"{spec['id']} - {recipes.connection_notice(spec)}")
                print(f"{spec['id']} - {encounters.notice(encounters.sheet(recipes.LIB / folder))}")
        if args.action in ("build","check") and recipes.has_runtime():
            # Read the just-generated registry, including relative site links.
            tools = str(recipes.ROOT / "tools")
            if tools not in sys.path:
                sys.path.insert(0,tools)
            import build_startup_index
            build_startup_index.synchronize(write=writing)
        if args.action == "footprint":
            sys.path.insert(0, str(recipes.ROOT / "tools"))
            import footprint
            print(json.dumps(footprint.measure(recipes.ROOT, recipes.LIB, rows, args.identity), indent=2))
            return
        if args.action == "capacity":
            items = recipes.inputs(rows)
            result = capacity.plan(items, recipes.LIB, None if recipes.has_runtime() else recipes.outputs(items),
                                   capacity.bundled(recipes.ROOT), args.identities)
            print(json.dumps(capacity.preview(result, items), indent=2))
            capacity.require_fit(result)
            return
        if args.action == "scope":
            import scope
            print(json.dumps(scope.describe(recipes.inputs(rows), args.identity), indent=2))
            return
        if args.action == "candidate":
            items = recipes.inputs(rows)
            files = recipes.outputs(items)
            for spec, _, folder in items:
                if spec["id"] == args.identity:
                    print(json.dumps(admission.describe(spec, recipes.LIB / folder, files), indent=2))
                    return
            raise ValueError(f"No world recipe for {args.identity}")
        if args.action == "show":
            print(json.dumps(rows[args.identity], indent=2, ensure_ascii=False))
        elif args.action == "list":
            for identity, row in rows.items():
                site = row.get("world")
                print(identity, row["title"], f"marker {site['marker']}" if site else row["reader"], sep="  ")
        else:
            count = sum("world" in row for row in rows.values())
            target = "runtime bindings" if recipes.has_runtime() else "authoring only"
            print(f"Places OK | {target} | {len(rows)} entries | {groups} collections | {count} world recipe{'s' if count != 1 else ''}")
    except (ValueError, KeyError, TypeError, OSError, IndexError) as exc:
        sys.exit(f"Places authoring failed: {exc}")


if __name__ == "__main__":
    raise SystemExit(main())
