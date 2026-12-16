# SPDX-License-Identifier: 0BSD
"""Verify the bounded actor witnesses and cross-tick scheduler calibration. Offline only."""
import argparse
from collections import Counter
import json
from pathlib import PureWindowsPath
import re
import sys

import actor_witness as w
import analyze_engine_job_clock as engine
import analyze_fixed_simulation as fixed
import engine_job_records as rec
import measure_job_calibration as bench

require, table, sha = fixed.require, fixed.table, engine.sha
ROOT = fixed.ROOT
DOCUMENT = ROOT/'docs/RUNTIME_ACTOR_DIVERGENCE.md'
LABELS = ('S1', 'S2', 'P1', 'P2', 'C')
SCRIPT = 'res://tests/fixed_actor_witness.gd'
OWNER = '9245fbab5700da97433baae42aa65dad2393c640ff2c79e5282f3cbc8e23bf0d'
CAPTURES = {
    'S1': ('20261216T150916098952Z',
           'a8d8a70a451aaa14107c07aa7a8a4dd250aae9e19f7859fcbb823d22bef96b87',
           'fb47fa0dab67a091b13ba0f5dcc2d2663166df5cc2939b3e06207e2a60d3d3df'),
    'S2': ('20261216T151102344650Z',
           'a8c65e7651abce04d56cb5abc909c080f31cde89f822f4884f8f14e2917a503a',
           '41154f5df4d497813978c88983ee3f6741f7f833281f94e5882433664f5fb1a6'),
    'P1': ('20261216T151157788968Z',
           '06a36de7746e4aa5b57c62e897d8de77565efed4066836ffa8a49e5e396857e6',
           'fdcf77a09bfaae10d6706ad6f3f0df0a1628d268b5a8e21d7d5a5fca42b5e379'),
    'P2': ('20261216T151241175362Z',
           'c14d248344b08c4d805fa3032c92e50f98ee43802ed9e2237b0c06574d2d85d5',
           '913a2c90d23488dcf03518b6f95e1f32e92ebfdc9b2e1a3e2e8aec250b4ad450'),
    'C': ('20261216T151315541032Z',
           '028b76ce088d1d881e3dbe91eba7e5ba766e5eb0ce96ce026ff2af35939ff023',
           '1c4ec583f7736c025ce889dd82bbb4c6b1462e76ade0295aaf3becc053c8458e'),
}
BUILD = '37e1704c79c743e8de6941b4dad61ae81ed714459446e2daba67c5bae5944222'
BUILD_ARCHIVE = 'm2-actor-identity-20261216.archive.json'
REPORT_BYTES = 16*2**20


