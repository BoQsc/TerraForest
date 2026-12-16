# SPDX-License-Identifier: 0BSD
"""Bound physics completion within recorded M2 windows. Offline only, no game launches."""
import argparse
import hashlib
import json
from math import ceil
import re
import struct
import sys
from typing import NamedTuple
import zlib

import analyze_fixed_simulation as fixed
import analyze_simulation_design as design
from analyze_simulation_attribution import SURVEY, survey_run, unpack, verify_pair

DOCUMENT = fixed.ROOT / 'docs/RUNTIME_SERVER_BOUNDS.md'
CHECKS = fixed.ROOT / 'reports/checks'
PIN = '9f00a5a65cb5503a0c2b16765405aee41bef8fe32e2f38b8fa0d4ddf3c857b6e'
# Folder, receipt SHA-256, uncompressed console SHA-256.
CAPTURES = {
    'C': ('20261216T084317455998Z',
          'ccb7f436558ac2924b9e0102ebfe8d1ad3d70cc54641da8a1d613cdab145f8ff',
          '5099854ef8f305f05cccecff67c16ab6cd26be49e78088f53ba27dfd5309bb23'),
    'T1': ('20261216T084442949813Z',
           'a2714aa0ce448fc21a4e84f06d55fae8e7578ee105064b7095b1c4699275eeaf',
           '82d567a3e360f356a077b07b99ec645a046c8b6835e4d805d22cf3afdf347c29'),
    'T2': ('20261216T084516580484Z',
           '621cff32c707e906593478803e76be5d5eb483b61ffb0751718dd0daeb829e54',
           '771add17c4f6e00dfa612af0f893e396dd0ebe8a4b6924b13197cf8f0a68620d'),
}
PHASES = ('integrate_forces generate_islands setup_constraints solve_constraints '
          'integrate_velocities flush_queries').split()
FORMAT = struct.Struct('<12q')
SCALE = 10  # Recorded integer QPC ticks per microsecond on this machine.
LIMIT = SCALE * fixed.BUDGET
require = fixed.require
table = fixed.table
us = design.us


class Clock(NamedTuple):
    tick: int
    frame: int
    a: int
    b0: int
    b1: int
    c: int
    h0: int
    h1: int
    z: int
    slot: int
    start: int
    stop: int


def clocks(lines, count):
    meta = json.loads(fixed.one(lines, 'SERVER_BOUNDS'))
    require(meta['v'] == 1 and meta['count'] == count and 0 < count <= 4096,
            'Wrong server table or step count')
    chunks = []
    size = 0
    for line in lines:
        if line.startswith('SERVER_TIMES '):
            _, offset, chunk = line.split(' ')
            require(str(size) == offset and 0 < len(chunk) <= 8192 and size < 768 * 1024,
                    'Missing or misplaced clock chunk')
            chunks.append(chunk)
            size += len(chunk)
    length = FORMAT.size * count
    raw = unpack(dict(sha256=meta['sha256'], table=''.join(chunks)), 'table', 512 * 1024, length)
    require(len(raw) == length, 'Incomplete clock table')
    return [Clock(*row) for row in FORMAT.iter_unpack(raw)]


def loops(record, first, last):
    require(record['version'] == 1 and record['names'] == PHASES, 'Changed 2D phase layout')
    rows = json.loads(unpack(record, 'table', 160 * 1024, 768 * 1024))
    require(len(rows) == last - first + 2 and 0 < first <= last < first + 4096,
            'Missing current or following flush')
    for tick, row in enumerate(rows, first):
        require(len(row) == 11 and all(type(v) is int and v >= 0 for v in row)
                and row[:2] == [tick, rows[0][1] + tick - first]
                and row[2] >= row[3] + row[4] and row[4] >= row[10],
                'Wrong frame cadence or contradictory engine durations')
    return {row[0]: row for row in rows}


