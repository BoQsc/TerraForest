# SPDX-License-Identifier: 0BSD
"""Check recorded pile, contact and wake reports without an engine or build."""
import argparse
from itertools import zip_longest
import json
import math
import struct

import analyze_resident_ankle as audit
import run_resident_contact_cases as cases
from run_resident_contact_cases import require, receipt, read_check_console, payload
from analyze_fixed_simulation import ENGINE

ROOMS = ('pile','ground_pile')
STEAM = ('steam',)*2
PRIVATE = ('control','control','control','tree','tree','control')
COUPLED = ('control','control','control','coupled','coupled','control')
PARTIAL = tuple('partial_'+m for m in COUPLED)
ISLAND = ('control','control','control','island','island','control')
ISLAND_WAKE = tuple('partial_'+m for m in ISLAND)
PROTOCOLS = {'tl1':PRIVATE, 'coupled':COUPLED, 'partial':PARTIAL,
             'island':ISLAND, 'island_wake':ISLAND_WAKE}
ACTIVE = ('tree','coupled','partial_coupled','island','partial_island')


def console(stamp):
    return read_check_console(receipt(stamp)[1]).decode('utf-8-sig')


def telemetry(log,mode):
    t=solver_report(log,mode)
    require(not t or t['fault']==0,'Engine rejected the solver')
    return t


def solver_report(log,mode):
    """Include the measured prefix of a rejected preparation for diagnosis only."""
    reports=[json.loads(line[len('TF_JOINT '):]) for line in log.splitlines() if line.startswith('TF_JOINT ')]
    if mode=='steam':
        require(not reports and 'TF_CONTACT_HISTORY ' not in log and 'PHYSICAL_PARTIAL ' not in log,
                'Private solver in Steam')
        return None
    require(len(reports)==1,'Expected a single solver report at engine shutdown')
    t=reports[0]
    if t['version']==3:
        import read_joint_island as island
        return island.report(log,t,mode)
    if t['version']==2:
        import read_joint_contact as jc
        return jc.report(log,t,mode)
    require(mode in ('control','tree') and 'TF_CONTACT_HISTORY ' not in log,'Wrong solver protocol')
    active=mode=='tree'
    require(t['version']==1 and t['fault'] in ((0,2) if active else (0,))
            and t['active']==int(active) and t['spaces']>0
            and 0<t['bytes']<256*1024, 'Invalid island or solver memory')
    counters=['frames','first','last','trees','peak_trees','interfaces','velocity','position','iterations','split']
    require(all(type(t[k]) is int and t[k]>=0 for k in counters) and len(t['ns'])==4 and
            all(type(n) is int and n>=0 for n in t['ns']), 'Invalid solve counts')
    for key in ('gap_in','gap_out','correction','pin_rate','centroid','rate_in','linear_error',
                'angular_error','energy_error'):
        require(math.isfinite(t[key]) and t[key]>=0, 'Non-finite solver observation')
    require(math.isfinite(t['work']) and t['work']<=0 and
            max(t['linear_error'],t['angular_error'],t['energy_error'])<1e-5,
            'Unbalanced impulse or kinetic projection')
    if not active:
        require(not any(t[k] for k in counters) and not any(t['ns']) and t['correction']==0,
                'Unexpected intervention in the reference')
        return t
    islands=t['iterations']//24
    require(0<t['frames']<=t['last']-t['first']+1 and 2<=t['peak_trees']<=8 and
            2*islands<=t['trees']<=t['peak_trees']*t['frames'] and t['interfaces']>=t['trees']-islands
            and t['peak_trees']+2*(t['frames']-1)<=t['trees']
            and t['velocity']==16*t['trees'] and t['position']==8*t['trees']
            and t['iterations']>=24*t['frames'] and t['iterations']%24==t['split']%24==0
            and t['split']<=t['iterations'] and all(t['ns']) and t['ns'][3]<=sum(t['ns'][:3]),
            'Unexercised or incomplete joint coupling')
    require(t['rate_in']>0 and t['work']<0 and 0<t['correction'] and 0<t['gap_in']
            and t['gap_out']<1e-5 and t['pin_rate']<1e-4
            and t['centroid']<1e-5, 'Failed internal factorization or positional consistency')
    return t