def validate_launch(m, label, name, reference):
    """The harness extends the old script. Every previously pinned input must still match."""
    identity = fixed.validate_process(m)
    pin = dict(m['fixed_inputs'])
    witness = pin.pop('witness')
    full = label == 'C'
    steam = label in ('S1','S2')
    expected = dict(reference)
    earlier = expected.pop('observation')
    expected['engine'] = earlier['reference']
    executable = pin['engine']
    if not steam:
        obs = pin.pop('observation')
        build = obs['build']
        require(obs['reference'] == fixed.ENGINE and obs['marker'] == earlier['marker']
                and obs['source'] == build['release'] == engine.RELEASE
                and obs['launcher'] == earlier['launcher'] and executable != fixed.ENGINE
                and obs['raw_limit'] == rec.LIMIT and obs['temporary_allowance'] == 4*2**30
                and build['engine'] == executable and build['owner'] == OWNER
                and build['sources'] == earlier['build']['sources']
                and build['arguments'] == earlier['build']['arguments']
                and build['marker'] == earlier['build']['marker'], 'Unmatched private build')
        pin['engine'] = obs['reference']
    require(label in LABELS and m['mode'] == label and m['utc'] == name and pin == expected
            and witness['length'] == w.TICKS and witness['prior'] == engine.CAPTURES['C'][1]
            and witness['scope'] == ('full' if full else 'prefix')
            and all(fixed.sha(witness[k]) for k in ('script','launcher','retention'))
            and m['test_sha256'] == witness['script'] and m['engine_sha256'] == executable
            and m['native_sha256'] == {k:v for k,v in pin['sources'].items() if k.endswith('.dll')}
            and m['raw_reservation'] == (rec.LIMIT if full else 0)
            and ('ownership' in m) == full and m['external_before']+m['raw_reservation'] <= 4*2**30
            and m['admission']['planned_report_bytes'] == REPORT_BYTES, 'Unexpected actor fixture')
    cmd = m['command']
    require(cmd[1:3] == ['--ignore-error-breaks','--remote-debug'] and
            re.fullmatch(r'tcp://127\.0\.0\.1:[1-9][0-9]{0,4}', cmd[3])
            and int(cmd[3].rsplit(':',1)[1]) <= 65535
            and cmd[4] == '--path' and cmd[6] == '--log-file'
            and cmd[8:15] == ['--headless','--fixed-fps','60','--script',SCRIPT,'--','--temporary']
            and re.fullmatch('--world-slot=check_[0-9a-f]{32}', cmd[15])
            and cmd[16] == '--derived-cache=user://fixed_actor_witness_'+cmd[15].split('_')[-1]
            and cmd[17] == '--check-evidence-dir='+str(PureWindowsPath(cmd[7]).parent)
            and PureWindowsPath(cmd[7]).name == 'engine.log' and PureWindowsPath(cmd[7]).parent.name == name
            and cmd[18:] == ['--lab-exclusive-runtime','--lab-runtime-watch','--crowd-steps',
                              '--spacing-lab','--spacing-clock-replay','--fixed-simulation',
                              '--fixed-calibration','--fixed-jobs','--server-brackets',
                              '--actor-witness='+witness['scope']] + (['--engine-job-clock=C'] if full else []),
            'Wrong headless witness command')
    return identity


