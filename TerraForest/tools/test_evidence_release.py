# SPDX-License-Identifier: 0BSD
import concurrent.futures
import io
import json
import os
from pathlib import Path
import subprocess
import tempfile
import time
import unittest
from unittest.mock import patch

import evidence_caches as caches
import evidence_release as e
import restore_evidence as offline
from retained_artifacts import Store, archive


class MemoryGitHub:
    check_asset = staticmethod(e.GitHub.check_asset)

    def __init__(self):
        self.release = None
        self.objects = {}

    def request(self, path, data=None, method=None):
        if method == 'PATCH' and path == '/releases/1':
            self.release.update(data)
            return self.release
        if path == '/releases':
            self.release = dict(data, id=1, html_url='draft', assets=[])
        elif path.startswith('/releases?'):
            return [self.release] if self.release else []
        elif path != '/releases/1':
            raise ValueError(path)
        return self.release

    def upload(self, release, stream, name, expected):
        data = stream.getvalue()
        aid = len(self.objects) + 10
        self.objects[aid] = data
        asset = dict(id=aid, name=name, state='uploaded', size=len(data), digest='sha256:' + e.sha(data))
        release['assets'].append(asset)
        return asset

    def download(self, aid):
        return io.BytesIO(self.objects[aid])


class ArchiveTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name).resolve()
        self.source = self.root / 'reports/checks/run'
        self.source.mkdir(parents=True)
        self.folder = self.root/'history'
        self.folder.mkdir()
        self.plan = self.folder/'snapshot.json.gz'
        self.store = Store(self.root / e.CHUNKS)
        self.api = MemoryGitHub()
        fake = patch.object(e, 'GitHub', return_value=self.api)
        fake.start()
        self.addCleanup(fake.stop)
        self.data = b'trial' * 480000
        (self.source/'trace.log').write_bytes(self.data)
        (self.source/'empty').touch()
        (self.source/'player_profiles').mkdir()
        (self.source/'player_profiles/example.key').write_bytes(b'local profile')
        self.manifest = self.source/'test.archive.json'
        self.record = archive(self.source, ['trace.log','empty','player_profiles'], self.manifest,
                              self.store, {'kind':'test'})
        self.cutoff = time.time_ns()+10**9
        self.snapshot = e.scan(self.root, self.cutoff)
        e.persist(self.plan, self.snapshot)

    def test_roundtrip_resume_without_sources_and_private_filter(self):
        private_key = e.sha(b'local profile')
        self.assertNotIn(private_key, str(self.snapshot))
        e.audit_snapshot(self.root, self.plan)
        s = e.upload(self.root, self.plan)
        self.assertEqual(len(s['assets']), 2)
        again = e.upload(self.root, self.plan)
        self.assertEqual(s, again)
        self.assertEqual(len(self.api.objects), 3)
        (self.source/'trace.log').unlink()
        for row in self.snapshot['chunks']:
            self.assertGreater(e.remove_one(self.root, row), 0)
        proof = e.restore_check(self.root, self.plan)
        files = Path(proof['restored'])/'files'
        self.assertEqual((files/'trace.log').read_bytes(), self.data)
        self.assertEqual((files/'empty').stat().st_size, 0)
        self.assertFalse((files/'player_profiles').exists())
        self.assertEqual(self.store.get(private_key), b'local profile')
        self.assertEqual(e.release_ready(self.root, self.plan)['id'], 1)
        self.api.release['draft'] = False
        with self.assertRaises(ValueError):
            e.release_ready(self.root, self.plan)

    def test_corrupt_content_is_retained_and_restore_proof_required(self):
        e.audit_snapshot(self.root, self.plan)
        state = e.upload(self.root, self.plan)
        with self.assertRaises(FileNotFoundError):
            e.release_ready(self.root, self.plan)
        self.api.objects[state['assets'][0]['id']] = b'wrong'
        with self.assertRaises(ValueError):
            e.restore_check(self.root, self.plan)
        self.assertFalse((self.folder/'restore-1.json').exists())
        self.assertTrue(all((self.root/e.member(r[0],'chunks')).exists() for r in self.snapshot['chunks']))

    def test_independent_offline_restore(self):
        state = e.upload(self.root, self.plan)
        name = self.snapshot['manifests'][0][0]
        for a in self.api.release['assets']:
            (self.folder/a['name']).write_bytes(self.api.objects[a['id']])
        with self.assertRaises(ValueError):
            offline.Volumes(self.folder, '0'*64)
        with self.assertRaises(ValueError):
            offline.check_name('../escape')
        v = offline.Volumes(self.folder, state['index']['sha256'])
        self.addCleanup(v.close)
        self.assertEqual(len(offline.recover(v, name)['volumes']), 2)
        target = self.folder/'unpacked'
        report = offline.recover(v, name, target)
        self.assertEqual(report['omitted_private_files'], 1)
        self.assertEqual((target/'files/trace.log').read_bytes(), self.data)
        with self.assertRaises(FileExistsError):
            offline.recover(v, name, target)

    def test_complete_retirement_and_lazy_recall(self):
        e.audit_snapshot(self.root, self.plan)
        state = e.upload(self.root, self.plan)
        reader = self.root/'tools/restore_evidence.py'
        reader.parent.mkdir()
        reader.write_bytes(Path(offline.__file__).read_bytes())
        attached = e.publish_reader(self.root, self.plan)
        self.assertIn(attached['sha256'], self.api.release['body'])
        self.assertTrue(self.api.release['draft'])
        e.restore_check(self.root, self.plan)
        import contextlib
        with patch('runtime_slot.RuntimeSlot', return_value=contextlib.nullcontext()), \
                patch('maintain_performance_artifacts.owned_lease',return_value=contextlib.nullcontext()), \
                patch('maintain_performance_artifacts.no_game_processes'), \
                patch.object(e, 'HISTORY', self.folder), patch.object(e, 'ROOT', self.root):
            result = e.retire_snapshot(self.root, self.plan)
            self.assertEqual(result['offline_files'], 3)
            self.assertEqual(e.retire_snapshot(self.root, self.plan), result)
            key = self.snapshot['chunks'][0][0]
            self.assertEqual(e.sha(e.recalled_chunk(self.store, key)), key)
            self.assertFalse((self.root/e.member(key,'chunks')).exists())
            self.assertEqual(state['id'], result['id'])

    def test_pins_age_and_changes(self):
        (self.source/'.retain').touch()
        current = e.scan(self.root, self.cutoff)
        self.assertFalse(e.current_candidates(self.snapshot, current))
        (self.source/'.retain').unlink()
        self.assertFalse(e.scan(self.root, 0)['chunks'])
        r = self.snapshot['chunks'][0]
        path = self.root / e.member(r[0], 'chunks')
        path.write_bytes(b'changed')
        self.assertEqual(e.remove_one(self.root, r), 0)
        self.assertTrue(path.exists())
        with self.assertRaises(ValueError):
            e.member('../escape.json', 'manifests')

    def test_credential_and_non_project_source(self):
        name = 'test-secret.txt'
        (self.source/name).write_bytes(b'ghp_' + b'x'*40)
        secret = archive(self.source, [name], self.source/'secret.archive.json', self.store, {'kind':'test'})
        key = secret['files'][0]['chunks'][0]
        size, stamp = e.inventory(self.root)[0][key]
        with self.assertRaises(ValueError):
            e.load_entry(self.root, 'chunks',[key,size,stamp])
        self.record['source_root'] = str(self.root.parent/'worlds')
        self.manifest.write_text(json.dumps(self.record))
        self.assertEqual(e.scan(self.root,self.cutoff)['counts']['excluded'],1)

    def test_stale_zig_object_scope(self):
        d = self.root/'.build/zig-local-cache/o'/('a'*32)
        d.mkdir(parents=True)
        f = d/'unit.obj'
        f.write_bytes(b'machine code')
        os.utime(f,(100,100))
        (d/'keep.me').touch()
        self.assertFalse(caches.zig(self.root, 200, True)['zig_removed'])
        (d/'keep.me').unlink()
        self.assertFalse(caches.zig(self.root, 99, True)['zig_removed'])
        self.assertEqual(caches.zig(self.root, 200, True)['zig_removed'], 1)
        self.assertFalse(f.exists())

    def test_empty_geometry_ignores_unknown_files_and_links(self):
        d = self.root/'local_cache'
        parent = d/('a'*64)/'geometry_v1'
        old = parent/('b'*64)
        old.mkdir(parents=True)
        other = parent/('c'*64)
        other.mkdir()
        (other/'user.bin').write_bytes(b'preserve')
        unknown = parent/'unowned'
        unknown.mkdir()
        with concurrent.futures.ThreadPoolExecutor(2) as pool:
            result = caches.terrain_folder(d, self.root, time.time()+1, pool, True)
        self.assertEqual(result['empty_removed'], 1)
        self.assertTrue((other/'user.bin').is_file())
        self.assertTrue(unknown.is_dir())
        self.assertFalse(old.exists())

    @unittest.skipUnless(os.name == 'nt', 'Windows junction regression')
    def test_junction_to_unrelated_folder_is_never_followed(self):
        outside = self.root/'outside'
        outside.mkdir()
        obj = outside/'keep.obj'
        obj.write_bytes(b'protected')
        parent = self.root/'.build/zig-local-cache/o'
        parent.mkdir(parents=True)
        link = parent/('a'*32)
        subprocess.run(['cmd','/c','mklink','/J',str(link),str(outside)],
                       capture_output=True, check=True, creationflags=subprocess.CREATE_NO_WINDOW)
        try:
            self.assertFalse(caches.zig(self.root, time.time()+1, True)['zig_removed'])
            self.assertEqual(obj.read_bytes(), b'protected')
            self.assertTrue(link.is_junction())
        finally:
            link.rmdir()


if __name__ == '__main__':
    unittest.main()
