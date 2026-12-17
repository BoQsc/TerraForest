# SPDX-License-Identifier: 0BSD
"""Check the retained M2 display experiment offline. Never launch or score a route."""
import argparse
import hashlib
import json
import math
import re
import sys
from statistics import median

import analyze_resident_authority as authority
import analyze_resident_first_use as first
import analyze_resident_recovery as old
import analyze_resident_rig as rig
from analyze_resident_recovery import BASE, digest, load_manifest, payload, require
from retained_artifacts import Store, verify

ARENA = 'resident_display'
CAMERAS = 'resident_display_cameras'
WORLD = 'resident_display_world'
ROOT = BASE.parent/'retained_artifacts'
DOC = first.HERE/'docs/RUNTIME_M2_PRESENTATION.md'
RUNTIME = 'addons/characters/runtime/'
ASSETS = {RUNTIME+'assets/'+name for name in ('Zombie.r4.glb','Human.r11.glb','Human.r11.glb.import')}
OWNER = {RUNTIME+'resident_'+name+'.gd' for name in ('driver','appearance','presentation')}
IMPORTED = '.godot/imported/Human.r11.glb-71c4166bb619faca2a48eaf0e9d3f264.scn'
DRIVER = 'tools/run_resident_world_step.py'
ATTACK = [['right',12,'c1209b2d966620bd4a1b98abd079235a3fe75cb1d836492c535dc89e9a6b34e4',35]]
BINDINGS = [-1,0,1,111,200,201,164]
CASES = ('control','dual','control','dual','single','absent')


def archive(stage):
    path = ROOT/f'resident-display-{stage}-20261217.archive.json'
    data = load_manifest(path)
    meta = data['provenance']
    require((meta['base'],meta['owner'],meta['scored']) == ('c22cc515','resident-display',False),
            'Wrong experiment')
    files = {f['path']:f['sha256'] for f in data['files']}
    entries = meta['captures']
    require(entries and len({x[0] for x in entries}) == len(entries) and
            all(files.get('reports/checks/'+s+'/run.json') == sha for s,sha,_ in entries),
            'Unidentified capture')
    verify(data,Store(ROOT/'chunks'))
    return entries, files


def qualify(entry, scene, case, previous, members, *, initial=False):
    stamp,run,raw = old.checked_capture(entry)
    result,cmd,pin = run['result'],run['command'],run['fixed_inputs']
    render = scene == CAMERAS
    args = old.FIXED if scene == ARENA else old.FIXED[:2]
    if scene == WORLD:
        args += ['--forest','--gameplay-construction','--no-zombies']
    if scene != ARENA:
        args += old.FIXED[7 if scene == WORLD else 6:]
    flags = [*args,old.FLAGS['B']]
    if scene == WORLD:
        flags.append('--authority-forest')
    flags.append(authority.SWITCH)
    if scene == ARENA:
        flags.append('--authority-route')
    flags.append('--tf-first-use')
    if not render:
        flags.append('--rig-evidence')
    flags.append('--tf-resident-model')
    if case != 'control':
        flags.append('--tf-resident-views')
    if case in ('dual','inline') and not initial:
        flags.append('--tf-resident-human')
    if case == 'inline':
        flags.append('--tf-resident-immediate')
        case = 'dual'
    if scene == ARENA:
        flags.append('--display-case='+case)
    if render:
        flags.append('--isolated-render')
    display = ['--windowed','--resolution','1920x1080'] if render else ['--headless']
    script = f'tests/{scene}.gd'
    offset = 14 if render else 12
    token = re.fullmatch(r'--world-slot=check_([0-9a-f]{32})',cmd[offset])
    require(token and cmd[1:offset] == ['--path',str(first.HERE),'--log-file',str(BASE/stamp/'engine.log'),
            *display,'--fixed-fps','60','--script','res://'+script,'--','--temporary'] and
            cmd[offset+1:] == ['--derived-cache=user://'+scene+'_'+token[1],
            '--check-evidence-dir='+str(BASE/stamp),*flags], 'Changed protected workload')
    require(run['scope'] == scene and run['mode']=='M' and run['previous']==previous and run['verified_after']
            and result['passed'] and result['exit_code']==0 and not result['diagnostics']
            and result['private_desktop'] and result['isolated_render']==render
            and result['runtime_slot']['qualified'] and result['runtime_slot']['exclusive'], 'Unqualified process')
    power = result['process_observer']
    require(power['passed'] and len(power['rows'])>=2 and all(r[1:3]==[1,old.QUIET] for r in power['rows']),
            'Different power conditions')
    require(result['launch_inputs']['sha256']==hashlib.sha256(json.dumps(pin,sort_keys=True).encode()).hexdigest()
            and run['engine_sha256']==pin['engine'] and run['test_sha256']==pin['resident'][script],
            'Input drift')
    # The two original models and their import settings are already pinned
    # as game inputs. Keep the existing material in its original location.
    first.pinned(pin, {**members, **{k:pin['sources'][k] for k in ASSETS}})
    return (cmd[0],pin),raw.decode('utf-8-sig'),result['resources']


