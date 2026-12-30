# SPDX-License-Identifier: 0BSD
"""Run the declared seed list or check retained evidence without starting Godot."""
import hashlib
import json
import re

import recipes

require = recipes.require


def seeds(request):
    """Preserve marker order and run a seed only once across a group of Places."""
    ordered = {}
    for identity in request["sites"]:
        _, group, name = identity.split(".")
        review = recipes.LIB / group / name / "review.json"
        values = json.loads(review.read_bytes())["seeds"] if review.is_file() else (1703, 42, 0)
        ordered.update(dict.fromkeys(values))
    return list(ordered) if request["sites"] else [1703, 42, 0]


def latest(folder, pattern, requests, build):
    records = {}
    wanted = {r["seed"]: r for r in requests}
    for path in sorted(folder.glob("*/run.json"), reverse=True):
        if not re.fullmatch(pattern, path.parent.name):
            continue
        require(path.resolve() == path, f"Redirected receipt {path}")
        info = json.loads(path.read_bytes())
        key = info.get("places") or {}
        seed = key.get("seed")
        if (seed in wanted and seed not in records and info["mode"] == "places"
                and info["build"] == build and wanted[seed] == key):
            require(info["utc"] == path.parent.name, "Mismatched receipt ID")
            # A failed newer attempt must never fall back to an older success.
            records[seed] = info
        if records.keys() == wanted.keys():
            break
    missing = wanted.keys() - records.keys()
    require(not missing, f"No matching recorded review for seeds {sorted(missing)}")
    return [records[seed] for seed in wanted]


def check_result(info, data, request):
    result = info["result"]
    require(result["passed"] is True and result["private_desktop"] is True and not result["changed"]
            and result["runtime_slot"]["qualified"] and data["mode"] == "places" and data["failures"] == 0,
            "The latest private check failed or used a competing runtime")
    summary = data["pipeline"]
    names = set(request["sites"]) | {"place.test."+item for item in request["fixtures"]}
    require(summary["ok"] and summary["published"] == summary["skipped"] == len(names)
            and names == summary["sites"].keys() and summary["cells"] > 0 and summary["edits"] >= 2*len(names),
            "Partial publication, reservation or no-fit check")
    markers = set()
    lines = []
    for identity, place in summary["sites"].items():
        marker = place["marker"]
        require(marker not in markers and len(place["turns"]) == 4 and place["deck"]["ok"]
                and place["deck"]["flat"] <= .02 and place["deck"]["probes"] > 0, f"Incomplete survey for {identity}")
        markers.add(marker)
        street = place["street"]
        if "skipped" in street:
            lines.append(f"{identity} | STREET NOT TESTED | {street['skipped']}")
            continue
        require(street["ok"] and street["protected"] and abs(street["lip_gap"]-.4) < .001
                and street["probes_per_version"] == 115 and street["paving"] == 35, f"Street check failed for {identity}")
        before, after = street["max_rise_before_after"]
        lines.append(f"{identity} | marker {marker} | {place['cover']} roof samples | max step {before:.3f} -> {after:.3f} m")
    return [f"{info['utc']} | seed {request['seed']} | {summary['published']} sites | "
            f"{summary['cells']} cells | {summary['edits']} edits", *lines]


def recorded(adapter, requests, build):
    """Check current inputs against the newest matching private review for every seed."""
    logs = latest(adapter.REPORTS, adapter.STAMP, requests, build)
    lines = []
    for request, info in zip(requests, logs, strict=True):
        key = info["utc"]
        overlay = adapter.FIXTURES / key / "bindings.zip"
        data = adapter.REPORTS / key / "results.json"
        adapter.ordinary_ancestors(overlay)
        adapter.ordinary_ancestors(data)
        bundle, _ = adapter.make_bundle(build, request=request)
        require(adapter.digest(overlay) == info["bindings"] == hashlib.sha256(bundle).hexdigest(),
                f"Overlay differs from {key}")
        # A new command-line option cannot alter the historical runtime. Check
        # the actual loaded scripts, resources, shaders and native libraries.
        for name, digest in info["files"].items():
            item = recipes.ROOT / name
            if item.suffix not in (".tres", ".res", ".gd", ".gdshader", ".gdshaderinc", ".gdextension", ".dll", ".json"):
                continue
            require(item.resolve() == item and item.is_relative_to(recipes.ROOT) and adapter.digest(item) == digest,
                    f"Recorded input changed since {key} | {item.name}")
        lines.extend(check_result(info, json.loads(data.read_bytes()), request))
    print("Recorded Places checks | no launch or writes")
    print("\n".join(lines))
    return 0
