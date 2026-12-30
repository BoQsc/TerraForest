# SPDX-License-Identifier: 0BSD
"""Compare uninterrupted Place camera runs. No launch or report writes."""
from itertools import accumulate
from pathlib import Path
from statistics import median
import hashlib
import json
import math
import sys
import zlib

sys.path.insert(0, str(Path(__file__).resolve().parents[3] / "tools"))
from analyze_walking_performance import BUDGET_MS, distribution

# Two identical controls, followed by AB, BA, AB as required by the
# runtime frame plan. The second pair reverses order to expose drift.
ROUTE_ORDER = "AAABBAAB"


def load_route(blob, record):
    """Read both full-quality passes without dropping outliers or staging a copy."""
    if len(blob) != record["packed"] or record["sha256"] != hashlib.sha256(blob).hexdigest():
        raise ValueError("Timeline changed after capture")
    if not (0 < len(blob) <= 1024**2 and 0 < record["bytes"] <= 4*1024**2):
        raise ValueError("Unexpected timeline size")
    stream = zlib.decompressobj()
    try:
        raw = stream.decompress(blob, record["bytes"]+1)
    except zlib.error as exc:
        raise ValueError("Invalid compressed timeline") from exc
    if len(raw) != record["bytes"] or not stream.eof or stream.unused_data or stream.unconsumed_tail:
        raise ValueError("Incomplete or trailing timeline data")
    groups = json.loads(raw)
    if set(groups) != {"gameplay", "uncapped"}:
        raise ValueError("Expected both gameplay and uncapped samples")
    order = [*groups["gameplay"], *groups["uncapped"]]
    if any(len(group) != 4 for group in groups.values()) or len({len(lap["frame_usec"]) for lap in order}) != 1:
        raise ValueError("Unequal motion coverage")
    for first, last in zip(order, order[1:]):
        if first["last_ms"] > last["first_ms"]:
            raise ValueError("Overlapping measured intervals")
    if any(r["first_ms"] >= r["last_ms"] for r in order):
        raise ValueError("Invalid clock interval")
    if len({(r["limit"], r["sync"]) for r in groups["gameplay"]}) != 1 or groups["gameplay"][0]["limit"] <= 0:
        raise ValueError("Unstable gameplay settings")
    if any(r["limit"] or r["sync"] for r in groups["uncapped"]):
        raise ValueError("Second pass is still capped")
    return groups


def deadlines(laps):
    """Count every miss. A run of misses cannot bridge a lap reset."""
    fields = {}
    for rate, budget, key in ((1,10000,"10ms"), (61,800000,"capacity"),
                              (61,1000000,"61Hz"), (60,1000000,"60Hz")):
        total = longest = 0
        for lap in laps:
            streak = 0
            for us in lap["frame_usec"]:
                if us*rate > budget:
                    total += 1
                    streak += 1
                    longest = max(longest,streak)
                else:
                    streak = 0
        fields["miss_"+key] = total
        fields["streak_"+key] = longest
    return fields


def frames(laps):
    """Report each real interval and measure rolling cost only within a lap."""
    intervals = []
    windows = []
    max_usec = 0
    peak_lap = peak_frame = 0
    for lap_index, lap in enumerate(laps):
        values = lap["frame_usec"]
        if len(values) < 60 or any(type(t) is not int or t <= 0 for t in values):
            raise ValueError("A lap needs at least 60 complete frame intervals")
        if any(len(lap[k]) != len(values) or any(t < 0 or not math.isfinite(t) for t in lap[k])
               for k in ("cpu", "gpu", "draws", "triangles")):
            raise ValueError("Incomplete cost measurements")
        elapsed = list(accumulate(values, initial=0))
        # Resolve equal-cost windows in capture order. Indices let an
        # author examine a doorway, bend or turn without another capture.
        span, start = max(((b-a, i) for i, (a, b) in enumerate(zip(elapsed, elapsed[60:]))),
                          key=lambda item: item[0])
        windows.append((span, lap_index, start))
        largest = max(values)
        if largest > max_usec:
            max_usec = largest
            peak_lap, peak_frame = lap_index, values.index(largest)
        intervals.extend(values)
    if not intervals:
        raise ValueError("No complete motion samples")
    stats = distribution([t / 1000 for t in intervals])
    duration, lap_index, start = max(windows, key=lambda item: item[0])
    return dict(count=len(intervals), **stats, **deadlines(laps), worst60=duration/60000,
                worst_lap=lap_index, worst_start=start, peak_lap=peak_lap, peak_frame=peak_frame,
                late=sum(t > 1000*BUDGET_MS for t in intervals),
                over20=sum(t > 20000 for t in intervals), over33=sum(t > 33000 for t in intervals),
                **{k: median(t for lap in laps for t in lap[k]) for k in ("cpu", "gpu", "draws", "triangles")})


