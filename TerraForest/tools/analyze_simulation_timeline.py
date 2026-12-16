# SPDX-License-Identifier: 0BSD
"""Reconcile simulation, scene, worker observations and handoff on one QPC timeline. Offline only."""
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
import analyze_server_bounds as bounds
import analyze_simulation_design as design
from analyze_simulation_attribution import unpack

CHECKS = bounds.CHECKS
DOCUMENT = fixed.ROOT / 'docs/RUNTIME_SIMULATION_TIMELINE.md'
HEADER = struct.Struct('<20q4I')
SWEEP = struct.Struct('<IIIHHII')
LANES = 13
PIN = '9b13c385b8937d2cd32257e07790108c599c7e7afd188cd1905c5991d43ddecf'
# Protected receipt name, receipt hash, console hash. Read cold logs in place.
CAPTURES = {
    'C': ('20261216T092733271499Z',
          '949d6f2f996bbf9059a8e77c533608ecec0e8c149dd8143d067b1a86c785027d',
          'ac91de0e87ae4924d62ab204fac0ed7641ef62ac223bb738ad6d99737660660d'),
    'A': ('20261216T092901034044Z',
          'd832a75fa42c292437a8591744ecf427838f23a9f734ce2b0936dad92462e459',
          '98461cc44f3112379a8b1ca16ef438c8245cdd77e134477cdad46c9353cfd90d'),
    'B': ('20261216T092928789119Z',
          '123de9d31ef9c73533c1ade56e59eb941372d9ce93678cb1c7b3791d774c9c65',
          'c1141d27f74028d343183b1528a2ace192ef5c963144666f07a3d736f44c8d30'),
}
LIMIT = design.LIMIT
require = fixed.require
table = fixed.table
us = design.us


class Read(NamedTuple):
    start: int
    mid: int
    end: int
    changed: int
    backward: int
    main: int
    pool: int


class Block(NamedTuple):
    tick: int
    arm: int
    focus: int
    close: int
    notes: tuple
    enabled: bool
    clipped: int
    reads: list


def decode_sweeps(raw, count):
    require(0 < count <= 2056 and HEADER.size * count <= len(raw) and
            (len(raw) - HEADER.size * count) % SWEEP.size == 0, 'Truncated sweep buffer')
    position = HEADER.size * count
    cursor = last = 0
    blocks = []
    for i in range(count):
        fields = HEADER.unpack_from(raw, i * HEADER.size)
        tick, arm, focus, close = fields[:4]
        enabled, first, n, clipped = fields[-4:]
        require(last < arm <= focus < close and enabled in (0, 1) and clipped in (0, 1, 2)
                and (enabled or not (n or clipped)) and (first == cursor or first == n == 0)
                and n <= 2048 and cursor + n <= 163840 and (clipped != 1 or n == 2048)
                and (clipped != 2 or cursor + n == 163840), 'Invalid frame or sampler ownership')
        reads = []
        prev = arm
        for j in range(n):
            gap, one, others, changed, backward, main, pool = SWEEP.unpack_from(raw, position)
            position += SWEEP.size
            start = prev + gap
            mid = start + one
            prev = mid + others
            require(prev <= close and not (changed & backward) and (changed | backward) < 1 << LANES
                    and bool(main) == bool(changed & 1) and bool(pool) == bool(changed >> 1)
                    and (j or not (changed or backward)), 'Invalid counter or scan span')
            reads.append(Read(start, mid, prev, changed, backward, main, pool))
        last = close
        cursor += n
        blocks.append(Block(tick, arm, focus, close, fields[4:20], bool(enabled), clipped, reads))
    require(position == len(raw), 'Unassigned samples')
    return blocks


def worker_blocks(log, label, n):
    lines = log.decode('utf-8-sig').splitlines()
    info = json.loads(fixed.one(lines, 'WORKER_TIMELINE'))
    count = n + 3 * (label == 'C')
    require(info['v'] == 1 and info['count'] == count and info['mode'] == label
            and info['slow'] == 1200 and info['quick'] == 240,
            'Wrong worker schedule or calibration')
    payload = []
    size = 0
    for line in lines:
        if line.startswith('WORKER_SWEEPS '):
            _, offset, chunk = line.split(' ')
            require(str(size) == offset and 0 < len(chunk) <= 8192 and size < 2304 * 1024,
                    'Lost or displaced worker chunk')
            payload.append(chunk)
            size += len(chunk)
    raw = unpack(dict(table=''.join(payload), sha256=info['sha256']), 'table', 1728 * 1024, 4560 * 1024)
    require(len(raw) == info['length'], 'Wrong worker byte count')
    return decode_sweeps(raw, count)


