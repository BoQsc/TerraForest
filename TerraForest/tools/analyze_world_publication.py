# SPDX-License-Identifier: 0BSD
"""Offline reconciliation of world admission, collision batches and engine completion."""
import argparse
import json

import analyze_world_boundary as b
from analyze_fixed_simulation import require, validate_process
from retained_artifacts import read_check_console

BASE = b.PINS | {'tests/world_publication.gd', 'tools/run_world_publication.py',
                 'addons/structures/structures_world.gd', 'addons/structures/structures.gdextension'}
TRIAL = BASE | {'tools/build_native.py', 'tools/build_world_publication.py', '.godot/extension_list.cfg',
                '.build/world_publication/owner.json', '.build/world_publication/structures.gdextension',
                '.build/world_publication/structures.dll', 'native', 'selected'}
CHANGED = {'clock', 'tests/world_publication.gd', 'tools/run_world_publication.py',
           'addons/structures/structures_world.gd'}
# Queries, node visits, created and removed bodies, new and reused shapes.
EVENTS = {1: (135, 141, 14, 0, 22, 30), 11: (135, 141, 51, 0, 4, 189),
          26: (1, 2, 1, 1, 0, 4), 27: (1, 2, 1, 1, 0, 4),
          44: (135, 135, 33, 65, 17, 51), 57: (1, 1, 0, 1, 0, 0),
          58: (1, 1, 1, 0, 0, 2), 70: (135, 135, 33, 33, 17, 51),
          71: (135, 135, 33, 33, 17, 51), 92: (135, 135, 0, 33, 0, 0)}
WORK = [sum(col) for col in zip(*EVENTS.values(), strict=True)]


def session(m, stamp, previous, load, mode, original):
    args, pin = m['command'], m['fixed_inputs']
    suffix = ['--lab-exclusive-runtime', '--lab-runtime-watch', '--world-boundary',
              '--crowd-steps', '--spacing-lab', '--spacing-clock-replay', '--separate-lanes', '--publication-check']
    if load == 'pressure':
        suffix.append('--publication-load')
    if mode.startswith('deep-'):
        suffix.append('--boundary-deep')
    if mode.endswith('owned'):
        suffix.extend(['--tf-owned-step', '--tf-world-turn'])
    require(load in ('small', 'pressure') and mode in b.SERIES['deep'] + b.SERIES['pairs']
            and (not original or mode == 'reference') and m['scope'] == 'world_publication'
            and m['utc'] == stamp and m['previous'] == previous and m['mode'] == load+':'+mode
            and m['required_text'] == b.MARK and pin['engine'] == b.ENGINE
            and set(pin) == (BASE if original else TRIAL) and all(b.HASH.fullmatch(x) for x in pin.values())
            and (original or pin['selected'] != pin['.godot/extension_list.cfg'])
            and args[1] == '--path' and args[3] == '--log-file'
            and args[5:14] == ['--headless', '--max-fps', '60', '--fixed-fps', '60', '--script',
                               'res://tests/world_publication.gd', '--', '--temporary']
            and [part.split('=')[0] for part in args[14:17]] == [
                '--world-slot', '--derived-cache', '--check-evidence-dir']
            and args[17:] == suffix, 'Different experiment, inputs or command')
    return validate_process(m)


def model_work(data, load, original, *, events=EVENTS):
    if load == 'small':
        require('publication' not in data, 'Unexpected model group')
        return
    p = data['publication']
    work = [sum(col) for col in zip(*events.values(), strict=True)]
    elapsed, cycles, pool, allocated, groups, identities = b.rows(p['setup'], 6, 1)[0]
    require(min(elapsed, cycles, allocated) > 0 and pool >= 0 and groups == 135 and identities == 98
            and p['commands'] == len(EVENTS) and p['changes'] == 266 and b.HASH.fullmatch(p['digest'])
            and p['work'] == work and p['inspected'] == 98*(b.N if data['deep'] else len(EVENTS)),
            'Incomplete model setup, edits, builds or inspections')
    if original:
        require(not data['owned'] and not data['deep'] and 'drivers' not in p and 'recovery' not in p,
                'Trial substituted for original')
    else:
        require(p.get('drivers') == ([135, 1] if data['owned'] else [0, 135]) and p.get('recovery') == [135, 1],
                'Wrong callback count or teardown')
    if data['deep']:
        require(b.HASH.fullmatch(p['audit']) and b.rows(p['bursts'], 6, len(EVENTS)) == list(events.values()),
                'Changed selection, publication step or shape reuse')
    else:
        require(p['audit'] == '' and 'bursts' not in p, 'Mixed timing and inspection')


