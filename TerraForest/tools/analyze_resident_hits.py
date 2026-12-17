# SPDX-License-Identifier: 0BSD
"""Check M2's retained hit experiments offline, without launching or scoring Godot."""
import argparse
import hashlib
import json
import math
import re

import analyze_resident_authority as authority
import analyze_resident_display as display
import analyze_resident_first_use as first
import analyze_resident_recovery as old
import analyze_resident_rig as rig
from analyze_resident_recovery import BASE, load_manifest, payload, require
from retained_artifacts import Store, digest, read_check_console, verify

ROOT = BASE.parent/'retained_artifacts'
PARTS = {'torso','head'} | {part+'_'+side for side in 'lr'
                            for part in ('upper_arm','forearm','hand','thigh','shin','foot')}
LABELS = ['0','56','111','112','129','130','133','159','restored',
          'attack1','attack12','attack95','attack96','attack102','Zombie_Attack_Bite',
          'Zombie_Attack_Left','Zombie_Attack_Both','Zombie_Crawl_Bite','Zombie_Walk','blend']
EXPECTED = [10,10,13,12,9,9,9,5,5,10,10,10,10,10,10,10,12,9,11,10]
CLIPS = ['Zombie_'+key for key in ('Attack','Attack_Bite','Attack_Both','Attack_Left','Attack_Right',
         'Climb_Ladder','Crawl','Crawl_Bite','Crawl_Hit','Crawl_Idle','Hit','Idle','Jump','To_Crawl','Walk')]
CLIPS += ['alert_walk/Zombie_Alert_Walk','drag_walk/Zombie_Walk_Drag_Right']
PHASES = [.13,.37,.58,.93,-.021,-.053,-.095]
PAIRS = ('control','actor','actor','control')


def archive(stage):
    record = load_manifest(ROOT/f'resident-hits-{stage}-20261217.archive.json')
    info = record['provenance']
    require(info['base']=='8a3636e5' and info['owner']=='resident-hits' and info['scored'] is False,
            'Unknown evidence owner')
    files = {f['path']:f['sha256'] for f in record['files']}
    entries = info['captures']
    require(entries and len({s for s,_,_ in entries})==len(entries) and
            all(files.get(f'reports/checks/{s}/run.json')==sha for s,sha,_ in entries),
            'Missing or repeated receipt')
    verify(record,Store(ROOT/'chunks'))
    return entries,files


def qualify(entry, mode, previous, members):
    stamp,run,raw = old.checked_capture(entry)
    result,cmd,pin = run['result'],run['command'],run['fixed_inputs']
    script = 'tests/resident_display.gd'
    flags = [*old.FIXED,old.FLAGS['B'],authority.SWITCH,'--authority-route','--tf-first-use',
             '--rig-evidence','--tf-resident-model','--tf-resident-views','--tf-resident-human',
             '--display-case=dual','--hit-survey='+mode]
    if mode=='actor':
        flags.append('--tf-resident-hits')
    token = re.fullmatch(r'--world-slot=check_([0-9a-f]{32})',cmd[12])
    require(token and cmd[1:12]==['--path',str(first.HERE),'--log-file',str(BASE/stamp/'engine.log'),
            '--headless','--fixed-fps','60','--script','res://'+script,'--','--temporary'] and
            cmd[13:]==['--derived-cache=user://resident_display_'+token[1],
                       '--check-evidence-dir='+str(BASE/stamp),*flags], 'Different hit workload')
    require(run['scope']==display.ARENA and run['mode']=='M' and run['previous']==previous and
            run['headless'] and not run['persistent'] and not run['packaged'] and run['verified_after']
            and result['passed'] and result['exit_code']==0 and not result['diagnostics']
            and result['private_desktop'] and not result['isolated_render']
            and result['runtime_slot']['qualified'] and result['runtime_slot']['exclusive'],
            'Unqualified process')
    power = result['process_observer']
    require(power['passed'] and len(power['rows'])>=2 and all(r[1:3]==[1,old.QUIET] for r in power['rows']),
            'Different power conditions')
    require(result['launch_inputs']['sha256']==hashlib.sha256(json.dumps(pin,sort_keys=True).encode()).hexdigest()
            and run['engine_sha256']==pin['engine'] and run['test_sha256']==pin['resident'][script]
            and 'tests/resident_hits.gd' in pin['resident'], 'Input drift')
    first.pinned(pin,{**members,**{k:pin['sources'][k] for k in display.ASSETS}})
    return (cmd[0],pin),raw.decode('utf-8-sig'),result['resources']


