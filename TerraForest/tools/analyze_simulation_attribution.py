# SPDX-License-Identifier: 0BSD
"""Reconcile the M2 attribution survey offline. No launch, performance comparison or promotion."""
import argparse
import base64
import hashlib
import json
from pathlib import Path
import struct
import sys
import zlib

from analyze_simulation_step import (BUDGET_US, FIXED, ROOT, WALKS, clocks, fixed, fixed_parts,
                                     pair_table, quantiles, stats, steps, walk)
from analyze_spacing import validate_play
from analyze_view_batch import read_replay
from analyze_walking_performance import read_run

QUIET = '16edbccd-dee9-4ec4-ace5-2f0b5f2a8975'
SURVEY = ('20261215T234621646302Z', '20261215T234850958961Z')
SURVEY_INPUTS = '99ce0c9461a9cfba7f74473d3e4275ef6b1ffe2b305ecb711eefbfee4714d109'
COLUMNS = ('tick models_us models_between_us groups stats_probe_us callback_switches callback_mask '
           'selection_queries selection_node_visits body_builds body_evictions shape_builds shape_reuses '
           'observer_switches scene_switches scene_mask server_switches server_mask server_cpu_start '
           'server_cpu_end queue_us timers_us rest_scene_us server_us scene_cycles server_cycles').split()


def unpack(data, key, max_compressed, max_decoded):
    block = base64.b64decode(data[key], validate=True)
    if not 0 < len(block) <= max_compressed:
        raise ValueError('Timing stream exceeds its allocation')
    decoder = zlib.decompressobj()
    raw = decoder.decompress(block, max_decoded+1)
    if (len(raw) > max_decoded or not decoder.eof or decoder.unused_data or decoder.unconsumed_tail
            or hashlib.sha256(raw).hexdigest() != data['sha256']):
        raise ValueError('Invalid compressed timing stream')
    return raw


def decode_phases(record, ticks):
    if (record['columns'] != COLUMNS or not 1 <= ticks <= 4096 or record['groups_missing']
            or not 0 < record['model_groups'] <= record['active_models']):
        raise ValueError('Incomplete collision callback groups')
    size = 8*len(COLUMNS)*ticks
    raw = unpack(record, 'i64le_zlib', 256*1024, size)
    if len(raw) != size:
        raise ValueError('Missing phase samples')
    rows = [dict(zip(COLUMNS, values, strict=True))
            for values in struct.iter_unpack('<'+str(len(COLUMNS))+'q', raw)]
    if (any(r['groups'] != record['model_groups'] or min(r.values()) < 0 for r in rows)
            or max(r['models_us'] for r in rows) != record['max_models_us']):
        raise ValueError('Invalid counters or skipped group')
    return rows


def decode_jobs(record):
    if 'error' in record:
        raise ValueError('Profiler error: '+record['error'])
    raw = unpack(record, 'zlib_base64', 384*1024, 3*2**20)
    rows = json.loads(raw)
    names = record['names']
    if (not 0 < len(names) <= 64 or sorted(set(names)) != names or 'FindCollisions' not in names
            or not 0 < len(rows) == record['ticks'] <= 4096 or not 0 < record['maximum_flushes'] <= 16
            or record['last'] != record['first']+len(rows)-1):
        raise ValueError('Bad Jolt job coverage')
    for offset, row in enumerate(rows):
        if (len(row) != 3+len(names) or any(type(x) is not int or x < 0 for x in row)
                or row[0] != record['first']+offset or row[1] != row[2]):
            raise ValueError('Invalid job tick, frame or sample')
    if not any(any(r[3:]) for r in rows):
        raise ValueError('No measured Jolt work')
    return rows, names


