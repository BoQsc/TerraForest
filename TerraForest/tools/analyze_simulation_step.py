# SPDX-License-Identifier: 0BSD
"""Read M2 headless and walking receipts without launching a game or qualifying FPS."""
import argparse
import hashlib
import json
from pathlib import Path
from statistics import fmean
import sys
import zlib

from analyze_frame_budget import account
from analyze_frame_stacks import owned_bytes
from analyze_spacing import compare_live, validate_play, work
from analyze_view_batch import read_replay, TICKS
from analyze_walking_performance import analyze, distribution, read_run
from performance_lab import conditions
from runtime_scorecard import ROOT, validate

FIXED = ('20261215T222859435144Z', '20261215T223228192729Z')
WALKS = ('20261215T223319534311Z', '20261215T223743277006Z')
BUDGET_US = 3000


def stats(values):
    return dict(mean=round(fmean(values), 2), **distribution(values))


def fixed_parts(lines, elapsed):
    parts = []
    for line in lines:
        if not line.startswith('WHOLE_STEP '):
            continue
        _, first, text = line.split(' ', 2)
        block = json.loads(text)
        if int(first) != len(parts) or len(block) != 60:
            raise ValueError('Missing or unordered 60-tick block')
        parts.extend(block)
    if len(parts) != TICKS or len(elapsed) != TICKS:
        raise ValueError('Incomplete host and body timeline')
    for i, row in enumerate(parts):
        if len(row) != 7 or any(type(v) is not int or v < 0 for v in row):
            raise ValueError('Bad whole-step measurement')
        tick, host, bodies, host_cycles, body_cycles, _, _ = row
        if tick != parts[0][0]+i or min(host, bodies, host_cycles, body_cycles) <= 0 or host != elapsed[i]:
            raise ValueError('Missing tick, callback dispatch or host interval')
    return parts


def check_fixture(command, data):
    """Reject extra switches, natural service or a different actor fixture."""
    split = command.index('--')
    expected = {'--temporary', '--lab-exclusive-runtime', '--lab-runtime-watch',
                '--crowd-steps', '--spacing-lab', '--whole-step', '--spacing-clock-replay',
                '--spacing-live='+data['mode'], '--spacing-units='+work(data).hex()}
    args = command[split+1:]
    for prefix in ('--world-slot=', '--derived-cache=', '--check-evidence-dir='):
        arg, = [v for v in args if v.startswith(prefix) and v != prefix]
        expected.add(arg)
    if (command[split-4:split] != ['--max-fps', '60', '--script', 'res://tests/zombie_pressure.gd']
            or not data['replay'] or len(args) != len(expected) or set(args) != expected):
        raise ValueError('Wrong actor fixture or service mode')


def fixed(paths):
    evidence = []
    output = []
    identity = None
    seen = set()
    for path in paths:
        ids, command, lines = read_replay(path, '--spacing-lab')
        if '--whole-step' not in command or (identity is not None and ids != identity):
            raise ValueError('Need matching complete actor fixtures')
        identity = ids
        data, hashes = validate_play(command, lines)
        check_fixture(command, data)
        evidence.append((data, hashes))
        parts = fixed_parts(lines, data['tick_us'])
        joint = [r[1]+r[2] for r in parts]
        cycles = [r[3]+r[4] for r in parts]
        receipt = json.loads((path/'run.json').read_bytes())
        if receipt['utc'] in seen:
            raise ValueError('Repeated headless receipt')
        seen.add(receipt['utc'])
        result = receipt['result']
        if result['resources']['exceeded']:
            raise ValueError('Resource limit exceeded')
        output.append(dict(receipt=receipt['utc'], schedule=hashlib.sha256(work(data)).hexdigest(),
                           route_units=sum(data['routes']), ticks=TICKS, callbacks=data['samples'],
                           contacts=data['contacts'], damage=data['damage'],
                           host_us=stats([r[1] for r in parts]), dispatch_us=stats([r[2] for r in parts]),
                           joint_us=stats(joint), joint_over_3ms=sum(t > BUDGET_US for t in joint),
                           host_cycles=sum(r[3] for r in parts), dispatch_cycles=sum(r[4] for r in parts),
                           total_cycles=sum(cycles), cycles_per_tick=round(fmean(cycles)),
                           coarse_cpu_us=sum(r[5]+r[6] for r in parts),
                           peak_private=result['resources']['peak_private_commit_bytes']))
    for record, comparison in zip(output, compare_live(evidence), strict=True):
        record.update(mode=comparison['mode'], recorded=comparison['recorded'], changes=comparison['changes'])
    return output


