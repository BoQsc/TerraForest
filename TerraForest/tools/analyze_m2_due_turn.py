# SPDX-License-Identifier: 0BSD
"""Verify the frozen M2 operation schedule, exact reuse and wake evidence offline."""
import argparse
import base64
import collections
import itertools
import json
from pathlib import PureWindowsPath
import re
import struct
import zlib

import analyze_m2_integration as m

fixed, require, owner, saved = m.fixed, m.require, m.owner, m.saved
MANIFEST = 'm2-due-turn-20261216.archive.json'
PIN = 'ef7bd5c1f6a54a1ab5ccf88baeffb1e7e3cdd3d609805bf61f619b17c54ecd62'
FILES = ('tests/m2_due_turn.gd', 'tests/native/m2_due_turn.hpp', 'tests/native/m2_due_turn.md',
         'tools/build_m2_due_turn.py', 'tools/run_m2_due_turn.py', 'tools/analyze_m2_integration.py')


def archive():
    base = m.ROOT / 'reports/retained_artifacts'
    store = saved.Store(base / 'chunks')
    manifest = base / MANIFEST
    require(saved.digest(manifest) == PIN, 'Different turn archive')
    record = saved.load_manifest(manifest)
    saved.verify(record, store)
    info = record['provenance']
    require(info['owner'] == 'm2-due-turn' and info['description'] == dict(
        order='AAB', base='118a865a8302', prior='m2-combined-step-20261216',
        service='deterministic', limit=3000), 'Wrong schedule')
    require(info['inputs'] == {item['path']: owner.digest(b''.join(store.get(c) for c in item['chunks']))
                               for item in record['files']}, 'Different prototype or test library')
    prior = m.archive(info['description']['prior'], store)
    return info, prior


def verify_run(run, inputs, previous, mode, old):
    pin = dict(run['fixed_inputs'])
    code, native = pin.pop('due'), pin.pop('turn')
    require(pin == old and code == {k: inputs[k] for k in FILES} and
            native['files'] == {k: inputs['.build/m2_due_turn/' + k] for k in
                                ('turn.dll', 'turn.gdextension', 'm2_due_turn.lib')} and
            all(native['inputs'][k.split('/')[-1]] == inputs[k] for k in (FILES[1], FILES[3])) and
            native['inputs']['lock'] == pin['lane']['inputs']['lock'] and
            native['key'] == owner.digest(json.dumps(native['inputs'], sort_keys=True).encode()),
            'Changed runtime, compiler or source')
    cmd = run['command']
    folder = PureWindowsPath(cmd[4]).parent
    require(len(cmd) == 24 and cmd[1] == '--path' and folder.name == run['utc'] and
            cmd[3] == '--log-file' and cmd[5:12] == ['--headless', '--fixed-fps', '60', '--script',
                'res://tests/m2_due_turn.gd', '--', '--temporary'] and
            re.fullmatch(r'--world-slot=check_[0-9a-f]{32}', cmd[12]) and
            cmd[13:] == ['--derived-cache=user://m2_due_turn_' + cmd[12].split('_')[-1],
                         '--check-evidence-dir=' + str(folder), '--lab-exclusive-runtime', '--lab-runtime-watch',
                         '--crowd-steps', '--spacing-lab', '--spacing-clock-replay', '--fixed-simulation',
                         '--m2-integrated', '--due-turn', '--ownership-' + mode], 'Wrong fixture')
    require(run['mode'] == mode and run['previous'] == previous and run['timeout'] == 150
            and run['required_text'] == 'FIXED_SIMULATION passed=true'
            and run['admission']['planned_report_bytes'] == 16 * 1024**2
            and run['engine_sha256'] == fixed.ENGINE and run['test_sha256'] == code[FILES[0]]
            and run['native_sha256'] == {k: v for k, v in pin['sources'].items() if k.endswith('.dll')},
            'Changed capture order, reservation or binary')


