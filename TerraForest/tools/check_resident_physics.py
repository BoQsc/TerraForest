# SPDX-License-Identifier: 0BSD
"""Verify recorded construction or registration evidence offline, one component at a time."""
import argparse
import hashlib
import json
import re
import zlib

import analyze_resident_rig as rig
from analyze_resident_rig import first, require
from retained_artifacts import digest, read_check_console

SCENES = {"lifetime": rig.FIXTURE, "crowd": rig.CROWD}
NAMES = ("Hips", "Spine2", "Head", "LeftArm", "LeftForeArm", "LeftHand", "RightArm",
         "RightForeArm", "RightHand", "LeftUpLeg", "LeftLeg", "LeftFoot", "RightUpLeg",
         "RightLeg", "RightFoot")
BONES = (1, 12, 33, 14, 15, 16, 37, 38, 39, 2, 3, 4, 6, 7, 8)
PARENTS = (-1, 0, 1, 1, 3, 4, 1, 6, 7, 0, 9, 10, 0, 12, 13)
MASSES = (10, 19, 4.5, 2.2, 1.5, .75, 2.2, 1.5, .75, 7, 3.2, 1.25, 7, 3.2, 1.25)
JOINTS = (0, 2, 2, 2, 5, 5, 2, 5, 5, 2, 2, 5, 2, 2, 5)
# This archived build proves the original capacity miss. No newer build
# may claim complete crowd coverage with only six tickets.
SIX_SLOT_BUILD = '82faa4acc1b42f24ec9a798b925d970d9ae3fa6fe347e70d0256c59a4a887f7a'


def contact_log(text):
    """Expand only the bounded test lines written after the measured steps."""
    if 'CONTACT_Z ' not in text:
        return text
    lines = []
    limit = 16 * 1024**2
    for line in text.splitlines():
        if line.startswith('CONTACT_Z '):
            _, label, encoded = line.split(' ',2)
            require(label in ('CONTACT_PROOF','RIG_TRACES','FIRST_RESULT','RIG_CROWD'), 'Unknown evidence line')
            decoder = zlib.decompressobj()
            raw = decoder.decompress(rig.raw(encoded),limit+1)
            require(len(raw)<=limit and decoder.eof and not decoder.unused_data and b'\n' not in raw
                    and b'\r' not in raw, 'Invalid compressed log')
            limit -= len(raw)
            line = label+' '+raw.decode('utf-8')
        lines.append(line)
    return '\n'.join(lines)


def check_members(rows, cut=False, dormant=False):
    """Check all reciprocal edges against the authored graph, not just its size."""
    alive = [i for i in range(15) if not (cut and i == 5)]
    require([row[0] for row in rows] == [BONES[i] for i in alive], "Changed member order")
    for i, row in zip(alive, rows, strict=True):
        if dormant:
            _, joint, mass, friction, bounce, linear, angular, peers, mode, ccd = row
            require(mode == 0 and ccd is False, f"Changed dormant state of {NAMES[i]}")
        else:
            _, layer, mask, mass, friction, bounce, linear, angular, joint, peers = row
            require((layer, mask) == (1 << 18, (1 << 18) | 7), "Wrong transfer filter")
        expected = sorted(BONES[j] for j in alive if PARENTS[i] == j or PARENTS[j] == i)
        end = i in (5,8,11,14)
        require(peers == expected and joint == JOINTS[i], f"Invalid joint or neighbours of {NAMES[i]}")
        require(round(mass, 5) == MASSES[i]
                and round(friction, 5) == (.20 if i in (11,14) else .85) and bounce == 0
                and round(linear, 5) == .12 and round(angular, 5) == (1.5 if end else .6),
                f"Invalid material on {NAMES[i]}")


