# SPDX-License-Identifier: 0BSD
import os
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

from development_storage import LIMITS, admit, usage
from storage_scan_session import current_session, scan_session


@unittest.skipUnless(os.name == 'nt', 'Windows change notifications')
class SessionTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        self.base = self.root / 'reports/family'
        self.base.mkdir(parents=True)
        for i in range(256):
            (self.base / str(i)).touch()
        self.target = self.base / 'nested/file'
        self.target.parent.mkdir()
        self.target.write_bytes(b'old')

    def check(self):
        fresh = usage(self.root)
        with patch('development_storage.require_free_space'):
            actual = admit(self.root, 0, world_bytes=0)['bytes']
        self.assertEqual(fresh, actual)
        return actual

    def test_exact_after_writes_moves_deletions_and_new_roots(self):
        with scan_session() as session:
            self.check()
            self.check()
            self.assertEqual(session.hits, 1)
            self.target.write_bytes(b'longer')
            with patch('development_storage.require_free_space'), self.assertRaises(OSError):
                admit(self.root, 0, world_bytes=0, limits=dict(LIMITS, reports=4))
            self.check()
            self.target.write_bytes(b'x')
            self.check()
            replacement = self.target.parent / 'next'
            replacement.write_bytes(b'published')
            replacement.replace(self.target)
            self.check()
            self.target.unlink()
            self.check()
            archived = self.base.with_name('retained_artifacts')
            self.base.rename(archived)
            self.base.mkdir()
            (self.base / 'fresh').write_bytes(b'live')
            (archived / 'new').write_bytes(b'compressed')
            self.assertEqual(self.check()['archive'], 10)
            (self.root / '.godot').mkdir()
            (self.root / '.godot/cache').write_bytes(b'cache')
            self.check()
        self.assertFalse(session.cached)
        self.assertIsNone(current_session())

    def test_reconciliation_failure_fallback_and_exception_cleanup(self):
        with self.assertRaisesRegex(ValueError, 'end'), scan_session() as session:
            with patch.object(session.notifications, 'watch', return_value=None):
                self.check()
                self.assertFalse(session.cached)
            with scan_session() as nested:
                self.assertIs(session, nested)
                self.check()
                self.assertTrue(session.cached)
            with patch.object(session.notifications, 'clean', return_value=False):
                self.check()
                self.assertFalse(session.cached)
            self.check()
            session.calls = 12
            hits = session.hits
            self.check()
            self.assertEqual(session.hits, hits)
            raise ValueError('end')
        self.assertIsNone(current_session())
        self.assertFalse(session.cached)
