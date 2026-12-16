# SPDX-License-Identifier: 0BSD
"""Reconcile the bounded M2 job ownership investigation. Reads retained data only."""
import argparse
from bisect import bisect_right
from collections import Counter, defaultdict
import hashlib
import json
import re
import struct
import sys

import analyze_fixed_simulation as fixed
import analyze_server_bounds as bounds
import analyze_simulation_design as design
import analyze_simulation_timeline as previous
import engine_job_records as rec

CHECKS = bounds.CHECKS
DOCUMENT = fixed.ROOT / 'docs/RUNTIME_ENGINE_JOB_CLOCK.md'
LIMIT = design.LIMIT
require, table, us = fixed.require, fixed.table, design.us
dist = previous.dist
RELEASE = 'ed1daf0bf001b61586d9930840f2f1394092c079'
ARCHIVE = 'a18ce0ccec3ecc40b0dd6c4f5132ca934e9fb7c2979717940ff32aee1eb35481'
PIN = '350931be3e273a9b6da05c6781c46ac7a5711dc96cf3bb7dbccbc105ecd6d2c7'
BUILD_RECORD = '0bcfa919f7749507748c867c7e92463b9d1125b019b5358e868c06d953569e6d'
CAPTURES = {
    'C': ('20261216T105903128301Z',
          '5b93aff575c743e57a7e6aa3fe0f805aa735a87322e86cdc433a288c72e3db04',
          '5565d2313fa8194154434735b4f6a3b1371478b2b2961d3b4261a1669d218d58'),
}
SCENE = 'late deferred timers transforms dispose callbacks navigation nav_flush'.split()
WINDOW = ('before_3d step_3d end_sync_2d step_2d flush iteration physics_read transition '
          'process_read entry process signal').split()


def sha(data):
    return hashlib.sha256(data).hexdigest()


def verify_inputs(pin):
    name, receipt_sha, _ = previous.CAPTURES['A']
    raw = (CHECKS / name / 'run.json').read_bytes()
    require(sha(raw) == receipt_sha, 'Unverified Steam reference')
    before = json.loads(raw)['fixed_inputs']
    before.pop('timeline')
    after = pin.copy()
    obs = after.pop('observation')
    build = obs['build']
    engine = after.pop('engine')
    require(before.pop('engine') == obs['reference'] == fixed.ENGINE and before == after
            and obs['source'] == RELEASE and engine == build['engine'] == fixed.OBSERVATION_ENGINE
            and obs['marker']['archive'] == ARCHIVE and len(obs['marker']['source']) == 11
            and obs['marker']['source']['thirdparty/xatlas/xatlas.cpp'] ==
            'c8d42c60b099a93363418627c6dc753098d6be12192e65eb136ad243c037a05b'
            and sha(json.dumps(obs['marker'], indent=2).replace('\n', '\r\n').encode()) == build['marker']
            and obs['raw_limit'] == rec.LIMIT and obs['temporary_allowance'] == 4 * 2**30
            and build['admission']['planned_scratch_bytes'] == obs['temporary_allowance'],
            'Changed game, meter, fixture or observation build')


def verify_build(control):
    """The executable is transient. Verify the retained build and admission records in place."""
    path = fixed.ROOT / 'reports/retained_artifacts' / 'm2-engine-ownership-20261216.archive.json'
    require(rec.digest(path) == BUILD_RECORD, 'Changed build receipt archive')
    manifest = rec.load_manifest(path)
    store = rec.Store(path.parent / 'chunks')
    notes = {}
    for item in manifest['files']:
        require(0 < item['bytes'] < 2**20, 'Invalid build receipt length')
        data = b''.join(store.get(key) for key in item['chunks'])
        require(sha(data) == item['sha256'] and len(data) == item['bytes'], 'Damaged build record')
        notes[item['path']] = data
    receipt = json.loads((CHECKS / control['id'] / 'run.json').read_bytes())
    obs = receipt['fixed_inputs']['observation']
    build = obs['build']
    owner = json.loads(notes['m2_owner.json'])
    calibration = json.loads(notes['calibration.json'])
    require(manifest['provenance'] == dict(kind='m2-private-build-records', controller=PIN,
                                          engine=build['engine'], owner=build['owner'])
            and json.loads(notes['built.json']) == build and sha(notes['m2_owner.json']) == build['owner']
            and sha(notes['markers.json']) == build['marker'] and owner['admission'] == build['admission']
            and owner['sources'] == build['sources'] == obs['marker']['tools']
            and owner['budget'] == obs['temporary_allowance'] and build['release'] == RELEASE
            and not calibration['passed'] and calibration['identity'] == PIN
            and calibration['known'] == [True, True, True] and calibration['pulse_pass'] == [True, False, False]
            and calibration['reason'] == 'Failed ownership or scheduler calibration'
            and calibration['verifier'] == sha(notes['gate-reader.0bsd.txt'])
            and calibration['decoder'] == sha(notes['gate-decoder.0bsd.txt'])
            and calibration['calibration'] == CAPTURES['C'][1] and calibration['id'] == control['id']
            and calibration['pulses'] == list(control['trace'].pulses), 'Wrong build or calibration')
    require(calibration['states'] == [dict(v['states'], reasons={str(k): n for k, n in v['states']['reasons'].items()})
                                       for v in injected(control, historical=True)], 'Changed gate evidence')
    for record in build['controller']:
        raw = notes[record['name']]
        item = json.loads(raw)
        require(sha(raw) == record['run'] and item['rc'] == record['rc']
                and item['inventory'] == build['owner'] and item['log_sha256'] == record['log']
                and item['cmd'][4:] == build['arguments']
                and max(row[1] for row in item['samples']) == record['peak'] <= owner['budget'],
                'Changed build command or missing quota sample')
    require(build['controller'][-1]['rc'] == 0 and build['finished'] < control['life'][0],
            'Incomplete or concurrent compile')


def feasible(row, f, origin, offset):
    """Integer microseconds. Require a *single* OS origin and a joint E, P, B solution."""
    def value(stamp):
        return (origin + stamp - offset) // 10
    t = row['clock']
    if not (value(f.PhysicsScript) <= t['a'] <= value(f.PhysicsSignal)
            and value(f.ProcessScript) <= t['c'] <= value(f.ProcessSignal)
            and value(f.ProcessSignalDone) <= t['z']):
        return False
    low = max(row['end_min'], value(f.EndLo), value(f.PhysLo) + row['physics'])
    high = min(row['end_max'], value(f.EndHi), value(f.PhysHi) + row['physics'])
    begin = max(t['z'] - row['process'], value(f.ProcLo))
    last = min(t['c'], value(f.ProcHi))
    return begin <= last and max(low, begin - row['gap']) <= min(high, last)


def duration(first, last):
    require(first <= last, 'Reversed interval')
    return last - first


def union(intervals):
    """Elapsed wall once. Even exact nested timers are never separate costs."""
    end = total = 0
    for a, b in sorted(intervals):
        require(0 <= a <= b, 'Invalid interval')
        total += max(0, b - max(a, end))
        end = max(end, b)
    return total


def align(row, trace):
    f = trace.frames[row['tick']]
    require(all(f[2:]), 'Missing phase on a measured step')
    mk = [(a - trace.origin, b - trace.origin) for a, b in row['markers']]
    require(row['markers'][10:] == (row['server_stamps'][:2], row['server_stamps'][2:]),
            'Different closing window')
    for start, stop, i, j in [
        (f.PhysicsSignal, f.LateNodes, 0, 3), (f.LateNodes, f.Deferred, 4, 4),
        (f.Deferred, f.Timers, 5, 5), (f.Timers, f.Transforms, 6, 6),
        (f.Transforms, f.DeleteStart, 7, 7), (f.DeleteStart, f.DeleteEnd, 8, 9),
        (f.NavFlush, f.EndSync3, 10, 10), (f.ProcessSignal, f.ProcessSignalDone, 11, 11)
    ]:
        require(start <= mk[i][0] <= mk[j][1] <= stop, 'Project marker outside engine callback')
    a, b, q, z = [mk[i][0] for i in (0, 4, 10, 11)]
    require(max(f.EndLo, q + row['before_min']) <= min(f.EndHi, q + row['before_max']),
            'Physics completion contradicts earlier clock bounds')
    costs = dict(full=z-a, project=b-a, scene=q-b, window=z-q, prefix=a-f.PhysLo,
                 wider=z-f.PhysLo, physics=f.EndLo-f.PhysHi, after=f.ProcLo-f.EndHi)
    for keys, ends in (
        (SCENE, [b, f.Deferred, f.Timers, f.Transforms, f.DeleteStart, f.DeleteEnd, f.SceneOut,
                 f.NavFlush, q]),
        (WINDOW, [q, f.Step3, f.Return3, f.Step2, f.Return2, f.Iteration, f.EndLo, f.EndHi,
                  f.ProcLo, f.ProcHi, f.ProcessScript, f.ProcessSignal, z])
    ):
        costs.update(zip(keys, (duration(x, y) for x, y in zip(ends, ends[1:])), strict=True))
    step = design.fixture_step(row['block'], row['index'], row)
    require((costs['full'], costs['project'], costs['scene'] + costs['window']) ==
            (step.whole, step.project, step.tail) and sum(costs[k] for k in SCENE) == q-b
            and sum(costs[k] for k in WINDOW) == z-q == row['server_qpc'], 'Stage mismatch')
    main = trace.reads(f.tick)
    reads = rec.inside(main, mk[10][1], z)
    require(not reads or reads[-1].switches - reads[0].switches <= row['server_switches'],
            'Scheduler disagrees with main dispatch counter')
    row.update(f=f, mk=mk, cost=costs, sample_count=len(main), sampled=bool(f.armed))
    bounds.dispatch(row)


