# SPDX-License-Identifier: 0BSD
"""Reconcile per-world planning and collision charges with independent draw and turn clocks."""
import argparse
import json

import analyze_world_draw as draw
from analyze_world_draw import b, scene, require

# Packed receipt columns are frame, spent, remaining, peak, misses, hulls,
# visits, switch, then eight durations, eight call counts and eight work counts.
# Entries are cumulative until the process frame changes. A turn is a delta.
WIDTH = 32
STATIC = [7, 7, 8, 6, 0, 24, 3, 3, 4, 2, 0, 12]
WORLD = 'ae2665acb096f2131d10eb99f231067402c3e7a627f52d1b0ce9a115ca90de01'
WARM = {k: (*v[:4], 0, v[4] + v[5]) for k, v in draw.EVENTS.items()}
FROZEN = 'a9db04924d81abb67cf79eeb5999b418f1e6c9e6d6e5e3695ff67abbce5c00fc'
# Expected service calendar for the 96 main turns and 24 lowered-floor turns.
LOCAL = {**draw.PLANNING, 100: 1, 107: 1, 119: 1}
VISITOR = {**LOCAL, 34: 1}
RESIDENT = {1: 12, 2: 1, 43: 12, 57: 12, 100: 10}
JOINED = {1: 6, 43: 6, 57: 5, 100: 4}
SUSPENDED = scene.EDIT | {97, 98, 99}
FOCUS = {1, 11, 44, 92}
ALLOWANCE = draw.ALLOWANCE // 10
DOMAINS = ('admit', 'resident', 'settlement', 'guest', 'focus', 'publish', 'definitions', 'input')


def service(data):
    """Return work per turn. Counters accumulate through all turns in a draw."""
    rows = b.rows(data['preparation']['rows'], WIDTH, 120)
    pools = [[], [], []]
    previous = None
    for row in rows:
        same = previous is not None and row[0] == previous[0]
        for offset, pool in enumerate(pools, 25):
            pool.append(row[offset] - (previous[offset] if same else 0))
        previous = row
    return pools


def delta(row, previous, frame):
    """Validate packed cumulative counters, then recover this turn only (µs)."""
    require(row[0] == frame and min(row[3:]) >= 0 and row[1] == sum(row[8:16])
            and row[2] == ALLOWANCE - row[1], 'Incorrect frame or preparation sum')
    same = previous is not None and frame == previous[0]
    prior = previous[1] if same else 0
    peak, late = previous[3:5] if previous is not None else (0, 0)
    require((previous is None or frame >= previous[0]) and row[3] == max(peak, row[1])
            and row[4] == late + int(prior <= ALLOWANCE < row[1]), 'Incorrect high water mark or missed draw')
    diff = tuple(a - b for a, b in zip(row[8:], previous[8:] if same else [0]*24, strict=True))
    require(min(diff) >= 0 and all(n or (us == 0 and work == 0) for us, n, work in
            zip(diff[:8], diff[8:16], diff[16:], strict=True)), 'Missing call or reset within draw')
    return diff


def calls(i, pressure, side):
    # Host events, not selected frames. The native focus path accounts for
    # a group command internally, so the input observer must not bill it twice.
    focus = pressure and side and i in FOCUS
    explicit = 0 if i == 0 else 1 + int(pressure and i in draw.EVENTS and not focus)
    live = int(i not in SUSPENDED)
    return (0, 1, live, live, int(focus), 2 + int(pressure), 0, explicit)


def units(i, pressure, side):
    focus = 135 if pressure and side and i in FOCUS else 0
    return (0, RESIDENT.get(i, 0), LOCAL.get(i, 0), VISITOR.get(i, 0), focus, 0, 0, 0)


