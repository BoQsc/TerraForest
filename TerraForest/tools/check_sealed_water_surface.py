# SPDX-License-Identifier: 0BSD
"""Compare water-first shared terrain reconstruction with the authoritative field."""
from datetime import datetime, timezone
import hashlib
import json
import os
from pathlib import Path
import subprocess

from bootstrap_native import ROOT, CACHE, bootstrap
from development_storage import admit
from build_native import build_lease


def main():
    admission = admit(ROOT, report_bytes=64*1024, scratch_bytes=16*1024*1024, world_bytes=0)
    stamp = datetime.now(timezone.utc).strftime('%Y%m%dT%H%M%S%fZ')
    folder = ROOT/'reports/sealed_water_surface'/stamp
    scratch = ROOT/'.build/sealed_water_surface'/stamp
    folder.mkdir(parents=True)
    scratch.mkdir(parents=True)
    native = ROOT/'addons/volumetric_terrain/native'
    source = ROOT/'tests/native/sealed_water_surface_probe.cpp'
    files = [source, Path(__file__), native/'core.cpp', *native.glob('*.h'), *native.glob('*.hpp'),
             *list((ROOT/'addons/world_runtime/native').glob('*.hpp'))]
    record = {'admission': admission, 'sources': {
        p.relative_to(ROOT).as_posix(): hashlib.sha256(p.read_bytes()).hexdigest() for p in files},
        'lifecycle': 'Retain compact logs and source identities. After exit, remove only receipt-owned rebuildable executables and compiler sidecars; no saves or fixtures are created.',
        'variants': []}
    toolchain = bootstrap()
    env = os.environ.copy()
    env['ZIG_GLOBAL_CACHE_DIR'] = str(CACHE/'zig-global-cache')
    env['ZIG_LOCAL_CACHE_DIR'] = str(ROOT/'.build/zig-local-cache')
    with build_lease():
        for name, optimization in [('debug', '-O2'), ('release', '-O3')]:
            executable = scratch/(name+'.exe')
            command = [toolchain['zig'], 'c++', '-target', 'x86_64-windows-gnu', '-std=c++17',
                       optimization, '-fno-exceptions', '-fno-sanitize=undefined', '-ffp-contract=off',
                       '-DTERRAFOREST_TYPED_BRIDGE', '-I', str(native), str(source),
                       str(native/'core.cpp'), '-o', str(executable)]
            with (folder/(name+'-compile.log')).open('w') as log:
                compiled = subprocess.run(command, env=env, stdout=log, stderr=subprocess.STDOUT, timeout=180)
            result = {'variant': name, 'compile_exit': compiled.returncode, 'command': command}
            if not compiled.returncode:
                with (folder/(name+'.log')).open('w') as log:
                    run = subprocess.run([str(executable)], stdout=log, stderr=subprocess.STDOUT, timeout=120)
                result['exit'] = run.returncode
            record['variants'].append(result)
    owned = list(scratch.iterdir())
    record['retired_build_files'] = {p.name: {'bytes': p.stat().st_size,
        'sha256': hashlib.sha256(p.read_bytes()).hexdigest()} for p in owned if p.is_file()}
    (folder/'run.json').write_text(json.dumps(record, indent=2)+'\n')
    for p in owned:
        if p.is_file() and p.resolve().parent == scratch.resolve():
            expected = record['retired_build_files'][p.name]['sha256']
            if hashlib.sha256(p.read_bytes()).hexdigest() != expected:
                raise RuntimeError('Owned build file changed before retirement')
            p.unlink()
    scratch.rmdir()
    passed = all(v.get('exit') == 0 and v['compile_exit'] == 0 for v in record['variants'])
    print(json.dumps({'passed': passed, 'report': str(folder/'run.json')}), flush=True)
    return 0 if passed else 1


if __name__ == '__main__':
    raise SystemExit(main())
