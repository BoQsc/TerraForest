# SPDX-License-Identifier: 0BSD
"""Compare every protected round trip for a Place between two recorded runs."""
import json
from pathlib import Path

from comparison import STAMP, FAMILY, local, read
import recipes
import review_metrics as metrics

require = recipes.require


def receipts(folder, first, last, home):
    """Include failed and incomplete attempts. Never choose by performance."""
    require(STAMP.fullmatch(first) and STAMP.fullmatch(last) and first < last,
            "Give the first and last trip in time order")
    runs = []
    for path in sorted(folder.glob("*/run.json")):
        key = path.parent.name
        if not STAMP.fullmatch(key) or not first <= key <= last:
            continue
        run = json.loads(local(path).read_bytes())
        if run["mode"] not in ("oldroute", "newroute"):
            continue
        files = {name.replace(chr(92), "/"): value for name,value in run["files"].items()}
        if home + "/world.json" in files:
            runs.append((key, run["mode"], files))
    require(runs and runs[0][0] == first and runs[-1][0] == last,
            "Both endpoints must be recorded trips for the selected Place")
    return runs


def analyze(folder, runs):
    cadences, versions, common = {}, {}, {}
    observations = {"gameplay": {}, "uncapped": {}}
    for key, mode, files in runs:
        info, data = read(folder, key, mode)
        result = info["result"]
        slot = result["runtime_slot"]
        require(slot["qualified"] and slot["periodic_sampling"] and result["process_observer"]["passed"],
                f"Unqualified trip {key}")
        require("motion" in data and data["motion"]["sha256"] == result["motion_sha256"],
                f"Expected both passes for {key}")
        for name in ("demo/world.tscn", "demo/world.gd", "demo/controller.gd",
                     "addons/addon_places/tools/route_capture.gd", "addons/addon_places/tools/site_review.gd"):
            require(common.setdefault(name, files[name]) == files[name], f"Changed {name} in {key}")
        revised = mode == "newroute"
        world_mode = "fullgrade" if revised else "fullbase"
        _, world = read(folder, info["world"], world_mode)
        for part in ("generated_region", "structures", "world_recipe_v1"):
            value = world["sections"][part]
            require(common.setdefault(part, value) == value, f"Changed {part} in {key}")
        scenario = (info["engine"], data["route_sha"], data["region_index"], data["models"], data["props"])
        require(data["region_index"] == world["region_index"] and common.setdefault("scenario", scenario) == scenario,
                f"Different engine, camera path or population in {key}")
        version = (info["world"], info["bindings"])
        require(versions.setdefault(mode, version) == version, f"Mixed versions for {mode} at {key}")
        blob = local(folder / key / "route.deflate")
        require(blob.stat().st_size == data["motion"]["packed"] <= 1024**2, f"Unexpected recording size {key}")
        groups = metrics.load_route(blob.read_bytes(), data["motion"])
        for phase, (mhz, cost) in metrics.trip(groups, result["process_observer"], cadences).items():
            observations[phase][key] = (revised, mhz, cost)
    require("newroute" in versions, "No revised trip")
    return observations


def describe(observations):
    """Transport diagnostics only. A matching clock does not approve an asset."""
    lines = ["A original | B revised | times in ms | locations = lap/frame, both zero-based"]
    fields = ("cpu", "gpu", "p95", "p99", "max", "worst60", "late")
    for phase, series in observations.items():
        check = metrics.compare_series(series)
        lines.append(f"{phase} | {check['order']} | alternating {check['alternating']} | "
                     f"clocks matched {check['matched']}")
        lines.append("Current route pair order AB, BA, AB | "+str(check["balanced"]))
        lines.append("run | frames | CPU GPU p95 p99 max worst60 late | peak | window | GPU min/median/max MHz")
        for key in sorted(series):
            revised, mhz, row = series[key]
            numbers = " ".join(str(round(row[k], 3)) for k in fields)
            speed = "/".join(str(v) for v in mhz) or "missing"
            lines.append(f"{key} {'B' if revised else 'A'} | {row['count']} | {numbers} | "
                         f"{row['peak_lap']}/{row['peak_frame']} | {row['worst_lap']}/{row['worst_start']} | {speed}")
        for label, values in [("A/A absolute difference", check["noise"]), *[
                (f"B-A pair {i}", pair["delta"]) for i,pair in enumerate(check["pairs"], 1)]]:
            lines.append(label + " | " + " ".join(str(round(values[k], 3)) for k in fields))
        if not check["matched"]:
            lines.append("Inconclusive timing. Check alternating coverage and GPU clocks.")
    lines.append("Review site-specific workload, visual results, resource use and gameplay separately.")
    return "\n".join(lines)


def report(place, start, end):
    first, last = Path(start).absolute(), Path(end).absolute()
    folder = first.parent
    require(folder == last.parent and folder.resolve() == folder and folder.parent == recipes.ROOT / "reports"
            and FAMILY.fullmatch(folder.name), "Use two trip directories from one local reports family")
    home = (recipes.LIB / place).relative_to(recipes.ROOT).as_posix()
    return describe(analyze(folder, receipts(folder, first.name, last.name, home)))
