# SPDX-License-Identifier: 0BSD
"""Offline verification of the M2 fixed subsystem observations. No game launches."""
import argparse
import hashlib
import json
from math import ceil
from pathlib import Path
import re
import statistics
import struct
import sys
import zlib

from analyze_simulation_attribution import QUIET, ROOT, decode_jobs, unpack
from analyze_view_batch import one, sha
from retained_artifacts import read_check_console

ENGINE = '12310c74bdda7dcd43f28e971f33047dcecadd436b68169d61ce41009006df38'
# Private M2 observation only. The ordinary fixed reader still requires ENGINE.
OBSERVATION_ENGINE = 'afa23c260f382d8d0d3592a990f65d707011316bd616256544d584a3a0adf6a9'
SAVE = '7ea99014b9fef613cf99ebed38b9db8cdee27a8f9c0eaef7e79e945dc5aeb7ab'
SECTION = '69f8e9c26a0c60b00c0e8c5b7c7421c06bfe913d516500256ba5bd9da8fc7195'
SCRIPT = 'res://tests/fixed_simulation_cost.gd'
DOCUMENT = ROOT/'docs/RUNTIME_SIMULATION_FIXED_COSTS.md'
RUNS = ('20261216T073025784488Z','20261216T073059087559Z',
        '20261216T073134143267Z','20261216T073209700616Z')
PIN = '141407937d8effcb2090cf56fedb440d13a49e4b4e1a9eb82499ca392fe16ff0'
# Bind numerical claims to the original receipts and logs, including archived logs.
EVIDENCE = (
    ('bf90964f637cb39a7df564b1cd5ae24f3a13cb240dfb0abc316c82a5919ed23c',
     'ac3840de915e3fdedbca4e576d3419d61ac9c7378636b183ea14e71a96a9deb4'),
    ('dfd312de171c452e7a45c46066e4930832802cc71abcf63c8adc8136f85408a0',
     'eeb6eb6db25c749e2deff58e1e10758e81e155d905fcdc29e67be10ec7a76ae6'),
    ('fd70322f5a0b6129f910460500af5dd2090f46c824e196aef3b50e4cc3097a5f',
     '84a1e53b01d95bc56e749c46aed3929fea0d7dddc382f698dcfb6223b4826a99'),
    ('e4b45cd2010e1933d570fac3d9dce7abb2c53652fa684251999095f24dd56a37',
     '64c026518eb939d9ac98e612d33d9727d89cebb389bad128f6ec2c2be2dcb526'),
)
IDS = [44,45,41,43,42,40]
LENGTHS = dict(empty=64, fixed=576, settle=128, loaded=288, bare=288, cleanup=384, ordinary=300)
CALIBRATION = dict(LENGTHS, empty=8, settle=64, loaded=16, bare=16, cleanup=16)
ACTOR_PREFIX = dict(empty=8, fixed=288)
PHASES = 'service lifetime host callbacks defer timers transforms before_delete delete after_delete server'.split()
ACTIONS = 'tick admit configure pose fit publish hold discard retire reject_early poll gap'.split()
COUNTS = ('tick frame index action corpse active bones awake remaining residents contacts routes body_us '
          'move_us intent_us anim_us ragdoll_us planning_us corpse_us restore_us ready_calls victim_nodes '
          'victim_shapes victim_bones objects_before objects_after nodes_before nodes_after static_before '
          'static_after private rss peak_rss faults worker_wait_us pool_cycles pool_cpu_100ns pool_open_qpc '
          'pool_close_qpc pool_window_qpc scans rays sweeps damage_milli').split()
ROW = struct.Struct('<'+str(len(COUNTS)+7*(len(PHASES)+1))+'q')
BUDGET = 3000


def require(condition, reason):
    if not condition:
        raise ValueError(reason)


def validate_process(m):
    r, pin = m['result'], m['fixed_inputs']
    slot = r['runtime_slot']
    inputs = hashlib.sha256(json.dumps(pin,sort_keys=True).encode()).hexdigest()
    require(m['verified_after'] and m['headless'] and not m['persistent'] and not m['packaged']
            and r['passed'] and r['private_desktop'] and not r['isolated_render']
            and not r['diagnostics'] and not r['timed_out'] and not r['cancelled']
            and r['exit_code']==0 and r['required_text_found'] and r['launch_error'] is None
            and slot['exclusive'] and slot['borrowed_reservation'] and slot['qualified']
            and slot['periodic_sampling'] and slot['samples']>=2 and not slot['other_jobs']
            and not slot['errors'] and not slot.get('truncated') and not r['resources']['exceeded']
            and not r.get('world_budget_registry_error') and not r.get('cache_retention',{}).get('error')
            and r['launch_inputs']==dict(sha256=inputs,scheme=QUIET), 'Unqualified process or changed inputs')
    monitor = r['process_observer']
    states = monitor['rows']
    require(monitor['passed'] and not monitor['error'] and len(states)>=2
            and all(len(row)==6 and row[1:3]==[1,QUIET] for row in states)
            and all(b[0]>a[0] and all(x<=y for x,y in zip(a[3:],b[3:]))
                    for a,b in zip(states,states[1:])), 'Power or clock accounting changed')
    return inputs


