# SPDX-License-Identifier: 0BSD
"""Offline accounting tests. No game, active world or route required."""
from copy import deepcopy
import unittest
from unittest.mock import patch

import analyze_world_publication as p
from test_analyze_world_boundary import fixture


def sample(mode='owned', original=False):
    deep, owned = mode.startswith('deep-'), mode.endswith('owned')
    d = fixture(owned, deep)
    entry = dict(changes=266, commands=10, work=[814, 828, 167, 167, 77, 382],
                 setup=[100, 200, 0, 1000, 135, 98], digest='1'*64, audit='', inspected=980)
    if not original:
        entry.update(drivers=[135, 1] if owned else [0, 135], recovery=[135, 1])
    if deep:
        entry.update(inspected=9408, audit='2'*64, bursts=[v for event in p.EVENTS.values() for v in event])
    d['publication'] = entry
    return d


class Publication(unittest.TestCase):
    def test_builds_and_retirement(self):
        self.assertEqual(p.WORK, [814, 828, 167, 167, 77, 382])
        self.assertEqual(p.EVENTS[11][2:], (51, 0, 4, 189))
        self.assertEqual(p.EVENTS[44][2:], (33, 65, 17, 51))
        a = sample('reference', True)
        p.model_work(a, 'pressure', True)
        for mode in ('owned', 'reference', 'deep-owned', 'deep-reference'):
            d = sample(mode)
            p.model_work(d, 'pressure', False)
            p.compare(a, d)
        with self.assertRaises(ValueError):
            p.model_work(d, 'small', False)

    def test_late_publication_with_equal_totals(self):
        for i in range(6):
            d = sample('deep-owned')
            row = d['publication']['bursts']
            row[24+i] -= 1
            row[30+i] += 1
            with self.assertRaises(ValueError):
                p.model_work(d, 'pressure', False)

    def test_missing_work_or_wrong_driver(self):
        for key, value in [('setup', [0, 1, 0, 1, 135, 98]), ('commands', 9), ('drivers', [135, 2]),
                           ('recovery', [0, 135]), ('inspected', 980), ('changes', 265),
                           ('work', [814, 828, 167, 166, 77, 382]), ('audit', '')]:
            d = sample('deep-owned')
            d['publication'][key] = value
            with self.assertRaises(ValueError, msg=key):
                p.model_work(d, 'pressure', False)
        with self.assertRaises(ValueError):
            p.model_work(sample('reference'), 'pressure', True)
        with self.assertRaises(ValueError):
            p.model_work(sample('reference', True), 'pressure', False)

    def test_equal_counts_cannot_replace_state(self):
        for name in ('digest', 'audit'):
            a = sample('deep-reference')
            d = sample('deep-owned')
            d['publication'][name] = '3'*64
            with self.assertRaises(ValueError):
                p.compare(a, d)

    def test_charged_late_sample(self):
        d = sample()
        rows = p.b.validate_data(d, 'owned')
        end = list(rows[95])
        end[13] = end[3] + 30_000
        result = p.costs(rows[:95]+[end])
        self.assertEqual(result['late'], [])
        end[13] += 1
        result = p.costs(rows[:95]+[end])
        late, = result['late']
        self.assertEqual((late['tick'], late['total'], late['measured_after']), (96, 30_001, 29_201))
        self.assertEqual(late['total'], sum(late[k] for k in ('host', 'models', 'other_to_signal', 'measured_after')))
        self.assertEqual(result['through_signal_deadline']['over'], 0)
        self.assertEqual((result['events'], result['unchanged'], result['draw_peak']), (1000, 8600, 200))
        self.assertEqual(result['models'], result['events']+result['unchanged'])

    def test_completion_and_overlapping_worker_time(self):
        d = sample()
        rows = p.b.validate_data(d, 'owned')
        end = list(rows[95])
        for i in range(11, 14):
            end[i] += 30_000
        result = p.costs(rows[:95]+[end])
        self.assertEqual(result['deferred_to_signal']['peak'], 30_100)
        self.assertEqual(result['other_to_signal']['over'], 1)
        self.assertEqual(result['through_signal_deadline']['over'], 1)
        self.assertEqual(result['late'][0]['total'], 31_000)
        self.assertEqual(result['late'][0]['other_to_signal'], 30_600)
        self.assertEqual(result['total'], 126_000)
        self.assertEqual(result['late'][0]['phases']['through_signal'], 30_100)
        self.assertEqual(sum(result['late'][0]['phases'].values()), 31_000)

    def test_change_between_host_and_models(self):
        rows = p.b.validate_data(sample(), 'owned')
        end = list(rows[95])
        for i in range(7, 14):
            end[i] += 30_000
        result = p.costs(rows[:95]+[end])
        self.assertEqual(result['late'][0]['phases']['to_models'], 30_100)
        self.assertEqual(result['other_to_signal']['over'], 1)
        self.assertEqual(result['deferred_to_signal']['over'], 0)
        self.assertEqual(result['late'][0]['models'], 100)

    def test_receipt_rejects_wrong_load_build_and_flags(self):
        args = ['godot', '--path', 'project', '--log-file', 'out', '--headless', '--max-fps', '60',
                '--fixed-fps', '60', '--script', 'res://tests/world_publication.gd', '--', '--temporary',
                '--world-slot=check', '--derived-cache=cache', '--check-evidence-dir=report',
                '--lab-exclusive-runtime', '--lab-runtime-watch', '--world-boundary', '--crowd-steps',
                '--spacing-lab', '--spacing-clock-replay', '--separate-lanes', '--publication-check',
                '--publication-load', '--tf-owned-step', '--tf-world-turn']
        hashes = dict.fromkeys(p.TRIAL, 'a'*64)
        hashes.update(engine=p.b.ENGINE, selected='b'*64)
        m = dict(command=args, fixed_inputs=hashes, utc='fixture', previous=['a'],
                 mode='pressure:owned', scope='world_publication', required_text=p.b.MARK)
        with patch.object(p, 'validate_process', return_value='pin'):
            self.assertEqual(p.session(m, 'fixture', ['a'], 'pressure', 'owned', False), 'pin')
            for override in [dict(command=args[:-1]), dict(command=args+['--extra']), dict(mode='small:owned'),
                             dict(previous=[]), dict(fixed_inputs=dict(hashes, selected='a'*64)),
                             dict(fixed_inputs=dict(hashes, engine='c'*64))]:
                with self.assertRaises(ValueError):
                    p.session(dict(m, **override), 'fixture', ['a'], 'pressure', 'owned', False)

    def test_only_matching_builds_across_audit_and_pairs(self):
        def run(mode, original=False):
            data = sample(mode, original)
            rows = p.b.validate_data(data, mode)
            return dict(mode=mode, pin='x', sources=dict.fromkeys(p.BASE if original else p.TRIAL, 'a'*64),
                        data=data, scene=p.costs(rows[:96]), empty=p.costs(rows[96:]),
                        setup=data['publication']['setup'], peak_private=90, peak_rss=100)
        controls = [run('reference', True) for _ in range(2)]
        pairs = [run(mode) for mode in p.b.SERIES['pairs']]
        deep = [run(mode) for mode in p.b.SERIES['deep']]
        result = p.reconcile(controls, pairs, deep)
        self.assertEqual(result['scene']['owned']['intervals'], 480)
        self.assertEqual(p.paired_costs(pairs, 'owned')['steps'], 480)
        self.assertEqual(p.paired_costs(pairs, 'reference')['late'], 0)
        changed = deepcopy(pairs)
        rows = p.b.validate_data(sample(), 'owned')[:96]
        end = list(rows[-1])
        end[13] += 30_000
        changed[3]['scene'] = p.costs(rows[:-1]+[end])
        end[11] += 30_000
        end[12] += 30_000
        changed[4]['scene'] = p.costs(rows[:-1]+[end])
        charged = p.paired_costs(changed, 'owned')
        self.assertEqual(charged['late'], 2)
        self.assertEqual(charged['crossed_during_measurement'], 1)
        self.assertEqual(charged['late_at_signal'], 1)
        self.assertEqual(charged['outside_host_and_models_at_signal'], 1)
        self.assertEqual(charged['deferred_to_signal_alone'], 1)
        self.assertEqual(p.paired_costs(changed, 'reference')['late'], 0)
        self.assertEqual(result['scene']['models']['clears'], 0)
        self.assertEqual(result['scene']['events']['savings'], [0]*5)
        for group, key, value in [(controls, 'sources', dict.fromkeys(p.BASE, 'b'*64)),
                                  (deep, 'pin', 'another')]:
            copy = deepcopy(group)
            copy[0][key] = value
            with self.assertRaises(ValueError):
                p.reconcile(copy if group is controls else controls, pairs, copy if group is deep else deep)


if __name__ == '__main__':
    unittest.main()
