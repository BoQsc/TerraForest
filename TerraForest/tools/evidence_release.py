# SPDX-License-Identifier: 0BSD
"""Verified draft releases for TerraForest's shared, receipt-owned evidence."""
import argparse
import collections
import concurrent.futures
import datetime
import gzip
import hashlib
import io
import json
import os
from pathlib import Path
import re
import stat
import time
import zipfile
import zlib

from generated_backup import GitHub, SECRET, PRIVATE, write_json
from retained_artifacts import (HEX, CHUNK_BYTES, confined, identity, ordinary, ordinary_ancestors,
                                relative_name, restore)
from resource_limits import require_free_space

ROOT = Path(__file__).resolve().parents[1]
ARCHIVE = Path('reports/retained_artifacts')
CHUNKS = ARCHIVE / 'chunks'
REPO = 'BoQsc/TerraForest'
BRANCH = 'codex/generated-backup-2026-11-10'
MARKER = 'TerraForest retained evidence v1'
MIB = 1024**2
PACK = 120*MIB
INDEX = 'evidence-index.json.gz'
PIN = {'.retain', 'RETAIN_READY'}
HISTORY = Path(os.environ.get('LOCALAPPDATA', str(Path.home()))) / 'TerraForest/development/evidence'
EXCLUDE = re.compile(r'(?i)(?:^|/)(?:\.codex|\.ssh|\.git|\.env[^/]*|auth\.json|credentials(?:\.json)?|id_rsa|[^/]*\.(?:pem|key|pfx))($|/)')


def sha(data):
    return hashlib.sha256(data).hexdigest()


def encode(record):
    return gzip.compress(json.dumps(record, separators=(',', ':')).encode(), compresslevel=3, mtime=0)


def persist(path, record):
    data = encode(record)
    ordinary_ancestors(path)
    require_free_space(path.parent, len(data))
    temp = path.with_suffix('.' + os.urandom(8).hex() + '.pending')
    with temp.open('xb') as f:
        f.write(data)
        f.flush()
        os.fsync(f.fileno())
    temp.replace(path)


def read(path):
    ordinary(path)
    return json.loads(gzip.decompress(path.read_bytes()))


def check_release(r, tag=None):
    if (r.get('draft') is not True or r.get('target_commitish') != BRANCH
            or not r.get('body', '').startswith(MARKER + '\n')
            or tag and r.get('tag_name') != tag):
        raise ValueError('Refusing unrelated or published release')
    return r


def create(api, tag):
    if not re.fullmatch('evidence-[0-9]{8}-[0-9a-f]{12}', tag):
        raise ValueError('Invalid draft name')
    existing = api.request('/releases?per_page=100')
    for r in existing:
        if r['tag_name'] == tag:
            return check_release(r, tag)
    body = (MARKER + '\nKeep unpublished. Archived test evidence, original rights and notices apply. '
            'Contains compressed shared chunks and original restore manifests. '
            'Use tools/evidence_release.py with the numeric release ID and evidence-index.json.gz. '
            'Incomplete until the index has been uploaded and verified.')
    return check_release(api.request('/releases', dict(tag_name=tag, target_commitish=BRANCH, draft=True,
                         name='TerraForest development evidence ' + tag[9:17] + ' (keep unpublished)',
                         body=body)), tag)


def protected(p, root):
    if not p.is_relative_to(root):
        return True
    while p != root:
        if any((p / name).exists() for name in PIN):
            return True
        p = p.parent
    return False


def inventory(root):
    """Only enumerate ordinary, known archive files. Never descend into junctions."""
    chunks, manifests = {}, []
    for tree in ('reports', '.build'):
        base = root / tree
        if not base.exists():
            continue
        confined(base, root)
        pending = [base]
        while pending:
            folder = pending.pop()
            with os.scandir(folder) as entries:
                for e in entries:
                    info = e.stat(follow_symlinks=False)
                    if stat.S_ISLNK(info.st_mode) or getattr(info, 'st_file_attributes', 0) & 0x400:
                        continue
                    if stat.S_ISDIR(info.st_mode):
                        pending.append(Path(e.path))
                    elif stat.S_ISREG(info.st_mode):
                        if e.name.endswith('.z') and HEX.fullmatch(e.name[:-2]):
                            if folder == root / CHUNKS / e.name[:2]:
                                chunks[e.name[:-2]] = (info.st_size, info.st_mtime_ns)
                        elif (e.name.endswith('.archive.json') or
                              (folder.is_relative_to(root / ARCHIVE) and e.name.endswith('.json'))):
                            manifests.append((Path(e.path), info.st_size, info.st_mtime_ns))
    return chunks, sorted(manifests)


