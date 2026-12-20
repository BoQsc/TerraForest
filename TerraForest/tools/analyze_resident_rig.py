# SPDX-License-Identifier: 0BSD
"""Reconstruct the disabled rigid-library decision. No launches or scored attempts."""
import argparse
import base64
from collections import Counter
import hashlib
import json
import math
import re
import struct
import sys

import analyze_resident_authority as authority
import analyze_resident_first_use as first
import analyze_resident_recovery as old
from analyze_resident_first_use import HERE, FIXTURE, STREAM, GROUP, RATES, LENGTHS, span, ms, exceeded
from analyze_resident_recovery import BASE, ENTRY, WORDS, HEADER, payload, require, load_manifest

CROWD = 'resident_rig_crowd'
ORDER = [(m,rate,prime) for prime in (False,True) for rate in RATES for m in 'FG']
SCENARIOS = ('Live', 'Reload', 'Dual A', 'Dual B', 'Hand removed', 'Replacement')
COUNTS = (48,12,9,9,9,9)
REVIEW = ([7,14,27,34,41], [9], [4], [4], [2], [7])
GRIP = ('Physical_LeftHand','Physical_RightHand')
table = authority.table


def archive(stage):
    require(re.fullmatch('[a-z0-9-]+',stage), 'Expected retained stage')
    owner,stage,base = ('resident-views','owner','660c25ed') if stage=='views' else ('resident-rig',stage,'591969ce')
    path = BASE.parent/'retained_artifacts'/f'{owner}-{stage}-20261217.archive.json'
    data = load_manifest(path)
    meta = data['provenance']
    require(meta['base'] == base and meta['owner'] == owner
            and meta['scored'] is False, 'Different owner, revision or scored run')
    files = {f['path']:f['sha256'] for f in data['files']}
    entries = meta['captures']
    require(entries and len({row[0] for row in entries}) == len(entries), 'Duplicate capture')
    for stamp, sha, _ in entries:
        require(files.get(f'reports/checks/{stamp}/run.json') == sha, 'Untracked capture')
    return entries, files


def qualify(entry, mode, previous, scene=FIXTURE, rate=60, saved=None, primed=False, *,
            view=None, survey=False, contact=None):
    stamp, run, log = old.checked_capture(entry)
    flags = [*old.FIXED, old.FLAGS['B'], authority.SWITCH]
    if scene == FIXTURE:
        flags.append('--authority-route')
    elif scene == GROUP:
        if primed:
            flags.append('--authority-primed')
        flags.append('--authority-input=' + saved)
    elif scene == STREAM:
        flags = [*old.FIXED[:2], '--forest', '--gameplay-construction', '--no-zombies',
                 '--tf-world-residents', '--tf-collision-readiness', old.FLAGS['B'],
                 '--authority-forest', authority.SWITCH]
    elif scene == 'resident_workload':
        require((mode == 'M' or (mode == 'P' and survey)) and rate == 60 and not primed and saved is None,
                'Wrong encounter survey')
    elif scene != CROWD:
        raise ValueError('Unknown workload')
    flags.extend(['--tf-first-use','--rig-evidence'])
    if mode in ('G','E'):
        flags.append('--tf-rig-library')
    if mode in ('M','P'):
        flags.append('--tf-resident-model')
    if survey:
        require(scene in (FIXTURE, CROWD, 'resident_workload') and mode in ('M','P') and rate == 60
                and view is None and not primed and saved is None, 'Wrong paired survey')
        flags.append('--collision-survey')
        if mode == 'P':
            flags.append('--tf-resident-primitives')
    if view is not None:
        require(view in VIEW_CASES and scene==FIXTURE and mode=='M', 'Wrong model or view fixture')
        flags.append('--view-case='+view)
    if mode == 'E':
        require(scene == FIXTURE, 'Exact witness outside fixture')
        flags.append('--rig-original-shapes')
    if contact is not None:
        require(mode == 'M' and not survey and view is None and scene in (FIXTURE,CROWD)
                and run.get('contact_cell') == contact and contact in ('M','C','R'), 'Wrong physical cell')
        flags.append('--contact-proof')
        if contact != 'M':
            flags.append('--tf-contact-construction' if contact == 'C' else '--tf-contact-registration')
    cmd, result, pin = run['command'], run['result'], run['fixed_inputs']
    require((mode in ('F','G','E','M') or (survey and mode == 'P')) and run['mode'] == mode and run['previous'] == previous
            and run['scope'] == scene and run['verified_after'] and result['passed']
            and not result['diagnostics'] and result['exit_code'] == 0
            and result['private_desktop'] and result['runtime_slot']['qualified'], 'Unqualified process')
    power = result['process_observer']
    require(power['passed'] and len(power['rows']) >= 2 and
            all(r[1:3] == [1, old.QUIET] for r in power['rows']), 'Different power conditions')
    token = re.fullmatch(r'--world-slot=check_([0-9a-f]{32})', cmd[12])
    script = f'tests/{scene}.gd'
    require(cmd[1:12] == ['--path', str(HERE), '--log-file', str(BASE/stamp/'engine.log'),
                          '--headless', '--fixed-fps', str(rate), '--script',
                          'res://'+script, '--', '--temporary'] and token and
            cmd[13:] == ['--derived-cache=user://' + scene + '_' + token[1],
                         '--check-evidence-dir=' + str(BASE/stamp), *flags], 'Changed workload')
    require(result['launch_inputs']['sha256'] == hashlib.sha256(json.dumps(pin,sort_keys=True).encode()).hexdigest()
            and run['engine_sha256'] == pin['engine'] and run['test_sha256'] == pin['resident'][script],
            'Input drift')
    return (cmd[0], pin), log.decode('utf-8-sig')


def raw(encoded):
    return base64.b64decode(encoded,validate=True)


def fingerprint(binary):
    # Godot var_to_bytes(PackedByteArray) on this pinned build.
    require(len(binary)%4 == 0, 'Unaligned binary')
    return hashlib.sha256(struct.pack('<II',29,len(binary))+binary).hexdigest()


def vectors(encoded, expected=None):
    points = list(struct.iter_unpack('<fff',raw(encoded)))
    require((len(points) == expected if expected is not None else len(points)>=4)
            and all(math.isfinite(x) for v in points for x in v), 'Invalid float32 evidence')
    return points


def packet(encoded, layout):
    """Check all headers in physical order and every key without losing multiplicity."""
    data = raw(encoded)
    points = []
    at = 0
    for bone, shapes in layout.items():
        require(at+HEADER.size<=len(data),'Missing body')
        index,n = HEADER.unpack_from(data,at)
        at += HEADER.size
        require(bone == index and 0 <= n < min(old.ARENA,180*shapes), 'Wrong body or clipped')
        keys = []
        for _ in range(n):
            require(at+ENTRY.size<=len(data), 'Partial contact')
            item = data[at:at+ENTRY.size]
            peer,local,other,*fields = ENTRY.unpack(item)
            require((peer in (-1,-2) or peer in layout) and 0 <= local < shapes and other >= 0
                    and (peer < 0 or other < layout[peer]) and all(map(math.isfinite,fields)),
                    'Wrong contact key')
            keys.append(WORDS.unpack(item))
            points.append((bone,item,(0,0,0)))
            at += ENTRY.size
        require(keys == sorted(keys),'Changed contact order')
    require(at == len(data) and len(points) < old.ARENA,'Trailing bytes or saturated arena')
    return points


def shape_fields(shape):
    local,margin,cloud,disabled = shape
    require(not disabled and vectors(local,4) == [(0,0,0),(1,0,0),(0,1,0),(0,0,1)],'Inactive or displaced shape')
    return vectors(cloud)