def transitions(before, after, sources, tests):
    a,b = before[1],after[1]
    require(after==(before[0],dict(a,sources=b['sources'],resident=b['resident'])),
            'Changed save, platform, engine or native code')
    for section,expected in [('sources',sources),('resident',tests)]:
        keys = set(a[section]) | set(b[section])
        require({k for k in keys if a[section].get(k)!=b[section].get(k)}==expected,
                'Unexpected change in '+section)


def expected_views(case):
    require(case in CASES,'Unknown view')
    z,h,off = [14,0],[0,23],[0,0]
    default = {'control':[z,z],'dual':[z,h],'single':[z,off],'absent':[off,off]}[case]
    rows = []
    for i in [0,7,28,56,80,96,112,130,133,159]:
        lead = default
        if case=='dual':
            if i in (28,80,133,159):
                lead = [h,z]
            if i==96:
                lead = [off,z]
        rows.extend([[str(i),*lead],['other'+str(i),*default]])
    rows.append(['restored',*default])
    for i in [1,12,95,96,102]:
        expected = default
        if case=='dual' and i in (12,95,96):
            expected = [z,z] if i==96 else [h,h]
        rows.append(['attack'+str(i),*expected])
    return rows


def owner(status, subjects, cameras, maximum, programs, denied, published):
    require([status[k] for k in ('actors','views','pending','attached','retired','sources',
            'peak_views','peak_actors','created','draws','denied','published')] ==
            [0,0,0,subjects,subjects,40*subjects,cameras,maximum,programs,23*programs,denied,published],
            'Display leaked, duplicated, misrouted or accepted a stale revision')
    compiled = int(programs>0)
    require([status[k] for k in ('compiled','meshes','bones','binds')]==
            [compiled,23*compiled,59*compiled,59*compiled] and 0<=status['max_error']<=1e-5
            and (status['compile_us']>0 if compiled else status['compile_us']==0), 'Unexpected appearance load')


