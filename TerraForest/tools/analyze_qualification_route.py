# SPDX-License-Identifier: 0BSD
"""Summarize a completed packaged route from the retained raw frame measurements."""
import argparse
from array import array
import hashlib
import json
import math
from pathlib import Path
import re
from statistics import median
import sys


def packaged_build(run):
    libraries = run.get("matched_pack_native_sha256")
    if not libraries or not run.get("engine_sha256") or not run.get("pack_sha256"):
        return None
    files = {"engine_sha256": run["engine_sha256"], "pack_sha256": run["pack_sha256"],
             "native_sha256": {path.replace("\\", "/"): digest for path, digest in libraries.items()}}
    encoded = json.dumps(files, sort_keys=True, separators=(",", ":")).encode("utf-8")
    return dict(sha256=hashlib.sha256(encoded).hexdigest(), **files)


def gpu_profiles(path):
    """Attribute Godot's periodic pass summaries to stable route phases."""
    windows = {}
    phase = None
    skip_mixed = True
    current = None
    with path.open(encoding="utf-8", errors="replace") as source:
        for line in source:
            marker = re.fullmatch(r"QUALIFICATION_PHASE (.+) elapsed_us=\d+", line.strip())
            if marker:
                phase = marker[1]
                skip_mixed = True
                current = None
                continue
            header = re.fullmatch(r"GPU PROFILE \(total ([\d.]+)ms\):", line.strip())
            if header:
                current = None
                if phase and not skip_mixed:
                    current = {}
                    windows.setdefault(phase, []).append((float(header[1]), current))
                skip_mixed = False
            elif current is not None:
                entry = re.fullmatch(r"\s+-(.+): ([\d.eE+-]+)ms\s*", line)
                if entry:
                    current[entry[1]] = current.get(entry[1], 0.0) + float(entry[2])
    result = {}
    for label, rows in windows.items():
        passes = {}
        for _, timings in rows:
            for name, ms in timings.items():
                passes.setdefault(name, []).append(ms)
        peak, peak_passes = max(rows, key=lambda row: row[0])
        result[label] = dict(windows=len(rows), median_total_ms=median(total for total, _ in rows),
                             slowest_report=dict(total_ms=peak, passes=peak_passes),
                             passes={name: dict(reported_windows=len(values), median_reported_ms=median(values))
                                     for name, values in passes.items()})
    return result


def summarize(folder):
    description = json.loads((folder/"qualification_frames.json").read_text())
    run = json.loads((folder/"run.json").read_text())
    columns = description["columns"]
    count = description["frames"]
    path = folder/"qualification_frames.bin"
    if description["overflow"] or not 0 < count <= 36000 or path.stat().st_size != 8*len(columns)*count:
        raise ValueError("Incomplete frame record")
    samples = array("d")
    with path.open("rb") as source:
        samples.fromfile(source, count*len(columns))
    if sys.byteorder!="little":
        samples.byteswap()
    indices = [columns.index(k) for k in ("phase","interval_us","viewport_cpu_ms","viewport_gpu_ms","queued")]
    pose_indices = [columns.index(k) for k in ("elapsed_us","x","y","z","yaw")]
    series = {}
    streaks = {}
    worst = {}
    previous = None
    streak = 0
    for offset in range(0,len(samples),len(columns)):
        phase, interval, cpu, gpu, queue = (samples[offset+i] for i in indices)
        key = description["phases"][int(phase)]
        if key != previous:
            streak = 0
        streak = streak + 1 if interval > 1_000_000 / 60 else 0
        streaks[key] = max(streaks.get(key, 0), streak)
        previous = key
        series.setdefault(key,[]).append((interval/1000,cpu,gpu,queue))
        if key not in worst or interval > worst[key]["interval_us"]:
            elapsed,x,y,z,yaw = (samples[offset+i] for i in pose_indices)
            worst[key] = dict(frame=offset//len(columns), elapsed_us=elapsed, interval_us=interval,
                              position=[x,y,z], yaw=yaw, terrain_queue=int(queue))
    phases = {}
    for key,rows in series.items():
        interval,cpu,gpu,queues = zip(*rows)
        index = math.ceil(.99*len(rows))-1
        phases[key] = dict(frames=len(rows), p99_frame_ms=sorted(interval)[index],
                           max_frame_ms=max(interval), intervals_above_budget=sum(t>1000/60 for t in interval),
                           longest_above_budget=streaks[key], viewport_cpu_p99_ms=sorted(cpu)[index],
                           viewport_gpu_p99_ms=sorted(gpu)[index], max_terrain_queue=max(queues),
                           worst_frame=worst[key])
    return dict(source_sha256=description["source_sha256"], pack_sha256=run.get("pack_sha256"),
                packaged_build=packaged_build(run),
                gpu_profile_windows=gpu_profiles(folder/"console.log") if "--gpu-profile" in run.get("command", []) else {},
                completed_checks=run.get("result",{}).get("passed"), driver_sha256=run.get("test_sha256"),
                scope=description["scope"], refresh_hz=description["monitor_hz"],
                settings=description.get("settings"), gpu=description["gpu"],
                video_driver=description.get("video_driver"), processor=description.get("processor"),
                physical_memory_bytes=description.get("physical_memory_bytes"),
                process_resources=run.get("result",{}).get("resources"), phases=phases)


if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("run",type=Path)
    print(json.dumps(summarize(parser.parse_args().run),indent=2))
