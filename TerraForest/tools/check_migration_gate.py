# SPDX-License-Identifier: 0BSD
"""Read-only consistency and final-commit evidence gates; never stages or commits."""
import argparse
import hashlib
import json
from pathlib import Path, PurePosixPath
import subprocess

ROOT = Path(__file__).resolve().parents[1]
M01_RESULTS = (
    ('milestone_results', [f'M01.{i}' for i in range(1, 8)]),
    ('expansion_results', [f'X{i:02}' for i in range(1, 6)]),
    ('m01_check_results', ['baseline', 'domains', 'installation', 'portability',
                           'performance', 'rights', 'cleanup']),
)


def digest(path):
    value = hashlib.sha256()
    with path.open('rb') as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b''):
            value.update(block)
    return value.hexdigest()


def inventory_errors(plan, file_map, tracked):
    errors = []
    rows = file_map['files']
    ids = [row['id'] for row in rows]
    sources = {row['source']: row for row in rows if row['source']}
    phases = {phase['id']: phase for phase in plan['phases']}
    if len(ids) != len(set(ids)):
        errors.append('Duplicate stable file IDs')
    if len(sources) != sum(bool(row['source']) for row in rows):
        errors.append('Duplicate source entries')
    if set(tracked) - set(sources):
        errors.append('Tracked files missing from the approved map')
    if set(phases) != {f'P{i:02}' for i in range(1, 31)}:
        errors.append('The complete P01-P30 program is required')
    if len(plan['requirements']) != 21:
        errors.append('The complete 21-requirement scope is required')
    destinations = {}
    for row in rows:
        if row['phase'] not in phases or row['reason_id'] not in file_map['reasons']:
            errors.append('Unresolved phase/reason: ' + row['id'])
        targets = row.get('targets', [row['source']])
        target = targets[0]
        for destination in targets:
            destinations.setdefault(destination.casefold(), []).append(row['id'])
        if (row['source'] or '').endswith('.uid') and row['source'][:-4] in sources:
            parent = sources[row['source'][:-4]]
            if target != parent.get('targets', [parent['source']])[0] + '.uid':
                errors.append('Separated UID: ' + row['id'])
    shared = {path.casefold(): record for path, record in plan.get('shared_outputs', {}).items()}
    for destination, contributors in destinations.items():
        if len(contributors) > 1:
            record = shared.get(destination, {})
            if set(record.get('contributors', [])) != set(contributors) or record.get('owner') not in contributors:
                errors.append('Unreconciled shared destination: ' + destination)
    for destination in shared:
        if len(destinations.get(destination, [])) < 2:
            errors.append('Stale shared-output declaration: ' + destination)
    return errors


def row_paths(row):
    """Every approved placement, including intermediate milestone owners."""
    return {path for path in [row.get('source'), *row.get('targets', []),
            *(path for stage in row.get('stages', []) for path in stage.get('targets', []))]
            if path}


def current_inventory_errors(file_map, paths):
    allowed = set()
    for row in file_map['files']:
        allowed.update(row_paths(row))
    return ['Unmapped indexed path: ' + path for path in sorted(set(paths) - allowed)]


def file_completion_errors(plan, file_map, staged_paths=None):
    if plan.get('commit_milestone', {}).get('id') == 'M01':
        if not staged_paths:
            return ['M01 requires an explicit staged file manifest']
        paths = set(staged_paths)
        rows = [row for row in file_map['files'] if paths.intersection(row_paths(row))]
        mapped = {p for row in rows for p in row_paths(row)}
        errors = ['Unmapped staged path: ' + path for path in sorted(paths - mapped)]
        statuses = plan['execution'].get('milestone_file_status', {}).get('M01', {})
        pending = [row['id'] for row in rows if statuses.get(row['id']) != 'Verified']
        if pending: errors.append('Unreviewed M01 file dispositions: ' + ', '.join(pending[:8]))
        return errors
    statuses = plan['execution'].get('file_status', {})
    pending = [row['id'] for row in file_map['files'] if statuses.get(row['id'], row.get('status', 'Planned')) != 'Verified']
    return [f'{len(pending)} file dispositions remain unverified; first: ' + ', '.join(pending[:8])] if pending else []


def staged_paths(git):
    # Both sides of a rename are reviewed, including protected source deletion.
    return [path for path in git('diff', '--cached', '--no-renames', '--name-only', '-z').decode().split('\0') if path]


def candidate_file_errors(file_map, paths, candidate, indexed_blobs):
    """Bind each reviewed disposition to its actual staged blob or deletion."""
    records = (candidate or {}).get('files', {})
    if not isinstance(records, dict) or set(records) != set(paths):
        return ['Exact candidate file audit differs from staged paths']
    errors = []
    for path in paths:
        owners = sorted(row['id'] for row in file_map['files']
                        if path in row_paths(row))
        record = records[path]
        if (not isinstance(record, dict) or not owners or record.get('file_ids') != owners or
                'blob' not in record or
                record.get('blob') != indexed_blobs.get(path) or
                not isinstance(record.get('disposition'), str) or not record['disposition'].strip()):
            errors.append('Candidate file disposition/blob differs: ' + path)
    return errors


