# SPDX-License-Identifier: 0BSD
"""Offline recovery of one TerraForest evidence manifest. Python 3.11 or newer.

Download evidence-index.json.gz beside this file. Run with --find to locate the
manifest. Run with --manifest to list required volumes, download those ZIPs to
the same folder, then supply a new --destination. Nothing is run or overwritten.
"""
import argparse
import collections
import gzip
import hashlib
import json
import os
from pathlib import Path, PurePosixPath
import re
import shutil
import stat
import zipfile
import zlib

CHUNK = 1024**2
INDEX = 'evidence-index.json.gz'


def check_name(name):
    if not name or not isinstance(name, str) or name.startswith('/') or '\\' in name or ':' in name:
        raise ValueError('Unsafe archive path')
    for part in name.split('/'):
        if (part in ('', '.', '..') or part.endswith((' ', '.')) or
                re.fullmatch(r'(?i:CON|PRN|AUX|NUL|COM[1-9]|LPT[1-9])(?:\..*)?', part)
                or any(ord(c) < 32 for c in part)):
            raise ValueError('Unsafe archive path')
    return PurePosixPath(name)


def regular(path):
    info = path.lstat()
    if stat.S_ISLNK(info.st_mode) or getattr(info, 'st_file_attributes', 0) & 0x400:
        raise ValueError('Refusing linked path')
    return info


def file_hash(path):
    with path.open('rb') as f:
        return hashlib.file_digest(f, 'sha256').hexdigest()


class Volumes:
    def __init__(self, base, expected):
        self.base = base
        self.open = collections.OrderedDict()
        self.checked = set()
        index = base / INDEX
        if not stat.S_ISREG(regular(index).st_mode) or file_hash(index) != expected:
            raise ValueError('Wrong index SHA-256. Use the checksum in the draft description.')
        with gzip.open(index, 'rb') as f:
            data = json.load(f)
        if data['schema'] != 1 or data['repository'] != 'BoQsc/TerraForest':
            raise ValueError('Unsupported catalog')
        self.rows = {}
        for kind in ('manifests', 'chunks'):
            pos = 0
            for pack in data['assets']:
                if pack['kind'] != kind:
                    continue
                if not re.fullmatch(kind + r'-[0-9]{3}\.zip', pack['name']):
                    raise ValueError('Unexpected volume name')
                end = pos+pack['count']
                for row in data[kind][pos:end]:
                    if row[0] in self.rows:
                        raise ValueError('Duplicate catalog key')
                    self.rows[row[0]] = (pack, row)
                pos = end
            if pos != len(data[kind]):
                raise ValueError('Incomplete catalog')
        self.names = [r[0] for r in data['manifests']]

    def read(self, key):
        pack, row = self.rows[key]
        name = pack['name']
        if name not in self.open:
            path = self.base / name
            info = regular(path)
            if not stat.S_ISREG(info.st_mode) or info.st_size != pack['bytes']:
                raise ValueError('Wrong file size ' + name)
            if name not in self.checked:
                if file_hash(path) != pack['sha256']:
                    raise ValueError('Wrong SHA-256 ' + name)
                self.checked.add(name)
            if len(self.open) == 8:
                self.open.popitem(last=False)[1].close()
            self.open[name] = zipfile.ZipFile(path)
        z = self.open[name]
        obj = pack['kind'] == 'chunks'
        member = 'reports/retained_artifacts/chunks/' + key[:2] + '/' + key + '.z' if obj else key
        entry = z.getinfo(member)
        if entry.file_size != row[1] or entry.file_size > (CHUNK+65536 if obj else 64*CHUNK):
            raise ValueError('Unexpected member length')
        data = z.read(entry)
        if obj:
            dec = zlib.decompressobj()
            data = dec.decompress(data, CHUNK+1)
            if not dec.eof or dec.unused_data or len(data) > CHUNK:
                raise ValueError('Invalid compressed object')
        if hashlib.sha256(data).hexdigest() != (key if obj else row[3]):
            raise ValueError('Wrong member hash')
        return data

    def close(self):
        for z in self.open.values():
            z.close()


def recover(volumes, manifest, destination=None):
    if manifest not in volumes.names:
        raise ValueError('No matching manifest')
    first = volumes.rows[manifest][0]['name']
    if not (volumes.base / first).is_file():
        raise FileNotFoundError('First download ' + first + ' to read the selected manifest')
    raw = volumes.read(manifest)
    record = json.loads(raw)
    if record.get('schema') != 1 or record.get('chunk_bytes') != CHUNK:
        raise ValueError('Invalid restore manifest')
    files = record['files']
    needed = sorted({first} | {volumes.rows[k][0]['name'] for r in files for k in r['chunks']})
    size = sum(r['bytes'] for r in files)
    report = dict(volumes=needed, bytes=size, files=len(files), omitted_private_files=record.get('omitted_private_files', 0))
    if destination is None:
        return report
    if any(not (volumes.base / n).is_file() for n in needed):
        raise FileNotFoundError('Download the remaining volumes listed without --destination first')
    dest = destination.absolute()
    if os.path.lexists(dest) or not dest.parent.is_dir():
        raise FileExistsError('Specify a new inspection folder under an existing directory')
    for p in dest.parents:
        regular(p)
    for n in [*record['directories'], *(r['path'] for r in files)]:
        check_name(n)
    if shutil.disk_usage(dest.parent).free < size + len(raw) + 2*1024**3:
        raise OSError('Insufficient free space including 2 GiB reserve')
    dest.mkdir()
    with (dest/'manifest.json').open('xb') as f:
        f.write(raw)
    base = dest/'files'
    base.mkdir()
    for name in record['directories']:
        (base / check_name(name)).mkdir(parents=True, exist_ok=True)
    for r in files:
        p = base / check_name(r['path'])
        p.parent.mkdir(parents=True, exist_ok=True)
        if not p.parent.resolve().is_relative_to(base.resolve()):
            raise ValueError('Unsafe destination')
        with p.open('xb') as f:
            for k in r['chunks']:
                f.write(volumes.read(k))
        if p.stat().st_size != r['bytes'] or file_hash(p) != r['sha256']:
            raise ValueError('Failed final file check: ' + r['path'])
    return dict(report, restored=str(dest))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--index-sha256', required=True)
    parser.add_argument('--folder', type=Path, default=Path(__file__).resolve().parent)
    parser.add_argument('--find', default='')
    parser.add_argument('--manifest')
    parser.add_argument('--destination', type=Path)
    args = parser.parse_args()
    volumes = Volumes(args.folder, args.index_sha256)
    try:
        if not args.manifest:
            for name in volumes.names:
                if args.find in name:
                    print(name)
            return
        print(json.dumps(recover(volumes, args.manifest, args.destination), indent=2))
    finally:
        volumes.close()


if __name__ == '__main__':
    main()
