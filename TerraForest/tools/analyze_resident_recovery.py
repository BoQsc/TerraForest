# SPDX-License-Identifier: 0BSD
"""Verify one local M2.5 evidence set. Does not launch Godot or qualify M2."""
import argparse
import base64
from collections import Counter
import hashlib
import json
import math
import re
import struct

from analyze_resident_collision import BASE, QUIET, payload, require, totals
from retained_artifacts import digest, load_manifest, read_check_console

LABELS = ('A1', 'A2', 'W1', 'W2', 'B1', 'B2')
FLAGS = {'A': '--reference-recovery', 'W': '--witness-recovery', 'B': '--tf-resident-recovery'}
FIXED = ['--lab-exclusive-runtime', '--lab-runtime-watch', '--crowd-steps', '--spacing-lab',
         '--spacing-clock-replay', '--fixed-simulation', '--resident-lifetime',
         '--tf-world-residents', '--tf-collision-readiness']
HEADER = struct.Struct('<ii')
ENTRY = struct.Struct('<iii18f')
WORDS = struct.Struct('<21I')
LIMIT = 64  # Fixed width in the retained control and first-owner series.
ARENA = 960


def report_limits(rows, mode):
    """Check the server reservation separately from the retained game packet."""
    require(len(rows) == 15 and Counter(r[1] for r in rows) == {1:13, 16:2}, 'Changed rig')
    limits = {}
    for bone, shapes, ceiling in rows:
        expected = 4 if mode == 'A' else min(ARENA, 180 * shapes)
        require(0 <= bone < 59 and bone not in limits and ceiling == expected, 'Wrong report width')
        limits[bone] = ceiling
    return limits


def decode(encoded, full=True, limits=None):
    """Preserve each occurrence. A full buffer is never evidence of a complete set."""
    raw, at, result = base64.b64decode(encoded, validate=True), 0, {}
    while at < len(raw):
        require(at + HEADER.size <= len(raw), 'Partial body header')
        bone, count = HEADER.unpack_from(raw, at)
        at += HEADER.size
        require(0 <= bone < 59 and bone not in result, 'Wrong or duplicate bone')
        cap = LIMIT if limits is None else limits.get(bone, 0)
        require(0 <= count and (count < cap if full else count <= 4), 'Clipped or invalid count')
        end = at + count * ENTRY.size
        require(end <= len(raw), 'Partial contact')
        contacts = tuple(raw[i:i + ENTRY.size] for i in range(at, end, ENTRY.size))
        for contact in contacts:
            peer, local, other, *fields = ENTRY.unpack(contact)
            require(-3 <= peer < 59 and min(local, other) >= 0 and all(map(math.isfinite, fields)),
                    'Invalid contact')
        result[bone] = contacts
        at = end
    require(len(result) == 15 and (limits is None or result.keys() == limits.keys()), 'Missing member')
    require(sum(len(v) for v in result.values()) < ARENA, 'Whole packet is full')
    return result


def compare_frames(left, right):
    """Compare raw engine results before testing the ordered game output."""
    counts = dict(same=0, reordered=0, expanded=0, different=0, lost=0, added=0)
    changed = []
    for i, (a, b) in enumerate(zip(left, right, strict=True)):
        require(list(a) == list(b), 'Body order changed')
        for bone, points in a.items():
            peers = b[bone]
            if points == peers:
                counts['same'] += 1
                continue
            lost = sum((Counter(points) - Counter(peers)).values())
            added = sum((Counter(peers) - Counter(points)).values())
            counts['lost'] += lost
            counts['added'] += added
            category = 'different' if lost else ('expanded' if added else 'reordered')
            counts[category] += 1
            changed.append((i, bone, category, lost, added))
    return dict(**counts, changed=changed)


def check_delivery(raw, frames, suspend, limits=None):
    """Check the game's own ordered records against independent direct-state reads."""
    require(len(raw) == len(frames) and bool(frames), 'No delivery')
    start = frames[0][0]
    require(start > 0 and 0 < suspend <= len(raw)-4, 'Invalid suspension or starting tick')
    for i, (observed, (tick, frozen, fields)) in enumerate(zip(raw, frames, strict=True)):
        sleeping = suspend <= i < suspend + 3
        require(frozen == sleeping and tick == start + (suspend - 1 if sleeping else i),
                'Wrong contact lifetime')
        delivered = decode(fields, limits=limits)
        require(tuple(delivered) == tuple(observed), 'Reordered members')
        for bone, events in observed.items():
            # Never sort a capped control. This proof uses only an independent
            # high-capacity observation of the exact same solve as the packet.
            require(len(events) < (limits[bone] if limits else LIMIT) and
                    delivered[bone] == tuple(sorted(events, key=WORDS.unpack)),
                    'Invalid order, numbers or multiplicity')
        if sleeping:
            require(fields == frames[suspend-1][2], 'Replayed contacts while frozen')


