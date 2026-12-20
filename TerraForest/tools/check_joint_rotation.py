# SPDX-License-Identifier: 0BSD
"""Offline feasibility bound for the right arm in two recorded JC2 poses."""
from itertools import combinations, product
import math

from analyze_joint_contact import REVIEW, audit, console, jc, piles, receipt, require, trial, witness

CHAIN = ('Spine2', 'RightArm', 'RightForeArm', 'RightHand')
# Give each pin the full solver tolerance plus the reader's rounding allowance.
PIN_NM = 20_010_000
RADIUS_NM = (len(CHAIN) - 1) * PIN_NM


def sub(a, b):
    return tuple(x - y for x, y in zip(a, b, strict=True))


def interior_nm(vertices, point):
    """Floor the minimum inward distance to every face of a 3D convex hull.

    Put the reconstructed binary coordinates on a common exact integer
    grid. Keep coplanar faces. A duplicate face cannot change the minimum.
    """
    coords = [point, *vertices]
    require(all(len(v) == 3 and all(map(math.isfinite, v)) for v in coords), 'Invalid 3D input')
    ratios = [[x.as_integer_ratio() for x in v] for v in coords]
    scale = max(d for row in ratios for _, d in row)
    p, *hull = [tuple(n * (scale // d) for n, d in row) for row in ratios]
    best = None
    for a, b, c in combinations(hull, 3):
        n = audit.cross(sub(b, a), sub(c, a))
        if not any(n):
            continue
        signs = [audit.dot(n, sub(v, a)) for v in hull]
        above, below = max(signs) > 0, min(signs) < 0
        if above == below:  # Both sides, or every point on the plane.
            continue
        inward = audit.dot(n, sub(p, a)) * (1 if above else -1)
        require(inward > 0, 'No strict containment')
        nm = math.isqrt((inward * 10**9)**2 // (audit.dot(n, n) * scale**2))
        best = nm if best is None else min(best, nm)
    require(best is not None, 'No three-dimensional hull')
    return best


def closure_shift(poses, links):
    """Sum child minus parent gaps. Subtract this from the hand relative to the torso."""
    gaps = []
    for parent, child in zip(CHAIN, CHAIN[1:]):
        i = audit.NAMES.index(child)
        a, b, x, y, name = links[i - 1]
        require((name, a, b) == (child, 6 * i, 6 * audit.NAMES.index(parent)), 'Wrong arm chain')
        gaps.append(sub(audit.project(poses[a:a+4], x), audit.project(poses[b:b+4], y)))
    return tuple(map(math.fsum, zip(*gaps)))


def bound(stamp, mode, step, piece, vertex):
    run, _ = receipt(stamp)
    require(run['utc'] == run['reference'] == stamp and run['joint_solver'] == mode,
            'Wrong recorded comparison')
    log = console(stamp)
    stats = trial.telemetry(log, mode)
    active = mode in ('coupled', 'partial_coupled')
    if active:
        require(stats['slop'] + 1e-5 <= PIN_NM * 1e-9, 'Insufficient rounding allowance')
        # Same frame mapping as the complete wake audit. No inactive link on either arm.
        rows = [r for r in jc.history(log) if r[0] == step + 5]
        require(len(rows) == 1 and rows[0][1:6] == [120, 112, 8, 0, 0]
                and rows[0][15] == [15] * 8, 'Expected eight complete active trees')
    trunk, hand = (audit.NAMES.index(name) for name in (CHAIN[0], CHAIN[-1]))
    model = None
    for raw in audit.rows(stamp):
        room, t, label, pos = audit.safety.key(raw)
        require(room == 'ground_pile', 'Unexpected room')
        if label == 'geometry/4':
            require(model is None, 'Duplicate geometry')
            model = piles.clouds(raw, pos)
            links = audit.links(raw, pos)
            _, (_, features) = audit.value(raw, pos)
            lengths = [len(audit.rig.vectors(v)) for _, _, v, _ in features[hand][4]]
            require(len(features[trunk][4]) == 1 and len(model[trunk][1]) == 557
                    and len(lengths) == 16 and sum(lengths) == 1121
                    and 0 <= piece < len(lengths) and 0 <= vertex < lengths[piece], 'Changed hulls')
        if t != step or label != 'solve/4':
            continue
        require(model is not None, 'Missing geometry')
        q = audit.poses(raw, pos)
        shift = closure_shift(q, links)
        body = model[trunk][1]
        torso = [audit.project(q[6*trunk:6*trunk+4], v) for v in body]
        palm = [audit.project(q[6*hand:6*hand+4], v) for v in model[hand][1]]
        idx = sum(lengths[:piece]) + vertex
        if not active:
            # One separating axis suffices for the complete two point sets.
            clearance, _ = witness(torso, palm, idx, [418, 424, 439, 514])
            return math.floor(clearance * 1e6) - math.ceil(math.hypot(*shift) * 1e9) - RADIUS_NM
        contacts = audit.manifold(*audit.packet(raw, pos))
        require(any(a == audit.BONES[hand] and b == 4 * 128 + audit.BONES[trunk]
                    for a, b, *_ in contacts), 'Expected hand to torso contact')
        # A convex subset is enough to certify containment. Never join separate finger hulls.
        picks = {max(range(len(body)), key=lambda i: audit.dot(body[i], axis))
                 for axis in product((-1, 0, 1), repeat=3) if any(axis)}
        require(len(picks) == 22, 'Changed torso support set')
        return interior_nm([torso[i] for i in sorted(picks)], sub(palm[idx], shift)) - RADIUS_NM
    raise ValueError('Missing recorded pose')


def check():
    # Six ticks before each recorded peak. These are witnesses, not onset estimates.
    for label, step, piece, vertex, clearance, depth in [
            ('ground_pile', 757, 11, 91, 72_790, 60_566),
            ('partial', 1015, 2, 5, 89_122, 58_694)]:
        runs = REVIEW[label][1]
        prefix = 'partial_' if label == 'partial' else ''
        outside = bound(runs[0], prefix + 'control', step, piece, vertex)
        inside = bound(runs[3], prefix + 'coupled', step, piece, vertex)
        require(outside // 1000 == clearance and inside // 1000 == depth and inside > PIN_NM,
                'Fixed-rotation regression changed')
        print(label, step, 'control clearance >=', outside // 1000, 'um, JC2 overlap >=',
              inside // 1000, 'um after allowing all three pins to move')


if __name__ == '__main__':
    check()
