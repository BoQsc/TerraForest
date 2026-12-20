# SPDX-License-Identifier: 0BSD
"""Check stock first-use planning, detached static registration and complete engine intervals."""
import argparse
import json
from statistics import median

import analyze_world_preparation as prep
from analyze_world_preparation import b, draw, require, scene

FROZEN = '13d15c9bd5ad714a5d78f678cf021add9b226eee404b4e15521247dc22031143'
ANSWERS = '92d5dfddc1114ff022ad6a963ce412f1d614300c0cb5fdabea4e7c3eff6b304f'
WATCH = (0, 1, 2, 11, 44, 70, 71, 96, 120)
# These are live bodies and attached parts, including the independent doors.
LIVE = {
    'small': ((0, 0), (2, 6), (4, 12), (5, 15), (9, 27), (12, 36), (12, 36), (12, 36), (12, 36)),
    'pressure': ((0, 0), (16, 58), (18, 64), (70, 260), (109, 348), (146, 427),
                 (179, 495), (179, 495), (179, 495)),
}
WIDTH = 8
BODIES = 11


def witness(data):
    first = data['first_turn']
    output = [first['answers'], first['events'][1::WIDTH]]
    if data['deep']:
        output.extend([first[key][0], *first[key][6:]] for key in ('local', 'guest'))
    return output


def callback_order(i):
    # 1 is the settlement agent, 2 the guest. The guest leaves then returns.
    if i in prep.SUSPENDED:
        return 0
    if i in (32, 33):
        return 1
    return 12 if 34 <= i <= 39 else 21


def completion(data, trace, spans, *, reverse=False):
    """Split only at a real avoidance answer. Keep the clock read in the tail."""
    events = b.rows(data['first_turn']['events'], WIDTH, 120)
    turns = list(trace[:b.N]) + b.rows(data['handoff']['fresh'], 26, 24)
    result = []
    for i, (row, t) in enumerate(zip(events, turns, strict=True), 1):
        tick, order, at, cycles, switches, source, dest, end = row
        expected = 21 if reverse and i == 35 else callback_order(i)
        require(tick == t[0] and order == expected, f'Wrong avoidance delivery at {i}')
        if not order:
            require(not any(row[2:]), f'Answer during suspension at {i}')
            result.append(None)
            continue
        main = i <= b.N
        total_cycles = spans[i-1][6] if main else t[18]
        require(t[10] <= at <= end <= t[11] and 0 < cycles <= total_cycles and min(source, dest, switches) >= 0
                and (not main or switches <= spans[i-1][11]), f'Invalid completion interval at {i}')
        result.append(dict(turn=i, answer=at-t[10], tail=t[11]-at, answer_cycles=cycles,
                           tail_cycles=total_cycles-cycles, switches=switches, migrated=int(source != dest),
                           tail_switches=spans[i-1][11]-switches if main else None))
    return result


def registration(data, trace, load, side):
    """The detached pool has no membership. Check the original live calendar independently."""
    entries = b.rows(data['first_turn']['registration'], BODIES, len(WATCH))
    required = (16, 62) if load == 'pressure' else (2, 6)
    created, staged = required if side and not cold(data) else (0, 0)
    cost = entries[0][6]
    require(0 <= cost <= data['preparation']['receipt'][14] and (side or cost == 0)
            and (not created or cost > 0),
            'Staging outside collision admission')
    turns = list(trace[:b.N]) + b.rows(data['handoff']['fresh'], 26, 24)
    prev = total = space = live = 0
    result = {}
    for i, record, expected in zip(WATCH, entries, LIVE[load], strict=True):
        used, parts = (created, staged) if i else (0, 0)
        if created and load == 'pressure' and i in (1, 2):
            used, parts = 12, 46
        require(record[:9] == (created, staged, used, parts, created-used, 0, cost, *expected),
                f'Changed staging, placement or attachment at {i}')
        calls = expected[0]-live
        elapsed, entering = record[9]-total, record[10]-space
        # The cumulative registration stopwatch rounds each body to whole microseconds.
        envelope = sum(t[8]-t[7] for t in turns[prev:i])
        require(0 <= entering <= elapsed and (calls or elapsed == 0) and 10*elapsed <= envelope + 10*calls,
                f'Invalid registration interval through {i}')
        result[i] = dict(live=10*elapsed, space=10*entering, configure=10*(elapsed-entering))
        prev, total, space, live = i, record[9], record[10], expected[0]
    return result


def map_admission(data, owns_map):
    first = data['first_turn']
    require(first['map_owned'] is owns_map and type(first['map_us']) is int
            and 0 <= first['map_us'] <= data['preparation']['receipt'][15] and bool(first['map_us']) == owns_map
            and type(data['handoff']['admission_faults']) is int and data['handoff']['admission_faults'] >= 0,
            'Invalid map owner or uncharged opening')