def settle_rejection(data):
    """Distinguish a closed settle phase from a partial, failing step."""
    stopped=data['failure']
    return bool(stopped and stopped[4] and stopped[4][0]=='settling')


def withdrawal_rejection(data):
    stopped=data['failure']
    return bool(stopped and stopped[4] and stopped[4][0]=='withdrawal')


def observations(data):
    # A joint violation interrupts the current step. The sleep check
    # runs after all eight actors have completed the final step.
    return data['steps']+int(bool(data['failure']) and
                             not (settle_rejection(data) or withdrawal_rejection(data)))


def verify_settle_rejection(data,log,room):
    case,tick,rows,frame,reason=data['failure']
    require(case==room and tick==data['steps']==722 and rows==data['rows']==5787
            and frame==tick+4 and len(reason)==3 and reason[0]=='settling'
            and type(reason[1]) is int and 0<=reason[1]<reason[2]==120
            and len(data['cases'])==1 and 'PHYSICAL_LIMIT ' not in log and 'PHYSICAL_DROP ' not in log
            and 'PHYSICAL_ROOM ' not in log, 'Invalid settle rejection')
    phase=data['cases'][0]
    linear=(2*20*8*1.8)**.5+4 if room=='pile' else 12
    require(len(phase)==8 and phase[:7]==[room,'settle',0,722,120,reason[1],data['contacts']]
            and data['contacts']>0 and len(phase[7])==4 and
            all(0<=v<limit for v,limit in zip(phase[7],(linear,120,2.5,.08))),
            'Unsafe or incomplete settling state')


def failure_witness(data,log,room):
    case,tick,rows,frame,reason=data['failure']
    require(case==room and tick==data['steps'] and rows==data['rows'] and frame==tick+5
            and len(reason)==2 and type(reason[0]) is int and 0<=reason[0]<8
            and reason[1][0] in ('joint','motion') and reason[1][1]==frame, 'Unexpected reference stop')
    w=payload(log,'PHYSICAL_LIMIT ')
    require([w[k] for k in ('room','tick','frame','id')]==[room,tick,frame,reason[0]]
            and w['generation']>0 and -999 not in w['peers'], 'Wrong failed actor')
    gaps=audit.safety.anchors(w)
    states=[audit.rig.vectors(m[-1],20) for m in w['members']]
    require(all(v[10:14]==v[14:18] for v in states),'Direct and server poses disagree')
    if reason[1][0]=='joint':
        gap=gaps[reason[1][2]]
        require(gap[2]==gap[3]>=.08 and reason[1][3]>=.08,'Missing unsafe joint')
    else:
        limit=(2*20*8*1.8)**.5+4 if room=='pile' and tick<722 else 12
        peaks=reason[1][2]
        measured=[max(math.hypot(*v[18]) for v in states),max(math.hypot(*v[19]) for v in states),
                  max(math.dist(v[14],states[0][14]) for v in states)]
        require(len(peaks)==4 and all(math.isfinite(x) for x in peaks) and
                any(p>=bound and math.isclose(x,p,rel_tol=1e-5)
                    for x,p,bound in zip(measured,peaks,(limit,120,2.5))),'Missing unsafe motion')
    list(audit.manifold(audit.rig.raw(w['contacts']),w['peers']))
    return w


