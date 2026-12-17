# SPDX-License-Identifier: 0BSD
"""Reproduce the evidence behind the physical contact requirements. No game launch."""
import argparse
from collections import defaultdict
from itertools import combinations
import json
import math
import sys

import analyze_resident_bounded as bounded
import analyze_resident_rig as rig
import analyze_rig_motion as motion
from analyze_resident_recovery import require

DOC = rig.HERE / 'docs/RUNTIME_M2_PHYSICAL_CONTACT.md'
EVIDENCE = rig.HERE / 'issues/zombie-ragdoll-stability/evidence'
CASES = ('flat', 'slope', 'stairs', 'rubble', 'corner', 'ledge', 'pile', 'severed', 'far_origin', 'ground_pile')
POSES = ['Zombie_Idle', 'Zombie_Walk_Drag_Right', 'Zombie_Attack_Both', 'Zombie_Crawl']
PHASES = dict(settled='settle', pushed='wake', lowered='lowered_support')
DIRECTIONS = ('(1.0, 0.0, 0.0)', '(0.0, 0.0, 1.0)', '(-1.0, 0.0, 0.0)', '(0.0, 0.0, -1.0)')
PUSH = ('physical_push_Spine2', 'physical_push_Head', 'physical_push_LeftLeg')


def read(name):
    return json.loads((EVIDENCE / f'queued-{name}.json').read_bytes())


def violations(sample, linear=12):
    limits = dict(linear=linear, angular=120, anchor_error=.080, radius=2.5)
    return [k for k, limit in limits.items() if not 0 <= sample[k] < limit]