def public_manifest(d):
    """Keep simulated profiles and private keys local, including their path metadata."""
    masked = set()
    files = []
    for row in d['files']:
        name = row['path']
        if (EXCLUDE.search(name) or name.split('/')[-1].lower() in PRIVATE
                or 'player_profiles' in name.lower().split('/')):
            masked.update(row['chunks'])
        else:
            files.append(row)
    if len(files) == len(d['files']):
        return None, masked
    clean = dict(d, files=files, directories=[n for n in d['directories']
                 if not EXCLUDE.search(n) and 'player_profiles' not in n.lower().split('/')])
    clean['omitted_private_files'] = len(d['files']) - len(files)
    return json.dumps(clean, separators=(',', ':')).encode(), masked


def manifest_record(root, entry):
    p, size, stamp = entry
    if size > 64*MIB:
        raise ValueError('Oversized manifest: ' + str(p))
    raw = p.read_bytes()
    d = json.loads(raw)
    if not isinstance(d, dict) or d.get('chunk_bytes') != CHUNK_BYTES or d.get('schema') != 1:
        return None
    if len(raw) != size or p.stat().st_mtime_ns != stamp:
        raise ValueError('Manifest changed during inspection')
    source = Path(d['source_root'])
    clean, private = public_manifest(d)
    keys = {k for row in d['files'] for k in row['chunks']} - private
    if any(not HEX.fullmatch(k) for k in keys):
        raise ValueError('Invalid chunk name')
    rel = p.relative_to(root).as_posix()
    pinned = protected(p.parent, root) or protected(source, root)
    if rel.startswith('reports/retained_artifacts/manifests/'):
        report = root / 'reports' / p.parent.relative_to(root / ARCHIVE / 'manifests')
        pinned = pinned or protected(report, root)
    meta = [rel, size, stamp, sha(raw)] if clean is None else [rel,len(clean),stamp,sha(clean),sha(raw),size]
    return meta, keys, pinned, private, source


def scan(root, cutoff, resume=()):
    chunks, manifests = inventory(root)
    for k, n, stamp in resume:
        chunks.setdefault(k, (n, stamp))
    counts, records, keep, referenced, excluded = collections.Counter(), [], set(), set(), set()
    kinds = collections.Counter()
    with concurrent.futures.ThreadPoolExecutor(5) as pool:
        for record in pool.map(lambda e: manifest_record(root, e), manifests):
            if not record:
                continue
            meta, keys, pinned, private, source = record
            stamp = meta[2]
            excluded.update(private)
            if len(meta) > 4:
                counts['filtered_manifests'] += 1
            if not keys:
                counts['empty'] += 1
                continue
            local = {key for key in keys if key in chunks}
            if not local:
                counts['no_local_chunks'] += 1
                continue
            if not source.is_relative_to(root) or '..' in source.parts:
                counts['excluded'] += 1
                keep.update(local)
                continue
            kinds[str(source.relative_to(root).parts[:1])] += 1
            if len(local) != len(keys) or stamp > cutoff:
                counts['partial' if len(local) != len(keys) else 'recent'] += 1
                keep.update(local)
                continue
            if pinned:
                counts['pinned'] += 1
                keep.update(local)
            records.append(meta)
            referenced.update(keys)
    if referenced.intersection(excluded):
        raise ValueError('Private chunk reused under a different name. Manual review required.')
    chosen = [[k, *chunks[k]] for k in referenced]
    chosen.sort(key=lambda r: (r[2], r[0]))
    keep.update(k for k, _, stamp in chosen if stamp > cutoff)
    counts.update({'manifests': len(records), 'chunks': len(chosen),
                   'chunk_bytes': sum(r[1] for r in chosen), 'excluded_keys': len(excluded),
                   'eligible_bytes': sum(n for k, n, _ in chosen if k not in keep)})
    print('Survey', dict(counts), dict(kinds), flush=True)
    return dict(schema=1, repository=REPO, branch=BRANCH, cutoff=cutoff, counts=counts, manifests=records,
                chunks=chosen, keep=sorted(referenced & keep))


def checked_chunk(key, raw):
    if len(raw) > CHUNK_BYTES + 65536:
        raise ValueError('Oversized chunk')
    decoder = zlib.decompressobj()
    data = decoder.decompress(raw, CHUNK_BYTES + 1)
    if (len(data) > CHUNK_BYTES or not decoder.eof or decoder.unused_data or sha(data) != key):
        raise ValueError('Invalid chunk: ' + key)
    return data


def part_groups(rows, maximum=PACK):
    group, size = [], 0
    for row in rows:
        charge = row[1] + 512 + 2*len(row[0])
        if charge > maximum:
            raise ValueError('Object exceeds volume budget')
        if group and (size + charge > maximum or len(group) >= 5000):
            yield group
            group, size = [], 0
        group.append(row)
        size += charge
    if group:
        yield group


