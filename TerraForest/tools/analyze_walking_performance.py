# SPDX-License-Identifier: 0BSD
"""Strict, lossless-frame walking gate. Completion is not a performance pass."""
import argparse
import hashlib
import json
import math
import statistics
import struct
import zlib
from pathlib import Path
from analyze_frame_trace import render_marker_gaps

CRITICAL_MS = 1000 / 60
BUDGET_MS = 1000 / 61
HEADROOM_MS = BUDGET_MS * .8
DESIGN_MS = 1000 / 100


def distribution(values):
    ordered = sorted(values)
    if not ordered:
        return None
    return {name: ordered[min(len(ordered)-1, math.ceil(q*len(ordered))-1)]
            for name, q in [('median', .5), ('p95', .95), ('p99', .99), ('max', 1)]}


def slowest_60(rows, index):
    """Use exact elapsed microseconds and retain the first tied window."""
    if len(rows) < 60:
        return None
    end = index['end_us']
    # Phase slices retain the original route timestamps.
    origin = rows[0][end] - round(1000 * rows[0][index['frame_ms']])
    def elapsed(i):
        return rows[i+59][end] - (rows[i-1][end] if i else origin)
    start = max(range(len(rows)-59), key=elapsed)
    duration = elapsed(start)
    if duration <= 0:
        return None
    sample = rows[start:start+60]
    means = {}
    for key in ('x', 'z', 'before_process_ms', 'process_to_draw_ms', 'draw_ms',
                'physics_callbacks_ms', 'draw_calls', 'gpu_delayed_ms'):
        if key in index:
            data = [r[index[key]] for r in sample]
            if key in ('x', 'z') or min(data) >= 0:
                means[key] = statistics.fmean(data)
    return dict(first_frame=int(sample[0][index['frame']]), last_frame=int(sample[-1][index['frame']]),
                fps=60_000_000/duration, mean=means)


def publication_replay(host_us, cost_us=250):
    """Test one extra pre-draw operation against fixed, recorded frame costs.

    All policies have the same 60-frame history requirement. The observed draw
    of the current frame is used only to score the decision after it is made.
    """
    deadline = round(DESIGN_MS * 1000)
    stats = {k: dict(granted=0, over_budget=0, new_misses=0)
             for k in ('fixed_half', 'recent_p95', 'recent_max')}
    history = []
    could_fit = 0
    for spent, draw in host_us:
        if len(history) == 60:
            ordered = sorted(history)
            reserves = dict(fixed_half=deadline // 2,
                            recent_p95=ordered[math.ceil(.95 * len(ordered)) - 1],
                            recent_max=ordered[-1])
            actual = spent + draw
            could_fit += actual + cost_us <= deadline
            for name, reserve in reserves.items():
                if spent + cost_us + reserve <= deadline:
                    stats[name]['granted'] += 1
                    stats[name]['over_budget'] += actual + cost_us > deadline
                    stats[name]['new_misses'] += actual <= deadline < actual + cost_us
            history.pop(0)
        history.append(draw)
    return dict(cost_us=cost_us, history_frames=min(60, len(host_us)),
                decisions=max(0, len(host_us) - 60), could_fit=could_fit, policies=stats)