def encoded_report(line, saved):
    """Reproduce the two existing digest inputs using only their four observable fields."""
    def array(payload):
        return struct.pack('<II', 28, len(payload)) + b''.join(payload)
    def integer(value):
        return struct.pack('<ii', 2, value)
    def item(raw):
        peer, local, other = struct.unpack_from('<iii', raw)
        tag = struct.pack('<I', 9)
        return array([tag + raw[12:24], tag + raw[24:36], integer(local), integer(other)])
    values = []
    for group in line.values():
        members = [item(contact) for contact in group]
        if saved:
            values.extend([integer(len(members)), *members])
        else:
            values.append(array(members))
    return array(values)


def verify_fingerprints(a, streams):
    for saved, (seq, records, column) in enumerate((
            (streams[0], a['states'][112:], 3), (streams[1], a['restore']['states'], 1))):
        for frame, fields in zip(seq, records, strict=True):
            require(hashlib.sha256(encoded_report(frame, saved)).hexdigest() == fields[column],
                    'Independent report differs from the original witness')


def validate_work(a, p, mode):
    r = a['restore']
    due = r['published']
    require(a['managed'] and a['instances'] == 40 and len(a['states']) == 160
            and all(len(row) == 4 for row in a['states']) and len(a['costs']) == 161
            and a['events'] == [['death',112,False,False,59],['available',130,False],['available',133,True]]
            and len(r['states']) == 12 and 2 < due <= 131 and r['pending'] == due-1
            and len(r['steps']) == len(p['service']) == len(p['phases']) == due+13
            and len(p['live']) == 48 and len(p['restored']) == 12 and p['mode'] == mode
            and a['qpc'] > 0 and a['slides'] > 0 and a['contacts'] == p['live_count'] > 0
            and p['restored_count'] > 0, 'Incomplete workload')
    for i, stage in enumerate(p['phases']):
        hidden = i != 1 and i < due
        require(stage[:4] == [i, int(hidden), int(due <= i < due+12),
                              int(i != 1 and not due+3 <= i < due+6)]
                and len(stage) == (13 if hidden else 4), 'Early or delayed publication')
    own = r['ownership']
    require(not own['fault'] and not own['open'] and own['active'] == 0
            and own['admitted'] == own['released'] == 4 and own['canceled'] == own['restored'] == 1
            and own['suspended'] == 2 and own['woken'] == 3, 'Wrong lifetime counts')
    require(a['slides'] == 616 and a['ownership']['turns'] == own['turns'] == 273 and
            own['completed'] == a['ownership']['completed'] + len(r['steps']) and
            own['physical'] == 56 and own['activated'] == own['deaths'] == 1, 'Altered work')
    require([row[0] for row in p['saved_memory']] == [1, due, due+12] and
            all(len(memory) == 4 and len(engine) == 3 and min(memory + engine) >= 0
                for _, memory, engine in p['saved_memory']), 'Missing memory observations')
    if mode == 'B' or 'native_rows' in p:
        require(len(p['native_rows']) == len(p['phases']) and
                all(row[0] == step[0] and bool(row[1]) == bool(step[1]) and row[2] == step[2]
                    for row,step in zip(p['native_rows'],p['phases'],strict=True)), 'Admission mismatch')
    require(all(re.fullmatch('[a-f0-9]{64}', code)
                for row in [*a['states'], *r['states'], [r['save'], r['handoff']]] for code in row),
            'Missing or invalid fingerprint')
    limits = report_limits(p['report_limits'], mode) if 'report_limits' in p else None
    streams = []
    for name in ('live', 'restored'):
        stream = [decode(s, mode != 'A', limits) for s in p[name]]
        require(sum(len(row) for f in stream for row in f.values()) ==
                p['live_count' if name == 'live' else 'restored_count'], 'Missing observations')
        streams.append(stream)
    verify_fingerprints(a, streams)
    require(max(len(row) for seq in streams for f in seq for row in f.values()) == p['peak_contacts'],
            'Contact peak differs')
    if mode == 'B':
        require(len(p['frames']) == 2 and p['frames'][0][-1][0] == a['ownership']['last'] - 1
                and p['frames'][1][-1][0] == own['last'] - 1, 'Packet belongs to a different step')
        check_delivery(streams[0], p['frames'][0], 18, limits)
        check_delivery(streams[1], p['frames'][1], 3, limits)
        fresh = [f for stream,start in zip(streams,(18,3),strict=True)
                 for i,f in enumerate(stream) if not start <= i < start+3]
        counts = [sum(map(len, f.values())) for f in fresh]
        require(p['audit']['points'] == sum(counts), 'Wrong fresh count')
        if limits:
            require(p['audit']['packet_peak'] == max(counts), 'Wrong packet peak')
        check_lifetime(p, due)
    else:
        require(not p['audit'] and not p.get('grants') and not any(p.get('frames', [])), 'Control ran recovery')
    return streams