def partition(row, last_authority):
    """Split the enclosing clock once. Leave the unrelated callback gap visible."""
    if any(type(x) is not int or x < 0 for x in row.values()):
        raise ValueError('Invalid counter or timing')
    due = row['authority_tick'] - last_authority
    if (due not in (0, 1) or row['authority_dropped'] or row['physics_hz'] != 60
            or row['route_limit'] not in (12, 48) or not 0 <= row['route_units'] <= row['route_limit']
            or not 0 <= row['probes'] <= 2 or min(row['callbacks_cycles'], row['tail_cycles']) <= 0):
        raise ValueError('Missing service, physics rate or thread sample')
    spans = sorted((row[key+'_start_us'], row[key+'_us']) for key in ('world', 'doors', 'combat'))
    end = row['open_probe_us']
    for start, duration in spans:
        if start < end or duration < 0:
            raise ValueError('Overlapping callback markers')
        end = start+duration
    if end > row['callbacks_us']:
        raise ValueError('Marker after callback boundary')
    world_extra = row['world_us'] - row['host_us'] - row['actors_us'] - row['player_us']
    unassigned = (row['callbacks_us'] - row['open_probe_us'] - row['body_us']
                  - sum(duration for _, duration in spans))
    if min(world_extra, unassigned) < 0:
        raise ValueError('Nested scope exceeds parent')
    parts = dict(host=row['host_us'], bodies=row['body_us'], actors=row['actors_us'],
                 player=row['player_us'], world_other=world_extra, doors=row['doors_us'],
                 combat=row['combat_us'], unassigned=unassigned,
                 boundary=row['open_probe_us']+row['close_probe_us'], tail=row['tail_us'])
    wall = row['callbacks_us']+row['close_probe_us']+row['tail_us']
    if sum(parts.values()) != wall:
        raise ValueError('Unreconciled step time')
    joint = parts['host']+parts['bodies']
    return dict(**parts, joint=joint, step=wall, residual=wall-joint-parts['boundary'], due=due)


def steps(trace):
    authority = trace['initial_authority']
    if type(authority) is not int or authority < 0 or len(set(trace['columns'])) != len(trace['columns']):
        raise ValueError('Invalid starting clock or duplicate columns')
    parts = []
    rows = []
    for packed in trace['rows']:
        row = dict(zip(trace['columns'], packed, strict=True))
        item = partition(row, authority)
        if parts and parts[-1]['due'] == item['due']:
            raise ValueError('Broken 30 Hz authority ordering')
        authority = row['authority_tick']
        rows.append(row)
        parts.append(item)
    if not parts:
        raise ValueError('Missing tick trace')
    return rows, parts


def coverage(rows, parts):
    """A closing roster can include a late admission or a nonprocessing body."""
    missing = 0
    partial = 0
    partial_over = 0
    first = {}
    for row, item in zip(rows, parts, strict=True):
        gap = row['residents'] - row['body_ticks']
        if gap < 0:
            raise ValueError('More measured callbacks than residents')
        if gap:
            missing += gap
            partial += 1
            partial_over += item['residual'] > BUDGET_US
        for key in ('step', 'joint', 'residual'):
            if item[key] > BUDGET_US and key not in first:
                first[key] = dict(tick=row['tick'], us=item[key])
    return dict(roster_gap=missing, partial_steps=partial, partial_residual_misses=partial_over,
                first_over_3ms=first)


