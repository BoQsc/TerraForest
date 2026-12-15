# SPDX-License-Identifier: 0BSD
"""Check page membership, actual setter counts and post-route binding replays."""
import re
from statistics import median

EXTRA = ('common common_shadow entered left failed_old failed_target failed_common reads '
         'base_writes shadow_writes bucket_off bucket_on bucket_kept hide_us release_us '
         'show_us bind_us forced_pre forced_post checked_pages checked_buckets recovered').split()
GROUP_COLUMNS = ('eligible_groups refused_groups held_groups cancelled_groups group_hides '
                 'group_shows cut_before cut_between cut_after rollback_sources').split()
GROUP_AUDITS = (8, 9, 10)
CUTS = ('cut_before', 'cut_between', 'cut_after')
AUDITS = (4, 6, 7, *GROUP_AUDITS)
ORDER = (0, 0, 0, 1, 1, 0, 1, 0, 0, 1, 0, 1, 1, 0)
METRICS = ('us', 'cycles', 'cpu_us')


def natural(n):
    return type(n) is int and n >= 0


def check_frame(r, mode, frame_index):
    """Use the accepted sets and the failed sets separately."""
    if mode not in AUDITS or not all(natural(r[k]) for k in EXTRA):
        raise ValueError('Missing binding audit or negative counter')
    common, incoming, leaving = r['common'], r['entered'], r['left']
    kept = common if mode != 4 else 0
    full = r['restored'] + r['applied']
    rejected = r['failed_old'] + r['failed_target'] - r['failed_common']
    if (r['restored'] != common + leaving + r['failed_old'] or
            r['applied'] != common + incoming or r['common_shadow'] > common or
            r['failed_common'] > min(r['failed_old'], r['failed_target']) or
            r['applied'] + r['failed_target'] > r['planned'] or
            r['checked_pages'] != common + incoming + leaving + rejected or
            r['checked_pages'] > r['pages'] or r['checked_buckets'] > r['buckets'] or
            r['bucket_kept'] > r['bucket_off'] or
            max(r['bucket_off'], r['bucket_on']) > r['checked_buckets'] or
            r['recovered'] > r['changed'] - r['deferred']):
        raise ValueError('Inconsistent complete or deferred membership')
    if (r['reads'] != full - kept or r['base_writes'] + r['shadow_writes'] != full - 2*kept or
            (mode == 4 and (r['shadow_writes'] < 2*r['common_shadow'] or
                            r['base_writes'] < 2*(common-r['common_shadow'])))):
        raise ValueError('Page setter counts disagree with membership')
    cut = r['forced_pre'] + r['forced_post']
    if ((cut and (mode != 7 or frame_index % 5)) or cut > min(1, r['deferred']) or
            r['forced_post'] > r['published'] or (not r['deferred'] and rejected) or
            (not r['changed'] and any(r[k] for k in EXTRA))):
        raise ValueError('Inconsistent fallback or unexpected interruption')
    if sum(r[k] for k in ('hide_us','release_us','show_us','bind_us')) > r['other_us']:
        raise ValueError('Page or bucket work outside the remaining update')


def fixed_costs(item):
    windows = item['windows']
    if len(windows) != len(ORDER):
        raise ValueError('Incomplete binding comparison')
    for w, expected in zip(windows, ORDER, strict=True):
        if (not natural(w['mode']) or w['mode'] != expected or type(w['delta']) is not int or
                not all(natural(w[k]) for k in (*METRICS,'peak')) or
                not min(w['us'], w['cycles'], w['peak'])):
            raise ValueError('Invalid or reordered binding window')
    trials = [[w for w in windows[2:] if w['mode'] == variant] for variant in (0, 1)]
    costs = {}
    for key in METRICS:
        totals = [sum(w[key] for w in group) for group in trials]
        delta = [a[key]-b[key] for a, b in zip(*trials, strict=True)]
        gap = abs(windows[0][key]-windows[1][key])
        costs[key] = dict(controls=[w[key] for w in windows[:2]], control_gap=gap,
                          totals=totals, median=[median(w[key] for w in group) for group in trials],
                          savings=delta, beyond_control=sum(n>gap for n in delta),
                          reduction_pct=round(100*sum(delta)/totals[0],2)
                          if key!='cpu_us' and totals[0] else None)
    changes = [w['delta'] for w in windows]
    return dict(costs=costs, peak=max(w['peak'] for w in windows),
                memory_change=[min(changes), max(changes)])