def member(name, kind):
    if kind == 'chunks' and HEX.fullmatch(name):
        return CHUNKS / name[:2] / (name + '.z')
    if kind == 'manifests' and name.startswith(('reports/', '.build/')) and name.endswith('.json'):
        return Path(relative_name(name))
    raise ValueError('Unexpected archive member')


def load_entry(root, kind, row):
    key, n, stamp, *_ = row
    path = root / member(key, kind)
    # The inventory rejects junctions. Recheck the parents of the actual file before opening.
    if kind == 'chunks':
        ordinary(path.parent)
    else:
        confined(path, root)
    if identity(path)[2:] != (row[5] if len(row) > 4 else n, stamp):
        raise ValueError('Changed during backup: ' + key)
    raw = path.read_bytes()
    if len(row) > 4:
        if kind != 'manifests' or sha(raw) != row[4]:
            raise ValueError('Source manifest changed')
        raw, _ = public_manifest(json.loads(raw))
    if len(raw) != n:
        raise ValueError('Incomplete read')
    if kind == 'chunks':
        text = checked_chunk(key, raw)
    else:
        if sha(raw) != row[3]:
            raise ValueError('Changed manifest: ' + key)
        text = raw
    if (any(prefix in text for prefix in (b'gh', b'github_pat_', b'sk-', b'-----BEGIN ')) and SECRET.search(text)):
        raise ValueError('Credential-like content, refusing upload: ' + key)
    return raw


def volume(root, kind, rows):
    stream = io.BytesIO()
    method = zipfile.ZIP_STORED if kind == 'chunks' else zipfile.ZIP_DEFLATED
    if kind == 'chunks':
        confined(root / CHUNKS, root)
    with zipfile.ZipFile(stream, 'w', compression=method, compresslevel=2) as z, \
            concurrent.futures.ThreadPoolExecutor(8) as pool:
        for i in range(0, len(rows), 48):
            batch = rows[i:i+48]
            for row, raw in zip(batch, pool.map(lambda r: load_entry(root, kind, r), batch)):
                entry = zipfile.ZipInfo(member(row[0], kind).as_posix())
                z.writestr(entry, raw, compress_type=method, compresslevel=2)
    return stream


def validate_pack(stream, kind, rows):
    with zipfile.ZipFile(stream) as z:
        if len(z.infolist()) != len(rows):
            raise ValueError('Unexpected entry count')
        for entry, row in zip(z.infolist(), rows):
            if entry.filename != member(row[0], kind).as_posix() or entry.file_size != row[1]:
                raise ValueError('Volume mapping mismatch')
            raw = z.read(entry)
            if kind == 'chunks':
                checked_chunk(row[0], raw)
            elif sha(raw) != row[3]:
                raise ValueError('Restored manifest differs')


def fetch(api, asset):
    if not 0 < asset['bytes'] < 2*PACK:
        raise ValueError('Invalid download size')
    for attempt in range(4):
        try:
            stream = io.BytesIO()
            with api.download(asset['id']) as response:
                while data := response.read(MIB):
                    stream.write(data)
                    if stream.tell() > asset['bytes']:
                        raise ValueError('Oversized download')
            if stream.tell() != asset['bytes'] or sha(stream.getbuffer()) != asset['sha256']:
                raise ValueError('Downloaded asset failed SHA-256')
            stream.seek(0)
            return stream
        except OSError:
            if attempt == 3:
                raise
            time.sleep(2**attempt)


def publish_asset(api, release_id, name, stream):
    expected = dict(name=name, bytes=stream.getbuffer().nbytes, sha256=sha(stream.getbuffer()))
    for attempt in range(4):
        release = check_release(api.request('/releases/' + str(release_id)))
        found = next((a for a in release['assets'] if a['name'] == name), None)
        if found:
            api.check_asset(found, expected)
            return dict(expected, id=found['id'])
        try:
            uploaded = api.upload(release, stream, name, expected)
            return dict(expected, id=uploaded['id'])
        except (OSError, json.JSONDecodeError):
            if attempt == 3:
                raise
            time.sleep(2**attempt)


def verify_remote(api, release_id, assets):
    release = check_release(api.request('/releases/' + str(release_id)))
    remote = {a['id']: a for a in release['assets']}
    for asset in assets:
        if asset['id'] not in remote or remote[asset['id']]['name'] != asset['name']:
            raise ValueError('Missing draft asset')
        api.check_asset(remote[asset['id']], asset)
    return release