def validate_receipt(m, *, brackets=False, calibration=False, timeline=None, job_clock=None):
    r, args, pin = m['result'], m['command'], m['fixed_inputs']
    inputs = validate_process(m)
    sources = pin['sources']
    expected_engine = ENGINE
    if job_clock is not None:
        observation = pin['observation']
        expected_engine = OBSERVATION_ENGINE
        require(brackets and timeline is None and job_clock in (('C',) if calibration else ('A','B'))
                and m['mode']==job_clock and observation['reference']==ENGINE
                and expected_engine and observation['build']['engine']==expected_engine!=ENGINE
                and sha(expected_engine) and sha(observation['build']['marker'])
                and sha(observation['launcher']), 'Wrong external engine or mode')
    require(m['engine_sha256']==pin['engine']==expected_engine and pin['save']==SAVE
            and m['test_sha256']==sources[SCRIPT[6:]]
            and m['native_sha256']=={k:v for k,v in sources.items() if k.endswith('.dll')}
            and all(any(k.endswith('/'+dll+'.windows.template_debug.x86_64.dll')
                        for k in m['native_sha256']) for dll in ('tf_runtime','world_runtime','player_runtime'))
            and {'tools/run_godot_check.py','tools/run_fixed_simulation.py','tools/simulation_job_frames.py',
                 'addons/characters/runtime/zombie.gd','addons/characters/runtime/zombie_world.gd',
                 'addons/characters/runtime/assets/Zombie.r4.glb','addons/player_runtime/corpse_loot.gd',
                 'project.godot'}.issubset(sources)
            and all(sha(s) for s in sources.values())
            and sha(pin['meter']['files']['meter.dll']) and sha(pin['meter']['key']),
            'Incomplete engine, meter, save or actor inventory')
    jobs = 'simulation_jobs' in r
    a = args[1:]
    if jobs:
        require(a[:2]==['--ignore-error-breaks','--remote-debug'] and
                re.fullmatch(r'tcp://127\.0\.0\.1:[1-9][0-9]{0,4}',a[2]) and
                int(a[2].rsplit(':',1)[1])<=65535, 'Expected one loopback profiler')
        a = a[3:]
    if job_clock is not None:
        require(a[-1:]==['--engine-job-clock='+job_clock], 'Wrong engine observer command')
        a=a[:-1]
    if timeline is not None:
        require(brackets and timeline in (('C',) if calibration else ('A','B'))
                and a[-1:]==['--worker-timeline='+timeline] and sha(pin['timeline']['key'])
                and sha(pin['timeline']['files']['timeline.dll']), 'Wrong worker timeline mode')
        a=a[:-1]
    if brackets:
        require(jobs and a[-1:]==['--server-brackets'] and 'loops' in r['simulation_jobs'],
                'Expected timed physics and process boundaries')
        a=a[:-1]
    if calibration:
        require(brackets and a[-2:]==['--fixed-calibration','--fixed-jobs'],
                'Expected a separate calibration')
        a=a[:-2]+a[-1:]
    require(len(a)==20+int(jobs) and a[0]=='--path' and a[2]=='--log-file'
            and a[4:11]==['--headless','--fixed-fps','60','--script',SCRIPT,'--','--temporary']
            and re.fullmatch(r'--world-slot=check_[0-9a-f]{32}',a[11])
            and a[12]=='--derived-cache=user://fixed_simulation_cost_'+a[11].split('_')[-1]
            and a[13].startswith('--check-evidence-dir=')
            and a[14:]==['--lab-exclusive-runtime','--lab-runtime-watch','--crowd-steps',
                         '--spacing-lab','--spacing-clock-replay','--fixed-simulation']
                        + (['--fixed-jobs'] if jobs else []), 'Wrong fixed command or unexpected flags')
    return inputs, jobs


def decode(lines, *, calibration=False, prefix=False):
    require(not prefix or calibration, 'Prefix only allowed on a calibration')
    require(one(lines,'FIXED_SIMULATION')=='passed=true','Incomplete fixture')
    meta = json.loads(one(lines,'FIXED_DATA'))
    require(meta['version']==1 and meta['control'] is calibration and meta['physics_hz']==60
            and meta['save']==SAVE and meta['section']==SECTION and meta['ids']==IDS
            and meta['counts']==COUNTS and meta['phases']==PHASES and meta['actions']==ACTIONS
            and 0<meta['workers']<=64 and 0<meta['hz']<=10**10
            and 0<meta['start']<=meta['end']<meta['start']+4096, 'Wrong fixture or schema')
    probe = meta['probe']
    require(probe['busy_cycles']>probe['wait_cycles']>=0 and probe['worker_cycles']>0
            and probe['wait_switches']>0 and probe['busy_qpc']>=meta['hz']*.0029
            and probe['wait_qpc']>=meta['hz']*.003 and all(sorted(p)==p and len(p)==3
                for p in (probe['main_qpc'],probe['pool_qpc'])), 'Invalid calibration')
    text = ''
    for line in lines:
        if line.startswith('FIXED_ROWS '):
            _,offset,chunk = line.split(' ')
            require(int(offset)==len(text) and 0<len(chunk)<=8192 and len(text)<2**21,'Missing timing block')
            text += chunk
    size = ROW.size*sum((ACTOR_PREFIX if prefix else CALIBRATION if calibration else LENGTHS).values())
    raw = unpack(dict(sha256=meta['sha256'],table=text),'table',1400*1024,size)
    require(meta['length']==len(raw)==size,'Incomplete tick table')
    return meta, raw


