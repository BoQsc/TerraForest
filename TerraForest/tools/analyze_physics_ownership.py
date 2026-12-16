# SPDX-License-Identifier: 0BSD
"""Read the Steam ownership experiment. Never run the game or modify its inputs."""
import argparse
import hashlib
import json
from pathlib import PureWindowsPath
import re
from statistics import median
import sys

import analyze_fixed_simulation as fixed
import analyze_server_bounds as bounds
import analyze_simulation_attribution as survey
import retained_artifacts as saved

ROOT,table,require = fixed.ROOT,fixed.table,fixed.require
CHECKS = ROOT/'reports/checks'
DOC = ROOT/'docs/RUNTIME_IMPLEMENTATION_PLAN.md'
REFERENCE = ('20261216T150916098952Z','a8d8a70a451aaa14107c07aa7a8a4dd250aae9e19f7859fcbb823d22bef96b87')
LOCAL = ('tests/physics_ownership.gd','tests/rig_physics_owner.gd','tools/run_physics_ownership.py',
         'tools/maintain_homestead_captures.py','tools/analyze_fixed_simulation.py','tools/analyze_server_bounds.py')
CASES = ('loaded','bare')
MATCH = (13,20,6,7,14,7)
OFFSETS = (12,96,170)


def digest(data):
    return hashlib.sha256(data).hexdigest()


def target():
    events = bounds.pinned_surveys()['Settlement']
    row, = [e for e in events if e['tick']==2360]
    meta,_ = survey.read_run(CHECKS/survey.SURVEY[0])
    tick, = [t for t in survey.steps(meta['tick_trace'])[0] if t['tick']==2360]
    require((row['residents'],row['contacts'],row['route_units'],tick['allowed'],row['rays'],row['sweeps'])==MATCH
            and tick['rejected']==0 and tick['shapes']==7 and row['body_ticks']==13 and row['roster_delta']==0
            and not row['multiple'] and not row['next_physics'] and row['groups']==2
            and row['selection_queries']==row['body_builds']==row['body_evictions']==0
            and row['shape_builds']==row['shape_reuses']==0, 'Different historical registration work')
    require((row['frame'],row['step'],row['server_us'],row['scene_us'],row['server_cycles'],
             row['server_switches'],sum(row['jobs'].values()),row['peak_job_us'])==
            (2902,9867,3014,445,2307649,4,448,211),'Different historical boundary')
    return row


def verify_command(m, stamp, mode):
    cmd = m['command']
    require(cmd[1:3]==['--ignore-error-breaks','--remote-debug'] and
            re.fullmatch(r'tcp://127\.0\.0\.1:[1-9][0-9]{0,4}',cmd[3])
            and int(cmd[3].rsplit(':',1)[1])<=65535, 'Unexpected profiler')
    args = cmd[4:]
    require(len(args)==23 and args[0]=='--path' and args[2]=='--log-file'
            and PureWindowsPath(args[3]).parent.name==stamp
            and args[4:11]==['--headless','--fixed-fps','60','--script','res://'+LOCAL[0],'--','--temporary']
            and re.fullmatch('--world-slot=check_[0-9a-f]{32}',args[11])
            and args[12]=='--derived-cache=user://physics_ownership_'+args[11].split('_')[-1]
            and args[13]=='--check-evidence-dir='+str(PureWindowsPath(args[3]).parent)
            and args[14:]==['--lab-exclusive-runtime','--lab-runtime-watch','--crowd-steps',
                            '--spacing-lab','--spacing-clock-replay','--fixed-simulation','--fixed-jobs',
                            '--server-brackets','--ownership-'+mode], 'Different ownership workload')