def coverage(item, rows):
    """Prove that a replay covers the frame totals between its two boundary events."""
    cursor = 0
    bounds = {k:[0,0] for k in ('visits','common','failed')}
    touched = []
    for r in rows:
        end = cursor+r['changed']
        overlap = min(item['end'],end)-max(item['first'],cursor)
        if overlap > 0:
            touched.append(r['frame'])
            for key, value in [('visits',r['restored']+r['applied']),('common',r['common']),
                               ('failed',r['deferred'])]:
                if key=='failed':
                    bounds[key][0] += max(0,value-(r['changed']-overlap))
                    bounds[key][1] += min(value,overlap)
                else:
                    if overlap==r['changed']:
                        bounds[key][0] += value
                    bounds[key][1] += value
        cursor = end
    if not touched or any(not lo<=item[key]<=hi for key,(lo,hi) in bounds.items()):
        raise ValueError('Replay does not cover the claimed sequence of live updates')
    return dict(first_frame=touched[0],last_frame=touched[-1],changed_frames=len(touched))


def verify_ranges(v, rows):
    """The replay covers either all events or disjoint ordered end ranges."""
    total = sum(r['restored']+r['applied'] for r in rows)
    events = sum(r['changed'] for r in rows)
    ranges = v['passages']
    if (not re.fullmatch('[a-f0-9]{1,16}', v['transition_tag']) or
            not all(natural(v[k]) for k in ('event_count','id_count','staging_bytes')) or
            not 0 < total == v['id_count'] <= 524288 or not 0 < events == v['event_count'] <= 32768 or
            not total*8 <= v['staging_bytes'] <= 6*2**20 or
            len(ranges) != (1 if total <= 16384 else 2) or
            ranges[0]['first'] != 0 or ranges[-1]['end'] != events):
        raise ValueError('Missing, truncated or unbounded transition data')
    end = 0
    verified = []
    for item in ranges:
        visits, common = item['visits'], item['common']
        if (not all(natural(item[k]) for k in ('first','end','visits','common','failed','sources')) or
                not end <= item['first'] < item['end'] <= events or
                not 0 < visits <= (16384 if total <= 16384 else 8192) or
                2*common > visits or len(item['work']) != 2 or
                not 0 < item['sources'] <= item['end']-item['first'] or
                item['failed'] > item['end']-item['first']):
            raise ValueError('Invalid transition range')
        end = item['end']
        for variant, cost in enumerate(item['work']):
            if (not all(natural(cost[k]) for k in ('reads','base_writes','shadow_writes')) or
                    cost['reads'] != visits-variant*common or
                    cost['base_writes']+cost['shadow_writes'] != visits-2*variant*common):
                raise ValueError('Unverified transition workload')
        verified.append({**{k:z for k,z in item.items() if k != 'windows'},**fixed_costs(item),
                         **coverage(item, rows)})
    counts = [(total, 'visits'), (sum(r['common'] for r in rows), 'common'),
              (sum(r['deferred'] for r in rows), 'failed')]
    for expected, key in counts:
        measured = sum(r[key] for r in ranges)
        if measured > expected or (len(ranges)==1 and measured != expected):
            raise ValueError('Replay contradicts live transitions')
    return dict(input=v['transition_tag'], events=events, ids=total,
                staging_bytes=v['staging_bytes'], ranges=verified)


def reactivation(rows):
    """Keep ambiguous sources on mixed frames out of the lower bound."""
    assured = [r for r in rows if not r['deferred'] and r['bucket_kept']]
    low = sum(r['bucket_kept'] for r in assured)
    high = sum(min(r['bucket_kept'],r['bucket_on']) for r in rows)
    if any(r['bucket_kept']>r['bucket_on'] for r in assured):
        raise ValueError('An unchanged active group disappeared on complete publication')
    return dict(confirmed_frames=len(assured), lower=low, upper=high)


