# SPDX-License-Identifier: 0BSD
"""Reconcile collision publication, commands and admission by process frame. Offline only."""
import argparse
import hashlib
import json
from pathlib import Path
import re

import analyze_world_handoff as scene
from analyze_world_handoff import b, pub, require
from retained_artifacts import Store, load_manifest

ROOT = Path(__file__).resolve().parents[1]
ARCHIVE = ROOT/'reports/retained_artifacts'
WIDTH = 19
# Eleven short tests run during the known loss of coverage at 55. The
# actor pool can defer some if its own live time guard fires. Reject
# that comparison even when movement and final saves happen to match.
PLANNING = dict.fromkeys((1, 12, 24, 36, 43, 48, 60, 72, 84, 96), 1)
PLANNING[55] = 11
ALLOWANCE = 7500  # 10 MHz clock, 750 microseconds
BASE = 'f2bd8758dfbb714a7e4ea9e3cb49b2bb9ff7a386d04d146b52db2a7a38ad9427'
FROZEN = 'a05011d0c01905f6d874ff09272ce0b490ff148558a873a6c4e2e8ce9fe30189'
# Same count and order of bodies and of attached parts. On first use
# there are four different boxes. On focus change there are three.
# The additional cold group at 11 has no peer in that pass.
EVENTS = {**pub.EVENTS, 1: (135, 141, 14, 0, 4, 48), 44: (135, 135, 33, 65, 3, 65),
          70: (135, 135, 33, 33, 0, 68), 71: (135, 135, 33, 33, 0, 68)}


def validate(data, load, mode, *, events=EVENTS, static_work=b.STATIC_WORK, world=scene.WORLD, demand=False):
    deep, trial = mode.startswith('deep-'), mode.endswith('owned')
    trace, spans = scene.validate_scene(data, 'deep-owned' if deep else 'owned', surfaces=True,
                                        static_work=static_work, world=world, demand=demand)
    pub.model_work(data, load, False, events=events if trial else pub.EVENTS)
    d = data['draw_cost']
    require(load in ('pressure', 'small') and d['trial'] is trial and d['publications'] == b.N,
            'Wrong model owner or publication count')
    if load == 'pressure':
        p = data['publication']
        require(p['digest'] == scene.MODELS and (not deep or trial or p['audit'] == scene.BATCHES),
                'Body lifetime or revision changed')
    if load == 'pressure' and deep:
        require(d['capacity'] == [320, 320, 384 if trial else 640, 320]
                and (d['rays'], d['hits'], d['geometries']) == (1960, 373, 1125)
                and all(b.HASH.fullmatch(d[key]) for key in ('membership', 'contact')),
                'Missing geometry, ray or capacity audit')
    else:
        require(set(d) == {'trial', 'publications', 'rows'}, 'Audit mixed with timing')
    for i, (row, span, r) in enumerate(zip(trace[:b.N], spans, b.rows(d['rows'], WIDTH, b.N), strict=True), 1):
        require(r[16] == PLANNING.get(i, 0) and min(r[17:19]) >= 0 and
                (not deep or r[16] == data['handoff']['details'][(i-1)*12]), f'Actor planning changed at {i}')
        require(row[3] <= r[0] < r[1] <= row[5] and r[2] > 0 and r[3] >= 0
                and r[8] > 0 and min(r[9:11]) >= 0 and r[11] in (0, 1) and r[14:16] == row[:2]
                and r[8] <= span[5] and r[10] <= span[10] and r[2]+row[14]+sum(span[2:7]) <= row[16]
                and r[3]+row[15]+sum(span[7:12]) <= row[24], f'Invalid publication interval at {i}')
        if load == 'pressure' and i in EVENTS:
            require(row[5] <= r[4] < r[5] <= row[6] and 0 < r[6] <= row[14] and 0 <= r[7] <= row[15],
                    f'Missing command at {i}')
        else:
            require(not any(r[4:8]), f'Unexpected command at {i}')
        # The two route timers are independent, nested in the host and outside
        # the group command. Check before adding their costs to the wider draw.
        require(10*(r[17]+r[18])+r[5]-r[4] <= row[6]-row[5], f'Planning outside host at {i}')
    return trace, spans