def decode_bodies(lines, packet, samples):
    size = packet['size']
    require(0 < size < 2**20 and len(samples) == len(packet['trials']) == 3, 'Bad body header')
    text = ''
    for line in lines:
        if line.startswith('DUE_BODIES '):
            _, offset, data = line.split(' ')
            require(int(offset) == len(text) and 0 < len(data) <= 8192 and len(text) < 2**21,
                    'Reordered body stream')
            text += data
    decoder = zlib.decompressobj()
    raw = decoder.decompress(base64.b64decode(text, validate=True), size + 1)
    require(decoder.eof and not decoder.unused_data and len(raw) == size and packet['digest'] == owner.digest(raw),
            'Changed body stream')
    # 18 binary32 values, joint type, layer, mask, mode, sleep and contact count.
    # Each contact has six binary32 values and two shape indices. Compare
    # bytes directly, including sign bits. There is no position tolerance.
    cursor = 0
    trials = []
    for (names, count, bound), sample in zip(packet['trials'], samples, strict=True):
        require(len(names) == len(set(names)) == 15 and names == packet['trials'][0][0]
                and count == sample['contacts'] and len(sample['states']) == 48, 'Different actors')
        frames = []
        visits = 0
        for _ in range(48):
            bodies = {}
            for name in names:
                require(cursor + 96 <= bound <= size, 'Truncated body')
                n, = struct.unpack_from('<i', raw, cursor + 92)
                require(-1 <= n <= 4, 'Invalid reported contact count')
                end = cursor + 96 + max(n, 0) * 32
                require(end <= bound, 'Truncated contact')
                bodies[name] = (raw[cursor:cursor+48], raw[cursor+48:cursor+72], raw[cursor+72:cursor+96],
                                tuple(raw[i:i+32] for i in range(cursor+96, end, 32)))
                visits += max(n, 0)
                cursor = end
            frames.append(bodies)
        require(visits == count and cursor == bound, 'Unmatched contacts or block')
        trials.append(frames)
    require(cursor == size, 'Unconsumed body data')
    return trials


def changes(a, b):
    """Count changed body observations. Sorting identifies permutations only."""
    counts = collections.Counter()
    first = {}
    changed_ticks = []
    affected = set()
    for i, (left, right) in enumerate(zip(a, b, strict=True)):
        require(list(left) == list(right), 'Changed body order')
        if left != right:
            changed_ticks.append(i)
        for name, old in left.items():
            current = right[name]
            for k, x, y in zip(('transform', 'velocity', 'flags_or_count', 'contacts'), old, current, strict=True):
                if x == y:
                    continue
                if k == 'contacts':
                    k = 'order' if sorted(x) == sorted(y) else 'different'
                    if len(x) == len(y) == 4:
                        counts['at_limit'] += 1
                    affected.add(name)
                counts[k] += 1
                first.setdefault(k, [i, name])
    return dict(counts=dict(counts), first=first, ticks=changed_ticks, limbs=sorted(affected))


def check_kernel(packet, mode):
    require(packet['version'] == 1 and not packet['worker_late'] and
            packet['pressure'] == [7, 1, 6, 1, 2, 1, 1, 28, 4, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0],
            'Incomplete pressure checks or late job')
    final = packet['kernel']
    marks = packet['marks']
    require(len(marks) == 15 and all(len(r) == 19 and min(r) >= 0 for r in [*marks, final])
            and all(a <= b for x, y in itertools.pairwise([*marks, final]) for a, b in zip(x[:17], y[:17])),
            'Invalid store counters')
    if mode == 'A':
        require(not any(final) and not any(map(any, marks)) and
                packet['description_reads'] == packet['description_hits'] == 0, 'Reference used the kernel')
        return
    require(final[:9] == [627, 336, 291, 0, 0, 0, 0, 90086, 336]
            and final[16:] == [291, 0, 0] and marks[-1][16:] == [0, 291, 491496]
            and packet['description_reads'] == 1 and packet['description_hits'] == 148,
            'Incorrect resource accounting')
    body, far, near, guards, denied, moved, gait = final[9:16]
    require(body == moved == far+near and 0 < near < body <= 24168 and guards == far == gait
            and denied <= guards, 'Unpaired native turn')
    previous = [0] * 19
    for i, row in enumerate(marks):
        n = 45 if i >= 12 else 26 if i % 6 == 0 else 44
        hit = 6 <= i < 12 or i >= 13
        require([row[j] - previous[j] for j in range(3)] == [n, n if hit else 0, 0 if hit else n]
                and row[17] == row[2] and row[18] % 12 == 0 and
                row[18] - previous[18] == (0 if hit else 12 * (row[7] - previous[7])),
                'Unexpected cold or warm request')
        previous = row