def transform_resources(data, moves, reverse=False):
    """Reversible resource-path changes, including Godot's derived import key.

    Original user settings are verified by reversing this transformation and
    checking the original protected hash. This cannot rewrite arbitrary options.
    """
    pairs = []
    for move in moves:
        old, new = move['from'], move['to']
        for value in (old, new):
            if (not isinstance(value, str) or not value.startswith('res://') or
                    any(part in ('', '.', '..') for part in value[6:].split('/')) or
                    any(c in value for c in ('\\', '\n', '\r', '"'))):
                raise ValueError('Expected confined resource paths')
        if old == new:
            raise ValueError('Resource move must change the path')
        pairs.append((old.encode(), new.encode()))
        cache = lambda value: ('res://.godot/imported/' + value.rsplit('/', 1)[-1] + '-' +
                               hashlib.md5(value.encode()).hexdigest()).encode()
        pairs.append((cache(old), cache(new)))

    def apply(value, replacements):
        for old, new in replacements:
            value = value.replace(old, new)
        return value

    inverse = [(new, old) for old, new in reversed(pairs)]
    forward, backward = (inverse, pairs) if reverse else (pairs, inverse)
    result = apply(data, forward)
    if apply(result, backward) != data:
        raise ValueError('Ambiguous resource replacement cannot preserve original bytes')
    return result


def protected_target(entry):
    target = entry.get('migration', {}).get('target', entry['path'])
    if (not isinstance(target, str) or PurePosixPath(target).is_absolute() or
            any(part in ('', '.', '..') for part in target.split('/')) or
            ':' in target or '\\' in target):
        raise ValueError('Protected migration target must be repository-relative')
    return target


def protected_errors(plan, repository):
    errors = []
    for entry in plan['source_reconciliation']['protected_working_entries']:
        try:
            path = repository / protected_target(entry)
            if not path.resolve().is_relative_to(repository.resolve()):
                raise ValueError('Protected target escapes the repository')
            data = path.read_bytes()
            if 'migration' in entry:
                if path != repository / entry['path'] and (repository / entry['path']).exists():
                    raise ValueError('Moved protected source still exists')
                data = transform_resources(data, entry['migration']['resource_moves'], reverse=True)
            if hashlib.sha256(data).hexdigest() != entry['sha256']:
                raise ValueError('Original user bytes changed')
        except (OSError, ValueError, KeyError, TypeError):
            errors.append('Protected working bytes changed: ' + entry['path'])
    return errors


def evidence_errors(record, root, label):
    if record.get('status') != 'Verified' or not record.get('evidence'):
        return [label + ': required verified evidence missing']
    errors = []
    for item in record['evidence']:
        path = (root / item.get('path', '')).resolve()
        if not path.is_relative_to(root.resolve()) or not path.is_file():
            errors.append(label + ': evidence path missing or outside project')
        elif not item.get('sha256') or digest(path) != item['sha256']:
            errors.append(label + ': stale evidence hash')
        else:
            try:
                comparison = json.loads(path.read_text(encoding='utf-8'))
            except (OSError, ValueError):
                errors.append(label + ': qualifying comparison record is unreadable')
                continue
            if not isinstance(comparison, dict) or comparison.get('result') != 'Passed for stated scope':
                errors.append(label + ': comparison did not pass; status labels cannot override evidence')
    return errors


