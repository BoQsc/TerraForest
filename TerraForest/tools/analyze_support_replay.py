# SPDX-License-Identifier: 0BSD
"""Reconcile planning samples with post-pass replay. Never infer FPS from replay."""
import argparse
import hashlib
import json
from pathlib import Path
import re
from statistics import median

from analyze_frame_budget import report
from analyze_frame_stacks import owned_bytes
from analyze_view_batch import one, sha
from analyze_readiness_packets import deadlines
from analyze_view_plan import check_occlusion, section, section_clocks
from analyze_walking_performance import analyze, read_run
from compare_sprint_positions import prepare
from retained_artifacts import read_check_console


CAUSES = ('new_column', 'new_interval', 'conflict', 'unknown', 'global', 'overlap', 'disjoint')
ORDER = (1, 1, 1, 4, 1, 4, 1, 4)
COSTS = ('cycles', 'cpu_us', 'wall_ns')
COUNTS = ('hits', 'gained', 'lost', 'changed', 'probes', 'writes', 'slot_errors')
DLL = 'addons/world_runtime/bin/world_runtime.windows.template_debug.x86_64.dll'


def counts(data, keys):
    if any(type(data.get(k)) is not int or data[k] < 0 for k in keys):
        raise ValueError('Missing or invalid support counters')


def compare(trials, requests, hits, misses, physical=False, scoped=False):
    extended = len(trials) == 14 or scoped
    order = (1, 1) + (1, 4, 1, 16)*3 if extended else ORDER
    eligible = misses['disjoint']
    if scoped:
        order = (1, 1) + (1, 16)*3
        eligible += misses['global']
    if len(trials) != len(order) or (physical and not extended):
        raise ValueError('Need two direct controls and three paired comparisons per policy')
    work = {}
    metrics = COUNTS + (('checks', 'casts') if extended else ())
    for trial, mode in zip(trials, order):
        ways = 4 if mode == 4 else 1
        counts(trial, ('ways', *metrics, *COSTS))
        gained, lost, found = trial['gained'], trial['lost'], trial['hits']
        if (trial['ways'] != ways or not trial['cycles'] or not trial['wall_ns']
                or trial['slot_errors'] or lost > hits or found > requests
                or found != hits + gained - lost or trial['changed'] > (requests if physical else found)
                or not requests <= trial['probes'] <= ways * requests
                or not requests - found <= trial['writes'] <= ways * requests
                or (ways == 1 and (lost or trial['writes'] != requests-hits))
                or (mode == 1 and (gained or trial['changed']))
                or (mode == 4 and (trial['probes'] < 4*(requests-found)+found or gained > misses['conflict']))
                or (mode == 16 and (gained > eligible or not gained <= trial['checks'] <= requests*16))):
            raise ValueError('Lookup outcomes disagree with the live stream or table size')
        if extended:
            counts(trial, ('history',))
            if (trial['history'] != (16 if mode == 16 else 0)
                    or trial.get('scoped', False) is not (mode == 16 and scoped)
                    or trial['casts'] != (requests-found if physical else 0)
                    or (mode != 16 and trial['checks'])):
                raise ValueError('Incorrect edit history or physical replay scope')
        current = {k: trial[k] for k in metrics}
        if work.setdefault(mode, current) != current:
            raise ValueError('Fixed work changed across repetitions')

    def comparison(mode):
        net = work[mode]['hits'] - hits
        timing = {}
        pairs = [(trials[i-1], trials[i]) for i, key in enumerate(order) if key == mode]
        for k in COSTS:
            direct = [a[k] for a, _ in pairs]
            candidate = [b[k] for _, b in pairs]
            delta = [b-a for a, b in zip(direct, candidate)]
            timing[k] = dict(controls=[row[k] for row in trials[:2]],
                             control_gap=abs(trials[0][k]-trials[1][k]),
                             direct=direct, candidate=candidate, extra=delta,
                             median_extra_per_net_hit=median(delta)/net if net > 0 else None)
        return dict(work={1: work[1], mode: work[mode]}, timing=timing, net_hits=net,
                    fewer_casts_percent=100*net/(requests-hits) if requests > hits else None,
                    matches_recorded_answers=work[mode]['changed'] == 0)
    return (None if scoped else comparison(4), comparison(16) if extended else None)


