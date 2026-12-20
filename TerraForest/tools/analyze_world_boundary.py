# SPDX-License-Identifier: 0BSD
"""Reconcile stock engine intervals and world witnesses. Offline only."""
import argparse
import json
from statistics import median

import analyze_simulation_design as design
from analyze_fixed_simulation import ENGINE, require, validate_process
from analyze_m2_integration import deadlines
from analyze_shared_simulation import CATCH_UP, HASH, INTERVAL, PAIRS, contrast, files
from retained_artifacts import read_check_console

N, EMPTY, WIDTH = 96, 32, 27
STATIC_WORK = [7, 7, 8, 6, 3, 21, 3, 3, 4, 2, 3, 9]
PINS = {'engine', 'clock', 'actors', 'world', 'binaries', 'meter', 'fixture', 'runner',
        'tests/world_boundary.gd', 'tests/world_boundary_scene.gd', 'tests/world_collision_clock.gd',
        'tests/world_boundary_faults.gd', 'tools/run_world_boundary.py',
        'addons/structures/prefabs/doorway_model.tres'}
MARK = 'BOUNDARY_CHECK passed=true'
DATA = 'BOUNDARY_DATA '
PHASES = ('enter', 'before_host', 'host', 'to_models', 'models', 'through_last',
          'deferred', 'through_signal', 'inspect', 'seal')
WITNESSES = ('ticks', 'stores', 'changes', 'static_work', 'turns', 'rates',
             'motion', 'deltas', 'elapsed', 'work', 'digest', 'hooks', 'idle_hooks', 'workers')
SERIES = {'controls': ['reference']*2, 'deep': ['deep-reference']*2 + ['deep-owned']*2,
          'pairs': ['owned' if i in {b for _, b in PAIRS} else 'reference' for i in range(12)]}


def session(record, stamp, previous, mode):
    args, pin = record['command'], record['fixed_inputs']
    suffix = ['--lab-exclusive-runtime', '--lab-runtime-watch', '--world-boundary',
              '--crowd-steps', '--spacing-lab', '--spacing-clock-replay', '--separate-lanes']
    if mode.startswith('deep-'):
        suffix.append('--boundary-deep')
    if mode.endswith('owned'):
        suffix.append('--tf-owned-step')
    require(record['utc'] == stamp and record['previous'] == previous and record['mode'] == mode
            and record['scope'] == 'world_boundary' and record['required_text'] == MARK
            and pin['engine'] == ENGINE and set(pin) == PINS and all(HASH.fullmatch(x) for x in pin.values())
            and args[1] == '--path' and args[3] == '--log-file'
            and args[5:14] == ['--headless', '--max-fps', '60', '--fixed-fps', '60', '--script',
                               'res://tests/world_boundary.gd', '--', '--temporary']
            and [part.split('=')[0] for part in args[14:17]] == [
                '--world-slot', '--derived-cache', '--check-evidence-dir']
            and args[17:] == suffix, 'Wrong launch, input set or comparison order')
    return validate_process(record)


def rows(data, width, count):
    require(len(data) == width*count and all(type(x) is int for x in data), 'Incomplete integer trace')
    return list(zip(*[iter(data)]*width, strict=True))


def expected_changes():
    """Independent model of the six selected identities, never raw RIDs."""
    identities = (9000000001, 22, 33)
    revisions = [2, 2]
    generation = [0]*6
    events = []
    # (step, phase, batch, changed membership, placement edit). An edit
    # affects the batch revision even when its old proxy was already gone.
    def record(step, phase, batch, flips, edit=False):
        revisions[batch] += int(edit)
        for i, identity in enumerate(identities):
            slot = batch*3+i
            generation[slot] += int(i in flips)
            if step == 0 or edit or i in flips:
                g = generation[slot]
                events.append((step, phase, batch, identity, revisions[batch], g, g % 2))
    for step in (0, 1, 2):
        for batch in (0, 1):
            record(step, 3 if step else 0, batch, [step-1])
    record(9, 2, 0, [0], True)
    record(9, 3, 0, [0])
    record(15, 2, 0, [0], True)
    record(15, 3, 0, [2])
    record(16, 2, 0, [], True)
    record(16, 3, 0, [0, 2])
    record(26, 3, 0, [0, 2])
    record(40, 1, 0, [1], True)
    record(40, 2, 0, [], True)
    record(40, 3, 0, [1])
    record(53, 3, 0, [0, 2])
    for step in (63, 70):
        record(step, 3, 1, [0, 2])
    return events