def read(stamp,mode):
    require(re.fullmatch(r'\d{8}T\d{12}Z',stamp) and mode in ('A','B'), 'Unexpected capture')
    path = CHECKS/stamp
    raw = (path/'run.json').read_bytes()
    m = json.loads(raw)
    log = saved.read_check_console(path)
    key = fixed.validate_process(m)
    pin = dict(m['fixed_inputs'])
    fresh = pin.pop('owner')
    reference = (CHECKS/REFERENCE[0]/'run.json').read_bytes()
    require(digest(reference)==REFERENCE[1],'Unverified Steam input reference')
    old = json.loads(reference)['fixed_inputs']
    old.pop('witness')
    require(pin==old and len(pin['sources'])==384 and pin['save']==fixed.SAVE and
            m['engine_sha256']==pin['engine']==fixed.ENGINE and m['mode']==mode and m['utc']==stamp and
            set(fresh)==set(LOCAL) and all(fixed.sha(key) for key in fresh.values()) and
            fresh[LOCAL[0]]==m['test_sha256'] and m['required_text']=='FIXED_SIMULATION passed=true' and
            m['native_sha256']=={k:v for k,v in pin['sources'].items() if k.endswith('.dll')} and
            m['admission']['planned_report_bytes']==16*2**20 and m['timeout']==150, 'Changed input set')
    verify_command(m,stamp,mode)
    run = fixed.read_tables(path,m,log,key,True,calibration=False)
    bounds.attach_clocks(run,m['result']['simulation_jobs'],log,mode)
    run.update(ownership=json.loads(fixed.one(log.decode('utf-8-sig').splitlines(),'OWNERSHIP')),
               previous=m['previous'], evidence=(stamp,digest(raw),digest(log)))
    return run


def matched(rows):
    selected = [r for r in rows if fixed.work_key(r)[:6]==MATCH]
    require(tuple(r['index'] for r in selected)==OFFSETS, 'Missing or additional matching work')
    return selected


def membership(cohort, owned):
    require([e[0] for e in cohort['checks']]==[-1,11,12,95,96,169,170,287],
            'Incomplete before and after membership')
    for offset,bones,bound,joints,shapes,signature in cohort['checks']:
        require((bones,bound,joints,shapes)==(195,0 if owned else 195,182,195) and
                fixed.sha(signature) and signature==cohort['checks'][0][-1], 'Changed registration or geometry')
    outer = cohort['cost']
    inner = cohort['subtotals']
    require(len(outer)==4 and len(inner)==8 and min(*outer,*inner)>=0 and
            all(outer[i]>=inner[i]>=inner[i+4]>0 for i in range(2))
            and min(cohort[k] for k in ('objects','nodes','net'))>0, 'Invalid setup accounting')


def verify_sample(run,reference):
    owned = run['label']=='B'
    packet = run['ownership']
    require(packet['v']==1 and packet['owned'] is owned and
            tuple(c['kind'] for c in packet['cohorts'])==CASES
            and tuple(e[0] for e in packet['exits'])==CASES, 'Role or block sequence changed')
    for c,exit_row in zip(packet['cohorts'],packet['exits'],strict=True):
        membership(c,owned)
        require(exit_row[1]==195 and len(exit_row)==6 and min(exit_row[2:4])>0 and min(exit_row[4:])>=0,
                'Incomplete retirement')
    start = packet['first']
    require(start['pre']['count']==15 and start['post']['count']==45 and start['contacts']>0 and
            fixed.sha(start['pre']['sha256']) and fixed.sha(start['post']['sha256'])
            and len(start['states'])==48 and all(fixed.sha(key) for key in start['states'])
            and all(start['through'][i]>=start['start'][i]>=start['transfer'][i]>0 for i in (0,1)),
            'Missing first use')
    for kind in CASES:
        matched(run['rows'][kind])
        for r in run['rows'][kind]:
            bounds.dispatch(r)
            require(r['before_min']+r['after_max']==r['server_qpc']==r['before_max']+r['after_min']
                    and r['awake']==0 and r['delay']==0, 'Changed server window or sleeping work')
    for kind in ('fixed','ordinary'):
        require(fixed.shape_signature(run,kind)==fixed.shape_signature(reference,'fixed'),
                'Wrong saved geometry')


def parity(run,baseline):
    # A conditional service schedule has its own coverage. Never use ordinary rig
    # timing as a matched input. The six focus rows are compared independently.
    issues = []
    for kind in CASES:
        if fixed.work_mismatch(run['rows'][kind],baseline['rows'][kind]):
            issues.append(kind+' work')
        for field,label in ((1,'live'),(2,'saved')):
            for a,b in zip(run['hashes'][kind],baseline['hashes'][kind],strict=True):
                if a[field]!=b[field]:
                    issues.append(f"{kind} {label} block ending {a[0]}")
                    break
    if 'ownership' not in baseline:
        return issues
    for new,old in zip(run['ownership']['cohorts'],baseline['ownership']['cohorts'],strict=True):
        if [x[3:] for x in new['checks']]!=[x[3:] for x in old['checks']]:
            issues.append(new['kind']+' rig definition')
    new,old = run['ownership']['first'],baseline['ownership']['first']
    for key in ('pre','post','contacts'):
        if new[key]!=old[key]:
            issues.append('first use '+key)
    for i,(a,b) in enumerate(zip(new['states'],old['states'],strict=True)):
        if a!=b:
            issues.append(f'first use state {i}')
            break
    return issues


