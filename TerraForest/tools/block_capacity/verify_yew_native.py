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
    print("This verifies stored bytes. Reopening with Godot and normal gameplay are separate checks.")


if __name__ == "__main__":
    verify()
