# SPDX-License-Identifier: 0BSD
"""Check the Places source tree without starting Godot or touching a world."""
import argparse
import hashlib
import json
from pathlib import Path
import re
import sys

LIBRARY = Path(__file__).resolve().parents[1]
ROOT = LIBRARY.parents[1]
KEY = re.compile("[a-z0-9_]{1,40}")
FRAGMENTS = {"doorway_wall.tres", "stair_flight.tres", "tower_floor.tres"}


def require(ok, message):
    if not ok:
        raise ValueError(message)


def source(path):
    item = (ROOT / path).resolve()
    require(item.is_relative_to(ROOT) and item.relative_to(ROOT).as_posix() == path
            and item.is_file(), f"Missing or noncanonical source {path}")
    return item


def read(path):
    return json.loads(path.read_text(encoding="utf-8"))


def check_review(row, identity, folder):
    require(row["reader"] == "review" and row["record"] == folder + "/place.json",
            f"Review ownership mismatch for {identity}")
    record = read(LIBRARY / row["record"])
    approval = read(source(record["approval"]))
    require(record["id"] == identity and record["schema"] == 1
            and record["world_generation_enabled"] is False
            and approval["world_generation_enabled"] is False
            and record["design"] == row["source"] == approval["prefab"]
            and record["model_source"] == approval["model_and_scene_source"]
            and record["layout"] == approval["authoring"]
            and row["key"] == approval["id"]
            and all(record[k] == approval[k] for k in ("status", "classification", "revision")),
            f"Review diverged from approval for {identity}")
    for field in ("layout", "gallery", "terrain_evidence"):
        source(record[field])
    for field, checksum in (("design", "prefab_sha256"), ("model_source", "model_and_scene_sha256")):
        data = source(record[field]).read_bytes().replace(b"\r\n", b"\n")
        require(hashlib.sha256(data).hexdigest() == approval[checksum], f"Changed {field} for {identity}")
    if "contact_evidence" in row:
        evidence = read(source(row["contact_evidence"]))
        digest = hashlib.sha256((LIBRARY / row["record"]).read_bytes().replace(b"\r\n", b"\n"))
        require(evidence["place"] == identity and evidence["world_generation_enabled"] is False
                and evidence["inputs"]["place"] == digest.hexdigest()
                and evidence["inputs"]["prefab"] == approval["prefab_sha256"]
                and evidence["attachments"] == approval["model_counts"]
                and evidence["document_ok"] is True, f"Stale contact evidence for {identity}")
        pairs = {(seed, turn) for seed in record["terrain"]["test_seeds"] for turn in range(4)}
        require(len(evidence["receipts"]) >= 2 and len(evidence["sites"]) == len(pairs)
                and {(s["seed"], s["rotation"]) for s in evidence["sites"]} == pairs,
                f"Incomplete contact survey for {identity}")
    return record


def catalogue(*, verify_recipes=True, build=False):
    manifest = read(LIBRARY / "index.json")
    require(manifest["schema"] == 1 and 0 < len(manifest["groups"]) <= 32, "Invalid Places index")
    groups, rows, paths, layouts, reviews = set(), {}, set(), set(), set()
    for entry in manifest["groups"]:
        group = entry["id"]
        require(KEY.fullmatch(group) and group not in groups, f"Bad group {group}")
        groups.add(group)
        entries = read(LIBRARY / group / "index.json")
        require(0 < len(entries) <= 128, f"Invalid collection size for {group}")
        for row in entries:
            key, reader, path = row["key"], row["reader"], row["source"]
            identity = f"place.{group}.{key}"
            require(KEY.fullmatch(key) and identity not in rows, f"Bad identity {identity}")
            source(path)
            paths.add(path)
            if "workshop_preview_only" in row:
                require(row["workshop_preview_only"] is True and reader == "prefab" and
                        path.startswith("addons/addon_places/") and row.get("note", "").strip(),
                        f"Invalid workshop preview {identity}")
            if reader == "cave":
                require(path == "addons/exploration/small_locations.poi.json", identity)
                layouts.add(key)
            if reader in ("city", "e2"):
                name = f"city_{key}" if reader == "city" else f"expansion_{key}_e2"
                require(path == f"addons/structures/prefabs/{name}.tres", identity)
            if path.startswith("reviews/"):
                require(reader == "review" and row.get("note"), f"Unprotected review {identity}")
            folder = f"{group}/{key}"
            if path.startswith("addons/addon_places/"):
                require(reader == "prefab" and path == f"addons/addon_places/{folder}/building.tres",
                        f"Cross-generation source {identity}")
                recipe = LIBRARY / folder / "world.json"
                spec = read(recipe) if recipe.is_file() else {}
                if "cover" in spec.get("terrain", {}) or spec.get("paired_doors"):
                    # Only the coordinated compiler can own this derived resource.
                    paths.add(f"addons/addon_places/{folder}/site.tres")
            if "record" in row:
                reviews.add(row["record"])
                row["review"] = check_review(row, identity, folder)
            if "candidate" in row:
                candidate = row["candidate"]
                require("review" in row and candidate == f"addons/addon_places/{folder}/site.tres"
                        and candidate not in paths, f"Unowned placement asset for {identity}")
                if not build:
                    source(candidate)
                paths.add(candidate)
            rows[identity] = row
    require(groups == {p.parent.name for p in LIBRARY.glob("*/index.json")}, "Unlisted generation")
    require(reviews == {p.relative_to(LIBRARY).as_posix() for p in LIBRARY.glob("*/*/place.json")},
            "Unlisted review")
    require(layouts == {item["id"] for item in read(source("addons/exploration/small_locations.poi.json"))["layouts"]},
            "Exploration layout coverage changed")
    for base in ("addons/structures", "addons/exploration", "reviews/building_expansion/rejected_e1",
                 "addons/addon_places"):
        for path in (ROOT / base).rglob("*.tres"):
            if path.parent == ROOT / "addons/structures/prefabs" and path.name in FRAGMENTS:
                continue
            with path.open("rb") as stream:
                if b' type="NativeBlockPrefab"' in stream.read(96):
                    require(path.relative_to(ROOT).as_posix() in paths, f"Unlisted building {path}")
    if verify_recipes:
        import recipes
        recipes.check(rows, write=build)
    return rows, len(groups)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    modes = parser.add_mutually_exclusive_group()
    modes.add_argument("--list", action="store_true", help="List stable IDs and sources")
    modes.add_argument("--show", metavar="ID", help="Print one place and any linked review")
    args = parser.parse_args()
    try:
        rows, groups = catalogue()
        if args.show:
            print(json.dumps(rows[args.show], indent=2))
        elif args.list:
            for identity, row in rows.items():
                print(identity, row["title"], row["source"], sep="  ")
        else:
            print(f"Places OK | {len(rows)} entries | {groups} collections")
    except (ValueError, KeyError, TypeError, OSError) as exc:
        sys.exit(f"Places check failed: {exc}")


if __name__ == "__main__":
    main()
