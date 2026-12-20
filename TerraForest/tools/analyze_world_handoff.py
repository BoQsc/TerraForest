# SPDX-License-Identifier: 0BSD
"""Verify world submissions through the following stock-engine boundary. Offline only."""
import argparse
import hashlib
import json
from statistics import median

import analyze_world_publication as pub
from analyze_world_publication import b, read_check_console, require, validate_process

PINS = pub.TRIAL | {
    'tests/world_handoff.gd', 'tools/build_resident_world.py',
    '.build/resident_world/resident.dll', '.build/resident_world/resident.gdextension',
    '.build/resident_world/receipt.json', 'addons/characters/runtime/resident_driver.gd',
    'addons/characters/runtime/resident_binding.gd', 'addons/world_runtime/actor_world.gd',
    'addons/tf_actors/actor_population.gd', 'addons/characters/runtime/resident_world_binding.hpp',
    'addons/characters/runtime/resident_step.hpp'}
SURFACE_PINS = {'engine', 'selected', '.godot/extension_list.cfg', 'fixed', 'all'}
ORIGINAL = '4797f85fba000b604b9f348dfd3ea0a0ff92e6c991b349f31907003652e0f475'
RUNTIME = {'world', 'clock', 'actors', 'addons/characters/runtime/resident_driver.gd',
           'addons/tf_actors/actor_population.gd', 'addons/world_runtime/actor_world.gd'}
# The controls predate the optional new library and the extra post-test fault cases.
HARNESS = {'selected', 'tests/world_boundary.gd', 'tests/world_handoff.gd', 'tools/run_world_publication.py',
           'tests/world_boundary_scene.gd', 'tests/world_publication.gd'}
FROZEN = PINS - RUNTIME - HARNESS
CASES = ('floor', 'moved', 'second', 'excluded', 'gap', 'step', 'slope', 'scaled', 'compound',
         'obstruction', 'triangle', 'far', 'unavailable', 'short')
# Previous measured world, with both its clock and model publisher selected.
WORLD = '6876fe2f27a5274d449486b404bc5790d0f6c328e5db035e4259b8451531df46'
STORES = '93ec29d1bf2b3b8bb465846a454a18964e813714fdded5ac484b7e3488947a45'
MODELS = '55625608cee5d4168b493dd4856f06106b6402e4c39aea3291d187f154d377d7'
BATCHES = '49023cfab6569c94f2f295be5880e7c913a372c0e42f13af8e09baa7aed65f05'
FLOOR = ('300cae7167d1d8520d8ae4ec411c90747f9389c4235895761bd84792330da3c3',
         'ede1612791cb7d5be87642aa1afddee544a0d7f6615ab596955ee114783b7632')
EDIT = {40, 41, 42}
HOLD = EDIT | {54, 55, 56}
WIDTH = 25
SERIES = {**b.SERIES, 'survey': ['deep-reference']*2}


