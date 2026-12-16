# SPDX-License-Identifier: 0BSD
"""Test M2 design limits on saved steps. Read-only arithmetic, never a game or comparison runner."""
import argparse
from dataclasses import dataclass
from fractions import Fraction
import hashlib
import json
from math import ceil, floor, lcm
import re
import struct
import sys
import zlib

import analyze_fixed_simulation as fixture
from analyze_simulation_attribution import SURVEY, survey_run, verify_pair
from analyze_simulation_step import BUDGET_US, ROOT, WALKS, steps, walk
from analyze_walking_performance import read_run
from runtime_scorecard import PINNED, ROUTES, inspect as inspect_baseline

DOCUMENT = ROOT / 'docs/RUNTIME_SIMULATION_DESIGN.md'
CHECKS = ROOT / 'reports/checks'
EARLY = tuple('20261215T' + stamp + 'Z' for stamp in PINNED['steps'])
# Digest of the receipt bytes and canonical decoded metadata, including the complete tick trace.
PINS = {
    '20261215T202752413708Z': 'af75129023f5358750b3c1f1dd1961e9b8194ecd116eb56de154a7cb39bbaeab',
    '20261215T202528188884Z': 'f9001a968057e30c9d2d67f0dbe15d9c313da287cfb499a13629f99254338496',
    '20261215T223319534311Z': 'ebc5db4747137b8a429abb479f46c2912abd408214f3f710bad9bca2a200bc49',
    '20261215T223743277006Z': 'c6ec2f0b5b811d9f323a4a8cc2dfa0757c1069677697d804f1f928b94002c97c',
    '20261215T234621646302Z': 'bd3f6f636d8d4001b5f2026c7f958575bc3f9c13747c08d3b516380a932412ca',
    '20261215T234850958961Z': '0702df7e371c2b2f552f346adc3d7e075697c7ba19543c2f91a8c661330b34e2',
}
GROUPS = 'HBLGDNRMSP'
ROUTE_NAMES = ('Settlement', 'Apartments')
SCALE = 10  # One unit is 0.1 microsecond, the original fixed-meter tick.
LIMIT = SCALE * BUDGET_US
require = fixture.require
table = fixture.table


@dataclass(frozen=True)
class Step:
    key: str
    project: int
    tail: int
    other: int
    boundary: int
    parts: tuple = ()  # Walking groups in GROUPS order. Only surveys separate M, S and P.
    gap: int | None = None  # World end to doors. Can include model time.
    catch_up: bool = False
    unassigned: int = 0  # Part of other with no separate owner marker.

    @property
    def whole(self):
        return self.project + self.tail + self.other + self.boundary

    def validate(self, measured):
        require(all(type(x) is int and x >= 0 for x in
                    (self.project, self.tail, self.other, self.boundary, *self.parts))
                and self.whole == measured, 'Invalid or unreconciled complete step')
        require(0 <= self.unassigned <= self.other, 'Invalid unassigned callbacks')
        if self.parts:
            if len(self.parts) == 7:
                require(sum(self.parts) == self.project, 'Overlapping actor groups')
            else:
                require(len(self.parts) == len(GROUPS) and sum(self.parts[:-2]) == self.project
                        and sum(self.parts[-2:]) == self.tail, 'Overlapping survey groups')
        return self


def route_step(row, event=None):
    """Retain every unmarked microsecond. Guard is inside intent and corpses inside residency."""
    host, body = row['host_us'], row['body_us']
    plan, corpse = row['planning_us'], row['corpses_us']
    motion, guard, anim = row['movement_us'], row['guard_us'], row['animation_us']
    require(guard <= row['intent_us'] and
            row['intent_us'] + anim + motion + row['ragdolls_us'] <= body and
            corpse <= row['residency_us'] and row['residency_us'] + plan <= host,
            'Invalid nested actor scopes')
    groups = (host - plan - corpse, body - anim - motion - guard, plan, guard, motion, anim, corpse)
    boundary = row['open_probe_us'] + row['close_probe_us']
    tail = row['tail_us']
    whole = row['callbacks_us'] + row['close_probe_us'] + tail
    project = host + body
    other = whole - boundary - tail - project
    unassigned = other - row['actors_us'] - row['player_us']
    gap = None
    if 'doors_start_us' in row:
        gap = row['doors_start_us'] - row['world_start_us'] - row['world_us']
        unassigned = other - row['world_us'] + host - row['doors_us'] - row['combat_us']
        require(0 <= gap <= unassigned, 'Outside the unassigned callbacks')
        gap *= SCALE
    catch_up = False
    if event is not None:
        models = event['models_us']
        project += models
        other -= models
        unassigned -= models
        require(unassigned == event['other_callbacks_us'], 'Different unassigned callbacks')
        require((row['tick'], whole, host, body, boundary) ==
                tuple(event[k] for k in ('tick', 'step', 'host', 'bodies', 'boundary')) and
                other == event['other_callbacks_us'] + sum(event[k] for k in
                ('actors', 'player', 'world_other', 'doors', 'combat')) and
                gap is not None and models * SCALE <= gap, 'Misaligned survey intervals')
        groups += (models, event['scene_us'], event['server_us'])
        catch_up = event['multiple']
    return Step(str(row['tick']), project * SCALE, tail * SCALE, other * SCALE, boundary * SCALE,
                tuple(x * SCALE for x in groups), gap, catch_up,
                unassigned * SCALE).validate(whole * SCALE)