def frame_targets(rows, index, eligible):
    """Keep 100 FPS throughput, the 10 ms design budget and 61 FPS stability distinct."""
    if not rows:
        return None
    elapsed = [r[index['frame_ms']] for r in rows]
    duration = math.fsum(elapsed)
    if min(elapsed) <= 0:
        return None

    def misses(budget):
        count = longest = run = 0
        for value in elapsed:
            if value > budget:
                count += 1
                run += 1
                longest = max(longest, run)
            else:
                run = 0
        return dict(count=count, longest_run=longest)

    design = misses(DESIGN_MS)
    reserve = misses(HEADROOM_MS)
    stable = misses(BUDGET_MS)
    targets = dict(eligible=eligible, mean_fps=1000 * len(rows) / duration,
                   throughput_100fps_pass=eligible and duration <= len(rows) * DESIGN_MS,
                   design_10ms_pass=eligible and not design['count'],
                   reserve_pass=eligible and not reserve['count'],
                   stable_61fps_pass=eligible and not stable['count'],
                   over_10ms=design, over_reserve=reserve, over_61fps=stable,
                   over_17ms=sum(t > 17 for t in elapsed), over_20ms=sum(t > 20 for t in elapsed))

    # Account for the two disjoint host intervals. The draw interval may
    # include waits. Never add nested physics or delayed GPU measurements.
    fields = ('before_process_ms', 'process_to_draw_ms', 'draw_ms')
    if all(key in index for key in fields):
        deadline_us = round(DESIGN_MS * 1000)
        half_us = deadline_us // 2
        counts = dict(within_both=0, before_only=0, draw_only=0, both_over=0)
        floor_design = floor_stable = split_false_alarms = draw_over = 0
        late_largest = dict.fromkeys((*fields, 'tie'), 0)
        host_us = []
        for row, total in zip(rows, elapsed):
            before, process, draw = (row[index[key]] for key in fields)
            parts = (before, process, draw)
            if (min(parts) < 0 or abs(before + process + draw - total) > .0001
                    or any(abs(v * 1000 - round(v * 1000)) > 1e-5 for v in parts)):
                # Legacy records may lack valid phase stamps. Overall cadence
                # is still available, but a partial split would be misleading.
                return targets
            before_us, process_us, draw_us = (round(x * 1000) for x in parts)
            host_us.append((before_us + process_us, draw_us))
            pre = before_us + process_us > half_us
            if pre:
                counts['both_over' if draw_us > half_us else 'before_only'] += 1
            else:
                counts['draw_only' if draw_us > half_us else 'within_both'] += 1
            split_false_alarms += total <= DESIGN_MS and (pre or draw_us > half_us)
            draw_over += draw_us > deadline_us
            if total > BUDGET_MS:
                longest = max(parts)
                key = fields[parts.index(longest)] if parts.count(longest) == 1 else 'tie'
                late_largest[key] += 1
            floor_design += before_us + draw_us > deadline_us
            floor_stable += (before_us + draw_us) * 61 > 1_000_000
        if eligible:
            # Optimistic bound on this trace only. Preserve faster sections,
            # the other side of the draw boundary and every recorded tick.
            def residual(side):
                times = [min(pair[side], half_us) + pair[1 - side] for pair in host_us]
                return dict(over_10ms=sum(t > deadline_us for t in times),
                            over_reserve=sum(t * 61 > 800_000 for t in times),
                            over_61fps=sum(t * 61 > 1_000_000 for t in times),
                            mean_ms=sum(times) / (1000 * len(times)))
            targets['one_side_5ms'] = dict(before_draw=residual(0), draw=residual(1))
        if eligible and len(host_us) > 60:
            targets['publication_replay'] = publication_replay(host_us)
        targets['host_split_5ms'] = counts
        targets['within_10ms_over_one_half'] = split_false_alarms
        targets['draw_over_10ms'] = draw_over
        targets['longest_section_over_61fps'] = late_largest
        targets['excluding_process_to_draw'] = dict(over_10ms=floor_design, over_61fps=floor_stable)
    return targets


def canopy_publications(events, rows, index, overflow=0):
    """Include the draw that first sees new shadow pixels and its successor."""
    affected = set()
    previous = -1
    if type(overflow) is not int or overflow < 0:
        raise ValueError('Invalid canopy overflow count')
    counters = []
    for event in events:
        if not isinstance(event, (list, tuple)) or not event:
            raise ValueError('Invalid canopy publication')
        if len(event) > 1:
            counters.append(event[1])
        start = event[0]
        if type(start) is not int or not previous < start < len(rows):
            raise ValueError('Invalid canopy publication index')
        previous = start
        affected.update(range(start, min(start + 2, len(rows))))
    def summary(part):
        return dict(frames=len(part), draw_ms=distribution([r[index['draw_ms']] for r in part]),
                    frame_ms=distribution([r[index['frame_ms']] for r in part]),
                    over_61fps_budget=sum(r[index['frame_ms']] > BUDGET_MS for r in part))
    result = dict(publications=len(events), overflow=overflow,
                  update_and_next=summary([rows[i] for i in sorted(affected)]),
                  other=summary([r for i, r in enumerate(rows) if i not in affected]))
    if (overflow or not {'x', 'z', 'end_us'} <= index.keys()
            or len(counters) != len(events) or any(type(n) is not int for n in counters)
            or any(b != a + 1 for a, b in zip(counters, counters[1:]))):
        return result
    # A crossing is a spatial observation. A publication records when a
    # draw first used the mask. Only partition frames when both are known.
    groups = {name: [] for name in ('neither', 'mask_only', 'crossing_only', 'both')}
    for i, (_, inside) in enumerate(crossing_timeline(rows, index)):
        if inside:
            name = 'both' if i in affected else 'crossing_only'
        else:
            name = 'mask_only' if i in affected else 'neither'
        groups[name].append(rows[i])
    def costs(part):
        times = [r[index['frame_ms']] for r in part]
        return dict(frames=len(part), over_10ms=sum(t > DESIGN_MS for t in times),
                    over_reserve=sum(t > HEADROOM_MS for t in times),
                    over_61fps=sum(t > BUDGET_MS for t in times),
                    excess_10ms=math.fsum(max(0, t - DESIGN_MS) for t in times),
                    excess_61fps_ms=math.fsum(max(0, t - BUDGET_MS) for t in times),
                    median_draw_ms=statistics.median(r[index['draw_ms']] for r in part) if part else None)
    result['by_crossing'] = {name: costs(part) for name, part in groups.items()}
    return result