def collision_log(stamp):
    """Match a completed standalone check against the same change oracle."""
    folder, m = files(stamp)
    args, result = m['command'], m['result']
    # A functional PASS can coincide with another engine in the runtime slot.
    slot = result.get('runtime_slot', {})
    require(slot.get('qualified') and slot.get('exclusive') and slot.get('periodic_sampling')
            and slot.get('samples', 0) >= 2 and slot.get('other_jobs') == [] and slot.get('errors') == []
            and not slot.get('truncated'), 'Unqualified standalone collision check')
    require(m['utc'] == stamp and m['headless'] and not m['persistent'] and not m['packaged']
            and result['passed'] and result['private_desktop'] and not result['isolated_render']
            and result['exit_code'] == 0 and not result['diagnostics']
            and '--temporary' in args and '--headless' in args and args.count('--script') == 1
            and args[args.index('--script')+1] == 'res://tests/world_collision_clock.gd'
            and [arg for arg in args if arg.endswith('.gd')] == ['res://tests/world_collision_clock.gd'],
            'Wrong standalone collision check')
    lines = read_check_console(folder).decode('utf-8').splitlines()
    require(lines.count('COLLISION_CLOCK passed=true steps=96 reads=636') == 1, 'Incomplete collision check')
    line, = [v for v in lines if v.startswith('COLLISION_RECORDS ')]
    operations, changes = line.removeprefix('COLLISION_RECORDS ').split('] ')
    require(json.loads(operations+']') == STATIC_WORK and rows(json.loads(changes), 7, 38) == expected_changes(),
            'Unexpected collision selection or lifetime')
    return dict(id=stamp, ticks=N, changes=38, reads=636)


def validate_data(data, mode, *, active_reader=False, static_work=STATIC_WORK):
    owned, deep = mode.endswith('owned'), mode.startswith('deep-')
    expected = 1 if owned else 2
    require(data['owned'] is owned and data['deep'] is deep and data['hz'] == INTERVAL and data['workers'] > 0
            and data['duplicate_domains'] == data['duplicate_authority'] == expected
            and (owned or not active_reader) and data['idle_hooks'] == [0, 0]
            and data['hooks'] == [int(active_reader)]*2, 'Wrong clock ownership or empty hooks')
    if owned:
        require(len(data['lifetime']) == 7 and data['lifetime'][:6] == [2, 1, 3, 3, 9, 9]
                and 0 < data['lifetime'][6] <= 3, 'Unread, stale or canceled result')
    require(data['work'] == [96, 35, 93, 518, 37, 0, 636]
            and data['static_work'] == static_work
            and rows(data['changes'], 7, 38) == expected_changes(), 'Work, membership or revision changed')
    require(len(data['ticks']) == N and len(data['stores']) == 6 and len(data['motion']) == 6
            and all(.01 < d < 64 for d in data['motion']) and data['deep_reads'] == (192 if deep else 0)
            and (HASH.fullmatch(data['snapshot_hash']) if deep else data['snapshot_hash'] == '')
            and all(HASH.fullmatch(s) for s in [*data['ticks'], *data['stores'], data['digest']]),
            'Missing state, snapshot or inactive domain')
    require(data['rates'] == [60]*19 + [120]*48 + [60]*(29+EMPTY), 'Changed rate schedule')
    # The release on tick 67 changes the requested rate immediately. The
    # already scheduled catch-up tick 68 still uses the previous draw's dt.
    require(data['deltas'] == [2]*19 + [1]*49 + [2]*28 and abs(data['elapsed']-143/120) < 1e-10,
            'Delivered delta differs from the draw schedule')
    elapsed = previous = checks = units = 0
    for tick, (authority, order, calls, moves, route) in enumerate(rows(data['turns'], 5, N), 1):
        elapsed += data['deltas'][tick-1]
        require(authority == elapsed//4 and order == (12345 if authority > previous else 1345)
                and moves == tick - min(3, max(0, tick-39)) and checks <= calls and units <= route,
                f'Changed event order or work at {tick}')
        previous, checks, units = authority, calls, route
    require([previous, moves, checks, units] == data['work'][1:5], 'Final counters differ')
    for key in ('memory_open', 'memory_closed', 'memory'):
        current, peak, private, faults = data[key]
        require(0 < current <= peak and private > 0 and faults >= 0, 'Invalid process memory')
    require(all(0 < n <= data['engine_peak'] for n in (data['static_open'], data['static_closed'])), 'Engine memory')
    trace = rows(data['samples'], WIDTH, N+EMPTY)
    for i, row in enumerate(trace):
        tick = i+1
        require(row[2] == int(tick in CATCH_UP) and 0 < row[3] <= row[4] and row[13] > row[3]
                and all(a <= b for a, b in zip(row[3:13], row[4:14])), f'Unordered markers at {tick}')
        if i == N:
            require(row[3] >= trace[i-1][13] and row[0] > trace[i-1][0] and row[1] > trace[i-1][1],
                    'Empty host overlaps the scene')
        elif i:
            prev = trace[i-1]
            require(row[0] == prev[0]+1 and row[1] == prev[1]+1-prev[2]
                    and (row[3] == prev[13] if prev[2] else row[3] >= prev[13]),
                    f'Gap, overlap or skipped turn at {tick}')
        require(0 < row[14] <= row[16] and row[17] >= 0 and row[16]+row[17] <= row[22]
                and 0 <= row[15] <= row[24] and min(row[20:]) >= 0 and row[6] > row[5]
                and ((row[8] > row[7]) if i < N else len(set(row[6:11])) == 1),
                f'Invalid host, model or CPU counters at {tick}')
    return trace