def session(m, stamp, previous, load, mode, *, surfaces=False, draws=False, budget=False, first=False,
            nearby=False, resources=False, order=None):
    args, pin = m['command'], m['fixed_inputs']
    suffix = ['--lab-exclusive-runtime', '--lab-runtime-watch', '--world-boundary',
              '--crowd-steps', '--spacing-lab', '--spacing-clock-replay', '--separate-lanes', '--publication-check']
    if load == 'pressure':
        suffix.append('--publication-load')
    if mode.startswith('deep-'):
        suffix.append('--boundary-deep')
    suffix += ['--tf-owned-step', '--tf-world-turn', '--world-handoff']
    if draws or mode.endswith('owned'):
        suffix += ['--tf-world-residents', '--tf-scene-turn']
    if surfaces:
        suffix.append('--tf-scene-library')
        if draws or mode.endswith('owned'):
            suffix.append('--tf-scene-support')
    prefix = 'surface:' if surfaces else 'handoff:'
    if draws:
        require(surfaces, 'Missing scene trial')
        prefix = 'draw:'
        suffix.append('--draw-collision-check')
        if budget or mode.endswith('owned'):
            suffix.append('--tf-draw-collision')
    if budget:
        require(draws, 'Missing draw measurements')
        prefix = 'budget:'
        suffix.append('--world-budget-check')
        if first or mode.endswith('owned'):
            suffix.append('--tf-world-budget')
    if first:
        require(budget, 'Missing preparation ledger')
        prefix = 'first:'
        suffix.append('--first-turn-check')
        if mode.endswith('owned') and not resources:
            suffix.append('--tf-first-turn')
    if nearby:
        require(first and load == 'small' and mode.startswith('deep-'), 'Wrong replacement fixture')
        prefix = 'nearby:'
        suffix.remove('--separate-lanes')
        suffix.insert(suffix.index('--first-turn-check')+1, '--first-turn-nearby')
    if resources:
        require(first, 'Missing first-use meters')
        prefix = 'neighbors:' if nearby else 'resources:'
        suffix.append('--resource-check')
        if order is not None or mode.endswith('owned'):
            suffix.append('--tf-world-resources')
    if order is not None:
        require(resources and order in ('separate', 'close', 'reverse', 'live', 'long')
                and nearby == (order != 'separate') and (order != 'reverse' or mode == 'deep-owned'),
                'Wrong avoidance fixture')
        prefix = 'ordered-' + order + ':'
        if order in ('live', 'long'):
            suffix.append('--order-natural')
        suffix.append('--order-clock')
        if mode.startswith('deep-'):
            suffix.append('--order-audit')
        if order == 'live':
            suffix.append('--order-short-legs')
        if mode.endswith('owned'):
            suffix.append('--tf-ordered-map')
        if order == 'reverse':
            suffix.append('--order-invert')
    require(load in ('small', 'pressure') and mode in b.SERIES['deep'] + b.SERIES['pairs']
            and m['scope'] == 'world_publication' and m['utc'] == stamp and m['previous'] == previous
            and m['mode'] == prefix+load+':'+mode and m['required_text'] == b.MARK
            and pin.get('engine') == b.ENGINE and set(pin) == (SURFACE_PINS if surfaces else PINS)
            and all(b.HASH.fullmatch(x) for x in pin.values())
            and pin['selected'] != pin['.godot/extension_list.cfg']
            and args[1] == '--path' and args[3] == '--log-file'
            and args[5:14] == ['--headless', '--max-fps', '60', '--fixed-fps', '60', '--script',
                               'res://tests/world_publication.gd', '--', '--temporary']
            and [part.split('=')[0] for part in args[14:17]] == [
                '--world-slot', '--derived-cache', '--check-evidence-dir']
            and args[17:] == suffix, 'Different workload, ownership or engine')
    return validate_process(m)


def surface_work(data, trial):
    h = data['handoff']
    require(h['navigator'] == 'NativeSceneNavigator', 'Different planner')
    count = b.N if data['deep'] else 0
    nav = b.rows(h['navigation'], 16, count)
    faces = b.rows(h['surfaces'], 5, count)
    if not count:
        require('cases' not in h, 'Inspection leaked into timing')
        return
    route = 0
    for i, (n, f) in enumerate(zip(nav, faces, strict=True), 1):
        queries, accepted, reused, checked, wrong = f
        edges, samples, rays, overlaps, sweeps, hits = n[6:12]
        route += n[3]
        require(route == data['turns'][5*i-1] and min(n) >= 0 and min(f) >= 0
                and edges == n[3] == overlaps == sweeps and rays+hits+reused == samples
                and wrong == 0 and checked == reused and accepted <= queries <= edges
                and (not reused or accepted) and (trial or not any(f)),
                f'Divergent support or missing validation at {i}')
    require([sum(n[k] for n in nav) for k in (3, 7)] == [37, 740]
            and [i+1 for i, n in enumerate(nav) if n[3]] == [1, 2, 43, 57]
            and (not trial or all(faces[i-1][2] > 0 for i in (1, 43, 57))), 'Changed planning service')
    require([row[0] for row in h['cases']] == list(CASES), 'Missing physical case')
    for name, state, r in h['cases']:
        samples, casts, queries, accepted, reused, shadow, differences = b.rows(r, 7, 1)[0]
        expected = trial and name in ('floor', 'moved', 'excluded', 'far')
        require(b.HASH.fullmatch(state) and min(r) >= 0 and casts+reused == samples and accepted <= queries <= 1
                and shadow == reused and not differences and bool(reused) == expected
                and (trial or queries == 0), 'Unsafe or unaudited surface '+name)