def check_pins(receipt, meta):
    p = receipt['simulation_inputs']
    r = receipt['result']
    if (not receipt['source_unchanged'] or 'simulation_invalid' in receipt or not r['passed']
            or r['launch_inputs'] != p or receipt.get('simulation_after') != p or p['ac'] != 1
            or not 0 < p['source_write_ns'] <= (r['engine_started_unix_s']-360)*10**9
            or p['power_plan'] != QUIET or receipt['source_identity_sha256'] != p['inventory']
            or receipt['engine_sha256'] != p['engine'] or receipt['revision'] != p['revision']
            or meta['save_sha256'] != p['save'] or meta['presentation']['adapter'] != p['adapter'].split(',')[0]
            or receipt['jobs_after'] or not r['runtime_slot']['periodic_sampling']
            or not r['runtime_slot']['borrowed_reservation'] or not r['runtime_slot']['qualified']
            or r['resources']['exceeded'] or not r['resources']['within_sampled_limits']
            or any(p['tools'][key] != receipt['tool_sha256'][key] for key in
                   ('run_walking_lab.py','run_godot_check.py','runtime_slot.py',
                    'analyze_walking_performance.py','performance_lab.py'))):
        raise ValueError('Runtime reservation, tools, save, source, power or display changed')
    command = receipt['command']
    endpoint = 'tcp://127.0.0.1:'
    port = command[3][len(endpoint):] if len(command) > 3 and command[3].startswith(endpoint) else ''
    if (command[1:3] != ['--ignore-error-breaks', '--remote-debug']
            or command.count('--remote-debug') != 1 or not port.isdecimal()
            or not 1 <= int(port) <= 65535):
        raise ValueError('Expected a local timing receiver')
    obs = r['process_observer']
    samples = obs['samples']
    if (obs['columns'] != ['elapsed_ms','MHz','W','C','event_bits','ac','quiet']
            or not samples or not all(v[5:] == [1, True] and v[1] > 0 for v in samples)
            or any(a[0] >= b[0] for a, b in zip(samples, samples[1:]))):
        raise ValueError('Missing clock data or power change')
    return p


def check_partition(t, p, a):
    if t['tick'] != a['tick'] or t['body_ticks'] > t['residents']:
        raise ValueError('Different tick timeline')
    gap = t['doors_start_us']-t['world_start_us']-t['world_us']
    if (a['models_between_us'] > min(gap, a['models_us']) or a['models_us'] > p['unassigned']
            or a['stats_probe_us'] > t['close_probe_us']):
        raise ValueError('Overlapping collision or observer measurements')
    scene = a['queue_us']+a['timers_us']+a['rest_scene_us']
    if (scene+a['server_us'] != t['tail_us']
            or a['scene_cycles']+a['server_cycles'] != t['tail_cycles']):
        raise ValueError('Post-callback subintervals disagree with complete step')
    unknown = p['unassigned']-a['models_us']
    if (sum(p[k] for k in ('actors', 'player', 'world_other', 'doors', 'combat'))
            + unknown+a['models_us']+scene+a['server_us'] != p['residual']):
        raise ValueError('Remainder does not reconcile')
    return dict(scene_us=scene, other_callbacks_us=unknown, world_doors_gap_us=gap,
                gap_except_models_us=gap-a['models_between_us'],
                after_server_us=p['residual']-a['server_us'],
                after_models_us=p['residual']-a['models_us'],
                after_models_and_server_us=p['residual']-a['models_us']-a['server_us'])


def survey_run(path):
    receipt = json.loads((path/'run.json').read_bytes())
    meta, frames = read_run(path)
    pin = check_pins(receipt, meta)
    result = walk(path, tick_detail='physics')
    trace = meta['tick_trace']
    phase = trace['attribution']
    rows, parts = steps(trace)
    extra = decode_phases(phase, len(parts))
    jobs, names = decode_jobs(receipt['result']['simulation_jobs'])
    ix = {key: meta['columns'].index(key) for key in ('frame', 'x', 'z', 'phase', 'physics_steps')}
    events = []
    for i, (t, p, a, job) in enumerate(zip(rows, parts, extra, jobs, strict=True)):
        if t['tick'] != job[0]:
            raise ValueError('Different physics job tick')
        frame = frames[t['sample']]
        next_frame = frames[rows[i+1]['sample']] if i+1 < len(rows) else None
        if ((next_frame and int(next_frame[ix['frame']]) != job[1])
                or (not next_frame and job[1] <= int(frame[ix['frame']]))):
            raise ValueError('Jolt jobs are not aligned with the next physics flush')
        item = dict(frame=int(frame[ix['frame']]), phase=int(frame[ix['phase']]),
                    next_physics=bool(next_frame and rows[i+1]['sample'] == t['sample']),
                    x=round(frame[ix['x']], 3), z=round(frame[ix['z']], 3),
                    multiple=frame[ix['physics_steps']] > 1, residents=t['residents'],
                    body_ticks=t['body_ticks'], rays=t['rays'], sweeps=t['sweeps'],
                    contacts=t['contact_count'], route_units=t['route_units'],
                    callback_cycles=t['callbacks_cycles'], planning_us=t['planning_us'],
                    steering_us=t['steering_us'], animation_us=t['animation_us'],
                    movement_us=t['movement_us'], intent_us=t['intent_us'],
                    peak_job_us=max(job[3:]), jobs=dict(zip(names, job[3:], strict=True)),
                    **a, **p, **check_partition(t, p, a))
        events.append(item)
    if any(e['models_us'] != e['models_between_us'] for e in events):
        raise ValueError('Model groups moved outside the world-to-doors interval')
    elapsed = meta['columns'].index('frame_ms')
    duration_ms = sum(row[elapsed] for row in frames)
    return dict(result=result, pin=pin, active_models=phase['active_models'],
                lifecycle=lifecycle(events, meta['population_admissions']),
                engine_start=receipt['result']['engine_started_unix_s'],
                engine_end=receipt['result']['engine_ended_unix_s'],
                model_groups=phase['model_groups'], events=events,
                clock=clock_details(receipt, meta, result['conditions'].get('MHz'), duration_ms))


