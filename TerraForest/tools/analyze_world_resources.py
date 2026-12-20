# SPDX-License-Identifier: 0BSD
"""Reconcile logical actor capacity, actual space ownership and post-navigation completion."""
import argparse
import json
from statistics import median

import analyze_first_turn as first
from analyze_first_turn import b, draw, prep, scene, require

TIMED = (0, 1, 32, 34, 40, 43, 96, 97, 100, 120)
SLOT = 9
END = 10
FROZEN = 'c3634f0a203f81ccfb786c333e09d21b18aa75b0fe3ffa954c1d8345fc84ada6'
PLAY = range(1, 121)


def owners(data, load, demand):
    """Check physical membership independently of handles, nodes and logical capacity."""
    f, p = data['first_turn'], data['preparation']
    labels = range(121) if data['deep'] else TIMED
    records = b.rows(f['slots'], 2*SLOT, len(labels))
    if demand:
        # The guest receives the first grant. A deadline can expire after
        # creating a body, before its optional avoidance helper is ready.
        local, guest = records[0][1], records[0][SLOT+1]
        require(0 <= local <= guest <= 1 and p['avoidance'] <= local + guest <= p['avoidance'] + 1
                and data['handoff']['before'] == [guest, 0, 0], 'Unfunded or missing reservation')
    for i, record in zip(labels, records, strict=True):
        for guest in (0, 1):
            row = record[guest*SLOT:(guest+1)*SLOT]
            begins = (1, 34, 43, 100) if guest else (1, 43, 100)
            ends = (32, 40, 97) if guest else (40, 97)
            entered = sum(t <= i for t in begins)
            parked = sum(t <= i for t in ends)
            selected = entered - parked
            if demand:
                count = 1 if i else row[1]
                expected = (4, count, selected, selected, count, entered, parked, 0, count)
            else:
                expected = (4, 4, 4 if i or not guest else 0, selected, 0, 0, 0, 0, 0)
            require(row == expected, f'Wrong physical owner in pool {guest} at {i}')
    if load == 'pressure' and data['deep']:
        # Two lanes of four selected out of five. Compare query results
        # before and after the real kinematic step, including replacement.
        require(f['contacts'] == [0, 495, 0, 0, 495, 495], 'Changed contact availability')
        stages = b.rows(f['growth'], SLOT, 6)
        for j, stage in enumerate(stages):
            active = 0 if j in (2, 3) else 4
            expected = (4, 4, active, active, 4, 4 if j < 4 else 8, 0 if j < 2 else 4, 0, 4) if demand else (
                4, 4, 4, active, 0, 0, 0, 0, 0)
            require(stage == expected, 'Capacity, ownership or reuse changed')
    else:
        require('contacts' not in f and 'growth' not in f, 'Capacity check leaked into another load')
    return records


def intervals(data, trace, spans, *, reverse=False):
    """Time the real flush marker through return to the scene. No attribution to a single server."""
    f = data['first_turn']
    marks = b.rows(f['finished'], END, 120)
    events = b.rows(f['events'], first.WIDTH, 120)
    turns = list(trace[:b.N]) + b.rows(data['handoff']['fresh'], 26, 24)
    parts = first.completion(data, trace, spans, reverse=reverse)
    for i, t, e, m, part in zip(PLAY, turns, events, marks, parts, strict=True):
        if part is None:
            require(not any(m), f'Flush without an answer at {i}')
            continue
        tick, start, end, caller, switches, pool, cpu, workers, src, dst = m
        main = i <= b.N
        require(tick == t[0] and e[7] <= start <= end <= t[11] and min(m[3:]) >= 0
                and caller <= part['tail_cycles'] and pool <= t[25 if main else 20]
                and (not main or (switches <= part['tail_switches'] and cpu <= t[23] and workers <= t[26])),
                f'Flush outside the completion interval at {i}')
        # Count the entire clock read in the second interval, just once.
        signal = ('physics' if t[2] else 'process') if main else 'floor'
        part.update(flush=start-e[2], flush_cycles=part['tail_cycles']-caller, read=end-start,
                    remaining=t[11]-start, after_read=t[11]-end, signal=signal,
                    caller=caller, switches_after=switches,
                    workers=pool, cpu=cpu, worker_cpu=workers, moved=int(src != dst))
        require(part['answer'] + part['flush'] + part['remaining'] == t[11] - t[10]
                and part['answer_cycles'] + part['flush_cycles'] + caller == (spans[i-1][6] if main else t[18]),
                f'Uncharged completion at {i}')
    return parts