def edited_support(data, trace, trial, *, floor=FLOOR):
    h = data['handoff']
    fresh = b.rows(h['fresh'], 26, 24)
    support = b.rows(h['support'], 12, 24 if data['deep'] else 0)
    prior = trace[b.N-1]
    require(tuple(h['edit'][4:]) == floor, 'Changed live terrain response or persistence')
    end = prior[13]
    for i, t in enumerate(fresh):
        require(t[0] == prior[0]+2+i and t[1] == prior[1]+2+i and end <= t[2]
                and all(a <= z for a, z in zip(t[2:11], t[3:12])) and t[11] <= t[21] and t[2] < t[21]
                and t[12] == (t[0] if trial else -1) and t[13:17] == (
                    int(i >= 3), int(i < 3), max(0, i-2), 10 if i == 3 else 0)
                and t[17] > 0 and min(t[18:21]) >= 0 and t[17]+t[18] <= t[19] and min(t[22:24]) >= 0,
                f'Incomplete edited terrain step {i+1}')
        end = t[21]
        if support:
            n = support[i]
            require(min(n) >= 0 and n[0] == t[16] == n[3] == n[4] and n[1] == (195 if i == 3 else 0)
                    and n[1] == n[2]+n[5]+n[8] and n[7] <= n[6] <= n[0] and n[8] == n[9] and n[10] == 0
                    and bool(n[8]) == (trial and i == 3) and (trial or not n[6]),
                    f'Changed support decisions after editing at {i+1}')
    require(end <= trace[b.N][3], 'Edited terrain overlaps the idle sample')
    if trial and data['deep']:
        require(h.get('faults') == [True]*7,
                'An absent host or consumer published stale work')
    else:
        require('faults' not in h, 'Fault injection in a timing sample')


def after_edit(run):
    fresh = b.rows(run['data']['handoff']['fresh'], 26, 24)
    return [dict(tick=i+1, draw=t[1], total=t[21]-t[2], to_signal=t[11]-t[2], before=t[3]-t[2],
                 host=t[4]-t[3], to_models=t[7]-t[4], residents=t[6]-t[5], models=t[8]-t[7],
                 scene=t[10]-t[8], completion=t[11]-t[10], inspection=t[21]-t[11],
                 cycles=t[19], pool=t[20], host_cycles=t[17], completion_cycles=t[18],
                 characters=10*t[22], actors=10*t[23], net_bytes=t[24], net_objects=t[25])
            for i, t in enumerate(fresh)]


def validate(data, load, mode, *, surfaces=False):
    pub.model_work(data, load, False)
    if load == 'pressure':
        p = data['publication']
        require(p['digest'] == MODELS and (not data['deep'] or p['audit'] == BATCHES), 'Changed collision history')
    return validate_scene(data, mode, surfaces=surfaces)


