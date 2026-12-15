# SPDX-License-Identifier: 0BSD
"""Compare ordinary one-tick positions on two completed diagnostic sprints."""
import argparse
from collections import defaultdict
import json
import math
from pathlib import Path
from statistics import fmean

from analyze_frame_budget import late, split
from analyze_walking_performance import analyze, read_run


def prepare(meta, rows):
    gate = analyze(meta, rows)
    if not gate['valid']:
        raise ValueError('Invalid capture: ' + ', '.join(gate['errors']))
    if not (meta['diagnostic'] and meta.get('sprint_jump') and meta['pacing'] == 'uncapped'):
        raise ValueError('Expected an uncapped diagnostic sprint')
    if meta['presentation'].get('renderer') != 'forward_plus':
        raise ValueError('Expected Forward+')
    index = {name: i for i, name in enumerate(meta['columns'])}
    fields = ('phase', 'grounded', 'yaw', 'terrain_queued', 'pipeline_draw', 'pipeline_specialization',
              'process_cycles', 'draw_cycles', 'draw_calls', 'primitives')
    if not set(fields).issubset(index):
        raise ValueError('Incomplete diagnostic counters')
    frames = []
    for row in rows:
        frame = split(row, index, True)
        values = {k: row[index[k]] for k in fields}
        for field, value in values.items():
            if field != 'yaw' and (not float(value).is_integer() or value < 0):
                raise ValueError('Missing or invalid diagnostic counter: ' + field)
        if values['grounded'] not in (0, 1):
            raise ValueError('Invalid grounding flag')
        frame.update(values, position=tuple(row[index[k]] for k in ('x', 'y', 'z')))
        frames.append(frame)
    if sum(f['steps'] for f in frames) != meta['physics_frames']:
        raise ValueError('Tick counts do not reconcile')
    return frames


def route(frames):
    misses = [f for f in frames if late(f['elapsed'])]
    return dict(frames=len(frames), late=len(misses),
                late_empty_queue=sum(f['terrain_queued'] == 0 for f in misses),
                one_tick=sum(f['steps'] == 1 for f in frames),
                one_tick_over_10ms=sum(f['steps'] == 1 and f['elapsed'] > 10000 for f in frames),
                counters={key: [min(f[key] for f in frames), max(f[key] for f in frames)]
                          for key in ('pipeline_draw', 'pipeline_specialization')})


def nearest(source, target):
    """Choose by geometry alone. Resolve ties by the earlier frame number."""
    groups = defaultdict(list)
    for f in target:
        if f['steps'] == 1:
            groups[f['phase'], f['grounded']].append(f)
    result = {}
    for f in source:
        if f['steps'] != 1:
            continue
        candidates = ((math.dist(f['position'], g['position']), g['frame'])
                      for g in groups[f['phase'], f['grounded']]
                      if abs(math.remainder(g['yaw'] - f['yaw'], math.tau)) <= .01)
        match = min(candidates, default=None)
        if match is not None:
            result[f['frame']] = match
    return result


def mutual(first, second):
    reverse = nearest(second, first)
    a = {f['frame']: f for f in first}
    b = {f['frame']: f for f in second}
    return [(distance, a[i], b[j]) for i, (distance, j) in nearest(first, second).items()
            if reverse[j][1] == i]


def compare(matches, radius):
    pairs = [(a, b) for distance, a, b in matches if distance <= radius]
    if not pairs:
        raise ValueError('No reciprocal matches within the radius')
    both, neither, mixed = [], [], []
    for a, b in pairs:
        if late(a['elapsed']) != late(b['elapsed']):
            mixed.append((a, b) if late(a['elapsed']) else (b, a))
        elif late(a['elapsed']):
            both.append((a, b))
        else:
            neither.append((a, b))
    # A sensitivity check only. Do not mix parts to estimate a real frame rate.
    def best_parts(a, b):
        aa, bb = a['segments']['draw'], b['segments']['draw']
        return min(aa, bb) + min(a['elapsed'] - aa, b['elapsed'] - bb)
    def mean_segment(group, key):
        return fmean(f['segments'][key] for pair in group for f in pair) if group else None
    diff = None
    if mixed:
        diff = dict(
            mean_us=fmean(a['elapsed'] - b['elapsed'] for a, b in mixed),
            segments_us={k: fmean(a['segments'][k] - b['segments'][k] for a, b in mixed)
                         for k in mixed[0][0]['segments']},
            more_cycles={k: sum(a[k] > b[k] for a, b in mixed) for k in ('process_cycles', 'draw_cycles')},
            absolute_counts={k: fmean(abs(a[k] - b[k]) for a, b in mixed)
                             for k in ('draw_calls', 'primitives')})
    return dict(radius_m=radius, pairs=len(pairs), both_late=len(both), neither_late=len(neither),
                first_only=sum(late(a['elapsed']) and not late(b['elapsed']) for a, b in pairs),
                second_only=sum(late(b['elapsed']) and not late(a['elapsed']) for a, b in pairs),
                both_over_10ms=sum(min(a['elapsed'], b['elapsed']) > 10000 for a, b in pairs),
                best_parts_over_10ms=sum(best_parts(a, b) > 10000 for a, b in pairs),
                mean_best_parts_us=fmean(best_parts(a, b) for a, b in pairs),
                both_late_process_us=mean_segment(both, 'process_callbacks'),
                neither_late_process_us=mean_segment(neither, 'process_callbacks'),
                late_minus_on_time=diff)


def check_identity(a, b):
    for key in ('save_sha256', 'slot', 'route'):
        if not a.get(key) or a[key] != b.get(key):
            raise ValueError('Missing or different ' + key)
    if not a.get('sha256') or not b.get('sha256') or a['sha256'] == b['sha256']:
        raise ValueError('Expected two distinct recordings')
    if a.get('landmark', {}).get('id') != b.get('landmark', {}).get('id'):
        raise ValueError('Different landmarks')
    def legs(meta):
        return [(p['id'], p['label']) for p in meta['phases']]
    if legs(a) != legs(b) or len(set(k for k, _ in legs(a))) != len(legs(a)):
        raise ValueError('Different or ambiguous phase IDs')


def report(first, second):
    a, b = read_run(first), read_run(second)
    check_identity(a[0], b[0])
    x, y = prepare(*a), prepare(*b)
    matches = mutual(x, y)
    return dict(captures=[first.name, second.name], routes=[route(x), route(y)],
                comparisons=[compare(matches, r) for r in (.25, .5, 1.0)],
                scope='Nearby player positions only. Timings include waits. No change or FPS qualification.')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('first', type=Path)
    parser.add_argument('second', type=Path)
    args = parser.parse_args()
    print(json.dumps(report(args.first, args.second), indent=2))
