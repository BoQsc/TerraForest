# SPDX-License-Identifier: 0BSD
"""Run the standard movement checks against a private, already published world."""
import hashlib
import zlib

import analyze_walking_performance as walking
from places_review_storage import SPRINTS
from recipes import require


def verify(meta, mode, slot, digest):
    require(meta["slot"]==slot and meta["save_sha256"]==digest, "Wrong sprint source")
    require(meta["requested_seconds"]==30 and meta["pacing"]=="uncapped" and
            meta["route_start"]==SPRINTS[mode] and meta["sprint_jump"] and not meta["diagnostic"]
            and meta["building_front"]==(mode=="flats"), "Changed standard sprint")
    occlusion=meta["occlusion_policy"]
    # NativeBlockWorld::occlusion_stats() returns {} when the owner was
    # never allocated. A partial set of counters is not that state.
    blocks=meta["block_occlusion"]
    require(not occlusion["requested"] and occlusion["first_mismatch_frame"]<0 and
            (blocks=={} or isinstance(blocks,dict) and blocks.get("enabled") is False and blocks.get("published")==0) and
            meta["terrain_occlusion"]["uploads"]==0, "Streamed occlusion active during movement")


def read(folder, mode, slot, profile):
    path=profile/"Godot/app_userdata/TerraForest/worlds"/(slot+".trw")
    with path.open("rb") as stream:
        digest=hashlib.file_digest(stream,"sha256").hexdigest()
    try:
        meta, rows=walking.read_samples(folder)
    except zlib.error as error:
        raise ValueError("Invalid walking trace") from error
    verify(meta, mode, slot, digest)
    summary=walking.analyze(meta,rows)
    require(summary["valid"],"Invalid sprint coverage "+str(summary["errors"]))
    keys=("frames","seconds","cadence_ms","slowest_60","critical_frames","route_61fps_pass",
          "over_61fps_budget","travelled_m","phases","diagnostics")
    return dict(mode=mode,failures=[],slot=slot,save_sha256=digest,route=meta["route_start"],
                terrain_uploads=meta["terrain_occlusion"]["uploads"],building_uploads=meta["block_occlusion"].get("published",0),
                **{k:summary[k] for k in keys})
