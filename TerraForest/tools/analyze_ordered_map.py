# SPDX-License-Identifier: 0BSD
"""Offline verification of avoidance delivery and consecutive-turn engine costs."""
import argparse
import hashlib
import json
import struct
from statistics import median

import analyze_world_resources as owners
from analyze_world_resources import first, prep, scene, draw, b, require

# The first live harness lacked grants for the standalone edge tests after
# gameplay. The second enables them only for those probes. Never pair pins.
RECORDED = '129d6580fdcffb4b1dfef4811006ded2957590d02540811df2cdda0adbac0422'
FROZEN = 'ac56d3c19faaa69436225bd1601e00e5e32c2883d7482a150a4950e6c1d501db'
TARGETS = (21, 23, 25, 27, 29)
AUDIT = 36
PROOF = ['deep-reference', 'deep-reference', 'deep-owned', 'deep-owned']


def queries(f, trace):
    """Split at the car in the *following* query flush. Neither marker is free."""
    posts = b.rows(f['queries'], 10, len(TARGETS))
    fence = b.rows(f['finished'], owners.END, 120)
    output = []
    for i, q in zip(TARGETS, posts, strict=True):
        t = trace[i-1]
        r = fence[i-1]
        require(q[0] == i and q[1] == t[0]+1 == trace[i][0] and t[2] == 1
                and t[1] == trace[i][1] and r[0] == t[0] and r[2] <= q[2] <= q[3] <= t[11]
                and all(0 <= q[j+4] <= r[j+3] for j in range(5)) and q[9] >= 0,
                f'Missing or shifted vehicle sync at {i}')
        # QPC units here and throughout the older ledger are 100 ns.
        part = dict(turn=i, before=q[2]-r[1], after=t[11]-q[2], query_read=q[3]-q[2],
                    before_move=int(q[9] != r[8]), after_move=int(q[9] != r[9]))
        for j, k in enumerate(('cycles', 'switches', 'pool', 'cpu', 'worker_cpu')):
            part['before_'+k] = q[j+4]
            part['after_'+k] = r[j+3]-q[j+4]
        output.append(part)
    return output


def actors(f):
    """Match the exact return the next movement actually used. RIDs alone can be reused."""
    rows = b.rows(f['agents'], AUDIT, 240)
    events = b.rows(f['events'], first.WIDTH, 120)
    last = [None, None]
    bound = [0, 0]
    for index, row in enumerate(rows):
        turn, lane = 1 + index//2, index % 2
        frame = events[turn-1][0]
        selected = turn not in prep.SUSPENDED and not (lane and turn in (32, 33))
        enter = turn in (1, 43, 100) or (lane and turn == 34)
        if enter:
            bound[lane] = frame
        generation = 1 + int(lane == 1 and turn >= 32)
        handle = generation << 32
        owner = handle if selected else 0
        prior = last[lane]
        stage = row[7]
        label = f'pool {lane} at {turn}'
        require(row[:7] == (turn, lane, generation, handle, owner, bound[lane],
                            frame if selected and not enter else 0)
                and row[10:12] == (frame if selected else 0, owner), 'Changed binding or return in '+label)
        require(stage in (0, 1, 2, 3, 5) and (stage == 0) == (not selected)
                and (stage == 1) == bool(enter) and (stage == 2) == (turn in (54, 55, 56)),
                'Changed selection, readiness or missing answer in '+label)
        # Compare float32 bits. Do not mask a small change by quantizing world positions.
        require(all(-(1 << 31) <= v < (1 << 31) and v & 0x7f800000 != 0x7f800000 for v in row[12:])
                and row[15:18] == row[30:33] and row[21:24] == row[27:30],
                'Invalid or mismatched intent or return in '+label)
        if stage == 5:
            require(prior is not None and row[8:10] == (frame-1, owner) == prior[10:12]
                    and row[18:21] == prior[21:24], 'Replayed, stale or wrong velocity in '+label)
        else:
            require(not any(row[8:10]) and not any(row[18:21]), 'Unexpected consumption in '+label)
        if selected and not enter:
            require(row[12:15] == prior[24:27] and row[24:27] == row[33:36],
                    'Movement and navigation positions disagree in '+label)
        if stage in (1, 2):
            require(row[12:15] == row[24:27], 'Moved without a route in '+label)
        if stage == 3:
            # A waiting actor may still settle vertically on the floor.
            require(row[12:15:2] == row[24:27:2], 'Unrequested horizontal movement in '+label)
        if not selected:
            require(not any(row[12:24]), 'Unbound agent still active in '+label)
        last[lane] = row
    return rows