def validate_spans(row, trace):
    f, mk, cost = row['f'], row['mk'], row['cost']
    spans = trace.spans[f.tick]
    kinds = {key: [x for x in spans if x.type == key] for key in rec.TYPES}
    delete = kinds['DeleteItem']
    for i in (8, 9):
        require(sum(x.first <= mk[i][0] <= mk[i][1] <= x.last for x in delete) == 1,
                'Missing deletion sentinel')
    require(len({x.argument for x in delete}) == len(delete) and len(delete) >= 2,
            'Invalid deletion queue')
    for x in spans:
        if x.type == 'DeleteItem':
            require(f.DeleteStart <= x.first <= x.last <= f.DeleteEnd, 'Deletion outside queue')
        else:
            require(f.Step3 <= x.first <= x.last <= f.Return3, 'Server span outside 3D step')
    for kind, members in kinds.items():
        require(all(a.last <= b.first for a, b in zip(members, members[1:])), 'Overlapping ' + kind)
        cost[kind] = sum(x.last - x.first for x in members)
    for child, parent in [('PreSolve', 'Space'), ('Solve', 'Space'), ('PostSolve', 'Space'),
                          ('Barrier', 'Solve'), ('Acquire', 'Barrier')]:
        require(all(sum(p.first <= c.first and c.last <= p.last for p in kinds[parent]) == 1
                    for c in kinds[child]), 'Misnested ' + child)
    for group in (('Space', 'Reclaim'), ('PreSolve', 'Solve', 'PostSolve')):
        require(union((x.first, x.last) for x in spans if x.type in group) ==
                sum(cost[k] for k in group), 'Overlapping main stages')
    cost['other_3d'] = cost['step_3d'] - sum(cost[k] for k in ('PreSolve', 'Solve', 'PostSolve', 'Reclaim'))
    cost['outside_barrier'] = cost['Solve'] - cost['Barrier']
    cost['delete_max'] = max(x.last - x.first for x in delete)
    row['parts'] = kinds


def overlap(spans, intervals):
    """Intersection of disjoint ordered main-thread spans with a union on other lanes."""
    outer = [(s.first, s.last) for s in spans]
    pos = 0
    intervals = sorted(intervals)
    result = []
    for a, b in outer:
        while pos < len(intervals) and intervals[pos][1] <= a:
            pos += 1
        for i in range(pos, len(intervals)):
            left, right = intervals[i]
            if left >= b:
                break
            if right > a:
                result.append((max(left, a), min(right, b)))
    return union(result)


def summarize_jobs(row, trace):
    f, parts, cost = row['f'], row['parts'], row['cost']
    tick = f.tick
    jobs = trace.jobs(tick)
    joining = trace.joining(tick)
    main = [j for j in jobs if not j.winner]
    workers = [j for j in jobs if j.winner]
    queued = [j for j in jobs if j.task]
    require(all(any(s.first <= j.Born <= j.Claim <= j.BodyDone <= s.last
                    for s in parts['Solve']) for j in jobs), 'Job body outside Jolt update')
    require(all(any(s.first <= j.MainTry <= j.MainReturn <= s.last
                    for s in parts['Barrier']) for j in jobs if j.MainTry), 'Wrong barrier caller')
    require(all(not j.joiner and any(s.first <= j.JoinBegin <= j.JoinEnd <= s.last
                                     for s in parts['Reclaim']) for j in joining),
            'Unaccounted job reclamation')
    acquire = parts['Acquire']
    early = [j for j in joining if j.QuickReturn]
    waits = [j for j in joining if j.WaitBegin]
    body = [(j.Claim, j.BodyDone) for j in main]
    take = [(s.first, s.last) for s in acquire]
    join = [(j.JoinBegin, j.JoinEnd) for j in joining]
    semaphore = [(j.WaitBegin, j.WaitEnd) for j in waits]
    cost['main_body'] = union(body)
    cost['assist'] = union((j.MainTry, j.MainReturn) for j in jobs if j.MainTry)
    cost['barrier_other'] = cost['Barrier'] - cost['assist'] - cost['Acquire']
    cost['joins'] = union(join)
    cost['quick'] = sum(j.JoinEnd-j.JoinBegin for j in early)
    cost['waits'] = union(semaphore)
    cost['post_notify'] = sum(j.WaitEnd - max(j.WaitBegin, j.Notify) for j in waits)
    cost['sync'] = union(take + semaphore)
    require(cost['assist'] >= cost['main_body'] and cost['barrier_other'] >= 0
            and cost['main_body'] == sum(b-a for a, b in body)
            and union(take + body) == cost['Acquire'] + cost['main_body']
            and cost['joins'] == sum(b-a for a, b in join) <= cost['Reclaim']
            and cost['sync'] == cost['Acquire'] + cost['waits'] <= cost['step_3d'],
            'Overlapping waits or main work')
    bodies = [(j.Claim, j.BodyDone) for j in workers]
    ready = [(j.Enqueued, min(j.Claim, j.Dequeued)) for j in queued if j.Claim > j.Enqueued]
    signals = [(j.BodyDone, j.SignalEnd) for j in workers if j.SignalEnd]
    cost['worker_union'] = union(bodies)
    cost['acquire_body'] = overlap(acquire, bodies)
    cost['acquire_queue'] = overlap(acquire, bodies + ready) - cost['acquire_body']
    cost['acquire_signal'] = (overlap(acquire, bodies + ready + signals)
                              - cost['acquire_body'] - cost['acquire_queue'])
    cost['acquire_rest'] = cost['Acquire'] - overlap(acquire, bodies + ready + signals)
    require(min(cost.values()) >= 0, 'Negative stage cost')
    locks = [(j.BeforeLock, j.LockEnter) for j in queued]
    held = [(j.LockEnter, j.LockExit) for j in queued]
    require(union(held) == sum(b-a for a, b in held), 'Concurrent holders of a single timing lock')
    cost['lock_envelope'] = union(locks)
    cost['lock_held'] = union(held)
    cost['lock_acquire_overlap'] = overlap(acquire, locks)
    cost['lock_longest'] = max((b-a for a, b in locks), default=0)
    cost['queue_longest'] = max((j.Dequeued-j.Enqueued for j in queued), default=0)
    cost['body_longest'] = max((j.BodyDone-j.Claim for j in jobs), default=0)
    cost['acquire_longest'] = max((s.last-s.first for s in acquire), default=0)
    cost['join_longest'] = max((b-a for a, b in join), default=0)
    counts = dict(jobs=len(jobs), posted=len(queued), main=len(main), pool=len(workers),
                  attempts=sum(bool(j.MainTry) for j in jobs), before=sum(
                      j.task > 0 and j.Claim < j.Enqueued for j in main),
                  by_main=sum(not j.submitter for j in queued), joins=len(joining),
                  quick=len(early), waits=len(waits), previous=sum(j.tick < tick for j in joining),
                  later=sum(j.JoinBegin > f.Return3 for j in queued),
                  past=sum(j.PoolDone > f.Return3 for j in queued),
                  open=sum(not j.JoinBegin for j in queued), acquires=len(acquire),
                  deletes=len(parts['DeleteItem']), same=sum(j.winner == j.submitter for j in workers))
    require(counts['joins'] == counts['quick'] + counts['waits'], 'Unknown join kind')
    row['n'] = counts