def live_proof(data):
    """Separate recording fidelity, fresh physics and publisher coverage."""
    obs = data['live']
    if not isinstance(obs, dict) or 'scoped' not in data:
        raise ValueError('Live observations require a scoped replay')
    counts(obs, ('shadow_bytes', 'history_bytes', 'first_tick', 'last_tick', 'passes',
                 'publishers', 'inspections', 'selected', 'observed', 'shapes', 'points',
                 'absent', 'moved', 'invalid', 'outside', 'publisher_outside', 'aliases',
                 'unknown', 'owner_errors', 'complete', 'empty', 'joins', 'leaves',
                 'queries', 'same', 'extra', 'negative', 'checks', 'withheld', 'additional_rays',
                 'baseline_changed', 'shadow_changed', 'gained_changed', 'clean_changed',
                 'stream_changed', 'inspection_ns', 'max_inspection_ns', 'verification_ns'))
    work = data['scoped']['work'][16]
    same, extra, withheld = obs['same'], obs['extra'], obs['withheld']
    base, changed, gained = (obs[k] for k in ('baseline_changed', 'shadow_changed', 'gained_changed'))
    first = obs.get('first_bad')
    if (obs['queries'] != data['requests'] or obs['passes'] != data['passes']
            or obs['shadow_bytes'] != data['table_bytes'] or obs['history_bytes'] != data['history_bytes']
            or obs['first_tick'] > obs['last_tick'] or same != data['hits']
            or obs['additional_rays'] != same or (not same and obs['verification_ns'])
            or extra != work['gained'] or obs['checks'] != work['checks']
            or obs['stream_changed'] != work['changed'] or obs['negative'] > same+extra
            or withheld > extra or base > same or gained > extra or not gained <= changed <= same+gained
            or not gained <= obs['stream_changed'] <= same+gained or obs['clean_changed'] > changed
            # On extra matches a direct miss provides the fresh answer. Only the
            # remaining comparisons can disagree with the direct cache itself.
            or abs(changed-obs['stream_changed']) > base or base > changed+obs['stream_changed']-2*gained
            or obs['clean_changed'] < gained-withheld or obs['clean_changed'] > changed-gained+extra-withheld
            or type(first) is not int or (not changed and first != -1)
            or (changed and not 1 <= first <= data['requests']-changed+1)):
        raise ValueError('Live casts or shadow lookups disagree with replay')
    passes, bodies = obs['inspections'], obs['observed']
    problems = sum(obs[k] for k in ('absent', 'moved', 'invalid', 'outside', 'publisher_outside',
                                    'aliases', 'unknown', 'owner_errors'))
    if (obs['publishers'] > 64 or passes != (data['passes'] if obs['publishers'] else 0)
            or obs['empty'] > passes or obs['complete'] > passes
            or (not problems) != (obs['complete'] == passes) or passes-obs['complete'] > problems
            or obs['selected'] != bodies+obs['absent']
            or not passes-obs['empty'] <= obs['selected'] <= 64*(passes-obs['empty'])
            or obs['unknown'] > passes or obs['joins'] > bodies or not 0 <= obs['joins']-obs['leaves'] <= 64
            or any(obs[k] > bodies for k in ('moved', 'invalid', 'outside', 'publisher_outside', 'aliases'))
            or not bodies-obs['invalid'] <= obs['shapes'] <= bodies*32 or obs['points'] != obs['shapes']*8
            or not obs['max_inspection_ns'] <= obs['inspection_ns'] <= passes*obs['max_inspection_ns']
            or (not obs['complete'] and (extra != withheld or obs['clean_changed']))
            or (passes and not problems and withheld) or (not passes and problems)):
        raise ValueError('Incomplete accounting for publisher checks')
    return dict(obs, covered_extra=extra-withheld, agrees_with_physics=not (base or changed),
                inspection_mean_us=obs['inspection_ns']/passes/1000 if passes else None,
                verification_total_ms=obs['verification_ns']/1e6)