def account(data, trace, load, side, *, cold=False):
    d, h = data['preparation'], data['handoff']
    pressure = load == 'pressure'
    warm = side and not cold
    frozen = (int(warm)*(4 if pressure else 3), int(warm)*(256 if pressure else 6), int(side))
    admission, = b.rows(d['receipt'], WIDTH, 1)
    static = delta(admission, None, h['draw'])
    if cold:
        # A separate, explicitly requested zero-hull case. The world still
        # owns every planner. No allowance is restored on first live use.
        require(side and admission[1] >= ALLOWANCE and d['avoidance'] in (0, 1, 2)
                and d['requests'] in (0, 1) and (d['avoidance'] == 2 or not d['requests']),
                'Unproven cold admission')
    require(admission[5:8] == frozen and static[8:16] == (1, 0, 0, 0, 0, 0, 1 + int(pressure), 1)
            and static[16:] == (0, 0, 0, 0, 0, 0, frozen[0], 0) and (cold or d['requests'] == int(side)),
            'Changed actor or shape admission')
    independent, = b.rows(d['independent'], 6, 1)
    require(min(independent[:2]) > 0 and min(independent[2:4]) >= 0 and d['catalogue_us'] >= 0
            and (pressure or not d['catalogue_us']) and h['draw'] < trace[0][1]
            and 10*(admission[8] + admission[15]) <= h['prepare'][0] + 20
            and 10*admission[14] <= independent[0] + 10*d['catalogue_us'] + 20,
            'Unaccounted admission interval')
    charges = []
    raw = b.rows(d['rows'], WIDTH, 120)
    guest = b.rows(d['guest'], 2, 120)
    joined = b.rows(d['joined'], 1, 120)
    fine = b.rows(data['draw_cost']['rows'], draw.WIDTH, b.N)
    edited = b.rows(h['fresh'], 26, 24)
    previous = admission
    for i, row in enumerate(raw, 1):
        # The duplicate request is a separate negative control between the two sequences.
        if i == b.N + 1:
            probe, = b.rows(d['duplicate'], WIDTH, 1)
            split = delta(probe, previous, trace[b.N - 1][1] + 1)
            require(probe[5:8] == frozen and split[8:16] == calls(0, pressure, side)
                    and split[16:] == units(0, pressure, side), 'Duplicate request leaked service')
            previous = probe
        if i <= b.N:
            turn = trace[i - 1]
            host, models = turn[6] - turn[5], turn[8] - turn[7]
        else:
            turn = edited[i - 1 - b.N]
            host, models = turn[4] - turn[3], turn[8] - turn[7]
        diff = delta(row, previous, turn[1])
        previous = row
        require(row[5:8] == frozen and diff[8:16] == calls(i, pressure, side)
                and diff[16:] == units(i, pressure, side) and joined[i - 1][0] == (JOINED.get(i, 0) if side else 0),
                f'Changed service or duplicated charge at {i}')
        active, route = guest[i - 1]
        require(min(active, route) >= 0 and active + route <= diff[3]
                and 10*sum(diff[1:5]) <= host + 40 and 10*diff[5] <= models + 10*diff[13],
                f'Planning or publication outside its envelope at {i}')
        if i <= b.N:
            f = fine[i - 1]
            commands = f[1] - f[0] + f[5] - f[4]
            require(diff[1] + 1 >= f[18] and diff[2] >= f[17] and 10*(diff[4] + diff[7]) <= commands + 20,
                    f'Missing command or route cost at {i}')
        else:
            require(10*diff[7] <= turn[3] - turn[2] + 10, f'Uncharged edit at {i}')
        charges.append(dict(zip(DOMAINS, diff[:8], strict=True), activate=active, search=route,
                            select=diff[3] - active - route, spent=row[1]))
    return charges


def check_admission(data, load, side, *, cold=False):
    d = data['preparation']
    require(d['trial'] is side and d['released'] is True, 'Wrong owner or unreleased book')
    require(cold or d['avoidance'] == 2*int(side), 'Missing request preparation')
    if load == 'pressure' and data['deep']:
        require(d['exhausted'] == [1, 0, 0] and d['canceled'] is True, 'Failed exhaustion or cancellation')
    else:
        require(not {'exhausted', 'canceled'} & d.keys(), 'Unexpected exhaustion or cancellation check')
    if data['deep']:
        geometry = 'b7d9b89204f53101e6fb41659079a0a4e96df00b95379897905ce9400193143d'
        require(d['independent_proof'] == [144, 46, geometry],
                'Changed door contacts or attached geometry')
        cases = data['handoff']['corridors']
        require([(a, c, v) for a, _, c, v in cases] == [
            ('walk', 3*int(side), [2, 0]), ('two', 0, [4, 0]), ('provider', 0, [2, 324]), ('blocked', 0, [1, 0]),
            ('coverage', 3*int(side), [3, 0])] and all(b.HASH.fullmatch(r[1]) for r in cases),
            'Reused evidence across a recipient, obstacle or callback')
    else:
        require('corridors' not in data['handoff'] and 'independent_proof' not in d,
                'Audit work present in timing')


