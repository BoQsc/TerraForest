# SPDX-License-Identifier: 0BSD
"""Build a read-only comparison link from protected gameplay receipts."""
import hashlib
import json
from pathlib import Path
import re
from urllib.parse import urlencode

import recipes

STAMP = re.compile(r"[0-9]{8}T[0-9]{12}Z")
FAMILY = re.compile(r"[a-z][a-z0-9_-]{0,62}")
require = recipes.require


def local(path):
    require(path.resolve() == path and path.is_file(), f"Missing or redirected receipt file {path}")
    return path


def read(folder, stamp, mode):
    require(STAMP.fullmatch(stamp), "Invalid capture ID")
    home = folder / stamp
    run = json.loads(local(home / "run.json").read_bytes())
    data = json.loads(local(home / "results.json").read_bytes())
    result = run["result"]
    require(run["utc"] == stamp and run["mode"] == data["mode"] == mode and data["failures"] == 0
            and result["passed"] is True and result["private_desktop"] is True and not result["changed"],
            f"Missing, mismatched or failed private check {stamp}")
    return run, data


def verify_images(folder, run, data, names):
    require(set(run["photos"]) == set(data["views"]) == set(names), "Incomplete image set")
    for name in names:
        photo = local(folder / run["utc"] / (name + ".jpg"))
        record = data["views"][name]
        require(record["size"] == names[name] and record["bytes"] == photo.stat().st_size,
                f"Wrong image dimensions or length for {name}")
        with photo.open("rb") as stream:
            require(record["hash"] == run["photos"][name] == hashlib.file_digest(stream, "sha256").hexdigest(),
                    f"Image changed since capture {photo.name}")


def assemble(folder, stamps, home, order=()):
    """A later receipt can replace a subset of views of the same candidate world."""
    require(FAMILY.fullmatch(folder.name) and 1 <= len(stamps) <= 32 and stamps == sorted(set(stamps)),
            "Supply unique revised receipts, oldest first")
    require(all(STAMP.fullmatch(s) for s in stamps), "Invalid revision ID")
    first = read(folder, stamps[0], "after")[0]
    before, base = read(folder, first["before"], "before")
    cameras = base["viewpoints"]
    require(0 < len(cameras) <= 32 and all(recipes.KEY.fullmatch(n) and not n.endswith("_pair") for n in cameras),
            "Invalid camera names")
    if order:
        require(set(order) == set(cameras), "Capture differs from the Place camera list")
    names = {n: "(1920, 1080)" for n in (order or sorted(cameras))}
    verify_images(folder, before, base, names)
    a = read(folder, before["world"], "fullbase")[1]
    b = read(folder, first["world"], "fullgrade")[1]
    require(all(a["sections"][key] == b["sections"][key] for key in ("generated_region", "structures", "world_recipe_v1"))
            and a["region_index"] == b["region_index"] == base["region_index"], "Different populated worlds")
    selected = {}
    for stamp in stamps:
        run, data = read(folder, stamp, "after")
        require(run["before"] == before["utc"] and run["world"] == first["world"] and run["engine"] == before["engine"]
                and data["viewpoints"] == cameras and data["region_index"] == base["region_index"]
                and data["models"] == base["models"] and data["props"] == base["props"],
                f"Unmatched scene, camera or engine in {stamp}")
        inputs = {path.replace("\\", "/"): value for path, value in run["files"].items()}
        require(home + "/world.json" in inputs, f"Capture does not include {home}")
        views = run.get("pairs") or list(names)
        require(len(set(views)) == len(views) and set(views) <= names.keys(), "Unknown or repeated camera")
        expected = {}
        for angle in views:
            old = f"reports/{folder.name}/{before['utc']}/{angle}.jpg"
            require(inputs[old] == before["photos"][angle], f"Pair had a different source for {angle}")
            expected[angle] = names[angle]
            expected[angle + "_pair"] = "(3840, 1080)"
            selected[angle] = stamp
        verify_images(folder, run, data, expected)
    require(set(selected) == set(names), "Incomplete comparison. Include the first full capture before focused updates.")
    return before["utc"], {n: selected[n] for n in names}


def link(spec, folder, captures):
    directories = [Path(p).absolute() for p in captures]
    parent = directories[0].parent
    require(parent.parent == recipes.ROOT / "reports" and all(p.parent == parent for p in directories),
            "Choose receipt folders in a single TerraForest reports family")
    review = recipes.LIB / folder / "review.json"
    angles = [row[0] for row in json.loads(review.read_bytes())["views"]] if review.exists() else []
    home = (recipes.LIB / folder).relative_to(recipes.ROOT).as_posix()
    before, selected = assemble(parent, [p.name for p in directories], home, angles)
    query = [("title", spec["label"]), ("family", parent.name), ("before", before)]
    query.extend(("view", f"{name},{stamp}") for name, stamp in selected.items())
    return Path(__file__).with_name("compare.html").resolve().as_uri() + "?" + urlencode(query)