def summarize_steps(rows):
    # The worker sample encloses the end window. Never add pool time to wall time.
    result = {k:sum(r[k] for r in rows) for k in (
        'server_qpc','server_cycles','server_cpu','server_switches','pool_cycles','pool_cpu',
        'pool_window_qpc','before_min','before_max','after_min','after_max','step','main_cycles',
        'main_cpu','objects_net','nodes_net','static_net','collision','two','transition_min','transition_max')}
    result.update(count=len(rows),max_server=max(r['server_qpc'] for r in rows),
                  max_step=max(r['step'] for r in rows),over=sum(r['step']>3000 for r in rows),
                  over_server=sum(r['server_qpc']>30000 for r in rows))
    return result


def summarize(run):
    p = run['ownership']
    target_rows = [r for k in CASES for r in matched(run['rows'][k])]
    full = [r for k in CASES for r in run['rows'][k]]
    first = p['first']
    setup = {key:sum(c[key] for c in p['cohorts']) for key in ('nodes','objects','net')}
    for name,key,start in (('admit','cost',0),('rig','subtotals',0),('attach','subtotals',4)):
        for j,suffix in enumerate(('qpc','cycles','cpu100','switches')):
            setup[name+'_'+suffix] = sum(c[key][start+j] for c in p['cohorts'])
    for j,key in enumerate(('release_qpc','release_cycles','release_cpu100','release_switches')):
        setup[key] = sum(c[j+2] for c in p['exits'])
    for j,key in enumerate(('qpc','cycles')):
        setup['transfer_'+key] = first['transfer'][j]
        setup['first_'+key] = first['through'][j]
    observed = [dict(kind=k,offset=r['index'],tick=r['tick'],**summarize_steps([r]))
                for k in CASES for r in matched(run['rows'][k])]
    return dict(receipt=run['id'],mode=run['label'],setup=setup,
                focus=summarize_steps(target_rows),whole=summarize_steps(full),
                prefix=summarize_steps([r for k in CASES for r in run['rows'][k][:192]]),
                detail=observed,first_contacts=first['contacts'],peak_static=run['meta']['memory_peak'],
                peak_rss=run['resources']['peak_working_set_bytes'],
                peak_private=run['resources']['peak_private_commit_bytes'],
                after=full[-1]['private'],after_static=full[-1]['static_after'])


SCORES = dict(registration=('setup','rig'),attachment=('setup','attach'),
              matched=('focus','server'),prefix=('prefix','server'))


def thresholds(rows):
    return {measure:{suffix:max(1,abs(rows[0][group][key+'_'+suffix]-rows[1][group][key+'_'+suffix]))
                     for suffix in ('qpc','cycles')} for measure,(group,key) in SCORES.items()}


def savings(a,b,limits):
    require((a['mode'],b['mode'])==('A','B'), 'Expected reference then owner')
    out = {}
    for measure,(group,key) in SCORES.items():
        changes = {suffix:a[group][key+'_'+suffix]-b[group][key+'_'+suffix] for suffix in ('cycles','qpc')}
        out[measure] = dict(changes,clears=all(changes[s]>limits[measure][s] for s in changes))
    return out