def describe(rows, parts):
    totals = {key: stats([p[key] for p in parts]) for key in parts[0] if key != 'due'}
    spans = ('resident_ready_us', 'corpses_us', 'residency_us', 'awareness_us', 'planning_us',
             'steering_us', 'spacing_us', 'population_us', 'animation_us', 'intent_us', 'guard_us',
             'movement_us', 'ragdolls_us', 'tail_cycles', 'callbacks_cycles')
    nested = {key: stats([r[key] for r in rows]) for key in spans}
    count = {key: sum(r[key] for r in rows) for key in (
        'body_ticks', 'residents', 'contact_count', 'route_units', 'probes', 'rays', 'shapes',
        'sweeps', 'callbacks_cpu_us', 'tail_cpu_us', 'callbacks_cycles', 'tail_cycles')}
    worst = max(range(len(parts)), key=lambda i: parts[i]['residual'])
    at = rows[worst]
    return dict(ticks=len(rows), authority=sum(p['due'] for p in parts), totals=count,
                coverage=coverage(rows, parts),
                min_step_margin_us=BUDGET_US-totals['step']['max'],
                min_joint_allowance_us=BUDGET_US-totals['residual']['max'],
                costs_us=totals, nested=nested,
                over_3ms={field: sum(p[field] > BUDGET_US for p in parts)
                          for field in ('step', 'joint', 'residual')},
                worst_residual=dict(tick=at['tick'], sample=at['sample'], tail_cycles=at['tail_cycles'],
                                    callback_cycles=at['callbacks_cycles'], **parts[worst]))


def walk(path, *, include_residual_misses=False, tick_detail='owners'):
    receipt = json.loads((path/'run.json').read_bytes())
    meta, packed = read_run(path)
    route = meta['route_start']
    if route not in ('saved', 'flats'):
        raise ValueError('Wrong M2 route')
    validate(receipt, meta, route, True, tick_detail=tick_detail)
    source = owned_bytes(path, 'source_identity.json')
    if (hashlib.sha256(source).hexdigest() != receipt['source_identity_sha256']
            or json.loads(source)['tests/walking_performance.gd'] != receipt['test_sha256']):
        raise ValueError('Source inventory or harness mismatch')
    gate = analyze(meta, packed)
    if not gate['valid'] or gate['frame_targets']['eligible']:
        raise ValueError('Invalid diagnostic walk')
    ticks = account(meta, packed)['tick_work']
    rows, parts = steps(meta['tick_trace'])
    if (not ticks['body_timers'] or ticks['ticks'] != meta['physics_frames']
            or len(parts) != ticks['ticks'] or not ticks['fixed_60hz']):
        raise ValueError('Incomplete body trace')
    result = describe(rows, parts)
    if include_residual_misses:
        result['residual_misses'] = [
            dict(tick=row['tick'], **item) for row, item in zip(rows, parts, strict=True)
            if item['residual'] > BUDGET_US]
    fixed = ticks['fixed_60hz']
    joint = ticks['decision_sensitivity']['joint_allowance_us']['all']
    if (result['over_3ms']['step'] != fixed['all_steps']['over_3ms']
            or result['over_3ms']['residual'] != joint['impossible']
            or result['costs_us']['step']['max'] != fixed['longest_step_us']):
        raise ValueError('Totals disagree with frame accounting')
    worst = result['worst_residual']
    worst['frame'] = int(packed[worst['sample']][meta['columns'].index('frame')])
    resources = receipt['result']['resources']
    gpu = conditions(receipt, meta, gate['seconds']*1000)
    identity = dict(source=receipt['source_identity_sha256'], engine=receipt['engine_sha256'],
                    save=meta['save_sha256'], test=receipt['test_sha256'],
                    adapter=meta['presentation']['adapter'], refresh=meta['presentation']['refresh_hz'])
    result.update(receipt=receipt['utc'], identity=identity, route=route, start=meta['start'], conditions=gpu,
                  frames=len(packed), late61=gate['over_61fps_budget'], cadence=gate['cadence_ms'],
                  peak_private=resources['peak_private_commit_bytes'], peak_gpu=resources['peak_dedicated_gpu_bytes'])
    return result


def clocks(a, b):
    """Apply the walking lab's within-run ranges and between-run median limit."""
    if not a or not b or len(a) != 3 or len(b) != 3 or min(a[0], b[0]) <= 0:
        return False
    return (0 < a[0] <= a[1] <= a[2] and 0 < b[0] <= b[1] <= b[2] and
            max(a[2]/a[0], b[2]/b[0], a[1]/b[1], b[1]/a[1]) <= 1.10)


