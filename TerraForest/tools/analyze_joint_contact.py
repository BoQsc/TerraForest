# SPDX-License-Identifier: 0BSD
"""Reconstruct the JC2 verdict and active graph from sealed local recordings."""
import argparse
from collections import Counter
import json
import math
import struct

import analyze_joint_piles as piles
import read_joint_contact as jc
from run_joint_piles import audit, console, require, receipt, payload
from analyze_joint_piles import trial


def snapshot(raw,pos):
    require(struct.unpack_from('<II',raw,pos+32+90*12)==(30,15),'Lost direct-state flags')
    flags=struct.unpack_from('<15i',raw,pos+32+90*12+8)
    require(all(v in (0,1) for v in flags),'Non-boolean sleep state')
    return tuple(i for i,v in enumerate(flags) if not v)


def occupants(states,engine):
    # The engine enumerates roots by registration. Do not equate that
    # order to actor slot order. An island may sleep at the end of a
    # step, so the active set before deactivation can be larger.
    possible=[set(range(8)) for _ in range(8)]
    extra=0
    equal=0
    for step,actors in states.items():
        observed=engine.get(step,[0]*8)
        after=[len(r) for r in actors]
        for slot,n in enumerate(after):
            possible[slot].intersection_update(i for i,v in enumerate(observed) if v>=n)
        require(len(after)==len(observed)==8 and all(possible),'Missing awake member at step '+str(step))
        extra+=sum(observed)-sum(after)
        equal+=sum(observed)==sum(after)
    # A perfect matching has to exist for the entire recording,
    # including all partial wake and deactivation boundaries.
    sets={0:1}
    for choices in possible:
        following=Counter()
        for mask,n in sets.items():
            for i in choices:
                if not mask&(1<<i):
                    following[mask|(1<<i)]+=n
        sets=following
    require(sets.get(255,0)>0 and extra>=0,'No consistent mapping from registration to all live members')
    return dict(observed=len(states),same_population=equal,excess=extra,possible_mappings=sets[255])