def crossing_timeline(rows, index):
    """Yield the crossing frame index and membership in its half-open 100 ms window."""
    previous = first = None
    last = -math.inf
    for i, row in enumerate(rows):
        cell = (math.floor(row[index['x']] / 32), math.floor(row[index['z']] / 32))
        end = row[index['end_us']]
        if previous is not None and cell != previous:
            last, first = end, i
        previous = cell
        yield first, 0 <= end - last < 100_000


def cell_crossings(rows, index):
    """Partition existing samples once, including the first draw in each new cell.

    A diagonal move is one transition. Another transition restarts the
    window, so a frame is never charged twice. Use measured positions,
    not an assumption about the camera or the cause of a slow frame.
    """
    if not {'x', 'z', 'end_us', 'frame_ms'} <= index.keys():
        return None
    windows = affected = 0
    missed = False
    groups = [[], []]
    offsets = [[] for _ in range(9)]
    for i, (first, inside) in enumerate(crossing_timeline(rows, index)):
        if first == i:
            windows += 1
            missed = False
        cost = rows[i][index['frame_ms']]
        groups[int(inside)].append(cost)
        if first is not None and i - first < len(offsets):
            offsets[i - first].append(cost)
        if inside and cost > BUDGET_MS and not missed:
            affected += 1
            missed = True

    def summary(values):
        return dict(frames=len(values), late=sum(t > BUDGET_MS for t in values),
                    over_headroom=sum(t > HEADROOM_MS for t in values),
                    cadence_ms=distribution(values))

    return dict(cell_m=32, window_ms=100, crossings=windows, crossings_with_miss=affected,
                inside=summary(groups[1]), outside=summary(groups[0]),
                frames_since_crossing=[summary(group) for group in offsets])


def compare_draw_work(rows, index, matched):
    """Local reference for each delayed draw, evaluated after the engine exits.

    Draw and primitive counts are delayed workload indicators. CPU cycles can
    include spinning. Neither timing is evidence of a particular blocked call.
    """
    result = dict(comparable=0, unavailable=0, slow_draws=0, similar_cycles=0,
                  higher_cycles=0, intermediate_cycles=0, worst_draw_excess=None)
    if not {'draw_cycles', 'draw_calls', 'primitives'} <= index.keys():
        result['unavailable'] = len(matched)
        return result
    draw, cycles = index['draw_ms'], index['draw_cycles']
    workload = (index['draw_calls'], index['primitives'])
    for pos, row in enumerate(rows):
        frame = int(row[index['frame']])
        if frame not in matched:
            continue
        neighbors = [rows[j] for j in range(max(0, pos - 10), min(len(rows), pos + 11))
                     if j != pos and rows[j][cycles] > 0 and rows[j][draw] > 0
                     and all(row[k] > 0 and abs(rows[j][k] - row[k]) <= .05 * row[k] for k in workload)]
        if len(neighbors) < 5 or row[cycles] <= 0:
            result['unavailable'] += 1
            continue
        result['comparable'] += 1
        excess = row[draw] - statistics.median(v[draw] for v in neighbors)
        if excess < 2:
            continue
        ratio = row[cycles] / statistics.median(v[cycles] for v in neighbors)
        result['slow_draws'] += 1
        bucket = 'similar_cycles' if ratio <= 1.1 else 'higher_cycles' if ratio > 1.3 else 'intermediate_cycles'
        result[bucket] += 1
        worst = result['worst_draw_excess']
        if worst is None or excess > worst['excess_ms']:
            result['worst_draw_excess'] = dict(frame=frame, excess_ms=excess, cycle_ratio=ratio)
    return result


