# SPDX-License-Identifier: 0BSD
"""Recompute co-op walk results from the recorded draws without launching a game."""

import argparse
import base64
import hashlib
import json
import math
import re
import struct
import zlib
from pathlib import Path

if __package__:
    from .retained_artifacts import Store, load_manifest
else:
    from retained_artifacts import Store, load_manifest

REPORTS = Path(__file__).resolve().parents[1] / "reports"
WALKS = REPORTS / "coop_gameplay" / "s06_host_walk"


def member(folder, name):
    """Read an existing log or its verified cold archive in memory."""
    path = folder / name
    if path.is_file():
        return path.read_bytes()
    manifest = load_manifest(folder / "evidence.archive.json")
    row = next(item for item in manifest["files"] if item["path"] == name)
    store = Store(REPORTS / "retained_artifacts" / "chunks")
    data = b"".join(store.get(chunk) for chunk in row["chunks"])
    if len(data) != row["bytes"] or hashlib.sha256(data).hexdigest() != row["sha256"]:
        raise ValueError(f"{folder.name}: inconsistent archived {name}")
    return data


def measurements(gaps):
    """Use complete windows only. Count every gap for latency and late draws."""
    if len(gaps) < 60 or min(gaps) <= 0:
        raise ValueError("Need at least 60 positive draw intervals")
    ordered = sorted(gaps)
    count = len(gaps)
    durations = [sum(gaps[i:i+60]) for i in range(count - 59)]
    worst = max(durations)
    return dict(draw_intervals=count, draw_fps=count * 1_000_000 / sum(gaps),
                slowest_60_fps=60_000_000 / worst, slowest_60_end_draw=durations.index(worst)+60,
                p95_ms=ordered[math.ceil(count * .95)-1] / 1000,
                p99_ms=ordered[math.ceil(count * .99)-1] / 1000, max_ms=ordered[-1] / 1000,
                over_20ms=sum(t > 20_000 for t in gaps), over_33ms=sum(t > 33_333 for t in gaps))


def unique(lines, tag):
    found = [line[len(tag)+1:] for line in lines if line.startswith(tag + " ")]
    if len(found) != 1:
        raise ValueError(f"Expected one {tag} record, got {len(found)}")
    return found[0]


def check_walk(stamp):
    if not re.fullmatch(r"[0-9]{8}T[0-9]{6}Z", stamp):
        raise ValueError("Use the timestamp of an s06_host_walk receipt")
    folder = WALKS / stamp
    receipt = json.loads((folder / "run.json").read_text(encoding="utf-8"))
    required = ("host_walk", "passed", "inputs_unchanged", "working_unchanged", "protected_unchanged")
    if not all(receipt.get(k) is True for k in required):
        raise ValueError(f"{stamp}: walk or preservation check failed")
    sources = zlib.decompress(member(folder, "sources.json.z"))
    if hashlib.sha256(sources).hexdigest() != receipt["source_manifest"]["sha256"]:
        raise ValueError(f"{stamp}: source manifest mismatch")
    values = {}
    for role in ("host", "client"):
        lines = member(folder, role + ".log").decode("utf-8", errors="replace").splitlines()
        recorded = json.loads(unique(lines, "WALK_CADENCE"))
        raw = base64.b64decode(unique(lines, "WALK_INTERVALS_US"), validate=True)
        decoder = zlib.decompressobj()
        packed = decoder.decompress(raw, 8192*8)
        if not decoder.eof or decoder.unused_data or len(packed) % 8:
            raise ValueError(f"{stamp}: invalid or oversized draw trace")
        gaps = struct.unpack(f"<{len(packed)//8}q", packed)
        result = measurements(gaps)
        for key, actual in result.items():
            if not math.isclose(recorded[key], actual, rel_tol=1e-8):
                raise ValueError(f"{stamp} {role}: {key} disagrees with recorded intervals")
        result["slowest_60_end_s"] = sum(gaps[:result["slowest_60_end_draw"]]) / 1e6
        if role == "client":
            result["entry_ms"] = json.loads(unique(lines, "STREAMED_WATER_ENTRY"))["elapsed_ms"]
            costs = json.loads(unique(lines, "GUEST_MESH_COSTS"))
            result["mesh_worker_s"] = sum(row["elapsed_us"] for row in costs["sizes"].values()) / 1e6
            for key in ("writes", "evictions"):
                result[key] = costs["after"][key] - costs["before"][key]
        for key in ("roots_needed", "full_at_us", "incomplete", "lost_after_full",
                    "occlusion_frames", "jumps", "travel_m", "blocked", "still_eye"):
            result[key] = recorded[key]
        check = next(c for c in receipt["checks"] if c["role"] == role)
        result["peak_private_mib"] = check["resources"]["peak_private_commit_bytes"] / 2**20
        values[role] = result
    return receipt["walk_trace"], json.loads(sources), values


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("control")
    parser.add_argument("trial")
    args = parser.parse_args()
    if args.control == args.trial:
        parser.error("Use two distinct walk receipts")
    delayed, original, control = check_walk(args.control)
    other, modified, trial = check_walk(args.trial)
    if delayed != other:
        raise ValueError("Cannot compare delayed and immediate walks")
    changed = sorted(k for k in original.keys() | modified.keys() if original.get(k) != modified.get(k))
    if not changed:
        print("Both receipts list the same sources. Confirm the build identities independently.")
    print("Delayed start" if delayed else "Immediate start")
    print("Different recorded sources", changed)
    if "addons/volumetric_terrain/derived_cache.gd" not in original or "addons/volumetric_terrain/derived_cache.gd" not in modified:
        print("Confirm derived_cache.gd independently. The walk manifest omits it.")
    for role in ("host", "client"):
        print(role, "control", "trial", "trial minus control")
        for key, before in control[role].items():
            after = trial[role][key]
            print(key, round(before, 3), round(after, 3), round(after-before, 3))
    print("One comparison only. Check clocks, gameplay, visuals and repeated pairs separately.")


if __name__ == "__main__":
    main()
