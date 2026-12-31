# SPDX-License-Identifier: 0BSD
"""Read the pinned private receipts. No new saves, output or Godot process."""
import hashlib
import json
from pathlib import Path
import struct

ROOT = Path(__file__).resolve().parents[2]
REPORTS = ROOT / "reports/checks"
CONTROLS = ("20261228T181746823969Z", "20261228T181940392800Z")
REGIONS = ("20261228T181357880639Z", "20261228T182202783953Z")
LEGACY = ("20261228T181947736292Z", "20261228T182021466995Z",
          "20261228T182202652140Z", "20261228T182253326856Z")
CHECKPOINT = "20261228T182326003246Z"
FIXTURE = "cb41154e3f0620bb713f"


def require(condition, detail):
    if not condition:
        raise ValueError(detail)


def read(key):
    folder = REPORTS / key
    run = json.loads((folder / "run.json").read_bytes())
    require(run["result"]["passed"] and run["result"]["private_desktop"], key)
    data = json.loads((folder / "results.json").read_bytes())
    require(not data.get("failures"), key)
    return data


def verify_archive(expected):
    path = ROOT / ".build/block_capacity/hollow_yew" / FIXTURE / "checkpoints" / CHECKPOINT / "region.trw"
    require(path.stat().st_size == expected["archive_size"] <= 118 * 2**20, "Unexpected archive size")
    buffer = memoryview(path.read_bytes())
    require(hashlib.sha256(buffer).hexdigest() == expected["file_sha256"], "Checkpoint differs from publication")
    require(struct.unpack_from("<8sII", buffer) == (b"TFWORLD1", 1, 4), "Archive header")
    checksum = hashlib.sha256(buffer[8:16])
    checksum.update(buffer[48:])
    require(checksum.digest() == buffer[16:48], "Archive table digest")
    cursor = 48
    for name in ("generated_region", "structures", "terrain", "world_recipe_v1"):
        n, size = struct.unpack_from("<II", buffer, cursor)
        cursor += 8
        require(n == len(name) and buffer[cursor:cursor+n] == name.encode(), name)
        cursor += n
        require(size > 0 and size <= len(buffer)-cursor, name)
        if name in ("structures", "terrain"):
            field = "structure" if name == "structures" else name
            require(hashlib.sha256(buffer[cursor:cursor+size]).hexdigest() == expected[field], name)
        cursor += size
    require(cursor == len(buffer), "Unexpected archive tail")


def verify_replay():
    published = json.loads((REPORTS / CHECKPOINT / "run.json").read_bytes())
    for key, checks, render in (("20261228T191257549839Z", 187, False),
                                ("20261228T191656530145Z", 169, True)):
        data = read(key)
        folder = REPORTS / key
        run = json.loads((folder / "run.json").read_bytes())
        require("--reopen-yew=" + CHECKPOINT in run["command"] and run["fixture"] == FIXTURE
                and run["files"] == published["files"] and run["engine"] == published["engine"],
                "Unexpected replay inputs")
        require(data["checks"] == checks and run["result"]["isolated_render"] == render,
                "Incorrect replay mode")
        if not render:
            continue
        require(set(data["views"]) == {"grounds", "cemetery", "descent", "nave"}, "Missing views")
        for label, view in data["views"].items():
            image = (folder / (label + ".jpg")).read_bytes()
            require(hashlib.sha256(image).hexdigest() == view["jpeg"], "Capture changed")
            require(all(len(view[field]) == 32 for field in ("cpu", "gpu", "interval")),
                    "Timing samples")
            pool = view["resident"]
            require(pool["capacity"] == 4 and pool["sources"] == 3
                    and pool["active"] == (0 if label == "grounds" else 4), "Lamp selection")


