# SPDX-License-Identifier: 0BSD
"""Read the unscored pile recordings in place. Never launch Godot."""
import argparse
from collections import Counter
import json
import math
import struct
import sys
from itertools import zip_longest

import run_joint_piles as trial
from check_resident_physics import check_members
from run_joint_piles import audit, console, require, receipt, payload


def schedule(stamp, stop=None):
    text=console(stamp)
    report=payload(text,'PHYSICAL_RESULT ')
    hz,mem,peak,data=audit.safety.clocks(text,trial.observations(report))
    require(data and (stop is None or 0<stop<=len(data)), 'Incomplete measurement window')
    limited=data[:stop]
    result=dict(window=audit.metrics(limited,hz),total=audit.metrics(data,hz),
                process_peak=mem[1],engine_peak=peak,contacts=report['contacts'],
                permutations=report['permutations'])
    for k,i,j in (('opening',0,1),('settle',1,722),('push',722,962),('withdraw',962,1082)):
        if len(data)>i:
            result[k]=audit.metrics(data[i:j],hz)
    if len(data)>=722:
        result['closing']=audit.metrics(data[692:722],hz)
    if len(data)>1:
        result['after_opening']=audit.metrics(data[1:],hz)
    return result


def clouds(raw,pos):
    end,(death,features)=audit.value(raw,pos)
    require(end==len(raw) and len(death)==59 and len(features)==15,'Incomplete transfer')
    result=[]
    for i,member in enumerate(features):
        require(member[0]=='Physical_'+audit.NAMES[i] and member[1]==audit.BONES[i]
                and len(member[4])==(16 if member[0].endswith('Hand') else 1),'Unexpected body')
        points=[]
        for transform,margin,vertices,disabled in member[4]:
            require(not disabled and math.isfinite(margin) and margin>0,'Missing collision geometry')
            local=audit.rig.vectors(transform,4)
            points.extend(audit.project(local,p) for p in audit.rig.vectors(vertices))
        result.append((max(math.hypot(*p) for p in points),points))
    return result


def depth(cloud,pose,top):
    """Distance below a flat upper face. Skip only a provably clear bounding sphere."""
    radius,vertices=cloud
    (x,y,z),a,b,c=pose
    # Both original pile rooms have a 100 m square floor. The sphere
    # bound also guards against counting points off the edge as buried.
    require(abs(x)+radius*2<50 and abs(z)+radius*2<50 and
            max(abs(math.hypot(a[i],b[i],c[i])-1.) for i in range(3))<1e-4, 'Invalid floor domain')
    if y-top>radius*1.001:
        return 0.
    u,v,w=a[1],b[1],c[1]
    return max(0.,top-y-min(u*i+v*j+w*k for i,j,k in vertices))*1000


def first_difference(a,b):
    for i,(before,after) in enumerate(zip_longest(audit.rows(a),audit.rows(b))):
        if before==after:
            continue
        if before is None or after is None:
            return [i,'length']
        named=audit.safety.key(before)
        other=audit.safety.key(after)
        return [i,list(named[:3]),list(other[:3]),next((n for n,(x,y) in
                 enumerate(zip(before,after)) if x!=y),min(len(before),len(after)))]
    return None


def transfer_masses(raw,pos):
    """Read actual transferred masses and reciprocal joint exclusions."""
    require(struct.unpack_from('<II',raw,pos)==(28,8),'Wrong pile transfer count')
    pos+=8
    groups=[]
    for _ in range(8):
        require(struct.unpack_from('<II',raw,pos)==(28,5),'Wrong transfer type')
        pos+=8
        for _ in range(3):
            pos,item=audit.value(raw,pos)
            require(type(item) is int and item>0,'Invalid transfer identity')
        require(struct.unpack_from('<II',raw,pos)==(36,152),'Wrong transfer poses')
        pos,rows=audit.value(raw,pos+8+152*12)
        check_members(rows)
        groups.append(tuple(r[3] for r in rows))
    require(pos==len(raw) and len(set(groups))==1,'Incomplete or mixed transfer')
    return groups[0]


