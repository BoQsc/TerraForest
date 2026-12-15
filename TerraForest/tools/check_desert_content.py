# SPDX-License-Identifier: 0BSD
"""Bounded offline desert asset bake and in-memory lifecycle check; no worlds/export.

Uses one existing checkout and native binaries. Reports retain two ready generations
with receipt-owned cold archival. Prepared meshes are original versioned source
assets, not developer captures. This launcher never starts ordinary gameplay.
"""
import argparse
import json
from pathlib import Path
import godot_process
import subprocess
import time

from cleanup_generation_copies import lease
from development_storage import admit
from generate_api_reference import retain_previous
from retained_artifacts import digest
from run import ROOT, parse_args


def source_inputs(engine):
    paths = [*sorted((ROOT/'authoring/desert_content').rglob('*')), *sorted((ROOT/'addons/addon_desert_content').rglob('*')),
             *sorted((ROOT/'addons/tf_runtime').rglob('*.gd')),
             *sorted((ROOT/'addons/tf_content').glob('*.gd')),
             *sorted((ROOT/'addons').glob('*/bin/*.dll')),
             *sorted((ROOT/'addons').glob('*/*.gdextension')),
             ROOT/'addons/tf_runtime/module.json', ROOT/'addons/tf_content/module.json',
             ROOT/'tests/desert_content.gd', ROOT/'tests/desert_content.gd.uid',
             Path(__file__), Path(engine)]
    return {str(p.relative_to(ROOT)) if p.is_relative_to(ROOT) else str(p): digest(p)
            for p in paths if p.is_file()}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--bake', action='store_true')
    parser.add_argument('--deadwood-only', action='store_true', help='With --bake, preserve accepted shrub, rock and prepared textures byte-for-byte')
    parser.add_argument('--godot', default=parse_args([])[0].godot)
    args = parser.parse_args()
    base = ROOT / 'reports/desert_content'
    inputs = source_inputs(args.godot)
    for path in sorted(base.glob('*/receipt.json'), reverse=True):
        prior = json.loads(path.read_text(encoding='utf-8'))
        if (prior.get('status') == 'Ready' and prior.get('inputs') == inputs
                and prior.get('bake') == args.bake and prior.get('deadwood_only', False) == args.deadwood_only and prior.get('outputs')
                and all((path.parent/name).is_file() and digest(path.parent/name) == value
                        for name, value in prior['outputs'].items())):
            print(path.parent)
            return 0
    admission = admit(ROOT, report_bytes=512*1024, scratch_bytes=0, world_bytes=0)
    base.mkdir(parents=True, exist_ok=True)
    with lease(base / 'check'):
        folder = base / str(time.time_ns())
        folder.mkdir(parents=True)
        receipt = {'status': 'Running', 'admission': admission, 'inputs_before': inputs,
                   'bake': args.bake, 'deadwood_only': args.deadwood_only, 'commands': [],
                   'scope': 'Original authoring prototype; no saved world, scatter, real-scene or performance qualification.',
                   'lifecycle': 'Two ready generations; receipt-owned verified cold archival; preserve failed attempts.'}
        try:
            scripts = ['authoring/desert_content/build_assets.gd'] if args.bake else []
            scripts += ['tests/desert_content.gd']
            for index, script in enumerate(scripts):
                command = [str(args.godot), '--headless', '--path', str(ROOT),
                           '--log-file', str(folder/f'engine_{index}.log'), '--script', 'res://'+script]
                if args.deadwood_only and 'build_assets' in script:
                    command += ['--', '--deadwood-only']
                receipt['commands'].append(command)
                with (folder/f'console_{index}.log').open('w', encoding='utf-8') as log:
                    result = godot_process.run(command, stdout=log, stderr=subprocess.STDOUT, timeout=60)
                text = (folder/f'console_{index}.log').read_text(encoding='utf-8')
                if result.returncode or any(marker in text for marker in ('SCRIPT ERROR:', 'ERROR:', 'WARNING:')):
                    raise ValueError(f'Strict script check failed: {folder/f"console_{index}.log"}')
                required = 'DESERT ASSETS BAKED' if 'build_assets' in script else 'failures;'
                if required not in text: raise ValueError('Missing completion marker: '+script)
            assets = sorted((ROOT/'addons/addon_desert_content/models').glob('*.tres'))
            if len(assets) != 3 or sum(p.stat().st_size for p in assets) > 256*1024:
                raise ValueError('Prepared source asset allocation exceeds declared bound')
            textures = sorted((ROOT/'addons/addon_desert_content/textures').glob('*.res'))
            if len(textures) != 2 or sum(p.stat().st_size for p in textures) > 512*1024:
                raise ValueError('Prepared texture allocation exceeds declared bound')
            receipt['texture_bytes'] = sum(p.stat().st_size for p in textures)
            after = source_inputs(args.godot)
            for name, value in inputs.items():
                generated = args.bake and (name.endswith('.gd.uid') or Path(name).as_posix().startswith(('addons/addon_desert_content/models/', 'addons/addon_desert_content/textures/')))
                if args.deadwood_only:
                    generated = args.bake and Path(name).as_posix() == 'addons/addon_desert_content/models/deadwood.tres'
                if not generated and after.get(name) != value:
                    raise ValueError('Input changed during qualification: '+name)
            receipt['inputs'] = after
            receipt['asset_bytes'] = sum(p.stat().st_size for p in assets)
            receipt['status'] = 'Ready'
        except Exception as error:
            receipt.update(status='Failed', error=str(error))
            raise
        finally:
            receipt['members'] = {p.name: digest(p) for p in folder.iterdir() if p.is_file()}
            receipt['outputs'] = dict(receipt['members'])
            (folder/'receipt.json').write_text(json.dumps(receipt, indent=2)+'\n', encoding='utf-8')
        retain_previous(base, folder, 'desert_content')
    print(folder)
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