def answer_hash(rows):
    # Same Godot 4.7.2 var_to_bytes(PackedVector3Array) as shared_simulation_step.gd.
    packed = struct.pack('<II', 36, len(rows))
    return hashlib.sha256(packed + b''.join(struct.pack('<3i', *row[27:30]) for row in rows)).hexdigest()


def validate(data, load, mode, case):
    """Live service can vary. It cannot qualify a time, even with matching poses."""
    f = data['first_turn']
    ordered = mode.endswith('owned')
    nearby = case != 'separate'
    require(case in ('separate', 'close', 'reverse', 'live', 'long')
            and load in ('small', 'pressure') and mode in b.SERIES['deep'] + b.SERIES['pairs']
            and (not nearby or (data['deep'] and load == 'small' and 'publication' not in data))
            and (case != 'reverse' or ordered)
            and data['deep'] is mode.startswith('deep-') and f['demand'] is True and f['first'] is False
            and f['ordered'] is ordered and f['map_owned'] is ordered
            and f['invert'] is (case == 'reverse') and f['nearby'] is nearby
            and f['short_orders'] is (case != 'long') and f['replay'] is (case not in ('live', 'long')),
            'Changed actor owner or service policy')
    if data['deep']:
        actors(f)
    else:
        require('agents' not in f, 'Audit leaked into timing')
    cold = first.cold(data)
    if not nearby:
        require(f['answers'] == first.ANSWERS, 'Changed velocity answers')
        trace, spans = prep.validate(data, load, 'deep-owned' if data['deep'] else 'owned',
                                     cold=cold, demand=True)
    else:
        prep.check_admission(data, load, True, cold=cold)
        if case in ('live', 'long'):
            # No fixed service calendar. Inspect raw values, never normalize
            # or score a live control against recorded service.
            trace = b.rows(data['samples'], b.WIDTH, b.N+b.EMPTY)
            spans = b.rows(data['handoff']['rows'], scene.WIDTH, b.N)
            require(all(b.HASH.fullmatch(s) for s in [f['answers'], data['digest'], data['snapshot_hash'],
                        *data['ticks'], *data['stores'], *data['handoff']['edit'][4:]])
                    and len(data['ticks']) == b.N and len(data['stores']) == 6 and data['workers'] > 0
                    and all(0 <= n <= 12 for pool in prep.service(data) for n in pool),
                    'Invalid live witnesses or work')
        else:
            require(not cold, 'Unexpected allocation history for recorded nearby proof')
            # The reversal is checked against an independently archived failure below.
            if case == 'close':
                require(f['answers'] == first.NEAR[2], 'Different nearby answers')
                trace, spans = scene.validate_scene(data, 'deep-owned', surfaces=True, static_work=prep.STATIC,
                                                    world=first.NEAR[0], stores=first.NEAR[1],
                                                    floor=first.NEAR[3:], demand=True)
            else:
                trace = b.validate_data(data, 'deep-owned', active_reader=True, static_work=prep.STATIC)
                spans = b.rows(data['handoff']['rows'], scene.WIDTH, b.N)
            prep.account(data, trace, load, True)
    if case == 'long':
        first.map_admission(data, ordered)
    else:
        first.planning(data, load, False, demand=True, ordered=ordered)
    first.registration(data, trace, load, False)
    owners.owners(data, load, True)
    owners.intervals(data, trace, spans, reverse=case == 'reverse')
    queries(f, trace)
    return trace, spans


