# SPDX-License-Identifier: 0BSD
import json
import unittest
from unittest.mock import patch

import analyze_simulation_step as report


def sample():
    return dict(authority_tick=800, authority_dropped=0, physics_hz=60, route_units=8, route_limit=12,
                probes=2, callbacks_cycles=100, tail_cycles=90, world_start_us=30, world_us=1100,
                doors_start_us=1200, doors_us=49, combat_start_us=1300, combat_us=100,
                open_probe_us=15, callbacks_us=2210, close_probe_us=90, tail_us=700, host_us=700,
                actors_us=50, player_us=300, body_us=600)


class SimulationStepTests(unittest.TestCase):
    def test_partition_has_no_overlap_or_subtraction_of_probes(self):
        parts = report.partition(sample(), 799)
        self.assertEqual(parts['step'], 3000)
        self.assertEqual(parts['world_other'], 50)
        self.assertEqual(parts['unassigned'], 346)
        self.assertEqual(parts['boundary'], 105)
        self.assertEqual(parts['joint'], 1300)
        self.assertEqual(parts['residual'], 1595)
        self.assertEqual(parts['due'], 1)
        self.assertEqual(report.partition(dict(sample(), tail_us=701), 800)['step'], 3001)

    def test_reject_bad_enclosure_and_service(self):
        for key, value in (('callbacks_us', 1399), ('doors_start_us', 1129), ('world_us', 1049),
                           ('world_start_us', 14), ('body_us', 947), ('authority_dropped', 1),
                           ('authority_tick', 801), ('physics_hz', 120), ('route_units', 13),
                           ('route_limit', 16), ('probes', 3), ('tail_cycles', 0)):
            with self.subTest(key=key), self.assertRaises(ValueError):
                report.partition(dict(sample(), **{key:value}), 799)

    def test_consecutive_authority(self):
        row = sample()
        trace = dict(initial_authority=799, columns=list(row), rows=[list(row.values())]*2)
        _, parts = report.steps(trace)
        self.assertEqual([item['due'] for item in parts], [1, 0])
        trace['rows'].append(trace['rows'][0])
        with self.assertRaises(ValueError):
            report.steps(trace)

    def test_frozen_tick_measures_every_dispatch(self):
        data = [[1000+i, 300, 2400, 100000, 700000, 0, 0] for i in range(420)]
        def packed():
            return [f'WHOLE_STEP {i} '+json.dumps(data[i:i+60]) for i in range(0,420,60)]
        costs = [300]*420
        self.assertEqual(report.fixed_parts(packed(), costs), data)
        for incomplete in (packed()[1:], packed()[:-1], packed()+packed()[:1]):
            with self.assertRaises(ValueError):
                report.fixed_parts(incomplete, costs)
        for key, value in ((0, 0), (1, 299), (2, 0), (3, -1), (4, 0), (5, 1.5)):
            old = data[419][key]
            data[419][key] = value
            with self.assertRaises(ValueError):
                report.fixed_parts(packed(), costs)
            data[419][key] = old

    def test_denominator_and_first_overrun(self):
        rows = [dict(tick=40+i, residents=12, body_ticks=n) for i, n in enumerate((12, 11, 12))]
        parts = [dict(step=3000, joint=2500, residual=400),
                 dict(step=3500, joint=3100, residual=300),
                 dict(step=5500, joint=2200, residual=3200)]
        result = report.coverage(rows, parts)
        self.assertEqual((result['roster_gap'], result['partial_steps'], result['partial_residual_misses']),
                         (1, 1, 0))
        self.assertEqual(result['first_over_3ms']['step'], dict(tick=41, us=3500))
        self.assertEqual(result['first_over_3ms']['residual'], dict(tick=42, us=3200))
        rows[2]['body_ticks'] = 9
        self.assertEqual(report.coverage(rows, parts)['partial_residual_misses'], 1)
        rows[2]['body_ticks'] = 13
        with self.assertRaises(ValueError):
            report.coverage(rows, parts)

    def test_fixture_demands_only_the_recorded_schedule(self):
        data = dict(mode='reference', routes=[1]*420, replay=True)
        args = ['--max-fps', '60', '--script', 'res://tests/zombie_pressure.gd', '--',
                '--temporary', '--world-slot=test', '--derived-cache=cache', '--check-evidence-dir=out',
                '--lab-exclusive-runtime', '--lab-runtime-watch', '--crowd-steps', '--spacing-lab',
                '--whole-step', '--spacing-clock-replay', '--spacing-live=reference',
                '--spacing-units='+'01'*420]
        report.check_fixture(args, data)
        for command in (args[2:], args+['--extra'], args+['--whole-step'], args[:-1],
                        args[:-1]+['--spacing-units='+'02'*420]):
            with self.assertRaises(ValueError):
                report.check_fixture(command, data)
        with self.assertRaises(ValueError):
            report.check_fixture(args, dict(data, replay=False))

    def test_duplicate_fixed_receipt_rejected_even_under_a_new_name(self):
        data = dict(routes=[1]*420, samples=6720, contacts=1, damage=0, tick_us=[100]*420)
        receipt = dict(utc='same', result=dict(resources=dict(exceeded=False, peak_private_commit_bytes=10)))
        with (patch.object(report, 'read_replay', return_value=((), ['--whole-step'], [])),
              patch.object(report, 'validate_play', return_value=(data, {})),
              patch.object(report, 'check_fixture'),
              patch.object(report, 'fixed_parts', return_value=[[11, 100, 100, 1, 2, 0, 0]]*420),
              patch.object(report.Path, 'read_bytes', return_value=json.dumps(receipt).encode())):
            with self.assertRaisesRegex(ValueError, 'Repeated headless'):
                report.fixed([report.Path('one'), report.Path('two')])

    def test_only_ordered_unique_owner_samples(self):
        row = sample()
        with self.assertRaises(ValueError):
            report.steps(dict(initial_authority=799, columns=list(row)+['tail_us'],
                              rows=[list(row.values())+[90]]))
        with self.assertRaises(ValueError):
            report.steps(dict(initial_authority=True, columns=list(row), rows=[list(row.values())]))
        for field in ('host_us', 'callbacks_cpu_us', 'tail_us', 'authority_tick'):
            with self.subTest(field=field), self.assertRaises(ValueError):
                report.partition(dict(row, **{field: -1}), 799)

    def test_residual_table_includes_every_miss_once(self):
        item = dict(tick=42, world_other=100, doors=50, combat=80, actors=120, player=300,
                    unassigned=400, tail=1951, residual=3001)
        full = dict(residual_misses=[item], over_3ms=dict(residual=1))
        empty = dict(residual_misses=[], over_3ms=dict(residual=0))
        data = report.residual_table([full, empty])
        self.assertEqual(len(data.splitlines()), 3)
        self.assertIn('Settlement 42 | 100 | 50 | 80 | 120 | 300 | 400 | 1951 | 3001 |', data)
        for bad in (dict(full, residual_misses=[]),
                    dict(full, residual_misses=[dict(item, tail=1952)]),
                    dict(full, residual_misses=[dict(item, tail=1950, residual=3000)])):
            with self.assertRaises(ValueError):
                report.residual_table([empty, bad])

    def test_inclusive_clock_limit_and_unstable_median(self):
        self.assertTrue(report.clocks([100, 100, 110], [110, 110, 110]))
        for clock in (None, [], [10], [0,0,0], [100,101,111], [111,111,112], [100,120,110]):
            self.assertFalse(report.clocks(clock, [100,100,100]))

    @patch.object(report, 'walk')
    def test_controls_cannot_be_duplicated_or_crossed(self, walk):
        a = dict(identity='a', route='saved', receipt='1', start='start', conditions={'MHz':[100,100,110]})
        b = dict(a, receipt='2')
        c = dict(a, receipt='3', route='flats')
        d = dict(c, receipt='4', conditions={'MHz':[100, 115, 135]})
        walk.side_effect = [a,c,d,b]
        self.assertEqual(report.walk_controls(range(4))['clock_comparable'], dict(saved=True,flats=False))
        for bad in (a, dict(b, start='other'), dict(b, identity='wrong'), dict(b, route='flats')):
            walk.side_effect = [a, c, d, bad]
            with self.assertRaises(ValueError):
                report.walk_controls(range(4))
        walk.side_effect = [a, b, c, d]
        with self.assertRaisesRegex(ValueError, 'registered route order'):
            report.walk_controls(range(4))


if __name__ == '__main__':
    unittest.main()
