# SPDX-License-Identifier: 0BSD
"""Reconcile the M2 calibration and retained deadlines. Read only. No engine launch."""
import argparse
import base64
import collections
import itertools
import json
from math import ceil
from pathlib import PureWindowsPath
import re
import struct
import zlib

import analyze_rig_motion as motion
import analyze_simulation_design as design

owner, fixed, require, saved = motion.owner, motion.fixed, motion.require, motion.saved
ROOT = owner.ROOT
DOC = ROOT / 'docs/RUNTIME_M2_INTEGRATION.md'
ARCHIVES = {
    'm2-step-rejected-binding-20261216': 'a051ce43f1d4b053b11c54923d9c66fb37893326744a8a6e1a020b7d65e9d7b6',
    'm2-step-rejected-callback-20261216': '598574468252ba6b4c3a9948403155f8b66a97010cd95e9eae9f4b0e6eda5679',
    'm2-combined-step-20261216': '2cc9154e4156a790aab59342247b38f6715c07407fd64a0b4e665bccec803463',
}
NAMES = ('m2_transition', 'm2_integrated_step')
PLAN = 'AAB'
PROGRESS = struct.Struct('<9i')
LIMIT = design.SCALE * fixed.BUDGET
LABELS = ('A1', 'A2', 'B')
PHASES = ('service', 'lifetime', 'host', 'callbacks', 'defer', 'timers', 'scene', 'server')
COMMON = ('tests/bound_rig_owner.gd', 'tests/rig_ordered_binding.gd', 'tests/rig_first_contact.gd',
          'tests/m2_transition.gd', 'tools/storage_scan_session.py')
EXTRA = (('tools/run_m2_transition.py',),
         ('tests/m2_integrated_step.gd', 'tests/native/m2_step_owner.hpp',
          'tools/build_m2_step_owner.py', 'tools/run_m2_integrated_step.py'))


def archive(name, store):
    path = ROOT / 'reports/retained_artifacts' / (name + '.archive.json')
    require(saved.digest(path) == ARCHIVES[name], 'Different source archive')
    record = saved.load_manifest(path)
    saved.verify(record, store)
    info = record['provenance']
    require(info['owner'] == 'm2-combined-step' and
            info['inputs'] == {item['path']: owner.digest(b''.join(store.get(c) for c in item['chunks']))
                               for item in record['files']}, 'Different source or native artifacts')
    return info


def capture(entry):
    stamp, receipt_hash, console_hash = entry
    require(re.fullmatch(r'\d{8}T\d{12}Z', stamp), 'Invalid process ID')
    folder = owner.CHECKS / stamp
    raw = (folder / 'run.json').read_bytes()
    log = saved.read_check_console(folder)
    require(owner.digest(raw) == receipt_hash and owner.digest(log) == console_hash,
            'Changed capture ' + stamp)
    m = json.loads(raw)
    require(m['utc'] == stamp, 'Wrong process record')
    return folder, m, log


def verify_command(m, name):
    cmd = m['command']
    jobs = name == NAMES[0]
    offset = 4 if jobs else 1
    if jobs:
        require(cmd[1:3] == ['--ignore-error-breaks', '--remote-debug'] and
                re.fullmatch(r'tcp://127\.0\.0\.1:[1-9]\d{0,4}', cmd[3]) and
                int(cmd[3].split(':')[-1]) <= 65535, 'Unexpected profiler transport')
    flags = cmd[offset:]
    folder = PureWindowsPath(flags[3]).parent
    tail = (['--fixed-jobs', '--server-brackets', '--m2-transition'] if jobs else ['--m2-integrated'])
    require(folder.name == m['utc'] and flags[0] == '--path' and flags[2] == '--log-file'
            and flags[4:11] == ['--headless', '--fixed-fps', '60', '--script',
                                'res://tests/' + name + '.gd', '--', '--temporary']
            and re.fullmatch(r'--world-slot=check_[0-9a-f]{32}', flags[11])
            and flags[12:] == ['--derived-cache=user://' + name + '_' + flags[11].split('_')[-1],
                               '--check-evidence-dir=' + str(folder), '--lab-exclusive-runtime',
                               '--lab-runtime-watch', '--crowd-steps', '--spacing-lab',
                               '--spacing-clock-replay', '--fixed-simulation', *tail,
                               '--ownership-' + m['mode']], 'Unexpected fixture or launch arguments')


