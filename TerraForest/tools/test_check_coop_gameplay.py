# SPDX-License-Identifier: 0BSD
"""M07 launcher refusal/confinement controls; no runtime, captures or saves."""
import unittest
import json
import tempfile
from contextlib import nullcontext
from pathlib import Path
from unittest.mock import patch
import check_coop_gameplay as check
import run_coop_session as session


class ListenFaultControls(unittest.TestCase):
    def test_requires_matching_measured_impairment(self):
        for profile,rtt in (('good',40),('distant',100),('poor',200),('unstable',100)):
            settings=session.link_settings(profile)
            self.assertEqual(settings['rtt_ms'],rtt)
            link=dict(role='writer',error='',profiles=[settings],delivered=500,shaped=400,
                      dropped=8,duplicated=4,blackout_dropped=10)
            self.assertTrue(session.exercised([link],profile))
            for change in (dict(profiles=[]),dict(shaped=0),dict(delivered=0),dict(role='observer'),dict(error='closed')):
                self.assertFalse(session.exercised([{**link,**change}],profile))
            if settings['loss']:
                self.assertFalse(session.exercised([dict(link,dropped=0)],profile))
            if profile=='unstable':
                self.assertFalse(session.exercised([dict(link,blackout_dropped=0)],profile))
                self.assertFalse(session.exercised([dict(link,duplicated=0)],profile))

    def test_listen_fault_requires_a_supported_gameplay_route(self):
        for args in (dict(live_replay=True,fault_phase='bootstrap'),dict(profile_restart=True),
                     dict(dedicated_session=True),dict(profile_session=True,optional_items=True)):
            with self.assertRaises(ValueError):
                session.execute(**dict(dict(fault_profile='poor',fault_phase='gameplay'),**args))


class CoopGuards(unittest.TestCase):
    def test_already_cold_empty_scratch_does_not_reverify_all_chunks(self):
        row={'scratch_root':'.build/coop_gameplay/stage/stamp'}
        with patch.object(check,'scratch_identity',return_value={}),patch.object(check.Path,'exists',return_value=True),patch.object(check,'load_manifest',return_value={'files':[{'path':'old','bytes':1,'sha256':'fixture'}]}),patch.object(check,'sha',return_value='manifest-fixture'),patch.object(check.Path,'write_text'),patch.object(check,'retire') as retire:
            check.retain_scratch(row,check.BASE/'stage/stamp',None);retire.assert_not_called()
    def test_cold_report_still_retires_its_resident_owned_scratch(self):
        # Small declared fixture, no real retention, runtime or user data. The
        # temporary root is confined to this checkout and removed by its owner.
        with tempfile.TemporaryDirectory(prefix='m07-retention-',dir=check.ROOT/'.build') as temporary:
            root=Path(temporary);folder=root/'reports/coop_gameplay/stage/stamp';folder.mkdir(parents=True)
            row={'status':'Completed','tests':['coop_profiles'],'scratch_root':'.build/coop_gameplay/stage/stamp','scratch_identity':'fixture'}
            (folder/'run.json').write_text(json.dumps(row));(folder/'evidence.archive.json').write_text('{}')
            with patch.object(check,'ROOT',root),patch.object(check,'BASE',root/'reports/coop_gameplay'),patch.object(check,'admit'),patch.object(check,'owned_lease',return_value=nullcontext()),patch.object(check,'Store'),patch.object(check,'retain_scratch') as scratch,patch.object(check,'archive') as reports:
                check.retain_previous(['coop_profiles'],ready_limit=1)
                scratch.assert_called_once();self.assertEqual(scratch.call_args.args[:2],(row,folder));reports.assert_not_called()
                scratch.reset_mock();(folder/'scratch.archive.link.json').write_text('{}')
                check.retain_previous(['coop_profiles'],ready_limit=1);scratch.assert_not_called()
                (folder/'scratch.archive.link.json').unlink();(folder/'.retain').write_text('pin')
                check.retain_previous(['coop_profiles'],ready_limit=1);scratch.assert_not_called()
    def test_existing_selectors_keep_their_output_ceiling(self):
        for name,rendered in [('world_archive',False),('shared_building_world',True),('coop_fixture_world',False)]:
            with self.subTest(name=name), self.assertRaisesRegex(ValueError,'audited selector'):
                check.run_test(name,None,None,rendered,max_output_bytes=64*1024**2)
    def test_retention_ready_count_is_bounded_before_io(self):
        for count in (0,-1,3,True,1.5):
            with self.subTest(count=count), self.assertRaisesRegex(ValueError,'ready'):
                check.retain_previous([],ready_limit=count)
    def test_explicit_watchdog_is_bounded_before_io(self):
        for seconds in (0,-1,361,True,1.5,'120'):
            with self.subTest(seconds=seconds), self.assertRaisesRegex(ValueError,'watchdog'):
                check.run_test('not_opened',None,None,watchdog_seconds=seconds)
    def test_mapping_is_not_an_io_audit(self):
        for names in ([], ['world_archive']*2, ['not_a_control'], ['water_player_world'],
                      ['game_session_ownership'], ['../world_archive']):
            with self.subTest(names=names), self.assertRaises(ValueError):
                check.selectors(names)

    def test_existing_native_controls_are_selectable(self):
        self.assertEqual(check.selectors(['world_archive', 'terrain_region_store']),
                         ('world_archive', 'terrain_region_store'))

    def test_unimplemented_control_refuses_before_launch(self):
        with patch.object(check.Path, 'is_file', return_value=False):
            with self.assertRaisesRegex(ValueError, 'Unimplemented'):
                check.selectors(['coop_world_manifest'])

    def test_scene_cannot_enter_native_adapter(self):
        with patch.object(check.Path, 'read_text', side_effect=[check.MAP.read_text(), 'res://demo/world.tscn']):
            with self.assertRaisesRegex(ValueError, 'owned-overlay'):
                check.selectors(['world_archive'])

    def test_stage_refuses_before_lock_and_preservation_reads(self):
        for stage in ('../escape', 's08_later', 's00_../escape', 's00_', 's01_UPPER'):
            with self.subTest(stage=stage), patch.object(check, 'RuntimeSlot') as slot, patch.object(check, 'protected') as saved:
                with self.assertRaises(ValueError):
                    check.execute(stage, ['world_archive'])
                slot.assert_not_called(); saved.assert_not_called()

    def test_retirement_rejects_foreign_or_family_roots_before_reading(self):
        for path in ('.build/game_session/a/b', '.build/coop_gameplay',
                     '.build/coop_gameplay/a/b/c', 'user_saves/a/b'):
            with self.subTest(path=path), patch.object(check, 'scratch_identity') as read:
                with self.assertRaises(ValueError):
                    check.retain_scratch({'scratch_root': path}, check.BASE/'stage'/'stamp', None)
                read.assert_not_called()


if __name__ == '__main__':
    unittest.main()