def check_lifetime(p, due):
    stats = p['audit']
    require(stats['attached'] == stats['retired'] == 2 and stats['incomplete'] == 0
            and stats['frames'] == 54 and stats['paused'] == 6 and stats['frozen'] == stats['resumed'] == 3
            and stats['maximum'] == p['peak_contacts'], 'Stale or incomplete rig')
    grants = p['grants']
    require(len(grants) == due-2 and grants[-1][2] == 'publish'
            and all(g[:2] == [k+2,k] for k,g in enumerate(grants, 1)), 'Wrong grant sequence')
    extra = p['integrity']
    owner, rig = extra['owner'], extra['physical']
    expanded = 'report_limits' in p
    if expanded:
        require(extra['edges'] and stats['packet_capacity'] == ARENA and stats['report_slots'] == 4260
                and 0 < stats['packet_peak'] < ARENA
                and all(stats[k] == rig[k] == 0 for k in ('clipped','exhausted','ambiguous')),
                'Invalid wake boundary, active edit or packet bounds')
    generations = extra['generations']
    require(len(generations) == len(set(generations)) == 3 + expanded
            and extra['canceled'] == ['withdrawn'] + ['stale admission'] * (1 + expanded)
            and not owner['active'] and not owner['fault'] and owner['admitted'] == owner['released'] == 7 + expanded
            and owner['restored'] == 2 and owner['canceled'] == 3 + expanded
            and rig['incomplete'] == 0 and rig['removed'] == 1 + expanded
            and rig['frozen'] == rig['resumed'] == 5 + expanded,
            'Invalid cancellation, replacement or edited membership')


def checked_capture(entry):
    stamp, receipt_hash, console_hash = entry
    require(re.fullmatch(r'\d{8}T\d{12}Z', stamp), 'Expected a check ID')
    folder = BASE / stamp
    require(digest(folder/'run.json') == receipt_hash, 'Receipt changed')
    log = read_check_console(folder)
    require(hashlib.sha256(log).hexdigest() == console_hash, 'Console changed')
    run = json.loads((folder/'run.json').read_bytes())
    require(run['utc'] == stamp, 'Mislabeled capture')
    return stamp, run, log


def reading(entry, preceding, mode):
    stamp, run, log = checked_capture(entry)
    folder = BASE / stamp
    pin, r, cmd = run['fixed_inputs'], run['result'], run['command']
    require(run['utc'] == stamp and run['previous'] == preceding and run['mode'] == mode
            and run['scope'] == 'resident_recovery' and run['verified_after']
            and r['passed'] and r['private_desktop'] and r['runtime_slot']['qualified']
            and not r['diagnostics'] and r['exit_code'] == 0, 'Unqualified process')
    power = r['process_observer']
    require(power['passed'] and len(power['rows']) >= 2 and
            all(row[1:3] == [1, QUIET] for row in power['rows']), 'Different power conditions')
    token = re.fullmatch(r'--world-slot=check_([0-9a-f]{32})', cmd[12])
    require(cmd[1:5] == ['--path',str(BASE.parents[1]),'--log-file',str(folder/'engine.log')]
            and cmd[5:12] == ['--headless','--fixed-fps','60','--script',
                               'res://tests/resident_recovery.gd','--','--temporary']
            and token and cmd[13] == '--derived-cache=user://resident_recovery_' + token[1]
            and cmd[14] == '--check-evidence-dir=' + str(folder)
            and cmd[15:] == FIXED + [FLAGS[mode]], 'Unrecognized workload')
    require(r['launch_inputs']['sha256'] == hashlib.sha256(json.dumps(pin,sort_keys=True).encode()).hexdigest()
            and run['engine_sha256'] == pin['engine']
            and run['test_sha256'] == pin['resident']['tests/resident_recovery.gd'], 'Input drift')
    console = log.decode('utf-8-sig')
    require('RESIDENT_RECOVERY passed=true' in console, 'Failed check')
    a, p = payload(console,'RESIDENT_RESULT '), payload(console,'RECOVERY_RESULT ')
    return (pin,cmd[0]), (a,p,validate_work(a,p,mode))