def compare(a, d):
    b.compare(a, d)
    if 'publication' in a:
        left, right = a['publication'], d['publication']
        require(left['digest'] == right['digest'], 'Changed body lifetime or revision')
        if a['deep'] and d['deep']:
            require(left['audit'] == right['audit'], 'Changed per-batch work')


def costs(trace):
    full = b.summary(trace)
    # Adjacent marks only. The interval after the deferred marker includes
    # both servers, scheduling, waits, other scene work and handoff.
    limit = b.design.LIMIT
    rest = []
    late = []
    draws = {}
    busy = 0
    for tick, row in enumerate(trace, 1):
        turn = row[6]-row[5]
        group = row[8]-row[7]
        end = row[11]-row[10]
        wall = row[13]-row[3]
        other = row[11]-row[3]-turn-group
        rest.append((tick, other))
        if tick in EVENTS:
            busy += group
        draws[row[1]] = draws.get(row[1], 0) + group
        if wall > limit:
            parts = {k: row[i+1]-row[i] for i, k in enumerate(b.PHASES, 3)}
            require(sum(parts.values()) == wall, 'Uncharged late interval')
            late.append(dict(tick=tick, draw=row[1], following=row[2], total=wall, host=turn, models=group,
                             deferred_to_signal=end, other_to_signal=other, measured_after=row[13]-row[11],
                             phases=parts, host_cycles=row[14], host_switches=row[15], switches=row[24],
                             moved_cpu=row[20] != row[21], main=row[22], pool=row[25]))
    full.update(events=busy, unchanged=full['models']-busy, draw_peak=max(draws.values()),
                deferred_to_signal=b.deadlines((i, r[11]-r[10]) for i, r in enumerate(trace, 1)),
                other_to_signal=b.deadlines(rest), late=late)
    return full


def series(last, kind, load):
    _, end = b.files(last)
    ids = end['previous'] + [last]
    require(len(ids) == len(b.SERIES[kind]) and ids == sorted(set(ids)), 'Missing or repeated runs')
    runs = []
    for i, (stamp, mode) in enumerate(zip(ids, b.SERIES[kind], strict=True)):
        folder, record = b.files(stamp)
        original = kind == 'controls'
        pin = session(record, stamp, ids[:i], load, mode, original)
        lines = read_check_console(folder).decode('utf-8').splitlines()
        require(lines.count(b.MARK) == 1, 'Missing completion marker')
        payload, = [line[len(b.DATA):] for line in lines if line.startswith(b.DATA)]
        data = json.loads(payload)
        trace = b.validate_data(data, mode)
        model_work(data, load, original)
        if i:
            require(pin == runs[0]['pin'], 'Changed inputs within a series')
            compare(runs[0]['data'], data)
        resources = record['result']['resources']
        runs.append(dict(id=stamp, mode=mode, pin=pin, sources=record['fixed_inputs'], data=data,
                         scene=costs(trace[:b.N]), empty=costs(trace[b.N:]),
                         setup=data.get('publication', {}).get('setup', []),
                         memory={k: data[k] for k in ('static_open', 'static_closed', 'engine_peak',
                                                      'memory_open', 'memory_closed', 'memory')},
                         peak_private=resources['peak_private_commit_bytes'],
                         peak_rss=resources['peak_working_set_bytes']))
    return runs


