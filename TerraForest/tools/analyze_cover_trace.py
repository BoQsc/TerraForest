# SPDX-License-Identifier: 0BSD
"""Check nine independent cover owners against complete walking intervals."""
import argparse
import base64
import hashlib
import json
from pathlib import Path
from statistics import fmean, median
import struct
import zlib

from analyze_frame_budget import late, split, us
from analyze_walking_performance import analyze, read_run, slowest_60


FIELDS = ('processed duplicates selected motion prior_dirty radius stable awaiting limit_mask uploaded '
          'removed scanned rebuilt detail_changed shadow_changed resident groups in_range candidates blocked '
          'evicted uploads bytes pending rebuild_pages scan_pages mesh_writes shadow_writes process_us '
          'select_us upload_us cleanup_us retired held_pages reused prepared frame receive_us staging_us '
          'attach_us cover_publish_us dispatch_us').split()
MASKS = FIELDS[:15] + ['reused']
TERRAIN_STAGES = ('receive_us', 'staging_us', 'dispatch_us')
OBSERVED_STAGES = ('process_us', *TERRAIN_STAGES)
FULL = (1 << 9) - 1
ROW = struct.Struct('<' + 'i' * len(FIELDS))


def unpack(trace, count):
    if (trace.get('columns') != FIELDS or type(trace.get('count')) is not int or trace['count'] != count
            or not 1 <= count <= 8192 or type(trace.get('reuse')) is not bool):
        raise ValueError('Missing or incompatible cover trace')
    encoded = trace['i32le_zlib']
    if not isinstance(encoded, str) or len(encoded) > 512*1024:
        raise ValueError('Invalid cover trace length')
    decoder = zlib.decompressobj()
    raw = decoder.decompress(base64.b64decode(encoded, validate=True), count * ROW.size + 1)
    if (len(raw) != count * ROW.size or not decoder.eof or decoder.unused_data or decoder.unconsumed_tail
            or hashlib.sha256(raw).hexdigest() != trace['sha256']):
        raise ValueError('Cover record size or checksum mismatch')
    return [dict(zip(FIELDS, row)) for row in ROW.iter_unpack(raw)]


def validate(c, f, reuse):
    if (c['frame'] != f['frame'] or c['processed'] != FULL or c['duplicates']
            or any(v < 0 for v in c.values()) or any(c[k] > FULL for k in MASKS)):
        raise ValueError('Mismatched frame or missing, duplicate or invalid owner')
    selected = c['selected']
    if (any(c[k] & ~selected for k in ('motion', 'stable', 'awaiting', 'limit_mask', 'reused', 'shadow_changed'))
            or c['stable'] & c['awaiting'] or c['scanned'] & c['rebuilt']
            or c['detail_changed'] & ~(c['scanned'] | c['rebuilt']) or (c['reused'] and not reuse)):
        raise ValueError('Inconsistent cover decision masks')
    for mask, writes in [('uploaded', 'uploads'), ('removed', 'evicted'), ('detail_changed', 'mesh_writes'),
                         ('shadow_changed', 'shadow_writes'), ('limit_mask', 'blocked')]:
        if c[mask].bit_count() > c[writes] or bool(c[mask]) != bool(c[writes]):
            raise ValueError('Inconsistent ' + writes)
    if (c['bytes'] % 64 or c['bytes'] < 64*c['uploads'] or (not c['uploads'] and c['bytes'])
            or c['blocked'] > c['candidates'] or c['held_pages'] > c['blocked']
            or c['in_range'] > c['groups'] or c['mesh_writes'] > c['scan_pages'] + c['rebuild_pages']):
        raise ValueError('Inconsistent cover quantities')
    if (sum(c[k] for k in OBSERVED_STAGES) > f['segments']['process_callbacks'] or
            c['select_us'] + c['upload_us'] + c['cleanup_us'] > c['process_us']):
        raise ValueError('Native or terrain times do not fit within process callbacks')


