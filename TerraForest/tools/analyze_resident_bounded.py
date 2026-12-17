# SPDX-License-Identifier: 0BSD
"""Check the retained M2 collision experiment offline. Never launch Godot or score a route."""
import argparse
import math
import sys
from functools import partial

import analyze_resident_first_use as clock
import analyze_resident_rig as rig
import analyze_resident_workload as load
from analyze_resident_display import ASSETS
from analyze_resident_recovery import BASE, load_manifest, payload, require
from retained_artifacts import Store, verify

DOC = clock.HERE/'docs/RUNTIME_M2_BOUNDED_COLLISION.md'
SCENES = (rig.FIXTURE, rig.CROWD, load.SCENE)
RUNS = ('M1', 'P1', 'P2', 'M2')
BONES = {'Hips': ('pelvis', 0), 'Spine2': ('torso', .17), 'Head': ('head', .105)}
for side, suffix in (('Left', '_l'), ('Right', '_r')):
    for name, part, radius in [('Arm', 'upper_arm', .057), ('ForeArm', 'forearm', .045),
                               ('Hand', 'hand', .042), ('UpLeg', 'thigh', .088),
                               ('Leg', 'shin', .062), ('Foot', 'foot', .053)]:
        BONES[side+name] = part+suffix, radius


def recipe(bone, sizes):
    part, radius = BONES[bone]
    x, y, z = sizes[part]
    require(all(math.isfinite(a) and a > 0 for a in (x, y, z)), 'Invalid source extent')
    if part == 'pelvis':
        return 'box', (.28, .21, .22)
    if part.startswith(('torso', 'hand_', 'foot_')):
        return 'box', (min(x, 2*radius), y, min(z, 2*radius))
    radius = min(radius, .5*x, .5*z)
    return 'capsule', (radius, max(y, 2*radius+.005))


def geometry(records, shortened, *, sizes):
    required = {'Physical_'+key for key in BONES}
    if shortened:
        required.remove(rig.GRIP[0])
    require(len(records) == len(required) and {r[0] for r in records} == required and
            records[0][0] == 'Physical_Hips', 'Changed membership')
    layout = {}
    for i, (name, bone, pose, joint, children, groups) in enumerate(records):
        rig.vectors(pose, 12)
        require(0 <= bone < 59 and bone not in layout and (joint != 0) == (i > 0) and
                len(children) == 1 and not groups, 'Expected one shape per member')
        local, margin, spec, disabled = children[0]
        kind, dims = recipe(name[9:], sizes)
        require(not disabled and abs(margin-.003) < 1e-8 and
                rig.vectors(local, 4) == [(0,0,0), (1,0,0), (0,1,0), (0,0,1)] and
                spec[0] == kind and len(spec) == len(dims)+1 and
                all(abs(a-b) < 1e-7 for a, b in zip(spec[1:], dims, strict=True)),
                'Changed primitive, frame, margin or dimensions')
        layout[bone] = 1
    return layout, 0


def profile(world, prepared, delivered, members):
    first, collision = world['first'], world['collision']
    clock.complete(first, delivered)
    clock.queues(collision, 0, 0, 0)
    p = first['primitive']
    require(not p['invalid'] and (p['prepared'], p['deliveries'], p['members']) ==
            (prepared, delivered, members) and p['resources'] == (15 if prepared else 0)
            and (p['compiled_us'] > 0) == bool(prepared), 'Missing preparation or validation')
    require(collision['physics_owner'] and not any(collision[k] for k in (
        'requests', 'prepared', 'templates', 'fallback', 'fitted_bodies', 'queries', 'bound',
        'source_vertices', 'selected', 'rest_batches', 'preallocated', 'shapes', 'points',
        'stale', 'wrong_source', 'rejected', 'rejected_threads')), 'Unexpected hull path')
    r = world['recovery']
    require(r['attached'] == r['retired'] == delivered and
            not any(r[k] for k in ('ambiguous', 'clipped', 'incomplete', 'invalid', 'exhausted')),
            'Unbalanced or incomplete contacts')