def audit(data, plan=None, physical=False):
    counts(data, ('requests', 'hits', 'passes', 'edits', 'global_edits', 'errors', 'empty',
                  'initial_entries', 'repeat_from_seed', 'trace_bytes', 'sort_bytes', 'table_bytes'))
    n, hits = data['requests'], data['hits']
    misses, changes = data['misses'], data['answer_changes']
    for group in (misses, changes):
        counts(group, CAUSES)
    if (data['ok'] is not True or data['overflow'] is not False or data['errors']
            or not 1 <= n <= 786432 or not data['passes'] or data['empty'] > n
            or data['global_edits'] > data['edits'] or data['edits'] > 8192
            or data['initial_entries'] > 65536 or data['repeat_from_seed'] > data['initial_entries']
            or data['trace_bytes'] != 34308096 or data['table_bytes'] != 3*2**20
            or data['sort_bytes'] != 4*(n + data['initial_entries'])
            or set(misses) != set(CAUSES) or set(changes) != set(CAUSES)
            or sum(misses.values()) != n-hits or any(changes[k] > misses[k] for k in CAUSES)
            or changes['new_column'] or changes['new_interval']
            or (not data['global_edits'] and misses['global'])
            or (data['edits'] == data['global_edits'] and (misses['disjoint'] or misses['overlap']))
            or any(not re.fullmatch('[0-9a-f]{1,16}', data[k]) for k in ('key_order', 'answers', 'decisions'))):
        raise ValueError('Incomplete trace, inconsistent miss partition or bad bounds')
    if plan is not None:
        totals = plan['totals']
        if (plan['ticks'], totals['support_rays'], totals['support_cache_hits'], totals['support_raycasts']) != (
                data['passes'], n, hits, n-hits):
            raise ValueError('Planner totals do not reconcile with support replay')
    result = {k: v for k, v in data.items() if k not in ('trials', 'scoped_pairs')}
    first = misses['new_column'] + misses['new_interval']
    if data['repeat_from_seed'] > n-hits-first or (not data['initial_entries'] and misses['unknown'] and data['edits'] <= 64):
        raise ValueError('Missing provenance for earlier samples')
    comparison, history = compare(data['trials'], n, hits, misses, physical)
    if history:
        counts(data, ('occupied', 'history_bytes', 'scoped_policies'))
        distances = data['repeat_distances']
        if (data['real_casts'] is not physical or data['history_bytes'] != 452
                or not 1 <= data['occupied'] <= min(65536, n + data['initial_entries'])
                or data['scoped_policies'] > data['global_edits'] or len(distances) != 4
                or any(type(d) is not int or d < 0 for d in distances)
                or sum(distances) + data['repeat_from_seed'] != n-hits-first):
            raise ValueError('Missing edit history, resident table or repeated samples')
        result['history'] = history
    elif 'history_bytes' in data or any('history' in row for row in data['trials']):
        raise ValueError('Truncated history comparisons')
    if 'scoped_pairs' in data:
        if physical or not history:
            raise ValueError('Scoped replays require a recorded comparison')
        _, scoped = compare(data['trials'][:2]+data['scoped_pairs'], n, hits, misses, scoped=True)
        if (scoped['work'][1] != history['work'][1] or scoped['net_hits'] < history['net_hits']
                or (not data['scoped_policies'] and scoped['work'] != history['work'])):
            raise ValueError('Inconsistent scoped replay')
        result['scoped'] = scoped
    if 'live' in data:
        result['live'] = live_proof(result)
    result.update(casts=n-hits, first_key=first, comparison=comparison)
    return result


def pressure(trace):
    # The current scheduler can fill any spare time with queued units. These are
    # service-held-constant sensitivity bounds, never predicted live savings.
    groups = {'all': [], 'limit_48': []}
    for values in trace['rows']:
        e = dict(zip(trace['columns'], values))
        step = e['callbacks_us'] + e['tail_us'] - e['open_probe_us']
        plan, support = e['planning_us'], e['plan_support_us']
        if not 0 <= support <= plan <= step:
            raise ValueError('Overlapping step counters')
        row = (step, step-support, step-plan)
        groups['all'].append(row)
        if e['plan_route_work_limit'] == 48:
            groups['limit_48'].append(row)
    keys = ('measured_less_boundary_probes', 'without_planner_support', 'without_entire_planner')
    return {name: {k: dict(steps=len(series), median_us=median(series), over_3ms=sum(t > 3000 for t in series))
                   for k, series in zip(keys, zip(*rows))} for name, rows in groups.items()}