def clock_details(receipt, meta, speeds, duration_ms):
    samples = receipt['result']['process_observer']['samples']
    start = meta['start_ticks_us']/1000
    timed = [row for row in samples if start <= row[0] <= start+duration_ms]
    if not speeds or not timed:
        raise ValueError('Insufficient GPU readings for the lab window')
    return dict(stable=clocks(speeds, speeds), count=len(timed),
                measurements=speeds, raw_mhz=[min(r[1] for r in timed),max(r[1] for r in timed)],
                power_limit=sum(r[4] is not None and r[4]&4 != 0 for r in timed),
                idle=sum(r[4] is not None and r[4]&1 != 0 for r in timed),
                reliability=sum(r[4] is not None and r[4]&1024 != 0 for r in timed),
                missing=sum(r[4] is None for r in timed))


def summarize(case):
    events = case['events']
    details = case['result']

    def stats_for(rows, key):
        return stats([e[key] for e in rows]) if rows else None

    sets = {
        'all': events,
        'steady': [e for e in events if not (e['body_builds'] or e['body_evictions'] or e['selection_queries'])],
        'reselect': [e for e in events if e['selection_queries'] and not (e['body_builds'] or e['body_evictions'])],
        'churn': [e for e in events if e['body_builds'] or e['body_evictions']],
        'server_uninterrupted': [e for e in events if not e['server_switches']],
        'server_switched': [e for e in events if e['server_switches']],
        'next_physics': [e for e in events if e['next_physics']],
        'next_process': [e for e in events if not e['next_physics']],
        'all_uninterrupted': [e for e in events if quiet(e)],
        'negative_allowance': [e for e in events if e['residual'] > BUDGET_US]
    }
    groups = {}
    for kind, values in sets.items():
        groups[kind] = dict(ticks=len(values), **{k: stats_for(values, k) for k in (
            'step','joint','residual','models_us','stats_probe_us','scene_us','server_us',
            'other_callbacks_us','peak_job_us','server_cycles','body_builds','body_evictions',
            'world_doors_gap_us','gap_except_models_us','queue_us','timers_us','rest_scene_us',
            'after_models_us','after_server_us','after_models_and_server_us')})
    operations = {key: sum(item[key] for item in events) for key in (
        'selection_queries','selection_node_visits','body_builds','body_evictions',
        'shape_builds','shape_reuses','callback_switches','scene_switches','server_switches')}
    jobs = {k: stats([e['jobs'][k] for e in events]) for k in events[0]['jobs']}
    counts = {key: sum(item[key] > BUDGET_US for item in events)
              for key in ('step', 'joint', 'residual', 'after_models_us', 'after_server_us',
                          'after_models_and_server_us','models_us','scene_us','server_us')}
    worst = {key: max(events, key=lambda e:e[key])['tick'] for key in (
        'step','residual','models_us','server_us','scene_us','peak_job_us','other_callbacks_us')}
    return dict(route=details['route'], receipt=details['receipt'], models=case['active_models'],
                groups=case['model_groups'], clock=case['clock'], coverage=details['coverage'],
                lifecycle=case['lifecycle'],
                over=counts, operations=operations, categories=groups, jobs=jobs, worst=worst)