def verify_inputs(m, sources, family, mode, previous):
    pin = dict(m['fixed_inputs'])
    name = NAMES[family]
    code = pin.pop(('transition', 'combined')[family])
    require(code == {s: sources[s] for s in (*COMMON, *EXTRA[family])} and
            pin.pop('owner') == {s: sources[s] for s in owner.LOCAL}, 'Unpinned component')
    if family:
        lane = pin.pop('lane')
        files = ('.build/m2_step_owner/' + f for f in ('step.dll', 'step.gdextension', 'm2_step_owner.lib'))
        require(lane['files'] == {s.split('/')[-1]: sources[s] for s in files} and
                all(lane['inputs'][s.split('/')[-1]] == sources[s] for s in
                    ('tools/build_m2_step_owner.py', 'tests/native/m2_step_owner.hpp', 'tools/build_native.py'))
                and owner.digest(json.dumps(lane['inputs'], sort_keys=True).encode()) == lane['key'],
                'Changed native step owner')
    reference = (owner.CHECKS / owner.REFERENCE[0] / 'run.json').read_bytes()
    require(owner.digest(reference) == owner.REFERENCE[1], 'Changed Steam reference')
    old = json.loads(reference)['fixed_inputs']
    old.pop('witness')
    require(pin == old and len(pin['sources']) == 384 and pin['save'] == fixed.SAVE
            and all(sources[p] == h for p, h in pin['sources'].items() if p.startswith(('tools/', 'tests/')))
            and m['engine_sha256'] == pin['engine'] == fixed.ENGINE
            and m['native_sha256'] == {p: h for p, h in pin['sources'].items() if p.endswith('.dll')}
            and m['test_sha256'] == sources['tests/' + name + '.gd']
            and m['mode'] == mode and m['previous'] == previous
            and m['admission']['planned_report_bytes'] == 16 * 1024**2 and m['timeout'] == 150
            and m['required_text'] == 'FIXED_SIMULATION passed=true', 'Changed profile or capture order')
    verify_command(m, name)


def rejected(archives, sources):
    """Preserve both rejected revisions, including the two earlier clean controls."""
    excluded = []
    for ind, (info, pattern, error) in enumerate(zip(
            archives, ('A', PLAN), ('Cannot find instance binding callbacks', 'Missing, stale or duplicate actor'),
            strict=True)):
        previous = []
        for pos, (entry, mode) in enumerate(zip(info['captures'], pattern, strict=True)):
            _, m, _ = capture(entry)
            verify_inputs(m, sources | info['inputs'], 1, mode, previous)
            result = m['result']
            if pos == len(pattern) - 1:
                require(not result['passed'] and any(error in s for s in result['diagnostics']),
                        'Different failed check')
            else:
                fixed.validate_process(m)
            previous.append(entry[0])
            excluded.append([entry[0], mode, ind, result['diagnostics']])
    return excluded


def decode_progress(lines, packet, rows):
    size = PROGRESS.size * (fixed.LENGTHS['fixed'] + fixed.LENGTHS['ordinary'])
    require(packet['length'] == size, 'Invalid progress size')
    encoded = ''
    for line in lines:
        if line.startswith('M2_SERVICE '):
            _, pos, data = line.split(' ')
            require(int(pos) == len(encoded) and 0 < len(data) <= 8192
                    and len(encoded) + len(data) <= size * 2, 'Invalid chunk')
            encoded += data
    stream = zlib.decompressobj()
    raw = stream.decompress(base64.b64decode(encoded, validate=True), size + 1)
    require(stream.eof and not stream.unused_data and len(raw) == size
            and owner.digest(raw) == packet['service_hash'], 'Corrupt admission trace')
    progress = {}
    iterator = PROGRESS.iter_unpack(raw)
    for n, kind in enumerate(('fixed', 'ordinary')):
        output = []
        for i, row in enumerate(rows[kind]):
            item = next(iterator)
            phase, index, active, identity, stage, bone, remaining, hand, record = item
            pending = 0 if row['action'] == 'publish' else row['corpse']
            require((phase, index, active, identity, remaining) ==
                    (n, i, row['active'], pending, row['remaining']) and -1 <= stage <= 8
                    and -1 <= bone <= 15 and 0 <= hand <= 16 and record in (0, 1)
                    and (identity or item[4:] == (-1, -1, 0, 0, 0)), 'Progress crossed operation or tick')
            output.append(item)
        require(not output[-1][3] and output[-1][2] == len(fixed.IDS), 'Undrained admission')
        progress[kind] = output
    require(next(iterator, None) is None, 'Trailing admission row')
    return progress