def draw_pressure(trace, frames, columns):
    """Remove disjoint measured spans, retaining each draw's actual step count."""
    elapsed, previous = [], 0
    for row in frames:
        end = row[columns.index('end_us')]
        if int(end) != end or end <= previous:
            raise ValueError('Need exact consecutive draw intervals')
        elapsed.append(int(end)-previous)
        previous = int(end)
    planner = elapsed.copy()
    for values in trace['rows']:
        step = dict(zip(trace['columns'], values))
        sample = step['sample']
        if not 0 <= sample < len(elapsed):
            raise ValueError('Unmatched planning tick')
        probes = step['open_probe_us'] + step['close_probe_us']
        elapsed[sample] -= probes
        planner[sample] -= probes + step['planning_us']
    if min(planner) < 0:
        raise ValueError('Nested probes or planner exceed draw interval')

    def describe(spans):
        return dict(mean_us=sum(spans)/len(spans), over_10ms=sum(v > 10000 for v in spans),
                    over_reserve=sum(v*61 > 800000 for v in spans),
                    over_61fps=sum(v*61 > 1000000 for v in spans), max_us=max(spans))
    return dict(measured_less_boundary_probes=describe(elapsed), without_entire_planner=describe(planner))


def receipt(folder):
    run = json.loads((folder/'run.json').read_bytes())
    result = run['result']
    slot = result['runtime_slot']
    if (not result['private_desktop'] or result['diagnostics'] or result['exit_code'] != 0
            or result['timed_out'] or result['cancelled'] or not result['passed']
            or not slot['qualified'] or not slot['exclusive'] or result['resources']['exceeded']
            or result['resources']['peak_private_commit_bytes'] <= 0):
        raise ValueError('Need a successful, isolated diagnostic')
    return run, result


def check_controls(data, publisher, fault):
    if any('live' not in row for row in (data, publisher, fault)):
        raise ValueError('Missing live control')
    observed, bodies, stale = (row['live'] for row in (data, publisher, fault))
    if (observed['publishers'] or not observed['agrees_with_physics'] or data.get('local_points') != 7
            or data.get('detour_points', 0) <= 2 or not observed['negative']
            or publisher.get('poses') != 24 or bodies['publishers'] != 1
            or publisher['initial_entries'] or publisher['requests'] != 3600 or publisher['hits'] != 120
            or publisher['scoped_policies'] != 25 or publisher['edits'] != 51
            or bodies['selected'] != 64*bodies['passes'] or bodies['joins'] != 66 or bodies['leaves'] != 2
            or not bodies['complete'] or not bodies['covered_extra'] or not bodies['withheld']
            or bodies['absent'] < 1 or bodies['moved'] < 1 or bodies['outside'] < 1
            or bodies['shapes'] != 2*bodies['observed'] or not bodies['agrees_with_physics']
            or any(bodies[k] for k in ('publisher_outside', 'invalid', 'aliases', 'unknown', 'owner_errors'))):
        raise ValueError('Missing compound publisher, replacement or stale bounds control')
    if (fault.get('old_route') is not True or fault.get('corrected') is not True
            or fault.get('local_points') != 7 or fault['edits'] != 1 or fault['global_edits']
            or fault['initial_entries'] != 120 or fault['requests'] != 240 or fault['hits'] != 120
            or not fault['answer_changes']['overlap'] or stale['publishers'] or stale['extra']
            or stale['baseline_changed'] != 120 or stale['shadow_changed'] != 120
            or stale['stream_changed'] or stale['first_bad'] != 1):
        raise ValueError('Missing independent stale-floor detection or recovery')