def validate(data, load, mode, *, close=False):
    f = data['first_turn']
    demand = mode.endswith('owned')
    require(mode in b.SERIES['deep'] + b.SERIES['pairs'] and f['first'] is False
            and f['demand'] is demand and f['nearby'] is close and data['deep'] is mode.startswith('deep-'),
            'Changed owner, schedule or audit')
    require(f['answers'] == (first.NEAR[2] if close else first.ANSWERS), 'Different avoidance answers')
    if close:
        require(load == 'small' and data['deep'] and 'publication' not in data, 'Wrong nearby case')
        prep.check_admission(data, load, True)
        trace, spans = scene.validate_scene(data, 'deep-owned', surfaces=True, static_work=prep.STATIC,
                                            world=first.NEAR[0], stores=first.NEAR[1],
                                            floor=first.NEAR[3:], demand=demand)
        prep.account(data, trace, load, True)
    else:
        trace, spans = prep.validate(data, load, 'deep-owned' if data['deep'] else 'owned',
                                     cold=first.cold(data), demand=demand)
    first.planning(data, load, False, demand=demand)
    first.registration(data, trace, load, False)
    owners(data, load, demand)
    intervals(data, trace, spans)
    return trace, spans


def read(stamp, previous, load, mode, store, *, close=False):
    m, lines = draw.archived(stamp, store)
    pin = scene.session(m, stamp, previous, load, mode, surfaces=True, draws=True,
                        budget=True, first=True, nearby=close, resources=True)
    require(pin == FROZEN and lines.count(b.MARK) == 1, 'Changed build or missing completion')
    payload, = [line[len(b.DATA):] for line in lines if line.startswith(b.DATA)]
    data = json.loads(payload)
    r = m['result']
    return dict(id=stamp, mode=mode, load=load, pin=pin, data=data,
                start=r['engine_started_unix_s'], end=r['engine_ended_unix_s'],
                private=r['resources']['peak_private_commit_bytes'], rss=r['resources']['peak_working_set_bytes'])


def chain(last, modes, load, store, *, close=False):
    m, _ = draw.archived(last, store)
    ids = m['previous'] + [last]
    require(len(ids) == len(modes) and ids == sorted(set(ids)), 'Missing or duplicate processes')
    runs = [read(stamp, ids[:i], load, mode, store, close=close)
            for i, (stamp, mode) in enumerate(zip(ids, modes, strict=True))]
    scene.ordered(runs)
    return runs


def series(last, kind, load, store):
    runs = chain(last, b.SERIES[kind], load, store)
    for r in runs:
        r['trace'], r['spans'] = validate(r['data'], load, r['mode'])
        first.compare(runs[0]['data'], r['data'])
    return runs


def nearby_failure(references):
    """Quarantine the failed second control. Never use it to qualify a changed actor policy."""
    require(len(references) == 2 and all(r['mode'] == 'deep-reference' and r['load'] == 'small'
            and r['pin'] == FROZEN for r in references), 'Wrong nearby references')
    scene.ordered(references)
    a, d = (r['data'] for r in references)
    validate(a, 'small', 'deep-reference', close=True)
    f = d['first_turn']
    require(d['deep'] and f['nearby'] is True and f['first'] is False and f['demand'] is False,
            'Not the unchanged nearby policy')
    require(all(a[key] == d[key] for key in b.WITNESSES if key not in ('ticks', 'stores', 'digest', 'motion'))
            and f['events'][1::8] == a['first_turn']['events'][1::8]
            and f['slots'] == a['first_turn']['slots'] and prep.service(a) == prep.service(d),
            'Changed service or callback order in the failed controls')
    # Check the failed capture's timing and physical calendar independently.
    # No replacement set of movement or avoidance hashes is accepted.
    trace = b.validate_data(d, 'deep-owned', active_reader=True, static_work=prep.STATIC)
    spans = b.rows(d['handoff']['rows'], scene.WIDTH, b.N)
    prep.check_admission(d, 'small', True)
    prep.account(d, trace, 'small', True)
    first.planning(d, 'small', False)
    first.registration(d, trace, 'small', False)
    owners(d, 'small', False)
    intervals(d, trace, spans)

    def diff(key):
        return [i for i, (x, y) in enumerate(zip(a[key], d[key], strict=True)) if x != y]

    ticks = [i+1 for i in diff('ticks')]
    stores = diff('stores')
    edit = d['handoff']['edit']
    require(ticks == list(range(36, b.N+1)) and stores == [2] and diff('motion') == [3]
            and edit[:4] == a['handoff']['edit'][:4] and len(edit) == 6
            and all(edit[i] != a['handoff']['edit'][i] for i in (4, 5))
            and f['answers'] != first.NEAR[2] and a['snapshot_hash'] != d['snapshot_hash']
            and a['digest'] != d['digest'] and all(b.HASH.fullmatch(h) for h in (f['answers'], *edit[4:])),
            'Missing nearby divergence')
    return dict(qualified=False, controls=[r['id'] for r in references], ticks=ticks,
                stores=stores, motion=diff('motion'), answers=f['answers'], digest=d['digest'],
                snapshot=d['snapshot_hash'], edited=edit[4:])


