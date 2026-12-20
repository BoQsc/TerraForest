# SPDX-License-Identifier: 0BSD
"""Check archived encounters and reproduce the first stopped reference offline."""
import argparse
import hashlib
import json
import re

from analyze_resident_first_use import HERE as ROOT, FIXTURE
from analyze_resident_recovery import FIXED, QUIET, require, payload
from retained_artifacts import digest, read_check_console, Store, load_manifest

FOLDER = ROOT/'.build/resident_physics'
STAMP = r'\d{8}T\d{12}Z'
CASES = ['flat','far_origin','slope','stairs','rubble','corner','ledge','severed','pile','ground_pile']


def receipt(stamp):
    require(re.fullmatch(STAMP, stamp), "Expected a check ID")
    where = ROOT/'reports/checks'/stamp
    return json.loads((where/'run.json').read_bytes()), where


def read(stamp, case, cell, history, base, *, stopped=False, ankle=False, edge=False, review=False, heavy=False,
         joint=None,fallen=None):
    run, folder = receipt(stamp)
    result, pin = run['result'],run['fixed_inputs']
    source = base[0] if base else stamp
    require(run['utc'] == stamp and run['scope'] == FIXTURE and run['physical_scenario'] == case
            and run['previous'] == history and run['reference'] == source and run['contact_cell'] == cell
            and run['mode'] == 'M' and run['verified_after'] and result['passed'] is (not stopped)
            and result['exit_code'] == int(stopped) and len(result['process_observer']['rows']) >= 2
            and not result['diagnostics'] and result['private_desktop'] and result['runtime_slot']['qualified']
            and not run['persistent'] and run['headless'] is (not review) and result['process_observer']['passed']
            and run.get('joint_views',False) is review
            and all(row[1:3] == [1,QUIET] for row in result['process_observer']['rows']),
            "Wrong protected process or schedule")
    cmd = run['command']
    flags = [*FIXED, '--tf-resident-recovery', '--tf-resident-authority', '--authority-route', '--tf-first-use',
             '--rig-evidence', '--tf-resident-model', '--contact-proof']
    if cell != 'M':
        flags.append('--tf-contact-construction' if cell == 'C' else '--tf-contact-registration')
    require(run.get('joint_solver')==joint,'Different solver selection')
    if joint is not None:
        require(joint in ('steam','control','tree','coupled','partial_control','partial_coupled',
                          'island','partial_island')
                and case in ('pile','ground_pile') and
                cell=='M' and not any((edge,ankle,heavy,review)) and (joint!='steam')==('joint_build' in pin)
                and 'joint_fixture' in pin, 'Wrong joint isolation')
        if joint!='steam':
            flags.append('--tf-joint-probe')
        if joint=='tree':
            flags.append('--tf-joint-load')
        if joint in ('coupled','partial_coupled'):
            flags.append('--tf-joint-contact')
        if joint in ('island','partial_island'):
            flags.append('--tf-joint-island')
        if joint.startswith('partial_'):
            require(case=='ground_pile','Wrong partial-wake room')
            flags.append('--tf-partial-wake')
    if case in ('ankle','matrix','ledge','pile','ground_pile'):
        require(cell=='M' and run['ankle_support'] is ankle and run.get('ledge_support',False) is edge, 'Wrong reference physics')
        if ankle:
            flags.append('--tf-ankle-support')
        if edge:
            flags.append('--tf-ledge-support')
        require(run.get('actor_impact',False) is heavy, 'Wrong actor impact selection')
        if heavy:
            require(case in ('pile','matrix'), 'Unexpected actor impact input')
            flags.append('--tf-actor-impact')
    require(run.get('fallen_pieces')==fallen,'Different fallen character definition')
    if fallen is not None:
        require(fallen in (33,45) and joint=='steam' and run.get('fallen_check')==case,'Wrong stock rig')
        flags.append('--fallen-rig='+str(fallen))
        if fallen==33:
            flags.append('--tf-paired-hand')
    flags.append('--physical-cases='+case+'/'+source+'/'+('read' if base else 'record'))
    display = ['--headless']
    if review:
        require(result['isolated_render'] and not base and cell=='M' and case in ('ankle','ledge'),
                'Wrong isolated observer')
        display = ['--windowed','--resolution','384x336']
        flags.extend(['--joint-views','--isolated-render'])
    prefix = ['--path',str(ROOT),'--log-file',str(folder/'engine.log'),*display,'--fixed-fps',
              '60','--script','res://tests/resident_first_use.gd','--','--temporary']
    temp = re.fullmatch(r'--world-slot=check_([0-9a-f]{32})',cmd[len(prefix)+1])
    require(cmd[1:1+len(prefix)] == prefix
            and temp and cmd[len(prefix)+2:] == ['--derived-cache=user://resident_first_use_'+temp[1],
                                       '--check-evidence-dir='+str(folder),*flags] and not run['packaged']
            and run['engine_sha256']==pin['engine'] and run['test_sha256']==pin['resident']['tests/resident_first_use.gd']
            and result['launch_inputs']['scheme']==QUIET and
            result['launch_inputs']['sha256'] == hashlib.sha256(json.dumps(pin,sort_keys=True).encode()).hexdigest(),
            "Changed launch inputs")
    log = read_check_console(folder).decode('utf-8-sig')
    data = payload(log,'PHYSICAL_RESULT ')
    require(data['cell']==cell and data['suite']==case and bool(data['failure'])==stopped and
            'PHYSICAL_CASES passed='+str(not stopped).lower() in log and
            bool(data['permutations'])==bool(data['first_permutation']), 'Missing completion or raw-order audit')
    if stopped:
        require(cell=='M' and case in ('stress','ankle','matrix','ledge','pile','ground_pile'), 'Only diagnose a stopped reference')
        return pin,run,log,data
    rooms = [json.loads(r.removeprefix('PHYSICAL_ROOM ')) for r in log.splitlines() if r.startswith('PHYSICAL_ROOM ')]
    if 'PHYSICAL_CAPACITY ' in log:
        capacities = [json.loads(r.split(' ',1)[1]) for r in log.splitlines() if r.startswith('PHYSICAL_CAPACITY ')]
        require([c[0] for c in capacities]==[r[0] for r in rooms] and
                all(0<size<=108824 and 0<peak<limit==960 for _,size,peak,limit in capacities),
                'Missing or unsafe resident observation capacity')
    expected = {'encounter':['full','growing'], 'ankle':CASES[:2], 'ledge':['ledge'], 'pile':['pile'],
                'ground_pile':['ground_pile']}.get(case,CASES)
    require([r[0] for r in rooms] == expected and data['steps'] == sum(r[-1] for r in rooms)
            and data['steps'] == {'encounter':36,'ankle':1684,'ledge':842,'pile':1082,'ground_pile':1082}.get(case,8900) and data['rows'] > data['steps']
            and data['contacts'] == sum(r[6] for r in data['cases']) and data['contacts']>0
            and 0 < data['bytes'] <= 120*2**20, "Lost physical case or frame")
    for label,n,pieces,bound,prepared,fallback,queries,hulls,streams,members,released,ticks in rooms:
        pile = label in ('pile','ground_pile')
        burst = case=='encounter'
        require(n == released == (16 if burst else 8 if pile else 4) and ticks == (18 if burst else 1082 if pile else 842)
                and pieces == (fallen or 45)*n-39*(label=='severed') and
                bound == (6 if label=='growing' and cell!='C' else n) and
                prepared == (pieces if cell=='C' else 0 if label=='severed' else (fallen or 45)*bound) and
                fallback == (n if label=='severed' and cell!='C' else n-bound) and queries == 15+prepared
                and streams == (hulls if cell=='C' else 0) and members == (15*n if cell=='R' else 0),
                f"{label} registration, reservation or release missing")
        phases = [r for r in data['cases'] if r[0]==label]
        spans = [('burst',18)] if burst else [('settle',722 if pile else 482),('wake',240),('withdraw',120)]
        begin = 0
        for (_,phase,start,end,bodies,asleep,points,peaks),(name,length) in zip(phases,spans,strict=True):
            linear = (2*20*8*1.8)**.5+4 if name=='settle' and label=='pile' else 12
            require(phase==name and start==begin and end==start+length and bodies==15*n
                    and 0<=asleep<=bodies and (name!='settle' or asleep==bodies) and points>0
                    and all(0<=v<limit for v,limit in zip(peaks,(linear,120,2.5,.08),strict=True)),
                    'Incomplete or unsafe phase')
            begin = end
    if base:
        require(pin == base[1] and run['observed_sha256'] == run['reference_sha256'] == base[2] and
                all(data[k] == base[3][k] for k in ('rows','bytes','steps','contacts','cases')), "Unmatched controls")
    print(stamp,cell,data['steps'],'steps',data['rows'],'rows',data['contacts'],'contacts',data['bytes'],'bytes',flush=True)
    return source,pin,run['observed_sha256'],data


