# SPDX-License-Identifier: 0BSD
"""Exercise fail-closed migration evidence/ownership gates using isolated metadata."""
import hashlib
import json
from pathlib import Path
import tempfile
import unittest

from check_migration_gate import commit_errors, evidence_errors, protected_errors, inventory_errors


class MigrationGateTests(unittest.TestCase):
    def candidate_errors(self, plan, root, head, patch, paths):
        return commit_errors(plan, root, head, patch, paths, candidate=plan['execution']['candidate'])

    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory()
        self.addCleanup(self.temporary.cleanup)
        self.root = Path(self.temporary.name)
        self.evidence = self.root / 'comparison.json'
        self.evidence.write_text(json.dumps({'result': 'Passed for stated scope'}))
        self.proof = {'status': 'Verified', 'evidence': [{'path': 'comparison.json', 'sha256': hashlib.sha256(self.evidence.read_bytes()).hexdigest()}]}
        self.plan = {'requirements': [{'id': 'Q01'}], 'gates': [{'id': 'G01'}],
                     'source_reconciliation': {'protected_working_entries': []},
                     'execution': {'phase_results': {f'P{i:02}': self.proof for i in range(1, 30)},
                                   'requirement_results': {'Q01': self.proof}, 'gate_results': {'G01': self.proof},
                                   'candidate': {'status': 'Verified', 'parent': 'parent', 'staged_patch_sha256': 'patch', 'paths': ['owned.py']}}}

    def test_initial_or_partial_evidence_never_authorizes_commit(self):
        self.plan['execution']['phase_results'].pop('P07')
        self.assertTrue(self.candidate_errors(self.plan, self.root, 'parent', 'patch', ['owned.py']))

    def test_failed_comparison_cannot_be_relabelled_verified(self):
        self.evidence.write_text(json.dumps({'result': 'Failed'}))
        self.proof['evidence'][0]['sha256'] = hashlib.sha256(self.evidence.read_bytes()).hexdigest()
        self.assertTrue(evidence_errors(self.proof, self.root, 'P01'))

    def test_stale_evidence_or_external_path_is_rejected(self):
        self.evidence.write_text('changed evidence')
        self.assertTrue(evidence_errors(self.proof, self.root, 'P01'))
        self.proof['evidence'][0]['path'] = '../comparison.json'
        self.assertTrue(evidence_errors(self.proof, self.root, 'P01'))

    def test_exact_candidate_is_required_even_with_all_statuses_verified(self):
        self.assertFalse(self.candidate_errors(self.plan, self.root, 'parent', 'patch', ['owned.py']))
        self.assertTrue(self.candidate_errors(self.plan, self.root, 'other-parent', 'patch', ['owned.py']))
        self.assertTrue(self.candidate_errors(self.plan, self.root, 'parent', 'other-patch', ['owned.py']))
        self.assertTrue(self.candidate_errors(self.plan, self.root, 'parent', 'patch', ['owned.py', 'unrelated.py']))

    def test_uncompared_failure_or_skipped_required_check_blocks_commit(self):
        for key in ['known_failures', 'skipped_checks']:
            self.plan['execution'][key] = [{'id': 'K01', 'status': 'Failed'}]
            self.assertTrue(self.candidate_errors(self.plan, self.root, 'parent', 'patch', ['owned.py']))
            self.plan['execution'].pop(key)

    def test_recorded_baseline_failure_requires_passing_migration_comparison(self):
        self.plan['baseline_commit'] = 'parent'
        self.plan['execution']['preexisting_failure_ids'] = ['K01']
        failure = {'id': 'K01', 'status': 'Pre-existing; recorded without repair',
                   'baseline_commit': 'parent', 'migration_comparison': self.proof}
        self.plan['execution']['known_failures'] = [failure]
        self.assertFalse(self.candidate_errors(self.plan, self.root, 'parent', 'patch', ['owned.py']))
        failure['id'] = 'NEW'
        self.assertTrue(self.candidate_errors(self.plan, self.root, 'parent', 'patch', ['owned.py']))
        failure['id'] = 'K01'
        self.evidence.write_text(json.dumps({'result': 'Failed'}))
        self.proof['evidence'][0]['sha256'] = hashlib.sha256(self.evidence.read_bytes()).hexdigest()
        self.assertTrue(self.candidate_errors(self.plan, self.root, 'parent', 'patch', ['owned.py']))

    def test_protected_bytes_and_staging_are_guarded(self):
        path = self.root / 'owned.py'
        path.write_bytes(b'user work')
        self.plan['source_reconciliation']['protected_working_entries'] = [{'path': 'owned.py', 'sha256': hashlib.sha256(path.read_bytes()).hexdigest()}]
        self.assertFalse(protected_errors(self.plan, self.root))
        self.assertTrue(self.candidate_errors(self.plan, self.root, 'parent', 'patch', ['owned.py']))
        path.write_bytes(b'overwritten')
        self.assertTrue(protected_errors(self.plan, self.root))

    def test_source_coverage_and_resource_identity_cannot_disappear(self):
        plan = {'phases': [{'id': f'P{i:02}'} for i in range(1, 31)], 'requirements': list(range(21))}
        files = {'reasons': {'N001': 'identity'}, 'files': [
            {'id': 'F01', 'source': 'a.gd', 'targets': ['b.gd'], 'phase': 'P02', 'reason_id': 'N001'},
            {'id': 'F02', 'source': 'a.gd.uid', 'targets': ['b.gd.uid'], 'phase': 'P02', 'reason_id': 'N001'}]}
        self.assertFalse(inventory_errors(plan, files, ['a.gd', 'a.gd.uid']))
        self.assertTrue(inventory_errors(plan, files, ['a.gd', 'a.gd.uid', 'missing.gd']))
        files['files'][1]['targets'] = ['lost.gd.uid']
        self.assertTrue(inventory_errors(plan, files, ['a.gd', 'a.gd.uid']))

    def test_every_split_and_new_target_requires_explicit_shared_ownership(self):
        plan = {'phases': [{'id': f'P{i:02}'} for i in range(1, 31)], 'requirements': list(range(21))}
        files = {'reasons': {'N001': 'split'}, 'files': [
            {'id': 'F01', 'source': 'a.gd', 'targets': ['b.gd', 'shared.gd'], 'phase': 'P02', 'reason_id': 'N001'},
            {'id': 'F02', 'source': None, 'targets': ['shared.gd'], 'phase': 'P02', 'reason_id': 'N001'}]}
        self.assertTrue(inventory_errors(plan, files, ['a.gd']))
        plan['shared_outputs'] = {'shared.gd': {'owner': 'F02', 'contributors': ['F01', 'F02']}}
        self.assertFalse(inventory_errors(plan, files, ['a.gd']))
        files['files'].append({'id':'F03','source':None,'targets':['SHARED.gd'],'phase':'P02','reason_id':'N001'})
        self.assertTrue(inventory_errors(plan, files, ['a.gd']))

    def test_commit_candidate_cannot_be_embedded_in_its_own_staged_plan(self):
        # A tracked SHA of a patch containing that SHA cannot be its own digest.
        # Supplying the external candidate receipt is mandatory at commit time.
        self.assertTrue(commit_errors(self.plan, self.root, 'parent', 'patch', ['owned.py'], candidate=None))

    def test_index_accepts_mapped_new_files_but_rejects_unplanned_paths(self):
        from check_migration_gate import current_inventory_errors
        files = {'files': [{'source':'a.gd','targets':['b.gd']}, {'source':None,'targets':['new.gd']}]}
        self.assertFalse(current_inventory_errors(files, ['a.gd','new.gd']))
        self.assertFalse(current_inventory_errors(files, ['b.gd','new.gd']))
        self.assertTrue(current_inventory_errors(files, ['private.tmp']))

    def test_phase_status_does_not_hide_incomplete_file_dispositions(self):
        from check_migration_gate import file_completion_errors
        files = {'files': [{'id':'F01'}, {'id':'F02'}]}
        self.plan['execution']['file_status'] = {'F01':'Verified'}
        self.assertTrue(file_completion_errors(self.plan, files))
        self.plan['execution']['file_status']['F02'] = 'Verified'
        self.assertFalse(file_completion_errors(self.plan, files))

    def moved_import(self):
        original = b'source_file="res://old/texture.png"\ncompress/mode=0\n'
        working = original.replace(b'compress/mode=0', b'compress/mode=2')
        entry = {'path': 'old/texture.png.import', 'sha256': hashlib.sha256(working).hexdigest(),
                 'migration': {'target': 'addons/new/texture.png.import', 'resource_moves': [
                     {'from': 'res://old/texture.png', 'to': 'res://addons/new/texture.png'}]}}
        target = self.root / entry['migration']['target']
        target.parent.mkdir(parents=True)
        target.write_bytes(working.replace(b'res://old/', b'res://addons/new/'))
        self.plan['source_reconciliation']['protected_working_entries'] = [entry]
        paths = [entry['path'], entry['migration']['target']]
        self.plan['execution']['candidate']['paths'] = paths
        baseline = {entry['path']: original}
        indexed = {entry['migration']['target']: original.replace(b'res://old/', b'res://addons/new/')}
        return entry, target, paths, baseline, indexed

    def moved_candidate_errors(self, paths, baseline, indexed):
        return commit_errors(self.plan, self.root, 'parent', 'patch', paths,
                             candidate=self.plan['execution']['candidate'],
                             protected_baseline=baseline, protected_index=indexed)

    def test_moved_protected_import_preserves_user_settings(self):
        entry, target, _, _, _ = self.moved_import()
        self.assertFalse(protected_errors(self.plan, self.root))
        target.write_bytes(target.read_bytes().replace(b'mode=2', b'mode=0'))
        self.assertTrue(protected_errors(self.plan, self.root))

    def test_moved_protected_import_rejects_duplicate_old_path(self):
        entry, _, _, _, _ = self.moved_import()
        old = self.root / entry['path']; old.parent.mkdir()
        old.write_bytes(b'unreconciled duplicate')
        self.assertTrue(protected_errors(self.plan, self.root))

    def test_protected_migration_target_is_confined(self):
        entry, _, _, _, _ = self.moved_import()
        entry['migration']['target'] = '../outside.import'
        self.assertTrue(protected_errors(self.plan, self.root))

    def test_migration_only_staging_excludes_original_user_delta(self):
        entry, target, paths, baseline, indexed = self.moved_import()
        self.assertFalse(self.moved_candidate_errors(paths, baseline, indexed))
        indexed[entry['migration']['target']] = target.read_bytes()
        self.assertTrue(self.moved_candidate_errors(paths, baseline, indexed))

    def test_moved_protected_staging_requires_exact_baseline_and_removal(self):
        entry, _, paths, baseline, indexed = self.moved_import()
        self.assertTrue(self.moved_candidate_errors(paths, {}, indexed))
        self.assertTrue(self.moved_candidate_errors(paths, baseline, {}))
        indexed[entry['path']] = baseline[entry['path']]
        self.assertTrue(self.moved_candidate_errors(paths, baseline, indexed))

    def test_resource_moves_cannot_change_settings_or_hide_ambiguous_bytes(self):
        from check_migration_gate import transform_resources
        with self.assertRaises(ValueError):
            transform_resources(b'compress/mode=2', [{'from': 'compress/mode=2', 'to': 'compress/mode=0'}])
        with self.assertRaises(ValueError):
            transform_resources(b'res://old/a.png res://new/a.png', [{'from': 'res://old/a.png', 'to': 'res://new/a.png'}])

    def test_import_cache_paths_follow_resource_identity_and_preserve_settings(self):
        from check_migration_gate import transform_resources
        old, new = 'res://old/texture.png', 'res://addons/new/texture.png'
        key_before = hashlib.md5(old.encode()).hexdigest().encode()
        key_after = hashlib.md5(new.encode()).hexdigest().encode()
        source = b'source_file="' + old.encode() + b'"\npath.s3tc="res://.godot/imported/texture.png-' + key_before + b'.s3tc.ctex"\ncompress/mode=2\n'
        expected = source.replace(old.encode(), new.encode()).replace(key_before, key_after)
        moves = [{'from': old, 'to': new}]
        self.assertEqual(expected, transform_resources(source, moves))
        self.assertEqual(source, transform_resources(expected, moves, reverse=True))

    def m01(self):
        from check_migration_gate import M01_RESULTS
        self.plan['commit_milestone'] = {'id': 'M01'}
        self.plan['execution']['phase_results'] = {}
        self.plan['execution']['requirement_results'] = {}
        self.plan['execution']['gate_results'] = {}
        for key, identifiers in M01_RESULTS:
            self.plan['execution'][key] = {identity: self.proof for identity in identifiers}
        self.plan['execution']['candidate']['scope'] = 'M01'

    def test_m01_scope_requires_its_proofs_without_claiming_future_roadmap_complete(self):
        self.m01()
        self.assertFalse(self.candidate_errors(self.plan, self.root, 'parent', 'patch', ['owned.py']))
        self.assertEqual(self.plan['execution']['phase_results'], {})
        self.assertEqual(self.plan['execution']['requirement_results'], {})

    def test_m01_requires_every_work_package_expansion_review_and_common_check(self):
        from check_migration_gate import M01_RESULTS
        self.m01()
        for key, identifiers in M01_RESULTS:
            for identity in identifiers:
                proof = self.plan['execution'][key].pop(identity)
                self.assertTrue(self.candidate_errors(self.plan, self.root, 'parent', 'patch', ['owned.py']), identity)
                self.plan['execution'][key][identity] = proof

    def test_m01_scope_does_not_accept_a_legacy_or_failed_candidate(self):
        self.m01()
        self.plan['execution']['candidate'].pop('scope')
        self.assertTrue(self.candidate_errors(self.plan, self.root, 'parent', 'patch', ['owned.py']))
        self.plan['execution']['candidate']['scope'] = 'M01'
        self.evidence.write_text(json.dumps({'result': 'Failed'}))
        self.proof['evidence'][0]['sha256'] = hashlib.sha256(self.evidence.read_bytes()).hexdigest()
        self.assertTrue(self.candidate_errors(self.plan, self.root, 'parent', 'patch', ['owned.py']))

    def test_m01_reviews_every_touched_row_and_leaves_untouched_future_dispositions_planned(self):
        from check_migration_gate import file_completion_errors
        self.m01()
        files = {'files': [{'id':'F01', 'source':'old.gd', 'targets':['new.gd']},
                           {'id':'F02', 'source':'future.gd', 'targets':['future_new.gd']}]}
        self.plan['execution']['milestone_file_status'] = {'M01': {'F01':'Verified'}}
        self.assertFalse(file_completion_errors(self.plan, files, ['old.gd', 'new.gd']))
        self.assertTrue(file_completion_errors(self.plan, files, ['future.gd']))
        self.assertTrue(file_completion_errors(self.plan, files, ['unmapped.gd']))
        self.assertTrue(file_completion_errors(self.plan, files))
        self.assertNotIn('F02', self.plan['execution']['milestone_file_status']['M01'])

    def test_candidate_file_audit_binds_owners_blobs_and_explicit_deletions(self):
        from check_migration_gate import candidate_file_errors
        files = {'files': [{'id':'F01','source':'old.gd','targets':['new.gd']}]}
        candidate = {'files': {'old.gd': {'file_ids':['F01'], 'blob':None, 'disposition':'Moved source'},
                               'new.gd': {'file_ids':['F01'], 'blob':'actual', 'disposition':'Moved target'}}}
        paths = ['old.gd', 'new.gd']; blobs = {'new.gd':'actual'}
        self.assertFalse(candidate_file_errors(files, paths, candidate, blobs))
        for field, wrong in [('file_ids',['counterfeit']), ('blob','untested'), ('disposition','')]:
            original = candidate['files']['new.gd'][field]
            candidate['files']['new.gd'][field] = wrong
            self.assertTrue(candidate_file_errors(files, paths, candidate, blobs))
            candidate['files']['new.gd'][field] = original
        candidate['files']['old.gd'].pop('blob')
        self.assertTrue(candidate_file_errors(files, paths, candidate, blobs))

    def test_candidate_file_audit_rejects_missing_extra_or_malformed_records(self):
        from check_migration_gate import candidate_file_errors
        files = {'files': [{'id':'F01','source':'owned.gd','targets':['owned.gd']}]}
        for candidate in [{}, {'files':[]}, {'files':{'extra.gd':{}}}, {'files':{'owned.gd':None}}]:
            self.assertTrue(candidate_file_errors(files, ['owned.gd'], candidate, {'owned.gd':'actual'}))



    def test_intermediate_milestone_paths_share_the_stable_file_owner(self):
        from check_migration_gate import current_inventory_errors, candidate_file_errors
        files = {'files': [{'id':'F01','source':None,'targets':['future.gd'],
                            'stages':[{'phase':'P06','targets':['current.gd']}]}]}
        self.assertFalse(current_inventory_errors(files, ['current.gd']))
        self.assertTrue(current_inventory_errors(files, ['unplanned.gd']))
        candidate = {'files': {'current.gd': {'file_ids':['F01'],'blob':'actual',
                                             'disposition':'Qualified intermediate owner'}}}
        self.assertFalse(candidate_file_errors(files, ['current.gd'], candidate, {'current.gd':'actual'}))


    def test_real_staged_rename_reports_both_reviewed_paths(self):
        import subprocess
        from check_migration_gate import staged_paths
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            def git(*args):
                return subprocess.check_output(['git', *args], cwd=root, stderr=subprocess.DEVNULL)
            git('init', '-q')
            (root/'old.gd').write_text('extends Node\n')
            git('add', 'old.gd')
            git('-c', 'user.name=Fixture', '-c', 'user.email=fixture@example.invalid', 'commit', '-qm', 'fixture')
            (root/'old.gd').rename(root/'new.gd')
            git('add', '-A')
            self.assertEqual(staged_paths(git), ['new.gd', 'old.gd'])

if __name__ == '__main__':
    unittest.main()