def parse_geometry(geometry, shortened):
    require(len(geometry) == 15-int(shortened) and geometry[0][0] == 'Physical_Hips'
            and len({g[0] for g in geometry}) == len(geometry)
            and any(g[0]==GRIP[0] for g in geometry) != shortened,'Wrong membership')
    layout = {}
    points = 0
    for i,(name,index,pose,joint,shapes,order) in enumerate(geometry):
        hand = name in GRIP
        vectors(pose,12)
        require(0<=index<59 and index not in layout and len(shapes)==(16 if hand else 1)
                and len(set(order))==len(order)==(16 if hand else 0)
                and (joint!=0)==(i>0),'Invalid rig shape, joint or proxy order')
        layout[index] = len(shapes)
        for shape in shapes:
            require(abs(shape[1]-(.002 if hand else .003))<1e-8,'Changed margin')
            points += len(shape_fields(shape))
    require(sum(layout.values())==45-16*shortened,'Lost a proxy')
    return layout,points


def check_trace(x,f,witness, *, geometry=parse_geometry):
    require(len(witness['records']) == len(COUNTS) and len(raw(witness['input'])) == 1328 and
            fingerprint(raw(witness['input'])) == x['restore']['save'], 'Missing or changed save')
    proof = []
    for case in f['pressure']:
        first.pressure_signature(case)
        for i in range(len(case['geometry'])):
            proof.append([p[i][2] for p in case['states'][2:]])
    rows = [f['ordered'],f['restored'],*proof]
    meshes = [f['sample']['geometry'],None,*[m for p in f['pressure'] for m in p['geometry']]]
    tokens = set()
    for i,(r,n,expected,mesh) in enumerate(zip(witness['records'],COUNTS,rows,meshes,strict=True)):
        key = r['world'],r['generation']
        require(key not in tokens and key[0]==int(i>=2) and key[1]>0 and r['saved']==(i==1)
                and len(r['frames'])==n, 'Lost or reused body')
        tokens.add(key)
        layout,size = geometry(r['geometry'],i==4)
        if mesh:
            require([mesh[k] for k in ('points','shapes','bodies','constraints')] ==
                    [size,sum(layout.values()),len(layout),len(layout)-1], 'Incomplete geometry witness')
        require([j for j,frame in enumerate(r['frames']) if frame[3]]==REVIEW[i],'Missing support review')
        previous = None
        for frame,receipt in zip(r['frames'],expected,strict=True):
            state,asleep,encoded,review,held,peers = frame
            vectors(state,6*len(layout))
            require(len(asleep)==len(layout) and all(isinstance(b,bool) for b in asleep) and not peers
                    and [held,fingerprint(raw(encoded))]==receipt[:2], 'Unmatched solved record')
            points = packet(encoded,layout)
            if held:
                require(previous == points,'Changed held contacts')
            if review:
                require(previous is not None and not held and
                        review == dict(authority.selection(previous,review['resting']),resting=review['resting']),
                        'Different review of the preceding solve')
                require(authority.selection(previous)==authority.selection(previous[::-1]),'Order-sensitive review')
            previous = points
    if 'placements' in witness:
        require([r[0] for r in witness['placements']]==[-1,0,1,111,200,201,164],'Missing admission sample')
        for _,fields,code,count in witness['placements']:
            vectors(fields,180)
            require(count==40 and re.fullmatch('[0-9a-f]{64}',code),'Wrong model witness')


def series(entries, modes, scene, pin=None, members=None):
    """Check launch order within a single protected, exclusive session."""
    previous = []
    for entry, mode in zip(entries, modes, strict=True):
        key, log = qualify(entry, mode, previous, scene)
        if pin is None:
            pin = key
            if members is not None:
                first.pinned(pin[1], members)
        require(key == pin, 'Inputs changed within series')
        previous.append(entry[0])
        yield mode, key, log


def library(report, bodies, shapes, saved, placements=None):
    require(report['ready'] and not report['rejected'] and
            [report[k] for k in ('source_bodies','source_shapes','source_points','joint_settings')]
            == [15,45,8260,268] and report['activated_bodies'] == bodies and
            report['activated_shapes'] == shapes and report['saved'] == saved and
            (placements is None or report['placements'] == placements), 'Unaccounted model or activation')


def bound(report):
    s = report['supply']
    require(s['enabled'] and not s['invalid'] and s['limit'] == 2 and
            s['ready']+s['consumed'] == s['prepared'] and s['ready']+s['pending'] <= 2 and
            s['overruns'] <= s['slices'] and (s['peak_us'] > 750) == bool(s['overruns']),
            'Stale supply or unaccounted service')
    return s


def fixed(log, mode):
    x,f = first.read_pair(log,'F')
    witness = payload(log,'RIG_TRACES ')
    check_trace(x,f,witness)
    require('placements' in witness and 'exact' in witness, 'Missing separation evidence')
    if mode == 'E':
        pairs = witness['exact']
        require([i for i,_,_ in pairs] == [0]*2+[1]*5 and len({(i,g) for i,g,_ in pairs})==7 and
                all(g > 0 and n == 15 for _,g,n in pairs), 'Did not isolate the original fit')
    else:
        require(not witness['exact'],'Unexpected disconnection')
    if mode in ('F','M'):
        first.validate((x,f))
    for world, w in enumerate(f['worlds']):
        s = bound(w['first'])
        if mode == 'M':
            require(s['clip_bindings'] == s['policy_reads'] == (2,7,1)[world] and
                    s['joint_reads'] >= 15 and s['joints'] == 15, 'Missing shared model')
        if mode in ('F','M'):
            continue
        first.timeline(w['timeline'],2+sum(LENGTHS[:world]),LENGTHS[world])
        n = (2,4,0)[world]
        first.complete(w['first'],n)
        c,r,life = w['collision'],w['recovery'],w['ownership']
        first.queues(c,0,0,0)
        require(not life['active'] and not life['fault'] and not life['open'] and
                life['completed'] == LENGTHS[world] and r['attached'] == r['retired'] == n and
                life['admitted'] == life['released'] == (4,7,1)[world] and
                life['activated'] == (1,4,0)[world] and life['deaths'] == (1,5,0)[world] and
                r['clipped'] == r['exhausted'] == r['ambiguous'] == r['incomplete'] == 0,
                'Unreleased life or incomplete reader')
        require(c['physics_owner'] and c['templates']==1 and c['queries']==45 and
                c['bound']==c['prepared']==c['shapes']==c['rest_batches']==c['build_us']==0 and
                c['wrong_source']==c['rejected_threads']==c['rejected']==0 and
                c['fallback']==((1,4,0)[world] if mode=='E' else 0) and
                c['selected']==12136 and c['source_vertices']==12082 and
                s['consumed']==s['placed']==(2,7,2)[world] and
                s['resumed']==s['misses']==int(world==1) and s['registered']==(2,7,1)[world],
                'Unexpected hull work, admission or shortage')
        enabled = int(mode=='G')
        library(c['library'],enabled*(30,59,0)[world],enabled*(90,164,0)[world],
                enabled*int(world==0),(3,7,2)[world])
        require(c['library']['activated']==n*enabled, 'Different activated set')
    return x,f,witness


