# SPDX-License-Identifier: 0BSD
"""Reproduce the two-route milestone measurements from retained walking runs.

Read-only. Never launch Godot, compare different builds as a treatment or
declare a milestone passed. An exit code of zero means the report is valid.
"""
import argparse
import hashlib
import json
from pathlib import Path
import sys
import zlib

from analyze_frame_budget import account
from analyze_frame_stacks import owned_bytes
from analyze_view_plan import check_occlusion
from analyze_walking_performance import BUDGET_MS, analyze, read_run
from performance_lab import conditions

ROOT = Path(__file__).resolve().parents[1]
ROUTES = ('saved', 'flats')
PINNED = {'frames': ('170726466397', '171201357346'),
          'steps': ('202752413708', '202528188884')}


def validate(receipt, meta, route, detailed, *, tick_detail='bodies'):
    result = receipt['result']
    slot = result['runtime_slot']
    if (not result['passed'] or result['diagnostics'] or result['exit_code'] != 0
            or result['timed_out'] or result['cancelled'] or result['resources']['exceeded']
            or not receipt['source_unchanged'] or receipt['source_changed_paths']
            or not result['private_desktop'] or not result['isolated_render']
            or not receipt['runtime_isolation_required'] or not slot['qualified'] or not slot['exclusive']):
        raise ValueError('Need a successful isolated check on unchanged sources')
    command = receipt['command']
    split = command.index('--')
    if command[split-2:split] != ['--script', 'res://tests/walking_performance.gd']:
        raise ValueError('Expected the walking lab')
    args = command[split+1:]
    expected = {'--temporary', '--isolated-render', '--gameplay-source-slot=Wild_Forest',
                '--lab-start='+route, '--lab-seconds=30', '--lab-pacing=uncapped', '--lab-sprint-jump'}
    if route == 'flats':
        expected.add('--lab-building-front')
    if detailed:
        expected.update(('--lab-diagnostic', '--lab-actor-body-profile', '--lab-tick-detail='+tick_detail))
        if tick_detail == 'physics':
            expected.add('--lab-runtime-watch')
    for prefix in ('--world-slot=', '--derived-cache=', '--check-evidence-dir=', '--lab-run-id='):
        matches = [arg for arg in args if arg.startswith(prefix) and arg != prefix]
        if len(matches) != 1:
            raise ValueError('Missing or repeated '+prefix)
        expected.add(matches[0])
    if '--lab-wait-launch' in args:
        expected.add('--lab-wait-launch')
    if set(args) != expected or len(args) != len(expected):
        raise ValueError('Unexpected route, instrumentation or trial switch')
    display = meta['presentation']
    if (meta['route_start'] != route or meta['building_front'] != (route == 'flats')
            or meta['slot'] != 'Wild_Forest' or meta['requested_seconds'] != 30
            or not meta['sprint_jump'] or meta['pacing'] != 'uncapped'
            or meta['diagnostic'] != detailed or ('tick_trace' in meta) != detailed
            or not display['fair_graphical_sample'] or not display['isolated_desktop']
            or display['renderer'] != 'forward_plus' or display['window_size'] != [1920, 1080]):
        raise ValueError('Wrong workload or presentation')
    check_occlusion(meta)


