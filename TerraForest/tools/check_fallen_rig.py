# SPDX-License-Identifier: 0BSD
"""Offline design arithmetic for fallen R4 characters. No Godot or gameplay changes."""
import argparse
from collections import Counter
from itertools import product
import json
import math
from pathlib import Path
import re
import sys

ROOT = Path(__file__).resolve().parents[1]
DOC = ROOT / 'docs/RUNTIME_M2_FALLEN_RIG.md'
ACTOR = ROOT / 'addons/characters/runtime/zombie.gd'
# Physical order. Parent indices describe joints, not the damage or save hierarchy.
MEMBERS = ('Hips', 'Spine2', 'Head', 'LeftArm', 'LeftForeArm', 'LeftHand',
           'RightArm', 'RightForeArm', 'RightHand', 'LeftUpLeg', 'LeftLeg', 'LeftFoot',
           'RightUpLeg', 'RightLeg', 'RightFoot')
PARENT = (-1, 0, 1, 1, 3, 4, 1, 6, 7, 0, 9, 10, 0, 12, 13)
GRAMS = (10000, 19000, 4500, 2200, 1500, 750, 2200, 1500, 750, 7000, 3200, 1250, 7000, 3200, 1250)
HANDS = (5, 8)
# Preserve three bend levels and keep the thumb and palm separate.
PAIRS = (('Index', 'Middle'), ('Ring', 'Pinky'))
GROUPS = (('Palm',), ('Thumb1',), ('Thumb2',), ('Thumb3',),
          *(tuple(d+str(k) for d in pair) for pair in PAIRS for k in (1, 2, 3)))


def require(ok, message):
    if not ok:
        raise ValueError(message)


def check_definition(source):
    """Compare with the authored R4 anatomy, including its physical mass overrides."""
    header = re.search(r'(?m)^const PARTS\s*:=\s*', source)
    require(header, 'Missing R4 anatomy')
    parts, _ = json.JSONDecoder().raw_decode(source, header.end())
    require(tuple(part['bone'] for part in parts.values()) == MEMBERS[1:], 'Different R4 parts or order')
    # The damage tree has no hips. The upper legs attach physically to the pelvis.
    for i, part in enumerate(parts.values(), start=1):
        parent = parts[part['parent']]['bone'] if part['parent'] else None
        expected = MEMBERS[PARENT[i]] if i > 1 else None
        if i in (9, 12):
            expected = 'Spine2'
        require(parent == expected, 'Changed branch for '+MEMBERS[i])
    pelvis = re.search(r'physical\.mass\s*=\s*([\d.]+) if pelvis else float\(PARTS\[part\].mass\)', source)
    ends = re.search(r'physical\.mass\s*=\s*([\d.]+) if part\.begins_with\("foot"\) else ([\d.]+)', source)
    require(pelvis and ends, 'Review R4 mass overrides')
    masses = [float(pelvis[1])]
    for key, part in parts.items():
        mass = part['mass']
        if key.startswith('foot'):
            mass = float(ends[1])
        elif key.startswith('hand'):
            mass = float(ends[2])
        masses.append(mass)
    require(tuple(m*1000 for m in masses) == GRAMS, 'Different R4 physical mass')


def order(labels):
    """Map old indices to proposed physical slots by name. Never assume a shared palm ID."""
    mapping = {tag: index for index, group in enumerate(GROUPS) for tag in group}
    require(len(labels) == len(set(labels)) == 16 and set(labels) == set(mapping), 'Wrong hand layout')
    return tuple(mapping[name] for name in labels)


def partition(cuts):
    """Mark the incoming edges removed at cuts, in any input order."""
    cuts = tuple(cuts)
    require(len(cuts) == len(set(cuts)) and set(cuts) <= set(range(2, 15)), 'Illegal cut set')
    owners = [0]
    for child in range(1, 15):
        owners.append(child if child in cuts else owners[PARENT[child]])
    return tuple(owners)


def count(members):
    require(members and len(set(members)) == len(members) and set(members) <= set(range(15)),
            'Empty, repeated or unknown member')
    roots = [i for i in members if PARENT[i] not in members]
    require(len(roots) == 1, 'Disconnected component')
    shapes = sum(len(GROUPS) if i in HANDS else 1 for i in members)
    return len(members), len(members)-1, shapes, sum(GRAMS[i] for i in members)