def archived(stamp, store):
    """Read the three verified files from the same exited process without restoring them."""
    require(isinstance(stamp, str) and re.fullmatch(r'\d{8}T\d{12}Z', stamp), 'Bad receipt ID')
    record = load_manifest(ARCHIVE/('world-draw-'+stamp+'.archive.json'))
    folder = ROOT/'reports/checks'/stamp
    require(Path(record['source_root']).resolve() == folder.resolve()
            and record['provenance']['kind'] == 'world-draw'
            and sorted(f['path'] for f in record['files']) == ['console.log', 'engine.log', 'run.json'],
            'Wrong archive owner')
    payloads = {}
    for entry in record['files']:
        content = b''.join(store.get(key) for key in entry['chunks'])
        require(len(content) == entry['bytes'] and hashlib.sha256(content).hexdigest() == entry['sha256'],
                'Incomplete archive member')
        payloads[entry['path']] = content
    require(hashlib.sha256(payloads['run.json']).hexdigest() == record['provenance']['run_sha256'],
            'Different launch receipt')
    return json.loads(payloads['run.json']), payloads['console.log'].decode('utf-8').splitlines()


def read(stamp, previous, load, mode, store):
    m, lines = archived(stamp, store)
    pin = scene.session(m, stamp, previous, load, mode, surfaces=True, draws=True)
    require(lines.count(b.MARK) == 1, 'Missing completion marker')
    payload, = [line[len(b.DATA):] for line in lines if line.startswith(b.DATA)]
    data = json.loads(payload)
    trace, spans = validate(data, load, mode)
    r = m['result']
    return dict(id=stamp, mode=mode, pin=pin, sources=m['fixed_inputs'], data=data, trace=trace, spans=spans,
                start=r['engine_started_unix_s'], end=r['engine_ended_unix_s'],
                private=r['resources']['peak_private_commit_bytes'], rss=r['resources']['peak_working_set_bytes'])


def compare(reference, candidate):
    scene.compare(reference, candidate)
    if 'publication' in reference:
        a, d = (item['publication'] for item in (reference, candidate))
        require(a['digest'] == d['digest'] and a['work'][:4] == d['work'][:4]
                and sum(a['work'][4:]) == sum(d['work'][4:]), 'Changed bodies, revisions or attachments')
        if reference['deep'] and candidate['deep']:
            left, right = (item['draw_cost'] for item in (reference, candidate))
            require(all(left[k] == right[k] for k in ('membership', 'contact', 'rays', 'hits', 'geometries')),
                    'Changed contact, query or batch membership')
            if left['trial'] == right['trial']:
                require(a['audit'] == d['audit'], 'Changed physical shape work on the same side')


def series(last, kind, load, store):
    if kind == 'original':
        _, m = b.files(last)
        modes = ['owned', 'owned']
    else:
        m, _ = archived(last, store)
        modes = b.SERIES[kind]
    ids = m['previous']+[last]
    require(len(ids) == len(modes) and ids == sorted(set(ids)), 'Missing or repeated runs')
    runs = []
    for i, (stamp, mode) in enumerate(zip(ids, modes, strict=True)):
        if kind == 'original':
            run = scene.read(stamp, ids[:i], load, mode, surfaces=True)
            require(run['pin'] == BASE, 'Different build before implementation')
        else:
            run = read(stamp, ids[:i], load, mode, store)
        if i:
            require(run['pin'] == runs[0]['pin'], 'Changed build within series')
            compare(runs[0]['data'], run['data'])
        runs.append(run)
    scene.ordered(runs)
    return runs