def remaining_update(rows):
    """Sensitivity only. Keep the actual decisions, subsequent work and deadlines fixed."""
    page = ('release_us','bind_us')
    group = ('hide_us','show_us')
    def remove(parts):
        spans = [r['total_us']-sum(r[k] for k in parts) for r in rows]
        worst = max(range(len(rows)), key=spans.__getitem__)
        return dict(over_1ms=sum(t>1000 for t in spans),over_1500us=sum(t>1500 for t in spans),
                    p99_us=sorted(spans)[(99*len(rows)-1)//100],worst_us=spans[worst],
                    worst_frame=rows[worst]['frame'])
    return dict(measured=remove(()), free_pages=remove(page), free_groups=remove(group),
                free_both=remove(page+group))


def check_group_frame(r, mode, frame_index):
    """Distinguish logical transitions, actual setters and groups restored on failure."""
    if mode not in GROUP_AUDITS or not all(natural(r[k]) for k in GROUP_COLUMNS):
        raise ValueError('Missing group decision counters')
    held, cancelled = r['held_groups'], r['cancelled_groups']
    kept = held if mode != 8 else 0
    cuts = [r[k] for k in CUTS]
    if (r['eligible_groups'] + r['refused_groups'] != r['bucket_kept']
            or held + cancelled != r['eligible_groups'] or held > r['bucket_on']
            or r['group_hides'] + kept != r['bucket_off'] or r['group_shows'] + kept != r['bucket_on']
            or bool(cancelled) != bool(r['rollback_sources'])
            or r['rollback_sources'] > min(cancelled, r['deferred'])
            or sum(cuts) > min(1, r['rollback_sources']) or (sum(cuts) and (mode != 10 or frame_index % 5))
            or cuts[1] + 2*cuts[2] > r['published']
            or (not r['changed'] and any(r[k] for k in GROUP_COLUMNS))):
        raise ValueError('Inconsistent group retention or incomplete fallback')


def visibility_replay(proof, rows):
    """Keep retired-node exclusions visible. Costs belong only to replayed transitions."""
    n = sum(r['changed'] for r in rows)
    edges = sum(r['bucket_off'] + r['bucket_on'] for r in rows)
    if (not all(natural(proof[k]) for k in ('changes', 'edges', 'bytes'))
            or proof['changes'] != n or not 1 <= n <= 32768 or proof['edges'] != edges or not 1 <= edges <= 524288
            or proof['bytes'] != 524288*16 + 32768*24 or len(proof['ranges']) != (1 if edges <= 8192 else 2)):
        raise ValueError('Lost or unbounded visibility capture')
    positions = []
    offset = 0
    for r in rows:
        positions.append((offset, offset+r['changed'], r))
        offset += r['changed']
    result = []
    end = inspected = 0
    compared = {'off': 'bucket_off', 'on': 'bucket_on', 'saved': 'held_groups', 'fallback': 'deferred'}
    for d in proof['ranges']:
        fields = 'first end total excluded lost_sources fallback nodes off on saved'.split()
        if not all(natural(d[k]) for k in fields):
            raise ValueError('Negative visibility count')
        a, b = d['first'], d['end']
        operations = d['off'] + d['on']
        eligible = b-a-d['excluded']
        if (not end <= a < b <= n or (not end and a) or not 1 <= operations <= d['total'] <= 8192
                or not 0 <= d['lost_sources'] <= d['excluded'] or bool(d['lost_sources']) != bool(d['excluded'])
                or (not d['excluded'] and operations != d['total']) or not 0 < eligible <= b-a
                or d['fallback'] > eligible or not 1 <= d['nodes'] <= operations
                or (d['saved'] and d['fallback'] == eligible)
                or d['saved'] > min(d['off'], d['on']) or not re.fullmatch('[a-f0-9]{1,16}', d['tag'])
                or d['work'] != [operations, operations-2*d['saved']] or not all(map(natural, d['work']))):
            raise ValueError('Unverified visibility sequence or operation counts')
        sample = [r for left, right, r in positions if right > a and left < b and right > left]
        full = [r for left, right, r in positions if left >= a and right <= b]
        def count(items):
            return sum(r['bucket_off']+r['bucket_on'] for r in items)
        if not count(full) <= d['total'] <= count(sample):
            raise ValueError('Visibility sample does not fit its frame boundaries')
        for field, column in compared.items():
            if (d[field] > sum(r[column] for r in sample)
                    or (not d['excluded'] and d[field] < sum(r[column] for r in full))):
                raise ValueError('Visibility counts disagree with surrounding updates')
        end = b
        inspected += d['total']
        result.append(dict(**{k:d[k] for k in fields+['tag','work']}, first_frame=sample[0]['frame'],
                           last_frame=sample[-1]['frame'], **fixed_costs(d)))
    if (end != n or inspected > edges or (edges <= 8192 and inspected != edges)
            or any(sum(d[k] for d in result) > sum(r[col] for r in rows) for k, col in compared.items())):
        raise ValueError('Missing initial or final updates')
    return dict(changes=n, edges=edges, bytes=proof['bytes'], ranges=result)


def group_totals(rows):
    totals = {k:sum(r[k] for r in rows) for k in GROUP_COLUMNS}
    logical = sum(r['bucket_off']+r['bucket_on'] for r in rows)
    actual = totals['group_hides']+totals['group_shows']
    return dict(**totals, logical=logical, actual=actual, avoided=logical-actual,
                reduced_pct=round(100*(logical-actual)/logical, 2) if logical else None)


def binding_report(v, frames, sections):
    rows = [f['plan'] for f in frames]
    mode = v['mode']
    if (not natural(v['checked']) or v['checked'] != len(rows) or not rows or rows[-1]['revision'] or
            not natural(v['pending_sources']) or v['pending_sources'] > rows[-1]['sources']):
        raise ValueError('Incomplete audit or changed page roster')
    cuts = 0
    possible_pending = 0
    for i, row in enumerate(rows):
        check_frame(row, mode, i)
        if mode in GROUP_AUDITS:
            check_group_frame(row, mode, i)
            for name in CUTS:
                if row[name]:
                    if name != CUTS[cuts % 3]:
                        raise ValueError('Interrupted group updates out of sequence')
                    cuts += 1
        if row['recovered'] > possible_pending:
            raise ValueError('Recovery without an earlier deferred source')
        possible_pending = min(row['sources'], possible_pending - row['recovered']
                               + min(row['deferred'], row['failed_target']))
        if row['forced_pre'] or row['forced_post']:
            if row['forced_post'] != cuts % 2:
                raise ValueError('Interruptions must alternate before and after upload')
            cuts += 1
    if v['pending_sources'] > possible_pending:
        raise ValueError('Too many pending sources')
    if mode == 7 and (cuts < 2 or not sum(r['recovered'] for r in rows)):
        raise ValueError('Missing interruption or recovery coverage')
    if mode == 10 and (cuts < 3 or not sum(r['recovered'] for r in rows)):
        raise ValueError('Need all three interruption positions and recovery')

    def describe(sample):
        if not sample:
            return None
        sums = {k:sum(r[k] for r in sample) for k in [*EXTRA,'changed','restored','applied','deferred']}
        sums['writes'] = sums['base_writes']+sums['shadow_writes']
        if mode in GROUP_AUDITS:
            sums['visibility'] = group_totals(sample)
        full = sums['restored']+sums['applied']
        sums['avoidable_pct'] = round(200*sums['common']/full,2) if full else None
        page = sums['release_us']+sums['bind_us']
        group = sums['hide_us']+sums['show_us']
        return dict(frames=len(sample), totals=sums, page_mean_us=round(page/len(sample),2),
                    group_mean_us=round(group/len(sample),2),
                    rest_mean_us=round((sum(r['other_us'] for r in sample)-page-group)/len(sample),2))

    report = dict(pending=v['pending_sources'], all=describe(rows),
                  reactivation=reactivation(rows), remaining_update=remaining_update(rows),
                  changed=describe([r for r in rows if r['changed']]),
                  deferred=describe([r for r in rows if r['deferred']]))
    for section in ('movement','return','turns'):
        report[section] = describe([f['plan'] for f in frames if sections[f['phase']] == section])
    if mode == 4:
        report['replay'] = verify_ranges(v, rows)
    if mode == 8:
        report['visibility_replay'] = visibility_replay(v['visibility'], rows)
    return report
