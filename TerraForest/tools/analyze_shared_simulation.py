# SPDX-License-Identifier: 0BSD
"""Check M2.6 from the last receipt of a series. No launch, restore or world write."""
import argparse
import json
import re
from statistics import median

from analyze_fixed_simulation import ENGINE, ROOT, require, validate_process
from analyze_m2_integration import deadlines, schedules
from retained_artifacts import read_check_console

# First two controls, then AB BA AB BA AB. A clock case is an isolated
# manually driven context. It has no scene or completion callbacks.
PAIRS = ((2, 3), (5, 4), (6, 7), (9, 8), (10, 11))
CLOCKS = ((0, 60000, False, 30000, 3600000), (1, 36000, False, 9000, 4320000),
          (128, 1400, False, 350, 168000), (8, 8192, True, 2474, 844800))
COMPLETE = 'SHARED_CHECK passed=true'
SCENE = 'shared_simulation_step'
DATA = 'SHARED_DATA '
INTERVAL = 10_000_000  # The retained QPC is in 100 ns units.
HASH = re.compile('[a-f0-9]{64}')
CATCH_UP = [*range(21, 68, 2), 70]
OUTPUTS = ('ticks', 'fields', 'rates', 'stores', 'store_fields', 'digest', 'moves',
           'readiness', 'route_units', 'elapsed', 'motion', 'authority')


def files(stamp):
    require(isinstance(stamp, str) and re.fullmatch(r'\d{8}T\d{12}Z', stamp), 'Bad receipt ID')
    folder = ROOT / 'reports/checks' / stamp
    return folder, json.loads((folder / 'run.json').read_text(encoding='utf-8'))


def validate_session(record, stamp, previous, mode):
    args = record['command']
    pin = record['inputs']
    suffix = ['--lab-exclusive-runtime', '--lab-runtime-watch', '--shared-step-check',
              '--crowd-steps', '--spacing-lab', '--spacing-clock-replay', '--separate-lanes']
    if mode != 'reference':
        suffix.append('--tf-clock-roster')
    if mode == 'shared':
        suffix.append('--tf-shared-step')
    require(record['utc'] == stamp and record['previous'] == previous and record['mode'] == mode
            and record['scope'] == SCENE and record['required_text'] == COMPLETE
            and pin['engine'] == ENGINE and all(HASH.fullmatch(x) for x in pin.values())
            and set(pin) == {'world', 'clock', 'fixture', 'meter', 'runner', 'binaries', 'actors', 'engine'}
            and args[5:14] == ['--headless', '--max-fps', '60', '--fixed-fps', '60', '--script',
                               'res://tests/' + SCENE + '.gd', '--', '--temporary']
            and [part.split('=')[0] for part in args[14:17]] == [
                '--world-slot', '--derived-cache', '--check-evidence-dir']
            and args[17:] == suffix, 'Different host, fixture or switches')
    return validate_process(dict(record, fixed_inputs=pin))


def counters(row):
    # QPC, main cycles, CPU, context switches, worker cycles and CPU,
    # net bytes and objects. CPU time is quantized and may read zero.
    require(len(row) == 8 and all(type(n) is int for n in row)
            and min(row[:2]) > 0 and min(row[2:6]) >= 0, 'Invalid measured interval')


