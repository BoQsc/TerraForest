# SPDX-License-Identifier: 0BSD
"""Validate the articulated island report including matched stops and event ownership."""
import math

from read_joint_contact import count, history, lines, real, require

ENABLED = ('island', 'partial_island')
MODES = ('control', 'partial_control', *ENABLED)
SUMS = ('nodes', 'edges', 'components', 'singles', 'partial', 'ground', 'interfaces',
        'free_ends', 'self', 'selected', 'accepted')
COUNTS = (*SUMS, 'bound', 'frames', 'first', 'last', 'partial_frames', 'first_partial', 'last_partial',
          'after_partial', 'peak_active', 'union_actors', 'islands', 'velocity', 'position', 'split',
          'passes', 'stalled', 'backtracks', 'factors', 'angles', 'rotations', 'pairs', 'points',
          'same', 'cross', 'plane', 'vertices', 'unresolved', 'limits')
VALUES = ('gap_in', 'gap_out', 'depth_in', 'depth_out', 'pair_in', 'pair_out', 'angle_in', 'angle_out',
          'shift', 'turn', 'linear_error', 'drift', 'downward', 'gain', 'smallest', 'slop')
GUARD = ('seen', 'deep', 'vertices', 'pairs', 'points', 'ground', 'ns')


def traversal_data(t):
    return {**{k: v for k, v in t.items() if k not in ('ns', 'guard')},
            'guard': {k: v for k, v in t['guard'].items() if k != 'ns'}}


def check_history(rows, t):
    require(0 < len(rows) == t['frames'] <= t['bound'] <= t['spaces'] and len(rows) <= 1082,
            'Invalid number of active steps')
    last = 0
    partial = []
    for r in rows:
        require(isinstance(r, list) and len(r) == 20 and all(count(r[i]) for i in (*range(12), 14, 16, 17))
                and all(real(r[i]) and r[i] >= 0 for i in (12, 13, 18, 19))
                and len(r[15]) == 8 and all(count(x) and x <= 15 for x in r[15]), 'Invalid forest record')
        f, n, edges, trees, singles, short, _, links, ends, _, chosen, accepted = r[:12]
        require(last < f and 0 < n == sum(r[15]) == edges+trees <= 120 and 0 < trees
                and singles <= short <= trees and ends <= links and 15*(trees-short)+short <= n
                and n <= 15*trees-short and chosen <= trees and accepted <= chosen*7
                and r[16] <= chosen and r[17] <= trees, 'Wrong contact or island ownership')
        if short:
            partial.append(f)
        last = f
    require((t['first'], t['last']) == (rows[0][0], rows[-1][0]) and
            max(r[1] for r in rows) == t['peak_active'] == 120 and t['union_actors'] == 255 and
            t['partial_frames'] == len(partial) and t['first_partial'] == (partial[0] if partial else 0)
            and t['last_partial'] == (partial[-1] if partial else 0)
            and t['after_partial'] == sum(r[0] > t['first_partial'] and not r[5] for r in rows if partial),
            'Missing steps, members or wake history')
    for i, key in [*enumerate(SUMS, 1), (16, 'stalled'), (17, 'unresolved')]:
        require(t[key] == sum(r[i] for r in rows), 'Different history total for '+key)
    for i, key in [(12, 'gap_out'), (13, 'depth_out'), (18, 'pair_out'), (19, 'angle_out')]:
        require(math.isclose(t[key], max(r[i] for r in rows), abs_tol=1e-10, rel_tol=1e-7),
                'Different history peak for '+key)
    require(sum(r[14] for r in rows) == sum(t['ns'][1:4]) and max(r[14] for r in rows) == t['ns'][4],
            'Incomplete duration accounting')


def report(log, t, mode):
    active = mode in ENABLED
    require(mode in MODES and t.get('version') == 3 and t.get('active') == int(active)
            and count(t.get('spaces')) and t['spaces'] > 0 and count(t.get('bytes')) and t['bytes'] > 0
            and count(t.get('scratch')) and t['scratch'] > 0 and t['fault'] == t['fault_frame'] == 0,
            'Engine selection or articulated solve failure')
    g = t['guard']
    require(all(count(t.get(k)) for k in COUNTS) and len(t['ns']) == 5 and all(map(count, t['ns']))
            and all(real(t.get(k)) and t[k] >= 0 for k in VALUES)
            and all(real(t.get(k)) for k in ('plane_min', 'plane_max'))
            and all(count(g.get(k)) for k in GUARD)
            and all(real(g.get(k)) and g[k] >= 0 for k in ('depth', 'excess')), 'Invalid solver measurements')
    if not active:
        require(not any(t[k] for k in (*COUNTS, *VALUES, 'plane_min', 'plane_max'))
                and not any(g.values()) and not any(t['ns']) and 'TF_CONTACT_HISTORY ' not in log,
                'Treatment in private reference')
        return t
    require(t['frames'] <= t['islands'] <= t['components'] and t['velocity'] == 16*t['islands']
            and t['position'] == 8*t['islands'] and t['split'] % 24 == 0 and t['split'] <= 24*t['islands']
            and t['nodes'] == t['edges']+t['components'] and t['selected'] <= t['islands']
            and t['passes'] == 7*t['selected'] and t['accepted']+t['stalled'] <= t['passes']
            and t['backtracks'] <= 2*(t['accepted']+t['stalled'])
            and t['factors'] >= t['accepted']+t['stalled'] and t['limits'] <= t['islands']
            and t['rotations'] <= t['angles'] and t['same']+t['cross'] <= t['points']
            and t['points'] >= t['pairs'] >= 2*(t['self']+t['interfaces']),
            'Unbalanced pass count or lost dynamic contact')
    require(math.isclose(t['slop'], .02, abs_tol=1e-7) and abs(t['plane_max']) < 1e-5
            and -.12001 <= t['plane_min'] <= t['plane_max'] and t['smallest'] <= 1
            and max(t['drift'], t['downward'], t['linear_error']) < 1e-5 and
            bool(t['accepted']) == bool(t['gain']) == bool(t['smallest']) and
            g['seen'] >= g['deep'] >= g['pairs'] >= g['ground'] and g['pairs'] <= g['points'] <= 4*g['pairs']
            and (not g['pairs'] or g['excess'] >= .01999), 'Unbalanced motion or contact reorientation')
    check_history(history(log), t)
    return t


def check_run(log, t, mode, room, data):
    if mode.startswith('partial_'):
        expected = [[722, 727, 6, 'Head', 1]] if data['steps'] > 722 or len(data['cases']) > 1 else []
        require(room == 'ground_pile' and lines(log, 'PHYSICAL_PARTIAL ') == expected, 'Changed head impulse')
    else:
        require('PHYSICAL_PARTIAL ' not in log, 'Changed standard push')
    if mode not in ENABLED or data['failure']:
        return
    rows = history(log)
    wake = [r for r in rows if 727 <= r[0] < 967]
    require(abs(t['plane_min']+.12) < 1e-5 and wake and any(r[0] >= 967 for r in rows)
            and t['accepted'] and t['rotations'] and t['self'] and t['interfaces'] and t['ground'],
            'Missing joint, contact, wake or support workload')
    if mode == 'partial_island':
        require(wake[0][0] == 727 and wake[0][5] and wake[0][1] < 120 and
                any(r[1] > wake[0][1] and not r[5] for r in wake[1:]) and t['after_partial'] > 0,
                'No partial activation and rejoin')