def tightest(events, key):
    """Necessary condition only. Hold every other measured span on this tick fixed."""
    if not events or any(e['joint'] < 0 or e[key] < 0 for e in events):
        raise ValueError('Missing or negative work')
    active = [e for e in events if e['joint']]
    if not active:
        raise ValueError('No joint update')
    event = min(active, key=lambda e: (BUDGET_US-e[key])/e['joint'])
    free = BUDGET_US-event[key]
    return dict(tick=event['tick'], joint=event['joint'], other=event[key], free=free,
                blockers=sum(e[key] > BUDGET_US for e in events),
                reduction=round(100*(event['joint']-free)/event['joint'], 2) if free >= 0 else None)


def reuse_bound(events, capacity):
    """Count potential reuse from observed net changes only, with an initially empty cache."""
    if type(capacity) is not int or capacity < 0:
        raise ValueError('Bad spare capacity')
    spare = reused = cold = excess = 0
    for event in events:
        delta = event['roster_delta']
        if not delta:
            continue
        if delta < 0:
            parked = min(-delta, capacity-spare)
            spare += parked
            excess += -delta-parked
        else:
            served = min(spare, delta)
            spare -= served
            reused += served
            cold += delta-served
    return dict(potential=reused, fresh=cold, overflow=excess, left=spare)


def lifecycle(events, admissions):
    """Use only adjacent closing counts. The first step has no observed predecessor."""
    prior = None
    drops, rises, level = [], [], []
    missing = 0
    for e in events:
        n = e['residents']
        delta = n-prior if prior is not None else None
        if prior is not None:
            collection = drops if delta < 0 else rises if delta > 0 else level
            collection.append(e)
        if e['body_ticks'] != n and not (delta == 1 and n-e['body_ticks'] == 1):
            missing += 1
        e['roster_delta'] = delta
        e['after_models_and_retirements_us'] = e['after_models_us']-(
            e['scene_us'] if delta is not None and delta < 0 else 0)
        e['after_models_retirements_and_server_us'] = (
            e['after_models_and_retirements_us']-e['server_us'])
        prior = n
    if len(admissions) >= 512 or any(a['loading'] or not a['admitted'] or a['id'] <= 0 for a in admissions):
        raise ValueError('Incomplete in-route admissions')
    ids = [a['id'] for a in admissions]

    def summarize_rows(samples):
        durations = [e['rest_scene_us'] for e in samples]
        return dict(count=len(samples), ms=sum(v >= 1000 for v in durations),
                    steady=sum(not e['scene_switches'] for e in samples),
                    over=sum(e['residual'] > BUDGET_US for e in samples),
                    minimum=min(durations) if samples else None,
                    distribution=stats(durations) if samples else None)

    return dict(admissions=ids, distinct=len(set(ids)), coverage=sum(a['full_coverage'] for a in admissions),
                falls=summarize_rows(drops), rises=summarize_rows(rises), level=summarize_rows(level),
                one_spare=reuse_bound(events, 1), two_spares=reuse_bound(events, 2),
                other_count_gaps=missing,
                remaining=tightest(events, 'after_models_and_retirements_us'),
                optimistic=tightest(events, 'after_models_retirements_and_server_us'))


def old_gaps(path):
    result = walk(path)
    meta, _ = read_run(path)
    rows, parts = steps(meta['tick_trace'])
    events = []
    for i, (row, part) in enumerate(zip(rows, parts, strict=True)):
        gap = row['doors_start_us']-row['world_start_us']-row['world_us']
        if not 0 <= gap <= part['unassigned']:
            raise ValueError('Gap exceeds unassigned time')
        motor = row['movement_us']+row['animation_us']
        if motor+row['intent_us'] > part['bodies']:
            raise ValueError('Nested resident time exceeds body measurement')
        events.append(dict(tick=row['tick'], gap=gap, joint=part['joint'], motor=motor,
                           fall=i > 0 and row['residents'] < rows[i-1]['residents'],
                           residual=part['residual'],
                           no_gap=part['residual']-gap, other=part['residual']-gap-part['tail']))
    return dict(route=result['route'], gap=stats([e['gap'] for e in events]),
                falls=sum(e['fall'] for e in events),
                falls_over=sum(e['fall'] and e['residual'] > BUDGET_US for e in events),
                motor_peak=max(e['motor'] for e in events),
                motor_only=sum(e['motor'] > BUDGET_US for e in events),
                motor_other=sum(e['motor']+e['other'] > BUDGET_US for e in events),
                motor_rest=sum(e['motor']+e['no_gap']+e['gap'] > BUDGET_US for e in events),
                no_gap=sum(e['no_gap'] > BUDGET_US for e in events), limit=tightest(events, 'other'))


