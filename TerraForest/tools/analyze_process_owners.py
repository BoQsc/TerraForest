# SPDX-License-Identifier: 0BSD
"""Reconcile disjoint process callbacks with every frame of a retained sprint."""
import argparse
import base64
import hashlib
import json
from pathlib import Path
from statistics import median, fmean
import struct
import zlib

from analyze_cover_trace import reconcile as cover_records, schedule_cost
from analyze_frame_budget import split, late, us
from analyze_readiness_packets import deadlines
from analyze_walking_performance import analyze, read_run

SCRIPT = 'world terrain lakes vegetation ecosystem ground rocks paging canopy'.split()
NATIVE = ['blocks','horizon','lights']
OWNERS = SCRIPT+NATIVE
INNER = ['world interaction','world authoring','world vehicle','base controller','world presentation',
         'world pickups','controller process','world process','LOD requests','LOD coverage','LOD eviction',
         'lighting schedule']
COUNTS = 'canopy_writes changes terrain_jobs staging replies water_retire page_reads'.split()
CELLS = ['retire','restore','cells_before','cells_after']
PHASES = ['horizon_us','residency_us','upload_us','collision_us','occlusion_us']
BLOCKS = ['block_'+k for k in PHASES]
COMMON = ['frame']+[k+s for k in OWNERS for s in ('_start','_us','_inside')]+INNER+COUNTS
# The original scheduler has no writing counter. Keep its reserved
# position in the old wire format, never interpret it as a measurement.
BASE = COMMON+['page_writes']
COLUMNS = COMMON+['page_jobs']+CELLS+BLOCKS
ROW = struct.Struct('<'+'i'*len(COLUMNS))
PARTS = OWNERS+['cover','other']
REQUIRED = set(SCRIPT)-{'rocks','canopy'}


def decode(trace, n):
    columns = trace['columns']
    # The first expanded capture used the native phase names without a
    # prefix. Its final tuple has a different horizon from the model owner.
    if columns==BASE+CELLS+PHASES:
        columns=BASE+CELLS+BLOCKS
    if (columns not in (BASE,BASE+CELLS+BLOCKS,COLUMNS) or type(trace['count']) is not int or trace['count']!=n
            or not 1<=n<=6144 or not isinstance(trace['i32le_zlib'],str)
            or len(trace['i32le_zlib'])>2**20):
        raise ValueError('Missing or incompatible owner timeline')
    names = trace['present']
    if (not isinstance(names,list) or not REQUIRED.issubset(names)
            or names!=[k for k in OWNERS if k in names]):
        raise ValueError('Unexpected owner roster')
    z = zlib.decompressobj()
    row = struct.Struct('<'+'i'*len(BASE)) if columns==BASE else ROW
    raw = z.decompress(base64.b64decode(trace['i32le_zlib'],validate=True),n*row.size+1)
    if (not z.eof or z.unused_data or z.unconsumed_tail or len(raw)!=n*row.size
            or hashlib.sha256(raw).hexdigest()!=trace['sha256']):
        raise ValueError('Unverified owner history')
    records=[dict(zip(columns,r)) for r in row.iter_unpack(raw)]
    for r in records:
        if r.pop('page_writes',0)!=0 or r.get('page_jobs',r['page_reads'])<r['page_reads']:
            raise ValueError('Inconsistent model paging snapshot')
    return records


