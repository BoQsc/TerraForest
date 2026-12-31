# SPDX-License-Identifier: 0BSD
"""Refresh TerraForest's read-only development storage registry from disk."""
import argparse
from collections import Counter
from datetime import datetime, timezone
import json
import os
from pathlib import Path
import shutil
import stat
import time

from development_storage import POLICY as LIMITS, ROOT, capacity, owned_world_bytes
from storage_operations import outstanding, regular, DAY
from evidence_caches import PINS, WEEK, pinned, zig
from retained_artifacts import confined, ordinary
from storage_footprint import project_group


MIB = 2 ** 20
AREAS = ('reports', '.build', '.godot')
REASONS = {
    'pinned': 'Keep until the review owner releases the pin',
    'protected': 'Keep archives, receipts, locks and world data',
    'cache': 'Keep until the cache owner confirms eligibility',
    'temporary': 'Check unfinished writes and owner before cleanup',
    'recent': 'Changed within seven days, possibly active',
    'review': 'Check ownership and backup before retirement',
}
CHECKS = {
    'zig': 'evidence_caches.zig',
    'imports': 'cleanup_report_imports.py',
    'captures': 'maintain_homestead_captures.py',
    'player logs': 'maintain_homestead_captures.py --player-logs',
    'traces': 'maintain_performance_traces.py',
}


def utc(stamp):
    return datetime.fromtimestamp(stamp, timezone.utc).isoformat(timespec='seconds')


def pin_data(owner, purpose, release_when, review_days=7):
    """New pins explain how to release them. A review date never releases a pin."""
    if not all(isinstance(s, str) and s.strip() and len(s) <= 512 for s in (owner, purpose, release_when)):
        raise ValueError('Provide a short owner, purpose and release condition')
    if not 1 <= review_days <= 365:
        raise ValueError('Expected 1 to 365 days until review')
    created = time.time()
    return json.dumps(dict(schema=1, owner=owner, purpose=purpose, release_when=release_when,
                           created=created, review_after=created + DAY*review_days)).encode()


def pin_status(root, parts, now):
    entry = dict(path='/'.join(parts), status='legacy')
    path = root.joinpath(*parts)
    confined(path, root)
    if regular(path).st_size <= 32768:
        try:
            data = json.loads(path.read_bytes())
            if (isinstance(data, dict) and data.get('schema') == 1
                    and all(isinstance(data.get(k), str) and data[k].strip()
                            for k in ('owner', 'purpose', 'release_when'))
                    and 0 < float(data['created']) < float(data['review_after'])):
                entry.update({k: data[k] for k in ('owner', 'purpose', 'release_when', 'created', 'review_after')})
                entry['status'] = 'overdue' if now >= float(data['review_after']) else 'held'
        except (ValueError, KeyError, TypeError, OverflowError):
            pass
    return entry


def importance(parts, category, held, age):
    if held:
        return 'pinned'
    name = parts[-1].lower()
    if (category == 'archive' or parts[1] in ('artifact_retention', 'test_cache_registry')
            or 'worlds' in parts or any('.trw' in part for part in parts)
            or name in ('run.json', 'completion.json', 'manifest.json')
            or name.endswith(('.archive.json', '.lock', '.wpack', '.tpack', '.windex', '.tindex'))):
        return 'protected'
    if category in ('compiler_cache', 'import_cache'):
        return 'cache'
    if name.endswith(('.tmp', '.pending', '.part')):
        return 'temporary'
    return 'recent' if age < WEEK else 'review'


