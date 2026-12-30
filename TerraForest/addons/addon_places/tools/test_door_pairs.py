# SPDX-License-Identifier: 0BSD
import copy
import math
import re
import unittest

import door_pairs


class PairedDoors(unittest.TestCase):
    def setUp(self):
        self.spec = dict(id="place.next.test", models=dict(gate=["Gate", "metal", 100]),
                         paired_doors={"gate": .5})
        self.left = [0,0,-1, 0,1,0, 1,0,0, -1,0,5]
        self.right = [0,0,1, 0,1,0, -1,0,0, 1,0,5]

    def leaves(self, *rows):
        return ', '.join(door_pairs.key_row("test/gate", row) for row in rows).encode()

    def test_native_quarter_turn_round_trip(self):
        original = self.leaves(self.left, self.right)
        spec = copy.deepcopy(self.spec)
        closed = door_pairs.compile_pairs(original, spec)
        self.assertIn(b'"test/gate_right/v1"', closed)
        self.assertEqual(self.spec, spec)
        aliases, motion = door_pairs.descriptors(spec)
        self.assertEqual(aliases, {"gate_right":"gate"})
        for data, expected, key in zip(re.findall(rb'Transform3D\(([^)]+)\)', closed),
                                       (self.left, self.right), ("gate","gate_right"), strict=True):
            mat = list(map(float, data.split(b",")))
            pivot, angle = motion[key]
            self.assertEqual(mat[9], expected[9]/2)
            self.assertEqual(mat[11], 5.5)
            self.assertAlmostEqual(mat[9]+mat[0]*pivot,expected[9])
            self.assertAlmostEqual(mat[11]+mat[8]*math.sin(math.radians(angle))*pivot, expected[11])

    def test_turned_duplicate_pairs(self):
        src = self.leaves([1,0,0, 0,1,0, 0,0,1, -3,1,3], [-1,0,0, 0,1,0, 0,0,-1, -3,1,1],
                          self.left,self.right)
        self.assertEqual(door_pairs.compile_pairs(src,self.spec).count(b"gate_right"),2)

    def test_missing_side_nonparallel_tilt_spacing(self):
        for inputs in [(), (self.right,), (self.left,self.left[:9]+self.right[9:]), (self.left,self.left),
                       (self.left, [1]+self.right[1:]), (self.left,self.right[:9]+[4,0,5])]:
            with self.assertRaises(ValueError):
                door_pairs.compile_pairs(self.leaves(*inputs),self.spec)

    def test_ambiguous_names_and_dimensions(self):
        for value in [math.inf,math.nan,0,-1,True,{},6]:
            with self.assertRaises(ValueError):
                door_pairs.descriptors(dict(self.spec,paired_doors={"gate":value}))
        self.spec["models"]["gate_right"] = self.spec["models"]["gate"]
        with self.assertRaises(ValueError):
            door_pairs.descriptors(self.spec)


if __name__ == "__main__":
    unittest.main()