def upload(root, plan_path):
    plan = read(plan_path)
    if plan['repository'] != REPO or plan['branch'] != BRANCH:
        raise ValueError('Unapproved destination or sensitive inputs')
    fingerprint = sha(plan_path.read_bytes())
    date = datetime.datetime.now(datetime.timezone.utc).strftime('%Y%m%d')
    folder = plan_path.parent
    receipt = folder / ('upload-' + fingerprint[:16] + '.json')
    api = GitHub(REPO)
    if receipt.exists():
        ordinary(receipt)
        state = json.loads(receipt.read_bytes())
        if state['plan_sha256'] != fingerprint:
            raise ValueError('Wrong snapshot')
        verify_remote(api, state['id'], state['assets'])
    else:
        release = create(api, 'evidence-' + date + '-' + fingerprint[:12])
        state = dict(id=release['id'], url=release['html_url'], plan_sha256=fingerprint, assets=[])
        write_json(receipt, state)
    groups = [(kind, rows) for kind in ('chunks','manifests') for rows in part_groups(plan[kind])]
    if not 0 < len(groups) < 990:
        raise ValueError('Unexpected number of volumes')
    print('Draft', state['id'], state['url'], len(groups), 'volumes', flush=True)
    # Pipeline disk reads, upload and independent download. Only the main thread commits receipts.
    with concurrent.futures.ThreadPoolExecutor(2) as pool:
        def prepare(i):
            kind, rows = groups[i]
            return volume(root, kind, rows)

        def roundtrip(asset, kind, rows):
            data = fetch(api, asset)
            validate_pack(data, kind, rows)
            return asset

        def checkpoint(job):
            asset = job.result()
            state['assets'].append(asset)
            write_json(receipt, state)
            print('Restored', len(state['assets']), '/', len(groups), asset['name'], asset['bytes'], flush=True)

        first = len(state['assets'])
        job = None
        if first < len(groups):
            preparing = pool.submit(prepare, first)
        for i in range(first, len(groups)):
            kind, rows = groups[i]
            stream = preparing.result()
            if i+1 < len(groups):
                preparing = pool.submit(prepare, i+1)
            name = f'{kind}-{i:03d}.zip'
            asset = publish_asset(api, state['id'], name, stream)
            asset.update(kind=kind, count=len(rows))
            del stream
            if job:
                checkpoint(job)
            job = pool.submit(roundtrip, asset, kind, rows)
        if job:
            checkpoint(job)
    verify_remote(api, state['id'], state['assets'])
    index = dict(plan, release_id=state['id'], assets=state['assets'])
    payload = encode(index)
    asset = publish_asset(api, state['id'], INDEX, io.BytesIO(payload))
    if fetch(api, asset).getvalue() != payload:
        raise ValueError('Index round trip failed')
    state.update(index=asset, verified=True)
    write_json(receipt, state)
    print('Verified all volumes and index', state['id'], sum(a['bytes'] for a in state['assets']), flush=True)
    return state


class DownloadStore:
    """Read authenticated packs into memory only. Do not mix in local evidence."""
    def __init__(self, api, release_id, expected=None):
        self.api = api
        r = check_release(api.request('/releases/' + str(release_id)))
        remote = next(a for a in r['assets'] if a['name'] == INDEX)
        asset = expected or dict(id=remote['id'], name=INDEX, bytes=remote['size'],
                                 sha256=remote['digest'].removeprefix('sha256:'))
        if asset['id'] != remote['id']:
            raise ValueError('Index identity mismatch')
        api.check_asset(remote, asset)
        self.index = d = json.loads(gzip.decompress(fetch(api, asset).getvalue()))
        if (d['schema'] != 1 or d['release_id'] != release_id or d['repository'] != REPO
                or d['branch'] != BRANCH):
            raise ValueError('Incorrect archive index')
        verify_remote(api, release_id, d['assets'])
        self.lookup = {}
        self.cached = collections.OrderedDict()
        for kind in ('chunks', 'manifests'):
            start = 0
            for pack in d['assets']:
                if pack['kind'] != kind:
                    continue
                end = start + pack['count']
                for row in d[kind][start:end]:
                    if row[0] in self.lookup:
                        raise ValueError('Duplicate index key')
                    self.lookup[row[0]] = (pack, row)
                start = end
            if start != len(d[kind]):
                raise ValueError('Incomplete volume map')

    def raw(self, key):
        pack, row = self.lookup[key]
        aid = pack['id']
        if aid not in self.cached:
            if len(self.cached) >= 2:
                self.cached.popitem(last=False)[1].close()
            self.cached[aid] = zipfile.ZipFile(fetch(self.api, pack))
        self.cached.move_to_end(aid)
        z = self.cached[aid]
        entry = z.getinfo(member(key, pack['kind']).as_posix())
        if entry.file_size != row[1]:
            raise ValueError('Unexpected entry size')
        data = z.read(entry)
        if pack['kind'] == 'manifests' and sha(data) != row[3]:
            raise ValueError('Manifest failed verification')
        return data

    def get(self, key):
        return checked_chunk(key, self.raw(key))