def decode_row(data,hz):
    row = dict(zip(COUNTS,data))
    require(min(row.values())>=0 and row['action']<len(ACTIONS) and row['rss']<=row['peak_rss']
            and row['private']>0 and row['static_before']>0 and row['static_after']>0,
            'Invalid counters')
    row['action']=ACTIONS[row['action']]
    stamps = [data[i:i+7] for i in range(len(COUNTS),len(data),7)]
    scale = 1e6/hz
    for i,name in enumerate(PHASES):
        a,b = stamps[i:i+2]
        require(0<a[0]<=a[1]<=b[0]<=b[1] and b[2]>=a[2]>0 and b[3]>=a[3]>=0 and b[4]>=a[4]>=0
                and 0<=a[6]<256 and 0<=b[6]<256,'Invalid phase order or reversed CPU accounting')
        # Include the opening read and the actual cost of the callback.
        row[name]=(b[0]-a[0])*scale
        row[name+'_cycles']=b[2]-a[2]
        row[name+'_cpu']=(b[3]-a[3])/10
        row[name+'_switches']=b[4]-a[4]
        row[name+'_moved']=int(b[6]!=a[6])
    require(row['pool_window_qpc'] >= (stamps[-1][1]-stamps[-2][0]+row['pool_open_qpc']
                                      +row['pool_close_qpc']), 'Worker scans did not enclose step')
    # Each dispatch reason set belongs to the interval ending at this read.
    row['markers']=tuple((a[0],a[1]) for a in stamps)
    row['server_stamps']=tuple(stamps[-2][:2]+stamps[-1][:2])
    row['server_qpc']=stamps[-1][0]-stamps[-2][0]
    row['server_mask']=stamps[-1][5]
    row['server_cpu_start']=stamps[-2][6]
    row['server_cpu_end']=stamps[-1][6]
    row['pool_cpu']=row['pool_cpu_100ns']/10
    row['pool_overhang']=row['pool_window_qpc']*scale-row['server']
    row['scene']=sum(row[k] for k in PHASES[6:10])
    row['step']=(stamps[-1][0]-stamps[0][0])*scale
    row['main_cycles']=stamps[-1][2]-stamps[0][2]
    row['main_cpu']=(stamps[-1][3]-stamps[0][3])/10
    row['objects_net']=row['objects_after']-row['objects_before']
    row['nodes_net']=row['nodes_after']-row['nodes_before']
    row['static_net']=row['static_after']-row['static_before']
    return row


def verify_block(kind, rows, *, prefix=False):
    width = dict(empty=0,loaded=13,bare=13).get(kind,12)
    start = rows[0]
    for i,r in enumerate(rows):
        require(r['index']==i and r['tick']==start['tick']+i and r['frame']==start['frame']+i
                and r['residents']==width and r['routes']<=6 and r['awake']<=r['bones']
                and r['remaining']<=14 and r['restore_us']<=r['corpse_us'] and
                (r['body_us']>0 if width else r['contacts']==r['routes']==r['body_us']==0),
                f'Incomplete actor work at {kind} {i}')
        if kind in ('empty','bare','cleanup'):
            require(r['active']==r['bones']==r['corpse']==0,'Unexpected active bodies')
        if kind in ('loaded','settle'):
            require(r['active']==6 and r['bones']==81 and r['corpse']==r['remaining']==0,
                    'Lost a settled rig')
        if kind=='cleanup':
            action = {1:'hold',2:'discard',5:'discard',9:'retire',13:'reject_early'}.get(i%16,'tick')
            victim = (r['victim_nodes'],r['victim_shapes'],r['victim_bones'])
            expected = (0,0,0) if action=='tick' else (1,0,0) if action=='reject_early' else (78,16,15)
            require(r['action']==action and victim==expected,'Unexpected cleanup geometry or schedule')
            # Two marker nodes are freed every tick. Godot can own extra internal nodes.
            if action in ('discard','retire','reject_early'):
                require(r['nodes_net']<=-2-victim[0], 'Victim survived delete queue')
            if action=='hold':
                require(r['nodes_net']==-2,'Control lost its victim')
        elif kind not in ('ordinary','fixed'):
            require(r['action']=='tick','Unexpected service')
    if kind not in ('ordinary','fixed'):
        return
    active, phase = 0, 'idle'
    for i,r in enumerate(rows):
        action = r['action']
        if kind=='fixed':
            allowed = {0:['admit'],30:['pose'],95:['publish']}.get(i%96)
            if allowed is None:
                allowed = ['gap','configure'] if i%96<30 else ['gap','fit']
            require(action in allowed and (i%96!=94 or r['remaining']==0),
                    'Missed fixed slot or undrained hulls')
        else:
            require(action!='gap' and r['worker_wait_us']==0,'Unexpected forced join in live schedule')
        if action=='admit':
            require(phase=='idle' and active<len(IDS),'Nested or duplicate admission')
            phase='new'
        elif action=='configure':
            require(phase in ('new','config'),'Configuration out of order')
            phase='config'
        elif action=='pose':
            require(phase=='config' and r['remaining']==(11 if active==0 else 14),'Incomplete pose')
            phase='posed'
        elif action=='fit':
            require(phase in ('posed','fitting'),'Hull before death pose')
            phase='fitting'
        elif action=='publish':
            require(phase=='fitting' and r['remaining']==0,'Premature activation')
        elif action=='poll':
            require(phase=='idle','Missing pending work')
        elif action=='gap':
            require(kind=='fixed' and phase!='idle','Unexpected fixed padding')
        else:
            raise ValueError('Invalid event in restore schedule')
        require(r['corpse']==(IDS[active] if phase!='idle' else 0),'Record order changed')
        if action=='publish':
            active+=1
            phase='idle'
        require(r['active']==active and r['bones']==(14*active-3 if active else 0),'Wrong limb count')
    require(phase=='idle' and active==(3 if prefix else 6),'Unfinished restore queue')