def validate(data, load, mode, *, cold=False, demand=False):
    side = mode.endswith('owned')
    kind = 'deep-owned' if mode.startswith('deep-') else 'owned'
    require(load in ('small', 'pressure') and mode in b.SERIES['deep'] + b.SERIES['pairs'],
            'Unknown schedule or workload')
    check_admission(data, load, side, cold=cold)
    warm = side and not cold
    trace, spans = draw.validate(data, load, kind, events=WARM if warm else draw.EVENTS,
                                 static_work=STATIC if warm else b.STATIC_WORK, world=WORLD if warm else scene.WORLD,
                                 demand=demand)
    account(data, trace, load, side, cold=cold)
    return trace, spans


def compare(reference, candidate):
    """Check all authoritative witnesses. Only where shape construction runs may differ."""
    for d in (reference, candidate):
        warm = d.get('preparation', {}).get('trial', False)
        require(d['digest'] == (WORLD if warm else scene.WORLD) and
                d['static_work'] == (STATIC if warm else b.STATIC_WORK), 'Unexpected allocation history')
    compare_service(reference, candidate)


def compare_service(reference, candidate):
    """Match physical work after independently checking each allocation history."""
    for name in b.WITNESSES:
        if name not in ('static_work', 'digest'):
            require(reference[name] == candidate[name], 'Different ' + name)
    if reference['deep'] and candidate['deep']:
        require(reference['snapshot_hash'] == candidate['snapshot_hash'], 'Changed deep state')
    scene.compare_handoff(reference, candidate)
    if 'publication' in reference:
        a, d = reference['publication'], candidate['publication']
        require(a['digest'] == d['digest'] and a['work'][:4] == d['work'][:4]
                and sum(a['work'][4:]) == sum(d['work'][4:]), 'Changed bodies, revisions or attachments')
    if 'preparation' not in reference:
        return
    require(service(reference) == service(candidate), 'Changed per-pool route service')
    if reference['deep'] and candidate['deep']:
        require([r[:2] for r in reference['handoff']['corridors']] ==
                [r[:2] for r in candidate['handoff']['corridors']], 'Changed direct route')
        if 'publication' in reference:
            for name in ('contact', 'membership', 'rays', 'hits', 'geometries'):
                require(reference['draw_cost'][name] == candidate['draw_cost'][name],
                        'Changed grouped ' + name)
            if (reference['preparation']['trial'] == candidate['preparation']['trial']
                    and reference['static_work'] == candidate['static_work']):
                require(reference['publication']['audit'] == candidate['publication']['audit'],
                        'Different shapes or publication order on one side')


def read(stamp, previous, load, mode, store):
    m, lines = draw.archived(stamp, store)
    pin = scene.session(m, stamp, previous, load, mode, surfaces=True, draws=True, budget=True)
    require(pin == FROZEN and lines.count(b.MARK) == 1, 'Wrong revision or missing completion')
    payload, = [line[len(b.DATA):] for line in lines if line.startswith(b.DATA)]
    data = json.loads(payload)
    trace, spans = validate(data, load, mode)
    r = m['result']
    return dict(id=stamp, mode=mode, load=load, pin=pin, data=data, trace=trace, spans=spans,
                start=r['engine_started_unix_s'], end=r['engine_ended_unix_s'],
                private=r['resources']['peak_private_commit_bytes'], rss=r['resources']['peak_working_set_bytes'])


