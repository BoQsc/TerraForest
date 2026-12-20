# SPDX-License-Identifier: 0BSD
"""Compare the paired baked-field checks from ready or archived receipts."""
import argparse
import json
from math import isfinite
from pathlib import Path
from statistics import median

from retained_artifacts import read_check_console


def check_rows(rows, names):
    # Source counters are integers. Retained memory deltas can be negative.
    if not rows:
        raise ValueError("Missing measurements")
    for row in rows:
        if (len(row) != 1 + len(names) or type(row[0]) is not int or row[0] not in (0, 1)
                or any(type(value) is not int or (value < 0 and not name.endswith("_bytes"))
                       for name, value in zip(names, row[1:]))):
            raise ValueError("Malformed measurement row")


def differences(history, column):
    controls, pairs = [], []
    if not history or len(history) % 6:
        raise ValueError("Incomplete paired rounds")
    for start in range(0, len(history), 6):
        group = history[start:start + 6]
        order = [row[0] for row in group]
        if order not in ([0, 0, 0, 1, 1, 0], [0, 0, 1, 0, 0, 1]):
            raise ValueError("Expected A/A, then two opposite pair orders")
        controls.append(abs(group[1][column] - group[0][column]))
        for offset in (2, 4):
            original, candidate = sorted(group[offset:offset + 2])
            pairs.append(candidate[column] - original[column])
    baseline = median(row[column] for row in history if not row[0])
    return dict(pairs=len(pairs), baseline_median=baseline, median_delta=median(pairs),
                median_absolute_control=median(controls), increases=sum(x > 0 for x in pairs),
                paired_deltas=pairs, absolute_controls=controls)


def owner_costs(lines, arguments):
    """Report each publication or full bake separately from layout search."""
    whole = "--compare-world" in arguments or "--plan-pairs" in arguments
    end = "BOUNDARY_FULL" if whole else "DEEP_PROFILES"
    if f"{end} failures=0" not in lines:
        raise ValueError(f"Incomplete {end} replay")
    sources = []
    if "--publish-jobs" in arguments:
        sources.append(("BOUNDARY_PUBLISH ", ["owner_cycles", "clone_us", "validation_us",
                                             "publication_us", "retained_bytes"]))
    if "--stage-world" in arguments:
        sources.append(("STAGE_COST ", ["bake_cycles", "bake_us", "apply_us", "checkpoint_us", "mount_cycles",
                                        "mount_us", "worker_result_bytes", "loaded_bytes"]))
    if "--mesh-pairs" in arguments:
        sources.append(("BOUNDARY_STREAM ", ["stream_cycles", "thread_us", "elapsed_us", "retained_bytes"]))
    if "--plan-pairs" in arguments:
        sources.append(("BOUNDARY_PLAN_COST ", ["plan_cycles", "thread_us", "elapsed_us", "retained_bytes"]))
    if "--bake-pairs" in arguments:
        sources.append(("BOUNDARY_REPLAY ", ["bake_cycles", "thread_us", "elapsed_us", "retained_bytes"]))
    if not sources:
        raise ValueError("Specify a plan, bake, stream, storage or building comparison on the check")
    for prefix, names in sources:
        results = [json.loads(row[len(prefix):]) for row in lines if row.startswith(prefix)]
        if not results or (whole and len(results) != (3 if prefix == "BOUNDARY_STREAM " else 1)):
            raise ValueError(f"Incomplete {prefix.strip()} replay")
        seen = set()
        for data in results:
            history = data.pop("rows")
            if prefix == "BOUNDARY_REPLAY " and history and len(history[0]) == 9:
                names = names[:4] + ["published_cycles", "published_thread_us", "published_elapsed_us",
                                     "published_retained_bytes"]
            check_rows(history, names)
            label = data.get("label", data.get("site", "whole"))
            valid = data.get("counts") if prefix == "STAGE_COST " else data.get("work") and data.get("hash")
            if prefix == "BOUNDARY_STREAM ":
                valid = len(data.get("work", [])) == 2 and data["work"][0][0] == data["work"][1][0]
            if label in seen or not valid:
                raise ValueError(f"Missing work or duplicate label {label}")
            seen.add(label)
            if "--allocations" in arguments:
                if prefix != "BOUNDARY_REPLAY " or len(history) != 6:
                    raise ValueError("Use an allocator replay without publication timing")
                differences(history, 1)  # Check the two controls and both orders.
                check_heap(data["heap"])
            else:
                for i, name in enumerate(names, 1):
                    data[name] = differences(history, i)
            yield dict(record=prefix.strip(), **data)