def verify_events(events,blocks, *, prefix=False):
    require(len(events)==(3 if prefix else 12),'Missing publication profile')
    for index,e in enumerate(events):
        kind = 'fixed' if index<6 else 'ordinary'
        ident = IDS[index%6]
        p = e['profile']
        shapes = p['shapes']
        require(e['kind']==kind and e['id']==ident and 0<=e['index']<LENGTHS[kind],
                'Unexpected publication identity')
        row=blocks[kind][e['index']]
        require(row['action']=='publish' and row['corpse']==ident and row['tick']==e['tick']
                and p['bodies']==len(shapes)==(11 if ident==44 else 14) and p['staged']
                and p['activation_us']>0 and p['shape_fit_us']>0 and p['slices']>0
                and p['total_us']==p['constraints_capture_us']+p['activation_us']+p['shape_fit_us']
                and sum(p[k] for k in ('simulator_start_us','pose_transfer_us','constraints_restore_us'))
                <=p['activation_us'] and e['rig']['count']==(26 if ident==44 else 44)
                and sha(e['rig']['sha256']) and e['init']['max slice']>0
                and all(s['points']>0 and min(s['sample_us'],s['install_us'],s['resource_us'])>=0
                        for s in shapes.values()), 'Invalid shape or activation accounting')


def read(folder, *, brackets=False, calibration=False):
    return read_payload(folder, (folder/'run.json').read_bytes(), read_check_console(folder),
                        brackets=brackets, calibration=calibration)


def read_payload(folder, manifest, log, *, brackets=False, calibration=False, timeline=None, job_clock=None):
    m=json.loads(manifest)
    inputs,jobs=validate_receipt(m,brackets=brackets,calibration=calibration,timeline=timeline,
                                 job_clock=job_clock)
    if folder.name in RUNS:
        require(tuple(hashlib.sha256(v).hexdigest() for v in (manifest,log))==EVIDENCE[RUNS.index(folder.name)],
                'Changed historical receipt or log')
    return read_tables(folder, m, log, inputs, jobs, calibration=calibration)


def read_tables(folder, m, log, inputs, jobs, *, calibration, prefix=False):
    """Decode fixed rows after the caller has verified its receipt and launch policy."""
    lengths=ACTOR_PREFIX if prefix else CALIBRATION if calibration else LENGTHS
    meta,raw=decode(log.decode('utf-8-sig').splitlines(),calibration=calibration,prefix=prefix)
    require(meta['jobs']==jobs and meta['workers']<=m['fixed_inputs']['logical'],'Wrong instrumentation')
    job_rows,names=(decode_jobs(m['result']['simulation_jobs']) if jobs else ([],[]))
    require(not jobs or (len(job_rows)==meta['end']-meta['start']+1
            and job_rows[0][0]==meta['start'] and job_rows[-1][0]==meta['end']
            and m['result']['simulation_jobs']['maximum_flushes']==1), 'Unmatched profiler ticks')
    require([b['kind'] for b in meta['blocks']]==list(lengths),'Reordered fixture')
    blocks={}
    hashes={}
    iterator=ROW.iter_unpack(raw)
    previous=meta['start']-1
    for b in meta['blocks']:
        kind=b['kind']
        length=lengths[kind]
        require(b['first']==previous+1+int(kind in ('bare','ordinary')) and b['length']==length
                and [item[0] for item in b['blocks']]==[min(i+31,length-1) for i in range(0,length,32)]
                and all(len(item)==3 and sha(item[1]) and sha(item[2]) for item in b['blocks']),
                'Missing block or outcome hashes')
        hashes[kind]=b['blocks']
        rows=[]
        for i in range(length):
            row=decode_row(next(iterator),meta['hz'])
            require(row['tick']==b['first']+i,'Tick order mismatch')
            if jobs:
                tick,frame,emitted,*units=job_rows[row['tick']-meta['start']]
                require(tick==row['tick'] and frame==emitted==row['frame']+1,'Wrong Jolt flush assignment')
                row['jobs']=dict(zip(names,units,strict=True))
                row['largest_job']=max(units)
                row['collision']=row['jobs']['FindCollisions']
                row['job_sum']=sum(units)
            rows.append(row)
        verify_block(kind,rows,prefix=prefix)
        blocks[kind]=rows
        previous=rows[-1]['tick']
    require(previous==meta['end'] and next(iterator,None) is None,'Missing final step')
    verify_events(meta['events'],blocks,prefix=prefix)
    return dict(id=folder.name,inputs=inputs,jobs=jobs,meta=meta,rows=blocks,hashes=hashes,
                observer=m['result']['process_observer'],resources=m['result']['resources'])