def read(stamp,room,mode,seen,base,*,fallen=None):
    run,folder=receipt(stamp)
    log=read_check_console(folder).decode('utf-8-sig')
    data=payload(log,'PHYSICAL_RESULT ')
    stopped=bool(data['failure'])
    print(stamp,room,mode,data['failure'] or [r[-1][3]*1000 for r in data['cases']],
          'steps',data['steps'],'record bytes',data['bytes'],flush=True)
    cases.read(stamp,room,'M',seen,base,stopped=stopped,joint=mode,fallen=fallen)
    pin=run['fixed_inputs']
    require('PHYSICAL_SUPPORT ' not in log and 'PHYSICAL_IMPACT ' not in log
            and data['bytes']<=72*1024**2 and 'PHYSICAL_SPEEDS ' in log,'Wrong physics cell')
    require(run['engine_sha256']==(ENGINE if mode=='steam' else pin['joint_build']['build']['engine']),
            'Different executable')
    if mode!='steam':
        private=pin['joint_build']
        require(private['reference']==ENGINE and not private['scored'] and
                private['build']['engine']!=private['reference'] and private['budget']==4*1024**3,
                'Mismatched isolated build')
    if base:
        require((base[1],base[2])==(pin,run.get('reference_sha256')) and
                base[2]==run['observed_sha256'] and all(data[k]==base[3][k]
                for k in ('steps','rows','contacts','bytes','cases','failure')), 'Repeat mismatch')
    if settle_rejection(data):
        verify_settle_rejection(data,log,room)
    elif withdrawal_rejection(data):
        case,tick,rows,frame,reason=data['failure']
        require(case==room and tick==data['steps']==1082 and rows==data['rows'] and frame==tick+4
                and len(data['cases'])==3 and len(reason)==3 and type(reason[1]) is int and
                0<=reason[1]<8 and math.isfinite(reason[2]) and reason[2]<=.06
                and 'PHYSICAL_LIMIT ' not in log and 'PHYSICAL_ROOM ' not in log,
                'Invalid withdrawal rejection')
    elif stopped:
        w=failure_witness(data,log,room)
        if base:
            require(w==payload(console(base[0]),'PHYSICAL_LIMIT '),'Changed stopped solve')
    else:
        drops=[json.loads(line.split(' ',1)[1]) for line in log.splitlines() if line.startswith('PHYSICAL_DROP ')]
        require([v[:2] for v in drops]==[[room,i] for i in range(8)] and
                all(math.isfinite(v[2]) and v[2]>.06 for v in drops) and 'PHYSICAL_CAPACITY ' in log
                and len(data['cases'])==3 and data['steps']==1082, 'Lost withdrawal or phase')
    _,_,_,clock=audit.safety.clocks(log,observations(data))
    require(all(r[0]==5+i for i,r in enumerate(clock)), 'Missing cold solve or shifted frame')
    t=solver_report(log,mode)
    if t and t['version'] in (2,3):
        import read_joint_contact as jc
        if t['version']==3:
            import read_joint_island as island
            island.check_run(log,t,mode,room,data)
        else:
            jc.check_run(log,t,mode,room,data)
    if mode in ACTIVE:
        print('  solver',t,flush=True)
        require(t['first']>=clock[0][0] and t['last']<=clock[-1][0], 'Load outside the measured interval')
        if base:
            prior=telemetry(console(base[0]),mode)
            if t['version']==3:
                require(island.traversal_data(t)==island.traversal_data(prior),'Different island solve')
            else:
                require(all(t[k]==prior[k] for k in t if k!='ns'),'Changed solver traversal')
            if t['version'] in (2,3):
                require(jc.traversal(log)==jc.traversal(console(base[0])),'Changed active step')
    return run['reference'],pin,run['observed_sha256'],data