def check_heap(values):
    if (len(values) != 2 or len(values[0]) not in (5, 8, 13, 16, 24)
            or any(len(row) != len(values[0]) for row in values)
            or any(type(n) is not int or n < 0 for row in values for n in row)):
        raise ValueError("Incomplete allocator probe")
    return values


def costs(lines, arguments):
    if "--compare-world" in arguments or "--plan-pairs" in arguments or "--deep-profiles" in arguments:
        yield from owner_costs(lines, arguments)
        return
    heaps = {}
    if "--allocations" in arguments:
        for line in lines:
            if line.startswith("BOUNDARY_ALLOC "):
                key, raw = line[len("BOUNDARY_ALLOC "):].split("] ", 1)
                key, fields = key.split(" [", 1)
                if fields not in ("malloc,realloc,bytes,points_alloc,points_bytes",
                                  "malloc,realloc,bytes,points_alloc,points_bytes,plan_alloc,plan_bytes,plan_peak",
                                  "malloc,realloc,bytes,points_alloc,points_bytes,packet_alloc,packet_bytes,packet_peak,bake_peak,bake_live,plan_alloc,plan_bytes,plan_peak",
                                  "malloc,realloc,bytes,points_alloc,points_bytes,packet_alloc,packet_bytes,packet_peak,bake_peak,bake_live,plan_alloc,plan_bytes,plan_peak,record_reads,record_bytes,largest_read",
                                  "malloc,realloc,bytes,points_alloc,points_bytes,packet_alloc,packet_bytes,packet_peak,bake_peak,bake_live,plan_alloc,plan_bytes,plan_peak,record_reads,record_bytes,largest_read,planner_with_sources_peak,probe_pages,probe_bytes,bearing_reads,bearing_bytes,packet_live,index_live,index_entries"):
                    raise ValueError("Unexpected allocation schema")
                if key in heaps:
                    raise ValueError(f"Repeated allocator probe {key}")
                heaps[key] = check_heap(json.loads(raw))
                if len(heaps[key][0]) != len(fields.split(",")):
                    raise ValueError("Allocator columns differ from the declared schema")
    staged = "--staging-cost" in arguments
    prefix = "STAGE_COST " if staged else "COST_RECORD "
    names = (["bake_cycles", "bake_us", "apply_us", "checkpoint_us", "mount_cycles",
              "mount_us", "worker_result_bytes", "loaded_bytes"] if staged else
             ["plan_cycles", "bake_cycles", "verify_cycles", "total_cycles",
              "elapsed_us", "thread_us", "plan_live_bytes"])
    results = [json.loads(row[len(prefix):]) for row in lines if row.startswith(prefix)]
    districts = not staged and "DISTRICT_ROWS geometry=ok" in lines
    expected = 5 if staged else 8 if districts else 17
    if districts:
        names_required = {f"{kind}_{seed}" for kind in ("neighborhood", "civic", "city", "expansion")
                          for seed in (42, 1703)}
        if {row.get("label") for row in results} != names_required:
            raise ValueError("Missing or repeated district")
        for record in results:
            pages = record.get("pages")
            if (not isinstance(pages, list) or len(pages) != 4 or type(pages[0]) is not int
                    or pages[0] <= 0 or pages != [pages[0], pages[0], 0, 0]):
                raise ValueError("District terrain changed")
    if len(results) != expected or not any(
            row.startswith(f"CONTACT_COST comparisons={expected} ") and row.endswith("failures=0")
            for row in lines):
        raise ValueError("Expected complete contact comparison")
    seen = set()
    for data in results:
        label = data.get("site") or data["label"]
        if label in seen:
            raise ValueError(f"Repeated fixture {label}")
        seen.add(label)
        result = {k: v for k, v in data.items() if k != "rows"}
        rows = data["rows"]
        if not rows:
            raise ValueError("Use a timing run without geometry probes")
        # Early staging records predate the loaded memory column.
        columns = names[:-1] if staged and len(rows[0]) == len(names) else names
        check_rows(rows, columns)
        if "--allocations" in arguments:
            if label not in heaps or len(heaps) != expected or len(rows) != 6:
                raise ValueError("Missing canonical allocation replay")
            differences(rows, 1)
            yield dict(**result, heap=heaps[label])
            continue
        for i, name in enumerate(columns, 1):
            if staged:
                result[name] = differences(rows, i)
                continue
            if len(rows) != 12 or [row[0] for row in rows] != [0, 0, 0, 1, 1, 0, 0, 1, 1, 0, 0, 1]:
                raise ValueError("Missing or reordered plan pairs")
            pairs = [sorted(rows[n:n+2]) for n in range(2, len(rows), 2)]
            deltas = [b[i] - a[i] for a, b in pairs]
            result[name] = dict(pairs=len(pairs), baseline_median=median(a[i] for a, b in pairs),
                                median_delta=median(deltas),
                                median_absolute_control=abs(rows[0][i]-rows[1][i]),
                                increases=sum(x > 0 for x in deltas), paired_deltas=deltas,
                                absolute_controls=[abs(rows[0][i]-rows[1][i])])
        yield result


