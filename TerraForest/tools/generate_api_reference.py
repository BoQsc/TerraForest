# SPDX-License-Identifier: 0BSD
"""Automatically derive API JSON and Markdown from installed package sources.

Outputs are ignored, identity-bound build artifacts. Keep two ready generations;
older exact receipt-owned outputs are verified and cold-retained after exit.
"""
import argparse
import hashlib
import json
import re
from pathlib import Path
import godot_process
import subprocess
import time

from cleanup_generation_copies import lease
from development_storage import admit
from retained_artifacts import Store, archive, confined, digest, retire

ROOT = Path(__file__).resolve().parents[1]
OUTPUT = ROOT / '.build/api_reference'
MAX_OUTPUT = 16 * 2**20


def source_closure(root, manifests):
    """Discover definitions from packages and actual bound hosts, not API lists.

    Literal resource dependencies include script inheritance, preloads, local
    helper/scene scripts and explicit lazy loads. Dynamic provider objects remain
    inspectable at runtime through the same reflection model.
    """
    root = root.resolve()
    pending = {p.resolve() for manifest in manifests for p in manifest.parent.rglob('*.gd')}
    # The existing host-binding call identifies a real consumer automatically;
    # no central domain, service, component or member inventory is maintained.
    for folder in ('addons', 'demo'):
        for path in (root / folder).rglob('*.gd'):
            if re.search(r'\.bind_scene\(\s*self\s*\)', path.read_text(encoding='utf-8')):
                pending.add(path.resolve())
    resources = set()
    literal = re.compile(r'''["']([^"'\r\n]+\.(?:gd|tscn|tres))["']''')
    while pending:
        path = pending.pop()
        if path in resources: continue
        if len(resources) >= 4096: raise ValueError('API source dependency limit')
        resources.add(path)
        for name in literal.findall(path.read_text(encoding='utf-8')):
            candidate = (root / name[6:] if name.startswith('res://') else path.parent / name).resolve()
            if not candidate.is_relative_to(root): continue
            if candidate.relative_to(root).parts[0] in ('tests', 'reports', '.build', '.godot'): continue
            if candidate.is_file(): pending.add(candidate)
    return sorted(p for p in resources if p.suffix == '.gd'), sorted(resources)


def identity(root=ROOT, engine=None):
    """Actual package/host source closure and bindings; no API-member allowlist."""
    manifests = sorted((root / 'addons').glob('*/module.json'))
    scripts, resources = source_closure(root, manifests)
    headers = sorted({p for manifest in manifests for p in (manifest.parent / 'api').rglob('*.hpp')})
    extensions = sorted((root / 'addons').glob('*/*.gdextension'))
    native = sorted({p for extension in extensions for p in extension.parent.glob('bin/*') if p.is_file()})
    sidecars = [Path(str(path) + '.uid') for path in scripts + extensions if Path(str(path) + '.uid').is_file()]
    paths = sorted(set(manifests + resources + headers + extensions + native + sidecars + [
        root / 'tools/generate_api_reference.gd', root / 'tools/generate_api_reference.py']))
    sources = {p.relative_to(root).as_posix(): digest(p) for p in paths}
    engine_record = {'path': str(Path(engine).resolve()), 'sha256': digest(Path(engine))} if engine else {}
    record = {'schema': 1, 'sources': sources, 'engine': engine_record}
    key = hashlib.sha256(json.dumps(record, sort_keys=True).encode()).hexdigest()
    request = {'mode': 'reference', 'manifests': ['res://' + p.relative_to(root).as_posix() for p in manifests],
               'scripts': ['res://' + p.relative_to(root).as_posix() for p in scripts],
               'extensions': ['res://' + p.relative_to(root).as_posix() for p in extensions],
               'headers': [{'path': p.relative_to(root).as_posix(), 'sha256': digest(p),
                            'source': p.read_text(encoding='utf-8')} for p in headers]}
    return key, record, request