def profiler_check(run):
    """Compare exact integer timers, separating late publications from birth-tick sums."""
    trace = run['trace']
    samples = fixed.sampled(run)
    names = {rec.tag(name): name for name in samples[0]['jobs']}
    require(len(names) == len(samples[0]['jobs']), 'Colliding job name hash')
    run['names'] = names
    # The profiler resets each name during flush_queries, after Flush3 and before Sync2.
    frames = list(trace.frames.values())
    flushes = [f.Flush3 for f in frames if f.Flush3]
    require(len(flushes) >= samples[-1]['tick'] + 1 and rec.ordered(flushes), 'Missing next flush')
    by_publication = defaultdict(Counter)
    by_birth = defaultdict(Counter)
    uncertain = Counter()
    for f in frames:
        for j in trace.jobs(f.tick):
            if not j.task:
                continue
            by_birth[j.tick][j.name] += j.named_us
            tick = bisect_right(flushes, j.LockExit)
            by_publication[tick][j.name] += j.named_us
            if tick and j.LockEnter <= frames[tick-1].Sync2:
                uncertain[tick] += 1
                uncertain[tick-1] += 1
    for r in samples:
        tick = r['tick']
        reported = {rec.tag(n): t for n, t in r['jobs'].items()}
        require(set(by_birth[tick]) <= names.keys(), 'Unknown Jolt task in measured step')
        r['timer'] = tuple(sum(abs(reported.get(k, 0) - values[k])
                               for k in reported.keys() | values.keys())
                           for values in (by_birth[tick], by_publication[tick]))
        r['uncertain'] = uncertain[tick]


def load_clock(label, folder, expected):
    manifest = (folder / 'run.json').read_bytes()
    log = fixed.read_check_console(folder)
    require((folder.name, sha(manifest), sha(log)) == expected, 'Changed ownership receipt or console')
    receipt = json.loads(manifest)
    require(receipt['utc'] == folder.name and receipt['raw_reservation'] == rec.LIMIT
            and receipt['ownership']['envelope']
            and receipt['external_before'] + rec.LIMIT <= 4 * 2**30, 'Invalid external reservation')
    verify_inputs(receipt['fixed_inputs'])
    run = fixed.read_payload(folder, manifest, log, brackets=True, calibration=label == 'C',
                             job_clock=label)
    require(run['inputs'] == PIN, 'Different ownership input inventory')
    bounds.attach_clocks(run, receipt['result']['simulation_jobs'], log, label)
    return attach_trace(run, receipt, folder, label)


def attach_trace(run, receipt, folder, label):
    """Align the hash-verified ownership record with this same process and its measured rows."""
    raw = rec.archived(folder, receipt['ownership'], label, run['inputs'])
    run['trace'] = trace = rec.Trace(raw, label)
    run['life'] = tuple(receipt['result'][k] for k in ('engine_started_unix_s', 'engine_ended_unix_s'))
    lo, hi = run['origin']
    require(0 < run['life'][0] < run['life'][1] and hi-lo < 1000, 'Invalid engine life or clock origin')
    possible = set(range(lo, hi+1))
    for block, members in run['rows'].items():
        for r in members:
            r['block'] = block
            align(r, trace)
            possible = {o for o in possible if feasible(r, r['f'], trace.origin, o)}
            require(possible, 'No common OS clock origin at ' + str(r['tick']))
            validate_spans(r, trace)
            summarize_jobs(r, trace)
    run['possible'] = sorted(possible)
    profiler_check(run)
    return run


def read(label):
    expected = CAPTURES[label]
    return load_clock(label, CHECKS / expected[0], expected)


def state_summary(reads, first, last, expected, threshold):
    """Preregistered interior sampling check. Durations and observation counts are separate."""
    selected = rec.inside(reads, first+1000, last-1000)
    hits = sum(s.state == expected for s in selected)
    reasons = Counter(s.reason for s in selected if s.state == 5)
    return dict(count=len(selected), hits=hits, reasons=dict(reasons),
                repeat=rec.longest(selected, expected),
                passed=len(selected) >= 15 and hits * 100 >= threshold * len(selected))


def count_states(reads, expected):
    """Match the full decoder's sequence rule with one pass over complete lookups."""
    count = hits = ready = repeat = 0
    reasons = {}
    previous = first_end = switches = reason = None
    for end, dispatch, width, state, why in reads:
        count += 1
        if state == 5:
            reasons[why] = reasons.get(why, 0)+1
        if state == 1:
            ready += 1
        if state != expected:
            previous = None
            continue
        hits += 1
        if width > 240:
            previous = None
            continue
        start = end-width
        if previous is None or start-previous > 480 or dispatch != switches or why != reason:
            first_end = end
        elif start-first_end > repeat:
            repeat = start-first_end
        previous, switches, reason = start, dispatch, why
    return count, hits, ready, repeat, reasons


def sample_window(trace, tick, lane, start, stop, expected, threshold):
    reads = trace.readings_in(tick, lane, start+1000, stop-1000) if stop-start >= 2000 else ()
    n, hits, _, repeat, reasons = count_states(reads, expected)
    return dict(count=n, hits=hits, reasons=reasons, repeat=repeat,
                passed=n >= 15 and hits*100 >= threshold*n)


def trials(trace, *, historical=False):
    result = []
    for i, t in enumerate(trace.trials):
        tick = rec.CONTROL + i + 1
        j = trace.job(t.id)
        require(0 < t.busy < t.end_busy <= t.sleep < t.awake <= j.Born and
                t.end_busy - t.busy >= 45000 and j.BodyDone - j.Claim >= 45000 and
                t.awake - t.sleep >= 30000 and j.tick == tick, 'Wrong control work or order')
        common = max(j.WaitBegin, j.Claim), min(j.WaitEnd, j.BodyDone)
        if historical:
            main = trace.reads(tick)
            pool = trace.reads(tick, j.winner)
            states = [state_summary(main, t.busy, t.end_busy, 2, 65),
                      state_summary(main, t.sleep, t.awake, 5, 70),
                      state_summary(main, *common, 5, 70),
                      state_summary(pool, *common, 2, 60)]
        else:
            states = [sample_window(trace, tick, 0, t.busy, t.end_busy, 2, 65),
                      sample_window(trace, tick, 0, t.sleep, t.awake, 5, 70),
                      sample_window(trace, tick, 0, *common, 5, 70),
                      sample_window(trace, tick, j.winner, *common, 2, 60)]
        passed = bool(j.WaitBegin and j.Notify and common[1] > common[0] and
                      all(s['passed'] for s in states))
        result.append(dict(job=j, busy=t.end_busy-t.busy, sleep=t.awake-t.sleep,
                           join=j.JoinEnd-j.JoinBegin, overlap=max(0, common[1]-common[0]),
                           states=states, passed=passed))
    return result


def follow_delay(trace, j):
    """Follow one worker wrapper through its real join. Trim the delay only once."""
    require(trace.mode == 'C' and 1 <= j.delay <= len(trace.pulses) and
            trace.pulses[j.delay-1] == j.id and trace.job(j.id) == j and j.task and
            0 < j.pool_lane < rec.LANES, 'Unmatched worker control ticket')
    born, start, stop, done, joined = (trace.at(v) for v in
                                      (j.Born, j.DelayBegin, j.DelayEnd, j.PoolDone, j.JoinEnd))
    require(born == j.tick and rec.ordered((born, start, stop, done, joined))
            and rec.ordered((j.Born, j.AtWrapper, j.DelayBegin, j.DelayEnd, j.PoolDone, j.JoinEnd))
            and j.DelayEnd-j.DelayBegin >= 10000 and j.JoinBegin and not j.joiner
            and j.id in trace.joins.get(trace.at(j.JoinBegin), ())
            and joined in trace.frames and j.JoinEnd <= trace.frames[joined].ProcessSignalDone,
            'Unfinished or misordered worker control')
    left, right = j.DelayBegin+1000, j.DelayEnd-1000
    pieces, reasons = [], Counter()
    count = hits = repeat = 0
    for tick in range(start, stop+1):
        frame = trace.frames[tick]
        require(frame.armed, 'Unarmed worker control interval')
        n, waiting, ready, span, why = count_states(trace.readings_in(tick, j.pool_lane, left, right), 5)
        reasons.update(why)
        count += n
        hits += waiting
        # A long control can outlive an entire sweep window. No interpolation
        # across the intervening unsampled process frames or missing readings.
        repeat = max(repeat, span)
        pieces.append((tick, n, waiting, ready))
    return dict(first=start, returned=stop, done=done, joined=joined, lane=j.pool_lane,
                tid=trace.threads[j.pool_lane], pieces=pieces, count=count, hits=hits,
                reasons=dict(reasons), repeat=repeat, passed=count >= 15 and hits*100 >= 70*count)