def fingerprint(s):
    return type(s) is str and bool(re.fullmatch('[a-f0-9]{64}',s))


def clock(row):
    require(len(row)==8 and all(type(n) is int for n in row) and min(row[:5])>=0
            and min(row[:2])>0, 'Missing query clocks')


def rays(trial, hits, loot):
    picks,action,corpse = trial
    digest,count,names,triangles = picks
    require(fingerprint(digest) and fingerprint(action) and len(names)==27 and count==hits
            and sum(bool(s) for s in names)==hits and set(names)<=PARTS|{''}
            and ((triangles>0) if hits else triangles==0) and corpse==loot, 'Lost hit or search target')


def rules(data, actor):
    r = data['rules']
    require(set(r['membership'])==PARTS and all(v[0]==k and fingerprint(v[1])
            for k,v in r['membership'].items()), 'Lost a damage region')
    require(r['tie']==[True]*3 and r['rejected']==[True]*3 and r['suspended'] is True,
            'Order, segment or suspension rule changed')
    start,moved,restored = r['same_tick']
    require(fingerprint(start) and fingerprint(moved) and start!=moved and restored, 'Stale same-tick pose')
    reason,legal,point,covered,through = r['door']
    require(reason=='solid world object blocked contact' and legal and fingerprint(point)
            and covered and through=='torso', 'Cover or door authorization changed')
    before,ok,after,stale,events = r['delivery']
    require(ok and not stale and before!=after and fingerprint(before) and fingerprint(after)
            and events==[['torso',178]], 'Damage not delivered exactly once')
    n,left,visible,absent = r['absent']
    weight,original,modified = r['art']
    require((n,left)==(63,0) and weight>0 and original==visible and (modified==visible)==actor,
            'Draw override isolation')
    rays(visible,10,-1)
    if actor:
        require(absent==visible and r['no_draw']==[data['observations'][16]['visible'],visible],
                'Lost pose after detaching draws')
    else:
        rays(absent,0,-1)
        require(absent[1]!=visible[1] and 'no_draw' not in r, 'Original missing-view defect not reproduced')
    return {k:r[k] for k in ('membership','tie','rejected','suspended','same_tick','door','delivery')} | {
        'visible':visible,'weight':weight}

def verify_hits(data, mode, *, startup=True):
    actor = mode=='actor'
    require(mode in ('control','shadow','actor') and data['mode']==mode, 'Different reader')
    seen = data['observations']
    require([o['label'] for o in seen]==LABELS, 'Missing gameplay phase')
    require(data['shadow']==([[n,[],True] for n in LABELS] if mode=='shadow' else []),
            'Shadow changed a vertex, action, ray or corpse query')
    if startup:
        rows = data['startup']
        require(len(rows)==5 and all((us>0 and n==17) if mode!='control' else (us==n==0)
                                    for us,n in rows), 'Hit clips prepared during gameplay')
    require(len(data['memory'])==20 and all(len(r)==4 and min(r)>0 for r in data['memory'])
            and data['peak']>0, 'Missing peak or memory observations')
    require(set(data['tracks'])==set(CLIPS) and all(len(v)==(7 if mode=='control' else 0)
            for v in data['tracks'].values()), 'Unexpected dependency on draw animation')
    visible = []
    for i,obs in enumerate(seen):
        for k in ('single','rays','attacks'):
            clock(obs[k])
        require(fingerprint(obs['input']) and obs['first']==obs['repeat']
                and fingerprint(obs['first'][0]), 'Changed first result on repeat')
        corpse = 3<=i<=8
        rays(obs['visible'],EXPECTED[i],1 if corpse else -1)
        if actor:
            require(obs['hidden']==obs['visible'], 'View changed a host result')
        else:
            rays(obs['hidden'],0,0 if corpse else -1)
        if mode!='control':
            c = obs['cache']
            require(c['selected'] is actor and 0<c['arrays']<=14 and 0<c['bytes']<=144984
                    and min(c[k] for k in ('builds','reused','reads','vertices','triangles','revisions'))>0,
                    'Wrong reader, missing work or unbounded region storage')
        visible.append([obs[k] for k in ('label','input','morphs','first','visible')])
    require(sum(o['visible'][0][3] for o in seen)==480592, 'Changed triangle counts on winning queries')
    require([m[0] for m in data['motion']]==CLIPS and all(fingerprint(m[2]) for m in data['motion']),
            'Missing playback')
    for _,cost,_ in data['motion']:
        clock(cost)
    clips = data['clips']
    require([(r[0],r[1]) for r in clips]==[(clip,t) for clip in CLIPS for t in PHASES] and
            len(clips)==len(data['strikes']), 'Missing clip, seek or blend')
    for (_,_,weights,source,numeric),(cost,contact) in zip(clips,data['strikes'],strict=True):
        clock(cost)
        require(len(weights)==7 and all(math.isfinite(x) for x in weights)
                and len(source)==14 and all(map(fingerprint,source)) and fingerprint(contact)
                and numeric==([] if mode=='control' else source), 'Changed deformed surface or attack')
    return dict(observed=visible, rules=rules(data,actor), clouds=[x[:4] for x in clips],
                strikes=[r[1] for r in data['strikes']], motion=[m[2] for m in data['motion']])