def fixed(log, mode):
    hits = payload(log, 'SHAPE_CHECK ')
    require(set(hits['sizes']) == {p for p, _ in BONES.values()} and
            [t for t, _, _ in hits['picks']] == [0,56,111,112,129,159] and
            all(load.SHA.fullmatch(root) and len(rows) == 24 for _, root, rows in hits['picks']),
            'Lost admission witness')
    if mode == 'M':
        return rig.fixed(log, mode), hits
    x, f = clock.read_pair(log, 'F')
    proof = payload(log, 'RIG_TRACES ')
    rig.check_trace(x, f, proof, geometry=partial(geometry, sizes=hits['sizes']))
    require(not proof['exact'] and 'placements' in proof and len(f['worlds']) == 3,
            'Missing bounded trace')
    for i, z in enumerate(f['worlds']):
        clock.timeline(z['timeline'], 2+sum(rig.LENGTHS[:i]), rig.LENGTHS[i])
        profile(z, (5,7,3)[i], (2,4,0)[i], (30,59,0)[i])
        s = rig.bound(z['first'])
        require(s['registered'] == (2,2,1)[i] and s['consumed'] == 2 and
                s['misses'] == (0,5,0)[i] and s['placed'] == (2,0,0)[i] and
                s['clip_bindings'] == s['policy_reads'] == (2,7,1)[i] and s['joints'] == 15,
                'Changed model or admission')
    return (x, f, proof), hits


def grid(world):
    full = world['full']
    ticks = [0,60,180,287,289,292] if full else [0,112,287,288,290] if world['n'] == 1 else []
    require([p[0] for p in world['probes']] == ticks, 'Missing target window')
    for t, origin, readings, active, anchors in world['probes']:
        count = (14 if t == 289 else 12) if full else int(t >= load.STEPS)
        require(len(origin) == 3 and all(map(math.isfinite, origin)) and
                len(active) == len(set(active)) == count and len(readings) == (45 if full else 24),
                'Changed target grid')
        if full:
            rig.vectors(anchors, count*3)
        else:
            require(not anchors, 'Unexpected corpse samples')
        for surface, body in readings:
            require((not surface or (len(surface) == 5 and surface[0] in [0,*active] and
                     surface[1] in {p for p, _ in BONES.values()} and all(map(math.isfinite, surface[2:]))))
                    and (not body or (len(body) == 6 and body[0] in active and 0 <= body[1] < 59
                         and body[2] >= 0 and all(map(math.isfinite, body[3:])))), 'Invalid ray result')


def read(log, scene, mode, stage):
    if scene == rig.FIXTURE:
        return fixed(log, mode)
    if scene == rig.CROWD:
        data = rig.crowded(log, mode)
        if mode == 'P':
            for i, z in enumerate(data['worlds']):
                profile(z, 15+6*i, 6*i, 81*i)
        return data, None
    data = payload(log, 'WORKLOAD_RESULT ')
    require('WORKLOAD_CHECK passed=true' in log and data['qpc'] > 0 and
            data['workers'] == 12 and data['section'] == rig.SECTION, 'Incomplete encounter')
    tick, signatures = 2, []
    for i, (z, case) in enumerate(zip(data['worlds'], load.CASES, strict=True)):
        signatures.append(load.validate_world(z, case, tick, primitives=mode == 'P'))
        tick += len(z['times'])
        if mode == 'P':
            deaths = z['owner']['deaths']
            profile(z, (0,3,8,20,32)[i], deaths, deaths*15)
        if stage != 'controls':
            grid(z)
    return data, signatures


def series(stage):
    root = BASE.parent/'retained_artifacts'
    archive = load_manifest(root/f'resident-bounded-{stage}-20261217.archive.json')
    meta = archive['provenance']
    require((meta['owner'], meta['base'], meta['scored']) == ('resident-bounded', 'a191b70c', False),
            'Changed owner or scored attempt')
    verify(archive, Store(root/'chunks'))
    members = {x['path']: x['sha256'] for x in archive['files']}
    scenes = SCENES if stage != 'targets' else (load.SCENE,)
    order = 'MPPM' if stage == 'owner' else 'MM'
    plan = [(scene, mode) for scene in scenes for mode in order]
    runs = {scene: [] for scene in scenes}
    pin, ids = None, []
    for (scene, mode), entry in zip(plan, meta['captures'], strict=True):
        stamp = entry[0]
        require(members[f'reports/checks/{stamp}/run.json'] == entry[1], 'Untracked launch')
        previous = ids[-len(runs[scene]):] if runs[scene] else []
        key, log = rig.qualify(entry, mode, previous, scene=scene, survey=True)
        if pin is None:
            pin = key
            sources = {k: key[1]['sources'][k] for k in ASSETS}
            clock.pinned(key[1], {**members, **sources})
        require(key == pin and key[1]['logical'] == 12 and
                ('addons/characters/runtime/resident_primitive_shapes.gd' in key[1]['resident']) ==
                (stage == 'owner'), 'Input drift')
        runs[scene].append(read(log, scene, mode, stage))
        ids.append(stamp)
    return runs, ids, (pin[0], pin[1]['engine'], sources)