def verify_archive():
    root = ROOT/'reports/retained_artifacts'
    manifest = root/'m2-physics-ownership-20261216.archive.json'
    require(saved.digest(manifest)=='0ce0b7216c36399a8fcc73ff8daaaac8aa347e29e9e50db201148476fcf4c387',
            'Changed local ownership record')
    archive = saved.load_manifest(manifest)
    store = saved.Store(root/'chunks')
    saved.verify(archive,store)
    info = archive['provenance']
    require(info['roles']==['preflight','not launched','control A1','control A2','early A1','early A2',
                            'pair A','pair B'] and len(info['captures'])==8, 'Wrong owner run sequence')
    sources = {r['path']:b''.join(store.get(c) for c in r['chunks']) for r in archive['files']}
    require(info['inputs']=={p:digest(data) for p,data in sources.items()} and len(sources)==10,
            'Lost local implementation')
    for key,item in info['reverse_line_edits'].items():
        lines = sources[item['path']].decode('utf-8').splitlines(keepends=True)
        for start,stop,content in reversed(item['edits']):
            lines[start:stop] = [content]
        require(digest(''.join(lines).encode('utf-8'))==key,'Changed alternate source')
    evidence = info['captures']
    for i,(stamp,expected,checksum) in enumerate(evidence[:2]):
        folder = CHECKS/stamp
        data = (folder/'run.json').read_bytes()
        m = json.loads(data)
        require(digest(data)==expected,'Wrong excluded receipt')
        if i==0:
            fixed.validate_process(m)
            require(digest(saved.read_check_console(folder))==checksum and m['mode']=='check',
                    'Lost setup rehearsal')
        else:
            require(checksum is None and 'result' not in m,'No-launch receipt claimed a measurement')
    return evidence


def first_change(rows_a,rows_b):
    changes = [(a['index'],fixed.work_key(a),fixed.work_key(b))
               for a,b in zip(rows_a,rows_b,strict=True) if fixed.work_key(a)!=fixed.work_key(b)]
    return dict(count=len(changes),first=changes[0] if changes else None)


def certify_prefix(a,b,kind):
    # This boundary was fixed by the retained 13-actor study before this experiment.
    left,right = a['hashes'][kind],b['hashes'][kind]
    require(len(left)==len(right)==9 and left[:6]==right[:6] and left[5][0]==191,
            'Unequal outcomes inside fixed prefix')
    require(left[6][1]!=right[6][1] and left[6][0]==right[6][0]==223 and
            [x[2] for x in left]==[x[2] for x in right], 'Changed first failing actor block')
    x,y = a['rows'][kind],b['rows'][kind]
    require(not fixed.work_mismatch(x[:192],y[:192]),'Unequal work inside fixed prefix')
    return first_change(x,y)


def evidence():
    historical = target()
    recorded = verify_archive()
    reference = fixed.read(CHECKS/fixed.RUNS[0])
    series = []
    early = []
    for i,role in ((2,'A'),(3,'A'),(4,'A'),(5,'A'),(6,'A'),(7,'B')):
        group = early if i in (4,5) else series
        run = read(recorded[i][0],role)
        require(list(run['evidence'])==recorded[i] and run['previous']==[r['id'] for r in group]
                and all(run['inputs']==r['inputs'] for r in group), 'Changed capture or pairing')
        group.append(run)
    ctrl,repeat,a,b = series
    for run in series:
        verify_sample(run,reference)
        require(fixed.matched_prefix(run)==192 and
                (run is b or not parity(run,reference)), 'Different reference motion')
        require(not any('rig definition' in s for s in parity(run,ctrl)), 'Different rig definitions')
    require(all(run['ownership']['first'][key]==ctrl['ownership']['first'][key]
                for run in series for key in ('pre','post')), 'First-use geometry changed')
    require(parity(repeat,ctrl)==['first use contacts','first use state 4'] and
            parity(early[1],early[0])==['first use state 21'], 'Missing control failures')
    for run in early:
        require(run['inputs']!=ctrl['inputs'] and fixed.shape_signature(run,'fixed')!=
                fixed.shape_signature(reference,'fixed'), 'Earlier activation contaminated reference')
    require([i for i,(l,r) in enumerate(zip(early[0]['ownership']['first']['states'],
                                           early[1]['ownership']['first']['states'],strict=True)) if l!=r]
            ==list(range(21,28)), 'Changed wake discrepancy')
    changes = {kind:certify_prefix(a,b,kind) for kind in CASES}
    changes['cleanup'] = first_change(a['rows']['cleanup'],b['rows']['cleanup'])
    require(all(changes[k]['count']>0 for k in changes), 'Lost downstream mismatch')
    return historical,series,early,changes