def planning(data, load, side, *, demand=False, ordered=False):
    first = data['first_turn']
    map_admission(data, side or ordered)
    if not data['deep']:
        require(not {'local', 'guest', 'withdrawal'} & first.keys(), 'Planning proof leaked into timing')
        return
    for name, samples, tests, overlaps, sweeps in [('local', 243, 13, 15, 14), ('guest', 267, 14, 18, 16)]:
        row, = b.rows(first[name], 8, 1)
        count = tests if side or demand else 0
        reused = samples-tests if side or demand else 0
        require(row == (samples, count, count, reused, reused, 0, overlaps, sweeps),
                'Changed checks or unmatched support in '+name)
    if load == 'pressure':
        require(first['withdrawal'] == ([3, 1, 2, 0, 2, True] if side else [0, 0, 0, 0, 2, True]),
                'Changed placement, stale compound or leaked reservation')
    else:
        require('withdrawal' not in first, 'Unexpected withdrawal check')


def cold(data):
    # A real cutoff retains the old allocation trace. Validation will still
    # require the fully specified calendar and every body on its due turn.
    return data['preparation']['receipt'][5] == 0


def validate(data, load, mode):
    first = data['first_turn']
    side = mode.endswith('owned')
    require(mode in b.SERIES['deep'] + b.SERIES['pairs'] and first['first'] is side and first['nearby'] is False
            and first['answers'] == ANSWERS, 'Wrong first-use policy or velocity answers')
    # Both sides use the same world budget, model owner and accrued service.
    trace, spans = prep.validate(data, load, 'deep-owned' if mode.startswith('deep-') else 'owned', cold=cold(data))
    planning(data, load, side)
    registration(data, trace, load, side)
    completion(data, trace, spans)
    return trace, spans


# This separate case deliberately changes positions and simulated velocity.
# Its hashes are from the two unchanged nearby processes, never from a timed pair.
NEAR = (
    'd33435d0b5d2da964858fdd8cfb767ab80c6c8af5e41e9297cf0630d18ae8641',
    '80f5954bd2f84826435d3a15c59790f50a9d3d1155e93f370fb9281c3dbe98c9',
    '9fd2152226d2a109b9edfa8032943f7ba98aae566761a28a71aa3a1eebcf9b92',
    '049f8fca3a52c25ad92559ed8457a819e1718130dcf9b4a9c4f9ae5804e6655a',
    'd33b140abfc01e278ec34d5a2658d25e42d5a1f59b8d49979d3a2302e56aca96',
)


def nearby(data, mode):
    first = data['first_turn']
    side = mode.endswith('owned')
    require(mode in b.SERIES['deep'] and first['first'] is side and first['nearby'] is True
            and 'publication' not in data and first['answers'] == NEAR[2], 'Wrong replacement fixture')
    prep.check_admission(data, 'small', True)
    trace, spans = scene.validate_scene(data, 'deep-owned', surfaces=True, static_work=prep.STATIC,
                                        world=NEAR[0], stores=NEAR[1], floor=NEAR[3:])
    prep.account(data, trace, 'small', True)
    planning(data, 'small', side)
    registration(data, trace, 'small', side)
    completion(data, trace, spans)
    return trace, spans


def read(stamp, previous, load, mode, store, *, close=False):
    m, lines = draw.archived(stamp, store)
    pin = scene.session(m, stamp, previous, load, mode, surfaces=True, draws=True,
                        budget=True, first=True, nearby=close)
    require(pin == FROZEN and lines.count(b.MARK) == 1, 'Changed build or missing completion')
    payload, = [line[len(b.DATA):] for line in lines if line.startswith(b.DATA)]
    data = json.loads(payload)
    trace, spans = nearby(data, mode) if close else validate(data, load, mode)
    r = m['result']
    return dict(id=stamp, mode=mode, load=load, pin=pin, data=data, trace=trace, spans=spans,
                start=r['engine_started_unix_s'], end=r['engine_ended_unix_s'],
                private=r['resources']['peak_private_commit_bytes'], rss=r['resources']['peak_working_set_bytes'])


def compare(a, d):
    prep.compare_service(a, d)
    if 'first_turn' in a:
        require(witness(a)[:2] == witness(d)[:2], 'Different avoidance result or order')
        if a['deep'] and d['deep']:
            require(witness(a) == witness(d), 'Different pool planning work')