def late_render_matches(meta, rows, index):
    """Verify delayed markers inside actual late draws, independent of top-gap retention."""
    trace = meta['late_render_matches']
    if not meta['diagnostic'] or trace['overflow'] < 0 or len(trace['rows']) > 4096:
        raise ValueError('Invalid late render diagnostic')
    late = {row[index['frame']]: row for row in rows if row[index['frame_ms']] > BUDGET_MS}
    devices = set()
    matched = set()
    spans, cpu_gaps = [], []
    windows = dict(before=[], inside=[], after=[])
    peaks = {}
    def retain_peak(kind, duration, **fields):
        if kind not in peaks or duration > peaks[kind]['ms']:
            peaks[kind] = dict(ms=duration, **fields)
    for values in trace['rows']:
        sample = dict(zip(trace['columns'], values, strict=True))
        frame = late.pop(sample['process_frame'], None)
        if frame is None or sample['device_frame'] in devices:
            raise ValueError('Duplicate or unrelated late render match')
        devices.add(sample['device_frame'])
        matched.add(sample['process_frame'])
        end = meta['start_ticks_us'] + frame[index['end_us']]
        begin = end - round(frame[index['draw_ms']] * 1000)
        first, last = sample['begin_cpu_us'], sample['end_cpu_us']
        gap, span = sample['largest_cpu_gap_us'], sample['gpu_span_ns']
        if not (begin <= first <= last <= end and 0 <= gap <= last-first
                and math.isfinite(span) and span >= 0):
            raise ValueError('Invalid marker interval on late frame')
        spans.append(span / 1e6)
        cpu_gaps.append(gap / 1000)
        # All four boundaries use the host clock. A long tail can include
        # submission or waiting outside the markers. Never subtract GPU time.
        windows['before'].append((first - begin) / 1000)
        windows['inside'].append((last - first) / 1000)
        windows['after'].append((end - last) / 1000)
        details = dict(frame=sample['process_frame'], device_frame=sample['device_frame'],
                       frame_ms=frame[index['frame_ms']], draw_ms=frame[index['draw_ms']],
                       gpu_span_ms=spans[-1], after_markers_ms=windows['after'][-1],
                       after=sample['after'], before=sample['before'], largest_cpu_gap_ms=cpu_gaps[-1])
        retain_peak('cpu_gap', cpu_gaps[-1], **details)
        retain_peak('after_markers', windows['after'][-1], **details)
        retain_peak('gpu_span', spans[-1], **details)
    return dict(matched=len(spans), unmatched=len(late), overflow=trace['overflow'],
                peaks=peaks,
                draw_work=compare_draw_work(rows, index, matched),
                cpu_draw_ms={name: distribution(values) for name, values in windows.items()},
                after_over_budget=sum(v > BUDGET_MS for v in windows['after']),
                gpu_span_ms=distribution(spans), largest_cpu_gap_ms=distribution(cpu_gaps),
                gpu_over_budget=sum(span > BUDGET_MS for span in spans))