def outcomes(run,kind,key):
    return [h[key] for h in run['hashes'][kind]]


def shape_signature(run,kind):
    return [(e['id'],e['rig']['sha256']) for e in run['meta']['events'] if e['kind']==kind]


def audit_set(runs):
    require([r['jobs'] for r in runs]==[False,False,True,True] and len({r['id'] for r in runs})==4
            and len({r['inputs'] for r in runs})==len({r['meta']['workers'] for r in runs})==1,
            'Need four distinct, identically pinned direct/direct/profile/profile receipts')
    require(all(shape_signature(r,k)==shape_signature(runs[0],'fixed')
                for r in runs for k in ('ordinary','fixed')), 'Different published collision geometry')
    return runs


def matched_prefix(run):
    n=0
    for a,b in zip(run['hashes']['loaded'],run['hashes']['bare'],strict=True):
        if a[1]!=b[1]:
            break
        n=a[0]+1
    return n


def work_key(row):
    return tuple(row[k] for k in ('residents','contacts','routes','scans','rays','sweeps','damage_milli'))


def work_mismatch(a,b):
    return sum(work_key(left)!=work_key(right) for left,right in zip(a,b,strict=True))


def pct(rows,key,fraction):
    values=sorted(r[key] for r in rows)
    return statistics.median(values) if fraction==.50 else values[ceil(len(rows)*fraction)-1]


def total(rows,key):
    return sum(r[key] for r in rows)


def f(n):
    return str(round(n))


def profile(run,kind):
    return [e for e in run['meta']['events'] if e['kind']==kind]


def matching(run,kind,action):
    return [r for r in run['rows'][kind] if r['action']==action]


def sampled(run):
    return [row for rows in run['rows'].values() for row in rows]


def compare_outputs(runs):
    # Test every whole block. Only the diagnostic with the ordinary cooperative
    # restore is permitted to vary its physical state with publication time.
    for r in runs:
        n=matched_prefix(r)
        require(not work_mismatch(r['rows']['loaded'][:n],r['rows']['bare'][:n]),
                'Matching signatures but different work counters')
        for kind in LENGTHS:
            if outcomes(r,kind,1)==outcomes(runs[0],kind,1):
                require(not work_mismatch(r['rows'][kind],runs[0]['rows'][kind]),
                        'Actor digest contradicts counters')
            if outcomes(r,kind,2)==outcomes(runs[0],kind,2):
                require([(row['bones'],row['awake']) for row in r['rows'][kind]]==
                        [(row['bones'],row['awake']) for row in runs[0]['rows'][kind]],
                        'Ragdoll digest contradicts counters')


LABELS = ['D1','D2','P1','P2']


def table(header, rows):
    def line(items):
        require(len(items)==len(names),'Table width')
        return '| '+' | '.join(map(str,items))+' |'
    names=header.split('|')
    return '\n'.join([line(names),line(['---']*len(names)),*(line(row) for row in rows)])


def dist(rows,key):
    return ' / '.join(f(pct(rows,key,q)) for q in (.50,.95,1))


def original():
    from analyze_simulation_attribution import SURVEY, read_run, steps, survey_run
    results=[]
    for name,ticks in zip(SURVEY,((1990,2360),(3010,)),strict=True):
        folder=ROOT/'reports/checks'/name
        survey=survey_run(folder)
        meta,_=read_run(folder)
        rows,_=steps(meta['tick_trace'])
        for e,r in zip(survey['events'],rows,strict=True):
            if e['tick'] not in ticks:
                continue
            remainder=e['after_models_and_retirements_us']
            require(r['tick']==e['tick'] and e['roster_delta']==0 and remainder>BUDGET,
                    'Historical event changed')
            results.append([e['tick'],r['host_us']+r['body_us'],r['corpses_us'],
                            e['rest_scene_us'],e['server_us'],max(e['jobs'].values()),
                            remainder,BUDGET-(remainder-e['server_us'])])
    require(len(results)==3,'Missing historical tick')
    return table('Tick|Host + bodies|Corpse subset|Late scene|Server|Largest job name|Remainder|Actor allowance if server free',results)


def work_table(runs):
    data=[]
    for label,run in zip(LABELS,runs,strict=True):
        rows=sampled(run)
        a,b=run['rows']['loaded'],run['rows']['bare']
        counts=[sum(x[which]==y[which] for k in LENGTHS for x,y in
                    zip(run['hashes'][k],runs[0]['hashes'][k],strict=True)) for which in (1,2)]
        data.append([label,len(rows),total(rows,'residents'),total(rows,'contacts'),total(rows,'routes'),
                     total(rows,'rays'),total(rows,'sweeps'),*counts,matched_prefix(run),work_mismatch(a,b)])
    return table('Run|Steps|Body calls|Slides|Route units|Guard rays|Sweeps|Live match|Rig match|13 matched prefix|Unequal ticks',data)