def verify_gameplay(save):
    batch_id = "20261228T194214465404Z"
    batch = read(batch_id)
    root = REPORTS / batch_id
    receipt = json.loads((root / "run.json").read_bytes())
    original = json.loads((REPORTS / CHECKPOINT / "run.json").read_bytes())
    path = "addons/structures/bin/structures.windows.template_debug.x86_64.dll"
    installed_files = {name.replace("\\", "/"): value for name, value in receipt["files"].items()}
    rejected = REPORTS / "20261228T193741148530Z"
    previous = json.loads((rejected / "results.json").read_bytes())
    require(not json.loads((rejected / "run.json").read_bytes())["result"]["passed"],
            "Keep the failed identity check")
    require(batch["source_digest"] == previous["digest"] and batch["digest"] == save["plan"]
            and batch["mounted"] == original["files"][path]
            and batch["installed"] == installed_files[path], "Plan identity")
    placement = batch["publication"]
    require(batch["props"] == 103 and batch["watchtowers"] == 2 and batch["homes"] == 50
            and placement["ok"] and placement["buildings"] == 51 and placement["cells"] == 84573
            and placement["checks"][-1]["soil_cover"] == 2640 and batch["snapshot"] == previous["snapshot"],
            "Settlement publication")
    for key in ("20261228T193711627043Z", "20261228T193954775783Z"):
        data = read(key)
        folder = REPORTS / key
        proof = json.loads((folder / "run.json").read_bytes())
        require(proof["prior"] == CHECKPOINT and proof["result"]["isolated_render"]
                and proof["engine"] == original["engine"] and data["props"] == 103
                and data["models"] == 152 and data["horizon"]["ready"]
                and data["horizon"]["rendered"] == 103, "Game scene")
        require(set(data["views"]) == {"player", "gate", "courtyard", "grounds", "stairs", "crypt"},
                "Missing game scene views")
        for label, view in data["views"].items():
            image = (folder / (label + ".jpg")).read_bytes()
            require(view["size"] == "(1920, 1080)" and hashlib.sha256(image).hexdigest() == view["hash"]
                    and view["lights"]["capacity"] == 4 and view["lights"]["sources"] == 8,
                    "Unexpected game scene capture")


def generation_run(key, control):
    data = read(key)
    run = json.loads((REPORTS / key / "run.json").read_bytes())
    proof = run["result"]
    if key != "20261228T194518915842Z":
        timing = proof["process_observer"]
        require(timing["passed"] and timing["user_us"] > 0 and timing["kernel_us"] > 0,
                "CPU observation")
    require(not proof["isolated_render"] and "--temporary" in run["command"], "Isolated task")
    require(("--yew-control" if control else "--yew-generate") in run["command"], "Task mode")
    require(data["published"] and data["props"] == (0 if control else 103)
            and data["places"] == (17 if control else 18) and data["roads"] == 3608
            and data["models"] == (136 if control else 152), "World contents")
    if not control:
        require(data["marker"] == "(1784.0, 50.0, 1011.0)", "Marker position")
    folder = ROOT / ".build/block_capacity/hollow_yew" / FIXTURE / "scene_review/generation" / key
    files = proof["generation_files"]
    for name, digest in files.items():
        path = (folder / name).resolve()
        require(path.is_relative_to(folder.resolve()) and hashlib.sha256(path.read_bytes()).hexdigest() == digest,
                "Generation receipt changed")
    def record(stem):
        require(stem + ".json" in files, "Unverified world component")
        return json.loads((folder / (stem + ".json")).read_bytes())
    identity = record("generation_plan_identity")
    require(identity["seed"] == 1703 and identity["generator"] == 35 and not identity["cache_hit"],
            "Cold expedition plan")
    buildings = record("building_generation")
    require(buildings["ok"] and buildings["buildings"] == (50 if control else 51)
            and buildings["cells"] == (82613 if control else 84573), "Batch totals")
    if not control:
        require(buildings["checks"][-1]["soil_cover"] == 2640, "Covered roof")
    require(record("earthworks_bake")["completed"] == (6339 if control else 6398)
            and record("arrival_validation")["ready"] and record("generated_lakes_bake")["lakes"] == 15,
            "Terrain, water and arrival")
    # Compare every output value except the embedded measurements.
    def without_timing(value):
        if isinstance(value, dict):
            return {k:without_timing(v) for k,v in value.items()
                    if not k.endswith(("_ms", "_us")) and k not in ("microseconds", "profile")}
        if isinstance(value, list):
            return [without_timing(x) for x in value]
        return value
    ordinary = [buildings["checks"][:50], identity["options"]]
    for name in ("building_parking", "house_sleepers", "house_lights", "outdoor_objects",
                 "exploration", "door_reinforcement", "container_locks"):
        ordinary.append(record(name))
    return without_timing(ordinary), data.get("ordinary_map")


def verify_generation():
    base, navigation = generation_run("20261228T194854280510Z", True)
    require(navigation, "Missing baseline navigation")
    for key, control in [("20261228T195034456193Z", True), ("20261228T194518915842Z", False),
                         ("20261228T195156586780Z", False)]:
        other, roads = generation_run(key, control)
        require(base == other, "Changed settlement contents")
        if key != "20261228T194518915842Z":
            require(navigation == roads, "Changed roads or existing places")


