# SPDX-License-Identifier: 0BSD
"""Fail-closed M03 qualification and exact-index audit; no historical gate edits."""
import argparse
import hashlib
import json
from pathlib import Path
import subprocess
from check_building_addon import original_files

ROOT = Path(__file__).resolve().parents[1]
REPO = ROOT.parent
GATES = {'definition_fidelity', 'ordinary_workshop_export', 'portable_intake',
         'paid_placement', 'removal_absent_reinstall', 'publication_faults',
         'fresh_process', 'shoreline', 'legacy_controls', 'cost', 'compilation',
         'api', 'native_builds', 'preservation', 'provenance'}


def sha(path):
    with path.open('rb') as stream:
        return hashlib.file_digest(stream, 'sha256').hexdigest()


def git(*args):
    return subprocess.check_output(['git', *args], cwd=REPO)


def acceptance(milestone, validation):
    errors = []
    stages = milestone.get('stages', [])
    if len(stages) != 8 or {s.get('id') for s in stages} != {f'S{i:02}' for i in range(8)}:
        errors.append('Incomplete or duplicate stage inventory')
    for stage in stages:
        if stage.get('status') != 'Complete':
            errors.append(str(stage.get('id')) + ': required acceptance remains open')
        if not all(stage.get(k) for k in ('before', 'after', 'evidence')):
            errors.append(str(stage.get('id')) + ': missing before/after evidence')
    if validation.get('comparison_passed') is not True:
        errors.append('Cumulative comparisons have not passed')
    gates = validation.get('gates', {})
    if set(gates) != GATES or not all(v is True for v in gates.values()):
        errors.append('Required gate set is incomplete or failed')
    if not validation.get('source_files') or not validation.get('evidence'):
        errors.append('Missing source-bound evidence')
    return errors


def checked_file(record):
    name = record.get('path', '')
    path = (ROOT / name).resolve()
    if (not name or path == ROOT or ROOT not in path.parents or
            not path.is_file() or sha(path) != record.get('sha256')):
        raise ValueError('Missing, outside-root or changed evidence: ' + name)
    return path


def mutable_paths(mapping):
    paths={row['path'] for row in mapping['rows']
           if row['action'] not in {'Preserve/Reuse','Reuse'}}
    return paths | {row['uid_companion'] for row in mapping['rows']
                    if row.get('uid_companion') and row['path'] in paths}


def index_matches(name, indexed, working, validation):
    if indexed==working:return True
    # Only these shared prose trackers can contain independently owned pending
    # sections. Both the reviewed candidate and preserved working bytes are
    # pinned; gameplay/native/test files must still match in full.
    if name not in {'TerraForest/docs/WORLD_FOUNDATION_STATUS.md','TerraForest/issues/README.md'}:
        return False
    row=validation.get('shared_document_candidates',{}).get(name,{})
    return (hashlib.sha256(indexed).hexdigest()==row.get('candidate_sha256') and
            hashlib.sha256(working).hexdigest()==row.get('working_sha256'))


def native_input_errors(validation, staged):
    # A shared DLL may have been built while another chat had native probes in
    # its working tree. Every actual module input must be present in the final
    # index; matching only the DLL's working bytes would conceal that mismatch.
    native=ROOT/'addons/structures/native'
    actual={p.relative_to(ROOT).as_posix() for p in native.rglob('*')
            if p.is_file() and p.suffix in {'.cpp','.hpp','.h'}}
    declared=validation.get('native_input_files',{})
    if not actual or not isinstance(declared,dict) or set(declared)!=actual:
        return ['Missing or incomplete structures native input graph']
    errors=[]
    for name,value in declared.items():
        try:checked_file({'path':name,'sha256':value})
        except ValueError as error:errors.append(str(error))
        if staged:
            try:matches=hashlib.sha256(git('show',':TerraForest/'+name)).hexdigest()==value
            except (subprocess.CalledProcessError,KeyError):matches=False
            if not matches:errors.append('Candidate native input differs from validated build: '+name)
    return errors


def check(staged=False):
    plan = json.loads((ROOT/'docs/MIGRATION_REQUIREMENTS.json').read_bytes())
    milestone = next(r for r in plan['planned_milestones'] if r['id'] == 'M03')
    errors, validation, mapping = [], {}, {'rows': []}
    try:
        checked_file(milestone['contract'])
        mapping = json.loads(checked_file(milestone['file_map']).read_bytes())
        final = checked_file(milestone.get('completion', {}).get('receipt', {}))
        validation = json.loads(final.read_bytes())
    except (ValueError, KeyError) as error:
        errors.append(str(error))
    errors.extend(acceptance(milestone, validation))
    errors.extend(native_input_errors(validation,staged))
    for row in validation.get('evidence', []):
        try:
            checked_file(row)
        except ValueError as error:
            errors.append(str(error))
    for name, value in validation.get('source_files', {}).items():
        try:
            checked_file({'path': name, 'sha256': value})
        except ValueError as error:
            errors.append(str(error))
    originals = original_files()
    for name, value in originals.items():
        if not (REPO/name).is_file() or sha(REPO/name) != value:
            errors.append('Original user file changed: ' + name)
    allowed = mutable_paths(mapping)
    paths = list(filter(None, git('diff', '--cached', '--name-only', '-z').decode().split('\0'))) if staged else []
    if staged and not paths:
        errors.append('Empty candidate')
    for name in paths:
        if name in originals:
            errors.append('Original user file staged: ' + name)
        if not name.startswith('TerraForest/') or name[12:] not in allowed:
            errors.append('Unmapped candidate: ' + name)
        path = REPO/name
        if not path.is_file() or not index_matches(name,git('show', ':'+name),path.read_bytes(),validation):
            errors.append('Index differs from validated working file: ' + name)
        if name.endswith('.gd') and not Path(str(path)+'.uid').is_file():
            errors.append('Missing Godot identity: ' + name)
        # Tracker links point to this receipt; requiring its own containing JSON
        # hash inside that receipt would create a circular identity dependency.
        if name.startswith('TerraForest/') and not name.startswith('TerraForest/docs/') and name[12:] not in validation.get('source_files', {}):
            errors.append('Candidate lacks final source identity: ' + name)
    return errors


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--staged', action='store_true')
    args = parser.parse_args()
    errors = check(args.staged)
    print(json.dumps({'passed': not errors, 'errors': errors,
                      'head': git('rev-parse', 'HEAD').decode().strip()}, indent=2))
    return int(bool(errors))


if __name__ == '__main__':
    raise SystemExit(main())
