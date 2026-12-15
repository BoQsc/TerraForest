# SPDX-License-Identifier: 0BSD
"""Inspect independent structure queries and pre-draw work on retained routes."""
import argparse
import base64
import hashlib
from collections import Counter
import json
from pathlib import Path
from statistics import median, fmean
import struct
import zlib

from analyze_frame_budget import split, late
from analyze_view_batch import one
from analyze_walking_performance import analyze, read_run
from retained_artifacts import read_check_console


def before_draw(meta, rows):
    """Charge each elapsed interval once, retaining the cost of the recorder."""
    idx = {key:i for i,key in enumerate(meta['columns'])}
    frames = []
    for row in rows:
        f = split(row, idx, True)
        parts = f['segments']
        frames.append(dict(**parts, pre=f['elapsed']-parts['draw'], steps=int(f['steps'])))
    if not frames or sum(f['steps'] for f in frames)!=meta['physics_frames']:
        raise ValueError('Physics step count does not reconcile')

    def group(part):
        ticks = Counter(f['steps'] for f in part)
        result = dict(count=len(part), ticks=dict(sorted(ticks.items())))
        if part:
            result['mean_us'] = {key:round(fmean(f[key] for f in part),1)
                                 for key in frames[0] if key!='steps'}
        return result

    early = [f for f in frames if f['pre']>10000]
    return dict(all=group(frames), over_10=group(early),
                late=group([f for f in early if late(f['pre'])]),
                single=group([f for f in frames if f['steps']==1]),
                single_over_10=group([f for f in early if f['steps']==1]))


def deadlines(validation, rows, columns):
    """Keep the original diagnostic intervals and the worst rolling window."""
    i = columns.index('frame_ms')
    durations = [round(r[i]*1000) for r in rows]
    if len(durations)<60 or len(durations)!=validation['frames']:
        raise ValueError('Incomplete frame series')
    span = maximum = sum(durations[:60])
    for j in range(60,len(durations)):
        span += durations[j]-durations[j-60]
        maximum = max(maximum,span)
    if abs(maximum-60_000_000/validation['slowest_60']['fps'])>1e-5:
        raise ValueError('Rolling interval mismatch')
    targets = validation['frame_targets']
    return dict(cadence_ms=validation['cadence_ms'],worst_60_mean_ms=round(maximum/60_000,4),
                over_60fps=sum(t*60>1_000_000 for t in durations),
                **{k:targets[k] for k in ('mean_fps','over_10ms','over_reserve','over_61fps')})


def balanced(batch, ticks):
    order = [False,True,True,False,True,False,False,True,False,True,True,False]
    rows = batch['exact_windows']
    if (len(rows)!=len(order) or any(row['share'] is not flag for row,flag in zip(rows,order))
            or not 0<=batch['unavailable']<=batch['requests'] or ticks<=0):
        raise ValueError('Missing paired control or invalid coverage')
    for w in rows:
        counts = ('us','cycles','scalar_hits','scalar_misses','frame_checks','p95_tick_us','worst_tick_us')
        if (w['mismatches'] or any(type(w[k]) is not int or w[k]<0 for k in counts)
                or not 0<w['p95_tick_us']<=w['worst_tick_us']<=w['us']
                or not w['cycles'] or w['scalar_hits']+w['scalar_misses']>batch['requests']):
            raise ValueError('Incomplete timing or mismatched answer')
    def stats(mode):
        group = [w for w in rows if w['share']==mode]
        per_tick = {k:round(median(w[k] for w in group)/ticks,2) for k in ('us','cycles')}
        return dict(per_tick=per_tick, p95_us=median(w['p95_tick_us'] for w in group),
                    worst_us=max(w['worst_tick_us'] for w in group),
                    checks=median(w['frame_checks'] for w in group))
    def wins(metric):
        return sum(b[metric]<a[metric] if b['share'] else a[metric]<b[metric]
                   for a,b in zip(rows[::2],rows[1::2]))
    return dict(scale=batch['scale'], requests=batch['requests'], unavailable=batch['unavailable'],
                scalar=stats(False), shared=stats(True), faster_pairs=wins('us'),
                fewer_cycle_pairs=wins('cycles'))