def turn_render_matches(meta, rows, index):
    """Match device markers to turns by host interval, never by arrival order."""
    trace = meta['turn_markers']
    fields = ['frame', 'device', 'split_gap_us', 'next_light', 'lights', 'light_us',
              'begin_us', 'end_us', 'gpu_ns']
    if (not meta.get('turn_sweeps') or not meta['diagnostic'] or trace['columns'] != fields
            or trace['overflow'] < 0 or len(trace['rows']) > 8192):
        raise ValueError('Invalid turn marker trace')
    turns = meta['phases'][7:]
    pending = {row[index['frame']]: (phase['label'], row)
               for phase in turns for row in rows[phase['first']:phase['end']]}
    devices = set()
    groups = {phase['label']: [] for phase in turns}
    for frame, device, gap, light_follows, lights, light_us, first, last, gpu_ns in trace['rows']:
        if frame not in pending or device in devices:
            raise ValueError('Duplicate or unrelated turn render match')
        label, row = pending.pop(frame)
        devices.add(device)
        end = meta['start_ticks_us'] + row[index['end_us']]
        begin = end - round(row[index['draw_ms']] * 1000)
        if not (begin <= first <= last <= end and 0 <= light_us <= last - first
                and (gap == -1 or 0 <= gap <= last - first) and lights >= 0
                and isinstance(light_follows, bool) and (not light_follows or lights and gap >= 0)
                and (lights or light_us == 0) and math.isfinite(gpu_ns) and gpu_ns >= 0):
            raise ValueError('Invalid turn renderer interval')
        groups[label].append(dict(frame=frame, yaw_deg=math.degrees(row[index['yaw']]) % 360,
                                  draw_ms=row[index['draw_ms']], frame_ms=row[index['frame_ms']],
                                  draw_cycles=row[index['draw_cycles']] if 'draw_cycles' in index else None,
                                  split_us=gap if light_follows else None, lights=lights,
                                  light_us=light_us, gpu_ms=gpu_ns / 1e6, after_ms=(end - last) / 1000))
    phases = {}
    for phase in turns:
        group = groups[phase['label']]
        splits = [r for r in group if r['split_us'] is not None]
        phases[phase['label']] = dict(
            matched=len(group), unmatched=phase['end'] - phase['first'] - len(group),
            split_to_light=len(splits), split_us=distribution([r['split_us'] for r in splits]),
            split_over_2ms=sum(r['split_us'] > 2000 for r in splits),
            peak_split=max(splits, key=lambda r: r['split_us'], default=None),
            light_us=distribution([r['light_us'] for r in group if r['lights']]),
            gpu_over_budget=sum(r['gpu_ms'] > BUDGET_MS for r in group),
            gpu_ms=distribution([r['gpu_ms'] for r in group]),
            after_ms=distribution([r['after_ms'] for r in group]))
    return dict(matched=len(devices), unmatched=len(pending), overflow=trace['overflow'], phases=phases)


def frozen_shadow_cost(trace):
    """Retain the two surrounding references, including failed restorations."""
    fields = ['device', 'gpu_ns', 'omni_ns', 'sun_spot_ns', 'opaque_ns', 'draws', 'primitives']
    windows = trace['windows']
    if trace['columns'] != fields or not 3 <= len(windows) <= 27 or len(windows) % 2 != 1:
        raise ValueError('Invalid shadow control shape')
    groups = []
    previous = -1
    for i, window in enumerate(windows):
        data = window['samples']
        if (window['owner'] == 'full') != (i % 2 == 0) or len(data) > 24:
            raise ValueError('Invalid shadow control order or sample count')
        for sample in data:
            if (len(sample) != len(fields) or sample[0] <= previous or min(sample[1], *sample[5:]) < 0
                    or any(t != -1 and not 0 <= t <= sample[1] for t in sample[2:5])):
                raise ValueError('Invalid shadow control sample')
            previous = sample[0]
        counts = {tuple(row[5:]) for row in data}
        groups.append(dict(owner=window['owner'], changed=window.get('changed'), frames=len(data),
                           pixels=window.get('pixels', {}).get('max'),
                           counts=list(counts.pop()) if len(counts) == 1 else None,
                           **{name.replace('_ns', '_ms'): distribution(
                               [row[j] / 1e6 for row in data if row[j] >= 0])
                              for j, name in enumerate(fields[1:5], 1)},
                           omni_samples=sum(row[2] >= 0 for row in data)))
    for i in range(1, len(groups), 2):
        before, control, after = groups[i-1:i+2]
        control['restored'] = (before['counts'] is not None and before['counts'] == after['counts']
                               and before['pixels'] == after['pixels'] == 0
                               and all(group['frames'] == 24 for group in (before, control, after)))
    return groups


