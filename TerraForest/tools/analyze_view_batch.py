# SPDX-License-Identifier: 0BSD
"""Compare paired fixed-tick movement checks, including the cost of publishing views."""
import argparse
import json
from math import ceil
from pathlib import Path
import re
from statistics import fmean

from retained_artifacts import read_check_console

TICKS = 420


def one(lines, key):
    rows = [line[len(key)+1:] for line in lines if line.startswith(key+' ')]
    if len(rows) != 1:
        raise ValueError(f'Expected exactly one {key}')
    return rows[0]


def sha(value):
    if not re.fullmatch('[a-f0-9]{64}', value):
        raise ValueError('Missing SHA-256 identity')
    return value


def read_replay(folder, option):
    receipt = json.loads((folder/'run.json').read_bytes())
    command, result = receipt['command'], receipt['result']
    required = {'--headless','--temporary','res://tests/zombie_pressure.gd','--crowd-steps',
                option,'--lab-runtime-watch','--lab-exclusive-runtime'}
    slot = result['runtime_slot']
    if (not required.issubset(command) or not receipt['headless'] or receipt['persistent']
            or receipt['packaged'] or not result.get('private_desktop') or result['diagnostics']
            or result['exit_code'] != 0 or result['timed_out'] or result['cancelled']
            or not result['passed'] or not slot['qualified'] or not slot['exclusive']
            or not slot['periodic_sampling']):
        raise ValueError('Expected a clean private headless replay')
    native = {k.replace('\\','/'):sha(v) for k,v in receipt['native_sha256'].items()}
    if not any(k.endswith('tf_runtime.windows.template_debug.x86_64.dll') for k in native):
        raise ValueError('Missing native identity')
    ids = (sha(receipt['engine_sha256']),sha(receipt['test_sha256']),native)
    lines = read_check_console(folder).decode('utf-8-sig').splitlines()
    if not re.fullmatch(r'checks=[1-9]\d* failures=0',one(lines,'CROWD_STEPS')):
        raise ValueError('Missing complete replay checks')
    return ids, command, lines


def read(folder):
    ids, command, lines = read_replay(folder,'--view-batch-lab')
    mode, = [a.split('=',1)[1] for a in command if a.startswith('--view-variant=')]
    if mode not in ('reference','native','script'):
        raise ValueError('Expected an ordinary hierarchy, script or native batch')
    stride = 2 if '--view-pair' in command else 1
    if '--crowd-animated' in command:
        m = re.fullmatch(r'motion=(\w+) pose=(\w+) digest=(\w+) contacts=(\d+) playing=(\d+)',
                         one(lines,'CROWD_ANIMATED'))
        data = json.loads(one(lines,'VIEW_ANIMATED'))
        if (not m or stride != 1 or data['mode'] != mode or int(m[4]) < 1 or int(m[5]) <= 4000):
            raise ValueError('Incomplete animated coverage')
        counts = validate_counts(mode,12,1,data['stats'])
        return dict(ids=ids,mode=mode,counts=counts,animated=True,
                    proof=dict(motion=sha(m[1]),bones=sha(m[2]),digest=sha(m[3]),
                               contacts=int(m[4]),playing=int(m[5]),world=sha(data['hash'])))
    load, = [int(a.split('=',1)[1]) for a in command if a.startswith('--motor-load=')]
    parsed = movement(lines,mode,load,stride)
    if '--expect-step-trace='+parsed['proof']['motion'] not in command:
        raise ValueError('Missing external motion reference')
    return dict(ids=ids,mode=mode,animated=False,**parsed)


def validate_counts(mode, bodies, stride, counts):
    if mode != 'native':
        if counts:
            raise ValueError('Unexpected native counters')
        return {}
    if (any(type(v) is not int or v < 0 for v in counts.values())
            or counts['samples'] != bodies*TICKS or counts['flushes'] != TICKS//stride
            or counts['invalid'] or counts['queued'] or not 0 < counts['peak'] <= bodies
            or counts['writes'] > bodies*counts['flushes']
            or counts['unchanged']+counts['writes']+counts['replaced']+2*counts['cancelled'] != bodies*TICKS
            or (stride==1 and (counts['replaced'] or counts['cancelled']))):
        raise ValueError('Unreconciled view observations')
    return counts