def arena(data, case, attack=None, *, initial=False, batch=False, direct=False):
    dual = case=='dual'
    require(data['mode']==case and data['records']==expected_views(case) and
            data['denied']==[True]*(4 if dual else 0), 'Incorrect view or stale choice')
    if not initial:
        expected = []
        for tick in BINDINGS:
            extra = 23 if dual and not (batch and tick in (-1,200,201)) else 0
            expected.append([tick,40+extra,extra])
        require(data['bindings']==expected,'Unexpected skin membership')
    require(data['attacks']==data['authority'][0]==ATTACK and len(data['authority'][1])==99 and
            all(re.fullmatch('[a-f0-9]{64}',s) for s in data['authority'][1]) and
            (attack is None or attack==data['authority']), 'Different strike, damage or actor history')
    require(len(data['work'])==8 and len(data['contact_ticks'])==105 and
            all(len(row)==8 and min(row[:5])>=0 for row in data['work']+data['contact_ticks']),
            'Incomplete measurement')
    require(len(data['drained'])==(0 if case=='control' else 4),'Missing world')
    routes = (9,8,1,4) if batch else (17,8,1,4+int(direct))
    for i,status in enumerate(data['drained']):
        count = (3,7,1,2)[i]
        owner(status,count,{'dual':2,'single':1,'absent':0}[case],(2,3,1,1)[i],count if dual else 0,
              (3,0,0,1)[i] if dual else 0,(11,0,0,1+int(batch or direct))[i] if dual else 0)
        require(status['routes']==(routes[i] if dual else count) and
                status['fallbacks']==((0,1,0,1+int(direct))[i] if dual else 0),'Unexpected rebind or cut fallback')
    return data['authority']


# Require exact raster equality on this pinned build too. A changed image
# threshold or two empty viewports cannot be mistaken for a working swap.
IMAGES = ('original','swap','moved','hidden','shared','attack','cut')
PAIRS = [(0,0,1,1,True),(0,1,1,0,True),(0,0,0,1,False),(0,0,3,0,False),(0,1,3,0,False),
         (0,1,2,1,True),(0,0,2,0,False),(0,1,3,1,True),(4,0,4,1,True),(4,0,0,0,True),
         (5,0,5,1,False),(5,0,0,0,False),(5,1,0,1,False),(6,0,6,1,True)]


def images(data):
    require(data['passed'] and [r[0] for r in data['frames']]==list(IMAGES), 'Missing camera frame')
    owner(data['status'],1,4,1,1,2,9)
    for (a,i,b,j,equal),row in zip(PAIRS,data['comparisons'],strict=True):
        count = row[4]
        require(row==[IMAGES[a],i,IMAGES[b],j,count,equal] and
                (data['frames'][a][1][i]==data['frames'][b][1][j])==equal and
                (count==0 if equal else 1500<=count<=384*480), 'Camera coupling or missing image')
    for _,hashes,times in data['frames']:
        require(len(hashes)==len(times)==2 and all(re.fullmatch('[a-f0-9]{64}',s) for s in hashes)
                and all(len(view)==4 and all(len(pair)==2 and all(math.isfinite(x) and x>=0 for x in pair)
                                             for pair in view) for view in times), 'Missing render samples')


def scene(log, dual):
    phases,pushes,result = authority.world_result(log,True)
    keys, history = authority.forest_signature(payload(log,'FOREST_STREAM '))
    display = payload(log,'RESIDENT_DISPLAY_WORLD ')
    expected = [[23,1],[23,1],[1,23],[0,23],[23,1],[23,1]] if dual else [[1,1]]*6
    require(display['views']==[[name,value] for name,value in zip(
            ('live','death','reverse','remote','back','restored'),expected,strict=True)], 'Wrong player view')
    status = display['status']
    if dual:
        require(status['views']==1,'Main camera lost on distant view disposal')
        require(status['actors']==status['pending']==0 and status['attached']==status['retired']==2 and
                status['created']==2 and status['draws']==46 and status['denied']==1 and status['peak_views']==2,
                'Wrong lifetime in the game')
    else:
        require(not status,'Control installed a display')
    return keys,history,pushes,phases,{k:v for k,v in result['contacts'].items() if not k.endswith('_us')}


