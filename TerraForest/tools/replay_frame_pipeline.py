# SPDX-License-Identifier: 0BSD
"""Offline two-stage schedule on every original frame of an uncapped walk."""
import argparse
import json
from pathlib import Path
from statistics import fmean
import zlib

from analyze_frame_budget import late, split, tick_work
from analyze_walking_performance import analyze, distribution, read_run


def pipeline_replay(frames, handoff_us=0):
    """Replay the recorded packet order. Keep one producer and one consumer."""
    if type(handoff_us) is not int or handoff_us < 0:
        raise ValueError('Handoff must be a nonnegative integral cost in microseconds')
    if not frames:
        raise ValueError('Need a complete frame sequence')

    def describe(intervals):
        prefix = [0]
        for elapsed in intervals:
            prefix.append(prefix[-1] + elapsed)
        worst = max((prefix[i] - prefix[i-60] for i in range(60, len(prefix))), default=None)
        return dict(frames=len(intervals), elapsed_us=prefix[-1], fps=1e6/fmean(intervals),
                    slowest_60_fps=60e6/worst if worst else None,
                    over_10ms=sum(v > 10000 for v in intervals),
                    over_reserve=sum(v*61 > 800000 for v in intervals),
                    late=sum(late(v) for v in intervals), **distribution(intervals))

    def scenario(mode):
        # The producer may begin packet i only after i-1 has reached its
        # draw. The serialized tail includes applying state on the main thread.
        # Delaying the start uses only *completed* prior work, never current
        # draw cost or the duration of preparation which is about to begin.
        intervals, ages = [], []
        previous_draw_start = previous_end = 0
        previous_prep = completed_draw = in_flight = 0
        for f in frames:
            parts = f['segments']
            draw = parts['draw']
            prep = f['elapsed'] - draw
            concurrent = prep
            if mode == 'before_process':
                concurrent = (parts['before_process'] if 'before_process' in parts
                              else parts['physics_callbacks'] + parts['before_other'])
            elif mode == 'serial':
                concurrent = 0
            if not 0 <= concurrent <= prep or draw < 0 or f['elapsed'] <= 0:
                raise ValueError('Invalid pipeline segment')
            delay = max(0, completed_draw - previous_prep) if mode == 'delayed' else 0
            start = previous_draw_start + delay if mode != 'serial' else previous_end
            draw_start = max(start + concurrent, previous_end) + (prep - concurrent)
            if mode != 'serial':
                draw_start += handoff_us
            end = draw_start + draw
            intervals.append(end - previous_end)
            ages.append(end - start)
            completed_draw, in_flight = in_flight, draw
            previous_prep, previous_draw_start, previous_end = prep, draw_start, end
        return dict(interval=describe(intervals), packet_age_us=dict(mean=fmean(ages), **distribution(ages)),
                    age_over_61fps_period=sum(late(age) for age in ages))

    return dict(handoff_us=handoff_us, scope='Recorded order and work per packet held fixed. No display, contention or simulation-rate model. Diagnostic only.',
                **{name: scenario(name) for name in ('serial', 'before_process', 'full', 'delayed')})


def fixed_rate_demand(frames, tick):
    """Mean work at 60 ticks and 100 draws per second, unchanged unit costs."""
    draw = fmean(f['segments']['draw'] for f in frames)
    other = tick['observed_mean_nonstep_us'] - draw
    if other < -1e-6:
        raise ValueError('Draw exceeds total non-step time')
    other = max(other, 0)
    fixed = .6 * tick['mean_step_us']
    return dict(draw_us=draw, other_nonstep_us=other, step_equivalent_us=fixed,
                serial_us=draw+other+fixed,
                overlap_or_removal_needed_us=max(0, draw+other+fixed-10000),
                remaining_after_perfect_step_overlap_us=10000-other-max(draw, fixed),
                remaining_after_perfect_prep_overlap_us=10000-max(draw, other+fixed))


def replay_capture(folder, handoff_us=0):
    meta, rows = read_run(folder)
    gate = analyze(meta, rows)
    if not gate['valid'] or meta['pacing'] != 'uncapped':
        raise ValueError(f'{folder.name} needs a validated uncapped capture')
    index = {name: i for i, name in enumerate(meta['columns'])}
    frames = [split(row, index, meta['diagnostic']) for row in rows]
    if any(b['frame'] <= a['frame'] for a, b in zip(frames, frames[1:])):
        raise ValueError('Non-monotonic frame IDs')
    result = pipeline_replay(frames, handoff_us)
    baseline = result['serial']['interval']
    if (baseline['late'] != gate['over_61fps_budget'] or
            abs(baseline['elapsed_us'] - gate['seconds'] * 1e6) > 1):
        raise ValueError('Serial replay disagrees with source')
    result.update(capture=folder.name, diagnostic=meta['diagnostic'],
                  draw_alone_over_10ms=sum(f['segments']['draw'] > 10000 for f in frames),
                  draw_alone_late=sum(late(f['segments']['draw']) for f in frames))
    if 'tick_trace' in meta:
        tick = tick_work(meta['tick_trace'], frames, meta['actor_body_profile'])['fixed_60hz']
        if tick:
            result['fixed_rate_demand'] = fixed_rate_demand(frames, tick)
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('captures', nargs='+', type=Path)
    parser.add_argument('--handoff-us', type=int, default=0,
                        help='Hypothetical serialized cost per packet in the three overlap scenarios')
    parser.add_argument('--json', action='store_true')
    args = parser.parse_args()
    try:
        results = [replay_capture(p.resolve(), args.handoff_us) for p in args.captures]
    except (ValueError, KeyError, OSError, StopIteration, zlib.error) as error:
        parser.error(str(error))
    if args.json:
        print(json.dumps(results, indent=2, allow_nan=False))
        return
    print('Fixed packet replay only, no prediction of gameplay or display latency')
    print('capture  scheduling  mean_rate  slow60  over10  over_reserve  late  p95_us  worst_us  age_p95_us')
    for result in results:
        for name in ('serial', 'before_process', 'full', 'delayed'):
            scenario = result[name]
            cadence = scenario['interval']
            print(result['capture'], name, round(cadence['fps'], 2), round(cadence['slowest_60_fps'] or 0, 2),
                  cadence['over_10ms'], cadence['over_reserve'], cadence['late'], cadence['p95'], cadence['max'],
                  scenario['packet_age_us']['p95'])


if __name__ == '__main__':
    main()
