# SPDX-License-Identifier: 0BSD
"""Exercise the contact gate with small geometry and the checked-in historical fixtures."""
import math
import unittest

import analyze_resident_contacts as gate


class ContactRequirements(unittest.TestCase):
    def test_rigid_reframe_and_bound(self):
        points = [(0, 0, 0), (3, 0, 0), (0, 4, 0), (1, 1, 0)]
        moved = [(7-z, 9+x, y-2) for x, y, z in points]
        self.assertEqual(gate.diameter(points), 5)
        self.assertEqual(gate.diameter(moved), 5)
        # Centred intervals of lengths 2 and 6 attain the bound with length 4.
        widths = [gate.diameter([(-r, 0, 0), (r, 0, 0)]) for r in (1, 3)]
        self.assertEqual(gate.rigid_error(max(widths) - min(widths)), 1)
        for incomplete in ([], [(1, 2, 3)], [(0, 0, 0), (math.nan, 0, 1)]):
            with self.assertRaises(ValueError):
                gate.diameter(incomplete)

    def test_strict_limits_before_rounding(self):
        limits = dict(linear=12, angular=120, anchor_error=.080, radius=2.5)
        below = {k: math.nextafter(v, 0) for k, v in limits.items()}
        self.assertEqual(gate.violations(below), [])
        for key, limit in limits.items():
            for value in (limit, math.nan, math.inf, -.001):
                self.assertEqual(gate.violations({**below, key: value}), [key])

    def test_historical_controls(self):
        table = gate.history()
        self.assertEqual(gate.DOC.read_text(encoding='utf-8').count(table), 1)

    def test_release_cameras_may_only_change_projection(self):
        grip, other = gate.release_views()
        row = other['physics_samples'][0]
        row['screen_pixel'][0] += 1
        gate.ladder(grip, other)
        row['position'][0] += .00001
        with self.assertRaises(ValueError):
            gate.ladder(grip, other)
        with self.assertRaises(ValueError):
            gate.ladder(grip, grip)

    def test_missing_coverage_and_stranded_support_fail(self):
        for mutate in (lambda cases: cases.pop(),
                       lambda cases: cases[1].update(hz=30),
                       lambda cases: cases[7]['settled']['details'][0]['stats'].update(groups=1),
                       lambda cases: cases[2].update(support_drop_moved=3),
                       lambda cases: cases[4]['pushed'].update(ccd=False),
                       lambda cases: cases[5]['lowered'].update(joints=False),
                       lambda cases: cases[6]['pushed'].update(linear=12)):
            data = gate.read('pack-stress')
            mutate(data['cases'])
            with self.assertRaises(ValueError):
                gate.stress(data, gate.CASES, 60)

    def test_reaching_the_target_without_contact_fails(self):
        for key, value in (('direction', gate.DIRECTIONS[1]), ('contacts', 0), ('highest', .1),
                           ('torso_speed', 3), ('end', '(nan,0,0)'), ('end', '(10,0,0)')):
            data = gate.read('walk')
            data['routes'][0][key] = value
            with self.assertRaises(ValueError):
                gate.walk(data)

    def test_timing_and_displacement_both_matter(self):
        for change in ({'immediate': None}, {'displacement': .001}, {'linear': .1}):
            data = gate.read('forest')
            row = data['rows'][-3]
            if 'linear' in change:
                row['immediate']['linear'] = .1
            row.update(change)
            with self.assertRaises(ValueError):
                gate.wakes(data)


if __name__ == '__main__':
    unittest.main()
