# SPDX-License-Identifier: 0BSD
"""Read one protected M2.4 component series. Never launch Godot or qualify M2."""
import argparse
import hashlib
import json
from pathlib import Path
import re

from retained_artifacts import read_check_console

BASE = Path(__file__).resolve().parents[1] / 'reports/checks'
QUIET = '16edbccd-dee9-4ec4-ace5-2f0b5f2a8975'


def require(valid, label):
    if not valid:
        raise ValueError(label)


def payload(console, name):
    lines = [line[len(name):] for line in console.splitlines() if line.startswith(name)]
    require(len(lines) == 1, 'Expected one ' + name)
    return json.loads(lines[0])


def validate_delivery(c, processors):
    main, extra = c['main'], c['extra']
    require(main['prepared'] == 1 and main['fallback'] == 0 and main['shapes'] == 45
            and main['points'] == c['sample']['geometry']['points'] and main['bound'] == 2
            and main['queries'] == 60 and main['templates'] == 1
            and extra['prepared'] == 2 and extra['fallback'] == 2 and extra['withdrawn'] == 1
            and extra['full'] == extra['stale'] == 1 and extra['bound'] == 6 and extra['high'] == 2
            and extra['queries'] == 105 and extra['shapes'] == 90
            and main['held'] == extra['held'] == main['outstanding'] == extra['outstanding'] == 0,
            'Incomplete ownership')
    milestones = [(2, 2, 0, 0, 0, 0), (3, 2, 1, 1, 0, 0), (4, 2, 2, 1, 1, 1)]
    for work, expected in zip(c['costs'], milestones, strict=True):
        report = work['delivery']
        require(tuple(report[k] for k in ('requests', 'prepared', 'fallback', 'stale', 'full', 'withdrawn'))
                == expected, 'Unexpected fallback order')
    owner_only = any('physics_owner' in row for row in (main, extra))
    for owner in (main, extra):
        # Only the earlier diagnostics ran physics queries in a worker group.
        if owner_only:
            require(owner.get('physics_owner') is True and owner.get('rejected_threads') == 0
                    and owner.get('fitted_bodies') == 15 * owner['prepared']
                    and owner['joins'] == owner['prepared'], 'Invalid physics ownership')
        else:
            require(owner['joins'] == 1 + 2 * owner['prepared'], 'Missing diagnostic joins')
        # The earlier full-pool series has no width field.
        if owner_only or 'lanes' in main or 'lanes' in extra:
            width = max(1, min(3, processors // 4))
            require(owner.get('lanes') == width and 0 < owner['peak'] <= width
                    and (owner_only or owner.get('in_flight') == 0)
                    and owner['wrong_source'] == owner['rejected'] == 0,
                    'Invalid concurrency or recipe')
        require(owner['allocated'] == owner['bound'] * 45 and owner['held'] == 0
                and owner['hand_nodes'] == owner['prepared'] * 32, 'Wrong resource counts')


def read(stamp, previous, mode):
    require(re.fullmatch(r'\d{8}T\d{12}Z', stamp), 'Expected a check ID')
    folder = BASE / stamp
    run = json.loads((folder / 'run.json').read_bytes())
    result, command, pin = run['result'], run['command'], run['fixed_inputs']
    require(run['utc'] == stamp and run['previous'] == previous and run['mode'] == mode
            and run['scope'] == 'resident_collision_readiness' and run['verified_after']
            and result['passed'] and result['private_desktop'] and result['runtime_slot']['qualified']
            and not result['diagnostics'] and result['exit_code'] == 0, 'Unqualified process ' + stamp)
    observer = result['process_observer']
    require(observer['passed'] and len(observer['rows']) >= 2 and
            all(r[1:3] == [1, QUIET] for r in observer['rows']), 'Different power conditions')
    require(command[5:10] == ['--headless', '--fixed-fps', '60', '--script',
                              'res://tests/resident_collision_readiness.gd'] and
            command[-3:] == ['--resident-lifetime', '--tf-world-residents',
                             '--tf-collision-readiness' if mode == 'B' else '--reference-collision'],
            'Wrong test or switch')
    require(result['launch_inputs']['sha256'] ==
            hashlib.sha256(json.dumps(pin, sort_keys=True).encode()).hexdigest()
            and run['engine_sha256'] == pin['engine']
            and run['test_sha256'] == pin['resident']['tests/resident_collision_readiness.gd'],
            'Changed input hashes')
    console = read_check_console(folder).decode('utf-8-sig')
    a = payload(console, 'RESIDENT_RESULT ')
    c = payload(console, 'COLLISION_RESULT ')
    require('COLLISION_READY passed=true' in console and a['managed'] and c['prepared'] == (mode == 'B')
            and len(a['states']) == 160 and len(a['costs']) == 161 and a['qpc'] > 0
            and all(len(row) == 4 for row in a['states']) and a['instances'] == 40
            and len(a['restore']['states']) == 12 and a['contacts'] > 0 and a['slides'] > 0
            and a['events'] == [['death', 112, False, False, 59], ['available', 130, False],
                                ['available', 133, True]]
            and c['sample']['geometry']['bodies'] == 15
            and c['sample']['geometry']['shapes'] == 45 and c['sample']['geometry']['constraints'] == 14
            and [case['name'] for case in c['pressure']] == ['both', 'changed', 'full']
            and [len(case['geometry']) for case in c['pressure']] == [2, 1, 1]
            and all(len(case['states']) == 11 for case in c['pressure'])
            and c['events'] == [[i, False, False, 59] for i in range(5)]
            and len(a['restore']['steps']) == a['restore']['published'] + 13
            and len(c['costs']) == 3 and all(len(r['steps']) == 12 for r in c['costs'])
            and len(c['startup']) == len(c['drain']) == 2, 'Incomplete workload')
    if mode == 'B':
        validate_delivery(c, pin['logical'])
    else:
        require(not c['main'] and not c['extra'], 'Control used the candidate')
    # Only the runner's private storage identity and implementation switch vary.
    token = re.fullmatch(r'--world-slot=check_([0-9a-f]{32})', command[12])
    require(token and command[10:12] == ['--','--temporary'] and
            command[13] == '--derived-cache=user://resident_collision_readiness_'+token[1] and
            command[14] == '--check-evidence-dir='+str(folder) and
            command[4] == str(folder / 'engine.log'), 'Unexpected temporary slot')
    return (pin, command[:4] + command[5:12] + command[15:-1]), (a, c)


def mismatches(left, right):
    """Report each differing sample, including pre-existing control variability."""
    return [i for i, (a, b) in enumerate(zip(left, right, strict=True)) if a != b]


def compare(ref, other):
    a, c = ref
    b, d = other
    changes = {}
    for key in ('events', 'contacts', 'slides', 'instances', 'ownership'):
        if a[key] != b[key]:
            changes[key] = True
    for i, key in enumerate(('lead', 'other', 'solved', 'ordered_contacts')):
        changes[key] = mismatches([r[i] for r in a['states']], [r[i] for r in b['states']])
    changes['live_geometry'] = c['sample']['geometry'] != d['sample']['geometry']
    changes['pressure_events'] = c['events'] != d['events']
    changes['pressure_owner'] = any(c['owner'][k] != d['owner'][k] for k in c['owner'] if k != 'last')
    for x, y in zip(c['pressure'], d['pressure'], strict=True):
        changes[x['name']+'_geometry'] = x['geometry'] != y['geometry']
        changes[x['name']+'_states'] = mismatches(x['states'], y['states'])
    p, q = a['restore'], b['restore']
    for k in ('identity', 'save', 'handoff', 'published', 'pending'):
        changes['restore_'+k] = p[k] != q[k]
    for i, key in enumerate(('restore_solved', 'restore_contacts')):
        changes[key] = mismatches([r[i] for r in p['states']], [r[i] for r in q['states']])
    return {k:v for k,v in changes.items() if v}


def totals(rows, hz):
    require(rows and all(len(r) in (5,8) and min(r[:5]) >= 0 for r in rows), 'Invalid counter')
    ns = 1_000_000_000 / hz
    aggregate = [sum(col) for col in zip(*rows, strict=True)]
    return dict(count=len(rows), elapsed_ns=round(aggregate[0]*ns),
                maximum_ns=round(max(row[0] for row in rows)*ns),
                over_3_ms=sum(row[0]*1000 > hz*3 for row in rows),
                main_cycles=aggregate[1], main_cpu_100ns=aggregate[2],
                pool_cycles=aggregate[3], pool_cpu_100ns=aggregate[4],
                net_nodes_bytes_objects=aggregate[5:] or None)


def summarize(sample):
    live, c = sample
    hz = live['qpc']
    costs = live['costs']
    steps = dict(live=costs, admission=costs[:1], first=costs[112:113], release=costs[-1:],
                 restore=live['restore']['steps'], startup=c['startup'][:1], close=c['drain'][:1])
    steps['pressure_startup'] = c['startup'][1:]
    steps['pressure_close'] = c['drain'][1:]
    for case, work in zip(c['pressure'], c['costs'], strict=True):
        steps[case['name']] = work['steps']
        steps[case['name']+'_first'] = work['steps'][2:3]
    return dict(work={k:totals(v,hz) for k,v in steps.items()},
                live_over=[i for i,row in enumerate(costs) if row[0]*1000 > hz*3],
                activation=c['sample']['activation'], preparation=c['main'], pressure=c['extra'],
                pressure_activation=[r['activation'] for r in c['costs']],
                pressure_geometry=[r['geometry'] for r in c['pressure']],
                geometry=c['sample']['geometry'], contacts=live['contacts'], slides=live['slides'],
                published=live['restore']['published'], restore_hash=live['restore']['handoff'],
                save=live['restore']['save'], live_peak_bytes=live['memory'][1],
                process_peak_bytes=max(r[1] for r in c['memory']), engine_peak_bytes=c['peak'])


def analyze(ids):
    require(len(ids)==3 and len(set(ids))==3, 'Supply A1 A2 B')
    records = [read(stamp, ids[:i], mode) for i,(stamp,mode) in enumerate(zip(ids,'AAB',strict=True))]
    require(records[0][0] == records[1][0] == records[2][0], 'Inputs differ')
    a, b, c = [row[1] for row in records]
    return dict(unscored=True, ids=ids, comparisons={'A1_A2':compare(a,b), 'A1_B':compare(a,c),
                'A2_B':compare(b,c)}, series=[summarize(r) for r in (a,b,c)])


def tables(data):
    wall = ['| Work in ms | A1 | A2 | B |', '|---|---:|---:|---:|']
    for name, key in [('Arena setup', 'startup'), ('Admission of both actors', 'admission'),
                      ('First physical step', 'first'), ('Release', 'release'),
                      ('All 161 live steps', 'live'), ('Natural restore sequence', 'restore'),
                      ('Arena teardown', 'close'), ('Two fresh deaths', 'both_first'),
                      ('Changed rig', 'changed_first'), ('Replacement at capacity', 'full_first')]:
        values = [sample['work'][key]['elapsed_ns'] / 1e6 for sample in data['series']]
        wall.append('| ' + name + ' | ' + ' | '.join(f'{v:.4f}' for v in values) + ' |')
    cpu = ['| Run | First main / pool M cycles | Live main / pool M cycles | Live main / pool CPU ms | '
           'Live net nodes / bytes / objects | Process / engine peak MiB |',
           '|---|---:|---:|---:|---:|---:|']
    for name, sample in zip(('A1','A2','B'), data['series'], strict=True):
        first, live = (sample['work'][key] for key in ('first','live'))
        net = ' / '.join(f'{v:,}' for v in live['net_nodes_bytes_objects'])
        cpu.append(f"| {name} | {first['main_cycles']/1e6:.2f} / {first['pool_cycles']/1e6:.2f} "
                   f"| {live['main_cycles']/1e6:.2f} / {live['pool_cycles']/1e6:.2f} "
                   f"| {live['main_cpu_100ns']/1e4:.3f} / {live['pool_cpu_100ns']/1e4:.3f} "
                   f"| {net} | {sample['process_peak_bytes']/2**20:.2f} / {sample['engine_peak_bytes']/2**20:.2f} |")
    differences = ['| Pair | Differing samples or fields |', '|---|---|']
    for pair, fields in data['comparisons'].items():
        labels = []
        for field, where in fields.items():
            if isinstance(where, list):
                ticks = ', '.join(map(str, where))
                if len(where) > 1 and where == list(range(where[0], where[-1] + 1)):
                    ticks = f'{where[0]}–{where[-1]}'
                labels.append(f'`{field}` {ticks}')
            else:
                labels.append(f'`{field}`')
        differences.append(f"| {pair.replace('_', ' / ')} | {' · '.join(labels) or 'None'} |")
    return '\n\n'.join('\n'.join(rows) for rows in (wall, cpu, differences))


def check_document(data, text):
    start, end = '<!-- resident-collision -->', '<!-- /resident-collision -->'
    require(text.count(start) == text.count(end) == 1 and
            text.partition(start)[2].partition(end)[0] == '\n' + tables(data) + '\n',
            'Changed collision tables')
    require(all(f'* {role} `{stamp}`' in text for role, stamp in
                zip(('A1', 'A2', 'B'), data['ids'], strict=True)), 'Changed collision receipts')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('ids', nargs=3)
    parser.add_argument('--check', action='store_true', help='verify the recorded component tables')
    args = parser.parse_args()
    result = analyze(args.ids)
    if args.check:
        doc = BASE.parents[1] / 'docs/RUNTIME_M2_INTEGRATION.md'
        check_document(result, doc.read_text(encoding='utf-8'))
        print('Verified the collision tables. This is an unscored component check.')
    else:
        print(json.dumps(result, indent=2))