def verify_worlds(packet, mode, reference):
    require(packet['v'] == 1 and packet['owned'] is (mode == 'B')
            and packet['invalid'] == 4 and packet['admissions'] == 173 and packet['trailing'] == 24
            and fixed.sha(packet['trailing_hash']) and packet['trailing_hash'] == reference['trailing_hash'],
            'Changed callback before final deletion')
    # Requests, live and saved publications, transfers, cancellations, actual
    # callback count including the last 24, spacing passes, peers and high water.
    expected = [(31, 25, 6, 0, 0, 12192, 992, 137856, 19),
                (121, 49, 0, 0, 72, 8376, 672, 95616, 13),
                (18, 12, 6, 0, 0, 3600, 300, 39600, 18)] + [(1, 1, 0, 1, 0, 0, 0, 0, 1)] * 3
    for counts, target in zip(packet['worlds'], expected if mode == 'B' else [], strict=True):
        (requests, attach, publish, saved_count, transfer, cancel, retire, drained, begin, end, groups,
         peers, near, guards, denied, peak, invalid, held, due) = counts
        require((requests, publish, saved_count, transfer, cancel, begin, groups, peers, peak) == target
                and requests == attach == drained == cancel + retire and retire == publish + saved_count
                and begin == end and 0 <= near <= peers and 0 <= denied <= guards <= begin
                and not (invalid or held or due), 'Missing, duplicate or retained work')


def first_cost(timing, sample, hz):
    shapes = list(timing['shapes'].values())
    total = timing['total_us']
    install = sum(v['install_us'] for v in shapes)
    require(len(shapes) == timing['bodies'] == 15 and not timing['staged'] and not timing['slices']
            and total == timing['constraints_capture_us'] + timing['shape_fit_us'] + timing['activation_us']
            and total * hz <= sample['through'][0] * 1_000_000
            and sum(timing[k] for k in ('simulator_start_us', 'pose_transfer_us', 'constraints_restore_us'))
            <= timing['activation_us'] and all(0 <= v['install_us'] <= v['total_us'] for v in shapes)
            and sum(v['total_us'] for v in shapes) <= timing['shape_fit_us']
            and sum(v['points'] for v in shapes) == 8170 and sum(v.get('groups', 0) for v in shapes) == 32,
            'Invalid first-use subintervals or geometry')
    # Installation is nested in fitting, and fitting in total. The outer span
    # includes checkpoint serialization and must not be used as gameplay cost.
    return dict(install=install, fit=timing['shape_fit_us'], activation=timing['activation_us'],
                capture=timing['constraints_capture_us'], total=total,
                head=timing['shapes']['Head']['install_us'],
                hand=sum(timing['shapes'][side + 'Hand']['install_us'] for side in ('Left', 'Right')))


def first_difference(a, b):
    require(len(a) == len(b), 'Truncated sequence')
    return next((i for i, (x, y) in enumerate(zip(a, b)) if x != y), None)


def contact(sample, baseline, first, hz):
    require(sample['contacts'] > 0 and sample['pre'] == first['pre'] and sample['post'] == first['post']
            and len(sample['states']) == 48 and all(map(fixed.sha, sample['states']))
            and sample['states'][0] == baseline['states'][0] and 0 <= sample['transfer'][0]
            <= sample['start'][0] <= sample['through'][0] and sample['through'][1] > 0,
            'First solved state, constraints or observation changed')
    if 'snapshots' in baseline:
        require(fixed.sha(sample['snapshots']) and sample['snapshots'] == baseline['snapshots'],
                'Changed isolated activation checkpoint')
    return dict(contacts=sample['contacts'], divergence=first_difference(baseline['states'], sample['states']),
                transfer=sample['transfer'][0] * 1e6 / hz, through=sample['through'][0] * 1e6 / hz,
                cycles=sample['through'][1])