def independent(ref, sample, *, primitives=False):
    """All non-contact inputs and outputs on the fixed route, including the still living actor."""
    a,f,w = ref
    b,g,t = sample
    require(all(a[k] == b[k] for k in ('qpc','events','instances','slides')) and
            all(l[:2] == r[:2] for l,r in zip(a['states'],b['states'],strict=True)) and
            all(a['restore'][k] == b['restore'][k] for k in ('identity','pending','published')) and
            all(f[k] == g[k] for k in ('events','route','checks')) and
            all(f['deferred'][k] == g['deferred'][k] for k in ('published','writes','history')) and
            f['sample']['geometry']['pose']==g['sample']['geometry']['pose'],
            'Changed actor, navigation, event, sampled pose, publication or store')
    for l,r in zip(f['pressure'],g['pressure'],strict=True):
        require(l['states'][:2]==r['states'][:2] and
                all(a['pose']==b['pose'] for a,b in zip(l['geometry'],r['geometry'],strict=True)) and
                (l['name']=='both' or all(a[1]==b[1] for a,b in zip(l['states'][2:],r['states'][2:],strict=True))),
                'Changed pressure input or unaffected actor')
    for l,r in zip(f['worlds'],g['worlds'],strict=True):
        require(l['ownership']==r['ownership'],'Changed generation or operation count')
    require([i for i,_,_ in f['binding']] == [i for i,_,_ in g['binding']] and
            all(a==b and all(x[:2]+x[3:5]==y[:2]+y[3:5] for x,y in zip(c,d,strict=True))
                for (_,a,c),(_,b,d) in zip(f['binding'],g['binding'],strict=True)) and
            all(a[2:]==b[2:] for a,b in zip(w['placements'],t['placements'],strict=True)),
            'Changed capsule, body offset, joint, bone transform, animation or display')
    for i,(l,r) in enumerate(zip(w['records'],t['records'],strict=True)):
        if i!=1:
            require(all(a[:4]==b[:4] and (primitives or a[5:]==b[5:])
                        for a,b in zip(l['geometry'],r['geometry'],strict=True)),
                    'Changed handoff frame, joint or proxy order')


def identical(ref,sample):
    first.compare(ref[:2],sample[:2])
    require(all(ref[2][k]==sample[2][k] for k in ('placements','records','input')),
            'Changed physical geometry, dormant space, motion, contact, save or support')


VIEW_CASES = ('original','original','hidden','split')


def check_view(name, count, actual):
    """Check display lifetime before excluding its count from simulation equality."""
    require(name in VIEW_CASES, 'Unknown view')
    hidden = [False,[]]
    normal = [False,[40]]
    def masks(a,b):
        return [False,[[4096,a],[8192,b]]]
    left = masks('BoxMesh','QuadMesh')
    right = masks('QuadMesh','BoxMesh')
    expected = {
        'original': (40, [[0,[True,[]]],[28,normal],[56,hidden],[80,normal]]),
        'hidden': (0, [[0,hidden]]),
        'split': (2, [[0,hidden],[28,left],[40,right],[56,hidden],[80,left],
                      [96,right],[112,left],[133,right]])}
    require((count,actual)==expected[name], f'Unexpected {name} view history: {actual!r}')


def view_sample(log, name):
    sample = fixed(log,'M')
    observed,states = payload(log,'VIEW_RESULT ')
    require(observed==name, 'Unexpected view selector')
    check_view(name,sample[0]['instances'],states)
    return sample


def compare_views(reference, sample):
    # Both raw counts have already been checked against the selected displays.
    # Preserve the original records and compare every gameplay field as before.
    def gameplay(row):
        return (dict(row[0],instances=None),*row[1:])
    a,b = gameplay(reference),gameplay(sample)
    independent(a,b)
    identical(a,b)


def raw_offsets(control, sample):
    """Where direct server report hashes differ, including held observations."""
    offsets = [i for i,(l,r) in enumerate(zip(control['states'],sample['states'],strict=True))
               if l[-1]!=r[-1]]
    if len(offsets)>1 and offsets[-1]-offsets[0]+1==len(offsets):
        return f'{offsets[0]}–{offsets[-1]}'
    return ', '.join(map(str,offsets)) or 'None'


def verify_views(model_key, model_reference):
    """Match the new protected runs to M. Only the test and launcher may change."""
    entries, members = archive('views')
    previous = []
    baseline = control = None
    rows = []
    changed = {'tests/resident_first_use.gd','tools/run_resident_world_step.py'}
    for entry, name in zip(entries, VIEW_CASES, strict=True):
        key,log = qualify(entry,'M',previous,view=name)
        if baseline is None:
            first.pinned(key[1],members)
            old_files,new_files = model_key[1]['resident'],key[1]['resident']
            require(old_files.keys()==new_files.keys() and
                    {p for p in old_files if old_files[p]!=new_files[p]}==changed and
                    key==(model_key[0],dict(model_key[1],resident=new_files)),
                    'Changed gameplay, save, engine or native inputs in the view check')
            baseline = key
        require(baseline==key, 'Changed the view fixture between runs')
        sample = view_sample(log,name)
        compare_views(model_reference,sample)
        if control is None:
            control = sample[0]
        x = sample[0]
        rows.append([name,x['instances'],raw_offsets(control,x),raw_offsets(control['restore'],x['restore']),
                     len(x['states']),sum(len(r['frames']) for r in sample[2]['records']),
                     len(raw(sample[2]['input']))])
        previous.append(entry[0])
    return table(['Display','Replacement instances','Raw live offsets','Raw reload offsets',
                  'Turns sampled','Physical records','Save bytes'],rows)


def original_evidence(entries,members):
    # The control and model series share all assets and gameplay inputs.
    require(len(entries)==36, 'Missing owner receipts')
    pin, models = compare_fixed(entries[:4],'FMFM',members=members)
    crowd = []
    for mode,_,log in series(entries[8:12],'FMFM',CROWD,pin):
        sample = crowded(log,mode)
        if crowd:
            compare_crowds(crowd[0][1],sample,True)
        crowd.append((mode,sample))
    views = verify_views(pin,models[1][1])
    return dict(models=models,model_crowd=crowd,views=views)


def compare_fixed(entries, modes, pin=None, members=None):
    rows = []
    for mode,key,log in series(entries,modes,FIXTURE,pin,members):
        sample = fixed(log,mode)
        if rows:
            independent(rows[0][1],sample)
            if mode in ('F','M'):
                identical(rows[0][1],sample)
        if len(rows)>=2:
            identical(rows[-2][1],sample)
        rows.append((mode,sample))
    return key,rows


def library_jobs(mask, label, extra):
    """Only membership checks replace fitting. Publication still owes the original appointment."""
    due = authority.appointment(mask)
    require(not mask & 1 and extra == {'early':'validate','late':'revalidate pelvis'}.get(label,''),
            'Unexpected intervention or mask')
    count = 15 - mask.bit_count() - int(label=='early')
    jobs = authority.expected_jobs(mask)[:25] + ['validate']*count
    require(len(jobs)<due, 'Membership work would miss appointment')
    return jobs + ['hold']*(due-1-len(jobs)) + ['miss' if label=='late' else 'publish']


def historical_payload(entry, name):
    return payload(old.checked_capture(entry)[2].decode('utf-8-sig'), name+' ')


def schedules(entries, pin):
    prior = authority.archive('owner')[0]
    saved = historical_payload(prior[0],'RECOVERY_RESULT')['fixture']
    refs = {p:historical_payload(prior[k],'AUTHORITY_RESULT') for p,k in ((False,8),(True,11))}
    require(refs[False]['cases'][0]['handoff']!=refs[True]['cases'][0]['handoff']==authority.HANDOFF,
            'Model history was erased')
    previous, comparisons, shared = [], [], {}
    for entry,(mode,rate,prime) in zip(entries,ORDER,strict=True):
        key,log = qualify(entry,mode,previous,GROUP,rate,saved,prime)
        require(key==pin and 'AUTHORITY_SCHEDULE passed=true' in log, 'Changed schedule inputs')
        data = payload(log,'AUTHORITY_RESULT ')
        report = payload(log,'FIRST_SCHEDULE ')
        require(data['save']==authority.SOURCE, 'Changed archived input')
        first.complete(report,6,rate==30)
        bound(report)
        authority.check_schedule(data,rate,True,prime,job_plan=library_jobs if mode=='G' else None)
        if mode=='F':
            authority.compare_schedule(refs[prime],data,False)
        else:
            library(report['library'],88,253,6)
            if prime in shared:
                authority.compare_schedule(shared[prime],data,False)
            else:
                shared[prime] = data
        previous.append(entry[0])
        comparisons.append((mode,rate,prime,data,report))
    return comparisons


