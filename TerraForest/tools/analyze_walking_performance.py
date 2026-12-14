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


def canopy_publications(events, rows, index):
    """Include the draw that first sees new shadow pixels and its successor."""
    affected = set()
    previous = -1
    for event in events:
        start = event[0]
        if type(start) is not int or not previous < start < len(rows):
            raise ValueError('Invalid canopy publication index')
        previous = start
        affected.update(range(start, min(start + 2, len(rows))))
    def summary(part):
        return dict(frames=len(part), draw_ms=distribution([r[index['draw_ms']] for r in part]),
                    frame_ms=distribution([r[index['frame_ms']] for r in part]),
                    over_61fps_budget=sum(r[index['frame_ms']] > BUDGET_MS for r in part))
    return dict(publications=len(events), update_and_next=summary([rows[i] for i in sorted(affected)]),
                other=summary([r for i, r in enumerate(rows) if i not in affected]))


def cell_crossings(rows, index):
    """Partition existing samples once, including the first draw in each new cell.

    A diagonal move is one transition. Another transition restarts the
    window, so a frame is never charged twice. Use measured positions,
    not an assumption about the camera or the cause of a slow frame.
    """
    if not {'x', 'z', 'end_us', 'frame_ms'} <= index.keys():
        return None
    previous = None
    last = -math.inf
    windows = affected = 0
    groups = [[], []]
    offsets = [[] for _ in range(9)]
    for i, row in enumerate(rows):
        cell = (math.floor(row[index['x']] / 32), math.floor(row[index['z']] / 32))
        end = row[index['end_us']]
        if previous is not None and cell != previous:
            windows += 1
            last, first, missed = end, i, False
        previous = cell
        elapsed = end - last
        inside = 0 <= elapsed < 100_000
        cost = row[index['frame_ms']]
        groups[int(inside)].append(cost)
        if windows and i - first < len(offsets):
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
    if meta.get('settlement_turn'):
        extra = meta['phases'][6:]
        if (not meta.get('sprint_jump') or meta.get('route_start') != 'saved'
                or [p['label'] for p in extra] != ['settlement_return', 'settlement_turn']
                or not {'x', 'z', 'yaw'} <= index.keys()):
            errors.append('Missing settlement return or turn')
        else:
            back, turn = [rows[p['first']:p['end']] for p in extra]
            if not back or not turn:
                errors.append('Empty settlement phase')
            else:
                yaw = back[0][index['yaw']]
                dx = turn[0][index['x']] - back[0][index['x']]
                dz = turn[0][index['z']] - back[0][index['z']]
                if dx * math.sin(yaw) + dz * math.cos(yaw) < 9.5:
                    errors.append('Incomplete settlement return')
                angle = turn[-1][index['yaw']] - turn[0][index['yaw']]
                if abs(angle - math.tau) > .10 or sum(r[index['frame_ms']] for r in turn) < 7900:
                    errors.append('Incomplete settlement turn')
    critical = [int(r[index['frame']]) for r in rows if r[index['frame_ms']] > CRITICAL_MS]
    over61 = sum(t > BUDGET_MS for t in times)
    tail = distribution(times)
    capacity = meta['pacing'] == 'uncapped' and not meta['diagnostic']
    result = {
        'schema': 1, 'valid': not errors, 'errors': errors,
        'frames': len(rows), 'seconds': sum(times)/1000,
        'cadence_ms': tail, 'travelled_m': meta.get('travelled_m'),
        'slowest_60': slowest_60(rows, index),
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
    if 'canopy_changes' in meta:
        result['canopy'] = canopy_publications(meta['canopy_changes'], rows, index)
    return result


def read_run(folder):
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
    return meta, list(struct.iter_unpack('<'+'d'*size, data))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('folder', type=Path)
    args = parser.parse_args()
    result = analyze(*read_run(args.folder))
    (args.folder/'walking_analysis.json').write_text(json.dumps(result, indent=2)+'\n')
    print(json.dumps({k:result[k] for k in ('valid','frames','cadence_ms','critical_frames','capacity_qualification_pass')}))
    return 0 if result['capacity_qualification_pass'] else 2


if __name__ == '__main__':
    raise SystemExit(main())
