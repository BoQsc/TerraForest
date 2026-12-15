# SPDX-License-Identifier: 0BSD
"""Prepare one bounded current-content PCK for the existing release engine.

No installed export or save is replaced. A hash receipt owns the generated pack
and adjacent DLLs in the existing native cache; reuse it while inputs match.
"""
import argparse
import contextlib
import datetime
import json
import os
from pathlib import Path
import shutil
import godot_process
import subprocess
import time

import build_native
import development_storage
from retained_artifacts import digest
from run_walking_lab import ROOT, identity
from runtime_slot import RuntimeSlot, runtime_processes


def package_limits():
    limits = dict(development_storage.LIMITS)
    # Do not add the allowance twice when an investigation caller already set it.
    limits['reports'] = 4*2**30+64*2**20
    return limits


def package_inputs():
    paths = subprocess.check_output(['git','ls-files','--cached','--others','--exclude-standard','-z'],cwd=ROOT).decode().split('\0')
    excluded = {'reports','.build','.godot','dist','docs','issues','authoring','tests','tools'}
    selected = {name for name in paths if name and Path(name).parts[0] not in excluded
                and 'native' not in Path(name).parts and Path(name).suffix not in {'.cpp','.h','.hpp'}
                and (ROOT/name).is_file()}
    selected.update(name for name in identity() if name.startswith('tests/'))
    selected.update(['export_presets.cfg','tools/water_release_export.gd','tools/performance_release_entry.gd'])
    return {name:digest(ROOT/name) for name in sorted(selected) if (ROOT/name).is_file()}