def walks():
    cases = []
    data = {}
    for family, ids in (('M1', EARLY), ('R1', WALKS), ('Survey', SURVEY)):
        for name, route, place in zip(ids, ROUTES, ROUTE_NAMES, strict=True):
            path = CHECKS / name
            meta, _ = read_run(path)
            encoded = json.dumps(meta, sort_keys=True, separators=(',', ':')).encode()
            digest = hashlib.sha256((path / 'run.json').read_bytes() + encoded).hexdigest()
            require(digest == PINS[name] and meta['route_start'] == route, 'Changed walk ' + name)
            trace = meta['tick_trace']
            if family == 'M1':
                inspect_baseline(path, route, True)
                rows = [dict(zip(trace['columns'], row, strict=True)) for row in trace['rows']]
            else:
                rows, _ = steps(trace)
            if family == 'Survey':
                case = survey_run(path)
                cases.append(case)
                events = case['events']
            else:
                if family == 'R1':
                    walk(path)
                events = [None] * len(rows)
            require(rows and all(b['tick'] == a['tick'] + 1 for a, b in zip(rows, rows[1:])),
                    'Incomplete step sequence')
            data[family + ' ' + place] = [route_step(r, e) for r, e in zip(rows, events, strict=True)]
    verify_pair(cases)
    return data


def fixture_step(block, offset, row):
    # Recover exact 10 MHz QPC intervals from the existing reader. No whole-us rounding.
    def units(key):
        raw = row[key] * SCALE
        require(abs(raw - round(raw)) < 1e-6 and raw >= 0, 'Lost fixed-meter precision')
        return round(raw)

    project = sum(units(k) for k in ('service', 'lifetime', 'host', 'callbacks'))
    tail = sum(units(k) for k in ('defer', 'timers', 'scene', 'server'))
    return Step(f'{block}/{offset}', project, tail, 0, 0).validate(units('step'))


def fixtures():
    runs = fixture.audit_set([fixture.read(CHECKS / name) for name in fixture.RUNS])
    fixture.compare_outputs(runs)
    require(all(run['inputs'] == fixture.PIN and run['meta']['hz'] == SCALE * 1_000_000
                for run in runs), 'Changed fixed inputs or clock')
    data = {label: [fixture_step(k, i, r) for k, block in run['rows'].items()
                    for i, r in enumerate(block)] for label, run in zip(fixture.LABELS, runs, strict=True)}
    return data, runs


def us(units):
    return f'{units // SCALE}' if units % SCALE == 0 else f'{units / SCALE:.1f}'


def percentage(fraction):
    # Floor rather than round up a maximum affordable share, including negative values.
    return f'{floor(fraction * 10000) / 100:.2f}%'


def survey_rows(data):
    return [data['Survey ' + route] for route in ROUTE_NAMES]


def exclusions(rows):
    """Count misses for every set made free, with and without the other callbacks."""
    size = 1 << len(GROUPS)
    charged, free = [0] * size, [0] * size
    require(rows, 'Missing survey')
    for row in rows:
        require(len(row.parts) == len(GROUPS), 'Only surveys split the tail')
        costs = [0]
        for cost in row.parts:
            costs.extend([value + cost for value in costs])
        # Complement the retained mask so a set bit means the group was made free.
        for removed, left in enumerate(reversed(costs)):
            if left + row.other > LIMIT:
                charged[removed] += 1
            if left > LIMIT:
                free[removed] += 1
    return charged, free


def mask(keys):
    return sum(1 << GROUPS.index(k) for k in set(keys))


def smallest(a, b):
    valid = [i for i, (x, y) in enumerate(zip(a, b, strict=True)) if not x and not y]
    size = min(i.bit_count() for i in valid)
    return [''.join(k for j, k in enumerate(GROUPS) if i & (1 << j))
            for i in valid if i.bit_count() == size]


