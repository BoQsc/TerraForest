# SPDX-License-Identifier: 0BSD
"""Discover source dependencies and prepare a single manifested addon for intake.

The runtime parser remains the manifest/version authority. This tool does not
grant executable trust or certify a pack's behavior, rights or portability.
"""
import argparse
import hashlib
import json
from pathlib import Path
import re
import subprocess
import sys
import time
import zipfile

from cleanup_generation_copies import lease
from development_storage import admit
from generate_api_reference import retain_previous
from retained_artifacts import digest

ROOT = Path(__file__).resolve().parents[1]
TEXT = {'.gd', '.tscn', '.tres', '.json', '.gdshader', '.gdextension'}
LITERAL = re.compile(r'''["']([^"'\r\n]+)["']''')
EXCLUDED = {'.godot', '.build', '__pycache__', '.git'}


def ordinary(path, root):
    if not path.resolve().is_relative_to(root.resolve()):
        raise ValueError('Resource escapes source root: ' + str(path))
    for part in [path, *path.parents]:
        if part == root.parent: break
        if part.is_symlink() or part.is_junction():
            raise ValueError('Linked package path: ' + str(part))
    return path


def package_closure(root, identities):
    """Discover dependency identities; canonical validation happens before packing."""
    index = {}
    for path in sorted((root / 'addons').glob('*/module.json')):
        ordinary(path, root)
        value = json.loads(path.read_text(encoding='utf-8'))
        identity = value['id']
        if identity in index: raise ValueError('Duplicate package identity: ' + identity)
        index[identity] = (path, value)
    selected = {}
    pending = list(identities)
    while pending:
        identity = pending.pop()
        if identity in selected: continue
        if identity not in index: raise ValueError('Missing dependency: ' + identity)
        selected[identity] = index[identity][0]
        pending.extend(index[identity][1].get('requires', {}))
    return dict(sorted(selected.items()))


def members(folder, root):
    return sorted(ordinary(p, root) for p in folder.rglob('*') if p.is_file()
                  and not any(part in EXCLUDED for part in p.relative_to(folder).parts)
                  and p.suffix not in ('.pdb', '.obj', '.o') and not p.name.startswith('~'))


def resource_path(name, owner, root):
    if name.startswith('res://'): return root / name[6:]
    if '://' in name or Path(name).is_absolute(): return None
    return owner.parent / name


def source_files(root, identities):
    """Whole selected folders plus literal resources, without a central file list.

    A reference to one legacy helper includes that helper, not its entire domain.
    Dynamic paths remain an explicit host responsibility, verified by a real host.
    """
    pending = {p for manifest in package_closure(root, identities).values()
               for p in members(manifest.parent, root)}
    result = set()
    while pending:
        path = ordinary(pending.pop(), root).resolve()
        if path in result: continue
        if len(result) >= 4096: raise ValueError('Source closure exceeds 4096 files')
        result.add(path)
        sidecar = Path(str(path) + '.uid')
        if sidecar.is_file(): pending.add(sidecar)
        if path.suffix not in TEXT: continue
        for name in LITERAL.findall(path.read_text(encoding='utf-8')):
            dependency = resource_path(name, path, root)
            if dependency is not None and dependency.is_file():
                ordinary(dependency, root)
                if not any(part in EXCLUDED for part in dependency.relative_to(root).parts):
                    pending.add(dependency)
    return sorted(result)


def prepared_files(root, folder):
    """Replace imported textures with their exact prepared Godot payloads.

    Original authoring assets stay in source control. Prepared payload provenance
    and retained source notices travel in the ZIP. Other imported resource types
    require an explicitly baked native .res/.tscn; they are refused, not guessed.
    """
    paths = members(folder, root)
    remaps, payloads, provenance = {}, {}, []
    for path in paths:
        if path.suffix != '.import': continue
        source = Path(str(path)[:-7])
        if source not in paths: raise ValueError('Orphan import metadata: ' + str(path))
        match = re.search(r'^path="(res://[^"\r\n]+)"$', path.read_text(encoding='utf-8'), re.M)
        if not match or not match[1].endswith('.ctex'):
            raise ValueError('Bake non-texture imports to native resources first: ' + str(source))
        prepared = ordinary(root / match[1][6:], root)
        data = prepared.read_bytes()
        name = 'prepared/' + source.stem + '-' + hashlib.sha256(data).hexdigest()[:16] + '.ctex'
        remaps[source.resolve()] = name
        payloads[name] = data
        provenance.append({'source': source.relative_to(folder).as_posix(), 'source_sha256': digest(source),
                           'import_sha256': digest(path), 'prepared': name,
                           'prepared_sha256': hashlib.sha256(data).hexdigest()})
    for path in paths:
        if path.suffix == '.import' or path.resolve() in remaps: continue
        name = path.relative_to(folder).as_posix()
        data = path.read_bytes()
        if path.suffix in TEXT:
            def replace(match):
                value = match[1]
                target = resource_path(value, path, root)
                if target is None: return match[0]
                mapped = remaps.get(target.resolve())
                if mapped is None: return match[0]
                if path.suffix not in ('.json', '.tscn', '.tres'):
                    raise ValueError('Author script/import paths relative to the package at runtime: ' + str(path))
                relative = __import__('posixpath').relpath(mapped, Path(name).parent.as_posix())
                return match[0][0] + relative + match[0][-1]
            text = LITERAL.sub(replace, data.decode('utf-8'))
            # Prepared resource paths are authoritative in an installed folder.
            # Source-editor UIDs must not resolve back into the source project.
            if path.suffix in ('.tscn', '.tres'):
                text = re.sub(r'\s+uid="uid://[^"]+"', '', text)
            data = text.encode('utf-8')
        payloads[name] = data
    if provenance:
        if 'PREPARED_ASSETS.json' in payloads: raise ValueError('Reserved preparation provenance name')
        payloads['PREPARED_ASSETS.json'] = (json.dumps({'schema': 1, 'textures': provenance}, indent=2) + '\n').encode()
    if len(payloads) > 2048 or sum(map(len, payloads.values())) > 256 * 2**20:
        raise ValueError('Prepared package exceeds intake bounds')
    return payloads


