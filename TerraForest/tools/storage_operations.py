# SPDX-License-Identifier: 0BSD
"""Cooperative reservations and receipt-owned staging. No recursive deletion."""
from contextlib import contextmanager, ExitStack
import hashlib
import json
import os
from pathlib import Path
import re
import stat
import time
import uuid

from retained_artifacts import confined, digest, identity, ordinary, ordinary_ancestors

DAY = 86400
JOURNAL = Path('reports/artifact_retention/operations')
STAGING = Path('.build/managed_scratch')
ID = re.compile('[0-9a-f]{32}')
KINDS = ('reports', 'scratch', 'owned_worlds', 'archive')
# Include the maximum simultaneous journal + replacement in admission.
RECORD = 16 * 1024


def unpinned(path, root):
    confined(path, root)
    return not any(os.path.lexists(p / name) for p in (path, *path.parents)
                   if p.is_relative_to(root) for name in ('.retain', 'RETAIN_READY'))


def regular(path):
    info = ordinary(path)
    if not stat.S_ISREG(info.st_mode) or info.st_nlink != 1:
        raise ValueError('Expected single ordinary file: ' + str(path))
    return info


@contextmanager
def lock(path, timeout=0):
    """The OS releases the lock even after a hard process exit."""
    ordinary_ancestors(path.parent)
    if os.path.lexists(path):
        regular(path)
    with path.open('a+b') as handle:
        regular(path)
        handle.seek(0)
        deadline = time.monotonic() + timeout
        while True:
            try:
                if os.name == 'nt':
                    import msvcrt
                    msvcrt.locking(handle.fileno(), msvcrt.LK_NBLCK, 1)
                else:
                    import fcntl
                    fcntl.flock(handle, fcntl.LOCK_EX | fcntl.LOCK_NB)
                break
            except (PermissionError, BlockingIOError) as error:
                if time.monotonic() >= deadline:
                    raise BlockingIOError('Storage operation busy: ' + str(path)) from error
                time.sleep(.05)
        yield


def gate(root):
    folder = root / JOURNAL
    ordinary_ancestors(folder)
    folder.mkdir(parents=True, exist_ok=True)
    confined(folder, root)
    return lock(folder/'ledger.lock', timeout=120)


def publish(path, row):
    payload = json.dumps(row, separators=(',', ':'), allow_nan=False).encode()
    if len(payload) > RECORD:
        raise ValueError('Storage receipt too large')
    temporary = path.with_suffix('.pending')
    if os.path.lexists(path):
        regular(path)
    with temporary.open('xb') as output:
        output.write(payload)
        output.flush()
        os.fsync(output.fileno())
    temporary.replace(path)


def records(root):
    folder = root / JOURNAL
    if not os.path.lexists(folder):
        return
    confined(folder, root)
    for path in folder.glob('*.json'):
        if not ID.fullmatch(path.stem):
            continue
        try:
            if regular(path).st_size > RECORD:
                raise ValueError('Oversized storage receipt')
            row = json.loads(path.read_bytes())
        except FileNotFoundError:  # Completed between enumeration and open.
            continue
        if not (isinstance(row, dict) and row.get('id') == path.stem and row.get('schema') == 1
                and row.get('state') in ('active', 'pending') and isinstance(row.get('owner'), str)
                and isinstance(row.get('created'), (float, int))
                and isinstance(row.get('plan'), dict) and set(row['plan']) == set(KINDS)
                and all(type(n) is int and n >= 0 for n in row['plan'].values())
                and isinstance(row.get('files'), dict)):
            raise ValueError('Invalid storage receipt: ' + str(path))
        yield path, row


def outstanding(root):
    reserved = dict.fromkeys(KINDS, 0)
    operations = []
    for _, row in records(Path(root).absolute()):
        if row['state'] == 'active':
            for key, amount in row['plan'].items():
                reserved[key] += amount
        operations.append({**{k: row[k] for k in ('id', 'owner', 'state', 'created', 'plan')},
                           'files': len(row['files']), 'review_after': row['created']+DAY})
    return dict(reserved=reserved, operations=operations)


