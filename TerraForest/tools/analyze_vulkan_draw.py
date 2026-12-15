# SPDX-License-Identifier: 0BSD
"""Reconcile lab-only Win64 Vulkan host calls with frame and submission IDs."""
import argparse
from collections import Counter, defaultdict, namedtuple
import hashlib
import json
from pathlib import Path
from statistics import fmean
from struct import Struct

from analyze_frame_budget import split, late
from analyze_walking_performance import analyze, read_run

HEADER = Struct('<6Q')
RECORD = Struct('<QQIIIIiI')
Event = namedtuple('Event', 'begin end frame thread kind fence result count')
KINDS = ('', 'submit','submit','submit','present','acquire','acquire','wait','queue_idle',
         'device_idle','reset','results','semaphore','semaphore')


PASS_HEADER = Struct('<4Q')
PASS_RECORD = Struct('<QQ12I')
Pass = namedtuple('Pass','begin end frame thread marker direct instanced instances indirect pipeline descriptor vertex index secondary')


def decode(data):
    if len(data) < HEADER.size:
        raise ValueError('Missing trace')
    version, hz, count, lost, overflow, step = HEADER.unpack_from(data)
    if (version not in (1, 2) or not hz or not 0 < count <= 65536 or lost or overflow
            or step != RECORD.size or len(data) < HEADER.size + count * step):
        raise ValueError('Incomplete trace')
    end = HEADER.size + count * step
    calls = []
    for e in map(Event._make, RECORD.iter_unpack(data[HEADER.size:end])):
        if not (0 < e.kind < len(KINDS) and 0 < e.begin <= e.end and e.frame and e.thread):
            raise ValueError('Invalid event')
        calls.append(e._replace(kind=KINDS[e.kind]))
    passes = []
    if version == 2:
        if len(data) < end + PASS_HEADER.size:
            raise ValueError('Missing pass counts')
        n, lost, invalid, stride = PASS_HEADER.unpack_from(data, end)
        end += PASS_HEADER.size
        if (not 0 < n <= 262144 or lost or invalid or stride != PASS_RECORD.size
                or len(data) != end + n*stride):
            raise ValueError('Incomplete pass stream')
        passes = list(map(Pass._make, PASS_RECORD.iter_unpack(data[end:end+n*stride])))
        end += n*stride
    if len(data) != end:
        raise ValueError('Unexpected trace length')
    return hz, sorted(calls, key=lambda e:e.begin), passes


def trace(folder, record):
    path = folder/'vulkan_draw.bin'
    if path.is_file():
        data = path.read_bytes()
    else:
        from retained_artifacts import Store, load_manifest
        manifest = load_manifest(folder/'homestead.archive.json')
        if Path(manifest['source_root']).resolve() != folder.resolve():
            raise ValueError('Capture ownership mismatch')
        entry = next(row for row in manifest['files'] if row['path'] == path.name)
        store = Store(Path(__file__).resolve().parents[1]/'reports/retained_artifacts/chunks')
        data = b''.join(store.get(key) for key in entry['chunks'])
        if len(data) != entry['bytes'] or hashlib.sha256(data).hexdigest() != entry['sha256']:
            raise ValueError('Cold capture byte/hash mismatch')
    if hashlib.sha256(data).hexdigest() != record['vulkan_draw']['trace_sha256']:
        raise ValueError('Wrong event stream')
    return decode(data)



def join_calls(meta, rows, hz, calls):
    """Charge only the thread doing presentation, discarding no game frames."""
    threads = {e.thread for e in calls if e.kind == 'present'}
    if len(threads) != 1:
        raise ValueError('Expected a single presenting thread')
    thread = threads.pop()
    by_frame = defaultdict(list)
    other = Counter()
    previous = 0
    for e in calls:
        if e.thread != thread:
            other[e.kind] += 1
            continue
        if e.begin < previous or e.result:
            raise ValueError('Overlapping or failed host calls')
        previous = e.end
        by_frame[e.frame].append(e)
    index = {name:i for i, name in enumerate(meta['columns'])}
    frames = [split(row, index, True) for row in rows]
    if not frames or list(by_frame) != [f['frame'] for f in frames]:
        raise ValueError('Present stream does not cover the route')
    for f in frames:
        events = by_frame[f['frame']]
        costs = Counter()
        for e in events:
            costs[e.kind] += (e.end-e.begin)*1e6/hz
        f['calls'] = costs
        f['total'] = sum(costs.values())
        f['span'] = (events[-1].end-events[0].begin)*1e6/hz
        if f['span'] > f['segments']['draw']+1 or f['total'] > f['span']+0.001:
            raise ValueError('Driver times do not fit their draw')
        if sum(e.kind == 'present' for e in events) != 1:
            raise ValueError('Ambiguous presentation')
    return frames, by_frame, other


