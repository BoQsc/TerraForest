# SPDX-License-Identifier: 0BSD
"""Read recorded stock R4 comparisons offline. A valid rejection is still a rejection."""
from collections import Counter
import argparse
import base64
from compression import zstd
import json
import math
from pathlib import Path
import statistics
import struct

import analyze_resident_ankle as audit
import check_fallen_rig as design
import run_fallen_rig as trials
import run_joint_piles as piles
from run_resident_contact_cases import payload, receipt, require

PRIOR = {
    'pile': ['20261220T094952057880Z', '20261220T095007338116Z'],
    'ground_pile': ['20261220T095033974904Z', '20261220T095053841369Z'],
}
STAMPS = {
    'pile': [
        '20261220T095415679734Z',
        '20261220T095513850053Z',
        '20261220T095532202125Z',
    ],
    'ground_pile': [
        '20261220T095554055000Z',
        '20261220T095615500834Z',
        '20261220T095640427040Z',
        '20261220T095701095906Z',
    ],
    'grip': [
        '20261220T100025254757Z',
        '20261220T100133938773Z',
        '20261220T100148659412Z',
        '20261220T100202371724Z',
    ],
    'views': [
        '20261220T100232587045Z',
        '20261220T100335505815Z',
    ],
    'cost': [
        '20261220T100714591772Z',
        '20261220T100741865419Z',
        '20261220T100750354890Z',
        '20261220T100758905344Z',
        '20261220T100807970112Z',
        '20261220T100905290143Z',
    ],
    'obstruction': [
        '20261220T101110848753Z',
        '20261220T101211752193Z',
        '20261220T101304682128Z',
        '20261220T101318210882Z',
    ],
}
LABELS = ['_'.join(g) for g in design.GROUPS]


def check_pair(old, new):
    """Match the unchanged payload and every paired input point, including order."""
    require(len(old)==len(new)==15, 'Missing member')
    maps = {}
    for a,b in zip(old,new,strict=True):
        require(a[:4]==b[:4], 'Different body, pose or joint')
        if a[0] not in audit.rig.GRIP:
            require(a==b, 'Changed non-hand shape')
            continue
        require(b[5]==LABELS and len(b[4])==10, 'Wrong proposed slots')
        maps[a[1]] = design.order(a[5])
        streams = dict(zip(a[5],a[4],strict=True))
        for group,shape in zip(design.GROUPS,b[4],strict=True):
            original = [streams[key] for key in group]
            audit.rig.shape_fields(shape)
            require(all(s[:2]==shape[:2] and s[3]==shape[3] for s in original)
                    and b''.join(audit.rig.raw(s[2]) for s in original)==audit.rig.raw(shape[2]),
                    'Changed hand geometry beyond the definition')
    require(len(maps)==2,'Missing a hand')
    return maps


def witnesses(raw):
    for line in raw.splitlines():
        if line.startswith('FALLEN_LIMIT '):
            witness=json.loads(line.split(' ',1)[1])
            gaps=audit.safety.anchors(witness)
            yield witness['room'],witness['tick'],{name:x[2]*1000 for name,x in gaps.items()}


def checked_stops(stamp, stops):
    """The observer reports the first offending member. Retain simultaneous gaps too."""
    peaks=[]
    for (room,tick,distances),failure in zip(witnesses(piles.console(stamp)),stops,strict=True):
        name=failure[-1][2]
        require([room,tick]==failure[:2] and failure[-1][0]=='joint' and distances[name]>=80
                and abs(distances[name]-failure[-1][3]*1000)<.001, 'Unconfirmed joint violation')
        peaks.append(max((value,key) for key,value in distances.items()))
    return peaks


