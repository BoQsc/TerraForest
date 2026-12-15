# SPDX-License-Identifier: 0BSD
"""Compile all managed project GDScripts without executing their test bodies."""
import argparse
import hashlib
import json
import re
import godot_process
import subprocess
from pathlib import Path
import time

from development_storage import admit
from retained_artifacts import Store, archive, retire
from run import ROOT, parse_args
from resource_limits import ResourceMonitor

MAX_SCRIPTS = 4096


def scripts(root):
    """Follow Godot's source boundaries; never traverse links or nested projects."""
    root = Path(root).resolve()
    pending = [root]
    found = []
    while pending:
        folder = pending.pop()
        for path in sorted(folder.iterdir()):
            if path.is_symlink() or path.is_junction():
                continue
            if path.is_dir():
                if (path.name.startswith('.') or (path / '.gdignore').exists() or
                        (path / 'project.godot').exists()):
                    continue
                pending.append(path)
            elif path.suffix.lower() == '.gd':
                found.append(path)
                if len(found) > MAX_SCRIPTS:
                    raise ValueError('Project compilation exceeds4096 scripts')
    return sorted(found)


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def inputs(engine):
    paths = scripts(ROOT)
    values = {path.relative_to(ROOT).as_posix(): sha(path) for path in paths}
    metadata = {
        'scripts': values,
        'engine': sha(Path(engine)),
        'project': sha(ROOT/'project.godot'),
        'uids': {str(path.relative_to(ROOT))+'.uid': sha(Path(str(path)+'.uid'))
                 for path in paths if Path(str(path)+'.uid').is_file()},
        'compiler': sha(Path(__file__)),
        'native': {path.relative_to(ROOT).as_posix(): sha(path)
                   for path in sorted((ROOT / 'addons').glob('*/bin/*.dll'))},
    }
    return hashlib.sha256(json.dumps(metadata, sort_keys=True).encode()).hexdigest(), metadata


def check(engine):
    key, source = inputs(engine)
    output = ROOT / 'reports/project_script_compilation'
    current = output / key
    store = Store(ROOT / 'reports/retained_artifacts/chunks')
    folder = current if not current.exists() else output / (key + '-' + str(time.time_ns()))
    request = {'mode':'compile', 'scripts':['res://' + name for name in source['scripts']]}
    # Input identity + bounded compiler result and512KiB diagnostics, no worlds.
    planned = (len(json.dumps(source).encode()) + len(json.dumps(request).encode()) +
               sum(len(name.encode()) + 96 for name in source['scripts']) + 512 * 1024)
    allocation = admit(ROOT, report_bytes=planned, scratch_bytes=0, world_bytes=0)
    folder.mkdir(parents=True)
    (folder / 'inputs.json').write_text(json.dumps(source, sort_keys=True))
    (folder / 'request.json').write_text(json.dumps(request))
    command = [str(engine), '--headless', '--path', str(ROOT), '--log-file', str(folder / 'engine.log'),
               '--script', 'res://tools/generate_api_reference.gd', '--',
               str(folder / 'request.json'), str(folder / 'compilation.json')]
    result = {'timed_out':False, 'output_limit_exceeded':False}
    with (folder/'console.log').open('w', encoding='utf-8') as log:
        process = godot_process.start(command, cwd=ROOT, stdout=log, stderr=subprocess.STDOUT,
                                   creationflags=getattr(subprocess, 'CREATE_NO_WINDOW', 0))
        result['private_desktop'] = getattr(process, 'private_desktop', False) is True
        monitor = ResourceMonitor(process.pid)
        deadline = time.monotonic() + 180
        try:
            while process.poll() is None:
                monitor.sample()
                if time.monotonic() >= deadline:
                    result['timed_out'] = True
                    process.kill()
                    break
                if sum((folder/name).stat().st_size for name in ['console.log','engine.log']
                       if (folder/name).exists()) > 512*1024:
                    result['output_limit_exceeded'] = True
                    process.kill()
                    break
                try:
                    process.wait(timeout=0.2)
                except subprocess.TimeoutExpired:
                    pass
            result['exit_code'] = process.wait()
        finally:
            if process.poll() is None:
                process.kill()
                process.wait()
            result['resources'] = monitor.report()
            monitor.close()
    diagnostic_text = '\n'.join((folder/name).read_text(errors='replace')
                                for name in ['console.log','engine.log'] if (folder/name).exists())
    result['diagnostics'] = sorted(set(re.findall(
        r'(?m)^\s*(?:SCRIPT ERROR:|ERROR:|FAIL\b|WARNING: .*ObjectDB.*leaked)[^\r\n]*', diagnostic_text)))
    result['passed'] = (result['exit_code']==0 and not result['timed_out'] and
                        not result['output_limit_exceeded'] and not result['diagnostics'] and
                        not result['resources'].get('exceeded',False))
    model = json.loads((folder / 'compilation.json').read_text()) if (folder / 'compilation.json').exists() else {}
    unchanged = inputs(engine)[0] == key
    errors = model.get('errors', [])
    checked = len(model.get('scripts', []))
    passed = result['passed'] and unchanged and not errors and checked == len(source['scripts'])
    record = {'result':'Passed for stated scope' if passed else 'Failed', 'identity':key,
              'admission':allocation, 'scripts':len(source['scripts']), 'compiled':checked,
              'errors':errors, 'runtime':result, 'inputs_unchanged':unchanged,
              'scope':'All managed on-disk GDScripts, including tests; standard .gdignore/hidden/link/nested-project boundaries. Native Godot compiler, not source heuristics. No test body or world execution.',
              'lifecycle':'Fresh compiler process per invocation against existing sources; exact script/native/config/UID identities, request, output and logs cold-retained after exit. Keep at most two ordinary ready passing summaries; failed evidence retained.'}
    members = [path.relative_to(folder).as_posix() for path in folder.rglob('*') if path.is_file()]
    retained = archive(folder, members, folder / 'details.archive.json', store,
                       {'family':'project_script_compilation','purpose':'Exact source identity and engine compiler output, including failures'})
    retire(retained, store, folder)
    (folder / 'run.json').write_text(json.dumps(record, separators=(',', ':')) + '\n')
    ready = sorted((path for path in output.iterdir() if (path/'run.json').is_file() and
                    json.loads((path/'run.json').read_text()).get('result') == 'Passed for stated scope'),
                   key=lambda path: (path/'run.json').stat().st_mtime_ns, reverse=True)
    for old in ready[2:]:
        if (old/'.retain').exists() or (old/'RETAIN_READY').exists():
            continue
        item = archive(old, ['run.json'], old/'summary.archive.json', store,
                       {'family':'project_script_compilation','purpose':'Older receipt-owned passing summary; inputs/logs already cold'})
        retire(item, store, old)
    if not passed:
        raise ValueError('Project script compilation failed: ' + str(folder/'run.json'))
    return folder


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--godot', default=parse_args([])[0].godot)
    args = parser.parse_args()
    print(check(args.godot))


if __name__ == '__main__':
    main()
