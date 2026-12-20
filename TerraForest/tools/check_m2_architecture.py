# SPDX-License-Identifier: 0BSD
"""Offline M2 design checks. Counts and recorded costs, never a gameplay pass."""
import argparse
from collections import Counter

import check_fallen_rig as r4

DOC = r4.ROOT / 'docs/RUNTIME_DECISIONS.md'
# One shape per source member. The chest shares the pelvis body. A hand
# or foot shares the segment above it only until the connecting cut.
TIPS = frozenset((5, 8, 11, 14))
EDGES = range(2, 15)  # damage tree has one trunk, no pelvis cut
SHAPES = ('box', 'box', 'sphere') + ('capsule', 'capsule', 'box') * 4
require = r4.require


def layout(cuts):
    """Return shape-to-body bindings, surviving joints and component ownership."""
    cuts = tuple(cuts)
    require(len(set(cuts)) == len(cuts) and all(type(i) is int and i in EDGES for i in cuts),
            'Invalid cut set')
    bindings = [0, 0]
    joints = {}
    roots = {0: 0}
    for child in EDGES:
        parent = bindings[r4.PARENT[child]]
        if child in TIPS and child not in cuts:
            bindings.append(parent)
            continue
        bindings.append(child)
        if child in cuts:
            roots[child] = child
        else:
            joints[child] = parent
            roots[child] = roots[parent]
    return tuple(bindings), joints, tuple(roots[b] for b in bindings)


def verify_cuts():
    """Compare the new body graph with the original damage tree, including cut order."""
    r4.check_definition(r4.ACTOR.read_text(encoding='utf-8'))
    require(len(SHAPES) == len(r4.MEMBERS) == 15 and
            Counter(SHAPES) == {'box': 6, 'sphere': 1, 'capsule': 8} and
            tuple(r4.MEMBERS[i] for i in sorted(TIPS)) == ('LeftHand', 'RightHand', 'LeftFoot', 'RightFoot'),
            'Recheck shape assignments')
    visited = {0}
    transitions = 0
    attached = set()
    for bits in range(1 << len(EDGES)):
        require(bits in visited, 'Unreachable cut set')
        cuts = {i for i in EDGES if bits & (1 << (i-2))}
        bindings, joints, root = layout(cuts)
        require(root == r4.partition(cuts), 'Split or joined the wrong limb')
        attached.add(tuple(i for i, owner in enumerate(root) if owner == 0))
        bodies = set(bindings)
        require(len(bodies) == 10 + len(cuts & TIPS) and len(joints) == 9 - len(cuts - TIPS)
                and bodies - joints.keys() == cuts | {0}
                and all(a > b and b in bodies for a, b in joints.items()), 'Invalid joint forest')
        mass = Counter()
        for body, grams in zip(bindings, r4.GRAMS, strict=True):
            mass[body] += grams
        require(sum(mass.values()) == 65300 and mass[0] == 29000, 'Wrong total or trunk mass')
        # A detached palm or sole keeps its own mass. It is subtracted from
        # its old owner even if the remaining arm or leg detaches later.
        for body in bodies - {0}:
            end = body + 1
            added = r4.GRAMS[end] if end in TIPS - cuts else 0
            require(mass[body] == r4.GRAMS[body] + added, 'Wrong limb mass')
        # An action may only remove a branch still attached to the trunk.
        # Distal cuts can precede a proximal cut. Never emit their mass twice.
        for child in EDGES:
            if root[child] != 0:
                continue
            after, _, next_root = layout(cuts | {child})
            branch = [i for i, new in enumerate(next_root) if new == child]
            require(child in branch and all(root[i] == 0 for i in branch)
                    and all(a == b or b == child for a, b in zip(root, next_root, strict=True)),
                    'A cut stole an already detached member')
            moved = {i for i, b in enumerate(bindings) if b != after[i]}
            require(moved == ({child} if child in TIPS else set()), 'Unexpected body migration')
            visited.add(bits | (1 << (child-2)))
            transitions += 1
    require(len(attached) == 512, 'Wrong set of surviving trunks')
    return len(visited), transitions, len(attached)


def resources(living, fallen, exits, deaths, pending):
    """Engineering reservation for one batch. Death changes role, never identity."""
    require(all(type(n) is int for n in (living, fallen, exits, deaths, pending))
            and 0 <= deaths <= living and 0 <= exits <= living - deaths
            and min(fallen, pending) >= 0, 'Invalid overlap')
    live_after, physical = living - deaths, fallen + deaths
    identities = live_after + physical + exits + pending
    return (live_after, physical, identities, 10 * physical, 9 * physical,
            15 * physical, 14 * physical)


