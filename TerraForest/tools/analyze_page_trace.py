# SPDX-License-Identifier: 0BSD
"""Validate native plane reuse and moving camera windows on a frozen revision."""
import math
import re
from statistics import fmean, median

from analyze_walking_performance import distribution

LENGTH = 192
REFERENCE = ['x_mm', 'y_mm', 'z_mm', 'full_us', 'hidden']
DECISIONS = ['query_us', 'searched', 'kept', 'expired', 'hidden', 'entered', 'restored']
MEASURED = ['wall_us', 'change_us', 'cpu_us', 'gpu_us', 'draws']


def summary(values):
    return dict(distribution(values), median=median(values), mean=fmean(values))


def table(rows, width):
    if (len(rows) != LENGTH or any(len(row) != width or any(type(t) is not int for t in row)
                                    for row in rows)):
        raise ValueError('Missing or malformed camera sample')


def policy(rows, quota, pages, reference):
    table(rows, len(DECISIONS))
    previous = 0
    for i, (row, cap) in enumerate(zip(rows, reference)):
        cost, searched, kept, expired, hidden, entered, restored = row
        limit = pages if i == quota == 0 else quota
        if (min(row) < 0 or cost == 0 or kept + expired != previous
                or searched != min(limit, pages - kept) or restored > expired
                or hidden != previous + entered - restored or entered > pages - previous
                or not kept <= hidden <= min(cap, kept + searched)
                or (i == quota == 0 and hidden != cap)):
            raise ValueError('Inconsistent coverage or discovery cost')
        previous = hidden
    costs, searches, kept, expired, hidden, entered, restored = map(list, zip(*rows))
    return dict(quota=quota, full_seed=quota == 0, query_us=summary(costs), searches=sum(searches),
                rechecked=sum(kept)+sum(expired), kept=sum(kept), expired=sum(expired),
                omitted=sum(hidden), omissions_per_draw=summary(hidden),
                share=sum(hidden)/sum(reference) if sum(reference) else None,
                entered=sum(entered), restored=sum(restored), restore_at_end=previous,
                max_changes=max(a+b for a, b in zip(entered, restored)),
                median_changes=median(a+b for a, b in zip(entered, restored)),
                nonempty_draws=sum(n > 0 for n in hidden))


def renderer(windows):
    samples = [row for window in windows for row in window]
    result = {field: summary(list(values)) for field, values in zip(MEASURED, zip(*samples))}
    durations = [row[0] for row in samples]
    # Do not let a rolling window cross the camera reset between repeats.
    slowest = max(sum(row[0] for row in window[i:i+60])
                  for window in windows for i in range(LENGTH-59))
    result.update(windows=len(windows), frames=len(samples), fps=1e6/fmean(durations),
                  slowest_60_fps=60e6/slowest, over_10ms=sum(t > 10000 for t in durations),
                  late=sum(t*61 > 1000000 for t in durations),
                  window_medians_us=[median(row[0] for row in w) for w in windows],
                  window_means_us=[fmean(row[0] for row in w) for w in windows])
    return result


def movement_sections(windows, caps, decisions):
    """Keep the original order. Never select poses by the timing result."""
    for group in windows:
        counts = [[s[4] for s in w] for w in group]
        if any(c != counts[0] for c in counts[1:]):
            raise ValueError('Submission sequence changed between camera repetitions')
    sections = []
    for start in range(0, LENGTH, 32):
        area = slice(start, start+32)
        pairs = [(a[area], b[area]) for a, b in zip(*windows)]
        removed = sum(x[4]-y[4] for x, y in zip(*pairs[0]))
        saved = [fmean(x[0]-y[0] for x, y in zip(a, b)) for a, b in pairs]
        free = [fmean(x[0]-y[0]+y[1] for x, y in zip(a, b)) for a, b in pairs]
        sections.append(dict(first=start, poses=32, potential=sum(caps[area]),
                             omitted=sum(row[4] for row in decisions[area]),
                             mean_draw_reduction=removed/32, saved_us=saved, free_update_saved_us=free))
    return sections