def injected(run, *, historical=False):
    trace = run['trace']
    rows = {r['tick']: r for r in fixed.sampled(run)}
    result = []
    for n, i in enumerate(trace.pulses, 1):
        j = trace.job(i)
        r = rows[j.tick]
        a, b = j.DelayBegin, j.DelayEnd
        timer = j.named_us * 10
        require(j.delay == n and b-a >= 10000 and r['sampled'] and
                r['f'].Step3 <= a and j.task and j.pool_lane, 'Control not in a sampled worker')
        # In #2 or #3 a long *independent* preemption can lengthen the timer.
        # Test its actual boundaries rather than simply requiring a short timer.
        if n == 1:
            require(j.winner == j.pool_lane and timer+9 >= b-a, 'Interior delay absent from timer')
        elif n == 2:
            require(timer <= a-j.AtWrapper+9, 'Delay after timer included')
        else:
            require(timer <= j.BeforeLock-j.AtWrapper+9, 'Lock hold included in timer')
        states = (state_summary(trace.reads(j.tick, j.pool_lane), a, b, 5, 70) if historical
                  else follow_delay(trace, j))
        result.append(dict(job=j, delay=b-a, states=states,
                           acquire=overlap(r['parts']['Acquire'], [(a, b)]),
                           after=max(0, b - max(a, r['f'].Return3)),
                           elapsed=r['cost']['step_3d'], passed=states['passed']))
    return result


def gate(control, *, historical=False):
    # Historical mode only reproduces the sealed birth-tick decision. No launches here.
    require(control['label'] == 'C', 'Need separate calibration')
    trace = control['trace']
    samples = fixed.sampled(control)
    known = trials(trace, historical=historical)
    pulses = injected(control, historical=historical)
    require(len(known) == len(pulses) == 3 and sum(t['passed'] for t in known) >= 2
            and all(p['passed'] for p in pulses), 'Failed ownership or scheduler calibration')
    require([r['slot'] for r in samples if r['slot']] == [1, 2, 3, 4]
            and any(r['n']['pool'] for r in samples) and any(r['n']['main'] for r in samples)
            and any(r['timer'] == (0, 0) and r['job_sum'] for r in samples),
            'Missing script calibration, ownership path or named clock')
    require(any(s.state == 1 for r in samples for lane in range(rec.LANES)
                for s in trace.reads(r['tick'], lane)), 'No scheduler ready observations')
    return known, pulses


def cohorts(control):
    rows = fixed.sampled(control)
    t = control['trace']
    exclude = {r['tick'] for r in rows if r['slot']}
    for i in t.pulses:
        j = t.job(i)
        exclude.update(range(j.tick, t.at(j.JoinEnd)+1))
    require(exclude == {8, 9, 10, 11, 132, 232, 233, *range(332, 340)}, 'Unexpected control interval')
    subset = {block: [r for r in members if r['tick'] not in exclude]
              for block, members in control['rows'].items()}
    # A sensitivity check within this calibration, never a comparison cohort.
    return dict(control, rows=subset, label='Outside')


def stopped(control):
    known = trials(control['trace'], historical=True)
    pulses = injected(control, historical=True)
    require([x['passed'] for x in known] == [True]*3 and
            [x['passed'] for x in pulses] == [True, False, False], 'Different calibration outcomes')
    try:
        gate(control, historical=True)
    except ValueError as exc:
        require(str(exc) == 'Failed ownership or scheduler calibration', 'Different gate failure')
        return known, pulses
    raise ValueError('The retained calibration must reject the pair')


def ranges(row):
    """Absolute with respect to the private clock origin. Some rows are nested by design."""
    f, p = row['f'], row['mk']
    return dict(project=(p[0][0], p[4][0]), scene=(p[4][0], p[10][0]),
                disposal=(f.DeleteStart, f.DeleteEnd), window=(p[10][0], p[11][0]),
                step_3d=(f.Step3, f.Return3), step_2d=(f.Step2, f.Return2),
                tail=(f.Return2, f.EndLo), transition=(f.EndHi, f.ProcLo),
                entry=(f.ProcHi, f.ProcessScript), process=(f.ProcessScript, p[11][0]))


def wait_spans(row, trace):
    for s in row['parts']['Acquire']:
        yield 'acquire', s.first, s.last, s.argument
    for j in trace.joining(row['tick']):
        if j.WaitBegin:
            yield 'join semaphore', j.WaitBegin, j.WaitEnd, j.id
        else:
            yield 'quick join', j.JoinBegin, j.JoinEnd, j.id


def wake_sequences(reads, a, b):
    """Report observed Waiting → Ready → Running/return inside one caller wait.
    Return is a real QPC read on that same lane. It cannot date an OS wakeup.
    """
    inside = rec.inside(reads, a, b)
    for i, first in enumerate(inside):
        if i == 0 or first.state != 1:
            continue
        prev = inside[i-1]
        if (prev.state != 5 or first.switches != prev.switches or
                max(first.width, prev.width) > 240 or first.start-prev.start > 480):
            continue
        j = i
        while j+1 < len(inside):
            item = inside[j+1]
            if (item.state != 1 or item.switches != first.switches or item.width > 240
                    or item.start-inside[j].start > 480):
                break
            j += 1
        last = inside[j]
        if j+1 < len(inside):
            after = inside[j+1]
            if (after.state != 2 or after.switches != last.switches+1
                    or after.width > 240 or after.start-last.start > 480):
                continue
            end, source = after.end, 'Running'
        elif b-last.start <= 480:
            end, source = b, 'Return'
        else:
            continue
        yield (max(0, last.start-first.end), prev.start, first.end, last.start, end,
               j-i+1, source, prev.reason)


def state_stats(run):
    """Only observations fully inside the specified interval. Never convert cycles to time."""
    trace = run['trace']
    stats = defaultdict(Counter)
    maxima = {}
    coobserved = Counter()
    coverage = Counter()
    for r in fixed.sampled(run):
        if not r['sampled']:
            continue
        tick = r['tick']
        lanes = [trace.reads(tick, i) for i in range(rec.LANES)]
        ends = [[s.end for s in reads] for reads in lanes]
        coverage['armed'] += 1
        coverage['sweeps'] += len(lanes[0])
        coverage['empty'] += int(not lanes[0])
        coverage['censored'] += sum(s.width == 65535 for lane in lanes for s in lane)
        waits = list(wait_spans(r, trace))
        jobs = trace.jobs(tick)
        pool = [j for j in jobs if j.winner]

        def add(kind, a, b, lane=0, job=0):
            if a >= b:
                return
            stats_row = stats[kind]
            lo = bisect_right(ends[lane], a-1)
            hi = bisect_right(ends[lane], b)
            reads = rec.inside(lanes[lane][lo:hi], a, b)
            stats_row.update(spans=1, seen=int(bool(reads)), reads=len(reads), wall=b-a,
                             lengthy=int(b-a >= 1000), covered=int(b-a >= 1000 and len(reads) >= 2))
            stats_row.update(s.state for s in reads)
            stats_row.update(('reason', s.reason) for s in reads if s.state == 5)
            for s in rec.sequences(reads):
                key = kind, s.state
                point = s.length, tick, lane, job, s.first, s.last, s.number, s.reason
                if key not in maxima or point > maxima[key]:
                    maxima[key] = point

        for kind, (a, b) in ranges(r).items():
            add(kind, a, b)
        for kind, a, b, job in waits:
            add(kind, a, b, job=job if kind != 'acquire' else 0)
            if kind != 'acquire':
                continue
            # One sweep is sequential. Count only if BOTH lookups fit inside this
            # Acquire and the claimed body's interval, including both query widths.
            for i in range(bisect_right(ends[0], a-1), bisect_right(ends[0], b)):
                m = lanes[0][i]
                if not m.inside(a, b) or m.state != 5:
                    continue
                coobserved['waiting'] += 1
                found = set()
                for j in pool:
                    w = lanes[j.winner][i]
                    if (m.inside(j.Claim, j.BodyDone) and w.inside(j.Claim, j.BodyDone)
                            and w.inside(a, b)):
                        found.add(w.state)
                coobserved['body'] += bool(found)
                coobserved.update(found)
        for s in r['parts']['PostSolve']:
            add('post-step', s.first, s.last)
        for j in jobs:
            add('worker body' if j.winner else 'main body', j.Claim, j.BodyDone, j.winner, j.id)
        for j in trace.joining(tick):
            if j.WaitBegin:
                add('after notify', max(j.WaitBegin, j.Notify), j.WaitEnd, job=j.id)
        for j in jobs + [trace.job(i) for i in trace.late.get(tick, ())]:
            if j.task:
                for kind, a, b in [('lock acquire', j.BeforeLock, j.LockEnter),
                                   ('lock held', j.LockEnter, j.LockExit),
                                   ('release to done', j.Released, j.PoolDone)]:
                    # At a tick boundary split the attribution, never extend the sampling window.
                    add(kind, max(a, r['f'].PhysLo), min(b, r['f'].ProcessSignal), j.pool_lane, j.id)
    return dict(coverage=coverage, stats=stats, maxima=maxima, paired=coobserved)