def read(stamp, previous, load, mode, store, case):
    m, lines = draw.archived(stamp, store)
    pin = scene.session(m, stamp, previous, load, mode, surfaces=True, draws=True,
                        budget=True, first=True, nearby=case != 'separate', resources=True, order=case)
    require(pin == (RECORDED if case in ('close', 'reverse') else FROZEN)
            and lines.count(b.MARK) == 1, 'Changed build or missing completion')
    payload, = [line[len(b.DATA):] for line in lines if line.startswith(b.DATA)]
    data = json.loads(payload)
    trace, spans = validate(data, load, mode, case)
    if data['deep']:
        f = data['first_turn']
        require(answer_hash(b.rows(f['agents'], AUDIT, 240)) == f['answers'],
                'Detailed velocity answers disagree with the original signal digest')
    r = m['result']
    return dict(id=stamp, case=case, mode=mode, load=load, pin=pin, data=data, trace=trace, spans=spans,
                start=r['engine_started_unix_s'], end=r['engine_ended_unix_s'],
                private=r['resources']['peak_private_commit_bytes'], rss=r['resources']['peak_working_set_bytes'])


def chain(last, modes, load, store, case='separate'):
    m, _ = draw.archived(last, store)
    ids = m['previous'] + [last]
    require(len(ids) == len(modes) and ids == sorted(set(ids)), 'Missing or duplicate processes')
    runs = [read(stamp, ids[:i], load, mode, store, case)
            for i, (stamp, mode) in enumerate(zip(ids, modes, strict=True))]
    scene.ordered(runs)
    return runs


def check_copy(saved, new):
    """Cold allocation and other hashes must also match for this reproduction."""
    prep.compare_service(saved, new)
    require(all(new[k] == saved[k] for k in b.WITNESSES)
            and saved['first_turn']['answers'] == new['first_turn']['answers'],
            'Different historical replay')


def difference(reference, reverse):
    """Require the actual response to change before the movement that consumes it."""
    a, d = (actors(f) for f in (reference, reverse))
    require([i for i, (x, y) in enumerate(zip(reference['events'][1::8], reverse['events'][1::8],
                                               strict=True), 1) if x != y] == [35],
            'Expected one reversed delivery')
    require(a[:69] == d[:69] and a[::2] == d[::2], 'Earlier change or changed settlement actor')
    for index, fields in ((69, [21, 23, 27, 29]), (71, [18, 20, 24, 26, 33, 35])):
        require([i for i, (x, y) in enumerate(zip(a[index], d[index])) if x != y] == fields,
                'Wrong first differing fields')
    return [dict(returned=r[69][21:24], consumed=r[71][18:21], position=r[71][24:27]) for r in (a, d)]


def observed(group):
    """Never use variable service for a timing comparison, including the matching subset."""
    require([r['mode'] for r in group] == PROOF, 'Incomplete live evidence')
    ds = [r['data'] for r in group]
    first_turn = ds[0]['first_turn']
    rows = []
    for r, d in zip(group, ds, strict=True):
        f = d['first_turn']
        p = prep.service(d)
        row = actors(f)
        rows.append(dict(id=r['id'], units=[sum(q) for q in p], service=p == prep.service(ds[0]),
                         same_actors=f['agents'] == first_turn['agents'], world=d['digest'],
                         snapshot=d['snapshot_hash'], answers=f['answers'], edit=d['handoff']['edit'][4:],
                         guest=p[2][33:36], stage35=row[69][7], velocity35=row[69][21:24],
                         consumed36=row[71][18:21], position36=row[71][24:27], work=d['work']))
    return dict(timed=False, observations=rows)


def movement(ids, store):
    prior, a, reverse, d, live_a, live_d, long_a, long_d = ids
    old = owners.chain(prior, PROOF[:2], 'small', store, close=True)
    failed = owners.nearby_failure(old)

    def proof(a, d, case):
        return chain(a, PROOF[:2], 'small', store, case) + chain(d, PROOF[2:], 'small', store, case)

    fixed = proof(a, d, 'close')
    test, = chain(reverse, ['deep-owned'], 'small', store, 'reverse')
    live = proof(live_a, live_d, 'live')
    long = proof(long_a, long_d, 'long')
    scene.ordered(old + fixed[:2] + [test] + fixed[2:] + live + long)
    ref = fixed[0]['data']
    for r in fixed:
        check_copy(old[0]['data'], r['data'])
        first.compare(ref, r['data'])
        require(ref['first_turn']['agents'] == r['data']['first_turn']['agents'], 'Changed recorded movement')
    check_copy(old[1]['data'], test['data'])
    witness = difference(ref['first_turn'], test['data']['first_turn'])
    require(all(r['data']['first_turn']['agents'] == ref['first_turn']['agents']
                and r['data']['first_turn']['answers'] == first.NEAR[2]
                and r['data']['snapshot_hash'] == first.NEAR[1] for r in live), 'Different live short movement')
    return dict(timed=False, historical=failed, fixed=[r['id'] for r in fixed], reverse=reverse,
                fields=witness, live=observed(live), long=observed(long))