def read_series(info, family, original):
    group = []
    for mode, entry in zip(PLAN, info['captures'][family * 3:family * 3 + 3], strict=True):
        folder, m, log = capture(entry)
        verify_inputs(m, info['inputs'], family, mode, [r['id'] for r in group])
        inputs = fixed.validate_process(m)
        run = fixed.read_tables(folder, m, log, inputs, not family, calibration=False)
        if not family:
            owner.bounds.attach_clocks(run, m['result']['simulation_jobs'], log, mode)
        lines = log.decode('utf-8-sig').splitlines()
        run.update(label=mode, ownership=json.loads(fixed.one(lines, 'OWNERSHIP')))
        motion.match_work(run, original)
        motion.verify_binding(run, original)
        snapshots = [json.loads(v[10:]) for v in lines if v.startswith('RIG_FIRST ')]
        require(len(snapshots) == 60 and snapshots == original['snapshots'], 'Different first solve')
        first = run['ownership']['first']
        ref = group[0] if group else run
        hz = run['meta']['hz']
        require(hz == design.SCALE * 1_000_000 and
                first['states'][0] == original['ownership']['first']['states'][0], 'Changed clock or first state')
        run['contacts'] = [contact(first, ref['ownership']['first'], first, hz)]
        if family:
            domain = json.loads(fixed.one(lines, 'M2_DOMAIN'))
            run['domain'] = domain
            verify_worlds(domain, mode, ref['domain'])
            run['progress'] = decode_progress(lines, domain, run['rows'])
            require(len(domain['fresh']) == 2, 'Missing fresh-space check')
            for sample in domain['fresh']:
                run['contacts'].append(contact(sample, ref['domain']['fresh'][0], first, hz))
            costs = [json.loads(v[14:]) for v in lines if v.startswith('M2_FIRST_COST ')]
            for data, item, sample in zip(costs, run['contacts'], [first, *domain['fresh']], strict=True):
                item.update(first_cost(data, sample, hz))
        group.append(run)
    return group


def inputs():
    store = saved.Store(ROOT / 'reports/retained_artifacts/chunks')
    *discarded, info = [archive(name, store) for name in ARCHIVES]
    require(len(info['captures']) == 6 and info['description'] == dict(
        transition=PLAN, integrated=PLAN, profiled=['transition'], excluded=list(ARCHIVES)[:2]),
        'Different study scope')
    excluded = rejected(discarded, info['inputs'])
    # Reference the original, fully registered diagnostic prior to both repairs.
    history = motion.source_record()
    reference = motion.read(history['captures'][-3], history['inputs'], motion.ACTIVATION, 'A', False, [])
    return excluded, read_series(info, 0, reference), read_series(info, 1, reference)


def deadlines(pairs):
    """One unit is 100 ns. Round only in the report. Include cold and catch-up ticks."""
    values = list(pairs)
    require(values and all(type(v) is int and v >= 0 for _, v in values), 'Invalid elapsed time')
    ordered = sorted(v for _, v in values)
    misses = [(k, v) for k, v in values if v > LIMIT]
    key, peak = max(values, key=lambda p: p[1])
    streak = max((sum(1 for _ in group) for late, group in itertools.groupby(values, lambda p: p[1] > LIMIT)
                  if late), default=0)
    return dict(count=len(values), p95=ordered[ceil(len(values) * .95) - 1],
                p99=ordered[ceil(len(values) * .99) - 1], peak=peak, key=key, over=len(misses),
                margin=LIMIT-peak, first=misses[0][0] if misses else None, longest=streak)