def inspect(path, route, detailed):
    receipt = json.loads((path/'run.json').read_bytes())
    meta, rows = read_run(path)
    validate(receipt, meta, route, detailed)
    source = owned_bytes(path, 'source_identity.json')
    if (hashlib.sha256(source).hexdigest() != receipt['source_identity_sha256']
            or json.loads(source)['tests/walking_performance.gd'] != receipt['test_sha256']):
        raise ValueError('Source inventory or walking test mismatch')
    gate = analyze(meta, rows)
    target = gate['frame_targets']
    if not gate['valid'] or target['eligible'] == detailed:
        raise ValueError('Invalid trace or capacity classification')
    display = meta['presentation']
    identity = (receipt['source_identity_sha256'], receipt['test_sha256'], meta['save_sha256'],
                receipt['engine_sha256'], display['adapter'], display['debug_build'], display['refresh_hz'])
    clocks = conditions(receipt, meta, gate['seconds']*1000).get('MHz')
    if not clocks or min(clocks) <= 0:
        raise ValueError('Missing reference GPU clock samples')
    mhz = ' / '.join(f'{v:g}' for v in clocks)
    if detailed:
        ticks = account(meta, rows)['tick_work']
        fixed = ticks['fixed_60hz']
        if (not fixed or not ticks['body_timers'] or not ticks['decision_sensitivity']
                or ticks['ticks'] != meta['physics_frames']
                or fixed['all_steps']['steps'] != ticks['ticks']):
            raise ValueError('Incomplete body trace')
        steps = fixed['all_steps']
        tail = fixed['step_wall_us']
        # Optimistic bound only. Remove the host, bodies and boundary
        # probes while keeping every other interval at its recorded cost.
        joint = ticks['decision_sensitivity']['joint_allowance_us']['all']
        values = {
            'Steps': steps['steps'],
            'Steps over 3 ms': steps['over_3ms'],
            'Mean step ms': f"{fixed['mean_step_us']/1000:.3f}",
            'Median / p95 / p99 / max ms': ' / '.join(
                f"{tail[k]/1000:.3f}" for k in ('median', 'p95', 'p99', 'max')),
            'Mean outside steps per draw ms': f"{fixed['observed_mean_nonstep_us']/1000:.3f}",
            'Steps over 3 ms excluding host, bodies and probes': joint['impossible'],
            'Minimum host and body allowance ms': f"{joint['min_available_us']/1000:+.3f}",
        }
    else:
        tail = gate['cadence_ms']
        values = {
            'Frames': gate['frames'],
            'Mean FPS': f"{target['mean_fps']:.2f}",
            'Median / p95 / p99 / max ms': ' / '.join(
                f"{tail[k]:.3f}" for k in ('median', 'p95', 'p99', 'max')),
            'Worst 60 mean ms': f"{1000/gate['slowest_60']['fps']:.4f}",
            'Frames over 10 ms / reserve': f"{target['over_10ms']['count']} / {target['over_reserve']['count']}",
            'Frames late at 61 / 60 FPS': f"{target['over_61fps']['count']} / {gate['critical_frames']}",
            'Longest consecutive misses at 61': target['over_61fps']['longest_run'],
            'Worst 61 FPS margin ms': f"{BUDGET_MS-tail['max']:+.3f}",
        }
    values['GPU MHz min / median / max'] = mhz
    return identity, meta['start'], values


def table(kind, paths):
    detailed = kind == 'steps'
    records = [inspect(path, route, detailed) for path, route in zip(paths, ROUTES, strict=True)]
    identity = records[0][0]
    if records[1][0] != identity:
        raise ValueError('Routes must share source, test, save, engine, GPU, build type and refresh rate')
    source, test, save, engine, gpu, debug, hz = identity
    heading = 'Instrumented steps' if detailed else 'Unprofiled frames'
    lines = [f"**{heading}** · Source `{source[:12]}` · Test `{test[:12]}` · Save `{save[:12]}` · "
             f"Engine `{engine[:12]}` · {'Debug' if debug else 'Release'} · {gpu} · {hz:.2f} Hz", '',
             '| Measure | Settlement | Apartments |', '|---|---:|---:|']
    saved, flats = (record[2] for record in records)
    for key, value in saved.items():
        lines.append(f'| {key} | {value} | {flats[key]} |')
    return '\n'.join(lines), (save, engine, tuple(r[1] for r in records))


def snapshot():
    reports = [table(k, [ROOT/'reports/checks'/('20261215T'+t+'Z') for t in times])
               for k, times in PINNED.items()]
    if reports[0][1] != reports[1][1]:
        raise ValueError('Pinned cohorts disagree on save, engine or starts')
    return '\n\n'.join(t[0] for t in reports)


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    mode = parser.add_mutually_exclusive_group()
    for kind in PINNED:
        mode.add_argument('--'+kind, type=Path, nargs=2, metavar=('SAVED', 'FLATS'),
                          help='read two '+('unprofiled' if kind == 'frames' else 'body-profiled')+' runs')
    mode.add_argument('--check', action='store_true', help='verify the published historical tables')
    args = parser.parse_args(argv)
    try:
        for kind in PINNED:
            if paths := getattr(args, kind):
                print(table(kind, paths)[0])
                return 0
        data = snapshot()
        if args.check:
            doc = (ROOT/'docs/RUNTIME_MILESTONES.md').read_text(encoding='utf-8')
            if doc.count(data) != 1:
                raise ValueError('Pinned tables differ from RUNTIME_MILESTONES.md')
            print('Four retained traces match the historical tables. Performance remains unqualified.')
        else:
            print(data)
        return 0
    except (OSError, KeyError, TypeError, IndexError, ValueError, StopIteration, zlib.error) as error:
        print(f'Cannot verify scorecard: {error}', file=sys.stderr)
        return 1


if __name__ == '__main__':
    sys.exit(main())
