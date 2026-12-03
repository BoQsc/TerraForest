# SPDX-License-Identifier: 0BSD
"""Guard proofs that require no engine, saved fixture, or temporary output."""
from contextlib import nullcontext
import json
import hashlib
from pathlib import Path
import unittest
import zlib
from unittest.mock import Mock, MagicMock, patch

import check_shared_building as check
from check_workshop_variant import run_test


class Guards(unittest.TestCase):
    def test_live_output_counter_tolerates_eviction_and_counts_survivors(self):
        missing=Mock();missing.is_file.return_value=True;missing.stat.side_effect=FileNotFoundError()
        present=Mock();present.is_file.return_value=True;present.stat.return_value.st_size=13
        folder=Mock();folder.rglob.return_value=[missing,present]
        self.assertEqual(check.world_guard.output_bytes(folder),13)
    def fixture_mocks(self, foreign=False, checksum=True):
        slot='Island_1703_1234abcd'
        expected={'worlds/'+('foreign' if foreign else slot)+'.trw':'a'*64}
        data=json.dumps(expected,separators=(',',':')).encode()
        receipt=MagicMock();receipt.name='m05_fixture.json'
        receipt.parent.__truediv__.return_value.is_file.return_value=True
        receipt.relative_to.return_value.as_posix.return_value='reports/inhabited_island_world/m05/unit/m05_fixture.json'
        receipt.read_text.return_value=json.dumps({'purpose':'M05 authorized single ordinary island creation fixture',
            'fixture_created':True,'world_root_exists':True,'world':{'slot':slot},
            'fixture_members':len(expected),'fixture_identity_sha256':hashlib.sha256(data).hexdigest() if checksum else 'b'*64})
        identity=MagicMock();identity.read_bytes.return_value=zlib.compress(data)
        identity.stat.return_value.st_size=len(identity.read_bytes.return_value)
        return receipt,identity,slot,expected

    def test_pinned_fixture_selects_and_restores_full_world_guard(self):
        receipt,identity,slot,expected=self.fixture_mocks()
        previous=check.world_guard.PROTECTED_SLOT
        with patch.object(check,'confined',side_effect=[receipt,identity]),patch.object(check,'sha',return_value='receipt-hash'):
            with check.fixture_selection(check.ROOT/'reports/fixture.json') as (info,members):
                self.assertEqual(check.world_guard.PROTECTED_SLOT,slot)
                self.assertEqual(members,expected);self.assertEqual(info['members'],1)
        self.assertEqual(check.world_guard.PROTECTED_SLOT,previous)

    def test_fixture_checksum_and_foreign_members_refuse_before_save_reads(self):
        for foreign,checksum in ((True,True),(False,False)):
            receipt,identity,_,_=self.fixture_mocks(foreign,checksum)
            previous=check.world_guard.PROTECTED_SLOT
            with patch.object(check,'confined',side_effect=[receipt,identity]),patch.object(check,'protected') as saves:
                with self.assertRaises(ValueError),check.fixture_selection(check.ROOT/'reports/fixture.json'):pass
                saves.assert_not_called()
            self.assertEqual(check.world_guard.PROTECTED_SLOT,previous)

    def test_unpinned_fixture_cannot_be_used(self):
        receipt,identity,_,_=self.fixture_mocks()
        receipt.parent.__truediv__.return_value.is_file.return_value=False
        with patch.object(check,'confined',return_value=receipt),self.assertRaisesRegex(ValueError,'pinned'):
            with check.fixture_selection(check.ROOT/'reports/fixture.json'):pass

    def test_world_execution_requires_an_explicit_fixture_before_launch(self):
        with patch.object(check,'selected',return_value=('direct_prefab_cost',)),patch.object(check,'RuntimeSlot') as slot:
            with self.assertRaisesRegex(ValueError,'pinned M05 fixture'):
                check.execute('s00_world',['direct_prefab_cost'],check.ROOT/'reports/unused.json.z',True)
            slot.assert_not_called()

    def select(self,names,rendered=False):
        plan={'regression_suites':{'control':{'tests':['building_authoring','drop_key_standard',
             'network_restart','inventory_drop_persistence','workshop_variant_world',
             'building_addon_lifecycle','location_owner_patches','direct_prefab_cost',
             'direct_prefab_staging','missing_source']}}}
        with patch.object(check,'MAP',Mock(read_text=lambda:json.dumps(plan))):
            return check.selected(names,rendered)

    def test_only_actual_planned_sources_are_admitted(self):
        self.assertEqual(self.select(['building_authoring']),('building_authoring',))
        for names in ([],['building_authoring']*2,['../project'],['unplanned'],['missing_source']):
            with self.subTest(names=names), self.assertRaises(ValueError):self.select(names)

    def test_single_process_cannot_claim_ensemble_coverage(self):
        # These actual sources require an ensemble, an explicit owned fixture,
        # or a save-root bridge; silently using their defaults is unsafe.
        # network_restart now has the explicit four-process launch adapter.
        for name in ('workshop_variant_world',
                     'building_addon_lifecycle'):
            with self.subTest(name=name),self.assertRaisesRegex(ValueError,'specialized'):
                self.select([name])

    def test_world_input_requires_rendered_owner(self):
        with self.assertRaisesRegex(ValueError,'rendering'):self.select(['drop_key_standard'])
        self.assertEqual(self.select(['drop_key_standard'],True),('drop_key_standard',))

    def test_admission_refusal_does_not_read_saves_or_allocate_output(self):
        # A storage refusal must happen before protection/source reads and mkdir,
        # and must never be converted into a skipped or passing check.
        prior=check.ROOT/'reports/m05-test-protection.json.z'
        with patch.object(check,'selected',return_value=('building_authoring',)), \
             patch.object(Path,'is_file',return_value=True), \
             patch.object(Path,'mkdir') as mkdir, \
             patch.object(check,'RuntimeSlot',return_value=nullcontext()), \
             patch.object(check,'wait_project_runtime',return_value=[]), \
             patch.object(check,'retain_previous'), \
             patch.object(check,'protected') as saves, \
             patch.object(check,'run_test') as engine, \
             patch.object(check,'admit',side_effect=OSError('Low storage')):
            with self.assertRaisesRegex(OSError,'Low storage'):
                check.execute('s00_before',['building_authoring'],prior)
            saves.assert_not_called();engine.assert_not_called();mkdir.assert_not_called()

    def test_external_protection_path_cannot_be_used(self):
        with patch.object(check,'selected',return_value=('building_authoring',)), \
             patch.object(check,'RuntimeSlot') as slot, patch.object(Path,'is_file',return_value=True):
            with self.assertRaisesRegex(ValueError,'repository-owned'):
                check.execute('s00_before',['building_authoring'],check.REPO/'outside.json.z')
            slot.assert_not_called()

    def test_unknown_stage_is_refused_before_any_source_or_save_read(self):
        with patch.object(check,'selected') as select:
            for stage in ('../../outside','s08_before','s01/after','s00_'+'x'*40):
                with self.subTest(stage=stage),self.assertRaises(ValueError):
                    check.execute(stage,['building_authoring'],Path('unused'))
            select.assert_not_called()

    def test_output_budget_cannot_be_disabled_or_widened(self):
        for size in (0,-1,32*1024**2+1):
            with self.subTest(size=size),self.assertRaisesRegex(ValueError,'output bound'):
                run_test('not_opened',Path('unused'),Path('unused'),max_output_bytes=size)

    def test_scratch_retirement_refuses_other_families_and_changed_evidence(self):
        for root in ('../outside','.build/network_document/s00','reports/shared_building'):
            with self.subTest(root=root),self.assertRaises(ValueError):
                check.scratch_path({'scratch_root':root})
        record={'scratch_root':'.build/shared_building/s00/unit','scratch_identity':'not-matching'}
        with patch.object(check,'scratch_identity',return_value={'new.bin':{'sha256':'changed'}}), \
             patch.object(Path,'exists',return_value=False), \
             patch.object(check,'archive') as archive,patch.object(check,'retire') as retire:
            with self.assertRaisesRegex(ValueError,'Changed scratch'):
                check.retain_scratch(record,Path('unused'),Mock())
            archive.assert_not_called();retire.assert_not_called()

    def test_owner_patch_reopens_only_owned_component_data_in_a_fresh_process(self):
        for name,flag in check.OWNER_PATCH_ARGUMENTS.items():
            temporary=check.ROOT/'.build/shared_building/s00/unit'
            with self.subTest(name=name),patch.object(Path,'mkdir'), \
                 patch.object(check,'run_test',return_value={'passed':True,'assertions_passed':1}) as run:
                result=check.run_owner_patch(name,Path('unused'),temporary,1024)
                self.assertTrue(result['passed']);self.assertEqual(run.call_count,2)
                self.assertEqual(run.call_args_list[0].kwargs['arguments'],
                                 (flag+(temporary/'components').as_posix(),))
                self.assertEqual(run.call_args_list[1].kwargs['arguments'][-1],'--reopen')
        with patch.object(check,'run_test') as run,self.assertRaises(ValueError):
            check.run_owner_patch('model_patch',Path('unused'),check.REPO/'outside',1024)
        run.assert_not_called()

    def test_tracker_updates_do_not_stale_unchanged_executable_inputs(self):
        observations=[]
        for document in ('docs/SHARED_BUILDING_FILE_MAP.json','docs/WORLD_FOUNDATION_STATUS.md'):
            plan={'rows':[{'path':document}]}
            with patch.object(check,'MAP',Mock(read_text=lambda:json.dumps(plan))):
                observations.append(check.inputs(['building_authoring']))
        self.assertEqual(observations[0],observations[1])
        self.assertFalse(any(name.startswith('docs/') for name in observations[0]))

    def test_population_world_controls_require_the_rendered_readonly_adapter(self):
        for name in ('direct_prefab_cost','direct_prefab_staging'):
            with self.subTest(name=name),self.assertRaisesRegex(ValueError,'rendering'):
                self.select([name])
            self.assertEqual(self.select([name],True),(name,))

    def test_export_always_supplies_its_existing_owned_cpu_probe(self):
        temporary=check.ROOT/'.build/shared_building/s00/unit'
        probe=nullcontext([{'boundary':'owned'}])
        with patch.object(check,'process_cpu_probe',return_value=probe) as cpu, \
             patch.object(check,'run_test',return_value={'passed':True}) as run:
            row=check.run_export(Path('unused'),temporary,False,1024)
            cpu.assert_called_once_with(temporary/'outputs/cpu')
            self.assertEqual(run.call_args.kwargs['arguments'],
                             ('--process-cpu-probe='+(temporary/'outputs/cpu').as_posix(),))
            self.assertEqual(row['process_cpu_boundaries'],[{'boundary':'owned'}])
        with patch.object(check,'process_cpu_probe') as cpu,self.assertRaises(ValueError):
            check.run_export(Path('unused'),check.REPO/'outside',False,1024)
        cpu.assert_not_called()


if __name__=='__main__':unittest.main()