def route_budget(rows):
    # No mapping demonstrated from the flat supports to a route tick. No time
    # subtracted from the recorded cost. These two smaller totals are only
    # stress tests of the hypothesis that faster actor work suffices.
    require(all(len(r.parts) in (7, 10) for r in rows), 'Incomplete walking intervals')
    return dict(charged=deadlines((r.key, r.whole) for r in rows),
                free_actors=deadlines((r.key, r.whole - sum(r.parts[:7])) for r in rows),
                tail=deadlines((r.key, r.tail) for r in rows),
                catchup=sum(r.catch_up for r in rows))


def schedules():
    walks = design.walks()
    fixtures, _ = design.fixtures()
    require(len(walks) == 6 and sum(map(len, walks.values())) == 10831
            and len(fixtures) == 4 and sum(map(len, fixtures.values())) == 8112,
            'Missing historical schedule')
    saved_cases = {k: route_budget(rows) for k, rows in walks.items()}
    for key, rows in fixtures.items():
        saved_cases[key] = dict(charged=deadlines((r.key, r.whole) for r in rows),
                                tail=deadlines((r.key, r.tail) for r in rows))
    focus = []
    for route, keys in [('Settlement', (1990, 2170, 2360)), ('Apartments', (2530, 3010))]:
        for key in keys:
            row, = (r for r in walks['Survey ' + route] if r.key == str(key))
            focus.append(dict(route=route, tick=key, catchup=row.catch_up, actors=sum(row.parts[:7]),
                              models=row.parts[7], service=row.parts[6], scene=row.parts[8],
                              server=row.parts[9], other=row.other, probes=row.boundary, whole=row.whole,
                              margin=LIMIT - row.whole, after_actors=LIMIT-row.whole+sum(row.parts[:7])))
    return saved_cases, focus


def qpc(value):
    scaled = value * design.SCALE
    require(value >= 0 and abs(round(scaled) - scaled) < 1e-6, 'Lost meter precision')
    return round(scaled)


def step_metrics(blocks):
    points = []
    totals = collections.Counter()
    breakdown = {}
    misses = []
    for kind, rows in blocks.items():
        local = []
        for offset, r in enumerate(rows):
            step = design.fixture_step(kind, offset, r)
            require(sum(qpc(r[k]) for k in PHASES) == step.whole, 'Overlapping phases')
            host = qpc(r['host']) + qpc(r['callbacks'])
            scene = step.tail - qpc(r['server'])
            categories = dict(host_callbacks=host, scene=scene, server=qpc(r['server']),
                              service=qpc(r['service']), tail=step.tail,
                              without_host_callbacks=step.whole-host)
            totals.update({k: int(v > LIMIT) for k, v in categories.items()})
            if step.whole > LIMIT:
                misses.append(dict(step=step.key, action=r['action'], units=step.whole, **categories))
            local.append((offset, step.whole))
            points.append((step.key, step.whole))
        breakdown[kind] = deadlines(local)
    require(len(points) == 2028, 'Wrong step count')
    return dict(charged=deadlines(points), blocks=breakdown, counts=dict(totals), misses=misses)


def owner_gaps(blocks):
    """Eliminate only the named measured interval. Never use as an earned saving."""
    keys = ('service', 'lifetime', 'host', 'callbacks', 'intent_us', 'move_us', 'anim_us',
            'scene', 'delete', 'server')
    result = {}
    for kind, group in blocks.items():
        for row in group:
            for k in keys:
                if k == 'scene':
                    elapsed = sum(qpc(row[phase]) for phase in ('defer', 'timers', 'scene'))
                else:
                    elapsed = qpc(row[k])
                whole = qpc(row['step'])
                require(elapsed <= whole, 'Interval not contained in its step')
                r = result.setdefault(k, dict(total=0, over=0, left=0, peak=-1))
                r['total'] += elapsed
                r['over'] += int(elapsed > LIMIT)
                r['left'] += int(whole - elapsed > LIMIT)
                if elapsed > r['peak']:
                    r.update(peak=elapsed, location=f"{kind}/{row['index']}", full=whole,
                             action=row['action'], corpse=row['corpse'])
    return result