def validate_scene(data, mode, *, surfaces, static_work=b.STATIC_WORK, world=WORLD, stores=STORES,
                   floor=FLOOR, demand=False):
    """Check the enclosing turns independently of the model shape allocation policy."""
    deep, trial = mode.startswith('deep-'), mode.endswith('owned')
    trace = b.validate_data(data, 'deep-owned' if deep else 'owned', active_reader=trial, static_work=static_work)
    require(data['digest'] == world and (not deep or data['snapshot_hash'] == stores),
            'Changed reference state')
    h = data['handoff']
    # The resource trial independently checks the exact slot ledger for
    # both populations, including any optional, off-space reservation.
    before = [[0, 0, 0], [1, 0, 0]] if demand else [[4 if trial else 0, 0, 0]]
    require(h['trial'] is trial and h['driver'] is trial and h['hooks'] == [0, 0]
            and h['pool'] == [True, trial, 0] and h['after'] == ([1, 1, 1] if demand else [4, 4, 1])
            and h['before'] in before and (trial or not demand), 'Early activation, wrong owner or leaked hooks')
    for key in ('fixture', 'prepare', 'dispose'):
        elapsed, main, workers, switches, _, _ = b.rows(h[key], 6, 1)[0]
        require(min(elapsed, main) > 0 and min(workers, switches) >= 0, 'Invalid lifetime cost')
    if trial:
        r = h['receipt']
        require(not r['open'] and not r['fault'] and r['active'] == r['admitted'] == 1
                and r['completed'] == r['serial'] == b.N and r['last'] == trace[b.N-1][0]
                and r['turns'] == b.N-len(HOLD) and r['following'] == len(b.CATCH_UP)
                and r['requested'] == r['driven'] == -1, 'Missing body turn or completion')
    else:
        require('receipt' not in h, 'Unexpected driver')
    spans = b.rows(h['rows'], WIDTH, b.N)
    profiles = b.rows(h['details'], 12, b.N if deep else 0)
    for i, (row, s) in enumerate(zip(trace[:b.N], spans, strict=True), 1):
        active = int(i not in HOLD)
        require(row[6] <= s[0] <= s[1] <= row[7] and min(s[2:12]) >= 0
                and row[14]+sum(s[2:7]) <= row[16] and row[15]+sum(s[7:12]) <= row[24]
                and s[12] == (row[0] if trial else -1) and s[13] == s[23] == active
                and s[22] == int(not trial) and s[24] == int(i in EDIT)
                and min(s[14:21]) >= 0, f'Invalid scene turn, cost or boundary at {i}')
        if deep:
            d = profiles[i-1]
            # The replacement on 32 displaces the prior occupant. It is
            # picked up at the existing selection deadline on 34.
            require(row[10] <= s[21] <= row[11] and min(d) >= 0 and d[0] <= 12
                    and d[2] == d[9] == int(i not in EDIT) and d[3] == int(54 <= i <= 56)
                    and d[10] == int(i not in EDIT and i not in (32, 33))
                    and bool(d[11]) == bool(active), f'Changed deep service at {i}')
        else:
            require(not any(s[17:22]), 'Timing contains audit work')
    if deep or surfaces:
        paused, live, fall, supported, states, saved = h['edit']
        require(paused == 3 and live == 21 and 95 <= fall <= 105 and supported is True
                and b.HASH.fullmatch(states) and b.HASH.fullmatch(saved), 'Changed floor or missing support')
    else:
        require('edit' not in h, 'Extra edit in timed run')
    if surfaces:
        surface_work(data, trial)
        edited_support(data, trace, trial, floor=floor)
    return trace, spans


def compare(a, d):
    b.compare_world(a, d)
    compare_handoff(a, d)


def compare_handoff(a, d):
    require(('publication' in a) == ('publication' in d), 'Changed model load')
    if 'fresh' in a['handoff'] and 'fresh' in d['handoff']:
        x, y = a['handoff'], d['handoff']
        require(x['edit'] == y['edit'] and all(x['fresh'][i::26] == y['fresh'][i::26] for i in range(13, 17)),
                'Changed edit timeline')
    if a['deep'] and d['deep']:
        ha, hd = a['handoff'], d['handoff']
        require(ha['edit'] == hd['edit'] and all(ha['details'][k::12] == hd['details'][k::12]
                for k in (0, 2, 3, 9, 10, 11)), 'Changed edited world, routes, holds or movement')
        if 'cases' in ha or 'cases' in hd:
            require([r[:2] for r in ha['cases']] == [r[:2] for r in hd['cases']]
                    and all(ha['navigation'][k::16] == hd['navigation'][k::16] for k in (3, 6, 7, 9, 10, 11)),
                    'Navigation output or service changed')