def read(label, evidence):
    name, receipt_sha, log_sha = evidence
    folder = engine.CHECKS/name
    receipt = (folder/'run.json').read_bytes()
    log = fixed.read_check_console(folder)
    require(sha(receipt) == receipt_sha and sha(log) == log_sha, 'Changed witness receipt or log')
    old = (engine.CHECKS/engine.CAPTURES['C'][0]/'run.json').read_bytes()
    require(sha(old) == engine.CAPTURES['C'][1], 'Changed reference inputs')
    m = json.loads(receipt)
    identity = validate_launch(m, label, name, json.loads(old)['fixed_inputs'])
    run = fixed.read_tables(folder, m, log, identity, True, calibration=True, prefix=label != 'C')
    engine.bounds.attach_clocks(run, m['result']['simulation_jobs'], log, label)
    meta, raw = w.stream(log.decode('utf-8-sig').splitlines(), label == 'C')
    witness = w.decode(raw, run['rows']['fixed'][:w.TICKS], run['hashes']['fixed'][:w.TICKS//32])
    require(list(witness.frames) == list(range(15, 15+w.TICKS)), 'Changed fixed tick schedule')
    run.update(witness=witness, witness_meta=meta, receipt=m)
    if label == 'C':
        require(m['ownership']['envelope'], 'Missing clock envelope')
        engine.attach_trace(run, m, folder, label)
    return run


def controls(run):
    """Strict revised decision. Keep actor identity as an independent prerequisite."""
    trace = run['trace']
    known = engine.trials(trace)
    require(known == engine.trials(trace, historical=True), 'Different known-work state counts')
    original = engine.injected(run, historical=True)
    pulses = engine.injected(run)
    for p in pulses:
        j = p['job']
        states = p['states']
        # Independent check using all queries on the actual wrapper lane.
        separate = []
        for tick in range(j.tick,trace.at(j.JoinEnd)+1):
            values = rec.inside(trace.reads(tick, j.pool_lane), j.DelayBegin+1000, j.DelayEnd-1000)
            separate.extend(values)
        waiting = sum(v.state == 5 for v in separate)
        ready = sum(v.state == 1 for v in separate)
        require(len(separate) == states['count'] and waiting == states['hits']
                and ready == sum(q[3] for q in states['pieces'])
                and states['passed'] == (len(separate) >= 15 and 100*waiting >= 70*len(separate)),
                'Indexed reading window disagrees with full scan')
    try:
        engine.gate(run)
        passed = True
    except ValueError as exc:
        require(str(exc) == 'Failed ownership or scheduler calibration', 'Unexpected calibration failure')
        passed = False
    return dict(known=[t['passed'] for t in known], birth=[p['passed'] for p in original],
                pulses=pulses, passed=passed)


COUNTERS = ('residents','contacts','scans','rays','sweeps','routes','damage_milli')
RESTORE = ('action','corpse','active','remaining','bones','awake')


def pairs(a, b, limit=w.TICKS):
    x, y = (r['rows']['fixed'][:limit] for r in (a, b))
    require(len(x) == len(y) == limit and
            all((l['tick'],l['index'],l['frame']) == (r['tick'],r['index'],r['frame'])
                for l,r in zip(x,y)), 'Different fixed-step identities')
    return list(zip(x, y))


def changes(a, b, keys, limit=w.TICKS):
    return [(x['tick'], {key:(x[key], y[key]) for key in keys if x[key] != y[key]})
            for x,y in pairs(a, b, limit) if any(x[key] != y[key] for key in keys)]


def anchor(run, reference):
    """Report each matching historical digest separately from matching work."""
    limit = w.TICKS//32
    actor, rigs = [[x == y for x,y in zip(fixed.outcomes(run,'fixed',i)[:limit],
                    fixed.outcomes(reference,'fixed',i)[:limit], strict=True)] for i in (1,2)]
    require(len(actor) == len(rigs) == limit, 'Incomplete reference prefix')
    steps = pairs(run,reference)
    work = [x['tick'] for i,(x,y) in enumerate(steps) if fixed.work_key(x) != fixed.work_key(y)]
    for i, (x, y) in enumerate(steps):
        require(not actor[i//32] or fixed.work_key(x) == fixed.work_key(y),
                'Same actor digests with different work')
        require(not rigs[i//32] or (x['bones'], x['awake']) == (y['bones'], y['awake']),
                'Same rig digests with different populations')
    require(fixed.shape_signature(run,'fixed')[:3] == fixed.shape_signature(reference,'fixed')[:3],
            'Incompatible restoration geometry')
    return dict(actor=actor, rigs=rigs, differing_work=work,
                restore=changes(run,reference,RESTORE))


def registration(run):
    records = run['witness_meta']['registration']
    ids, timers, properties = [], [], []
    for key, fields in records:
        raw = bytes.fromhex(fields)
        ids.append(key)
        timers.append(raw[:8])
        properties.append(raw[8:])
    return ids, timers, properties


def compare(left, right):
    a, b = left['witness'], right['witness']
    different = [sum(x!=y for x,y in zip(old,new,strict=True))
                 for old,new in zip(registration(left), registration(right), strict=True)]
    require(different[2] == 0, 'Different spawn properties')
    order = set()
    for tick in sorted(a.frames):
        require(a.frames[tick].order == b.frames[tick].order, 'Different actor integration order')
        order.add(a.frames[tick].order)
    first = w.byte_location(a,b)
    require((first is None) == (a.digests == b.digests), 'Witness bytes disagree with block hashes')
    if first:
        block = (first[0]-min(a.frames))//32
        require(a.digests[:block] == b.digests[:block] and a.digests[block] != b.digests[block],
                'Wrong first unequal block')
    return dict(registration=different, order=sorted(order), byte=first, motor=w.moved(a,b),
                stages=[w.first_change(a,b,i) for i in range(len(w.PHASES))],
                work=changes(left, right, COUNTERS), restore=changes(left,right,RESTORE))


def value(field, bits=False):
    if field is None:
        return 'absent'
    return field.word() if bits else field.show()


def differences(left, right, tick, phase, slot):
    return w.changes(phase, *(r['witness'].at(tick,phase,slot) for r in (left,right)))


def show_fields(left, right, tick, slot):
    result = []
    for phase in ([w.SPAWN] if tick == 14 else [w.PREPARED,w.INPUT,w.RETURN,w.WORLD,w.ACTOR]):
        who = -1 if phase == w.WORLD else slot
        for key,(a,b) in differences(left, right, tick, phase, who).items():
            result.append((w.PHASES[phase], key, value(a), value(b), value(a,True), value(b,True),
                           w.distance(a,b)))
    return result


def verified_build(runs):
    """The executable is never part of the archive. Check the original receipts and lab sources."""
    path = ROOT/'reports/retained_artifacts'/BUILD_ARCHIVE
    require(rec.digest(path) == BUILD, 'Changed witness archive')
    manifest = rec.load_manifest(path)
    store = rec.Store(path.parent/'chunks')
    notes = {}
    for item in manifest['files']:
        require(0 < item['bytes'] < 2**20, 'Invalid receipt length')
        data = b''.join(store.get(key) for key in item['chunks'])
        require(sha(data) == item['sha256'] and len(data) == item['bytes'], 'Damaged receipt')
        notes[item['path']] = data
    build = json.loads(notes['built.json'])
    owner = json.loads(notes['m2_owner.json'])
    allowed = {'built.json','m2_owner.json','commands.0bsd.txt','markers.json','build-engine.run.json',
               'actor-script.0bsd.txt','actor-launcher.0bsd.txt','reader-costs.json','decision.json'}
    require(set(notes) == allowed | {k+'.actor.json' for k in LABELS} and
            manifest['provenance'] == dict(kind='m2-actor-identity',owner=OWNER,
                                           engine=build['engine'],control=runs['C']['inputs']) and
            sha(notes['m2_owner.json']) == OWNER == build['owner'] and
            sha(notes['markers.json']) == build['marker'] and
            owner['sources'] == build['sources'] and owner['admission'] == build['admission'] and
            owner['budget'] == 4*2**30 == build['admission']['planned_scratch_bytes'] and
            build['workspace_bytes'] + rec.LIMIT <= owner['budget'] and len(build['controller']) == 1,
            'Wrong build reservation or receipt')
    stage, = build['controller']
    data = notes[stage['name']]
    step = json.loads(data)
    require(sha(data) == stage['run'] and step['inventory'] == OWNER and
            step['cmd'][4:] == build['arguments'] and step['targets'] == [] and
            step['log_sha256'] == stage['log'] and step['rc'] == stage['rc'] == 0 and
            max(sample[1] for sample in step['samples']) == stage['peak'] <= owner['budget'] and
            owner['started'] < stage['started'] < stage['finished'] <= build['finished'],
            'Changed build or peak use')
    last = build['finished']
    retention = set()
    for label in LABELS:
        run = runs[label]
        m = run['receipt']
        pin = m['fixed_inputs']
        witness = pin['witness']
        retention.add(witness['retention'])
        require(json.loads(notes[label+'.actor.json']) ==
                dict(id=run['id'],label=label,completed=True,owner=OWNER,sha=CAPTURES[label][1])
                and witness['script'] == sha(notes['actor-script.0bsd.txt'])
                and witness['launcher'] == sha(notes['actor-launcher.0bsd.txt']),
                'Unmatched witness launch')
        if 'observation' in pin:
            require(pin['observation']['build'] == build and
                    json.loads(notes['markers.json']) == pin['observation']['marker'],
                    'Changed observation engine')
        start, end = [m['result'][k] for k in ('engine_started_unix_s','engine_ended_unix_s')]
        require(last < start < end, 'Overlapping witness captures or build')
        last = end
    require(len(retention) == 1, 'Different capture maintenance')
    return build, json.loads(notes['reader-costs.json']), json.loads(notes['decision.json'])


def mark(passed):
    return 'pass' if passed else 'fail'


def pulse_notes(run):
    result = controls(run)
    births = engine.injected(run, historical=True)
    records = []
    t = run['trace']
    for old,p in zip(births,result['pulses'],strict=True):
        j, s = p['job'], p['states']
        require(old['job'] == j, 'Different control ticket')
        n = old['states']
        records.append(dict(number=j.delay, job=j.id, task=j.task, name=run['names'][j.name],
                            born=j.tick, winner=j.winner, delay=p['delay'], join=t.at(j.JoinBegin),
                            first_hits=n['hits'], first_count=n['count'], **s))
    return dict(id=run['id'], known=result['known'], birth=result['birth'], records=records,
                passed=result['passed'])


def control_tables(both):
    tickets, decisions, windows, trials = [], [], [], []
    for label, run in both.items():
        note = pulse_notes(run)
        for t in engine.trials(run['trace']):
            observed = [f"{v['hits']}/{v['count']}" for v in t['states']]
            trials.append((label, t['job'].id, *observed, mark(t['passed'])))
        for r in note['records']:
            test = label+' '+str(r['number'])
            tickets.append((test, r['name'], r['job'], r['task'], r['born'],
                            ('W'+str(r['winner'])) if r['winner'] else 'main',
                            f"W{r['lane']} / {r['tid']}", r['first'], r['returned'],
                            r['done'], r['join'], r['joined']))
            ready = sum(p[3] for p in r['pieces'])
            decisions.append((test, f"{r['delay']/10:.1f}", f"{r['first_hits']}/{r['first_count']}",
                              mark(note['birth'][r['number']-1]), f"{r['hits']}/{r['count']}", ready,
                              r['count']-ready-r['hits'], mark(r['passed']), mark(note['passed'])))
            for tick, count, hits, available in r['pieces']:
                windows.append((test,tick,count,hits,available,count-hits-available))
    return dict(known=table('Trace|Job|Main running|Main waiting|Main joining|Worker running|Trial',trials),
                tickets=table('Control|Body|Job|Task|Born|Winner|Worker / Windows ID|Delay begins|Delay ends|Pool done|Join starts|Join ends',tickets),
                pulses=table('Control|Delay µs|Birth Waiting / all|Birth|Full Waiting / all|Ready|Other|Full|Trace gate',decisions),
                windows=table('Control|Tick|Complete reads|Waiting|Ready|Other',windows))


def cost_tables(costs):
    times, sizes = [], []
    for label, record in costs.items():
        n = record['batch']
        for i, (key, cpu, elapsed) in enumerate(record['times']):
            times.append((label, 'base '+str(i+1) if i<2 else str(i//2), key,
                          f'{cpu/1e6:.3f}', f'{elapsed/1e6:.3f}', f'{cpu/n/1000:.1f}',f'{elapsed/n/1000:.1f}'))
        for key in 'HF':
            v = record['allocations'][key]
            sizes.append((label, key, *(v[k] for k in
                          ('lookups','lookup_bytes','readings','blocks','retained','peak'))))
    return dict(batches=table('Trace|Pair|Reader|Total CPU ms|Total wall ms|CPU µs / set|Wall µs / set',times),
                memory=table('Trace|Reader|Lookups decoded|Lookup bytes|Reading objects|Live blocks|Live bytes|Peak bytes',sizes))


def decision(runs, prior, steam):
    """Fixed scope. Even a passing observer control gives no budget credit."""
    control = runs['C']
    checks = {name:anchor(run, steam if name.startswith('S') else prior) for name,run in runs.items()}
    for name in ('S2','P2','C'):
        earlier = runs['S1' if name == 'S2' else 'P1']
        checks[name]['repeat'] = runs[name]['witness_meta']['sha256'] == earlier['witness_meta']['sha256']
    compared = compare(runs['S1'], runs['P1'])
    return dict(captures=list(runs), scope='actor identity and observer calibration only',
                prior=pulse_notes(prior), current=pulse_notes(control), anchors=checks,
                first_byte=compared['byte'], integration=compared['motor'][:3] if compared['motor'] else None,
                first_work=compared['work'][:1], first_restore=compared['restore'][:1],
                comparisons=0, attempts_used=1)


def inventory(runs, checks):
    rows = []
    for label, run in runs.items():
        meta = run['witness_meta']
        p = checks[label]
        x = run['rows']['fixed'][:w.TICKS]
        rows.append((label, run['id'], meta['sha256'][:16], meta['length'], meta['packed'],
                     sum(p['actor']), sum(p['rigs']), len(p['differing_work']), len(p['restore']),
                     sum(row['contacts'] for row in x)))
    return table('Run|Receipt|Witness SHA-256 prefix|Bytes|Compressed|Actor blocks|Rig blocks|Changed actor steps|Changed restore steps|Contacts',rows)


def proof_pairs(runs):
    rows = []
    for a,b in (('S1','S2'),('P1','P2'),('P1','C'),('S1','P1'),('S2','P2'),('S1','C')):
        v = compare(runs[a],runs[b])
        rows.append((a+' / '+b, *v['registration'], len(v['order']),
                     'same' if v['motor'] is None else str(v['motor'][0]),
                     'same' if v['byte'] is None else str(v['byte'][0]), len(v['work']), len(v['restore'])))
    return table('Runs|Different IDs|Different timers|Different settings|Common orders|First motor tick|First digest input tick|Actor work mismatches|Restore mismatches',rows)


def work_table(left,right,limit):
    rows = []
    for k in (*COUNTERS,*RESTORE):
        changed = changes(left,right,(k,),limit)
        item = [changed[0][0], *changed[0][1][k]] if changed else ['—']*3
        rows.append((k,len(changed),*item))
    return table('Field|Changed steps|First tick|Steam|Rebuild',rows)


def field_table(items):
    return table('Stage|Field|Steam|Rebuild|Steam bits|Rebuild bits|ULPs',
                 [(*row[:-1], row[-1] if row[-1] is not None else '—') for row in items])


def stage_table(left,right):
    rows = []
    for phase, d in enumerate(compare(left,right)['stages']):
        row = ['—']*6
        if d:
            tick, slot, key, a, b = d
            row = [tick, slot if slot >= 0 else 'world', key, value(a), value(b),
                   w.distance(a,b) if phase != w.WORLD and w.distance(a,b) is not None else '—']
        rows.append((w.PHASES[phase], *row))
    return table('Stage|Tick|Slot|First field|Steam|Rebuild|ULPs',rows)


def spans(left, right, state_only):
    """Runs of equal observations. Do not equate equal observed fields with all engine state."""
    result = []
    require(left.frames.keys() == right.frames.keys(), 'Unaligned frames')
    for t in sorted(left.frames):
        x, y = left.frames[t],right.frames[t]
        same = x.canonical() == y.canonical() if state_only else x == y
        if result and result[-1][2] == same and result[-1][1]+1 == t:
            result[-1][1] = t
        else:
            result.append([t,t,same])
    return result


def scalar_pair(left,right,tick,phase,slot,key,words=False):
    a,b = (w.fields(phase,z.at(tick,phase,slot)).get(key) for z in (left,right))
    return (value(a,words),value(b,words))


def actor_tables(runs):
    left,right = runs['S1'],runs['P1']
    a,b = left['witness'],right['witness']
    pair = compare(left,right)
    require(pair['byte'] == (15,3,8,429,429) and pair['motor'][:3] == (15,3,w.INPUT) and
            pair['order'] == [tuple(range(w.COUNT))] and pair['work'][0][0] == 224,
            'Changed actor identity, chronology or work')
    entries = []
    for i, key, axis, changed in w.spawn_math(a,b):
        at = lambda field: scalar_pair(a,b,14,w.SPAWN,i,field,True)
        entries.append((i,at('angle')[0],key,*at(key),axis,*at('position.'+axis),'yes' if changed else 'no'))
    counts,same,rotations = w.same_yaw(a,b)
    require((counts,same) == (3456,2204) and rotations == [(39,11,False),(50,4,False),(158,3,True)],
            'Different steering counterexample')
    rotation, motion = [],[]
    for tick,i,exchanged in rotations:
        at = lambda field: scalar_pair(a,b,tick,w.INPUT,i,field,True)
        rotation.append((tick,i,at('rotation.y')[0],*at('yaw_basis_z.z'),*at('basis_z.z'),
                         *at('velocity.x'),'yes' if exchanged else 'no'))
    for t,i in ((39,11),(158,3),(224,1)):
        for phase,field in ((w.INPUT,'alignment'),(w.INPUT,'speed_factor'),(w.INPUT,'velocity.x'),
                            (w.INPUT,'velocity.z'),(w.RETURN,'position.y'),(w.ACTOR,'slides')):
            motion.append((t,i,w.PHASES[phase],field,*scalar_pair(a,b,t,phase,i,field)))
    windows = [(label,first,last,last-first+1,'same' if same else 'different')
               for label,canonical in (('digest input',True),('all stages',False))
               for first,last,same in spans(a,b,canonical)]
    return dict(stages=stage_table(left,right),
                spawn=table('Slot|Common angle|Term|Steam double|Rebuild double|Axis|Steam position|Rebuild position|Changed',entries),
                rotations=table('Tick|Slot|Common yaw|Steam unit ZZ|Rebuild unit ZZ|Steam body ZZ|Rebuild body ZZ|Steam X speed|Rebuild X speed|Swap changes speed',rotation),
                motion=table('Tick|Slot|Stage|Field|Steam|Rebuild',motion),
                spans=table('Compared bytes|First|Last|Ticks|Result',windows))


def propagation(left,right):
    x,y = left['witness'],right['witness']
    first = {}
    counts = Counter()
    for tick in range(158,225):
        for i in range(w.COUNT):
            diff = w.changes(w.ACTOR,x.at(tick,w.ACTOR,i),y.at(tick,w.ACTOR,i))
            if diff:
                counts[tick] += 1
            for key, (old,new) in diff.items():
                group = key.split('.')[0] if not key.startswith('hit') else 'hit.'+key.split('.')[1]
                first.setdefault(group,(tick,i,key,value(old),value(new)))
    require(next(t for t,n in counts.items() if n==w.COUNT) == 180, 'Changed spread of unequal actors')
    return table('Tick|Slot|First changed field in group|Steam|Rebuild',list(first.values()))


def full_table(steam,prior,now):
    fixed.compare_outputs([steam,prior,now])
    rows = []
    for kind,length in fixed.CALIBRATION.items():
        def same(r, which):
            a,b = (fixed.outcomes(x,kind,which) for x in (now,r))
            return sum(l == h for l,h in zip(a,b,strict=True))
        def work(r):
            return fixed.work_mismatch(now['rows'][kind],r['rows'][kind])
        n = len(now['hashes'][kind])
        require(same(prior,1) == n and work(prior) == 0, 'Rebuild differs from previous private actor trace')
        rows.append((kind,length,n,same(prior,1),same(steam,1),work(steam),same(prior,2),same(steam,2)))
    return table('Block|Ticks|Digests|Actors vs prior|Actors vs Steam|Different work vs Steam|Rigs vs prior|Rigs vs Steam',rows)


def coverage(runs):
    rows = []
    for label,run in runs.items():
        tr = run['trace']
        for p in engine.injected(run):
            j = p['job']
            start,end = j.DelayBegin+1000, j.DelayEnd-1000
            samples = [v for tick in range(j.tick,tr.at(j.JoinEnd)+1)
                       for v in rec.inside(tr.reads(tick,j.pool_lane), start,end)]
            edges = [(v.start,v.end) for v in samples]
            require(all(prev[1] <= curr[0] for prev,curr in zip(edges,edges[1:])), 'Overlapping reads')
            gaps = [b[0]-a[1] for a,b in zip([(start,start),*edges],[*edges,(end,end)],strict=True)]
            following = [v for t in range(j.tick,tr.at(j.JoinEnd)+1) for v in tr.reads(t,j.pool_lane)
                         if v.width < 65535 and v.start >= j.DelayEnd and v.end <= j.JoinEnd]
            rows.append((label,j.delay,len(edges),f'{(end-start)/10:.1f}',f'{max(gaps)/10:.1f}',
                         f'{(following[0].start-j.DelayEnd)/10:.1f}' if following else '—',
                         f'{(j.JoinEnd-j.DelayEnd)/10:.1f}'))
    return table('Trace|Control|Complete reads|Interior µs|Largest gap µs|First post-delay read µs|Join end after delay µs',rows)


def tables():
    runs = {k:read(k,CAPTURES[k]) for k in LABELS}
    build,costs,sealed = verified_build(runs)
    prior = engine.read('C')
    engine.verify_build(prior)
    engine.stopped(prior)
    steam = engine.previous.read_timeline('C')
    old = engine.bounds.observed('C')
    require(len({r['id'] for r in runs.values()}) == len(runs) and
            len(runs['S1']['receipt']['fixed_inputs']['sources']) == 384 and
            build['engine'] != fixed.OBSERVATION_ENGINE, 'Changed witness set or build identity')
    for key in fixed.CALIBRATION:
        require(fixed.outcomes(old,key,1) == fixed.outcomes(steam,key,1)
                and not fixed.work_mismatch(old['rows'][key],steam['rows'][key]),
                'Steam references disagree')
    fresh = decision(runs,prior,steam)
    require(json.loads(json.dumps(fresh)) == sealed, 'Changed decision record')
    for label,check in fresh['anchors'].items():
        require(all(check['actor']) and all(check['rigs']) and not check['differing_work'] and
                check.get('repeat',True), 'Unrepeatable actor witness '+label)
    both = dict(prior=prior,current=runs['C'])
    for key,run in both.items():
        bench.validate(costs[key],run)
        require(not fresh[key]['passed'] and fresh[key]['known'] == [True]*3 and
                fresh[key]['birth'] == [True,False,False] and
                [p['passed'] for p in fresh[key]['records']] == [True,True,False],
                'Unexpected calibration decision')
    return dict(inventory=inventory(runs,fresh['anchors']), pairs=proof_pairs(runs),
                full=full_table(steam,prior,runs['C']), work=work_table(steam,runs['C'],fixed.CALIBRATION['fixed']),
                **actor_tables(runs), propagation=propagation(runs['S1'],runs['P1']),
                **control_tables(both), coverage=coverage(both), **cost_tables(costs))


def section(key, value):
    return f'<!-- witness:{key} -->\n{value}\n<!-- /witness -->'


def check_doc(result, text):
    markers = re.findall(r'<!-- witness:([a-z]+) -->', text)
    require(sorted(markers) == sorted(result) and text.count('<!-- /witness -->') == len(result),
            'Missing or duplicate witness tables')
    for key, value in result.items():
        require(text.count(section(key, value)) == 1, 'Stale witness table '+key)
    return len(result)


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('mode', choices=('check','report','inspect','costs'))
    parser.add_argument('--left', choices=LABELS, default='S1')
    parser.add_argument('--right', choices=LABELS, default='P1')
    parser.add_argument('--tick', type=int)
    parser.add_argument('--slot', type=int)
    args = parser.parse_args(argv)
    try:
        if args.mode == 'inspect':
            require(args.tick is not None and 14 <= args.tick <= 302 and
                    args.slot is not None and 0 <= args.slot < w.COUNT,
                    'Select a tick from 14 to 302 and an actor slot from 0 to 11')
            left,right = (read(label,CAPTURES[label]) for label in (args.left,args.right))
            rows = show_fields(left,right,args.tick,args.slot)
            print(field_table(rows).replace('Steam',args.left).replace('Rebuild',args.right)
                  if rows else 'Identical observed fields')
        elif args.mode == 'costs':
            both = dict(prior=engine.read('C'),current=read('C',CAPTURES['C']))
            costs = {}
            for key,run in both.items():
                controls(run)
                costs[key] = bench.measure(run)
                bench.validate(costs[key],run)
            print(*cost_tables(costs).values(),sep='\n\n')
        elif args.mode == 'report':
            for key,value in tables().items():
                print(section(key,value),end='\n\n')
        else:
            n = check_doc(tables(), DOCUMENT.read_text(encoding='utf-8'))
            print(f'Verified {n} tables, 5 witnesses and 2 calibration rejections. M2 remains at 1/2.')
    except (OSError,ValueError,TypeError,KeyError,IndexError,RuntimeError) as error:
        print(f'Actor evidence failed verification. {error}',file=sys.stderr)
        return 1
    return 0


if __name__ == '__main__':
    sys.exit(main())
