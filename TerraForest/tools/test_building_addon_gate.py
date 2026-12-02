# SPDX-License-Identifier: 0BSD
import copy
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch
import check_building_addon_commit as gate
from check_building_addon_commit import acceptance, GATES


class AcceptanceTests(unittest.TestCase):
    def setUp(self):
        self.plan = {'stages': [{'id': f'S{i:02}', 'status': 'Complete',
                     'before': 'before receipt', 'after': 'after receipt',
                     'evidence': ['source-bound receipt']} for i in range(8)]}
        self.result = {'comparison_passed': True,
                       'gates': {k: True for k in GATES},
                       'source_files': {'actual.gd': 'hash'}, 'evidence': ['receipt']}

    def test_complete_scoped_evidence_is_required(self):
        self.assertEqual(acceptance(self.plan, self.result), [])
        for field in ('source_files', 'evidence', 'comparison_passed'):
            changed = copy.deepcopy(self.result)
            changed.pop(field)
            self.assertTrue(acceptance(self.plan, changed), field)

    def test_every_gate_must_pass_as_boolean(self):
        for name in GATES:
            for value in (False, None, 1, 'passed'):
                changed = copy.deepcopy(self.result)
                changed['gates'][name] = value
                self.assertTrue(acceptance(self.plan, changed), (name, value))

    def test_each_stage_requires_exact_completion_and_evidence(self):
        for i in range(8):
            for status in ('Planned', 'Blocked', 'Complete except UI', ''):
                changed = copy.deepcopy(self.plan)
                changed['stages'][i]['status'] = status
                self.assertTrue(acceptance(changed, self.result))
            changed = copy.deepcopy(self.plan)
            changed['stages'][i]['evidence'] = []
            self.assertTrue(acceptance(changed, self.result))

    def test_duplicate_or_missing_stages_and_extra_gates_refuse(self):
        changed = copy.deepcopy(self.plan)
        changed['stages'][7] = changed['stages'][0]
        self.assertTrue(acceptance(changed, self.result))
        changed = copy.deepcopy(self.result)
        changed['gates']['unreviewed_shortcut'] = True
        self.assertTrue(acceptance(self.plan, changed))

    def test_reused_paths_do_not_become_mutable_candidates(self):
        mapping={'rows':[{'path':'keep.gd','action':'Reuse','uid_companion':'keep.gd.uid'},
                         {'path':'preserve.gd','action':'Preserve/Reuse','uid_companion':'preserve.gd.uid'},
                         {'path':'new.gd','action':'New','uid_companion':'new.gd.uid'}]}
        self.assertEqual(gate.mutable_paths(mapping),{'new.gd','new.gd.uid'})

    def test_partial_shared_prose_requires_both_exact_reviewed_identities(self):
        import hashlib
        name='TerraForest/docs/WORLD_FOUNDATION_STATUS.md'
        candidate=b'reviewed M03 section';working=candidate+b'\nother active chat section'
        proof={'shared_document_candidates':{name:{'candidate_sha256':hashlib.sha256(candidate).hexdigest(),'working_sha256':hashlib.sha256(working).hexdigest()}}}
        self.assertTrue(gate.index_matches(name,candidate,working,proof))
        self.assertFalse(gate.index_matches(name,candidate+b'changed',working,proof))
        self.assertFalse(gate.index_matches(name,candidate,working+b'changed',proof))
        self.assertFalse(gate.index_matches(name,candidate,working,{}))
        proof['shared_document_candidates']['TerraForest/addons/proof.gd']=proof['shared_document_candidates'][name]
        self.assertFalse(gate.index_matches('TerraForest/addons/proof.gd',candidate,working,proof))

    def test_original_binary_revisions_preserve_the_checked_chain(self):
        import check_building_addon as runner
        binary='TerraForest/addons/volumetric_terrain/bin/terrain_core.windows.x86_64.dll'
        baseline={'original_files':{'TerraForest/user.gd':'original'}}
        chain={'baseline_sha256':'baseline','extra_original_files':{binary:'first'},
               'revisions':[{'files':{binary:{'before':'first','after':'second'}}}]}
        class File:
            def __init__(self,name):self.name=name
            def is_file(self):return True
            def read_bytes(self):return json.dumps(baseline if self.name=='baseline.json' else chain).encode()
        class Base:
            def __truediv__(self,name):return File(name)
        with patch.object(runner,'BASE',Base()),patch.object(runner,'sha',lambda path:'baseline'):
            self.assertEqual(runner.original_files(),{'TerraForest/user.gd':'original',binary:'second'})
            chain['revisions'][0]['files'][binary]['before']='unrecorded'
            with self.assertRaisesRegex(ValueError,'discontinuous'):runner.original_files()