def budget(cost):
    """Every result in eighths of a QPC tick, including the optimistic removal tests."""
    p, s, w = cost['project'], cost['scene'], cost['window']
    require(p + s + w == cost['full'] and 0 <= cost['sync'] <= cost['step_3d'] <= w,
            'Invalid step or synchronization overlap')
    eighth = p + 8*(s+w)
    return dict(actual=8*(p+s+w), wider=8*cost['wider'], no_sync=8*(p+s+w-cost['sync']),
                no_3d=8*(p+s+w-cost['step_3d']), no_project=8*(s+w), no_window=8*(p+s),
                scene=8*s, window=8*w, eighth=eighth, eighth_no_sync=eighth-8*cost['sync'],
                eighth_no_3d=eighth-8*cost['step_3d'], eighth_no_window=p+8*s,
                eighth_wider=eighth+8*cost['prefix'])


def job_view(run, j, origin):
    return dict(id=j.id, born_tick=j.tick, task=j.task, name=run['names'].get(j.name, 'TFKnown' if j.tick > rec.CONTROL else hex(j.name)),
                initial_dependencies=j.dependencies, creator=j.creator, submitter=j.submitter,
                worker=j.pool_lane, claimant=j.winner, joiner=j.joiner, timer_us=j.named_us,
                injection=j.delay,
                marks={name: getattr(j, name)-origin for name in rec.MARKS if getattr(j, name)})


def inspect(run, tick, *, job=None, reads=False):
    """Emit one joined time axis. Never join two process launches by their absolute counters."""
    trace = run['trace']
    if -3 <= tick <= -1 and run['label'] == 'C':
        t = trace.trials[-1-tick]
        sample_tick = rec.CONTROL-tick
        origin = t.busy
        data = dict(busy=[0, t.end_busy-origin], sleep=[t.sleep-origin, t.awake-origin])
        ids = {t.id}
    else:
        r = next((r for r in fixed.sampled(run) if r['tick'] == tick), None)
        require(r is not None, 'Tick is not part of this fixture')
        sample_tick = tick
        origin = r['mk'][0][0]
        ids = set(trace.by_tick.get(tick, ())) | set(trace.joins.get(tick, ())) | set(trace.late.get(tick, ()))
        data = dict(block=r['block'], index=r['index'], action=r['action'], corpse=r['corpse'],
                    sampled=r['sampled'], costs=r['cost'], events=r['n'],
                    phase={name: getattr(r['f'], name)-origin for name in rec.PHASES},
                    fixture=dict(zip([*fixed.PHASES, 'end'],
                                     [[a-origin, b-origin] for a, b in r['mk']], strict=True)),
                    spans=[(s.type, s.first-origin, s.last-origin,
                            str(s.argument) if s.type == 'DeleteItem' else s.argument)
                           for s in trace.spans[tick]],
                    profiler_us=r['jobs'], profiler_absolute_error_us=r['timer'],
                    main_dispatch=bounds.dispatch(r), pool_cycles=r['pool_cycles'])
    if job is not None:
        require(job in ids, 'No such job in the selected step')
        ids = {job}
    data.update(run=run['label'], tick=tick, unit='100 ns', zero_qpc=trace.origin+origin,
                threads=trace.threads, jobs=[job_view(run, trace.job(i), origin) for i in sorted(ids)])
    if reads:
        data.update(states=rec.STATES, reading=['end', 'width', 'switches', 'state', 'wait_reason'],
                    lanes=[[(s.end-origin, s.width, s.switches, s.state, s.reason)
                            for s in trace.reads(sample_tick, lane)] for lane in range(rec.LANES)])
    return data


def lock_view(control, reads=False):
    """Eight frames on a single clock. Zero is the call to Sleep while holding the timing lock."""
    t = control['trace']
    j, rows, backlog, peers = cascade_data(control)
    a = j.DelayBegin
    frames = []
    for r in rows:
        k, f = r['tick'], r['f']
        d = dict(tick=k, action=r['action'], main=r['n']['main'], pool=r['n']['pool'],
                 phase={name: getattr(f, name)-a for name in rec.PHASES},
                 markers=[(x-a, y-a) for x, y in r['mk']], samples=r['sample_count'])
        if reads:
            d['lanes'] = [[(s.end-a, s.width, s.switches, s.state, s.reason) for s in t.reads(k, lane)]
                          for lane in range(rec.LANES)]
        frames.append(d)
    return dict(run='C', unit='100 ns', zero_qpc=t.origin+a, threads=t.threads,
                states=rec.STATES, reading=['end', 'width', 'switches', 'state', 'wait_reason'],
                holder=job_view(control, j, a), contenders=[job_view(control, x, a) for x in peers],
                jobs=len(backlog), frames=frames)


def controls(control, known, pulses):
    a, b = [], []
    for trial in known:
        j = trial['job']
        hit = [f"{v['hits']}/{v['count']}" for v in trial['states']]
        a.append([j.id, j.task, j.winner, us(trial['busy']), us(trial['sleep']),
                  us(trial['join']), us(trial['overlap']), *hit, 'pass' if trial['passed'] else 'miss'])
    recovered = []
    t = control['trace']
    for p in pulses:
        j = p['job']
        s = p['states']
        last = t.at(j.DelayEnd)
        reads = [sample for tick in range(j.tick, last+1)
                 for sample in t.reads(tick, j.pool_lane)]
        whole = rec.inside(reads, j.DelayBegin+1000, j.DelayEnd-1000)
        counts = Counter(v.state for v in whole)
        b.append([j.delay, j.tick, j.id, control['names'][j.name], j.winner, j.pool_lane, us(p['delay']),
                  f"{s['hits']}/{s['count']}", j.named_us, us(p['acquire']), us(p['after']),
                  us(p['elapsed']), 'pass' if p['passed'] else 'stop'])
        recovered.append([j.delay, j.tick, last, t.at(j.PoolDone), t.at(j.JoinEnd), len(whole),
                          counts[5], counts[1], counts[2], len(whole)-counts[5]-counts[1]-counts[2],
                          ' / '.join(str(v) for v in sorted(set(s.switches for s in whole)))])
    return dict(known=table('Job|Task|Worker|Busy|Sleep|Join|Common|Busy running|Sleep waiting|'
                            'Join waiting|Worker running|Gate', a),
                pulses=table('Site|Tick|Job|Name|Owner|Wrapper|Delay|Waiting|Timer|In Acquire|'
                             'Past 3D|3D wall|Gate', b),
                recovery=table('Site|First tick|Return|Task done|Joined|Reads|Waiting|Ready|'
                               'Running|Other|Switch counts', recovered))


def inventory(runs):
    a, b = [], []
    for run in runs:
        t = run['trace']
        rows = fixed.sampled(run)
        q = run['possible']
        name = run['label']
        a.append([name, run['id'], len(t.raw), *t.counts, len(rows), len(q),
                  us(max(r['f'].EndHi-r['f'].EndLo for r in rows)),
                  us(max(r['f'].ProcHi-r['f'].ProcLo for r in rows)),
                  sum(bool(r['timer'][0]) for r in rows), sum(bool(r['timer'][1]) for r in rows),
                  sum(bool(r['uncertain']) for r in rows)])
        n = Counter()
        for r in rows:
            n.update(r['n'])
        b.append([name] + [n[k] for k in ('jobs', 'posted', 'by_main', 'main', 'pool', 'attempts',
                                          'before', 'past', 'later', 'joins', 'previous', 'quick',
                                          'waits', 'open')])
    return dict(
        inventory=table('Run|Receipt|Bytes|Frames|Jobs|Spans|Sweeps|Measured|Origins|Max end read|'
                        'Max start read|Birth differences|Flush differences|Flush overlap', a),
        owners=table('Run|Jobs|Posted|By main|Main wins|Pool wins|Main tries|Wins before insertion|'
                     'Done late|Joined late|Joins here|Prior|Quick|Semaphore|No join', b))