def series(last, kind, load, store):
    receipt, _ = draw.archived(last, store)
    ids = receipt['previous'] + [last]
    modes = ['owned', 'owned'] if kind == 'original' else b.SERIES[kind]
    require(len(ids) == len(modes) and ids == sorted(set(ids)), 'Missing or duplicate processes')
    reader = draw.read if kind == 'original' else read
    runs = [reader(stamp, ids[:i], load, mode, store)
            for i, (stamp, mode) in enumerate(zip(ids, modes, strict=True))]
    for run in runs:
        require(run['pin'] == (draw.FROZEN if kind == 'original' else FROZEN), 'Changed inputs')
        compare(runs[0]['data'], run['data'])
    scene.ordered(runs)
    return runs


def charge(reservation, independent, catalogue_us, turns):
    """Sum wall intervals, never charge an inner counter in addition to its outer span.

    All returned costs are in 100 ns units. The live book uses µs. Its signed
    remaining allowance is reported separately for cross-checking the clocks.
    """
    frame, window = reservation
    ledger = {frame: dict(admission=window + independent + 10*catalogue_us, turns=[])}
    for t, owners in turns:
        row = ledger.setdefault(t['draw'], dict(admission=0, turns=[]))
        row['turns'].append(t['turn'])
        for name in ('resident', 'settlement', 'guest'):
            row[name] = row.get(name, 0) + 10*owners[name]
        # Replace the inner clock for member callbacks and controller
        # submissions with their larger, separately stamped envelopes.
        row['collision'] = row.get('collision', 0) + t['collision']
        row['book'] = 10*owners['spent']
    for d in ledger.values():
        d['total'] = sum(d.get(k, 0) for k in ('admission', 'resident', 'settlement', 'guest', 'collision'))
    return ledger


def first_use(admitted, step, charges):
    """Price a hypothetical transfer without changing either measured deadline.

    Keep route work and publication on their actual turn. Even the assumption
    that *all* selection and request setup can move ignores live dependencies.
    Its apparent headroom is a screening test, never a successful measurement.
    """
    actors = 10*sum(charges[name] for name in ('resident', 'settlement', 'guest'))
    searches = step['resident_planning'] + step['actor_planning'] + 10*charges['search']
    require(0 <= searches <= actors, 'First-use routing outside actor timers')
    setup = actors - searches
    live = searches + step['collision']
    return dict(admitted=admitted, actors=actors, searches=searches, setup=setup,
                publication=step['collision'], observed=actors + step['collision'],
                earlier_if_moved=admitted + setup, live_if_moved=live,
                margin_if_moved=draw.ALLOWANCE - max(admitted + setup, live))


def residual(step, charges):
    """Remove only this turn's own charges. No credit from its catch-up sibling."""
    actors = 10*sum(charges[name] for name in ('resident', 'settlement', 'guest'))
    charged = actors + step['collision']
    return dict(turn=step['turn'], total=step['total'], charged=charged,
                before_inspection=step['to_signal'] - charged,
                outside=step['total'] - charged, completion=step['completion'])


