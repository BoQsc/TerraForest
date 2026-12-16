# SPDX-License-Identifier: 0BSD
"""Reconstruct the first overlap discrepancy and verify the ordered rig trial offline."""
import argparse
import base64
import hashlib
import json
import math
from pathlib import PureWindowsPath
from statistics import median
import re
import struct
import sys
import zlib

import analyze_physics_ownership as owner

fixed, saved, require = owner.fixed, owner.saved, owner.require
BLOCKS = dict(loaded=13, bare=13, cleanup=12)
TRACE, PROBE, BIND = 'rig_motion_parity', 'rig_contact_order', 'rig_ordered_binding'
ORDER = 'AA' + 'AB' + 'BA' + 'AB' + 'BA' + 'AB'
ARCHIVE = 'm2-rig-motion-20261216.archive.json'
PIN = '9f9e5b006f85054bf02bc3070c04d19422217c1c4114cadd6ca6bab4e22b358e'
MOTION = struct.Struct('<42f4i2d')
STEPS = range(190, 224)
ACTIVATION = 'rig_first_contact'
CASES = ((TRACE, 'AB'), (PROBE, 'AB'), (BIND, 'AB'), (BIND, ORDER), (ACTIVATION, 'AAB'))


def decode(lines):
    header = json.loads(fixed.one(lines,'MOTION_BYTES'))
    require(header['v']==1 and 0<header['length']<=6*1024**2 and 0<header['packed']<=1024**2,
            'Invalid witness size')
    encoded = ''.join(line[13:] for line in lines if line.startswith('MOTION_CHUNK '))
    require(len(encoded)==4*((header['packed']+2)//3), 'Wrong chunk count')
    payload = base64.b64decode(encoded, validate=True)
    stream = zlib.decompressobj()
    raw = stream.decompress(payload,header['length']+1)
    require(stream.eof and not stream.unused_data and not stream.unconsumed_tail
            and len(payload)==header['packed'] and len(raw)==header['length']
            and owner.digest(raw)==header['sha256'], 'Damaged movement trace')
    return json.loads(raw)


def index_rows(rows):
    # Reject missing or reordered observations, even where an actor was motionless.
    result = {}
    for kind,n in BLOCKS.items():
        phases = [(i,p) for i in range(n) for p in ('input','output')]
        phases += [(-1,'global')]+[(i,'close') for i in range(n)]
        for t in STEPS:
            for slot,stage in phases:
                key = kind,t,slot,stage
                require(len(result)<len(rows) and tuple(rows[len(result)][:4])==key, 'Changed witness order')
                row = rows[len(result)][4:]
                if stage=='global':
                    require(len(row)==6 and len(bytes.fromhex(row[-1]))==12, 'Missing player')
                else:
                    state = MOTION.unpack(bytes.fromhex(row[0]))
                    require(all(math.isfinite(v) for v in state), 'Non-finite movement')
                    if stage=='close':
                        require(len(row)==5 and state[43]==len(row[1]), 'Missing slide')
                        for travel,depth,hits in row[1]:
                            require(len(bytes.fromhex(travel))==24 and len(bytes.fromhex(depth))==4
                                    and hits and all(-2<=h[0]<n and len(bytes.fromhex(h[2]))==36 for h in hits),
                                    'Invalid contact')
                result[key] = row
    require(len(result)==len(rows), 'Unexpected movement tail')
    return result


def witness_hash(index, block):
    """Rebuild the fixture's live SHA-256 for 192..223, including ordered slide points."""
    h = hashlib.sha256()
    for tick in range(192,224):
        values = index[block,tick,-1,'global']
        h.update(struct.pack('<5d',*values[:5])+bytes.fromhex(values[5]))
        for slot in range(BLOCKS[block]):
            pose,slides,*names = index[block,tick,slot,'close']
            data = bytes.fromhex(pose)
            hits = [slide[2][0] for slide in slides]
            h.update(data[168:176]+b''.join(struct.pack('<i',hit[0]) for hit in hits))
            h.update(data[:84]+b''.join(bytes.fromhex(hit[2])[:24] for hit in hits))
            h.update(('|'.join(names)+'\n').encode()+data[184:192])
    return h.hexdigest()


def vector(hexadecimal):
    return struct.unpack('<3f',bytes.fromhex(hexadecimal))


def validate_probe(sample, key, closed):
    """The overlap list and test_move's own result list have different semantics."""
    kind,tick,slot,overlap,tests = sample
    require((kind,tick,slot)==key and len(tests)==2, 'Probe moved')
    pose,slides = closed[:2]
    require(len(slides)==1 and len(slides[0][2])==1, 'Expected one slide')
    travel,_,hits = slides[0]
    hit, = hits
    require(hit[:2]==[-1,0] and vector(hit[2][:24])==(0,1,0), 'Different support')
    (stationary,recovery,zero),(moving,floor,motion) = tests
    require(stationary and moving and vector(zero[:24])==(0,0,0)
            and sorted(h[0] for h in recovery)==sorted(overlap) and len(overlap)==2
            and zero[24:48]==motion[24:48]==travel[:24] and motion[24:]==travel
            and len(floor)==1 and floor[0]==[-1,hit[2][:48]], 'Recovery or slide mismatch')
    return dict(order=overlap, recovery_hits=[v[0] for v in recovery], travel=vector(travel[:24]),
                position=vector(pose[:24]), floor=vector(hit[2][24:48]))


def divergence(a,b,probes):
    out = {}
    for k,kind in enumerate(BLOCKS):
        key = next((x for x in a if x[0]==kind and a[x]!=b[x]),None)
        require(key is not None and key[-1]=='output', 'Expected first difference in movement')
        _,tick,slot,_ = key
        before = a[kind,tick,slot,'input']
        require(before==b[kind,tick,slot,'input'] and a[key][0][:24]!=b[key][0][:24]
                and a[key][0][24:48]==b[key][0][24:48] and a[key][1:]==b[key][1:],
                'Different input, velocity or step result')
        sides = []
        for state,samples in zip((a,b),probes,strict=True):
            closed = state[kind,tick,slot,'close']
            require(state[key][0][:24]==closed[0][:24], 'Movement changed again before close')
            sides.append(validate_probe(samples[k],key[:3],closed))
        left,right = sides
        require(left['order']==right['order'][::-1] and left['order'][0]==-2
                and left['order'][1]>=0 and left['travel']!=right['travel'], 'Lost the overlap reversal')
        out[kind] = dict(tick=tick,slot=slot,velocity=vector(before[0][24:48]),a=left,b=right,
                         mm=1000*math.dist(left['position'],right['position']),
                         floor_mm=1000*math.dist(left['floor'],right['floor']))
    return out


def source_record():
    root = owner.ROOT/'reports/retained_artifacts'
    manifest = root/ARCHIVE
    require(saved.digest(manifest)==PIN, 'Changed ordered rig archive')
    archive = saved.load_manifest(manifest)
    store = saved.Store(root/'chunks')
    saved.verify(archive,store)
    info = archive['provenance']
    require(info['series']==[list(group) for group in CASES], 'Different experiment schedule')
    require(info['inputs']=={f['path']:owner.digest(b''.join(store.get(c) for c in f['chunks']))
                            for f in archive['files']}, 'Missing retained implementation')
    return info


def verify_command(m, fixture, trace):
    cmd = m['command']
    stamp,mode = m['utc'],m['mode']
    require(len(cmd)==28 and cmd[1:3]==['--ignore-error-breaks','--remote-debug'] and
            re.fullmatch(r'tcp://127\.0\.0\.1:[1-9][0-9]{0,4}',cmd[3]) and int(cmd[3].split(':')[-1])<=65535,
            'Wrong profiler transport')
    scope = '--motion-trace' if trace else '--motion-timed'
    if fixture==ACTIVATION:
        scope = '--first-contact'
    folder = PureWindowsPath(cmd[7]).parent
    require(cmd[4]=='--path' and folder.name==stamp and cmd[6]=='--log-file'
            and cmd[8:15]==['--headless','--fixed-fps','60','--script','res://tests/'+fixture+'.gd',
                             '--','--temporary'] and re.fullmatch('--world-slot=check_[0-9a-f]{32}',cmd[15])
            and cmd[16:]==['--derived-cache=user://'+fixture+'_'+cmd[15].split('_')[-1],
                            '--check-evidence-dir='+str(folder),'--lab-exclusive-runtime','--lab-runtime-watch',
                            '--crowd-steps','--spacing-lab','--spacing-clock-replay','--fixed-simulation',
                            '--fixed-jobs','--server-brackets',scope,
                            '--ownership-'+mode], 'Unexpected movement fixture')


def read(record, sources, name, mode, trace, previous):
    stamp,meta,checksum = record
    require(re.fullmatch(r'\d{8}T\d{12}Z',stamp), 'Incorrect capture ID')
    path = owner.CHECKS/stamp
    raw = (path/'run.json').read_bytes()
    log = saved.read_check_console(path)
    require(owner.digest(raw)==meta and owner.digest(log)==checksum, 'Changed receipt or console')
    m = json.loads(raw)
    inputs = fixed.validate_process(m)
    pin = dict(m['fixed_inputs'])
    script = 'tests/'+name+'.gd'
    files = [script,'tools/run_'+name+'.py']
    if name==PROBE:
        files.append('tests/'+TRACE+'.gd')
    if name in (BIND,ACTIVATION):
        files.append('tests/bound_rig_owner.gd')
    if name==ACTIVATION:
        files.append('tests/'+BIND+'.gd')
    require(pin.pop('motion')=={s:sources[s] for s in files}
            and pin.pop('owner')=={s:sources[s] for s in owner.LOCAL}, 'Unpinned component files')
    original = (owner.CHECKS/owner.REFERENCE[0]/'run.json').read_bytes()
    require(owner.digest(original)==owner.REFERENCE[1], 'Changed Steam reference')
    reference = json.loads(original)['fixed_inputs']
    reference.pop('witness')
    require(pin==reference and m['engine_sha256']==fixed.ENGINE and m['test_sha256']==sources[script]
            and m['native_sha256']=={p:h for p,h in pin['sources'].items() if p.endswith('.dll')}
            and m['utc']==stamp and m['mode']==mode and m['previous']==previous
            and m['admission']['planned_report_bytes']==16*1024**2 and m['timeout']==150
            and m['required_text']=='FIXED_SIMULATION passed=true', 'Workload, process or sequence changed')
    verify_command(m,name,trace)
    run = fixed.read_tables(path,m,log,inputs,True,calibration=False)
    owner.bounds.attach_clocks(run,m['result']['simulation_jobs'],log,mode)
    lines = log.decode('utf-8-sig').splitlines()
    run['ownership'] = json.loads(fixed.one(lines,'OWNERSHIP'))
    probes = [json.loads(v[10:]) for v in lines if v.startswith('RIG_ORDER ')]
    require(len(probes)==(3 if trace and name!=TRACE else 0), 'Missing or misplaced collision probes')
    if trace:
        witness = index_rows(decode(lines))
        for kind in BLOCKS:
            require(run['hashes'][kind][6][:2]==[223,witness_hash(witness,kind)], 'Unmatched actor witness')
        run.update(probes=probes,witness=witness)
    else:
        require(not any(l.startswith('MOTION_') for l in lines), 'Timing contaminated by tracing')
    snapshots = [json.loads(v[10:]) for v in lines if v.startswith('RIG_FIRST ')]
    require(len(snapshots)==(60 if name==ACTIVATION else 0), 'Unexpected first-use snapshots')
    if snapshots:
        run['snapshots'] = snapshots
    return run


def match_work(run, original):
    for kind in fixed.LENGTHS:
        left,right = run['hashes'][kind],original['hashes'][kind]
        if kind=='ordinary':
            # Real-time restoration can vary. Its live motion and six outputs must still match.
            left,right = ([v[:2] for v in rows] for rows in (left,right))
        require(left==right and not fixed.work_mismatch(run['rows'][kind],original['rows'][kind]),
                'Changed '+kind+' work or outcomes')
    for kind in ('fixed','ordinary'):
        require(fixed.shape_signature(run,kind)==fixed.shape_signature(original,'fixed'), 'Changed saved geometry')


def verify_binding(run, reference):
    packet,baseline = run['ownership'],reference['ownership']
    owned = run['label']=='B'
    require(packet['v']==2 and packet['owned'] is owned and
            [r['kind'] for r in packet['cohorts']]==list(owner.CASES)
            and [r[0] for r in packet['exits']]==list(owner.CASES), 'Incomplete binding packet')
    for group,ref,exit_row in zip(packet['cohorts'],baseline['cohorts'],packet['exits'],strict=True):
        kind = group['kind']
        owner.matched(run['rows'][kind])
        require([v[0] for v in group['checks']]==[-1,11,12,95,96,169,170,287]
                and all(v[1:5]==[195,195,0 if owned else 182,195] and v[5:]==ref['checks'][0][5:]
                        and v[6]==182 and fixed.sha(v[5]) and fixed.sha(v[7]) for v in group['checks']),
                'Different body, attachment or joint census')
        outer,inner = group['cost'],group['subtotals']
        require(len(outer)==4 and len(inner)==8 and min(*outer,*inner)>=0
                and all(outer[i]>=inner[i]>=inner[i+4]>0 for i in range(2))
                and min(group[k] for k in ('objects','nodes','net'))>0
                and len(exit_row)==6 and exit_row[1]==195 and min(exit_row[2:4])>0,
                'Invalid admission or retirement totals')
    first = packet['first']
    require(first['pre']['count']==15 and first['post']['count']==45 and first['post']['constraints']==14
            and fixed.sha(first['post']['specs']) and all(first[k]==baseline['first'][k] for k in ('pre','post'))
            and len(first['states'])==48 and all(map(fixed.sha,first['states'])) and first['contacts']>0,
            'Changed activation geometry, constraints or incomplete contact capture')


def first_use(run, control):
    a,b = (r['ownership']['first'] for r in (run,control))
    return dict(contacts=a['contacts'],first_changed=next((i for i,(l,r) in enumerate(
        zip(a['states'],b['states'],strict=True)) if l!=r),None))


def pairing(rows):
    require(''.join(r['mode'] for r in rows)==ORDER and len({r['receipt'] for r in rows})==len(ORDER),
            'Changed or repeated control or pair')
    limits = owner.thresholds(rows)
    outcomes = []
    for i in range(2,len(rows),2):
        a,b = sorted(rows[i:i+2],key=lambda r:r['mode'])
        delta = owner.savings(a,b,limits)
        delta['a'],delta['b'] = a['receipt'],b['receipt']
        outcomes.append(delta)
    return limits,outcomes


def activation_diff(runs,timed):
    before = runs[0]
    states = [r['snapshots'] for r in runs]
    require(states[0]==states[1] and [s[0] for s in states[0]]==
            [name for name in ('initial','fitted','bound','solved') for _ in range(15)],
            'Unstable activation control or phase order')
    initial = 0
    contacts = 0
    changes = []
    for (phase,x),(other,y) in zip(states[0],states[2],strict=True):
        require(phase==other and len(x)==len(y)==11 and x[0]==y[0], 'Changed bone order')
        if phase=='initial':
            require(y[1]==0 and x[2:]==y[2:], 'Changed initial geometry or state')
            initial += x[1]!=0
        elif phase=='solved':
            require(x[:6]==y[:6] and x[7:]==y[7:], 'First contacts or constraints differ')
            contacts += len(x[-1])
            l,r = bytes.fromhex(x[6]),bytes.fromhex(y[6])
            require(l[12:]==r[12:] and len(l)==72, 'First basis or velocities differ')
            for axis,a,b in zip('xyz',struct.unpack('<3f',l[:12]),struct.unpack('<3f',r[:12]),strict=True):
                if a!=b:
                    changes.append([x[0],axis,a,b,b-a])
        else:
            require(x==y, 'Changed pose fit or binding')
    require(initial==14 and contacts==2 and len(changes)==3, 'Unexpected first-solve discrepancy')
    guard = [r['ownership']['first']['states'][0] for r in runs]
    require(guard[0]==guard[1]!=guard[2] and all(
            r['ownership']['first']['states'][0]==guard[0 if r['label']=='A' else 2] for r in timed),
            'First-solve guard differs from the timing series')
    return dict(changes=changes,contacts=contacts,lifecycle=[first_use(r,before) for r in runs])


def collect(info):
    records = info['captures']
    require(len(records)==sum(len(seq) for _,seq in CASES) and
            [r[0] for r in records]==sorted({r[0] for r in records}), 'Unexpected capture count or order')
    previous = owner.verify_archive()
    old = [owner.read(entry[0],mode) for entry,mode in zip(previous[-2:],'AB',strict=True)]
    require([list(r['evidence']) for r in old]==previous[-2:], 'Changed stopped pair')
    series = []
    binding_baseline = None
    pos = 0
    for name,sequence in CASES:
        group = []
        for mode in sequence:
            ref = old[1] if name in (TRACE,PROBE) and mode=='B' else old[0]
            run = read(records[pos],info['inputs'],name,mode,len(sequence)==2,[r['id'] for r in group])
            pos += 1
            match_work(run,ref)
            if name in (BIND,ACTIVATION):
                if binding_baseline is None:
                    binding_baseline = run
                    base,prior = run['ownership'],old[0]['ownership']
                    require(all(x['checks'][0][5]==y['checks'][0][5]
                                for x,y in zip(base['cohorts'],prior['cohorts'],strict=True))
                            and all(base['first'][k]['sha256']==prior['first'][k]['sha256'] for k in ('pre','post')),
                            'Binding reference differs from original rig')
                verify_binding(run,binding_baseline)
            else:
                owner.verify_sample(run,old[0])
            group.append(run)
        require(len({r['inputs'] for r in group})==1, 'Input drift')
        series.append(group)
    raw,query,ordered,timed,activation = series
    a,b = (r['witness'] for r in raw)
    require([r['witness'] for r in query]==[a,b], 'Diagnostic queries changed movement')
    require(all(r['witness']==a and r['probes']==query[0]['probes'] for r in ordered),
            'Changed actor details or recovery probes after correction')
    differences = divergence(a,b,[r['probes'] for r in query])
    changes = {k:owner.first_change(old[0]['rows'][k],old[1]['rows'][k]) for k in BLOCKS}
    rows = []
    for r in timed:
        summary = owner.summarize(r)
        summary.update(first_use=first_use(r,timed[0]),cleanup=owner.summarize_steps(r['rows']['cleanup']))
        rows.append(summary)
    limits,pairs = pairing(rows)
    require(all(p['registration']['clears'] for p in pairs), 'Setup did not clear both control spreads')
    return dict(first=differences,original_changes=changes,trace_records=len(a),
                timed=rows,limits=limits,pairs=pairs,activation=activation_diff(activation,timed),
                qualified=False,attempts_used=1)


def tables(data):
    first = []
    for kind,r in data['first'].items():
        def order(side):
            return ' → '.join('player' if i==-2 else str(i) for i in r[side]['order'])
        first.append([kind,r['tick'],r['slot'],order('a'),order('b'),f"{r['mm']:.6f}",
                      f"{r['floor_mm']:.6f}",data['original_changes'][kind]['count']])
    def ms(t):
        return f'{t/10000:.4f}'
    def mc(c):
        return f'{c/1e6:.3f}'
    def mib(b):
        return f'{b/2**20:.2f}'

    setup,follow = [],[]
    for i,r in enumerate(data['timed']):
        label = f'Control {i+1}' if i<2 else f"{i//2} · {r['mode']}"
        s = r['setup']
        setup.append([label,ms(s['rig_qpc']),mc(s['rig_cycles']),ms(s['attach_qpc']),
                      mc(s['attach_cycles']),ms(s['admit_qpc']),ms(s['release_qpc']),
                      s['objects'],s['nodes'],mib(s['net']),mib(r['peak_private'])])
        focus,all_steps,first_use = r['focus'],r['whole'],r['first_use']
        change = first_use['first_changed']
        follow.append([label,ms(focus['server_qpc']),mc(focus['server_cycles']),focus['over'],
                       f"{all_steps['max_step']:.1f}",all_steps['over'],ms(s['first_qpc']),
                       first_use['contacts'],'—' if change is None else change])

    scored = []
    for key,label in (('registration','Build rig'),('attachment','Attach bodies'),
                      ('matched','Six windows'),('prefix','Two 192-step prefixes')):
        noise = data['limits'][key]
        results = [r[key] for r in data['pairs']]
        def extent(field,fmt):
            values = [r[field] for r in results]
            return fmt(min(values))+' to '+fmt(max(values))
        scored.append([label,ms(noise['qpc']),mc(noise['cycles']),extent('qpc',ms),extent('cycles',mc),
                       f"{sum(r['clears'] for r in results)}/{len(results)}"])
    typical = []
    for mode in 'AB':
        cohort = [r for r in data['timed'][2:] if r['mode']==mode]
        def mid(group,key):
            return median(row[group][key] for row in cohort)
        typical.append([mode,ms(mid('setup','rig_qpc')),f"{mid('setup','rig_qpc')/260:.2f}",
                        mc(mid('setup','rig_cycles')),ms(mid('setup','rig_cpu100')),
                        ms(mid('setup','admit_qpc')),mc(mid('setup','admit_cycles')),
                        f"{mid('whole','step')/1000:.2f}",mc(mid('whole','main_cycles'))])
    changes = [[name,axis,f'{a:.12g}',f'{b:.12g}',f'{d*1000:.6g}'] for name,axis,a,b,d in data['activation']['changes']]
    return dict(
        typical=fixed.table('Median|Rig ms|µs per rig|Rig Mcycles|Coarse CPU ms|Admission ms|Admission Mcycles|576 steps ms|576 steps Mcycles',typical),
        activation=fixed.table('First solve|Axis|Original m|Deferred m|Difference mm',changes),
        first=fixed.table('Block|Step|Slot|Original overlap order|With bodies removed|Position Δ mm|Floor point Δ mm|Later steps with changed work',first),
        costs=fixed.table('Run|Rig ms|Rig Mcycles|Attach ms|Attach Mcycles|Admission ms|Release ms|Objects|Nodes|Net MiB|Peak private MiB',setup),
        score=fixed.table('Scope|Noise ms|Noise Mcycles|Saved ms|Saved Mcycles|Pairs clearing both',scored),
        later=fixed.table('Run|Six windows ms|Six Mcycles|Over 3 ms of 6|Worst of 576 µs|Over 3 ms of 576|First use ms|Contact samples|First changed state',follow))


def verify_document(content, sections):
    for name,value in sections.items():
        start,end = '<!-- motion:'+name+' -->','<!-- /motion:'+name+' -->'
        require(content.count(start)==content.count(end)==1 and
                content.split(start)[1].split(end)[0]=='\n'+value+'\n','Stale '+name+' table')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--check',action='store_true',help='also verify the tables in the implementation plan')
    parser.add_argument('--json',action='store_true',help='include per-process and paired measurements')
    args = parser.parse_args()
    data = collect(source_record())
    sections = tables(data)
    if args.check:
        verify_document(owner.DOC.read_text(encoding='utf-8'),sections)
    if args.json:
        print(json.dumps(data,indent=2))
    elif not args.check:
        print('\n\n'.join(sections.values()))
    else:
        print('Verified the first changed overlaps, 3,978 records per trace, two controls and five pairs.',
              'First use is unqualified. M2 remains at 1/2.')
    return 0


if __name__=='__main__':
    sys.exit(main())