def service(rows, grants):
    require(len(rows) == len(grants), 'Incomplete service schedule')
    caps = []
    by_id = {}
    lag = []
    for row, grant in zip(rows, grants):
        action = row['action']
        size = row['restore_us']
        require((action == 'fit' and 1 <= grant <= 8) or
                (action == 'configure' and grant in (1, 4, 18)) or
                (action not in ('fit', 'configure') and grant == int(action == 'publish')),
                'Illegal service grant')
        if size > 750:
            lag.append(row['index'])
        if action == 'admit':
            require(not caps, 'Overlapping release windows')
        if row['corpse']:
            # Optimistic bound. Make the measured restoration work divisible
            # and available at admission, even before its real inputs exist.
            # Keep each physical publication tick, all other work and probes.
            baseline = m.qpc(row['step']) - size * m.design.SCALE
            require(baseline >= 0, 'Invalid restoration window')
            caps.append((size * m.design.SCALE, max(0, min(750*m.design.SCALE, m.LIMIT-baseline))))
        if action == 'publish':
            require(row['corpse'] not in by_id and caps, 'Duplicate publication')
            by_id[row['corpse']] = sum(have-need for need, have in caps)
            caps = []
    require(not caps and list(by_id) == fixed.IDS, 'Incomplete service replay')
    return dict(late=lag, peak=max(r['restore_us'] for r in rows), margin=by_id,
                fit_steps=sum(row['action'] == 'fit' for row in rows))


def read(folder, receipt, log):
    inputs = fixed.validate_process(receipt)
    r = fixed.read_tables(folder, receipt, log, inputs, False, calibration=False)
    lines = log.decode('utf-8-sig').splitlines()
    for k, token in [('domain', 'M2_DOMAIN'), ('ownership', 'OWNERSHIP')]:
        r[k] = json.loads(fixed.one(lines, token))
    r['label'] = receipt['mode']
    r['progress'] = m.decode_progress(lines, r['domain'], r['rows'])
    r['samples'] = [r['ownership']['first'], *r['domain']['fresh']]
    r['snapshots'] = [json.loads(v[10:]) for v in lines if v.startswith('RIG_FIRST ')]
    r['first'] = [json.loads(v[14:]) for v in lines if v.startswith('M2_FIRST_COST ')]
    return r


def collect():
    info, prior = archive()
    earlier = []
    for mode, entry in zip(m.PLAN, prior['captures'][3:], strict=True):
        folder, receipt, log = m.capture(entry)
        m.verify_inputs(receipt, prior['inputs'], 1, mode, [v['id'] for v in earlier])
        earlier.append(read(folder, receipt, log))
    old_inputs = receipt['fixed_inputs']
    previous = []
    runs = []
    for mode, entry in zip(m.PLAN, info['captures'], strict=True):
        folder, receipt, log = m.capture(entry)
        verify_run(receipt, info['inputs'], previous, mode, old_inputs)
        run = read(folder, receipt, log)
        extra = run['extra'] = json.loads(fixed.one(log.decode('utf-8-sig').splitlines(), 'DUE_PACKET'))
        check_kernel(extra, mode)
        run['body'] = decode_bodies(log.decode('utf-8-sig').splitlines(), extra, run['samples'])
        ref = runs[0] if runs else run
        m.verify_worlds(run['domain'], mode, earlier[0]['domain'])
        m.motion.match_work(run, earlier[0])
        m.motion.verify_binding(run, earlier[0])
        require(run['snapshots'] == earlier[0]['snapshots'] and len(run['snapshots']) == 60
                and run['hashes'] == ref['hashes'] and run['progress'] == ref['progress']
                and extra['grants'] == ref['extra']['grants']
                and run['meta']['hz'] == 10000000, 'Different outputs, progress or delivery')
        run['contacts'] = []
        for sample, initial, timing in zip(run['samples'], ref['samples'], run['first'], strict=True):
            c = m.contact(sample, initial, run['samples'][0], run['meta']['hz'])
            c.update(m.first_cost(timing, sample, run['meta']['hz']))
            c['sampling'] = sum(s['sample_us'] for s in timing['shapes'].values())
            c['cloud'] = sum(s.get('cloud_us', 0) for s in timing['shapes'].values())
            run['contacts'].append(c)
        runs.append(run)
        previous.append(entry[0])
    result = []
    for run in runs:
        d = m.summarize(run, runs[0])
        extra = run['extra']
        d['kernel'] = extra['kernel']
        d['disposal'] = extra['disposal']
        d['diff'] = []
        for i, (a, b) in enumerate(zip(runs[0]['body'], run['body'], strict=True)):
            delta = changes(a, b)
            hashes = zip(runs[0]['samples'][i]['states'], run['samples'][i]['states'], strict=True)
            require(delta['ticks'] == [j for j, (x, y) in enumerate(hashes) if x != y],
                    'Different body witness and state digest')
            d['diff'].append(delta)
        d['cross_space'] = changes(*run['body'][1:])
        seq = struct.unpack('<876i', base64.b64decode(extra['grants'], validate=True))
        d['service'] = {k: service(run['rows'][k], q) for k, q in
                        [('fixed', seq[:576]), ('ordinary', seq[576:])]}
        d['tail_alone'] = m.deadlines((step.key, step.tail) for kind, group in run['rows'].items()
                                      for i, row in enumerate(group) for step in [m.design.fixture_step(kind, i, row)])
        result.append(d)
    require(all(r['operations'] == result[0]['operations'] for r in result), 'Different work')
    natural = [[e['index'] for e in fixed.profile(r, 'ordinary')] for r in earlier]
    # The historical reader omits timed service. Here each compulsory grant,
    # input, output and publication is matched in both service blocks.
    matches = m.same_ticks(runs)
    ordinary = [r['rows']['ordinary'] for r in runs]
    aligned = [(i, group) for i, group in enumerate(zip(*ordinary, strict=True))
               if len({(row['action'], row['corpse'], row['awake'], fixed.work_key(row))
                       for row in group}) == 1]
    matches['ordinary'] = dict(compared=len(aligned), misses=[i for i, group in aligned
                                if all(m.qpc(row['step']) > m.LIMIT for row in group)])
    return dict(runs=result, prior=natural, matches=matches)