def inspect_restore(store, name, destination):
    destination = destination.absolute()
    ordinary_ancestors(destination)
    if destination.exists():
        raise FileExistsError('Refusing to overwrite an existing directory')
    raw = store.raw(name)
    record = json.loads(raw)
    for path in [*record['directories'], *(r['path'] for r in record['files'])]:
        if any(part.endswith((' ', '.')) or (hasattr(os.path, 'isreserved') and os.path.isreserved(part))
               for part in relative_name(path).parts):
            raise ValueError('Unsafe Windows path')
    require_free_space(destination.parent, len(raw) + sum(r['bytes'] for r in record['files']) + MIB)
    destination.mkdir()
    manifest = destination / 'manifest.json'
    with manifest.open('xb') as f:
        f.write(raw)
    return restore(manifest, store, destination / 'files')


def audit_graph(root, plan):
    """Match complete file hashes to the exact chunk identities verified by round trip."""
    by_key = {r[0]:r for r in plan['chunks']}
    sizes = {}
    multiple = set()
    counts = collections.Counter()
    candidates = []
    def load(meta):
        raw = load_entry(root, 'manifests', meta)
        return json.loads(raw)

    with concurrent.futures.ThreadPoolExecutor(5) as pool:
        for i in range(0, len(plan['manifests']), 20):
            rows = plan['manifests'][i:i+20]
            for meta, d in zip(rows, pool.map(load, rows)):
                keys = set()
                total = 0
                seen = set()
                counts['masked_files'] += d.get('omitted_private_files', 0)
                for f in d['files']:
                    key = str(relative_name(f['path'])).casefold()
                    if key in seen:
                        raise ValueError('Duplicate path: ' + meta[0])
                    seen.add(key)
                    parts = f['chunks']
                    total += f['bytes']
                    if len(parts) != (f['bytes'] + CHUNK_BYTES-1) // CHUNK_BYTES:
                        raise ValueError('Chunk count mismatch ' + meta[0])
                    keys.update(parts)
                    for j, k in enumerate(parts):
                        size = min(CHUNK_BYTES, f['bytes']-j*CHUNK_BYTES)
                        if k not in by_key or sizes.setdefault(k, size) != size:
                            raise ValueError('Chunk missing or conflicting size: ' + k)
                    if len(parts) > 1:
                        multiple.add((tuple(parts), f['sha256']))
                    elif (parts[0] if parts else sha(b'')) != f['sha256']:
                        raise ValueError('File hash mismatch: ' + meta[0])
                counts['logical_bytes'] += total
                counts['files'] += len(d['files'])
                if (meta[0].startswith('reports/checks/') and len(meta)==4 and
                        10000 < total < MIB and 2 <= len(keys) <= 10 and len(seen) <= 15):
                    candidates.append((len(keys), meta[0], total))
        if set(sizes) != by_key.keys():
            raise ValueError('Unreferenced object in release')

        def verify_size(row):
            name, n, stamp = row
            path = root / member(name, 'chunks')
            ordinary(path.parent)
            if identity(path)[2:] != (n, stamp):
                raise ValueError('Object changed during verification')
            if len(checked_chunk(name, path.read_bytes())) != sizes[name]:
                raise ValueError('Invalid file length in archive')

        confined(root / CHUNKS, root)
        for i in range(0, len(plan['chunks']), 2000):
            for _ in pool.map(verify_size, plan['chunks'][i:i+2000]):
                pass
        counts['verified_lengths'] = len(sizes)

        def verify_multi(item):
            keys, expected = item
            h = hashlib.sha256()
            for k in keys:
                raw = (root / member(k, 'chunks')).read_bytes()
                h.update(checked_chunk(k, raw))
            if h.hexdigest() != expected:
                raise ValueError('Multi-chunk evidence file mismatch')
        for _ in pool.map(verify_multi, multiple):
            pass
    counts['multi_chunk_files'] = len(multiple)
    print('Manifest graph verified', dict(counts), flush=True)
    return dict(counts=counts, sample=min(candidates)[1] if candidates else plan['manifests'][0][0])


def audit_snapshot(root, path):
    key = sha(path.read_bytes())
    proof = audit_graph(root, read(path))
    write_json(path.parent / ('graph-' + key[:16] + '.json'), dict(plan_sha256=key, **proof))
    return proof


