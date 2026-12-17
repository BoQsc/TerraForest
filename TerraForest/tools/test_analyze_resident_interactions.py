# SPDX-License-Identifier: 0BSD
"""Geometry checks for the collision ownership record. No artifacts required."""
import unittest

from analyze_resident_interactions import correction_bound, rigid_bound


class RigidBound(unittest.TestCase):
    def test_change_of_root_and_orientation(self):
        before = [(0,0,0), (1,0,0), (0,2,0)]
        moved = [(9-z,4+y,2+x) for x,y,z in before]
        self.assertEqual(rigid_bound(before, moved)[0], 0)

    def test_witness_can_exclude_the_root(self):
        before = [(0,0,0), (-1,0,0), (1,0,0)]
        after = [(0,0,0), (-2,0,0), (2,0,0)]
        self.assertEqual(rigid_bound(before, after), (1,1,2))
        self.assertEqual(rigid_bound(after, before), (1,1,2))

    def test_a_single_endpoint_cannot_hide_a_length_change(self):
        before = [(0,0,0), (1,0,0)]
        self.assertAlmostEqual(rigid_bound(before, [(0,0,0), (1.6,0,0)])[0], .3)

    def test_best_independent_correction(self):
        before = [(0,0,0), (1,0,0), (2,0,0), (3,0,0)]
        moved = [(0,0,0), (1,0,0), (2,0,0), (5,0,0)]
        self.assertEqual(correction_bound(before, moved, 0), rigid_bound(before, moved)[0])
        self.assertEqual(correction_bound(before, moved, 1), 0)
        stretched = [(2*x,0,0) for x,_,_ in before]
        self.assertEqual(correction_bound(before, stretched, 1), 1)
        self.assertEqual(correction_bound(before, stretched, 2), .5)
        for count in (-1, 3):
            with self.assertRaises(ValueError):
                correction_bound(before, moved, count)

    def test_reject_incomplete_observations(self):
        for start, end in [([], []), ([(0,0,0)], [(0,0,0)]), ([(0,0,0)]*2, [(0,0,0)]*3)]:
            with self.assertRaises(ValueError):
                rigid_bound(start, end)


if __name__ == '__main__':
    unittest.main()
