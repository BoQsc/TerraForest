# SPDX-License-Identifier: 0BSD
"""Measure state variation in sampled direct draws. No draw is assumed removable."""
from collections import Counter, defaultdict
from statistics import median

STAGES = {'Render Depth Pre-Pass':'depth', 'Render Opaque Pass':'opaque',
          'Render Directional/SpotLight Shadows':'shadows', 'Render 3D Transparent Pass':'transparent'}


def labels(meta, frames, groups, period):
    """Match sampled frames to their own marker layouts, including movement."""
    stream = meta.get('surface_markers')
    if stream is None:
        # First-generation samples only have the validated turn layout.
        slots = {i+1:(STAGES[name],None,None) for i,name in enumerate(meta['turn_passes']['names'])
                 if name in STAGES}
        if len(slots)!=len(STAGES) or meta['turn_passes']['changes']:
            raise ValueError('Missing or ambiguous turn layout')
        return {f['frame']:slots for f in frames if 'gpu_ns' in f and not f['frame']%period}
    rows = {r[0]:r for r in stream['rows']}
    if (stream['overflow'] or len(rows)!=len(stream['rows']) or not rows
            or any(meta['render_marker_stats'][k] for k in ('repeated','truncated','reversed'))):
        raise ValueError('Incomplete surface markers')
    # The final frame may lack a following readback. Its host totals remain.
    expected = [f['frame'] for f in frames[:-1] if not f['frame']%period]
    if list(rows)!=expected:
        raise ValueError('Missing sampled frame or timestamp')
    result = {}
    origin = None
    wall = meta['start_ticks_us']
    for f in frames:
        wall += f['elapsed']
        if f['frame'] not in rows:
            continue
        frame,device,count,first,last,ns,intervals = rows[f['frame']]
        reads = [e for e in groups[frame+1] if e.kind=='results']
        if origin is None:
            origin = device-frame
        if (device-frame!=origin or not wall-f['segments']['draw']<=first<=last<=wall or ns<=0
                or len(reads)!=1 or reads[0].count!=count or not 1<count<=256
                or ('gpu_ns' in f and (ns!=f['gpu_ns'] or last-first!=f['inside']))):
            raise ValueError('Cannot match sampled GPU frame to draw')
        slots = {}
        for slot,name,cpu,gpu in intervals:
            if slot in slots or name not in STAGES or not 1<=slot<count or min(cpu,gpu)<0:
                raise ValueError('Invalid pass interval')
            if 'gpu_ns' in f and meta['turn_passes']['names'][slot-1]!=name:
                raise ValueError('Turn marker label differs')
            slots[slot] = STAGES[name],cpu,gpu
        if (sorted(x[0] for x in slots.values())!=sorted(STAGES.values())
                or sum(x[1] for x in slots.values())>last-first or sum(x[2] for x in slots.values())>ns):
            raise ValueError('Selected stages do not fit measured frame')
        result[frame] = slots
    return result


def census(rows):
    """Count repeated projections within one pass. Preserve draw order separately."""
    stats = Counter()
    seen = defaultdict(set)
    prev = {}
    for d in rows:
        work = d.elements*d.instances
        stats['draws'] += 1
        stats['instances'] += d.instances
        stats['elements'] += work
        stats['indexed'] += d.flags&1
        stats['single'] += d.instances==1
        stats['single_elements'] += work if d.instances==1 else 0
        stats['tiny'] += d.elements<=96
        stats['tiny_elements'] += work if d.elements<=96 else 0
        stats['large'] += d.elements>6144
        stats['large_elements'] += work if d.elements>6144 else 0
        if (not d.instances or not d.elements or not d.pipeline or not d.push or not d.descriptors
                or not d.flags&4 or (d.flags&1 and not d.flags&8) or d.flags&(2|32|128)):
            stats['unclassified'] += 1
            prev.clear()
            continue
        common = d.geometry,d.pipeline
        keys = dict(geometry=d.geometry, pipeline=common, sets=(*common,d.descriptors),
                    push=(*common,d.descriptors,d.push))
        if hasattr(d,'fixed'):
            stats['dynamic'] += bool(d.dynamic)
            # Dynamic offsets belong to a bind call, possibly covering
            # multiple sets. Only the aggregate drop-all-offsets projection
            # can attribute differences to the offsets unambiguously.
            stats['multi_set_offsets'] += bool(d.flags&256)
            stats['set_2_in_offset_call'] += bool(d.dynamic&4)
            stats['set_3_in_offset_call'] += bool(d.dynamic&8)
            stats['bound_2'] += bool(d.bound&4)
            stats['bound_3'] += bool(d.bound&8)
            for attr in ('fixed','no_transforms','static_no_transforms','no_material','static_no_material','other'):
                keys[attr] = (*common,getattr(d,attr))
        for name,key in keys.items():
            stats['repeat_'+name] += key in seen[name]
            stats['adjacent_'+name] += key==prev.get(name)
            seen[name].add(key)
            if d.instances==1:
                stats['single_repeat_'+name] += key in seen['single_'+name]
                seen['single_'+name].add(key)
                stats['single_adjacent_'+name] += key==prev.get(name) and prev.get('single',False)
        prev = keys
        prev['single'] = d.instances==1
    return stats