def series(last, kind, load, store):
    m, _ = draw.archived(last, store)
    ids = m['previous'] + [last]
    modes = b.SERIES['deep' if kind == 'nearby' else kind]
    require(len(ids) == len(modes) and ids == sorted(set(ids)), 'Missing or duplicate processes')
    runs = [read(stamp, ids[:i], load, mode, store, close=kind == 'nearby')
            for i, (stamp, mode) in enumerate(zip(ids, modes, strict=True))]
    for r in runs:
        compare(runs[0]['data'], r['data'])
    scene.ordered(runs)
    return runs


def costs(run):
    data = run['data']
    require(not data['first_turn']['nearby'], 'Nearby test is correctness only')
    sample = prep.costs(run, cold=cold(data))
    steps = sample['steps'] + sample['fresh']
    split = completion(data, run['trace'], run['spans'])
    reg = registration(data, run['trace'], run['load'], data['first_turn']['first'])
    first, h = data['first_turn'], data['handoff']
    reserve = first['registration']
    sample.update(registration=reg, answers=split, reserved=reserve[0], held=reserve[1],
                  cold=cold(data), map_us=first['map_us'], faults=h['admission_faults'])
    metrics = sample['metrics']

    def mark(key, value, n=1):
        metrics['startup.'+key] = value, n

    # Even perfect redistribution cannot fit more than two allowances.
    # This is a lower bound on the reduction needed, never a pass criterion.
    combined = metrics['shared.admit_first'][0]
    sample['startup_excess'] = max(0, combined - 2*draw.ALLOWANCE)
    mark('map', first['map_us']*10)
    mark('opening_faults', h['admission_faults'])
    mark('live_faults', data['memory_closed'][3]-data['memory_open'][3])
    mark('detached', reserve[6]*10)
    for name in ('live', 'configure', 'space'):
        mark('first.'+name, reg[1][name])
        mark('all.'+name, sum(r[name] for r in reg.values()))
    mark('first.with_detached', reg[1]['live'] + reserve[6]*10)
    mark('all.with_detached', sum(r['live'] for r in reg.values()) + reserve[6]*10)
    mark('total_admission_cycles', h['prepare'][1]+data['preparation']['independent'][1]
         + data.get('publication', {}).get('setup', [0, 0])[1])
    admission_bytes = (h['prepare'][4]+data['preparation']['independent'][4]
                       + data.get('publication', {}).get('setup', [0]*4)[3])
    mark('total_admission_bytes', admission_bytes)
    mark('admission_and_active_bytes', admission_bytes + sum(t['net_bytes'] for t in steps))
    # The catalogue duration sits inside setup. Add the entire setup once
    # here, separate from the shared 750 us ledger, to check for transfers.
    mark('setup_and_first', data.get('publication', {}).get('setup', [0])[0]
         + h['prepare'][0]+data['preparation']['independent'][0]+steps[0]['total'])
    answered = [r for r in split if r]
    require(len(answered) == 114 and sum(r['answer']+r['tail'] if r else t['completion']
            for r, t in zip(split, steps, strict=True)) == sum(t['completion'] for t in steps),
            'Lost engine completion time')
    for key in ('answer', 'tail', 'answer_cycles', 'tail_cycles', 'switches', 'migrated'):
        mark('first.'+key, answered[0][key])
        mark('answered.'+key, sum(r[key] for r in answered), len(answered))
    for key in ('completion', 'completion_cycles', 'to_signal', 'inspection'):
        mark('active.'+key, sum(t[key] for t in steps), len(steps))
    sample['events'] = []
    for t, c, r in zip(steps, sample['measured'], split, strict=True):
        if t['total'] > b.design.LIMIT:
            raw = prep.residual(t, c)
            # A counterfactual screen only. Real wall time remains unmodified.
            prefix = r['answer'] if r else 0
            raw.update(answer=prefix if r else None, tail=r['tail'] if r else None,
                       tail_cycles=r['tail_cycles'] if r else None, tail_switches=r['tail_switches'] if r else None,
                       signal=t['to_signal'], inspection=t['inspection'], main_cycles=t['cycles'],
                       pool=t['pool'], completion_cycles=t['completion_cycles'],
                       other=raw['outside']-prefix, other_to_signal=raw['before_inspection']-prefix)
            sample['events'].append(raw)
    return sample