def read(stamp, previous, load, mode, *, surfaces):
    folder, m = b.files(stamp)
    pin = session(m, stamp, previous, load, mode, surfaces=surfaces)
    lines = read_check_console(folder).decode('utf-8').splitlines()
    require(lines.count(b.MARK) == 1, 'Missing completion marker')
    payload, = [line[len(b.DATA):] for line in lines if line.startswith(b.DATA)]
    data = json.loads(payload)
    trace, spans = validate(data, load, mode, surfaces=surfaces)
    r = m['result']
    return dict(id=stamp, mode=mode, pin=pin, sources=m['fixed_inputs'], data=data, trace=trace, spans=spans,
                start=r['engine_started_unix_s'], end=r['engine_ended_unix_s'],
                private=r['resources']['peak_private_commit_bytes'], rss=r['resources']['peak_working_set_bytes'])


def series(last, kind, load):
    _, end = b.files(last)
    ids = end['previous'] + [last]
    require(len(ids) == len(SERIES[kind]) and ids == sorted(set(ids)), 'Missing or repeated runs')
    runs = []
    for i, (stamp, mode) in enumerate(zip(ids, SERIES[kind], strict=True)):
        run = read(stamp, ids[:i], load, mode, surfaces=kind in ('deep', 'pairs'))
        if i:
            require(run['pin'] == runs[0]['pin'], 'Changed inputs within a series')
            compare(runs[0]['data'], run['data'])
        runs.append(run)
    ordered(runs)
    return runs


def ordered(runs):
    require(all(0 < r['start'] < r['end'] for r in runs)
            and all(a['end'] <= d['start'] and a['id'] < d['id'] for a, d in zip(runs, runs[1:])),
            'Overlapping or reversed process intervals')