def stress(data, names, hz):
    """Check coverage first, then recover the original failures from unrounded peaks."""
    require(tuple(c['case'] for c in data['cases']) == names, 'Changed stress case order')
    bad = []
    for c in data['cases']:
        name = c['case']
        n = 8 if name in ('pile', 'ground_pile') else 4
        require(c['hz'] == hz and c['support_drop_moved'] == n, 'Wrong tick rate or stranded actor')
        for field, phase in PHASES.items():
            row = c[field]
            stats = [d['stats'] for d in row['details']]
            require(row['phase'] == f'{name}_{phase}' and
                    [d['pose'] for d in row['details']] == POSES * (n // 4) and
                    all(row[k] is True for k in ('finite', 'joints', 'ccd')) and
                    row['bodies'] == 15*n and row['sleeping'] == sum(s['sleeping'] for s in stats) and
                    all(s['bodies'] == 15 and s['groups'] == 1 + (name == 'severed') and
                        0 <= s['sleeping'] <= 15 for s in stats), 'Lost a pose, member, chain or phase')
            # Only the initial falling stack uses the gravity and drop-height allowance.
            limit = math.sqrt(2*20*n*1.8) + 4 if (name, field) == ('pile', 'settled') else 12
            bad.extend((name, phase, key) for key in violations(row, limit))
            if field == 'settled' and row['sleeping'] != row['bodies']:
                bad.append((name, phase, 'sleeping'))
    require(len(bad) == data['failures'], 'Disagreement with recorded failure count')
    return bad


def xz(vector):
    x, y, z = map(float, vector.removeprefix('(').removesuffix(')').split(','))
    require(all(map(math.isfinite, (x, y, z))), 'Nonfinite position')
    return x, z


def walk(data):
    routes = data['routes']
    require(data['failures'] == 0 and tuple(r['direction'] for r in routes) == DIRECTIONS,
            'Incomplete walk')
    misses = []
    for r in routes:
        misses.append(math.dist(xz(r['end']), xz(r['target'])))
        require(misses[-1] < .2 and .1 < r['highest'] < math.inf and r['contacts'] > 0 and
                0 <= r['torso_speed'] < 3 and 0 <= r['corpse_peak_speed'] < 12 and
                0 <= r['anchor_error'] < .080 and 0 <= r['radius'] < 2.5, 'Failed crossing')
    return max(misses), max(r['torso_speed'] for r in routes)


def wakes(data):
    phases = [p + d for d in DIRECTIONS[:3] for p in ('walk_push_', 'after_walk_')]
    phases += ['land_on_corpse', 'loot_resume_under_player', 'after_landing']
    phases += ['explicit_wake_0', 'explicit_wake_1', 'explicit_wake_2', *PUSH]
    rows = data['rows']
    require(data['failures'] == 0 and [r['phase'] for r in rows] == phases and
            sum(r['corpse_contacts'] for r in rows) > 0 and
            data['final']['sleeping'] == data['final']['bodies'] == 15, 'Incomplete forest replay')
    for row in rows:
        first = row.get('immediate')
        require(first and first['finite'] and first['joints'] == 14 and
                row['finite'] and row['joints_intact'] and not violations(row) and
                all(0 <= first[k] <= row[k] for k in ('linear', 'angular', 'anchor_error', 'radius')),
                'Missing immediate sample or invalid motion')
        if row['phase'] in PUSH:
            require(.001 < row['displacement'] < math.inf and row['linear'] > .1, 'Missed physical push')
    return min(r['linear'] for r in rows if r['phase'] in PUSH)


def release_views():
    lab = rig.HERE / 'addons/characters/ZombieLab/validation'
    return [json.loads((lab / f'r4.ladder.{name}.final.json').read_bytes())
            for name in ('grip', 'collapse')]


def ladder(a, b):
    """The two historical release cameras share one physical trajectory at 240 Hz."""
    require(a['camera']['position'] != b['camera']['position'] and
            all(a[k] == b[k] for k in ('source_pose', 'source_glb_sha256', 'controller_sha256')) and
            a['source_pose']['traversal_state'] == 'ladder_climb' and
            a['source_pose']['animation_time'] >= .88 and a['inputs_valid'] and b['inputs_valid'],
            'Changed grip inputs or missing second view')
    rows = a['physics_samples']
    require(len(rows) == 2*839, 'Incomplete ladder release')
    for index, (left, right) in enumerate(zip(rows, b['physics_samples'], strict=True)):
        tick = 2 + index // 2
        require(left['tick'] == tick and left['hand'] == ('LeftHand', 'RightHand')[index % 2] and
                math.isclose(left['seconds_after_release'], tick/240, abs_tol=1e-10) and
                len(left['position']) == 3 and all(map(math.isfinite, left['position'])) and
                0 <= left['speed_mps'] < 12 and 0 <= left['angular_speed_radps'] < 120 and
                {k for k in left.keys() | right.keys() if left.get(k) != right.get(k)} <= {'screen_pixel'},
                'Different hand motion, timing or membership')
    peak = max(rows, key=lambda x: x['angular_speed_radps'])
    require(peak == a['peak'] and peak['hand'] == 'LeftHand', 'Lost release peak')
    return len(rows), peak['angular_speed_radps'], peak['seconds_after_release']


def history():
    matrix = read('pack-stress')
    require(not stress(matrix, CASES, 60), 'Failed packaged stress')
    cases = matrix['cases']
    failed = stress(read('30hz-unqualified'), ('pile', 'ground_pile', 'far_origin'), 30)
    require(failed == [('pile', 'settle', 'anchor_error'), ('pile', 'settle', 'sleeping'),
                       ('ground_pile', 'settle', 'anchor_error'), ('far_origin', 'settle', 'anchor_error')],
            'Lost low-rate negative control')
    error, speed = walk(read('walk'))
    peak = wakes(read('forest'))
    steps, angular, at = ladder(*release_views())
    missed = read('forest-missed-first-sample')
    spine = next(r for r in missed['rows'] if r['phase'] == PUSH[0])
    require(missed['failures'] == 1 and 'immediate' not in spine and spine['linear'] <= .1,
            'Lost late-sampling negative control')
    return rig.table(['Retained check', 'Coverage', 'Observed result'], [
        ['60 Hz stress', f'{len(cases)*len(PHASES)} phases',
         f'{max(c[k]["anchor_error"] for c in cases for k in PHASES)*1000:.3f} mm peak joint separation'],
        ['Support lowered', f'{sum(c["support_drop_moved"] for c in cases)} actors moved',
         f'{cases[6]["lowered"]["sleeping"]}/120 asleep in the drop pile at the end'],
        ['Walk', '4 crossings', f'{error*1000:.2f} mm worst horizontal miss, {speed:.3f} m/s peak torso speed'],
        ['Forest', '15 phases', f'{peak:.4f} m/s smallest physical push peak, 15/15 asleep at end'],
        ['Ladder release', f'{steps:,} hand samples per view', f'{angular:.4f} rad/s left hand at {at*1000:.2f} ms'],
        ['Late sampling', 'Missing initial read', f'{spine["linear"]:.4f} m/s recorded for Spine2'],
        ['30 Hz physics', '3 cases', f'{len(failed)} failures across separation and initial sleep']])


def diameter(points):
    require(len(points) >= 2 and all(len(p) == 3 and all(map(math.isfinite, p)) for p in points),
            'Incomplete feature')
    return max(math.dist(a, b) for a, b in combinations(points, 2))


def rigid_error(span):
    # Hausdorff error e changes the diameter by at most 2e per pose.
    # Comparing two poses with the same rigid piece gives span <= 4e.
    return span / 4


def feature_table(records):
    samples = defaultdict(list)
    reference = None
    for case, record in zip(rig.SCENARIOS, records, strict=True):
        parts = record['geometry']
        shortened = case == 'Hand removed'
        rig.parse_geometry(parts, shortened)
        slots = [(name, index, order) for name, index, _, _, _, order in parts]
        if reference is None:
            reference = slots
        require(slots == [s for s in reference if not (shortened and s[0] == rig.GRIP[0])],
                'Changed member or feature order')
        for name, _, _, _, shapes, order in parts:
            member = name.removeprefix('Physical_')
            for label, shape in zip(order or [''], shapes, strict=True):
                key = (member, label)
                samples[key].append((diameter(rig.shape_fields(shape))*1000, case))

    groups = defaultdict(list)
    for (member, label), poses in samples.items():
        require(len(poses) == 6 - (member == 'LeftHand'), 'Incomplete feature history')
        group = member.removeprefix('Left').removeprefix('Right')
        if group == 'Hand':
            group = 'Palm' if label == 'Palm' else 'Finger'
        low, high = min(poses), max(poses)
        live = [d for d, case in poses if case not in ('Reload', 'Hand removed')]
        require(len(live) == 4, 'Incomplete intact live controls')
        groups[group].append((high[0]-low[0], (member + ' ' + label).strip(),
                              low[1], high[1], max(live)-min(live)))
    require({k: len(v) for k, v in groups.items()} ==
            dict(Hips=1, Spine2=1, Head=1, Arm=2, ForeArm=2, Palm=2, Finger=30, UpLeg=2, Leg=2, Foot=2),
            'Unexpected layout')
    rows = []
    for group, values in groups.items():
        span, where, a, b, _ = max(values)
        bound = math.floor(rigid_error(span)*10000)/10000
        rows.append([group, len(values), f'{max(v[4] for v in values):.5f}',
                     f'{span:.5f}', where, f'{a} → {b}', f'{bound:.4f}'])
    return rig.table(['Group', 'Pieces', 'Live intact Δ mm', 'All Δ mm', 'Largest change',
                      'Shortest → longest', 'Error ≥ mm'], rows)


def retained():
    runs, _, _ = bounded.series('owner')
    m, p, p2, m2 = (run[0] for run in runs[rig.FIXTURE])
    rig.identical(m, m2)
    rig.identical(p, p2)
    rig.independent(m, p, primitives=True)
    records = m[2]['records']
    for original, reduced in zip(records, p[2]['records'], strict=True):
        a, b = original['frames'][0], reduced['frames'][0]
        require(not a[4] and not b[4] and a[0] != b[0] and a[2] != b[2],
                'Lost primitive first-solve counterexample')
    data = motion.collect(motion.source_record())
    rows = []
    for block, change in data['first'].items():
        def order(side):
            return ' → '.join('player' if i == -2 else str(i) for i in change[side]['order'])
        rows.append([block, change['tick'], change['slot'], order('a'), order('b'),
                     f'{change["mm"]:.6f}', data['original_changes'][block]['count']])
    activation = data['activation']
    require(activation['contacts'] == 2 and len(activation['changes']) == 3,
            'Lost the first-solve counterexample with matching contacts')
    return (feature_table(records),
            rig.table(['Block', 'Step', 'Slot', 'Original overlaps', 'Masked bodies removed',
                       'Position Δ mm', 'Steps with changed work'], rows))


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--check', action='store_true', help='Check the tables in the decision record')
    parser.add_argument('--checked-in-only', action='store_true', help='Use only checked-in historical summaries')
    args = parser.parse_args()
    tables = [history()]
    if not args.checked_in_only:
        tables.extend(retained())
    if args.check:
        document = DOC.read_text(encoding='utf-8')
        require(all(document.count(t) == 1 for t in tables), 'Changed physical contact evidence')
        print(f'Checked {len(tables)} historical table(s). No candidate or route qualified.')
    else:
        sys.stdout.reconfigure(encoding='utf-8')
        print(*tables, sep='\n\n')