def compare(controls, targets, owner):
    for scene in SCENES:
        baseline, bounded = owner[scene][:2]
        same = [*controls[scene], *targets.get(scene, []), owner[scene][-1]]
        for ref, trials in [(baseline, same), (bounded, [owner[scene][2]])]:
            for trial in trials:
                if scene == rig.FIXTURE:
                    rig.identical(ref[0], trial[0])
                    require(ref[1] == trial[1], 'Changed fixed rays')
                elif scene == rig.CROWD:
                    rig.compare_crowds(ref[0], trial[0], True)
                else:
                    require(ref[0]['qpc'] == trial[0]['qpc'] and ref[1] == trial[1],
                            'Changed encounter work, state, contacts, save or timing source')
                    for a, b in zip(ref[0]['worlds'], trial[0]['worlds'], strict=True):
                        require('probes' not in b or a['probes'] == b['probes'], 'Changed target repeat')
        a, b = baseline[0], bounded[0]
        if scene == rig.FIXTURE:
            rig.independent(a, b, primitives=True)
            require(baseline[1] == bounded[1], 'Changed source or fixed live selection')
        elif scene == rig.CROWD:
            rig.compare_crowds(a, b, False)
        else:
            require(a['qpc'] == b['qpc'], 'Different step clock')
            for left, right in zip(a['worlds'], b['worlds'], strict=True):
                require(left['owner'] == right['owner'] and
                        all(x[:2] == y[:2] and x[3] == y[3] for x, y in
                            zip(left['probes'], right['probes'], strict=True)), 'Changed roster or rays')


def differences(a, b):
    return [i for i, (x, y) in enumerate(zip(a, b, strict=True)) if x != y]


def motion_rows(m, p):
    rows = []
    for case, a, b in zip(rig.SCENARIOS, m['records'], p['records'], strict=True):
        left, right = a['frames'], b['frames']
        points = []
        for record in (a, b):
            layout = {x[1]: len(x[4]) for x in record['geometry']}
            points.append([len(rig.packet(row[2], layout)) for row in record['frames'] if not row[4]])
        require([r[4] for r in left] == [r[4] for r in right], 'Changed holds')
        centre, linear, angle = rig.motion(left, right)
        changes = [sum(x[k] != y[k] for x, y in zip(left, right, strict=True)) for k in (0,1,2,3)]
        supports = sum(rig.decision(x[3]) != rig.decision(y[3])
                       for x, y in zip(left, right, strict=True))
        rows.append([case, len(left), rig.joined(r[0] for r in points), rig.joined(map(sum, points)),
                     *changes, supports, f'{centre[0]*1000:.1f}', f'{linear:.2f}', f'{angle:.2f}'])
    return rows


def hit_changes(pairs, channel):
    # Report changed identity separately from a different child shape on the same body.
    hits = [(a[channel], b[channel]) for a, b in pairs]
    lost = sum(bool(a) and not b for a, b in hits)
    new = sum(bool(b) and not a for a, b in hits)
    switched = sum(a[:2] != b[:2] for a, b in hits if a and b)
    moved = [math.dist(a[-3:], b[-3:]) for a, b in hits if a and a[:2] == b[:2]]
    return [sum(bool(a) for a, _ in hits), sum(bool(b) for _, b in hits), lost, new, switched,
            lost+new+switched, f'{max(moved, default=0)*1000:.1f}']