def clock_origin(samples):
    """Intersect all enclosing reads. Godot floors (counter - origin) / 10 on this build."""
    low, high = 0, 2**63 - 1
    for clock, row in samples:
        q0, q1, q2, q3 = row['server_stamps']
        require(0 < q0 <= q1 <= q2 <= q3 and q2 - q0 == row['server_qpc'], 'Wrong QPC order')
        # Both endpoints of each native read are inside the two script timestamps.
        for first, last, before, after in ((q0, q1, clock.b0, clock.b1),
                                          (q2, q3, clock.h0, clock.h1)):
            low = max(low, last - SCALE * (after + 1) + 1)
            high = min(high, first - SCALE * before)
    require(0 < low <= high, 'No common QPC origin for the enclosing clock reads')
    return low, high


def bound(t, row, current, following, origin, slot=0):
    """Bound a single unknown engine timestamp. Never subtract job timers from elapsed time."""
    require((t.tick, t.frame) == (row['tick'], row['frame']) == tuple(current[:2])
            and (t.tick + 1, t.frame + 1) == tuple(following[:2]), 'Wrong step or flush alignment')
    require(0 < t.a <= t.b0 <= t.b1 <= t.c <= t.h0 <= t.h1 <= t.z, 'Reversed marker')
    frame, process, physics = current[2:5]
    gap = frame - physics - process
    flush = current[10]  # Before a on this tick. The five 2D step phases arrive one flush later.
    two = sum(following[5:10])
    require(gap >= 0 and process >= t.z - t.c and physics >= flush, 'Impossible engine timing')

    # E: end of physics. It cannot precede the five serial 2D phases, or the earliest
    # frame start plus physics. It cannot follow process entry or the latest start plus P.
    low = max(t.b1 + two, t.z - frame + physics)
    high = min(t.c, t.a + physics - flush)
    require(low <= high, 'Empty physics completion interval')
    # Process start must also leave room for the rest of the measured process.
    begin = max(low, t.z - process)
    require(begin <= min(t.c, high + gap), 'Empty process start interval')
    q0, q1, q2, _ = row['server_stamps']
    elapsed = row['server_qpc']
    left = max(q1, origin[0] + SCALE * low) - q0
    right = min(q2, origin[1] + SCALE * (high + 1) - 1) - q0
    require(0 <= left <= right <= elapsed, 'Incompatible server clock domains')

    # Calibration is a placement test. Compute the bounds without using the injected wait.
    require(t.slot == slot and 0 <= slot <= 4, 'Unexpected calibration slot')
    if slot:
        start, stop = ((t.a, t.b0), (t.b1, low), (t.c, t.h0), (t.h1, t.z))[slot - 1]
        require(start <= t.start < t.stop <= stop and t.stop - t.start >= 1000,
                'Delay outside its independently identified phase')
    else:
        require(t.start == t.stop == 0, 'Unscheduled calibration delay')
    return dict(physics=physics, process=process, frame_us=frame, gap=gap, flush=flush, two=two,
                post_min=low - t.b1, post_max=high - t.b1, end_min=low, end_max=high,
                before_min=left, before_max=right, width=right - left,
                after_min=elapsed - right, after_max=elapsed - left,
                transition_min=max(0, t.z - process - high), transition_max=min(gap, t.c - low),
                slot=slot, delay=t.stop - t.start)


def observed(label):
    name, receipt_hash, console_hash = CAPTURES[label]
    path = CHECKS / name
    raw, log = (path / 'run.json').read_bytes(), fixed.read_check_console(path)
    require(tuple(hashlib.sha256(v).hexdigest() for v in (raw, log)) == (receipt_hash, console_hash),
            'Changed server observation ' + label)
    calibration = label == 'C'
    run = fixed.read_payload(path, raw, log, brackets=True, calibration=calibration)
    require(run['inputs'] == PIN, 'Changed timing inputs')
    return attach_clocks(run, json.loads(raw)['result']['simulation_jobs'], log, label)


def attach_clocks(run, record, log, label):
    meta = run['meta']
    calibration = meta['control']
    require(meta['hz'] == SCALE * 1_000_000 and meta['workers'] == 12, 'Changed counter resolution or pool')
    frame = loops(record['loops'], meta['start'], meta['end'])
    rows = fixed.sampled(run)
    times = clocks(log.decode('utf-8-sig').splitlines(), len(rows))
    require(all(x.z <= y.a for x, y in zip(times, times[1:])), 'Crossed consecutive frames')
    samples = list(zip(times, rows, strict=True))
    origin = clock_origin(samples)
    for i, (t, row) in enumerate(samples):
        slot = i if calibration and 1 <= i <= 4 else 0
        row.update(bound(t, row, frame[t.tick], frame[t.tick + 1], origin, slot))
        row['clock'] = t._asdict()
    run.update(origin=origin, label=label, frames=len(frame))
    return run