def timing(runs):
    data=[]
    for kind in LENGTHS:
        blocks=[r['rows'][kind] for r in runs]
        data.append([kind,LENGTHS[kind],*[dist(b,'step') for b in blocks],
                     ' / '.join(str(sum(r['step']>BUDGET for r in b)) for b in blocks)])
    return table('Block|Ticks|D1|D2|P1|P2|Over 3 ms in run order',data)


def totals(runs):
    data=[]
    for label,run in zip(LABELS,runs,strict=True):
        rows=sampled(run)
        rest=sum(r['step']-r['host']-r['callbacks']-r['service']-r['lifetime']>BUDGET for r in rows)
        data.append([label,*[f'{total(rows,k)/1000:.1f}' for k in
                             ('service','lifetime','host','callbacks','defer','timers','scene','server','step')],
                     sum(r['step']>BUDGET for r in rows),rest])
    return table('Run|Service|Lifetime|Host|Callbacks|Defer|Timers|Late scene|Server|Total|Over 3 ms|Tail over 3 ms',data)


def resources(runs):
    data=[]
    for label,run in zip(LABELS,runs,strict=True):
        s=sampled(run)
        a,b=run['observer']['rows'][0],run['observer']['rows'][-1]
        busy=100*(1-(b[3]-a[3])/(b[4]+b[5]-a[4]-a[5]))
        data.append([label,f'{busy:.1f}%',*[f'{total(s,k)/1000:.1f}' for k in
                        ('main_cpu','server_cpu','pool_cpu')],
                     *[f'{total(s,k)/1e6:.1f}' for k in ('main_cycles','server_cycles','pool_cycles')],
                     *[f'{n/2**20:.1f}' for n in (run['meta']['memory_peak'],max(r['peak_rss'] for r in s),
                                                   run['resources']['peak_private_commit_bytes'])]])
    return table('Run|System busy|Main ms|Server main ms|Pool ms|Main M cycles|Server M cycles|Pool M cycles|Engine MiB|RSS MiB|Private MiB',data)


def instruments(runs):
    data=[]
    for label,run in zip(LABELS,runs,strict=True):
        meta=run['meta']
        p=meta['probe']
        def costs(k):
            return ' / '.join(f'{v*1e6/meta["hz"]:.1f}' for v in p[k])
        data.append([label,meta['workers'],costs('main_qpc'),costs('pool_qpc'),
                    dist(sampled(run),'pool_overhang'),p['busy_cycles'],p['wait_cycles'],p['wait_switches'],
                    f'{p["worker_cycles"]/1e6:.1f}'])
    return table('Run|Workers|Main marker|Pool scan|Pool excess|Busy cycles|Delay cycles|Delay switches|Worker probe M cycles',data)


def restore_table(runs):
    data=[]
    for label,run in zip(LABELS,runs,strict=True):
        for kind in ('fixed','ordinary'):
            events=profile(run,kind)
            rows=[r for r in run['rows'][kind] if r['action'] not in ('poll','gap')]
            fit=[e['profile'] for e in events]
            shapes=[(key,v) for p in fit for key,v in p['shapes'].items()]
            hands=sum(s['install_us'] for key,s in shapes if key.endswith('Hand'))
            data.append([label,kind,len(rows),f(total(rows,'service')),f'{total(rows,"service_cycles")/1e6:.1f}',
                         total(fit,'shape_fit_us'),sum(s['install_us'] for _,s in shapes),hands,
                         total(fit,'activation_us'),total(fit,'constraints_restore_us'),
                         sum('clean_worker_us' in s for _,s in shapes),total(rows,'worker_wait_us')])
    return table('Run|Service|Calls|Wall|M cycles|Shape fit|Install|Hand install|Activate|Joint restore|Cook jobs|Join',data)


def ordinary_table(runs):
    data=[]
    for label,run in zip(LABELS,runs,strict=True):
        rows=run['rows']['ordinary']
        groups=[matching(run,'ordinary',a) for a in ('admit','configure','pose','fit','publish')]
        misses=[sum(r['restore_us']>750 for r in group) for group in groups]
        data.append([label,' / '.join(str(r['index']) for r in groups[-1]),*[f'{n}/{len(g)}' for n,g in
                     zip(misses,groups,strict=True)],sum(misses),max(r['restore_us'] for r in rows),
                     f(max(r['service'] for r in rows))])
    return table('Run|Publication offsets|Admit|Configure|Pose|Fit|Publish|Over 750|Max restore|Max service',data)


def activation_table(runs):
    data=[]
    for label,run in zip(LABELS,runs,strict=True):
        for kind in ('fixed','ordinary'):
            rows=run['rows'][kind]+(run['rows']['settle'] if kind=='fixed' else [])
            offsets=[e['index'] for e in profile(run,kind)]
            before,during,after=([rows[t+delta] for t in offsets] for delta in (-1,0,1))
            collisions=' / '.join(f(statistics.median(r['collision'] for r in group))
                                   for group in (before,during,after)) if run['jobs'] else '—'
            data.append([label,kind,dist(during,'service'),dist(during,'server'),
                         ' / '.join(f(statistics.median(r['server'] for r in group)) for group in
                                    (before,during,after)),collisions,
                         sum(r['server']>b['server'] for b,r in zip(before,during,strict=True)),
                         f(max(r['step'] for r in during))])
    return table('Run|Path|Service|Server|Server around publication|FindCollisions around publication|Server increased|Max fixture step',data)


