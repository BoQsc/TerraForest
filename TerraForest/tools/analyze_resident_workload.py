# SPDX-License-Identifier: 0BSD
"""Audit the fixed M2 actor workload offline. Never launch Godot or qualify a route."""
import argparse
import math
import re
import sys
from statistics import median

import analyze_resident_first_use as clock
import analyze_resident_rig as rig
from analyze_resident_display import ASSETS
from analyze_resident_recovery import BASE, load_manifest, payload, require
from retained_artifacts import Store, verify

DOC = clock.HERE/'docs/RUNTIME_M2_WORKLOAD.md'
SCENE = 'resident_workload'
STEPS = 288
RAMP = 15
# Living capacity, starts with twelve physical actors in the measured window.
CASES = ((0, False), (1, False), (6, False), (16, False), (16, True))
LABELS = ('Empty', 'One', 'Six', 'Sixteen', 'Sixteen + 12')
SHA = re.compile('[0-9a-f]{64}')


def schedule(n, full):
    """Roster slots, actually living, physical corpses and held packets after each solve."""
    if full:
        for i in range(1, 7):
            yield 14-2*i, 12-2*i, 2*i, 0
        yield 0, 0, 12, 0
        for i in range(2, 17, 2):
            yield i, i, 12, 0
    yield from [(n, n, 12 if full else 0, 0)] * STEPS
    if n:
        deaths = 2 if n == 16 else 1
        left = n-deaths
        if full:
            yield n, n, 12, 12
            yield n, left, 14, 0
        else:
            yield n, left, deaths, 0
            yield left, left, deaths, deaths
        kept = 12 if full else deaths
        yield left, left, kept, 0
        yield n, n, kept, 0
        yield n, n, kept, 0
    yield 0, 0, 0, 0


def observe(row, expected):
    work, state, bones = rig.live_signature(row)
    slots, living, bodies, held = expected
    require(len(row) == 13 and len(row[0]) == 8 and
            ((work or [0])[0], row[7], bones, row[8]) == (slots, living, bodies*15, held)
            and 0 <= row[3][1] <= bones and 0 <= row[9] < 960
            and row[9] <= row[5] <= row[9]*(bodies-held)
            and 0 <= row[11] <= 2 and row[12] >= 0
            and all(SHA.fullmatch(x) for x in (state, row[4], row[6])),
            'Missing actor, body, held frame or complete contact observation')
    # Exclude sampled costs and local timings, keep every other observation.
    return work, tuple(row[2:12])


def validate_world(w, case, tick, *, primitives=False):
    n, full = case
    rows, work = w['times'], w['work']
    expected = list(schedule(n, full))
    require((w['n'], w['full']) == case and len(work) == len(expected), 'Changed encounter')
    clock.timeline(rows, tick, len(expected))
    signatures = [observe(r, exp) for r, exp in zip(work, expected, strict=True)]
    deaths = (14 if full else 2 if n == 16 else int(n > 0))
    exits = 2 if n == 16 else int(n == 6)
    count = deaths + exits + n
    active = sum(rigs-held for _, _, rigs, held in expected)
    pauses = sum(held for _, _, _, held in expected)
    life, contact = w['owner'], w['recovery']
    require(life['admitted'] == life['released'] == count and
            life['deaths'] == life['activated'] == deaths and
            life['completed'] == len(rows) and life['last'] == tick+len(rows)-1 and
            life['turns'] == sum(r[1] for r in expected)+exits+n and
            life['physical'] == active+deaths and
            life['suspended'] == life['woken'] == pauses and
            not any(life[k] for k in ('fault','open','active','canceled','restored')),
            'Unbalanced turns, transitions or queued exits')
    require(contact['attached'] == contact['retired'] == deaths and
            contact['frames'] == active and contact['paused'] == pauses and
            contact['high'] == max(r[2] for r in expected) and
            contact['points'] == sum(r[5] for r in work) and
            contact['packet_peak'] == max(r[9] for r in work) and
            not any(contact[k] for k in ('ambiguous','clipped','exhausted','incomplete','invalid')),
            'Contact loss, clipping or late publication')
    clock.complete(w['first'], deaths)
    s, c = rig.bound(w['first']), w['collision']
    require(s['registered'] == s['consumed'] == min(2, count) and
            s['consumed'] + s['misses'] == s['clip_bindings'] == s['policy_reads'] == count and
            c['capacity'] == 6 and c['requests'] == c['prepared']+c['fallback'] == (0 if primitives else deaths) and
            c['shapes'] == 45*c['prepared'] and c['fitted_bodies'] == 15*c['prepared'] and
            not any(c[k] for k in ('held','outstanding','queued','stale','launch_failures')) and
            (not n or (c['source_vertices'], c['selected']) == ((0, 0) if primitives else (12082, 12136))),
            'Incorrect admission, preparation or collision path')
    events = [t-(RAMP if full else 0) for t,(slots,living,_,_) in enumerate(expected)
              for _ in range(slots-living)]
    require(len(w['geometry']) == deaths and all(
        at == t and identity == i and g['count'] == (15 if primitives else 45) and SHA.fullmatch(g['sha256'])
        for i, (t, (at, identity, g)) in enumerate(zip(events, w['geometry'], strict=True), 1)),
        'Changed death tick, shape count or identity')
    require(w['bytes'] == (48+1280*deaths if deaths else 0) and
            (SHA.fullmatch(w['save']) if n else w['save'] == '') and
            all(len(w[k]) == 8 for k in ('opened','bound','drain')) and
            len(w['peaks']) >= 5 and all(len(p) == 4 for p in w['peaks']), 'Lost save or memory sample')
    return life, signatures, w['save'], w['geometry'], c['fallback']