def costs(run):
    """Charge work once on the draw where it occurs. CPU counters overlap elapsed time."""
    sample = scene.measures(run)
    totals = sample['metrics']
    cells = {}
    draw, admission = sample['reservation']
    cells[draw] = [('admission', 0, admission)]
    rows = b.rows(run['data']['draw_cost']['rows'], WIDTH, b.N)
    for step, row in zip(sample['steps'], rows, strict=True):
        commands = row[1]-row[0]+row[5]-row[4]
        step.update(commands=commands, publication=step['models']+commands, publish_cycles=row[8],
                    base_command=row[1]-row[0], group_command=row[5]-row[4],
                    actor_planning=10*row[17], resident_planning=10*row[18],
                    publish_cpu=row[9], publish_switches=row[10], publish_moves=row[11],
                    publish_bytes=row[12], publish_objects=row[13], positive_bytes=max(0, row[12]),
                    positive_objects=max(0, row[13]), prep_cycles=row[2]+row[6]+row[8])
        require(step['publication'] <= step['total'], 'Overlapping commands and model pass')
        cells.setdefault(step['draw'], []).append(('main', step['tick'], step['publication']))
    for step in sample['fresh']:
        # Include the entire pre-host edit window on the new floor. Its
        # first and last stamps include the floor mutation and invalidation.
        cells.setdefault(step['draw'], []).append(('floor', step['tick'], step['before']+step['models']))
    draws = {d: sum(s[2] for s in spans) for d, spans in cells.items()}
    checks = [s for s in sample['steps'] if s['tick'] in (70, 71)]
    require(checks[0]['draw'] == checks[1]['draw'] and checks[0]['following'] == 1
            and checks[1]['following'] == 0, 'Different consecutive-turn workload')
    shared = checks[0]['draw']
    require(cells[shared] == [('main', s['tick'], s['publication']) for s in checks], 'Changed movement draw')
    for section, ticks in (('models', range(1, b.N+1)), ('first_use', [1]), ('admit_more', [11]),
                           ('exchange', [44]), ('translation', [70, 71]), ('evict', [92]),
                           ('events', sorted(EVENTS)), ('quiet', sorted(set(range(1, b.N+1))-EVENTS.keys()))):
        for key in ('models', 'commands', 'publication', 'publish_cycles', 'publish_cpu', 'publish_switches',
                    'publish_moves', 'publish_bytes', 'publish_objects', 'positive_bytes', 'positive_objects',
                    'actor_planning', 'resident_planning', 'base_command', 'group_command',
                    'prep_cycles', 'completion', 'inspection', 'total', 'cycles', 'pool'):
            # Both translations are one unit. Never divide the load over two budgets.
            totals[section+'.'+key] = (sum(sample['steps'][n-1][key] for n in ticks),
                                        1 if section == 'translation' else len(ticks))
    totals['draw.peak'] = (max(draws.values()), 1)
    totals['draw.elapsed'] = (sum(draws.values()), len(draws))
    # The settlement and resident planners have independent measurements.
    # Charge both in an additional lower bound. Keep them out of claims
    # about the collision publisher itself. Neither is nested in its markers.
    including_plans = draws.copy()
    for step in sample['steps']:
        including_plans[step['draw']] += step['actor_planning']+step['resident_planning']
    sample.update(id=run['id'], cells=cells, ledger=draws, shared=shared, with_plans=including_plans)
    return sample


def side(samples, chosen):
    result = scene.report(samples, chosen)
    # The scene reader covers only model markers and the slot reservation.
    # This report replaces its lower bound with all measured preparation.
    for key in ('draws_over', 'late_prep_draws', 'prep_draw_peak'):
        del result[key]
    draws = [dict(id=s['id'], draw=d, cost=t, entries=s['cells'][d])
             for i in chosen for s in [samples[i]] for d, t in s['ledger'].items()]
    extended = []
    for i in chosen:
        s = samples[i]
        for draw, cost in s['with_plans'].items():
            if cost <= ALLOWANCE:
                continue
            rows = [r for r in s['steps'] if r['draw'] == draw]
            actor = sum(r['actor_planning'] for r in rows)
            resident = sum(r['resident_planning'] for r in rows)
            require(s['ledger'][draw]+actor+resident == cost, 'Uncharged planning')
            extended.append(dict(id=s['id'], draw=draw, total=cost, excess=cost-ALLOWANCE,
                                 entries=s['cells'][draw], actor=actor, resident=resident,
                                 remaining=ALLOWANCE-actor-resident))
    result.update(draws=len(draws), peak=max(draws, key=lambda x:x['cost']),
                  with_plans_peak=max(((samples[i]['id'], d, v) for i in chosen
                                       for d, v in samples[i]['with_plans'].items()), key=lambda x:x[2]),
                  with_plans_late=extended,
                  missed=[p for p in draws if p['cost'] > ALLOWANCE],
                  movement=[samples[i]['ledger'][samples[i]['shared']] for i in chosen],
                  movement_with_plans=[samples[i]['with_plans'][samples[i]['shared']] for i in chosen])
    return result