def check_proof(p, crowd):
    require(not p['failure'], f"First observation failed {str(p['failure'])[:240]}")
    active, order, count, last = set(), [], 0, 0
    for tick, add, key in p['sequence']:
        item = tuple(key)
        require(tick >= last and tick > 0 and key[0] > 0 and add in (0,1) and (item in active) != bool(add),
                f"Stale or repeated member {item} at {tick}")
        last = tick
        if add:
            active.add(item)
            order.append(key)
            count += 1
            if len(order) == 15:
                require(order == [[key[0],'Physical_'+name] for name in NAMES], f"Wrong insertion order at {tick}")
                order.clear()
        else:
            active.remove(item)
    require(not active and not order and count == (390 if crowd else 150), "Incomplete registration ledger")
    require(len(p['dormant']) == (26 if crowd else 7), "Missing dormant observations")
    for _, _, rows in p['dormant']:
        check_members(rows, dormant=True)
    if crowd:
        require(not p['handoff'] and not p['pre_cook'] and len(p['placements']) == 26, "Wrong cohort")
        return
    require(p['pre_cook'] == 209 and p['held'] == 90 and p['swept'] == 1415 and
            [r[:3] for r in p['handoff']] == [[117,1,32],[258,1,32],[258,2,65],[270,4,96],[282,8,226]],
            "Lost transfer, branch, wake or cancellation")
    for i, (_, _, _, poses, rows) in enumerate(p['handoff']):
        check_members(rows, cut=i == 3)
        rig.vectors(poses, 2+10*len(rows))
    require(all(0 <= v < limit for v,limit in zip(p['peaks'], (12,120,2.5,.08), strict=True)),
            "Exceeded stability limit")


def coverage(w, cell, count, restored=0, cut=False):
    c = w['collision']
    plan = c.get('contacts', {})
    require(c['physics_owner'] and c['rejected_threads'] == c['wrong_source'] == c['rejected'] == 0,
            "Unsupported source or thread")
    s = w['first']['supply']
    require(s['joints'] == 15 and s['clip_bindings'] == s['policy_reads'] == count and
            s['joint_reads'] == (15 if cell == 'R' else (count+restored)*15-int(cut)), "Lost model preparation")
    if cell == 'M':
        require(not plan, "Modified control")
        return
    require(plan['fit'] == (cell == 'C') and plan['registration'] == (cell == 'R') and not plan['rejected'],
            "Missing selected physical component")
    if cell == 'C':
        require(plan['weights'] == 25222 and plan['deltas'] == 10466 and plan['program_bytes'] > 0 and
                plan['point_bytes_per_packet'] == 12136*12 and
                plan['streams'] == c['allocated'] == c['packets']*45 and
                plan['omitted'] == 16*int(cut), "Missing compiled or removed feature")
    if cell == 'R':
        require(plan['registrations'] == count and plan['members'] == count*15 and
                plan['initial_joints'] == plan['exception_pairs'] == count*14 and
                plan['rebound_joints'] == restored*14-int(cut) and plan['properties'] == 268 and
                plan['writes'] == 268*(count+restored)-42*int(cut), "Registration bypassed or incomplete")


def crowd_packets(c, cell, build):
    capacity = 16 if cell == 'C' and build != SIX_SLOT_BUILD else 6
    ready = min(capacity, 13)
    require(c['capacity'] == capacity and c['bound'] == ready and c['full'] == 13-ready
            and c['packets'] == ready+2 and c['allocated'] == c['packets']*45
            and c['templates'] == 1 and c['queries'] == 15 and
            not any(c[k] for k in ('held','shapes','queued','outstanding','fallback','stale')),
            'Wrong crowd reservation, activation or release')


