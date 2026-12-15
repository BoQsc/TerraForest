# SPDX-License-Identifier: 0BSD
"""Compare host and device intervals in complete, profiled settlement turns."""
import argparse
from collections import Counter
import json
from pathlib import Path
from statistics import correlation, fmean, median

from analyze_frame_budget import late, split
from analyze_walking_performance import analyze, read_run


def join_markers(meta, rows):
    """After ordinary validation, require both marker streams to agree."""
    trace = meta['turn_markers']
    misses = meta['late_render_matches']
    if (trace['overflow'] or misses['overflow'] or any(meta['render_marker_stats'][key]
            for key in ('repeated', 'reversed', 'truncated'))):
        raise ValueError('Incomplete device marker stream')
    index = {name: i for i, name in enumerate(meta['columns'])}
    frames = rows[meta['phases'][7]['first']:]
    markers = trace['rows']
    # Asynchronous recording may lack the final completion. Never bridge a hole.
    if not markers or len(frames) - len(markers) not in (0, 1):
        raise ValueError('Expected every turn frame except possibly the last')
    by_frame = {r[0]: dict(zip(misses['columns'], r, strict=True)) for r in misses['rows']}
    device = markers[0][1]
    measured, missing = [], []
    for i, row in enumerate(frames):
        stamp = split(row, index, True)
        dt = stamp['elapsed']
        f = stamp['frame']
        if i == len(markers):
            missing.append(dict(frame=f, dt=dt, late=late(dt)))
            continue
        num, number, gap, follows, count, lights, first, last, ns = markers[i]
        end = meta['start_ticks_us'] + row[index['end_us']]
        start = end - stamp['segments']['draw']
        if (num != f or number != device + i or not follows or count != 4 or ns <= 0
                or min(gap, lights) < 0 or not start <= first <= last <= end
                or gap + lights > last - first):
            raise ValueError('Frame, light sequence or host bounds mismatch')
        m = by_frame.get(f)
        if late(dt) != (m is not None) or (m and (number, first, last, ns) !=
                tuple(m[k] for k in ('device_frame', 'begin_cpu_us', 'end_cpu_us', 'gpu_span_ns'))):
            raise ValueError('Late and turn markers disagree')
        measured.append(dict(frame=f, phase=row[index['phase']], steps=stamp['steps'],
                             dt=dt, gpu_ns=ns, pre=dt-stamp['segments']['draw'],
                             before=first-start, gap=gap, lights=lights, other=last-first-gap-lights,
                             inside=last-first, tail=end-last, peak=m['after'] if m else None))
    return measured, missing


def timing_changes(group):
    """Use exactly the same adjacent one-tick host pairs at each offset."""
    pairs = [i for i in range(3, len(group)-1)
             if group[i]['phase'] == group[i-1]['phase']
             and group[i]['steps'] == group[i-1]['steps'] == 1
             and group[i-3]['phase'] == group[i]['phase'] == group[i+1]['phase']]
    if len(pairs) < 2:
        raise ValueError('Too few one-tick pairs')
    def changes(key, lag=0):
        return [group[i-lag][key] - group[i-lag-1][key] for i in pairs]
    dt, tail, inside = (changes(key) for key in ('dt', 'tail', 'inside'))
    offsets = {}
    for lag in (-1, 0, 1, 2):
        device = [ns/1000 for ns in changes('gpu_ns', lag)]
        def association(values):
            if min(len(set(values)), len(set(device))) >= 2:
                return round(correlation(values, device), 4)
            return None
        offsets[lag] = dict(median_error_us=median(abs(x-y) for x, y in zip(dt, device)),
                            tail_r=association(tail), inside_r=association(inside))
    return dict(pairs=len(pairs), unchanged_error_us=median(map(abs, dt)), offsets=offsets)

def summary(data):
    def charge(key):
        remaining = [q['dt'] - q[key] for q in data]
        return dict(mean_us=round(fmean(q[key] for q in data), 2),
                    still_late=sum(map(late, remaining)), still_over_10ms=sum(t > 10000 for t in remaining))
    return dict(matched=len(data), late=sum(late(q['dt']) for q in data),
                over_10ms=sum(q['dt'] > 10000 for q in data),
                gpu_over_10ms=sum(q['gpu_ns'] > 10000000 for q in data),
                gpu_late=sum(q['gpu_ns']*61 > 1000000000 for q in data),
                both_late=sum(late(q['dt']) and q['gpu_ns']*61 > 1000000000 for q in data),
                peak_after=Counter(q['peak'] for q in data if q['peak']),
                stages={k: charge(k) for k in ('pre', 'before', 'gap', 'lights', 'other', 'inside', 'tail')},
                changes=timing_changes(data))


def inspect(folder):
    meta, rows = read_run(folder)
    result = analyze(meta, rows)
    if not (result['valid'] and meta.get('turn_sweeps') and meta.get('diagnostic')
            and meta['pacing'] == 'uncapped' and meta['presentation']['renderer'] == 'forward_plus'
            and len(meta['phases'][7:]) == 4 and 'late_render_matches' in result and 'turn_markers' in result):
        raise ValueError('Expected a valid uncapped four-turn Forward+ diagnostic with device measurements')
    measured, missing = join_markers(meta, rows)
    phases = {p['label']: timing_changes([r for r in measured if r['phase'] == p['id']])
              for p in meta['phases'][7:]}
    return dict(stream=meta['sha256'], missing=missing, turns=phases, combined=summary(measured))


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('folder', type=Path)
    print(json.dumps(inspect(parser.parse_args().folder), indent=2, allow_nan=False))
