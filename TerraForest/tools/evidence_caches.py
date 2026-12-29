# SPDX-License-Identifier: 0BSD
"""Offline, age-limited cleanup of rebuildable caches. No recursive deletion."""
from collections import Counter
import concurrent.futures
import contextlib
import json
import os
from pathlib import Path
import re
import stat
import time

from cache_retention import NAME
from maintain_terrain_cache import HEX, TILE, SNAPSHOT, Entry, cache_lease, identity, remove_verified
from retained_artifacts import ordinary, ordinary_ancestors, confined
from storage_maintenance import cache_roots

PINS = ('.retain', 'RETAIN_READY')
WEEK = 7 * 86400
ZIG_DIR = re.compile(r'[a-f0-9]{32}\Z')
ZIG_HEADER = re.compile(r'[a-f0-9]{32}\.txt\Z')


def pinned(folder):
    return any(os.path.lexists(folder / n) for n in PINS)


def plain(entry, directory):
    s = entry.stat(follow_symlinks=False)
    if getattr(s, 'st_file_attributes', 0) & 0x400:
        return False
    return (stat.S_ISDIR if directory else stat.S_ISREG)(s.st_mode)


def zig(root, cutoff, apply=False, *, inventory=None):
    """Only expired Zig local objects and their lookup entries. No native build outputs."""
    base = root / '.build/zig-local-cache'
    count = Counter()
    if not base.exists() or pinned(base) or pinned(base.parent):
        return count
    confined(base, root)
    for category in ('o', 'h'):
        parent = base / category
        if not parent.exists() or pinned(parent):
            continue
        confined(parent, root)
        with os.scandir(parent) as entries:
            for e in entries:
                if category == 'o':
                    if not ZIG_DIR.fullmatch(e.name) or not plain(e, True):
                        continue
                    d = Path(e.path)
                    if pinned(d):
                        continue
                    with os.scandir(d) as children:
                        files = list(children)
                    if any(not f.name.endswith('.obj') or not plain(f, False) for f in files):
                        continue
                else:
                    if not ZIG_HEADER.fullmatch(e.name) or not plain(e, False):
                        continue
                    files = [e]
                for f in files:
                    p = Path(f.path)
                    before = ordinary(p)
                    if inventory is not None and before.st_nlink == 1:
                        inventory[p] = before
                    if before.st_mtime >= cutoff or before.st_nlink != 1:
                        continue
                    count['zig_candidates'] += 1
                    count['zig_logical'] += before.st_size
                    if apply:
                        confined(p, root)
                        now = ordinary(p)
                        if (before.st_ino, before.st_size, before.st_mtime_ns) != (
                                now.st_ino, now.st_size, now.st_mtime_ns) or pinned(p.parent):
                            continue
                        p.unlink()
                        count['zig_removed'] += 1
                        count['removed_bytes'] += now.st_size
                if category == 'o' and apply and files and not any(d.iterdir()):
                    d.rmdir()
    return count


def cache_owned(folder, registry):
    if folder.name == 'terrain_cache':
        return True
    if not NAME.fullmatch(folder.name):
        return False
    receipt = registry / (folder.name + '.json')
    if not receipt.is_file():
        return False
    ordinary_ancestors(receipt)
    record = json.loads(receipt.read_bytes())
    return record.get('cache') == 'user://' + folder.name and record.get('passed') is False