def read_pair():
    root = BASE.parent/'retained_artifacts'
    archive = load_manifest(root/'resident-workload-owner-20261217.archive.json')
    meta = archive['provenance']
    require((meta['base'], meta['owner'], meta['scored']) == ('a3434660', 'resident-workload', False)
            and len(meta['captures']) == 2, 'Expected one unscored pair')
    verify(archive, Store(root/'chunks'))
    members = {x['path']:x['sha256'] for x in archive['files']}
    previous, samples = [], []
    reference = None
    for entry in meta['captures']:
        stamp, receipt, _ = entry
        require(members[f'reports/checks/{stamp}/run.json'] == receipt and stamp not in previous,
                'Untracked or repeated survey')
        key, log = rig.qualify(entry, 'M', previous, scene=SCENE)
        pin = key[1]
        clock.pinned(pin, {**members, **{k:pin['sources'][k] for k in ASSETS}})
        data = payload(log, 'WORKLOAD_RESULT ')
        require('WORKLOAD_CHECK passed=true' in log and data['qpc'] > 0 and
                data['workers'] == pin['logical'] == 12 and data['section'] == rig.SECTION,
                'Changed clock, worker coverage or fixture')
        tick, signatures = 2, []
        for w, case in zip(data['worlds'], CASES, strict=True):
            signatures.append(validate_world(w, case, tick))
            tick += len(w['times'])
        actual = key, data['qpc'], signatures
        if reference is not None:
            require(actual == reference, 'Changed inputs, work, ordered contacts, state or save')
        reference = actual
        previous.append(stamp)
        samples.append(data)
    return samples, previous


def distribution(rows, hz):
    durations = sorted(map(clock.span, rows))
    count = len(rows)
    worst = durations[-1]
    require(durations[0] > 0 and hz > 0, 'Invalid step time')
    return [count, sum(clock.exceeded(t, hz) for t in durations),
            *(clock.ms(t, hz) for t in (median(durations), durations[math.ceil(.95*count)-1],
                                        durations[math.ceil(.99*count)-1], worst)),
            f'{(3*hz-worst*1000)/hz:+.3f}']


def pursuit(w):
    at = RAMP if w['full'] else 0
    return list(zip(w['times'][at:at+STEPS], w['work'][at:at+STEPS], strict=True))


def window(label, samples, select):
    series = [distribution(select(data), data['qpc']) for data in samples]
    require(series[0][0] == series[1][0], 'Different sample sizes')
    return [label, series[0][0], *(rig.joined(pair) for pair in zip(series[0][1:], series[1][1:], strict=True))]


def cost_tables(samples, earlier):
    def paired(select):
        return rig.joined(select(data) for data in samples)

    windows, bursts, ops, costs, support = [], [], [], [], []
    for i, label in enumerate(LABELS):
        def steady(data):
            return [r for r,_ in pursuit(data['worlds'][i])]
        windows.append(window(label, samples, steady))
        w = samples[0]['worlds'][i]
        c = w['collision']
        steady_work = [row for _,row in pursuit(w)]
        sums = [sum((r[1] or [0]*12)[k] for r in steady_work) for k in (0,1,2,9,10,11)]
        ops.append([label, *sums, steady_work[-1][10], sum(r[5] for r in steady_work)])
        if i:
            def transition(data, at):
                return clock.ms(clock.span(data['worlds'][i]['times'][at-6]), data['qpc'])
            bursts.append([label, *(paired(lambda d: transition(d, j)) for j in range(6))])
        support.append([label, w['owner']['admitted'], w['first']['supply']['misses'],
                        f"{c['prepared']} / {c['fallback']}", w['recovery']['high'], w['bytes'],
                        paired(lambda d: d['worlds'][i]['first']['supply']['peak_us'])])
        for number, data in enumerate(samples, 1):
            world, hz = data['worlds'][i], data['qpc']
            durations = [clock.step_cost(row) for row in steady(data)]
            all_steps = [clock.step_cost(row) for row in world['times']]
            setup = [world['opened'], world['bound']]
            costs.append([label, number, clock.ms(setup[1][0], hz), clock.cpu(durations),
                          clock.cpu(all_steps), clock.totals(setup),
                          clock.totals([row[0] for row in world['work']]), clock.totals([world['drain']])])
    def cap(data):
        return data['worlds'][-1]

    for label, awake in [('All awake', 180), ('All asleep', 0)]:
        windows.append(window(label, samples, lambda d: [r for r,x in pursuit(cap(d)) if x[3][1] == awake]))
    windows += [window('Six death pairs', samples, lambda d: cap(d)['times'][:6]),
                window('Eight arrival pairs', samples, lambda d: cap(d)['times'][7:15]),
                window('All five rooms', samples, lambda d: [r for w in d['worlds'] for r in w['times']])]
    crowd = [data for mode,data in earlier['model_crowd'] if mode == 'M']
    previous = [window('13 living', crowd, lambda d: d['worlds'][0]['times'][:STEPS]),
                window('13 during recovery', crowd, lambda d: d['worlds'][1]['times'][:576]),
                window('13 + six restored', crowd, lambda d: d['worlds'][1]['times'][576:864])]
    header = ['Window', 'Steps per run', 'Over 3 ms', 'Median', 'p95', 'p99', 'Maximum', 'Worst margin']
    return {
        'pursuit': rig.table(header, windows),
        'events': rig.table(['Starting load','Tick 288','289','290','291','292','293'], bursts),
        'saved': rig.table(header, previous),
        'work': rig.table(['Window','Living turns','Slides','Route work','Guards','Rays','Sweeps','Damage','Fresh contact points'], ops),
        'service': rig.table(['Room','Admissions','No ready actor','Prepared / fallback deaths','Peak corpses',
                              'Snapshot bytes','Peak refill µs'], support),
        'cpu': rig.table(['Room','Run','Roster ms','Pursuit CPU','All steps CPU','Setup net','Steps net','Drain net'], costs),
    }