def pinned_surveys():
    cases = []
    for name in SURVEY:
        path = CHECKS / name
        meta, _ = design.read_run(path)
        encoded = json.dumps(meta, sort_keys=True, separators=(',', ':')).encode()
        digest = hashlib.sha256((path / 'run.json').read_bytes() + encoded).hexdigest()
        require(digest == design.PINS[name], 'Changed survey receipt or measurement')
        cases.append(survey_run(path))
    verify_pair(cases)
    return dict(zip(design.ROUTE_NAMES, (case['events'] for case in cases), strict=True))


def dispatch(row):
    mask, switches = row['server_mask'], row['server_switches']
    require(0 <= mask < 2**64 and bool(mask) == bool(switches) and mask.bit_count() <= switches
            and 0 <= row['server_cpu_start'] < 256 and 0 <= row['server_cpu_end'] < 256,
            'Invalid dispatch reasons')
    return [switches, hex(mask), f"{row['server_cpu_start']} to {row['server_cpu_end']}",
            row['server_cycles']]


def audit(old, runs, surveys):
    reference = old[0]
    fixed.compare_outputs(old + runs)
    base, current = [json.loads((CHECKS / run['id'] / 'run.json').read_bytes())['fixed_inputs']
                     for run in (reference, runs[0])]
    left, right = base.pop('sources'), current.pop('sources')
    require(base == current and left.keys() == right.keys() and
            {k for k in left if left[k] != right[k]} ==
            {fixed.SCRIPT[6:], 'tools/run_fixed_simulation.py', 'tools/run_godot_check.py'},
            'Unaccounted change since direct observations')
    for run in old + runs:
        require(run['meta']['workers'] == reference['meta']['workers'] and
                all(fixed.shape_signature(run, k) == fixed.shape_signature(reference, 'fixed')
                    for k in ('fixed', 'ordinary')), 'Different worker count or geometry')
        for k in fixed.LENGTHS:
            require(fixed.outcomes(run, k, 1) == fixed.outcomes(reference, k, 1)
                    and not fixed.work_mismatch(run['rows'][k], reference['rows'][k]),
                    'Different actor trajectory or work')
            if k != 'ordinary':
                require(fixed.outcomes(run, k, 2) == fixed.outcomes(reference, k, 2),
                        'Different fixed rig trajectory')
        for row in fixed.sampled(run):
            dispatch(row)
    for events in surveys.values():
        for event in events:
            dispatch(event)


def window(row):
    return [us(row['server_qpc']), f"{us(row['before_min'])}–{us(row['before_max'])}",
            f"{us(row['after_min'])}–{us(row['after_max'])}"]


def enumerate_clocks(row, process_range=None):
    """Independently search for integer physics ends and transitions fitting the frame."""
    t = row['clock']
    choices = []
    for end in range(t['b1'], t['c'] + 1):
        start = end - row['physics']
        if start + row['flush'] > t['a'] or t['b1'] + row['two'] > end:
            continue
        # The latest frame end follows from making the physics start the frame start.
        latest = start + row['frame_us']
        for delay in range(min(t['c'], latest - row['process']) - end + 1):
            if end + delay + row['process'] >= t['z']:
                choices.append((end, delay))
    require(choices, 'No feasible physics end and transition')
    ends, delays = zip(*choices)
    require((min(ends), max(ends), min(delays), max(delays)) ==
            (row['end_min'], row['end_max'], row['transition_min'], row['transition_max']),
            'Analytical bounds disagree with integer search')
    if process_range is not None:
        starts = [end + delay for end, delay in choices]
        require((min(starts), max(starts)) == process_range, 'Process bounds disagree with integer search')
    return t['c'] - t['b1'] + 1, len(choices)


def enumeration(runs):
    lines = []
    for run in runs:
        rows = fixed.sampled(run)
        candidates, feasible = zip(*(enumerate_clocks(r) for r in rows))
        lines.append([run['label'], len(rows), sum(candidates), sum(feasible)])
    return table('Capture|Steps checked|Candidate end times|Feasible end and transition pairs', lines)


