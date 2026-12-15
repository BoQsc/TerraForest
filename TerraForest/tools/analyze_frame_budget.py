# SPDX-License-Identifier: 0BSD
"""Account for every microsecond in an existing walking capture, without replay."""
import argparse
from collections import Counter
import json
import math
from pathlib import Path
from statistics import fmean, median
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


PLAN_QUERIES = ('readiness_us', 'support_us', 'hazard_us', 'clearance_us')
PLAN_COUNTS = ('route_work', 'readiness_probes', 'readiness_cache_hits', 'edges',
               'support_rays', 'support_cache_hits', 'support_raycasts',
               'water_queries', 'water_batches', 'shape_queries', 'sweeps')
PLAN_FIELDS = PLAN_QUERIES + PLAN_COUNTS + (
    'route_work_limit', 'planning_us', 'planning_thread_cycles', 'planning_thread_cpu_us',
    'graph_nodes', 'streaming_requests')


def planning_work(entries):
    """Planner work is separate from movement guards and residency."""
    if not any(k.startswith('plan_') for k in entries[0]):
        return None
    samples = []
    for e in entries:
        row = {k[5:]: v for k, v in e.items() if k.startswith('plan_')}
        if set(row) != set(PLAN_FIELDS):
            raise ValueError('Missing or unknown planning fields')
        wall = row['planning_us']
        # The four disjoint sub-timers are rounded to microseconds. The
        # whole-pass timer samples integer microseconds at either end.
        query = sum(row[k] for k in PLAN_QUERIES)
        if (row['route_work_limit'] not in (12, 48) or row['route_work'] > row['route_work_limit']
                or row['support_cache_hits'] + row['support_raycasts'] != row['support_rays']
                or wall > e['planning_us'] or query > wall+3 or not row['planning_thread_cycles']):
            raise ValueError('Planner counters disagree with the observed pass')
        samples.append(dict(row, outer_us=e['planning_us'], remainder_us=wall-query))

    def summarize_passes(passes):
        if not passes:
            return None
        sums = {k: sum(p[k] for p in passes) for k in PLAN_COUNTS + PLAN_QUERIES +
                ('outer_us', 'planning_us', 'planning_thread_cycles', 'planning_thread_cpu_us', 'remainder_us')}
        total = sums['route_work']
        return dict(ticks=len(passes), totals=sums,
                    native_us=distribution([p['planning_us'] for p in passes]),
                    units=distribution([p['route_work'] for p in passes]),
                    mean_us={k: sums[k] / len(passes) for k in PLAN_QUERIES +
                             ('outer_us', 'planning_us', 'remainder_us')},
                    cycles_per_unit=sums['planning_thread_cycles']/total if total else None,
                    count_limit=sum(p['route_work'] == p['route_work_limit'] for p in passes),
                    no_work=sum(not p['route_work'] for p in passes),
                    at_least_750us=sum(p['planning_us'] >= 750 for p in passes),
                    at_least_750us_below_limit=sum(p['planning_us'] >= 750 and
                                                  p['route_work'] < p['route_work_limit'] for p in passes),
                    pending_ticks=sum(p['streaming_requests'] > 0 for p in passes),
                    graph_nodes_max=max(p['graph_nodes'] for p in passes))

    return dict(all=summarize_passes(samples),
                by_limit={str(n): summarize_passes([p for p in samples if p['route_work_limit'] == n])
                          for n in (12, 48)},
                scope='One native advance per host tick. The time threshold is checked after work. '
                      'A duration above it cannot establish why the pass stopped. Units can have different costs.')