def recording(stamp, expected):
    path = FOLDER/(stamp+'.bin')
    if path.is_file():
        require(path.stat().st_size <= 120*2**20, 'Oversized recording')
        body = path.read_bytes()
    else:
        folder = ROOT/'reports/retained_artifacts'
        manifest = load_manifest(folder/('resident-physical-record-'+stamp+'.archive.json'))
        entry, = manifest['files']
        require(manifest['provenance']['capture'] == stamp and entry['path'] == path.name and
                0 < entry['bytes'] <= 120*2**20 and entry['sha256'] == expected, 'Wrong recording')
        store = Store(folder/'chunks')
        body = b''.join(store.get(chunk) for chunk in entry['chunks'])
    require(hashlib.sha256(body).hexdigest() == expected, 'Changed recording')
    return body


def previous_poses(body, row_count, room, tick, slot, frame, generation):
    """Read the exact last completed poses using Godot's little-endian Variant encoding."""
    from compression import zstd
    from struct import pack, unpack_from
    def string(value):
        raw = value.encode()
        return pack('<II',4,len(raw))+raw+b'\0'*(-len(raw)%4)
    head = (pack('<II',28,4)+string(room)+pack('<II',2,tick-1)+string('solve/'+str(slot))+
            pack('<IIIIIIII',28,7,2,frame-1,2,generation,36,90))
    cursor = 0
    found = []
    for _ in range(row_count):
        n,k = unpack_from('<II',body,cursor)
        cursor += 8
        require(0 < n <= 2**20 and 0 < k <= 2**21 and cursor+k <= len(body), 'Bad recorded row')
        row = zstd.decompress(body[cursor:cursor+k])
        cursor += k
        require(len(row)==n, 'Truncated row')
        if row.startswith(head):
            found.append(row[len(head):len(head)+90*12])
    require(cursor==len(body) and len(found)==1, 'Wrong stopping boundary')
    return found[0]


