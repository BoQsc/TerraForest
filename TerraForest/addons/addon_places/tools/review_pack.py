# SPDX-License-Identifier: 0BSD
"""Select a set of compiled Places for *one* protected, headless review.

The caller supplies the versioned native adapter. This module never starts an
engine, changes a tracked activation switch or writes a save.
"""
import json
from pathlib import Path
import sys
import zipfile

import check
import recipes


def select(identities, seed, generator, kiosk=False, cellar=False):
    rows = check.catalogue()[0]
    entries = recipes.inputs(rows)
    requested = set(identities)
    recipes.require(requested or kiosk or cellar, "Choose a Place, --kiosk or --cellar")
    recipes.require(len(requested) == len(identities), "Specify each place once")
    recipes.require(recipes.integer(seed, 0, 2147483647) and recipes.integer(generator, 29, 38),
                    "Invalid regional seed or generator")
    selected = [item for item in entries if item[0]["id"] in requested]
    recipes.require(len(selected) == len(requested), "Every selected Place needs a world.json")
    recipes.require(all(s["minimum_generator"] <= generator for s, _, _ in selected), "Incompatible generator")
    tests = []
    for want, key, marker in ((cellar, "cellar", 7998), (kiosk, "kiosk", 7999)):
        if not want:
            continue
        recipes.require(all(s["marker"] != marker and r["key"] != key for s, r, _ in entries)
                        and not (recipes.LIB / "test" / key).exists(), f"Test {key} collides with existing content")
        tests.append(key)
    return {"sites": [s["id"] for s, _, _ in selected], "seed": seed, "generator": generator, "fixtures": tests}


def pack(archive, request):
    rows = check.catalogue()[0]
    # A stock check starts with no authored recipes in the private index.
    # This exercises the ordinary block path without preloading a candidate.
    recipes.require(request["sites"] or request["fixtures"], "Empty private review")
    entries = recipes.inputs(rows) if request["sites"] else []
    sources = [Path(__file__), recipes.LIB / "tools/check.py", recipes.LIB / "tools/verify_sites.gd",
               recipes.LIB / "tools/covered.py"]
    active = b"const ENABLED = true"
    off = b"const ENABLED = false"
    for spec, row, folder in entries:
        home = recipes.LIB / folder
        site = home / "site.gd"
        data = site.read_bytes()
        selected = spec["id"] in request["sites"]
        recipes.require(data.count(off)+data.count(active) == 1, "Invalid generated switch")
        # Disabled sibling recipes and the actual checkout remain unchanged.
        data = data.replace(off, active) if selected else data.replace(active, off)
        archive.writestr(zipfile.ZipInfo(site.relative_to(recipes.ROOT).as_posix()), data)
        sources.append(site)
        if selected:
            sources.extend(p for p in home.iterdir() if p.is_file() and p.suffix in
                           (".gd", ".json", ".res", ".tres", ".gdshaderinc"))
    if request["fixtures"]:
        from test_recipes import fixture_entry
        sources.append(recipes.LIB / "tools/test_recipes.py")
        for key in request["fixtures"]:
            entry, files = fixture_entry(key)
            entries.append(entry)
            for name, data in files.items():
                if name.endswith("/site.gd"):
                    data = data.replace(off, active)
                archive.writestr(zipfile.ZipInfo(name), data)
        # Discover fixtures through the exact index compiler and runtime used
        # by authored content. Never append a test lot by hand in the scene.
        entries.sort(key=lambda item: item[0]["marker"])
        archive.writestr(zipfile.ZipInfo("addons/addon_places/runtime/world_index.gd"), recipes.bindings(entries))
    selected = set(request["sites"]) | {"place.test."+key for key in request["fixtures"]}
    sites = [s["id"] for s, _, _ in entries if s["id"] in selected]
    recipes.require(len(sites) == len(selected), "Selection changed while waiting for the runtime")
    payload = dict(request, sites=sites)
    archive.writestr(zipfile.ZipInfo("addons/addon_places/test/request.json"), json.dumps(payload).encode())
    return sources


def run(args):
    # Reuse the current protected adapter, admission, exclusive runtime lease
    # and receipt lifecycle. Keep private binary paths out of authoring data.
    sys.path.insert(0, str(recipes.ROOT / "tools/block_capacity"))
    try:
        import yew_banks
        import yew_banks_build
    except ModuleNotFoundError as exc:
        if exc.name not in ("yew_banks", "yew_banks_build"):
            raise
        raise ValueError("The historical multi-site fixture needs the local banks adapter. "
                         "For a new Place use survey <id> --preview and play <id> --preview.") from exc
    import review_batch
    first = select(args.identities, args.seed, args.generator, args.kiosk, args.cellar)
    requests = [dict(first, seed=value) for value in review_batch.seeds(first)] if args.all_seeds else [first]
    build = yew_banks_build.matched_build(args.build)
    if args.recorded:
        return review_batch.recorded(yew_banks, requests, build)
    for request in requests:
        print("Private native review", request, "build", build, flush=True)
        status = yew_banks.main(["places", "--build", build], request=request)
        if status:
            return status
    return 0