def check_cuts():
    # A distal cut may precede a proximal one. Enumerate partitions, not action permutations.
    retained = set()
    for bits in range(1 << 13):
        cuts = [i for i in range(2, 15) if bits & (1 << (i-2))]
        owners = partition(cuts)
        components = {k: [i for i, owner in enumerate(owners) if owner == k] for k in (0, *cuts)}
        retained.add(tuple(components[0]))
        totals = tuple(map(sum, zip(*(count(c) for c in components.values()), strict=True)))
        require(totals == (15, 14-len(cuts), 33, 65300), 'Lost a component or added a joint')
    require(len(retained) == 512, 'Wrong number of attached masks')
    return len(retained)


def table(columns, rows):
    def line(values):
        require(len(columns) == len(values), 'Missing field')
        return '| ' + ' | '.join(map(str, values)) + ' |'
    return '\n'.join([line(columns), line(['---']*len(columns)), *map(line, rows)])


def inventory():
    check_cuts()
    members, joints, shapes, _ = count(range(15))
    old = 13+2*sum(map(len, GROUPS))
    loads = [('Intact', 1), ('Two new deaths', 2), ('Pile', 8), ('Retained', 12),
             ('Turnover peak', 14), ('2× turnover', 28), ('4× turnover', 56)]
    return table(['Load', 'Bodies', 'Joints', 'Current pieces', 'Proposed pieces', 'Removed'],
                 [[name, n*members, n*joints, n*old, n*shapes, n*(old-shapes)] for name, n in loads])


def dot(a, b):
    return a[0]*b[0]+a[1]*b[1]+a[2]*b[2]


# The 26 nonzero cube directions choose endpoints. A larger set certifies
# a lower bound. Testing more directions can strengthen the bound, never reverse it.
AXES = tuple(p for p in product(range(-2, 3), repeat=3) if math.gcd(*p) == 1)
UNITS = tuple(tuple(x/math.hypot(*p) for x in p) for p in AXES)


def clearance(point, supports):
    """Distance from a point to a union is the minimum over its convex pieces."""
    return min(max(0., max(dot(point, d)-h for d, h in zip(UNITS, planes, strict=True)))
               for planes in supports)


def added_reach(a, b):
    """Upper bound in metres on the distance added by convexifying one pair."""
    # Distance to a convex set is convex. The worst distance from a point in
    # one hull to the other occurs at a vertex. The nearest vertex in that
    # other hull is a conservative replacement for the nearest hull point.
    def directed(x, y):
        return max(min(math.dist(v, w) for w in y) for v in x)
    ab, ba = directed(a, b), directed(b, a)
    return ab*ba/(ab+ba) if ab and ba else 0.


def bridge(clouds):
    """Find a material point added by a proposed convex pair. No collision solver."""
    order(clouds)
    supports = {name: tuple(max(dot(v, d) for v in group) for d in UNITS)
                for name, group in clouds.items()}
    best = (0.,)
    for pair in GROUPS:
        if len(pair) != 2:
            continue
        for axis in AXES:
            if max(map(abs, axis)) > 1:
                continue
            x, y = [max(clouds[name], key=lambda v: dot(v, axis)) for name in pair]
            midpoint = tuple((u+v)*.5 for u, v in zip(x, y, strict=True))
            best = max(best, (clearance(midpoint, supports.values()), pair, axis))
    return best


def world(pose, point):
    return tuple(pose[0][i]+sum(v*axis[i] for v, axis in zip(point, pose[1:4], strict=True))
                 for i in range(3))


def witnesses(parts, rig):
    """Choose one material point either side of each pin before looking at later motion."""
    indices = [MEMBERS.index(m[0].removeprefix('Physical_')) for m in parts]
    initial = [rig.vectors(m[2], 12) for m in parts]
    clouds = [[v for shape in m[4] for v in rig.shape_fields(shape)] for m in parts]
    for i, index in enumerate(indices):
        if index == 0:
            continue
        parent = indices.index(PARENT[index])
        pin = initial[i][4]
        pivot = world(initial[i][8:], pin)
        a, b = initial[parent][8:], initial[i][8:]
        x = max(clouds[parent], key=lambda v: math.dist(world(a, v), pivot))
        y = max(clouds[i], key=lambda v: math.dist(v, pin))
        yield parent, i, x, y, math.dist(world(a, x), world(b, y)), MEMBERS[index]


