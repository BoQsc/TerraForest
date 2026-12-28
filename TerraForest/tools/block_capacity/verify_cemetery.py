# SPDX-License-Identifier: 0BSD
"""Read-only integrity check for Hollow Yew's published design archive."""
from collections import Counter
import hashlib
import json
from pathlib import Path
import re

import churchyard

ROOT = Path(__file__).resolve().parents[2]
ISSUE = ROOT / "issues/building-expansion/hollow_yew"
PACK = ROOT / "reviews/block_materials/town_and_yard"


def load(path):
    return json.loads(path.read_bytes())


def require(condition, detail):
    if not condition:
        raise ValueError(detail)


def check_hash(path, expected):
    require(hashlib.sha256(path.read_bytes()).hexdigest() == expected, str(path))


def check_design():
    decision = load(churchyard.ASSET.with_name("approval.json"))
    require(decision["classification"] == "next_generation_poi" and
            decision["status"] == "visually_approved" and
            decision["world_generation_enabled"] is False, "Review scope changed")
    require(ROOT / decision["prefab"] == churchyard.ASSET, "Unexpected source")
    require(churchyard.prefab() == churchyard.ASSET.read_bytes(), "Prefab differs from author")
    check_hash(churchyard.ASSET, decision["prefab_sha256"])
    check_hash(ROOT / decision["model_and_scene_source"], decision["model_and_scene_sha256"])
    yard = churchyard.Yard()
    yard.grounds()
    yard.chapel()
    yard.crypt()
    require(len(yard.cells) == decision["block_count"] == 1956, "Block count")
    shapes = Counter(str(1 + (word & 511)) for word in yard.cells.values() if word & (1 << 24))
    require(shapes == decision["experimental_shape_counts"], "Trial profiles")
    models = Counter("hollow_yew/" + key + "/v1" for key, _ in yard.props)
    require(models == decision["model_counts"] and len(models) == 16 and
            len(yard.props) == 103, "Object identities")
    return decision


def check_gallery(decision):
    manifest = load(ROOT / decision["checksums"])
    gallery = (ISSUE / "gallery.html").read_text(encoding="utf-8")
    images = ISSUE / "images"
    check_hash(images / "reference.jpg", manifest["sources"][manifest["reference"]])
    for key in ("authoring", "prefab", "model_and_scene_source"):
        name = decision[key]
        check_hash(ROOT / name, manifest["sources"][name])
    checks = manifest["checks"]
    require(checks[0]["images"] == checks[1]["images"], "First repeat")
    require(checks[3]["snapshot"] == checks[4]["snapshot"], "Headless comparison")
    for key in ("first", "second", "approved"):
        entry = checks[manifest["archive"][key]]
        require(len(entry["images"]) == 6, key)
        for name, digest in entry["images"].items():
            check_hash(images / key / name, digest)
            require(f'images/{key}/{name}' in gallery, name)
    require(checks[3]["prefab"] == decision["prefab_sha256"] and
            checks[3]["script"] == decision["model_and_scene_sha256"], "Approved source")
    return checks[3]["snapshot"]


def check_materials():
    decision = load(PACK / "approval.json")
    check_hash(PACK / "pack.json", decision["reviewed_catalogue_sha256"])
    check_hash(ROOT / decision["building_image_manifest"], decision["building_image_manifest_sha256"])
    tiles = load(PACK / "pack.json")["textures"]
    approved = {entry["id"] for entry in decision["approved"]}
    require(len(approved) == 7 and {"fieldstone", "tarred_pine", "granite_setts"} <= approved
            and "kiln_tile" not in approved and set(tiles) == approved | {"kiln_tile"},
            "Material scope")
    for entry in decision["approved"] + decision["rejected"]:
        tile = tiles[entry["id"]]
        require(entry["sha256"] == tile["sha256"], entry["id"])
        check_hash(PACK / tile["file"], tile["sha256"])


def check_evidence(decision, snapshot):
    data = load(ISSUE / "terrain.json")
    require(data["inputs"]["prefab"] == decision["prefab_sha256"] and
            data["block_snapshot"] == snapshot, "Survey changed the design")
    require(data["fit"] == "blocked" and data["world_generation_enabled"] is False,
            "Terrain status")
    require(len(data["trials"]) == 2 and all(r["private_desktop"] for r in data["trials"]),
            "Private repeats")
    sites = data["sites"]
    require(len(sites) == 6, "Missing plan")
    for seed, first, revised in zip((1703, 42, 0), sites[::2], sites[1::2]):
        require(first["seed"] == seed == revised["seed"] and first["origin"] == revised["origin"]
                and not first["covered"] and revised["covered"], "Paired sites")
        require(first["probes"]["soil_over_crypt"]["misses"] == 110, "Original cover")
        require(set(revised["failed"]) == {"standard_surfaces", "base_full_20mm",
                "grave_support", "lamp_posts"}, "Unresolved terrain exceptions")
        for plan in (first, revised):
            require(plan["replay_count"] == 30280 and plan["fill_m"] <= 2 and
                    plan["cut_m"] <= 3, "Replay or grade")
            for key, probe in plan["probes"].items():
                require(probe["count"] > 0 and bool(probe["misses"]) == (key in plan["failed"]), key)


def check_links():
    for path in (ISSUE/"README.md", ISSUE/"TERRAIN.md", ROOT/"docs/NEXT_GENERATION_POIS.md",
                 ROOT/"reviews/cemetery/PROVENANCE.md", PACK/"README.md"):
        for target in re.findall(r"\]\(([^)]+)\)", path.read_text(encoding="utf-8")):
            if "://" not in target:
                require((path.parent / target.split("#")[0]).is_file(), f"{path.name} -> {target}")


if __name__ == "__main__":
    design = check_design()
    check_evidence(design, check_gallery(design))
    check_materials()
    check_links()
    print("Hollow Yew archive verified. 1956 cells, 103 props, 19 views, 7 approved materials.")
    print("Terrain evidence verified. World placement remains blocked on three seeds.")