class Operation:
    def __init__(self, root, row, receipt):
        self.root, self.row, self.receipt = root, row, receipt
        self.journal = root/JOURNAL/(row['id']+'.json')
        self.folder = root/STAGING/row['id']
        self.summary = dict(id=row['id'], owner=row['owner'], reserved_bytes=sum(row['plan'].values()),
                            staged_bytes=0, removed_bytes=0, pending=[], released=False)
        receipt['operation'] = self.summary

    def stage(self, data, suffix='.tmp'):
        """Create immutable temporary input in a private directory. Never adopt existing paths."""
        if self.summary['released'] or not re.fullmatch(r'\.[A-Za-z0-9]{1,12}', suffix):
            raise ValueError('Closed operation or unsafe suffix')
        if not isinstance(data, bytes) or len(data)+self.summary['staged_bytes'] > self.row['plan']['scratch']:
            raise ValueError('Temporary bytes exceed reservation')
        if len(self.row['files']) >= 48:
            raise ValueError('Too many staging files in one operation')
        ordinary_ancestors(self.folder)
        if not self.row['files']:
            self.folder.mkdir(parents=True, exist_ok=False)
        confined(self.folder, self.root)
        path = self.folder/(uuid.uuid4().hex+suffix)
        # Journal intent first. An interrupted or changed file without a full
        # identity is reported for review and never inferred disposable.
        self.row['files'][path.name] = None
        publish(self.journal, self.row)
        with path.open('xb') as stream:
            stream.write(data)
        self.row['files'][path.name] = [*identity(path), hashlib.sha256(data).hexdigest()]
        self.summary['staged_bytes'] += len(data)
        publish(self.journal, self.row)
        return path

    def finish(self):
        for name, stamp in self.row['files'].items():
            try:
                if not re.fullmatch(r'[0-9a-f]{32}\.[A-Za-z0-9]{1,12}', name):
                    raise ValueError('Invalid temporary filename')
                path = self.folder/name
                ordinary_ancestors(self.folder)
                if not os.path.lexists(path):
                    continue
                confined(path, self.root)
                regular(path)
                if (not stamp or not unpinned(path.parent, self.root)
                        or [*identity(path), digest(path)] != stamp
                        or list(identity(path)) != stamp[:-1] or regular(path).st_nlink != 1):
                    raise ValueError('Changed, incomplete or pinned temporary file')
                path.unlink()
                self.summary['removed_bytes'] += stamp[2]
            except (ValueError, OSError) as exc:
                self.summary['pending'].append(f'{name}: {exc}')
        if self.row['files'] and os.path.lexists(self.folder):
            try:
                if not unpinned(self.folder, self.root):
                    raise ValueError('Pinned staging directory')
                self.folder.rmdir()  # Unknown children are never removed.
            except (OSError, ValueError) as exc:
                self.summary['pending'].append(str(exc))
        if self.summary['pending']:
            self.row['state'] = 'pending'
            publish(self.journal, self.row)
        else:
            regular(self.journal)
            self.journal.unlink()
        self.summary['released'] = True
        return self.summary


@contextmanager
def reserve(root, *, owner, report_bytes=0, scratch_bytes=0, world_bytes=0, archive_bytes=0, limits=None):
    """Atomically check + publish. Hold only the individual lock during work."""
    from development_storage import BudgetExceeded, forecast
    if not isinstance(owner, str) or not owner.strip() or len(owner) > 512:
        raise ValueError('Storage reservation needs a short owner')
    root = Path(root).absolute()
    plan = dict(reports=report_bytes, scratch=scratch_bytes, owned_worlds=world_bytes, archive=archive_bytes)
    token = uuid.uuid4().hex
    guard = root/JOURNAL/(token+'.lock')
    maintenance = {}
    if not archive_bytes and any(time.time() > entry['review_after'] and entry['state']=='active'
                                 for entry in outstanding(root)['operations']):
        from storage_upkeep import automatic
        maintenance['recovery'] = automatic(root)
    with ExitStack() as held:
        while True:
            with gate(root):
                reserved = outstanding(root)['reserved']
                reserved['reports'] += 2*RECORD
                try:
                    receipt = forecast(root, plan, limits, reserved)
                except BudgetExceeded as exc:
                    if archive_bytes or 'pressure' in maintenance or 'temporary' in exc.excess:
                        raise
                else:
                    if archive_bytes or 'pressure' in maintenance or not receipt['capacity']['maintenance_due']:
                        row = dict(schema=1, id=token, owner=owner, created=time.time(), plan=plan,
                                   state='active', files={})
                        op = Operation(root, row, receipt)
                        held.enter_context(lock(guard))
                        publish(op.journal, row)
                        break
            # Never acquire the writer, launch or maintenance locks inside the ledger.
            from storage_upkeep import automatic
            maintenance['pressure'] = automatic(root, pressure=True)
        if maintenance:
            receipt['maintenance'] = maintenance
        try:
            yield op
        finally:
            with gate(root):
                op.finish()
                held.close()
                if not op.summary['pending']:
                    regular(guard)
                    guard.unlink()


def recover(root, now=None):
    """Call only within the idle maintenance slot. A live lease beats any age."""
    from maintain_performance_artifacts import no_game_processes
    no_game_processes()
    now = time.time() if now is None else now
    result = []
    with gate(root):
        for path, row in records(root):
            if now - max(row['created'], regular(path).st_mtime) < DAY or not unpinned(path.parent, root):
                continue
            guard = path.with_suffix('.lock')
            try:
                regular(guard)
                with lock(guard):
                    no_game_processes()
                    summary = Operation(root, row, {}).finish()
                    result.append(summary)
                if not summary['pending']:
                    guard.unlink()
            except BlockingIOError:
                continue
    return result