def read(stamp, scene, cell, history):
    require(re.fullmatch(r'\d{8}T\d{12}Z',stamp), 'Expected a check ID')
    folder = rig.BASE/stamp
    entry = [stamp,digest(folder/'run.json'),hashlib.sha256(read_check_console(folder)).hexdigest()]
    key, log = rig.qualify(entry, 'M', history, scene, contact=cell)
    log = contact_log(log)
    p = rig.payload(log, 'CONTACT_PROOF ')
    crowd = scene == rig.CROWD
    check_proof(p, crowd)
    if crowd:
        data = rig.crowded(log, 'F' if cell == 'R' else 'M')
        for w in data['worlds']:
            coverage(w,cell,13)
            crowd_packets(w['collision'],cell,key[1]['binding']['key'])
    else:
        x, f = first.read_pair(log,'F')
        witness = rig.payload(log,'RIG_TRACES ')
        data = x, f, witness
        rig.check_trace(*data)
        require(not witness['exact'], "Disconnected holder")
        for i, w in enumerate(f['worlds']):
            coverage(w,cell,(2,7,1)[i],(1,4,0)[i],i == 1)
        first.validate((x,f),fit_survivors=cell == 'C')
    return key, p, data


def difference(left, right, path=''):
    """Name the first differing ordinal and byte without logging the whole recording."""
    if type(left) is type(right) and isinstance(left, (list,dict)):
        keys = range(min(len(left),len(right))) if isinstance(left,list) else left
        for k in keys:
            if isinstance(right,dict) and k not in right:
                return f'{path}/{k} absent'
            if left[k] != right[k]:
                return difference(left[k],right[k],f'{path}/{k}')
        return f'{path} length {len(left)} vs {len(right)}'
    if isinstance(left,str) and isinstance(right,str) and min(len(left),len(right)) >= 64:
        a,b = rig.raw(left),rig.raw(right)
        i = next((i for i,(l,r) in enumerate(zip(a,b)) if l != r),min(len(a),len(b)))
        return f'{path} byte {i}, {a[i:i+8].hex()} vs {b[i:i+8].hex()}'
    return f'{path} {str(left)[:70]} vs {str(right)[:70]}'


def compare(reference, actual, scene):
    key, proof, data = reference
    key2, current, other = actual
    require(key2 == key, "Unmatched game, engine, fixture or build")
    for field in ('sequence','dormant','handoff','placements','pre_cook','peaks','held','swept'):
        if proof.get(field) != current.get(field):
            raise ValueError(difference(proof[field],current[field],field))
    if scene == rig.CROWD:
        rig.compare_crowds(data,other,True)
    else:
        for i,(a,b) in enumerate(zip(data[2]['records'],other[2]['records'],strict=True)):
            if a != b:
                raise ValueError(difference(a,b,rig.SCENARIOS[i]+' generation '+str(a['generation'])))
        rig.identical(data,other)


def anchors(witness):
    """Project both joint endpoints in double precision for independent checks."""
    import math
    def point(t, xyz):
        return tuple(t[0][i]+sum(t[1+j][i]*xyz[j] for j in range(3)) for i in range(3))
    rows = witness['members']
    require([b[0] for b in rows] == list(BONES), 'Lost a stopped body')
    states = {b[0]:rig.vectors(b[5],20) for b in rows}
    gaps = {}
    for i,(bone,parent,name,joint,asleep,_) in enumerate(rows):
        require(parent == (BONES[PARENTS[i]] if i else -1) and joint == JOINTS[i]
                and name == 'Physical_'+NAMES[i], 'Wrong endpoint at stopped solve')
        if i:
            child,other = states[bone],states[parent]
            gaps[name] = [math.dist(point(child[k:k+4],child[0]),point(other[k:k+4],child[1]))
                          for k in (2,6,10,14)]
    return gaps