def reconcile(meta, rows):
    gate = analyze(meta, rows)
    if not gate['valid']:
        raise ValueError('Invalid route: ' + ', '.join(gate['errors']))
    if not (meta['diagnostic'] and meta['sprint_jump'] and meta['pacing'] == 'uncapped'
            and meta['presentation']['renderer'] == 'forward_plus' and meta['presentation']['isolated_desktop']):
        raise ValueError('Expected an isolated uncapped diagnostic sprint in Forward+')
    trace = meta['cover_trace']
    records = unpack(trace, len(rows))
    indices = {k: i for i, k in enumerate(meta['columns'])}
    frames = [split(row, indices, True) for row in rows]
    if sum(f['steps'] for f in frames) != meta['physics_frames']:
        raise ValueError('Missing physics steps')
    for c, f in zip(records, frames):
        validate(c, f, trace['reuse'])
        c.update(elapsed=f['elapsed'], draw_us=f['segments']['draw'], steps=f['steps'],
                 callbacks_us=f['segments']['process_callbacks'])
    by_id = {c['frame']: c for c in records}
    details = meta['worst_frame_details']
    if len(set(d['frame'] for d in details)) != min(24, len(frames)) or len(details) != min(24, len(frames)):
        raise ValueError('Incomplete longest-frame evidence')
    if sorted(us(d['frame_ms']) for d in details) != sorted(f['elapsed'] for f in frames)[-24:]:
        raise ValueError('Longest-frame evidence disagrees with route')
    for d in details:
        c = by_id.get(d['frame'])
        batches = d['cover_batches']
        if c is None or c['elapsed'] != us(d['frame_ms']) or len(batches) != 9:
            raise ValueError('Mismatched longest frame or cover set')
        for k in ('process_us', 'select_us', 'upload_us', 'cleanup_us'):
            if c[k] != sum(b['selection_us' if k == 'select_us' else k] for b in batches):
                raise ValueError('Native timing differs from retained batch snapshots')
    if sum(late(c['elapsed']) for c in records) != gate['over_61fps_budget']:
        raise ValueError('Deadline count disagrees with route')
    if 'cover_order' in meta:
        order = meta['cover_order']
        fits, fallback = order.get('fit'), order.get('fallback')
        if (type(order.get('mode')) is not int or order['mode'] not in (1, 2)
                or type(fits) is not int or type(fallback) is not int or fits <= 0 or fallback < 0
                or order.get('diverged') is not False
                or fits + fallback != sum(t['selected'].bit_count() for t in records)
                or fallback != sum(t['limit_mask'].bit_count() for t in records)):
            raise ValueError('Ordered admissions disagree with native selection or budget counts')
    return records, slowest_60(rows, indices)


def summarize(rows):
    if not rows:
        return None
    stages = ('elapsed','process_us','select_us','upload_us','cleanup_us','callbacks_us','draw_us')
    return dict(frames=len(rows), misses=sum(late(t['elapsed']) for t in rows),
                over_design=sum(t['elapsed'] > 10000 for t in rows),
                free_callbacks_misses=sum(late(t['elapsed']-t['process_us']) for t in rows),
                free_callbacks_over_design=sum(t['elapsed']-t['process_us'] > 10000 for t in rows),
                mean_us={k: fmean(t[k] for t in rows) for k in stages})


def free_window(rows, keys):
    """Re-select the worst continuous window after subtracting these callbacks once."""
    if len(rows) < 60:
        return None
    costs = [t['elapsed'] - sum(t[k] for k in keys) for t in rows]
    total = worst = sum(costs[:60])
    start = 0
    for i in range(60, len(rows)):
        total += costs[i] - costs[i-60]
        if total > worst:
            worst = total
            start = i - 59
    if worst <= 0:
        raise ValueError('No elapsed time outside selected stages')
    return dict(first=rows[start]['frame'], last=rows[start+59]['frame'], fps=60_000_000/worst,
                mean_fps=1_000_000/fmean(costs), misses=sum(map(late, costs)),
                over_design=sum(t > 10000 for t in costs))


def overlap(rows):
    # Keep nested samples (collision attachment, cover publication) separate.
    # The terrain owner dispatches replies, stages and schedules in sequence.
    groups = [[] for _ in range(len(OBSERVED_STAGES)+1)]
    for row in rows:
        groups[sum(row[k] >= 1000 for k in OBSERVED_STAGES)].append(row)
    return [dict(frames=len(g), late=sum(late(t['elapsed']) for t in g)) for g in groups]