def play_tables(owner):
    fixed_m, fixed_p = [r[0] for r in owner[rig.FIXTURE][:2]]
    m, p = [r[0] for r in owner[load.SCENE][:2]]
    motions = motion_rows(fixed_m[2], fixed_p[2])
    state, shots, operations, anchors = [], [], [], []
    for label, a, b in zip(load.LABELS, m['worlds'], p['worlds'], strict=True):
        shift = load.RAMP if a['full'] else 0
        left, right = a['work'], b['work']
        def mismatch(k):
            return differences([x[k] for x in left], [y[k] for y in right])
        live, damage = mismatch(2), mismatch(10)
        state.append([label, len(left), len(live), live[0]-shift if live else '–',
                      len(mismatch(4)), len(mismatch(6)), damage[0]-shift if damage else '–',
                      rig.joined(x[-2][10] for x in (left,right)), int(a['save'] != b['save'])])
        for mode, world in [('M', a), ('P', b)]:
            work = [row for _, row in load.pursuit(world)]
            sums = [sum((x[1] or [0]*12)[k] for x in work) for k in (0,1,2,9,10,11)]
            operations.append([label, mode, *sums, sum(x[5] for x in work),
                               sum(x[3][1] for x in work), sum(x[3] == [180,0] for x in work)])
        if not a['probes']:
            continue
        groups = [('12 on floor', (0,60,180,287,289,292))] if a['full'] else [
            ('Living', (0,112,287)), ('After death', (288,290))]
        for group, ticks in groups:
            rays = [(l, r) for x, y in zip(a['probes'], b['probes'], strict=True) if x[0] in ticks
                    for l, r in zip(x[2], y[2], strict=True)]
            for k, kind in enumerate(('Surface', 'Physical')):
                shots.append([group, kind, len(rays), *hit_changes(rays, k)])
        if a['full']:
            for x, y in zip(a['probes'], b['probes'], strict=True):
                dist = [math.dist(i, j) for i, j in zip(rig.vectors(x[4]), rig.vectors(y[4]), strict=True)]
                anchors.append([x[0], len(x[3]), *(f'{max(dist[k::3])*1000:.1f}' for k in range(3))])
    crowd = [r[0]['worlds'][1] for r in owner[rig.CROWD][:2]]
    saved = []
    for kind, a, b in [('Saved six', *crowd), ('Twelve and turnover', m['worlds'][-1], p['worlds'][-1])]:
        work = list(zip(a['work'], b['work'], strict=True))
        saved.append([kind, rig.joined(z['recovery']['points'] for z in (a,b)),
                      rig.joined(z['recovery']['packet_peak'] for z in (a,b)),
                      *(sum(x[k] != y[k] for x, y in work if len(x)>1) for k in (3,4,6))])
    gap = rig.changed(*(rig.raw(x[2]['input']) for x in (fixed_m, fixed_p)))
    return {
        'states': rig.table(['Room','Steps','Live Δ','First live Δ','Pose Δ','Contact Δ',
                             'First damage Δ','Damage M / P','Save Δ'], state),
        'ops': rig.table(['Room','Mode','Turns','Slides','Route','Moves','Rays','Sweeps',
                          'Points','Awake member-steps','All 180 asleep'], operations),
        'motion': rig.table(['Case','Steps','First points','Fresh points','Motion Δ','Sleep Δ','Packet Δ',
                             'Review Δ','Choice Δ','mm','m/s','rad/s'], motions),
        'hits': rig.table(['Grid','Channel','Rays','M hits','P hits','Lost','New','Switched',
                           'Changed','Max same mm'], shots),
        'anchors': rig.table(['Step','Bodies','Hips mm','Spine mm','Head mm'], anchors),
        'saved': rig.table(['Window','Points','Packet peak','Awake count Δ','Pose Δ','Contacts Δ'], saved),
        'bytes': f'The 1,328-byte native snapshot changed in {gap:,} byte positions.'
    }


def timing(rows, hz):
    return load.distribution(rows, hz)[:-1]


def windows(crowd, rooms):
    bare, loaded = [z['times'] for z in crowd['worlds']]
    yield '13 living', bare[:288]
    yield '13 during recovery', loaded[:576]
    yield '13 + six restored', loaded[576:864]
    for name, z in zip(load.LABELS, rooms['worlds'], strict=True):
        yield name, [t for t, _ in load.pursuit(z)]
    full = rooms['worlds'][-1]['times']
    yield 'Six death pairs', full[:6]
    yield 'Eight arrival pairs', full[7:15]