def prepare(editor):
    template = ROOT/'dist/TerraForest.exe'
    stage = ROOT/'.build/native/runtime_engine'/digest(template)
    engine = stage/'TerraForestSource.exe'
    if not engine.is_file() or digest(engine) != digest(template):
        raise ValueError('Prepare the admitted hash-matching engine fixture first')
    deadline = time.monotonic()+240
    while runtime_processes():
        if time.monotonic() >= deadline:
            raise RuntimeError('Another engine/build still owns the runtime')
        time.sleep(1)
    with RuntimeSlot(ROOT, exclusive=True), build_native.build_lease():
        if runtime_processes():
            raise RuntimeError('Runtime became busy before preparation')
        limits = package_limits()
        pack_limit = 1024*2**20
        native = sorted((ROOT/'addons').glob('*/bin/*.dll'))
        planned = pack_limit+sum(p.stat().st_size for p in native)+2*2**20
        reserved = dict(limits)
        reserved['compiler_cache'] -= planned
        admission = development_storage.admit(ROOT, report_bytes=2*2**20, world_bytes=0, limits=reserved)
        development_storage.require_free_space(ROOT, planned+2**20)
        stamp = datetime.datetime.now(datetime.timezone.utc).strftime('%Y%m%dT%H%M%S%fZ')
        folder = ROOT/'reports/performance_runtime'/stamp
        folder.mkdir(parents=True)
        receipt = folder/'run.json'
        record = dict(stage=str(stage), admission=admission, planned_native_cache_bytes=planned,
                      lifecycle='One hash-addressed current package; reuse matching inputs. Keep at most two ordinary ready packages. Generated package/DLLs are disposable only through this named receipt after engine exit; preserve logs and hashes.',
                      builds=[], passed=False)
        receipt.write_text(json.dumps(record, indent=2)+'\n')
        try:
            with (folder/'native.log').open('w', encoding='utf-8') as log:
                for addon in build_native.ADDONS:
                    for target in ('template_debug','template_release'):
                        with contextlib.redirect_stdout(log):
                            fresh = build_native.build(target, addon, check_only=True)
                            if not fresh:
                                build_native.build(target, addon)
                        if not fresh:
                            record['builds'].append([addon,target])
            # Native hashes are part of the prepared-mesh identity. Refresh the
            # bounded derived artifact after builds and before freezing inputs;
            # otherwise a successful native edit necessarily fails the export gate.
            development_storage.require_free_space(ROOT, 32*2**20)
            with (folder/'render_bake.log').open('w',encoding='utf-8') as log:
                baked=godot_process.run([str(editor),'--headless','--path',str(ROOT),
                    '--log-file',str(folder/'render_bake.engine.log'),
                    '--script','res://tools/ensure_render_bake.gd'],cwd=ROOT,
                    stdout=log,stderr=subprocess.STDOUT,timeout=120)
            bake_text=(folder/'render_bake.log').read_text(encoding='utf-8',errors='replace')
            record['render_bake_preparation']={'exit_code':baked.returncode,
                'log_sha256':digest(folder/'render_bake.log'),
                'planned_regenerable_asset_bytes':32*2**20}
            if baked.returncode or 'RENDER_BAKE current=true' not in bake_text or 'ERROR:' in bake_text:
                raise RuntimeError('Render bake preparation failed; inspect '+str(folder/'render_bake.log'))
            before = identity()
            inputs = package_inputs()
            index = stage/'package.json'
            if index.is_file():
                prior = json.loads(index.read_text(encoding='utf-8'))
                if (prior.get('passed') and prior.get('input_identity') == inputs and
                    prior.get('engine_sha256') == digest(engine) and
                    engine.with_suffix('.pck').is_file() and prior.get('pack_sha256') == digest(engine.with_suffix('.pck')) and
                    all((stage/name).is_file() and digest(stage/name)==sha for name,sha in prior.get('native',{}).items())):
                    record.update(passed=True,reused_receipt=str(index),pack_sha256=prior['pack_sha256'])
                    print('PERFORMANCE_RUNTIME_REUSED '+str(engine),flush=True)
                    return engine
            files = sorted({p for p in before if p.startswith('tests/') and not p.endswith('.uid')} |
                           {'tests/static_placements.gd'})
            manifest = folder/'harness_files.json'
            manifest.write_text(json.dumps(['res://'+p for p in files]))
            pack = engine.with_suffix('.pck')
            pending = stage/'TerraForestSource.pending.pck'
            record.update(source=before, input_identity=inputs, engine_sha256=digest(engine), harness_files=files,
                          export_plugin_sha256=digest(ROOT/'tools/water_release_export.gd'),
                          harness_entry_sha256=digest(ROOT/'tools/performance_release_entry.gd'))
            receipt.write_text(json.dumps(record, indent=2)+'\n')
            env = dict(os.environ, TERRAFOREST_PERFORMANCE_PACK=str(pending),
                       TERRAFOREST_PERFORMANCE_FILES=str(manifest))
            with (folder/'export.log').open('w', encoding='utf-8') as log:
                godot_process.run([str(editor),'--headless','--path',str(ROOT),'--export-pack',
                                'Windows Desktop',str(pending)], cwd=ROOT, env=env,
                               stdout=log, stderr=subprocess.STDOUT, timeout=300, check=True)
            text = (folder/'export.log').read_text(encoding='utf-8', errors='replace')
            if 'ERROR:' in text or 'PERFORMANCE_RELEASE_HARNESS_FILES' not in text or 'PERFORMANCE_RELEASE_MAIN_SCENE' not in text:
                raise RuntimeError('Current package export failed; inspect '+str(folder/'export.log'))
            if pending.stat().st_size > pack_limit:
                raise RuntimeError('Package exceeded its admitted 1 GiB ceiling')
            if before != identity() or inputs != package_inputs():
                raise RuntimeError('Runtime source changed while packaging; preserve failed receipt')
            record['native'] = {}
            for source in native:
                destination = stage/source.relative_to(ROOT)
                destination.parent.mkdir(parents=True, exist_ok=True)
                shutil.copyfile(source, destination)
                sha = digest(source)
                if digest(destination) != sha:
                    raise RuntimeError('Native copy identity changed')
                record['native'][source.relative_to(ROOT).as_posix()] = sha
            pending.replace(pack)
            record.update(pack_sha256=digest(pack), pack_bytes=pack.stat().st_size, passed=True)
            (stage/'package.json').write_text(json.dumps(record, indent=2)+'\n')
            print('PERFORMANCE_RUNTIME_READY '+str(engine), flush=True)
        finally:
            receipt.write_text(json.dumps(record, indent=2)+'\n')
            print('PERFORMANCE_RUNTIME_RECEIPT '+str(receipt), flush=True)
    return engine


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--godot', required=True)
    prepare(Path(parser.parse_args().godot).resolve())