def inside(reads, start, stop):
    """Both entire sweeps must be inside the interval. Report inter-read changes only."""
    return [(x, y) for x, y in zip(reads, reads[1:])
            if x.start >= start and y.end <= stop and not y.backward]


class Flat(NamedTuple):
    start: int
    end: int
    scans: int
    longest: int
    worker_bits: int
    worker_cycles: int

    @property
    def ticks(self):
        return self.end - self.start


def plateaus(pairs, *, all_threads=False, cadence=None):
    """Runs of equal counters, with a conservative time span inside the endpoint reads."""
    def span(seq):
        start = seq[0].end if all_threads else seq[0].mid
        end = seq[-1].start
        bits = cycles = 0
        # The worker read of the final scan may fall after the main reading.
        # Only count changes whose entire observation is internal to the flat interval.
        for r in seq[1:-1]:
            bits |= r.changed >> 1
            cycles += r.pool
        return Flat(start, end, len(seq), max(y.start-x.start for x, y in zip(seq, seq[1:])),
                    bits, cycles)

    live = []
    for x, y in pairs:
        flat = not y.backward and not (y.changed if all_threads else y.main)
        if cadence is not None and (x.end - x.start > cadence or y.end - y.start > cadence
                                    or y.start - x.start > 2 * cadence):
            flat = False
        if live and (not flat or live[-1] is not x):
            yield span(live)
            live = []
        if flat:
            if not live:
                live.append(x)
            live.append(y)
    if live:
        yield span(live)


def longest(pairs, **options):
    return max(plateaus(pairs, **options), key=lambda x: x.ticks, default=Flat(0, 0, 0, 0, 0, 0))


def calibrate(blocks):
    require(len(blocks) == 3, 'Expected three known tasks')
    results = []
    for index, block in enumerate(blocks, 1):
        m = block.notes
        lane = m[9]
        require(block.tick == -index and block.enabled and not block.clipped and
                0 < lane < LANES and block.focus <= m[0] and sorted(m[:8]) == list(m[:8])
                and m[4] <= m[8] < m[10] <= m[7] <= block.close and not any(m[11:])
                and m[1]-m[0] >= 45000 and m[3]-m[2] >= 10000 and m[10]-m[8] >= 45000,
                'Broken control placement or pool identity')
        results.append([])
        for name, a, b in (('Busy', m[0], m[1]), ('Sleep', m[2], m[3]),
                           ('Worker and join', max(m[6], m[8]), m[10])):
            pairs = inside(block.reads, a + 1000, b - 1000)
            n = len(pairs)
            main = sum(bool(y.main) for _, y in pairs)
            own = sum(bool(y.changed & (1 << lane)) for _, y in pairs)
            gap = longest(pairs).ticks
            results[-1].append((name, b-a, n, main, own, gap))
    for k in range(3):
        require(sum(n >= 15 and (main * 10 >= 7 * n if k == 0 else
                    main * 100 <= 15 * n and gap >= 10000 and (k == 1 or own * 10 >= 6 * n))
                    for run in results for _, _, n, main, own, gap in [run[k]]) >= 2,
                'Insufficient known busy, sleep or worker-join contrast at ' + results[0][k][0])
    return results