def collect():
    entries, _ = rig.archive('views')
    old_key, log = rig.qualify(entries[0],'M',[],view='original')
    original = rig.view_sample(log,'original')
    samples = []
    baseline = attack = before = current = raster = None
    for stage,cases in [('controls',('control','control')),('proof',('render',*CASES))]:
        entries,files = archive(stage)
        previous = []
        for entry,name in zip(entries,cases,strict=True):
            if name=='render':
                current,log,r = qualify(entry,CAMERAS,'dual',[],files)
                transitions(before,current,OWNER|{IMPORTED},OWNER|{DRIVER,'tests/resident_rig_trace.gd',
                            'tests/resident_display.gd','tests/resident_display_cameras.gd'})
                data = payload(log,'DISPLAY_CAMERAS ')
                images(data)
                grid = files[f'reports/checks/{entry[0]}/views.png']
                require(r['peak_dedicated_gpu_bytes']>0 and 'RESIDENT_CAMERAS failures=0' in log,
                        'Missing private render')
                raster = data,grid,r
                continue
            if len(previous)==4:
                previous.clear()  # The single/absent pair is a separate session.
            key,log,r = qualify(entry,ARENA,name,previous,files)
            if before is None:
                transitions(old_key,key,set(),ASSETS|{RUNTIME+'resident_driver.gd',DRIVER,
                            'tests/resident_world_step.gd','tests/resident_display.gd'})
                before = key
            require(key==(before if stage=='controls' else current),'Inputs changed within series')
            previous.append(entry[0])
            sample = rig.fixed(log,'M')
            data = payload(log,'DISPLAY_RESULT ')
            require(sample[0]['instances']==0,'Unexpected placeholder mesh')
            attack = arena(data,name,attack,initial=stage=='controls')
            if baseline is None:
                rig.compare_views(original,sample)
                baseline = sample
            rig.independent(baseline,sample)
            rig.identical(baseline,sample)
            samples.append((entry[0],name,sample,data,r))
    return samples,raster,current


def demo(key):
    entries,files = archive('scene-control')
    require(len(entries)==1,'Expected the first scene control')
    control,log,_ = qualify(entries[0],WORLD,'control',[],files)
    transitions(key,control,{'demo/world.gd','demo/world.tscn','addons/tf_runtime/engine/world_context.gd'},
                {DRIVER,'tests/resident_display_world.gd'})
    reference = scene(log,False)
    earlier = rig.archive('owner')[0][28]
    _,_,raw = old.checked_capture(earlier)
    require(reference[:2]==authority.forest_signature(payload(raw.decode('utf-8-sig'),'FOREST_STREAM ')),
            'Streamed inputs or physics changed from the earlier F control')
    captures,files = archive('owner')
    previous = []
    for entry,dual in zip(captures[:2],(False,True),strict=True):
        new,log,_ = qualify(entry,WORLD,'dual' if dual else 'control',previous,files)
        transitions(control,new,set(),{DRIVER})
        if not dual:
            pinned = new
        require(new==pinned and scene(log,dual)==reference,'Changed main scene, pose, player or contacts')
        previous.append(entry[0])
    authority.ordinary(captures[2:])
    return reference