def costs(run):
    sample = first.costs(run)
    data = run['data']
    h = data['handoff']
    metrics = sample['metrics']
    steps = sample['steps'] + sample['fresh']
    split = intervals(data, run['trace'], run['spans'])
    sample['answers'] = split

    def mark(name, value, n=1):
        metrics['resources.'+name] = value, n

    # These are disjoint measured windows. The catalogue charge is
    # already inside setup. Gaps and idle controls earn no credit.
    windows = (h['fixture'], h['prepare'], data['preparation']['independent'])
    setup = data.get('publication', {}).get('setup', [0]*4)
    for col, field, model in ((0, 'total', 0), (1, 'cycles', 1), (2, 'pool', 2), (4, 'net_bytes', 3)):
        before = sum(w[col] for w in windows) + setup[model]
        mark('opening.'+field, before)
        mark('opening_first.'+field, before + steps[0][field])
        mark('windows.'+field, before + sum(t[field] for t in steps) + h['dispose'][col])
    for key in ('net_bytes', 'net_objects'):
        mark('positive.' + key, sum(max(0, t[key]) for t in steps), len(steps))
    answered = [p for p in split if p]
    for label, count in (('answered', 114), ('physics', 24), ('process', 69), ('floor', 21)):
        chosen = [p for p in answered if label == 'answered' or p['signal'] == label]
        require(len(chosen) == count, 'Different handoff calendar')
        for field in ('answer', 'flush', 'flush_cycles', 'read', 'remaining', 'after_read', 'caller',
                      'switches_after', 'workers', 'cpu', 'worker_cpu', 'moved'):
            mark(label+'.'+field, sum(t[field] for t in chosen), count)
    for label, turns in (('first', [1]), ('replacement', [34]), ('overlap', [43, 44]),
                         ('ready', [57]), ('move', [70, 71]), ('restart', [100])):
        for field in ('remaining', 'caller', 'workers'):
            mark(label+'.'+field, sum(split[i-1][field] for i in turns))
    suspended = [t for t, part in zip(steps, split, strict=True) if part is None]
    for key in ('total', 'completion', 'completion_cycles', 'cycles', 'pool'):
        mark('suspended.'+key, sum(t[key] for t in suspended), len(suspended))
    for item in sample['events']:
        part = split[item['turn']-1]
        item['after_answer'] = part
        # A screen only. Keep the actual clock and its misses intact.
        item['without_preparation_or_completion'] = item['outside'] - item['completion']
        item['without_preparation_or_through_flush'] = item['other'] - (part['flush'] if part else 0)
    return sample


def evidence(run):
    result = first.evidence(run)
    d = run['data']
    slots = owners(d, run['load'], d['first_turn']['demand'])
    result.update(nodes=max(r[1]+r[10] for r in slots), in_space=sum(r[2]+r[11] for r in slots[1:]),
                  selected=sum(r[3]+r[12] for r in slots[1:]), end=slots[-1], start=slots[0],
                  contacts=d['first_turn'].get('contacts', []))
    return result


def report(samples, indices):
    group = [samples[i] for i in indices]
    outcome = first.report(samples, indices)
    split = [r for s in group for r in s['answers'] if r]
    require(len(split) == 114*len(group), 'Incomplete marker calendar')
    for key in ('flush', 'read', 'remaining', 'after_read', 'caller', 'workers', 'cpu', 'worker_cpu',
                'switches_after', 'moved'):
        values = [r[key] for r in split]
        outcome['split'][key] = dict(median=median(values), peak=max(values), total=sum(values))
    outcome['remainder'] = b.deadlines(enumerate((r['remaining'] for r in split), 1))
    outcome['after_read'] = b.deadlines(enumerate((r['after_read'] for r in split), 1))
    outcome['first_use'] = [dict(id=s['id'], opening=s['metrics']['shared.admission'][0],
                                 first=s['metrics']['shared.first.total'][0], remainder=s['answers'][0],
                                 charge=s['metrics']['shared.admit_first'][0], excess=s['startup_excess'])
                            for s in group]
    return outcome