def inventory():
    masks, transitions, trunks = verify_cuts()
    rows = [('Travel', 6, 12, 1, 1, 2), ('Station', 13, 6, 0, 0, 2),
            ('Full', 16, 12, 0, 0, 2), ('Turnover', 16, 12, 2, 2, 2),
            ('All 16 fall', 16, 12, 0, 16, 2),
            ('2× turnover', 32, 24, 4, 4, 4), ('4× turnover', 64, 48, 8, 8, 8)]
    return (f'Checked {masks:,} cut sets, {transitions:,} single cuts from attached branches '
            f'and {trunks:,} surviving trunk masks.\n\n' +
            r4.table(['Case', 'Live after', 'Fallen', 'Owner slots', 'Bodies', 'Joints',
                      'Shapes', 'Bodies with all tips cut'],
                     [[name, *resources(*work)] for name, *work in rows]))


def pressure():
    """Each deletion is a counterfactual on a single complete row, never credit."""
    import analyze_simulation_design as design
    import analyze_resident_workload as load

    walks = design.walks()
    arenas, _ = design.fixtures()
    require((len(walks), sum(map(len, walks.values())), len(arenas), sum(map(len, arenas.values()))) ==
            (6, 10831, 4, 8112), 'Incomplete schedules')
    rows, unresolved = [], []
    for case, steps in {**walks, **arenas}.items():
        costs = []
        for step in steps:
            # Only the first seven groups are actor callbacks. Keep model work
            # charged even when the survey can distinguish it. The fixed meter
            # groups lifetime, service and callbacks together.
            actors = sum(step.parts[:7]) if step.parts else step.project
            other = step.whole - actors - step.tail
            require(other >= step.boundary + step.unassigned, 'Lost probe or unassigned time')
            costs.append((step.whole, step.whole - actors, step.whole - step.tail,
                          step.tail, other))
            if other > design.LIMIT:
                unresolved.append((case, step.key, other, step.boundary))
        rows.append((case, len(steps), *(sum(t > design.LIMIT for t in values)
                                         for values in zip(*costs, strict=True))))
    screen = r4.table(['Schedule', 'Ticks', 'Actual', 'Actors free', 'Completion free',
                       'Completion alone', 'Other work alone'], rows)

    samples, _ = load.read_pair()
    rooms = []
    for index, name in enumerate(load.LABELS):
        row = [name]
        for data in samples:
            world = data['worlds'][index]
            steady = [t for t, _ in load.pursuit(world)]
            n, over, *_, peak, _margin = load.distribution(steady, data['qpc'])
            require(n == 288, 'Incomplete pursuit')
            due = world['times'][-5 if world['full'] else -6] if index else None
            event = load.clock.ms(load.clock.span(due), data['qpc']) if due is not None else '—'
            row.append(f'{over} / {peak} / {event}')
        rooms.append(row)
    traces = r4.table(['Room', 'Control A', 'Control B'], rooms)
    gaps = []
    surveys = {'Survey ' + route: design.survey_run(design.CHECKS / stamp)['events']
               for route, stamp in zip(design.ROUTE_NAMES, design.SURVEY, strict=True)}
    for case, key, total, probes in unresolved:
        require(case in surveys, 'Revisit unexpected unresolved step')
        event, = [e for e in surveys[case] if str(e['tick']) == key]
        stats, models = event['stats_probe_us'], event['models_us']
        require(0 < stats * design.SCALE <= probes <= total - models * design.SCALE,
                'Overlapping model and probe intervals')
        gaps.append([case, key, total // design.SCALE, models, probes // design.SCALE, stats])
    return '\n\n'.join([traces, screen, r4.table(
        ['Survey', 'Tick', 'Other work µs', 'Model collision', 'Probes', 'Snapshot inside probes'], gaps)])


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--evidence', action='store_true', help='also read the local retained schedules')
    parser.add_argument('--check', action='store_true', help='verify the selected tables against the decision')
    args = parser.parse_args()
    sections = [inventory()]
    if args.evidence:
        sections.append(pressure())
    if args.check:
        doc = DOC.read_text(encoding='utf-8')
        for section in sections:
            for part in section.split('\n\n'):
                require(part in doc, 'Stale M2 decision: ' + part.splitlines()[0])
        print('Checked cut graph and workload counts' + (' with recorded costs' if args.evidence else '') +
              '. No simulation or performance qualification.')
    else:
        print('\n\n'.join(sections))


if __name__ == '__main__':
    main()