def outcomes(c):
    old, steam = bounds.observed('C'), previous.read_timeline('C')
    groups = [old, steam, c]
    fixed.compare_outputs(groups)
    lines = []
    for k in fixed.LENGTHS:
        blocks = [r['rows'][k] for r in groups]
        require(all([r['tick'] for r in rows] == [r['tick'] for r in blocks[0]] for rows in blocks),
                'Different calibration tick schedule')
        hashes = [fixed.outcomes(r, k, 1) for r in groups]
        require(hashes[0] == hashes[1] and not fixed.work_mismatch(*blocks[:2]), 'Steam controls disagree')
        different = [i for i, (x, y) in enumerate(zip(*hashes[1:], strict=True)) if x != y]
        if different:
            i = different[0]
            first = f"{blocks[1][32*i]['tick']}–{blocks[1][min(32*i+31, len(blocks[1])-1)]['tick']}"
        else:
            first = '–'
        diff = [x['tick'] for x, y in zip(*blocks[1:], strict=True) if fixed.work_key(x) != fixed.work_key(y)]
        rigs = sum(x != y for x, y in zip(fixed.outcomes(steam, k, 2), fixed.outcomes(c, k, 2), strict=True))
        require(fixed.shape_signature(steam, k) == fixed.shape_signature(c, k), 'Changed published shapes')
        lines.append([k, len(blocks[0]), len(hashes[0]), len(different), first, len(diff),
                      diff[0] if diff else '–', rigs, *[fixed.total(r, 'contacts') for r in blocks[1:]]])
    x, y = next((x, y) for x, y in zip(fixed.sampled(steam), fixed.sampled(c), strict=True)
                if fixed.work_key(x) != fixed.work_key(y))
    first = [[key, x['tick'], x['action'], *fixed.work_key(x)] for key, x in [('Steam', x), ('Private', y)]]
    return dict(
        outcomes=table('Block|Steps|Digests|Actor differences|First different ticks|Different work|'
                       'First work tick|Rig differences|Steam contacts|Private contacts', lines),
        first=table('Engine|Tick|Action|Residents|Slides|Routes|Scans|Rays|Sweeps|Damage ×1000', first))


def resources(run):
    rows = fixed.sampled(run)
    env = run['observer']['rows']
    idle, kernel, user = [env[-1][i]-env[0][i] for i in (3, 4, 5)]
    values = [len(env), f'{100*(1-idle/(kernel+user)):.1f}%', fixed.total(rows, 'residents'),
              fixed.total(rows, 'contacts'), fixed.total(rows, 'main_cycles'), fixed.total(rows, 'pool_cycles'),
              f"{max(r['peak_rss'] for r in rows)/2**20:.1f}",
              f"{run['resources']['peak_private_commit_bytes']/2**20:.1f}",
              max(r['static_net'] for r in rows), max(r['objects_net'] for r in rows)]
    return table('AC checks|Host busy|Body calls|Slides|Main cycles|Pool window cycles|Peak RSS MiB|'
                 'Private MiB|Max net bytes|Max net objects', [values])


def cascade_data(control):
    t = control['trace']
    j = t.job(t.pulses[2])
    a, b = j.DelayBegin, j.DelayEnd
    rows = [r for r in fixed.sampled(control) if j.tick <= r['tick'] <= t.at(j.JoinEnd)]
    backlog = [p for r in rows[:-1] for p in t.jobs(r['tick'])]
    peers = [p for p in backlog if p.id != j.id and p.BeforeLock < b and p.LockEnter > a]
    require(j.winner == 0 and j.task and j.Claim < j.DelayBegin < j.BodyDone
            and all(p.PoolDone >= b and t.at(p.JoinEnd) == rows[-1]['tick'] for p in backlog)
            and {j.pool_lane, *(p.pool_lane for p in peers)} == set(range(1, rec.LANES)),
            'Unmatched owner or backlog')
    return j, rows, backlog, peers


def cascade(control):
    t = control['trace']
    j, rows, backlog, peers = cascade_data(control)
    a, b = j.DelayBegin, j.DelayEnd
    by_tick, coobserved, others = [], Counter(), Counter()
    for r in rows:
        k, f, n = r['tick'], r['f'], r['n']
        lanes = [t.reads(k, i) for i in range(rec.LANES)]
        holder = lanes[j.pool_lane]
        inner = rec.inside(holder, a+1000, b-1000)
        counts, rival = Counter(s.state for s in inner), Counter()
        for p in peers:
            start, end = max(a+1000, p.BeforeLock), min(b-1000, p.LockEnter)
            rival.update(s.state for s in rec.inside(lanes[p.pool_lane], start, end))
        others.update(rival)
        for i, current in enumerate(holder):
            if current.state == 1 and current.inside(a+1000, b-1000):
                running = sum(lanes[p.pool_lane][i].state == 2 and
                              lanes[p.pool_lane][i].inside(max(a+1000, p.BeforeLock), min(b-1000, p.LockEnter))
                              for p in peers)
                coobserved[running] += 1
        by_tick.append([k, r['action'], us(f.PhysLo-a), us(f.Step3-a), us(f.Return3-a), us(r['cost']['full']),
                        n['main'], n['pool'], n['past'], n['previous'], r['job_sum'], r['sample_count'],
                        counts[5], counts[1], rival[2], rival[1]])
    oldest = max(backlog, key=lambda x: x.Dequeued-x.Enqueued)
    delayed = sum(p.AtWrapper >= b for p in backlog)
    details = [j.id, j.task, j.winner, j.pool_lane, len(peers), us(b-a), len(backlog),
               sum(not p.winner for p in backlog), delayed, sum(bool(p.QuickReturn) for p in backlog),
               oldest.id, us(oldest.Dequeued-oldest.Enqueued), us(max(p.PoolDone for p in backlog)-a),
               us(max(p.JoinEnd for p in backlog)-a)]
    paired = [others[2], others[1], sum(others.values())-others[1]-others[2],
              sum(coobserved.values()), min(coobserved), max(coobserved),
              us(max(p.LockEnter-p.BeforeLock for p in peers))]
    return dict(
        cascade=table('Tick|Action|Begin|3D in|3D out|Full|Main|Pool|Late tasks|Earlier joins|Timer sum|'
                      'Sweeps|Holder waiting|Holder ready|Peers running|Peers ready', by_tick),
        pressure=table('Job|Task|Body owner|Holder|Peers|Delay|Jobs|Main wins|Wrappers after|Quick joins|'
                       'Oldest job|Queue|Last done|Last join', [details]),
        peers=table('Running reads|Ready reads|Other|Holder ready sweeps|Min running peers|Max running peers|'
                    'Max request to entry', [paired]))


def state_cell(trace, tick, lane, start, end):
    selected = rec.inside(trace.reads(tick, lane), start, end)
    cells = Counter(u.state for u in selected)
    return ' / '.join(map(str, (len(selected), cells[2], cells[5], cells[1], cells[3],
                                len(selected)-cells[2]-cells[5]-cells[1]-cells[3])))


def submission_table(run):
    rows = []
    t = run['trace']
    for r in fixed.sampled(run):
        jobs = t.jobs(r['tick'])
        for j in jobs:
            if not j.task or j.Enqueued - j.QueueCall < 5000:
                continue
            enclosing = [p for p in jobs if p.winner == j.submitter
                         and p.Claim <= j.QueueCall <= j.QueueReturn <= p.BodyDone and p.id != j.id]
            require(len(enclosing) <= 1, 'Multiple bodies on the same submitter')
            outer = enclosing[0] if enclosing else None
            rows.append([j.tick, j.id, j.task, run['names'][j.name], j.submitter, j.winner,
                         outer.id if outer else '–', run['names'][outer.name] if outer else '–',
                         us(outer.BodyDone-outer.Claim) if outer else '–',
                         us(j.Enqueued-j.QueueCall), us(j.QueueReturn-j.Enqueued),
                         state_cell(t, j.tick, j.submitter, j.QueueCall, j.Enqueued)])
    return table('Tick|Job|Task|Name|Submitter|Owner|Enclosing job|Enclosing body|Body|Before insertion|'
                 'Then to return|Submitter reads', rows)


def carried(run):
    t = run['trace']
    lines = []
    for r in fixed.sampled(run):
        tick = r['tick']
        spilled = [j for j in t.jobs(tick) if j.task and t.at(j.PoolDone) > tick]
        if not spilled:
            continue
        latest = max(spilled, key=lambda x: x.PoolDone)
        lines.append([tick, len(spilled), sum(not p.winner for p in spilled), latest.id,
                      us(max(j.Dequeued-j.Enqueued for j in spilled)),
                      us(max(j.AtWrapper-j.Dequeued for j in spilled)), t.at(latest.PoolDone),
                      max(t.at(j.JoinEnd) for j in spilled), us(r['cost']['step_3d'])])
    return table('Born|Still open|Main wins|Last task by job|Max queue|Max dispatch to wrapper|'
                 'Done by|Joined by|3D wall', lines)


def focussed(run):
    t = run['trace']
    rows = fixed.sampled(run)
    lines = []
    for key in ('late', 'deferred', 'transforms', 'dispose', 'PostSolve', 'step_2d', 'transition', 'entry'):
        r = max(rows, key=lambda r: r['cost'][key])
        f = r['f']
        if key == 'PostSolve':
            span = max(r['parts'][key], key=lambda s: s.last-s.first)
            a, b = span.first, span.last
        else:
            a, b = dict(**ranges(r), late=(r['mk'][4][0], f.Deferred), deferred=(f.Deferred, f.Timers),
                        transforms=(f.Transforms, f.DeleteStart), dispose=(f.DeleteStart, f.DeleteEnd))[key]
        require(b-a == r['cost'][key], 'Different peak and probe span')
        lines.append([key, r['tick'], previous.position(r), us(b-a), us(r['cost']['full']),
                      state_cell(t, r['tick'], 0, a, b)])
    return table('Span|Tick|Position|Wall|Full|Main reads', lines)