def tables(samples, raster):
    outcomes, steps, intervals = [],[],[]
    base = samples[0][2][0]
    for (stamp,case,(x,f,w),data,r),label in zip(samples,
            ('Before 1','Before 2','Control 1','Dual 1','Control 2','Dual 2','Single','Absent'),strict=True):
        rows = [first.step_cost(t) for world in f['worlds'] for t in world['timeline']]
        hz = x['qpc']
        times = sorted(row[0] for row in rows)
        require(len(times)==302,'Missing complete step')
        outcomes.append([label,stamp,rig.raw_offsets(base,x),rig.raw_offsets(base['restore'],x['restore']),
                         sum(d['draws'] for d in data['drained']),sum(d['routes'] for d in data['drained'])])
        steps.append([label,first.ms(sum(times),hz),first.ms(times[math.ceil(.95*len(times))-1],hz),
                      first.ms(times[-1],hz),sum(first.exceeded(t,hz) for t in times),first.cpu(rows),
                      f"{r['peak_private_commit_bytes']/2**20:.1f} / {r['peak_working_set_bytes']/2**20:.1f}"])
        setup = data['work'][::2]
        drain = data['work'][1::2]
        calls = [d['compile_us'] for d in data['drained'] if d['compiled']]
        intervals.append([label,first.ms(sum(row[0] for row in setup),hz),
                          ' / '.join(f'{v/1000:.1f}' for v in calls) or '—', first.cpu(setup),
                          first.totals(setup),first.ms(sum(row[0] for row in drain),hz),first.totals(drain)])
    a = authority.table
    costs = []
    for (stamp,case,(x,f,w),data,r),label in zip(samples,('B1','B2','C1','D1','C2','D2','S','A'),strict=True):
        for scope,rows in [('Cold pair',f['admissions'][:1]),('Strike sequence',data['contact_ticks'])]:
            costs.append([label,scope,first.ms(sum(row[0] for row in rows),x['qpc']),first.cpu(rows),first.totals(rows)])
    render,_,_ = raster
    viewport = []
    for name,_,times in render['frames']:
        viewport.append([name,*[f'{median(row[j] for row in view):.3f}' for view in times for j in (0,1)]])
    return [a(['Run','Receipt','Raw live offsets','Raw reload offsets','Added mesh nodes','Routing changes'],outcomes),
            a(['Run','Total ms','p95 ms','Max ms','Over 3 ms','Mcycles and CPU ms','Private / resident MiB'],steps),
            a(['Run','Open ms','Human setup per world in ms','Mcycles and CPU ms','Open deltas','Close ms','Close deltas'],intervals),
            a(['Run','Scope','Wall ms','Mcycles and CPU ms','Net nodes / bytes / objects'],costs),
            a(['State','Left CPU ms','Left GPU ms','Right CPU ms','Right GPU ms'],viewport)]


def handoff(data, immediate):
    # All subjects in a batch can change their view independently. Validate
    # order, disposal and coalescing without crediting a cost transfer.
    require(data['immediate'] is immediate,'Wrong control')
    dual = data['mode']=='dual'
    if immediate:
        groups = [[1]*n for n in (18,8,1,5)]
    elif dual:
        groups = [[2,1,1,2,1,1,1,1,1],[2,2,1,2,1],[1],[1,1,1,1]]
    else:
        groups = [[2,1],[2,2,1,2,1],[1],[1,1,1]]
    rows = data['batches']
    require([r[:4] for r in rows]==[[i,n,immediate,False] for i,g in enumerate(groups) for n in g] and
            all(len(r[4])==8 and r[4][0]>0 and min(r[4][:5])>=0 for r in rows),'Wrong presentation boundary')
    for i,(owner_row,g) in enumerate(zip(data['drained'],groups,strict=True)):
        require(owner_row['batches']==len(g) and owner_row['peak_pending']==max(g) and
                owner_row['canceled']==int(i==3 and dual and not immediate),'Wrong queue or stale generation')
    if dual:
        require(sum(r[4][5] for r in rows)==13*24,'Changed display construction count')


def delivery(attack, baseline, original_raster, original_scene):
    entries,members = archive('presentation')
    require(len(entries)==13,'Expected six fixed runs, a render, two scene runs and four ordinary checks')
    first_key = None
    samples = []
    for i,(entry,case) in enumerate(zip(entries[:6],('inline','dual','inline','dual','single','absent'),strict=True)):
        if i in (0,4):
            previous = []
        current,log,r = qualify(entry,ARENA,case,previous,members)
        if i==0:
            previous_owner = old.checked_capture(archive('owner')[0][0])[1]
            latest = (previous_owner['command'][0],previous_owner['fixed_inputs'])
            runtime = {RUNTIME+'resident_driver.gd',RUNTIME+'resident_presentation.gd'}
            transitions(latest,current,runtime,runtime|{DRIVER,'tests/resident_display.gd','tests/resident_display_world.gd'})
            first_key = current
        require(current==first_key,'Different game, binding or probe within delivery')
        previous.append(entry[0])
        sample = rig.fixed(log,'M')
        rig.independent(baseline,sample)
        rig.identical(baseline,sample)
        data = payload(log,'DISPLAY_RESULT ')
        arena(data,'dual' if case=='inline' else case,attack,batch=case=='dual',direct=case=='inline')
        handoff(data,case=='inline')
        require(sample[1]['admissions'][0][5]==(112 if case=='inline' else 64),'Unexpected node count at admission')
        samples.append((entry[0],case,sample,data,r))
    current,log,r = qualify(entries[6],CAMERAS,'dual',[],members)
    data = payload(log,'DISPLAY_CAMERAS ')
    images(data)
    image = members[f'reports/checks/{entries[6][0]}/views.png']
    require(current==first_key and image==original_raster[1] and r['peak_dedicated_gpu_bytes']>0 and
            [r[:2] for r in data['frames']]==[r[:2] for r in original_raster[0]['frames']],
            'Changed rendered outcome')
    previous = []
    for entry,dual in zip(entries[7:9],(False,True),strict=True):
        current,log,_ = qualify(entry,WORLD,'dual' if dual else 'control',previous,members)
        require(current==first_key and scene(log,dual)==original_scene,'Changed forest result')
        previous.append(entry[0])
    authority.ordinary(entries[9:])
    return samples,(data,image,r)