def measures(run):
    """Report contiguous wall spans and overlapping CPU counters separately."""
    trace, spans = run['trace'][:b.N], run['spans']
    data = run['data']
    h = data['handoff']
    scene = pub.costs(trace)
    empty = pub.costs(run['trace'][b.N:])
    active = []
    draws = {h['draw']: h['prepare'][0]}
    require(0 <= h['draw'] <= trace[0][1], 'Preparation after first use')
    for tick, (r, s) in enumerate(zip(trace, spans, strict=True), 1):
        draws[r[1]] = draws.get(r[1], 0) + r[8]-r[7]
        split = dict(before=s[0]-r[6], residents=s[1]-s[0], after=r[7]-s[1])
        require(sum(split.values()) == r[7]-r[6], 'Callback gap')
        active.append(dict(tick=tick, draw=r[1], following=r[2], total=r[13]-r[3], to_signal=r[11]-r[3],
                           host=r[6]-r[5], **split, models=r[8]-r[7], completion=r[11]-r[10],
                           inspection=r[13]-r[11], characters=10*s[14], actors=10*s[15], player=10*s[16],
                           cycles=r[22], pool=r[25], switches=r[24], host_cycles=r[14], host_switches=r[15],
                           resident_cycles=s[3], resident_switches=s[8], completion_cycles=s[6],
                           completion_switches=s[11], moved_cpu=r[20] != r[21], net_objects=r[19], net_bytes=r[18]))
    metrics = {}
    for title, summary, count in (('live', scene, b.N), ('idle', empty, b.EMPTY)):
        for name in ('total', 'signal_total', 'host', 'models', 'through_signal', 'main_cycles', 'host_cycles',
                     'pool_cycles', 'main_cpu', 'pool_cpu', 'positive_objects', 'positive_bytes', 'net_objects',
                     'net_bytes', 'migrations', 'switches', 'inspect', 'seal'):
            metrics[title+'.'+name] = (summary[name], count)
    for title, group in [('all', range(1, b.N+1)), ('first', [1]), ('pause', sorted(EDIT)),
                         ('resume', [43]), ('edit', [40, 41, 42, 43]), ('ready', [57]),
                         ('orders', list(range(12, b.N+1, 12))), ('catch_up', b.CATCH_UP)]:
        for name in ('total', 'to_signal', 'host', 'host_cycles', 'characters', 'actors', 'player',
                     'before', 'residents', 'after', 'resident_cycles', 'completion', 'completion_cycles',
                     'cycles', 'pool', 'net_bytes', 'net_objects'):
            metrics[title+'.'+name] = (sum(active[t-1][name] for t in group), len(group))
    for section in ('fixture', 'prepare', 'dispose'):
        for i, name in enumerate(('elapsed', 'cycles', 'pool', 'switches', 'net_bytes', 'net_objects')):
            metrics[section+'.'+name] = (h[section][i], 1)
    for i, name in ((0, 'total'), (1, 'cycles'), (2, 'pool'), (4, 'net_bytes'), (5, 'net_objects')):
        # Extra admission is charged once even if it occurred on an earlier draw.
        metrics['admitted.'+name] = (h['prepare'][i]+active[0][name], 1)
        # Fixture construction, model setup and the extra edited-floor window
        # are separate. Do not call this subtotal the entire world lifetime.
        metrics['reserve_scene_dispose.'+name] = (h['prepare'][i]+sum(a[name] for a in active)+h['dispose'][i], 1)
    if 'publication' in data:
        for i, name in enumerate(('elapsed', 'cycles', 'pool', 'bytes')):
            metrics['setup.'+name] = (data['publication']['setup'][i], 1)
    for name in ('static_open', 'static_closed', 'engine_peak'):
        metrics[name] = (data[name], 1)
    for name in ('private', 'rss'):
        metrics[name] = (run[name], 1)
    fresh = after_edit(run) if 'fresh' in h else []
    for step in fresh:
        draws[step['draw']] = draws.get(step['draw'], 0)+step['models']
    metrics['prep.draw_peak'] = (max(draws.values()), 1)
    if fresh:
        for title, steps in [('floor', fresh), ('changed', fresh[:4]), ('restart', fresh[3:4])]:
            for name in ('total', 'to_signal', 'before', 'host', 'characters', 'actors', 'residents', 'models',
                         'completion', 'inspection', 'cycles', 'host_cycles', 'pool', 'net_bytes', 'net_objects'):
                metrics[title+'.'+name] = (sum(r[name] for r in steps), len(steps))
    return dict(metrics=metrics, steps=active, prep=draws, scene=scene, empty=empty, fresh=fresh,
                reservation=(h['draw'], h['prepare'][0]))


def report(samples, indices):
    runs = [samples[i] for i in indices]
    rows = [r for s in runs for r in s['steps']]
    limit = b.design.LIMIT
    late = [dict(index=i, **r) for i in indices for r in samples[i]['steps'] if r['total'] > limit]
    edits = [dict(index=i, **r) for i in indices for r in samples[i]['fresh']]
    # Mandatory publication is a lower bound on work subject to the budget.
    # It remains inside the wall span even when a catch-up draw exceeds it.
    excess = []
    for i in indices:
        sample = samples[i]
        for draw, cost in sample['prep'].items():
            if cost <= 7500:
                continue
            at, charge = sample['reservation']
            matches = [(group, s['tick'], s['models']) for group in ('steps', 'fresh')
                       for s in sample[group] if s['draw'] == draw]
            require(cost == (charge if at == draw else 0)+sum(x[2] for x in matches), 'Uncharged preparation')
            excess.append(dict(index=i, draw=draw, total=cost, reservation=charge if at == draw else 0,
                               steps=matches))
    return dict(steps=len(rows), full=b.deadlines(enumerate((r['total'] for r in rows), 1)),
                edited=b.deadlines(enumerate((r['total'] for r in edits), 1)) if edits else {},
                edit_late=[r for r in edits if r['total'] > limit],
                signal=b.deadlines(enumerate((r['to_signal'] for r in rows), 1)),
                completion=b.deadlines(enumerate((r['completion'] for r in rows), 1)), late=late,
                late_prep_draws=len(excess), draws_over=excess,
                prep_draw_peak=max(max(s['prep'].values()) for s in runs),
                idle_misses=sum(len(s['empty']['misses']) for s in runs),
                stages={k: median(r[k] for r in rows) for k in ('host', 'residents', 'models', 'completion', 'inspection')})