def summarize(meta, frames, groups, samples, period):
    slots = labels(meta,frames,groups,period)
    cut = meta['phases'][7]['first'] if meta.get('turn_sweeps') else len(frames)
    results = defaultdict(lambda:defaultdict(Counter))
    per_frame = defaultdict(lambda:defaultdict(list))
    for i,f in enumerate(frames):
        frame = f['frame']
        if frame not in slots:
            continue
        phase = 'movement' if i<cut else 'turns'
        for slot,(stage,cpu,gpu) in slots[frame].items():
            parts = [p for p in f['passes'] if p.marker==slot]
            if not parts or any(p.indirect for p in parts):
                raise ValueError('Missing pass or indirect work at sampled marker')
            stats = Counter(frames=1,passes=len(parts))
            for p in parts:
                if p.direct:
                    stats.update(census(samples[p]))
            if cpu is not None:
                stats.update(host_us=cpu,gpu_ns=gpu)
            results[phase][stage].update(stats)
            per_frame[phase][stage].append(stats['draws'])
    for phase,stages in per_frame.items():
        for stage,counts in stages.items():
            results[phase][stage].update(min_draws=min(counts),median_draws=median(counts),max_draws=max(counts))
    return dict(period=period, sampled_frames=len({p.frame for p in samples}), named_frames=len(slots),
                sampled_draws=sum(len(v) for v in samples.values()), phases=results)


def frozen_comparison(meta, calls, passes, samples, hz):
    """Separate tagged post-route draws. They are never part of the frame time series."""
    from analyze_vulkan_draw import join_passes, PERIOD
    rows = meta['frozen_draws']
    order = [False,True,True,False,True,False,False,True]
    tags = [73000000+PERIOD*i for i in range(len(order))]
    if ([row['tag'] for row in rows]!=tags or [row['grouped'] for row in rows]!=order
            or list(dict.fromkeys(p.frame for p in passes if p.frame>=tags[0]))!=tags
            or list(dict.fromkeys(e.frame for e in calls if e.frame>=tags[0]))!=tags):
        raise ValueError('Missing or unexpected post-route frames')
    last_time = last_device = last_event = 0
    results = []
    baseline = None
    for row in rows:
        tag = row['tag']
        selected = [p for p in passes if p.frame==tag]
        events = [e for e in calls if e.frame==tag]
        if row['slots'].keys()!=STAGES.keys():
            raise ValueError('Unknown or missing frozen render stage')
        slots = {v:STAGES[k] for k,v in row['slots'].items()}
        if (len(slots)!=4 or min(slots)<1 or max(slots)>256 or row['device']<=last_device
                or not last_time<row['begin']<row['end'] or min(row['draws'],row['primitives'])<=0
                or events[0].kind!='acquire' or events[0].begin<=last_event
                or any(a.end>b.begin for a,b in zip(events,events[1:]))
                or len([e for e in events if e.kind=='present'])!=1 or any(e.result for e in events)
                or len({e.thread for e in [*events,*selected]})!=1
                or any(p.indirect for p in selected)):
            raise ValueError('Ambiguous post-route draw')
        join_passes([dict(frame=tag)],{tag:events},hz,selected)
        last_time,last_device,last_event = row['end'],row['device'],events[-1].end
        totals = Counter()
        histogram = Counter()
        for p in selected:
            totals['draws'] += p.direct
            totals['instances'] += p.instances
            if p.direct:
                observed = samples[p]
                totals['elements'] += sum(s.instances*s.elements for s in observed)
                stage = slots.get(p.marker,'other')
                totals[stage+'_draws'] += len(observed)
                totals[stage+'_elements'] += sum(s.instances*s.elements for s in observed)
                for s in observed:
                    histogram[stage,bool(s.flags&1),s.elements] += s.instances
        if any(not totals[name+'_draws'] for name in STAGES.values()):
            raise ValueError('Named render stage missing from frozen work')
        # Compare counts, never geometry IDs. The ordinals reset every pass.
        if baseline is None:
            baseline = histogram
        delta = histogram.copy()
        delta.subtract(baseline)
        changed = [dict(stage=stage,indexed=indexed,elements=size,delta_instances=n)
                   for (stage,indexed,size),n in sorted(delta.items()) if n]
        results.append(dict(grouped=row['grouped'],monitor_draws=row['draws'],
                            monitor_primitives=row['primitives'],size_changes=changed,**totals))
    return results
