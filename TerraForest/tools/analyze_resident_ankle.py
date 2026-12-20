# SPDX-License-Identifier: 0BSD
"""Independent raw ankle reconstruction and timing summary for the protected replays."""
import argparse
import math
import struct
from collections import Counter

import run_resident_ankle as safety
from check_resident_physics import BONES, JOINTS, NAMES, PARENTS, rig
from run_resident_contact_cases import recording, receipt, read_check_console, require, payload


def rows(stamp):
    run,_ = receipt(stamp)
    data = recording(run['reference'],run['observed_sha256'])
    yield from safety.unpack_rows(data,run['physical_scenario'] in ('matrix','pile','ground_pile'))


def value(raw, at):
    """Only decode the simple value types in the frozen geometry row, never objects."""
    kind, = struct.unpack_from('<I',raw,at)
    at += 4
    if kind in (1,2,3,65538,65539):
        fmt = {1:'i',2:'i',3:'f',65538:'q',65539:'d'}[kind]
        return at+struct.calcsize(fmt),struct.unpack_from('<'+fmt,raw,at)[0]
    if kind == 18:  # Transform3D, four real32 vectors. The row also stores exact body poses.
        return at+48,None
    if kind == 65564:  # Typed pose and finger name arrays
        require(struct.unpack_from('<I',raw,at)[0] in (18,4),'Wrong typed array')
        at += 4
        kind = 28
    n, = struct.unpack_from('<I',raw,at)
    at += 4
    if kind==4:
        require(at+n<=len(raw),'Short string')
        return at+((n+3)&~3),raw[at:at+n].decode()
    require(kind==28 and n<=256, f'Unexpected geometry field {kind}')
    result = []
    for _ in range(n):
        at,item = value(raw,at)
        result.append(item)
    return at,result


def dot(x,y):
    return x[0]*y[0]+x[1]*y[1]+x[2]*y[2]


def cross(a,b):
    return (a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0])


def project(pose,p):
    origin,x,y,z = pose
    return tuple(origin[i]+x[i]*p[0]+y[i]*p[1]+z[i]*p[2] for i in range(3))


def local(pose,point):
    origin,a,b,c = pose
    delta = tuple(point[i]-origin[i] for i in range(3))
    det = dot(a,cross(b,c))
    require(det>0, 'Non-invertible pose')
    return tuple(dot(delta,v)/det for v in (cross(b,c),cross(c,a),cross(a,b)))


def links(raw,pos):
    end,(death,features) = value(raw,pos)
    require(end==len(raw) and len(death)==59,'Bad transfer pose')
    ids = [f[1] for f in features]
    require(ids==[i for i in BONES if i in ids] and ids[0]==1,'Unexpected member order')
    initial = [rig.vectors(f[2],12) for f in features]
    out = []
    for slot,part in enumerate(features):
        i = BONES.index(part[1])
        require(part[3]==JOINTS[i] and part[0]=='Physical_'+NAMES[i], 'Wrong joint type or member')
        if i:
            parent = ids.index(BONES[PARENTS[i]])
            child_pin = initial[slot][4]
            parent_pin = local(initial[parent][8:],project(initial[slot][8:],child_pin))
            out.append((slot*6,parent*6,child_pin,parent_pin,NAMES[i]))
    return out


def poses(raw,pos):
    require(struct.unpack_from('<II',raw,pos)==(28,7) and
            struct.unpack_from('<II',raw,pos+24)==(36,90),'Lost physical state')
    return list(struct.iter_unpack('<fff',raw[pos+32:pos+32+90*12]))


def chain(raw,pos,actor,attached):
    """Validate the severed branch independently of the scene hierarchy."""
    end,edges = value(raw,pos)
    n = (3,3,1,2)[actor]
    require(len(raw)==end and len(edges)==n-1 and attached+n==15, 'Wrong branch size')
    expected = set(range(attached,15))
    out = []
    parents = {}
    for child,parent,name,pins in edges:
        require(child in expected and parent in expected and child!=parent and child not in parents
                and name.startswith('Detached_'), 'Invalid detached pair')
        parents[child] = parent
        x,y = rig.vectors(pins,2)
        out.append((child*6,parent*6,x,y,name))
    for child in parents:
        seen = set()
        while child in parents:
            require(child not in seen, 'Detached loop')
            seen.add(child)
            child = parents[child]
    return out


