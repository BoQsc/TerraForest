# SPDX-License-Identifier: 0BSD
"""Compare actor report publication for identical, ordered native decisions."""
import argparse
import json
from pathlib import Path
from statistics import median

from analyze_view_batch import one, read_replay, sha

STATES = {'idle', 'wander', 'chase', 'investigate', 'search', 'suspicious',
          'sleeping', 'waking', 'reposition'}
WIDTHS = (6, 16)
TICKS = 300
PASSES = 24


def positive(value):
    return type(value) is int and value > 0


def checked(values, size, minimum=1):
    if (not isinstance(values, list) or len(values) != size
            or any(type(v) is not int or v < minimum for v in values)):
        raise ValueError('Missing or invalid timing samples')
    return values


def publication(row, mode, size, listeners):
    count = PASSES * TICKS
    reports = count * (size if mode == 'full' else listeners)
    expected = dict(observers=listeners, ticks=TICKS, passes=PASSES,
                    records=count * size, reports=reports)
    if any(type(row[k]) is not int or row[k] != v for k, v in expected.items()):
        raise ValueError('Incomplete publication or wrong detail count')
    footprint = [row[k] for k in ('decision_bytes', 'input_bytes', 'window_bytes', 'trace_bytes')]
    if (not all(positive(n) for n in footprint) or footprint[0] > footprint[1]
            or footprint[2] < max(WIDTHS)*footprint[1] or footprint[3] < TICKS*size*footprint[1]):
        raise ValueError('Incomplete record storage')
    ns = checked(row['tick_ns'], 4, minimum=0)
    wall = checked(row['elapsed_ns'], PASSES)
    cycles = checked(row['cycles'], PASSES)
    cpu = checked(row['cpu_us'], PASSES, minimum=0)
    # Whole passes include the timer reads. Even with rounded nearest ranks
    # their total must accommodate the lower bound from these quantiles.
    minimum_ns = sum((end-start)*ns[i] for i, (start, end) in enumerate(
        ((count//2-1, count*95//100-1), (count*95//100-1, count*99//100-1),
         (count*99//100-1, count-1), (count-1, count))))
    if sorted(ns) != ns or ns[-1] > max(wall) or minimum_ns > sum(wall):
        raise ValueError('Inconsistent tick distribution')
    return tuple(footprint), dict(
        reports=reports, records=size*count, cpu_us=sum(cpu), elapsed_us=sum(wall)/1000,
        cycles=sum(cycles), mean_cycles=sum(cycles)/count, mean_us=sum(wall)/(count*1000),
        cycles_per_record=sum(cycles)/(count*size), tick_us=[n/1000 for n in ns],
        median_pass_cycles=median(cycles), peak_pass_cycles=max(cycles))


def window(data, mode, size):
    counts = data['counts']
    if (data['mode'] != mode or type(data['size']) is not int or data['size'] != size
            or set(counts) != STATES or type(data['suspended']) is not int
            or not all(positive(v) for v in counts.values()) or sum(counts.values()) != size*TICKS
            or data['suspended'] != 13*(size//2) or not positive(data['peak'])):
        raise ValueError('Missing decision states, suspensions or memory measurements')
    rows = data['measurements']
    if len(rows) != 3:
        raise ValueError('Expected none, rotating single and all observers')
    cases = {}
    storage = None
    for listeners, row in zip((0, 1, size), rows):
        footprint, cases[listeners] = publication(row, mode, size, listeners)
        if storage and storage != footprint:
            raise ValueError('Different storage within a replay')
        storage = footprint
    status = checked(data['status_us'], TICKS)
    return dict(proof=dict(digest=sha(data['digest']), states=counts, suspended=data['suspended'],
                           storage=storage), median_status_us=median(status),
                engine_peak=data['peak'], cases=cases)


def read(folder):
    identities, command, lines = read_replay(folder, '--intent-lab')
    if (one(lines, 'CROWD_STEPS') != 'checks=2 failures=0'
            or not any(k.endswith('world_runtime.windows.template_debug.x86_64.dll')
                       for k in identities[2])):
        raise ValueError('Missing paired group checks or live authority identity')
    modes = [s.split('=', 1)[1] for s in command if s.startswith('--intent-mode=')]
    if modes not in (['full'], ['rows']):
        raise ValueError('Expected one full or rows mode')
    mode, = modes
    samples = [json.loads(s[len('INTENT_WINDOW '):]) for s in lines if s.startswith('INTENT_WINDOW ')]
    if len(samples) != len(WIDTHS):
        raise ValueError('Missing or duplicate actor groups')
    receipt = json.loads((folder/'run.json').read_bytes())
    resources = receipt['result']['resources']
    peak = resources['peak_private_commit_bytes']
    if not positive(peak) or resources['exceeded'] or not positive(resources['samples']):
        raise ValueError('Insufficient memory telemetry or exceeded budget')
    start = receipt['result']['engine_started_unix_s']
    end = receipt['result']['engine_ended_unix_s']
    if not 0 < start < end:
        raise ValueError('Invalid process interval')
    return dict(name=folder.name, ids=identities, mode=mode, private_peak=peak, start=start, end=end,
                groups={n: window(s, mode, n) for n, s in zip(WIDTHS, samples)})


def compare(runs):
    if len(runs) < 2 or [r['mode'] for r in runs[:2]] != ['full', 'full']:
        raise ValueError('Start with two full controls')
    if len({r['name'] for r in runs}) != len(runs):
        raise ValueError('Repeated receipt')
    if any(b['start'] < a['end'] for a, b in zip(runs, runs[1:])):
        raise ValueError('Runs must be consecutive in time without overlap')
    if any(r['ids'] != runs[0]['ids'] for r in runs):
        raise ValueError('Different script, engine or native libraries')
    modes = [r['mode'] for r in runs[2:]]
    if any(m != ('full' if i % 2 == 0 else 'rows') for i, m in enumerate(modes)) or len(modes) % 2:
        raise ValueError('Follow controls with complete full/rows pairs')
    result = {}
    for size in WIDTHS:
        groups = [r['groups'][size] for r in runs]
        if any(s['proof'] != groups[0]['proof'] for s in groups):
            raise ValueError('Different inputs or layout')
        cases = {}
        for observers in (0, 1, size):
            values = [g['cases'][observers] for g in groups]
            a, b = [v['mean_cycles'] for v in values[:2]]
            cases[observers] = dict(
                control_spread_percent=100*abs(b-a)/min(a,b),
                pair_cycles_saved_percent=[100*(1-y['cycles']/x['cycles'])
                                           for x, y in zip(values[2::2], values[3::2])],
                samples=values)
        result[size] = dict(proof=groups[0]['proof'], cases=cases,
                            calibration_median_us=[s['median_status_us'] for s in groups],
                            engine_peak=[s['engine_peak'] for s in groups])
    engine, test, native = runs[0]['ids']
    return dict(engine_sha256=engine, test_sha256=test, native_sha256=native,
                order=[(r['name'], r['mode']) for r in runs],
                private_peaks=[r['private_peak'] for r in runs], groups=result)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('checks', nargs='+', type=Path)
    print(json.dumps(compare([read(p) for p in parser.parse_args().checks]), indent=2))