def analyze(meta, rows):
    errors = list(meta.get('failures', []))
    if meta.get('actions_requested'):
        actions = meta.get('actions', {})
        covered = {p['label'] for p in meta['phases'] if p['end'] > p['first']}
        if not {'mining', 'mining_recovery', 'barrel_fire', 'explosion_recovery'} <= covered:
            errors.append('Action phase coverage incomplete')
        mining, explosion = actions.get('mining', {}), actions.get('explosion', {})
        if not (mining.get('contacts', 0) > 0 and mining.get('published') and mining.get('settled')):
            errors.append('Mining action incomplete')
        if not (explosion.get('placed') and explosion.get('shots', 0) >= 2 and
                explosion.get('explosions', 0) >= 1 and explosion.get('settled')):
            errors.append('Explosion action incomplete')
    if not rows or len(rows) != meta['frames']:
        errors.append('Missing frames')
    if meta.get('overflow'):
        errors.append('Recorder overflow')
    columns = meta['columns']
    index = {name: i for i, name in enumerate(columns)}
    if len(index) != len(columns):
        raise ValueError('Duplicate columns')
    if any(len(r) != len(columns) or not all(math.isfinite(v) for v in r) for r in rows):
        raise ValueError('Malformed or nonfinite frame')
    def values(key):
        return [r[index[key]] for r in rows]
    times = values('frame_ms')
    ids = values('frame')
    if any(b != a+1 for a, b in zip(ids, ids[1:])):
        errors.append('Nonconsecutive process frames')
    if any(t <= 0 for t in times):
        errors.append('Invalid frame interval')
    if any(values('invalid')):
        errors.append('Invalid gameplay frames retained')
    presentation = meta.get('presentation', {})
    if presentation.get('viewport') != [1920, 1080] or presentation.get('render_scale') != 1 or presentation.get('headless', True):
        errors.append('Invalid rendered resolution/scale/backend')
    if meta['pacing'] not in ('uncapped','cap61','gameplay'):
        errors.append('Unknown pacing mode')
    expected_cap = {'uncapped': 0, 'cap61': 61, 'gameplay': 60}.get(meta['pacing'], -1)
    expected_vsync = 1 if meta['pacing'] == 'gameplay' else 0
    if any(v != expected_cap for v in values('cap')) or any(v != expected_vsync for v in values('vsync')):
        errors.append('Pacing mode changed')
    ends = values('end_us')
    if ends and abs(sum(times)*1000-ends[-1]) > .1:
        errors.append('Cadence does not account for entire measured interval')
    if any(abs((end-(ends[n-1] if n else 0))-times[n]*1000) > .1 for n, end in enumerate(ends)):
        errors.append('Per-frame timestamps disagree with intervals')
    if sum(times) < meta['requested_seconds'] * 1000 * .98:
        errors.append('Truncated route duration')
    if meta.get('travelled_m', 0) < 40:
        errors.append('Insufficient physical movement')
    cursor = 0
    for phase in meta['phases']:
        if phase['first'] != cursor or phase['end'] < cursor:
            errors.append('Invalid phase coverage')
        if any(v != phase['id'] for v in values('phase')[phase['first']:phase['end']]):
            errors.append('Phase labels disagree')
        cursor = phase['end']
    if cursor != len(rows):
        errors.append('Unaccounted frames')
    if meta.get('sprint_jump'):
        expected = [f'{direction}_{lap}' for lap in range(1, 4)
                    for direction in ('retreat', 'approach')]
        if [p['label'] for p in meta['phases'][:6]] != expected:
            errors.append('Missing sprint passes')
        elif not {'x', 'y', 'z', 'yaw', 'grounded', 'speed'} <= index.keys():
            errors.append('Missing sprint motion data')
        else:
            legs = meta['phases'][:6]
            for i, leg in enumerate(legs):
                part = rows[leg['first']:leg['end']]
                if not part:
                    errors.append('Empty sprint pass')
                    continue
                yaw = part[0][index['yaw']]
                dx = part[-1][index['x']] - part[0][index['x']]
                dz = part[-1][index['z']] - part[0][index['z']]
                progress = dx * math.sin(yaw) + dz * math.cos(yaw)
                if (progress if i % 2 == 0 else -progress) < 5:
                    errors.append('Insufficient directional travel in ' + leg['label'])
                if not any(r[index['grounded']] and r[index['speed']] > 7 for r in part):
                    errors.append('No grounded sprint in ' + leg['label'])
            # Confirm actual takeoffs and landings. Holding Space against
            # a ceiling or walking down a slope is insufficient.
            rises = 0
            floor_y = peak = None
            for row in rows[:legs[-1]['end']]:
                y = row[index['y']]
                if row[index['grounded']]:
                    if peak is not None and peak - floor_y > .25:
                        rises += 1
                    floor_y, peak = y, None
                elif floor_y is not None:
                    peak = max(y, peak if peak is not None else floor_y)
            if rises < 6 or meta.get('jump_presses', 0) < 6:
                errors.append('Incomplete jump coverage')
    if meta.get('settlement_turn') or meta.get('turn_sweeps'):
        extra = meta['phases'][6:]
        expected = ['settlement_return', 'settlement_turn']
        if meta.get('turn_sweeps'):
            expected += ['turn_reverse', 'turn_repeat', 'turn_reverse_repeat']
        if (not meta.get('settlement_turn') or not meta.get('sprint_jump') or meta.get('route_start') != 'saved'
                or [p['label'] for p in extra] != expected
                or not {'x', 'z', 'yaw'} <= index.keys()):
            errors.append('Missing settlement return or turn')
        else:
            back, *turns = [rows[p['first']:p['end']] for p in extra]
            if not back or not all(turns):
                errors.append('Empty settlement phase')
            else:
                yaw = back[0][index['yaw']]
                dx = turns[0][0][index['x']] - back[0][index['x']]
                dz = turns[0][0][index['z']] - back[0][index['z']]
                if dx * math.sin(yaw) + dz * math.cos(yaw) < 9.5:
                    errors.append('Incomplete settlement return')
                for n, turn in enumerate(turns):
                    angle = turn[-1][index['yaw']] - turn[0][index['yaw']]
                    direction = -1 if n % 2 else 1
                    if abs(angle - direction*math.tau) > .10 or sum(r[index['frame_ms']] for r in turn) < 7900:
                        errors.append('Incomplete settlement turn')
                    if meta.get('turn_sweeps'):
                        origin = turns[0][0]
                        if (any(math.hypot(*(row[index[k]] - origin[index[k]] for k in ('x', 'z'))) > .10
                                for row in turn)
                                or n and abs(turn[0][index['yaw']] - turns[n-1][-1][index['yaw']]) > .10
                                or any(direction * (b[index['yaw']] - a[index['yaw']]) < -.001
                                       for a, b in zip(turn, turn[1:]))):
                            errors.append('Settlement sweep moved or changed direction')
    critical = [int(r[index['frame']]) for r in rows if r[index['frame_ms']] > CRITICAL_MS]
    over61 = sum(t > BUDGET_MS for t in times)
    tail = distribution(times)
    capacity = meta['pacing'] == 'uncapped' and not meta['diagnostic']
    result = {
        'schema': 1, 'valid': not errors, 'errors': errors,
        'frames': len(rows), 'seconds': sum(times)/1000,
        'cadence_ms': tail, 'travelled_m': meta.get('travelled_m'),
        'slowest_60': slowest_60(rows, index),
        'frame_targets': frame_targets(rows, index, capacity and not errors),
        'critical_threshold_ms': CRITICAL_MS, 'critical_frames': len(critical),
        'critical_frame_ids': critical, 'over_61fps_budget': over61,
        'headroom_target_ms': HEADROOM_MS,
        'all_frames_headroom': bool(times) and all(t <= HEADROOM_MS for t in times),
        'route_61fps_pass': bool(times) and not errors and over61 == 0,
        'capacity_qualification_pass': bool(times) and not errors and capacity and all(t <= HEADROOM_MS for t in times),
        'scope': 'One engine-cadence route only. Does not establish physical display pacing, arbitrary-world coverage or universal performance.',
        'diagnostic': meta['diagnostic'], 'pacing': meta['pacing'],
        'recorder_us': distribution(values('recorder_us')),
        'cell_crossings': cell_crossings(rows, index),
        'phases': {}, 'diagnostics': {},
    }
    for phase in meta['phases']:
        selected = times[phase['first']:phase['end']]
        window = slowest_60(rows[phase['first']:phase['end']], index)
        result['phases'][phase['label']] = {'frames': len(selected), 'cadence_ms': distribution(selected),
            'slowest_60': window,
            'over_100fps_budget': sum(t > DESIGN_MS for t in selected),
            'critical_frames': sum(t > CRITICAL_MS for t in selected),
            'over_61fps_budget': sum(t > BUDGET_MS for t in selected)}
    if meta['diagnostic']:
        for key in columns[11:28]+columns[31:]:
            result['diagnostics'][key] = distribution([v for v in values(key) if v >= 0])
    # All slow frames remain in the binary. This small index is a convenience,
    # not a replacement for the full trace or an assumption of GPU alignment.
    result['worst_frames'] = [dict(zip(columns, row)) for row in sorted(rows, key=lambda r:r[index['frame_ms']], reverse=True)[:12]]
    if meta.get('render_marker_frames'):
        markers = {int(item['observed_process_frame']): item for item in meta['render_marker_frames']}
        marker_rows = [dict(frame=row[index['frame']], phase=row[index['phase']],
                            frame_ms=row[index['frame_ms']], draw_ms=row[index['draw_ms']],
                            at_us=meta['start_ticks_us']+row[index['end_us']],
                            render_markers=markers.get(int(row[index['frame']]), {})) for row in rows]
        result['render_markers'] = render_marker_gaps(marker_rows)
    if 'late_render_matches' in meta:
        result['late_render_matches'] = late_render_matches(meta, rows, index)
    if 'turn_markers' in meta:
        result['turn_markers'] = turn_render_matches(meta, rows, index)
    if 'shadow_owners' in meta:
        result['shadow_owners'] = frozen_shadow_cost(meta['shadow_owners'])
    if 'canopy_changes' in meta:
        result['canopy'] = canopy_publications(meta['canopy_changes'], rows, index, meta.get('canopy_overflow', 0))
    return result