def repeat_steps():
    paths = [ROOT/'reports/checks'/name for name in FIXED]
    controls = fixed(paths)
    if any(c['changes'] or c['mode'] != 'reference' for c in controls):
        raise ValueError('Different fixed encounter')
    replays = []
    for path in paths:
        _, command, lines = read_replay(path, '--spacing-lab')
        data, _ = validate_play(command, lines)
        dispatch = fixed_parts(lines, data['tick_us'])
        replays.append([dict(tick=row[0], host=row[1], bodies=row[2], joint=row[1]+row[2], route=route)
                        for row, route in zip(dispatch, data['routes'], strict=True)])
    if any(a['tick'] != b['tick'] or a['route'] != b['route'] for a,b in zip(*replays, strict=True)):
        raise ValueError('Different replay ticks or route units')
    counts = ['| Fixed encounter | A1 | A2 | Both on the same tick |', '|---|---:|---:|---:|']
    for title, field, idle in (('Host + bodies over 3 ms', 'joint', False),
                               ('Of these, zero route units', 'joint', True),
                               ('Bodies alone over 3 ms', 'bodies', False)):
        a,b = [{e['tick'] for e in events if e[field] > BUDGET_US and (not idle or not e['route'])}
               for events in replays]
        counts.append(f'| {title} | {len(a)} | {len(b)} | {len(a & b)} |')
    return '\n'.join(counts)


def history():
    prior = [old_gaps(ROOT/'reports/checks'/name) for name in WALKS]
    if [r['route'] for r in prior] != ['saved','flats']:
        raise ValueError('Changed round one routes')
    return field_table('Round one, separate from the survey', prior, (
        ('World end to doors median / p95 / p99 / max µs', lambda r: quantiles(r['gap'])),
        ('Remainder over 3 ms after removing that gap', lambda r: r['no_gap']),
        ('Tightest tick after also removing the tail', lambda r: r['limit']['tick']),
        ('Other work held fixed µs', lambda r: f"{r['limit']['other']:,}"),
        ('Recorded host + bodies µs', lambda r: f"{r['limit']['joint']:,}"),
        ('At most left for host + bodies µs', lambda r: f"{r['limit']['free']:,}"),
        ('Required reduction on this tick', lambda r: f"{r['limit']['reduction']:.2f}%"),
        ('Peak movement + animation across route µs', lambda r: f"{r['motor_peak']:,}"),
        ('Over 3 ms, movement + animation alone', lambda r: r['motor_only']),
        ('Over with other work but no gap or tail', lambda r: r['motor_other']),
        ('Over with original remainder', lambda r: r['motor_rest']),
        ('Roster decreases / also over on remainder', lambda r: f"{r['falls']} / {r['falls_over']}"),
    ))


def verify_pair(cases):
    if len(cases) != 2 or [c['result']['route'] for c in cases] != ['saved', 'flats']:
        raise ValueError('Need settlement followed by apartment front')
    a, b = cases
    if (a['pin'] != b['pin'] or a['result']['identity'] != b['result']['identity']
            or a['result']['receipt'] == b['result']['receipt']
            or a['engine_start'] >= a['engine_end'] or a['engine_end'] >= b['engine_start']
            or b['engine_start'] >= b['engine_end']):
        raise ValueError('Different game inputs or overlapping walks')


def field_table(heading, records, measures):
    return pair_table(f'| {heading} | Settlement | Apartments |', records, measures)


