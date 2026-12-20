# SPDX-License-Identifier: 0BSD
"""Contract tests for the M2.6 reader. No game installation or captures required."""
from copy import deepcopy
import unittest

import analyze_shared_simulation as step


def sample():
    interval = [100, 8, 0, 0, 4, 0, -16, 0]
    rows = []
    draw = 3
    for i in range(1, 97):
        following = i in step.CATCH_UP
        rows.append([i, draw, following, 30, 20, 50, *interval])
        draw += int(not following)
    return dict(hz=10_000_000, workers=12, scene_peak=45, engine_peak=50, memory=[10, 20, 30, 0],
                double_request=1, lifetime=[1, 1, 1, 1, 1, 1, 2], empty=[interval]*32,
                clocks=[[*w, 0, 64, *interval] for w in step.CLOCKS], timings=rows,
                fields=['0'*192]*96, ticks=['a'*64]*96, store_fields=['c'*64]*6,
                stores='d'*64, digest='e'*64, rates=[60]*19+[120]*48+[60]*29,
                moves=93, authority=35, elapsed=143/120, route_units=37, readiness=518,
                motion=[1.0]*6, mode='shared', stamp='fixture', peak_private=90)


class SharedStep(unittest.TestCase):
    def test_complete(self):
        d = sample()
        step.validate_data(d, 'shared')
        step.compare(d, deepcopy(d))
        result = step.summarize(d)
        # Worker CPU may overlap. Only the enclosing interval counts as elapsed.
        self.assertEqual(result['scene']['wall_100ns'], 9600)
        self.assertEqual(result['scene']['pool_cycles'], 384)
        self.assertEqual(result['scene']['deadline']['count'], 96)
        self.assertEqual(result['scene']['net_bytes'], -1536)

    def test_incomplete_or_double_charged_interval(self):
        for column, value in [(0, 22), (1, 99), (2, False), (3, 31), (6, 105), (10, -1)]:
            d = sample()
            d['timings'][20][column] = value
            with self.subTest(column=column), self.assertRaises(ValueError):
                step.validate_data(d, 'shared')

    def test_state_and_reader(self):
        d = sample()
        for key in ('stores', 'workers', 'route_units', 'fields', 'readiness'):
            with self.subTest(key=key), self.assertRaises(ValueError):
                step.compare(d, dict(d, **{key: None}))
        changed = deepcopy(d)
        changed['ticks'][35] = 'f'*64
        with self.assertRaisesRegex(ValueError, 'step 36'):
            step.compare(d, changed)
        for key, value in [('double_request', 2), ('lifetime', None), ('moves', 92),
                           ('rates', [60]*96), ('empty', []), ('clocks', []), ('store_fields', [])]:
            with self.subTest(key=key), self.assertRaises(ValueError):
                step.validate_data(dict(d, **{key: value}), 'shared')

    def test_clock_work(self):
        for column in range(6):
            d = sample()
            d['clocks'][3][column] = -1
            with self.subTest(column=column), self.assertRaises(ValueError):
                step.validate_data(d, 'shared')

    def test_gate_requires_every_pair(self):
        values = [10, 12, 12, 10, 5, 10, 10, 3, 3, 12, 10, 14]
        report = step.contrast(values, 2)
        self.assertEqual(report['savings'], [1, 2.5, 3.5, 4.5, -2])
        self.assertEqual((report['noise'], report['clears'], report['worse']), (1, 3, 1))
        with self.assertRaises(ValueError):
            step.contrast(values[:-1], 2)
        self.assertEqual(step.contrast([10]*12, 1)['noise'], 1)

    def test_bad_launch_cannot_contribute_timing(self):
        args = ['engine', '--path', 'project', '--log-file', 'out', '--headless', '--max-fps', '60',
                '--fixed-fps', '60', '--script', 'res://tests/shared_simulation_step.gd', '--', '--temporary',
                '--world-slot=check', '--derived-cache=cache', '--check-evidence-dir=report',
                '--lab-exclusive-runtime', '--lab-runtime-watch', '--shared-step-check', '--crowd-steps',
                '--spacing-lab', '--spacing-clock-replay', '--separate-lanes', '--tf-clock-roster',
                '--tf-shared-step']
        hashes = dict.fromkeys(('world', 'clock', 'fixture', 'meter', 'runner', 'binaries', 'actors'), 'a'*64)
        record = dict(command=args, inputs=dict(hashes, engine=step.ENGINE), utc='fixture', previous=['a'],
                      mode='shared', scope=step.SCENE, required_text=step.COMPLETE)
        for override in [dict(command=args[:-1]), dict(command=args+['--extra']), dict(mode='clock'),
                         dict(previous=[]), dict(inputs=dict(hashes, engine='a'*64))]:
            with self.subTest(key=next(iter(override))), self.assertRaises(ValueError):
                step.validate_session(dict(record, **override), 'fixture', ['a'], 'shared')

    def test_path_rejected_before_io(self):
        for value in ('../20261220T000000000000Z', '20261220', 42):
            with self.subTest(value=value), self.assertRaises(ValueError):
                step.files(value)


if __name__ == '__main__':
    unittest.main()
