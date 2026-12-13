# SPDX-License-Identifier: 0BSD
"""Check one or more retained --crowd-timeline runs without launching the game."""
import argparse
from collections import Counter
import json
import math
from pathlib import Path
from statistics import median


def decode(lines):
    times, metrics, durations, ticks, gpu = [], [], [], [], []
    counts = set()
    for line in lines:
        if line.startswith("CROWD_METRICS "):
            metrics.append(json.loads(line.split(" ", 1)[1]))
        elif line.startswith("CROWD_TIME "):
            values = line.split()
            counts.add(int(values[1]))
            times.append(values[2:])
        elif line.startswith(("CROWD_INTERVALS_US ", "CROWD_FRAME ")):
            kind, count, offset, raw = line.split(" ", 3)
            counts.add(int(count))
            if kind == "CROWD_FRAME":
                steps, render = json.loads(raw)
                if int(offset) != len(ticks) or len(steps) != len(render):
                    raise ValueError("discontinuous step or GPU samples")
                ticks.extend(steps)
                gpu.extend(render)
            else:
                if int(offset) != len(durations):
                    raise ValueError("discontinuous frame intervals")
                durations.extend(json.loads(raw))
    if len(times) != 1 or len(metrics) != 1 or counts != {metrics[0]["count"]}:
        raise ValueError("expected a single --crowd-timeline density")
    m = metrics[0]
    n = len(durations)
    if (not m["tracing_frames"] or m["missed_draws"] or not 60 <= n <= 18000
            or n != m["frames"] or n != len(ticks)
            or any(type(x) is not int or x <= 0 for x in durations)
            or any(type(x) is not int or x < 0 for arr in (ticks, gpu) for x in arr)):
        raise ValueError("incomplete or invalid timing sample")
    if sum(durations[:-1]) >= 30_000_000:
        raise ValueError("samples continued beyond the timer limit")
    histogram = {i: num for i, num in enumerate(m["draws_by_steps"]) if num}
    if (Counter(ticks) != histogram or sum(ticks) != m["ticks"]
            or not math.isclose(sum(durations) / 1000, m["elapsed_ms"], abs_tol=0.001)
            or sum(dt * 58 > 1000000 for dt in durations) != m["over_58"]):
        raise ValueError("timing sample disagrees with reported totals")
    return m, times[0], durations, ticks, gpu


def conditions(result, start, end, processors):
    # Resource samples contain deltas since the previous poll. Exclude both
    # partial intervals at measurement boundaries and weight by elapsed time.
    rows = result.get("resources", {}).get("sample_intervals", [])
    elapsed = game = busy = 0.
    for row in rows:
        dt = row.get("interval_s", 0)
        t = row["utc_start_s"]
        if (dt > 0 and start <= t - dt and t <= end and processors > 0
                and row.get("process_cpu_ms") is not None and row.get("system_busy_percent") is not None):
            elapsed += dt
            game += row["process_cpu_ms"] / (10 * processors)
            busy += row["system_busy_percent"] * dt
    data = {"cpu_sampled_s": round(elapsed, 2)}
    if elapsed >= (end - start) / 2 and elapsed > 0:
        data.update(game_cpu_pct=round(game / elapsed, 1),
                    other_cpu_est_pct=round((busy - game) / elapsed, 1))
    obs = result.get("process_observer") or {}
    if "observer_unix_s" in obs:
        clocks = [s[1] for s in obs["samples"] if start <= obs["observer_unix_s"] + s[0] / 1000 < end]
        data["gpu_samples"] = len(clocks)
        if clocks and len(clocks) >= (end - start) / 2:
            data["gpu_median_mhz"] = median(clocks)
    return data


def analyze(record, lines, by_second=False):
    result = record["result"]
    m, time, durations, ticks, gpu = decode(lines)
    if not result["passed"] or (m["island"] and record.get("fixture_unchanged") is not True):
        raise ValueError("failed run or unverified island fixture")
    if len(time) not in (2, 3):
        raise ValueError("invalid timeline header")
    start = float(time[0])
    processors = int(time[2]) if len(time) == 3 else (result.get("process_observer") or {}).get("logical", 0)
    if not math.isfinite(start) or start <= 0:
        raise ValueError("invalid timeline start")
    seconds = sum(durations) / 1e6
    ordered = sorted(durations)
    window = slowest = sum(durations[:60])
    for i in range(60, len(durations)):
        window += durations[i] - durations[i - 60]
        slowest = max(slowest, window)
    data = {key: m[key] for key in ("count", "island", "cap", "profiling", "frames", "ticks", "over_58")}
    data.update(fps=round(len(ticks) / seconds, 2), simulation_hz=round(sum(ticks) / seconds, 2),
                slowest_60_fps=round(60e6 / slowest, 2), worst_ms=ordered[-1] / 1000,
                p95_ms=ordered[math.ceil(.95 * len(ordered)) - 1] / 1000,
                p99_ms=ordered[math.ceil(.99 * len(ordered)) - 1] / 1000,
                gpu_monitor_p95_ms=sorted(gpu)[math.ceil(.95 * len(gpu)) - 1] / 1000,
                draws_with_3plus_ticks=sum(t >= 3 for t in ticks))
    data.update(conditions(result, start, start + seconds, processors))
    if by_second:
        # Count completed draws, keeping a partial final second separate.
        buckets = {}
        total_us = 0
        for dt, steps, render in zip(durations, ticks, gpu):
            total_us += dt
            second = (total_us - 1) // 1000000
            if second not in buckets:
                buckets[second] = {"second": second, "draws": 0, "ticks": 0, "late_58": 0, "gpu_us": []}
            row = buckets[second]
            row["draws"] += 1
            row["ticks"] += steps
            row["late_58"] += int(dt * 58 > 1000000)
            row["gpu_us"].append(render)
        for i, row in buckets.items():
            values = row.pop("gpu_us")
            if values:
                row["gpu_monitor_median_ms"] = median(values) / 1000
            row["duration_s"] = min(1, seconds - i)
            row.update(conditions(result, start + i, start + i + row["duration_s"], processors))
        data["seconds"] = list(buckets.values())
    return data


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--by-second", action="store_true", help="also group completed draws by elapsed second")
    parser.add_argument("folders", type=Path, nargs="+", help="retained check directories")
    args = parser.parse_args()
    for folder in args.folders:
        try:
            record = json.loads((folder / "run.json").read_text(encoding="utf-8"))
            with (folder / "console.log").open(encoding="utf-8", errors="replace") as log:
                print(folder.name, json.dumps(analyze(record, log, args.by_second)))
        except (OSError, KeyError, TypeError, IndexError, ValueError) as error:
            parser.error(f"{folder}: {error}")


if __name__ == "__main__":
    main()