def restore_metrics(run, kind, ref):
    rows = run['rows'][kind]
    events = fixed.profile(run, kind)
    progress = run['progress'][kind]
    control = ref['progress'][kind]
    require(len(events) == 6 and all(not row['worker_wait_us'] for row in rows),
            'Missing saved actor or uncharged completion')
    return dict(published=[e['index'] for e in events], first_changed=first_difference(progress, control),
                differing=sum(x != y for x, y in zip(progress, control, strict=True)),
                rig_changes=sum(a[2] != b[2] for a, b in zip(run['hashes'][kind], ref['hashes'][kind], strict=True)),
                bones=sum(e['profile']['bodies'] for e in events), shapes=sum(e['rig']['count'] for e in events),
                points=sum(v['points'] for e in events for v in e['profile']['shapes'].values()),
                activation=[qpc(rows[e['index']]['step']) for e in events],
                install=sum(v['install_us'] for e in events for v in e['profile']['shapes'].values()),
                objects=fixed.total(rows, 'objects_net') + 2 * len(rows),
                nodes=fixed.total(rows, 'nodes_net') + 2 * len(rows),
                bytes=fixed.total(rows, 'static_net'), max_growth=max(r['static_net'] for r in rows))


def summarize(run, ref):
    rows = list(itertools.chain.from_iterable(run['rows'].values()))
    cohorts = run['ownership']['cohorts']
    hz = run['meta']['hz']
    targets = [run['rows'][k][n] for k in owner.CASES for n in owner.OFFSETS]
    metrics = step_metrics(run['rows'])
    scopes = {
        'step': [fixed.total(rows, 'step'), fixed.total(rows, 'main_cycles')],
        'host': [fixed.total(rows, 'host'), fixed.total(rows, 'host_cycles')],
        'callbacks': [fixed.total(rows, 'callbacks'), fixed.total(rows, 'callbacks_cycles')],
        'lifetime': [fixed.total(rows, 'lifetime'), fixed.total(rows, 'lifetime_cycles')],
        'service': [fixed.total(rows, 'service'), fixed.total(rows, 'service_cycles')],
        'server': [fixed.total(rows, 'server'), fixed.total(rows, 'server_cycles')],
        'queue': [fixed.total(rows, 'delete'), fixed.total(rows, 'delete_cycles')],
    }
    scopes['host_callbacks'] = [x+y for x, y in zip(scopes['host'], scopes['callbacks'])]
    scopes['scene'] = [sum(fixed.total(rows, k + suffix) for k in fixed.PHASES[4:10])
                       for suffix in ('', '_cycles')]
    for scope, name, start in [('birth', 'cost', 0), ('rig', 'subtotals', 0), ('attach', 'subtotals', 4)]:
        scopes[scope] = [sum(g[name][start] for g in cohorts) * 1e6/hz,
                         sum(g[name][start+1] for g in cohorts)]
    scopes['release'] = [sum(e[2] for e in run['ownership']['exits']) * 1e6/hz,
                         sum(e[3] for e in run['ownership']['exits'])]
    return dict(id=run['id'], metrics=metrics, owners=owner_gaps(run['rows']), scopes=scopes,
                contacts=run['contacts'],
                prep={k: restore_metrics(run, k, ref) for k in ('fixed', 'ordinary')},
                targets=[(qpc(r['step']), qpc(r['server'])) for r in targets],
                native=run['domain']['worlds'], final_turns=run['domain']['trailing'],
                setup={k: sum(g[k] for g in cohorts) for k in ('objects', 'nodes', 'net')},
                saved=run['meta']['save'], pool_cycles=fixed.total(rows, 'pool_cycles'),
                main_us=fixed.total(rows, 'main_cpu'), pool_us=fixed.total(rows, 'pool_cpu'),
                pool_extra_us=fixed.total(rows, 'pool_overhang'),
                engine_peak=run['meta']['memory_peak'], rss_peak=max(r['peak_rss'] for r in rows),
                private_peak=run['resources']['peak_private_commit_bytes'],
                telemetry_complete=run['resources']['telemetry_complete'],
                operations={k: fixed.total(rows, k) for k in
                            ('residents', 'routes', 'contacts', 'rays', 'sweeps', 'scans', 'damage_milli')})