def locked_error(points, poses):
    for parent, child, x, y, d, name in points:
        moved = math.dist(world(poses[6*parent:6*parent+4], x), world(poses[6*child:6*child+4], y))
        yield name, abs(moved-d)*500  # Half the change in distance, in millimetres.


def bounds(records):
    import analyze_resident_rig as rig
    peaks = {}
    for case, record in zip(rig.SCENARIOS, records, strict=True):
        parts = record['geometry']
        points = list(witnesses(parts, rig))
        for i, (state, _, _, _, held, _) in enumerate(record['frames']):
            if held:
                continue
            for name, mm in locked_error(points, rig.vectors(state, len(parts)*6)):
                family = name.removeprefix('Left').removeprefix('Right')
                peaks[family] = max(peaks.get(family, ()), (mm, case, i, name))
    require(len(peaks) == 8, 'Missing joint family')
    return table(['Locked child', 'Case', 'Frame offset', 'Error ≥ mm'],
                 [[name, case, i, f'{math.floor(mm*100)/100:.2f}'] for mm, case, i, name in peaks.values()])


def measure(records):
    """Count original deliveries. A changed grouping cannot predict a future impulse."""
    import analyze_resident_rig as rig
    rows = []
    for case, record in zip(rig.SCENARIOS, records, strict=True):
        parts = record['geometry']
        layout, _ = rig.parse_geometry(parts, case == 'Hand removed')
        expect = [m for m in MEMBERS if not (case == 'Hand removed' and m == 'LeftHand')]
        require([m[0].removeprefix('Physical_') for m in parts] == expect, 'Changed member order')
        hands = {}
        peak = (0.,)
        ceiling = 0.
        for name, bone, _, _, shapes, labels in parts:
            if name in rig.GRIP:
                hands[bone] = order(labels)
                clouds = {k: rig.shape_fields(v) for k, v in zip(labels, shapes, strict=True)}
                for pair in GROUPS:
                    if len(pair) == 2:
                        ceiling = max(ceiling, added_reach(*(clouds[k] for k in pair)))
                distance, pair, axis = bridge(clouds)
                peak = max(peak, (distance, name.removeprefix('Physical_'), pair, axis))
        contacts = Counter()
        for _, _, encoded, _, held, _ in record['frames']:
            if held:
                continue
            occurrences = {}
            for bone, item, _ in rig.packet(encoded, layout):
                if bone not in hands:
                    continue
                peer, child, other, *_ = rig.ENTRY.unpack(item)
                slot = hands[bone][child]
                contacts['external' if peer < 0 else 'self'] += 1
                occurrences.setdefault((bone, slot, peer, other), set()).add(child)
            contacts['shared'] += sum(len(keys) > 1 for keys in occurrences.values())
        distance, side, pair, axis = peak
        # Round down after a conservative numeric allowance in metres.
        mm = math.floor(max(0., distance-1.e-8)*1.e6)/1000
        high = math.ceil((ceiling+1.e-8)*1.e6)/1000
        require(mm <= high, 'Impossible reach interval')
        rows.append([case, contacts['external'], contacts['self'], contacts['shared'],
                     side+' '+'+'.join(pair), ','.join(map(str, axis)), f'{mm:.3f}–{high:.3f}'])
    require(sum(row[1] for row in rows) == 1047 and sum(row[2] for row in rows) == 313,
            'Original contact population changed')
    return table(['Case', 'External', 'Self', 'Shared keys', 'Bridge witness', 'Axis', 'Reach interval mm'], rows)


def retained():
    import analyze_resident_bounded as bounded
    import analyze_resident_rig as rig
    runs, _, _ = bounded.series('owner')
    a, b = [runs[rig.FIXTURE][i][0] for i in (0, 3)]
    rig.identical(a, b)
    left, right = [(measure(x[2]['records']), bounds(x[2]['records'])) for x in (a, b)]
    require(left == right, 'Different control evidence')
    return left


