# SPDX-License-Identifier: 0BSD
"""Offline invariants for the stock-world completion trace."""
from copy import deepcopy
import unittest
from unittest.mock import patch

import analyze_world_boundary as b


def fixture(owned=True, deep=False):
    data = dict(owned=owned, deep=deep, hz=b.INTERVAL, workers=4,
                duplicate_domains=1 if owned else 2, duplicate_authority=1 if owned else 2,
                idle_hooks=[0, 0], hooks=[0, 0], lifetime=[2, 1, 3, 3, 9, 9, 2],
                work=[96, 35, 93, 518, 37, 0, 636], static_work=[7, 7, 8, 6, 3, 21, 3, 3, 4, 2, 3, 9],
                changes=[x for r in b.expected_changes() for x in r],
                ticks=['a'*64]*96, stores=['b'*64]*6, motion=[1.0]*6, deep_reads=192 if deep else 0,
                snapshot_hash='c'*64 if deep else '', digest='d'*64, elapsed=143/120,
                rates=[60]*19+[120]*48+[60]*61, deltas=[2]*19+[1]*49+[2]*28,
                turns=[], samples=[], static_open=45, static_closed=46, engine_peak=47)
    for k in ('memory_open', 'memory_closed', 'memory'):
        data[k] = [50, 60, 55, 10]
    previous = elapsed = 0
    frame = draw = 10
    qpc = 123456
    for i in range(1, 129):
        if i <= 96:
            elapsed += data['deltas'][i-1]
            due = elapsed//4
            data['turns'].extend([due, 12345 if due > previous else 1345, i*518//96,
                                  i-min(3, max(0, i-39)), i*37//96])
            previous = due
        following = int(i in b.CATCH_UP)
        markers = [qpc+j*100 for j in range(11)]
        if i > 96:
            markers[4:8] = [markers[3]]*4
        data['samples'].extend([frame, draw, following, *markers,
                                1000, 0, 3000, 50, -10, -1, 1, 1, 3200, 0, 1, 20000, 30000])
        frame += 1
        draw += 1-following
        qpc = markers[-1] + (0 if following else 500)
    return data


class Boundary(unittest.TestCase):
    def test_partition(self):
        for mode in ('reference', 'owned', 'deep-reference', 'deep-owned'):
            trace = b.validate_data(fixture(mode.endswith('owned'), mode.startswith('deep')), mode)
            summary = b.summary(trace[:96])
            self.assertEqual(summary['total'], 96000)
            self.assertEqual(summary['signal_total'], 76800)
            self.assertEqual(summary['catch_up'], 25)
            self.assertEqual(summary['pool_cpu'], 96*30000)
            self.assertEqual(summary['deadline']['over'], 0)
            self.assertEqual(summary['outside_host']['peak'], 900)
            self.assertEqual(b.summary(trace[96:])['models'], 0)

    def test_last_observer_is_charged(self):
        d = fixture()
        # A step at the limit through handoff still misses after inspection.
        for index in (11, 12, 13):
            d['samples'][index] += 29200
        for index in range(b.WIDTH, len(d['samples']), b.WIDTH):
            for j in range(3, 14):
                d['samples'][index+j] += 29200
        rows = b.validate_data(d, 'owned')
        result = b.summary(rows[:96])
        self.assertEqual(result['through_signal_deadline']['peak'], 30000)
        self.assertEqual(result['misses'], [1])
        self.assertEqual(result['deadline']['margin'], -200)

    def test_no_hidden_catch_up_work(self):
        for pos, delta in [(21*b.WIDTH+3, 1), (21*b.WIDTH+3, -1), (21*b.WIDTH+1, 1),
                           (20*b.WIDTH+2, -1), (10, 5000), (22, -4000), (96*b.WIDTH+8, 1)]:
            d = fixture()
            d['samples'][pos] += delta
            with self.assertRaises(ValueError):
                b.validate_data(d, 'owned')

    def test_rate_release_uses_delivered_delta(self):
        d = fixture()
        d['deltas'][67] = 2
        with self.assertRaises(ValueError):
            b.validate_data(d, 'owned')
        d = fixture()
        d['turns'][67*5:67*5+2] = [22, 12345]
        with self.assertRaises(ValueError):
            b.validate_data(d, 'owned')

    def test_membership_and_work(self):
        for field, i in [('changes', 2), ('changes', -4), ('changes', -3), ('changes', -2),
                         ('static_work', 2), ('work', -2), ('turns', 1), ('turns', 39*5+3),
                         ('idle_hooks', 0), ('hooks', 1), ('lifetime', 1)]:
            d = fixture()
            d[field][i] += 1
            with self.assertRaises(ValueError, msg=field):
                b.validate_data(d, 'owned')
        d = fixture()
        d['duplicate_domains'] = 2
        with self.assertRaises(ValueError):
            b.validate_data(d, 'owned')

    def test_updated_store_and_changed_state(self):
        a = fixture()
        other = fixture(False, True)
        b.compare(a, other)
        for key in ('ticks', 'stores', 'changes', 'motion'):
            d = deepcopy(other)
            d[key][1] = 'f'*64
            with self.assertRaises(ValueError):
                b.compare(a, d)
        d = deepcopy(other)
        d['snapshot_hash'] = 'e'*64
        with self.assertRaises(ValueError):
            b.compare(other, d)
        with self.assertRaises(ValueError):
            b.validate_data(other, 'reference')

    def test_receipt_rejects_another_mode_or_engine(self):
        args = ['godot', '--path', 'project', '--log-file', 'out', '--headless', '--max-fps', '60',
                '--fixed-fps', '60', '--script', 'res://tests/world_boundary.gd', '--', '--temporary',
                '--world-slot=check', '--derived-cache=cache', '--check-evidence-dir=report',
                '--lab-exclusive-runtime', '--lab-runtime-watch', '--world-boundary', '--crowd-steps',
                '--spacing-lab', '--spacing-clock-replay', '--separate-lanes', '--tf-owned-step']
        hashes = dict.fromkeys(b.PINS, 'a'*64)
        m = dict(command=args, fixed_inputs=dict(hashes, engine=b.ENGINE), utc='fixture', previous=['a'],
                 mode='owned', scope='world_boundary', required_text=b.MARK)
        for override in [dict(command=args[:-1]), dict(command=args+['--extra']), dict(mode='reference'),
                         dict(previous=[]), dict(fixed_inputs=hashes)]:
            with self.assertRaises(ValueError):
                b.session(dict(m, **override), 'fixture', ['a'], 'owned')

    def test_wrong_workers_and_overlapping_idle_trace(self):
        d = fixture()
        other = fixture()
        other['workers'] -= 1
        with self.assertRaises(ValueError):
            b.compare(d, other)
        d['samples'][96*b.WIDTH+3] = d['samples'][95*b.WIDTH+13]-1
        with self.assertRaises(ValueError):
            b.validate_data(d, 'owned')

    def test_only_adjacent_spans_define_elapsed(self):
        rows = b.validate_data(fixture(), 'owned')
        result = b.summary(rows[:96])
        self.assertEqual(sum(result[k] for k in b.PHASES), result['total'])
        self.assertEqual(result['net_bytes'], -960)
        self.assertEqual(result['positive_bytes'], 0)
        self.assertEqual(result['catch_up'], 25)

    def test_collision_success_does_not_override_an_overlap(self):
        slot = dict(qualified=True, exclusive=True, periodic_sampling=True, samples=3, other_jobs=[], errors=[])
        for override in (dict(qualified=False), dict(other_jobs=[{'pid': 34}]), dict(samples=0),
                         dict(periodic_sampling=False), dict(exclusive=False), dict(errors=['scan'])):
            record = dict(command=[], result=dict(passed=True, runtime_slot=dict(slot, **override)))
            with patch.object(b, 'files', return_value=(None, record)):
                with self.assertRaisesRegex(ValueError, 'Unqualified standalone'):
                    b.collision_log('overlap')

    def test_invalid_series_path(self):
        with self.assertRaises(ValueError):
            b.series('../out', 'pairs')


if __name__ == '__main__':
    unittest.main()