def costs(run, *, cold=False):
    sample = draw.costs(run)
    data = run['data']
    d = data['preparation']
    measured = account(data, run['trace'], run['load'], d['trial'], cold=cold)
    turns = sample['steps'] + sample['fresh']
    for i, t in enumerate(turns, 1):
        t['turn'] = i
        t['collision'] = t['publication'] if i <= b.N else t['before'] + t['models']
    ledger = charge(sample['reservation'], d['independent'][0], d['catalogue_us'],
                    zip(turns, measured, strict=True))
    opening = ledger[sample['reservation'][0]]
    opening['book'] = 10*d['receipt'][1]
    require(len(ledger) == 96 and max(x['book'] for x in ledger.values()) <= 10*d['rows'][-WIDTH + 3],
            'Incomplete preparation window')
    require(ledger[turns[0]['draw']]['turns'] == [1], 'First draw is not isolated')
    for tick in (43, 55, 57, 70):
        require(ledger[turns[tick - 1]['draw']]['turns'] == [tick, tick + 1], 'Lost a catch-up turn')
    sample['combined'] = ledger
    sample['measured'] = measured
    sample['transfer'] = first_use(opening['total'], turns[0], measured[0])
    require(sample['transfer']['observed'] == ledger[turns[0]['draw']]['total'],
            'First-use charge differs from the observed draw')
    sample['step_overruns'] = [
        residual(t, c) for t, c in zip(turns, measured, strict=True) if t['total'] > b.design.LIMIT
    ]
    metrics = sample['metrics']

    def mark(key, total, n=1):
        metrics['shared.' + key] = (total, n)

    mark('admission', opening['total'])
    mark('independent', d['independent'][0])
    mark('catalogue', 10*d['catalogue_us'])
    mark('extra_bytes', d['independent'][4])
    mark('extra_cycles', d['independent'][1])
    # Catalogue binding is already inside the measured catalogue setup.
    # This subtotal includes all three admission intervals exactly once.
    mark('admit_first', opening['total'] + ledger[turns[0]['draw']]['total'])
    mark('admit_step', opening['total'] + turns[0]['total'])
    mark('load_and_run', data.get('publication', {}).get('setup', [0])[0]
         + sample['reservation'][1] + d['independent'][0]
         + sum(t['total'] for t in turns) + data['handoff']['dispose'][0])
    mark('peak', max(x['total'] for x in ledger.values()))
    mark('draw', sum(x['total'] for x in ledger.values()), len(ledger))
    for label, idx in [('first', 1), ('extend', 11), ('after_edit', 43), ('unavailable', 55),
                      ('wake', 57), ('move', 70), ('floor_edit', 98), ('floor_wake', 100)]:
        row = ledger[turns[idx - 1]['draw']]
        keys = row['turns']
        for name in ('resident', 'settlement', 'guest', 'collision', 'total'):
            mark(label + '.' + name, row[name])
        for name in ('activate', 'search', 'select'):
            mark(label + '.' + name, 10*sum(measured[i - 1][name] for i in keys))
        for name in ('cycles', 'pool', 'host_cycles', 'completion_cycles', 'completion', 'net_bytes',
                     'net_objects', 'to_signal', 'inspection'):
            mark(label + '.' + name, sum(turns[i - 1][name] for i in keys))
        mark(label + '.full', sum(turns[i - 1]['total'] for i in keys))
        if idx <= b.N:
            for name in ('commands', 'publish_cycles', 'prep_cycles', 'base_command', 'group_command',
                         'models', 'switches', 'resident_planning', 'actor_planning'):
                mark(label + '.' + name, sum(turns[i - 1][name] for i in keys))
    for name in ('resident', 'settlement', 'guest', 'collision'):
        mark('draw.' + name, sum(row.get(name, 0) for row in ledger.values()), len(ledger))
    mark('active', sum(t['total'] for t in turns), len(turns))
    mark('cycles', sum(t['cycles'] for t in turns), len(turns))
    for key in ('pool', 'net_bytes', 'net_objects'):
        mark(key, sum(t[key] for t in turns), len(turns))
    return sample


def report(samples, indices):
    group = [samples[i] for i in indices]
    base = scene.report(samples, indices)
    for name in ('draws_over', 'late_prep_draws', 'prep_draw_peak'):
        del base[name]
    rows = [dict(id=s['id'], frame=n, **row) for s in group for n, row in s['combined'].items()]
    base.update(draws=len(rows), peak=max(rows, key=lambda a:a['total']),
                late_draws=[x for x in rows if x['total'] > draw.ALLOWANCE],
                late_book=[x for x in rows if x['book'] > draw.ALLOWANCE])
    for name, turn in [('first', 1), ('overlap', 43), ('movement', 70), ('restart', 100)]:
        base[name] = [row for row in rows if turn in row['turns']]
    base['combined_deadline'] = b.deadlines(enumerate(
        (r['total'] for s in group for r in s['steps'] + s['fresh']), 1))
    base['transfers'] = [dict(id=s['id'], **s['transfer']) for s in group]
    base['step_overruns'] = [dict(id=s['id'], **r) for s in group for r in s['step_overruns']]
    require(len(base['step_overruns']) == base['combined_deadline']['over'],
            'Unaccounted step overruns')
    return base