def lift_bound(states,links,masses,part):
    """Maximum upward movement with fixed rotations and mass center, using the full 80 mm."""
    # First close all gaps with root fixed. After exact closure, all
    # vertical changes differ by at most 80 mm per edge. Sum the path
    # bounds relative to the selected body using the measured masses.
    n=len(masses)
    close=[0.]*n
    graph=[[] for _ in masses]
    require(n==15 and len(links)==n-1 and all(m>0 for m in masses),'Incomplete mass data')
    for member,(a,b,x,y,name) in enumerate(links,1):
        parent=b//6
        require(a==member*6 and b==parent*6 and 0<=parent<member and
                name==audit.NAMES[member],'Unexpected tree')
        child_y=audit.project(states[a:a+4],x)[1]
        parent_y=audit.project(states[b:b+4],y)[1]
        close[member]=close[parent]+parent_y-child_y
        graph[parent].append(member)
        graph[member].append(parent)
    path={part:0}
    queue=[part]
    for v in queue:
        for u in graph[v]:
            if u not in path:
                path[u]=path[v]+1
                queue.append(u)
    def average(values):
        return math.fsum(m*values[i] for i,m in enumerate(masses))/math.fsum(masses)
    exact=(close[part]-average(close))*1000
    return dict(zero_gap_mm=exact,edges=average(path),limit_mm=exact+80*average(path))


def motion_bound(before,after,radius=1.):
    """Lower bound on the translation of any fixed point within the local radius."""
    # Project onto a direction close to the axis of relative rotation.
    # Subtract the largest possible contribution from the unknown offset.
    d,x,y,z=([q-p for p,q in zip(a,b)] for a,b in zip(before[:4],after[:4]))
    axes=(x,y,z)
    norms=lambda v: math.hypot(*v)
    n=max((audit.cross(x,y),audit.cross(y,z),audit.cross(z,x)),key=norms)
    if not any(n):
        n=d
    if not any(n):
        return 0.
    return max(0.,(abs(audit.dot(n,d))-radius*norms([audit.dot(n,v) for v in axes]))/norms(n))


def closing_motion(poses):
    """Inspect the last half-second of the settle phase, if it completed."""
    if not poses:
        return None
    require(len(poses)==120 and all(len(v)==30 for v in poses.values()),'Partial closing interval')
    distances=[]
    for (actor,member),samples in poses.items():
        best=max((motion_bound(a,b)*1000,t,u) for t,a in samples.items()
                 for u,b in samples.items() if u>t)
        distances.append([*best,actor,member])
    return dict(bound=max(distances),over_diameter=sum(v[0]>30. for v in distances))