def reconstruct(stamp):
    """Rebuild all pins from transfer data and raw rigid poses."""
    result = {}
    groups = {}
    detached = set()
    for raw in rows(stamp):
        room,tick,label,pos = safety.key(raw)
        if label.startswith('geometry/'):
            i = int(label.split('/')[1])
            require(tick==0 and (room,i) not in groups, 'Repeated geometry')
            groups[room,i] = links(raw,pos)
        if label.startswith('chain/'):
            i = int(label.split('/')[1])
            require(room=='severed' and tick==0 and i not in detached, 'Spurious branch')
            detached.add(i)
            members = groups[room,i]
            members.extend(chain(raw,pos,i,len(members)+1))
        if not label.startswith('solve/'):
            continue
        i = int(label.split('/')[1])
        states = poses(raw,pos)
        require((room!='severed' or i in detached) and len(groups[room,i])==14-int(room=='severed'),
                'Missing joint links')
        report = result.setdefault(room,dict(steps=Counter(),joints=0,peak=(0,),ankle=(0,)))
        require(report['steps'][i]==tick,'Missing actor solve')
        report['steps'][i] += 1
        for a,b,x,y,name in groups[room,i]:
            gap = math.dist(project(states[a:a+4],x),project(states[b:b+4],y))
            require(math.isfinite(gap) and gap<.08, f'Unsafe {room} {tick} {i} {name} {gap}')
            report['joints'] += 1
            peak = (1000*gap,tick,i,name)
            report['peak'] = max(report['peak'],peak)
            if name.endswith('Foot') or name.startswith('Detached_foot_'):
                report['ankle'] = max(report['ankle'],peak)
    _,folder = receipt(stamp)
    run = payload(read_check_console(folder).decode('utf-8-sig'),'PHYSICAL_RESULT ')
    if not run['failure']:
        expected = Counter()
        for room,_,start,end,bodies,*_ in run['cases']:
            for i in range(bodies//15):
                expected[room,i] += end-start
        actual = {(room,i):n for room,r in result.items() for i,n in r['steps'].items()}
        require(actual==dict(expected) and bool(actual), 'Missing solves')
    return result


def depth_below_face(pose, points, center, half_width, half_length):
    """Vertical distance in mm for a cloud wholly above the face's footprint."""
    x,top,z = center
    depth = 0.
    for point in points:
        px,py,pz = project(pose,point)
        require(abs(px-x)<half_width and abs(pz-z)<half_length and math.isfinite(py),
                'Cloud outside measured face')
        depth = max(depth,top-py)
    return depth*1000


def verify_boot(stamp,room,expected):
    """Check selected pre-withdrawal solves against the fixture, independent of joint pins."""
    actor,face = {'far_origin':('2',((1550.,45.,1550.),50.,50.)),
                  'ledge':('0',((0.,2.,0.),4.,20.))}[room]
    points = None
    measured = {}
    member = NAMES.index('LeftFoot')
    for raw in rows(stamp):
        case,t,label,pos = safety.key(raw)
        if case!=room:
            continue
        if label=='geometry/'+actor:
            _,(_,features) = value(raw,pos)
            foot = features[member]
            require(foot[:2]==['Physical_LeftFoot',BONES[member]] and len(foot[4])==1,
                    'Unexpected foot geometry')
            shape = foot[4][0]
            require(rig.vectors(shape[0],4)==[(0,0,0),(1,0,0),(0,1,0),(0,0,1)],
                    'Unexpected foot offset')
            points = rig.vectors(shape[2],160)
        if label=='solve/'+actor and t in expected:
            require(points and t<722 and t not in measured,'Unexpected foot solve')
            pose = poses(raw,pos)[member*6:member*6+4]
            measured[t] = round(depth_below_face(pose,points,*face),3)
    require(measured==expected,f'Changed foot depths {stamp} {measured}')
    print(stamp,room,'left foot below face (mm)',measured)


def ledge_stop(stamp):
    """Check all four wrong-face points against the actual preceding hull."""
    run,folder = receipt(stamp)
    log = read_check_console(folder).decode('utf-8-sig')
    failure = payload(log,'PHYSICAL_RESULT ')['failure']
    w = payload(log,'PHYSICAL_LIMIT ')
    expected = 19 if run['physical_scenario']=='ledge' else 22
    require(failure[:2]==['ledge',expected] and w['frame']==failure[3] and w['tick']==expected and w['id']==0 and
            w['pose']=='Zombie_Idle' and w['generation']==32 and w['room']=='ledge' and
            failure[4][1][:3]==['joint',w['frame'],'Physical_LeftFoot'], 'Wrong ledge endpoint')
    gaps = safety.anchors(w)['Physical_LeftFoot']
    require(gaps[1]<.08 and gaps[2]==gaps[3]>=.08, 'Lost separation or scene lag')
    before = cloud = None
    for raw in rows(stamp):
        if b'ledge' not in raw[:32]:
            continue
        room,tick,label,pos = safety.key(raw)
        if label=='geometry/0':
            _,(_,features) = value(raw,pos)
            foot = features[11]
            require(foot[:2]==['Physical_LeftFoot',4] and len(foot[4])==1, 'Wrong foot or shape')
            shape = foot[4][0]
            require(rig.vectors(shape[0],4)==[(0,0,0),(1,0,0),(0,1,0),(0,0,1)] and not shape[3],
                    'Unexpected local transform')
            cloud = rig.vectors(shape[2])
        if tick==expected-1 and label=='solve/0':
            before = poses(raw,pos)
    require(before and cloud, 'Lost input to first error')
    for i,member in enumerate(w['members']):
        body = rig.vectors(member[5],20)
        require(body[6:10]==before[6*i:6*i+4] and body[10:14]==body[14:18], 'Scene or server mismatch')
    vertices = [project(before[66:70],p) for p in cloud]
    top = 2.
    # This fixture is an axis-aligned 8 x 1 x 40 m slab centred at y=1.5.
    minimum = min(v[1] for v in vertices)
    require(minimum>1 and minimum<top<max(v[1] for v in vertices)
            and max(abs(v[0]) for v in vertices)<4 and max(abs(v[2]) for v in vertices)<20,
            'Foot does not cross the slab top inside its footprint')
    data = rig.raw(w['contacts'])
    cursor = j = 0
    points = []
    for bone in BONES:
        label,n = struct.unpack_from('<ii',data,cursor)
        cursor += 8
        require(label==bone and 0<=n<960,'Bad packet header')
        for _ in range(n):
            if bone==4:
                peer,own,other = struct.unpack_from('<iii',data,cursor)
                x,normal,y = struct.iter_unpack('<fff',data[cursor+12:cursor+48])
                require(peer==-1 and w['peers'][j]==-2 and own==other==0 and normal[1]<0 and
                        y[1]==1 and x[1]>2, 'Unexpected contact feature')
                points.append([x,normal,y])
            cursor += 84
            j += 1
    require(cursor==len(data) and j==len(w['peers']) and len(points)==4,'Incomplete surface evidence')
    return gaps,minimum,points


def packet(raw,pos):
    at = pos+32+90*12
    kind,n = struct.unpack_from('<II',raw,at)
    require((kind,n)==(30,15),'Lost sleep flags')
    at += 8+4*n
    kind,n = struct.unpack_from('<II',raw,at)
    require(kind==29 and n%4==0,'Wrong manifold type')
    contacts = raw[at+8:at+8+n]
    at += n+8
    kind,n = struct.unpack_from('<II',raw,at)
    require(kind==30 and n<960 and at+8+4*n<=len(raw),'Wrong peer type')
    peers = struct.unpack_from('<'+'i'*n,raw,at+8)
    return contacts,peers


def manifold(contacts,peers):
    i = j = 0
    for b in BONES:
        require(i+8<=len(contacts),'Missing body record')
        label,n = struct.unpack_from('<ii',contacts,i)
        require(label==b and 0<=n<960 and i+8+n*84<=len(contacts),'Lost member')
        i += 8
        for _ in range(n):
            key,own,other,*data = struct.unpack_from('<3i18f',contacts,i)
            require(j<len(peers) and peers[j]!=-999 and own>=0 and other>=0 and all(map(math.isfinite,data)), 'Bad peer')
            yield b,peers[j],own,other,[tuple(data[t:t+3]) for t in range(0,18,3)]
            i += 84
            j += 1
    require(i==len(contacts) and j==len(peers),'Incomplete contact record')


def impact_history(stamp):
    """Independent load threshold from recorded per-contact velocities, not the native response."""
    from collections import defaultdict
    events = defaultdict(dict)
    for raw in rows(stamp):
        room,tick,label,pos = safety.key(raw)
        if room!='pile' or not label.startswith('solve/'):
            continue
        actor = int(label.split('/')[1])
        for bone,peer,own,other,data in manifold(*packet(raw,pos)):
            if peer<0 or peer//128==actor:
                continue
            normal = data[1]
            speed = dot(normal,[v-u for u,v in zip(data[3],data[4])])
            impulse = dot(normal,data[5])
            if speed>0 and speed*speed>=2*20*1.74 and impulse>0:
                record = (actor,bone,own,peer//128,peer%128,other)
                events[tick][record] = max(events[tick].get(record,0),speed)
    for tick,hits in sorted(events.items()):
        for pair,speed in hits.items():
            reverse = pair[3:]+pair[:3]
            if pair[0]<pair[3] and reverse in hits:
                yield tick,pair,speed


def verify_impact_stopped(controls_a,controls_b,original,candidate):
    """Confirm the first failed H1 endpoint without accepting a shortened comparison."""
    require(len({controls_a,controls_b,original,candidate})==4,'Reused receipt')
    base = safety.pile_result(controls_a,False,[],None)
    safety.pile_result(controls_b,False,[controls_a],base)
    safety.pile_result(original,False,[],base)
    _,pin,_,outcome = safety.pile_result(candidate,True,[original],None,diagnose=True)
    require(pin==base[1] and outcome['failure'][:4]==['pile',68,558,73] and outcome['steps']==68 and
            outcome['failure'][4][0]==4 and outcome['failure'][4][1][:3]==['joint',73,'Physical_RightHand'] and
            outcome['failure'][4][1][-1]>=.08, 'Unexpected H1 endpoint')
    _,folder = receipt(candidate)
    log = read_check_console(folder).decode('utf-8-sig')
    trial = payload(log,'PHYSICAL_IMPACT ')[1]
    require(trial['delivery'][:2]==payload(log,'PHYSICAL_SPEEDS ') and trial['delivery'][2]>0
            and 0<trial['delivery'][4]<1, 'Missing bounded delivery')
    w = payload(log,'PHYSICAL_LIMIT ')
    require([w[k] for k in ('room','tick','frame','id','generation')]==['pile',68,73,4,164],
            'Wrong wrist owner')
    gaps = safety.anchors(w)['Physical_RightHand']
    require(gaps[1]<.08 and gaps[2]==gaps[3]>=.08, 'Missing wrist crossing')
    previous = None
    for raw in rows(candidate):
        room,tick,label,pos = safety.key(raw)
        if room=='pile' and tick==67 and label=='solve/4':
            previous = poses(raw,pos)
    require(previous is not None, 'No previous wrist pose')
    for slot,m in enumerate(w['members']):
        member = rig.vectors(m[5])
        require(m[0]==BONES[slot] and previous[slot*6:slot*6+4]==member[6:10] and
                member[10:14]==member[14:18], 'Scene or server mismatch')
    points = list(manifold(rig.raw(w['contacts']),w['peers']))
    hand = [p for p in points if p[0]==39]
    peers = Counter(divmod(p[1],128) for p in hand)
    require(peers=={(5,16):51,(7,1):49,(7,2):9} and {p[2] for p in hand}==set(range(16)),
            'Incomplete opposing interface')
    eligible = list(impact_history(candidate))
    require(eligible and eligible[0][0]==38 and any(t==40 and pair[0]==0 and pair[3]==3 for t,pair,v in eligible),
            'Missing qualifying impact')
    before = reconstruct(candidate)['pile']
    print('Verified H1 rejection',candidate,'safe prior distances',before['joints'],
          'wrist scene and server mm',gaps[1]*1000,gaps[2]*1000,
          'hand contacts',len(hand),'peers',dict(peers),'first loaded step',eligible[0][0])


def metrics(data,hz):
    def ms(x):
        return x*1000/hz
    elapsed = sorted(ms(row[1]) for row in data)
    return dict(n=len(data),total=sum(elapsed),p95=elapsed[math.ceil(.95*len(data))-1],
                p99=elapsed[math.ceil(.99*len(data))-1],peak=elapsed[-1],over=sum(v>3 for v in elapsed),
                mcy=sum(r[2] for r in data)/1e6,cpu=sum(r[3] for r in data)/1e4,
                switches=sum(r[4] for r in data),pool_mcy=sum(r[5] for r in data)/1e6,
                pool_cpu=sum(r[6] for r in data)/1e4,net=sum(r[7] for r in data),
                objects=sum(r[8] for r in data))


def timing(stamp):
    run,folder = receipt(stamp)
    log = read_check_console(folder).decode('utf-8-sig')
    result = payload(log,'PHYSICAL_RESULT ')
    stopped = result['failure']
    failed_solve = 'PHYSICAL_LIMIT ' in log or (bool(stopped) and stopped[4][0]=='timing')
    hz,mem,peak,data = safety.clocks(log,result['steps']+int(failed_solve))
    if run['physical_scenario']=='pile':
        require(data and all(r[0]==5+i for i,r in enumerate(data)), 'Missing cold pile solve')
        groups = {'opening':data[:1], 'matched':data[:54], 'prefix':data[:41],
                  'loaded':data[41:54], 'all':data}
    elif run['physical_scenario']=='ledge':
        require([r[0] for r in data[:20]]==list(range(5,25)), 'Missing cold ledge endpoint')
        groups = {'matched':data[:20], 'opening':data[:1], 'unchanged':data[1:13],
                  'corrected':data[13:20], 'all':data}
    else:
        require(data[901][0]==911,'Missing first endpoint')
        groups = {'matched':data[:902], 'corrected':data[897:902], 'opening':[data[0],data[842]],
                  'flat':data[1:842], 'far':data[843:902], 'all':data}
    for room,phase,first,end,*_ in result['cases']:
        if phase in ('wake','withdraw') and run['physical_scenario'] in ('ankle','ledge'):
            offset = 842 if room=='far_origin' else 0
            groups[room+'_'+phase] = data[offset+first:offset+end]
    return {name:metrics(group,hz) for name,group in groups.items() if group} | {
        'process':mem[1], 'engine':peak, 'contacts':result['contacts'],
        'support':run['ankle_support'] or run.get('ledge_support',False) or run.get('actor_impact',False)}


def verify_stop(stamp,again,case):
    from run_resident_contact_cases import read
    opt = dict(stopped=True,ankle=case=='matrix',edge=case=='matrix')
    pin,first,prior,before = read(stamp,case,'M',[],None,**opt)
    same,rerun,log,after = read(again,case,'M',[stamp],(stamp,),**opt)
    w = payload(prior,'PHYSICAL_LIMIT ')
    require(pin==same and first['observed_sha256']==rerun['observed_sha256']==rerun['reference_sha256'] and
            all(before[k]==after[k] for k in ('rows','bytes','steps','contacts','cases','failure')) and
            w==payload(log,'PHYSICAL_LIMIT '), 'Unmatched rejection or witness')
    failure = before['failure']
    room,tick,rows,frame,(index,(reason,step,member,gap)) = failure
    require(reason=='joint' and gap>=.08 and step==frame and [room,tick,index,frame]==
            [w[k] for k in ('room','tick','id','frame')], 'Wrong first failure')
    a = safety.anchors(w)[member]
    require(a[1]<.08 and a[2]==a[3]>=.08, 'Displaced or missing joint failure')
    for s in (prior,log):
        safety.clocks(s,before['steps']+1)
    print('Verified rejection',stamp,again,rows,'prior rows',room,tick,index,member,
          'scene and server mm',a[1]*1000,a[2]*1000,flush=True)


def check_saved():
    import json
    from itertools import zip_longest
    from run_resident_contact_cases import ROOT, CASES

    def ids(values):
        return ['20261218T'+token+'Z' for token in values.split()]

    def log(stamp):
        return read_check_console(receipt(stamp)[1]).decode('utf-8-sig')

    ankle = ids('105333891693 105352960490 105415376564 105432534601 105453282802 105511898154')
    ledge = ids('105535943102 105550628164 105612220886 105627713711 105645779187 105702109260')
    matrix = ids('060633837496 060807105052')
    impact = ids('105016456550 105032631155 105058339144 105112980055')
    views = ids('061019995479 061040626841 061146148595 061204364771')
    binding = receipt(impact[-1])[0]['fixed_inputs']['binding']['key']
    for scenario,series,n in (('compare',ankle,94304),('edge',ledge,47152)):
        safety.batch(scenario,series[:2],series[2:])
        prepared = reconstruct(series[3])
        require(sum(room['joints'] for room in prepared.values())==n, 'Missing joint samples')
        for s in series:
            run,_ = receipt(s)
            require(run['fixed_inputs']['binding']['key']==binding
                    and not run['actor_impact'], 'Different build or mixed response')
    verify_boot(ankle[0],'far_origin',{58:125.939})
    verify_boot(ankle[3],'far_origin',{58:61.431,62:121.564})
    verify_boot(ledge[0],'ledge',{15:41.061})
    verify_boot(ledge[3],'ledge',{15:80.340})
    verify_stop(*matrix,'matrix')
    original = payload(log(matrix[0]),'PHYSICAL_RESULT ')
    require(original['failure'][:4]==['pile',51,27482,6832] and
            original['failure'][4][1][:3]==['joint',6832,'Physical_LeftFoot'], 'Wrong matrix stop')
    safety.prefix((matrix[0],None,receipt(matrix[0])[0]['observed_sha256']),True,True)
    prior = reconstruct(matrix[0])
    require(list(prior)==CASES[:9] and all(dict(prior[k]['steps'])==dict.fromkeys(range(4),842)
            for k in CASES[:8]) and sum(prior[k]['joints'] for k in CASES[:8])==373848,
            'Incomplete prior rooms')
    for stamp in matrix:
        text = log(stamp)
        drops = [json.loads(v.split(' ',1)[1]) for v in text.splitlines() if v.startswith('PHYSICAL_DROP ')]
        require([p[:2] for p in drops]==[[k,i] for k in CASES[:8] for i in range(4)] and
                all(math.isfinite(p[2]) and p[2]>.06 for p in drops),'Incomplete matrix withdrawal')
        safety.support(text,True,CASES[:9],'S2+E2')
    verify_stop(*ids('060926342336 060940555994'),'pile')
    verify_impact_stopped(*impact)
    for num,trial in enumerate((ankle,ledge)):
        source,corrected = views[2*num:2*num+2]
        safety.view_pair([source,corrected],num==1)
        for actual,draw in ((trial[0],source),(trial[3],corrected)):
            require(all(a==b for a,b in zip_longest(rows(actual),rows(draw))),
                    'Final world differs from the photographed history')
    # The original rendered sheets stay with their local review archive.
    from retained_artifacts import Store, load_manifest, verify
    folder = ROOT/'reports/retained_artifacts'
    review = load_manifest(folder/'resident-joint-review-20261219.archive.json')
    meta = review['provenance']
    require(meta['owner']=='resident-joint' and meta['stage']=='review' and meta['scored'] is False,
            'Wrong joint review')
    store = Store(folder/'chunks')
    verify(review,store)
    images = 'issues/zombie-ragdoll-stability/images/'
    entry, = [f for f in review['files'] if f['path']==images+'manifest.json']
    manifest = json.loads(b''.join(store.get(chunk) for chunk in entry['chunks']))['images']
    for stamp,name in zip(views,('far-m','far-s2','ledge-m','ledge-e2'),strict=True):
        filename = 'resident-'+name+'.png'
        record, = [item for item in manifest if item['file']==filename]
        image, = [item for item in review['files'] if item['path']==images+filename]
        require(record['source']=='reports/checks/'+stamp+'/ankle.png' and
                image['sha256']==record['sha256']==receipt(stamp)[0]['views_sha256'], 'Changed visual evidence')
    print('Verified two scoped passes and the expected pile rejections. Collision gate remains closed.')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('stamps',nargs='*')
    parser.add_argument('--check',action='store_true',help='Audit the frozen reference and rejected cases offline')
    parser.add_argument('--reconstruct',action='store_true')
    parser.add_argument('--verify-stop',choices=('matrix','pile','impact'))
    args = parser.parse_args()
    if args.check:
        require(not args.stamps and not args.verify_stop and not args.reconstruct, 'Use --check alone')
        return check_saved()
    if not args.stamps:
        parser.error('Supply check IDs or use --check')
    if args.verify_stop:
        if args.verify_stop=='impact':
            require(len(args.stamps)==4 and not args.reconstruct, 'Expected two controls, M and H1')
            return verify_impact_stopped(*args.stamps)
        require(len(args.stamps)==2 and not args.reconstruct, 'Expected two receipts')
        return verify_stop(*args.stamps,args.verify_stop)
    for stamp in args.stamps:
        info = timing(stamp)
        print(stamp,'peak bytes',info['process'],info['engine'],'contacts',info['contacts'])
        for key,summary in info.items():
            if isinstance(summary,dict):
                print(key,{k:round(v,5) for k,v in summary.items()})
        if args.reconstruct:
            for room,row in reconstruct(stamp).items():
                print(room,sum(row['steps'].values()),row['joints'],row['peak'],row['ankle'])


if __name__ == '__main__':
    main()