def resident_allowance(entries):
    """Implied joint host and body allowance at 3 ms if other intervals stay fixed."""
    groups = {'all': []}
    for e in entries:
        work = e['host_us'] + e['body_us']
        other = e['step_wall_us'] - e['open_probe_us'] - e['close_probe_us'] - work
        if other < 0:
            raise ValueError('Negative unassigned step time')
        available = 3000 - other
        cut = max(0, work - available)
        # Keep the three body intervals the existing motor, animation mixer
        # and motion guard would still need. Then include the planner and
        # resident readiness. Omit all other host/body cost in this model.
        motion = e['movement_us'] + e['animation_us'] + e['guard_us']
        remaining = None
        if 'resident_ready_us' in e:
            kept_host = e['resident_ready_us'] + e['planning_us']
            if kept_host + e['awareness_us'] + e['population_us'] > e['host_us']:
                raise ValueError('Overlapping resident checks and navigation phases')
            remaining = other + motion + kept_host
        if motion > e['body_us']:
            raise ValueError('Overlapping body movement and motion guard')
        observation = (work, available, cut, other + motion, remaining)
        groups['all'].append(observation)
        if e['body_ticks'] and e['body_ticks'] == e['residents']:
            groups.setdefault(str(e['residents']), []).append(observation)

    def describe(samples):
        work, available, cuts, three, five = zip(*samples)
        # A negative allowance remains visible. Even eliminating the entire
        # owner cannot meet the budget at that step's other costs.
        percentages = [100*c/w for w, c in zip(work, cuts) if w]
        def pressure(values):
            if None in values:
                return None
            return dict(median_us=median(values), over_3ms=sum(t > 3000 for t in values))

        return dict(ticks=len(samples), median_work_us=median(work),
                    keeping_motion_animation_guard=pressure(three),
                    also_keeping_planning_readiness=pressure(five),
                    median_available_us=median(available), min_available_us=min(available),
                    p05_available_us=sorted(available)[math.ceil(.05*len(samples))-1],
                    median_cut_us=median(cuts), impossible=sum(a < 0 for a in available),
                    with_measured_work=len(percentages),
                    median_cut_percent=median(percentages) if percentages else None,
                    p95_cut_percent=distribution(percentages)['p95'] if percentages else None)

    return {name: describe(samples) for name, samples in groups.items()}


def decision_sensitivity(entries, frames):
    """Bounds with every other recorded interval held fixed, not a rescheduled run."""
    # The navigation host precedes each body's animation, intent and move.
    # Intent includes guard time. Never charge the guard or its queries twice.
    for e in entries:
        if (e['awareness_us'] + e['planning_us'] + e['population_us'] > e['host_us']
                or e['animation_us'] + e['movement_us'] + e['intent_us'] > e['body_us']):
            raise ValueError('Overlapping decision or movement phases')
    step = [e['step_wall_us'] for e in entries]
    draw = [f['elapsed'] for f in frames]
    results = {}
    for name, extra in [('probes', ('open_probe_us', 'close_probe_us')),
                        ('and_awareness', ('awareness_us',)),
                        ('and_movement_animation', ('movement_us', 'animation_us')),
                        ('and_body_intent', ('intent_us',))]:
        for i, e in enumerate(entries):
            omit = sum(e[k] for k in extra)
            step[i] -= omit
            draw[e['sample']] -= omit
        results[name] = dict(mean_step_us=fmean(step), steps_over_3ms=sum(t > 3000 for t in step),
                             steps_over_4ms=sum(t > 4000 for t in step),
                             draws_over_10ms=sum(t > 10000 for t in draw),
                             draws_over_reserve=sum(t*61 > 800000 for t in draw),
                             draws_late_61=sum(late(t) for t in draw),
                             draws_late_60=sum(t*60 > 1000000 for t in draw),
                             longest_draw_us=max(draw))
    return dict(scope='Cumulative zero-cost scenarios on the recorded schedule. No skipping, rescheduling or FPS forecast.',
                ticks=len(entries), frames=len(draw), scenarios=results,
                joint_allowance_us=resident_allowance(entries))