def views(y, reference=None):
    require(len(y['work'])==10 and len(y['drained'])==5 and len(y['batches'])==20,
            'Incomplete observer lifecycle')
    normal = dict(y,work=y['work'][:8],drained=y['drained'][:4],batches=y['batches'][:-1])
    authority_log = display.arena(normal,'dual',reference,batch=True)
    display.handoff(normal,False)
    final = y['drained'][-1]
    require(y['batches'][-1][:4]==[4,2,False,False] and
            [final[k] for k in ('created','retired','draws','actors','pending','views')]==[2,2,46,0,0,0],
            'Last two actors, views or work did not drain')
    return authority_log


def transition(baseline, key, stage):
    a,b = baseline[1],key[1]
    require(key[0]==baseline[0] and b==dict(a,sources=b['sources'],resident=b['resident'],binding=b['binding']),
            'Changed engine, host, meter or save')
    run = display.RUNTIME
    allowed = {'sources':{run+n for n in ('resident_driver.gd','resident_hit_tracks.gd','zombie.gd')},
               'resident':{run+n for n in ('resident_driver.gd','resident_hit_tracks.gd','obstacle_target.gd')}
                       | {'tools/build_resident_world.py','tools/run_resident_world_step.py'},
               'binding':{'resident_anatomy.hpp','resident_hits.hpp','zombie_anatomy.cpp','zombie_anatomy.hpp',
                          'zombie_geometry.cpp','build_resident_world.py'}}
    if stage!='late':
        allowed['resident'].update(('tests/resident_display.gd','tests/resident_hits.gd'))
    if stage=='owner':
        allowed['resident'].add(run+'resident_world_binding.hpp')
        allowed['binding'].add('resident_world_binding.hpp')
    for section,expected in allowed.items():
        x,y = a[section],b[section]
        if section=='binding':
            x,y = x['inputs'],y['inputs']
        require({k for k in x.keys()|y.keys() if x.get(k)!=y.get(k)}==expected,
                'Unexpected changes to '+section)


def same_outputs(reference, candidate, stamp):
    for field in reference:
        require(candidate[field]==reference[field], 'Changed '+field+' at '+stamp)


def repeats(stamps):
    require(len(stamps)==5 and len(set(stamps))==5 and
            all(re.fullmatch(r'\d{8}T\d{12}Z',s) for s in stamps), 'Expected five distinct capture IDs')
    return [(s,digest(BASE/s/'run.json'),hashlib.sha256(read_check_console(BASE/s)).hexdigest()) for s in stamps]


def collect(repeat=None):
    stages = {'controls':('control','control'), 'late':('shadow',),
              'dictionary':('actor',*PAIRS), 'owner':('shadow',*PAIRS)}
    samples = {}
    baseline = reference = answers = attack = None
    stamps = set()
    for stage,modes in stages.items():
        entries,files = archive(stage)
        if repeat and stage=='owner':
            # Check fresh observations against the retained build and oracle.
            owner_key = qualify(entries[0],'shadow',[],files)[0]
            entries = repeats(repeat)
        require(len(entries)==len(modes), 'Incomplete trial')
        previous,group = [],[]
        for n,(entry,mode) in enumerate(zip(entries,modes,strict=True)):
            if n==1 and stage in ('dictionary','owner'):
                previous = []
            key,log,resources = qualify(entry,mode,previous,files)
            require(entry[0] not in stamps, 'Reused process')
            stamps.add(entry[0])
            previous.append(entry[0])
            if not n:
                stage_key = key
                if stage=='controls':
                    baseline = key
                else:
                    if repeat and stage=='owner':
                        require(key==owner_key, 'Fresh trial changed inputs')
                    transition(baseline,key,stage)
            require(key==stage_key,'Build changed within a group')
            game = rig.fixed(log,'M')
            hit = payload(log,'HIT_RESULT ')
            screen = payload(log,'DISPLAY_RESULT ')
            actual = verify_hits(hit,mode,startup=stage in ('dictionary','owner'))
            attack = views(screen,attack)
            if reference is None:
                reference,answers = game,actual
            else:
                rig.identical(reference,game)
                rig.independent(reference,game)
                same_outputs(answers,actual,entry[0])
            group.append(measure(entry[0],game[:2],hit,screen,resources))
        samples[stage] = group
    return samples


