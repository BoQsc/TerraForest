# SPDX-License-Identifier: 0BSD
"""Offline local maintenance. Default to an in-memory dry run, never upload or unpin."""
import argparse
from collections import Counter, defaultdict
from contextlib import ExitStack
import json
from pathlib import Path
import time

from development_storage import ROOT, capacity, usage
from evidence_caches import WEEK, zig
from maintain_performance_artifacts import no_game_processes, owned_lease
from maintain_render_bake_packages import candidates as packages
from retained_artifacts import (Store, archive, confined, digest, identity, ordinary_ancestors,
                                retire)
from storage_operations import (DAY, JOURNAL, lock, outstanding, publish, recover, regular,
                                unpinned)
from storage_registry import registry
from storage_scan_session import scan_session, current_session


def rotation(root, rows):
    """Use only the verified registry's successful runs, grouped by manifest."""
    groups = defaultdict(list)
    for row in rows:
        if row['action'] == 'archive first':
            groups[row['receipt'], row['owner']].append(row)
    for (name, owner), entries in groups.items():
        receipt = root/name
        folder = receipt.parent
        if not unpinned(folder, root) or identity(receipt) != entries[0]['receipt_identity']:
            continue
        members = {root/r['path']: r['identity'] for r in entries}
        kind = {'traces': 'completed-rolling-traces', 'player logs': 'completed-player-check-logs',
                'captures': 'completed-object-check-captures'}[owner]
        proof = dict(kind=kind, run_sha256=digest(receipt))
        if owner == 'traces':
            completion = confined(folder/'completion.json', root)
            proof['completion_sha256'] = digest(completion)
        manifest = folder / ('traces.archive.json' if owner == 'traces' else 'homestead.archive.json')
        yield receipt, manifest, members, proof, None
    for receipt, hashes in packages(root):
        members = {receipt.parent/name: identity(receipt.parent/name) for name in hashes}
        proof = dict(kind='completed-source-free-render-bake-package', receipt_sha256=digest(receipt))
        yield receipt, receipt.parent/'package.archive.json', members, proof, hashes


def unchanged(root, receipt, members, proof):
    regular(confined(receipt, root))
    if (not unpinned(receipt.parent, root)
            or digest(receipt) != proof.get('run_sha256', proof.get('receipt_sha256'))):
        return False
    if 'completion_sha256' in proof and digest(confined(receipt.parent/'completion.json', root)) != proof['completion_sha256']:
        return False
    for path, stamp in members.items():
        regular(confined(path, receipt.parent))
        if identity(path) != stamp or not unpinned(path.parent, root):
            return False
    return True


def rotate(root, rows, stop_at_target):
    from development_storage import LOW, POOL_BYTES
    result = Counter()
    base = root/'reports/retained_artifacts'
    ordinary_ancestors(base)
    base.mkdir(exist_ok=True)
    with owned_lease(base/'writer', root), scan_session(), ExitStack() as batch:
        store = Store(base/'chunks')
        jobs = list(rotation(root, rows))
        if not jobs:
            return {}
        sizes = [stamp[2] for _, _, members, _, _ in jobs for stamp in members.values()]
        batch.enter_context(store.batch(sizes, len(jobs)))
        # Under the exclusive writer, actual compressed growth is known.
        # Reconcile the entire pool again after the batch releases its reservation.
        remaining = (capacity(usage(root, session=current_session()))['pool_bytes'] - LOW*POOL_BYTES//100
                     if stop_at_target else None)
        for receipt, manifest, members, proof, hashes in jobs:
            if remaining is not None and remaining <= 0:
                break
            no_game_processes()
            if manifest.exists() or not unchanged(root, receipt, members, proof):
                continue
            folder = receipt.parent
            names = [p.relative_to(folder).as_posix() for p in members]
            # Reconstruct and verify the full manifest before retiring any source.
            before = store.bytes
            record = archive(folder, names, manifest, store, proof)
            no_game_processes()
            if (not unchanged(root, receipt, members, proof)
                    or (hashes and {r['path']: r['sha256'] for r in record['files']} != hashes)):
                raise ValueError('Changed or pinned run retained: ' + str(folder))
            removed = retire(record, store, folder)
            result['loose_bytes_archived'] += removed
            if remaining is not None:
                remaining -= removed - (store.bytes-before) - manifest.stat().st_size
            result['manifests'] += 1
    return dict(result)