def schedule_cost(rows, details):
    """Whole-route scheduling and its nested timings on the retained slow frames."""
    events = sorted(t['dispatch_us'] for t in rows if t['dispatch_us'])
    hot = [t for t in rows if t['steps']==1 and t['elapsed']-t['draw_us']>10000]
    nested = {'LOD requests':0, 'LOD coverage':0, 'LOD eviction':0}
    schedule = {r['frame']:r['dispatch_us'] for r in rows}
    total = calls = 0
    for frame in details:
        stages = frame['stages_ms']
        outer = us(stages.get('LOD schedule/cut/evict',0))
        parts = {k:us(stages.get(k,0)) for k in nested}
        if outer!=schedule[frame['frame']] or sum(parts.values())>outer:
            raise ValueError('Nested terrain timers disagree with scheduling')
        total += outer
        calls += int(outer>0)
        for key,value in parts.items():
            nested[key] += value
    return dict(frames=len(rows),scheduled=len(events),total_us=sum(events),
                median_us=median(events) if events else None,
                p95_us=events[(len(events)*95-1)//100] if events else None,
                maximum_us=max(events,default=None),at_least_1ms=sum(e>=1000 for e in events),
                single_over_10_before_draw=len(hot),scheduled_on_single_over_10=sum(t['dispatch_us']>0 for t in hot),
                slow_frames=dict(count=len(details),scheduled=calls,total_us=total,parts_us=nested))


def metrics(rows):
    def count(k):
        return sum(t[k].bit_count() for t in rows)
    def writes(t):
        return bool(t['uploads'] or t['evicted'] or t['mesh_writes'] or t['shadow_writes'])
    selected = {k: count(k) for k in ('selected','motion','stable','awaiting','limit_mask','reused')}
    selected.update({k: sum((t[k] & t['selected']).bit_count() for t in rows)
                     for k in ('uploaded','removed','scanned','rebuilt','detail_changed','shadow_changed')})
    selected['without_output_change'] = sum((t['selected'] & ~(t['uploaded'] | t['removed'] |
                                            t['detail_changed'] | t['shadow_changed'])).bit_count() for t in rows)
    selected['reused_then_rebuilt'] = sum((t['reused'] & t['rebuilt']).bit_count() for t in rows)
    totals = {k: sum(t[k] for t in rows) for k in
              ('groups','in_range','candidates','blocked','held_pages','evicted','uploads','bytes',
               'rebuild_pages','scan_pages','mesh_writes','shadow_writes')}
    return dict(all=summarize(rows), simultaneous=summarize([t for t in rows if t['selected'].bit_count() >= 7]),
                stages_at_least_1ms=overlap(rows),
                free_stage_replay={name: free_window(rows, keys) for name, keys in (
                    ('cover', ('process_us',)), ('terrain', TERRAIN_STAGES),
                    ('cover_and_terrain', OBSERVED_STAGES), ('process_callbacks', ('callbacks_us',)))},
                partial=summarize([t for t in rows if 0 < t['selected'].bit_count() < 7]),
                no_selection=summarize([t for t in rows if not t['selected']]),
                changed=summarize([t for t in rows if writes(t)]),
                unchanged=summarize([t for t in rows if not writes(t)]),
                per_selection=selected, totals=totals, peak_pending=max(t['pending'] for t in rows),
                end_pending=rows[-1]['pending'], end_retired=rows[-1]['retired'])


def report(folder):
    meta, rows = read_run(folder)
    checked, window = reconcile(meta, rows)
    return dict(capture=folder.name, reuse=meta['cover_trace']['reuse'], save=meta['save_sha256'],
                mean_fps=1_000_000/fmean(t['elapsed'] for t in checked),
                order=meta.get('cover_order'),schedule=schedule_cost(checked,meta['worst_frame_details']),
                slowest_60_fps=window['fps'], **metrics(checked),
                scope='Native cover events on diagnostic frames. Changes do not establish device consumption or causation.')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('capture', type=Path)
    print(json.dumps(report(parser.parse_args().capture), indent=2))