def costs(run):
    require(run['case'] == 'separate' and not run['data']['deep'], 'Timing a correctness audit')
    sample = owners.costs(run)
    parts = queries(run['data']['first_turn'], run['trace'])
    for p in parts:
        i = p['turn']-1
        tail = sample['answers'][i]
        step = sample['steps'][i]
        require(tail['signal'] == 'physics' and p['before'] + p['after'] == tail['remaining'],
                'Incomplete query split')
        p.update({k: step[k] for k in ('host', 'completion', 'to_signal', 'inspection',
                                     'total', 'cycles', 'pool', 'net_bytes', 'net_objects')})
        p.update({k: tail[k] for k in ('answer', 'flush', 'read', 'caller', 'workers', 'remaining')})
    sample['queries'] = parts
    for name, rows in (('vehicle', parts), ('turn25', [parts[2]])):
        for field in parts[0]:
            if field != 'turn':
                sample['metrics'][name+'.'+field] = sum(p[field] for p in rows), len(rows)
    for late in sample['events']:
        late['before_inspection_without_preparation_or_completion'] = (
            late['signal'] - late['charged'] - late['completion'])
    return sample


def report(samples, indices):
    result = owners.report(samples, indices)
    result['vehicle'] = [dict(id=samples[i]['id'], turns=samples[i]['queries']) for i in indices]
    result['query_limits'] = {
        k: max((p[k], samples[i]['id'], p['turn']) for i in indices for p in samples[i]['queries'])
        for k in ('before', 'after', 'query_read', 'remaining', 'total')
    }
    return result


def reconcile(controls, deep, pairs):
    scene.ordered(controls + deep + pairs)
    require(len(controls) == 2 and all(r['pin'] == owners.FROZEN and r['mode'] == 'owned' for r in controls)
            and all(r['pin'] == FROZEN and r['case'] == 'separate' for r in deep+pairs)
            and len({r['load'] for r in controls + deep + pairs}) == 1, 'Wrong build, load or controls')
    for runs, schedule in ((deep, 'deep'), (pairs, 'pairs')):
        require([r['mode'] for r in runs] == b.SERIES[schedule], 'Wrong order of comparisons')
    for r in controls + deep + pairs:
        first.compare(controls[0]['data'], r['data'])
        first.compare(deep[0]['data'], r['data'])
    require(all(r['data']['first_turn']['agents'] == deep[0]['data']['first_turn']['agents'] for r in deep),
            'Changed actor audit')
    samples = [costs(r) for r in pairs]
    metrics = {}
    for key, (_, count) in samples[0]['metrics'].items():
        require(all(s['metrics'][key][1] == count for s in samples), 'Changed metric denominator')
        metrics[key] = b.contrast([s['metrics'][key][0] for s in samples], count)
    a, d = zip(*b.PAIRS, strict=True)
    # Keep both sides for every late turn and all turn 25 comparisons, even
    # when only one side missed or the late turn had no avoidance answer.
    matched, allocation = [], []
    fields = ('resources.answered.answer', 'resources.physics.remaining', 'turn25.remaining',
              'turn25.total', 'shared.active', 'shared.admit_first', 'resources.windows.total')
    for i, j in b.PAIRS:
        require(samples[i]['cold'] == samples[j]['cold'], 'Different shape admission in a pair')
        measurements = {}
        for key in fields:
            count = samples[i]['metrics'][key][1]
            measurements[key] = [samples[n]['metrics'][key][0]/count for n in (i, j)]
        allocation.append(dict(cold=samples[i]['cold'], ids=[samples[n]['id'] for n in (i, j)],
                               measurements=measurements))
        turns = {25} | {event['turn'] for n in (i, j) for event in samples[n]['events']}
        for tick in sorted(turns):
            pair = dict(turn=tick)
            for name, n in (('reference', i), ('trial', j)):
                s = samples[n]
                step = (s['steps'] + s['fresh'])[tick-1]
                pair[name] = dict(id=s['id'], total=step['total'], signal=step['to_signal'],
                                  completion=step['completion'], split=s['answers'][tick-1],
                                  query=next((p for p in s['queries'] if p['turn'] == tick), None))
            matched.append(pair)
    baseline = [owners.costs(r) for r in controls]
    original = owners.report(baseline, [0, 1])
    original['turn25'] = [dict(id=s['id'], total=s['steps'][24]['total'], split=s['answers'][24]) for s in baseline]
    return dict(inputs=FROZEN, matched=matched, allocation=allocation, original=original,
                controls=report(samples, [0, 1]), reference=report(samples, a), trial=report(samples, d),
                metrics=metrics, audits=[owners.evidence(r) for r in deep], edit=deep[0]['data']['handoff']['edit'])