def reconcile(controls, pairs, deep):
    require(all(controls[0]['sources'][k] == pairs[0]['sources'][k] for k in BASE-CHANGED),
            'Changed a fixed input since the original controls')
    compare(controls[0]['data'], pairs[0]['data'])
    compare(deep[0]['data'], pairs[0]['data'])
    report = b.reconcile(controls, pairs, deep)
    for name, n in [('scene', b.N), ('empty', b.EMPTY)]:
        for key in ('through_signal', 'switches', 'migrations', 'deferred', 'inspect'):
            report[name][key] = b.contrast([r[name][key] for r in pairs], n)
    if pairs[0]['setup']:
        for key, n in [('models', b.N), ('events', len(EVENTS)), ('unchanged', b.N-len(EVENTS))]:
            report['scene'][key] = b.contrast([r['scene'][key] for r in pairs], n)
        report['setup'] = {name: b.contrast([r['setup'][i] for r in pairs], 1)
                           for i, name in enumerate(('elapsed', 'main_cycles', 'pool_cycles', 'static_bytes'))}
    for key in ('peak_private', 'peak_rss'):
        report[key] = b.contrast([r[key] for r in pairs], 1)
    return report


def paired_costs(runs, mode):
    """Charge the full step, and locate crossings without discounting the observer."""
    subset = [r for r in runs[2:] if r['mode'] == mode]
    require(len(subset) == len(b.PAIRS), 'Missing paired processes')
    scene = [r['scene'] for r in subset]
    late = [row for s in scene for row in s['late']]
    before = sum(s['through_signal_deadline']['over'] for s in scene)
    require(before == sum(v['total']-v['measured_after'] > b.design.LIMIT for v in late),
            'Missing miss before inspection')
    return dict(steps=sum(s['deadline']['count'] for s in scene),
                peak=max(s['deadline']['peak'] for s in scene), late=len(late),
                late_at_signal=before, crossed_during_measurement=len(late)-before,
                outside_host_and_models_at_signal=sum(s['other_to_signal']['over'] for s in scene),
                deferred_to_signal_alone=sum(s['deferred_to_signal']['over'] for s in scene),
                empty_late=sum(len(r['empty']['late']) for r in subset))


def analyze(ids, details=False):
    """IDs in order: original controls, deep controls, paired timing. Each is the last in its series."""
    result = {'wall_units': '100 ns', 'scored': False}
    prior = None
    for load in ('small', 'pressure'):
        controls, deep, pairs = [series(last, kind, load) for last, kind in
                                  zip(ids[load], ('controls', 'deep', 'pairs'), strict=True)]
        if prior:
            for a, d in zip(prior, (controls, deep, pairs), strict=True):
                require(a[0]['pin'] == d[0]['pin'], 'Different builds across workloads')
                b.compare(a[0]['data'], d[0]['data'])
        prior = (controls, deep, pairs)
        report = reconcile(controls, pairs, deep)
        # Keep every overrun attributable to its own role. Never subtract
        # measurement from a charged step or move work between processes.
        report['late'] = [dict(kind=kind, id=run['id'], mode=run['mode'], case=case, **row)
                          for kind, group in zip(('controls', 'deep', 'pairs'), prior, strict=True)
                          for run in group for case in ('scene', 'empty') for row in run[case]['late']]
        if details:
            report['runs'] = [{k: v for k, v in run.items() if k not in ('data', 'sources')}
                              for group in prior for run in group]
        report['paired'] = {mode: paired_costs(pairs, mode) for mode in ('reference', 'owned')}
        result[load] = report
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ('small', 'pressure'):
        parser.add_argument('--'+name, nargs=3, required=True, metavar=('ORIGINAL', 'DEEP', 'PAIRS'),
                            help='Final receipt ID for each of the three series')
    parser.add_argument('--details', action='store_true', help='Include all per-process summaries')
    args = parser.parse_args()
    report = analyze(vars(args), args.details)
    if not args.details:
        for name in ('small', 'pressure'):
            row = report[name]
            metrics = {'empty_host_cycles': row['empty']['host_cycles']}
            if name == 'pressure':
                metrics['models'] = row['scene']['models']
            report[name] = dict(paired=row['paired'], **metrics)
    print(json.dumps(report, indent=2))


if __name__ == '__main__':
    main()