def differences(left, right):
    a, p, x = left
    b, q, y = right
    def changed(src, dst, index):
        return [i for i,(u,v) in enumerate(zip(src,dst,strict=True)) if u[index]!=v[index]]
    sr, tr = a['restore'], b['restore']
    flags = [k for k in ('events','slides','instances','ownership') if a[k]!=b[k]]
    flags += [k for k in ('save','identity','handoff') if sr[k]!=tr[k]]
    for j,key in enumerate(('lead','other','solver')):
        if changed(a['states'],b['states'],j):
            flags.append(key)
    if changed(sr['states'],tr['states'],0):
        flags.append('restored_solver')
    active = compare_frames(x[0],y[0])
    restored = compare_frames(x[1],y[1])
    packets = None
    if p['mode'] == q['mode'] == 'B':
        packets = p['frames'] == q['frames']
        if p.get('report_limits') != q.get('report_limits') or p['integrity']['generations'] != q['integrity']['generations']:
            flags.append('binding')
    return dict(other_changes=flags, delivery_matches=sr['published']==tr['published'],
                phases_match=p['phases']==q['phases'], grants_match=p.get('grants')==q.get('grants'),
                original_live=changed(a['states'],b['states'],3),
                original_restored=changed(sr['states'],tr['states'],1),
                live=active, restored=restored, matching_packets=packets)


def cost(sample):
    a,p,_ = sample
    live, restored, host = a['costs'], a['restore']['steps'], p['service']
    hz, due = a['qpc'], a['restore']['published']
    def one(rows, i):
        return totals([rows[i]], hz)
    prep = host[3:due+1]
    wall = dict(live=totals(live,hz), restore=totals(restored,hz), service=totals(host,hz),
                admit_live=one(live,0), death=one(live,112),
                prepare=totals(prep,hz), admission=one(host,2), cancellation=one(restored,1),
                live_suspend=one(live,130), live_wake=one(live,133), publish=one(restored,due),
                saved_suspend=one(restored,due+3), saved_wake=one(restored,due+6), release=one(restored,-1))
    return dict(published=due, pending=a['restore']['pending'], work=wall,
                host_over_750=sum(row[0]*1_000_000>750*hz for row in prep),
                slowest_host_index=3+max(range(len(prep)),key=lambda i:prep[i][0]),
                restore_over=[i for i,row in enumerate(restored) if row[0]*1000>3*hz],
                live_over=[i for i,row in enumerate(live) if row[0]*1000>3*hz],
                audit=p['audit'], peak_process=max(a['memory'][1], *(v[1][1] for v in p['saved_memory'])),
                peak_engine=a['engine_peak'], memory_at_publication=p['saved_memory'][1],
                canceled_and_released=[p['saved_memory'][0],p['saved_memory'][-1]],
                integrity=totals(p['integrity']['steps'],hz) if p.get('integrity') else None,
                integrity_over=[i for i,row in enumerate(p.get('integrity',{}).get('steps',[]))
                                if row[0]*1000 > 3*hz],
                counts=[p['live_count'],p['restored_count'],p['peak_contacts']],
                signatures=[a['restore']['save'],a['restore']['handoff']],
                cleaner_us=p.get('clean_us'), grants=p.get('grants'),
                service_over=[(i, round(row[0]*1e6/hz,1)) for i,row in enumerate(host)
                              if 3 <= i <= due and row[0]*1_000_000 > 750*hz],
                pending_unchanged=sum(len(row)==13 and row[10] and row[4:]==p['phases'][i-1][4:]
                                      for i,row in enumerate(p['phases']) if i),
                hull_pending=sum(len(row)==13 and row[10] for row in p['phases']))


def analyze(entries):
    require(len(entries) in (4,6), 'Need two controls, two wide observations and optionally two owners')
    records = {}
    seen = []
    first = None
    for label,entry in zip(LABELS[:len(entries)],entries,strict=True):
        require(entry[0] not in seen, 'Duplicate run')
        key, record = reading(entry,seen,label[0])
        if first is None:
            first = key
        require(first == key, 'Inputs differ')
        records[label] = record
        seen.append(entry[0])
    pairs = {l+'_'+r:differences(records[l],records[r]) for i,l in enumerate(records)
             for r in list(records)[i+1:]}
    return dict(ids=seen,unscored=True,comparisons=pairs,
                work={k:cost(v) for k,v in records.items()})