def files(root, errors, skipped):
    """Enumerate ordinary files once. A pin applies even if it is listed last."""
    pending = []
    for name in AREAS:
        try:
            ordinary(root / name)
        except FileNotFoundError:
            continue
        except (OSError, ValueError) as err:
            errors.append(str(err))
            continue
        pending.append((str(root / name), (name,), pinned(root)))
    while pending:
        folder, parts, held = pending.pop()
        try:
            with os.scandir(folder) as entries:
                children = list(entries)
            held = held or any(e.name.upper() in ('.RETAIN', 'RETAIN_READY') for e in children)
            for entry in children:
                info = entry.stat(follow_symlinks=False)
                path = parts + (entry.name,)
                if stat.S_ISLNK(info.st_mode) or getattr(info, 'st_file_attributes', 0) & 0x400:
                    skipped.append('/'.join(path))
                elif stat.S_ISDIR(info.st_mode):
                    pending.append((entry.path, path, held))
                elif stat.S_ISREG(info.st_mode):
                    yield path, info, held
                else:
                    errors.append('Skipped special file ' + entry.path)
        except OSError as err:
            errors.append(str(err))


def unpinned(root, path):
    confined(path, root)
    return not any(pinned(parent) for parent in path.parents if parent.is_relative_to(root))


def candidate(root, path, info, owner, action, **extra):
    relative = path.relative_to(root)
    return dict(path=relative.as_posix(), category=project_group(relative.parts),
                identity=(info.st_dev, info.st_ino, info.st_size, info.st_mtime_ns),
                logical=info.st_size, modified=utc(info.st_mtime), owner=owner,
                action=action, selector=CHECKS[owner], **extra)


def cache_entries(root, now):
    inventory = {}
    if not pinned(root):
        zig(root, now - WEEK, inventory=inventory)
    for path, info in inventory.items():
        expires = info.st_mtime + WEEK
        yield candidate(root, path, info, 'zig', 'offline' if expires < now else 'waiting',
                        eligible_after=utc(expires))


def evidence_entries(root):
    """Use the maintainers' dry selectors. Never call apply, archive or retire."""
    import cleanup_report_imports
    import maintain_homestead_captures
    import maintain_performance_traces

    if (root / 'reports/.gdignore').is_file() and (root / '.godot/imported').is_dir():
        for item in cleanup_report_imports.candidates(root):
            path = Path(item['path'])
            if not all(unpinned(root, Path(item[key])) for key in ('path', 'source', 'mapping')):
                continue
            info = ordinary(path)
            if info.st_nlink == 1 and cleanup_report_imports.identity(path) == item['identity']:
                yield candidate(root, path, info, 'imports', 'offline'), {
                    path: info, Path(item['source']): ordinary(item['source']),
                    Path(item['mapping']): ordinary(item['mapping'])}

    def selected():
        for player in (False, True):
            for folder, names in maintain_homestead_captures.candidates(root, player_logs=player, successful_only=True):
                yield folder, [folder / n for n in names], 'player logs' if player else 'captures'
        for folder in maintain_performance_traces.candidates(root, successful_only=True):
            yield folder, (folder / 'traces').glob('trace_*.json'), 'traces'

    for folder, paths, owner in selected():
        receipt = folder / 'run.json'
        if not unpinned(root, receipt):
            continue
        stamp = ordinary(receipt)
        result = json.loads(receipt.read_bytes()).get('result', {})
        if result.get('passed') is not True or result.get('exit_code') != 0:
            continue
        for path in paths:
            if unpinned(root, path):
                info = ordinary(path)
                if stat.S_ISREG(info.st_mode) and info.st_nlink == 1:
                    yield candidate(root, path, info, owner, 'archive first',
                                    receipt=receipt.relative_to(root).as_posix(),
                                    receipt_identity=(stamp.st_dev, stamp.st_ino, stamp.st_size, stamp.st_mtime_ns)), {path: info, receipt: stamp}


def check_links(skipped, scopes, errors):
    # Admission skips junctions. Never pass a linked tree to an independent
    # selector that walks it again or opens a receipt by name.
    for path in skipped:
        if any(path.lower() == base or path.lower().startswith(base + '/') for base in scopes):
            errors.append('Linked selector input ' + path)


