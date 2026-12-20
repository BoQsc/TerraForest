# SPDX-License-Identifier: 0BSD
"""Check the fallen-rig proposal against R4 source without an engine or captures."""
from itertools import product
import unittest

import check_fallen_rig as design
import check_m2_architecture as limbs


class Topology(unittest.TestCase):
    def test_authored_anatomy_and_mass(self):
        source = design.ACTOR.read_text(encoding='utf-8')
        design.check_definition(source)
        for old, new in (('"bone": "LeftHand"', '"bone": "RightHand"'),
                         ('"parent": "shin_l"', '"parent": "torso"'),
                         ('"mass": 19.0', '"mass": 18.0'),
                         ('1.25 if part.begins_with("foot")', '1.0 if part.begins_with("foot")')):
            with self.subTest(field=old), self.assertRaises(ValueError):
                design.check_definition(source.replace(old, new))

    def test_complete_branch_space(self):
        self.assertEqual(design.check_cuts(), 512)
        self.assertEqual(design.count(range(15)), (15, 14, 33, 65300))

    def test_hand_keeps_an_owner_after_cut(self):
        owners = design.partition([5])
        self.assertEqual(design.count([i for i, v in enumerate(owners) if not v]), (14, 13, 23, 64550))
        self.assertEqual(design.count([5]), (1, 0, 10, 750))
        self.assertEqual(owners[8], 0)

    def test_previous_cut_and_physical_parent(self):
        owners = design.partition([5, 3, 10])
        self.assertEqual(owners[3:6], (3, 3, 5))
        self.assertEqual(owners[9:12], (0, 10, 10))
        self.assertEqual(design.PARENT[9], 0)
        self.assertEqual(design.PARENT[3], 1)
        self.assertEqual(design.count([3, 4]), (2, 1, 2, 3700))
        self.assertEqual(design.count([10, 11]), (2, 1, 2, 4450))

    def test_invalid_forest(self):
        for bad in ([0], [1], [2, 2], [15], [-1]):
            with self.assertRaises(ValueError):
                design.partition(bad)
        for bad in ([], [0, 0], [0, 5], [15], [-1]):
            with self.assertRaises(ValueError):
                design.count(bad)


class InteractiveLimbs(unittest.TestCase):
    def test_graph(self):
        self.assertEqual(limbs.verify_cuts(), (8192, 32768, 512))
        bodies, joints, roots = limbs.layout([])
        self.assertEqual(bodies, (0, 0, 2, 3, 4, 4, 6, 7, 7, 9, 10, 10, 12, 13, 13))
        self.assertEqual(joints, {2: 0, 3: 0, 4: 3, 6: 0, 7: 6, 9: 0, 10: 9, 12: 0, 13: 12})
        self.assertEqual(set(roots), {0})

    def test_distal_cut_before_arm_and_leg(self):
        bodies, joints, roots = limbs.layout([5, 3, 11, 10])
        self.assertEqual(bodies[3:6], (3, 4, 5))
        self.assertEqual(roots[3:6], (3, 3, 5))
        self.assertEqual(roots[9:12], (0, 10, 11))
        self.assertEqual(joints[4], 3)
        self.assertTrue({3, 5, 10, 11}.isdisjoint(joints))

    def test_counts_include_retiring_and_pending_owners(self):
        self.assertEqual(limbs.resources(16, 12, 2, 2, 2), (14, 14, 32, 140, 126, 210, 196))
        self.assertEqual(limbs.resources(16, 12, 0, 16, 2), (0, 28, 30, 280, 252, 420, 392))
        with self.assertRaises(ValueError):
            limbs.resources(16, 12, 2, 16, 2)
        for bad in ([0], [1], [15], [2, 2], [4.5]):
            with self.assertRaises(ValueError):
                limbs.layout(bad)


class Features(unittest.TestCase):
    labels = ['Palm']+[d+str(i) for d in ('Thumb', 'Index', 'Middle', 'Ring', 'Pinky')
                      for i in (1, 2, 3)]

    def test_input_order_is_independent_of_physical_roles(self):
        mapping = design.order(self.labels)
        self.assertEqual(mapping, (0, 1, 2, 3, 4, 5, 6, 4, 5, 6, 7, 8, 9, 7, 8, 9))
        self.assertEqual(design.order(self.labels[::-1]), mapping[::-1])

    def test_no_missing_or_duplicate_features(self):
        for extra in ('Palm', 'Index4'):
            with self.assertRaises(ValueError):
                design.order([*self.labels[:-1], extra])
        with self.assertRaises(ValueError):
            design.order(self.labels[:-1])

    def test_added_material_and_input_overlap(self):
        def cube(x):
            return [(x+dx, dy, dz) for dx, dy, dz in product((-.01, .01), repeat=3)]
        clouds = {name: cube(-.05) for name in self.labels}
        self.assertEqual(design.bridge(clouds)[0], 0.)
        clouds['Middle2'] = cube(.05)
        distance, pair, _ = design.bridge(clouds)
        self.assertEqual(pair, ('Index2', 'Middle2'))
        self.assertAlmostEqual(distance, .03)
        # Another original piece covers every sampled midpoint.
        clouds['Palm'] = cube(0.)
        self.assertAlmostEqual(design.bridge(clouds)[0], 0.)

    def test_reach_bound_is_symmetric(self):
        a, b = [(-.01, 0., 0.)], [(.03, 0., 0.)]
        self.assertAlmostEqual(design.added_reach(a, b), .02)
        self.assertEqual(design.added_reach(a, b), design.added_reach(b, a))
        self.assertEqual(design.added_reach(a, a+b), 0.)
        self.assertEqual(design.added_reach(b, b), 0.)

    def test_axes_are_distinct(self):
        self.assertEqual(len(design.AXES), 98)
        self.assertEqual(len(set(design.UNITS)), 98)
        self.assertEqual(sum(max(map(abs, p)) == 1 for p in design.AXES), 26)

    def test_rigid_pair_bound_uses_transformed_points(self):
        axes = [(0., 1., 0.), (-1., 0., 0.), (0., 0., 1.)]
        states = [(10., 0., 0.), *axes, None, None, (10., .5, 0.), *axes, None, None]
        pair = (0, 1, (0., 0., 0.), (.5, 0., 0.), 1., 'child')
        self.assertEqual(dict(design.locked_error([pair], states)), {'child': 0.})
        states[6] = (10., .25, 0.)
        self.assertEqual(dict(design.locked_error([pair], states)), {'child': 125.})


if __name__ == '__main__':
    unittest.main()