def long_calls(run):
    waits, bodies, acquires = [], [], []
    t = run['trace']
    for r in fixed.sampled(run):
        tick = r['tick']
        jobs = t.jobs(tick)
        for j in t.joining(tick):
            if j.WaitEnd-j.WaitBegin < 5000:
                continue
            holds = (max(0, min(j.WaitEnd, j.PoolDone)-max(j.Released, j.WaitBegin)))
            waits.append([tick, j.id, run['names'][j.name], j.winner, j.pool_lane, j.named_us,
                          us(j.BodyDone-j.Claim), us(j.PoolDone-j.Released), us(j.WaitEnd-j.WaitBegin),
                          us(holds), us(j.WaitEnd-j.Notify),
                          state_cell(t, tick, 0, j.WaitBegin, j.WaitEnd),
                          state_cell(t, tick, j.pool_lane, j.Released, j.PoolDone)])
        for j in jobs:
            if j.BodyDone-j.Claim >= 10000:
                bodies.append([tick, j.id, run['names'][j.name], j.winner, j.pool_lane,
                               us(j.BodyDone-j.Claim), j.named_us, r['jobs'][run['names'][j.name]],
                               state_cell(t, tick, j.winner, j.Claim, j.BodyDone),
                               state_cell(t, tick, 0, j.Claim, j.BodyDone)])
        for s in r['parts']['Acquire']:
            if s.last-s.first < 10000:
                continue
            edges = [j.SignalEnd for j in jobs if s.first <= j.SignalEnd <= s.last]
            hits = [(max(0, min(s.last, j.BodyDone)-max(s.first, j.Claim)), j.id)
                    for j in jobs if j.winner]
            largest, job = max(hits, default=(0, 0))
            overlap_body = overlap([s], [(j.Claim, j.BodyDone) for j in jobs if j.winner])
            acquires.append([tick, s.argument, us(s.last-s.first), us(overlap_body),
                             job if largest else '–', us(largest), len(edges),
                             us(s.last-max(edges)) if edges else '–',
                             state_cell(t, tick, 0, s.first, s.last)])
    return dict(
        waits=table('Tick|Job|Name|Owner|Wrapper|Timer|Body|Release to done|Wait|Overlap|Post to return|'
                    'Main reads|Worker reads', waits),
        bodies=table('Tick|Job|Name|Owner|Wrapper|Body|Timer|Name this flush|Owner reads|Main reads', bodies),
        calls=table('Tick|Permits|Acquire|With body|Job|Largest intersection|Signals|After last|Main reads',
                    acquires))


def stages(run):
    rows = fixed.sampled(run)
    lines = []
    for k in ('full', 'prefix', 'wider', 'project', 'scene', 'window', *SCENE, *WINDOW,
              'PreSolve', 'Solve', 'PostSolve', 'Reclaim', 'other_3d', 'outside_barrier',
              'Barrier', 'assist', 'main_body', 'Acquire', 'barrier_other', 'joins', 'quick',
              'waits', 'post_notify', 'sync', 'worker_union', 'lock_envelope', 'lock_held',
              'lock_acquire_overlap', 'acquire_body', 'acquire_queue', 'acquire_signal', 'acquire_rest'):
        peak = max(rows, key=lambda x: x['cost'][k])
        values = [r['cost'][k] for r in rows]
        lines.append([k, sum(x > 0 for x in values), dist(values), peak['tick'] if max(values) else '–'])
    return table('Wall span|Nonzero|p50 / p95 / p99 / max|Tick', lines)


def timing_rows(j):
    if j.task:
        yield 'post to queue', j.QueueCall, j.Enqueued
        yield 'in queue', j.Enqueued, j.Dequeued
        yield 'dequeue to wrapper', j.Dequeued, j.AtWrapper
        yield 'wrapper to lock request', j.AtWrapper, j.BeforeLock
        yield 'lock acquire', j.BeforeLock, j.LockEnter
        yield 'lock held', j.LockEnter, j.LockExit
        yield 'unlock', j.LockExit, j.AfterLock
        yield 'release ref', j.AfterLock, j.Released
        yield 'release to done', j.Released, j.PoolDone
    yield ('worker body' if j.winner else 'main body'), j.Claim, j.BodyDone
    if j.SignalEnd:
        yield 'signal', j.SignalBegin, j.SignalEnd
    if j.JoinBegin:
        if j.QuickReturn:
            yield 'quick join', j.JoinBegin, j.JoinEnd
        else:
            yield 'join semaphore', j.WaitBegin, j.WaitEnd
            yield 'after notify', max(j.WaitBegin, j.Notify), j.WaitEnd


def job_tables(runs):
    phases = defaultdict(list)
    peaks = {}
    groups = defaultdict(Counter)
    for run in runs:
        t = run['trace']
        for r in fixed.sampled(run):
            for j in t.jobs(r['tick']):
                name = run['names'][j.name]
                group = groups[name]
                group.update(jobs=1, main=int(not j.winner), worker=int(bool(j.winner)),
                             calls=int(bool(j.task)), worker_wall=(j.BodyDone-j.Claim if j.winner else 0),
                             main_wall=(0 if j.winner else j.BodyDone-j.Claim), named=j.named_us,
                             duplicates=int(not j.winner and j.task > 0),
                             duplicate_timer=0 if j.winner else j.named_us)
                group['longest'] = max(group['longest'], j.BodyDone-j.Claim)
                for key, a, b in timing_rows(j):
                    size = duration(a, b)
                    phases[key].append(size)
                    if key not in peaks or size > peaks[key][0]:
                        peaks[key] = (size, f"{run['label']}{j.tick}", j.id, name, j.pool_lane, j.winner)
            for s in r['parts']['Acquire']:
                k = 'acquire'
                size = s.last-s.first
                phases[k].append(size)
                if k not in peaks or size > peaks[k][0]:
                    peaks[k] = (size, f"{run['label']}{s.tick}", '–', 'Barrier', '–', 0)
    intervals = []
    for k, values in phases.items():
        intervals.append([k, len(values), sum(v >= 1000 for v in values), dist(values), *peaks[k][1:]])
    names = []
    for k, c in sorted(groups.items(), key=lambda x: -x[1]['main_wall']-x[1]['worker_wall']):
        names.append([k, c['jobs'], c['main'], c['worker'], c['calls'], c['duplicates'],
                      us(c['main_wall']), us(c['worker_wall']), us(c['longest']),
                      c['named'], c['duplicate_timer']])
    return dict(intervals=table('Interval|N|≥100 µs|p50 / p95 / p99 / max|Birth tick|Job|Name|Worker|Winner',
                                intervals),
                names=table('Name|Jobs|Main|Pool|Posted|Duplicate wrappers|Main body sum|Pool body sum|'
                            'Max body|Timer sum|Duplicate timer sum', names))


def observations(runs):
    coverage, cases, both = [], [], []
    for run in runs:
        name, result = run['label'], run['states']
        c, p = result['coverage'], result['paired']
        both.append([name, c['armed'], c['sweeps'], c['empty'], c['censored'], p['waiting'],
                     p['body'], p[2], p[1], p[3], p[5]])
        for label, counts in result['stats'].items():
            top = []
            for state in (5, 1, 2):
                v = result['maxima'].get((label, state))
                top.append(us(v[0]) if v else '–')
                if v and v[0] >= 1000 and (state != 2 or label in ('worker body', 'lock acquire')):
                    size, tick, lane, job, first, last, n, reason = v
                    r = next(r for r in fixed.sampled(run) if r['tick'] == tick)
                    zero = r['mk'][0][0]
                    cases.append([name, tick, label, lane, job or '–', rec.STATES[state],
                                  reason if state == 5 else '–', n, us(first-zero), us(last-zero), us(size)])
            other = counts['reads'] - sum(counts[i] for i in (1, 2, 3, 5))
            coverage.append([name, label, counts['spans'], counts['seen'],
                             f"{counts['covered']}/{counts['lengthy']}", counts['reads'], counts[2],
                             counts[5], counts[1], counts[3], other, ' / '.join(top)])
    return dict(
        coverage=table('Run|Span|N|Seen|≥100 µs covered|Reads|Running|Waiting|Ready|Standby|Other|'
                       'Longest Waiting / Ready / Running', coverage),
        states=table('Run|Tick|Span|Lane|Job|State|Reason|N|First end|Last start|Separation', cases),
        simultaneous=table('Run|Armed|Sweeps|No sweep|Censored|Main waiting|Same body|Running|Ready|'
                           'Standby|Waiting', both))