def residuals(w, hz):
    """Same-row diagnostic only. Keep all work outside the living callbacks."""
    result = []
    for row, work in pursuit(w):
        actor_us = work[1][3]
        require(0 <= actor_us*hz <= clock.segments(row)[0]*1_000_000, 'Callback outside measured phase')
        result.append(clock.span(row)*1_000_000 - actor_us*hz)
    return sum(clock.exceeded(t, hz*1_000_000) for t in result), clock.ms(max(result), hz*1_000_000)


def screens(samples):
    rows = []
    for data in samples:
        hz = data['qpc']
        one, encounter, loaded = [data['worlds'][i] for i in (1, 3, 4)]
        cook = one['collision']['build_us']
        require(0 < cook*hz <= clock.segments(one['times'][STEPS])[1]*1_000_000,
                'Construction outside death step')
        peak = max(p[1] for w in data['worlds'] for p in w['peaks'])
        rows.append([clock.ms(cook, 1_000_000), *residuals(encounter, hz), *residuals(loaded, hz),
                     sum(w['owner']['turns'] for w in data['worlds']),
                     sum(w['recovery']['points'] for w in data['worlds']),
                     f"{peak/2**20:.2f} / {data['peak']/2**20:.2f}"])
    labels = ['One death, construction alone (ms)', '16, residual misses', '16, worst residual (ms)',
              '16 + 12, residual misses', '16 + 12, worst residual (ms)', 'Living turns with final exits',
              'Fresh points, all rooms', 'Peak process / engine (MiB)']
    return rig.table(['Diagnostic', 'Run 1', 'Run 2'], zip(labels, *rows, strict=True))


def gates(samples):
    failed = set()
    for data in samples:
        for label, w in zip(LABELS, data['worlds'], strict=True):
            if any(clock.exceeded(clock.span(row), data['qpc']) for row in w['times']):
                failed.add(label+' steps')
            if w['first']['supply']['overruns']:
                failed.add(label+' refill')
    return sorted(failed)


def report():
    samples, ids = read_pair()
    earlier = rig.original_evidence(*rig.archive('owner'))
    require(rig.original_step(earlier) in (clock.HERE/'docs/RUNTIME_IMPLEMENTATION_PLAN.md').read_text('utf-8'),
            'Changed historical first use or recovery measurements')
    tables = cost_tables(samples, earlier)
    tables['screens'] = screens(samples)
    return tables, ids, gates(samples)+rig.barriers(earlier, original=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--check', action='store_true', help='Verify every retained table and capture ID')
    parser.add_argument('--require-pass', action='store_true', help='Return 2 on a measured budget miss')
    args = parser.parse_args()
    tables, ids, failed = report()
    if args.check:
        document = DOC.read_text('utf-8')
        require(all(document.count(s) == 1 for s in [*tables.values(), *ids]), 'Changed workload evidence')
        require(('**Current content exceeds 3 ms.**' in document) == bool(failed), 'Stale content decision')
    else:
        sys.stdout.reconfigure(encoding='utf-8')
        for label, table in tables.items():
            print(label, table, sep='\n')
    print('Verified two unchanged surveys and earlier M controls. No route scored.')
    print('Over budget in '+', '.join(failed)+'.' if failed else 'Workload checks alone cannot qualify routes.')
    if args.require_pass and failed:
        raise SystemExit(2)


if __name__ == '__main__':
    main()