def archive_entries(stage):
    require(stage in ('controls','first','edges','capacity','owner'), 'Unknown stage')
    name = 'resident-recovery-'+stage+'-20261216.archive.json'
    manifest = load_manifest(BASE.parent/'retained_artifacts'/name)
    info = manifest['provenance']
    require(info['owner'] == 'resident-recovery' and info['scored'] is False, 'Wrong owner')
    members = {row['path']:row['sha256'] for row in manifest['files']}
    captures = info['captures']
    require(captures and len(set(v[0] for v in captures)) == len(captures), 'Duplicate capture')
    for stamp, receipt_hash, _ in captures:
        require(members.get(f'reports/checks/{stamp}/run.json') == receipt_hash, 'Unknown receipt')
    return captures, members


def entries(stage):
    require(stage in ('controls','first','owner'), 'Expected a full series')
    captures, _ = archive_entries(stage)
    needed = 4 if stage == 'controls' else 6
    require(len(captures) >= needed, 'Incomplete series')
    return captures[:needed]


def read_world(stage, index, mode, passed):
    captures, members = archive_entries(stage)
    stamp, run, log = checked_capture(captures[index])
    result = run['result']
    cmd = run['command']
    require(cmd[5:12] == ['--headless','--max-fps','60','--script',
                          'res://tests/zombie_ragdoll_reactivation.gd','--','--temporary'] and
            cmd[14:] == ['--check-evidence-dir=' + str(BASE/stamp), *FIXED[:2], '--forest',
                        '--gameplay-construction','--no-zombies','--tf-world-residents',
                        '--tf-collision-readiness', FLAGS[mode]] and
            run['test_sha256'] == members['tests/zombie_ragdoll_reactivation.gd'] and
            result['passed'] is passed and result['exit_code'] == int(not passed) and
            result['private_desktop'] and result['runtime_slot']['qualified'], 'Wrong world replay')
    lines = log.decode('utf-8-sig').splitlines()
    phases = [json.loads(row.split(' ',1)[1]) for row in lines if row.startswith('REACTIVATION ')]
    pushes = [int(row.split()[1]) for row in lines if row.startswith('PUSH_CONTACTS ')]
    require(len(phases) == len(set(p['phase'] for p in phases)) == 15 and
            len(pushes) == 3 and min(pushes) > 0 and
            all(p['finite'] and p['joints_intact'] and p['anchor_error'] < .08 and
                p['linear'] < 12 and p['angular'] < 120 and p['radius'] < 2.5
                and p['final']['joints'] == 14 for p in phases) and phases[-1]['final']['sleeping'] == 15
            and '[TerrainRewrite] Temporary test world: save skipped' in lines,
            'Incomplete interactions or physical failure')
    marker = 'RECOVERY_WIDTH ' if mode == 'W' else 'RESIDENT_RECOVERY_WORLD '
    witness = payload(log.decode('utf-8-sig'), marker)
    if mode == 'B':
        ledger = witness['ledger']
        c = witness['contacts']
        require(ledger['admitted'] == ledger['released'] == c['attached'] == c['retired'] == 2
                and ledger['restored'] == 1 and not ledger['fault'] and not ledger['open']
                and ledger['active'] == 0 and c['frozen'] == c['resumed'] == 3
                and witness['lease']['grants'] == 73 and witness['lease']['last'] == 'publish'
                and witness['source_bytes'] == 1328, 'Wrong world lifetime')
    return dict(id=stamp, witness=witness, pushes=pushes, phases=phases,
                passed=sum(l.startswith('PASS ') for l in lines),
                failures=[l[5:] for l in lines if l.startswith('FAIL ')],
                peak_private=result['resources']['peak_private_commit_bytes'])