def same_ticks(runs):
    # Same offset does not imply identical work during time-sliced preparation.
    # Require the same operation, input and output progress. Omit variable service.
    result = {}
    for kind in fixed.LENGTHS:
        if kind == 'ordinary':
            continue
        selected = []
        for i, aligned in enumerate(zip(*(run['rows'][kind] for run in runs), strict=True)):
            if kind == 'fixed' and any(len({r['progress'][kind][n] for r in runs}) != 1
                                       for n in range(max(0, i-1), i+1)):
                continue
            if len({(r['action'], r['corpse'], r['awake'], fixed.work_key(r)) for r in aligned}) != 1:
                continue
            selected.append((i, [design.fixture_step(kind, i, r) for r in aligned]))
        result[kind] = dict(compared=len(selected),
                            misses=[i for i, group in selected if min(r.whole for r in group) > LIMIT],
                            tail=[i for i, group in selected if min(r.tail for r in group) > LIMIT])
    return result


def collect():
    excluded, profiled, runs = inputs()
    live = [summarize(r, runs[0]) for r in runs]
    history, focus = schedules()
    require(all(r['operations'] == live[0]['operations'] for r in live), 'Different live operation counts')
    return dict(excluded=excluded, handoff=[dict(id=r['id'], **r['contacts'][0]) for r in profiled],
                live=live, matching=same_ticks(runs), history=history, focus=focus)


def optional(v):
    return '—' if v is None else str(v)