def verify_landscape(key, save):
    folder = REPORTS / key
    data = read(key)
    proof = json.loads((folder / "run.json").read_bytes())
    snapshots = [value for name, value in proof["files"].items() if name.endswith("region.trw")]
    require(proof["prior"] == CHECKPOINT and proof["result"]["isolated_render"]
            and "--yew-readonly" in proof["command"] and snapshots == [save["file_sha256"]],
            "Read-only landscape source")
    site = data["landscape"]
    require(data["props"] == 103 and data["horizon"]["ready"] and data["horizon"]["rendered"] == 103
            and 350 < site["planted"] <= site["positions"] <= 2048
            and sum(site["species"].values()) == site["planted"]
            and set(site["species"]) == set("1234568"), "Ground cover inventory")
    shots = {"courtyard", "grounds", "overhead"}
    if "forest" in data:
        require(data["forest"]["owners"] == 1024 and data["forest"]["ready"]
                and data["forest"]["rejected"] == 0, "Incomplete forest")
    require(set(data["pairs"]) == set(data["timings"]) == shots
            and set(data["views"]) == shots | {"player", "gate", "stairs", "crypt"}, "Landscape views")
    for label, item in data["pairs"].items():
        require(item["size"] == "(3840, 1080)" and data["views"][label]["at"] in item["pose"],
                "Camera and pair dimensions")
        series = data["timings"][label]
        require(len(series) == 3 and all(len(row[channel]) == 48 for row in series
                for channel in ("cpu", "gpu", "draws", "primitives")), "Missing render observations")
    for group, suffix in (("pairs", "-pair.jpg"), ("views", ".jpg")):
        for label, item in data[group].items():
            image = (folder / (label + suffix)).read_bytes()
            require(len(image) == item["bytes"] and hashlib.sha256(image).hexdigest() == item["hash"],
                    "Unverified image " + label)


def verify():
    old = [read(i) for i in LEGACY]
    require(len({x["sha256"] for x in old}) == 1 and all(x["count"] == 45056 for x in old), "Legacy codec")
    runs = [read(i) for i in ("20261228T175615512019Z", "20261228T175804718999Z", "20261228T181722652987Z")]
    for run in runs:
        require(run["words"] == 49664 and len(run["sites"]) == 15, "Layout matrix")
        sites = run["sites"]
        require([i["mode"] for i in sites[:3]] == ["negative", "bare", "obstructed"]
                and not any(i["published"]["ok"] for i in sites[:3]), "Negative controls")
        require({(i["seed"], i["turn"]) for i in sites[3:]} ==
                {(seed, turn) for seed in (1703, 42, 0) for turn in range(4)}, "Seed/rotation matrix")
        for site in sites[3:]:
            pub = site["published"]
            checks = pub["checks"][0]
            require(pub["ok"] and pub["cells"] == 1960 and checks["soil_cover"] == 2640
                    and checks["surfaces"] == 6634 and site["max_fill"] <= 2 and site["max_cut"] <= 3,
                    "Terrain publication")
    require(len({tuple(site["structure_sha256"] for site in run["sites"][3:]) for run in runs}) == 1,
            "Placement changed")
    controls, regions = [read(i) for i in CONTROLS], [read(i) for i in REGIONS]
    for key in ("ordinary_edits", "ordinary_navigation", "ordinary_lots"):
        require(len({x[key] for x in controls + regions}) == 1, key)
    for pair in (controls, regions):
        require(pair[0]["recipe_digest"] == pair[1]["recipe_digest"], "Non-deterministic plan")
    for x in controls:
        require((x["buildings"], x["edits"]) == (52, 6322) and not x["place"], "Baseline")
    save = read(CHECKPOINT)
    for x in regions:
        require((x["buildings"], x["edits"]) == (53, 6381) and x["place"]["roadside"]
                and x["publication"]["ok"] and x["archive"] == save["structure"]
                and x["recipe_digest"] == save["plan"], "Regional integration")
    verify_archive(save)
    print("Verified 4 legacy checks, 36 placements, 9 rejections, 4 regional plans and one four-section archive.")
    verify_replay()
    verify_gameplay(save)
    verify_generation()
    verify_landscape("20261229T081628184758Z", save)
    verify_landscape("20261229T082143621120Z", save)
    print("Verified 6 matched landscape pairs and 14 single views across two read-only sessions.")
    print("Verified traversal, 4 replay views, 51 lots, full temporary generation and 12 game scene captures. Normal activation is separate.")


if __name__ == "__main__":
    verify()