def series(s):
    if (s['overflow'] or s['skipped'] or s['mismatched_packets'] or s['ticks']<=0
            or not 50<=s['samples']<=64 or not 0<s['requests']<=64*s['samples']
            or s['observed']<s['requests'] or s['samples']!=min(64,(s['ticks']+29)//30)
            or [b['scale'] for b in s['batches']]!=[1,2,4]
            or any(b['requests']!=s['requests']*b['scale'] for b in s['batches'])):
        raise ValueError('Unverified workload, missing scale or incomplete answers')
    return dict(samples=s['samples'],observed=s['observed'],requests=s['requests'],
                comparisons=12*sum(b['requests'] for b in s['batches']),
                scales=[balanced(b,s['samples']) for b in s['batches']])


def resident(s):
    live = s['live']
    sample = s['resident']
    if (live['errors'] or live['checked']!=sample['requests'] or sample['ticks']!=s['ticks']
            or not 0<live['largest']<=64 or not 0<=live['same_answer']<=live['same_box']<=live['checked']
            or not 0<=live['same_packets']<=s['samples']
            or not 0<live['checked']<=s['samples']*live['largest']
            or min(live['source_us'],live['packet_us'])<=0):
        raise ValueError('Inconsistent live structure observations')
    return dict(**series(sample), live=live, matching_prefixes=live['same_packets']==s['samples']
                and live['same_answer']==live['checked'])

FIELDS = ('sample tick requests shared_first prepare_us separate_us shared_us separate_checks '
          'shared_checks separate_misses shared_bootstrap unavailable observed equal_boxes equal_answers').split()
ROW = struct.Struct('<'+'i'*len(FIELDS))


def unpack(trace, ticks, prepared=False):
    fields = FIELDS+['native_us'] if prepared else FIELDS
    row = struct.Struct('<'+'i'*len(fields)) if prepared else ROW
    if (trace['columns']!=fields or type(trace['count']) is not int or trace['count']!=ticks
            or not 1<=ticks<=4096 or len(trace['data'])>350000):
        raise ValueError('Invalid request history')
    decoder = zlib.decompressobj()
    raw = decoder.decompress(base64.b64decode(trace['data'],validate=True),ticks*row.size+1)
    if (not decoder.eof or decoder.unused_data or decoder.unconsumed_tail
            or len(raw)!=ticks*row.size or hashlib.sha256(raw).hexdigest()!=trace['sha256']):
        raise ValueError('Incomplete request history')
    return [dict(zip(fields,r)) for r in row.iter_unpack(raw)]


def validate_history(records, frames, sweep):
    live = sweep['live']
    cost = Counter()
    seen = Counter()
    for i,r in enumerate(records):
        n = r['requests']
        if (min(r.values())<0 or r['tick']!=records[0]['tick']+i
                or r['sample']>=len(frames) or (i and records[i-1]['sample']>r['sample'])
                or r['shared_first']!=(i%4 in (1,2))
                or not 1<=n<=64 or r['separate_misses']>n or r['shared_bootstrap']>n
                or r['unavailable']>n or r['equal_boxes']>min(n,r['observed'])
                or r['equal_answers']>r['equal_boxes']):
            raise ValueError('Ambiguous tick, incomplete pair or invalid coverage')
        seen[r['sample']]+=1
        cost[r['sample']]+=r['prepare_us']+r['separate_us']+r['shared_us']+r.get('native_us',0)
    for i,f in enumerate(frames):
        if seen[i]!=f['steps'] or cost[i]>f['segments']['physics_callbacks']:
            raise ValueError('Tick costs outside the measured callbacks')
    subset = records[::30][:64]
    if (len(subset)!=sweep['samples'] or sum(r['observed'] for r in records)!=sweep['observed']
            or sum(r['observed'] for r in subset)!=sweep['requests']
            or sum(r['requests'] for r in subset)!=live['checked']
            or sum(r['equal_boxes'] for r in subset)!=live['same_box']
            or sum(r['equal_answers'] for r in subset)!=live['same_answer']
            or sum(r['equal_answers']==r['requests'] for r in subset)!=live['same_packets']
            or sum(r['prepare_us'] for r in subset)!=live['source_us']
            or sum(r['shared_us'] for r in subset)!=live['packet_us']):
        raise ValueError('Consecutive packets differ from the independently sampled records')

def paired_costs(group):
    if not group:
        return None
    def costs(data):
        ordered = sorted(data)
        return dict(mean=round(fmean(data),2),median=median(data),
                    p95=ordered[(len(data)*95-1)//100],worst=ordered[-1])
    result = dict(ticks=len(group), requests=sum(v['requests'] for v in group),
                  faster=sum(v['shared_us']<v['separate_us'] for v in group),
                  separate_checks=sum(v['separate_checks'] for v in group),
                  shared_checks=sum(v['shared_checks'] for v in group))
    for k in ('prepare_us','separate_us','shared_us'):
        result[k]=costs([r[k] for r in group])
    if 'native_us' in group[0]:
        scalar = [r['prepare_us']+r['separate_us'] for r in group]
        shared = [r['native_us']+r['shared_us'] for r in group]
        result.update(native_us=costs([r['native_us'] for r in group]),
                      whole_scalar_us=costs(scalar),whole_shared_us=costs(shared),
                      whole_faster=sum(b<a for a,b in zip(scalar,shared)))
    else:
        # Sensitivity only. Older trials collected a single common input.
        result['including_collection_us']=costs([r['prepare_us']+r['shared_us'] for r in group])
        result['faster_with_collection']=sum(v['shared_us']+v['prepare_us']<v['separate_us'] for v in group)
    return result


def by_position(records):
    """Compare first with first and second with second over adjacent ABBA blocks."""
    blocks = [records[i:i+4] for i in range(0,len(records)-3,4)]
    out = dict(blocks=len(blocks),tail=len(records)%4)
    for block in blocks:
        if [r['shared_first'] for r in block]!=[0,1,1,0]:
            raise ValueError('Unbalanced execution order')
    # Restrict the sensitivity check to complete matching prefixes with
    # unchanged request count and no bootstrap on either side of the block.
    kept = [block for block in blocks if len({r['requests'] for r in block})==1
            and all(r['equal_answers']==r['requests'] and not r['unavailable']
                    and not r['shared_bootstrap'] for r in block)]
    out['eligible']=len(kept)
    if not kept:
        return out
    prepared = 'native_us' in records[0]
    for order,label in ((1,'first'),(0,'second')):
        costs = []
        for block in kept:
            a = [r for r in block if r['shared_first']!=order]
            b = [r for r in block if r['shared_first']==order]
            costs.append((fmean(r['separate_us'] for r in a),fmean(r['shared_us'] for r in b),
                          fmean(r['separate_us']+r['prepare_us'] for r in a),
                          fmean(r['shared_us']+r['native_us' if prepared else 'prepare_us'] for r in b)))
        out[label] = dict(separate_us=median(p[0] for p in costs),
                          shared_us=median(p[1] for p in costs),
                          median_saving_us=median(a-b for a,b,_,_ in costs),
                          faster=sum(b<a for a,b,_,_ in costs))
        if prepared:
            out[label].update(whole_scalar_us=median(p[2] for p in costs),
                              whole_shared_us=median(p[3] for p in costs),
                              whole_saving_us=median(a-b for _,_,a,b in costs),
                              whole_faster=sum(b<a for _,_,a,b in costs))
        else:
            out[label].update(with_collection_us=median(p[3] for p in costs),
                              faster_with_collection=sum(c<a for a,_,_,c in costs))
    return out


def continuous(sweep, meta, rows, prepared=False):
    idx = {key:i for i,key in enumerate(meta['columns'])}
    frames = [split(row,idx,True) for row in rows]
    records = unpack(sweep['history'],sweep['ticks'],prepared)
    validate_history(records, frames, sweep)
    same = [r for r in records if r['equal_answers']==r['requests']]
    return dict(all=paired_costs(records), complete=len(same),
                same_order=by_position(records),
                matched_boxes=sum(r['equal_boxes'] for r in records),
                matched_answers=sum(r['equal_answers'] for r in records),
                unavailable=sum(r['unavailable'] for r in records),
                ordinary_first=paired_costs([r for r in records if not r['shared_first']]),
                shared_first=paired_costs([r for r in records if r['shared_first']]),
                bootstrap=paired_costs([r for r in records if r['shared_bootstrap']]),
                reused=paired_costs([r for r in records if not r['shared_bootstrap']]),
                single=paired_costs([r for r in records if frames[r['sample']]['steps']==1]),
                catchup=paired_costs([r for r in records if frames[r['sample']]['steps']>1]))


def providers(meta):
    p = meta['readiness_providers_us']
    n = p['structures_calls']
    ticks = meta['physics_frames']
    if (ticks<=0 or n!=meta['readiness_sweep']['observed']
            or not 0<=p['vegetation_calls']<=n<=p['terrain_calls'] or p['structures']<0):
        raise ValueError('Provider chain does not reconcile to the recorded requests')
    return dict(calls=n, rejected=n-p['vegetation_calls'],
                us_per_tick=round(p['structures']/ticks,2))


def motion(fixture):
    """Fixed 32-state body sweep. The first two unchanged runs estimate noise."""
    keys = ('actors','models','states','repeats')
    if (tuple(fixture[k] for k in keys)!=(13,128,32,48)
            or fixture['sha256']!='91411d2f4d7619b6dfa1403da149e59f02efa5e4d5335923eee960266c416005'):
        raise ValueError('Different input or reference answers')
    ticks = fixture['states']*fixture['repeats']
    n = fixture['actors']
    windows = fixture['windows']
    order = [False,False]+[False,True,True,False]*3
    if len(windows)!=len(order):
        raise ValueError('Missing motion controls')
    for shared,w in zip(order,windows):
        scalar = w['scalar_hits']+w['scalar_misses']
        if (w['share'] is not shared or w['mismatches']!=0
                or any(type(w[k]) is not int or w[k]<=0 for k in
                       ('cold_us','cpu_us','us','cycles','engine_peak','private','peak','working_peak','checks'))
                or min(w['scalar_hits'],w['scalar_misses'])<0
                or w['private']>w['peak'] or type(w['engine_delta']) is not int
                or w['calls']!=(ticks+1)*(2 if shared else n)
                or w['result_arrays']!=2*(ticks+1) or w['scratch_arrays']!=int(shared)*(ticks+1)
                or not (1<=scalar<=(ticks+1)*n if shared else scalar==(ticks+1)*n)):
            raise ValueError('Incomplete workload, timing or allocation record')
    metrics = ('us','cpu_us','cycles')
    a = [w for w in windows[2:] if not w['share']]
    b = [w for w in windows[2:] if w['share']]

    def summarize(group):
        ranges = {k:[min(w[k] for w in group),max(w[k] for w in group)]
                  for k in (*metrics,'cold_us','checks','engine_delta','peak','private','working_peak','engine_peak')}
        per_tick = {k:round(median(w[k] for w in group)/ticks,2) for k in metrics}
        totals = {k:sum(w[k] for w in group) for k in metrics}
        return dict(per_tick=per_tick,totals=totals,ranges=ranges)

    noise = {k:abs(windows[0][k]-windows[1][k]) for k in metrics}
    savings = {k:[x[k]-y[k] for x,y in zip(a,b)] for k in metrics}
    return dict(sha256=fixture['sha256'],warm_ticks=ticks,boxes_per_window=(ticks+1)*n,
                comparisons=len(windows)*(ticks+1)*n,
                controls=[{k:w[k] for k in metrics} for w in windows[:2]],
                control_difference=noise,paired_savings=savings,
                scalar=summarize(a),shared=summarize(b))


def report(folder):
    receipt = json.loads((folder/'run.json').read_bytes())
    if not receipt.get('result'):
        raise ValueError('The launch has no final result')
    command, result = receipt['command'], receipt['result']
    slot = result['runtime_slot']
    if (not result['private_desktop'] or not result['passed'] or result['diagnostics']
            or result['exit_code'] or result['timed_out'] or result['cancelled']
            or not slot['qualified'] or not slot['exclusive']):
        raise ValueError('Expected a clean private diagnostic')
    memory = result['resources']
    keys = ['peak_private_commit_bytes','peak_working_set_bytes']
    if '--headless' not in command:
        keys.append('peak_dedicated_gpu_bytes')
    if memory.get('exceeded') or any(type(memory.get(k)) is not int or memory[k]<=0 for k in keys):
        raise ValueError('Missing peak memory telemetry or exceeded budget')
    peaks = {k:memory[k] for k in keys}
    packet = '--lab-readiness-packet' in command
    prepared = '--lab-readiness-prepare' in command
    consecutive = '--lab-readiness-continuous' in command
    if (prepared or consecutive) and not packet:
        raise ValueError('Missing independent request controls')
    if '--headless' in command:
        if (not packet or not slot['periodic_sampling'] or not receipt['headless']
                or receipt['persistent'] or receipt['packaged'] or not {'--readiness-sweep',
                '--readiness-cache-proof-only','res://tests/static_placements.gd'}.issubset(command)):
            raise ValueError('Expected the independent query fixture')
        lines = read_check_console(folder).decode('utf-8-sig').splitlines()
        data = json.loads(one(lines,'MODEL_READY_CACHE_RESULT'))
        if data['failures'] or data['checks']<100 or data['direct_packet_checks']<1111:
            raise ValueError('Missing direct mutation checks')
        root = data['readiness_sweep']
        result = dict(checks=data['checks'], direct=data['direct_packet_checks'],peaks=peaks,
                      dense=series(root), interleaved=series(root['dispersed']),
                      unavailable=series(root['unavailable']))
        if prepared:
            if data['checks']<103:
                raise ValueError('Missing motion coverage')
            result['motion']=motion(data['motion_cost'])
        return result

    if not receipt['source_unchanged'] or receipt['source_changed_paths']:
        raise ValueError('Runtime inputs changed during observation')
    meta, rows = read_run(folder)
    validation = analyze(meta,rows)
    if (not validation['valid'] or not meta['diagnostic']
            or not meta['sprint_jump'] or not result['isolated_render'] or meta['pacing']!='uncapped'):
        raise ValueError('Expected a validated isolated uncapped sprint')
    output = dict(frames=len(rows),source=receipt['source_identity_sha256'],save=meta['save_sha256'],peaks=peaks,
                  before_draw=before_draw(meta,rows),diagnostic=deadlines(validation,rows,meta['columns']))
    if packet:
        s = meta['readiness_sweep']
        if ('--lab-readiness-sweep' not in command or not s['unchanged']
                or s['ticks']!=meta['physics_frames']):
            raise ValueError('Unverified replay or changing collision totals')
        output.update(full_stream=series(s), resident=resident(s), structures=providers(meta))
        if prepared and not consecutive or consecutive!=('history' in s):
            raise ValueError('Missing or unrequested continuous measurements')
        if consecutive:
            output['continuous']=continuous(s,meta,rows,prepared)
    return output


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('folder',type=Path)
    args = parser.parse_args()
    print(json.dumps(report(args.folder),indent=2,allow_nan=False))
