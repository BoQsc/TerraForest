# SPDX-License-Identifier: 0BSD
"""Check grouped model planning during travel and on fixed post-route inputs."""
import argparse
import base64
import hashlib
from itertools import groupby
import json
from pathlib import Path
import re
from statistics import median, fmean
import struct
import zlib

from analyze_frame_budget import late
from compare_sprint_positions import prepare, mutual, check_identity
from analyze_readiness_packets import deadlines
from analyze_walking_performance import analyze, read_run
from analyze_page_bindings import EXTRA, AUDITS, GROUP_AUDITS, GROUP_COLUMNS, binding_report

COLUMNS = ('frame pages sources buckets planned members changed restored applied published '
           'instances bytes deferred setup_us plan_us packing_us send_us total_us observer_us revision').split()
ROW = struct.Struct('<'+'i'*len(COLUMNS))
MODES = ('reference','planes','scratch','check','overlap','retain','verify','interrupt',
         'group-replay','group-audit','group-cut','group-stable')
ORDER = [0,0, 0,1,2, 2,1,0, 1,0,2, 2,0,1, 0,2,1, 1,2,0]
COSTS = ('us','cpu_us','cycles')


def decode(record, count):
    columns = COLUMNS + EXTRA if record.get('mode') in AUDITS else COLUMNS
    if record.get('mode') in GROUP_AUDITS:
        columns += GROUP_COLUMNS
    row = struct.Struct('<'+'i'*len(columns))
    if (record['columns'] != columns or type(record['count']) is not int or
            not 1 <= count <= 8192 or record['count'] != count or record['failures'] != 0 or
            not isinstance(record['i32le_zlib'], str) or len(record['i32le_zlib']) > 699052):
        raise ValueError('Missing or incompatible planner series')
    blob = base64.b64decode(record['i32le_zlib'], validate=True)
    stream = zlib.decompressobj()
    raw = stream.decompress(blob, count*row.size+1)
    if (len(blob)>512*1024 or len(raw)!=count*row.size or not stream.eof or stream.unused_data or
            stream.unconsumed_tail or hashlib.sha256(raw).hexdigest()!=record['sha256']):
        raise ValueError('Unverified planner series')
    return [dict(zip(columns, values)) for values in row.iter_unpack(raw)]


def compare(windows, n):
    if len(windows) != len(ORDER) or type(n) is not int or n<=0:
        raise ValueError('Incomplete control sequence')
    for w,mode in zip(windows,ORDER):
        if (type(w['mode']) is not int or w['mode']!=mode or
                any(type(w[k]) is not int for k in (*COSTS,'delta','peak')) or
                min(w['us'],w['cycles'],w['peak'])<=0 or w['cpu_us']<0):
            raise ValueError('Missing or reordered planner window')
    trials = [[w for w in windows[2:] if w['mode']==i] for i in range(3)]
    def describe(group):
        return dict(total={k:sum(w[k] for w in group) for k in COSTS},
                    median_per_view={k:round(median(w[k] for w in group)/n,3) for k in COSTS},
                    peak=max(w['peak'] for w in group),
                    net=[min(w['delta'] for w in group),max(w['delta'] for w in group)])
    controls = [{k:w[k] for k in COSTS} for w in windows[:2]]
    gaps = {k:abs(controls[0][k]-controls[1][k]) for k in COSTS}
    changes={}
    for i,j in [(0,1),(1,2),(0,2)]:
        delta={}
        for k in COSTS:
            savings = [a[k]-b[k] for a,b in zip(trials[i],trials[j])]
            total = sum(w[k] for w in trials[i])
            delta[k]=dict(pairs=savings,median_per_view=round(median(savings)/n,3),
                          above_control_gap=sum(s>gaps[k] for s in savings),
                          reduction_percent=round(100*sum(savings)/total,2) if total else None)
        changes[MODES[i]+'_to_'+MODES[j]]=delta
    return dict(views_per_window=n,controls=controls,control_gap=gaps,
                trials={MODES[i]:describe(t) for i,t in enumerate(trials)},changes=changes)