def survey_tables(cases):
    verify_pair(cases)
    summaries = [summarize(c) for c in cases]
    results = [c['result'] for c in cases]
    clocks_table = field_table('Condition', summaries, (
        ('GPU MHz min / median / max', lambda r: ' / '.join(f'{v:g}' for v in r['clock']['measurements'])),
        ('Spread above minimum', lambda r: f"{(r['clock']['measurements'][2]/r['clock']['measurements'][0]-1)*100:.2f}%"),
        ('Within 10%', lambda r: 'Yes' if r['clock']['stable'] else 'No'),
        ('Full route MHz min / max', lambda r: ' / '.join(map(str, r['clock']['raw_mhz']))),
        ('Readings / idle / software power cap / reliability / missing',
         lambda r: ' / '.join(str(r['clock'][k]) for k in ('count','idle','power_limit','reliability','missing'))),
        ('Model batches / groups per tick', lambda r: f"{r['models']} / {r['groups']}"),
        ('First step over 3 ms, tick / µs', lambda r: first(r['coverage'], 'step')),
        ('First negative allowance, tick / µs remaining work', lambda r: first(r['coverage'], 'residual')),
    ))
    outcomes = field_table('Diagnostic workload', results, (
        ('Draws / steps / authority updates', lambda r: f"{r['frames']:,} / {r['ticks']:,} / {r['authority']:,}"),
        ('Body samples / closing roster sum', lambda r: f"{r['totals']['body_ticks']:,} / {r['totals']['residents']:,}"),
        ('Steps with count gaps / also over on remainder',
         lambda r: f"{r['coverage']['partial_steps']} / {r['coverage']['partial_residual_misses']}"),
        ('Route units / probes / slide collision sum',
         lambda r: ' / '.join(f"{r['totals'][k]:,}" for k in ('route_units','probes','contact_count'))),
        ('Rays / shapes / sweeps', lambda r: ' / '.join(f"{r['totals'][k]:,}" for k in ('rays','shapes','sweeps'))),
        ('Private / dedicated GPU peak GiB', lambda r: f"{r['peak_private']/2**30:.3f} / {r['peak_gpu']/2**30:.3f}"),
        ('Step mean µs', lambda r: f"{r['costs_us']['step']['mean']:,.2f}"),
        ('Complete step median / p95 / p99 / max µs', lambda r: quantiles(r['costs_us']['step'])),
        ('Host + bodies median / p95 / p99 / max µs', lambda r: quantiles(r['costs_us']['joint'])),
        ('Remainder median / p95 / p99 / max µs', lambda r: quantiles(r['costs_us']['residual'])),
        ('Worst complete margin µs', lambda r: f"{r['min_step_margin_us']:+,}"),
        ('Worst allowance for host + bodies µs', lambda r: f"{r['min_joint_allowance_us']:+,}"),
    ))
    names = (('Host','host'), ('Bodies','bodies'), ('Other actors','actors'), ('Player','player'),
             ('Other world','world_other'), ('Doors','doors'), ('Combat','combat'),
             ('Model groups','models_us'), ('Other callbacks','other_callbacks_us'),
             ('Opening + closing probes','boundary'), ('Scene completion','scene_us'),
             ('Server interval','server_us'))
    owners = field_table('Step owner, mean / p99 / max µs', cases, (
        (title, lambda c, k=key: three(stats([e[k] for e in c['events']]))) for title, key in names))
    bounds = field_table('Steps over 3,000 µs', summaries, (
        (title, lambda r, k=key: f"{r['over'][k]:,}") for title, key in (
            ('Complete','step'), ('Host + bodies alone','joint'), ('Remainder','residual'),
            ('Remainder less model groups','after_models_us'),
            ('Remainder less server interval','after_server_us'),
            ('Remainder less model groups and server interval','after_models_and_server_us'))))
    work = field_table('Collision and scene work', summaries, (
        ('Queries / index visits', lambda r: f"{r['operations']['selection_queries']:,} / {r['operations']['selection_node_visits']:,}"),
        ('Bodies created / evicted', lambda r: f"{r['operations']['body_builds']:,} / {r['operations']['body_evictions']:,}"),
        ('Shapes created / reused', lambda r: f"{r['operations']['shape_builds']:,} / {r['operations']['shape_reuses']:,}"),
        ('No selection or body change', lambda r: group(r,'steady','models_us')),
        ('Selection without body change', lambda r: group(r,'reselect','models_us')),
        ('Body creation or eviction', lambda r: group(r,'churn','models_us')),
        ('World end to doors', lambda r: three(r['categories']['all']['world_doors_gap_us'])),
        ('Same gap without model groups', lambda r: three(r['categories']['all']['gap_except_models_us'])),
        ('Snapshot inside closing probe', lambda r: three(r['categories']['all']['stats_probe_us'])),
        ('To first deferred callback', lambda r: three(r['categories']['all']['queue_us'])),
        ('Then to physics timer', lambda r: three(r['categories']['all']['timers_us'])),
        ('Then to server marker', lambda r: three(r['categories']['all']['rest_scene_us'])),
    ))
    server = field_table('Server interval, steps and mean / p99 / max µs', summaries, (
        ('No switch recorded', lambda r: group(r,'server_uninterrupted','server_us')),
        ('At least one switch', lambda r: group(r,'server_switched','server_us')),
        ('Another step before drawing', lambda r: group(r,'next_physics','server_us')),
        ('Return to process', lambda r: group(r,'next_process','server_us')),
        ('Negative actor allowance', lambda r: group(r,'negative_allowance','server_us')),
    ))
    activity = field_table('Scheduling and step coverage', cases, (
        ('No switch recorded across all measured intervals',
         lambda c: sum(quiet(e) for e in c['events'])),
        ('Of these, complete step over 3 ms',
         lambda c: sum(quiet(e) and e['step'] > BUDGET_US for e in c['events'])),
        ('Of these, host + bodies over 3 ms',
         lambda c: sum(quiet(e) and e['joint'] > BUDGET_US for e in c['events'])),
        ('Of these, remainder over 3 ms',
         lambda c: sum(quiet(e) and e['residual'] > BUDGET_US for e in c['events'])),
    ))
    jobs = field_table('Jolt job elapsed, mean / p99 / max µs', summaries, (
        (key, lambda r, k=key: three(r['jobs'][k]) if k in r['jobs'] else 'Absent')
        for key in sorted({k for r in summaries for k in sorted(
            r['jobs'], key=lambda k: (-r['jobs'][k]['mean'], k))[:5]})))
    return clocks_table, outcomes, owners, bounds, work, server, jobs, residency_table(cases), activity