def movement(lines, mode, load, stride):
    batch,view,work = [json.loads(one(lines,k)) for k in ('VIEW_BATCH','MOTOR_VIEW','MOTOR_LOAD')]
    bodies = 12*load
    marks = [value for line in lines if line.startswith('MOTOR_MARKS ')
             for value in line.removeprefix('MOTOR_MARKS ').split(',')]
    if (load not in (1,2,4) or stride not in (1,2) or work['bare'] or work['bodies'] != bodies
            or batch['mode'] != mode or batch['stride'] != stride or batch['presented'] != TICKS//stride
            or view['publish'] != (mode!='reference') or view['nodes'] < 2*bodies
            or work['contacts']<=0 or work['steps']<=0 or len(marks)!=TICKS
            or any(not re.fullmatch('[a-f0-9]{16}',v) for v in marks)):
        raise ValueError('Missing or inconsistent coverage')
    counts = validate_counts(mode,bodies,stride,batch['stats'])
    updates = view['updates']
    motor = work['motor_us']
    for times in (updates,motor,work['loop_us']):
        if len(times)!=TICKS or any(type(x) is not int or x<0 for x in times):
            raise ValueError('Invalid timing stream')
    if any(m>t for m,t in zip(motor,work['loop_us'])):
        raise ValueError('Movement calls exceed enclosing loop')
    combined = [m+u for m,u in zip(motor,updates)]
    windows = [sum(combined[i:i+stride]) for i in range(0,TICKS,stride)]
    return dict(counts=counts, marks=marks, script_writes=batch['script_writes'],
                proof=dict(bodies=bodies,stride=stride,nodes=view['nodes'],
                           motion=sha(work['result']),commands=sha(work['commands']),
                           state=sha(one(lines,'MOTOR_STATE')),world=sha(view['hash']),
                           contacts=work['contacts'],steps=work['steps']),
                us=dict(motor=round(fmean(motor),2),publish=round(fmean(updates),2),
                        combined=round(fmean(combined),2),tick_p95=sorted(combined)[ceil(.95*TICKS)-1],
                        tick_max=max(combined),boundary_p95=sorted(windows)[ceil(.95*len(windows))-1],
                        boundary_max=max(windows)))


def compare(records):
    views = {r['mode']:r for r in records}
    if not {'reference','native'} <= set(views) or len(views)!=len(records):
        raise ValueError('Expected one reference and native trial with an optional script control')
    ref = views['reference']
    for row in records:
        if row['ids'] != ref['ids'] or row['animated'] != ref['animated']:
            raise ValueError('Different fixtures, engines or native libraries')
        if row['proof'] != ref['proof'] or row.get('marks') != ref.get('marks'):
            raise ValueError('Mismatched inputs, motion, contacts or sampled transforms')
    counts = views['native']['counts']
    if not ref['animated'] and 'script' in views and views['script']['script_writes'] != counts['writes']:
        raise ValueError('Consumers disagreed on transform writes')
    return dict(proof=ref['proof'],counts=counts,
                per_tick_us={mode:r['us'] for mode,r in views.items() if 'us' in r},
                scope='One headless replay. A pair of successive ticks is a synthetic presentation boundary.')


def cadence(stamps):
    """Best possible reduction in boundaries for one write opportunity per tick."""
    from analyze_frame_budget import late
    counts = [int(f['steps']) for f in stamps]
    if not counts or any(n < 0 or n != f['steps'] for n,f in zip(counts,stamps)):
        raise ValueError('Expected nonnegative whole tick counts')
    ticks = sum(counts)
    if not ticks:
        raise ValueError('Missing fixed ticks')
    extra = sum(max(n-1,0) for n in counts)
    misses = [n for n,f in zip(counts,stamps) if late(f['elapsed'])]
    return dict(frames=len(counts), ticks=ticks, without_tick=counts.count(0),
                single=counts.count(1), multiple=sum(n>1 for n in counts),
                extra=extra, percent_of_ticks=round(100*extra/ticks,3),
                late=len(misses), late_with_at_most_one_tick=sum(n<=1 for n in misses))


def route(folder):
    from analyze_frame_budget import split
    from analyze_walking_performance import analyze, read_run
    meta,rows = read_run(folder)
    if not (analyze(meta,rows)['valid'] and meta.get('diagnostic') and meta.get('sprint_jump')
            and meta['pacing']=='uncapped'):
        raise ValueError('Expected validated uncapped sprint diagnostic')
    index = {name:i for i,name in enumerate(meta['columns'])}
    stamps = [split(r,index,True) for r in rows]
    out = dict(stream=meta['sha256'], entire=cadence(stamps))
    if meta.get('turn_sweeps'):
        cut = meta['phases'][7]['first']
        out.update(movement=cadence(stamps[:cut]), turns=cadence(stamps[cut:]))
    return out


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--cadence',action='store_true',help='Count tick boundaries in existing walking diagnostics')
    parser.add_argument('folders',type=Path,nargs='+')
    args = parser.parse_args()
    result = ([route(p) for p in args.folders] if args.cadence else compare([read(p) for p in args.folders]))
    print(json.dumps(result,indent=2))
