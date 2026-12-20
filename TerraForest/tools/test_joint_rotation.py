# SPDX-License-Identifier: 0BSD
"""Geometry checks independent of the stored pile recordings."""
from itertools import product
import math
import unittest

import check_joint_rotation as rotation


class FixedRotationTests(unittest.TestCase):
    def test_cube_with_coplanar_and_repeated_points(self):
        cube = list(product((0., .25), repeat=3)) + [(0., .125, 0.), (0., 0., 0.)]
        self.assertEqual(rotation.interior_nm(cube, (.125, .125, .0625)), 62_500_000)
        self.assertEqual(rotation.interior_nm(reversed(cube), (.125, .125, .0625)), 62_500_000)

    def test_oblique_face_rounds_down(self):
        tetra = [(0, 0, 0), (1, 0, 0), (0, 1, 0), (0, 0, 1)]
        self.assertEqual(rotation.interior_nm(tetra, (.25, .25, .25)),
                         math.floor(250_000_000 / math.sqrt(3)))

    def test_no_proof_for_boundary_exterior_or_flat_input(self):
        cube = list(product((-1, 1), repeat=3))
        for vertices, point in [(cube, (1, 0, 0)), (cube, (0, 2, 0)), (cube, (0, 0, math.nan)),
                                (cube[:4], (0, 0, 0)), ([], (0, 0, 0))]:
            with self.subTest(point=point, size=len(vertices)), self.assertRaises(ValueError):
                rotation.interior_nm(vertices, point)

    def test_arm_closure_telescopes_with_off_center_pins(self):
        # The hand and torso both move. Arbitrary intermediate origins must cancel.
        x, y, z = (1, 0, 0), (0, 1, 0), (0, 0, 1)
        links = [None] * 8
        q = [None] * 54
        for i, parent, name in [(6, 1, 'RightArm'), (7, 6, 'RightForeArm'), (8, 7, 'RightHand')]:
            links[i - 1] = (6*i, 6*parent, y, x, name)
        for i, origin in [(1, (4, 2, 7)), (6, (5, 1, 7)), (7, (6, 0, 7)), (8, (7, -1, 7))]:
            q[6*i:6*i+4] = (origin, x, y, z)
        self.assertEqual(rotation.closure_shift(q, links), (0, 0, 0))
        q[6], q[36], q[42], q[48] = (4, 6, 8), (3, 5, 7), (0, 0, 0), (9, -1, 4)
        self.assertEqual(rotation.closure_shift(q, links), (2, -4, -4))
        links[-1] = (48, 36, y, x, 'RightHand')
        with self.assertRaisesRegex(ValueError, 'Wrong arm chain'):
            rotation.closure_shift(q, links)


if __name__ == '__main__':
    unittest.main()