def read_samples(folder):
    """Check capture bytes and shape. A comparison also needs the owning receipt."""
    def owned_bytes(name):
        path = folder/name
        if path.is_file():
            return path.read_bytes()
        from retained_artifacts import Store, load_manifest
        manifest = load_manifest(folder/'homestead.archive.json')
        if Path(manifest['source_root']).resolve() != folder.resolve():
            raise ValueError('Cold capture ownership mismatch')
        entry = next(row for row in manifest['files'] if row['path'] == name)
        store = Store(Path(__file__).resolve().parents[1]/'reports/retained_artifacts/chunks')
        data = b''.join(store.get(key) for key in entry['chunks'])
        if len(data) != entry['bytes'] or hashlib.sha256(data).hexdigest() != entry['sha256']:
            raise ValueError('Cold capture byte/hash mismatch')
        return data
    meta = json.loads(owned_bytes('walking.json'))
    if meta['schema'] != 1 or not 0 <= meta['frames'] <= 24000:
        raise ValueError('Unsupported or oversized trace')
    decoder = zlib.decompressobj()
    data = decoder.decompress(owned_bytes('walking.frames.zlib'), 24000*len(meta['columns'])*8+1)
    if not decoder.eof or decoder.unused_data:
        raise ValueError('Incomplete or oversized compressed trace')
    if len(data) != meta['raw_bytes'] or hashlib.sha256(data).hexdigest() != meta['sha256']:
        raise ValueError('Trace byte/hash mismatch')
    size = len(meta['columns'])
    if len(data) != meta['frames'] * size * 8:
        raise ValueError('Trace shape mismatch')
    return meta, list(struct.iter_unpack('<'+'d'*size, data))