def report(samples, indices):
    group = [samples[i] for i in indices]
    outcome = prep.report(samples, indices)
    split = [r for s in group for r in s['answers'] if r]
    late = [dict(id=s['id'], **r) for s in group for r in s['events']]
    require(len(late) == outcome['combined_deadline']['over'], 'Unreported late engine turn')
    turns = [t for s in group for t in s['steps']+s['fresh']]
    outcome.update(answered=len(split), unsplit=len(turns)-len(split),
                   schedule=[dict(id=s['id'], cold=s['cold'], map_us=s['map_us'], faults=s['faults'],
                                  reserved=s['reserved'], held=s['held'], excess=s['startup_excess'],
                                  first=s['registration'][1],
                                  answer=s['answers'][0], total=s['steps'][0]['total']) for s in group],
                   split={k: dict(median=median(r[k] for r in split), peak=max(r[k] for r in split))
                          for k in ('answer', 'tail', 'answer_cycles', 'tail_cycles')},
                   all_signals=b.deadlines(enumerate((t['to_signal'] for t in turns), 1)),
                   all_completion=b.deadlines(enumerate((t['completion'] for t in turns), 1)),
                   events=late)
    return outcome


def evidence(run):
    s = costs(run)
    data = run['data']
    h = data['handoff']
    nav = b.rows(h['navigation'], 16, b.N)
    surfaces = b.rows(h['surfaces'], 5, b.N)
    floor = b.rows(h['support'], 12, 24)
    f = data['first_turn']
    snapshot = report([s], [0])
    return dict(id=run['id'], mode=run['mode'], cold=s['cold'], first=snapshot['schedule'][0],
                late=snapshot['late_draws'], steps=snapshot['combined_deadline'], local=f['local'],
                guest=f['guest'], rays=sum(n[8] for n in nav), volumes=sum(n[0] for n in surfaces),
                checked=sum(n[3] for n in surfaces), after_edit_rays=sum(n[2] for n in floor),
                after_edit_checked=sum(n[9] for n in floor))


def reconcile(controls, deep, pairs):
    require(len(controls) == 2 and len(deep) == 4 and len(pairs) == 12, 'Incomplete workload')
    scene.ordered(controls + deep + pairs)
    require(all(r['mode'] == 'owned' and r['pin'] == prep.FROZEN for r in controls)
            and all(r['pin'] == FROZEN for r in deep + pairs)
            and len({r['load'] for r in controls + deep + pairs}) == 1, 'Wrong build or load')
    for runs, schedule in ((deep, 'deep'), (pairs, 'pairs')):
        require([r['mode'] for r in runs] == b.SERIES[schedule], 'Wrong order of comparisons')
    for r in controls + deep + pairs:
        compare(controls[0]['data'], r['data'])
    for i, r in enumerate(deep + pairs):
        require(r['data']['deep'] is (i < 4) and r['data']['first_turn']['nearby'] is False,
                'Wrong comparison type')
        compare(deep[0]['data'], r['data'])
    # Also require identical per-batch work for each allocation history.
    compare(deep[2]['data'], deep[3]['data'])
    samples = [costs(r) for r in pairs]
    metrics = {}
    for key, (_, count) in samples[0]['metrics'].items():
        require(all(s['metrics'][key][1] == count for s in samples), 'Changed metric denominator')
        metrics[key] = b.contrast([s['metrics'][key][0] for s in samples], count)
    a, d = zip(*b.PAIRS, strict=True)
    return dict(inputs=FROZEN, original=prep.report([prep.costs(r) for r in controls], [0, 1]),
                controls=report(samples, [0, 1]), reference=report(samples, a), trial=report(samples, d),
                metrics=metrics, audits=[evidence(r) for r in deep], edit=deep[0]['data']['handoff']['edit'])


def analyze(small, pressure, close):
    store = draw.Store(draw.ARCHIVE/'chunks')
    near = series(close, 'nearby', 'small', store)
    result = {'nearby': [r['id'] for r in near]}
    jobs = list(near)
    for load, ids in (('small', small), ('pressure', pressure)):
        a, b0, audit, timing = ids
        original = [prep.read(s, [], load, 'owned', store) for s in (a, b0)]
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
    parser.add_argument('--nearby', required=True)
    parser.add_argument('--details', action='store_true')
    args = parser.parse_args()
    result = analyze(args.small, args.pressure, args.nearby)
    if args.details:
        print(json.dumps(result, indent=2))
        return
    print('nearby', len(result['nearby']), 'matched processes')
    for load in ('small', 'pressure'):
        print(load, 'late draws, peak in µs, missed turns, peak in µs, answer and tail medians in µs')
        case = result[load]
        for name in ('controls', 'reference', 'trial'):
            row = case[name]
            deadline = row['combined_deadline']
            print(name, len(row['late_draws']), row['peak']['total']/10, deadline['over'], deadline['peak']/10,
                  *(row['split'][part]['median']/10 for part in ('answer', 'tail')))
        print('opening plus first draw excess in µs', [s['excess']/10 for s in case['trial']['schedule']])
        for r in case['trial']['events']:
            print('late', r['id'], r['turn'], 'µs', r['total']/10, 'completion', r['completion']/10,
                  'inspection', r['inspection']/10)


if __name__ == '__main__':
    main()