def walk_controls(paths):
    data = [walk(path) for path in paths]
    if ([item['route'] for item in data] != ['saved', 'flats', 'flats', 'saved']
            or len({item['receipt'] for item in data}) != 4):
        raise ValueError('Need four distinct controls in the registered route order')
    if any(item['identity'] != data[0]['identity'] for item in data):
        raise ValueError('Mismatched control source, build, save, GPU or display')
    checks = {}
    for route in ('saved', 'flats'):
        cases = [item for item in data if item['route'] == route]
        if cases[0]['start'] != cases[1]['start']:
            raise ValueError('Need two different controls at each route start')
        checks[route] = clocks(*(c['conditions'].get('MHz') for c in cases))
    return dict(clock_comparable=checks, controls=data)


def pair_table(heading, records, measures):
    lines = [heading, '|---|---:|---:|']
    for title, metric in measures:
        a, b = map(metric, records)
        lines.append(f'| {title} | {a} | {b} |')
    return '\n'.join(lines)


def quantiles(data):
    return ' / '.join(f'{data[key]:,}' for key in ('median', 'p95', 'p99', 'max'))


def residual_table(walks):
    keys = ('world_other', 'doors', 'combat', 'actors', 'player', 'unassigned', 'tail')
    lines = ['| Route and tick | Other world µs | Doors | Combat | Other actors | Player | Unassigned | After callbacks | Total µs |',
             '|---|---:|---:|---:|---:|---:|---:|---:|---:|']
    for route, record in zip(('Settlement', 'Apartments'), walks, strict=True):
        if len(record['residual_misses']) != record['over_3ms']['residual']:
            raise ValueError('Missing over-budget remainder')
        for item in record['residual_misses']:
            if item['residual'] <= BUDGET_US or sum(item[k] for k in keys) != item['residual']:
                raise ValueError('Bad residual accounting')
            values = [route+' '+str(item['tick']), *(str(item[k]) for k in keys), str(item['residual'])]
            lines.append('| '+' | '.join(values)+' |')
    return '\n'.join(lines)