def event_costs(owner):
    rows = []
    for tag, pair, station, encounter in zip(RUNS, *(owner[s] for s in SCENES), strict=True):
        x, f, _ = pair[0]
        crowd = station[0]
        rooms = encounter[0]['worlds']
        top = max((clock.span(row), i, j) for i, w in enumerate(crowd['worlds'])
                  for j, row in enumerate(w['times']))
        _, world, at = top
        require(x['qpc'] == crowd['qpc'] == encounter[0]['qpc'], 'Mixed clocks')
        points = [('Cold', f['worlds'][0]['timeline'][3]),
                  ('Death', f['worlds'][0]['timeline'][115]),
                  ('Six burst', rooms[2]['times'][-6]),
                  ('Full return', rooms[-1]['times'][-5]),
                  (f'Crowd {world}/{at}', crowd['worlds'][world]['times'][at])]
        for label, row in points:
            rows.append([label, tag, clock.ms(clock.span(row), x['qpc']),
                         *rig.split_times([row], x['qpc']), clock.cpu([clock.step_cost(row)])])
    return rig.table(['Event','Run','Total','Entry','Deferred','Timers','Late','Engine','Receipt','CPU'], rows)


def costs(controls, targets, owner):
    totals, steady, first, events, cpu, memory, service, death = [], [], [], [], [], [], [], []
    for scene, family in zip(SCENES, ('First', 'Crowd', 'Survey'), strict=True):
        runs = [*controls[scene], *targets.get(scene, []), *owner[scene]]
        for tag, (sample, _) in zip(['C1','C2',*(['T1','T2'] if scene == load.SCENE else []), *RUNS],
                                    runs, strict=True):
            fixed_run = scene == rig.FIXTURE
            data = sample[1] if fixed_run else sample
            worlds = data['worlds']
            hz = sample[0]['qpc'] if fixed_run else data['qpc']
            times = [z['timeline' if fixed_run else 'times'] for z in worlds]
            rows = [r for part in times for r in part]
            totals.append([family, tag, *timing(rows, hz)])
            if fixed_run:
                live, pressure, _ = times
                a = data['sample']['activation']
                first.append([tag, *(clock.ms(clock.span(r), hz) for r in (
                    live[3], live[115], live[239], live[163], pressure[2], pressure[4],
                    pressure[16], pressure[28])), a['shape_fit_us'], a['activation_us']])
            if tag not in RUNS:
                continue
            if fixed_run:
                setup, drain, peaks = data['startup'], data['drain'], data['memory']
                tick_cost = list(sample[0]['costs'])
                for label, t, local in [('Single', live[115], tick_cost[112]),
                                        ('Dual', pressure[4], data['extra'][0]['steps'][2])]:
                    death.append([tag, label, clock.ms(clock.span(t), hz), clock.cpu([clock.step_cost(t)]),
                                  clock.totals([local])])
            else:
                setup = [z[k] for z in worlds for k in ('opened', 'bound')]
                drain = [z['drain'] for z in worlds]
                peaks = [p for z in worlds for p in z['peaks']]
                tick_cost = [r[0] for z in worlds for r in z['work']]
            measured = [clock.step_cost(r) for r in rows]
            cpu.append([family, tag, *(clock.ms(sum(r[0] for r in group), hz)
                        for group in (setup, measured, drain)), clock.cpu(measured), clock.cpu(setup+drain)])
            memory.append([family, tag, clock.totals(setup), clock.totals(tick_cost), clock.totals(drain),
                           f"{max(r[1] for r in peaks)/2**20:.2f} / {data['peak']/2**20:.2f}"])
            supply = [w['first']['supply'] for w in worlds]
            leases = [lease for z in worlds for _,lease,_ in z.get('requests', [])]
            service.append([family, tag, sum(s['misses'] for s in supply), sum(s['overruns'] for s in supply),
                            max(s['peak_us'] for s in supply), sum(x['draw_overruns'] for x in leases),
                            max((x['peak_draw_us'] for x in leases), default='–'),
                            sum(z['recovery']['collect_us'] for z in worlds),
                            sum(z['first'].get('primitive', {}).get('compiled_us', 0) for z in worlds)])
    for tag, (crowd, _), (rooms, _) in zip(RUNS, owner[rig.CROWD], owner[load.SCENE], strict=True):
        require(crowd['qpc'] == rooms['qpc'], 'Different process clocks')
        hz = rooms['qpc']
        for name, rows in windows(crowd, rooms):
            steady.append([name, tag, *timing(rows, hz)])
        for label, z in zip(load.LABELS[1:], rooms['worlds'][1:], strict=True):
            events.append([label, tag, clock.ms(z['bound'][0], hz),
                           *(clock.ms(clock.span(r), hz) for r in z['times'][-6:])])
    columns = ['Run','Steps','Over 3','Median','p95','p99','Max']
    return {
        'parts': event_costs(owner),
        'totals': rig.table(['Fixture',*columns], totals),
        'steady': rig.table(['Window',*columns], sorted(steady, key=lambda x:x[0])),
        'first': rig.table(['Run','Cold','Death','Publish','Retire','Warm','Dual','Edited','Replace',
                            'Fit µs','Activate µs'], first),
        'events': rig.table(['Room','Run','Initial bind','288','289','290','291','292','293'],
                            sorted(events, key=lambda x:x[0])),
        'cpu': rig.table(['Fixture','Run','Setup','Steps','Drain','Steps CPU','Setup + drain CPU'], cpu),
        'memory': rig.table(['Fixture','Run','Setup net','Sampled net','Drain net','Peaks MiB'], memory),
        'death': rig.table(['Run','Death','ms','Step CPU','Nested net'], death),
        'service': rig.table(['Fixture','Run','Reserve misses','Over 750','Peak','Lease over 750',
                              'Lease peak','Contact read','Compile'], service),
    }