def validate_targets(frames, by_frame):
    """Check a two-slot submission pattern. A transfer fence is not a frame fence."""
    previous = None
    slots = set()
    for f in frames:
        events = by_frame[f['frame']]
        before, after = [], []
        bucket = before
        for e in events:
            if e.kind == 'present':
                bucket = after
            else:
                bucket.append(e)
        if (len(before) < 2 or before[0].kind != 'acquire' or before[0].fence
                or any(e.kind != 'submit' for e in before[1:]) or not before[-1].fence):
            raise ValueError('Unrecognized primary submission')
        if after and after[-1].kind == 'results':
            after.pop()
        if ([e.kind for e in after] not in (['reset'], ['wait','reset'])
                or any(e.count != 1 or e.fence != after[-1].fence for e in after)
                or not after[-1].fence or after[-1].fence == before[-1].fence):
            raise ValueError('Cannot identify the frame fence')
        target = after[-1].fence
        submitted = before[-1].fence
        slots.update((target, submitted))
        if (len(slots) != 2 or any(e.fence in slots for e in before[1:-1])
                or (previous and previous != (f['frame']-1, target))):
            raise ValueError('Unexpected frame fence sequence')
        f['waited'] = len(after) == 2
        f['target'] = previous[0] if previous else None
        previous = f['frame'], submitted


def join_passes(frames, by_frame, hz, passes):
    """Reject ambiguous threads or spans outside acquire-to-submit gaps."""
    grouped = defaultdict(list)
    for p in passes:
        grouped[p.frame].append(p)
    if list(grouped) != list(by_frame):
        raise ValueError('Pass counts do not cover the same frames')
    for f in frames:
        events = by_frame[f['frame']]
        group = grouped[f['frame']]
        end = events[0].end
        for p in group:
            if (p.thread != events[0].thread or p.end < p.begin or p.begin < end or p.secondary
                    or p.instanced > p.direct or not any(a.end <= p.begin <= p.end <= b.begin
                        for a,b in zip(events,events[1:]) if b.kind == 'submit')):
                raise ValueError('Pass outside host submission sequence')
            end = p.end
        f['passes'] = group
        f['record_us'] = sum((p.end-p.begin)*1e6/hz for p in group)
        f['draw_commands'] = sum(p.direct+p.indirect for p in group)
        f['bindings'] = sum(p.descriptor+p.pipeline+p.vertex+p.index for p in group)


def device_frames(meta, frames):
    """Match asynchronous timestamps regardless of how many lights are active."""
    stream = meta['turn_markers']
    cut = meta['phases'][7]['first']
    turns = frames[cut:]
    rows = stream['rows']
    late_stream = meta['late_render_matches']
    if (stream['overflow'] or late_stream['overflow'] or not rows or len(turns)-len(rows) not in (0,1)
            or any(meta['render_marker_stats'][k] for k in ('repeated','truncated','reversed'))):
        raise ValueError('Incomplete device trace')
    misses = {m[0]:m for m in late_stream['rows']}
    end = meta['start_ticks_us']+sum(f['elapsed'] for f in frames[:cut])
    for i, row in enumerate(rows):
        frame, device, _, _, _, _, first, last, ns = row
        f = turns[i]
        end += f['elapsed']
        miss = misses.get(frame)
        if (frame != f['frame'] or device != rows[0][1]+i or ns <= 0
                or not end-f['segments']['draw'] <= first <= last <= end
                or late(f['elapsed']) != (miss is not None)
                or (miss and list(miss[:5]) != [frame,device,first,last,ns])):
            raise ValueError('Ambiguous device match')
        f.update(gpu_ns=ns, inside=last-first, tail=end-last)
    return turns[:len(rows)]


def summarize(frames):
    def time(key):
        return [f['calls'][key] for f in frames]
    def residual(free):
        remaining = [f['elapsed']-t for f, t in zip(frames, free, strict=True)]
        return dict(over_10=sum(t>10000 for t in remaining), late=sum(map(late, remaining)))
    elapsed = [f['elapsed'] for f in frames]
    draw = [f['segments']['draw'] for f in frames]
    totals = [f['total'] for f in frames]
    details = {}
    if 'passes' in frames[0]:
        recording = [f['record_us'] for f in frames]
        details = dict(record_us=round(fmean(recording),2),
                       total_direct=sum(p.direct for f in frames for p in f['passes']),
                       total_indirect=sum(p.indirect for f in frames for p in f['passes']),
                       total_bindings=sum(f['bindings'] for f in frames),
                       commands=round(fmean(f['draw_commands'] for f in frames),2),
                       bindings=round(fmean(f['bindings'] for f in frames),2),
                       free_recording_calls=residual([f['record_us']+f['total'] for f in frames]))
    return dict(**details, frames=len(frames), fps=round(1e6/fmean(elapsed),2),
                late=sum(map(late,elapsed)), over_10=sum(t>10000 for t in elapsed),
                pre_us=round(fmean(elapsed)-fmean(draw),2), draw_us=round(fmean(draw),2),
                waited=sum(f['waited'] for f in frames),
                linked_waits=sum(f['waited'] and f['target'] is not None for f in frames),
                unlinked=sum(f['target'] is None for f in frames),
                late_without_wait=sum(not f['waited'] and late(f['elapsed']) for f in frames),
                gaps_us=round(fmean(f['span']-f['total'] for f in frames),2),
                mean_calls_us={k:round(fmean(time(k)),2) for k in sorted(set(KINDS)-{''})},
                total_us=round(fmean(totals),2), other_draw_us=round(fmean(draw)-fmean(totals),2),
                free_wait=residual(time('wait')), free_all_calls=residual(totals))