def reconcile(controls, deep, pairs):
    require(len(controls) == 2 and len(deep) == 4 and len(pairs) == 12, 'Incomplete workload')
    scene.ordered(controls + deep + pairs)
    require(all(r['mode'] == 'reference' and r['pin'] == first.FROZEN for r in controls)
            and all(r['pin'] == FROZEN for r in deep+pairs)
            and len({r['load'] for r in controls + deep + pairs}) == 1, 'Wrong build or load')
    for runs, schedule in ((deep, 'deep'), (pairs, 'pairs')):
        require([r['mode'] for r in runs] == b.SERIES[schedule], 'Wrong order of comparisons')
    for r in controls + deep + pairs:
        first.compare(controls[0]['data'], r['data'])
    for i, r in enumerate(deep + pairs):
        require(r['data']['deep'] is (i < 4) and r['data']['first_turn']['nearby'] is False,
                'Wrong comparison type')
        first.compare(deep[0]['data'], r['data'])
    first.compare(deep[2]['data'], deep[3]['data'])
    samples = [costs(r) for r in pairs]
    metrics = {}
    for key, (_, count) in samples[0]['metrics'].items():
        require(all(s['metrics'][key][1] == count for s in samples), 'Changed metric denominator')
        metrics[key] = b.contrast([s['metrics'][key][0] for s in samples], count)
    a, d = zip(*b.PAIRS, strict=True)
    # Match the very same turn and completion boundary in the other
    # member of every late pair. Preserve every sample, including both
    # sides of a pair that fail together and turns with no answer.
    matched = []
    for i, j in b.PAIRS:
        for tick in sorted({e['turn'] for n in (i, j) for e in samples[n]['events']}):
            pair = dict(turn=tick)
            for name, n in (('reference', i), ('trial', j)):
                s = samples[n]
                step = (s['steps'] + s['fresh'])[tick-1]
                pair[name] = dict(id=s['id'], total=step['total'], signal=step['to_signal'],
                                  completion=step['completion'], split=s['answers'][tick-1])
            matched.append(pair)
    return dict(inputs=FROZEN, matched=matched, original=first.report([first.costs(r) for r in controls], [0, 1]),
                controls=report(samples, [0, 1]), reference=report(samples, a), trial=report(samples, d),
                metrics=metrics, audits=[evidence(r) for r in deep], edit=deep[0]['data']['handoff']['edit'])


def analyze(small, pressure, close):
    store = draw.Store(draw.ARCHIVE/'chunks')
    near = chain(close, ['deep-reference']*2, 'small', store, close=True)
    result = {'nearby': nearby_failure(near)}
    jobs = list(near)
    for load, ids in (('small', small), ('pressure', pressure)):
        a, b0, audit, timing = ids
        original = [first.read(a, [], load, 'reference', store), first.read(b0, [a], load, 'reference', store)]
        deep = series(audit, 'deep', load, store)
        pairs = series(timing, 'pairs', load, store)
        result[load] = reconcile(original, deep, pairs)
        jobs.extend(original + deep + pairs)
    scene.ordered(sorted(jobs, key=lambda x:x['id']))
    require(result['small']['edit'] == result['pressure']['edit'], 'Model load changed ground response')
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ('small', 'pressure'):
        parser.add_argument('--'+name, nargs=4, required=True, metavar=('BEFORE1', 'BEFORE2', 'AUDIT', 'PAIRS'))
    parser.add_argument('--nearby-failure', required=True, help='Last unchanged control in the stopped series')
    parser.add_argument('--details', action='store_true')
    args = parser.parse_args()
    result = analyze(args.small, args.pressure, args.nearby_failure)
    if args.details:
        print(json.dumps(result, indent=2))
        return
    print('Blocked by nearby control divergence at turn', result['nearby']['ticks'][0])
    for load in ('small', 'pressure'):
        print(load, 'late draws, peak µs, missed turns, peak µs, median flush and remaining µs')
        for side in ('controls', 'reference', 'trial'):
            row = result[load][side]
            print(side, len(row['late_draws']), row['peak']['total']/10,
                  row['combined_deadline']['over'], row['combined_deadline']['peak']/10,
                  row['split']['flush']['median']/10, row['split']['remaining']['median']/10)
        print('A, B, control spread, pairs lower and higher beyond spread')
        for key in ('shared.admission', 'shared.first.total', 'shared.admit_first', 'shared.active',
                    'resources.answered.remaining', 'resources.answered.caller', 'resources.answered.workers',
                    'dispose.elapsed', 'resources.windows.total'):
            m = result[load]['metrics'][key]
            cycles = key.endswith(('.caller', '.workers'))
            scale = 1 if cycles else 10
            print(key, 'cycles' if cycles else 'µs',
                  *(round(m[k]/scale, 2) for k in ('reference', 'candidate', 'noise')), m['clears'], m['worse'])
        for pair in result[load]['matched']:
            print('late pair at turn', pair['turn'], 'A/B total µs',
                  pair['reference']['total']/10, pair['trial']['total']/10)


if __name__ == '__main__':
    main()