def check_worlds():
    early = read_world('first', 6, 'B', False)
    inputs = read_world('edges', 0, 'W', True)
    sized = read_world('capacity', 1, 'B', False)
    final = read_world('owner', 6, 'B', True)
    initial = early['witness']['contacts']
    seen = inputs['witness']
    second = sized['witness']['contacts']
    complete = final['witness']['contacts']
    require(initial['maximum'] == 64 and initial['incomplete'] > 0 and
            seen['full'] == 0 and seen['total_peak'] > 64 and
            max(row[1] for row in seen['bodies'].values()) > 64 and
            second['clipped'] == second['exhausted'] == 0 and second['ambiguous'] > 0
            and second['ambiguous'] == second['incomplete'], 'Failure evidence changed')
    require(complete['incomplete'] == complete['ambiguous'] == complete['clipped'] == complete['exhausted'] == 0
            and complete['packet_peak'] < complete['packet_capacity'] == ARENA
            and complete['report_slots'] == 4260 and complete['frames'] > 4000
            and not final['failures'], 'Incomplete world observation')
    require(complete['seams'] == 3 and complete['patch_a'] == [784,1312,16] and
            complete['patch_b'] == [800,1312,16], 'Bad patch key order')
    require(inputs['phases'] == sized['phases'] == final['phases'] and
            inputs['pushes'] == sized['pushes'] == final['pushes'] == [20,125,231],
            'The recorded wide-input interaction summaries differ')
    return inputs, sized, final


def condensed(sample):
    """Report times without crediting nested service or already included observations twice."""
    w = sample['work']
    prep, host, live, restore = (w[k] for k in ('prepare', 'service', 'live', 'restore'))
    return (
        [str(sample['published']), str(prep['count']), str(sample['hull_pending']),
         ' / '.join(map(str, sample['counts'])), str(sample['host_over_750']),
         f"{prep['maximum_ns']/1e6:.4f}", str(sample['slowest_host_index'])],
        [*(f"{w[k]['elapsed_ns']/1e6:.4f}" for k in
            ('admit_live', 'death', 'live_suspend', 'live_wake', 'cancellation',
             'admission', 'publish', 'saved_suspend', 'saved_wake', 'release'))],
        [*(f"{v['elapsed_ns']/1e6:.4f}" for v in (live, restore, host)),
         f"{live['maximum_ns']/1e6:.4f} / {restore['maximum_ns']/1e6:.4f}",
         f"{live['over_3_ms']} / {restore['over_3_ms']}"],
    )


def costs(data):
    headings = [
        ('Publish', 'Service calls 3 to publish', 'Hull pending', 'Live / saved / peak points',
         'Over 750 µs', 'Max service ms', 'At offset'),
        ('Admit live', 'Die', 'Suspend', 'Wake', 'Cancel', 'Request', 'Publish', 'Freeze save',
         'Wake save', 'Release'),
        ('Live ms', 'Reload ms', 'Within reload, host ms', 'Live / reload max ms',
         'Over 3 ms, live / reload'),
    ]
    blocks = [[heading] for heading in headings]
    for name, sample in data['work'].items():
        for rows, values in zip(blocks, condensed(sample), strict=True):
            rows.append([name, *values])
    cpu = [[('Interval', 'Main / worker Mcycles', 'Main / worker CPU ms',
             'Net nodes / bytes / objects', 'Process / engine peak MiB')]]
    for name, sample in data['work'].items():
        for kind in ('live', 'restore', 'service'):
            w = sample['work'][kind]
            net = w['net_nodes_bytes_objects']
            cpu[0].append([name, kind, f"{w['main_cycles']/1e6:.3f} / {w['pool_cycles']/1e6:.3f}",
                           f"{w['main_cpu_100ns']/1e4:.3f} / {w['pool_cpu_100ns']/1e4:.3f}",
                           ' / '.join(f'{v:,}' for v in net) if net else '—',
                           f"{sample['peak_process']/2**20:.2f} / {sample['peak_engine']/2**20:.2f}"
                           if kind == 'live' else '—'])
    return blocks + cpu


def comparison_table(data):
    head = ('Raw live', 'Raw restored', 'First visible', 'Service phases', 'Ordered game packets')
    rows = [head]
    for label, pair in data['comparisons'].items():
        row = [label.replace('_', ' / ')]
        for field in ('live', 'restored'):
            result = pair[field]
            row.append(' / '.join(str(result[k]) for k in ('same','reordered','expanded','different')))
        for field in ('delivery_matches','phases_match','matching_packets'):
            value = pair[field]
            row.append('—' if value is None else ('Same' if value else 'Differ'))
        rows.append(row)
    return rows


def owner_table(data):
    rows = [('Fresh frames / points','Peak per rig','Contact total / peak µs','Freeze / wake total µs',
             'Head build µs','Additional functional steps','Working memory per rig B')]
    for label, sample in data['work'].items():
        audit = sample['audit']
        if not audit:
            continue
        rows.append([label, f"{audit['frames']} / {audit['points']:,}", str(audit.get('packet_peak','—')),
                     f"{audit['collect_us']:,} / {audit['max_us']}",
                     f"{audit['freeze_us']} / {audit['wake_us']}",
                     f"{sample['cleaner_us']:,}", str(sample['integrity']['count']),
                     f"{audit['bytes_per_rig_limit']:,}"])
    return rows