def write_zip(path, folder_name, payloads):
    with zipfile.ZipFile(path, 'x', compression=zipfile.ZIP_DEFLATED, allowZip64=False) as output:
        for name, data in sorted(payloads.items()):
            info = zipfile.ZipInfo(folder_name + '/' + name, date_time=(1980, 1, 1, 0, 0, 0))
            info.compress_type = zipfile.ZIP_DEFLATED
            info.external_attr = 0o100644 << 16
            output.writestr(info, data)
    if path.stat().st_size > 64 * 2**20: raise ValueError('Prepared ZIP exceeds intake bound')


def pack(identity, godot):
    closure = package_closure(ROOT, [identity])
    subprocess.run([sys.executable, str(ROOT / 'tools/validate_package.py'), '--godot', godot,
                    *map(str, closure.values())], check=True)
    folder = closure[identity].parent
    if not folder.name.startswith(('addon_', 'tf_')): raise ValueError('Expected prefixed addon folder')
    payloads = prepared_files(ROOT, folder)
    inputs = {name: hashlib.sha256(data).hexdigest() for name, data in sorted(payloads.items())}
    key = hashlib.sha256(json.dumps([inputs, digest(Path(__file__))], sort_keys=True).encode()).hexdigest()
    output = ROOT / '.build/addon_packages'; target = output / key
    receipt_path = target / 'receipt.json'
    if receipt_path.is_file():
        record = json.loads(receipt_path.read_text())
        if record.get('status') == 'Ready' and digest(target / 'addon.zip') == record['outputs']['addon.zip']:
            return target
    allocation = admit(ROOT, report_bytes=32*1024, scratch_bytes=sum(map(len, payloads.values())) + 2*2**20, world_bytes=0)
    output.mkdir(parents=True, exist_ok=True)
    with lease(output / 'packing'):
        if target.exists(): target = output / (key + '-' + str(time.time_ns()))
        target.mkdir(); receipt_path = target / 'receipt.json'
        record = {'status': 'Running', 'identity': key, 'inputs': inputs, 'admission': allocation,
                  'package': identity, 'dependencies': list(closure),
                  'lifecycle': 'Reuse by hash; two ready; older exact receipt-owned ZIPs cold-retained.'}
        try:
            write_zip(target / 'addon.zip', folder.name, payloads)
            if prepared_files(ROOT, folder) != payloads: raise ValueError('Sources changed while packaging')
            record.update(status='Ready', outputs={'addon.zip': digest(target / 'addon.zip')})
        except Exception as error:
            record.update(status='Failed', error=str(error)); raise
        finally:
            record['members'] = {'addon.zip': digest(target / 'addon.zip')} if (target / 'addon.zip').is_file() else {}
            receipt_path.write_text(json.dumps(record, indent=2) + '\n')
        retain_previous(output, target, 'prepared_addon')
    return target


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('action', choices=('files', 'pack'))
    parser.add_argument('packages', nargs='+')
    parser.add_argument('--godot')
    args = parser.parse_args()
    if args.action == 'files':
        print('\n'.join(p.relative_to(ROOT).as_posix() for p in source_files(ROOT, args.packages)))
    else:
        if len(args.packages) != 1: parser.error('Intake ZIPs contain one addon folder; dependencies are separate packages')
        from run import parse_args
        print(pack(args.packages[0], args.godot or parse_args([])[0].godot))


if __name__ == '__main__':
    main()
