# SPDX-License-Identifier: 0BSD
"""Compare preparation of Godot vertex streams for fixed native bakes."""
import argparse
import json
from pathlib import Path
import re
from statistics import median

from analyze_view_batch import one
from retained_artifacts import read_check_console


def compare(layout, data):
    n, indices, repeats = (data[k] for k in ('vertices','indices','repeats'))
    if (data['layout']!=layout or type(n) is not int or not 1<=n<=100000 or
            type(indices) is not int or indices<3 or indices%3 or repeats!=3145728//n
            or data['bytes']!=40*n+4*indices or not re.fullmatch('[a-f0-9]{64}',data['sha256'])):
        raise ValueError('Different mesh or incomplete output')
    if not 0<min(data['private_before'],data['private_after'])<=max(
            data['private_before'],data['private_after'])<=data['peak']:
        raise ValueError('Missing private memory samples')
    windows=data['windows']
    order=[False,False]+[False,True,True,False]*3
    if len(windows)!=len(order):
        raise ValueError('Missing baseline or matched pair')
    for w,bulk in zip(windows,order):
        if (w['bulk'] is not bulk or w['mismatches']!=0 or w['cpu_us']<0
                or min(w['us'],w['cycles'],w['engine_peak'])<=0
                or any(type(w[k]) is not int for k in ('cpu_us','us','cycles','engine_peak','engine_delta'))):
            raise ValueError('Invalid order, mismatched data or missing timing')
    a = [w for w in windows[2:] if not w['bulk']]
    b = [w for w in windows[2:] if w['bulk']]
    metrics = ('us','cpu_us','cycles')
    def aggregate(group):
        return dict(total={k:sum(w[k] for w in group) for k in metrics},
                    per_mesh={k:round(median(w[k] for w in group)/repeats,3) for k in metrics},
                    engine_peak=max(w['engine_peak'] for w in group),
                    net_bytes=[min(w['engine_delta'] for w in group),max(w['engine_delta'] for w in group)])
    return dict(layout=layout,vertices=n,indices=indices,sha256=data['sha256'],bytes=data['bytes'],
                meshes_per_window=repeats,arrays_per_window=5*repeats,
                controls=[{k:w[k] for k in metrics} for w in windows[:2]],
                control_difference={k:abs(windows[0][k]-windows[1][k]) for k in metrics},
                savings={k:[x[k]-y[k] for x,y in zip(a,b)] for k in metrics},
                sets=aggregate(a),bulk=aggregate(b),private_peak=data['peak'])


def report(folder):
    receipt = json.loads((folder/'run.json').read_bytes())
    result=receipt['result']
    slot=result['runtime_slot']
    if (not {'res://tests/static_placements.gd','--readiness-cache-proof-only','--lab-block-arrays',
             '--headless','--lab-runtime-watch','--lab-exclusive-runtime'}.issubset(receipt['command'])
            or not receipt['headless'] or receipt['persistent'] or receipt['packaged']
            or not result['passed'] or not result['private_desktop'] or result['diagnostics']
            or not slot['qualified'] or not slot['exclusive'] or not slot['periodic_sampling']
            or result['resources'].get('exceeded') or result['exit_code']):
        raise ValueError('Expected a private, exclusive fixed-mesh fixture')
    lines = read_check_console(folder).decode('utf-8-sig').splitlines()
    tests=json.loads(one(lines,'MODEL_READY_CACHE_RESULT'))
    data=json.loads(one(lines,'BLOCK_ARRAY_RESULT'))
    if tests['failures'] or tests['checks']<3 or len(data)!=3 or len({d['sha256'] for d in data})!=3:
        raise ValueError('Missing or repeated fixture')
    native={k.replace('\\','/'):v for k,v in receipt['native_sha256'].items()}
    if not any(k.endswith('/structures.windows.template_debug.x86_64.dll') and
               re.fullmatch('[a-f0-9]{64}',v) for k,v in native.items()):
        raise ValueError('Missing structures build')
    return dict(utc=receipt['utc'],checks=tests['checks'],test=receipt['test_sha256'],
                engine=receipt['engine_sha256'],native=native,
                resources={k:result['resources'][k] for k in ['peak_private_commit_bytes','peak_working_set_bytes']},
                layouts=[compare(i,d) for i,d in enumerate(data)])


def repeat(first, second):
    """Keep control noise and every pair, including regressions, visible."""
    if (first['utc']==second['utc'] or any(first[k]!=second[k] for k in ('checks','test','engine','native'))
            or not first['layouts']):
        raise ValueError('Need two independent runs with the same test and binaries')
    for a,b in zip(first['layouts'],second['layouts'],strict=True):
        if any(a[k]!=b[k] for k in ('layout','vertices','indices','bytes','sha256','meshes_per_window')):
            raise ValueError('Different mesh or work count across runs')
    layouts=first['layouts']+second['layouts']
    pairs=sum(len(m['savings']['us']) for m in layouts)
    stats={}
    for metric in ('us','cpu_us','cycles'):
        a,b=[sum(m[t]['total'][metric] for m in layouts) for t in ('sets','bulk')]
        deltas=[v for m in layouts for v in m['savings'][metric]]
        stats[metric]=dict(sets=a,bulk=b,reduction_percent=round(100*(a-b)/a,3) if a else None,
                           wins=sum(v>0 for v in deltas),ties=deltas.count(0),losses=sum(v<0 for v in deltas),
                           smallest_saving=min(deltas),largest_control_gap=max(m['control_difference'][metric] for m in layouts))
    return dict(pairs=pairs,meshes_including_controls=sum(14*m['meshes_per_window'] for m in layouts),
                totals_excluding_controls=stats)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('folder',type=Path)
    parser.add_argument('--repeat',type=Path,help='Independent second run to compare')
    parser.add_argument('--summary',action='store_true',help='Only totals and the control comparison across two runs')
    args=parser.parse_args()
    if args.summary and not args.repeat:
        parser.error('--summary needs a second run with --repeat')
    result=report(args.folder)
    if args.repeat:
        second=report(args.repeat)
        totals=repeat(result,second)
        result=totals if args.summary else dict(summary=totals,runs=[result,second])
    print(json.dumps(result,indent=2,allow_nan=False))