def quiet(event):
    return not any(event[k] for k in ('server_switches','callback_switches','observer_switches','scene_switches'))


def budget_table(cases):
    def margins(case):
        def other(e):
            return sum(e[k] for k in ('world_other','doors','combat','actors','player','other_callbacks_us'))
        allowance, with_probes, raw = [], [], []
        for e in case['events']:
            core = e['joint']+e['models_us']+e['scene_us']+e['server_us']
            if core+other(e)+e['boundary'] != e['step']:
                raise ValueError('Core and other work do not partition the step')
            allowance.append(BUDGET_US-other(e))
            with_probes.append(BUDGET_US-other(e)-e['boundary'])
            raw.append(e['step']-e['boundary'])
        return dict(remaining=min(allowance), measured=min(with_probes),
                    over=sum(n < 0 for n in with_probes), without=sum(n > BUDGET_US for n in raw))

    return field_table('Sensitivity on the same recorded ticks', [margins(c) for c in cases], (
        ('Over 3 ms after removing only boundary probes', lambda r: f"{r['without']:,}"),
        ('Smallest core allowance excluding probes µs', lambda r: f"{r['remaining']:,}"),
        ('Smallest core allowance with probes µs', lambda r: f"{r['measured']:,}"),
        ('Negative core allowances with probes', lambda r: r['over']),
    ))


def residency_table(cases):
    def group_times(r, kind):
        s = r[kind]
        if not s['count']:
            return '0'
        q = s['distribution']
        return f"{s['count']:,} · {s['minimum']:,} / {q['median']:,} / {q['max']:,}"

    return field_table('Resident changes and scene completion', [c['lifecycle'] for c in cases], (
        ('Admissions / distinct IDs / full coverage',
         lambda r: f"{len(r['admissions'])} / {r['distinct']} / {r['coverage']}"),
        ('Count increased', lambda r: group_times(r, 'rises')),
        ('Count unchanged', lambda r: group_times(r, 'level')),
        ('Count decreased', lambda r: group_times(r, 'falls')),
        ('At least 1 ms with rise / level / fall',
         lambda r: ' / '.join(str(r[k]['ms']) for k in ('rises','level','falls'))),
        ('Decreases with zero scene switches', lambda r: r['falls']['steady']),
        ('Decreases with remainder over 3 ms', lambda r: r['falls']['over']),
        ('Steps with other body count gaps', lambda r: r['other_count_gaps']),
        ('One spare, possible reuse / fresh / overflow', lambda r: reuse_text(r['one_spare'])),
        ('Two spares, possible reuse / fresh / overflow', lambda r: reuse_text(r['two_spares'])),
        ('Over without models and all scene time on decreases', lambda r: r['remaining']['blockers']),
        ('Tightest tick after also removing server time', lambda r: r['optimistic']['tick']),
        ('Host + bodies measured / allowed µs there',
         lambda r: f"{r['optimistic']['joint']:,} / {r['optimistic']['free']:,}"),
    ))