def history(last, store):
    """Retain the failed pair as it was. It has no in-query marker."""
    old = owners.series(last, 'pairs', 'small', store)
    result = []
    for i in b.PAIRS[0]:
        sample = owners.costs(old[i])
        step = sample['steps'][24]
        part = sample['answers'][24]
        require(part['signal'] == 'physics' and 'queries' not in old[i]['data']['first_turn'],
                'Changed historical boundary')
        result.append(dict(id=sample['id'], total=step['total'], signal=step['to_signal'],
                           completion=step['completion'], split=part))
    require(result[0]['total'] <= b.design.LIMIT < result[1]['split']['remaining'],
            'Missing historical turn 25 delay')
    return result


def analyze(small, pressure, nearby, previous):
    store = draw.Store(draw.ARCHIVE/'chunks')
    outcome = dict(nearby=movement(nearby, store), history=history(previous, store))
    timed = []
    for load, (a, b0, audit, timing) in (('small', small), ('pressure', pressure)):
        controls = [owners.read(x, [], load, 'owned', store) for x in (a, b0)]
        for r in controls:
            r['trace'], r['spans'] = owners.validate(r['data'], load, 'owned')
        deep = chain(audit, b.SERIES['deep'], load, store)
        pairs = chain(timing, b.SERIES['pairs'], load, store)
        outcome[load] = reconcile(controls, deep, pairs)
        timed.extend(controls + deep + pairs)
    scene.ordered(sorted(timed, key=lambda r: r['id']))
    return outcome


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ('small', 'pressure'):
        parser.add_argument('--'+name, nargs=4, required=True, metavar=('OLD1', 'OLD2', 'AUDIT', 'PAIRS'))
    parser.add_argument('--nearby', nargs=8, required=True,
                        metavar=('OLD', 'FIX_A', 'REVERSE', 'FIX_B', 'LIVE_A', 'LIVE_B', 'LONG_A', 'LONG_B'))
    parser.add_argument('--previous', required=True, help='previous small timed series ending ID')
    parser.add_argument('--details', action='store_true')
    args = parser.parse_args()
    result = analyze(args.small, args.pressure, args.nearby, args.previous)
    if args.details:
        print(json.dumps(result, indent=2))
        return
    print('Historical turn 25 from marker to signal in µs',
          [p['split']['remaining']/10 for p in result['history']])
    print('Recorded guest response reproduced on turn 35 and consumed on turn 36.')
    for case in ('live', 'long'):
        print(case, 'guest service 34–36, same actors and same service as first control',
              [(r['guest'], r['same_actors'], r['service']) for r in result['nearby'][case]['observations']])
    for name in ('small', 'pressure'):
        print(name)
        for group in ('controls', 'reference', 'trial'):
            part = result[name][group]
            t = [r['turns'][2] for r in part['vehicle']]
            print(group, 'turn 25 median µs', {k: median(p[k] for p in t)/10 for k in
                                               ('answer', 'flush', 'before', 'after', 'remaining', 'total')},
                  'late draws and turns', len(part['late_draws']), len(part['events']))
    print('Offline reproduction only. No timing score for nearby movement or final attempt.')


if __name__ == '__main__':
    main()