def evidence_proof(root, path):
    key = sha(path.read_bytes())
    folder = path.parent
    state = json.loads((folder / ('upload-' + key[:16] + '.json')).read_bytes())
    graph = json.loads((folder / ('graph-' + key[:16] + '.json')).read_bytes())
    if (not state.get('verified') or state['plan_sha256'] != key or graph['plan_sha256'] != key
            or graph['counts'].get('verified_lengths') != len(read(path)['chunks'])):
        raise ValueError('Snapshot does not have complete verification')
    if sha(encode(dict(read(path), release_id=state['id'], assets=state['assets']))) != state['index']['sha256']:
        raise ValueError('Remote index is not the verified plan')
    return state, graph


def publish_reader(root, path):
    """Include recovery instructions even when the checkout and all local indexes are lost."""
    state, graph = evidence_proof(root, path)
    api = GitHub(REPO)
    rid = state['id']
    reader = root / 'tools/restore_evidence.py'
    confined(reader, root)
    data = reader.read_bytes()
    if SECRET.search(data):
        raise ValueError('Refusing to attach recovery code with suspected credentials')
    remote = publish_asset(api, rid, reader.name, io.BytesIO(data))
    if fetch(api, remote).getvalue() != data:
        raise ValueError('Restore tool download failed')
    current = verify_remote(api, rid, [state['index'], remote, *state['assets']])
    index = state['index']['sha256']
    sample = graph['sample']
    if not re.fullmatch(r'[A-Za-z0-9._/-]+', sample):
        raise ValueError('Unsupported recovery example')
    body = f"""{MARKER}

**Keep this draft unpublished.** Archived TerraForest test evidence retains its original terms.
This backup contains {len(state['assets'])} volumes. The index covers {graph['counts']['files']:,} file entries.
The backup excludes {graph['counts']['masked_files']:,} private fixture files. Restore to a new inspection folder only.

### Recover one test without a checkout

1. Download `restore_evidence.py` and `evidence-index.json.gz` into one directory. Check the SHA-256 values below.
2. With Python 3.11 or later, run the first command to find a manifest. Run the second with your chosen name.
3. Download the requested manifest ZIP. Repeat the second command to see which data ZIPs to download.
4. Put the ZIPs beside the reader and run the third command. Leave the ZIPs compressed.

```powershell
py -3 -B restore_evidence.py --index-sha256 {index} --find checks/
py -3 -B restore_evidence.py --index-sha256 {index} --manifest "{sample}"
py -3 -B restore_evidence.py --index-sha256 {index} --manifest "{sample}" --destination inspection
```

The reader checks the ZIPs, compressed objects and restored files. It never writes to the original source paths.

* Release ID `{rid}`
* Index SHA-256 `{index}`
* Reader SHA-256 `{remote['sha256']}`
"""
    if current['body'] != body:
        if not current['body'].startswith(MARKER + '\nKeep unpublished. Archived test evidence,'):
            raise ValueError('Draft description changed. Review before writing.')
        updated = check_release(api.request('/releases/' + str(rid), dict(body=body, draft=True), 'PATCH'))
        if updated['body'].replace('\r\n', '\n') != body:
            raise ValueError('Unexpected recovery description')
    write_json(path.parent/f'reader-{rid}.json', remote)
    return remote


def restore_check(root, path):
    state, graph = evidence_proof(root, path)
    remote = DownloadStore(GitHub(REPO), state['id'], state['index'])
    target = path.parent / ('inspection-' + str(state['id']) + '-' + os.urandom(5).hex())
    result = inspect_restore(remote, graph['sample'], target)
    if not result['files'] or not result['bytes']:
        raise ValueError('Empty restoration is insufficient')
    proof = dict(id=state['id'], index=state['index'], plan_sha256=state['plan_sha256'],
                 manifest_sha256=sha((target/'manifest.json').read_bytes()),
                 sample=graph['sample'], restored=str(target), **result)
    write_json(path.parent / f"restore-{state['id']}.json", proof)
    print('New remote-only inspection', proof['sample'], result, str(target), flush=True)
    return proof