def blockers(owner):
    failed = set()
    for scene, trials in owner.items():
        fixed_run = scene == rig.FIXTURE
        for reference, candidate in ((0,1), (3,2)):
            a, b = trials[reference][0], trials[candidate][0]
            sample = b
            data = sample[1] if fixed_run else sample
            hz = sample[0]['qpc'] if fixed_run else data['qpc']
            for z in data['worlds']:
                if any(clock.exceeded(clock.span(r), hz) for r in z['timeline' if fixed_run else 'times']):
                    failed.add('3 ms')
                if z['first']['supply']['overruns'] or any(
                        lease['draw_overruns'] for _, lease, _ in z.get('requests', [])):
                    failed.add('750 µs')
            if fixed_run and (a[1]['ordered'] != b[1]['ordered'] or a[1]['restored'] != b[1]['restored']):
                failed.add('contacts')
            if scene == rig.CROWD:
                work = [d['worlds'][1]['work'][:-1] for d in (a, b)]
                if any(x[3:7] != y[3:7] for x, y in zip(*work, strict=True)):
                    failed.add('recovered physics')
            if scene == load.SCENE:
                for x, y in zip(a['worlds'], b['worlds'], strict=True):
                    if any(i[3:7] != j[3:7] for i, j in zip(x['work'], y['work'], strict=True)):
                        failed.add('encounter physics')
                    if x['save'] != y['save']:
                        failed.add('saves')
                    if any(l[2] != r[2] for l, r in zip(x['probes'], y['probes'], strict=True)):
                        failed.add('rays')
                    for i, j in zip(x['work'], y['work'], strict=True):
                        if i[2] != j[2]:
                            failed.add('living state')
                        if i[10] != j[10]:
                            failed.add('damage')
    return sorted(failed)


def report():
    trials = [series(stage) for stage in ('controls', 'targets', 'owner')]
    ids = [i for _, stamps, _ in trials for i in stamps]
    require(len(set(ids)) == len(ids) == 20 and ids == sorted(ids) and
            trials[0][2] == trials[1][2] == trials[2][2], 'Different engine, asset, sequence or reused run')
    batches = [runs for runs, _, _ in trials]
    compare(*batches)
    owner = batches[-1]
    return {**play_tables(owner), **costs(*batches)}, ids, blockers(owner)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--check', action='store_true', help='Verify every published table and receipt')
    parser.add_argument('--require-pass', action='store_true', help='Exit 2 on a gameplay or budget failure')
    args = parser.parse_args()
    tables, ids, failed = report()
    sys.stdout.reconfigure(encoding='utf-8')
    if args.check:
        doc = DOC.read_text('utf-8')
        require(all(doc.count(value) == 1 for value in [*tables.values(), *ids]), 'Changed evidence')
        require(('**Reject P for normal play.**' in doc) == bool(failed), 'Stale decision')
    else:
        for title, table in tables.items():
            print(title, table, sep='\n')
    print('Verified 8 controls and 12 comparisons. No route scored.')
    print('Blocked by ' + ', '.join(failed) + '.' if failed else 'These tests alone cannot qualify routes.')
    if args.require_pass and failed:
        raise SystemExit(2)


if __name__ == '__main__':
    main()
