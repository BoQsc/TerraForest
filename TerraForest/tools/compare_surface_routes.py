# SPDX-License-Identifier: 0BSD
"""Compare the existing model grouping experiment at nearby one-tick positions."""
import argparse
import json
from pathlib import Path
from statistics import fmean, median

from analyze_surface_work import STAGES
from analyze_vulkan_draw import PERIOD, inspect
from compare_sprint_positions import check_identity, mutual

TRIAL = {'--model-view-buckets', '--lab-material-cluster-control'}


def validate_sources(first, second):
    def inputs(receipt, trial):
        command = receipt['command']
        if (not receipt['source_unchanged'] or not receipt['result']['passed']
                or not receipt['result']['runtime_slot']['qualified']
                or '--lab-vulkan-surfaces' not in command
                or set(command).intersection(TRIAL)!=(TRIAL if trial else set())):
            raise ValueError('Expected ordinary and grouped private diagnostics')
        log = command.index('--log-file')+1
        if Path(command[log]).name!='engine.log':
            raise ValueError('Unexpected engine log')
        opts = tuple(x for i,x in enumerate(command) if i!=log and x not in TRIAL and not x.startswith(
            ('--world-slot=', '--derived-cache=', '--lab-run-id=', '--check-evidence-dir=')))
        probe = receipt['vulkan_draw']
        return (opts,receipt['source_identity_sha256'],receipt['engine_sha256'],
                receipt['test_sha256'],probe['signature'],probe['dll_sha256'])
    if inputs(first,False)!=inputs(second,True):
        raise ValueError('Different sources, engine, observer or route options')


def load(folder):
    report,meta,rows,frames = inspect(folder,with_frames=True)
    index = {name:i for i,name in enumerate(meta['columns'])}
    first_turn = meta['phases'][7]['first'] if meta.get('turn_sweeps') else len(frames)
    for i,(f,r) in enumerate(zip(frames,rows,strict=True)):
        f.update({k:r[index[k]] for k in ('phase','grounded','yaw','primitives')})
        f['position'] = tuple(r[index[k]] for k in ('x','y','z'))
        f['instances'] = sum(p.instances for p in f['passes'])
        f['draw'] = f['segments']['draw']
        f['pre'] = f['elapsed']-f['draw']
        f['leg'] = 'movement' if i<first_turn else 'turns'
        if 'gpu_ns' in f:
            names = meta['turn_passes']['names']
            for name,key in STAGES.items():
                slot = names.index(name)+1
                f[key] = sum(p.direct for p in f['passes'] if p.marker==slot)
    return meta,frames,report['all_frames']


def measure(pairs, keys):
    result = {}
    if not pairs:
        raise ValueError('No matched positions')
    for key in keys:
        left,right = zip(*[(a[key],b[key]) for a,b in pairs])
        result[key] = dict(original=round(fmean(left),3), grouped=round(fmean(right),3),
                           lower=sum(b<a for a,b in zip(left,right)),
                           equal=sum(b==a for a,b in zip(left,right)))
    return result


def compare(matches):
    pairs = [(a,b) for dist,a,b in matches if dist<=.25]
    ordinary = [(a,b) for a,b in pairs if a['frame']%PERIOD and b['frame']%PERIOD]
    times = ('record_us','pre','draw','elapsed')
    result = dict(pairs=len(pairs), all=measure(pairs,('draw_commands','instances','primitives',*times)),
                  unsampled_pairs=len(ordinary), unsampled=measure(ordinary,times) if ordinary else None)
    timed = [(a,b) for a,b in pairs if 'gpu_ns' in a and 'gpu_ns' in b]
    if timed:
        result.update(turn_markers=len(timed), stage_draws=measure(timed,STAGES.values()))
    return result


def windows(meta):
    rows = [r for r in meta['barrel_render_controls'] if r['owner']=='material_clusters']
    if [r['visible'] for r in rows]!=[False,True,True,False,True,False,False,True]:
        raise ValueError('Incomplete frozen controls')
    medians = {}
    for key in ('draw_calls','primitives','frame_ms','gpu_ms','render_cpu_ms'):
        if any(len(r[key])!=64 or min(r[key])<=0 for r in rows):
            raise ValueError('Incomplete window')
        medians[key] = [round(median(r[key]),4) for r in rows]
    return medians


def report(first,second):
    validate_sources(*[json.loads((p/'run.json').read_bytes()) for p in (first,second)])
    a,x,original = load(first)
    b,y,grouped = load(second)
    check_identity(a,b)
    cluster = b['material_model_clusters']
    if cluster['method']!='shared_surface_lod_instances' or cluster['active_clusters']<=0:
        raise ValueError('Inactive view groups')
    matches = mutual(x,y)
    legs = {f['leg'] for f in x}
    return dict(captures=[first.name,second.name], all_frames=[original,grouped],
                matches={leg:compare([(d,l,r) for d,l,r in matches if l['leg']==r['leg']==leg])
                         for leg in sorted(legs)}, frozen=windows(b),
                scope='One diagnostic pair. Nearby player positions only. No timing or appearance qualification.')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('original',type=Path)
    parser.add_argument('grouped',type=Path)
    args = parser.parse_args()
    print(json.dumps(report(args.original,args.grouped),indent=2,allow_nan=False))