def clocks(observer, windows):
    """Align the sampled GPU frequency to the actual measured lap windows."""
    start = observer.get("observer_unix_s", 0)*1000
    samples = observer.get("samples", [])
    values = []
    for a,b in windows:
        # A burst of readings on one lap cannot stand in for the next one.
        times = [a]
        for sample in samples:
            if len(sample)<2:
                return ()
            when,mhz = start+sample[0],sample[1]
            if a<=when<b:
                if not math.isfinite(mhz) or mhz<=0 or (len(times)>1 and when<=times[-1]):
                    return ()
                values.append(mhz)
                times.append(when)
        times.append(b)
        if len(times)<3 or any(right-left>2000 for left,right in zip(times,times[1:])):
            return ()
    ms = sum(b-a for a,b in windows)
    if len(values) < max(3, ms/2000):
        return ()
    return min(values), median(values), max(values)


def trip(groups, observer, cadences):
    """Reduce both cadences without allowing graphics settings to drift."""
    result = {}
    for phase in ("gameplay", "uncapped"):
        laps = groups[phase]
        rates = (laps[0]["limit"], laps[0]["sync"])
        if cadences.setdefault(phase, rates) != rates:
            raise ValueError(f"{phase} cap or VSync changed")
        if any(min(lap["cpu"]) <= 0 or min(lap["gpu"]) <= 0 or
               lap["cycles"] <= 0 or lap["thread_us"] <= 0 for lap in laps):
            raise ValueError("Missing or invalid timing counter")
        windows = [(lap["first_ms"], lap["last_ms"]) for lap in laps]
        result[phase] = clocks(observer, windows), frames(laps)
    return result


def comparable_clocks(first, second):
    """Each argument holds the minimum, median and maximum sampled MHz."""
    for row in (first, second):
        if not row or len(row) != 3 or not all(math.isfinite(v) for v in row) or not 0 < row[0] <= row[1] <= row[2]:
            return False
    return max(first[2]/first[0], second[2]/second[0], first[1]/second[1], second[1]/first[1]) <= 1.10


def compare_series(runs):
    """Sort by timestamp so the order of command-line groups cannot imply alternation."""
    ordered = [runs[key] for key in sorted(runs)]
    if len(ordered) < 2 or any(candidate for candidate, _, _ in ordered[:2]):
        raise ValueError("Start with two baseline runs")
    start, repeat = (item[2] for item in ordered[:2])
    if any(row["count"] != start["count"] for _, _, row in ordered):
        raise ValueError("Different numbers of intervals")
    keys = ("cpu", "gpu", "p95", "p99", "max", "worst60", "late")
    noise = {k: abs(start[k]-repeat[k]) for k in keys}
    pairs = []
    for i in range(2, len(ordered)-1, 2):
        a, b = ordered[i:i+2]
        if a[0] == b[0]:
            continue
        earlier, revised = (b, a) if a[0] else (a, b)
        pairs.append(dict(clocks=comparable_clocks(earlier[1], revised[1]),
                          delta={k: revised[2][k]-earlier[2][k] for k in keys}))
    order = "".join("B" if item[0] else "A" for item in ordered)
    # The old authoring report had consecutive AB (or BA) pairs. Keep
    # their clock diagnostics readable, distinguish the current protocol.
    balanced = order == ROUTE_ORDER
    coverage = len(pairs) >= 3 and 2 + len(pairs)*2 == len(ordered) and (
            balanced or order[2:] in ("AB"*len(pairs), "BA"*len(pairs)))
    baseline = comparable_clocks(ordered[0][1], ordered[1][1])
    return dict(noise=noise, pairs=pairs, order=order, alternating=coverage, balanced=balanced, baseline_clocks=baseline,
                matched=coverage and baseline and all(pair["clocks"] for pair in pairs))