def retained(rows, *, project=None, tail=None, other=Fraction(1), probes=False):
    """Largest common retained share for the unspecified groups. Negative means infeasible."""
    require(None in (project, tail, other), 'Need an unknown share')
    best = None
    for row in rows:
        fixed = row.boundary if probes else 0
        variable = 0
        for amount, share in ((row.project, project), (row.tail, tail), (row.other, other)):
            if share is None:
                variable += amount
            elif share:
                fixed += amount * share
        if not variable:
            require(fixed <= LIMIT, 'Unchanged work already over budget')
            continue
        ratio = Fraction(LIMIT - fixed, variable)
        if best is None or ratio < best[0]:
            best = ratio, row.key
    require(best is not None, 'No measured demand for requested share')
    return best


def sensitivity(rows, project, tail, other=1, *, probes=True, extra_us=0, hold_unknown=False):
    """Exact reciprocal divisors. Only the displayed minimum margin is rounded."""
    require(all(type(d) is int and d >= 1 for d in (project, tail, other))
            and type(extra_us) is int and extra_us >= 0 and rows, 'Invalid scenario')
    multiple = lcm(project, tail, other)
    a, e, o = (multiple // d for d in (project, tail, other))
    misses = 0
    worst = key = None
    for row in rows:
        room = LIMIT - extra_us * SCALE - (row.boundary if probes else 0)
        held = row.unassigned if hold_unknown else 0
        margin = (room - held) * multiple - a * row.project - e * row.tail - o * (row.other - held)
        misses += margin < 0
        if worst is None or margin < worst:
            worst, key = margin, row.key
    return misses, Fraction(worst, multiple * SCALE), key


def proof_tables(data):
    a, b = survey_rows(data)
    (ac, af), (bc, bf) = exclusions(a), exclusions(b)
    sets = []
    for label, x, y in (('Charged', ac, bc), ('Free', af, bf)):
        choices = smallest(x, y)
        sets.append([label, len(x), len(choices[0]), ', '.join(choices)])
    examples = []
    for keys in ('HBRM', 'HBRMSP', 'HBRMSPL', 'HBRMSPLG', 'HBRMSPLGN',
                 'HBLGDNRM', 'HBLGDNRMS', 'HBLGDNRMP', GROUPS):
        i = mask(keys)
        examples.append([keys, ac[i], bc[i]])
    witnesses = []
    for keys in ('H', 'B', 'D', 'R', 'S', 'P', 'LG', 'GN', 'LN', 'M'):
        def cost(row):
            return sum(row.parts[GROUPS.index(k)] for k in keys)
        name, row = max(((place, r) for place, rows in zip(ROUTE_NAMES, (a, b)) for r in rows),
                        key=lambda pair: pair[1].other + cost(pair[1]))
        witnesses.append([keys, name, row.key, us(row.other), us(cost(row)),
                          us(row.other + cost(row)), us(LIMIT - row.other - cost(row))])
    return dict(search=table('Other callbacks|Subsets|Minimum size|Every smallest set made free', sets),
                misses=table('Made free|Settlement misses|Apartment misses', examples),
                witnesses=table('Held|Route|Tick|Other|Held cost|Sum|Margin', witnesses))


def focus_table(data):
    lines = []
    for place, ids in zip(ROUTE_NAMES, (('1990', '2360', '2170', '2844'),
                                       ('3010', '2530', '2549', '2327'))):
        indexed = {r.key: r for r in data['Survey ' + place]}
        for key in ids:
            row = indexed[key]
            actors = ' / '.join(us(n) for n in row.parts[:7])
            lines.append([place, key, 'multi' if row.catch_up else 'single', actors,
                          *map(us, row.parts[7:]), us(row.other), us(row.boundary), us(row.whole)])
    return table('Survey|Tick|Frame|H / B / L / G / D / N / R|M|S|P|O|X|Step', lines)


def repeated_steps(k, a, b):
    """Match observable work. Keep cooperative configuration out of the stricter subset."""
    common = []
    both = same_action = 0
    for i, (x, y) in enumerate(zip(a, b, strict=True)):
        require(all(x[field] == y[field] for field in ('corpse', 'bones', 'awake', 'active', 'remaining')),
                'Unmatched lifecycle')
        pair = [(fixture_step(k, i, r).whole, round(SCALE * r['service'])) for r in (x, y)]
        faster = min(t for t, _ in pair)
        both += faster > LIMIT
        if x['action'] != y['action']:
            require(k == 'fixed' and {x['action'], y['action']} == {'configure', 'gap'},
                    'Different service outside cooperative setup')
            continue
        same_action += faster > LIMIT
        if x['action'] != 'configure':
            common.append((i, faster, min(t - s for t, s in pair)))
    return both, same_action, common


def paired_table(runs):
    """Retain the faster *whole* member at each matched position. Never splice phases."""
    lines = []
    left, right = runs[:2]
    for k in fixture.LENGTHS:
        if k == 'ordinary':
            continue
        a, b = left['rows'][k], right['rows'][k]
        require(left['hashes'][k] == right['hashes'][k] and not fixture.work_mismatch(a, b),
                'Unmatched fixed work')
        both, same, common = repeated_steps(k, a, b)
        i, peak, _ = max(common, key=lambda x: x[1])
        lines.append([k, len(a), both, same, len(common), sum(t > LIMIT for _, t, _ in common),
                      sum(v > LIMIT for _, _, v in common), f"{i} {a[i]['action']}", us(peak)])
    return table('Block|Pairs|Both miss|Same action|Strict pairs|Strict misses|Free service|Worst offset|Faster step', lines)


def bounds_table(data):
    lines = []
    for name, rows in data.items():
        peak = max(rows, key=lambda x: x.other)
        demand, key = retained(rows)
        bare, origin = retained(rows, tail=0)
        lines.append([name, len(rows), sum(x.whole > LIMIT for x in rows),
                      sum(x.tail + x.other > LIMIT for x in rows),
                      us(LIMIT - peak.other) + ' @ ' + peak.key,
                      percentage(demand) + ' @ ' + key, percentage(bare) + ' @ ' + origin])
    return table('Trace|Steps|Raw misses|Free project misses|Min room|Shared ceiling|Project if tail free', lines)


def earlier_table(data):
    lines = []
    for place, keys in zip(ROUTE_NAMES, (('4215', '4334'), ('2869', '3342'))):
        lookup = {r.key: r for r in data['R1 ' + place]}
        for key in keys:
            r = lookup[key]
            lines.append([place, key, us(r.project), us(r.tail), us(r.boundary), us(r.other),
                          us(r.unassigned), us(r.gap), us(LIMIT - r.other), us(LIMIT - r.other + r.gap),
                          us(r.whole)])
    return table('Round one|Tick|A|T|X|O|Unknown in O|Gap in unknown|Room|Free gap room|Step', lines)


def engine_table(data):
    lines = []
    for place, ids in zip(ROUTE_NAMES, (('1990', '2360', '2170'), ('3010', '2530'))):
        lookup = {row.key: row for row in data['Survey ' + place]}
        for key in ids:
            row = lookup[key]
            scene, server = row.parts[-2:]
            held, target, owner = (scene, server, 'P') if server > scene else (server, scene, 'S')
            room = Fraction(LIMIT - row.other - held, SCALE) - Fraction(row.project, 8 * SCALE)
            charged = room - Fraction(row.boundary, SCALE)
            lines.append([place, key, owner, us(target), us(held), f'{float(room):.3f}',
                          f'{float(charged):.3f}'])
    return table('Survey|Tick|Solve for|Recorded|Other tail held|Room free X|Room with X', lines)


def design_limits(data, fixed):
    """Derive a single stress case in three steps. It is not a forecast."""
    lines = []

    def divisor(label, traces, **kwargs):
        ratio, name, key = min((ratio, name, key) for name, rows in traces.items()
                               for ratio, key in [retained(rows, **kwargs)])
        require(ratio > 0, 'No positive room for ' + label)
        factor = ceil(1 / ratio)
        lines.append([label, name, key, percentage(ratio), factor])
        return factor

    surveys = {k: v for k, v in data.items() if k.startswith('Survey ')}
    earlier = {k: v for k, v in data.items() if k not in surveys}
    a = divisor('Project at one third tail', surveys, tail=Fraction(1, 3))
    e = divisor('Fixture tail', fixed, project=Fraction(1, a))
    o = divisor('Other with probes', earlier, project=Fraction(1, a), tail=Fraction(1, e),
                other=None, probes=True)
    return (a, e, o), table('Solve for|Trace|Binding step|At most retained|Divisor', lines)


def deficits_table(data, factors):
    lines = []
    a, e, o = factors
    for name, rows in data.items():
        if name.startswith('Survey '):
            continue
        for row in rows:
            misses, margin, _ = sensitivity([row], *factors, hold_unknown=True)
            if not misses:
                continue
            allowance = margin + Fraction(row.project, a * SCALE)
            lines.append([name, row.key, us(row.project), us(row.tail), us(row.other - row.unassigned),
                          us(row.unassigned), us(row.boundary), f'{float(margin):+.2f}',
                          f'{float(allowance):.2f}', percentage(allowance * SCALE / row.project)])
    return table(f'Lighter trace|Tick|A|T|Marked O|Unknown|X|Margin|Room for A at T/{e} and marked O/{o}|A ceiling', lines)


def show_margin(case):
    misses, margin, key = case
    return f'{misses} / {float(margin):+.2f} @ {key}'


def pressure_table(data, factors):
    lines = []
    for name, rows in data.items():
        lines.append([name, show_margin(sensitivity(rows, 8, 3, probes=False)),
                      show_margin(sensitivity(rows, *factors, probes=False)),
                      show_margin(sensitivity(rows, *factors)),
                      show_margin(sensitivity(rows, *factors, hold_unknown=True))])
    return table('Trace|8 / 3 / 1 free X|8 / 7 / 2 free X|With X|With X and unknown held', lines)


def scenario_table(data, factors, probes, extra_us, hold_unknown):
    lines = []
    for name, rows in data.items():
        n, margin, key = sensitivity(rows, *factors, probes=probes, extra_us=extra_us,
                                     hold_unknown=hold_unknown)
        lines.append([name, len(rows), n, f'{float(margin):+.3f}', key])
    return table('Trace|Steps|Over|Min margin us|Binding step', lines)


def tables(data, fixed, runs):
    factors, sizing = design_limits(data, fixed)
    require(factors == (8, 7, 2), 'Revisit the design stress case')
    all_rows = {**data, **fixed}
    return dict(focus=focus_table(data), **proof_tables(data), repeated=paired_table(runs),
                bounds=bounds_table(all_rows), earlier=earlier_table(data), engine=engine_table(data),
                sizing=sizing, deficits=deficits_table(data, factors),
                pressure=pressure_table(all_rows, factors))


def check_doc(result, text):
    names = re.findall(r'<!-- design:([a-z]+) -->', text)
    require(len(names) == len(result) and set(names) == set(result)
            and text.count('<!-- /design -->') == len(result), 'Missing or duplicate design evidence')
    for key, value in result.items():
        require(text.count(f'<!-- design:{key} -->\n{value}\n<!-- /design -->') == 1,
                'Outdated design table ' + key)
    return len(result)


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    modes = parser.add_subparsers(dest='mode', required=True)
    modes.add_parser('report')
    modes.add_parser('check')
    scenario = modes.add_parser('what-if', help='Reciprocal cost factors. No qualification.')
    for group in ('project', 'tail', 'other'):
        scenario.add_argument('--' + group + '-divisor', type=int, default=1)
    scenario.add_argument('--extra-us', type=int, default=0,
                          help='Additional cost charged once on each step')
    scenario.add_argument('--free-probes', action='store_true',
                          help='Omit only the explicit walking boundary markers')
    scenario.add_argument('--scale-unassigned', action='store_true',
                          help='Also scale callbacks without a separate owner marker')
    args = parser.parse_args(argv)
    if args.mode == 'what-if':
        factors = args.project_divisor, args.tail_divisor, args.other_divisor
        if min(factors) < 1 or args.extra_us < 0:
            scenario.error('Use positive divisors and a nonnegative extra cost')
    try:
        data = walks()
        fixed, runs = fixtures()
        if args.mode == 'what-if':
            print('Diagnostic only. Divisors (project, tail, other)', factors,
                  'explicit probes', 'free' if args.free_probes else 'charged',
                  'unassigned', 'scaled' if args.scale_unassigned else 'held', 'extra us', args.extra_us)
            print(scenario_table({**data, **fixed}, factors, not args.free_probes,
                                 args.extra_us, not args.scale_unassigned))
            return 0
        result = tables(data, fixed, runs)
        if args.mode == 'check':
            count = check_doc(result, DOCUMENT.read_text(encoding='utf-8'))
            print(f'Validated {count} tables, {sum(map(len, data.values()))} walking steps, '
                  f'{sum(map(len, fixed.values()))} fixture steps and {1 << len(GROUPS)} subsets. '
                  'Diagnostic only.')
        else:
            for name, value in result.items():
                print(f'<!-- design:{name} -->\n{value}\n<!-- /design -->\n')
        return 0
    except (OSError, ValueError, TypeError, KeyError, IndexError, StopIteration,
            OverflowError, struct.error, zlib.error) as error:
        print('Invalid simulation evidence:', error, file=sys.stderr)
        return 1


if __name__ == '__main__':
    raise SystemExit(main())