def attribute(r, present, c, f):
    """Use only the outer timers. Keep missing or unobserved work in the remainder."""
    total = f['segments']['process_callbacks']
    if (r['frame']!=f['frame'] or c['frame']!=r['frame']
            or any(r[k]<0 for k in INNER+COUNTS)):
        raise ValueError('Mismatched process frame or negative work')
    active = []
    parts = {}
    for key in OWNERS:
        start = r[key+'_start']
        span = r[key+'_us']
        inner = r[key+'_inside']
        if start==-1:
            if span or inner or key in present:
                raise ValueError('Missing or stale callback')
        else:
            if (start<0 or span<0 or start+span>total or not 0<=inner<=span or key not in present
                    or (key in NATIVE and inner!=span)):
                raise ValueError('Invalid '+key+' boundary or nested measurement')
            active.append((start,start+span,key))
        parts[key] = span
    right = 0
    for start,end,_ in sorted(active):
        if start<right:
            raise ValueError('Overlapping process callbacks')
        right = end
    parts['cover'] = c['process_us']
    parts['other'] = total-sum(parts.values())
    if 'retire' in r:
        delta = r['cells_after']-r['cells_before']
        if (any(r[k]<0 for k in CELLS+BLOCKS) or r['retire']+r['restore']>1
                or delta not in ((-1,-2) if r['retire'] else (0,1) if r['restore'] else (0,))):
            raise ValueError('Inconsistent ground cell transition')
        if sum(r[k] for k in BLOCKS)!=parts['blocks']:
            raise ValueError('Block phases do not partition the callback')
    if (parts['other']<0 or sum(r[k] for k in INNER[:6])>r['controller process']
            or not 0<r['controller process']<=r['world process']<=parts['world']
            or sum(r[k] for k in INNER[8:11])>c['dispatch_us']
            or c['dispatch_us']+c['receive_us']+c['staging_us']+r['lighting schedule']>parts['terrain']):
        raise ValueError('Nested timing or cover outside enclosing interval')
    return parts


def samples(meta, rows):
    if meta['cover_trace']['reuse'] or 'cover_order' in meta:
        raise ValueError('Expected the ordinary cover path')
    cover,_ = cover_records(meta,rows)
    trace = meta['process_owners']
    records = decode(trace,len(rows))
    idx = {key:i for i,key in enumerate(meta['columns'])}
    frames = []
    for row,r,c in zip(rows,records,cover,strict=True):
        f = split(row,idx,True)
        parts = attribute(r,trace['present'],c,f)
        f.update(parts=parts,counters=r,cover=c,pre=f['elapsed']-f['segments']['draw'],
                 cpu_cycles=int(row[idx['process_cycles']]),recorder=int(row[idx['recorder_us']]))
        if f['cpu_cycles']<0 or f['recorder']<0:
            raise ValueError('Missing thread observation')
        frames.append(f)
    # Verify the independent snapshots on the slowest 24, including nested
    # script signals and the native clock intervals retained in the engine.
    lookup = {f['frame']:f for f in frames}
    for detail in meta['worst_frame_details']:
        f=lookup[detail['frame']]
        for k in INNER:
            if us(detail['stages_ms'].get(k,0))!=f['counters'][k]:
                raise ValueError('Inconsistent stage '+k)
        for key,node in zip(NATIVE,['blocks','model_horizon','resident_lights']):
            p=detail['native_process'].get(node,{})
            if (p.get('available',False)!=(f['counters'][key+'_start']>=0)
                    or p.get('available') and p['process_us']!=f['parts'][key]):
                raise ValueError('Inconsistent native owner '+key)
            if key=='blocks' and 'retire' in f['counters'] and p.get('available'):
                if any(p[k]!=f['counters']['block_'+k] for k in PHASES):
                    raise ValueError('Inconsistent block phases')
    return frames,schedule_cost(cover,meta['worst_frame_details'])