def reuse_text(counts):
    return ' / '.join(str(counts[key]) for key in ('potential','fresh','overflow'))


def first(coverage, field):
    event = coverage['first_over_3ms'].get(field)
    return f"{event['tick']} / {event['us']:,}" if event else 'None'


def three(s):
    return f"{s['mean']:,.2f} / {s['p99']:,} / {s['max']:,}"


def group(report, kind, key):
    g = report['categories'][kind]
    return f"{g['ticks']:,} · {three(g[key])}" if g['ticks'] else '0'


def focus(cases):
    lines = ['| Route and tick | Other known | Other unassigned | Models | Scene | Server | Remainder µs | Server switches |',
             '|---|---:|---:|---:|---:|---:|---:|---:|']
    for name, case in zip(('Settlement', 'Apartments'), cases, strict=True):
        events = case['events']
        missed = [e for e in events if e['residual'] > BUDGET_US]
        if len(missed) != case['result']['over_3ms']['residual']:
            raise ValueError('Different residual count')
        selected = sorted(missed, key=lambda e: (-e['residual'], e['tick']))
        for event in selected:
            known = sum(event[k] for k in ('world_other','doors','combat','actors','player'))
            spans = [known]+[event[k] for k in ('other_callbacks_us','models_us','scene_us','server_us')]
            if sum(spans) != event['residual']:
                raise ValueError('Unreconciled remainder')
            rendered = [name+' '+str(event['tick']), *map(str, spans),
                        str(event['residual']), str(event['server_switches'])]
            lines.append('| '+' | '.join(rendered)+' |')
    return '\n'.join(lines)


def snapshot():
    cases = [survey_run(ROOT/'reports/checks'/name) for name in SURVEY]
    for name, case in zip(SURVEY, cases, strict=True):
        digest = hashlib.sha256(json.dumps(case['pin'], sort_keys=True).encode()).hexdigest()
        if case['result']['receipt'] != name or digest != SURVEY_INPUTS:
            raise ValueError('Historical fixture or input hashes differ from the survey')
    return (repeat_steps(), history(), *survey_tables(cases), focus(cases), budget_table(cases))


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('mode', choices=('history', 'report', 'check', 'inspect'))
    parser.add_argument('receipts', type=Path, nargs='*')
    parser.add_argument('--tick', type=int, help='Show one exact tick in a single inspected receipt')
    args = parser.parse_args(argv)
    try:
        if args.mode == 'inspect':
            if not args.receipts or (args.tick is not None and len(args.receipts) != 1):
                raise ValueError('Supply one receipt for a tick or one or more for independent summaries')
            cases = [survey_run(path) for path in args.receipts]
            if args.tick is not None:
                rows = [e for e in cases[0]['events'] if e['tick'] == args.tick]
                if len(rows) != 1:
                    raise ValueError('Missing or repeated tick')
                print(json.dumps(rows[0], indent=2))
            else:
                print(json.dumps([summarize(c) for c in cases], indent=2))
            return 0 if all(c['clock']['stable'] for c in cases) else 2
        if args.receipts or args.tick is not None:
            raise ValueError('Historical modes use only recorded receipts')
        if args.mode == 'history':
            print(repeat_steps(), history(), sep='\n\n')
        elif args.mode == 'report':
            print('\n\n'.join(snapshot()))
        else:
            tables = snapshot()
            path = ROOT/'docs/RUNTIME_SIMULATION_ATTRIBUTION.md'
            source = path.read_text(encoding='utf-8')
            if any(source.count(t) != 1 for t in tables):
                raise ValueError('Document does not match the retained records')
            print(f'M2 attribution verified, {len(tables)} tables. Diagnostic only.')
        return 0
    except (OSError, KeyError, TypeError, IndexError, ValueError, StopIteration, zlib.error, struct.error) as error:
        print(f'Invalid attribution evidence: {error}', file=sys.stderr)
        return 1


if __name__ == '__main__':
    sys.exit(main())
