# SPDX-License-Identifier: 0BSD
"""Known joint frames and first-difference checks for the archived island review."""
import math
import struct
import unittest
from unittest.mock import patch

import analyze_joint_island as review

IDENTITY = ((1., 0., 0.), (0., 1., 0.), (0., 0., 1.))


def rotation(x, y, z, degrees):
    angle = math.radians(degrees)
    c, s, k = math.cos(angle), math.sin(angle), 1-math.cos(angle)
    return ((c+x*x*k, y*x*k+z*s, z*x*k-y*s),
            (x*y*k-z*s, c+y*y*k, z*y*k+x*s),
            (x*z*k+y*s, y*z*k-x*s, c+z*z*k))


def compose(a, b):
    return [review.rotate(a, v) for v in b]


class Frames(unittest.TestCase):
    def test_symmetric_axes(self):
        for i, (limit, twist) in enumerate(review.LIMITS[1:], 1):
            for sign in (-1, 1):
                parent = rotation(0, 0, 1, -69)
                bend = rotation(0, 1, 0, sign*(limit+2))
                turn = rotation(1, 0, 0, sign*(twist+4))
                child = compose(parent, compose(bend, turn))
                swing, roll = review.deviation(parent, child, i)
                self.assertAlmostEqual(swing, 2)
                self.assertAlmostEqual(roll, 4)

    def test_diagonal_bend(self):
        d = math.sqrt(.5)
        diagonal = rotation(0, d, d, 40)
        cone = review.deviation(IDENTITY, diagonal, 3)
        pyramid = review.deviation(IDENTITY, diagonal, 5)
        self.assertAlmostEqual(cone[0], 40-75)
        self.assertAlmostEqual(pyramid[0], math.degrees(2*math.atan(d*math.tan(math.radians(20))))-30)
        self.assertAlmostEqual(pyramid[1], -18)

    def test_invalid_frame(self):
        with self.assertRaises((ValueError, RuntimeError)):
            review.deviation(IDENTITY, rotation(0, 1, 0, 180), 1)
        with self.assertRaises((ValueError, RuntimeError)):
            review.deviation(IDENTITY, [(0., 0., 0.), *IDENTITY[1:]], 1)


class Replay(unittest.TestCase):
    @staticmethod
    def row():
        raw = bytearray(32+1080+12)
        struct.pack_into('<II', raw, 0, 28, 7)
        struct.pack_into('<II', raw, 24, 36, 90)
        return raw

    def compare(self, one, two):
        with patch.object(review.audit.safety, 'key', return_value=('ground_pile', 51, 'solve/7', 0)):
            return review.difference(one, two)

    def test_submillimeter_change(self):
        before = self.row()
        current = before.copy()
        struct.pack_into('<f', current, 32, 2.e-6)
        struct.pack_into('<f', current, 32+72*11, -11.e-6)
        delta = self.compare(before, current)
        self.assertAlmostEqual(delta['pelvis_um'], 2., places=5)
        self.assertAlmostEqual(delta['worst_um'][0], 11., places=5)
        self.assertEqual(delta['worst_um'][1], 'LeftFoot')

    def test_changed_velocity(self):
        for i in (4, 5):
            before = self.row()
            current = before.copy()
            current[32+i*12] = 1
            with self.assertRaisesRegex(ValueError, 'Velocity changed'):
                self.compare(before, current)

    def test_changed_identity_or_packet(self):
        for i in (12, -1):
            before = self.row()
            current = before.copy()
            current[i] = 1
            with self.assertRaisesRegex(ValueError, 'Identity, sleep or contact'):
                self.compare(before, current)


if __name__ == '__main__':
    unittest.main()
