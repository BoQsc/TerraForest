# SPDX-License-Identifier: 0BSD
"""Offline checks for the bounded collision decision. No game or reports needed."""
import base64
from copy import deepcopy
import struct
import unittest

import analyze_resident_bounded as audit


def encoded(values):
    return base64.b64encode(struct.pack(f'<{len(values)}f', *values)).decode('ascii')


def specimen():
    sizes = {part: [.25, .4, .18] for part, _ in audit.BONES.values()}
    frame = encoded([0,0,0, 1,0,0, 0,1,0, 0,0,1])
    rows = []
    for i, bone in enumerate(audit.BONES):
        kind, dims = audit.recipe(bone, sizes)
        shape = [frame, .003, [kind, *dims], False]
        rows.append(['Physical_'+bone, i, encoded([0]*36), int(i>0), [shape], []])
    return rows, sizes


def survey():
    tick = [2, 1, [1,1], *([[15,15]]*5), [31,31]]
    room = dict(times=[tick], first={'supply': {'overruns': 0}}, probes=[],
                work=[['']*10+[10.2]], save='same')
    data = dict(worlds=[room], qpc=10000)
    return {audit.load.SCENE: [(deepcopy(data), None) for _ in range(4)]}


class BoundedCollision(unittest.TestCase):
    def test_radius_limits_and_short_capsule(self):
        self.assertEqual(audit.recipe('Hips', {'pelvis': [1]*3}), ('box', (.28,.21,.22)))
        self.assertEqual(audit.recipe('LeftHand', {'hand_l': [.07,.1,.2]}),
                         ('box', (.07,.1,.084)))
        kind, (radius, length) = audit.recipe('RightLeg', {'shin_r': [.09,.07,.2]})
        self.assertEqual(kind, 'capsule')
        self.assertAlmostEqual(radius, .045)
        self.assertAlmostEqual(length, .095)
        with self.assertRaises(ValueError):
            audit.recipe('Head', {'head': [.2, float('nan'), .3]})

    def test_hand_loss_removes_only_one_shape(self):
        rows, sizes = specimen()
        self.assertEqual(audit.geometry(rows, False, sizes=sizes), (dict.fromkeys(range(15), 1), 0))
        left = [r for r in rows if r[0] != 'Physical_LeftHand']
        self.assertEqual(sum(audit.geometry(left, True, sizes=sizes)[0].values()), 14)
        for incomplete in [left, rows[:-1], rows+[rows[-1]]]:
            with self.assertRaises(ValueError):
                audit.geometry(incomplete, False, sizes=sizes)
        with self.assertRaises(ValueError):
            audit.geometry(rows[:-1], True, sizes=sizes)

    def test_no_extra_shape_mutation_or_duplicate_bone(self):
        for fault in ('count','frame','dims','margin','disabled','bone','hand','joint'):
            rows, sizes = specimen()
            body = rows[3]
            shape = body[4][0]
            if fault == 'count':
                body[4].append(shape)
            elif fault == 'frame':
                shape[0] = encoded([0]*12)
            elif fault == 'dims':
                shape[2][1] += .001
            elif fault == 'margin':
                shape[1] = .002
            elif fault == 'disabled':
                shape[3] = True
            elif fault == 'bone':
                body[1] = 0
            elif fault == 'hand':
                body[5] = [1]
            else:
                body[3] = 0
            with self.subTest(fault=fault), self.assertRaises(ValueError):
                audit.geometry(rows, False, sizes=sizes)

    def test_target_identity_separate_from_shape_and_point(self):
        a = [1, 7, 0, 0., 0., 0.]
        hits = [([None, a], [None, hit]) for hit in (
            [], [1,7,5,.05,0.,0.], [1,8,0,0.,0.,0.], [2,7,0,0.,0.,0.])]
        hits.append(([None, []], [None, a]))
        self.assertEqual(audit.hit_changes(hits, 1), [4,4,1,1,2,4,'50.0'])

    def test_target_grid_requires_all_samples_and_body_identity(self):
        room = dict(n=1, full=False, probes=[
            [t,[0,0,0],[[[],[]] for _ in range(24)], [1] if t>=288 else [], '']
            for t in (0,112,287,288,290)])
        audit.grid(room)
        room['probes'][-1][2][0][1] = [2,7,0,0.,0.,0.]
        with self.assertRaises(ValueError):
            audit.grid(room)
        room['probes'].pop()
        with self.assertRaises(ValueError):
            audit.grid(room)

    def test_cost_and_gameplay_fail_independently_on_either_repeat(self):
        for i in (1, 2):
            trials = survey()
            self.assertEqual(audit.blockers(trials), [])  # Exactly 3 ms.
            room = trials[audit.load.SCENE][i][0]['worlds'][0]
            room['times'][0][-1][1] += 1
            self.assertEqual(audit.blockers(trials), ['3 ms'])
            room['times'][0][-1][1] -= 1
            room['first']['supply']['overruns'] = 1
            self.assertEqual(audit.blockers(trials), ['750 µs'])
            room['first']['supply']['overruns'] = 0
            room['requests'] = [(1, dict(draw_overruns=1), {})]
            self.assertEqual(audit.blockers(trials), ['750 µs'])
            room['work'][0][10] = 20.4
            room['save'] = 'moved'
            self.assertEqual(audit.blockers(trials), ['750 µs', 'damage', 'saves'])


if __name__ == '__main__':
    unittest.main()
