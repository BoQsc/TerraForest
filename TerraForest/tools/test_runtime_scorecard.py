# SPDX-License-Identifier: 0BSD
import hashlib
import unittest
from unittest.mock import Mock, patch

import runtime_scorecard as score


def sample(route='saved', detailed=False):
    args = ['--script', 'res://tests/walking_performance.gd', '--',
            '--temporary', '--isolated-render', '--gameplay-source-slot=Wild_Forest',
            '--lab-start='+route, '--lab-seconds=30', '--lab-pacing=uncapped', '--lab-sprint-jump',
            '--world-slot=test', '--derived-cache=cache', '--check-evidence-dir=test', '--lab-run-id=id']
    if route == 'flats':
        args.append('--lab-building-front')
    if detailed:
        args += ['--lab-actor-body-profile', '--lab-tick-detail=bodies', '--lab-diagnostic']
    result = dict(passed=True, diagnostics=[], exit_code=0, timed_out=False, cancelled=False,
                  private_desktop=True, isolated_render=True, resources=dict(exceeded=False),
                  runtime_slot=dict(qualified=True, exclusive=True))
    receipt = dict(result=result, command=args, source_unchanged=True, source_changed_paths=[],
                   runtime_isolation_required=True)
    display = dict(fair_graphical_sample=True, isolated_desktop=True, renderer='forward_plus',
                   window_size=[1920, 1080], adapter='GPU', debug_build=True, refresh_hz=60)
    meta = dict(slot='Wild_Forest', route_start=route, building_front=route == 'flats',
                requested_seconds=30, sprint_jump=True, pacing='uncapped', diagnostic=detailed,
                presentation=display, occlusion_policy=dict(requested=False, first_mismatch_frame=-1),
                terrain_occlusion=dict(uploads=0, nodes=0, bytes=0), block_occlusion={},
                occlusion_publication_control=False, start=route, save_sha256='save')
    if detailed:
        meta['tick_trace'] = {}
    return receipt, meta


class ScorecardTests(unittest.TestCase):
    def test_require_the_named_route_and_instrumentation(self):
        for route in score.ROUTES:
            for detailed in (False, True):
                receipt, meta = sample(route, detailed)
                score.validate(receipt, meta, route, detailed)
                with self.assertRaises(ValueError):
                    score.validate(receipt, meta, route, not detailed)
                with self.assertRaises(ValueError):
                    score.validate(receipt, meta, 'saved' if route == 'flats' else 'flats', detailed)

    def test_reject_undeclared_changes_to_work(self):
        for arg in ('--lab-diagnostic', '--lab-sprint-jump', '--world-slot=other', '--lab-view-plan=4'):
            receipt, meta = sample()
            receipt['command'].append(arg)
            with self.assertRaises(ValueError):
                score.validate(receipt, meta, 'saved', False)
        for key, value in (('diagnostic', True), ('tick_trace', {}), ('pacing', 'cap61'),
                           ('building_front', True), ('occlusion_publication_control', True)):
            receipt, meta = sample()
            meta[key] = value
            with self.assertRaises(ValueError):
                score.validate(receipt, meta, 'saved', False)

    def test_reject_failed_or_shared_runs(self):
        for key, value in (('private_desktop', False), ('passed', False), ('timed_out', True),
                           ('runtime_slot', dict(qualified=False, exclusive=True)),
                           ('resources', dict(exceeded=True))):
            receipt, meta = sample()
            receipt['result'][key] = value
            with self.assertRaises(ValueError):
                score.validate(receipt, meta, 'saved', False)
        receipt, meta = sample()
        receipt['source_changed_paths'] = ['script.gd']
        with self.assertRaises(ValueError):
            score.validate(receipt, meta, 'saved', False)

    @patch.object(score, 'owned_bytes', return_value=b'{"tests/walking_performance.gd":"test"}')
    @patch.object(score, 'read_run')
    def test_reject_stale_source_or_test_identity(self, read, source):
        receipt, meta = sample()
        read.return_value = (meta, [])
        folder = Mock()
        folder.__truediv__ = Mock(return_value=Mock())
        receipt.update(test_sha256='other', source_identity_sha256='old')
        for digest in ('old', hashlib.sha256(source.return_value).hexdigest()):
            receipt['source_identity_sha256'] = digest
            folder.__truediv__.return_value.read_bytes.return_value = score.json.dumps(receipt).encode()
            with self.assertRaisesRegex(ValueError, 'inventory'):
                score.inspect(folder, 'saved', False)

    @patch.object(score, 'inspect')
    def test_never_mix_builds_saves_or_conditions(self, inspect):
        identity = ('source', 'test', 'save', 'engine', 'GPU', True, 60)
        saved = (identity, 'one', {'Frames': 500})
        for i in range(len(identity)):
            other = identity[:i] + ('different',) + identity[i+1:]
            inspect.side_effect = [saved, (other, 'two', {'Frames': 600})]
            with self.assertRaisesRegex(ValueError, 'share'):
                score.table('frames', ['first', 'second'])
        inspect.side_effect = [saved, (identity, 'two', {'Frames': 600})]
        text, key = score.table('frames', ['first', 'second'])
        self.assertIn('| Frames | 500 | 600 |', text)
        self.assertEqual(key, ('save', 'engine', ('one', 'two')))

    @patch.object(score, 'table')
    def test_no_cross_cohort_substitution(self, table):
        table.side_effect = [('frames', ('save', 'engine', ('a', 'b'))),
                             ('steps', ('save', 'engine', ('a', 'c')))]
        with self.assertRaisesRegex(ValueError, 'starts'):
            score.snapshot()


if __name__ == '__main__':
    unittest.main()