def valid_generation(folder, key, inputs):
    try:
        receipt = json.loads((folder / 'receipt.json').read_text(encoding='utf-8'))
        if receipt['status'] != 'Ready' or receipt['identity'] != key or receipt['inputs'] != inputs:
            return False
        return bool(receipt['outputs']) and all(
            name in ('api.json', 'reference.md') and (folder / name).is_file()
            and digest(folder / name) == expected for name, expected in receipt['outputs'].items()
        ) and set(receipt['outputs']) == {'api.json', 'reference.md'}
    except (OSError, ValueError, KeyError, TypeError):
        return False


def reference(model):
    """Render the canonical model; signatures are never declared again here."""
    lines = ['# Generated API reference', '',
             'Derived from code and bindings. Internal members are discoverable but have no stability promise.',
             'Discovery does not grant multiplayer authority. Edit defining sources; this file is regenerated.', '']
    types = model.get('types', {})

    def type_name(value):
        return value.get('class_name') or types.get(str(value.get('type', 0)), str(value.get('type', 'Variant')))

    for contract in model['scripts'] + model['native']:
        lines += ['## ' + contract.get('path', contract.get('name', '')), '', 'Base: `' + contract['base'] + '`', '']
        if contract.get('base_script'):
            lines += ['Script base: `' + contract['base_script']['path'] + '`', '']
        for comment in contract.get('comments', []):
            lines += [comment['text'], '']
        for method in contract['methods']:
            args = ', '.join(str(a['name']) + ': ' + type_name(a) for a in method.get('args', []))
            lines += ['- `' + method['name'] + '(' + args + ') -> ' + type_name(method.get('return', {}))
                      + '` (' + method['stability'] + ')']
        for category in ('properties', 'signals'):
            for member in contract[category]:
                lines += ['- ' + category.rstrip('s').capitalize() + ': `' + member['name'] + '`']
        for name, value in sorted(contract.get('constants', {}).items()):
            lines += ['- Constant: `' + name + ' = ' + json.dumps(value, ensure_ascii=False, sort_keys=True) + '`']
        lines.append('')
    for header in model['headers']:
        lines += ['## ' + header['path'], '', 'Compile-time C++ contract (not a reflected runtime object).',
                  '', '```cpp', header['source'].rstrip(), '```', '']
    return '\n'.join(lines)


def retain_previous(output, keep, family='api_reference'):
    ready = []
    for receipt_path in output.glob('*/receipt.json'):
        receipt = json.loads(receipt_path.read_text(encoding='utf-8'))
        folder = receipt_path.parent
        if receipt.get('status') == 'Ready' and receipt.get('outputs') and all((folder / name).is_file() for name in receipt['outputs']):
            ready.append((receipt_path.stat().st_mtime_ns, folder, receipt))
    ready.sort(reverse=True)
    protected = {keep}
    # Keep the new generation and the newest earlier generation.
    previous = [item for item in ready if item[1] != keep]
    if previous: protected.add(previous[0][1])
    store = None
    for _, folder, receipt in ready:
        if folder in protected or (folder / '.retain').exists() or (folder / 'RETAIN_READY').exists(): continue
        confined(folder, output)
        if not all(digest(confined(folder / name, folder)) == expected for name, expected in receipt['outputs'].items()):
            raise ValueError('Changed API evidence retained for inspection: ' + str(folder))
        ownership = receipt.get('members', receipt['outputs'])
        members = ['receipt.json', *ownership]
        for name, expected in ownership.items():
            path = confined(folder / name, folder)
            if digest(path) != expected: raise ValueError('Changed API artifact retained: ' + str(path))
        if store is None: store = Store(ROOT / 'reports/retained_artifacts/chunks')
        manifest = folder / 'retained.archive.json'
        record = archive(folder, members, manifest, store, {'family': family, 'receipt': digest(folder / 'receipt.json')})
        retire(record, store, folder, keep=('receipt.json',))