def reconcile(controls, deep, pairs):
    require(len(controls) == 2 and len(deep) == 4 and len(pairs) == 12, 'Missing controls, audits or pairs')
    scene.ordered(controls+deep+pairs)
    require(all(r['pin'] == BASE for r in controls)
            and all(r['pin'] == deep[0]['pin'] for r in deep+pairs), 'Mixed workload or build')
    for runs, modes in ((deep, b.SERIES['deep']), (pairs, b.SERIES['pairs'])):
        require([r['mode'] for r in runs] == modes, 'Changed order')
        for run in runs:
            compare(controls[0]['data'], run['data'])
            compare(runs[0]['data'], run['data'])
    compare(deep[-2]['data'], deep[-1]['data'])
    samples = [costs(run) for run in pairs]
    metrics = {}
    for key, (_, count) in samples[0]['metrics'].items():
        require(all(s['metrics'][key][1] == count for s in samples), 'Changed metric denominator')
        metrics[key] = b.contrast([s['metrics'][key][0] for s in samples], count)
    reference, trial = zip(*b.PAIRS, strict=True)
    evidence = []
    for r in deep:
        proofs = {k:v for k, v in r['data']['draw_cost'].items() if k != 'rows'}
        detail = costs(r)
        evidence.append(dict(id=r['id'], mode=r['mode'], proof=proofs,
                             publication=r['data'].get('publication', {}).get('audit'),
                             peak=max(detail['ledger'].values()), step=detail['scene']['deadline']['peak'],
                             excess=[(k,v) for k,v in detail['ledger'].items() if v>ALLOWANCE]))
    original = scene.report([scene.measures(r) for r in controls], [0,1])
    return dict(inputs=deep[0]['pin'], original=original, audits=evidence,
                controls=side(samples, [0,1]), reference=side(samples, reference), trial=side(samples, trial),
                metrics=metrics, edit=deep[0]['data']['handoff']['edit'])


def analyze(small, pressure):
    jobs = []
    cases = {}
    store = Store(ARCHIVE/'chunks')
    for load, ids in (('small', small), ('pressure', pressure)):
        groups = [series(stamp, kind, load, store) for stamp, kind in
                  zip(ids, ('original', 'deep', 'pairs'), strict=True)]
        cases[load] = reconcile(*groups)
        jobs.extend(r for group in groups for r in group)
    scene.ordered(sorted(jobs, key=lambda x:x['id']))
    require(cases['small']['inputs'] == cases['pressure']['inputs'] == FROZEN,
            'Different inputs from the two audited workloads')
    require(cases['small']['edit'] == cases['pressure']['edit'], 'Model load changed support')
    return cases


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ('small', 'pressure'):
        parser.add_argument('--'+name, nargs=3, required=True, metavar=('UNCHANGED', 'AUDIT', 'PAIRS'))
    parser.add_argument('--details', action='store_true')
    args = parser.parse_args()
    cases = analyze(args.small, args.pressure)
    if args.details:
        print(json.dumps(cases, indent=2))
        return
    for workload, case in cases.items():
        print(workload, 'live draws / late / peak us, consecutive turns us, main and edited step misses')
        for k in ('controls', 'reference', 'trial'):
            side_data = case[k]
            print(k, side_data['draws'], len(side_data['missed']), side_data['peak']['cost']/10,
                  [v/10 for v in side_data['movement']], side_data['full']['over'], side_data['edited']['over'])
        print('trial movement including planning us', [v/10 for v in case['trial']['movement_with_plans']])
        for r in case['trial']['with_plans_late']:
            print(r['id'], 'draw', r['draw'], 'including planning us', r['total']/10,
                  'over by', r['excess']/10, 'remaining after planning', r['remaining']/10)
        print('A, B, control spread, pairs lower and higher beyond spread')
        for metric in ('translation.publication', 'translation.publish_cycles', 'first_use.publication',
                       'admit_more.publication', 'exchange.publication', 'models.publication',
                       'quiet.publication', 'live.total', 'all.completion'):
            m = case['metrics'][metric]
            divisor = 1 if metric.endswith('cycles') else 10
            print(metric, *(round(m[k]/divisor,2) for k in ('reference', 'candidate', 'noise')),
                  m['clears'], m['worse'])


if __name__ == '__main__':
    main()