def reconcile(controls, deep, pairs):
    require(len(controls) == 2 and len(deep) == 4 and len(pairs) == 12, 'Incomplete workload')
    ordered(controls+deep+pairs)
    require(deep[0]['pin'] == pairs[0]['pin'], 'Audit and comparison used different builds')
    require(controls[0]['pin'] == ORIGINAL, 'Different original build')
    frozen = {k: controls[0]['sources'][k] for k in FROZEN}
    require(hashlib.sha256(json.dumps(frozen, sort_keys=True).encode()).hexdigest() == pairs[0]['sources']['fixed'],
            'Changed a fixed control input')
    compare(controls[0]['data'], pairs[0]['data'])
    compare(deep[0]['data'], pairs[0]['data'])
    samples = [measures(run) for run in pairs]
    metrics = {k: b.contrast([s['metrics'][k][0] for s in samples], n)
               for k, (_, n) in samples[0]['metrics'].items()}
    reference, trial = zip(*b.PAIRS, strict=True)
    audits = []
    for run in deep:
        h = run['data']['handoff']
        if 'surfaces' in h:
            audits.append(dict(id=run['id'], mode=run['mode'],
                               queries=[sum(column) for column in zip(*b.rows(h['navigation'], 16, b.N))][6:12],
                               comparisons=[sum(column) for column in zip(*b.rows(h['surfaces'], 5, b.N))],
                               restart=h['support'][36:47], cases=h['cases']))
    return dict(inputs=pairs[0]['pin'], metrics=metrics, edit=deep[0]['data']['handoff']['edit'], audits=audits,
                controls=report(samples, [0, 1]), reference=report(samples, reference), trial=report(samples, trial))


def analyze(small, pressure):
    jobs = []
    report_by_load = {}
    for load, ids in (('small', small), ('pressure', pressure)):
        groups = [series(stamp, kind, load) for stamp, kind in zip(ids, ('controls', 'deep', 'pairs'), strict=True)]
        report_by_load[load] = reconcile(*groups)
        jobs.extend(r for group in groups for r in group)
    ordered(sorted(jobs, key=lambda x: x['id']))
    require(report_by_load['small']['inputs'] == report_by_load['pressure']['inputs'], 'Different builds across loads')
    require(report_by_load['small']['edit'] == report_by_load['pressure']['edit'], 'Model load changed support')
    return report_by_load


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ('small', 'pressure'):
        parser.add_argument('--'+name, nargs=3, required=True, metavar=('UNCHANGED', 'AUDIT', 'PAIRS'))
    parser.add_argument('--details', action='store_true')
    args = parser.parse_args()
    result = analyze(args.small, args.pressure)
    if args.details:
        print(json.dumps(result, indent=2))
    else:
        for name, run in result.items():
            print(name, 'misses through signal, through inspection, after floor change and over-budget draws')
            for side in ('reference', 'trial'):
                r = run[side]
                print(side, r['signal']['over'], len(r['late']), len(r['edit_late']), r['late_prep_draws'],
                      'peak us', r['full']['peak']/10, 'floor peak us', r['edited']['peak']/10)
                for draw in r['draws_over']:
                    print('draw', draw['draw'], draw['total']/10, 'us, steps', [s[1] for s in draw['steps']])
            for key in ('admitted.total', 'first.host', 'resume.total', 'ready.total', 'restart.host',
                        'restart.total', 'all.residents', 'all.completion',
                        'live.signal_total', 'live.total', 'live.main_cycles', 'live.pool_cycles'):
                m = run['metrics'][key]
                unit = 1 if key.endswith('cycles') else 10
                print(key, *(round(m[k]/unit, 2) for k in ('reference', 'candidate', 'noise')),
                      'cycles' if unit == 1 else 'us', 'lower/higher beyond noise', m['clears'], m['worse'])


if __name__ == '__main__':
    main()