def neighbours(reads, start, end):
    """Clock edges and counter difference around a call. Exclude straddling lookups."""
    before = next((s for s in reversed(reads) if s.width < 65535 and s.end <= start), None)
    after = next((s for s in reads if s.width < 65535 and s.start >= end), None)
    return (before.end if before else None, after.start if after else None,
            after.switches - before.switches if before and after else None)


def edge_table(run):
    """All millisecond semaphore calls plus recurrent Ready observations ≥100 µs apart."""
    trace = run['trace']
    lines = []
    for r in fixed.sampled(run):
        tick = r['tick']
        zero = r['mk'][0][0]
        reads = trace.reads(tick)
        def stamp(value):
            return us(value-zero) if value is not None else '–'
        for kind, a, b, arg in wait_spans(r, trace):
            if kind == 'quick join':
                continue
            inner = rec.inside(reads, a, b)
            if b-a < 10000 and rec.longest(inner, 1) < 1000:
                continue
            left, right, switches = neighbours(reads, a, b)
            if kind == 'acquire':
                signal, job = max(((j.SignalEnd, j.id) for j in trace.jobs(tick)
                                   if a <= j.SignalEnd <= b), default=(None, '–'))
            else:
                signal, job = trace.job(arg).Notify, arg
            later = rec.inside(inner, signal, b) if signal is not None else []
            lines.append([tick, kind, stamp(left), stamp(a), job, stamp(signal), stamp(b), stamp(right),
                          switches if switches is not None else '–', len(inner),
                          sum(s.state == 1 for s in later), sum(s.state == 3 for s in later)])
    return table('Tick|Call|Previous end|In|Job|Signal|Out|Next start|Switch change|Interior|'
                 'Later Ready|Later Standby', lines)


def wake_table(runs):
    lines = []
    for run in runs:
        t = run['trace']
        found = defaultdict(list)
        counts = Counter()
        for r in fixed.sampled(run):
            if not r['sampled']:
                continue
            reads = t.reads(r['tick'])
            for k, a, b, _ in wait_spans(r, t):
                if k == 'quick join':
                    continue
                counts[k] += 1
                zero = r['mk'][0][0]
                for length, left, first, last, right, n, source, reason in wake_sequences(reads, a, b):
                    found[k].append((length, r['tick'], b-a, left-zero, first-zero,
                                     last-zero, right-zero, n, source, reason))
        for kind in ('acquire', 'join semaphore'):
            seq = found[kind]
            if not seq:
                lines.append([run['label'], kind, counts[kind], 0] + ['–']*11)
                continue
            length, tick, elapsed, a, x, y, b, n, source, reason = max(seq)
            lines.append([run['label'], kind, counts[kind], len(seq), tick, us(elapsed), reason,
                          us(a), us(x), us(y), us(b), source, n, us(length), us(b-a)])
    return table('Run|Wait|Calls|Sequences|Tick|Wall|Reason|Waiting start|First Ready end|Last Ready start|'
                 'Next|Source|Ready reads|Separation|Envelope', lines)


def disposal(runs):
    lines = []
    for run in runs:
        group = run['rows']['cleanup']
        for action in ('hold', 'reject_early', 'discard', 'retire', 'tick'):
            rows = [r for r in group if r['action'] == action]
            if not rows:
                continue
            others = []
            for r in rows:
                a, b = r['mk'][8], r['mk'][9]
                items = [s for s in r['parts']['DeleteItem'] if a[1] < s.first <= s.last < b[0]]
                others.append((sum(s.last-s.first for s in items), len(items), r))
            peak, _, r = max(others, key=lambda x: (x[0], x[2]['cost']['dispose']))
            lines.append([run['label'], action, len(rows), sum(n for _, n, _ in others),
                          dist([v for v, _, _ in others], (50, 95, 100)), r['tick'],
                          us(r['cost']['dispose']), r['delete_cycles'], r['delete_switches'],
                          us(max(x['cost']['late'] for x in rows)), us(max(x['cost']['deferred'] for x in rows))])
    return table('Run|Action|Steps|Interior items|Interior wall p50 / p95 / max|Tick|Queue|'
                 'Sentinel cycles|Switches|Max late|Max deferred', lines)


def debt_tables(runs):
    tests, missed, physics = [], [], []
    for run in runs:
        rows = fixed.sampled(run)
        values = [budget(r['cost']) for r in rows]
        counts = [sum(v[key] > 8*LIMIT for v in values) for key in values[0]]
        tests.append([run['label'], len(rows), *counts])
        if run is runs[0]:
            continue
        for v, r in zip(values, rows, strict=True):
            if v['eighth'] > 8*LIMIT:
                c = r['cost']
                key = max([*SCENE, *WINDOW], key=lambda k: c[k])
                missed.append([r['tick'], previous.position(r), us(c['full']), us(c['project']),
                               us(c['scene']), us(c['window']), key, us(c[key]),
                               *[f'{(8*LIMIT-v[k])/80:.4f}' for k in
                                 ('eighth', 'eighth_no_sync', 'eighth_no_3d')]])
                physics.append([r['tick'], *(us(c[k]) for k in ('step_3d', 'Solve', 'main_body', 'Acquire',
                                'acquire_body', 'Reclaim', 'waits', 'PostSolve', 'step_2d', 'transition')),
                                r['server_switches'], r['server_cycles'], r['pool_cycles']])
    return dict(
        debt=table('Set|N|Actual|Wider|Free sync|Free 3D|Free project|Free window|Scene|Window|'
                   'Eighth|Eighth free sync|Eighth free 3D|Eighth free window|Eighth wider', tests),
        misses=table('Tick|Position|Full|Project|Scene|Window|Largest|Wall|Eighth margin|'
                     'Free sync margin|Free 3D margin', missed),
        physics=table('Tick|3D|Update|Main bodies|Acquire|With worker body|Reclaim|Join waits|'
                      'Post|2D|Transition|Switches|Main cycles|Pool cycles', physics))


def tables():
    c = read('C')
    verify_build(c)
    known, pulses = stopped(c)
    outside = cohorts(c)
    outside['states'] = state_stats(outside)
    return {**controls(c, known, pulses), **inventory([c]), **outcomes(c), 'resources': resources(c),
            **cascade(c), **long_calls(outside), 'stages': stages(outside), 'peaks': focussed(outside),
            'submissions': submission_table(outside), 'carried': carried(outside),
            **job_tables([outside]), **observations([outside]), 'wakes': wake_table([outside]),
            'edges': edge_table(outside), 'disposal': disposal([outside]), **debt_tables([c, outside])}


def section(key, value):
    return f'<!-- ownership:{key} -->\n{value}\n<!-- /ownership -->'


def check_doc(result, text):
    markers = re.findall(r'<!-- ownership:([a-z]+) -->', text)
    require(sorted(markers) == sorted(result) and text.count('<!-- /ownership -->') == len(result),
            'Missing or duplicate ownership tables')
    for key, value in result.items():
        require(text.count(section(key, value)) == 1, 'Stale ownership table ' + key)
    return len(result)


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('mode', choices=('check', 'report', 'inspect', 'lock'))
    parser.add_argument('capture', nargs='?', choices=tuple(CAPTURES))
    parser.add_argument('--tick', type=int)
    parser.add_argument('--job', type=int)
    parser.add_argument('--reads', action='store_true', help='Include all 13 query lanes, one tick only')
    args = parser.parse_args(argv)
    try:
        if args.mode == 'lock':
            if args.capture or args.tick is not None or args.job is not None:
                parser.error('lock takes only --reads')
            print(json.dumps(lock_view(read('C'), args.reads), indent=2))
        elif args.mode == 'inspect':
            if not args.capture or args.tick is None:
                parser.error('Choose a capture and --tick')
            run = read(args.capture)
            print(json.dumps(inspect(run, args.tick, job=args.job, reads=args.reads), indent=2))
        else:
            if args.capture or args.tick is not None or args.reads or args.job is not None:
                parser.error('Capture, --tick, --job and --reads are for inspect')
            result = tables()
            if args.mode == 'check':
                n = check_doc(result, DOCUMENT.read_text(encoding='utf-8'))
                print(f'Verified {n} tables. Calibration rejected, no A/B. M2 remains at 1/2.')
            else:
                print('\n\n'.join(section(key, value) for key, value in result.items()))
    except (OSError, KeyError, ValueError, IndexError, TypeError, struct.error) as error:
        print(f'FAIL {error}', file=sys.stderr)
        return 1
    return 0


if __name__ == '__main__':
    sys.exit(main())