def ensure(engine, check=False):
    key, inputs, request = identity(engine=engine)
    folder = OUTPUT / key
    if (OUTPUT / 'current.json').is_file():
        current = json.loads((OUTPUT / 'current.json').read_text(encoding='utf-8'))
        name = current.get('folder', '')
        if current.get('identity') == key and re.fullmatch(r'[0-9a-f]{64}(?:-[0-9]+)?', name):
            candidate = OUTPUT / name
            if valid_generation(candidate, key, inputs): return candidate
    if valid_generation(folder, key, inputs): return folder
    if check: raise ValueError('API reference missing, stale or mismatched; source preparation must regenerate it')
    allocation = admit(ROOT, report_bytes=32*1024, scratch_bytes=MAX_OUTPUT, world_bytes=0)
    OUTPUT.mkdir(parents=True, exist_ok=True)
    with lease(OUTPUT / 'generation.lock'):
        if valid_generation(folder, key, inputs): return folder
        # Never overwrite failed or modified evidence of this identity.
        if folder.exists():
            folder = OUTPUT / (key + '-' + str(time.time_ns()))
        folder.mkdir()
        (folder / 'request.json').write_text(json.dumps(request), encoding='utf-8')
        receipt = {'status': 'Running', 'identity': key, 'inputs': inputs, 'admission': allocation,
                   'lifecycle': 'Two ready, older exact receipt-owned artifacts cold-retained; failed evidence preserved.'}
        receipt_path = folder / 'receipt.json'
        receipt_path.write_text(json.dumps(receipt, indent=2), encoding='utf-8')
        command = [str(engine), '--headless', '--path', str(ROOT), '--log-file', str(folder / 'engine.log'),
                   '--script', 'res://tools/generate_api_reference.gd', '--', str(folder / 'request.json'), str(folder / 'api.json')]
        try:
            with (folder / 'console.log').open('w', encoding='utf-8') as log:
                process = godot_process.run(command, stdout=log, stderr=subprocess.STDOUT, timeout=180)
            log_text = (folder / 'console.log').read_text(encoding='utf-8')
            if process.returncode or any(marker in log_text for marker in ('SCRIPT ERROR:', 'ERROR:', 'WARNING:')):
                raise ValueError('API extraction failed: ' + str(folder / 'console.log'))
            model = json.loads((folder / 'api.json').read_text(encoding='utf-8'))
            if model['errors'] or identity(engine=engine)[0] != key: raise ValueError('Invalid extraction or source changed during generation')
            model['identity'] = key; model['inputs'] = inputs
            (folder / 'api.json').write_text(json.dumps(model, indent=2), encoding='utf-8')
            (folder / 'reference.md').write_text(reference(model), encoding='utf-8')
            if sum(p.stat().st_size for p in folder.iterdir() if p.is_file()) > MAX_OUTPUT: raise ValueError('API output exceeded its admitted bound')
            receipt.update(status='Ready', outputs={name: digest(folder / name) for name in ('api.json', 'reference.md')})
        except Exception as error:
            receipt.update(status='Failed', error=str(error)); raise
        finally:
            receipt['members'] = {name: digest(folder / name) for name in
                                  ('request.json', 'api.json', 'reference.md', 'engine.log', 'console.log')
                                  if (folder / name).is_file()}
            receipt_path.write_text(json.dumps(receipt, indent=2), encoding='utf-8')
        retain_previous(OUTPUT, folder)
        (OUTPUT / 'current.json').write_text(json.dumps({'folder': folder.name, 'identity': key}), encoding='utf-8')
    return folder


def main():
    from run import parse_args
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--godot', default=parse_args([])[0].godot)
    parser.add_argument('--check', action='store_true')
    args = parser.parse_args()
    print(ensure(args.godot, args.check))


if __name__ == '__main__':
    main()