def metrics(item, scene):
    """Report each whole interval once. Nested probes and allocation deltas are separate."""
    _, proof, data = item
    crowd = scene == rig.CROWD
    report = data if crowd else data[1]
    worlds = report['worlds']
    hz = (data if crowd else data[0])['qpc']
    steps = [r for w in worlds for r in w['times' if crowd else 'timeline']]
    def ms(t):
        return round(t*1000/hz,4)
    def cost(rows, memory=False):
        totals = [ms(sum(r[0] for r in rows))]
        for j, scale in ((1,1e6),(3,1e6),(2,1e4),(4,1e4)):
            totals.append(round(sum(r[j] for r in rows)/scale,4))
        if memory:
            totals.extend(sum(r[j] for r in rows) for j in (5,6,7))
        return totals
    step_costs = [first.step_cost(x) for x in steps]
    start = [w['opened'] for w in worlds] if crowd else report['startup']
    drain = [w['drain'] for w in worlds] if crowd else report['drain']
    bound = [w['bound'] for w in worlds] if crowd else []
    c = [w['collision'] for w in worlds]
    supply = [w['first']['supply'] for w in worlds]
    samples = [v for w in worlds for v in w['peaks']] if crowd else report['memory']
    summary = dict(ticks=len(steps),distribution_ms=rig.distribution(steps,hz),
                   events=len(proof['sequence']),peak_engine_bytes=report['peak'],
                   peak_working_bytes=max(v[1] for v in samples),
                   steps=cost(step_costs),whole=cost(start+bound+step_costs+drain),
                   open=cost(start,True),release=cost(drain,True),
                   register_us=[s['register_us'] for s in supply],
                   setup_peak_us=max(s['peak_us'] for s in supply),
                   setup_over=sum(s['overruns'] for s in supply),
                   bound=[r['bound'] for r in c],hulls=[r['allocated'] for r in c],
                   compile=[r.get('contacts',{}).get('compile_us',0) for r in c],
                   waits_us=[r['wait_us'] for r in c],plans=[r.get('contacts',{}) for r in c])
    if crowd:
        summary.update(admission=[cost([b],True) for b in bound],
                       active_ms=[ms(sum(rig.span(r) for r in w['times'])) for w in worlds],
                       restore_over=sum(r['overruns'] for _,r,_ in worlds[1]['requests']))
    else:
        t = [w['timeline'] for w in worlds]
        phase = report['extra']
        activations = [report['sample']['activation'],phase[1]['activation'][0]]
        summary.update(steps_ms=[ms(rig.span(r)) for r in
                       (t[0][3],t[0][115],t[0][239],t[0][163],t[1][2],t[1][4],t[1][16],t[1][28])],
                       live_us=c[0]['last'],cold=cost(report['admissions'][:1],True),
                       warm=cost(report['admissions'][1:3],True),death=cost(data[0]['costs'][112:113],True),
                       dual=cost(phase[0]['steps'][2:3],True),cut=cost(phase[1]['steps'][2:3],True),
                       fit_us=[a['shape_fit_us'] for a in activations],
                       constraints_us=[a['constraints_restore_us'] for a in activations])
    return summary


def verify(scene, pattern, stamps, reference=None):
    require(len(set(stamps)) == len(stamps), 'Repeated capture')
    previous = []
    for stamp, cell in zip(stamps,pattern,strict=True):
        sample = read(stamp,scene,cell,previous)
        if reference is None:
            reference = sample
        else:
            compare(reference,sample,scene)
        previous.append(stamp)
        print(stamp,cell,json.dumps(metrics(sample,scene),separators=(',',':')),flush=True)
    return reference


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('case',choices=SCENES)
    parser.add_argument('cell',choices=('M','C','R'))
    parser.add_argument('--controls',nargs=2,metavar=('M1','M2'))
    parser.add_argument('--verify',nargs='+',required=True,help='Read existing receipts and traces offline')
    args = parser.parse_args()
    scene = SCENES[args.case]
    require(bool(args.controls) == (args.cell != 'M'), 'Two matching controls required for a candidate')
    base = verify(scene,'MM',args.controls) if args.controls else None
    pattern = 'MM' if args.cell == 'M' else 'M'+args.cell*2+'M'
    require(not set(args.controls or []) & set(args.verify), 'Control reused in a pair')
    verify(scene,pattern,args.verify,base)


if __name__ == '__main__':
    main()
