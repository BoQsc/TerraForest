# SPDX-License-Identifier: 0BSD
import base64
import copy
import itertools
import unittest

import analyze_resident_authority as rules


def point(height, bone=1, peer=-1, normal=1., speed=0., shape=0, patch=0):
    vectors = [0.] * 18
    vectors[4], vectors[7], vectors[12] = normal, height, speed
    return bone, rules.ENTRY.pack(peer, shape, 0, *vectors), (patch, 0, 16)


def fixture():
    # The simulation sees two ticks per draw and five unavailable updates.
    service = [[i, i // 2, int(i not in rules.PAUSES), 31] for i in range(79)]
    eligible = [r[0] for r in service[1:] if r[2]]
    return dict(label='paused', mask=0, pause=list(rules.PAUSES), service=service, extra='',
                units=[[t, i+1, op] for i, (t, op) in enumerate(zip(eligible, rules.expected_jobs(0), strict=True))],
                lease=dict(due=73, grants=73, request_tick=7, last_frame=85, held=0,
                           reason='', phase=4, last='publish', max_grants_in_draw=2,
                           peak_draw_us=62, peak_us=31, overruns=0, draw_overruns=0),
                published=78, states=['a'*64]*16, contacts=['b'*64]*16, handoff='c'*64)


class Authority(unittest.TestCase):
    def test_allowance_by_anatomy(self):
        for mask, expected in ((0, 73), (16, 57), (2, 70), (144, 41), (4, 72), (16382, 28)):
            self.assertEqual(rules.appointment(mask), expected)
            self.assertEqual(len(rules.expected_jobs(mask)), expected)
        for mask in (-1, 16384, 0.1):
            with self.assertRaises(ValueError):
                rules.appointment(mask)

    def test_permutations_preserve_multiplicity(self):
        pts = [point(2., 1), point(1., 3), point(1., 2, patch=4), point(1., 2, patch=-4)]
        pts.append(pts[-1])
        result = rules.selection(pts)
        self.assertEqual((result['valid'], result['candidates'], result['bone'], result['patch']),
                         (5, 5, 2, [-4, 0, 16]))
        for order in itertools.permutations(pts):
            self.assertEqual(rules.selection(order), result)

    def test_priority_and_ground(self):
        good = point(2., 4, shape=1)
        ignored = [point(0., peer=4), point(0., normal=.19)]
        chosen = rules.selection(ignored + [good, point(2., 4, shape=2, patch=-10)])
        self.assertEqual(chosen['key'], rules.selection([good])['key'])
        self.assertEqual(chosen['candidates'], 2)
        self.assertEqual(rules.selection([good], resting=True)['bone'], -1)
        with self.assertRaises(ValueError):
            rules.selection([point(1., peer=-3)])

    def test_impacts_are_existential(self):
        player = point(3., peer=-2, normal=-1., speed=3.)
        own = point(2., peer=6, speed=4.)
        floor = point(2., speed=.3)
        self.assertFalse(rules.selection([player, own])['moving'])
        self.assertTrue(rules.selection([player], player_speed=1.)['moving'])
        for order in itertools.permutations([player, own, floor]):
            result = rules.selection(order)
            self.assertTrue(result['load'] and result['moving'])

    def test_simulation_owns_the_grant(self):
        rules.check_case(fixture(), 30, True)
        for key, value in (('published', 77), ('published', 79), ('pause', []), ('mask', 2)):
            f = fixture()
            f[key] = value
            with self.assertRaises(ValueError):
                rules.check_case(f, 30, True)
        for key, index, col, value in (('units', 3, 0, 4), ('units', 0, 0, 0),
                                       ('units', 72, 2, 'hold'), ('service', 25, 1, 0),
                                       ('service', 5, 2, 1)):
            f = fixture()
            f[key][index][col] = value
            with self.assertRaises(ValueError):
                rules.check_case(f, 30, True)

    def test_stale_appointments(self):
        lease = fixture()['lease']
        for field, value in [('due', 72), ('last_frame', 86), ('phase', 5), ('held', 1),
                             ('reason', 'withdrawn'), ('last', 'miss')]:
            invalid = dict(lease)
            invalid[field] = value
            with self.assertRaises(ValueError):
                rules.check_lease(invalid, 73, 5)

    def test_interruption_has_no_partial_payload(self):
        guard = dict(ticks=[3,4,5], invalid=1, incomplete=1, unpublished_points=0,
                     owner=dict(active=0, fault=False, open=False, released=9, admitted=9))
        packet = dict(guard=guard, authorized=True)
        rules.check_guard(packet)
        for key, value in (('ticks', [3,4,6]), ('invalid', 0), ('unpublished_points', 1)):
            with self.assertRaises(ValueError):
                rules.check_guard(dict(packet, guard=dict(guard, **{key:value})))
        with self.assertRaises(ValueError):
            rules.check_guard(dict(packet, authorized=False))

    def test_fixed_route_rejects_one_delayed_edge_or_a_missing_segment(self):
        packet = dict(route_work=[12,12,5]+[0]*158, delayed_route=False, authorized=False,
                      route_fields=[['a']*9]*6, guard={})
        rules.route_packet((None, packet))
        for tail in ([4,1], [4,0], [6,0], [5,1]):
            changed = dict(packet, route_work=[12,12]+tail+[0]*157)
            with self.assertRaises(ValueError):
                rules.route_packet((None, changed))
        delayed = dict(packet, route_work=[12,12,4,1]+[0]*157, delayed_route=True)
        rules.route_packet((None, delayed), delayed=True)
        with self.assertRaises(ValueError):
            rules.route_packet((None, delayed))

    def test_stream_requires_both_observations_on_every_tick(self):
        def pack(length):
            return base64.b64encode(bytes(length)).decode()
        inputs = dict(pose='a'*64, death='b'*64, home=pack(16), player=pack(52))
        raw = dict(inputs=inputs, frames=4650, paused=12, hashes=pack(64*4650))
        self.assertEqual(len(rules.forest_signature(raw)[1]), 64*4650)
        for key, value in (('frames',4649), ('paused',11), ('inputs',dict(inputs,home='')),
                           ('hashes',pack(64*4650-32))):
            with self.assertRaises(ValueError):
                rules.forest_signature(dict(raw, **{key:value}))

    def test_all_standard_masks_have_a_finite_service_plan(self):
        for mask in range(0, 1 << 14, 2):
            due = rules.appointment(mask)
            self.assertEqual(len(rules.expected_jobs(mask)), due)
            self.assertTrue(28 <= due <= 73)

    def test_follow_through(self):
        ref = {'cases': [fixture()]}
        for key in ('states', 'contacts'):
            candidate = copy.deepcopy(ref)
            candidate['cases'][0][key][-1] = 'f'*64
            with self.assertRaises(ValueError):
                rules.compare_schedule(ref, candidate, True)

    def test_suspension_and_wake_review_cadence(self):
        self.assertEqual(list(rules.review_ticks(117, True)), [123, 130, 143, 150, 157])
        self.assertEqual(list(rules.review_ticks(241, False)), [249])


if __name__ == '__main__':
    unittest.main()