def fixture(folder):
    run, result = receipt(folder)
    required = {'--headless', '--temporary', 'res://tests/navigation_support_cache.gd',
                '--support-lab', '--lab-runtime-watch', '--lab-exclusive-runtime'}
    if (not required.issubset(run['command']) or not run['headless'] or run['persistent']
            or run['packaged'] or not result['runtime_slot']['periodic_sampling']):
        raise ValueError('Expected the instrumented headless support fixture')
    lines = read_check_console(folder).decode('utf-8-sig').splitlines()
    complete = one(lines, 'NAVIGATION_SUPPORT_CACHE')
    scoped = '--support-scoped' in run['command']
    live = '--support-live' in run['command']
    expected = 40 if live else 27 if scoped else 24
    extended = complete == f'checks={expected} failures=0'
    if (live and not scoped) or (not extended and (scoped or complete != 'checks=19 failures=0')):
        raise ValueError('Missing support checks')
    data = audit(json.loads(one(lines, 'SUPPORT_REPLAY')))
    controls = {}
    if live != ('live' in data):
        raise ValueError('Missing or unexpected live fixture')
    if live:
        controls = dict(publisher=audit(json.loads(one(lines, 'SUPPORT_PUBLISHER'))),
                        fault=audit(json.loads(one(lines, 'SUPPORT_FAULT'))))
        check_controls(data, **controls)
    if (data['initial_entries'] or data['edits'] != (55 if scoped else 53 if extended else 3)
            or data['global_edits'] != (5 if scoped else 3 if extended else 1) or extended != ('history' in data)
            or not data['misses']['disjoint'] or data['answer_changes']['disjoint']
            or not data['answer_changes']['overlap'] or not data['answer_changes']['global']):
        raise ValueError('Incomplete edit coverage')
    if extended:
        fixed = audit(json.loads(one(lines, 'SUPPORT_COST')), physical=True)
        if (fixed['initial_entries'] or fixed['edits'] != 49 or fixed['global_edits']
                or fixed['requests'] >= data['requests'] or data['scoped_policies'] != (4 if scoped else 2)
                or not 0 < fixed['history']['net_hits'] < fixed['misses']['disjoint']
                or not all(fixed[k]['matches_recorded_answers'] for k in ('history', 'comparison'))):
            raise ValueError('Unverified static-space engine replay')
        data['physical_prefix'] = fixed
        if scoped and ('scoped' not in data or not data['scoped']['matches_recorded_answers']
                       or data['scoped']['net_hits'] <= data['history']['net_hits']
                       or data['answer_changes']['global'] <= 8):
            raise ValueError('Missing intersecting and disjoint policy proof')
    sha(data['path'])
    native = {k.replace('\\', '/'): sha(v) for k, v in run['native_sha256'].items()}
    return dict(check=folder.name, engine=sha(run['engine_sha256']), test=sha(run['test_sha256']),
                native=sha(native[DLL]), peak=result['resources']['peak_private_commit_bytes'], replay=data, **controls)


def walk(folder):
    run, result = receipt(folder)
    required = {'--lab-seconds=30', '--lab-pacing=uncapped', '--lab-diagnostic', '--lab-sprint-jump',
                '--lab-actor-body-profile', '--isolated-render',
                '--temporary', 'res://tests/walking_performance.gd'}
    command = run['command']
    if (not required.issubset(command) or not run['source_unchanged'] or run['source_changed_paths']
            or not run['runtime_isolation_required'] or not result['isolated_render']
            or result['resources']['peak_dedicated_gpu_bytes'] <= 0
            or [a for a in command if a.startswith('--lab-tick-detail=')] not in (
                ['--lab-tick-detail=support'], ['--lab-tick-detail=support-live'])):
        raise ValueError('Need a full support walk with unchanged inputs')
    identity = owned_bytes(folder, 'source_identity.json')
    if hashlib.sha256(identity).hexdigest() != run['source_identity_sha256']:
        raise ValueError('Source inventory hash mismatch')
    source = json.loads(identity)
    if sha(source['tests/walking_performance.gd']) != run['test_sha256']:
        raise ValueError('Harness hash mismatch')
    meta, frames = read_run(folder)
    check_occlusion(meta)
    route = meta['route_start']
    display = meta['presentation']
    if (not meta['diagnostic'] or route not in ('saved', 'flats')
            or not display['fair_graphical_sample'] or display['viewport'] != [1920, 1080]
            or display['render_scale'] != 1 or 'view_plan' in meta or 'material_model_clusters' in meta
            or '--lab-start='+route not in command
            or ('--lab-building-front' in command) != (route == 'flats')):
        raise ValueError('Unexpected support route')
    # The frame audit accounts for every step through catch-up, including empty passes.
    plan = report(folder)['tick_work']['planning']['all']
    replay = audit(meta['support_replay'], plan)
    if ('--lab-tick-detail=support-live' in command) != ('live' in replay):
        raise ValueError('Unexpected live support mode')
    if 'live' in replay:
        obs = replay['live']
        trace = meta['tick_trace']
        tick = trace['columns'].index('tick')
        if (not obs['publishers'] or obs['last_tick']-obs['first_tick']+1 != plan['ticks']
                or obs['first_tick'] != trace['rows'][0][tick] or obs['last_tick'] != trace['rows'][-1][tick]):
            raise ValueError('Live observer did not span the measured physics steps')
    sections = {phase['id']: section(meta, phase['id']) for phase in meta['phases']}
    clocks, _ = section_clocks(run, meta, prepare(meta, frames), sections)
    budget = deadlines(analyze(meta, frames), frames, meta['columns'])
    intervals = dict(frames=len(frames), mean_fps=budget['mean_fps'], cadence_ms=budget['cadence_ms'],
                     worst_60_mean_ms=budget['worst_60_mean_ms'], over_60fps=budget['over_60fps'],
                     **{k: budget[k]['count'] for k in ('over_10ms', 'over_reserve', 'over_61fps')})
    return dict(check=folder.name, engine=sha(run['engine_sha256']), test=sha(run['test_sha256']),
                source=run['source_identity_sha256'], save=sha(meta['save_sha256']), native=sha(source[DLL]),
                adapter=display['adapter'], gpu_mhz=clocks, frames=intervals, totals=plan['totals'],
                route=route, peak=result['resources']['peak_private_commit_bytes'],
                gpu=result['resources']['peak_dedicated_gpu_bytes'], mean_us=plan['mean_us'],
                draw_pressure=draw_pressure(meta['tick_trace'], frames, meta['columns']),
                pressure=pressure(meta['tick_trace']), replay=replay)