def handoff_difference(a,b):
    # Bounds are in QPC counts and already include all unsplit residual work.
    require(all(0<=r['after_min']<=r['after_max']<=r['server_qpc'] and
                r['after_min']+r['before_max']==r['after_max']+r['before_min']==r['server_qpc']
                for r in (a,b)), 'Impossible end interval')
    return a['after_min']-b['after_max'],a['after_max']-b['after_min']


def tables(rows,changes):
    def ms(t):
        return f'{t/10000:.4f}'

    def mc(c):
        return f'{c/1e6:.3f}'

    def pair(values):
        return ' / '.join(values)

    setup,focus = [],[]
    for label,row in zip(('Control 1','Control 2','A · ordinary','B · owned'),rows,strict=True):
        s,t = row['setup'],row['focus']
        setup.append([label,ms(s['attach_qpc']),mc(s['attach_cycles']),ms(s['rig_qpc']),mc(s['rig_cycles']),
                      ms(s['admit_qpc']),ms(s['release_qpc']),s['objects'],s['nodes'],
                      f"{s['net']/2**20:.2f}",f"{row['peak_private']/2**20:.2f}"])
        focus.append([label,f"{t['server_qpc']/10:.1f}",t['server_cycles'],t['server_switches'],
                      mc(t['pool_cycles']),f"{t['before_min']/10:.1f}–{t['before_max']/10:.1f}",
                      f"{t['after_min']/10:.1f}–{t['after_max']/10:.1f}",f"{t['max_step']:.1f}",t['over']])
    detail = []
    for a,b in zip(rows[-2]['detail'],rows[-1]['detail'],strict=True):
        require((a['kind'],a['offset'])==(b['kind'],b['offset']),'Unpaired witness')
        detail.append([a['kind'],a['offset'],pair(f"{x['server_qpc']/10:.1f}" for x in (a,b)),
                       pair(str(x['server_cycles']) for x in (a,b)),pair(f"{x['step']:.1f}" for x in (a,b))])
    changed = []
    for key in (*CASES,'cleanup'):
        count = changes[key]['count']
        i,old,new = changes[key]['first']
        changed.append([key,count,i,*[pair(str(s[j]) for s in (old,new)) for j in (1,3,4,5)]])
    return dict(setup=table('Two setups|Attach ms|Attach Mcycles|Rig ms|Rig Mcycles|Admission ms|Release ms|Objects|Nodes|Net MiB|Peak private MiB',setup),
                focus=table('Six observations|Window µs|Main cycles|Switches|Pool Mcycles|Through physics µs|Handoff µs|Worst step µs|Over 3 ms',focus),
                detail=table('Block|Offset|Window µs A / B|Main cycles A / B|Whole step µs A / B',detail),
                changes=table('Block|Ticks with changed counts|First tick|Contacts A / B|Guard decisions A / B|Rays A / B|Sweeps A / B',changed))


def verify_document(content,sections):
    for name,value in sections.items():
        start,end = '<!-- rig:'+name+' -->','<!-- /rig:'+name+' -->'
        require(content.count(start)==content.count(end)==1 and
                content.split(start)[1].split(end)[0]=='\n'+value+'\n','Stale '+name+' table')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--check',action='store_true',help='check the implementation plan against local receipts')
    parser.add_argument('--json',action='store_true',help='include per-process counters as well as failed checks')
    args = parser.parse_args()
    historical,runs,early,changes = evidence()
    rows = [summarize(r) for r in runs]
    sections = tables(rows,changes)
    limits = thresholds(rows)
    diff = savings(*rows[-2:],limits)
    interval = handoff_difference(*(r['focus'] for r in rows[-2:]))
    if args.check:
        verify_document(DOC.read_text(encoding='utf-8'),sections)
    if args.json:
        print(json.dumps(dict(historical=historical,rows=rows,changes=changes,limits=limits,
                              experimental_difference=diff,handoff_saving_qpc=interval,
                              outcomes=[parity(r,runs[0]) for r in runs],
                              excluded_early=parity(early[1],early[0]),
                              qualified=False,attempts_used=1),indent=2))
    elif not args.check:
        print('\n\n'.join(sections.values()))
    else:
        print('Verified tick 2360, six replays, the two control failures and stopped first pair.',
              'No timing credit. M2 remains at 1/2.')
    return 0


if __name__=='__main__':
    sys.exit(main())
