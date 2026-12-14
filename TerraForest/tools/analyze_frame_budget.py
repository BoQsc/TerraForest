# SPDX-License-Identifier: 0BSD
"""Account for every microsecond in an existing walking capture, without replay."""
import argparse
from collections import Counter
import json
import math
from pathlib import Path
from statistics import fmean
import zlib

from analyze_walking_performance import BUDGET_MS, analyze, distribution, read_run, slowest_60


def us(ms):
    value = ms * 1000
    if not math.isfinite(value) or value < 0 or abs(value - round(value)) > 1e-5:
        raise ValueError('Expected nonnegative microsecond timing')
    return round(value)


def split(row, index, diagnostic):
    def get(key):
        return row[index[key]]
    elapsed, before, process, draw = (us(get(key)) for key in
        ('frame_ms', 'before_process_ms', 'process_to_draw_ms', 'draw_ms'))
    if elapsed == 0 or before + process + draw != elapsed:
        raise ValueError('Frame boundaries do not reconcile')
    segments = dict(before_process=before, process_to_draw=process, draw=draw)
    steps = None
    if diagnostic:
        physics, callbacks, after = (us(get(key)) for key in
            ('physics_callbacks_ms', 'process_callbacks_ms', 'after_process_ms'))
        steps = get('physics_steps')
        if (physics > before or callbacks + after != process or steps < 0
                or not float(steps).is_integer() or (not steps and physics)):
            raise ValueError('Nested timing or physics step count is inconsistent')
        segments = dict(before_other=before-physics, physics_callbacks=physics,
                        process_callbacks=callbacks, after_process=after, draw=draw)
    return dict(frame=int(get('frame')), elapsed=elapsed, segments=segments, steps=steps)


def late(duration):
    return duration * 61 > 1_000_000


def summarize(frames):
    """Use disjoint intervals. GPU and nested node spans never enter the sum."""
    if not frames:
        return None
    durations = [f['elapsed'] for f in frames]
    misses = [f for f in frames if late(f['elapsed'])]
    bounds = Counter()
    for f in misses:
        draw = f['segments']['draw']
        draw_over, other_over = late(draw), late(f['elapsed']-draw)
        label = ('both' if draw_over and other_over else 'draw' if draw_over
                 else 'outside_draw' if other_over else 'combined')
        bounds[label] += 1
    stages = {}
    for key in frames[0]['segments']:
        values = [f['segments'][key]/1000 for f in frames]
        stages[key] = dict(mean=fmean(values), p99=distribution(values)['p99'], maximum=max(values),
                           late_mean=fmean(f['segments'][key]/1000 for f in misses) if misses else None)
    return dict(frames=len(frames), late=len(misses), over_reserve=sum(t*61 > 800_000 for t in durations),
                fps=1e6/fmean(durations), mean_ms=fmean(durations)/1000,
                mean_gap_ms=max(0, fmean(durations)/1000-BUDGET_MS),
                excess_ms=sum(f['elapsed']*61-1_000_000 for f in misses)/61_000,
                already_over={k: bounds[k] for k in ('draw','outside_draw','both','combined')},
                stages_ms=stages)


def bursts(frames):
    groups = []
    for i, f in enumerate(frames):
        if not late(f['elapsed']):
            continue
        if not i or not late(frames[i-1]['elapsed']):
            groups.append([])
        groups[-1].append(f)
    peak = max(groups, key=len, default=[])
    return dict(episodes=len(groups), isolated=sum(len(g) == 1 for g in groups),
                longest=len(peak), first_frame=peak[0]['frame'] if peak else None,
                last_frame=peak[-1]['frame'] if peak else None)


def owners(meta, frames):
    # Only the retained worst-frame snapshots have per-node instrumentation.
    # A parent can enclose child work. Compare owners within each pass only.
    available = {f['frame'] for f in frames}
    details = meta.get('worst_frame_details', [])
    ids = [row['frame'] for row in details]
    if len(set(ids)) != len(ids) or set(ids)-available:
        raise ValueError('Snapshot does not have a unique matching frame')
    result = {}
    for k in ('physics_callbacks', 'process_callbacks'):
        totals = Counter()
        n = 0
        for row in details:
            spans = row.get(k, {}).get('categories_us', {})
            if not spans:
                continue
            n += 1
            for name, value in spans.items():
                if not math.isfinite(value) or value < 0:
                    raise ValueError('Invalid callback duration')
                totals[name or '(unlabelled)'] += value
        if n:
            result[k] = dict(sampled_frames=n, mean_ms={name: v/(1000*n)
                              for name, v in totals.most_common()})
    return result