def times(v):
    s = sorted(v)
    return dict(total=sum(s),mean=round(fmean(s),2),median=median(s),p95=s[(len(s)*95-1)//100],
                p99=s[(len(s)*99-1)//100],worst=s[-1],over_1ms=sum(t>1000 for t in s))


def activity(frames):
    """Keep simultaneous work together. Never add nested stages to the outer timers."""
    def unmarked(c):
        return c['selected']&~(c['motion']|c['prior_dirty']|c['radius'])

    def writes(c):
        return c['uploaded']|c['removed']|c['detail_changed']|c['shadow_changed']

    def summary(group):
        batches=[f['cover'] for f in group]
        return dict(count=len(group),late=sum(late(f['elapsed']) for f in group),
                    ground_over=sum(f['parts']['ground']>1000 for f in group),
                    cover_over=sum(f['parts']['cover']>1000 for f in group),
                    both_over=sum(f['parts']['ground']>1000 and f['parts']['cover']>1000 for f in group),
                    selectors_7=sum(c['selected'].bit_count()>=7 for c in batches),
                    selectors=sum(c['selected'].bit_count() for c in batches),
                    motion=sum(c['motion'].bit_count() for c in batches),
                    unmarked=sum(unmarked(c).bit_count() for c in batches),
                    unmarked_quiet=sum((unmarked(c)&c['stable']&~writes(c)).bit_count() for c in batches),
                    frames_without_writes=sum(not writes(c) for c in batches),
                    denied_pages=sum(c['blocked'] for c in batches),
                    evictions=sum(c['evicted'] for c in batches),
                    selection_us=sum(c['select_us'] for c in batches),
                    publish_us=sum(c['cover_publish_us'] for c in batches),
                    total_us={k:sum(f['parts'][k] for f in group) for k in ('ground','cover','terrain')})

    def free(keys):
        saved = [sum(f['parts'][k] for k in keys) for f in frames]
        intervals = [f['elapsed']-v for f,v in zip(frames,saved)]
        return dict(over_10ms=sum(v>10000 for v in intervals),late=sum(late(v) for v in intervals),
                    pre_over_10ms=sum(f['pre']-v>10000 for f,v in zip(frames,saved)))

    out = dict(all=summary(frames),ground_over=summary([f for f in frames if f['parts']['ground']>1000]),
               free_ground_cover=free(['ground','cover']),free_three=free(['ground','cover','terrain']),
               free_callbacks=free(PARTS))
    # Match the inclusive threshold used in the original slow-frame review.
    out['terrain_pairs'] = {}
    for owner in ('cover','lakes','blocks','ground'):
        paired = [f for f in frames if min(f['parts']['terrain'],f['parts'][owner])>=1000]
        out['terrain_pairs'][owner] = dict(
            frames=len(paired),late=sum(late(f['elapsed']) for f in paired),
            scheduled=sum(f['cover']['dispatch_us']>0 for f in paired),
            transitions=(sum(f['counters']['retire']+f['counters']['restore'] for f in paired)
                         if 'retire' in frames[0]['counters'] else None))
    if 'retire' in frames[0]['counters']:
        retire = [f for f in frames if f['counters']['retire']]
        out['retire'] = summary(retire)
        out['retired_cells'] = sum(f['counters']['cells_before']-f['counters']['cells_after'] for f in retire)
        restore = [f for f in frames if f['counters']['restore']]
        out['restore_attempts'] = summary(restore)
        out['restored_cells'] = sum(f['counters']['cells_after']-f['counters']['cells_before'] for f in restore)
        out['transition'] = summary(retire+restore)
        out['neither'] = summary([f for f in frames if not (f['counters']['restore'] or f['counters']['retire'])])
        out['block_phases'] = {k:times(f['counters'][k] for f in frames) for k in BLOCKS}
    return out


def stats(frames):
    if not frames:
        return None
    averages = {k:round(fmean(f['segments'][k] for f in frames),2) for k in frames[0]['segments']}
    return dict(count=len(frames),late=sum(late(f['elapsed']) for f in frames),
                mean_segments_us=averages,mean_process_cycles=round(fmean(f['cpu_cycles'] for f in frames)),
                mean_recorder_us=round(fmean(f['recorder'] for f in frames),2),
                activity=activity(frames),
                owners_us={k:times(f['parts'][k] for f in frames) for k in PARTS},
                nested_us={k:round(fmean(f['counters'][k] for f in frames),2) for k in INNER},
                pending_max={k:max(f['counters'][k] for f in frames) for k in COUNTS+['page_jobs']
                             if k in frames[0]['counters']},
                callbacks_us=times(f['segments']['process_callbacks'] for f in frames))


def groups(frames):
    single = [f for f in frames if f['steps']==1]
    hot = [f for f in single if f['pre']>10000]
    quiet = [f for f in single if not f['cover']['dispatch_us']]
    return dict(all=stats(frames),single=stats(single),slow_single=stats(hot),
                no_schedule=stats(quiet),slow_no_schedule=stats([f for f in quiet if f['pre']>10000]),
                fast_no_schedule=stats([f for f in quiet if f['pre']<=10000]),
                no_tick=stats([f for f in frames if not f['steps']]),
                catchup=stats([f for f in frames if f['steps']>1]),
                late=stats([f for f in frames if late(f['elapsed'])]))


def report(folder):
    receipt = json.loads((folder/'run.json').read_bytes())
    result=receipt['result']
    required = {'--lab-process-owners','--lab-cover-trace','--lab-diagnostic','--lab-sprint-jump',
                '--lab-seconds=30','--lab-pacing=uncapped','res://tests/walking_performance.gd'}
    if (not required.issubset(receipt['command']) or not receipt['isolated_render']
            or not receipt['runtime_isolation_required']
            or any(arg.startswith(('--lab-cover-order','--lab-cover-reselect','--lab-no-reuse-retired-cover'))
                   for arg in receipt['command'])
            or not receipt['source_unchanged'] or receipt['source_changed_paths']
            or not result['passed'] or not result['isolated_render'] or not result['private_desktop']
            or not result['runtime_slot']['qualified'] or not result['runtime_slot']['exclusive']
            or result['diagnostics'] or result['exit_code'] or result['resources'].get('exceeded')):
        raise ValueError('Need a validated private owner diagnostic')
    meta,rows = read_run(folder)
    frames,schedule = samples(meta,rows)
    validation = analyze(meta,rows)
    return dict(frames=len(frames),ticks=meta['physics_frames'],source=receipt['source_identity_sha256'],
                save=meta['save_sha256'],history=meta['process_owners']['sha256'],
                present=meta['process_owners']['present'],schedule=schedule,sets=groups(frames),
                diagnostic=deadlines(validation,rows,meta['columns']),
                peaks={k:result['resources'][k] for k in ('peak_private_commit_bytes','peak_dedicated_gpu_bytes')})


def summary(result):
    """Keep the deadline cost beside the narrower membership measurements."""
    data=result['sets']
    all_frames=data['all']
    activity=all_frames['activity']
    out={k:result[k] for k in ('source','save','frames','ticks','diagnostic','peaks')}
    out['mean_callback_us']=all_frames['callbacks_us']['mean']
    out['mean_draw_us']=all_frames['mean_segments_us']['draw']
    out['free_callbacks']=activity['free_callbacks']
    out['terrain_cover_overlap']=activity['terrain_pairs']['cover']
    out['transition']=activity.get('transition')
    out['ground_over_1ms']=activity['ground_over']['count']
    out['slow_no_schedule']=data['slow_no_schedule']['count'] if data['slow_no_schedule'] else 0
    fast,slow=data['fast_no_schedule'],data['slow_no_schedule']
    if fast and slow:
        excess=slow['callbacks_us']['mean']-fast['callbacks_us']['mean']
        changes={k:round(slow['owners_us'][k]['mean']-fast['owners_us'][k]['mean'],2)
                 for k in ('ground','cover','terrain')}
        out['callback_difference_us']=round(excess,2)
        out['owner_differences_us']=changes
        out['share_of_increase_percent']=round(100*sum(changes.values())/excess,1) if excess>0 else None
    return out


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('folder',type=Path)
    parser.add_argument('--summary',action='store_true',help='Show deadlines, overlap and the one-tick comparison')
    args=parser.parse_args()
    result=report(args.folder)
    print(json.dumps(summary(result) if args.summary else result,indent=2,allow_nan=False))