def validate_record(r, b, label):
    marks, m = r['markers'], b.notes
    require(r['tick'] == b.tick and b.enabled == (label == 'C' or
            ((r['index'] // 32) % 2 == 0) == (label == 'A')), 'Wrong tick or observation schedule')
    require(b.arm <= marks[0][0] and marks[0][1] <= m[0] <= m[1] <= marks[1][0]
            and marks[3][1] <= b.focus <= marks[4][0] and marks[11][1] <= b.close,
            'Misplaced scene or service marker')
    if r['action'] in ('retire', 'discard', 'reject_early'):
        require(marks[1][1] <= m[2] <= marks[2][0] and marks[8][1] <= m[3] <= m[4] <= marks[9][0]
                and (not m[5] or marks[9][1] <= m[5] <= marks[10][0]), 'Invalid exit witness')
    else:
        require(not any(m[2:6]), 'Unscheduled disposal')
    if m[8]:
        require(m[8] > 0 and r['block'] in ('fixed', 'ordinary') and
                m[1] <= m[6] <= m[7] <= marks[1][0] and marks[11][1] <= m[10] <= m[11] <= b.close
                and 1 <= m[9] <= m[12] <= 2, 'Handoff task lost or completion reversed')
        if r['block'] == 'fixed':
            require(m[11] <= m[13] <= m[14] <= b.close and m[15] >= 0
                    and m[14]-m[13]+9 >= r['worker_wait_us']*10, 'Lost fixed join')
        else:
            require(not any(m[13:]), 'Unexpected forced join on ordinary service')
    else:
        require(not any(m[6:]), 'Missing task identifier')


def read_timeline(label):
    name, receipt_sha, console_sha = CAPTURES[label]
    folder = CHECKS / name
    raw = (folder / 'run.json').read_bytes()
    receipt = json.loads(raw)
    log = fixed.read_check_console(folder)
    require(tuple(hashlib.sha256(v).hexdigest() for v in (raw, log)) == (receipt_sha, console_sha),
            'Changed receipt or log for ' + label)
    run = fixed.read_payload(folder, raw, log, brackets=True, calibration=label == 'C', timeline=label)
    require(run['inputs'] == PIN, 'Different pinned worker inputs')
    bounds.attach_clocks(run, receipt['result']['simulation_jobs'], log, label)
    rows = fixed.sampled(run)
    blocks = worker_blocks(log, label, len(rows))
    run['calibration'] = calibrate(blocks[:3]) if label == 'C' else []
    run['known'] = blocks[:3] if label == 'C' else []
    run['life'] = tuple(receipt['result'][key] for key in ('engine_started_unix_s', 'engine_ended_unix_s'))
    require(0 < run['life'][0] < run['life'][1], 'Bad process lifetime')
    blocks = blocks[3:] if label == 'C' else blocks
    for k, members in run['rows'].items():
        for row in members:
            row['block'] = k
    for row, block in zip(rows, blocks, strict=True):
        validate_record(row, block, label)
        bounds.dispatch(row)
        row['trace'] = block
        clock_events(row, run['origin'])
        reconcile(row)
    return run


def clock_events(row, origin):
    """Project engine events into conservative ranges on the absolute QPC clock."""
    t = row['clock']
    o, z = origin
    q0, q1, q2, q3 = row['server_stamps']
    trace = row['trace']
    lo, hi = row['end_min'], row['end_max']
    # The process cannot begin before physics ends, nor end before z.
    # It starts by c and at most G after the latest physics end.
    b = max(lo, t['z'] - row['process']), min(t['c'], hi + row['gap'])
    require(0 < o <= z and b[0] <= b[1] and row['markers'][10:] == ((q0, q1), (q2, q3)),
            'Bad origin, boundary or process entry')
    events = dict(
        physics_start=(o + 10*(lo-row['physics']), min(trace.arm, z + 10*(hi-row['physics']) + 9)),
        physics_script=(o + 10*t['a'], min(trace.arm, z + 10*t['a'] + 9)),
        physics_end=(q0+row['before_min'], q0+row['before_max']),
        process_start=(max(q1, o + 10*b[0]), min(q2, z + 10*b[1] + 9)),
        process_script=(max(q1, o + 10*t['c']), min(q2, z + 10*t['c'] + 9)),
        process_late=(max(q3, o + 10*t['z']), min(trace.close, z + 10*t['z'] + 9)))
    require(all(x <= y for x, y in events.values()) and all(
            list(s) == sorted(s) for s in zip(*events.values())), 'Impossible engine or observer chronology')
    row['process_range'] = b
    row['events'] = events


def spread(ranges):
    return '–'.join(us(t) for t in ranges)


def handoff_tables(runs):
    # These are marginal ranges about the same underlying clock, never independent charges.
    items, summary = [], []
    for label, r in selected(runs):
        t, e = r['clock'], r['events']
        first = r['markers'][0][0]
        q0, _, q2, _ = r['server_stamps']
        lo, hi = r['process_range']
        items.append([label, r['tick'], spread(first-v for v in reversed(e['physics_start'])),
                      spread(v-q0 for v in e['process_start']),
                      f"{t['c']-hi}–{t['c']-lo}", spread(q2-v for v in reversed(e['process_script']))])
    for run in runs:
        rows = fixed.sampled(run)
        summary.append([run['label'], len(rows), run['origin'][1]-run['origin'][0],
                        sum(r['physics'] > 3000 for r in rows),
                        sum(r['physics'] > 3000 and r['cost']['full'] <= LIMIT for r in rows),
                        sum(r['physics'] > 3000 and r['cost']['full'] <= LIMIT and r['block']=='cleanup'
                            and r['index'] % 4 == 1 for r in rows),
                        sum(r['cost']['full'] > LIMIT and r['physics'] <= 3000 for r in rows),
                        sum(r['after_min'] >= 2500 for r in rows),
                        sum(r['transition_min'] >= 250 for r in rows),
                        sum(r['clock']['c']-r['process_range'][1] >= 250 for r in rows),
                        sum(r['server_stamps'][2]-r['events']['process_script'][1] >= 2500 for r in rows)])
    return dict(handoff=table('Run|Tick|Before fixture|Process start offset|Start to script|Script to signal', items),
                clocks=table('Run|Steps|Origin span in ticks|Physics over|Only physics over|Of which staged|Only fixture over|After ≥250|Transition ≥250|To script ≥250|To signal ≥250',
                             summary))


def windows(row):
    """All endpoints are actual or conservatively bounded QPC ticks in this one process."""
    stamps = [p[0] for p in row['markers']]
    lo = stamps[10] + row['before_min']
    hi = stamps[10] + row['before_max']
    require(stamps[10] <= lo <= hi <= stamps[11] and
            (stamps[11]-hi, stamps[11]-lo) == (row['after_min'], row['after_max']),
            'Impossible physics split')
    w = dict(full=(stamps[0], stamps[11]), project=(stamps[0], stamps[4]),
             scene=(stamps[4], stamps[10]), window=(stamps[10], stamps[11]),
             through=(stamps[10], lo), uncertain=(lo, hi), after=(hi, stamps[11]))
    w.update(zip(fixed.PHASES[:-1], zip(stamps, stamps[1:11]), strict=True))
    return w


def reconcile(row):
    spans = windows(row)
    trace = row['trace']
    cost = {k: b-a for k, (a, b) in spans.items()}
    row['cost'] = cost
    step = design.fixture_step(row['block'], row['index'], row)
    require((cost['full'], cost['project'], cost['scene'] + cost['window']) ==
            (step.whole, step.project, step.tail) and
            cost['window'] == row['server_qpc'] and
            all(round(10*row[k]) == cost[k] for k in fixed.PHASES[:-1]),
            'Stage durations do not reconcile')
    marks = row['markers']
    # Use the *end* of the opening read and the *start* of the closing read
    # to guarantee nesting inside the main-thread and wider worker counters.
    w = inside(trace.reads, marks[10][1], marks[11][0])
    main, pool = sum(y.main for _, y in w), sum(y.pool for _, y in w)
    require(main <= row['server_cycles'] and pool <= row['pool_cycles'],
            'Nested cycle samples exceed the enclosing counters')
    row['inner'] = len(w), main, pool
    if trace.clipped:
        require(trace.reads and trace.reads[-1].end >= marks[11][1], 'Missing in-step coverage at cap')
    row['gaps'] = {}
    for key in ('project', 'scene', 'through', 'after'):
        pairs = inside(trace.reads, *spans[key])
        cadence = 1200 if key == 'project' else 240
        row['gaps'][key] = dict(pairs=len(pairs), raw=longest(pairs),
                                main=longest(pairs, cadence=cadence),
                                all=longest(pairs, cadence=cadence, all_threads=True))


def audit(runs):
    prior = bounds.observed('T1')
    fixed.compare_outputs([prior, *runs])
    inputs = []
    for run in (prior, *runs):
        inputs.append(json.loads((CHECKS / run['id'] / 'run.json').read_bytes())['fixed_inputs'])
    base, a, b = inputs
    require(a == b, 'Changed inputs between passes')
    new = a.pop('timeline')
    left, right = base.pop('sources'), a.pop('sources')
    require(base == a and left.keys() == right.keys() and
            {k for k in left if left[k] != right[k]} ==
            {fixed.SCRIPT[6:], 'tools/run_fixed_simulation.py', 'tools/run_godot_check.py'} and
            new['inputs']['lock'] == a['meter']['inputs']['lock'] and
            set(new['files']) == {'timeline.dll', 'timeline.gdextension', 'fixed_timeline.lib'} and
            all(fixed.sha(v) for v in new['files'].values()), 'Different game, build or source identity')
    for run in runs:
        for k in fixed.LENGTHS:
            require(fixed.outcomes(run, k, 1) == fixed.outcomes(prior, k, 1) and
                    not fixed.work_mismatch(run['rows'][k], prior['rows'][k]), 'Actor outcome drift')
            if k != 'ordinary':
                require(fixed.outcomes(run, k, 2) == fixed.outcomes(prior, k, 2),
                        'Different fixed rig blocks')
        for k in ('ordinary', 'fixed'):
            require(fixed.shape_signature(run, k) == fixed.shape_signature(prior, k),
                    'Different published geometry')
    for x, y in zip(*(fixed.sampled(run) for run in runs), strict=True):
        require((x['tick'], x['block'], x['index']) == (y['tick'], y['block'], y['index'])
                and x['trace'].enabled != y['trace'].enabled, 'Unmatched complementary schedule')
    return prior


def known_table(control):
    rows = []
    for i, series in enumerate(control['calibration'], 1):
        for name, ticks, n, main, worker, flat in series:
            rows.append([i, name, us(ticks), n, main, worker, us(flat)])
    return table('Trial|Control|Duration|Pairs|Main advanced|Named worker advanced|Longest flat main', rows)


def verified_work(runs, prior):
    lines = []
    for run in runs:
        samples = fixed.sampled(run)
        shapes = [s for event in run['meta']['events'] for s in event['profile']['shapes'].values()]
        diffs = sum(x != y for x, y in zip(fixed.outcomes(run, 'ordinary', 2),
                                           fixed.outcomes(prior, 'ordinary', 2), strict=True))
        lines.append([run['label'], len(samples), fixed.total(samples, 'residents'),
                      fixed.total(samples, 'contacts'), fixed.matched_prefix(run), diffs, len(shapes),
                      sum('clean_worker_us' in x for x in shapes),
                      sum(bool(r['trace'].notes[8]) for r in samples),
                      sum(bool(r['trace'].notes[13]) for r in samples)])
    return table('Run|Steps|Body calls|Slides|Prefix|Ordinary rig differences|Shapes|Worker profiles|Pending tasks|Forced joins',
                 lines)


def coverage(runs):
    lines = []
    for run in runs:
        armed = [r for r in fixed.sampled(run) if r['trace'].enabled]
        matched = [r for r in armed if r['inner'][0]]
        reads = [p for r in armed for p in r['trace'].reads]
        lines.append([run['label'], len(armed), len(reads), sum(not r['trace'].reads for r in armed),
                      sum(bool(r['trace'].clipped) for r in armed), sum(bool(p.backward) for p in reads),
                      len(matched), sum(r['inner'][0] for r in matched),
                      sum(r['inner'][1] for r in matched), sum(r['server_cycles'] for r in matched),
                      sum(r['inner'][2] for r in matched), sum(r['pool_cycles'] for r in matched)])
    return table('Run|Armed|Reads|No reads|Capped late|Reversals|Nested windows|Pairs|Main inner|Main outer|Pool inner|Pool outer',
                 lines)


def quantile(values, q):
    require(bool(values) and 0 < q <= 100, 'Missing values or bad rank')
    return sorted(values)[ceil(len(values)*q/100)-1]


def dist(values, qs=(50, 95, 99, 100)):
    return ' / '.join(us(quantile(values, q)) for q in qs)


def interference(runs):
    pairs = list(bounds.strict_positions(runs))
    rows = []
    for name in ('full', 'project', 'scene', 'window'):
        values = []
        for _, pair in pairs:
            on, off = sorted(pair, key=lambda x: not x['trace'].enabled)
            require(on['trace'].enabled and not off['trace'].enabled, 'Need one sampled member')
            values.append((on['cost'][name], off['cost'][name]))
        diffs = [a-b for a, b in values]
        rows.append([name, len(values), sum(d > 0 for d in diffs), sum(d == 0 for d in diffs),
                     sum(x > LIMIT >= y for x, y in values), sum(y > LIMIT >= x for x, y in values),
                     sum(x > LIMIT and y > LIMIT for x, y in values), dist(diffs, (5, 50, 95)),
                     us(min(diffs)), us(max(diffs))])
    return table('Span|Pairs|On higher|Ties|Only on over|Only off over|Both over|Difference p5 / p50 / p95|Min|Max',
                 rows)


def stages(runs):
    lines = []
    for run in runs:
        for mode in (False, True):
            rows = [r for r in fixed.sampled(run) if r['trace'].enabled == mode]
            lines.append([run['label'], 'on' if mode else 'off', len(rows),
                          sum(r['cost']['full'] > LIMIT for r in rows),
                          *[dist([r['cost'][k] for r in rows]) for k in ('full', 'project', 'scene', 'window')]])
    return table('Run|Sampler|Steps|Over|Whole|Project|Late scene|Window', lines)


def gap_coverage(runs):
    lines = []
    for run in runs:
        for k in ('project', 'scene', 'through', 'after'):
            parts = [r['gaps'][k] for r in fixed.sampled(run) if r['trace'].enabled]
            counts = [sum(p[name].ticks >= 2500 for p in parts) for name in ('raw', 'main', 'all')]
            lines.append([run['label'], k, len(parts), sum(bool(p['pairs']) for p in parts),
                          *counts, *[us(max(p[name].ticks for p in parts)) for name in ('raw', 'main', 'all')]])
    return table('Run|Span|Scheduled|With pair|Flat main|Dense main|Dense all|Max main|Max dense main|Max dense all',
                 lines)


def flat_cases(runs):
    lines = []
    for run in runs:
        for r in fixed.sampled(run):
            part = r['gaps']['through']
            raw, main, all_flat = part['raw'], part['main'], part['all']
            if main.ticks < 2500 and raw.ticks < 10000:
                continue
            zero = r['markers'][10][0]
            lines.append([run['label'], r['tick'], r['block'], us(r['before_min']),
                          us(raw.ticks), raw.scans, us(raw.longest), raw.worker_bits.bit_count(),
                          raw.worker_cycles, us(main.ticks), us(all_flat.ticks),
                          f'{us(all_flat.start-zero)}–{us(all_flat.end-zero)}' if all_flat.scans else 'none'])
    return table('Run|Tick|Block|Through lower|Flat main|Reads|Max spacing|Workers advancing|Cycles|Dense main|Dense all|Dense all offsets',
                 lines)


def timeline(row):
    """One elapsed partition in integer 100 ns units, zero at measured fixture entry."""
    origin = row['markers'][0][0]
    spans = windows(row)
    keys = [*fixed.PHASES[:-1], 'through', 'uncertain', 'after']
    parts = [[key, spans[key][0]-origin, spans[key][1]-origin] for key in keys]
    require(parts[0][1] == 0 and parts[-1][2] == row['cost']['full'] and
            all(a[2] == b[1] for a, b in zip(parts, parts[1:])) and
            all(a <= b for _, a, b in parts), 'Broken wall timeline')
    return parts


def position(r):
    return f"{r['block']}/{r['index']} {r['action']}"


def selected(runs):
    # Cover each miss with free project work and every large engine or handoff
    # window. Include one well-sampled joint counter plateau from each run.
    for run in runs:
        members = fixed.sampled(run)
        peak = max(members, key=lambda x: x['gaps']['through']['all'].ticks)
        for row in members:
            cost = row['cost']
            if (8*(cost['scene'] + cost['window']) + cost['project'] > 8*LIMIT
                    or cost['window'] > 15000 or row['after_min'] >= 2500 or row is peak
                    or row['gaps']['through']['all'].ticks >= 2500):
                yield run['label'], row


def joined_tables(runs):
    wall, counters = [], []
    for label, r in selected(runs):
        cost = r['cost']
        wall.append([label, r['tick'], position(r), 'on' if r['trace'].enabled else 'off',
                     us(cost['full']), us(cost['project']), us(cost['scene']), *bounds.window(r),
                     f"{r['transition_min']}–{r['transition_max']}"])
        counters.append([label, r['tick'], r['physics'], r['two'], r['flush'],
                         f"{r['largest_job']} / {r['job_sum']}", r['server_switches'],
                         hex(r['server_mask']), r['server_cycles'], r['pool_cycles'],
                         us(round(r['pool_overhang']*10)), r['inner'][0]])
    return dict(joined=table('Run|Tick|Position|Sampler|Whole|Project|Scene|Window|Through end|After|Transition',
                             wall),
                counters=table('Run|Tick|Physics|2D phases|2D flush|Jobs max / sum|Switches|Mask|Main cycles|Pool cycles|Extra span|Pairs',
                               counters))


def exit_times(r):
    m = r['trace'].notes
    first, last = (r['markers'][i][0] for i in (8, 9))
    if not m[2]:
        return None
    require(first <= m[3] <= m[4] <= last <= m[5], 'Incomplete deletion witnesses')
    pieces = m[3]-first, m[4]-m[3], last-m[4]
    require(sum(pieces) == r['cost']['delete'], 'Deletion slices overlap')
    return pieces


def disposals(runs):
    rows = []
    for run in runs:
        for action in ('hold', 'reject_early', 'discard', 'retire'):
            selected_rows = fixed.matching(run, 'cleanup', action)
            values = [exit_times(r) for r in selected_rows]
            require(all((v is None) == (action == 'hold') for v in values), 'Missing exit or released hold')
            peak = max(selected_rows, key=lambda x: x['cost']['delete'])
            parts = exit_times(peak)
            rows.append([run['label'], action, len(values), sum(v is not None for v in values),
                         dist([r['cost']['delete'] for r in selected_rows], (50, 95, 100)),
                         peak['tick'], *([us(v) for v in parts] if parts else ['–'] * 3),
                         peak['delete_cycles'], peak['delete_switches']])
    return table('Run|Action|Steps|Exit and gone|Deletion p50 / p95 / max|Tick|To exit|Signals|After exit|Main cycles|Switches',
                 rows)


def debt_tables(runs):
    lines, cases = [], []
    for run in runs:
        rows = fixed.sampled(run)
        counts = [0] * 8
        tight = []
        for r in rows:
            c = r['cost']
            s, w, p = c['scene'], c['window'], c['project']
            require(s + w + p == c['full'], 'Double-counted step')
            room = 8 * (LIMIT - s) - p  # eighths of a QPC tick
            tests = (c['full'] > LIMIT, p+s > LIMIT, s+w > LIMIT, s > LIMIT,
                     r['before_min'] > LIMIT, 8*w > room, 8*r['before_min'] > room,
                     p*7 + (s+w)*8 > 56*LIMIT)
            counts = [n+int(v) for n, v in zip(counts, tests, strict=True)]
            tight.append((8*LIMIT - 8*(s+w) - p, r['tick']))
            if tests[5]:
                primary = max(fixed.PHASES[4:10], key=lambda k: c[k])
                cases.append([run['label'], r['tick'], position(r), primary, us(c[primary]),
                              r[primary+'_cycles'], r[primary+'_switches'], f'{room/80:.4f}',
                              us(w), f'{(room-8*w)/80:.4f}'])
        margin, tick = min(tight)
        lines.append([run['label'], len(rows), *counts, tick, f'{margin/80:.4f}'])
    return dict(debt=table('Run|Steps|Over|Free window|Free project|Scene alone|Through lower alone|Eighth|Eighth through lower|Eighth and seventh|Worst eighth tick|Margin',
                           lines),
                misses=table('Run|Tick|Position|Largest scene slice|Slice|Main cycles|Switches|Room|Window|Margin',
                             cases))


def pool_controls(prior, runs):
    saved = fixed.audit_set([fixed.read(CHECKS / name) for name in fixed.RUNS])
    all_runs = [*saved, prior, bounds.observed('T2'), *runs]
    fixed.compare_outputs(all_runs)
    records = []
    for label, run in zip(('D1', 'D2', 'P1', 'P2', 'T1', 'T2', 'A', 'B'), all_runs, strict=True):
        q = fixed.sampled(run)
        require(len(q) == 2028 and run['meta']['workers'] == 12, 'Different control or census')
        span = max(q, key=lambda x: x['server_qpc'])
        peak = max(q, key=lambda x: x['pool_cycles'])
        records.append([label, span['tick'], us(span['server_qpc']), span['pool_cycles'],
                        span['server_cycles'], span.get('job_sum', 'off'), peak['tick'],
                        peak['pool_cycles'], us(peak['server_qpc']), us(peak['pool_window_qpc']-peak['server_qpc'])])
    return table('Run|Longest tick|Longest W|Pool at W|Main at W|Jobs at W|Peak tick|Peak pool|W at peak|Extra at peak',
                 records)


def history(runs):
    records = []
    for run in runs:
        q = fixed.sampled(run)
        peak = max(q, key=lambda r: r['pool_cycles'])
        others = [r for r in q if r is not peak]
        prev, following = [r for r in q if abs(r['tick'] - peak['tick']) == 1]
        records.append([run['label'], peak['tick'], prev['pool_cycles'], peak['pool_cycles'],
                        following['pool_cycles'], max(r['pool_cycles'] for r in others),
                        peak['job_sum'], peak['largest_job'], peak['awake'], peak['bones'],
                        f"{peak['pool_cpu']/1000:.3f}"])
    return table('Run|Peak tick|Previous cycles|Pool peak|Following cycles|Next largest|Jobs sum|Max name|Awake|Bones|Pool CPU ms',
                 records)


def tables():
    control, *runs = [read_timeline(label) for label in CAPTURES]
    require(control['life'][1] < runs[0]['life'][0] and runs[0]['life'][1] < runs[1]['life'][0],
            'Overlapping or reordered launches')
    reference = audit(runs)
    for run in (control, *runs):
        for row in fixed.sampled(run):
            timeline(row)
            bounds.enumerate_clocks(row, row['process_range'])
    return dict(known=known_table(control), joins=joins(control), work=verified_work(runs, reference),
                coverage=coverage(runs), comparison=interference(runs), stages=stages(runs),
                **joined_tables(runs), **handoff_tables(runs), activity=gap_coverage(runs), flat=flat_cases(runs),
                history=history(runs), prior=pool_controls(reference, runs), removal=disposals(runs),
                **debt_tables(runs))


def joins(control):
    rows = []
    for b in control['known']:
        n = b.notes
        # Both endpoints of the worker body are observed. Submission occurs inside the API.
        rows.append([-b.tick, n[9], us(n[5]-n[4]),
                     spread((max(0, n[8]-n[5]), n[8]-n[4])), us(n[10]-n[8]),
                     us(n[7]-n[6]), us(n[7]-n[10])])
    return table('Trial|Lane|Submit call|Submit to worker|Worker body|Join call|Body end to join return', rows)


def calibration_data(b):
    n = b.notes
    origin = n[0]
    return dict(run='C', tick=b.tick, position='known control', unit='100 ns',
                columns=['phase', 'start', 'end'], worker_lane=n[9], sampler=True,
                sampler_extent=[b.arm-origin, b.focus-origin, b.close-origin],
                scans=len(b.reads), clipped=b.clipped,
                intervals=[[key, n[i]-origin, n[j]-origin] for key, i, j in (
                    ('busy', 0, 1), ('sleep', 2, 3), ('submit', 4, 5), ('join', 6, 7), ('worker', 8, 10))])


def with_reads(result, trace, origin, include_reads):
    if include_reads:
        result['scan_columns'] = ['start', 'main_end', 'pool_end', 'advance_mask', 'reverse_mask',
                                  'main_cycle_change', 'pool_cycle_change']
        result['reads'] = [[s.start-origin, s.mid-origin, s.end-origin, *s[3:]] for s in trace.reads]
    return result


def inspect(run, tick, include_reads=False):
    for b in run['known']:
        if b.tick == tick:
            return with_reads(calibration_data(b), b, b.notes[0], include_reads)
    for r in fixed.sampled(run):
        if r['tick'] != tick:
            continue
        t = r['trace']
        origin = r['markers'][0][0]
        m = t.notes
        result = dict(run=run['label'], tick=tick, position=position(r), unit='100 ns',
                      columns=['phase', 'start', 'end'], intervals=timeline(r),
                      event_ranges={k: [lo-origin, hi-origin] for k, (lo, hi) in r['events'].items()},
                      phase_counters={k: [r[k+'_cycles'], r[k+'_switches']] for k in fixed.PHASES},
                      counter_columns=['main_cycles', 'main_switches'],
                      signal_close=r['server_stamps'][2]-origin, frame_us=r['frame_us'],
                      physics_us=r['physics'], process_us=r['process'],
                      transition_us=[r['transition_min'], r['transition_max']],
                      jobs_us=r['jobs'], main_window_cycles=r['server_cycles'],
                      pool_outer_cycles=r['pool_cycles'], switches=r['server_switches'],
                      mask=hex(r['server_mask']), service=[m[0]-origin, m[1]-origin],
                      disposal=[x-origin for x in m[2:6]] if m[2] else None,
                      sampler=t.enabled, clipped=t.clipped, scans=len(t.reads),
                      sampler_extent=[t.arm-origin, t.focus-origin, t.close-origin])
        return with_reads(result, t, origin, include_reads)
    raise ValueError('No measured step at that tick')


def section(key, value):
    return f'<!-- timeline:{key} -->\n{value}\n<!-- /timeline -->'


def check_doc(result, text):
    markers = re.findall(r'<!-- timeline:([a-z]+) -->', text)
    require(sorted(markers) == sorted(result) and text.count('<!-- /timeline -->') == len(result),
            'Missing or duplicate timeline tables')
    for key, value in result.items():
        require(text.count(section(key, value)) == 1, 'Stale timeline table ' + key)
    return len(result)


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('mode', choices=('check', 'report', 'inspect'))
    parser.add_argument('capture', nargs='?', choices=tuple(CAPTURES))
    parser.add_argument('--tick', type=int)
    parser.add_argument('--reads', action='store_true', help='Include all QPC sweep offsets and changes')
    args = parser.parse_args(argv)
    try:
        if args.mode == 'inspect':
            if not args.capture or args.tick is None:
                parser.error('inspect needs C, A or B and --tick')
            print(json.dumps(inspect(read_timeline(args.capture), args.tick, args.reads), indent=2))
            return 0
        if args.capture or args.tick is not None or args.reads:
            parser.error('Per-step selectors are for inspect')
        result = tables()
        if args.mode == 'check':
            count = check_doc(result, DOCUMENT.read_text(encoding='utf-8'))
            print(f'Validated {count} tables, calibration and 4,056 timeline steps. '
                  'Checked six previous observations. Diagnostic only, no qualification.')
        else:
            for name, value in result.items():
                print(section(name, value) + '\n')
        return 0
    except (OSError, ValueError, TypeError, KeyError, IndexError, struct.error, zlib.error) as error:
        print('Invalid timeline evidence.', error, file=sys.stderr)
        return 1


if __name__ == '__main__':
    raise SystemExit(main())