def tick_work(trace, frames, profiled):
    """Join callback samples to frames, with a separate closing gap per tick."""
    columns = trace['columns']
    required = {'sample', 'tick', 'open_us', 'callbacks_us', 'open_probe_us',
                'close_probe_us', 'tail_us', 'host_us', 'actors_us', 'player_us',
                'body_us', 'body_ticks', 'residents', 'planning_us', 'population_us', 'movement_us',
                'intent_us', 'guard_us', 'motion_us'}
    rows = trace['rows']
    if (type(trace['ticks']) is not int or type(trace['overflow']) is not int
            or trace['overflow'] != 0 or not 0 < len(rows) == trace['ticks'] <= 4096
            or len(set(columns)) != len(columns) or not required.issubset(columns)
            or trace['bodies'] is not profiled or type(profiled) is not bool):
        raise ValueError('Incomplete tick trace or incompatible counters')
    groups = {name: [] for name in ('single', 'single_late', 'first_of_multiple', 'catch_up')}
    steps_us = []
    reduced_us = []
    ordered = []
    cursor = 0
    previous = None
    for sample, frame in enumerate(frames):
        steps = frame['steps']
        if not steps:
            continue
        end = cursor + int(steps)
        if end > len(rows):
            raise ValueError('Missing tick for recorded physics step')
        parts = frame['segments']
        start = None
        charged = 0
        for offset, raw in enumerate(rows[cursor:end]):
            if len(raw) != len(columns) or any(type(v) is not int or v < 0 for v in raw):
                raise ValueError('Invalid tick row')
            entry = dict(zip(columns, raw))
            if (entry['sample'] != sample or (previous is not None and entry['tick'] != previous + 1)
                    or (start is not None and entry['open_us'] != start)):
                raise ValueError('Tick order or boundary mismatch')
            previous = entry['tick']
            callback = entry['callbacks_us']
            charged += callback
            wall = callback + entry['close_probe_us'] + entry['tail_us']
            start = entry['open_us'] + wall
            if (entry['open_probe_us'] > callback or entry['body_ticks'] > entry['residents']
                    or entry['planning_us'] + entry['population_us'] > entry['host_us']
                    or entry['movement_us'] > entry['body_us']
                    or entry['intent_us'] > entry['body_us']
                    or entry['guard_us'] > entry['intent_us']
                    or (not profiled and (entry['body_us'] or entry['body_ticks']))):
                raise ValueError('Inconsistent per-body or probe accounting')
            measured = sum(entry[k] for k in ('host_us', 'actors_us', 'player_us', 'body_us', 'open_probe_us'))
            if measured > callback:
                raise ValueError('Overlapping top-level physics costs')
            entry['other_callbacks_us'] = callback - measured
            entry['step_wall_us'] = wall
            ordered.append(entry)
            steps_us.append(wall)
            # Optimistic sensitivity test only. This is not permission to
            # skip or defer route decisions or any active population work.
            reduced_us.append(wall - entry['open_probe_us'] - entry['close_probe_us']
                              - entry['planning_us'] - entry['population_us'])
            if steps == 1:
                groups['single'].append(entry)
                if late(frame['elapsed']):
                    groups['single_late'].append(entry)
            else:
                groups['catch_up' if offset else 'first_of_multiple'].append(entry)
        if charged != parts['physics_callbacks'] or start != charged + parts['before_other']:
            raise ValueError('Tick timings disagree with recorded frame')
        cursor = end
    if cursor != len(rows):
        raise ValueError('Unmatched tick')

    def describe(entries):
        if not entries:
            return None
        result = dict(ticks=len(entries))
        for key in entries[0]:
            if key in ('tick', 'sample'):
                continue
            if not profiled and key in ('body_ticks', 'body_us', 'animation_us', 'ragdolls_us',
                                        'movement_us', 'intent_us', 'guard_us'):
                continue
            values = [entry[key] for entry in entries]
            result[key] = dict(mean=fmean(values), **distribution(values))
        return result

    def pressure(first, last):
        steps = steps_us[first:last]
        reduced = reduced_us[first:last]
        return dict(steps=len(steps), over_3ms=sum(t > 3000 for t in steps),
                    over_4ms=sum(t > 4000 for t in steps),
                    over_5ms=sum(t > 5000 for t in steps),
                    excluding_probes_planning_population_over_4ms=sum(t > 4000 for t in reduced),
                    excluding_probes_planning_population_over_5ms=sum(t > 5000 for t in reduced))

    allowance = None
    if len(steps_us) >= 60:
        # Fixed 60 Hz simulation scenario. Keep tick work as measured, allow
        # the count of draws to change. These are necessary average costs
        # for the remaining work, never predictions or qualification gates.
        prefix = [0]
        for duration in steps_us:
            prefix.append(prefix[-1] + duration)
        start = max(range(cursor - 59), key=lambda i: prefix[i+60] - prefix[i])
        busy = prefix[start+60] - prefix[start]
        first_tick = rows[start][columns.index('tick')]
        mean_step = fmean(steps_us)
        total_nonstep = sum(f['elapsed'] for f in frames) - prefix[-1]
        allowance = dict(first_tick=first_tick, last_tick=first_tick+59,
                         all_steps=pressure(0, cursor), busiest_steps=pressure(start, start+60),
                         mean_step_us=mean_step, step_wall_us=distribution(steps_us),
                         worst_60_steps_us=busy,
                         observed_mean_nonstep_us=total_nonstep / len(frames),
                         mean_remaining_100fps_us=(1_000_000 - mean_step * 60) / 100,
                         worst_remaining_100fps_us=(1_000_000 - busy) / 100,
                         worst_remaining_61fps_reserve_us=(800_000 - busy) / 61,
                         longest_step_us=max(steps_us),
                         steps_over_10ms=sum(t > 10_000 for t in steps_us),
                         steps_over_61fps=sum(late(t) for t in steps_us))
    bounds = None
    if profiled and {'awareness_us', 'animation_us'}.issubset(columns):
        bounds = decision_sensitivity(ordered, frames)
    return dict(ticks=cursor, body_timers=profiled, fixed_60hz=allowance, decision_sensitivity=bounds,
                planning=planning_work(ordered),
                scope='Host, other actors, player and body callbacks are disjoint. Subphases and query times overlap. Tail includes work and waits until the next engine signal.',
                **{name: describe(entries) for name, entries in groups.items()})