class CandidateTests(unittest.TestCase):
    """Tiny synthetic candidate, never the user's real index or source files."""
    @classmethod
    def setUpClass(cls):
        from development_storage import admit
        cls.admission=admit(gate.ROOT,report_bytes=0,scratch_bytes=65536,world_bytes=0)

    def setUp(self):
        self.owner=tempfile.TemporaryDirectory(prefix='m03_gate_',dir=gate.ROOT/'.build')
        self.repo=Path(self.owner.name);self.root=self.repo/'TerraForest'
        for folder in ['docs','reports','addons']: (self.root/folder).mkdir(parents=True,exist_ok=True)
        self.source=self.root/'addons/proof.gd';self.source.write_text('extends RefCounted\n')
        self.uid=Path(str(self.source)+'.uid');self.uid.write_text('uid://synthetic\n')
        self.native=self.root/'addons/structures/native/proof.cpp'
        self.native.parent.mkdir(parents=True);self.native.write_text('// original native input\n')
        self.user=self.root/'user.gd';self.user.write_text('original user bytes\n')
        control=self.root/'reports/control.json';control.write_text('{"passed":true}')
        contract=self.root/'docs/contract.md';contract.write_text('fixed scope')
        mapping=self.root/'docs/map.json';mapping.write_text(json.dumps({'rows':[{'path':'addons/proof.gd','action':'New','uid_companion':'addons/proof.gd.uid'}]}))
        result={'comparison_passed':True,'gates':{k:True for k in GATES},
                'native_input_files':{'addons/structures/native/proof.cpp':gate.sha(self.native)},
                'source_files':{'addons/proof.gd':gate.sha(self.source),'addons/proof.gd.uid':gate.sha(self.uid)},
                'evidence':[{'path':'reports/control.json','sha256':gate.sha(control)}]}
        self.final=self.root/'reports/final.json';self.final.write_text(json.dumps(result))
        milestone={'id':'M03','stages':[{'id':f'S{i:02}','status':'Complete','before':'before','after':'after','evidence':['control']} for i in range(8)],
                   'contract':{'path':'docs/contract.md','sha256':gate.sha(contract)},
                   'file_map':{'path':'docs/map.json','sha256':gate.sha(mapping)},
                   'completion':{'receipt':{'path':'reports/final.json','sha256':gate.sha(self.final)}}}
        (self.root/'docs/MIGRATION_REQUIREMENTS.json').write_text(json.dumps({'planned_milestones':[milestone]}))
        self.staged=['TerraForest/addons/proof.gd','TerraForest/addons/proof.gd.uid']
        self.index={name:(self.repo/name).read_bytes() for name in self.staged}
        self.index['TerraForest/addons/structures/native/proof.cpp']=self.native.read_bytes()
        self.originals={'TerraForest/user.gd':gate.sha(self.user)}
        def fake_git(*args):
            if args[:2]==('diff','--cached'):return ('\0'.join(self.staged)+'\0').encode()
            if args[0]=='show':return self.index[args[1][1:]]
            raise AssertionError(args)
        self.patches=[patch.object(gate,'ROOT',self.root),patch.object(gate,'REPO',self.repo),patch.object(gate,'git',fake_git),patch.object(gate,'original_files',lambda:self.originals)]
        for entry in self.patches:entry.start()

    def tearDown(self):
        for entry in reversed(self.patches):entry.stop()
        self.owner.cleanup()

    def test_exact_verified_candidate_is_accepted(self):
        self.assertEqual(gate.check(True),[])

    def test_changed_source_or_evidence_is_rejected(self):
        self.source.write_text('changed after checks\n')
        self.assertTrue(any('changed evidence' in error for error in gate.check(True)))
        (self.root/'reports/control.json').write_text('changed proof')
        self.assertTrue(any('reports/control.json' in error for error in gate.check(True)))

    def test_user_change_or_user_path_in_index_is_rejected(self):
        self.user.write_text('unexpected replacement')
        self.assertTrue(any('Original user file changed' in error for error in gate.check(True)))
        self.staged.append('TerraForest/user.gd');self.index[self.staged[-1]]=self.user.read_bytes()
        self.assertTrue(any('Original user file staged' in error for error in gate.check(True)))

    def test_missing_uid_empty_index_and_stale_index_are_rejected(self):
        self.uid.unlink()
        self.assertTrue(any('Missing Godot identity' in error for error in gate.check(True)))
        self.index[self.staged[0]]=b'older index bytes'
        self.assertTrue(any('Index differs' in error for error in gate.check(True)))
        self.staged.clear()
        self.assertIn('Empty candidate',gate.check(True))

    def test_changed_final_receipt_and_outside_root_are_rejected(self):
        self.final.write_text('unverified replacement')
        self.assertTrue(any('reports/final.json' in error for error in gate.check(True)))
        with self.assertRaises(ValueError):gate.checked_file({'path':'../outside','sha256':'bad'})

    def test_native_build_cannot_hide_pending_inputs_outside_candidate(self):
        self.index['TerraForest/addons/structures/native/proof.cpp']=b'older committed native input\n'
        self.assertTrue(any('Candidate native input differs' in error for error in gate.check(True)))

    def test_missing_or_changed_native_graph_refuses(self):
        data=json.loads(self.final.read_bytes());data['native_input_files']={}
        self.assertIn('Missing or incomplete structures native input graph',gate.native_input_errors(data,True))
        self.native.write_text('changed native input after validation\n')
        self.assertTrue(any('changed evidence' in error for error in gate.check(True)))


if __name__ == '__main__':
    unittest.main()
