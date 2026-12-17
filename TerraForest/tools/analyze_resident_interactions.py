# SPDX-License-Identifier: 0BSD
"""Check collision ownership assumptions on the archived M pair. No engine launch."""
import argparse
from collections import Counter, defaultdict
from itertools import combinations
import math
import sys

import analyze_resident_bounded as bounded
import analyze_resident_rig as rig
from analyze_resident_recovery import require

DOC = rig.HERE / 'docs/RUNTIME_M2_COLLISION_DESIGN.md'


def rigid_bound(start, current):
    """Lower bound on worst centre error under *any* rigid motion of start."""
    require(len(start) == len(current) >= 2, 'Need the same members at both times')
    # A rigid motion preserves distance. Moving each endpoint by at most
    # e changes their distance by at most 2e, including a change of root.
    return max((abs(math.dist(start[i], start[j]) - math.dist(current[i], current[j]))/2, i, j)
               for i, j in combinations(range(len(start)), 2))


def correction_bound(start, current, corrected):
    """Allow any rigid motion plus arbitrary placement of k independent centres."""
    n = len(start)
    require(n == len(current) and 0 <= corrected <= n-2, 'Need at least two uncorrected centres')
    errors = [(abs(math.dist(start[i], start[j]) - math.dist(current[i], current[j]))/2, i, j)
              for i, j in combinations(range(n), 2)]
    # Any choice of corrections leaves a rigid set. Give the sender its
    # most favourable choice each interval, with no error on corrected points.
    return min(max(e for e, i, j in errors if i not in skip and j not in skip)
               for skip in combinations(range(n), corrected))


def correction_table(frames):
    rows = []
    for end in range(8, 48, 8):
        start, current = [rig.vectors(frames[t][0], 90)[::6] for t in (end-8, end)]
        errors = [correction_bound(start, current, k) for k in (0, 3)]
        rows.append([end-8, end, *(f'{math.floor(e*10000)/10:.1f}' for e in errors)])
    return rig.table(['Start', 'End', 'Rigid ≥ mm', 'Rigid + three corrections ≥ mm'], rows)


def members(records):
    roles = defaultdict(Counter)
    touched = defaultdict(set)
    evidence = []
    for case, record in zip(rig.SCENARIOS, records, strict=True):
        parts = record['geometry']
        layout, _ = rig.parse_geometry(parts, case == 'Hand removed')
        names = {r[1]: r[0][len('Physical_'):] for r in parts}
        groups = {r[1]: r[5] or ['single'] for r in parts}
        offsets = list(names.values())
        hips = rig.shape_fields(parts[0][4][0])
        diameter = max(math.dist(a, b) for a, b in combinations(hips, 2))
        first = None
        bounds = []
        for tick, (state, _, encoded, review, held, _) in enumerate(record['frames']):
            if held:
                continue
            centres = rig.vectors(state, 6*len(names))[::6]
            if first is None:
                first = centres
            error, i, j = rigid_bound(first, centres)
            bounds.append((error, tick, offsets[i], offsets[j]))
            if review:
                bone = review['bone']
                require(bone == -1 or bone in names, 'Unexpected support member')
                roles[names.get(bone, 'No selection')]['support'] += 1
            for bone, item, _ in rig.packet(encoded, layout):
                peer, child, *_ = rig.ENTRY.unpack(item)
                member = names[bone]
                roles[member]['external' if peer < 0 else 'own'] += 1
                if peer < 0:
                    touched[member].add(groups[bone][child])
        error, tick, a, b = max(bounds)
        # Round the lower bound down so the printed inequality still holds.
        floor_mm = math.floor(error*10000)/10
        evidence.append([case, len(bounds), f'{diameter*1000:.3f}', tick, f'{a} and {b}', f'{floor_mm:.1f}'])
    counts = [[name, row['external'], len(touched[name]), row['own'], row['support']]
              for name, row in sorted(roles.items())]
    require(sum(len(r['frames']) for r in records) == 96 and len(roles) == 16 and
            sum(row[-1] for row in counts) == 10, 'Lost a role, transition or review')
    return (rig.table(['Member', 'External points', 'External shapes', 'Self points', 'Support choices'], counts),
            rig.table(['Case', 'Fresh solves', 'Hip diameter mm', 'Offset', 'Witness pair', 'Error ≥ mm'], evidence),
            correction_table(records[0]['frames']))


def report():
    runs, _, _ = bounded.series('owner')
    first, last = (runs[rig.FIXTURE][i][0] for i in (0, 3))
    rig.identical(first, last)
    left, right = (members(sample[2]['records']) for sample in (first, last))
    require(left == right, 'Different interaction witnesses across M repeats')
    return left


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--check', action='store_true', help='Verify the published tables')
    args = parser.parse_args()
    tables = report()
    if args.check:
        document = DOC.read_text('utf-8')
        require(all(document.count(t) == 1 for t in tables), 'Changed collision design evidence')
        print('Verified both original M traces. No new physics model or route qualified.')
    else:
        sys.stdout.reconfigure(encoding='utf-8')
        print(*tables, sep='\n\n')