def wake_boundary(t,actor,flags,packet,peers):
    names=lambda bone: audit.NAMES[audit.BONES.index(bone)]
    awake=[audit.NAMES[k] for k,asleep in enumerate(flags) if not asleep]
    external=Counter((names(b),p//128,names(p%128))
                     for b,p,_,_,_ in audit.manifold(packet,peers) if p>=0 and p//128!=actor)
    return dict(tick=t,actor=actor,awake=awake,hits=[[*k,n] for k,n in sorted(external.items())])


def geometry(stamp,series=None):
    text=console(stamp)
    report=payload(text,'PHYSICAL_RESULT ')
    room=report['suite']
    require(room in trial.ROOMS,'Expected a cold pile')
    bodies={}
    links={}
    masses=None
    prev={}
    sleeping={}
    boundary=[]
    closing={}
    cross=Counter()
    counts=Counter()
    contact_frames=set()
    phases={}
    max_packet=0
    solve_ticks=Counter()
    def sample(actor,t,states,packet,peers,flags=None,failed=False):
        nonlocal max_packet
        require(0<=actor<8 and solve_ticks[actor]==t and len(states)==90,'Wrong actor sequence')
        solve_ticks[actor]+=1
        phase='settle' if t<722 else 'push' if t<962 else 'withdraw'
        details=phases.setdefault(phase,dict(joints=0,depth=[0],joint=[0],sleep=[],contacts=0,
                                             below=0,by_body={},foot=[0],samples=0,interface=[0]))
        if flags is not None:
            require(all(v in (0,1) for v in flags),'Invalid sleep state')
            if t<722 and sleeping.get(actor)==15 and 0<sum(flags)<15:
                boundary.append(wake_boundary(t,actor,flags,packet,peers))
            sleeping[actor]=sum(flags)
            if actor==0:
                details['sleep'].append(0)
            details['sleep'][-1]+=sum(flags)
        max_packet=max(max_packet,len(peers))
        if not failed:
            details['contacts']+=len(peers)
        if any(peer>=0 and peer//128!=actor for peer in peers):
            for bone,peer,shape,opp,values in audit.manifold(packet,peers):
                if peer<0 or peer//128==actor:
                    continue
                here,normal,there=values[:3]
                # The two original Jolt world points are reported when the
                # contact is formed. This is not a post-solve distance query.
                length=math.hypot(*normal)
                require(.999<length<1.001,'Invalid loaded normal')
                projected=1000*sum((v-u)*n for u,v,n in zip(here,there,normal))/length
                details['interface']=max(details['interface'],[projected,t,actor,bone,shape,
                                                              peer//128,peer%128,opp])
        for peer,number in Counter(peers).items():
            if peer==-1:
                group='floor'
            else:
                target,bone=divmod(peer,128)
                require(0<=target<8 and bone in audit.BONES,'Wrong contact owner')
                if target==actor:
                    group='self'
                else:
                    group='actor'
                    contact_frames.add(t)
                    cross[tuple(sorted((actor,target)))]+=number
            counts[group]+=number
        top=0. if t<962 else -.12
        for i,name in enumerate(audit.NAMES):
            pose=tuple(states[i*6:i*6+4])
            if 692<=t<722 and report['steps']>=722:
                require(bodies[actor][i][0]<1.,'Member outside diagnostic radius')
                closing.setdefault((actor,name),{})[t]=pose
            key=actor,i
            record=prev.get(key)
            if record and record[:2]==(pose,top):
                intrusion=record[2]
            else:
                intrusion=depth(bodies[actor][i],pose,top)
                prev[key]=(pose,top,intrusion)
            details['samples']+=1
            if intrusion>0:
                details['below']+=1
                details['by_body'][name]=max(details['by_body'].get(name,0),intrusion)
                if intrusion>details['depth'][0]:
                    details['depth']=[intrusion,t,actor,name]
                    # Check the extremal step separately from the vertical shortcut.
                    heights=[1000*(audit.project(pose,v)[1]-top) for v in bodies[actor][i][1]]
                    require(abs(min(heights)+intrusion)<1e-6,'Different projected minimum')
                    details['peak_floor']=dict(highest_mm=max(heights),points=len(heights),
                        lift=lift_bound(states,links[actor],masses,i),
                        floor_contacts=sum(b==audit.BONES[i] and p==-1
                            for b,p,_,_,_ in audit.manifold(packet,peers)),
                        origin_mm=(pose[0][1]-top)*1000,vertical_mps=states[6*i+4][1])
                if name.endswith('Foot'):
                    details['foot']=max(details['foot'],[intrusion,t,actor,name])
        for a,b,x,y,name in links[actor]:
            gap=math.dist(audit.project(states[a:a+4],x),audit.project(states[b:b+4],y))
            require(math.isfinite(gap) and (failed or gap<.08),'Unsafe prior pose')
            details['joints']+=1
            details['joint']=max(details['joint'],[gap*1000,t,actor,name])
            if series is not None:
                require(len(series)>=t,'Lost chronology')
                if len(series)==t:
                    series.append([0.,t,-1,'',0])
                series[t][4]+=1
                if series[t][0]<gap*1000:
                    series[t][:4]=[gap*1000,t,actor,name]
    for raw in audit.rows(stamp):
        case,t,label,p=audit.safety.key(raw)
        require(room==case,'Unexpected room')
        if label.startswith('geometry/'):
            i=int(label.split('/')[1])
            require(i not in bodies and t==0,'Repeated admission')
            bodies[i]=clouds(raw,p)
            links[i]=audit.links(raw,p)
        elif label=='transfer':
            require(t==0 and masses is None,'Repeated handoff')
            masses=transfer_masses(raw,p)
        elif label.startswith('solve/'):
            require(masses is not None,'Missing handoff')
            i=int(label.split('/')[1])
            require(struct.unpack_from('<i',raw,p+12)[0]==5+t, 'Displaced solve')
            flag=struct.unpack_from('<15i',raw,p+32+90*12+8)
            packet,peers=audit.packet(raw,p)
            sample(i,t,audit.poses(raw,p),packet,peers,flag)
    require(sum(v['contacts'] for v in phases.values())==report['contacts'] and max_packet<960,
            'Lost contact occurrence')
    if trial.settle_rejection(report):
        trial.verify_settle_rejection(report,text,room)
        require(solve_ticks==dict.fromkeys(range(8),722) and
                phases['settle']['sleep'][-1]==report['failure'][4][1] and
                phases['settle']['joints']==80864,'Incomplete rejected settle')
    elif report['failure'] and not trial.withdrawal_rejection(report):
        w=trial.failure_witness(report,text,room)
        poses=[]
        for m in w['members']:
            poses.extend(audit.rig.vectors(m[-1],20)[14:])
        sample(w['id'],w['tick'],poses,audit.rig.raw(w['contacts']),w['peers'],failed=True)
    else:
        require(solve_ticks==dict.fromkeys(range(8),1082) and phases['settle']['sleep'][-1]==120
                and sum(v['joints'] for v in phases.values())==121184, 'Incomplete solve')
    for values in phases.values():
        trace=values.pop('sleep')
        values['first_full_sleep']=next((i for i,n in enumerate(trace) if n==120),None)
        values['final_sleep_length']=next((i for i,n in enumerate(reversed(trace)) if n!=120),len(trace))
        values['sleep_samples']=sum(trace)
        values['last_sleep_count']=trace[-1] if trace else None
    if series is not None:
        require(len(series)==trial.observations(report) and
                all(s[4]==112 and s[0]<80 for s in series[:report['steps']]) and
                (len(series)==report['steps'] or series[-1][0]>=80 or
                 report['failure'][4][1][0]=='motion'), 'Missing or unsafe step')
    drops=[json.loads(line.split(' ',1)[1])[2] for line in text.splitlines() if line.startswith('PHYSICAL_DROP ')]
    return dict(room=room,stopped=report['failure'],peak_packet=max_packet,
                partial_wake=boundary,closing=closing_motion(closing),
                phases=phases,contacts=dict(counts),cross_pairs=len(cross),loaded_steps=len(contact_frames),
                first_cross=min(contact_frames,default=None),drop_mm=[v*1000 for v in drops])


def verify_pair(room,steam,private,protocol='tl1'):
    require(set(steam).isdisjoint(private),'Duplicate runs')
    trial.batch(room,False,steam)
    passed=trial.batch(room,True,private,protocol)
    user=receipt(steam[0])[0]['fixed_inputs']
    experiment=receipt(private[0])[0]['fixed_inputs'].copy()
    build=experiment.pop('joint_build')
    experiment['engine']=build['reference']
    require(user==experiment,'Different game inputs')
    first=first_difference(steam[0],private[0])
    if first is None:
        a,b=[payload(console(s),'PHYSICAL_RESULT ') for s in (steam[0],private[0])]
        require(a['failure']==b['failure'],'Different failure')
        if a['failure'] and payload(console(steam[0]),'PHYSICAL_LIMIT ')!=payload(console(private[0]),'PHYSICAL_LIMIT '):
            first=[a['rows'],'stopped witness']
    stop=min(schedule(i)['total']['n'] for i in private)
    coverage=trial.solver_report(console(private[3]),receipt(private[3])[0]['joint_solver'])
    start=max(1,coverage['first']-5)
    end=min(stop,coverage['last']-4)
    require(start<end,'No matching solver interval')
    compared={}
    for stamp in private:
        log=console(stamp)
        report=payload(log,'PHYSICAL_RESULT ')
        hz,_,_,clock=audit.safety.clocks(log,trial.observations(report))
        compared[stamp]=audit.metrics(clock[start:end],hz)
    return dict(room=room,accepted=passed,portability=first,
                interval=[start,end-1],compared=compared,
                runs={s:schedule(s,stop) for s in private},steam={s:schedule(s) for s in steam},
                profiles={s:geometry(s) for s in (steam[0],private[0],private[3])})


# This checks the recorded verdicts, including both rejections. Never use
# these observations as solver inputs or a replacement for a live test.
REVIEW={
    'pile':(['20261219T231130316634Z','20261219T231145778771Z'],
            ['20261219T231314940448Z','20261219T231329923508Z',
             '20261219T231344770158Z','20261219T231359411421Z']),
    'ground_pile':(['20261219T231214186967Z','20261219T231238494800Z'],
                   ['20261219T231446786159Z','20261219T231510278585Z',
                    '20261219T231531249222Z','20261219T231551316323Z'])
}


def check_recordings():
    for room,(steam,private) in REVIEW.items():
        result=verify_pair(room,steam,private)
        a,b=private[0],private[3]
        require(result['portability'] is None and not result['accepted'],'Changed engine coverage or decision')
        original=result['profiles'][a]
        observed=result['profiles'][b]
        require(result['profiles'][steam[0]]==original,'Different original controls')
        baseline=original['phases']['settle']
        phase=observed['phases']['settle']
        solver=trial.solver_report(console(b),'tree')
        if room=='pile':
            require(original['stopped'][:4]==['pile',53,438,58] and
                    baseline['joint'][1:]==[53,4,'RightLeg'] and round(baseline['joint'][0],3)==93.709 and
                    observed['stopped'][4]==['settling',0,120] and phase['sleep_samples']==0 and
                    phase['joints']==80864 and (solver['first'],solver['last'],solver['fault'])==(22,726,0) and
                    phase['joint'][1:]==[41,2,'RightLeg'] and round(phase['joint'][0],3)==60.426,
                    'Lost elevated knee or sleep rejection')
            floor=phase['peak_floor']
            require(phase['depth'][1:]==[54,2,'RightFoot'] and round(phase['depth'][0],3)==455.124 and
                    floor['floor_contacts']==3 and floor['points']==157 and floor['highest_mm'] < -229 and
                    phase['depth'][0]-floor['lift']['limit_mm']>151 and
                    observed['closing']['over_diameter']==5 and observed['closing']['bound'][0]>63,
                    'Lost contact conflict or late motion')
        else:
            require(not original['stopped'] and not observed['stopped'] and
                    baseline['first_full_sleep']==273 and phase['first_full_sleep']==644 and
                    (solver['first'],solver['last'],solver['fault'])==(5,574,2) and
                    sum(p['joints'] for p in observed['phases'].values())==121184 and
                    round(baseline['joint'][0],3)==36.578 and round(phase['joint'][0],3)==33.904 and
                    round(phase['depth'][0],3)==109.112 and len(observed['drop_mm'])==8,
                    'Lost ground control or incomplete solver coverage')
            first=observed['partial_wake'][0]
            require(original['partial_wake'][0]['tick']==220 and first['tick']==solver['last']-4==570
                    and first['actor']==6 and first['awake']==['Head'] and ['Head',4,'LeftLeg',4] in first['hits'],
                    'Missing partial wake')
        print(room,'rejection confirmed. Gap mm',round(phase['joint'][0],3),
              'floor depth mm',round(phase['depth'][0],3),'solver fault',solver['fault'])
        print('  matched steps',result['interval'],'elapsed ms',
              [round(q['total'],3) for q in result['compared'].values()])
        print('  last 30 settle turns above 3 ms',result['runs'][b]['closing']['over'])
    print('Evidence verified. Neither solver run qualifies. No scored test.')


def main():
    if sys.argv[1:]==['--check']:
        return check_recordings()
    parser=argparse.ArgumentParser(description=__doc__,epilog='Use --check alone for the two archived rejections.')
    parser.add_argument('room',choices=trial.ROOMS)
    parser.add_argument('--steam',nargs=2,required=True)
    parser.add_argument('--private',nargs='+',required=True)
    args=parser.parse_args()
    result=verify_pair(args.room,args.steam,args.private)
    print('Pile review',args.room,'passed',result['accepted'],'first engine difference',result['portability'])
    for stamp,t in result['runs'].items():
        w=t['window']
        print(stamp,'matched steps',w['n'],'ms',round(w['total'],3),'full ms',round(t['total']['total'],3))
    for stamp,g in result['profiles'].items():
        print(stamp,'gaps mm',[v['joint'] for v in g['phases'].values()],
              'floor mm',[v['depth'] for v in g['phases'].values()])
    if not result['accepted']:
        raise SystemExit(1)


if __name__=='__main__':
    main()