def reconcile(controls, deep, pairs):
    require(len(controls) == 2 and len(deep) == 4 and len(pairs) == 12, 'Incomplete workload')
    scene.ordered(controls + deep + pairs)
    require(all(r['mode'] == 'owned' and r['pin'] == draw.FROZEN for r in controls)
            and all(r['pin'] == FROZEN for r in deep + pairs), 'Changed controls or build')
    for runs, schedule in ((deep, 'deep'), (pairs, 'pairs')):
        require([r['mode'] for r in runs] == b.SERIES[schedule], 'Wrong order of comparisons')
    for r in deep + pairs:
        compare(controls[0]['data'], r['data'])
        compare(deep[0]['data'], r['data'])
    compare(deep[2]['data'], deep[3]['data'])
    samples = [costs(r) for r in pairs]
    metrics = {}
    for key, (_, count) in samples[0]['metrics'].items():
        require(all(s['metrics'][key][1] == count for s in samples), 'Changed metric denominator')
        metrics[key] = b.contrast([s['metrics'][key][0] for s in samples], count)
    ref, trial = zip(*b.PAIRS, strict=True)
    evidence = []
    for r in deep:
        audit = report([costs(r)], [0])
        h = r['data']['handoff']
        nav = b.rows(h['navigation'], 16, b.N)
        faces = b.rows(h['surfaces'], 5, b.N)
        floor = b.rows(h['support'], 12, 24)
        evidence.append(dict(id=r['id'], mode=r['mode'], peak=audit['peak'], late=audit['late_draws'],
                             steps=audit['combined_deadline'], rays=sum(x[8] for x in nav),
                             volumes=sum(f[0] for f in faces), recast=sum(f[3] for f in faces),
                             edited_rays=sum(s[2] for s in floor), edited_recast=sum(s[9] for s in floor)))
    return dict(inputs=FROZEN, original=draw.side([draw.costs(r) for r in controls], [0, 1]),
                controls=report(samples, [0, 1]), reference=report(samples, ref), trial=report(samples, trial),
                metrics=metrics, audits=evidence, edit=deep[0]['data']['handoff']['edit'])


def analyze(small, pressure):
    jobs, cases = [], {}
    store = draw.Store(draw.ARCHIVE/'chunks')
    for load, ids in (('small', small), ('pressure', pressure)):
        groups = [series(stamp, kind, load, store) for stamp, kind in
                  zip(ids, ('original', 'deep', 'pairs'), strict=True)]
        cases[load] = reconcile(*groups)
        jobs.extend(r for group in groups for r in group)
    scene.ordered(sorted(jobs, key=lambda r:r['id']))
    require(cases['small']['edit'] == cases['pressure']['edit'], 'Publication load affected ground contact')
    return cases


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ('small', 'pressure'):
        parser.add_argument('--' + name, nargs=3, required=True, metavar=('UNCHANGED', 'AUDIT', 'PAIRS'))
    parser.add_argument('--details', action='store_true')
    args = parser.parse_args()
    cases = analyze(args.small, args.pressure)
    if args.details:
        print(json.dumps(cases, indent=2))
        return
    for workload, case in cases.items():
        print(workload, 'draws / late / peak µs, first use and overlap µs, full step misses')
        for k in ('controls', 'reference', 'trial'):
            d = case[k]
            print(k, d['draws'], len(d['late_draws']), d['peak']['total']/10,
                  *[[r['total']/10 for r in d[event]] for event in ('first', 'overlap')],
                  d['combined_deadline']['over'])
        for row in case['trial']['late_draws']:
            print('late', row['id'], row['frame'], row['turns'], row['total']/10,
                  {k: row[k]/10 for k in ('admission', 'resident', 'settlement', 'guest', 'collision') if k in row})
        for row in case['trial']['step_overruns']:
            print('late turn', row['id'], row['turn'], 'µs through inspection', row['total']/10,
                  'outside preparation', row['outside']/10, 'completion', row['completion']/10)


if __name__ == '__main__':
    main()