def commit_errors(plan, root, head, staged_patch_sha256, staged_paths, candidate=None,
                  protected_baseline=None, protected_index=None):
    errors = []
    execution = plan['execution']
    required_results = M01_RESULTS if plan.get('commit_milestone', {}).get('id') == 'M01' else (
        ('phase_results', [f'P{i:02}' for i in range(1, 30)]),
        ('requirement_results', [q['id'] for q in plan['requirements']]),
        ('gate_results', [g['id'] for g in plan['gates']]),
    )
    for key, identifiers in required_results:
        for identity in identifiers:
            errors.extend(evidence_errors(execution.get(key, {}).get(identity, {}), root, identity))
    # Baseline defects are not migration repair work. They still need a matched
    # comparison: a label alone cannot excuse a new or worsened failure.
    baseline_ids = set(execution.get('preexisting_failure_ids', []))
    for failure in execution.get('known_failures', []) + execution.get('skipped_checks', []):
        if failure.get('status') == 'Verified resolved':
            continue
        identity = failure['id']
        if identity not in baseline_ids or failure.get('baseline_commit') != plan.get('baseline_commit'):
            errors.append(identity + ': failure has no reconciled pre-migration baseline')
        errors.extend(evidence_errors(failure.get('migration_comparison', {}), root, identity))
    # This receipt must be outside the staged patch: a patch cannot embed its
    # own digest. The CLI additionally rejects a tracked/staged receipt path.
    candidate = candidate or {}
    if plan.get('commit_milestone', {}).get('id') == 'M01' and candidate.get('scope') != 'M01':
        errors.append('Exact candidate must qualify M01 explicitly')
    if candidate.get('status') != 'Verified' or candidate.get('parent') != head:
        errors.append('Exact tested candidate/parent is not qualified')
    if candidate.get('staged_patch_sha256') != staged_patch_sha256:
        errors.append('Staged patch differs from tested candidate')
    if not staged_paths or set(candidate.get('paths', [])) != set(staged_paths):
        errors.append('Explicit staged file manifest does not match')
    protected_baseline, protected_index = protected_baseline or {}, protected_index or {}
    for entry in plan['source_reconciliation']['protected_working_entries']:
        old = entry['path']
        if 'migration' not in entry:
            if old in staged_paths:
                errors.append('Protected pre-existing path is staged: ' + old)
            continue
        try:
            target = protected_target(entry)
            expected = transform_resources(protected_baseline[old], entry['migration']['resource_moves'])
            if (target not in staged_paths or protected_index.get(target) != expected or
                    (old != target and (old not in staged_paths or old in protected_index))):
                raise ValueError('Stage only the migrated baseline; keep user delta unstaged')
        except (ValueError, KeyError, TypeError):
            errors.append('Protected migration staging differs from exact baseline path transform: ' + old)
    return errors


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('action', choices=('inventory', 'commit'))
    parser.add_argument('--candidate', type=Path, help='Untracked/ignored exact-candidate receipt; required to pass commit')
    args = parser.parse_args()
    plan = json.loads((ROOT / 'docs/MIGRATION_REQUIREMENTS.json').read_text(encoding='utf-8'))
    map_path = ROOT / 'docs' / plan['file_map']
    file_map = json.loads(map_path.read_text(encoding='utf-8'))
    repository = ROOT.parent

    def git(*values):
        return subprocess.check_output(['git', '--no-optional-locks', *values], cwd=repository)

    original = set(git('ls-tree', '-r', '--name-only', '-z', plan['baseline_commit']).decode().split('\0')) - {''}
    indexed = set(git('ls-files', '-z').decode().split('\0')) - {''}
    errors = inventory_errors(plan, file_map, original) + current_inventory_errors(file_map, indexed) + protected_errors(plan, repository)
    if digest(map_path) != plan['file_map_sha256']:
        errors.append('File-map checksum changed without reconciliation')
    head = git('rev-parse', 'HEAD').decode().strip()
    if head != plan['baseline_commit']:
        errors.append('Integration HEAD changed; reconcile the executing tracker')
    if args.action == 'commit':
        candidate = None
        if args.candidate:
            path = args.candidate.resolve()
            if not path.is_relative_to(ROOT.resolve()) or not path.is_file():
                errors.append('Candidate receipt must be an existing project-local untracked report')
            elif path.relative_to(repository).as_posix() in indexed:
                errors.append('Candidate receipt cannot be included in its own staged patch')
            else:
                candidate = json.loads(path.read_text(encoding='utf-8'))
        staged = staged_paths(git)
        patch = git('diff', '--cached', '--binary', '--no-ext-diff', '--no-color')
        staged = [p for p in staged if p]
        errors += file_completion_errors(plan, file_map, staged)
        if plan.get('commit_milestone', {}).get('id') == 'M01':
            blobs = {}
            for entry in git('ls-files', '--stage', '-z').decode().split('\0'):
                if entry:
                    metadata, path = entry.split('\t', 1)
                    blobs[path] = metadata.split()[1]
            errors += candidate_file_errors(file_map, staged, candidate, blobs)
        baseline_blobs, indexed_blobs = {}, {}
        for entry in plan['source_reconciliation']['protected_working_entries']:
            if 'migration' not in entry:
                continue
            try:
                target = protected_target(entry)
                if entry['path'] in original:
                    baseline_blobs[entry['path']] = git('show', plan['baseline_commit'] + ':' + entry['path'])
                for path in {entry['path'], target} & indexed:
                    indexed_blobs[path] = git('show', ':' + path)
            except (ValueError, KeyError, TypeError):
                errors.append('Invalid protected resource relocation: ' + entry['path'])
        errors += commit_errors(plan, ROOT, head, hashlib.sha256(patch).hexdigest(), [p for p in staged if p],
                                candidate=candidate, protected_baseline=baseline_blobs, protected_index=indexed_blobs)
    print(json.dumps(dict(action=args.action, passed=not errors, errors=errors,
                         mapped_files=len(file_map['files']), head=head), indent=2))
    return int(bool(errors))


if __name__ == '__main__':
    raise SystemExit(main())