def retire_inspections(folder):
    """Keep the two most recent samples, plus any pinned, edited or unknown inspection."""
    proofs = sorted(folder.glob('restore-*.json'), key=lambda p: p.stat().st_mtime_ns, reverse=True)
    for receipt in proofs[2:]:
        proof = json.loads(receipt.read_bytes())
        target = Path(proof['restored'])
        if (target.parent != folder or not re.fullmatch('inspection-' + str(int(proof['id'])) +
                '-[a-f0-9]{10}', target.name) or not target.is_dir()):
            continue
        confined(target, folder)
        manifest = target/'manifest.json'
        if not manifest.is_file() or 'manifest_sha256' not in proof:
            continue
        confined(manifest, target)
        raw = manifest.read_bytes()
        if sha(raw) != proof['manifest_sha256']:
            continue
        data = json.loads(raw)
        files = {manifest: proof['manifest_sha256']}
        files.update({target/'files'/relative_name(row['path']): row['sha256']
                      for row in data['files']})
        expected_dirs = {target, target/'files'}
        for path in [*files.keys(), *(target/'files'/relative_name(n)/'_' for n in data['directories'])]:
            expected_dirs.update(p for p in path.parents if p.is_relative_to(target))
        directories, found = [], set()
        for parent, dirs, names in os.walk(target, followlinks=False):
            directories.append(Path(parent))
            for name in dirs:
                confined(Path(parent)/name, target)
            for name in names:
                found.add(confined(Path(parent)/name, target))
        if (set(directories) != expected_dirs or found != set(files) or
                any(sha(p.read_bytes()) != h for p,h in files.items())):
            continue
        for p,h in files.items():
            if sha(confined(p, target).read_bytes()) == h:
                p.unlink()
        for p in reversed(directories):
            if not any(p.iterdir()):
                p.rmdir()


def release_ready(root, path):
    state, graph = evidence_proof(root, path)
    proof = json.loads((path.parent / f"restore-{state['id']}.json").read_bytes())
    if (proof['id'] != state['id'] or proof['index'] != state['index'] or
            proof['plan_sha256'] != state['plan_sha256'] or not proof['files'] or not proof['bytes']
            or proof['sample'] != graph['sample']):
        raise ValueError('Missing matching restoration proof')
    verify_remote(GitHub(REPO), state['id'], [state['index'], *state['assets']])
    return state


def current_candidates(plan, active):
    """Deduct pins, source changes, partial dependencies and any newer local changes."""
    if active['manifests'] != plan['manifests']:
        raise ValueError('Old manifest set changed. Rescan before retirement.')
    hold = set(active['keep']) | set(plan['keep'])
    known = {k:(n,t) for k,n,t in active['chunks']}
    return [r for r in plan['chunks'] if r[0] not in hold and known.get(r[0]) == tuple(r[1:])]


def remove_one(root, row):
    key, n, stamp = row
    if not HEX.fullmatch(key):
        raise ValueError('Unsafe object key')
    f = root / CHUNKS / key[:2] / (key + '.z')
    ordinary(f.parent)
    try:
        before = identity(f)
    except FileNotFoundError:
        return 0
    if before[2:] != (n, stamp):
        return 0
    with f.open('rb') as src:
        info = os.fstat(src.fileno())
        if before != (info.st_dev, info.st_ino, info.st_size, info.st_mtime_ns) or info.st_nlink != 1:
            return 0
        checked_chunk(key, src.read(CHUNK_BYTES+65537))
    if identity(f) != before:
        return 0
    f.unlink()
    return n


def retire_snapshot(root, path):
    from maintain_performance_artifacts import owned_lease
    from evidence_caches import idle_window
    plan = read(path)
    state = release_ready(root, path)
    proof = path.parent / f"retirement-{state['id']}.json"
    journal = path.parent / f"ready-{state['id']}.json.gz"
    if proof.exists():
        return json.loads(proof.read_bytes())
    with owned_lease(root / ARCHIVE / 'writer', root):
        recovery = []
        if journal.exists():
            recorded = read(journal)
            if recorded['plan_sha256'] != state['plan_sha256']:
                raise ValueError('Incomplete retirement belongs to another snapshot')
            recovery = recorded['selected']
        active = scan(root, plan['cutoff'], recovery)
        todo = current_candidates(plan, active)
        if recovery:
            keys = {r[0] for r in recovery}
            todo = [r for r in todo if r[0] in keys]
        else:
            persist(journal, dict(plan_sha256=state['plan_sha256'], selected=todo))
        release_ready(root, path)
        removed = count = 0
        confined(root / CHUNKS, root)
        with concurrent.futures.ThreadPoolExecutor(6) as pool:
            for i in range(0, len(todo), 1000):
                with idle_window(root):
                    for size in pool.map(lambda row: remove_one(root, row), todo[i:i+1000]):
                        removed += size
                        count += int(size > 0)
                if i % 20000 == 0:
                    print('Verified local retirement', count, removed, flush=True)
        present, _ = inventory(root)
        remaining = sum(r[0] in present for r in todo)
        absent = [r for r in todo if r[0] not in present]
    record = dict(id=state['id'], index=state['index'], plan_sha256=state['plan_sha256'],
                  selected=len(todo), removed_files=count, removed_bytes=removed, retained=remaining,
                  offline_files=len(absent), offline_bytes=sum(r[1] for r in absent),
                  completed_utc=datetime.datetime.now(datetime.timezone.utc).isoformat())
    write_json(proof, record)
    print('Retirement complete', record, flush=True)
    return record