def confirm(stamp, repeated):
    """Diagnose a stopped control. A reproduced failure is never a passing control."""
    from check_resident_physics import BONES, rig, anchors
    pin, first, _, before = read(stamp,'stress','M',[],None,stopped=True)
    again, replay, log, after = read(repeated,'stress','M',[stamp],(stamp,),stopped=True)
    observer = 'tests/resident_contact_cases.gd'
    for key in ('cases','contacts','steps','rows','bytes','failure'):
        require(before[key] == after[key], 'First failure changed')
    pin['resident'][observer] = again['resident'][observer]
    require(pin == again and first['observed_sha256'] == replay['reference_sha256'] == replay['observed_sha256'],
            'Changed game, launch or reference')
    body = recording(stamp,first['observed_sha256'])
    require(len(body)==before['bytes'], 'Not at the end of the record')
    room,tick,rows,frame,(slot,reason) = before['failure']
    what,at,member,gap = reason
    w = payload(log,'PHYSICAL_LIMIT ')
    require(what=='joint' and at==frame and gap >= .08 and rows==before['rows']
            and [w[k] for k in ('room','tick','id','frame')]==[room,tick,slot,frame], 'Wrong first failure')
    prior = previous_poses(body,rows,room,tick,slot,frame,w['generation'])
    for i,rec in enumerate(w['members']):
        raw = rig.raw(rec[5])
        require(raw[6*12:10*12]==prior[i*72:i*72+48] and raw[10*12:14*12]==raw[14*12:18*12],
                'Unexpected scene lag or inconsistent server pose')
    layout = {key:16 if i in (5,8) else 1 for i,key in enumerate(BONES)}
    require(len(rig.packet(w['contacts'],layout))==len(w['peers']) and -999 not in w['peers'], 'Lost peer')
    gaps = anchors(w)
    require(max(gaps,key=lambda k:gaps[k][2])==member and min(gaps[member][2:])>=.08, 'Unconfirmed crossing')
    print('Reproduced rejection',room,tick,slot,w['generation'],member,'measured mm',gap*1000,
          'independent mm at transfer, scene, server and direct state', [v*1000 for v in gaps[member]])


def batch(case, cell, controls, stamps):
    pattern = 'MM' if cell == 'M' else 'M'+cell*2+'M'
    require(bool(controls) == (cell!='M'), "Supply both control IDs for a candidate")
    base = None
    if controls:
        require(controls[0] != controls[1], 'Repeated control')
        base = read(controls[0],case,'M',[],None)
        read(controls[1],case,'M',controls[:1],base)
    seen = []
    require(len(stamps) == len(pattern) == len(set(stamps)) and not set(controls or []) & set(stamps),
            'Wrong number of receipts or reused receipt')
    for c, stamp in zip(pattern,stamps,strict=True):
        current = read(stamp,case,c,seen,base)
        base = base or current
        seen.append(stamp)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('case',choices=('encounter','stress'))
    parser.add_argument('cell',choices=('M','C','R'))
    parser.add_argument('--controls',nargs=2)
    group = parser.add_mutually_exclusive_group(required=True)
    group.add_argument('--verify',nargs='+')
    group.add_argument('--verify-stop',nargs=2,metavar=('REFERENCE','REPLAY'))
    args = parser.parse_args()
    if args.verify_stop:
        require(args.case=='stress' and args.cell=='M' and not args.controls, 'Not a passing comparison')
        confirm(*args.verify_stop)
    else:
        batch(args.case,args.cell,args.controls,args.verify)


if __name__ == '__main__':
    main()