def validate_data(data, mode):
    shared = mode == 'shared'
    require(data['hz'] == INTERVAL and data['workers'] > 0 and 0 < data['scene_peak'] <= data['engine_peak']
            and len(data['memory']) == 4 and 0 < data['memory'][0] <= data['memory'][1]
            and data['memory'][2] > 0, 'Missing CPU or memory counters')
    require(data['double_request'] == (1 if shared else 2) and
            data.get('lifetime') == ([1, 1, 1, 1, 1, 1, 2] if shared else None),
            'Duplicate, stale or aborted turn')
    require(len(data['clocks']) == len(CLOCKS) and len(data['empty']) == 32, 'Clock case missing')
    for row in data['empty']:
        counters(row)
    for row, work in zip(data['clocks'], CLOCKS):
        require(tuple(row[:5]) == work and row[5] == (work[0] if mode == 'reference' else 0)
                and isinstance(row[6], int), 'Clock work or owner lifetime changed')
        counters(row[7:])
    require(len(data['timings']) == len(data['ticks']) == len(data['fields']) == 96
            and data['rates'] == [60]*19 + [120]*48 + [60]*29
            and data['moves'] == 93 and data['authority'] == 35 and abs(data['elapsed'] - 143/120) < 1e-10
            and len(data['motion']) == 6 and all(.01 < d < 64 for d in data['motion'])
            and data['route_units'] > 0 and data['readiness'] > 0, 'Missing world work')
    require(len(data['store_fields']) == 6 and all(HASH.fullmatch(h) for h in [
            *data['ticks'], *data['store_fields'], data['digest'], data['stores']])
            and all(re.fullmatch('[a-f0-9]{192}', h) for h in data['fields']), 'Incomplete state')
    draw = data['timings'][0][1]
    for i, row in enumerate(data['timings'], 1):
        require(row[0] == i and row[1] == draw and row[2] is (i in CATCH_UP)
                and min(row[3:6]) >= 0 and sum(row[3:6]) == row[6], f'Broken boundary at step {i}')
        counters(row[6:])
        draw += int(not row[2])


def compare(a, b):
    for i, (x, y) in enumerate(zip(a['ticks'], b['ticks']), 1):
        if x != y:
            raise ValueError(f'First different state at step {i}. No cost comparison.')
    for key in OUTPUTS:
        require(a[key] == b[key], 'Changed result: ' + key)
    require(a['workers'] == b['workers'], 'Worker census changed')


def load_series(last):
    _, end = files(last)
    ids = end['previous'] + [last]
    selected = end['mode']
    require(selected in ('clock', 'shared') and len(ids) == 12 and ids == sorted(set(ids)),
            'Need two controls and five alternating pairs')
    modes = ['reference'] * len(ids)
    for _, index in PAIRS:
        modes[index] = selected
    runs = []
    for index, (stamp, mode) in enumerate(zip(ids, modes)):
        folder, record = files(stamp)
        pin = validate_session(record, stamp, ids[:index], mode)
        lines = read_check_console(folder).decode('utf-8').splitlines()
        require(lines.count(COMPLETE) == 1, 'Missing completion marker')
        payload, = [line[len(DATA):] for line in lines if line.startswith(DATA)]
        d = json.loads(payload)
        validate_data(d, mode)
        if index:
            require(pin == runs[0]['pin'], 'Changed inputs')
            compare(runs[0], d)
        resources = record['result']['resources']
        runs.append(dict(d, stamp=stamp, mode=mode, pin=pin,
                         peak_private=resources['peak_private_commit_bytes']))
    return runs


def periods(segments):
    return dict(zip(('wall_100ns', 'main_cycles', 'main_100ns', 'switches', 'pool_cycles',
                     'pool_100ns', 'net_bytes', 'net_objects'), map(sum, zip(*segments))))


def summarize(d):
    rows = d['timings']
    scene = periods(r[6:] for r in rows)
    # The deferred marker is a scene callback, not a server return.
    scene['through_last'] = sum(r[3] for r in rows)
    scene['deferred'] = sum(r[4] for r in rows)
    scene['remainder'] = sum(r[5] for r in rows)
    scene['deadline'] = deadlines((r[0], r[6]) for r in rows)
    clocks = []
    for r in d['clocks']:
        clocks.append(dict(periods([r[7:]]), owners=r[0], turns=r[1], churn=r[2],
                           authority=r[3], live_extra_objects=r[5], static_probe_bytes=r[6]))
    return dict(id=d['stamp'], mode=d['mode'], empty=periods(d['empty']), scene=scene, clocks=clocks,
                scene_peak=d['scene_peak'], engine_peak=d['engine_peak'], peak_private=d['peak_private'],
                rss=d['memory'][0], peak_rss=d['memory'][1], private=d['memory'][2])