def first_change(control,trial):
    first=None
    count=0
    aligned=0
    for a,b in zip_longest(audit.rows(control),audit.rows(trial)):
        if a is None or b is None:
            break
        ra,step,k,u=audit.safety.key(a)
        rb,other,label,v=audit.safety.key(b)
        require((ra,step,k)==(rb,other,label),'Row coverage mismatch')
        aligned+=1
        if a==b:
            continue
        count+=1
        require(not (k in ('dormant','transfer') or k.startswith('geometry/')), 'Changed handoff')
        if first is None:
            require(k.startswith('solve/') and a[:u+32]==b[:v+32],'Changed actor identity')
            frame,generation=struct.unpack_from('<iii',a,u+12)[::2]
            pa,pb=audit.poses(a,u),audit.poses(b,v)
            index=next((i for i in range(len(pa)) if pa[i]!=pb[i]),None)
            first=dict(step=step,frame=frame,slot=int(k.split('/')[1]),generation=generation,
                       member=audit.NAMES[index//6] if index is not None else 'packet',
                       field=index%6 if index is not None else None,
                       before=pa[index] if index is not None else None,
                       after=pb[index] if index is not None else None)
    require(aligned>0 and first is not None, 'No observable loaded change')
    mode=receipt(trial)[0]['joint_solver']
    require(mode in ACTIVE and first['frame']>=solver_report(console(trial),mode)['first'],
            'Changed before coupling')
    return first,aligned,count


def batch(room,private,stamps,protocol='tl1'):
    require(protocol in PROTOCOLS and (private or protocol=='tl1') and
            (protocol not in ('partial','island_wake') or room=='ground_pile'),'Wrong fixture for protocol')
    modes=PROTOCOLS[protocol] if private else STEAM
    require(len(stamps)==len(set(stamps)) and 2<=len(stamps)<=len(modes),'Wrong repeat identities')
    references={}
    seen=[]
    for i,mode in enumerate(modes):
        base=references.get(mode)
        require(i<len(stamps),'Missing comparison run')
        stamp=stamps[i]
        row=read(stamp,room,mode,seen,base)
        if protocol!='tl1':
            version=3 if protocol in ('island','island_wake') else 2
            require(telemetry(console(stamp),mode)['version']==version,'Wrong solver generation')
            if mode not in ACTIVE:
                if protocol=='island_wake':
                    require(row[3]['failure']==['ground_pile',1037,8322,1042,
                            [6,['joint',1042,'Physical_RightHand',.173243075609207]]],
                            'Missing reference wrist stop')
                elif protocol=='island':
                    require((room=='ground_pile' and not row[3]['failure']) or
                            (room=='pile' and row[3]['steps']==53 and row[3]['failure'][4][1][:3]==
                             ['joint',58,'Physical_RightLeg']), 'Unexpected private reference')
                else:
                    require(not row[3]['failure'] or (room=='pile' and row[3]['failure'][4][1][0]=='joint'),
                            'Unstable private reference')
        require(all(v[1]==row[1] for v in references.values()),'Mixed inputs')
        seen.append(stamp)
        if not base:
            references[mode]=row
            if mode in ACTIVE and (not row[3]['failure'] or settle_rejection(row[3])
                                   or withdrawal_rejection(row[3])):
                print('  first change',first_change(seen[0],stamp),flush=True)
            result=audit.reconstruct(stamp)
            if settle_rejection(row[3]):
                require(result[room]['joints']==722*8*14 and result[room]['peak'][0]<80,
                        'Incomplete or unsafe settled prefix')
            require(list(result)==[room] and (row[3]['failure'] or result[room]['joints']==1082*8*14),
                    'Incomplete independent reconstruction')
            print('  prior or completed joint distances',result[room]['joints'],result[room]['peak'],flush=True)
        if mode in ACTIVE and (row[3]['failure'] or solver_report(console(stamp),mode)['fault']):
            require(len(stamps)==len(seen),'Work after a rejection')
            print('REJECTED',room,*seen,flush=True)
            return False
    print('Verified',room,'private' if private else 'steam',*seen,flush=True)
    return True


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('room',choices=ROOMS)
    parser.add_argument('engine',choices=('steam','private','coupled','partial','island','island_wake'))
    parser.add_argument('--verify',nargs='+',required=True)
    args=parser.parse_args()
    private=args.engine!='steam'
    protocol=args.engine if args.engine in PROTOCOLS else 'tl1'
    passed=batch(args.room,private,args.verify,protocol)
    if not passed:
        raise SystemExit(1)


if __name__=='__main__':
    main()