def tables(data):
    runs = list(zip(m.LABELS, data['runs'], strict=True))
    existing = m.tables(dict(live=data['runs'], matching=data['matches'], history={}, focus=[]))
    service_rows, costs, contacts, residuals = [], [], [], []
    for label, run in runs:
        for kind, prep in run['prep'].items():
            s = run['service'][kind]
            margins = list(s['margin'].values())
            service_rows.append([
                label, kind, s['fit_steps'], prep['install'], len(s['late']), s['peak'],
                sum(x > m.LIMIT for x in prep['activation']), sum(n < 0 for n in margins),
                m.design.us(min(margins))])
        for name, c, change in zip(('After service', 'Fresh 1', 'Fresh 2'), run['contacts'],
                                   run['diff'], strict=True):
            costs.append([label, name, c['sampling'], c['cloud'], c['install'], c['activation'],
                          c['total'], c['total'] - c['install'], f"{c['transfer']:.1f}"])
            counts = change['counts']
            contacts.append([label, name, c['contacts'], m.optional(c['divergence']),
                             *(counts.get(k, 0) for k in ('transform', 'velocity', 'flags_or_count',
                                                          'different', 'order', 'at_limit'))])
        v = run['metrics']['counts']
        residuals.append([label, v['host_callbacks'], v['scene'], v['server'], v['tail'],
                          m.design.us(run['tail_alone']['peak']), v['without_host_callbacks'],
                          run['owners']['service']['left']])
    return dict(step=existing['step'], blocks=existing['blocks'], scope=existing['scope'], cpu=existing['cpu'],
                service=fixed.table('Run|Block|Fit steps|Install µs|Restore >750|Peak restore µs|Late of 6|'
                                    'Insufficient windows|Worst spare µs', service_rows),
                activation=fixed.table('Run|Space|Sample|Cloud|Installation|Activation|Inner total|'
                                       'Without installation|Transfer', costs),
                contact=fixed.table('Run|Space|Contacts|First difference|Transforms|Velocities|Flags or count|'
                                    'Changed set|Order only|At four', contacts),
                residual=fixed.table('Run|Host + callbacks|Scene|Servers|Combined tail|Tail max µs|'
                                     'Free host + callbacks|Free saved service', residuals))


def verify_document(content, sections):
    for k, table in sections.items():
        begin = '<!-- turn:' + k + ' -->'
        end = '<!-- /turn:' + k + ' -->'
        require(content.count(begin) == content.count(end) == 1 and
                content.partition(begin)[2].partition(end)[0] == '\n' + table + '\n',
                'Different operation report ' + k)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--check', action='store_true')
    parser.add_argument('--json', action='store_true', help='include per-process observations and misses')
    args = parser.parse_args()
    evidence = collect()
    report = tables(evidence)
    if args.check:
        verify_document(m.DOC.read_text(encoding='utf-8'), report)
    if args.json:
        print(json.dumps(evidence, indent=2))
    elif not args.check:
        print('\n\n'.join(report.values()))
    else:
        last = evidence['runs'][-1]
        print(f"Verified AAB delivery, {last['kernel'][1]} exact shape reuses and 6,480 bone observations. "
              f"{last['metrics']['charged']['over']} candidate steps missed. Final comparison closed.")


if __name__ == '__main__':
    main()
