# SPDX-License-Identifier: 0BSD
"""Validate manifests and dependency closure with the runtime's canonical parser.

This structural check does not certify licenses, executable trust, headless
behavior or live teardown. Distribution qualification must establish those.
"""
import argparse
import hashlib
import json
from pathlib import Path
import godot_process
import subprocess
import time

from development_storage import admit
from run import ROOT, parse_args
from cleanup_generation_copies import lease
from generate_api_reference import retain_previous
from retained_artifacts import digest


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('manifests', nargs='+', type=Path)
    parser.add_argument('--role', choices=('client', 'server'), default='client')
    parser.add_argument('--godot', default=parse_args([])[0].godot)
    args = parser.parse_args()
    request = {'mode': 'validate', 'role': args.role, 'manifests': [str(path.resolve()) for path in args.manifests]}
    sources = [*args.manifests, *sorted((ROOT / 'addons/tf_runtime').rglob('*.gd')),
               Path(__file__), ROOT / 'tools/generate_api_reference.gd', Path(args.godot)]
    inputs = {str(path.resolve()): digest(path) for path in sources}
    key = hashlib.sha256(json.dumps([request, inputs], sort_keys=True).encode()).hexdigest()
    output = ROOT / '.build/package_validation'
    folder = output / key
    if (folder / 'receipt.json').is_file():
        cached = json.loads((folder / 'receipt.json').read_text(encoding='utf-8'))
        if cached.get('status') == 'Ready' and all((folder / name).is_file() and digest(folder / name) == value for name, value in cached['outputs'].items()):
            print(folder); return 0
    allocation = admit(ROOT, report_bytes=32*1024, scratch_bytes=8*2**20, world_bytes=0)
    output.mkdir(parents=True, exist_ok=True)
    with lease(output / 'validation'):
        if folder.exists(): folder = output / (key + '-' + str(time.time_ns()))
        folder.mkdir()
        (folder / 'request.json').write_text(json.dumps(request), encoding='utf-8')
        command = [str(args.godot), '--headless', '--path', str(ROOT), '--log-file', str(folder / 'engine.log'),
                   '--script', 'res://tools/generate_api_reference.gd', '--', str(folder / 'request.json'), str(folder / 'result.json')]
        receipt = {'status': 'Running', 'command': command, 'admission': allocation, 'inputs': inputs,
                   'scope': 'Runtime manifest parser and dependency graph; no package entry executed.',
                   'lifecycle': 'Reuse by hash; two ready generations; older receipt-owned files verified and cold-retained.'}
        try:
            with (folder / 'console.log').open('w', encoding='utf-8') as log:
                result = godot_process.run(command, stdout=log, stderr=subprocess.STDOUT, timeout=120)
            receipt['exit_code'] = result.returncode
            content = (folder / 'console.log').read_text(encoding='utf-8')
            if result.returncode or any(marker in content for marker in ('SCRIPT ERROR:', 'ERROR:', 'WARNING:')):
                raise ValueError('Manifest validation failed: ' + str(folder / 'console.log'))
            if any(digest(Path(path)) != value for path, value in inputs.items()): raise ValueError('Inputs changed during validation')
            receipt.update(status='Ready', outputs={'result.json': digest(folder / 'result.json')})
        except Exception as error:
            receipt.update(status='Failed', error=str(error)); raise
        finally:
            receipt['members'] = {name: digest(folder / name) for name in ('request.json', 'result.json', 'engine.log', 'console.log') if (folder / name).is_file()}
            (folder / 'receipt.json').write_text(json.dumps(receipt, indent=2), encoding='utf-8')
        retain_previous(output, folder, 'package_validation')
    print(folder)
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