def packet_keys(row, at, slot, groups):
    for bone,peer,own,other,fields in audit.manifold(*audit.packet(row,at)):
        if bone in groups[slot]:
            own = groups[slot][bone][own]
        if peer>=0 and peer%128 in groups[peer//128]:
            other = groups[peer//128][peer%128][other]
        yield (bone,peer,own,other,tuple(fields))


def transfer_delta(a,b):
    # Frame, ticket, generation, 2 + 15*10 vectors and joint/material rows.
    require(len(a)==len(b),'Different transfer lengths')
    header=struct.pack('<II',36,152)
    end=0
    diff=[]
    for i in range(8):
        start=a.index(header,end)+8
        require(a[end:start]==b[end:start], 'Changed admission or material rows')
        end=start+152*12
        for j in range(152):
            at=start+12*j
            if a[at:at+12]==b[at:at+12]:
                continue
            member,field=divmod(j-2,10)
            require(member in design.HANDS and field==4,'Changed transfer outside a server hand origin')
            x,y=[struct.unpack_from('<3f',raw,at) for raw in (a,b)]
            diff.append([i,audit.NAMES[member],math.dist(x,y)*1000])
    require(a[end:]==b[end:], 'Changed final material rows')
    return diff


def pile_delta(a,b):
    maps = {}
    identical = {i:{} for i in range(8)}
    first = {}
    first_step = {}
    for left,right in zip(audit.rows(a),audit.rows(b)):
        r,t,k,u = audit.safety.key(left)
        s,step,label,v = audit.safety.key(right)
        require((r,t,k)==(s,step,label),'Mismatched control rows')
        if t and len(maps)==8:
            break
        if k.startswith('geometry/'):
            # The first member of this array is the complete typed Transform3D array.
            end,death = audit.value(left,u+8)
            limit,other = audit.value(right,v+8)
            require(len(death)==len(other)==59 and left[u:end]==right[v:limit], 'Different death pose')
            _,old = audit.value(left,end)
            _,new = audit.value(right,limit)
            maps[int(k[9:])] = check_pair(old,new)
        elif k=='dormant':
            require(left==right,'Changed registration')
        elif k=='transfer':
            first['server_hands']=transfer_delta(left,right)
    require(set(maps)==set(range(8)), 'Missing a transfer')
    shared = 0
    counts=[0,0]
    for left,right in zip(audit.rows(a),audit.rows(b)):
        r,t,k,u = audit.safety.key(left)
        s,step,label,v = audit.safety.key(right)
        require((r,t,k)==(s,step,label),'Unmatched prefix')
        if not k.startswith('solve/'):
            continue
        slot=int(k[6:])
        shared += 1
        if 'pose' not in first:
            before, after = audit.poses(left,u),audit.poses(right,v)
            index=next((i for i in range(90) if before[i]!=after[i]),None)
            if index is not None:
                first['pose']=[t,slot,audit.NAMES[index//6],
                               ('position','basis x','basis y','basis z','linear','angular')[index%6]]
        if 'contacts' not in first:
            x=Counter(packet_keys(left,u,slot,maps))
            y=Counter(packet_keys(right,v,slot,identical))
            if x!=y:
                first['contacts']=[t,slot,sum(x.values()),sum(y.values())]
        for j,(row,pos) in enumerate(((left,u),(right,v))):
            counts[j]+=len(audit.packet(row,pos)[1])
        if t==0:
            first_step[slot]=left[u+32:u+32+90*12]==right[v+32:v+32+90*12]
    return dict(first=first,actors=shared,contacts=counts,initial_equal=sum(first_step.values()))


def data(stamp):
    raw=piles.console(stamp)
    line=next(l[12:] for l in raw.splitlines() if l.startswith('FALLEN_DATA '))
    return json.loads(zstd.decompress(base64.b64decode(line,validate=True)))


def clocks(stamp):
    raw=piles.console(stamp)
    run,_=receipt(stamp)
    if run['fallen_check']=='cost':
        labels=data(stamp)['marks']
        expected=[]
        for record in data(stamp)['rows']:
            stop=record['stop']
            n=stop[1] if stop else 16
            require(len(record['poses'])==(n if stop else 17),'Wrong downstream observation count')
            expected+=['admit','death']+['downstream']*n+([] if stop else ['release'])
        require(labels==expected,'Incomplete burst timings')
        n=len(labels)
    else:
        n=piles.observations(payload(raw,'PHYSICAL_RESULT '))
    hz,mem,pk,rows=audit.safety.clocks(raw,n)
    require(all(b[0]==a[0]+1 for a,b in zip(rows,rows[1:]) if run['fallen_check']!='cost'),
            'Non-contiguous pile frames')
    return hz,mem,pk,rows


def time_row(stamp,records,mem,pk,hz,kind):
    """Report CPU over these intervals without double counting nested work."""
    m=audit.metrics(records,hz)
    return [stamp[9:15],kind,m['n'],f"{m['total']:.3f}",f"{m['p99']:.3f}",m['over'],
            f"{m['mcy']+m['pool_mcy']:.2f}",f"{m['cpu']+m['pool_cpu']:.2f}",
            m['net'],m['objects'],f"{pk/2**20:.2f}",f"{mem[1]/2**20:.2f}"]


def wall_table(rows):
    return design.table(['UTC','Window','Steps','Total ms','p99 ms','>3 ms','M cycles','CPU ms',
                         'Net B','Net objects','Engine MiB','Process MiB'],rows)


def pile_tables():
    from itertools import zip_longest
    time_rows=[]
    rows=[]
    for case,prior in PRIOR.items():
        base=prior[0]
        ids=STAMPS[case]
        require(all(a==b for a,b in zip_longest(audit.rows(base),audit.rows(ids[0]))),
                'Control changed since adding the opt-in path')
        delta=pile_delta(ids[0],ids[2])
        require(delta['initial_equal']==0 and delta['first']['pose']==[0,0,'Hips','basis x']
                and delta['first']['contacts']==[0,1,50,42], 'Changed first divergence')
        print(case,'common actor solves and first differences',delta)
        for stamp in ids:
            log=piles.console(stamp)
            report=payload(log,'PHYSICAL_RESULT ')
            c=payload(log,'FALLEN_BUILD ')
            pieces=receipt(stamp)[0]['fallen_pieces']
            require(c['shapes']==c['allocated']==8*pieces and c['queries']==c['shapes']+15
                    and c['hand_nodes']==8*(pieces-13) and c['points']==65528
                    and c['prepared']==8 and not c['fallback'] and not c['rejected'], 'Wrong physical work')
            hz,mem,pk,clock=clocks(stamp)
            rows.append([stamp[9:15],pieces,report['steps'],f"{report['contacts']:,}",c['allocated'],
                         c['hand_nodes'],c['queries'],*[f"{c[key]/1000:.3f}" for key in
                            ('build_us','install_us','builder_us')]])
            time_rows.append(time_row(stamp,clock[:1],mem,pk,hz,'Opening'))
            n=53 if case=='pile' else 1082
            time_rows.append(time_row(stamp,clock[1:n],mem,pk,hz,'Shared'))
            if len(clock)>n:
                time_rows.append(time_row(stamp,clock[n:],mem,pk,hz,'To stop'))
    yield design.table(['UTC','Rig','Complete','Reports','Hulls','Hand nodes','Queries',
                        'Cook ms','Install ms','Builder ms'],rows)
    yield wall_table(time_rows)


def contact_summary(record,i,n):
    frames=[row[i] for row in record['frames'][:n]]
    on=[k for k,row in enumerate(frames) if row[0]]
    first_off=next((k for k,row in enumerate(frames) if not row[0]),None)
    return [first_off,on[-1] if on else '–',sum(len(row[0]) for row in frames),
            f'{sum(row[1] for row in frames):.3f}']


def grip_tables():
    original,repeat,trial,repeat_trial=[data(s) for s in STAMPS['grip']]
    require(original==repeat and trial==repeat_trial,'Grip repeat mismatch')
    rows=[]
    for candidate,stamp in zip([original,trial],STAMPS['views'],strict=True):
        require(candidate['rows'][0]==data(stamp)['rows'][0], 'Camera changed grip')
    for candidate,stamp in zip([original,repeat,trial,repeat_trial],STAMPS['grip'],strict=True):
        faults=[row['stop'] for row in candidate['rows'] if row['stop']]
        require(candidate['notes']==faults and not candidate['failure'], 'Unaccounted grip observation')
        maxima=checked_stops(stamp,faults)
        if candidate['rig']==45:
            require(maxima[0][1]=='Physical_LeftFoot' and round(maxima[0][0],3)==149.072,
                    'Changed peak at reference release')
    require(len(original['rows'])==4, 'Incomplete rung cases')
    for i,(before,after) in enumerate(zip(original['rows'],trial['rows'],strict=True)):
        require(before['case']==after['case'] and before['source']==after['source']
                and before['thin'][0]==after['thin'][0] and before['thin'][1]==[[],[]]
                and after['thin'][1]==[['Ring3_Pinky3'],[]] and before['geometry'][:2]==after['geometry'][:2],
                'Changed release input or obstruction')
        n=min(len(before['frames']),len(after['frames']))
        for pieces,record in [(45,before),(33,after)]:
            due=.88+(0,-1,1,0)[i]/60
            require(record['previous']<due<=record['time'] and record['geometry'][2]==pieces
                    and len(record['frames'])==(record['stop'][1]+1 if record['stop'] else 121), 'Unmatched grip')
            if i==3:
                require(not record['initial'] and not any(hand[0] for frame in record['frames'] for hand in frame),
                        'Clear control touched a rung')
            else:
                require({(hit[0],hit[2]) for hit in record['initial']}=={('LeftHand',6),('RightHand',7)}
                        and all(hand[0] for hand in record['frames'][0]), 'Rung not engaged')
            stop=record['stop']
            status=f"{stop[1]} / {stop[-1][2][9:]} / {stop[-1][3]*1000:.3f}" if stop else '121 complete'
            rows.append([record['case'],pieces,n,*contact_summary(record,0,n),*contact_summary(record,1,n),status])
    yield design.table(['Release','Rig','Common steps','L off','L last','L pts','L N·s','R off',
                        'R last','R pts','R N·s','First stop / member / mm'],rows)


def cost_tables():
    tests=STAMPS['cost']
    results=[data(s) for s in tests]
    require([d['rig'] for d in results]==trials.schedule('cost'), 'Different comparison order')
    initial=results[0]['rows']
    by_rig={}
    common=[min(len(r['poses'])-1 for r in repetitions) for repetitions in
            zip(*(d['rows'] for d in results),strict=True)]
    require(common==[16,16,8,16], 'Changed downstream windows')
    for stamp,d in zip(tests,results,strict=True):
        stops=[r['stop'] for r in d['rows'] if r['stop']]
        require(d['notes']==stops and len(stops)==int(d['rig']==45), 'Unexplained burst outcome')
        checked_stops(stamp,stops)
        signature=[(r['poses'],r['stop'],r['geometry']) for r in d['rows']]
        require(by_rig.setdefault(d['rig'],signature)==signature,'Burst physics did not repeat')
        require(len(d['rows'])==4 and not d['failure'],'Incomplete cold/warm series')
        for ref,row in zip(initial,d['rows'],strict=True):
            c=row['construction']
            n=d['rig']*2
            require(len(row['geometry'])==2, 'Incomplete geometry')
            require(row['inputs']==ref['inputs'] and all(a[:2]==b[:2] and b[2]==d['rig']
                    for a,b in zip(ref['geometry'],row['geometry'],strict=True))
                    and [p['bodies'] for p in row['profiles']]==[15,15] and c['fitted_bodies']==30
                    and c['points']==ref['construction']['points']==16338 and c['shapes']==c['allocated']==n
                    and c['prepared']==2 and c['queries']==n+15 and c['hand_nodes']==n-26
                    and not any(c[k] for k in ('full','fallback','outstanding','rejected','rejected_threads')),
                    'Ineligible shape work')
    counts=[]
    for rig,records in by_rig.items():
        matched=[entry for (poses,_,_),limit in zip(records,common,strict=True) for entry in poses[:limit+1]]
        counts.append([rig,len(matched),sum(x[1] for x in matched),matched[0][1]])
    require(counts==[[45,60,2993,52],[33,60,2895,44]] and
            all(a[0][0][0]!=b[0][0][0] for a,b in zip(by_rig[45],by_rig[33],strict=True)),
            'Changed paired-death contacts')
    rows=[]
    totals=[]
    comparison={45:[],33:[]}
    for stamp,d in zip(tests,results,strict=True):
        hz,mem,pk,frames=clocks(stamp)
        labels=d['marks']
        deaths=[frame for label,frame in zip(labels,frames,strict=True) if label=='death']
        require(len(deaths)==4 and labels.count('admit')==4,'Lost first use')
        if stamp not in tests[:2]:
            for i,death in enumerate(deaths):
                build=d['rows'][i]['construction']
                comparison[d['rig']].append((build['build_us']/1000,build['install_us']/1000,
                                              build['builder_us']/1000,death[1]*1000/hz,
                                              (death[2]+death[5])/1e6,death[7]))
        require(all(frame[1]*1000/hz>3 for frame in deaths), 'Changed death budget result')
        for name,indices in [('First',[0]),('Warm',[1,2,3])]:
            measures=[deaths[i] for i in indices]
            builds=[d['rows'][i]['construction'] for i in indices]
            m=audit.metrics(measures,hz)
            n=len(measures)
            rows.append([stamp[9:15],d['rig'],name,
                         *[f"{sum(b[k] for b in builds)/n/1000:.3f}" for k in
                           ('build_us','points_us','install_us','builder_us')],
                         f"{sum(p['activation_us'] for i in indices for p in d['rows'][i]['profiles'])/n/1000:.3f}",
                         f"{m['total']/n:.3f}",f"{m['peak']:.3f}",f"{(m['mcy']+m['pool_mcy'])/n:.2f}",
                         f"{(m['cpu']+m['pool_cpu'])/n:.2f}",round(m['net']/n),round(m['objects']/n)])
        windows={'admit':[],'shared':[],'tail':[],'release':[],'extra release':[]}
        rep=-1
        for label,frame in zip(labels,frames,strict=True):
            if label=='admit':
                rep+=1
                step=0
            elif label=='death':
                continue
            elif label=='downstream':
                step+=1
                label='shared' if step<=common[rep] else 'tail'
            elif label=='release' and initial[rep]['stop']:
                label='extra release'
            windows[label].append(frame)
        require(len(windows['shared'])==sum(common) and len(windows['release'])==3,'Bad matched window')
        for label,f in windows.items():
            if f:
                totals.append(time_row(stamp,f,mem,pk,hz,label))
    summary=[]
    for rig,records in comparison.items():
        require(len(records)==8,'Missing matched pair')
        fields=list(zip(*records,strict=True))
        summary.append([rig,*[f'{statistics.mean(col):.3f}' for col in fields[:-1]],round(statistics.mean(fields[-1])),
                        f'{min(fields[3]):.3f}–{max(fields[3]):.3f}'])
    yield design.table(['Rig','Cook ms','Install ms','Builder ms','Death ms','M cycles','Net B','Death range ms'],summary)
    yield design.table(['UTC','Rig','Start','Cook','Set','Install','Builder','Activate','Death mean','Death max','M cycles',
                        'CPU ms','Net B','Net objects'],rows)
    yield wall_table(totals)


def obstruction_tables():
    ids=STAMPS['obstruction']
    control,repeat,trial,repeat_trial=[data(s) for s in ids]
    require(control==repeat and trial==repeat_trial, 'Obstruction repeat mismatch')
    rows=[]
    for stamp,d in zip(ids,[control,repeat,trial,repeat_trial],strict=True):
        rig=d['rig']
        transfer,*other=d['rows']
        ref=control['rows'][0]
        require(not d['failure'] and transfer['case']=='transfer' and transfer['geometry'][:2]==ref['geometry'][:2]
                and transfer['geometry'][2]==rig and transfer['thin'][0]==ref['thin'][0]
                and transfer['thin'][1]==([[],[]] if rig==45 else [['Ring3_Pinky3'],[]]), 'Probe mismatch')
        for action,(phase,opening) in zip(other[:4],[('fall',True),('fall',False),('rest',True),('rest',False)],
                                           strict=True):
            require(action['case']==phase and action['opening']==opening and action['at']==.4
                    and all(action[key] for key in ('blocked','clear','paused','resumed'))
                    and action['reason']=='An actor or vehicle blocks the door swing','Lost hinge obstruction')
        first,second,stop,cut=other[4:]
        require(cut['case']=='detached' and cut['trunk']+cut['hand']==rig and cut['mass']==.75
                and cut['hand']==len(cut['groups'])==(10 if rig==33 else 16)
                and (cut['groups']==LABELS if rig==33 else len(design.order(cut['groups']))==16),
                'Unexpected detached hand')
        require(stop['case']=='stop' and stop['direction']=='(-1.0, 0.0, 0.0)' and len(d['notes'])==2
                and d['notes'][0]=='walk '+first['direction'] and d['notes'][1][:2]==['obstruction',stop['tick']],
                'Unknown walk result')
        peak,name=checked_stops(stamp,d['notes'][1:])[0]
        require(abs(stop['peaks'][3]*1000-peak)<.001, 'Unmatched walk stop')
        for index,(record,direction) in enumerate([(first,'(1.0, 0.0, 0.0)'),(second,'(0.0, 0.0, 1.0)')]):
            require(record['case']=='walk' and record['direction']==direction and record['contacts']>0
                    and record['error']<.2 and record['max_y']>.1 and record['quiet']
                    and (record['speed']>=3)==(index==0) and 0<record['ticks']<=240
                    and control['rows'][5+index]['path']!=trial['rows'][5+index]['path'], 'Walk path mismatch')
            if stamp in ids[::2]:
                rows.append([rig,('+X','+Z')[index],record['ticks'],record['contacts'],
                             f"{record['max_y']*1000:.1f}",f"{record['error']*1000:.1f}",
                             f"{record['speed']:.4f}",'yes','speed' if index==0 else 'complete'])
        if stamp in ids[::2]:
            rows.append([rig,'−X','–','–','–','–','–','–',f"{stop['tick']} / {name[9:]} / {peak:.3f} mm"])
    yield design.table(['Rig','Walk','Move ticks','Slides','Rise mm','Miss mm','Torso m/s','Quiet','Result'],rows)



def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--check',action='store_true',help='Revalidate all receipts and compare the published tables')
    args=parser.parse_args()
    if args.check:
        for case,stamps in PRIOR.items():
            piles.batch(case,False,stamps)
        for case,stamps in STAMPS.items():
            trials.series(case,stamps)
    path=Path(__file__).resolve().parents[1]/'docs'/'RUNTIME_M2_FALLEN_TRIAL.md'
    report=path.read_text(encoding='utf-8') if args.check else ''
    count=0
    for generate in (pile_tables,grip_tables,obstruction_tables,cost_tables):
        for table in generate():
            if args.check:
                require(report.count(table)==1, 'Stale '+generate.__name__+' table')
            else:
                print(table)
            count+=1
    print(count,'evidence tables verified. Rig rejected. No scored attempt.')


if __name__=='__main__':
    main()