def view_clocks(samples, windows, history):
    """Match the protected launcher's NVML samples to the actual timed draws."""
    if not windows:
        return {"comparable": False, "reason": "No timed windows"}
    if (len(windows) != len(history)
            or any(len(t) != 3 or any(type(n) is not int or n < 0 for n in t)
                   or t[0] != v or t[1] >= t[2] for t, (v, _) in zip(windows, history))
            or any(t[2] > u[1] for t, u in zip(windows, windows[1:]))):
        raise ValueError("Invalid viewport time windows")
    data = [[], []]
    start = samples.get("observer_unix_s", 0) * 1000
    previous = -1
    for offset, mhz, *_ in samples.get("samples", []):
        if (not isfinite(start) or not isfinite(offset) or not isfinite(mhz)
                or offset < 0 or offset <= previous or mhz < 0):
            raise ValueError("Invalid clock sample")
        previous = offset
        when = start + offset
        for variant, first, last in windows:
            if first <= when < last:
                data[variant].append(mhz)
                break
    clocks = {"MHz": data}
    elapsed = [sum(b - a for v, a, b in windows if v == flag) for flag in (0, 1)]
    if any(len(part) < max(3, duration / 2000) for part, duration in zip(data, elapsed)):
        return dict(clocks, comparable=False, reason="Insufficient in-window clock samples")
    a, b = ([min(p), median(p), max(p)] for p in data)
    # Same 10% range and cross-median tolerances as performance_lab.compare.
    valid = min(a[0], b[0]) > 0 and max(a[2]/a[0], b[2]/b[0], a[1]/b[1], b[1]/a[1]) <= 1.10
    return dict(clocks, comparable=valid, ranges=[a, b])