def position_lifetime(points, radius):
    """First exit from a box around the last admitted player position."""
    if not points or not math.isfinite(radius) or radius <= 0:
        raise ValueError('Need movement positions and a positive radius')
    anchor = None
    periods = []
    for point in points:
        if len(point) != 3 or not all(math.isfinite(x) for x in point):
            raise ValueError('Invalid player position')
        if anchor is None or any(abs(x - y) > radius for x, y in zip(anchor, point)):
            anchor = tuple(point)
            periods.append(0)
        periods[-1] += 1
    return dict(radius_m=radius, frames=len(points), refreshes=len(periods),
                mean_draws=fmean(periods), median_draws=median(periods),
                single_draw=sum(n == 1 for n in periods), at_least_seven=sum(n >= 7 for n in periods))


def page_passes(trial, clocks=()):
    """Validate frozen windows independently of score and summarize pass cost."""
    windows = trial['windows']
    geometric = 'barriers' in trial
    if (trial['valid'] is not True or trial['reference'] is not True
            or trial['columns'] != ['wall_us', 'cpu_us', 'gpu_us']
            or [w['reduced'] for w in windows] != [0,1,2,2,1,0,1,2,0,0,2,1]):
        raise ValueError('Missing reference or incomplete page comparison')
    if geometric and trial['barriers']['same_revision'] is not True:
        raise ValueError('Stale predictions for static pages')
    costs = [[], [], []]
    counts = [trial['counts'], None, None]
    pairs = [[], [], []]
    speeds = []
    end = 0
    for w in windows:
        key = w['reduced']
        begin, stop = w['window_us']
        rows = w['samples']
        if (type(key) is not int or w['pixels'] is not True or w['stable'] is not True
                or len(rows) != 48 or begin < end or stop <= begin
                or any(len(row) != 3 or any(type(t) is not int or t <= 0 for t in row) for row in rows)
                or sum(row[0] for row in rows) != stop - begin):
            raise ValueError('Unstable page window, mismatched pixels or missing samples')
        if counts[key] is None:
            counts[key] = w['counts']
        if (w['counts'] != counts[key] or len(w['counts']) != 2
                or any(type(n) is not int or n <= 0 for n in w['counts'])):
            raise ValueError('Page workload changed on repeat')
        costs[key].extend(rows)
        pairs[key].append([median(v) for v in zip(*rows)])
        end = stop
        if clocks:
            middle_ms = (begin + stop) / 2000
            t, speed, *_ = min(clocks, key=lambda row: abs(middle_ms-row[0]))
            if abs(t-middle_ms) <= 750:
                speeds.append(speed)

    nearby = trial['nearby']
    offsets = ([(0, .1), (.12, 0), (0, -.5), (-.12, .6), (0, 1.5), (0, 0)] if geometric else
               [(0, .1), (.5, 0), (0, -.5), (0, 0)])
    if (len(nearby) != len(offsets) or any(v['restored'] is not True for v in nearby)
            or any(not math.isclose(v['right_m'], x, abs_tol=1e-6)
                   or not math.isclose(v['yaw_rad'], yaw, abs_tol=1e-6)
                   for v, (x, yaw) in zip(nearby, offsets))
            or any(type(v[k]) is not bool for v in nearby for k in ('identical','combined_identical'))
            or (geometric and any(not v['identical'] or not v['combined_identical'] for v in nearby))
            or nearby[-1]['yaw_rad'] != 0 or nearby[-1]['right_m'] != 0
            or not nearby[-1]['identical'] or not nearby[-1]['combined_identical']
            or [nearby[-1][k] for k in ('before','trial','both')] != counts):
        raise ValueError('Missing adjacent views or failed page restoration')
    camera_first = geometric and trial['barriers'].get('from_eye') is True
    native = camera_first and trial['barriers'].get('native') is True
    result = dict(geometry=geometric, poses=len(nearby),
                  method='camera' if camera_first else 'prop' if geometric else 'image',
                  modes=(['original','whole page','whole page plus refinement'] if camera_first
                         else ['original','trim color','trim color and shadows']),
                  color_mismatches=sum(not v['identical'] for v in nearby),
                  combined_mismatches=sum(not v['combined_identical'] for v in nearby),
                  nearby=nearby, approx_MHz=speeds,
                  scope='Frozen final view, separate from gameplay. Renderer and device timings overlap. Selection time excluded.')
    if geometric:
        result['coverage'] = trial['barriers']
    if native:
        proof = trial['barriers']
        if (counts[1] != counts[2] or proof['stable'] is not True or proof['different'] != 0
                or proof['capped'] is not False or proof['tested'] <= 0 or len(proof['native_us']) != 64
                or any(type(t) is not int or t <= 0 for t in proof['native_us'])):
            raise ValueError('Native coverage comparison incomplete or inconsistent')
        result.update(method='native', modes=['original', 'retained mask', 'recompute mask each draw'],
                      native_us=dict(distribution(proof['native_us']), median=median(proof['native_us'])),
                      scope='Third mode includes recomputation on prepared bounds. Discovery and application excluded.')
    for i, name in enumerate(('original','color','combined')):
        stats = dict(mode=result['modes'][i], counts=counts[i], windows=4, samples=len(costs[i]))
        for j, field in enumerate(trial['columns']):
            values = [row[j] for row in costs[i]]
            stats[field] = dict(distribution(values), median=median(values),
                                mean=fmean(values), window_medians=[w[j] for w in pairs[i]])
        result[name] = stats
    return result


