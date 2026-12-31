# SPDX-License-Identifier: 0BSD
from pathlib import Path
import tempfile
import os
import json
import unittest
from unittest.mock import patch
from development_storage import admit, usage, LIMITS, register_worlds, owned_world_bytes


class DevelopmentStorageTests(unittest.TestCase):
    def test_projected_free_space_warns_without_blocking_or_polluting_stdout(self):
        gib = 2**30
        limits = dict.fromkeys(LIMITS, 20 * gib)
        # A concurrent real checkout reservation changes the projected free space.
        tree = tempfile.TemporaryDirectory()
        self.addCleanup(tree.cleanup)
        planned = dict(root=Path(tree.name), report_bytes=1, scratch_bytes=2, world_bytes=gib-3, limits=limits)
        with patch('resource_limits.shutil.disk_usage') as disk, patch('development_storage.usage',
                return_value=dict.fromkeys(LIMITS, 0)), patch('sys.stderr') as err, patch('sys.stdout') as out:
            disk.return_value.free = 11 * gib
            self.assertEqual('within_budget', admit(**planned)['free_space']['status'])
            err.write.assert_not_called()
            disk.return_value.free -= 1
            report = admit(**planned)['free_space']
            self.assertEqual(dict(available_bytes=11*gib-1, planned_bytes=gib, projected_free_bytes=10*gib-1,
                                  minimum_free_bytes=2*gib, warning_bytes=10*gib, status='warning'), report)
            self.assertIn('storage warning', err.write.call_args_list[0].args[0])
            out.write.assert_not_called()
            disk.return_value.free = 3 * gib
            self.assertEqual('warning', admit(**planned)['free_space']['status'])
            disk.return_value.free -= 1
            with self.assertRaisesRegex(OSError, 'Low storage'):
                admit(**planned)

    @unittest.skipUnless(os.name=='nt','Windows cached enumeration metadata')
    def test_atomic_capture_publication_during_scan_is_accounted_without_restat_race(self):
        from contextlib import contextmanager
        import development_storage
        with tempfile.TemporaryDirectory() as temporary:
            root=Path(temporary);reports=root/'reports';reports.mkdir()
            pending=reports/'capture.pending';final=reports/'capture.bin';pending.write_bytes(b'evidence'*16)
            original=os.scandir
            @contextmanager
            def publishing(directory):
                with original(directory) as entries:
                    def moved():
                        for entry in entries:
                            if entry.path==str(pending):pending.replace(final)
                            yield entry
                    yield moved()
            with patch.object(development_storage.os,'scandir',side_effect=publishing):
                total=usage(root)
            self.assertTrue(final.exists())
            self.assertGreaterEqual(total['reports'],final.stat().st_size)

    def test_launch_input_recheck_can_refuse_before_process_exists(self):
        from run_godot_check import execute
        with tempfile.TemporaryDirectory() as temporary:
            (Path(temporary)/'reports').mkdir()
            with patch('run_godot_check.ROOT',Path(temporary)), patch('run_godot_check.require_free_space'), patch('run_godot_check.admit',return_value={}), patch('run_godot_check.godot_process.start') as launch:
                def changed():raise OSError('Loading inputs changed during preflight')
                result=execute(['fake-godot.exe'],Path(temporary),3,'DONE',pre_launch=changed)
            launch.assert_not_called()
            self.assertFalse(result['passed'])
            self.assertIn('Loading inputs changed',result['launch_error'])

    def test_separate_budgets_and_planned_growth(self):
        with tempfile.TemporaryDirectory() as temporary:
            root=Path(temporary)
            for name,size in [('reports/capture/trace',10),('reports/retained_artifacts/chunks/hash',20),
                              ('.build/native/current',30),('.build/old/pack',40),('.godot/cache',50),
                              ('dist/TerraForest.pck',100),('assets/source',100)]:
                path=root/name;path.parent.mkdir(parents=True,exist_ok=True);path.write_bytes(b'x'*size)
            self.assertEqual(usage(root),dict(reports=10,archive=20,compiler_cache=30,scratch=40,import_cache=50,owned_worlds=0))
            limits=dict(LIMITS,reports=12,scratch=42)
            with patch('development_storage.require_free_space'):
                admit(root,report_bytes=2,scratch_bytes=2,limits=limits)
                before=set(root.rglob('*'))
                with self.assertRaisesRegex(OSError,'Development output budget'):
                    admit(root,report_bytes=3,scratch_bytes=0,limits=limits)
                self.assertEqual(set(root.rglob('*')),before)

    def test_archive_pressure_blocks_capture_without_deleting_evidence(self):
        with tempfile.TemporaryDirectory() as temporary:
            root=Path(temporary);path=root/'reports/retained_artifacts/chunks/hash';path.parent.mkdir(parents=True);path.write_bytes(b'evidence')
            with patch('development_storage.require_free_space'),self.assertRaises(OSError):
                admit(root,report_bytes=0,limits=dict(LIMITS,archive=1))
            self.assertEqual(path.read_bytes(),b'evidence')

    def test_shared_runner_never_launches_when_admission_fails(self):
        from run_godot_check import execute
        with tempfile.TemporaryDirectory() as temporary:
            (Path(temporary)/'reports').mkdir()
            with patch('run_godot_check.ROOT',Path(temporary)), patch('run_godot_check.require_free_space'), patch('run_godot_check.admit',side_effect=OSError('Development output budget reached')), patch('run_godot_check.godot_process.start') as launch:
                result=execute(['fake-godot.exe'],Path(temporary),3,'DONE')
            launch.assert_not_called()
            self.assertFalse(result['passed'])
            self.assertIn('Development output budget',result['launch_error'])

    def test_world_scan_matches_exact_slot_boundaries_and_recursive_sidecars(self):
        with tempfile.TemporaryDirectory() as temporary:
            root=Path(temporary);registry=root/'reports/artifact_retention/owned_worlds.json'
            registry.parent.mkdir(parents=True)
            slot='Quests_1703_12345678';other='Island_1703_12345678'
            registry.write_text(json.dumps({slot:{},other:{}}))
            worlds=root/'Godot/app_userdata/TerraForest/worlds';worlds.mkdir(parents=True)
            for name,size in [(slot+'.trw',4),(slot+'.backup.extra',2),(other+'.trw',3),
                              (slot+'_unowned.trw',10),(slot,12),('Player.trw',20),(other.swapcase()+'.bak',7)]:
                (worlds/name).write_bytes(b'x'*size)
            sidecar=worlds/(slot+'.trw.models')/'region'/'page'
            sidecar.parent.mkdir(parents=True);sidecar.write_bytes(b'abcde')
            with patch.dict(os.environ,APPDATA=str(root)), patch.object(Path,'glob',side_effect=AssertionError('Per-slot directory scans forbidden')):
                self.assertEqual(owned_world_bytes(root),21 if os.name=='nt' else 14)
            registry.write_text(json.dumps({'Player':{}}))
            with patch.dict(os.environ,APPDATA=str(root)),self.assertRaises(ValueError):
                owned_world_bytes(root)
            self.assertEqual((worlds/'Player.trw').read_bytes(),b'x'*20)

    def test_world_budget_requires_receipt_and_never_counts_player_save(self):
        with tempfile.TemporaryDirectory() as temporary:
            root=Path(temporary); folder=root/'reports/quests/run';folder.mkdir(parents=True)
            slot='Quests_1703_12345678'
            (folder/'created_slot.json').write_text(json.dumps(dict(slot=slot)))
            worlds=root/'Godot/app_userdata/TerraForest/worlds';worlds.mkdir(parents=True)
            (worlds/(slot+'.trw')).write_bytes(b'test')
            (worlds/'Player.trw').write_bytes(b'player save')
            phase=folder/'create';phase.mkdir()
            register_worlds(['engine','--session-evidence-dir='+folder.as_posix()],phase,root)
            with patch.dict(os.environ,APPDATA=str(root)),patch('development_storage.require_free_space'):
                self.assertEqual(usage(root)['owned_worlds'],4)
                with self.assertRaises(OSError):admit(root,0,limits=dict(LIMITS,owned_worlds=3),world_bytes=0)
            self.assertEqual((worlds/'Player.trw').read_bytes(),b'player save')


if __name__=='__main__':unittest.main()