def compare(a, b):
    require(a['hooks'] == b['hooks'], 'Different hooks')
    compare_world(a, b)


def compare_world(a, b):
    """Compare gameplay after each run's live listener count has been checked."""
    for key in WITNESSES:
        if key == 'hooks':
            continue
        if a[key] != b[key]:
            if key == 'ticks':
                changed = next(i+1 for i, (x, y) in enumerate(zip(a[key], b[key], strict=True)) if x != y)
                raise ValueError(f'First changed world state at tick {changed}')
            raise ValueError('Different '+key)
    if a['deep'] and b['deep']:
        require(a['snapshot_hash'] == b['snapshot_hash'], 'Different deep state')


def summary(trace):
    # All wall units are 100 ns from the same clock. CPU and workers are
    # overlapping views. Never add either to the enclosing elapsed time.
    totals = {name: sum(row[i+1]-row[i] for row in trace) for i, name in enumerate(PHASES, 3)}
    charged = [row[13]-row[3] for row in trace]
    signals = [row[11]-row[3] for row in trace]
    require(sum(charged) == sum(totals.values()), 'Uncharged interval')
    costs = {name: sum(row[i] for row in trace) for i, name in (
        (14, 'host_cycles'), (15, 'host_switches'), (16, 'cycles_to_signal'),
        (17, 'inspect_cycles'), (18, 'net_bytes'), (19, 'net_objects'),
        (22, 'main_cycles'), (23, 'main_cpu'), (24, 'switches'),
        (25, 'pool_cycles'), (26, 'pool_cpu'))}
    costs.update(positive_bytes=sum(max(0, r[18]) for r in trace),
                 positive_objects=sum(max(0, r[19]) for r in trace),
                 migrations=sum(r[20] != r[21] for r in trace))
    return dict(**totals, **costs, total=sum(charged), signal_total=sum(signals),
                through_signal_deadline=deadlines(enumerate(signals, 1)), deadline=deadlines(enumerate(charged, 1)),
                # Includes all measurement work except the host bracket.
                outside_host=deadlines((i, wall-(r[6]-r[5])) for i, (wall, r) in
                                       enumerate(zip(charged, trace, strict=True), 1)),
                misses=[i for i, v in enumerate(charged, 1) if v > design.LIMIT],
                catch_up=sum(r[2] for r in trace), first=charged[0], steady=sum(charged[1:]))


def series(last, kind):
    _, end = files(last)
    ids = end['previous'] + [last]
    require(len(ids) == len(SERIES[kind]) and ids == sorted(set(ids)), 'Missing or repeated runs')
    runs = []
    for i, (stamp, mode) in enumerate(zip(ids, SERIES[kind], strict=True)):
        folder, record = files(stamp)
        pin = session(record, stamp, ids[:i], mode)
        lines = read_check_console(folder).decode('utf-8').splitlines()
        require(lines.count(MARK) == 1, 'Missing completion marker')
        payload, = [line[len(DATA):] for line in lines if line.startswith(DATA)]
        d = json.loads(payload)
        trace = validate_data(d, mode)
        if i:
            require(pin == runs[0]['pin'], 'Different inputs within a series')
            compare(runs[0]['data'], d)
        resources = record['result']['resources']
        runs.append(dict(id=stamp, mode=mode, pin=pin, sources=record['fixed_inputs'], data=d,
                         scene=summary(trace[:N]), empty=summary(trace[N:]),
                         peak_private=resources['peak_private_commit_bytes'],
                         peak_rss=resources['peak_working_set_bytes']))
    return runs