def prune_leaf(folder, leaf, cutoff, owned, apply):
    result = Counter()
    if not plain(leaf, True) or leaf.stat(follow_symlinks=False).st_mtime >= cutoff:
        return result
    path = Path(leaf.path)
    # Windows refuses removal of a nonempty directory. No other cleanup for unowned caches.
    if apply and path.parent.name == 'geometry_v1':
        try:
            if ordinary(path).st_mtime >= cutoff:
                return result
            path.rmdir()
            return Counter(empty_candidates=1, empty_removed=1)
        except OSError as exc:
            if getattr(exc, 'winerror', None) != 145:
                result['busy_kept'] += 1
                return result
            if not owned:
                return result
    with os.scandir(path) as entries:
        children = list(entries)
    if any(c.name in PINS for c in children):
        return result
    if owned:
        for c in children:
            if not TILE.fullmatch(c.name) or not plain(c, False):
                continue
            p = Path(c.path)
            stamp = identity(p)
            if stamp[3] >= cutoff * 10**9:
                continue
            result['trc_candidates'] += 1
            if apply and remove_verified(folder, Entry(p, stamp)):
                result['trc_removed'] += 1
                result['removed_bytes'] += stamp[2]
            elif apply:
                result['unverified_kept'] += 1
    if (not children or len(children) == result['trc_removed']) and path.parent.name == 'geometry_v1':
        result['empty_candidates'] += 1
        if apply:
            try:
                # The root and its parent hashes were checked under the cache lease.
                ordinary(path)
                path.rmdir()
                result['empty_removed'] += 1
            except OSError:
                result['busy_kept'] += 1
    return result


def terrain_folder(folder, registry, cutoff, pool, apply=False):
    """Caller owns the cache lease for any changes. Only known grammar under hash roots."""
    count = Counter()
    if pinned(folder) or ordinary(folder).st_mtime >= cutoff:
        return count
    owned = cache_owned(folder, registry)
    with os.scandir(folder) as hashes:
        for h in hashes:
            if not HEX.fullmatch(h.name) or not plain(h, True) or pinned(Path(h.path)):
                continue
            with os.scandir(h.path) as entries:
                for e in entries:
                    if not plain(e, True):
                        continue
                    if e.name == 'geometry_v1' and not pinned(Path(e.path)):
                        with os.scandir(e.path) as dirs:
                            leaves = [d for d in dirs if HEX.fullmatch(d.name)]
                    elif owned and SNAPSHOT.fullmatch(e.name):
                        leaves = [e]
                    else:
                        continue
                    for result in pool.map(lambda x: prune_leaf(folder, x, cutoff, owned, apply), leaves):
                        count.update(result)
    return count


@contextlib.contextmanager
def idle_window(root, timeout=300):
    """Reserve a turn between checks. Never stop or manipulate running engines."""
    from maintain_performance_artifacts import no_game_processes
    from runtime_slot import RuntimeSlot
    deadline = time.monotonic() + timeout
    while True:
        with contextlib.ExitStack() as stack:
            try:
                stack.enter_context(RuntimeSlot(root, exclusive=True, timeout=1))
                # Let running checks exit normally before touching files. Periodically
                # yield the reservation so jobs requiring a nested launch can run.
                turn = min(deadline, time.monotonic() + 55)
                while True:
                    try:
                        no_game_processes()
                        break
                    except OSError:
                        if time.monotonic() >= turn:
                            raise
                        time.sleep(1)
            except OSError:
                if time.monotonic() >= deadline:
                    raise
            else:
                yield
                return
        time.sleep(3)


def cleanup(root, game, apply=False, age=WEEK):
    from cleanup_generation_copies import lease
    cutoff = time.time() - max(age, WEEK)
    count = Counter()
    ordinary_ancestors(game)

    @contextlib.contextmanager
    def guard():
        if apply:
            with idle_window(root):
                yield
        else:
            yield

    with guard():
        with lease(root / 'reports/native_build') if apply else contextlib.nullcontext():
            count.update(zig(root, cutoff, apply))
    with concurrent.futures.ThreadPoolExecutor(6) as pool:
        folders = iter(cache_roots(game))
        done = False
        while not done:
            with guard():
                until = time.monotonic() + 30
                while time.monotonic() < until:
                    folder = next(folders, None)
                    if folder is None:
                        done = True
                        break
                    if folder.name.lower() in {'worlds','recovery','generation_reports','screenshots','logs'}:
                        continue
                    if ordinary(folder).st_mtime >= cutoff or pinned(folder):
                        continue
                    with cache_lease(folder) if apply else contextlib.nullcontext():
                        count.update(terrain_folder(folder, root/'reports/test_cache_registry', cutoff, pool, apply))
                    count['roots'] += 1
            if not done:
                print('Cache progress', dict(count), flush=True)
                time.sleep(.25)
    return dict(count)
