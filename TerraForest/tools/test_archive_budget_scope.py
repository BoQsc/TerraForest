# SPDX-License-Identifier: 0BSD
"""Shared archive admission counts all category bytes without losing evidence."""
from pathlib import Path
import tempfile
import unittest
import zlib

from retained_artifacts import Store,archive,tree_bytes


class ArchiveBudgetScopeTests(unittest.TestCase):
    def test_nested_recovery_store_shares_the_category_budget(self):
        with tempfile.TemporaryDirectory() as temporary:
            root=Path(temporary)/'retained_artifacts';root.mkdir()
            (root/'other-evidence.bin').write_bytes(b'x'*100)
            store=Store(root/'recovery/chunks',budget=105)
            self.assertEqual(store.budget_root,root)
            with self.assertRaises(OSError):store.put(b'new evidence')
            self.assertEqual(tree_bytes(root),100)

    def test_archive_refreshes_a_store_created_before_another_writer(self):
        with tempfile.TemporaryDirectory() as temporary:
            base=Path(temporary);root=base/'retained_artifacts';root.mkdir()
            first_data=b'first writer data';second_data=b'second writer data'
            budget=len(zlib.compress(first_data,6))+len(zlib.compress(second_data,6))-1
            stale=Store(root/'chunks',budget=budget)
            writer=Store(root/'chunks',budget=budget);key=writer.put(first_data)
            source=base/'source';source.mkdir();(source/'evidence.bin').write_bytes(second_data)
            with self.assertRaises(OSError):archive(source,['evidence.bin'],base/'manifest.json',stale,{'scope':'test'})
            self.assertEqual(writer.get(key),first_data)
            self.assertFalse((base/'manifest.json').exists())
            self.assertLessEqual(tree_bytes(root),budget)

    def test_shared_sibling_bytes_block_new_chunks(self):
        with tempfile.TemporaryDirectory() as temporary:
            root=Path(temporary)/'reports/retained_artifacts';root.mkdir(parents=True)
            sibling=root/'recovery.bin';sibling.write_bytes(b'x'*100)
            store=Store(root/'chunks',budget=105)
            with self.assertRaises(OSError):store.put(b'new evidence')
            self.assertEqual(sibling.read_bytes(),b'x'*100)
            self.assertEqual(tree_bytes(root),100)

    def test_existing_chunk_remains_reusable_when_category_is_full(self):
        with tempfile.TemporaryDirectory() as temporary:
            root=Path(temporary)/'retained_artifacts';root.mkdir()
            store=Store(root/'chunks',budget=100)
            key=store.put(b'original evidence')
            (root/'recovery.bin').write_bytes(b'x'*100)
            store=Store(root/'chunks',budget=100)
            self.assertEqual(store.put(b'original evidence'),key)
            self.assertEqual(store.get(key),b'original evidence')
            with self.assertRaises(OSError):store.put(b'different evidence')

    def test_shared_manifest_cannot_push_category_over_budget(self):
        with tempfile.TemporaryDirectory() as temporary:
            base=Path(temporary);source=base/'source';source.mkdir()
            (source/'evidence.bin').write_bytes(b'original evidence')
            root=base/'retained_artifacts';root.mkdir()
            store=Store(root/'chunks',budget=100)
            manifest=root/'manifest.json'
            with self.assertRaises(OSError):archive(source,['evidence.bin'],manifest,store,{'scope':'test'})
            self.assertFalse(manifest.exists())
            self.assertLessEqual(tree_bytes(root),100)
            self.assertEqual((source/'evidence.bin').read_bytes(),b'original evidence')

    def test_published_shared_manifest_is_charged(self):
        with tempfile.TemporaryDirectory() as temporary:
            base=Path(temporary);source=base/'source';source.mkdir()
            (source/'evidence.bin').write_bytes(b'original evidence')
            root=base/'retained_artifacts';root.mkdir()
            store=Store(root/'chunks',budget=4096)
            archive(source,['evidence.bin'],root/'manifest.json',store,{'scope':'test'})
            self.assertEqual(store.bytes,tree_bytes(root))

    def test_private_store_keeps_its_existing_chunk_quota(self):
        with tempfile.TemporaryDirectory() as temporary:
            root=Path(temporary);(root/'unrelated.bin').write_bytes(b'x'*1000)
            store=Store(root/'private_chunks',budget=100)
            key=store.put(b'private evidence')
            self.assertEqual(store.bytes,tree_bytes(root/'private_chunks'))
            self.assertEqual(store.get(key),b'private evidence')


if __name__=='__main__':unittest.main()