SECTION = '69f8e9c26a0c60b00c0e8c5b7c7421c06bfe913d516500256ba5bd9da8fc7195'
REQUESTS = ((44,30),(45,2),(41,2),(43,2),(42,2),(40,2))
SEGMENTS = (('Living',0,0,288),('Restoring',1,0,576),('Loaded',1,576,864))


def live_signature(row):
    # The five cost counters and the host planning timer are not operations.
    work = row[1]
    require(len(work) in (0,12), 'Unexpected turn counters')
    return work[:3]+work[9:],row[2],row[3][0]


def crowd_leases(world, use_library, *, primitives=False):
    seen, units = set(), []
    start = 0
    for (tick,lease,layout),(actor,mask) in zip(world['requests'],REQUESTS if world['loaded'] else (),strict=True):
        jobs = library_jobs(mask,'full','') if use_library or primitives else authority.expected_jobs(mask)
        shapes = 15-mask.bit_count() if primitives else (26 if mask==30 else 44)
        authority.check_lease(lease,authority.appointment(mask),holds=jobs.count('hold'))
        require(lease['max_grants_in_draw']==1 and lease['generation']>0 and lease['generation'] not in seen and
                lease['identity']==actor and lease['request_tick']==world['times'][start][0] and
                tick==start+len(jobs) and layout['count']==shapes and
                re.fullmatch('[a-f0-9]{64}',layout['sha256']), 'Wrong restoration or member')
        seen.add(lease['generation'])
        units.extend([[start+i,actor,name] for i,name in enumerate(['open',*jobs])])
        start = tick+1
    require(units==[row[:3] for row in world['leases']] and all(len(r)==4 and r[3]>=0 for r in world['leases']),
            'Missing or repeated recovery grant')


def crowded(log, mode):
    data = payload(log,'RIG_CROWD ')
    require('RIG_CROWD_CHECK passed=true' in log and data['qpc']>0 and data['workers']==12 and
            data['section']==SECTION and [w['loaded'] for w in data['worlds']]==[False,True],
            'Incomplete or different crowded workload')
    for full,w in enumerate(data['worlds']):
        frames = (302,878)[full]
        first.timeline(w['times'],(2,304)[full],frames)
        life,costs,work = w['owner'],w['recovery'],w['work']
        n = 6*full
        first.complete(w['first'],n)
        s = bound(w['first'])
        require(s['misses']==11 and s['registered']==s['consumed']==2 and
                life['admitted']==life['released']==13+n and life['completed']==len(work)==frames and
                not life['active'] and not life['fault'] and not life['open'] and life['turns']==(3835,11323)[full] and
                costs['attached']==costs['retired']==life['restored']==n and costs['frames']==3885*full and
                costs['ambiguous']==costs['clipped']==costs['exhausted']==costs['incomplete']==0 and
                len(work[-1])==1 and all(len(r[0])==8 for r in work), 'Lost a resident or a solve')
        crowd_leases(w,mode=='G',primitives=mode=='P')
        if mode=='G':
            library(w['first']['library'],81*full,246*full,n)
        if mode in ('M','P'):
            require(s['clip_bindings']==s['policy_reads']==13 and s['joint_reads']==195 and s['joints']==15,
                    'Lost a model binding')
        for i,row in enumerate(work[:-1]):
            expected = max(0,min(13,frames-2-i))
            counters,_,bones = live_signature(row)
            active = sum(t<=i for t,_,_ in w['requests'])
            require(len(row)==8 and (counters or [0])[0]==expected and
                    bones==max(0,14*active-3) and 0<=row[3][1]<=bones and
                    all(re.fullmatch('[0-9a-f]{64}',row[k]) for k in (2,4,6)), 'Lost a live or restored sample')
        totals = [sum(column) for column in zip(*(live_signature(r)[0] for r in work[:-2]),strict=True)]
        require(totals==([3822,6089,259,2528,5056,2528],[11310,17074,432,7036,14072,7036])[full],
                'Changed slides, route grants or motor probes')
    return data


def compare_crowds(reference, sample, exact):
    require(reference['qpc']==sample['qpc'], 'Different step clock')
    for l,r in zip(reference['worlds'],sample['worlds'],strict=True):
        require(l['owner']==r['owner'] and all(live_signature(a)==live_signature(b) for a,b in
                zip(l['work'][:-1],r['work'][:-1],strict=True)), 'Changed turn, movement or active membership')
        if exact or not r['loaded']:
            require(all(a[3:7]==b[3:7] for a,b in zip(l['work'][:-1],r['work'][:-1],strict=True)) and
                    [x[2] for x in l['requests']]==[x[2] for x in r['requests']], 'Changed crowd follow-through')


def dense_series(entries, pattern, pin, controls):
    rows = []
    for mode,_,log in series(entries,pattern,CROWD,pin):
        data = crowded(log,mode)
        compare_crowds(controls[mode=='G'],data,True)
        rows.append((mode,data))
    return rows


def changed(a,b):
    return sum(l!=r for l,r in zip(a,b,strict=True))


def bounds(points):
    return [f(col) for col in zip(*points,strict=True) for f in (min,max)]


def shape_delta(a,b):
    count, delta = 0,0.
    for l,r in zip(a,b,strict=True):
        require(l[:2]==r[:2] and l[3]==r[3] and l[5]==r[5], 'Changed body or proxy identity')
        for x,y in zip(l[4],r[4],strict=True):
            count += int(x!=y)
            for u,v in zip(bounds(shape_fields(x)),bounds(shape_fields(y)),strict=True):
                delta = max(delta,abs(u-v))
    return count,delta