def delivery_tables(samples):
    calls,full = [],[]
    for name,(stamp,case,(x,f,_),data,r) in zip(('Direct 1','Batch 1','Direct 2','Batch 2','Single','Absent'),
                                              samples,strict=True):
        now = f['admissions'][0]
        view = [b[4] for b in data['batches']]
        paid = [first.step_cost(row) for world in f['worlds'] for row in world['timeline']]
        times = sorted(row[0] for row in paid)
        def elapsed(t):
            return first.ms(t,x['qpc'])
        calls.append([name,elapsed(now[0]),first.cpu([now]),first.totals([now]),len(view),
                      elapsed(sum(r[0] for r in view)),first.cpu(view),first.totals(view)])
        full.append([name,elapsed(paid[3][0]),elapsed(sum(times)),elapsed(times[math.ceil(.95*len(times))-1]),elapsed(times[-1]),
                     sum(first.exceeded(t,x['qpc']) for t in times),first.cpu(paid),
                     f"{r['peak_private_commit_bytes']/2**20:.1f} / {r['peak_working_set_bytes']/2**20:.1f}",
                     rig.raw_offsets(samples[0][2][0],x),
                     rig.raw_offsets(samples[0][2][0]['restore'],x['restore'])])
    return [authority.table(['Run','Admit ms','Admit CPU','Admit deltas','Batches','Display ms',
                             'Display CPU','Display deltas'],calls),
            authority.table(['Run','Cold ms','Total ms','p95 ms','Max ms','Over 3 ms','Mcycles and CPU ms',
                             'Private / resident MiB','Raw live offsets','Raw reload offsets'],full)]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--check', action='store_true', help='check the written record as well')
    args = parser.parse_args()
    samples,raster,key = collect()
    world = demo(key)
    latest,render = delivery(samples[0][3]['authority'],samples[0][2],raster,world)
    parts = tables(samples,raster)+delivery_tables(latest)+tables(samples,render)[-1:]
    hashes = [hashlib.sha256(world[1]).hexdigest(),raster[1]]
    if args.check:
        document = DOC.read_text(encoding='utf-8')
        require(all(item in document for item in parts+hashes),'Stale measurements')
        for stage in ('fixture','controls','witness','binding','proof','scene-control','owner','presentation'):
            path = ROOT/f'resident-display-{stage}-20261217.archive.json'
            require(digest(path) in document, 'Missing manifest '+stage)
    else:
        print('\n\n'.join(parts+hashes))
    print('Matched 14 fixed runs, 5 main-scene histories, 28 image checks and 8 ordinary regressions.')
    print('Local display independence only. No scored comparison or performance approval.')


if __name__ == '__main__':
    try:
        main()
    except (OSError,ValueError,TypeError,KeyError,IndexError) as error:
        print('Display evidence rejected.',error,file=sys.stderr)
        sys.exit(1)