def calibration_table(run):
    records = []
    for r in fixed.sampled(run):
        if r['slot']:
            records.append([r['slot'], r['tick'], r['delay'], r['physics'], r['process'], *window(r)])
    return table('Slot|Tick|Wait|Physics|Process|Window|Through physics end|After physics end', records)


def work_table(runs, reference):
    records = []
    for run in runs:
        rows = fixed.sampled(run)
        rig_diffs = sum(x != y for x, y in zip(fixed.outcomes(run, 'ordinary', 2),
                                               fixed.outcomes(reference, 'ordinary', 2), strict=True))
        records.append([run['label'], len(rows), run['frames'], run['origin'][1] - run['origin'][0],
                        fixed.total(rows, 'residents'), fixed.total(rows, 'contacts'),
                        sum(len(v) for v in run['hashes'].values()), rig_diffs,
                        fixed.matched_prefix(run), fixed.total(rows, 'two')])
    return table('Run|Steps|Frames|Origin span in ticks|Body calls|Slides|Live blocks|Ordinary rig differences|Prefix|2D phases',
                 records)


def summary(runs):
    records = []
    for label, key, scale in (('Window', 'server_qpc', 1), ('Through end lower', 'before_min', 1),
                              ('Through end upper', 'before_max', 1), ('After lower', 'after_min', 1),
                              ('After upper', 'after_max', 1), ('Split width', 'width', 1),
                              ('Transition lower', 'transition_min', SCALE),
                              ('Transition upper', 'transition_max', SCALE), ('2D flush', 'flush', SCALE),
                              ('Engine physics', 'physics', SCALE)):
        columns = []
        for run in runs:
            rows = fixed.sampled(run)
            ranked = sorted(row[key] * scale for row in rows)
            columns += [' / '.join(us(ranked[ceil(len(rows) * p / 100) - 1]) for p in (50, 95, 99, 100)),
                        max(rows, key=lambda x: x[key])['tick']]
        records.append([label, *columns])
    return table('Interval|T1 p50 / p95 / p99 / max|Tick|T2 p50 / p95 / p99 / max|Tick', records)


def focus(runs):
    lines, counters, markers = [], [], []
    for run in runs:
        rows = fixed.sampled(run)
        markers.append([run['label'], max(r['clock']['b1'] - r['clock']['b0'] for r in rows),
                        max(r['clock']['h1'] - r['clock']['h0'] for r in rows),
                        *[max(r[k] for r in rows) for k in ('post_min', 'post_max')],
                        *[sum(r[k] > 1000 for r in rows) for k in ('post_min', 'post_max')]])
        special = {max(rows, key=lambda x: x[k])['tick']
                   for k in ('width', 'after_min', 'after_max', 'transition_max', 'flush')}
        for block, samples in run['rows'].items():
            for r in samples:
                if r['server_qpc'] <= 1000 * SCALE and r['tick'] not in special:
                    continue
                lines.append([run['label'], r['tick'], f"{block}/{r['index']} {r['action']}", *window(r),
                              f"{r['post_min']}–{r['post_max']}",
                              f"{r['transition_min']}–{r['transition_max']}", r['flush']])
                counters.append([run['label'], r['tick'], f"{r['largest_job']} / {r['job_sum']}",
                                 *dispatch(r), r['pool_cycles']])
    return dict(markers=table('Run|Max opening span|Max closing span|Post lower max|Post upper max|Lower over 1000|Upper over 1000',
                              markers),
                cases=table('Run|Tick|Position|Window|Through end|After|Post|Transition|Flush', lines),
                counters=table('Run|Tick|Jobs max / sum|Switches|Mask|CPU|Main cycles|Pool cycles', counters))