def recalled_chunk(local_store, key):
    """Cold reads are explicit requests for missing evidence in the shared Python store only."""
    if local_store.path != ROOT / CHUNKS or not HEX.fullmatch(key):
        raise FileNotFoundError('Missing local archive chunk: ' + key)
    cached = getattr(local_store, '_evidence_download', None)
    if cached and key in cached.lookup:
        return cached.get(key)
    for journal in sorted(HISTORY.glob('ready-*.json.gz'), reverse=True):
        match = re.fullmatch(r'ready-([0-9]+)\.json\.gz', journal.name)
        if not match:
            continue
        release_id = int(match[1])
        proof = HISTORY / f'restore-{release_id}.json'
        if not proof.is_file():
            continue
        verified = json.loads(proof.read_bytes())
        saved = read(journal)
        if (verified['id'] != release_id or saved['plan_sha256'] != verified['plan_sha256']
                or not any(k == key for k, _, _ in saved['selected'])):
            continue
        try:
            local_store._evidence_download = DownloadStore(GitHub(REPO), release_id, verified['index'])
            return local_store._evidence_download.get(key)
        except Exception as error:
            raise OSError(f'Cannot read draft {release_id} for {key}. Check GitHub access and the local restore receipt.') from error
    raise FileNotFoundError('No verified draft mapping for archive chunk: ' + key)


def archive_cycle(root, folder, apply=False):
    """Only uploaded, round-tripped, age-qualified chunks can leave this machine."""
    from retained_artifacts import tree_bytes
    from cleanup_generation_copies import lease
    if not apply:
        return scan(root, time.time_ns()-7*86400*10**9)['counts']
    ordinary_ancestors(folder)
    folder.mkdir(exist_ok=True, parents=True)
    with lease(folder/'operation'):
        pending = folder/'snapshot.json.gz'
        if not pending.exists():
            if tree_bytes(root / ARCHIVE) < 4*1024**3:
                return dict(deferred='Below four GiB threshold')
            require_free_space(folder, 48*MIB)
            plan = scan(root, time.time_ns()-7*86400*10**9)
            if plan['counts']['eligible_bytes'] < 256*MIB:
                return dict(deferred='Less than 256 MiB eligible', **plan['counts'])
            persist(pending, plan)
        key = sha(pending.read_bytes())
        graph = folder / ('graph-' + key[:16] + '.json')
        if not graph.exists():
            audit_snapshot(root, pending)
        state = upload(root, pending)
        if not (folder / f"reader-{state['id']}.json").exists():
            publish_reader(root, pending)
        if not (folder / f"restore-{state['id']}.json").exists():
            restore_check(root, pending)
        result = retire_snapshot(root, pending)
        if sha(pending.read_bytes()) != key:
            raise ValueError('Snapshot changed after retirement')
        # Retain exact keys and restore proof in ready-ID. The verified draft holds the catalog.
        pending.unlink()
        retire_inspections(folder)
        return result


def cache_cycle(root, folder):
    from cleanup_generation_copies import lease
    from evidence_caches import cleanup
    ordinary_ancestors(folder)
    game = Path(os.environ['APPDATA'])/'Godot/app_userdata/TerraForest'
    with lease(folder/'operation'):
        if (folder/'snapshot.json.gz').exists() or not list(folder.glob('retirement-*.json')):
            raise ValueError('Finish archive restoration and retirement first')
        status = cleanup(root, game, apply=True)
        status['utc'] = datetime.datetime.now(datetime.timezone.utc).isoformat()
        write_json(folder/'cache-latest.json', status)
        return status


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('action', choices=['survey','archive','restore','caches','list'])
    parser.add_argument('--apply', action='store_true', help='Enable verified maintenance')
    parser.add_argument('--release', type=int)
    parser.add_argument('--manifest')
    parser.add_argument('--destination', type=Path)
    args = parser.parse_args()
    if args.action == 'survey':
        return archive_cycle(ROOT, HISTORY)
    if args.action in ('restore','list'):
        if not args.release:
            parser.error('Supply --release ID')
        store = DownloadStore(GitHub(REPO), args.release)
        if args.action == 'list':
            matches = [r[0] for r in store.index['manifests'] if (args.manifest or '') in r[0]]
            return dict(count=len(matches), first=matches[:20])
        if not args.manifest or not args.destination:
            parser.error('Supply --manifest and a new --destination')
        return inspect_restore(store, args.manifest, args.destination)
    if not args.apply:
        parser.error('Maintenance needs --apply')
    if args.action == 'archive':
        return archive_cycle(ROOT, HISTORY, apply=True)
    return cache_cycle(ROOT, HISTORY)


if __name__ == '__main__':
    print(json.dumps(main(), indent=2))