def summary(rows,hz):
    require(rows and hz>0, 'No measurements')
    values = sorted(r[0] for r in rows)
    def ms(t):
        return round(t*1000/hz,4)
    return dict(count=len(rows),ms=ms(sum(values)),max_ms=ms(values[-1]),
                p95_ms=ms(values[math.ceil(.95*len(rows))-1]),p99_ms=ms(values[math.ceil(.99*len(rows))-1]),
                over_3ms=sum(first.exceeded(t,hz) for t in values),
                main_Mcycles=round(sum(r[1] for r in rows)/1e6,3),pool_Mcycles=round(sum(r[3] for r in rows)/1e6,3),
                main_cpu_ms=round(sum(r[2] for r in rows)/1e4,3),pool_cpu_ms=round(sum(r[4] for r in rows)/1e4,3),
                nodes_bytes_objects=[sum(r[i] for r in rows) for i in range(5,len(rows[0]))])


def measure(stamp,game,h,screen,resources):
    x,f = game
    hz = x['qpc']
    steps = [r for w in f['worlds'] for r in w['timeline']]
    require(len(steps)==302 and hz==10_000_000, 'Unexpected timeline')
    seen = h['observations']
    rows = {k:[a[k] for a in seen] for k in ('single','rays','attacks')}
    rows.update(strikes=[m[0] for m in h['strikes']],motion=[m[1] for m in h['motion']],
                first=f['admissions'][:1],admission=f['admissions'],start=f['startup'],
                contact=screen['contact_ticks'],steps=[first.step_cost(r) for r in steps])
    out = {k:summary(v,hz) for k,v in rows.items()}
    out.update(stamp=stamp,mode=h['mode'],static_bytes=h['peak'],peak_working_set=max(r[1] for r in h['memory']),
               private_commit=resources['peak_private_commit_bytes'],preparation=h.get('startup',[]),
               cache=seen[0].get('cache',{}),context_switches=sum(r[-1][4]-r[2][4] for r in steps))
    return out


def report(samples):
    pairs = samples['owner'][1:]
    require(tuple(s['mode'] for s in pairs)==PAIRS, 'Wrong comparison order')
    result = {}
    for key in ('single','rays','attacks','strikes','motion','admission','start','steps'):
        row = {}
        for axis in ('ms','main_Mcycles'):
            before = [s[key][axis] for s in samples['controls']]
            noise = abs(before[1]-before[0])
            deltas = [round(pairs[i][key][axis]-pairs[j][key][axis],4) for i,j in [(0,1),(3,2)]]
            row[axis] = dict(baseline_spread=round(noise,4),savings=deltas,both_above_noise=min(deltas)>noise)
        result[key] = row
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--json',action='store_true')
    parser.add_argument('--repeat',nargs=5,metavar='STAMP',
                        help='Use a new shadow and four paired receipts on the same build')
    args = parser.parse_args()
    samples = collect(args.repeat)
    comparison = report(samples)
    if args.json:
        print(json.dumps(dict(samples=samples,comparison=comparison),allow_nan=False))
        return
    print('M2 hits | gameplay matched | 17 clips | 119 poses | 540 rays | 194 hits | 6 corpse searches')
    print('Unscored | M H H M | milliseconds, main thread million cycles')
    for key in comparison:
        print(key,*(f"{r[key]['ms']:.3f}/{r[key]['main_Mcycles']:.2f}" for r in samples['owner'][1:]))
    print('Both pairs exceed the original spread on both clocks',
          [k for k,v in comparison.items() if all(a['both_above_noise'] for a in v.values())])
    print('Full steps over 3 ms',*(r['steps']['over_3ms'] for r in samples['owner'][1:]))


if __name__=='__main__':
    main()