def pile_proof():
    """Additional local checks. The two large streams and their reader are archived together."""
    import analyze_resident_ankle as audit
    from check_resident_physics import MASSES
    require(tuple(m*1000 for m in MASSES) == GRAMS, 'Different pile mass definition')
    sources = (
        ('Ground', '20261220T090321085203Z', 1082, 'b57f1a1a31e14db8daf3e5640b65af7e058fae70a971dbcfd7b50f9d747e82ac'),
        ('Drop', '20261220T090045964438Z', 53, '831fcb06d7d9e0281a631e66c1c4b94c35a5d7172c286025d439b3683ca51b27'),
    )
    rows = []
    for case, stamp, steps, digest in sources:
        run, _ = audit.receipt(stamp)
        require(run['joint_solver'] == 'steam' and run['observed_sha256'] == digest, 'Different control')
        counts, slots, features, bodies = Counter(), Counter(), set(), {}
        peaks = {}
        for raw in audit.rows(stamp):
            _, step, label, p = audit.safety.key(raw)
            if label.startswith('geometry/'):
                slot = int(label[9:])
                _, (_, parts) = audit.value(raw, p)
                layout, _ = audit.rig.parse_geometry(parts, False)
                require(tuple(layout) == audit.BONES and audit.NAMES == MEMBERS and audit.PARENTS == PARENT,
                        'Unexpected layout')
                bodies[slot] = list(witnesses(parts, audit.rig))
            if not label.startswith('solve/') or step >= steps:
                continue
            slot = int(label[6:])
            require(slots[slot] == step, 'Missing pose')
            slots[slot] += 1
            floor = set()
            for bone, peer, child, _, _ in audit.manifold(*audit.packet(raw, p)):
                i = audit.BONES.index(bone)
                if peer == -1:
                    floor.add(i)
                if i not in HANDS:
                    continue
                require(0 <= child < 16 and (peer == -1 or 0 <= peer//128 < 8), 'Wrong peer')
                kind = 'floor' if peer == -1 else 'self' if peer//128 == slot else 'other'
                counts[kind] += 1
                if kind != 'self':
                    features.add((i, child))
                elif peer % 128 == audit.BONES[PARENT[PARENT[i]]]:
                    counts['upper'] += 1
            counts['alone'] += sum(i in floor and PARENT[i] not in floor for i in HANDS)
            for name, mm in locked_error(bodies[slot], audit.poses(raw, p)):
                family = name.removeprefix('Left').removeprefix('Right')
                peaks[family] = max(peaks.get(family, ()), (mm, name, slot, step))
        require(slots == dict.fromkeys(range(8), steps), 'Missing solves')
        if case == 'Ground':
            require(len(features) == 32 and counts == Counter(floor=246662, self=158469, other=49525,
                                                           upper=278, alone=1067), 'Changed hand contacts')
        row = [f'{case} `{stamp}`', f'{steps:,}']
        for part in ('Hand', 'Foot'):
            mm, name, slot, step = peaks[part]
            require(name == 'Right'+part, 'Different side')
            row.append(f'{math.floor(mm*100)/100:.2f} at slot {slot}, step {step}')
        rows.append(row)
    return table(['Original Steam recording', 'Complete steps', 'Wrist error ≥ mm', 'Ankle error ≥ mm'], rows)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--check', action='store_true', help='Verify the design tables')
    parser.add_argument('--retained', action='store_true', help='Also read the archived M controls')
    parser.add_argument('--piles', action='store_true', help='Also use local pile records and their reader')
    args = parser.parse_args()
    if args.piles and not Path(__file__).with_name('analyze_resident_ankle.py').is_file():
        parser.error('--piles needs the local resident-island-20261220 readers and both Steam recordings')
    check_definition(ACTOR.read_text(encoding='utf-8'))
    outputs = [inventory()]
    if args.retained:
        outputs.extend(retained())
    if args.piles:
        outputs.append(pile_proof())
    if args.check:
        doc = DOC.read_text(encoding='utf-8')
        require(all(doc.count(t) == 1 for t in outputs), 'Stale fallen-character evidence')
        print('Verified 8,192 cut sets, 512 attached masks and', len(outputs), 'table(s). Design only.')
    else:
        sys.stdout.reconfigure(encoding='utf-8')
        print(*outputs, sep='\n\n')


if __name__ == '__main__':
    main()