def tables(data):
    runs = data['live']
    cases = list(zip(LABELS, runs, strict=True))
    ms = lambda us: f'{us / 1000:.3f}'
    us = design.us
    metrics = []
    overhead = []
    scopes = []
    service = []
    allocation = []
    cpu = []
    contacts = []
    for label, run in cases:
        m = run['metrics']
        d = m['charged']
        metrics.append([label, *[us(d[k]) for k in ('p95', 'p99', 'peak', 'margin')],
                        d['over'], d['longest'], d['first'], d['key']])
        overhead.append([label, *[m['counts'][k] for k in
            ('host_callbacks', 'service', 'scene', 'server', 'tail', 'without_host_callbacks')]])
        cpu.append([label, *[f"{run[k] / 1000:.1f}" for k in ('main_us', 'pool_us', 'pool_extra_us')],
                    f"{run['pool_cycles']/1e6:.1f}",
                    *[f"{run[k]/2**20:.2f}" for k in ('engine_peak', 'rss_peak', 'private_peak')],
                    *[run['setup'][k] for k in ('objects', 'nodes', 'net')]])
        for kind, prep in run['prep'].items():
            service.append([label, kind, ', '.join(map(str, prep['published'])), optional(prep['first_changed']),
                            prep['differing'], prep['rig_changes'], prep['install'],
                            sum(x > LIMIT for x in prep['activation'])])
            allocation.append([label, kind, prep['objects'], prep['nodes'], prep['bytes'], prep['max_growth']])
        for context, item in zip(('Following service', 'Fresh 1', 'Fresh 2'), run['contacts'], strict=True):
            contacts.append([label, context, item['contacts'], optional(item['divergence']),
                             f"{item['transfer']:.1f}", item['install'], item['fit'], item['activation'],
                             item['total'], f"{item['through']:.1f}"])
    names = dict(step='Whole step', service='Saved service', lifetime='Lifecycle', host='Host',
                 callbacks='Body callback interval', host_callbacks='Host + callbacks',
                 scene='After callbacks through scene', queue='Delete queue within scene',
                 server='Servers and handoff', birth='26 admissions', rig='Rig setup within admissions',
                 attach='Bone attachment within setup', release='Two roster releases')
    owners = []
    for key, entry in runs[-1]['owners'].items():
        name = dict(intent_us='Intent', move_us='Movement', anim_us='Animation', delete='Delete queue',
                    scene='After callbacks through scene').get(key, key.capitalize())
        owners.append([name, ms(entry['total'] / design.SCALE), us(entry['peak']), entry['location'],
                       us(entry['full']), entry['over'], entry['left']])
    for key, name in names.items():
        values = [run['scopes'][key] for run in runs]
        scopes.append([name, *[f'{ms(wall)} / {cycles/1e6:.2f}' for wall, cycles in values]])
    blocks = []
    for kind, size in fixed.LENGTHS.items():
        aligned = data['matching'].get(kind)
        over = [r['metrics']['blocks'][kind]['over'] for r in runs]
        candidate = runs[-1]['metrics']['blocks'][kind]
        blocks.append([kind, size, *over, us(candidate['p95']), us(candidate['p99']), us(candidate['peak']),
                       '—' if not aligned else str(len(aligned['misses'])) + ' / ' + str(aligned['compared'])])
    history = []
    for key, item in data['history'].items():
        row = item['charged']
        history.append([key, row['count'], row['over'], row['first'], us(row['p95']), us(row['p99']),
                        us(row['peak']) + ' @ ' + row['key'], us(row['margin']),
                        item.get('free_actors', {}).get('over', '—'), item['tail']['over']])
    focus = [[v['route'], v['tick'], 'yes' if v['catchup'] else 'no', *[us(v[k]) for k in
              ('actors', 'models', 'other', 'probes', 'scene', 'server', 'whole', 'after_actors')]]
             for v in data['focus']]
    targets = [[label, *[us(t) + ' / ' + us(server) for t, server in run['targets']]] for label, run in cases]
    return {
        'step': fixed.table('Run|p95|p99|Maximum|Worst margin|Over|Longest streak|First miss|Worst location', metrics),
        'blocks': fixed.table('Block|Ticks|A1 over|A2 over|B over|B p95|B p99|B max|All three over / aligned', blocks),
        'residual': fixed.table('Run|Host + callbacks|Service|Scene|Servers|Combined tail|Without host + callbacks', overhead),
        'owners': fixed.table('B interval|Total ms|Peak µs|Peak location|Whole µs|Alone over|Misses if free', owners),
        'scope': fixed.table('Scope|A1 ms / M cycles|A2 ms / M cycles|B ms / M cycles', scopes),
        'cpu': fixed.table('Run|Main ms|Worker ms|Extra span ms|Worker M cycles|Engine MiB|RSS MiB|Private MiB|Setup objects Δ|Nodes Δ|Net B', cpu),
        'progress': fixed.table('Run|Block|Publication offsets|First change|Changed progress ticks|Changed rig hashes|Install µs|Late of 6', service),
        'allocation': fixed.table('Run|Block|Objects Δ|Nodes Δ|Engine Δ B|Peak growth in one step B', allocation),
        'activation': fixed.table('Run|World|Contacts|First change|Transfer|Install|Fit|Activate|Inner total|Observed span', contacts),
        'targets': fixed.table('Run|Loaded 12|Loaded 96|Loaded 170|Bare 12|Bare 96|Bare 170', targets),
        'history': fixed.table('Schedule|Ticks|Over|First miss|p95|p99|Peak @ tick|Worst margin|Free actors over|Tail over', history),
        'focus': fixed.table('Route|Tick|Catch-up|Actors|Models|Other|Probes|Scene|Servers|Total|Free actors margin', focus),
    }


def verify_document(content, sections):
    for name, value in sections.items():
        start, end = '<!-- combined:' + name + ' -->', '<!-- /combined:' + name + ' -->'
        require(content.count(start) == content.count(end) == 1 and
                content.partition(start)[2].partition(end)[0] == '\n' + value + '\n',
                'Different report table ' + name)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--check', action='store_true', help='compare all tables with the saved evidence')
    parser.add_argument('--json', action='store_true', help='include every overrun in the three direct captures')
    args = parser.parse_args()
    evidence = collect()
    sections = tables(evidence)
    if args.check:
        verify_document(DOC.read_text(encoding='utf-8'), sections)
    if args.json:
        print(json.dumps(evidence, indent=2))
    elif not args.check:
        print('\n\n'.join(sections.values()))
    else:
        d = evidence['live'][-1]['metrics']['charged']
        print(f"Verified the integrated calibration and ten saved schedules. {d['over']}/{d['count']} "
              "candidate steps over 3 ms. M2 remains blocked at 1/2.")


if __name__ == '__main__':
    main()
