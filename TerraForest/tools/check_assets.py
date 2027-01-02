# SPDX-License-Identifier: 0BSD
"""Check published resource hashes against the workspace or exactly the Git index."""
import argparse
import hashlib
import json
from pathlib import Path, PurePosixPath
import re
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
CATALOG = "authoring/assets/catalog.json"
RECEIPT = "authoring/assets/publication.json"
OUT = "addons/tf_content/published/"
RECIPE = {CATALOG, "tools/asset_pipeline.gd", "tests/bake_assets.gd", "addons/tf_content/asset_library.gd"}


SEAT_INPUTS = {"addons/addon_character_calibration/anatomy/survivor_package.gd"}


def unique(pairs):
    result = {}
    for key, value in pairs:
        if key in result:
            raise ValueError(f"duplicate key {key}")
        result[key] = value
    return result


def path(value):
    name = value.removeprefix("res://")
    if (name == value or not name or ':' in name or '\\' in name or
            PurePosixPath(name).as_posix() != name or name.startswith("/") or '..' in name.split('/')):
        raise ValueError(f"invalid project asset reference {value}")
    return name


def verify(read):
    def load(name):
        return json.loads(read(name), object_pairs_hook=unique)

    catalog, receipt = load(CATALOG), load(RECEIPT)
    if catalog["schema"] != 1 or not catalog["assets"]:
        raise ValueError("empty or unsupported asset catalog")
    forbidden = {p.removeprefix("TerraForest/").casefold() for row in load("docs/deprecations.json")["entries"]
                 if row["status"] in ("deprecated", "retired") for p in row["paths"]}
    inputs, outputs, ids = set(RECIPE), {OUT+"catalog.res"}, set()
    if dimensions := catalog.get("pickup_dimensions"):
        inputs.update(path(p) for p in (dimensions["ground"], dimensions["geometry"], *dimensions["clothing"].values()))
    for key, row in catalog["assets"].items():
        if not re.fullmatch(r"[a-z][a-z0-9._-]+", key) or row["builder"] not in ("published", "rigid", "supply"):
            raise ValueError(f"invalid asset {key}")
        if "item" in row:
            item = row["item"]
            if type(item) is not int or item <= 0 or item in ids:
                raise ValueError(f"duplicate or invalid item {item}")
            ids.add(item)
        if not row["license"] or not row["notice"] or not row["source"]:
            raise ValueError(f"missing intake record for {key}")
        roles = row["roles"]
        if "source" in roles or ("model" in roles and row["builder"] == "rigid"):
            raise ValueError(f"reserved role for {key}")
        if row["builder"] == "rigid" and any(row.get(role) and role in roles for role in ("icon", "drop")):
            raise ValueError(f"duplicate role for {key}")
        if "action_rig" in roles and "action_rig" not in row.get("approved", {}):
            raise ValueError(f"unverified rig for {key}")
        paths = dict(roles, source=row["source"])
        for role, value in paths.items():
            name = path(value)
            if name.casefold() in forbidden or (role != "source" and not name.startswith("addons/")):
                raise ValueError(f"invalid or deprecated dependency {name}")
            inputs.add(name)
        inputs.add(path(row["notice"]))
        approved = row.get("approved", {})
        if row["builder"] == "supply":
            if (row["source"] != "res://tools/pickup_meshes.gd" or "hand" in roles or
                    ("item" not in row and key != "supply.pouch") or
                    row.get("item", 0) not in (0, 220, 224, 225, 229, 230, 601)):
                raise ValueError(f"invalid supply recipe for {key}")
        if row["builder"] == "supply" or ("item" in row and (row.get("drop") or "drop" in roles)):
            inputs.add("tools/pickup_meshes.gd")
            outputs.add(OUT+"shared_pickups.res")
        if row.get("seated"):
            if key != "character.survivor" or row["builder"] != "published" or "body" not in roles or "seated" in roles:
                raise ValueError("seated meshes require the published Survivor body")
            inputs.update(SEAT_INPUTS)
            outputs.add(OUT+key+".seated.res")
        if row["builder"] == "published" and (not roles or not paths.keys() <= approved.keys()):
            raise ValueError(f"unverified specialized output for {key}")
        if "first_person" in roles and not {"source", "first_person"} <= approved.keys():
            raise ValueError(f"missing fit approval for {key}")
        for role, digest in approved.items():
            if receipt["inputs"].get(paths[role]) != digest:
                raise ValueError(f"unapproved {role} for {key}")
        if row["builder"] in ("rigid", "supply"):
            products = {OUT+key+".res"}
            if row["builder"] == "rigid" and (row.get("icon") or row.get("drop")):
                products.add(OUT+key+".icon.res")
            if products & (outputs | {OUT+"shared_pickups.res"}):
                raise ValueError(f"colliding output for {key}")
            outputs.update(products)
    if inputs & outputs:
        raise ValueError("colliding input and output")
    for group, expected in (("inputs", inputs), ("outputs", outputs)):
        if {path(p) for p in receipt[group]} != expected:
            raise ValueError(f"asset {group} differ from catalog")
        for name in sorted(expected):
            if hashlib.sha256(read(name)).hexdigest() != receipt[group]["res://"+name]:
                raise ValueError(f"stale asset {name}")
    return len(catalog["assets"]), len(outputs)


def indexed_asset(name, git):
    """Compare publisher bytes with the object named by the staged LFS pointer."""
    spec = ":TerraForest/" + name
    data = git("show", spec)
    if not data.startswith(b"version https://git-lfs.github.com/spec/v1\n"):
        return data
    pointer = re.fullmatch(rb"[^\n]+\noid sha256:([a-f0-9]{64})\nsize (\d+)\n", data)
    if not pointer:
        raise ValueError(f"invalid LFS pointer for {name}")
    content = git("cat-file", "--filters", spec)
    if len(content) != int(pointer[2]) or hashlib.sha256(content).hexdigest() != pointer[1].decode():
        raise ValueError(f"unresolved or mismatched staged LFS asset {name}")
    return content


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--staged", action="store_true")
    args = parser.parse_args()

    def read(name):
        if args.staged:
            return indexed_asset(name, lambda *args: subprocess.check_output(["git", *args], cwd=ROOT))
        return (ROOT / name).read_bytes()

    try:
        assets, files = verify(read)
    except (OSError, KeyError, TypeError, AttributeError, ValueError, subprocess.CalledProcessError) as exc:
        print(f"Asset publication blocked ({exc}). See docs/ASSET_PIPELINE.md.", file=sys.stderr)
        return 1
    print(f"Verified {assets} assets and {files} published resources")
    return 0


if __name__ == "__main__":
    sys.exit(main())