def replay(v, records):
    stamps = v['views']
    count = len(stamps)
    if (not 1<=count<=144 or not all(type(k) is int for k in stamps) or sorted(set(stamps))!=stamps or
            not set(stamps).issubset({r['frame'] for r in records}) or
            not re.fullmatch('[a-f0-9]{1,16}',v['input']) or v['repeats']!=(299+count)//count or
            v['comparisons']!=2*count or v['checked']!=len(records) or v['rejected'] or
            not 0<v['tracked']==records[-1]['pages'] or not 0<v['groups']<=4096 or
            not 0<v['charged']<=v['allowance'] or v['transforms']<v['tracked']):
        raise ValueError('Replay inputs or coverage incomplete')
    work=v['work']
    if len(work)!=3:
        raise ValueError('Need a reference and both alternatives')
    for i,w in enumerate(work):
        if (any(type(w[k]) is not int or w[k]<0 for k in
                ('visible','accepted','members','tests','plane_reads','lists','growths','bytes')) or
                any(w[k]!=work[0][k] for k in ('visible','accepted','members','tests','lists')) or
                not 0<w['accepted']<=w['visible']<=count*v['tracked'] or
                w['members']<w['accepted'] or w['lists']!=w['visible'] or
                not 6*w['visible']<=w['tests']<=6*count*v['tracked'] or
                w['plane_reads']!=(count*6 if i else w['tests']) or
                not 0<w['growths']<=w['bytes']//4):
            raise ValueError('Different or incomplete visibility work')
    if work[0]['growths']!=work[1]['growths'] or work[0]['bytes']!=work[1]['bytes']:
        raise ValueError('Plane-only variant also changed LOD allocations')
    return dict(views=count,work=work,**{k:v[k] for k in ('tracked','input','groups','sources','transforms',
                'repeats','comparisons','charged','allowance')},**compare(v['windows'],count*v['repeats']))


def reconcile(records, frames):
    previous=-1
    for r,f in zip(records,frames,strict=True):
        if (f['frame']!=r['frame'] or r['revision']<previous or min(r.values())<0 or
                not r['applied']<=r['planned']<=min(r['pages'],r['members']) or
                r['published']>r['members'] or r['buckets']>4096 or
                not r['deferred']<=r['changed']<=r['sources'] or
                r['bytes']!=48*r['instances'] or bool(r['published'])!=bool(r['instances']) or
                r['published']>r['instances'] or
                (not r['published'] and (r['packing_us'] or r['send_us'])) or
                (not r['changed'] and (r['applied'] or r['restored'] or r['published']))):
            raise ValueError('Mismatched frame or inconsistent grouped publication')
        previous=r['revision']
        parts=sum(r[k] for k in ('setup_us','plan_us','packing_us','send_us'))
        if parts>r['total_us'] or r['total_us']+r['observer_us']>f['segments']['after_process']:
            raise ValueError('Planner work falls outside its pre-draw interval')
        f['plan']=dict(r,other_us=r['total_us']-parts)


def stats(frames):
    if not frames:
        return None
    def times(v):
        s=sorted(v)
        return dict(mean=round(fmean(s),2),median=median(s),p95=s[(len(s)*95-1)//100],
                    p99=s[(len(s)*99-1)//100],worst=s[-1])
    sums={k:sum(f['plan'][k] for f in frames) for k in
          ('pages','planned','members','changed','restored','applied','published','instances','bytes','deferred')}
    def subtract(key):
        fixed=[f['elapsed']-f['plan'][key]-f['plan']['observer_us'] for f in frames]
        return dict(over_10ms=sum(t>10000 for t in fixed),late=sum(late(t) for t in fixed))
    return dict(count=len(frames),late=sum(late(f['elapsed']) for f in frames),
                free_plan_and_check=subtract('plan_us'),free_callback_and_check=subtract('total_us'),
                changed_frames=sum(bool(f['plan']['changed']) for f in frames),
                publishing_frames=sum(bool(f['plan']['published']) for f in frames),
                deferred_frames=sum(bool(f['plan']['deferred']) for f in frames),
                missed_planner_budget=sum(f['plan']['total_us']>1500 for f in frames),
                totals=sums,means={k:round(fmean(f['segments'][k] for f in frames),2)
                                  for k in ('after_process','draw','process_callbacks')},
                timing={k:times(f['plan'][k] for f in frames) for k in
                        ('setup_us','plan_us','packing_us','send_us','other_us','total_us','observer_us')},
                interval_us=times(f['elapsed'] for f in frames))


def groups(frames):
    publish=[i for i,f in enumerate(frames) if f['plan']['published']]
    results={'all':stats(frames),'unchanged':stats([f for f in frames if not f['plan']['changed']]),
             'changed':stats([f for f in frames if f['plan']['changed']]),
             'deferred':stats([f for f in frames if f['plan']['deferred']])}
    for offset in range(3):
        results['publish_plus_'+str(offset)]=stats([frames[i+offset] for i in publish if i+offset<len(frames)])
    return results


def draw_followup(frames, audited=False):
    """Observe the submission interval and next two draws without attributing GPU samples."""
    if not frames or any(b['frame'] != a['frame']+1 for a,b in zip(frames, frames[1:])):
        raise ValueError('Nonconsecutive draws during group check')

    def describe(sample):
        if not sample:
            return None
        def avg(values):
            return round(fmean(values),2)
        return dict(count=len(sample), one_tick=sum(f['steps']==1 for f in sample),
                    changed=sum(bool(f['plan']['changed']) for f in sample),
                    deferred=sum(bool(f['plan']['deferred']) for f in sample),
                    over_10ms=sum(f['elapsed']>10000 for f in sample),
                    over_reserve=sum(f['elapsed']*61>800000 for f in sample),
                    over_61fps=sum(late(f['elapsed']) for f in sample),
                    mean_us=avg(f['elapsed'] for f in sample),
                    max_us=max(f['elapsed'] for f in sample),
                    update_us=avg(f['plan']['total_us'] for f in sample),
                    observer_us=avg(f['plan']['observer_us'] for f in sample),
                    draw_us=avg(f['segments']['draw'] for f in sample),
                    draw_cycles=avg(f['draw_cycles'] for f in sample))

    def windows(test):
        events = [i for i,f in enumerate(frames) if test(f['plan'])]
        complete = [i for i in events if i+2 < len(frames)]
        quiet = [i for i in complete if i >= 2 and
                 all(frames[i+j]['phase'] == frames[i]['phase'] and not frames[i+j]['plan']['changed']
                     for j in (-2, -1, 1, 2))]
        def lag(indices):
            return [describe([frames[i+j] for i in indices]) for j in range(3)]
        return dict(events=len(events), truncated=len(events)-len(complete),
                    crossed_phase=sum(any(frames[i+j]['phase']!=frames[i]['phase'] for j in (1,2)) for i in complete),
                    draws=lag(complete), isolated=lag(quiet))

    results = dict(updated=windows(lambda r: r['changed']), fallback=windows(lambda r: r['deferred']))
    if audited:
        results.update(accepted=windows(lambda r: r['held_groups']),
                       rolled_back=windows(lambda r: r['cancelled_groups']),
                       forced=windows(lambda r: r['cut_before'] or r['cut_between'] or r['cut_after']))
    return results


def remaining_work(frames):
    """Keep the original draw interval. Reselect the worst window after subtraction."""
    if len(frames)<60:
        raise ValueError('A continuous 60-frame window is required')
    adjusted=[]
    for f in frames:
        span=f['plan']['total_us']+f['plan']['observer_us']
        draw=f['segments']['draw']
        if not 0<=span<=f['segments']['after_process']<=f['elapsed']-draw:
            raise ValueError('Cannot subtract overlapping work')
        adjusted.append((f['elapsed']-span,draw))
    def describe(window):
        mean=fmean(t for t,_ in window)
        draw=fmean(d for _,d in window)
        return dict(mean_us=round(mean,2),draw_us=round(draw,2),outside_draw_us=round(mean-draw,2),
                    over_reserve=sum(t*61>800000 for t,_ in window),
                    draw_over_10ms=sum(d>10000 for _,d in window),
                    draw_late=sum(late(d) for _,d in window))
    start=0
    span=maximum=sum(t for t,_ in adjusted[:60])
    for i in range(60,len(adjusted)):
        span+=adjusted[i][0]-adjusted[i-60][0]
        if span>maximum:
            maximum=span
            start=i-59
    return dict(all=describe(adjusted),worst_60=describe(adjusted[start:start+60]),
                first=frames[start]['frame'],last=frames[start+59]['frame'])


def stable_intervals(frames, sections):
    """Keep the one-tick frame after two consecutive unchanged group views."""
    groups={k:[] for k in ('movement','return','turns')}
    for j in range(2,len(frames)):
        f=frames[j]
        if f['steps']!=1:
            continue
        if any(prev['frame']!=f['frame']-i or prev['phase']!=f['phase'] or prev['plan']['changed']
               or prev['plan']['revision']!=f['plan']['revision']
               for i,prev in enumerate(reversed(frames[j-2:j+1]))):
            continue
        groups[sections[f['phase']]].append(f)

    def summary(sample):
        if not sample:
            return None
        durations=[]
        costs=[]
        for f in sample:
            parts=f['segments'].copy()
            measured=f['plan']['total_us']+f['plan']['observer_us']
            parts['after_process']-=measured
            if parts['after_process']<0 or sum(parts.values())!=f['elapsed']-measured:
                raise ValueError('Unreconciled stable interval')
            costs.append(parts)
            durations.append(sum(parts.values()))
        return dict(count=len(sample),mean_remaining_us=round(fmean(durations),2),
                    over_10ms=sum(t>10000 for t in durations),late=sum(late(t) for t in durations),
                    draw_over_10ms=sum(c['draw']>10000 for c in costs),
                    mean_us={k:round(fmean(c[k] for c in costs),2) for k in costs[0]})
    return {k:summary(v) for k,v in groups.items()}


def clocks(receipt,meta,windows):
    """Keep only samples in the interior of a continuous route section."""
    obs=receipt['result']['process_observer']
    if obs['columns'][:2]!=['elapsed_ms','MHz']:
        raise ValueError('Unexpected GPU clock telemetry')
    start=(receipt['result']['engine_started_unix_s']-obs['observer_unix_s'])*1000+meta['start_ticks_us']/1000
    values=[mhz for stamp,mhz,*_ in obs['samples'] if mhz>0 and
            any(start+a/1000+1000<stamp<start+b/1000-1000 for a,b in windows)]
    return dict(samples=len(values),min=min(values),median=median(values),max=max(values)) if values else None


def section_clocks(receipt,meta,frames,sections):
    windows={k:[] for k in ('movement','return','turns')}
    end=0
    for key,part in groupby(frames,lambda f:sections[f['phase']]):
        begin=end
        end+=sum(f['elapsed'] for f in part)
        windows[key].append((begin,end))
    return clocks(receipt,meta,[(0,end)]),{k:clocks(receipt,meta,w) for k,w in windows.items()}


def check_occlusion(meta):
    policy=meta['occlusion_policy']
    if (policy['requested'] is not False or policy['first_mismatch_frame']!=-1 or
            any(meta['terrain_occlusion'][k]!=0 for k in ('uploads','nodes','bytes')) or
            any(meta['block_occlusion'].get(k,0)!=0 for k in ('uploads','nodes','bytes')) or
            meta['occlusion_publication_control']):
        raise ValueError('Unexpected streamed occlusion in a view comparison')


def inspect(folder):
    receipt=json.loads((folder/'run.json').read_bytes())
    result=receipt['result']
    required={'--lab-seconds=30','--lab-pacing=uncapped','--lab-diagnostic','--lab-sprint-jump',
              '--model-view-buckets','--isolated-render','res://tests/walking_performance.gd'}
    if (not required.issubset(receipt['command']) or not receipt['source_unchanged'] or
            receipt['source_changed_paths'] or not receipt['runtime_isolation_required'] or
            not result['passed'] or result['diagnostics'] or result['exit_code'] or
            not result['private_desktop'] or not result['isolated_render'] or
            not result['runtime_slot']['qualified'] or not result['runtime_slot']['exclusive'] or
            result['resources']['exceeded'] or
            any(result['resources'][k]<=0 for k in ('peak_private_commit_bytes','peak_dedicated_gpu_bytes'))):
        raise ValueError('Need a successful, isolated planner diagnostic')
    meta,rows=read_run(folder)
    check_occlusion(meta)
    frames=prepare(meta,rows)
    v=meta['view_plan']
    mode=v['mode']
    switches=[s for s in receipt['command'] if s.startswith('--lab-view-plan=')]
    if (type(mode) is not int or not 0<=mode<len(MODES) or switches!=['--lab-view-plan='+str(mode)]
            or meta['material_model_clusters']['method']!='shared_surface_lod_instances'
            or meta['material_model_clusters_start']['method']!='shared_surface_lod_instances'):
        raise ValueError('Mismatched model experiment')
    records=decode(v,len(frames))
    reconcile(records,frames)
    if mode!=3 and ('windows' in v or (mode not in AUDITS and v['checked'])):
        raise ValueError('Unexpected shadow work on a timed route')
    if mode!=4 and any(k in v for k in ('passages','transition_tag','event_count','id_count','staging_bytes')):
        raise ValueError('Unexpected page binding replay')
    if (mode == 8) != ('visibility' in v):
        raise ValueError('Missing or unexpected visibility replay')
    sections={p['id']:section(meta,p['id']) for p in meta['phases']}
    overall,by_section=section_clocks(receipt,meta,frames,sections)
    report=dict(mode=MODES[mode],source=receipt['source_identity_sha256'],engine=receipt['engine_sha256'],
                save=meta['save_sha256'],route=meta['route_start'],history=v['sha256'],
                checks=v['checked'],revisions=records[-1]['revision'],
                gpu_mhz=overall,section_gpu_mhz=by_section,
                peaks={k:result['resources'][k] for k in ('peak_private_commit_bytes','peak_dedicated_gpu_bytes')},
                diagnostic=deadlines(analyze(meta,rows),rows,meta['columns']),groups=groups(frames),
                remaining_work=remaining_work(frames),
                stable_intervals=stable_intervals(frames,sections),
                replay=replay(v,records) if mode==3 else None)
    if not report['groups']['all']['totals']['members']:
        raise ValueError('No real grouped work')
    report['sections']={k:stats([f for f in frames if sections[f['phase']]==k])
                        for k in ('movement','return','turns')}
    if mode in AUDITS:
        report['bindings']=binding_report(v,frames,sections)
    if mode in GROUP_AUDITS or mode in (5,11):
        report['following_draws']=draw_followup(frames,mode in GROUP_AUDITS)
    return report,meta,frames


def section(meta,phase):
    labels={p['id']:p['label'] for p in meta['phases']}
    label=labels[phase]
    if label=='settlement_return':
        return 'return'
    if label=='settlement_turn' or label.startswith('turn_'):
        return 'turns'
    return 'movement'


def matched(left, right):
    a,m,x=left
    b,n,y=right
    check_identity(m,n)
    for k in ('source','engine','route','save'):
        if a[k]!=b[k]:
            raise ValueError('Different '+k)
    for k in ('window_size','render_scale','renderer','adapter','debug_build'):
        if m['presentation'][k]!=n['presentation'][k]:
            raise ValueError('Different '+k)
    if any(v['mode'] == 'check' or MODES.index(v['mode']) in AUDITS for v in (a,b)):
        raise ValueError('Exclude expensive shadow checks from timed comparisons')
    pairs=[(u,v) for distance,u,v in mutual(x,y) if distance<=.25]
    if not pairs:
        raise ValueError('No common single-step positions')
    sections={p['id']:section(m,p['id']) for p in m['phases']}

    def describe(p):
        if not p:
            return None
        def costs(q):
            q=list(q)
            fields=('pages','planned','members','plan_us','total_us','packing_us','send_us','observer_us',
                    'changed','restored','applied','published','instances','deferred','other_us')
            out={k:round(fmean(f['plan'][k] for f in q),2) for k in fields}
            out.update({k:round(fmean(f['segments'][k] for f in q),2) for k in
                        ('after_process','draw','process_callbacks')})
            out.update({k:round(fmean(f[k] for f in q),2) for k in ('draw_calls','elapsed','primitives')})
            out['late']=sum(late(f['elapsed']) for f in q)
            return out
        def compact(pairs):
            if not pairs:
                return None
            return dict(count=len(pairs),first=costs(u for u,_ in pairs),second=costs(v for _,v in pairs),
                        smaller_update=sum(v['plan']['total_us']<u['plan']['total_us'] for u,v in pairs),
                        smaller_frame=sum(v['elapsed']<u['elapsed'] for u,v in pairs))
        # A nonempty old and accepted list is necessary for a common page.
        # Equal counts alone do not establish the same page IDs.
        eligible=[(u,v) for u,v in p if all(f['plan']['restored'] and f['plan']['applied']
                                            for f in (u,v))]
        fields=('pages','planned','members','changed','restored','applied','published','instances','deferred')
        same=[(u,v) for u,v in eligible if all(u['plan'][k]==v['plan'][k] for k in fields)]
        return dict(**compact(p),eligible=compact(eligible),same_publication_counts=compact(same),
                    smaller_plan=sum(v['plan']['plan_us']<u['plan']['plan_us'] for u,v in p),
                    equal_counts=sum(all(u['plan'][k]==v['plan'][k] for k in
                                         ('pages','planned','members')) for u,v in p))
    return {k:describe([(u,v) for u,v in pairs if sections[u['phase']]==k])
            for k in ('movement','return','turns')}


def summary(data):
    out={k:data[k] for k in ('mode','source','route','checks','revisions','gpu_mhz','section_gpu_mhz',
                             'peaks','diagnostic','remaining_work','stable_intervals')}
    all_frames=data['groups']['all']
    out.update({k:all_frames[k] for k in ('count','changed_frames','publishing_frames','deferred_frames',
                                        'missed_planner_budget','totals','free_plan_and_check','free_callback_and_check')})
    out['means_us']={k:t['mean'] for k,t in all_frames['timing'].items()}
    test=data['replay']
    if 'bindings' in data:
        out['bindings']=data['bindings']
    if test:
        out['fixed_views']=test['views']
        out['median_per_view']={k:d['median_per_view'] for k,d in test['trials'].items()}
        out['work']=test['work']
        out['reference_to_scratch']=test['changes']['reference_to_scratch']
    return out


if __name__ == '__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('folder',type=Path)
    parser.add_argument('--compare',type=Path,help='A second diagnostic without the shadow check')
    parser.add_argument('--summary',action='store_true')
    args=parser.parse_args()
    first=inspect(args.folder)
    render=summary if args.summary else lambda v:v
    data=render(first[0])
    if args.compare:
        second=inspect(args.compare)
        data=dict(first=data,second=render(second[0]),matched=matched(first,second))
    print(json.dumps(data,indent=2,allow_nan=False))