def key_events(runs):
    data=[]
    for label,run in zip(LABELS,runs,strict=True):
        for kind in ('fixed','ordinary'):
            rows=run['rows'][kind]
            first=next(r for r in rows if r['action']=='publish')
            peak=max(rows,key=lambda r:r['service'])
            data.append([label,kind,first['index'],round(first['service']),round(first['server']),
                         first.get('collision','—'),peak['index'],peak['action'],peak['corpse'],
                         round(peak['service']),peak['service_cycles'],peak['service_switches']])
    return table('Run|Path|First offset|Service|Server|FindCollisions|Peak offset|Phase|ID|Peak service|Cycles|Switches',data)


def pressure(runs):
    rows=[]
    for label,run in zip(LABELS,runs,strict=True):
        n=matched_prefix(run)
        for k in ('bare','loaded'):
            block=run['rows'][k]
            subset=block[:n]
            rows.append([label,k,n,dist(block,'server'),dist(subset,'server') if subset else '—',
                         f(total(subset,'server')),f'{total(subset,"server_cycles")/1e6:.2f}',
                         f'{total(subset,"pool_cycles")/1e6:.2f}',total(subset,'server_switches'),
                         max(row['awake'] for row in block)])
    return table('Run|13 actors|Prefix|Full server|Prefix server|Prefix sum|Main M cycles|Pool M cycles|Switches|Max awake',rows)


def outliers(runs):
    data=[]
    for label,run in zip(LABELS,runs,strict=True):
        for kind,rows in run['rows'].items():
            for r in rows:
                if r['server']<=2000:
                    continue
                peers=[other['rows'][kind][r['index']] for other in runs if other is not run]
                data.append([label,kind,r['index'],r['awake'],round(r['server']),
                             ' / '.join(f(p['server']) for p in peers),
                             r['server_cycles'],r['pool_cycles'],round(r['pool_overhang']),
                             r['server_switches'],r['server_moved'],
                             r.get('largest_job','—'),r.get('job_sum','—')])
    return table('Run|Block|Offset|Awake|Server|Other runs|Main cycles|Pool cycles|Excess|Switches|Moved|Max name|Job sum',data)


def cleanups(runs):
    data=[]
    for action in ('hold','reject_early','discard','retire'):
        groups=[matching(r,'cleanup',action) for r in runs]
        data.append([action,len(groups[0]),*[dist(g,'delete') for g in groups],
                     ' / '.join(f(statistics.median(r['lifetime'] for r in g)) for g in groups),
                     ' / '.join(f(statistics.median(r['delete_cycles'] for r in g)) for g in groups)])
    return table('Request|Count each|D1 queue|D2 queue|P1 queue|P2 queue|Median request|Median queue cycles',data)


def late_scene(runs):
    data=[]
    for label,run in zip(LABELS,runs,strict=True):
        rows=run['rows']['cleanup']
        count=sum(r['scene']>1000 for r in rows)
        for action in ('hold','discard'):
            v=max((r for r in rows if r['action']==action),key=lambda r:r['scene'])
            data.append([label,action,v['index'],v['nodes_net'],f(v['scene']),f(v['transforms']),
                         f(v['before_delete']),f(v['delete']),f(v['after_delete']),
                         v['before_delete_cycles'],v['delete_cycles'],count])
    return table('Run|Request|Offset|Nodes Δ|Late scene|To signal|Before queue|Queue|After queue|Before cycles|Queue cycles|Block >1 ms',data)


def allocation(runs):
    data=[]
    for label,run in zip(LABELS,runs,strict=True):
        for kind in ('fixed','ordinary'):
            rows=run['rows'][kind]
            events=profile(run,kind)
            data.append([label,kind,sum(e['profile']['bodies'] for e in events),
                         sum(e['rig']['count'] for e in events),
                         sum(p['points'] for e in events for p in e['profile']['shapes'].values()),
                         max(r['awake'] for r in rows),total(rows,'objects_net')+2*len(rows),
                         total(rows,'nodes_net')+2*len(rows),
                         total(rows,'static_net'),max(r['static_net'] for r in rows),
                         max(r['private'] for r in rows)-min(r['private'] for r in rows)])
    return table('Run|Block|Bones|Shapes|Points|Peak awake|Objects Δ|Nodes Δ|Static Δ B|Max +B|Private span B',data)


def owner_time(runs):
    data=[]
    for label,run in zip(LABELS,runs,strict=True):
        s=[r for r in sampled(run) if r['residents']]
        n=total(s,'residents')
        body=total(s,'body_us')
        data.append([label,n,f'{body/n:.1f}',*[f'{total(s,k)/1000:.1f}' for k in
                ('body_us','move_us','intent_us','anim_us','ragdoll_us','planning_us')],
                *[f'{total(s,k)/1e6:.1f}' for k in ('host_cycles','callbacks_cycles','delete_cycles')],
                sum(r['host']+r['callbacks']>BUDGET for r in s)])
    return table('Run|Bodies|µs each|Body ms|Move ms|Intent ms|Anim ms|Ragdoll ms|Plan ms|Host M cycles|Callbacks M cycles|Delete M cycles|Host + callbacks >3 ms',data)