def group_passes(meta, matched, hz):
    layout = meta['turn_passes']
    names = layout['names']
    cpu = layout['cpu_us']
    gpu = layout['gpu_ns']
    if (layout['changes'] or not 1 < len(names) == len(cpu) == len(gpu) <= 256
            or min(cpu+gpu) < 0 or sum(cpu) != sum(f['inside'] for f in matched)
            or sum(gpu) != sum(f['gpu_ns'] for f in matched)):
        raise ValueError('Marker layout or elapsed times changed')
    totals = defaultdict(Counter)
    n = len(matched)
    for f in matched:
        for p in f['passes']:
            if not 1 <= p.marker <= len(names):
                raise ValueError('Pass lacks preceding query')
            c = totals[p.marker-1]
            c['count'] += 1
            c['record_us'] += (p.end-p.begin)*1e6/hz
            c.update({k:getattr(p,k) for k in Pass._fields[5:]})
    rows = []
    for i, name in enumerate(names):
        c = totals[i]
        rows.append(dict(slot=i, after=name, before=names[i+1] if i+1<len(names) else None,
                         cpu_us=round(cpu[i]/n,3), gpu_us=round(gpu[i]/1000/n,3),
                         **{k:round(value/n,3) for k,value in c.items()}))
    return rows


def compare_lists(matched, names):
    """Equal counts signal shared work, never proof of identical objects."""
    slots = []
    for label in ('Render Depth Pre-Pass','Render Opaque Pass'):
        if names.count(label) != 1:
            raise ValueError('Missing or ambiguous pass name')
        slots.append(names.index(label)+1)
    keys = ('direct','instanced','instances','vertex','index','descriptor','pipeline')
    matches = dict.fromkeys(keys, 0)
    for f in matched:
        pair = [[p for p in f['passes'] if p.marker == slot] for slot in slots]
        if any(len(part) != 1 or part[0].indirect for part in pair):
            raise ValueError('Expected one direct pass per marker')
        for key in keys:
            matches[key] += int(getattr(pair[0][0],key) == getattr(pair[1][0],key))
    return matches


def inspect(folder):
    receipt = json.loads((folder/'run.json').read_bytes())
    meta, rows = read_run(folder)
    report = analyze(meta,rows)
    if not (report['valid'] and meta.get('vulkan_draw') and meta['diagnostic']
            and meta['pacing'] == 'uncapped' and meta['presentation']['renderer'] == 'forward_plus'
            and receipt['result'].get('private_desktop') and receipt['result'].get('isolated_render')
            and receipt['vulkan_draw']['diagnostic']):
        raise ValueError('Expected validated private draw diagnostic')
    hz, calls, passes = trace(folder, receipt)
    if bool(passes) != receipt['vulkan_draw'].get('passes',False):
        raise ValueError('Pass observer mismatch')
    frames, groups, workers = join_calls(meta,rows,hz,calls)
    if workers:
        raise ValueError('Cannot rule out submission or fence reuse on another thread')
    validate_targets(frames,groups)
    if passes:
        join_passes(frames,groups,hz,passes)
    out = dict(stream=meta['sha256'], save=meta['save_sha256'], calls=len(calls),
               other_threads=workers, passes=len(passes), all_frames=summarize(frames))
    if meta.get('turn_sweeps'):
        cut = meta['phases'][7]['first']
        out.update(movement=summarize(frames[:cut]), turns=summarize(frames[cut:]))
        if 'turn_markers' in meta:
            matched = device_frames(meta,frames)
            out['markers'] = dict(matched=len(matched), missing=[f['elapsed'] for f in frames[cut+len(matched):]],
                cpu_inside_us=fmean(f['inside'] for f in matched), tail_us=fmean(f['tail'] for f in matched),
                gpu_us=fmean(f['gpu_ns'] for f in matched)/1000,
                gpu_over_10=sum(f['gpu_ns']>10000000 for f in matched),
                gpu_late=sum(f['gpu_ns']*61>1000000000 for f in matched))
            if passes:
                # The query readback occurs on reuse of the previous slot.
                for f in matched:
                    readers = [e for e in groups[f['frame']+1] if e.kind == 'results']
                    if len(readers) != 1 or readers[0].count != len(meta['turn_passes']['names']):
                        raise ValueError('Timestamp count does not match the previous submission')
                out['pass_means'] = group_passes(meta,matched,hz)
                out['equal_depth_opaque_counts'] = compare_lists(matched,meta['turn_passes']['names'])
    return out


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('folder',type=Path)
    parser.add_argument('--all-markers',action='store_true')
    args = parser.parse_args()
    result = inspect(args.folder)
    if 'pass_means' in result and not args.all_markers:
        result['largest_by_count'] = sorted(result.pop('pass_means'),key=lambda p:p.get('direct',0),reverse=True)[:6]
    print(json.dumps(result, indent=2, allow_nan=False))