def analyze_trace(trial, frames, clocks=()):
    n = trial['tested']
    if (trial['valid'] is not True or trial['same_revision'] is not True
            or trial['restored'] is not True or trial['unsafe'] != 0
            or trial['layout'] not in ([1920, 1080, 4, 6220800], [1920, 1080, 5, 8294400])
            or trial['script_differences'] != 0 or type(n) is not int or not 1 <= n <= 1024
            or trial['first'] != frames-LENGTH or trial['first'] < 0
            or trial['reference_columns'] != REFERENCE or trial['columns'] != DECISIONS
            or trial['window_columns'] != MEASURED or trial['quotas'] != [0, 16, 64]
            or len(trial['rows']) != 3 or not 0 <= trial['max_eye_error_mm'] <= 2
            or type(trial['gather_us']) is not int or trial['gather_us'] <= 0):
        raise ValueError('Missing reference or unsafe camera replay')
    refs = trial['reference_rows']
    table(refs, len(REFERENCE))
    if any(us <= 0 or not 0 <= cap <= n for _, _, _, us, cap in refs):
        raise ValueError('Inconsistent reference')
    points = [row[:3] for row in refs]
    distance = sum(math.dist(a, b) for a, b in zip(points, points[1:])) / 1000
    if not distance:
        raise ValueError('Stationary camera trace')
    caps = [r[4] for r in refs]
    policies = [policy(rows, quota, n, caps) for rows, quota in zip(trial['rows'], trial['quotas'])]
    end = 0
    control, measured = trial['images'], trial['windows']
    if len(control) != 4 or len(measured) != 8:
        raise ValueError('Incomplete repetitions')
    hashes = control[0]['digests']
    if len(hashes) != LENGTH//16 or any(not re.fullmatch('[0-9a-f]{64}', h) for h in hashes):
        raise ValueError('Missing sampled image hashes')
    speeds = []
    windows = [[], []]
    order = [False, True, True, False, True, False, False, True]
    for i, (w, active) in enumerate(zip(control + measured, order[:4] + order)):
        begin, stop = w['window_us']
        if (w['active'] is not active or w['valid'] is not True or type(begin) is not int
                or type(stop) is not int or begin < end or stop <= begin):
            raise ValueError('Invalid camera window or order')
        end = stop
        rows = w['samples']
        if i < 4:
            if rows or w['digests'] != hashes:
                raise ValueError('Moving image mismatch')
            continue
        table(rows, len(MEASURED))
        if (w['digests'] or sum(row[0] for row in rows) != stop-begin
                or any(min(wall, cpu, gpu, draws) <= 0 or work < 0 or work > wall
                       or (work > 0) != active for wall, work, cpu, gpu, draws in rows)):
            raise ValueError('Invalid camera timing or readback inside measured window')
        windows[active].append(rows)
        if clocks:
            middle = (begin + stop) / 2000
            t, speed, *_ = min(clocks, key=lambda row: abs(middle-row[0]))
            speeds.append(speed if abs(t-middle) <= 750 else None)
    sections = movement_sections(windows, caps, trial['rows'][1])
    a, b = map(renderer, windows)
    return dict(pages=n, poses=LENGTH, first=trial['first'], path_m=distance, images=len(hashes),
                gather_us=trial['gather_us'], potential=sum(caps), full_query_us=summary([r[3] for r in refs]),
                policies=policies, original=a, sparse=b, approx_MHz=speeds, sections=sections,
                free_update_mean_us=b['wall_us']['mean']-b['change_us']['mean'],
                saved_window_medians_us=[x-y for x, y in zip(a['window_medians_us'], b['window_medians_us'])],
                saved_window_means_us=[x-y for x, y in zip(a['window_means_us'], b['window_means_us'])],
                scope='Last camera poses on final resident geometry. Only quota 16 rendered. Excludes gathering and reset. GPU times and drawing counts can lag. Diagnostic only.')