def processor_table(runs):
    data=[]
    for label,run in zip(LABELS,runs,strict=True):
        for changed in (0,1):
            rows=[row for row in sampled(run) if row['server_moved']==changed]
            require(rows,'Empty processor group')
            data.append([label,'different' if changed else 'same',len(rows),dist(rows,'server'),
                         sum(r['server']>1000 for r in rows),sum(r['server']>2000 for r in rows),
                         sum(r['server']>3000 for r in rows)])
    return table('Run|Logical CPU|Ticks|Server|Over 1 ms|Over 2 ms|Over 3 ms',data)


def same_offset(runs):
    data=[]
    for k,i in [('bare',38),('fixed',23),('fixed',194)]:
        rows=[r['rows'][k][i] for r in runs]
        require(len({work_key(row) for row in rows})==1 and
                len({tuple(run['hashes'][k][i//32]) for run in runs})==1,
                'Unequal work at the referenced offset')
        for label,r in zip(LABELS,rows,strict=True):
            data.append([label,k,i,r['contacts'],r['sweeps'],r['awake'],round(r['server']),r['server_cycles'],
                         r['pool_cycles'],r['server_switches'],r.get('collision','—'),r.get('job_sum','—')])
    return table('Run|Block|Offset|Slides|Sweeps|Awake|Server|Main cycles|Pool cycles|Switches|FindCollisions|Job sum',data)


def settlement_closure(runs):
    data=[]
    for label,run in zip(LABELS,runs,strict=True):
        for kind in ('fixed','ordinary'):
            rows=run['rows'][kind]+(run['rows']['settle'] if kind=='fixed' else [])
            end=next(i for i,row in enumerate(rows) if row['active']==6)
            data.append([label,kind,end,max(x['awake'] for x in rows),max(i for i,x in enumerate(rows) if x['awake'])-end,
                         sum(row['awake'] for row in rows),sum(row['awake']>0 for row in rows),
                         dist([row for row in rows if row['awake']],'server'),
                         dist([row for row in rows if row['active']==6 and not row['awake']],'server')])
    return table('Run|Path|Last publication|Peak awake|Last awake offset|Awake body-ticks|Steps active|Server active|Server all asleep',data)


def tables(runs):
    audit_set(runs)
    compare_outputs(runs)
    return dict(history=original(), parity=work_table(runs), envelope=timing(runs),
                totals=totals(runs), resources=resources(runs), probes=instruments(runs),
                restore=restore_table(runs), ordinary=ordinary_table(runs),
                activation=activation_table(runs), peaks=key_events(runs), pressure=pressure(runs),
                stalls=outliers(runs), queue=cleanups(runs), scene=late_scene(runs),
                allocations=allocation(runs), owners=owner_time(runs), cpus=processor_table(runs),
                matched=same_offset(runs), closure=settlement_closure(runs))


def check_doc(result,text):
    names=re.findall(r'<!-- fixed:([a-z]+) -->',text)
    require(len(names)==len(result) and set(names)==set(result),'Missing or duplicate evidence sections')
    for key,value in result.items():
        expected=f'<!-- fixed:{key} -->\n{value}\n<!-- /fixed -->'
        require(text.count(expected)==1,'Outdated fixed costs table '+key)
    return len(result)


def main(argv=None):
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('mode',choices=('report','check','inspect'))
    parser.add_argument('folder',nargs='?',type=Path)
    parser.add_argument('--block',choices=tuple(LENGTHS))
    parser.add_argument('--offset',type=int)
    args=parser.parse_args(argv)
    try:
        if args.mode=='inspect':
            if not args.folder or not args.block or args.offset is None or not 0<=args.offset<LENGTHS[args.block]:
                parser.error('inspect needs a receipt folder, --block and valid --offset')
            run=read(args.folder)
            print(json.dumps(run['rows'][args.block][args.offset],indent=2,sort_keys=True))
            return 0
        if args.folder or args.block or args.offset is not None:
            parser.error('Per-step selectors are for inspect')
        runs=[read(ROOT/'reports/checks'/name) for name in RUNS]
        require(all(run['inputs']==PIN for run in runs),'Unexpected observation inventory')
        result=tables(runs)
        if args.mode=='check':
            count=check_doc(result,DOCUMENT.read_text(encoding='utf-8'))
            print(f'Validated {count} tables, {sum(LENGTHS.values())*len(runs)} fixture ticks. No qualification.')
        else:
            for name,value in result.items():
                print(f'<!-- fixed:{name} -->\n{value}\n<!-- /fixed -->\n')
        return 0
    except (OSError,ValueError,TypeError,KeyError,IndexError,StopIteration,struct.error,zlib.error) as error:
        print('Invalid fixed observation:',error,file=sys.stderr)
        return 1


if __name__=='__main__':
    raise SystemExit(main())