def reconcile(controls, pairs, deep):
    require(pairs[0]['pin'] == deep[0]['pin'], 'Deep inspection used a different build')
    for k in PINS - {'world', 'clock'}:
        require(pairs[0]['sources'][k] == controls[0]['sources'][k], 'Changed control input '+k)
    compare(controls[0]['data'], pairs[0]['data'])
    compare(deep[0]['data'], pairs[0]['data'])
    result = {}
    for case, n in [('scene', N), ('empty', EMPTY)]:
        costs = [r[case] for r in pairs]
        comparison = {key: contrast([r[key] for r in costs], n) for key in
                      ('host_cycles', 'host', 'total', 'signal_total', 'main_cycles', 'pool_cycles',
                       'main_cpu', 'pool_cpu', 'net_bytes', 'net_objects', 'positive_bytes', 'positive_objects')}
        for mode in ('reference', 'owned'):
            selected = [costs[i] for i, name in enumerate(SERIES['pairs']) if name == mode and i >= 2]
            comparison[mode] = dict(
                intervals=n*len(selected), misses=sum(len(r['misses']) for r in selected),
                peak=max(r['deadline']['peak'] for r in selected),
                signal_peak=max(r['through_signal_deadline']['peak'] for r in selected),
                outside_peak=max(r['outside_host']['peak'] for r in selected),
                median_p95=median(r['deadline']['p95'] for r in selected),
                first=median(r['first'] for r in selected),
                steady=median(r['steady'] for r in selected)/(n-1),
                phases={k: sum(row[k] for row in selected)/(len(selected)*n) for k in PHASES})
        result[case] = comparison
    return result


def survey():
    """Keep the original whole intervals. Reconcile nested counts by identity."""
    residuals = []
    severe = []
    walks = design.walks()
    for name, place in zip(design.SURVEY, design.ROUTE_NAMES, strict=True):
        events = design.survey_run(design.CHECKS/name)['events']
        for row, event in zip(walks['Survey '+place], events, strict=True):
            require(str(event['tick']) == row.key, 'Survey step shifted')
            actors = sum(row.parts[:7])
            models, scene, servers = row.parts[7:]
            probes = row.boundary
            snapshot = event['stats_probe_us']*design.SCALE
            other = row.whole - actors - row.tail
            require(models + row.other + probes == other and 0 <= snapshot <= probes
                    and scene + servers == row.tail, 'Overlapping survey intervals')
            if other > design.LIMIT:
                residuals.append(dict(route=place, tick=row.key, whole=row.whole, actors=actors, models=models,
                                      probes=probes, snapshot=snapshot, surrounding=row.other, other=other,
                                      scene=scene, servers=servers, builds=event['body_builds'],
                                      evictions=event['body_evictions'], queries=event['selection_queries']))
            if row.tail > design.LIMIT:
                severe.append([place, row.key, scene, servers, row.tail])
    require(len(residuals) == 5 and any(k == '2360' and t == 30140 for _, k, _, t, _ in severe),
            'Missing historical constraint')
    return dict(residuals=residuals, completion_over=severe)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--survey', action='store_true')
    parser.add_argument('--collision', nargs='+', help='Standalone world_collision_clock receipt IDs')
    parser.add_argument('--controls', help='Last unchanged receipt ID')
    parser.add_argument('--pairs', help='Last alternating receipt ID')
    parser.add_argument('--deep', help='Last separate snapshot receipt ID')
    parser.add_argument('--details', action='store_true', help='Include all per-process summaries')
    args = parser.parse_args()
    if not (args.survey or args.controls or args.collision):
        parser.error('Choose --survey, --collision or --controls.')
    if bool(args.pairs) != bool(args.deep) or args.pairs and not args.controls:
        parser.error('Comparison needs --controls, --pairs and --deep together.')
    result = survey() if args.survey else {}
    if args.collision:
        result['collision'] = [collision_log(stamp) for stamp in args.collision]
    if args.controls or args.survey:
        result['time_unit'] = '100 ns. Positive savings favour the guarded host.'
    if args.controls:
        controls = series(args.controls, 'controls')
        result['controls'] = [r['scene']['deadline'] for r in controls]
        if args.pairs:
            pairs, deep = series(args.pairs, 'pairs'), series(args.deep, 'deep')
            result.update(reconcile(controls, pairs, deep))
            result['deep'] = [r['scene']['deadline'] for r in deep]
            if args.details:
                result['runs'] = [{k: v for k, v in r.items() if k not in ('data', 'sources')}
                                  for r in controls+pairs+deep]
    print(json.dumps(result, indent=2))


if __name__ == '__main__':
    main()