def motion(a,b):
    """Largest centre, linear and angular velocity changes over simultaneous observations."""
    pos, linear, angular = (0.,-1,-1),0.,0.
    for i,(l,r) in enumerate(zip(a,b,strict=True)):
        x,y = vectors(l[0]),vectors(r[0])
        require(len(x)==len(y) and len(x)%6==0,'Unpaired motion')
        for j in range(0,len(x),6):
            d = math.dist(x[j],y[j])
            if d>pos[0]:
                pos = (d,i,j//6)
            linear = max(linear,math.dist(x[j+4],y[j+4]))
            angular = max(angular,math.dist(x[j+5],y[j+5]))
    return pos,linear,angular


def decision(review):
    # Compare selected member, other body, proxy IDs and rest/movement flags
    # separately from exact support geometry and candidate counts.
    key = ENTRY.unpack(raw(review['key']))[:3] if 'key' in review else None
    return tuple(review.get(k) for k in ('bone','patch','resting','moving','load'))+(key,)


def observations(left,right,index):
    a,b = left['frames'],right['frames']
    layout = parse_geometry(left['geometry'],index==4)[0]
    def contact(row):
        return Counter((bone,*ENTRY.unpack(p)[:3]) for bone,p,_ in packet(row[2],layout))
    counts = [[contact(row) for row in frames] for frames in (a,b)]
    gaps = [[i for i,(l,r) in enumerate(zip(a,b,strict=True)) if l[j]!=r[j]] for j in range(5)]
    require(not gaps[4],'Different hold')
    first = counts[0][0],counts[1][0]
    centre,linear,angular = motion(a,b)
    size,extent = shape_delta(left['geometry'],right['geometry'])
    return dict(first=[q.total() for q in first],removed=first[0]-first[1],added=first[1]-first[0],
                shapes=size,extent=extent,centre=centre,name=left['geometry'][centre[2]][0][9:] if centre[2]>=0 else '',
                linear=linear,angular=angular,changed=gaps,keys=changed(*counts),
                supports=sum(decision(l[3])!=decision(r[3]) for l,r in zip(a,b,strict=True)),
                points=[sum(t.total() for t,frame in zip(rows,a,strict=True) if not frame[4]) for rows in counts])


def separation(reference,sample):
    a,f,w = reference
    b,g,t = sample
    before,after = w['records'],t['records']
    server = []
    for (_,x,_,_),(_,y,_,_) in zip(w['placements'],t['placements'],strict=True):
        u,v = vectors(x,180),vectors(y,180)
        server.extend(math.dist(u[i],v[i]) for i in range(4,180,12))
    reports = [observations(l,r,i) for i,(l,r) in enumerate(zip(before,after,strict=True))]
    return dict(contacts=b['contacts'],bytes=changed(raw(w['input']),raw(t['input'])),save=b['restore']['save'],
                admission=changed(f['binding'],g['binding']),peak=max(server),records=reports)


def summary_gap(gaps):
    return f'{gaps[0]} / {len(gaps)}' if gaps else '— / 0'


def contact_tables(batches):
    outcomes,contacts,shape,displacement = [],[],[],[]
    for name,rows in batches:
        a,b = rows[0][1],rows[1][1]
        q = separation(a,b)
        outcomes.append([name,q['admission'],f"{q['peak']*1e6:.4f}",q['contacts'],q['bytes'],q['save'][:16]])
        if name=='M':
            continue
        for label,r in zip(SCENARIOS,q['records'],strict=True):
            shape.append([name,label,r['shapes'],f"{1000*r['extent']:.3f}",' / '.join(map(str,r['first'])),
                          ' / '.join(map(str,r['points'])),r['keys']])
            gaps = r['changed']
            contacts.append([name,label,summary_gap(gaps[0]),len(gaps[1]),summary_gap(gaps[2]),len(gaps[3]),r['supports']])
            d,i,_ = r['centre']
            displacement.append([name,label,r['name'],i,f'{d*1000:.3f}',f"{r['linear']:.4f}",f"{r['angular']:.4f}"])
    return sections([
        ('Effects relative to each paired F', ['Mode','Binding samples Δ','Server µm','Raw live points','Save bytes Δ','Save SHA-256 prefix'],outcomes),
        ('Ordered geometry and contacts', ['Mode','Event','Shapes Δ','Extent Δ mm','First points F / test','Fresh points F / test','Pair counts Δ'],shape),
        ('Downstream differences', ['Mode','Event','First motion / count','Sleep Δ','First packet / count','Review Δ','Decision Δ'],contacts),
        ('Peak changes from the paired control', ['Mode','Event','Body','Observation','Centre mm','Linear m/s','Angular rad/s'],displacement)])


def sections(tables):
    return '\n\n'.join('### '+title+'\n\n'+table(head,rows) for title,head,rows in tables)


def surface_samples(log, signatures, layout):
    steps = payload(log,'RIG_FOREST ')
    require(len(steps)==5, 'Missing initial streamed observations')
    for i,(player,(body,sleep,encoded,review,held,surfaces)) in enumerate(steps):
        vectors(player,5)
        vectors(body,6*len(layout))
        hits = packet(encoded,layout)
        require(not held and len(sleep)==len(layout) and all(isinstance(s,bool) for s in sleep) and
                len(hits)==len(surfaces) and hashlib.sha256(raw(encoded)).digest()==
                signatures[i*64+32:i*64+64], 'Incomplete or unmatched surface witness')
        for (_,contact,_),peer in zip(hits,surfaces,strict=True):
            target,_,shape = ENTRY.unpack(contact)[:3]
            require(len(peer)>=3 and peer[0]>0 and peer[1]>shape and
                    (peer[2]!='StaticBody3D' or (len(peer)==4 and peer[3])) and
                    (target<0 or (peer[2]=='NativeResidentPhysicalBone' and peer[3]==target)),
                    'Unidentified surface or wrong member')
    return steps


def streamed(entries, pin, layout):
    prior = authority.archive('owner')[0][18]
    log = old.checked_capture(prior)[2].decode('utf-8-sig')
    phases,pushes,world = authority.world_result(log,True)
    baseline = authority.forest_signature(payload(log,'FOREST_STREAM '))
    rows = []
    for mode,_,log in series(entries,'FGFG',STREAM,pin):
        a,b,work = authority.world_result(log,True,holds=32*int(mode=='G'))
        actual = authority.forest_signature(payload(log,'FOREST_STREAM '))
        require('PASS consecutive solved world records' in log and actual[0]==baseline[0],
                'Different player, home, body or death input')
        evidence = surface_samples(log,actual[1],layout)
        def signature(item):
            return {k:v for k,v in item['contacts'].items() if not k.endswith('_us')}
        work['stream'] = dict(diff=first.divergence(baseline[1],actual[1]),
                              phases=changed(a,phases),pushes=b,digest=hashlib.sha256(actual[1]).hexdigest(),
                              samples=evidence,matched=(a,b)==(phases,pushes) and baseline==actual and
                              signature(work)==signature(world))
        receipt = payload(log,'FIRST_FOREST ')
        first.complete(receipt,2)
        bound(receipt)
        if mode=='G':
            library(receipt['library'],30,90,1)
        rows.append((mode,work,receipt))
    return rows


def history():
    stages = {}
    for name,modes in [('controls','FF'),('library','G'),('frame','FG'),('registration','G')]:
        entries,members = archive(name)
        rows = []
        require(len(entries)==len(modes)+int(name=='registration'),'Wrong number of historical checks')
        for mode,pin,log in series(entries[:len(modes)],modes,FIXTURE,members=members):
            sample = first.read_pair(log,'F')
            witness = payload(log,'RIG_TRACES ')
            check_trace(*sample,witness)
            if mode=='F':
                first.validate(sample)
            rows.append((*sample,witness))
        stages[name] = rows
        if name=='registration':
            prior = authority.archive('owner')[0]
            save = historical_payload(prior[0],'RECOVERY_RESULT')['fixture']
            key,log = qualify(entries[1],'G',[],GROUP,60,save)
            require(key==pin, 'Interim schedule inputs changed')
            authority.check_schedule(payload(log,'AUTHORITY_RESULT '),60,True,False,job_plan=library_jobs)
    a,b = stages['controls']
    first.compare(a[:2],b[:2])
    require(a[2]==b[2], 'Unstable original contacts')
    ref,aligned = stages['frame']
    first.compare(a[:2],ref[:2])
    ref_bones = ref[1]['binding'][0][2]
    first_try = stages['library'][0]
    corrected = stages['registration'][0]
    def offsets(sample):
        return changed([b[0] for b in ref_bones],[b[0] for b in sample[1]['binding'][0][2]])
    require(offsets(first_try)==8 and offsets(aligned)==offsets(corrected)==0 and
            [r[0]['contacts'] for r in (a,first_try,aligned,corrected)]==[2310,2281,2297,2297],
            'Lost first-frame or contact failure')
    failed,_ = archive('profiler')
    _,run,log = old.checked_capture(failed[0])
    require(len(failed)==1 and run['mode']=='F' and not run['result']['passed'] and
            b'ERROR: Expected one integration per resident' in log, 'Lost failed instrumentation')
    entries,members = archive('density')
    early = []
    require(len(entries)==3,'Changed crowd controls')
    for mode,pin,log in series(entries[:2],'FF',CROWD,members=members):
        early.append(crowded(log,mode))
    key,log = qualify(entries[2],'G',[],CROWD)
    require(key==pin,'Changed crowd inputs')
    g = crowded(log,'G')
    compare_crowds(early[0],early[1],True)
    compare_crowds(early[0],g,False)
    entries,members = archive('handoff')
    _,witnesses = compare_fixed(entries,'FEFE',members=members)
    return stages,witnesses,early,g


def verify(entries,members):
    require(len(entries)==36, 'Expected eight fixed, eight crowd, twelve schedule, four forest and four ordinary checks')
    stages,exact,early,initial = history()
    pin,models = compare_fixed(entries[:4],'FMFM',members=members)
    _,combined = compare_fixed(entries[4:8],'FGFG',pin)
    for row in (exact,models,combined):
        first.compare(stages['controls'][0][:2],row[0][1][:2])
    controls = early[0],initial
    model_crowd = dense_series(entries[8:12],'FMFM',pin,controls)
    combined_crowd = dense_series(entries[12:16],'FGFG',pin,controls)
    grouped = schedules(entries[16:28],pin)
    layout = parse_geometry(combined[0][1][2]['records'][0]['geometry'],False)[0]
    forest = streamed(entries[28:32],pin,layout)
    authority.ordinary(entries[32:])
    return dict(stages=stages,early=early,exact=exact,models=models,combined=combined,
                model_crowd=model_crowd,combined_crowd=combined_crowd,grouped=grouped,forest=forest)


def barriers(data, *, original=False):
    failures = set()
    for key in (('models',) if original else ('exact','models','combined')):
        for mode,(x,f,witness) in data[key][1::2]:
            if any(exceeded(span(r),x['qpc']) for w in f['worlds'] for r in w['timeline']):
                failures.add(mode+' fixed steps')
            if any(w['first']['supply']['overruns'] for w in f['worlds']):
                failures.add(mode+' refill')
            ref = data[key][0][1]
            if any(ref[2][k]!=witness[k] for k in ('placements','records','input')) or ref[1]['binding']!=f['binding']:
                failures.add(mode+' physics or save')
    for key in (('model_crowd',) if original else ('model_crowd','combined_crowd')):
        for mode,run in data[key][1::2]:
            for a,b in zip(data[key][0][1]['worlds'],run['worlds'],strict=True):
                if any(exceeded(span(r),run['qpc']) for r in b['times']):
                    failures.add(mode+' crowded steps')
                if any(l[3:7]!=r[3:7] for l,r in zip(a['work'][:-1],b['work'][:-1],strict=True)):
                    failures.add(mode+' crowded outcomes')
                if b['first']['supply']['overruns'] or any(p['overruns'] for _,p,_ in b['requests']):
                    failures.add(mode+' crowded preparation')
    if original:
        return sorted(failures)
    for (_,_,_,f,_),(_,_,_,g,report) in pairs(data['grouped']):
        if any(a[k]!=b[k] for a,b in zip(f['cases'],g['cases'],strict=True) for k in ('handoff','states','contacts')):
            failures.add('G reload outcomes')
        if any(draw_service(c)[1] for c in g['cases']):
            failures.add('G reload service')
        if report['completion']['misses']:
            failures.add('G reload steps')
    for mode,w,report in data['forest']:
        if not w['stream']['matched']:
            failures.add(mode+' streamed outcomes')
        if mode=='G':
            if w['lease']['overruns'] or report['supply']['overruns']:
                failures.add('G forest service')
            if report['completion']['misses']:
                failures.add('G forest steps')
    return sorted(failures)


def pairs(rows):
    return zip(rows[::2],rows[1::2],strict=True)


def draw_service(case):
    draws = Counter()
    for tick,draw,available,duration in case['service'][1:]:
        draws[draw] += duration
    return max(draws.values()),sum(v>750 for v in draws.values())


def named(rows,group):
    for i,(mode,sample) in enumerate(rows):
        yield f'{group}·{mode}{1+i//2}',sample


def baselines(samples):
    for i,sample in enumerate(samples,1):
        yield 'Base '+str(i),sample


def fixed_runs(d):
    yield from baselines(d['stages']['controls'])
    for group,key in [('Exact','exact'),('Model','models'),('Rig','combined')]:
        yield from named(d[key],group)


def crowd_runs(d):
    yield from baselines(d['early'])
    yield from named(d['model_crowd'],'Model')
    yield from named(d['combined_crowd'],'Rig')


def distribution(rows,hz):
    times = sorted(map(span,rows))
    n = len(times)
    return [ms(sum(times),hz*n), *(ms(times[(n*p+99)//100-1],hz) for p in (95,99,100)),
            sum(exceeded(t,hz) for t in times)]


def joined(values):
    return ' / '.join(map(str,values))


def split_times(rows,hz):
    pieces = list(map(first.segments,rows))
    require(all(sum(p)==span(r) for p,r in zip(pieces,rows,strict=True)), 'Incomplete split')
    return [ms(sum(col),len(rows)*hz) for col in zip(*pieces,strict=True)]


def fixed_tables(d):
    events,whole,parts,admissions,supply,allocations = [],[],[],[],[],[]
    for label,(x,f,witness) in fixed_runs(d):
        hz = x['qpc']
        live,pressure,other = [w['timeline'] for w in f['worlds']]
        rows = [*live,*pressure,*other]
        events.append([label,*(ms(span(r),hz) for r in (live[3],live[115],live[239],live[163],
                       pressure[2],pressure[4],pressure[16],pressure[28])),*distribution(rows,hz)[1:]])
        setup,drain = f['startup'],f['drain']
        measured = list(map(first.step_cost,rows))
        costs = measured+setup+drain
        open_ms,run_ms,free_ms,total_ms = [ms(sum(r[0] for r in group),hz) for group in (setup,measured,drain,costs)]
        peak = max(r[1] for r in f['memory'])
        whole.append([label,open_ms,run_ms,free_ms,total_ms,first.cpu(costs),first.totals(setup),
                      f'{peak/2**20:.2f} / {f["peak"]/2**20:.2f}'])
        c = f['worlds'][0]['collision']
        s = f['worlds'][0]['first']['supply']
        layout = c.get('library',{})
        cold = f['admissions'][:1]
        warm = f['admissions'][1:3]
        admissions.append([label,s['register_us'],s.get('joint_reads','—'),s.get('clip_bindings','—'),
                           c['queries'],layout.get('cook_us',c['rest_us']),c['last']['build_us'],
                           f['sample']['activation']['shape_fit_us'], f['sample']['activation']['activation_us'],f['worlds'][0]['recovery']['collect_us']])
        for name,records in [('Cold',cold),('Warm',warm),('Death',x['costs'][112:113]),
                             ('Dual',f['extra'][0]['steps'][2:3])]:
            allocations.append([label,name,ms(sum(r[0] for r in records),hz),first.cpu(records),first.totals(records)])
        if label.startswith('Rig'):
            for name,r in [('Cold',live[3]),('Death',live[115]),('Dual',pressure[4]),('Replace',pressure[28])]:
                parts.append([label,name,*split_times([r],hz),r[-1][4]-r[2][4],first.cpu([first.step_cost(r)])])
        ss = [w['first']['supply'] for w in f['worlds']]
        supply.append([label,*(joined(s[k] for s in ss) for k in ('consumed','misses','slices','overruns','peak_us')),
                       sum(s['refill_us'] for s in ss),ss[1].get('resume_us','—'),
                       sum(w['first']['completion']['misses'] for w in f['worlds'])])
    return sections([
        ('Complete fixed steps in ms', ['Run','Cold','Death','Publish','Retire','Warm','Dual','Edited','Replace',
                                         'p95','p99','Max','Over / 302'],events),
        ('All three worlds in ms', ['Run','Open','Steps','Free','Sum','CPU','Open net','Peak MiB'],whole),
        ('Live world work in µs', ['Run','Rig setup','Joint reads','Clip bindings','Queries','Initial cook',
                                    'Ticket cook','Fit','Activate','Read'],admissions),
        ('Supply by world in µs', ['Run','Used','Miss','Slices','Over 750','Peak','Total refill','Finish partial','Owner misses'],supply),
        ('Intervals within the fixed steps in ms', ['Run','Event','Entry','Deferred','Timers','Late','Engine','Receipt','Switches','CPU'],parts),
        ('Nested work and allocation observations', ['Run','Scope','ms','CPU','Net'],allocations)])


def crowd_tables(d):
    complete,run_cost,intervals,preparation,activity = [],[],[],[],[]
    for name,p in crowd_runs(d):
        hz = p['qpc']
        for world,w in enumerate(p['worlds']):
            steps = w['times']
            costs = list(map(first.step_cost,steps))
            opened,roster,drain = w['opened'],w['bound'],w['drain']
            all_costs = [opened,roster,*costs,drain]
            peak = max(r[1] for r in w['peaks'])
            run_cost.append([name,'Six' if world else 'None',ms(opened[0],hz),ms(roster[0],hz),
                             ms(sum(r[0] for r in costs),hz),ms(drain[0],hz),ms(sum(r[0] for r in all_costs),hz),
                             first.cpu(all_costs),first.cpu([roster]),first.totals([roster]),f'{peak/2**20:.2f} / {p["peak"]/2**20:.2f}'])
            if world:
                leases = [lease for _,lease,_ in w['requests']]
                s,rig = w['first']['supply'],w['recovery']
                loaded = w['work'][576:864]
                activity.append([name,rig['points'],rig['collect_us'],rig['max_us'],sum(r[3][1] for r in loaded),
                                 sum(p['overruns'] for p in leases),max(p['peak_us'] for p in leases),
                                 s['overruns'],s['peak_us'],s.get('display_links','—'),s.get('clip_bindings','—')])
                peak = max(range(576),key=lambda i:span(steps[i]))
                unit = next((r[2] for r in w['leases'] if r[0]==peak),'—')
                preparation.append([name,peak,unit,*split_times([steps[peak]],hz),
                                    sum(exceeded(span(r),hz) for r in steps[576+288:])])
        for part,world,start,end in SEGMENTS:
            w = p['worlds'][world]
            rows = w['times'][start:end]
            costs = list(map(first.step_cost,rows))
            pieces = [first.segments(r) for r in rows]
            complete.append([name,part,*distribution(rows,hz),
                             sum(exceeded(a[0],hz) for a in pieces),sum(exceeded(sum(a[1:]),hz) for a in pieces),
                             first.cpu(costs)])
            if part=='Loaded':
                jobs = [r[1] for r in w['work'][start:end]]
                intervals.append([name,*split_times(rows,hz),
                                  *(round(sum(r[i] for r in jobs)/len(jobs)) for i in range(3,9))])
    return sections([
        ('Crowded steps in ms', ['Run','Interval','Mean','p95','p99','Max','Over','Entry over','Tail over','CPU'],complete),
        ('Crowded lifetime in ms', ['Run','Saved','Open','Roster','Steps','Free','Sum','CPU','Roster CPU','Roster net','Peak MiB'],run_cost),
        ('Loaded means in ms and nested actor means in µs', ['Run','Entry','Deferred','Timers','Late','Engine','Receipt',
                                                           'Actors','Move','Intent','Animation','Ragdolls','Planning'],intervals),
        ('Loaded world activity in µs', ['Run','Fresh points','Read total','Read peak','Awake sum','Grants over','Grant peak',
                                          'Refill over','Refill peak','Mesh links','Clip bindings'],activity),
        ('Peak step during recovery in ms', ['Run','Offset','Unit','Entry','Deferred','Timers','Late','Engine','Receipt','Retire over'],preparation)])


def actor_screen(rows, work, hz):
    """Freeze each observation and remove either side of the actor callbacks.

    Only used in a steady window with no retirements. The 13 actor clocks
    run sequentially inside entry. The QPC step remains the gate.
    """
    budget = 3000*hz
    loads = []
    for row,r in zip(rows,work,strict=True):
        n,_,_,usec = r[1][:4]
        require(n==13 and usec>0, 'Expected 13 measured turns')
        total,actors = span(row)*1000000,usec*hz
        # Sensitivity to one microsecond per endpoint of each nested call.
        # This is not a bound on clock drift, preemption or probe cost.
        uncertainty = 2*n*hz
        require(actors<=first.segments(row)[0]*1000000+uncertainty, 'Actor clocks exceed entry')
        loads.append((actors,total-actors,uncertainty))
    require(loads, 'Missing steady samples')
    misses = sum(a+b>budget for a,b,_ in loads)
    both = sum(min(a,b)>budget for a,b,_ in loads)
    combination = sum(max(a,b)<=budget<a+b for a,b,_ in loads)
    groups = []
    for k in (0,1):
        peak = max(range(len(loads)),key=lambda i:loads[i][k])
        groups.append((sum(row[k]>budget for row in loads),
                       sum(row[k]-row[2]>budget for row in loads),
                       peak,ms(loads[peak][k],hz*1000000)))
    require(misses==groups[0][0]+groups[1][0]-both+combination, 'Unreconciled missed steps')
    return [misses,*groups,both,combination]


def actor_table(d):
    rows = []
    for name,p in crowd_runs(d):
        w = p['worlds'][1]
        over,actors,other,both,combination = actor_screen(w['times'][576:864],w['work'][576:864],p['qpc'])
        rows.append([name,over,joined(actors[:2]),joined(actors[2:]),joined(other[:2]),joined(other[2:]),
                     both,combination])
    return sections([('Steady loaded steps by cost outside and inside the actors',
                      ['Run','Over / 288','Actor misses','Actor peak','Other misses','Other peak','Both alone','Only together'],rows)])


def original_transition(live, dual, single, activation, pair, hz):
    """Screen the unchanged dependencies within each step. No claim about a new rig."""
    last = single['last']
    longest, install = last['longest_us'], last['install_us']
    cook = single['build_us']
    require(single['prepared'] == 1 and single['shapes'] == 45 and last['points'] == 8211 and
            0 < longest <= cook == last['build_us'] and 0 < install == single['install_us'] and
            cook+install <= last['total_us'] <= activation['shape_fit_us'] and
            0 < activation['activation_us'] and
            (activation['shape_fit_us']+activation['activation_us'])*hz <= first.segments(live)[1]*1000000,
            'Invalid single activation, nested construction or deferred interval')
    # The first pressure delivery contains just the two simultaneous fits.
    # Later reports also include cancellations and two fallback activations.
    require(pair['prepared'] == pair['requests'] == 2 and pair['shapes'] == 90 and
            pair['fallback'] == 0 and 0 < pair['build_us'] < pair['builder_us'] and
            pair['builder_us']*hz <= first.segments(dual)[1]*1000000,
            'Invalid simultaneous activation or deferred interval')
    # All other work free, with the three *sequential* spans unchanged.
    chain = longest + install + activation['activation_us']
    # All cooking free, with every other part of the very same step charged.
    remaining = span(dual)*1000000 - pair['build_us']*hz
    return [ms(span(live),hz), ms(cook,1000000), ms(chain,1000000),
            ms(span(dual),hz), ms(remaining,hz*1000000)]


def original_step(data):
    """Report only the verified original-registration control and model-only path."""
    fixed, crowd = data['models'], data['model_crowd']
    require([m for m,_ in fixed] == [m for m,_ in crowd] == list('FMFM'),
            'Expected the original registration and collision series')
    columns = []
    for i in (1,3):
        x,f,_ = fixed[i][1]
        control,model = crowd[i-1][1],crowd[i][1]
        require(x['instances'] == 40 and x['qpc'] == model['qpc'], 'Lost view replacement or clock')
        worlds = f['worlds']
        loaded = model['worlds'][1]
        hz = x['qpc']
        events = original_transition(worlds[0]['timeline'][115],worlds[1]['timeline'][4],
                                     worlds[0]['collision'],f['sample']['activation'],
                                     f['extra'][0]['delivery'],hz)
        def misses(rows):
            return f'{sum(exceeded(span(r),hz) for r in rows)} / {len(rows)}'
        columns.append([ms(control['worlds'][1]['bound'][0],hz),ms(loaded['bound'][0],hz),
                        ms(span(worlds[0]['timeline'][3]),hz),*events,
                        misses([r for w in worlds for r in w['timeline']]),
                        misses([r for w in model['worlds'] for r in w['times']]),
                        misses(loaded['times'][576:864]),
                        max(p['peak_draw_us'] for _,p,_ in loaded['requests'])])
    labels = ['Second room, 13 actors with F (ms)', 'Second room, 13 actors with M (ms)',
              'Cold pair, complete step (ms)', 'Single death, complete step (ms)',
              'Single death, construction of 45 shapes (ms)',
              'Slowest shape then installation and activation (ms)',
              'Two deaths, complete step (ms)', 'Two deaths with free shape construction (ms)',
              'Fixed steps over 3 ms / all', 'Crowded steps over 3 ms / all',
              'Of those, steady loaded steps over 3 ms / steady',
              'Largest saved-body service draw in the crowd (µs)']
    return table(['Recorded work or conditional screen','Pair 1','Pair 2'],zip(labels,*columns,strict=True))


def downstream(d):
    saved,stream = [],[]
    for (_,rate,prime,ctrl,base),(_,_,_,test,report) in pairs(d['grouped']):
        refs = list(zip(ctrl['cases'],test['cases'],strict=True))
        grants = []
        for source in (ctrl,test):
            costs = [draw_service(c) for c in source['cases']]
            grants.append(joined((sum(n for _,n in costs),max(v for v,_ in costs))))
        saved.append(['Primed' if prime else 'Empty',rate,*grants,sum(a['handoff']!=b['handoff'] for a,b in refs),
                      *(sum(changed(a[k],b[k]) for a,b in refs) for k in ('states','contacts')),
                      test['cases'][0]['lease']['held']])
    original = d['forest'][0][1]['stream']['samples']
    for i,(mode,w,report) in enumerate(d['forest']):
        samples = w['stream']['samples']
        patches = sorted({s[3] for _,b in samples for s in b[5] if s[2]=='StaticBody3D' and len(s)>3})
        diff = [sum(a[k]!=b[k] for a,b in zip(original,samples,strict=True)) for k in (0,1)]
        touched = [j for j,(_,b) in enumerate(samples) if any(s[2]=='StaticBody3D' for s in b[5])]
        stream.append([mode+str(i//2+1),*diff,joined(len(b[5]) for _,b in samples),min(touched,default='—'),
                       joined(patches),w['stream']['digest'][:16]])
    return sections([
        ('Same save, seven appointments', ['Model','Hz','F draws over / peak µs','G draws over / peak µs',
                                           'Handoffs Δ','Motion Δ','Packets Δ','Full holds G'],saved),
        ('First five streamed observations relative to F1', ['Run','Player Δ','Rig samples Δ','Contact counts',
                                                            'First static','Patch','Stream SHA-256 prefix'],stream)]) + '\n\n' + \
        first.follow_through(d['grouped'],d['forest'])


def tables(data):
    batches = [('M',data['models']),('E',data['exact']),('G',data['combined'])]
    return '\n\n'.join([contact_tables(batches),fixed_tables(data),crowd_tables(data),actor_table(data),downstream(data)])


def missed_steps(data):
    def misses(name,part,rows,hz):
        for i,r in enumerate(rows):
            if exceeded(span(r),hz):
                yield name,part,i,ms(span(r),hz),*split_times([r],hz)
    for label,(x,f,_) in fixed_runs(data):
        for world,w in enumerate(f['worlds']):
            yield from misses(label,('Live','Pressure','Deferred')[world],w['timeline'],x['qpc'])
    for label,p in crowd_runs(data):
        for w in p['worlds']:
            yield from misses(label,'Six' if w['loaded'] else 'None',w['times'],p['qpc'])


def receipt_order(entries):
    groups = (('Model',4),('Rig',4),('Model crowd',4),('Rig crowd',4),('Empty',6),('Primed',6),('Streamed',4),('Ordinary',4))
    result,at = [],0
    for name,n in groups:
        result.append('* '+name+'\n  '+' '.join('`'+e[0]+'`' for e in entries[at:at+n]))
        at += n
    require(at==len(entries), 'Receipt count')
    return '\n'.join(result)


def check_text(data,entries,document):
    begin,end = '<!-- rig-costs -->','<!-- /rig-costs -->'
    require(document.count(begin)==document.count(end)==1 and
            document.split(begin)[1].split(end)[0].strip()==tables(data), 'Changed cost tables')
    require(receipt_order(entries) in document, 'Changed capture order')
    require('Blocked by '+', '.join(barriers(data))+'.' in document, 'Wrong decision record')
    for _,world,_ in data['forest']:
        require(world['stream']['digest'] in document, 'Unrecorded stream')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--check',action='store_true',help='Check the retained cost tables and decision')
    parser.add_argument('--require-pass',action='store_true',help='Return status 2 when an acceptance gate fails')
    report = parser.add_mutually_exclusive_group()
    report.add_argument('--misses',action='store_true',help='List individual QPC misses for the fixed and crowded rooms')
    report.add_argument('--original-step',action='store_true',help='Review original registration with model sharing')
    args = parser.parse_args()
    entries,members = archive('owner')
    data = original_evidence(entries,members) if args.original_step else verify(entries,members)
    failed = barriers(data,original=args.original_step)
    if args.check and not args.original_step:
        check_text(data,entries,(HERE/'docs/RUNTIME_M2_RIG_COSTS.md').read_text(encoding='utf-8'))
    if args.original_step:
        costs = original_step(data)
        if args.check:
            plan = (HERE/'docs/RUNTIME_IMPLEMENTATION_PLAN.md').read_text(encoding='utf-8')
            require(plan.count(costs)==plan.count(data['views'])==1, 'Changed original-step evidence')
        else:
            sys.stdout.reconfigure(encoding='utf-8')
            print(data['views'])
            print(costs)
        print('Matched original registration, motion, ordered contacts and saves across the tested displays.')
        print('Raw engine reports vary. Alternate production assets and route qualification remain open.')
    elif args.misses:
        print('Run,World,Offset,ms,Entry,Deferred,Timers,Late,Engine,Receipt')
        for row in missed_steps(data):
            print(*row,sep=',')
    elif not args.check:
        sys.stdout.reconfigure(encoding='utf-8')
        print(tables(data))
        print(receipt_order(entries))
    if not args.misses:
        print('Verified retained evidence. No scored comparison.')
        print('Blocked by '+', '.join(failed)+'.' if failed else 'Review required before adoption.')
    if args.require_pass and failed:
        raise SystemExit(2)


if __name__=='__main__':
    main()