def snapshot():
    """Reproduce the stopped round. Never pool its different walking inventories."""
    checks = ROOT/'reports/checks'
    runs = fixed([checks/key for key in FIXED])
    walks = [walk(checks/key, include_residual_misses=True) for key in WALKS]
    if (tuple(r['receipt'] for r in runs+walks) != FIXED+WALKS
            or any(r['mode'] != 'reference' or r['changes'] or r['route_units'] != 401
                   or r['contacts'] != 1406 or r['damage'] != 88.8
                   or not r['schedule'].startswith('97fc57b93c6b') for r in runs)):
        raise ValueError('Historical replay or receipt identity changed')
    if ([r['route'] for r in walks] != ['saved', 'flats']
            or [r['identity']['source'][:12] for r in walks] != ['ee0e3cd05520', '47cb0fb73a31']
            or [clocks(r['conditions']['MHz'], r['conditions']['MHz']) for r in walks] != [True, False]):
        raise ValueError('Historical route, source or clock finding changed')
    replay = pair_table('| Measure | A1 | A2 |', runs, (
        ('Mean host / dispatch µs', lambda r: f"{r['host_us']['mean']:,.2f} / {r['dispatch_us']['mean']:,.2f}"),
        ('Joint mean µs', lambda r: f"{r['joint_us']['mean']:,.2f}"),
        ('Joint median / p95 / p99 / max µs', lambda r: quantiles(r['joint_us'])),
        ('Joint over 3,000 µs', lambda r: r['joint_over_3ms']),
        ('Host thread cycles', lambda r: f"{r['host_cycles']:,}"),
        ('Dispatch thread cycles', lambda r: f"{r['dispatch_cycles']:,}"),
        ('Total thread cycles', lambda r: f"{r['total_cycles']:,}"),
        ('Aggregate coarse thread CPU ms', lambda r: f"{r['coarse_cpu_us']/1000:,.3f}"),
        ('Peak process private bytes', lambda r: f"{r['peak_private']:,}"),
    ))
    title = '| Measure | Settlement | Apartments |'
    costs = pair_table(title, walks, (
        ('Source inventory', lambda r: '`'+r['identity']['source'][:12]+'`'),
        ('GPU MHz min / median / max', lambda r: ' / '.join(f'{v:g}' for v in r['conditions']['MHz'])),
        ('Steps / authority updates', lambda r: f"{r['ticks']:,} / {r['authority']:,}"),
        ('Step mean µs', lambda r: f"{r['costs_us']['step']['mean']:,.2f}"),
        ('Step median / p95 / p99 / max µs', lambda r: quantiles(r['costs_us']['step'])),
        ('Host + bodies median / p95 / p99 / max µs', lambda r: quantiles(r['costs_us']['joint'])),
        ('Remainder median / p95 / p99 / max µs', lambda r: quantiles(r['costs_us']['residual'])),
        ('Steps over 3 ms', lambda r: f"{r['over_3ms']['step']:,}"),
        ('Host + bodies over 3 ms', lambda r: f"{r['over_3ms']['joint']:,}"),
        ('Remainders over 3 ms', lambda r: r['over_3ms']['residual']),
        ('Worst step margin µs', lambda r: f"{r['min_step_margin_us']:+,}"),
        ('Worst remaining host + bodies allowance µs', lambda r: f"{r['min_joint_allowance_us']:+,}"),
        ('Measured callbacks / closing roster sum', lambda r: f"{r['totals']['body_ticks']:,} / {r['totals']['residents']:,}"),
        ('Steps with different counts', lambda r: r['coverage']['partial_steps']),
        ('Of these, remainders over 3 ms', lambda r: r['coverage']['partial_residual_misses']),
        ('Route units / probes', lambda r: f"{r['totals']['route_units']:,} / {r['totals']['probes']:,}"),
        ('Rays / shapes / sweeps', lambda r: ' / '.join(f"{r['totals'][k]:,}" for k in ('rays', 'shapes', 'sweeps'))),
        ('Slide collision count sum', lambda r: f"{r['totals']['contact_count']:,}"),
        ('Callback / tail thread cycles', lambda r: f"{r['totals']['callbacks_cycles']:,} / {r['totals']['tail_cycles']:,}"),
        ('Coarse thread CPU ms for callbacks / tail', lambda r: f"{r['totals']['callbacks_cpu_us']/1000:,.3f} / {r['totals']['tail_cpu_us']/1000:,.3f}"),
        ('Private / dedicated GPU peak GiB', lambda r: f"{r['peak_private']/2**30:.3f} / {r['peak_gpu']/2**30:.3f}"),
        ('Diagnostic frames / late at 61', lambda r: f"{r['frames']:,} / {r['late61']:,}"),
    ))
    names = (('Host', 'host'), ('Resident callbacks', 'bodies'), ('Other actors', 'actors'),
             ('Player', 'player'), ('Other world code', 'world_other'), ('Doors', 'doors'),
             ('Combat', 'combat'), ('Unassigned callbacks', 'unassigned'),
             ('Opening and closing probes', 'boundary'), ('After callbacks', 'tail'))
    owners = pair_table('| Mean wall time per step µs | Settlement | Apartments |', walks,
                        ((label, lambda r, k=key: f"{r['costs_us'][k]['mean']:,.2f}") for label, key in names))
    return replay, costs, owners, residual_table(walks)


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('mode', choices=('fixed', 'walk', 'controls', 'report', 'check'))
    parser.add_argument('receipts', type=Path, nargs='*')
    args = parser.parse_args(argv)
    try:
        if args.mode in ('report', 'check'):
            if args.receipts:
                raise ValueError('Historical modes take no receipt arguments')
            tables = snapshot()
            if args.mode == 'report':
                print('\n\n'.join(tables))
            else:
                doc = (ROOT/'docs/RUNTIME_SIMULATION_STEP.md').read_text(encoding='utf-8')
                if any(doc.count(table) != 1 for table in tables):
                    raise ValueError('Tables differ from the stopped M2 round')
                print('Four M2 receipts verified. Comparison stopped. No timing qualification.')
            return 0
        if not args.receipts:
            raise ValueError('Need receipt directories')
        if args.mode == 'fixed':
            result = fixed(args.receipts)
            ok = not any(item['changes'] for item in result)
        elif args.mode == 'walk':
            result = [walk(path) for path in args.receipts]
            ok = all(clocks(item['conditions'].get('MHz'), item['conditions'].get('MHz')) for item in result)
        else:
            result = walk_controls(args.receipts)
            ok = all(result['clock_comparable'].values())
        print(json.dumps(result, indent=2))
        return 0 if ok else 2
    except (OSError, KeyError, TypeError, IndexError, ValueError, StopIteration, zlib.error) as error:
        print(f'Invalid M2 evidence: {error}', file=sys.stderr)
        return 1


if __name__ == '__main__':
    sys.exit(main())