def account(meta, rows):
    index = {name: i for i, name in enumerate(meta['columns'])}
    frames = [split(row, index, meta['diagnostic']) for row in rows]
    if not frames:
        raise ValueError('Empty capture')
    window = slowest_60(rows, index)
    result = dict(route=summarize(frames), bursts=bursts(frames), slowest_60=None,
                  phases=[], callback_samples=owners(meta, frames))
    # Keep a late frame after another late frame separate from the start
    # of a hitch. Physics catch-up can otherwise obscure the original delay.
    groups = {'in_budget': [], 'first_late': [], 'continuing_late': []}
    for i, current in enumerate(frames):
        if not late(current['elapsed']):
            groups['in_budget'].append(current)
        elif i and late(frames[i-1]['elapsed']):
            groups['continuing_late'].append(current)
        else:
            groups['first_late'].append(current)
    result['sequence'] = {name: summarize(group) for name, group in groups.items()}
    result['worst_frames_us'] = sorted(frames, key=lambda x: -x['elapsed'])[:10]
    if 'x' in index and 'z' in index:
        # A held movement key need not translate the body. An unchanged
        # position can also mean no physics tick, a jump or a camera turn.
        motion = {'moved': [], 'unchanged': []}
        ix, iz = index['x'], index['z']
        for i in range(1, len(rows)):
            a, b = rows[i-1], rows[i]
            distance = math.hypot(b[ix]-a[ix], b[iz]-a[iz])
            motion['moved' if distance >= .001 else 'unchanged'].append(frames[i])
        result['xz_displacement'] = dict(minimum_m=.001, no_predecessor=1,
                                         **{k: summarize(v) for k, v in motion.items()})
    if window:
        start = window['first_frame']-frames[0]['frame']
        selected = frames[start:start+60]
        result['slowest_60'] = dict(first=window['first_frame'], last=window['last_frame'],
                                    **summarize(selected))
    for phase in meta['phases']:
        part = frames[phase['first']:phase['end']]
        result['phases'].append(dict(label=phase['label'], first=phase['first'],
                                     end=phase['end'], summary=summarize(part)))
    if meta['diagnostic']:
        result['physics_steps'] = {key: summarize([f for f in frames if min(2, f['steps']) == count])
                                   for count, key in enumerate(('zero','one','multiple'))}
        multiple = [i for i in range(1,len(frames)) if frames[i]['steps'] >= 2]
        result['multiple_with_predecessor'] = len(multiple)
        result['multiple_after_late'] = sum(late(frames[i-1]['elapsed']) for i in multiple)
    return result


def report(folder):
    meta, rows = read_run(folder)
    gate = analyze(meta, rows)
    if not gate['valid']:
        raise ValueError('Invalid capture: ' + ', '.join(gate['errors']))
    result = account(meta, rows)
    if result['route']['late'] != gate['over_61fps_budget']:
        raise ValueError('Frame count disagrees with walking gate')
    if 'frame_targets' in gate:
        # Preserve the route validator's throughput, reserve and floor rules.
        result['frame_targets'] = gate['frame_targets']
    if 'late_render_matches' in gate:
        # Already validated against each draw's host timestamps by analyze().
        result['late_render_matches'] = gate['late_render_matches']
    if (folder/'run.json').is_file():
        from performance_lab import conditions
        receipt = json.loads((folder/'run.json').read_bytes())
        result['conditions'] = conditions(receipt, meta, gate['seconds']*1000)
    result.update(capture=folder.name, pacing=meta['pacing'], diagnostic=meta['diagnostic'],
                  route_61fps_pass=gate['route_61fps_pass'],
                  capacity_qualification_pass=gate['capacity_qualification_pass'],
                  cadence_ms=gate['cadence_ms'], budget_ms=BUDGET_MS,
                  scope='Elapsed intervals include waits. Owner samples can overlap. No attribution of delayed GPU work to CPU frames or qualification of changes.')
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--summary', action='store_true', help='Print one row per capture')
    parser.add_argument('captures', nargs='+', type=Path)
    args = parser.parse_args()
    try:
        results = [report(path.resolve()) for path in args.captures]
    except (ValueError, KeyError, OSError, StopIteration, zlib.error) as error:
        parser.error(str(error))
    if args.summary:
        print('capture  pacing  diagnostic  frames  late  episodes  longest  slow60_fps  gap_ms  p99_ms  worst_ms  GPU_MHz_min/median/max')
        for result in results:
            window = result['slowest_60']
            clocks = result.get('conditions', {}).get('MHz', [])
            print(result['capture'], result['pacing'], result['diagnostic'],
                  result['route']['frames'], result['route']['late'],
                  result['bursts']['episodes'], result['bursts']['longest'],
                  round(window['fps'], 2) if window else '-',
                  round(window['mean_gap_ms'], 3) if window else '-',
                  result['cadence_ms']['p99'], result['cadence_ms']['max'],
                  '/'.join(map(str, clocks)) or '-')
    else:
        print(json.dumps(results, indent=2, allow_nan=False))


if __name__ == '__main__':
    main()