def wake_state(stamp,check_engine):
    run=receipt(stamp)[0]
    mode=run['joint_solver']
    partial=mode.startswith('partial_')
    text=console(stamp)
    report=payload(text,'PHYSICAL_RESULT ')
    states={}
    velocities=[]
    masses=None
    for raw in audit.rows(stamp):
        _,tick,label,pos=audit.safety.key(raw)
        if label=='transfer':
            masses=piles.transfer_masses(raw,pos)
        if label.startswith('solve/'):
            group=states.setdefault(tick,[])
            require(label=='solve/'+str(len(group)),'Unordered actor sample')
            group.append(snapshot(raw,pos))
        if label.startswith('wake/'):
            require(tick==722 and struct.unpack_from('<II',raw,pos)==(36,30) and len(raw)==pos+8+360,
                    'Wrong immediate wake sample')
            velocities.append(list(struct.iter_unpack('<fff',raw[pos+8:])))
    require(masses and all(len(states[t])==8 for t in range(report['steps'])), 'Lost active frame')
    result={}
    if check_engine:
        history=jc.history(text)
        result.update(occupants({i:states[i] for i in range(report['steps'])},
                                {r[0]-5:r[15] for r in history}))
        result['partials']=[r[:9]+[r[15]] for r in history if r[5]]
    if report['steps']>722:
        require(not any(states[721]) and len(velocities)==8,'Missing resting checkpoint or spike')
        i=audit.NAMES.index('Head' if partial else 'Spine2')
        expected=(1.,0.,0.) if partial else (10.,2.,-3.)
        for k,actor in enumerate(velocities):
            for j,v in enumerate(actor):
                force=expected if j==2*i and (not partial or k==6) else (0.,0.,0.)
                require(math.dist(tuple(x*masses[j//2] for x in v),force)<2e-5,
                        'Unexpected initial member velocity or impulse')
        result['first_awake']=[len(row) for row in states[722]]
        if partial:
            # Only the immediate impulse is restricted to one head. During
            # the very same solve its entire owner may already be awake.
            require(i in states[722][6],'Lost woken head')
            whole=next((k for k in range(722,min(962,report['steps'])) if len(states[k][6])==15),None)
            result['wake_members']=[audit.NAMES[j] for j in states[722][6]]
            result['full']=whole
            result['wake_series']=[[k,[len(x) for x in states[k]]] for k in
                                   range(722,min(962,report['steps'])) if k==722 or states[k]!=states[k-1]]
            if report['steps']>=962:
                require(whole is not None,'Woken slot did not fully rejoin')
                if check_engine:
                    during=[r for r in history if 727<=r[0]<967]
                    require(during[0][5] and any(not r[5] and r[2]>during[0][2] for r in during[1:]),
                            'No complete active edge set after partial wake')
        else:
            require(result['first_awake']==[15]*8,'Incomplete original wake')
    return result


MARKERS={'pile':[[53,4,'RightLeg'],[54,2,'RightFoot'],[41,2,'RightLeg'],[66,6,'RightUpLeg']],
         'ground_pile':[[27,0,'LeftFoot'],[570,6,'Head'],[16,6,'RightLeg']],
         'partial':[[1037,6,'RightHand'],[722,6,'Head'],[723,6,'Head']]}


def movement(before,after,radius=1.):
    """Lower bound for all fixed local points, using the final velocity as a comparison."""
    require(len(before)==len(after)==6 and 0<radius<=1 and all(math.isfinite(x)
            for pose in (before,after) for v in pose for x in v),'Invalid motion sample')
    old=before[:4]
    new=[tuple(p-v/60 for p,v in zip(after[0],after[4])),*after[1:4]]
    # Bound one along the relative rotation axis and one along the
    # translation after subtracting free drift. Both hold simultaneously.
    d=tuple(q-p for p,q in zip(old[0],new[0]))
    distance=math.hypot(*d)
    if not distance:
        return 0.
    columns=[tuple(y-x for x,y in zip(a,b)) for a,b in zip(old[1:],new[1:])]
    along=distance-radius*math.hypot(*(audit.dot(d,v) for v in columns))/distance
    return max(0.,along,piles.motion_bound(old,new,radius))


def checkpoints(stamp,markers):
    """Check exact reference failures, support edits and large pose changes offline."""
    links={}
    shapes={}
    previous={}
    peaks={}
    values={}
    counts=Counter()
    transitions=[]
    text=console(stamp)
    data=payload(text,'PHYSICAL_RESULT ')
    last=None
    for raw in audit.rows(stamp):
        _,step,label,p=audit.safety.key(raw)
        if label.startswith('geometry/'):
            i=int(label.split('/')[1])
            links[i]=audit.links(raw,p)
            shapes[i]=piles.clouds(raw,p)
            require(all(r<1. for r,_ in shapes[i]),'Member exceeds diagnostic motion radius')
        if not label.startswith('solve/'):
            continue
        actor=int(label.split('/')[1])
        q=audit.poses(raw,p)
        phase='settle' if step<722 else 'wake' if step<962 else 'withdraw'
        if actor==0:
            current=[]
        current.append(len(snapshot(raw,p)))
        if actor==7 and step>=962 and current!=last:
            transitions.append([step,current])
            last=current
        for t,slot,name in markers:
            if (t,slot)!=(step,actor):
                continue
            index=audit.NAMES.index(name)
            a,b,x,y,part=links[actor][index-1]
            require(name==part,'Wrong stopped member')
            gap=math.dist(audit.project(q[a:a+4],x),audit.project(q[b:b+4],y))
            depth=piles.depth(shapes[actor][index],q[a:a+4],0. if step<962 else -.12)
            values[(t,slot,name)]=(gap*1000,depth)
        prior=previous.get(actor)
        if prior is not None:
            counts[phase]+=15
            if prior!=q or any(any(q[k]) for k in range(4,len(q),6)):
                for k,member in enumerate(audit.NAMES):
                    i=k*6
                    pair=prior[i:i+6],q[i:i+6]
                    if pair[0]==pair[1] and not any(pair[1][4]):
                        continue
                    v=movement(*pair)
                    # Compare translation to drift only as a screen. CCD,
                    # sleep and native position work can all contribute.
                    candidate=[v*1000,step,actor,member,math.dist(pair[0][0],pair[1][0])*1000,
                               math.hypot(*pair[1][4])*1000/60]
                    peaks[phase]=max(peaks.get(phase,[0.]),candidate)
        previous[actor]=q
    expected=(data['steps']-1)*8
    if data['failure'] and trial.observations(data)>data['steps']:
        expected+=data['failure'][4][0]
    require(len(values)==len(markers) and sum(counts.values())==15*expected,
            'Missing aligned movement or failed-member checkpoint')
    return dict(markers=[[*k,*values[tuple(k)]] for k in markers],motion=peaks,members=dict(counts),
                withdrawal=transitions)
def compare_contacts(control,active):
    # Compare every overlap, including repeated points at the same
    # feature, without storing contact arrays for the whole room.
    totals=Counter()
    first={}
    for a,b in zip(audit.rows(control),audit.rows(active)):
        case,t,label,p=audit.safety.key(a)
        other,u,name,q=audit.safety.key(b)
        require((case,t,label)==(other,u,name),'Lost common time origin')
        if not label.startswith('solve/'):
            continue
        actor=int(label.split('/')[1])
        totals['samples']+=1
        left,right=audit.packet(a,p),audit.packet(b,q)
        def change(reason,subset):
            if subset:
                totals[reason]+=1
                first.setdefault(reason,[t,actor])
        change('sleep',snapshot(a,p)!=snapshot(b,q))
        change('pose',a[p+32:p+32+1080]!=b[q+32:q+32+1080])
        change('packet',left!=right)
        for tag,(_,peers) in zip(('before','after'),(left,right)):
            totals[tag]+=len(peers)
        if left==right:
            totals['same_features']+=len(left[1])
            continue
        def features(pair):
            return [(bone,peer,shape,opp) for bone,peer,shape,opp,_ in audit.manifold(*pair)]
        x,y=map(features,(left,right))
        cx,cy=Counter(x),Counter(y)
        totals['same_features']+=sum((cx&cy).values())
        change('order_or_feature',x!=y)
        change('feature',cx!=cy)
        change('actor_link',{(c,m//128) for c,m,_,_ in x if m>=0 and m//128!=actor}!=
                            {(c,m//128) for c,m,_,_ in y if m>=0 and m//128!=actor})
    require(totals['samples']>0 and totals['same_features']<=min(totals['before'],totals['after']),
            'No aligned contacts')
    return dict(counts=dict(totals),first=first)


def probe_prefix(standard,partial):
    label=piles.first_difference(standard,partial)
    require(label and len(label)==4 and
            all(r[0]=='ground_pile' and r[1]==722 and r[2].startswith('wake/') for r in label[1:3]),
            'Changed ground probe before the independent wake')
    return label[0]


def verify_group(label,steam,runs,standard=None):
    pulse=label=='partial'
    room='ground_pile' if pulse else label
    require(len(runs) in (4,6) and len(steam)==(0 if pulse else 2),'Wrong schedule length')
    if pulse:
        import run_joint_wake
        require(standard is not None and len(standard)==6 and set(runs).isdisjoint(standard),
                'Missing ground-pile controls')
        passed=run_joint_wake.schedule(runs)
        prefix=[probe_prefix(standard[i],runs[i]) for i in (0,3)]
        require(all(receipt(s)[0]['fixed_inputs']==receipt(standard[0])[0]['fixed_inputs'] for s in runs),
                'Different inputs during wake check')
        profiles={s:piles.geometry(s) for s in (runs[0],runs[3])}
        result=dict(accepted=passed,matched_prefix=prefix,profiles=profiles)
    else:
        result=piles.verify_pair(room,steam,runs,'coupled')
        require(result['portability'] is None,'Private reference differs from Steam')
    active=runs[3]
    t=trial.telemetry(console(active),receipt(active)[0]['joint_solver'])
    result.update(solver=t,contacts=compare_contacts(runs[0],active),
                  motion={s:checkpoints(s,MARKERS[label] if s==active else [])
                          for s in (runs[0],active)},
                  wake={s:wake_state(s,s==active) for s in (runs[0],active)})
    if result['accepted']:
        require(len(runs)==6 and len(result['profiles'][active]['drop_mm'])==8,
                'Incomplete repeated treatment')
    return result


# Locked comparison order. A reference stop remains a stop even when
# the independent solver cell completes. No live engine is required.
REVIEW={
    'pile':(['20261220T002742871610Z', '20261220T002928412457Z'],
            ['20261220T003045463008Z', '20261220T003056470715Z', '20261220T003104983290Z',
             '20261220T003114168185Z', '20261220T003138913827Z', '20261220T003203631296Z'],
            dict(complete=True,gap_mm=20.001566503801175,floor_mm=20.902413282697818,sleep=120,
                 first=413,partial_frames=0,checks=121184,drops=8)),
    'ground_pile':(['20261220T002953214462Z', '20261220T003013228388Z'],
            ['20261220T003231001935Z', '20261220T003251306221Z', '20261220T003308401866Z',
             '20261220T003324938381Z', '20261220T003343931016Z', '20261220T003404970857Z'],
            dict(complete=True,gap_mm=20.000235070591255,floor_mm=20.000087008480993,sleep=120,
                 first=301,partial_frames=0,checks=121184,drops=8)),
    'partial':([],
            ['20261220T003439584518Z', '20261220T003634172464Z', '20261220T003651819782Z',
             '20261220T003706515199Z', '20261220T003721606220Z', '20261220T003736969363Z'],
            dict(complete=True,gap_mm=20.000235070591255,floor_mm=20.518566535524087,sleep=120,
                 first=301,partial_frames=7,checks=121184,drops=8))
}


def budget_screen(stamp):
    """Generous accounting screen on a fixed trace, never a new timing measurement."""
    log=console(stamp)
    data=payload(log,'PHYSICAL_RESULT ')
    mode=receipt(stamp)[0]['joint_solver']
    counters=trial.telemetry(log,mode)
    clock_hz,_,_,timeline=audit.safety.clocks(log,trial.observations(data))
    require(data['steps']==len(timeline)==1082 and not data['failure'],'Incomplete screen')
    attributed={r[0]:r[14] for r in jc.history(log)}
    require(set(attributed).issubset({row[0] for row in timeline})
            and sum(attributed.values())==sum(counters['ns'][1:4]),'Unaligned solver costs')
    return account(timeline[1:],clock_hz,attributed,counters['ns'][0])


def account(rows,clock_hz,attributed,bind_ns):
    require(clock_hz>0 and bind_ns>=0 and all(n>=0 for n in attributed.values()),
            'Negative or missing timing value')
    # Nanosecond credits multiplied by the timer frequency, so the
    # comparisons use exact integers through every threshold.
    excess=[(row[1]*10**9-3_000_000*clock_hz,attributed.get(row[0],0)*clock_hz)
            for row in rows]
    residual=sorted(d-credit for d,credit in excess if d>credit)
    left=bind_ns*clock_hz
    count=0
    for gap in residual:
        if left<gap:
            break
        count+=1
        left-=gap
    return dict(raw=sum(d>0 for d,_ in excess),after=len(residual),beyond=len(residual)-count,
                excess_ms=sum(max(0,d) for d,_ in excess)/(clock_hz*1e6),
                remaining_ms=max(0,sum(residual)-bind_ns*clock_hz)/(clock_hz*1e6),
                idle=sum(d>0 and not credit for d,credit in excess))
def verify_observations(label,runs,checks):
    a,b=runs[0],runs[3]
    original=checks['profiles'][a]
    active=checks['profiles'][b]
    t=checks['solver']
    first=checks['contacts']['first']
    events=checks['motion'][b]
    require(len(runs)==6 and checks['accepted'] and not active['stopped'] and min(active['drop_mm'])>60
            and active['phases']['settle']['last_sleep_count']==120
            and max(p['joint'][0] for p in active['phases'].values())<80
            and t['free_ends']<=t['interfaces'] and t['energy_gain']==0,'Incomplete contact outcome')
    require(first['pose']==[9 if label=='pile' else 4,0] and first['packet']==[first['pose'][0]+1,0],
            'New pose or contact change')
    require(any(sum(row)==120 for step,row in events['withdrawal'] if step>=962),
            'Support edit never activated the pile')
    if label=='pile':
        require(original['stopped'][:4]==['pile',53,438,58] and
                round(original['phases']['settle']['joint'][0],3)==93.709 and
                round(events['markers'][0][3],3)==20 and round(events['markers'][1][4],3)==20,
                'Lost elevated knee or foot')
    elif label=='ground_pile':
        require(not original['stopped'] and original['phases']['settle']['first_full_sleep']==273
                and round(original['phases']['settle']['joint'][0],3)==36.578 and
                checks['contacts']['counts']['feature']==8578,'Changed ground comparison')
    else:
        wake=checks['wake'][b]
        require(checks['matched_prefix']==[5787,5787] and original['stopped'][:4]==['ground_pile',1037,8322,1042]
                and original['stopped'][4][1][2]=='Physical_RightHand'
                and round(events['markers'][0][3],3)==.234,'Lost withdrawal wrist')
        require(t['singles']==23 and t['free_ends']==26 and t['partial']==32*24 and
                [r[0]-5 for r in wake['partials']]==[722,*range(1028,1034)] and
                wake['first_awake']==[0,0,0,0,0,2,15,0] and wake['wake_series'][1]==[723,[0,0,0,0,0,15,15,0]]
                and wake['partials'][0][1:6]==[17,14,3,2,2], 'Lost singleton or rejoin')
    expected={'pile':[270,318],'ground_pile':[16,30],'partial':[4,9]}[label]
    credits=[budget_screen(s) for s in runs[3:5]]
    require([r['raw'] for r in credits]==expected and
            [r['beyond'] for r in credits]==([67,107] if label=='pile' else [0,0]),
            'Changed fixed-trace accounting')
    print('Accounting screen',credits,flush=True)
    after=[piles.schedule(s)['after_opening'] for s in runs[3:5]]
    require([r['over'] for r in after]==expected and all(r['n']==1081 for r in after),
            'Changed cost or excluded opening')
    print('Post-admission steps above 3 ms',expected,'lowest withdrawal mm',
          round(min(active['drop_mm']),3),'movement checks',events['motion'],flush=True)


def summary(label,checks,runs):
    profile=checks['profiles'][runs[3]]
    phases=profile['phases']
    settle=phases['settle']
    values=dict(complete=checks['accepted'],gap_mm=max(v['joint'][0] for v in phases.values()),
                floor_mm=max(v['depth'][0] for v in phases.values()),sleep=settle['last_sleep_count'],
                first=settle['first_full_sleep'],partial_frames=checks['solver']['partial_frames'],
                checks=sum(v['joints'] for v in phases.values()),drops=len(profile['drop_mm']))
    print(label,values,flush=True)
    return values


def witness(body,hand,idx,tetra):
    """Two independent geometric certificates in millimeters.

    A positive separation projects the entire two sets onto disjoint
    intervals. Four positive inward distances put the hand point inside
    a tetrahedron made of actual points of the single convex torso.
    Neither nonpositive result proves its converse.
    """
    require(len(set(tetra))==len(tetra)==4 and all(0<=j<len(body) for j in tetra) and
            0<=idx<len(hand),'Missing witness point')
    def sub(v,w):
        return tuple(x-y for x,y in zip(v,w))
    def center(cloud):
        return tuple(math.fsum(column)/len(cloud) for column in zip(*cloud))
    axis=sub(center(hand),center(body))
    axes=[axis,(1.,0.,0.),(0.,1.,0.),(0.,0.,1.)]
    sep=-math.inf
    for n in axes:
        if not any(n):
            continue
        pa=[audit.dot(n,q) for q in body]
        pb=[audit.dot(n,q) for q in hand]
        sep=max(sep,1000*max(min(pb)-max(pa),min(pa)-max(pb))/math.hypot(*n))
    result=[]
    for k in range(4):
        a,b,c,d=(body[tetra[(k+j)%4]] for j in range(4))
        normal=audit.cross(sub(b,a),sub(c,a))
        side=audit.dot(normal,sub(d,a))
        require(abs(side)>1e-12,'Degenerate containment witness')
        result.append(audit.dot(normal,sub(hand[idx],a))*1000/math.copysign(math.hypot(*normal),side))
    return sep,result
def hand_window(stamp,start):
    """Measure actual material points through the six-step discontinuity.

    The hand origin is not a contact or the center of mass. Check every
    transferred point in the sixteen hulls, using the same index on both
    sides of each transform change. Count all manifold occurrences.
    """
    slot=4
    i=audit.NAMES.index('RightHand')
    tick,point,tetra={762:(761,216,[418,424,439,514]),1017:(1017,290,[398,463,492,525])}[start]
    certificate=None
    prev=None
    samples=[]
    owners=Counter()
    for raw in audit.rows(stamp):
        room,t,label,p=audit.safety.key(raw)
        require(room=='ground_pile','Unexpected hand probe room')
        if label=='geometry/'+str(slot):
            model=piles.clouds(raw,p)
            cloud=model[i][1]
            trunk=audit.NAMES.index('Spine2')
            _,(_,features)=audit.value(raw,p)
            hand_sizes=[len(audit.rig.vectors(v)) for _,_,v,_ in features[i][4]]
            require(len(features[trunk][4])==1 and len(model[trunk][1])==557 and
                    sum(hand_sizes[:4])<=point<sum(hand_sizes[:5]),'Witness geometry changed')
            a,b,x,y,name=audit.links(raw,p)[i-1]
            require(name=='RightHand' and a==6*i and len(cloud)==1121,'Different hand or joint')
        if t>=start+6:
            break
        if t<start-1 or label!='solve/'+str(slot):
            continue
        q=audit.poses(raw,p)
        hand=q[a:a+4]
        if t==tick:
            torso=[audit.project(q[6*trunk:6*trunk+4],v) for v in model[trunk][1]]
            certificate=witness(torso,[audit.project(hand,v) for v in cloud],point,tetra)
        if prev is None:
            require(t==start-1,'Lost hand input')
            origin=hand[0]
        else:
            require(t==start+len(samples),'Nonconsecutive hand sample')
            delta=1000*math.dist(prev[0],hand[0])
            gap=1000*math.dist(audit.project(hand,x),audit.project(q[b:b+4],y))
            material=[1000*math.dist(audit.project(hand,v),audit.project(prev,v)) for v in cloud]
            drift=1000*math.hypot(*q[a+4])/60
            for bone,peer,_,_,_ in audit.manifold(*audit.packet(raw,p)):
                if bone==audit.BONES[i]:
                    owner='floor' if peer<0 else str(peer//128)+'/'+audit.NAMES[audit.BONES.index(peer%128)]
                    owners[owner]+=1
            samples.append([t,delta,min(material),max(material),drift,gap])
        prev=hand
    require(len(samples)==6 and owners and certificate,'Missing contact window')
    return dict(travel=sum(r[1] for r in samples),net=1000*math.dist(origin,prev[0]),
                peak=max(samples,key=lambda r:r[1]),gap=max(r[5] for r in samples),
                contacts=dict(owners),steps=samples,certificate=certificate)


def verify_hands():
    for label,start,travel,peak,least in [('ground_pile',762,1750.884,431.109,218.934),
                                         ('partial',1017,1781.438,365.441,210.781)]:
        runs=REVIEW[label][1]
        control,trial_run=(hand_window(runs[i],start) for i in (0,3))
        separation=control['certificate'][0]
        inside=min(trial_run['certificate'][1])
        require(round(separation,3)==(132.840 if label=='ground_pile' else 149.114)
                and round(inside,3)==(51.337 if label=='ground_pile' else 41.935),
                'Lost hand and torso containment proof')
        require(round(control['travel'],3)==(0. if label=='ground_pile' else .226)
                and round(trial_run['travel'],3)==travel and round(trial_run['peak'][1],3)==peak
                and round(trial_run['peak'][2],3)==least and trial_run['gap']<80 and
                sum(trial_run['contacts'].values())==(211 if label=='ground_pile' else 339)
                and trial_run['contacts'].get('4/Spine2')==(211 if label=='ground_pile' else 197),
                'Unexpected hand trajectory or self contact')
        print(label,'right hand regression, six-step distance in mm',
              round(control['travel'],3),round(trial_run['travel'],3),
              'peak step and point range',trial_run['peak'][:4],
              'control clearance and candidate overlap lower bounds',separation,inside,flush=True)
def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('label',nargs='?',choices=(*trial.ROOMS,'partial'))
    parser.add_argument('--check',action='store_true')
    parser.add_argument('--hands',action='store_true',help='Inspect only the two recorded hand regressions')
    parser.add_argument('--steam',nargs=2,default=[])
    parser.add_argument('--private',nargs='+')
    parser.add_argument('--ground',nargs=6)
    args=parser.parse_args()
    if args.hands:
        require(not any((args.check,args.label,args.steam,args.private,args.ground)),
                'Use the independent hand check by itself')
        return verify_hands()
    if args.check:
        require(not any((args.label,args.steam,args.private,args.ground)) and REVIEW,
                'Expected a sealed offline review')
        seen=set()
        require(set(REVIEW)=={'pile','ground_pile','partial'},'Missing separate case')
        for label,(steam,runs,expected) in REVIEW.items():
            require(len(set(steam+runs))==len(steam+runs) and seen.isdisjoint(steam+runs),'Repeated ID')
            seen.update(steam+runs)
            checked=verify_group(label,steam,runs,REVIEW['ground_pile'][1] if label=='partial' else None)
            verify_observations(label,runs,checked)
            require(summary(label,checked,runs)==expected,'Changed JC2 observations')
        require(len(seen)==22,'Wrong number of receipts')
        verify_hands()
        print('Verified numerical checks and hand regressions. Gameplay and route remain blocked.')
        return
    require(args.label and args.private,'Name a recorded comparison or use --check')
    checked=verify_group(args.label,args.steam,args.private,args.ground)
    summary(args.label,checked,args.private)
    print(json.dumps({k:checked[k] for k in ('wake','contacts','motion')},allow_nan=False))
    if not checked['accepted']:
        raise SystemExit(1)


if __name__=='__main__':
    main()
