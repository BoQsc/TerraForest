# SPDX-License-Identifier: 0BSD
"""Use miniature development trees only. No engine, save or external service."""
import contextlib
import io
import json
import os
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

from development_storage import usage
import storage_registry as live


class StorageRegistryTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name).resolve()
        self.now = 1800000000

    def put(self, name, data=b'file', age=10):
        path = self.root / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(data)
        os.utime(path, (self.now - age, self.now - age))
        return path

    def scan(self, **kwargs):
        return live.registry(self.root, now=self.now, **kwargs)

    def contents(self):
        return {p: (p.read_bytes(), p.stat().st_mtime_ns) for p in self.root.rglob('*') if p.is_file()}

    def test_usage_agrees_with_admission_and_preserves_every_byte(self):
        for name in ('reports/retained_artifacts/chunk', 'reports/checks/run.json', 'reports/review/capture',
                     '.build/variant/base.trw.terrain/packet', '.build/native/d.dll', '.build/unowned.tmp',
                     '.godot/imported/x', 'addons/project.gd', 'worlds/human.trw'):
            self.put(name)
        self.put('.build/history/scene.glb', age=live.WEEK + 1)
        before = self.contents()
        report = self.scan(verify=True)
        self.assertTrue(report['complete'], report['errors'])
        self.assertEqual(usage(self.root), {k: v['used'] for k, v in report['budgets'].items()})
        self.assertEqual(sum(usage(self.root).values()), sum(r['logical'] for r in report['groups']))
        self.assertEqual({'protected', 'cache', 'temporary', 'recent', 'review'},
                         {r['state'] for r in report['groups']})
        self.assertEqual([], report['candidates'])
        self.assertEqual(before, self.contents())

    def test_rebuild_on_change_pin_unpin_and_disappearance(self):
        folder = '.build/zig-local-cache/o/' + 'a' * 32
        obj = self.put(folder + '/a.obj', age=live.WEEK)
        self.assertEqual('waiting', self.scan()['candidates'][0]['action'])
        self.now += 1
        self.assertEqual('offline', self.scan()['candidates'][0]['action'])
        pin = self.put('.build/RETAIN_READY', b'')
        self.assertFalse(self.scan()['candidates'])
        self.assertEqual({'pinned'}, {r['state'] for r in self.scan()['groups']})
        pin.unlink()
        self.put(folder + '/a.obj', b'changed')
        self.assertEqual('waiting', self.scan()['candidates'][0]['action'])
        self.put(folder + '/unknown.txt')
        self.assertFalse(self.scan()['candidates'])
        obj.unlink()
        self.assertEqual(4, self.scan()['budgets']['compiler_cache']['used'])

    def test_drill_down_inherits_pins_and_preserves_project_totals(self):
        self.put('reports/checks/.retain', b'')
        self.put('reports/checks/run/test.pending')
        self.put('reports/other/data')
        report = self.scan(under=('reports', 'checks', 'run'))
        self.assertEqual(8, report['budgets']['reports']['used'])
        self.assertEqual([('pinned', 'reports/checks/run/test.pending')],
                         [(r['state'], r['path']) for r in report['groups']])

    def test_quick_relief_is_per_budget_and_excludes_hard_links(self):
        prefix = '.build/zig-local-cache/h/'
        old = self.put(prefix + 'a' * 32 + '.txt', b'123', age=live.WEEK + 1)
        other = self.put(prefix + 'b' * 32 + '.txt', age=live.WEEK + 1)
        os.link(other, self.root / 'another-link')
        self.put('.build/history/still.pending', age=live.WEEK + 1)
        report = self.scan()
        self.assertEqual(3, report['budgets']['compiler_cache']['offline'])
        self.assertEqual(0, report['budgets']['scratch']['offline'])
        self.assertEqual([old.relative_to(self.root).as_posix()], [r['path'] for r in report['candidates']])
        self.assertIn('.build/history/still.pending', [r['path'] for r in report['groups']])

    def test_pin_or_change_during_slow_pass_withholds_candidates(self):
        def changing(root):
            for name in ('one', 'two'):
                path = self.put('reports/' + name + '/log')
                info = path.stat()
                yield live.candidate(root, path, info, 'captures', 'archive first'), {path: info}
            self.put('reports/one/.retain')
            self.put('reports/two/log', b'new contents')
        with patch.object(live, 'evidence_entries', changing):
            report = self.scan(verify=True)
        self.assertTrue(report['complete'])
        self.assertFalse(report['candidates'])
        self.assertEqual(20, report['budgets']['reports']['used'])

    def test_mapped_import_needs_original_source_and_unpinned_ancestors(self):
        self.put('reports/.gdignore', b'')
        source = self.put('reports/test/output.png')
        name = '.godot/imported/output.png-' + 'b' * 32 + '.ctex'
        self.put(name)
        self.put('reports/test/output.png.import',
                 f'source_file="res://reports/test/output.png"\npath="res://{name}"'.encode())
        self.assertFalse(self.scan()['candidates'])
        self.assertEqual([name], [r['path'] for r in self.scan(verify=True)['candidates']])
        pin = self.put('reports/test/.retain')
        self.assertFalse(self.scan(verify=True)['candidates'])
        pin.unlink()
        source.unlink()
        self.assertFalse(self.scan(verify=True)['candidates'])

    def test_only_older_successful_owned_logs_suggest_archival(self):
        for i in range(5):
            folder = self.put(f'reports/checks/{i}/console.log').parent
            command = ['--headless', '--temporary', '--script', 'res://tests/player_survival.gd',
                       '--check-evidence-dir=' + str(folder)]
            self.put(folder / 'run.json', json.dumps(dict(command=command,
                     result=dict(exit_code=0, passed=i != 0))).encode())
        self.put('reports/checks/2/RETAIN_READY')
        before = self.contents()
        report = self.scan(verify=True)
        self.assertTrue(report['complete'], report['errors'])
        self.assertEqual([('archive first', 'reports/checks/1/console.log')],
                         [(r['action'], r['path']) for r in report['candidates']])
        self.assertEqual(before, self.contents())
        self.put('reports/checks/1/run.json', b'{')
        incomplete = self.scan(verify=True)
        self.assertFalse(incomplete['complete'])
        self.assertFalse(incomplete['candidates'])

    def test_linked_inputs_are_excluded_and_never_sent_to_selectors(self):
        def skipped(root, errors, links):
            links.append('.build/fixture/addons')
            return iter(())
        with patch.object(live, 'files', side_effect=skipped):
            self.assertTrue(self.scan()['complete'])
        def unsafe(root, errors, links):
            links.append('reports/checks/link')
            return iter(())
        with patch.object(live, 'files', side_effect=unsafe), patch.object(live, 'evidence_entries') as select:
            self.assertFalse(self.scan(verify=True)['complete'])
            select.assert_not_called()

    def test_watch_does_not_repeat_a_stale_result_on_failure(self):
        self.put('reports/checks/log')
        first = self.scan()
        with patch.object(live, 'cache_entries', side_effect=OSError('busy')):
            second = self.scan()
        output = io.StringIO()
        with patch('sys.argv', ['registry', '--watch', '1', '--json']), \
                patch.object(live, 'registry', side_effect=[first, second]), \
                patch.object(live.time, 'sleep', side_effect=[None, KeyboardInterrupt]), \
                contextlib.redirect_stdout(output):
            self.assertEqual(130, live.main())
        rows = [json.loads(line) for line in output.getvalue().splitlines()]
        self.assertEqual([True, False], [row['complete'] for row in rows])
        self.assertEqual(['busy'], rows[-1]['errors'])


if __name__ == '__main__':
    unittest.main()
