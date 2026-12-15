# SPDX-License-Identifier: 0BSD
"""Compare bounded spacing results by input, including recorded navigation work."""
import argparse
import hashlib
import json
from math import ceil, isfinite
from pathlib import Path
import re
from statistics import median, fmean

from analyze_view_batch import TICKS, one, read_replay, sha

KINDS = ('motion', 'contacts', 'animation', 'state', 'damage')
MODES = ('reference', 'direct', 'grid')


def series(data, n):
    if len(data) != n or any(type(v) is not int or v < 0 for v in data):
        raise ValueError('Missing or invalid timing or work')
    return data


def distribution(data):
    return dict(mean=round(fmean(data), 2), median=median(data),
                p95=sorted(data)[ceil(.95 * len(data))-1], worst=max(data))


def work(data):
    units = series(data['routes'], TICKS)
    if max(units) > 48 or not any(units):
        raise ValueError('Invalid navigation work')
    return bytes(units)


def hashes(lines):
    streams = {key: [] for key in KINDS}
    for line in lines:
        if not line.startswith('SPACING_HASH '):
            continue
        _, key, offset, raw = line.split()
        if (key not in streams or len(streams[key]) != int(offset)
                or len(raw) != 64*60 or not re.fullmatch('[a-f0-9]+',raw)):
            raise ValueError('Invalid tick or hash block')
        streams[key].extend(raw[i:i+64] for i in range(0,len(raw),64))
    if any(len(values) != TICKS for values in streams.values()):
        raise ValueError('Incomplete per-tick comparison')
    return streams


def validate_play(command, lines):
    data = json.loads(one(lines, 'SPACING_PLAY'))
    mode, = [v.split('=',1)[1] for v in command if v.startswith('--spacing-live=')]
    units = work(data)
    plans = [v.split('=',1)[1] for v in command if v.startswith('--spacing-units=')]
    replay = '--spacing-clock-replay' in command
    advance = one(lines, 'SPACING_ADVANCE')
    if (mode not in MODES or data['mode'] != mode or data['samples'] != 16*TICKS
            or not 0 < data['accepted'] <= 16*15*TICKS or data['contacts'] < 1
            or not isfinite(data['damage']) or data['damage'] < 0
            or not re.fullmatch(r'1[2-6] runs=420 first=.+ end=.+ budget=true',advance)
            or len(data['motion']) != 7 or data['replay'] is not replay
            or plans != ([units.hex()] if replay else [])):
        raise ValueError('Invalid live spacing coverage or work schedule')
    for value in [*data['motion'], data['digest']]:
        sha(value)
    for key in ('us', 'tick_us', 'planning_us'):
        series(data[key], TICKS)
    if any(s+p > t for s,p,t in zip(data['us'],data['planning_us'],data['tick_us'])):
        raise ValueError('Costs exceed enclosing interval')
    return data, hashes(lines)


def compare_live(runs):
    ref, streams = runs[0]
    result = []
    for row, columns in runs:
        changes = {}
        for key in (*KINDS, 'routes', 'blocks'):
            if key == 'routes':
                a, b = ref[key], row[key]
            elif key == 'blocks':
                a, b = ref['motion'], row['motion']
            else:
                a, b = streams[key], columns[key]
            diffs = [i+1 for i,(l,r) in enumerate(zip(a,b,strict=True)) if l!=r]
            if diffs:
                changes[key] = dict(first=diffs[0], count=len(diffs))
        for key in ('digest','contacts','accepted','samples','damage'):
            if row[key] != ref[key]:
                changes['total_'+key] = True
        result.append(dict(mode=row['mode'], recorded=row['replay'], changes=changes,
                           damage=row['damage'], contacts=row['contacts'], accepted=row['accepted'],
                           schedule=hashlib.sha256(work(row)).hexdigest(), units=sum(row['routes']),
                           spacing_us=distribution(row['us']), owner_us=distribution(row['tick_us']),
                           planning_at_least_750_us=sum(v>=750 for v in row['planning_us'])))
    return result


def synthetic(lines):
    live = json.loads(one(lines, 'SPACING_LIVE'))
    if live['samples'] != 3840 or live['accepted'] <= 0 or not isfinite(live['damage']):
        raise ValueError('Missing live comparison')
    sha(live['digest'])
    cases = {}
    for line in lines:
        if not line.startswith('SPACING_CASE '):
            continue
        row = json.loads(line.split(' ',1)[1])
        n, kind, rounds = row['count'], row['layout'], row['rounds']
        key = f'{kind}_{n}'
        direct, grid = row['candidates']
        if (key in cases or rounds != (12 if kind == 'edges' else 120)
                or not 0 < row['accepted'] <= grid <= direct <= n*(n-1)*rounds
                or len(row['us']) != 5):
            raise ValueError('Unreconciled spacing inputs')
        sha(row['digest'])
        times = [series(stream,rounds) for stream in row.pop('us')]
        if any(t[3]>t[1] or t[4]>t[2] for t in zip(*times)):
            raise ValueError('Spacing kernel exceeds enclosing cost')
        cases[key] = row, [distribution(t) for t in times]
    expected = {f'{k}_{n}' for k in ('dense','groups') for n in (6,16,32,64,128)}
    if set(cases) != expected | {'edges_16'}:
        raise ValueError('Incomplete workload matrix')
    return live, cases


def inspect(folders, action):
    inputs = [read_replay(folder,'--spacing-lab') for folder in folders]
    if any(ids!=inputs[0][0] for ids,_,_ in inputs):
        raise ValueError('Different fixtures, engines or native libraries')
    if action == 'units':
        if len(inputs)!=1:
            raise ValueError('Expected one recorded origin')
        data = json.loads(one(inputs[0][2], 'SPACING_PLAY'))
        if data['mode'] not in MODES or data['samples'] != TICKS*16 or data['contacts']<=0:
            raise ValueError('Missing source movement')
        return work(data).hex()
    if action == 'matrix':
        if len(inputs)!=2 or {'--spacing-reverse' in c for _,c,_ in inputs}!={True,False}:
            raise ValueError('Expected both test orders')
        (live_a,a),(live_b,b) = [synthetic(lines) for _,_,lines in inputs]
        if any(a[k][0]!=b[k][0] for k in a):
            raise ValueError('Different spacing outputs')
        return dict(shadow=[live_a,live_b], controls=[*MODES,'direct_call','grid_call'],
                    cases={k:dict(**row,us=[times,b[k][1]]) for k,(row,times) in a.items()})
    return compare_live([validate_play(command,lines) for _,command,lines in inputs])


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('action',choices=['matrix','units','live'])
    parser.add_argument('folders',type=Path,nargs='+')
    opts = parser.parse_args()
    output = inspect(opts.folders,opts.action)
    print(output if isinstance(output,str) else json.dumps(output,indent=2))