def paired(left, right):
    if left['check'] == right['check'] or any(left[k] != right[k] for k in ('engine', 'native', 'test')):
        raise ValueError('Need two separate runs of one build')
    if 'route' in left or 'route' in right:
        if ({left.get('route'), right.get('route')} != {'saved', 'flats'}
                or left['source'] != right['source'] or left['save'] != right['save']
                or left['adapter'] != right['adapter'] or ('live' in left['replay']) != ('live' in right['replay'])):
            raise ValueError('Mismatched route coverage or source')
    else:
        def fixed(run):
            data = run['replay']
            # The live deadline may finish a different number of units per pass.
            def stable(record):
                counters = {k: v for k, v in record.items()
                            if k not in ('passes', 'comparison', 'history', 'scoped', 'physical_prefix', 'live')}
                return counters, tuple(record.get(k, {}).get('work') for k in ('comparison', 'history', 'scoped'))
            return (stable(data), stable(data['physical_prefix']) if 'physical_prefix' in data else None,
                    tuple(stable(run[k]) for k in ('publisher', 'fault') if k in run))
        if fixed(left) != fixed(right):
            raise ValueError('Request order, answers, path or lookup operations changed')
    return [left, right]


def fixed_summary(fixtures):
    """Keep control gaps local to their own process and count all pairs."""
    if len(fixtures) < 2 or len({row['check'] for row in fixtures}) != len(fixtures):
        raise ValueError('Need distinct engine fixtures')
    for row in fixtures[1:]:
        paired(fixtures[0], row)
    if 'physical_prefix' not in fixtures[0]['replay']:
        return None
    result = {}
    for method in ('comparison', 'history'):
        result[method] = {}
        for cost in COSTS:
            values = [row['replay']['physical_prefix'][method]['timing'][cost] for row in fixtures]
            direct = sum(sum(v['direct']) for v in values)
            candidate = sum(sum(v['candidate']) for v in values)
            result[method][cost] = dict(
                direct=direct, candidate=candidate, pairs=sum(len(v['extra']) for v in values),
                improved=sum(x < 0 for v in values for x in v['extra']),
                above_control_gap=sum(-x > v['control_gap'] for v in values for x in v['extra']),
                reduction_percent=100*(direct-candidate)/direct if direct else None)
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--fixtures', type=Path, nargs='+')
    parser.add_argument('--walks', type=Path, nargs=2)
    args = parser.parse_args()
    if not (args.fixtures or args.walks):
        parser.error('Supply at least two fixtures or the two diagnostic routes')
    result = {}
    if args.fixtures:
        result['fixtures'] = list(map(fixture, args.fixtures))
        summary = fixed_summary(result['fixtures'])
    if args.walks:
        result['walks'] = paired(*map(walk, args.walks))
    if any(len({pair[0][key] for pair in result.values()}) != 1 for key in ('engine', 'native')):
        raise ValueError('Fixture and walks must load the same engine and navigator')
    if args.fixtures and summary:
        result['physical_totals'] = summary
    print(json.dumps(result, indent=2))


if __name__ == '__main__':
    main()
