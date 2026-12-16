# SPDX-License-Identifier: 0BSD
"""Arithmetic and attribution regressions for the offline M2 design review."""
from fractions import Fraction
import unittest

import analyze_simulation_design as design


def walking_row():
    return dict(tick=40, host_us=900, body_us=1100, intent_us=360, guard_us=120,
                planning_us=250, corpses_us=300, residency_us=510, movement_us=400,
                animation_us=200, ragdolls_us=50, open_probe_us=15, close_probe_us=25,
                tail_us=600, callbacks_us=2375, world_start_us=15, world_us=1045,
                actors_us=30, player_us=75, doors_start_us=1210, doors_us=40, combat_us=15)


def event():
    return dict(tick=40, step=3000, host=900, bodies=1100, models_us=130, boundary=40,
                other_callbacks_us=30, player=75, actors=30, doors=40, world_other=40,
                combat=15, scene_us=230, server_us=370, multiple=True)


class Evidence(unittest.TestCase):
    def test_nested_scopes(self):
        r = design.route_step(walking_row(), event())
        self.assertEqual((r.project, r.other, r.tail, r.boundary), (21300, 2300, 6000, 400))
        self.assertEqual(r.parts, (3500, 3800, 2500, 1200, 4000, 2000, 3000, 1300, 2300, 3700))
        self.assertEqual((r.key, r.gap, r.catch_up, r.whole), ('40', 1500, True, 30000))
        self.assertEqual(r.unassigned, 300)

    def test_no_model_credit_for_unmeasured_gap(self):
        r = design.route_step(walking_row())
        self.assertEqual((r.project, r.other, r.gap), (20000, 3600, 1500))
        self.assertEqual(r.unassigned, 1600)
        with self.assertRaises(ValueError):
            design.exclusions([r])
        row = walking_row()
        del row['doors_start_us']
        self.assertIsNone(design.route_step(row).gap)

    def test_only_scale_marked_callbacks(self):
        r = design.route_step(walking_row())
        self.assertEqual(design.sensitivity([r], 1, 1, 2, hold_unknown=True)[1], 100)
        self.assertEqual(design.sensitivity([r], 1, 1, 2)[1], 180)
        with self.assertRaises(ValueError):
            design.route_step(walking_row() | dict(doors_us=400))

    def test_bad_nesting_and_join(self):
        for changed in (dict(guard_us=370), dict(movement_us=510), dict(corpses_us=520),
                        dict(planning_us=391), dict(doors_start_us=1100), dict(tick=41)):
            with self.subTest(changed=changed), self.assertRaises(ValueError):
                design.route_step(walking_row() | changed, event())
        for changed in (dict(scene_us=231), dict(player=77), dict(boundary=35),
                        dict(bodies=1000), dict(models_us=-1, other_callbacks_us=161)):
            with self.subTest(changed=changed), self.assertRaises(ValueError):
                design.route_step(walking_row(), event() | changed)

    def test_fixture_clock(self):
        row = dict(service=800.3, lifetime=99.7, host=400, callbacks=1200, defer=30,
                   timers=10, scene=140, server=320.1, step=3000.1)
        result = design.fixture_step('fixed', 1, row)
        self.assertEqual((result.key, result.project, result.tail), ('fixed/1', 25000, 5001))
        self.assertEqual(design.sensitivity([result], 1, 1), (1, Fraction(-1, 10), 'fixed/1'))
        for step in (3000, 3000.09):
            with self.assertRaises(ValueError):
                design.fixture_step('fixed', 0, row | dict(step=step))

    def test_cooperative_setup_is_unmatched(self):
        row = dict(service=800, lifetime=100, host=400, callbacks=1200, defer=30,
                   timers=10, scene=140, server=350, step=3030, action='configure',
                   corpse=0, bones=0, awake=0, active=0, remaining=0)
        gap = row | dict(action='gap')
        slower = gap | dict(service=400, callbacks=1700, step=3130)
        both, same, common = design.repeated_steps('fixed', [row, row, gap], [gap, row, slower])
        self.assertEqual((both, same, common), (3, 2, [(2, 30300, 22300)]))
        with self.assertRaises(ValueError):
            design.repeated_steps('fixed', [gap], [row | dict(action='fit')])
        with self.assertRaises(ValueError):
            design.repeated_steps('fixed', [gap], [gap | dict(remaining=1)])


class Bounds(unittest.TestCase):
    def test_exact_deadline_including_overhead(self):
        r = design.route_step(walking_row(), event())
        self.assertEqual(design.sensitivity([r], 1, 1), (0, 0, '40'))
        self.assertEqual(design.sensitivity([r], 1, 1, extra_us=1), (1, -1, '40'))
        self.assertEqual(design.sensitivity([r], 1, 1, probes=False), (0, 40, '40'))
        self.assertEqual(design.sensitivity([r], 8, 7, 2)[1],
                         3000 - 40 - Fraction(2130, 8) - Fraction(600, 7) - 115)
        with self.assertRaises(ValueError):
            design.sensitivity([r], 0, 1)
        with self.assertRaises(ValueError):
            design.sensitivity([r], 1, 1, extra_us=-1)

    def test_binding_changes_by_owner(self):
        a = design.Step('a', 45000, 3000, 6000, 1000)
        b = design.Step('b', 5000, 40000, 4000, 300)
        self.assertEqual(design.retained([a, b], tail=0), (Fraction(8, 15), 'a'))
        self.assertEqual(design.retained([a, b], project=0), (Fraction(13, 20), 'b'))
        self.assertEqual(design.retained([a, b], tail=1), (Fraction(-14, 5), 'b'))
        self.assertEqual(design.retained([a, b], tail=Fraction(1, 2), project=Fraction(1, 2),
                                         other=None, probes=True), (Fraction(5, 6), 'a'))
        self.assertEqual(design.percentage(Fraction(2, 3)), '66.66%')
        self.assertEqual(design.percentage(Fraction(-1, 3)), '-33.34%')

    def test_zero_demand_cannot_hide_a_miss(self):
        with self.assertRaises(ValueError):
            design.retained([design.Step('a', 0, 31000, 0, 0)], tail=1)
        with self.assertRaises(ValueError):
            design.retained([design.Step('a', 0, 0, 0, 0)])

    def test_all_subsets_against_direct_sums(self):
        rows = [design.route_step(walking_row(), event())]
        for j in (5, 6, 8, 9):
            costs = tuple(30000 if i == j else 20 * (i + 1) for i in range(10))
            rows.append(design.Step(str(j), sum(costs[:-2]), sum(costs[-2:]), 400, 1000, costs))
        charged, free = design.exclusions(rows)
        self.assertEqual(len(charged), 1024)
        for i in range(1024):
            keep = [k for k in range(10) if not (i >> k) & 1]
            totals = [sum(row.parts[k] for k in keep) for row in rows]
            self.assertEqual(charged[i], sum(v + r.other > 30000 for v, r in zip(totals, rows)))
            self.assertEqual(free[i], sum(v > 30000 for v in totals))
        self.assertEqual(design.smallest(charged, free), ['NRSP'])
        self.assertEqual(charged[design.mask('NRSP')], 0)

    def test_missing_duplicate_or_stale_tables(self):
        doc = '<!-- design:proof -->\nvalue\n<!-- /design -->'
        self.assertEqual(design.check_doc({'proof': 'value'}, doc), 1)
        for text in ('', doc + doc, doc.replace('value', 'old')):
            with self.assertRaises(ValueError):
                design.check_doc({'proof': 'value'}, text)


if __name__ == '__main__':
    unittest.main()