def frame_tails(history):
    """Keep misses. Never combine separate fixed-camera batches into a fake walk."""
    result = []
    for v in (0, 1):
        intervals = sorted(frame[4] for variant, batch in history if v == variant for frame in batch)
        n = len(intervals)
        if not n:
            raise ValueError("Both viewport versions are required")
        rolling = (sum(row[4] for row in batch[i-59:i+1]) / 60
                   for variant, batch in history if v == variant for i in range(59, len(batch)))
        result.append(dict(frames=n, p95_us=intervals[(95*n-1)//100], p99_us=intervals[(99*n-1)//100],
                           worst_us=intervals[-1], worst_60_us=max(rolling, default=None),
                           above_16ms=sum(t > 16000 for t in intervals),
                           above_20ms=sum(t > 20000 for t in intervals)))
    return result


def analyze(folder):
    receipt = json.loads((folder / "run.json").read_text(encoding="utf-8"))
    status = receipt["result"]
    if not (status["passed"] and status["private_desktop"] and status["runtime_slot"]["qualified"]
            and status.get("exit_code") == 0):
        raise ValueError("Unqualified runtime check")
    command = receipt["command"]
    scripts = [arg for arg in command if arg.endswith(".gd")]
    rendered = "--isolated-render" in command
    if (command.count("--script") != 1 or len(scripts) != 1
            or command.index(scripts[0]) != command.index("--script") + 1
            or scripts[0] not in ("res://tests/terrain_contact_cost.gd", "res://tests/terrain_contact_runtime.gd")
            or command.count("--headless") + command.count("--isolated-render") != 1
            or receipt.get("isolated_render") != rendered or "--temporary" not in command):
        raise ValueError("Unexpected terrain check or display mode")
    lines = read_check_console(folder).decode().splitlines()
    if scripts[0] == "res://tests/terrain_contact_cost.gd":
        if rendered:
            raise ValueError("Expected headless field measurements")
        yield from costs(lines, command)
        return
    prefix = "CONTACT_VIEW " if rendered else "RUNTIME_SITE "
    rows = [json.loads(line[len(prefix):]) for line in lines if line.startswith(prefix)]
    if not rows or "RUNTIME_CONTACT sites=3 failures=0" not in lines:
        raise ValueError("Incomplete contact run")
    labels = (["cathedral_0", "house_0", "house_3"] if "--foundations" in receipt["command"]
              else ["west_edge", "east_edge", "single_plate"] if "--pavement-edges" in receipt["command"]
              else ["offset", "shared", "approach"] if "--corridors" in receipt["command"]
              else ["neighborhood", "city", "bank_32"] if "--districts" in receipt["command"]
              else ["mine", "lake_40", "lake_52"])
    if sorted(row["label"] for row in rows) != sorted(labels * (2 if rendered else 1)):
        raise ValueError("Missing or repeated fixture")
    if rendered and (len({(r["label"], r["camera"]) for r in rows}) != len(rows)
                     or len({r["size"] for r in rows}) != 1):
        raise ValueError("Duplicate camera or different viewport sizes")
    auxiliary = {}
    for key in ("BLOCKS", "RESTORE"):
        tag = f"RUNTIME_{key} "
        records = [json.loads(line[len(tag):]) for line in lines if line.startswith(tag)]
        if records and sorted(item["label"] for item in records) != sorted(labels):
            raise ValueError(f"Incomplete {key} replay")
        auxiliary[key.lower()] = {item["label"]: item for item in records}
    for row in rows:
        result = {"site": row["label"]}
        history = row["history"]
        if rendered:
            result.update(camera=row["camera"], size=row["size"])
            names = ["gpu_us", "render_cpu_us", "draws", "primitives", "interval_us"]
            length = 60 if "--long-views" in receipt["command"] else 18
            if len(history) not in ((36,) if length == 60 else (18, 48)):
                raise ValueError("Incomplete view pairs")
            for variant, batch in history:
                if (type(variant) is not int or variant not in (0, 1) or len(batch) != length
                        or any(len(frame) != 5 or any(type(n) is not int or n < 0 for n in frame)
                               or not all((frame[0], frame[2], frame[3], frame[4])) for frame in batch)):
                    raise ValueError("Invalid viewport batch")
            result["intervals"] = frame_tails(history)
            result["clocks"] = view_clocks(status.get("process_observer") or {}, row.get("windows"), history)
            history = [[variant, *map(median, zip(*batch))] for variant, batch in history]
        else:
            names = ["stream_cycles", "stream_us", "sweep_cycles", "sweep_us", "hits", "retained_bytes"]
            if len(history) != 48 or type(row["samples"]) is not int or row["samples"] <= 0:
                raise ValueError("Incomplete floor sweep rounds")
            if len(history[0]) == 6:
                names.pop()  # Earlier runs predate the retained memory column.
            check_rows(history, names)
            if (len(row["counts"]) != 2 or any(len(side) != 7 or any(type(n) is not int or n < 0 for n in side)
                                             for side in row["counts"])):
                raise ValueError("Missing terrain work counts")
            result.update(counts=row["counts"], sweeps=24 * row["samples"])
            if any(sample[5] != 12 * row["samples"] for sample in history):
                raise ValueError("Mismatched floor sweeps")
            for key, records in auxiliary.items():
                if not records:
                    continue
                replay = records[row["label"]]
                columns = ["cycles", "us"] + (["retained_bytes"] if key == "restore" else [])
                check_rows(replay["history"], columns)
                if [v[0] for v in replay["history"]] != [v[0] for v in history]:
                    raise ValueError(f"Mismatched {key} pair order")
                result[f"{key}_cycles"] = differences(replay["history"], 1)
                result[f"{key}_us"] = differences(replay["history"], 2)
                if key == "restore":
                    result["restore_bytes"] = replay["bytes"]
                    result["restore_retained_bytes"] = differences(replay["history"], 3)
        for index, name in enumerate(names, 1):
            result[name] = differences(history, index)
        yield result


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("folders", type=Path, nargs="+")
    for path in parser.parse_args().folders:
        print(json.dumps({"run": path.name, "results": list(analyze(path))}, indent=2))