def read_run(folder):
    meta, rows = read_samples(folder)
    receipt = json.loads((folder/'run.json').read_text())
    # Reanalysis must not turn a failed engine run into a valid capture merely
    # because its timing file was flushed before the cleanup error occurred.
    if not receipt.get('result', {}).get('passed'):
        meta['failures'].append('Engine check failed')
    if not receipt.get('source_unchanged'):
        meta['failures'].append('Source changed or source consistency was not established')
    slot = receipt.get('result', {}).get('runtime_slot', {})
    if (receipt.get('runtime_isolation_required') or slot.get('exclusive')) and not (slot.get('exclusive') and slot.get('qualified')):
        meta['failures'].append('Profiling isolation failed: overlapping engine or unavailable ownership telemetry')
    if receipt.get('jobs_after') and not (slot.get('exclusive') and slot.get('qualified')):
        meta['failures'].append('Another render/build job active at completion')
    return meta, rows


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('folder', type=Path)
    parser.add_argument('--targets', action='store_true',
                        help='Read-only 100 FPS design and 61 FPS stability check on one uncapped route')
    args = parser.parse_args()
    result = analyze(*read_run(args.folder))
    if args.targets:
        fields = ('valid', 'errors', 'pacing', 'diagnostic', 'frames', 'slowest_60',
                  'cadence_ms', 'route_61fps_pass', 'frame_targets', 'cell_crossings', 'canopy', 'scope')
        print(json.dumps({key: result[key] for key in fields if key in result}, allow_nan=False))
        targets = result['frame_targets']
        if not targets or not targets['eligible']:
            return 1
        return 0 if targets['design_10ms_pass'] else 2
    (args.folder/'walking_analysis.json').write_text(json.dumps(result, indent=2)+'\n')
    print(json.dumps({k:result[k] for k in ('valid','frames','cadence_ms','critical_frames','capacity_qualification_pass')}))
    return 0 if result['capacity_qualification_pass'] else 2


if __name__ == '__main__':
    raise SystemExit(main())
