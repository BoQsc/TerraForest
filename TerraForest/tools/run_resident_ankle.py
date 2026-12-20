# SPDX-License-Identifier: 0BSD
"""Replay saved joint, ledge and view evidence, including the safety stops."""
import argparse
import json
import math
import struct
from compression import zstd

import run_resident_contact_cases as cases
from check_resident_physics import anchors, rig
from run_resident_contact_cases import require, receipt, read_check_console, payload

ORIGINAL = '20261217T200751534417Z'
FAILED = ['far_origin',59,3626,911,[2,['joint',911,'Physical_LeftFoot',.0821208208799362]]]


def clocks(log, n):
    hz, mem, peak, blob = payload(log,'PHYSICAL_CLOCK ')
    raw = zstd.decompress(rig.raw(blob))
    require(hz>0 and len(mem)==4 and mem[1]>=mem[0]>0 and peak>0 and len(raw)==n*72, 'Incomplete clock')
    rows = list(struct.iter_unpack('<9q',raw))
    require(all(r[1]>0 and min(r[2:7])>=0 for r in rows) and
            all(a[0]<b[0] for a,b in zip(rows,rows[1:])), 'Invalid step time')
    return hz,mem,peak,rows


def replay(stamp, case, enabled, history, base):
    run,folder = receipt(stamp)
    log = read_check_console(folder).decode('utf-8-sig')
    result = payload(log,'PHYSICAL_RESULT ')
    stopped = bool(result['failure'])
    print(stamp,case,'support' if enabled else 'original',result['steps'],'steps',
          'stop '+str(result['failure'])[:240] if stopped else 'complete',flush=True)
    parsed = cases.read(stamp,case,'M',history,base,stopped=stopped,ankle=enabled,edge=case=='matrix')
    if stopped:
        require(not enabled and case=='ankle' and result['failure'][:4]==FAILED[:4]
                and result['failure'][4][0]==2 and result['failure'][4][1][:3]==FAILED[4][1][:3]
                and abs(result['failure'][4][1][3]-FAILED[4][1][3])<1e-12
                and result['steps']==901 and result['rows']==3626, 'Unexpected first failure')
        require(anchor_gap(payload(log,'PHYSICAL_LIMIT '),59)>=.08, 'Unconfirmed stopped solve')
        parsed = (run['reference'],run['fixed_inputs'],run['observed_sha256'],result)
    else:
        require(enabled, 'The unchanged control no longer fails as recorded')
        drops = [json.loads(r.split(' ',1)[1]) for r in log.splitlines() if r.startswith('PHYSICAL_DROP ')]
        require([(row[0],row[1]) for row in drops] ==
                [(r[0],i) for r in result['cases'] if r[1]=='withdraw' for i in range(r[4]//15)]
                and all(math.isfinite(r[2]) and r[2]>.06 for r in drops), 'Lost a support withdrawal')
    if base:
        require(parsed[:3]==base[:3] and run['reference_sha256']==base[2] and
                all(result[k]==base[3][k] for k in ('rows','bytes','steps','contacts','cases','failure')),
                'Unmatched reference')
    points = [json.loads(r.split(' ',1)[1]) for r in log.splitlines() if r.startswith('PHYSICAL_ANKLE ')]
    require([p['tick'] for p in points]==([54,55,58] if stopped else [54,55,58,59]),'Missing ankle samples')
    gaps = [anchor_gap(p,p['tick']) for p in points]
    require(max(gaps)<.08,'Unsafe direct state')
    hz,mem,peak,rows = clocks(log,result['steps']+int(stopped))
    require(rows[901][0]==911,'Displaced solve')
    print('  ankle mm',[round(v*1000,4) for v in gaps],'contacts',result['contacts'],
          'peak bytes',mem[1],peak,'QPC Hz',hz,flush=True)
    return parsed


def anchor_gap(w,tick):
    require([w[k] for k in ('room','tick','id','frame','generation','pose')]==
            ['far_origin',tick,2,852+tick,98,'Zombie_Attack_Both'],'Wrong witness')
    for member in w['members']:
        raw = rig.raw(member[5])
        require(raw[120:168]==raw[168:216], 'Physics server and direct pose differ')
    return anchors(w)['Physical_LeftFoot'][3]


def unpack_rows(blob, matrix=False):
    """Expand known recordings. Compare world data independently of raw enumeration."""
    offset = 0
    while offset < len(blob):
        size,n = struct.unpack_from('<II',blob,offset)
        offset += 8
        require(4 <= size <= (2 if matrix else 1)*2**20 and 0<n<=2*2**21 and offset+n<=len(blob),
                'Invalid frame length')
        block = zstd.decompress(blob[offset:offset+n])
        require(len(block)==size,'Truncated frame')
        offset += n
        pos = 0
        while pos < size:
            length = size
            if matrix:
                length, = struct.unpack_from('<I',block,pos)
                pos += 4
            require(4<=length<=2**20 and pos+length<=size,'Invalid row length')
            extra, = struct.unpack_from('<I',block,pos+length-4)
            require(extra%4==0 and extra<=length-4,'Bad enumeration trailer')
            yield block[pos:pos+length-4-extra]
            pos += length


def key(raw):
    def string(pos):
        typ,n = struct.unpack_from('<II',raw,pos)
        require(typ==4 and n<96,'Bad row key')
        end = pos+8+n
        return raw[pos+8:end].decode(),(end+3)&~3
    require(struct.unpack_from('<II',raw,0)==(28,4),'Bad row')
    room,u = string(8)
    kind,tick = struct.unpack_from('<Ii',raw,u)
    require(kind==2 and tick>=0,'Bad solve')
    label,at = string(u+8)
    return room,tick,label,at


def prefix(base, enabled, matrix):
    """A changed response cannot retroactively replace a valid earlier solve."""
    original = cases.recording(ORIGINAL,receipt(ORIGINAL)[0]['observed_sha256'])
    rows = unpack_rows(cases.recording(base[0],base[2]),matrix)
    same = changed = 0
    first = None
    for old in unpack_rows(original):
        new = next(rows,None)
        require(new is not None, 'Short reference')
        if new == old:
            same += 1
            continue
        room,tick,k,pos = key(old)
        require(enabled and room=='far_origin' and 55<=tick<=58 and k=='solve/2'
                and key(new)==(room,tick,k,pos), f'Unauthorised difference {room} {tick} {k}')
        # Direct states follow the same frame and generation.
        require(old[:pos+32]==new[:pos+32], 'Wrong actor or tick at response')
        if not first:
            first = (room,tick,k)
        changed += 1
    require(same+changed==3626 and (not enabled or first==('far_origin',55,'solve/2')),
            'Wrong first affected step')
    print('  historic prefix',same,'identical',changed,'corrected actor rows, first',first,flush=True)


def support(log, enabled, rooms, version):
    lines = [json.loads(row.split(' ',1)[1]) for row in log.splitlines() if row.startswith('PHYSICAL_SUPPORT ')]
    require([label for label,_ in lines]==(rooms if enabled else []), 'Wrong support mode')
    for label,s in lines:
        require(s['version']==version and s['tests']>0 and s['energy_change']<=0 and
                0<=s['contacts']<=s['traps'] and 4*s['contacts']<=s['impulses']<=30*s['contacts']
                and 2*s['contacts']<=s['rays']<=2*s['traps'], 'Invalid support counts')
        if label=='flat':
            require(s['contacts']==0, 'Unnecessary flat response')
        if label=='far_origin':
            require(s['first'][:3]==[907,98,4] and min(s['first'][3:5])>0 and s['first'][5]<0
                    and min(s['first'][6:])>0 and s['energy_change']<0
                    and s['impulses']==30*s['contacts'], 'Wrong first response')
        if version=='E2':
            require(label=='ledge' and len(rooms)==1 and s['edge'][2]==s['contacts']>0 and
                    s['edge'][1]>=s['edge'][2] and math.isclose(s['edge'][0],.02,abs_tol=1e-8) and
                    s['support'][0]>=s['support'][1]>0 and s['support'][2:4]==[166,131],
                    'Wrong cold ledge or sleeping support review')
        print('  support',label,'tests',s['tests'],'contacts',s['contacts'],'impulses',s['impulses'],
              'first',s['first'][:3],flush=True)


def ledge_result(stamp,enabled,seen,base):
    run,folder = receipt(stamp)
    log = read_check_console(folder).decode('utf-8-sig')
    result = payload(log,'PHYSICAL_RESULT ')
    stop = bool(result['failure'])
    print('ledge',stamp,result['steps'],result['failure'] or 'complete',flush=True)
    parsed = cases.read(stamp,'ledge','M',seen,base,stopped=stop,edge=enabled)
    faces = [json.loads(row.split(' ',1)[1]) for row in log.splitlines() if row.startswith('PHYSICAL_FACE ')]
    require([row[0] for row in faces] in (list(range(18,min(22,result['steps']))),
                                          list(range(17,min(22,result['steps'])))) and faces,
            'Incomplete cold support diagnostics')
    clocks(log,result['steps']+int('PHYSICAL_LIMIT ' in log))
    require(stop != enabled, 'The unchanged case must reproduce the defect and the correction must pass')
    if stop:
        from analyze_resident_ankle import ledge_stop
        witness = ledge_stop(stamp)
        require('PHYSICAL_SUPPORT ' not in log and witness[0][3]>.08 and faces[-1][1][:2]==[-2,0],
                'Different control failure')
        hit,n = rig.vectors(faces[-1][1][2],2)
        require(abs(hit[1]-2)<1e-5 and n[1]>.99, 'Cold query did not find the upper face')
        parsed = (run['reference'],run['fixed_inputs'],run['observed_sha256'],result)
    else:
        support(log,True,['ledge'],'E2')
        profile = payload(log,'PHYSICAL_SUPPORT ')[1]
        onset = profile['edge'][3]-5
        require(0<onset<19 and profile['edge'][4:]==[32,4], 'Missing ledge response before crossing')
        if not base:
            old = '20261218T055058012015Z'
            ctrl = unpack_rows(cases.recording(old,receipt(old)[0]['observed_sha256']))
            after = unpack_rows(cases.recording(stamp,parsed[2]))
            changed = []
            for raw in ctrl:
                new = next(after)
                if new!=raw:
                    room,t,k,at = key(raw)
                    require(room=='ledge' and onset<=t<=18 and k=='solve/0'
                            and raw[:at+32]==new[:at+32], 'Difference outside exposed support')
                    changed.append(t)
            require(changed and changed[0]==onset, 'Wrong first affected actor or solve')
            print('  first response',onset,'changed actor rows',len(changed))
            e1 = '20261218T055522288977Z'
            previous = unpack_rows(cases.recording(e1,receipt(e1)[0]['observed_sha256']))
            actual = unpack_rows(cases.recording(stamp,parsed[2]))
            first = None
            for raw in previous:
                new = next(actual)
                room,t,k,at = key(raw)
                if k=='settle':
                    break
                if raw!=new:
                    require(room=='ledge' and t>=161 and k=='solve/3' and key(new)==(room,t,k,at)
                            and raw[:at+32]==new[:at+32], 'Difference outside sleeping ledge review')
                    first = first or t
            require(first==161, 'Changed wake onset')
            print('  first changed support review',first,flush=True)
    if base:
        require(base[:3]==parsed[:3] and run['reference_sha256']==parsed[2]
                and all(result[k]==base[3][k] for k in ('rows','bytes','steps','contacts','cases','failure')),
                'Unmatched cold controls')
        prior = read_check_console(receipt(base[0])[1]).decode('utf-8-sig')
        require([r for r in prior.splitlines() if r.startswith(('PHYSICAL_FACE ','LEDGE_PAIR '))]==
                [r for r in log.splitlines() if r.startswith(('PHYSICAL_FACE ','LEDGE_PAIR '))],
                'Unstable ledge query')
    return parsed


def view_pair(stamps, ledge):
    """Actual game draws. Confirm every authoritative row against its protected headless history."""
    from itertools import zip_longest
    require(len(stamps)==2 and len(set(stamps))==2, 'Expected one original and one corrected draw witness')
    seen = []
    previous = None
    case = 'ledge' if ledge else 'ankle'
    sources = (('20261218T060105089518Z','20261218T060154538750Z') if ledge else
               ('20261218T054047933969Z','20261218T054130990478Z'))
    for i,source in enumerate(sources):
        stamp = stamps[i]
        run,folder = receipt(stamp)
        cases.read(stamp,case,'M',seen,None,stopped=not i,review=True,
                   ankle=bool(i) and not ledge,edge=bool(i) and ledge)
        require(run.get('views_sha256'), 'Unverified render')
        if (folder/'ankle.png').is_file():
            require(cases.digest(folder/'ankle.png')==run['views_sha256'], 'Changed contact sheet')
        else:
            manifest = cases.load_manifest(folder/'homestead.archive.json')
            require(any(f['path']=='ankle.png' and f['sha256']==run['views_sha256'] for f in manifest['files']),
                    'Missing contact sheet')
        log = read_check_console(folder).decode('utf-8-sig')
        view = payload(log,'PHYSICAL_VIEWS ')
        ticks = [4,5,6,53,54,55,56,57,58,59]+([60,61,62,63,64,481,483,721,723,841] if i else [])
        if ledge:
            ticks = [3,4,5,11,12,13,14,15,16,19]+([20,21,22,160,161,481,483,721,723,841] if i else [])
        require([v[0] for v in view]==ticks and all(r[1]==(5 if ledge else 852)+r[0] for r in view),
                'Unexpected render cadence')
        before,where = receipt(source)
        headless = payload(read_check_console(where).decode('utf-8-sig'),'PHYSICAL_RESULT ')
        trial = payload(log,'PHYSICAL_RESULT ')
        require(all(headless[k]==trial[k] for k in ('rows','steps','contacts','cases','failure')), 'Gameplay changed under render')
        controls = unpack_rows(cases.recording(source,before['observed_sha256']))
        actual = unpack_rows(cases.recording(stamp,run['observed_sha256']))
        require(all(a==b for a,b in zip_longest(controls,actual)), 'Different rendered world')
        if previous:
            require(previous[0]==run['fixed_inputs'] and all(a[:3]==b[:3] for a,b in zip(previous[1][:(5 if ledge else 6)],view)),
                    'Camera or scene mismatch before response')
        previous = (run['fixed_inputs'],view)
        print(stamp,'matched',trial['rows'],'rows and drew',len(view),'steps',run['views_sha256'],flush=True)
        seen.append(stamp)


def impact(log, rooms):
    lines = [json.loads(row.split(' ',1)[1]) for row in log.splitlines() if row.startswith('PHYSICAL_IMPACT ')]
    require([label for label,s in lines]==rooms, 'Missing impact evidence')
    for label,s in lines:
        require(s['version']=='H1' and 0<s['bytes']<=96*1024 and 0<=s['peak']<=960 and
                0<=s['loaded']<=s['scanned'] and 0<=s['responses']<=s['jobs'] and
                s['energy']<=0 and math.isfinite(s['energy']) and math.isfinite(s['error'])
                and s['writes']%30==0 and 30*s['responses']<=s['writes']<=480*s['responses'],
                'Invalid actor impact audit')
        linear,angular,limited,blocked,fraction = s['delivery']
        require(not s['failure'] and 0<=blocked<=limited and linear>0 and angular>0 and 0<=fraction<=1,
                'Failed physical delivery')
        if label=='pile':
            require(s['responses']>0 and s['energy']<0 and s['first'][3]**2>=2*20*1.74 and
                    fraction>0 and s['first'][1]!=s['first'][2], 'Missing heavy interface')
        elif label!='ground_pile':
            require(s['responses']==s['writes']==0, 'Response outside pile')
        print('  impact',label,'first',s['first'],'responses',s['responses'],'writes',s['writes'],
              'energy',round(s['energy'],4),flush=True)
    return dict(lines)


def pile_prefix(stamp,enabled,first):
    """The loaded pair at 38 produced no residual pressure. All 338 original rows through 40 must match."""
    old = '20261218T060926342336Z'
    ctrl = unpack_rows(cases.recording(old,receipt(old)[0]['observed_sha256']),True)
    after = unpack_rows(cases.recording(stamp,receipt(stamp)[0]['observed_sha256']),True)
    identical = 0
    change = None
    for raw in ctrl:
        new = next(after,None)
        if new!=raw:
            room,t,k,at = key(raw)
            require(enabled and new is not None and room=='pile' and identical==338 and t==41 and k=='solve/0'
                    and raw[:at+32]==new[:at+32] and first[0]==46 and set(first[1:3])=={32,131},
                    'Changed history before the first loaded pair')
            change = (t,k)
            break
        identical += 1
    require(bool(change)==enabled and (enabled or identical==438 and next(after,None) is None),
            'Wrong cold pile prefix')
    print('  pile prefix',identical,'identical rows, first change',change,flush=True)


def pile_result(stamp,enabled,seen,base,*,diagnose=False):
    from analyze_resident_ankle import verify_stop
    run,folder = receipt(stamp)
    log = read_check_console(folder).decode('utf-8-sig')
    data = payload(log,'PHYSICAL_RESULT ')
    stopped = bool(data['failure'])
    print(stamp,'H1' if enabled else 'pile control',data['steps'],data['failure'] or 'complete',flush=True)
    cases.read(stamp,'pile','M',seen,base,stopped=stopped,heavy=enabled)
    clocks(log,data['steps']+int('PHYSICAL_LIMIT ' in log))
    require('PHYSICAL_SUPPORT ' not in log, 'Unexpected ankle response in cold pile')
    if 'PHYSICAL_SPEEDS ' in log:
        limits = payload(log,'PHYSICAL_SPEEDS ')
        require(len(limits)==2 and all(v>0 and math.isfinite(v) for v in limits),'Missing engine speed limits')
        print('  pile limits',limits,flush=True)
    report = impact(log,['pile'] if enabled else [])
    if not base:
        pile_prefix(stamp,enabled,report['pile']['first'] if enabled else None)
    if base:
        require(base[1]==run['fixed_inputs'] and base[2]==run['observed_sha256']==run['reference_sha256'] and
                all(data[k]==base[3][k] for k in ('rows','bytes','steps','contacts','cases','failure')),
                'Changed cold pile control')
        if not enabled and seen==[base[0]]:
            verify_stop(base[0],stamp,'pile')
    if not enabled:
        require(data['failure'][:4]==['pile',53,438,58] and data['failure'][4][0]==4
                and data['failure'][4][1][:3]==['joint',58,'Physical_RightLeg']
                and anchors(payload(log,'PHYSICAL_LIMIT '))['Physical_RightLeg'][3]>=.08,
                'Wrong cold pile rejection')
    elif stopped:
        require(diagnose,'H1 rejected at the first failed check. Stop this response.')
    else:
        drops = [json.loads(r.split(' ',1)[1]) for r in log.splitlines() if r.startswith('PHYSICAL_DROP ')]
        require([r[:2] for r in drops]==[['pile',i] for i in range(8)] and all(r[2]>.06 for r in drops),
                'Missing pile withdrawal')
    return run['reference'],run['fixed_inputs'],run['observed_sha256'],data


def batch(kind,controls,stamps):
    if kind in ('views','ledge-views'):
        require(not controls, 'The views have their own fixed controls')
        return view_pair(stamps,kind=='ledge-views')
    case = {'pile':'pile','impact':'pile','matrix':'matrix','ledge':'ledge','edge':'ledge'}.get(kind,'ankle')
    pattern = {'controls':'MM','compare':'MSSM','matrix':'SS','ledge':'MM','edge':'MEEM',
               'pile':'MM','impact':'MHHM'}[kind]
    require(bool(controls)==(kind in ('compare','edge','impact')), 'Comparison requires two rejected originals')
    def check(stamp,enabled,seen,base):
        if case=='pile':
            return pile_result(stamp,enabled,seen,base)
        if case=='ledge':
            return ledge_result(stamp,enabled,seen,base)
        return replay(stamp,case,enabled,seen,base)
    references = {}
    if controls:
        require(len(set(controls))==2, 'Repeated control')
        references[False] = check(controls[0],False,[],None)
        check(controls[1],False,controls[:1],references[False])
    require(len(stamps)==len(pattern) and len(set(stamps))==len(pattern)
            and not set(controls or []) & set(stamps), 'Reused receipt')
    seen = []
    for i,c in enumerate(pattern):
        enabled = c!='M'
        base = references.get(enabled)
        stamp = stamps[i]
        row = check(stamp,enabled,seen,base)
        if case in ('ankle','matrix'):
            if not base:
                prefix(row,enabled,case=='matrix')
            support(read_check_console(receipt(stamp)[1]).decode('utf-8-sig'),enabled,
                    cases.CASES if case=='matrix' else cases.CASES[:2], 'S2+E2' if case=='matrix' else 'S2')
        require(all(b[1]==row[1] for b in references.values()), 'Unmatched inputs')
        references[enabled] = row
        seen.append(stamp)
    print('Verified',kind,*seen,flush=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('kind',choices=('controls','compare','matrix','ledge','edge','views','ledge-views','pile','impact'))
    parser.add_argument('--controls',nargs=2)
    parser.add_argument('--verify',nargs='+',required=True)
    args = parser.parse_args()
    batch(args.kind,args.controls,args.verify)


if __name__ == '__main__':
    main()