def clean_caches(root, rows):
    from cleanup_report_imports import candidates, remove
    result = Counter()
    if any(r['owner']=='zig' and r['action']=='offline' for r in rows) and unpinned(root, root):
        no_game_processes()
        result.update(zig(root, time.time()-WEEK, apply=True))
    imports = {root/r['path']: r['identity'] for r in rows if r['owner']=='imports'}
    if imports:
        for item in candidates(root):
            path = Path(item['path'])
            if path not in imports or imports[path] != identity(path):
                continue
            if all(unpinned(Path(item[k]).parent, root) for k in ('mapping', 'source', 'path')):
                no_game_processes()
                regular(path)
                remove(item, root)
                result['imports_removed'] += 1
                result['removed_bytes'] += imports[path][2]
    return dict(result)


def idle(root, stack):
    """Respect the existing backup, build and launch locks. Never stop a running job."""
    from runtime_slot import RuntimeSlot
    if root == ROOT:
        from evidence_release import HISTORY
        if HISTORY.is_dir():
            ordinary_ancestors(HISTORY)
            stack.enter_context(owned_lease(HISTORY/'operation', HISTORY))
            if (HISTORY/'snapshot.json.gz').exists():
                raise OSError('Evidence snapshot in progress')
    stack.enter_context(RuntimeSlot(root, exclusive=True, timeout=0))
    stack.enter_context(owned_lease(root/'reports/native_build', root))
    no_game_processes()


def maintain(root=ROOT, *, apply=False, pressure=False, recovery_only=False):
    root = Path(root).absolute()
    state = root/JOURNAL
    with ExitStack() as stack:
        if apply:
            ordinary_ancestors(state)
            state.mkdir(parents=True, exist_ok=True)
            stack.enter_context(lock(state/'maintenance.lock'))
            idle(root, stack)
        recovered = recover(root) if apply else []
        summary = dict(mode='apply' if apply else 'dry_run', utc=time.time(),
                       recovered=len(recovered), temporary_removed=sum(r['removed_bytes'] for r in recovered))
        if recovery_only:
            return summary
        if apply and any(row['state']=='active' for row in outstanding(root)['operations']):
            raise OSError('Storage reservations still active. Defer rotation.')
        data = registry(root, verify=True)
        if not data['complete']:
            raise OSError('Incomplete storage inventory: ' + str(data['errors'][:3]))
        rows = data['candidates']
        summary.update(before=data['capacity'], pins=data['pin_counts'],
                       pending=len(data['operations']), candidates=dict(Counter(r['action'] for r in rows)),
                       packages=len(packages(root)))
        if apply:
            if any(row['state']=='active' for row in data['operations']):
                raise OSError('Storage reservations still active. Defer rotation.')
            summary['caches'] = clean_caches(root, rows)
            summary['rotation'] = rotate(root, rows, pressure)
            summary['after'] = capacity(usage(root), outstanding(root)['reserved'])
            summary['target_reached'] = summary['after']['pool_bytes'] <= summary['after']['target_bytes']
            # One bounded receipt. The per-run archive manifests stay next to the evidence.
            publish(state/'maintenance.json', summary)
        return summary


def automatic(root, pressure=False):
    """Try stale recovery before work. Rate-limit the expensive pressure sweep."""
    state = root/JOURNAL
    last = state/'maintenance.json'
    if pressure and last.exists() and time.time()-regular(last).st_mtime < DAY:
        return {'deferred': 'Pressure maintenance already ran within 24 hours'}
    try:
        return maintain(root, apply=True, pressure=pressure, recovery_only=not pressure)
    except (OSError, ValueError) as exc:
        return {'deferred': str(exc)}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--apply', action='store_true', help='Recheck idle state and apply verified selections')
    parser.add_argument('--recover-only', action='store_true', help='Only reconcile interrupted reservations')
    args = parser.parse_args()
    print(json.dumps(maintain(apply=args.apply, recovery_only=args.recover_only), indent=2))


if __name__ == '__main__':
    main()