def earlier(old, surveys):
    lines = []
    for label, events in surveys.items():
        ticks = (1990, 2360) if label == 'Settlement' else (3010,)
        for e in events:
            if e['tick'] in ticks or e['server_us'] > 2000:
                lines.append([label, e['tick'], 'physics' if e['next_physics'] else 'process',
                              e['server_us'], f"{e['peak_job_us']} / {sum(e['jobs'].values())}", *dispatch(e)])
    for label, run in zip(fixed.LABELS, old, strict=True):
        for block, rows in run['rows'].items():
            for r in rows:
                if r['server_qpc'] > 2000 * SCALE:
                    names = f"{r['largest_job']} / {r['job_sum']}" if run['jobs'] else 'off'
                    lines.append([label, r['tick'], f"{block}/{r['index']}", us(r['server_qpc']),
                                  names, *dispatch(r)])
    return table('Source|Tick|Next signal or position|Window|Jobs max / sum|Switches|Mask|CPU|Main cycles',
                 lines)


def by_switches(old, runs, surveys):
    lines = []
    for label, steps in [*surveys.items(),
                         *zip(fixed.LABELS + ['T1', 'T2'], map(fixed.sampled, old + runs), strict=True)]:
        def elapsed(r):
            return r['server_us'] * SCALE if label in surveys else r['server_qpc']

        values = []
        for condition in (lambda r: not r['server_switches'], lambda r: r['server_switches'],
                          lambda r: r['server_mask'] == 0x2040000040):
            bucket = [elapsed(r) for r in steps if condition(r)]
            values.extend((len(bucket), us(min(bucket)) + '–' + us(max(bucket)) if bucket else 'none'))
        lines.append([label, len(steps), *values, sum(elapsed(r) > 2000 * SCALE for r in steps)])
    return table('Source|Steps|No switch|Range|Switched|Range|2360 mask|Range|Over 2 ms', lines)


def strict_positions(group):
    """Match the audited work and state. No cooperative configuration or ordinary schedule."""
    for k in fixed.LENGTHS:
        if k == 'ordinary':
            continue
        for i, rows in enumerate(zip(*(run['rows'][k] for run in group), strict=True)):
            require(len({(r['corpse'], r['active'], r['remaining'], r['bones'], r['awake'],
                          fixed.work_key(r)) for r in rows}) == 1, 'State changed at fixed position')
            actions = {r['action'] for r in rows}
            if 'configure' in actions:
                require(k == 'fixed' and actions <= {'gap', 'configure'}, 'Unexpected setup mismatch')
                continue
            require(len(actions) == 1, 'Unmatched service')
            yield f'{k}/{i}', rows


def held_out(old, runs):
    lines = []
    for i, target in enumerate(runs):
        for source, controls, field in (('Other T', [runs[1-i]], 'before_max'),
                                        ('D1–P2', old, 'server_qpc')):
            differences = []
            for key, rows in strict_positions(controls + [target]):
                ceiling = max(v[field] for v in rows[:-1])
                lower = rows[-1]['before_min']
                differences.append((lower - ceiling, key, ceiling, lower))
            peak, key, ceiling, lower = max(differences)
            lines.append([source, target['label'], len(differences),
                          sum(diff > 0 for diff, *_ in differences), key, us(ceiling), us(lower), us(peak)])
    return table('Reference|Test|Positions|Lower exceeds reference|Largest gap at|Reference upper|Test lower|Excess',
                 lines)


def survey_budget(surveys):
    lines = []
    for label, rows in surveys.items():
        for r in rows:
            if r['tick'] not in ((1990, 2360) if label == 'Settlement' else (3010,)):
                continue
            project = r['host'] + r['bodies'] + r['models_us']
            scene, window_us, boundary = r['scene_us'], r['server_us'], r['boundary']
            other = r['step'] - project - scene - window_us - boundary
            require(other >= 0, 'Unreconciled survey scope')
            room = fixed.BUDGET - scene - other - project / 8
            lines.append([label, r['tick'], project, scene, other, boundary, window_us,
                          f'{room:.3f}', f'{room-boundary:.3f}'])
    require(len(lines) == 3, 'Lost a historical overrun')
    return table('Survey|Tick|Project|Scene|Other|Boundary|Window|Room free boundary|Room charged', lines)