def contrast(values, units):
    require(len(values) == 12 and units > 0, 'Incomplete comparison')
    noise = max(1, abs(values[0] - values[1]))
    savings = [values[a] - values[b] for a, b in PAIRS]
    return dict(reference=median(values[a] for a, _ in PAIRS) / units,
                candidate=median(values[b] for _, b in PAIRS) / units,
                noise=noise / units, savings=[s / units for s in savings],
                clears=sum(s > noise for s in savings), worse=sum(-s > noise for s in savings))


def report(runs):
    samples = [summarize(d) for d in runs]
    groups = {'empty': (32, [s['empty'] for s in samples]),
              'scene': (96, [s['scene'] for s in samples])}
    for i, (owners, turns, churn, _, _) in enumerate(CLOCKS):
        groups[f'{owners} changing' if churn else str(owners)] = (turns, [s['clocks'][i] for s in samples])
    cost = {name: {metric: contrast([r[metric] for r in rows], turns)
                   for metric in ('main_cycles', 'wall_100ns', 'pool_cycles')}
            for name, (turns, rows) in groups.items()}
    return dict(pin=runs[0]['pin'], digest=runs[0]['digest'], stores=runs[0]['stores'],
                workers=runs[0]['workers'], route_units=runs[0]['route_units'],
                readiness=runs[0]['readiness'], cost=cost, samples=samples)


def table(summary):
    lines = ['| Work per tick | Main cycles A → B | Control spread | Five paired savings in cycles | Beyond spread | Wall µs A → B |',
             '|---|---:|---:|---|---:|---:|']
    for name, cost in summary['cost'].items():
        c, w = cost['main_cycles'], cost['wall_100ns']
        deltas = ' / '.join(f'{v:+.1f}' for v in c['savings'])
        lines.append(f"| {name} | {c['reference']:.1f} → {c['candidate']:.1f} | {c['noise']:.1f} | "
                     f"{deltas} | {c['clears']}/5 | {w['reference']/10:.3f} → {w['candidate']/10:.3f} |")
    return '\n'.join(lines)


def scene_table(summary):
    lines = ['| Five runs | 96 ticks ms | Main / sampled pool M cycles | Over 3 ms / 480 | Worst ms | Engine / RSS / private peak MiB |',
             '|---|---:|---:|---:|---:|---:|']
    for label, slot in [('A', 0), ('B', 1)]:
        group = [summary['samples'][pair[slot]] for pair in PAIRS]
        scene = [d['scene'] for d in group]
        wall, main, pool = [median(r[k] for r in scene) for k in ('wall_100ns', 'main_cycles', 'pool_cycles')]
        late = sum(r['deadline']['over'] for r in scene)
        peak = max(r['deadline']['peak'] for r in scene)
        memory = ' / '.join(f'{max(d[k] for d in group)/2**20:.2f}' for k in ('engine_peak', 'peak_rss', 'peak_private'))
        lines.append(f'| {label} | {wall/10000:.4f} | {main/1e6:.2f} / {pool/1e6:.2f} | {late} | {peak/10000:.4f} | {memory} |')
    return '\n'.join(lines)


def tables(data):
    return table(data) + '\n\n' + scene_table(data)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('last', help='last receipt ID of the paired comparison')
    parser.add_argument('--json', action='store_true', help='per-process accounting, including CPU, net changes and peaks')
    parser.add_argument('--check', action='store_true', help='verify the published table and retained deadlines')
    args = parser.parse_args()
    data = report(load_series(args.last))
    if args.check:
        doc = (ROOT / 'docs/RUNTIME_M2_SHARED_STEP.md').read_text(encoding='utf-8')
        require(args.last in doc and tables(data) in doc, 'Reported comparison differs')
        # These remain the actual costs. A flat-floor diagnostic earns no credit on a route.
        saved, focus = schedules()
        require(all(s['charged']['over'] for s in saved.values()) and
                any(f['after_actors'] < 0 for f in focus), 'Reassess the retained deadlines')
        print('Checked 12 processes and all ten retained schedules. No route credit.')
    elif args.json:
        print(json.dumps(data, indent=2))
    else:
        print(tables(data))


if __name__ == '__main__':
    main()