def tables(data):
    def row(fields):
        return '| ' + ' | '.join(fields) + ' |'
    blocks = []
    for head, *rows in [*costs(data), owner_table(data), comparison_table(data)]:
        if not rows:
            continue
        label = 'Pair' if head[0] == 'Raw live' else 'Run'
        require(all(len(r) == len(head)+1 for r in rows), 'Invalid row')
        lines = [row([label,*head]), '|' + '---|' * (len(head)+1), *(row(r) for r in rows)]
        blocks.append('\n'.join(lines))
    return '\n\n'.join(blocks)


def verify_semantics(data):
    """Validate the positive claims separately from the original parity gate."""
    require(data['unscored'] is True and list(data['work']) == list(LABELS[:len(data['ids'])]),
            'Unrecognized series')
    for label, result in data['comparisons'].items():
        left, right = label.split('_')
        require(not result['other_changes'], label + ' has other changes')
        for component in ('live', 'restored'):
            comparison = result[component]
            if left[0] != 'A':
                require(comparison['lost'] == comparison['added'] == 0,
                        label + ' lost or added contact input')
            elif right[0] != 'A':
                require(comparison['lost'] == 0, label + ' omitted control contacts')
        if left[0] == 'B':
            require(result['delivery_matches'] and result['phases_match'] and result['grants_match']
                    and result['matching_packets'], 'The owner did not repeat exactly')
    for label, row in data['work'].items():
        if label[0] == 'B':
            expected = (['configure_' + str(j) for j in range(6)] +
                        ['configure_6']*17 + ['configure_7', 'pose'])
            units = [v[2] for v in row['grants']]
            if row['audit'].get('packet_capacity'):
                require(row['integrity']['count'] == 233, 'Incomplete challenge')
            require(units[:25] == expected and units[-1] == 'publish'
                    and Counter(units[25:-1]) == Counter(install=13, hand=32, sample=1, clean=1)
                    and row['published'] == 75, 'Different preparation units')


def parity_failures(data):
    """The adoption rule compares against both original controls, including raw order."""
    failures = []
    for label in ('A1_A2','A1_B1','A1_B2','A2_B1','A2_B2','B1_B2'):
        v = data['comparisons'][label]
        for field in ('delivery_matches','phases_match'):
            if not v[field]:
                failures.append(label + '/' + field)
        for field in ('original_live','original_restored','other_changes'):
            if v[field]:
                failures.append(label + '/' + field)
        for field in ('live','restored'):
            if v[field]['changed']:
                failures.append(label + '/raw_' + field)
    for name in ('B1','B2'):
        for field in ('host_over_750','live_over','restore_over','integrity_over'):
            if data['work'][name][field]:
                failures.append(name + '/' + field)
    return failures