def split_budget(runs):
    lines, failures = [], []
    for run in runs:
        entries = []
        for k, rows in run['rows'].items():
            for i, row in enumerate(rows):
                step = design.fixture_step(k, i, row)
                # Same-tick room in eighths of a QPC tick. Hold all non-server tail work.
                w = row['server_qpc']
                room = 8 * (LIMIT - step.tail + w) - step.project
                entries.append((step.whole, w, room, row))
                if 8 * w > room:
                    failures.append([run['label'], row['tick'], step.key, us(step.project),
                                     us(step.tail - w), f'{room / (8 * SCALE):.4f}', *window(row),
                                     f'{(room - 8 * w) / (8 * SCALE):.4f}'])
        over = sum(whole > LIMIT for whole, *_ in entries)
        free = sum(whole - w > LIMIT for whole, w, *_ in entries)
        lower = sum(r['before_min'] * 8 > room for _, _, room, r in entries)
        upper = sum(r['before_max'] * 8 > room for _, _, room, r in entries)
        misses = sum(w * 8 > room for _, w, room, _ in entries)
        tight, tick = min((room - 8 * w, r['tick']) for _, w, room, r in entries)
        require(0 <= lower <= upper <= misses <= over and free <= over, 'Invalid deadline partition')
        lines.append([run['label'], over, us(max(e[0] for e in entries)), free,
                      sum(room < 0 for _, _, room, _ in entries), lower, upper, misses, tick,
                      f'{tight / (8 * SCALE):.4f}'])
    return dict(budget=table('Run|Over|Worst step|Over free window|Eighth free window|Through end lower|Through end upper|Full window|Tightest tick|Margin',
                             lines),
                misses=table('Run|Tick|Position|Project|Other tail|Room|Window|Through end|After|Margin',
                             failures))


def tables():
    surveys = pinned_surveys()
    _, old = design.fixtures()
    control, *runs = [observed(label) for label in CAPTURES]
    audit(old, runs, surveys)
    return dict(search=enumeration([control, *runs]), control=calibration_table(control),
                work=work_table(runs, old[0]),
                distribution=summary(runs), **focus(runs), saved=earlier(old, surveys),
                dispatch=by_switches(old, runs, surveys), comparison=held_out(old, runs),
                room=survey_budget(surveys), **split_budget(runs))


def section(name, value):
    return f'<!-- bounds:{name} -->\n{value}\n<!-- /bounds -->'


def check_doc(result, text):
    markers = re.findall(r'<!-- bounds:([a-z]+) -->', text)
    require(sorted(markers) == sorted(result) and text.count('<!-- /bounds -->') == len(result),
            'Missing or duplicate server sections')
    for key, value in result.items():
        require(text.count(section(key, value)) == 1, 'Outdated server table ' + key)
    return len(result)


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('mode', choices=('check', 'report', 'inspect'))
    parser.add_argument('capture', nargs='?', choices=tuple(CAPTURES))
    parser.add_argument('--tick', type=int)
    args = parser.parse_args(argv)
    try:
        if args.mode == 'inspect':
            if not args.capture or args.tick is None:
                parser.error('inspect needs C, T1 or T2 and --tick')
            run = observed(args.capture)
            for block, samples in run['rows'].items():
                for r in samples:
                    if r['tick'] == args.tick:
                        fields = ('tick frame index action physics process frame_us gap flush two '
                                  'transition_min transition_max post_min post_max end_min end_max '
                                  'clock delay server_cycles pool_cycles server_switches job_sum largest_job')
                        out = {k: r[k] for k in fields.split()}
                        out.update(block=block, mask=hex(r['server_mask']), origin=run['origin'],
                                   qpc_stamps=r['server_stamps'], window_us=us(r['server_qpc']),
                                   through_end_us=window(r)[1], after_us=window(r)[2])
                        print(json.dumps(out, indent=2))
                        return 0
            raise ValueError('This tick has no measured window')
        if args.capture or args.tick is not None:
            parser.error('Per-step selectors are for inspect')
        result = tables()
        if args.mode == 'check':
            count = check_doc(result, DOCUMENT.read_text(encoding='utf-8'))
            print(f'Validated {count} tables, one calibration, two timed observations, '
                  'four fixed controls and both surveys. No qualification.')
        else:
            for name, value in result.items():
                print(section(name, value) + '\n')
        return 0
    except (OSError, ValueError, TypeError, IndexError, KeyError, StopIteration, struct.error,
            zlib.error) as error:
        print('Invalid server evidence:', error, file=sys.stderr)
        return 1


if __name__ == '__main__':
    raise SystemExit(main())