def evidence_plan(root, errors):
    skipped = []
    for _ in files(root, errors, skipped):
        pass
    check_links(skipped, ('reports', '.godot/imported'), errors)
    if errors:
        return {}
    try:
        return {entry['path']: (entry, {p.relative_to(root).parts: (s.st_size, s.st_mtime_ns)
                                        for p, s in sources.items()})
                for entry, sources in evidence_entries(root)}
    except (OSError, ValueError, KeyError, TypeError, AttributeError) as err:
        errors.append(str(err))
        return {}


def registry(root=ROOT, *, under=(), verify=False, now=None):
    root = Path(root).absolute()
    started = time.time()
    errors, skipped = [], []
    # Slow receipt checks run first. Take totals last and match candidates,
    # receipts and source files against the fresh, unpinned inventory.
    plan = evidence_plan(root, errors) if verify else {}
    now = time.time() if now is None else now
    tracked = {parts for _, sources in plan.values() for parts in sources}
    observed = {}
    totals = dict.fromkeys(LIMITS, 0)
    groups = {}
    pins = []
    for parts, info, held in files(root, errors, skipped):
        if parts in tracked and not held:
            observed[parts] = (info.st_size, info.st_mtime_ns)
        category = project_group(parts)
        totals[category] += info.st_size
        if parts[:len(under)] != under:
            continue
        if parts[-1].upper() in ('.RETAIN', 'RETAIN_READY'):
            try:
                pins.append(pin_status(root, parts, now))
            except (OSError, ValueError) as err:
                errors.append(str(err))
        state = importance(parts, category, held, now - info.st_mtime)
        family = parts if state == 'temporary' else parts[:len(under) + 1 if under else 2]
        key = (family, state)
        if key not in groups:
            groups[key] = dict(path='/'.join(family), category=category, state=state,
                               reason=REASONS[state], logical=0, files=0, latest=info.st_mtime)
        row = groups[key]
        row['logical'] += info.st_size
        row['files'] += 1
        row['latest'] = max(row['latest'], info.st_mtime)
    for row in groups.values():
        row['latest'] = utc(row['latest'])

    if verify:
        check_links(skipped, ('reports', '.godot/imported'), errors)
    check_links(skipped, ('reports/artifact_retention', '.build/zig-local-cache'), errors)
    actions = {}
    active = dict(reserved={}, operations=[])
    if not errors:
        try:
            active = outstanding(root)
            totals['owned_worlds'] = owned_world_bytes(root)
            for entry in cache_entries(root, now):
                actions[entry['path']] = entry
            for path, (entry, sources) in plan.items():
                if all(observed.get(key) == stamp for key, stamp in sources.items()):
                    actions[path] = entry
        except (OSError, ValueError, KeyError, TypeError, AttributeError) as err:
            errors.append(str(err))
            actions.clear()
    quick = Counter()
    for entry in actions.values():
        if entry['action'] == 'offline':
            quick[entry['category']] += entry['logical']
    budgets = {k: dict(used=v, limit=LIMITS[k], excess=max(0, v - LIMITS[k]), offline=quick[k])
               for k, v in totals.items()}
    return dict(started=utc(started), finished=utc(time.time()), complete=not errors, errors=errors,
                capacity=capacity(totals, active['reserved']), operations=active['operations'],
                pins=pins, pin_counts=dict(Counter(pin['status'] for pin in pins)),
                skipped_links=sorted(skipped),
                free=shutil.disk_usage(root).free, budgets=budgets, verified_selectors=verify,
                under='/'.join(under), groups=sorted(groups.values(), key=lambda r: (-r['logical'], r['path'])),
                candidates=sorted((r for r in actions.values() if Path(r['path']).parts[:len(under)] == under),
                                  key=lambda r: (-r['logical'], r['path'])))