def historical_selection():
    """Replay witnesses for all original contact hashes. No simulation input uses this mapping.

    Each listed sequence indexes the larger W1 report for one bone in the
    same sample. Only the four fields covered by the old hash are inferable.
    """
    import analyze_resident_collision as cold
    manifest = load_manifest(BASE.parent/'retained_artifacts'/'collision-readiness-owner-20261216.archive.json')
    ids = manifest['provenance']['captures'][:3]
    checksums = {row['path']: row['sha256'] for row in manifest['files']}
    require(all(checksums['reports/checks/'+s+'/run.json'] == digest(BASE/s/'run.json') for s in ids),
            'Changed collision receipt')
    require(manifest['provenance']['owner'] == 'collision-readiness' and
            not manifest['provenance']['scored'], 'Unrecognized M2.4 evidence')
    receipts = entries('controls')
    pins, records = [], []
    for i, receipt in enumerate(receipts):
        key, record = reading(receipt, [v[0] for v in receipts[:i]], LABELS[i][0])
        pins.append(key)
        records.append(record)
    require(all(pin == pins[0] for pin in pins), 'Observation inputs differ')
    ref, _, original = records[0]
    expanded = records[2][2]
    for group, other in zip(expanded, records[3][2], strict=True):
        comparisons = compare_frames(group, other)
        require(not comparisons['added'] and not comparisons['lost'], 'Different uncapped observations')
    # Stored, reproducible witnesses for the changed *historical* samples.
    # These can never be used to pass the runtime equivalence gate.
    live = [(0,1,2,4), (3,1,2,4), (3,1,2,4), (7,1,2,3), (7,1,2,3),
            (0,1,6,2), (0,1,3,2), (0,1,3,2), (0,1,3,2)]
    patches = {(0,22+i,4): values for i,values in enumerate(live)}
    for i in range(6):
        patches[1,i,16] = (17,19,20,21)
        patches[1,i,6] = (2,1,3,4)
    for i, last in enumerate((6,5,5), 6):
        patches[1,i,2] = (0,1,2,last)
    candidate = [[report.copy() for report in stream] for stream in original]
    for (saved,i,bone), sequence in patches.items():
        wide = expanded[saved][i][bone]
        require(len(set(sequence)) == len(sequence) == len(original[saved][i][bone]) == 4 and
                0 <= min(sequence) <= max(sequence) < len(wide), 'Unobserved or reused contact index')
        candidate[saved][i][bone] = tuple(wide[k] for k in sequence)
    keys = []
    for i, (stamp, mode) in enumerate(zip(ids, 'AAB', strict=True)):
        key, (a, _) = cold.read(stamp, ids[:i], mode)
        keys.append(key)
        require(key[0]['engine'] == pins[0][0]['engine'] and
                [r[:3] for r in ref['states']] == [r[:3] for r in a['states']] and
                [r[0] for r in ref['restore']['states']] == [r[0] for r in a['restore']['states']] and
                all(a['restore'][k] == ref['restore'][k] for k in ('identity','save','handoff')),
                'Historical motion, input or save differs')
        verify_fingerprints(a, (candidate[0] if i == 2 else original[0],
                                candidate[1] if i == 0 else original[1]))
    require(keys[0] == keys[1] == keys[2], 'M2.4 inputs differ')
    def projected(stream):
        # Peer identity, impulse, velocity and point on the other body
        # were not in the old reports. Never infer them from a hash.
        return [{b: tuple(v[4:36] for v in group) for b,group in sample.items()} for sample in stream]
    results = [compare_frames(projected(x),projected(y)) for x,y in zip(original,candidate,strict=True)]
    return dict(ids=ids, observations=3*(48+12), live=results[0], saved=results[1])


def check_historical(result):
    live, saved = result['live'], result['saved']
    require(result['observations'] == 180 and live['same'] == 711 and live['reordered'] == 5 and
            live['different'] == live['added'] == live['lost'] == 4 and
            saved['same'] == 165 and saved['reordered'] == 0 and saved['different'] == 15 and
            saved['added'] == saved['lost'] == 27 and
            [(i,b) for i,b,*_ in live['changed']] == [(i,4) for i in range(22,31)] and
            [(i,b) for i,b,*_ in saved['changed']] ==
                [(i,b) for i in range(6) for b in (16,6)] + [(i,2) for i in range(6,9)],
            'Historical differences changed')


def check_document(data, text):
    start, end = '<!-- resident-recovery -->', '<!-- /resident-recovery -->'
    require(text.count(start) == text.count(end) == 1 and
            text.partition(start)[2].partition(end)[0] == '\n' + tables(data) + '\n',
            'Changed recovery tables')
    require(len(data['ids']) == len(LABELS) and
            all(text.count(f'* {role} `{stamp}`') == 1 for role,stamp in
                zip(LABELS, data['ids'], strict=True)), 'Changed recovery receipts')
    require(parity_failures(data) and '**Adoption blocked.**' in text, 'Do not promote a component result')


def run():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--stage', choices=('controls','first','owner'), default='owner')
    parser.add_argument('--check', action='store_true', help='verify the recorded component tables')
    parser.add_argument('--tables', action='store_true', help='format concise component tables')
    args = parser.parse_args()
    if args.check and args.stage != 'owner':
        parser.error('Only the complete series can check the document')
    data = analyze(entries(args.stage))
    verify_semantics(data)
    if args.check:
        check_historical(historical_selection())
        check_worlds()
        doc = BASE.parents[1] / 'docs/RUNTIME_M2_RECOVERY.md'
        check_document(data, doc.read_text(encoding='utf-8'))
        print('Verified the recovery evidence. Original parity and cost gates remain blocked. Unscored.')
    elif args.tables:
        print(tables(data))
    else:
        if len(data['ids']) == len(LABELS):
            data['adoption_blockers'] = parity_failures(data)
        print(json.dumps(data, indent=2))


if __name__ == '__main__':
    run()