def draw_sensitivity(frames):
    """Keep the original tick mix and all work outside drawing unchanged."""
    scenarios = {}
    for label, saved in [('faster_1ms', lambda t: min(t, 1000)),
                         ('draw_at_most_5ms', lambda t: max(0, t - 5000)),
                         ('free_draw', lambda t: t)]:
        elapsed = [f['elapsed'] - saved(f['segments']['draw']) for f in frames]
        scenarios[label] = dict(over_10ms=sum(t > 10000 for t in elapsed), late=sum(late(t) for t in elapsed))
    return scenarios


def account(meta, rows):
    index = {name: i for i, name in enumerate(meta['columns'])}
    frames = [split(row, index, meta['diagnostic']) for row in rows]
    if not frames:
        raise ValueError('Empty capture')
    window = slowest_60(rows, index)
    result = dict(route=summarize(frames), bursts=bursts(frames), slowest_60=None,
                  phases=[], callback_samples=owners(meta, frames))
    if 'page_trial' in meta:
        result['draw_sensitivity'] = draw_sensitivity(frames)
        positions = [tuple(row[index[k]] for k in ('x', 'y', 'z')) for row in rows]
        result['player_position_proxy'] = [position_lifetime(positions, r) for r in (.15, .30, .60)]
    if 'tick_trace' in meta:
        if not meta['diagnostic']:
            raise ValueError('Tick profiling cannot qualify a movement capture')
        result['tick_work'] = tick_work(meta['tick_trace'], frames, meta['actor_body_profile'])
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
    clocks = []
    if (folder/'run.json').is_file():
        from performance_lab import conditions
        receipt = json.loads((folder/'run.json').read_bytes())
        result['conditions'] = conditions(receipt, meta, gate['seconds']*1000)
        clocks = (receipt['result'].get('process_observer') or {}).get('samples', [])
    if 'page_trial' in meta:
        if not meta['diagnostic']:
            raise ValueError('Frozen page comparison requires a diagnostic route')
        result['page_passes'] = page_passes(meta['page_trial'], clocks)
    if 'page_trace' in meta:
        if not meta['diagnostic'] or 'page_trial' in meta:
            raise ValueError('Camera replay requires its own diagnostic route')
        from analyze_page_trace import analyze_trace
        replay = meta['page_trace']
        result['page_trace'] = analyze_trace(replay, len(rows), clocks)
        positions = [tuple(x/1000 for x in row[:3]) for row in replay['reference_rows']]
        result['page_trace']['eye_lifetime'] = position_lifetime(positions, .15)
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