def display(data, top):
    print(f"Storage registry  {data['started']} to {data['finished']}  |  {data['free']/2**30:.2f} GiB free")
    if data['errors']:
        print('INCOMPLETE scan. Totals and candidates withheld. Refresh before making decisions.')
        for message in data['errors'][:3]:
            print(message)
        return
    print(f"Project totals in logical MiB. Player saves excluded. {len(data['skipped_links'])} links skipped.")
    cap = data['capacity']
    print(f"Shared pool {cap['pool_bytes']/MIB:.2f} / {cap['pool_limit']/MIB:.2f} MiB including reservations. "
          f"Remaining {cap['pool_remaining']/MIB:.2f} MiB. Reports and scratch are targets.")
    print(f"Operations {len(data['operations'])}, temporary reservations {cap['temporary_reserved']/MIB:.2f} MiB. "
          f"Review pins {data['pin_counts']}.")
    for row in data['operations'][:top]:
        print(row['state'], row['owner'], row['id'])
    for pin in [p for p in data['pins'] if p['status']=='overdue'][:top]:
        print('Review due', pin['path'], pin['owner'], pin['release_when'])
    print(f"{'Budget':<18} {'Used':>10} {'Target/cap':>10} {'Over':>10} {'Offline candidates':>20}")
    for name, row in data['budgets'].items():
        print(f"{name:<18} {row['used']/MIB:10.2f} {row['limit']/MIB:10.2f} "
              f"{row['excess']/MIB:10.2f} {row['offline']/MIB:20.2f}")
    if data['under']:
        print('Showing entries under ' + data['under'])
    if data['complete']:
        amounts = Counter()
        for r in data['candidates']:
            amounts[r['action'], r['category'], r['owner']] += r['logical']
        print('\nCleanup estimates by category. Recheck offline with the owning tool.')
        if not any(k[0] == 'offline' for k in amounts):
            print('No quick cleanup identified by the selected checks.')
        for (action, category, owner), value in sorted(amounts.items()):
            print(f"{action:<15} {value/MIB:9.2f} MiB   {category:<16} {CHECKS[owner]}")
        dates = [c['eligible_after'] for c in data['candidates'] if c['action'] == 'waiting']
        if dates:
            print('First cache expiry if unchanged after ' + min(dates))
        if not data['verified_selectors']:
            print('Use --verify to also inspect mapped imports, capture receipts and traces.')
        elif any(k[0] == 'archive first' for k in amounts):
            print('Archive estimates are input sizes. Preserve evidence and verify restoration first.')
    print('\nLargest groups by status. Sizes below include any candidates above.')
    print(f"{'Status':<12} {'MiB':>10} {'Files':>8}  {'Last write':<10}  Path")
    for state, reason in REASONS.items():
        rows = [r for r in data['groups'] if r['state'] == state]
        if rows:
            print(f"{reason}  ({sum(r['logical'] for r in rows)/MIB:.2f} MiB)")
            for r in rows[:top]:
                size = '<0.01' if 0 < r['logical'] < MIB / 100 else f"{r['logical']/MIB:.2f}"
                print(f"{state:<12} {size:>10} {r['files']:8}  {r['latest'][:10]}  {r['path']}")
    print('Read only. Drill down with --under PATH or use --json for exact candidates.', flush=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--json', action='store_true', help='All groups and individual candidate paths')
    parser.add_argument('--verify', action='store_true', help='Also run slower report and import selectors')
    parser.add_argument('--under', type=Path, help='Group one level below a project-relative path')
    parser.add_argument('--top', type=int, default=3, help='Rows per status')
    parser.add_argument('--watch', type=int, metavar='SECONDS', help='Pause between fresh scans until Ctrl+C')
    args = parser.parse_args()
    under = args.under.parts if args.under else ()
    if args.top < 1 or (args.watch is not None and args.watch < 1):
        parser.error('Row count and refresh interval must be positive')
    if under and (under[0] not in AREAS or '..' in under):
        parser.error('Choose a relative path under reports, .build or .godot')
    try:
        while True:
            data = registry(under=under, verify=args.verify)
            if args.json:
                print(json.dumps(data), flush=True)
            else:
                display(data, args.top)
            if not args.watch:
                return 0 if data['complete'] else 1
            time.sleep(args.watch)
    except KeyboardInterrupt:
        return 130


if __name__ == '__main__':
    raise SystemExit(main())
