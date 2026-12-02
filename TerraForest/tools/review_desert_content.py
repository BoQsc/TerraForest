# SPDX-License-Identifier: 0BSD
"""Isolated rendered desert review and paired native-batch measurements.

Admit 768 KiB preview or 1280 KiB full reports, zero scratch/worlds before output.
Four JPEGs <=128 KiB each and timing JSON <=384 KiB,
bounded timing JSON and logs. Existing receipt retention keeps two ready runs;
older evidence is verified and cold-archived. No source assets or engine are built.
"""
import argparse
import json
from pathlib import Path
import subprocess
import time

from check_desert_content import source_inputs
from cleanup_generation_copies import lease
from development_storage import admit
from generate_api_reference import retain_previous
from isolated_render_process import IsolatedRenderProcess
from resource_limits import ResourceMonitor
from retained_artifacts import digest
from run import ROOT, parse_args
from run_vegetation_lab import active_render_jobs


def inputs(engine):
    result = source_inputs(engine)
    for path in [Path(__file__), ROOT/'tools/analyze_desert_review.py', ROOT/'tests/desert_review.gd', ROOT/'tests/desert_review.gd.uid',
                 ROOT/'docs/DESERT_RENDER_REVIEW.md', ROOT/'tools/isolated_render_process.py']:
        if path.is_file(): result[path.relative_to(ROOT).as_posix()] = digest(path)
    return result


def wait_idle():
    deadline = time.monotonic()+180
    quiet = None
    announced = False
    while time.monotonic() < deadline:
        jobs = active_render_jobs()
        if jobs:
            quiet = None
            if not announced: print('Waiting for an uncontended render slot; no engine started.', flush=True); announced = True
        elif quiet is None: quiet = time.monotonic()
        elif time.monotonic()-quiet >= 6: return
        time.sleep(2)
    raise OSError('No quiet render slot within 180 seconds; no engine started')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--preview-only', action='store_true')
    parser.add_argument('--texture-cost', action='store_true', help='Diagnostic untextured direct control; same R3 geometry, different appearance')
    parser.add_argument('--godot', default=parse_args([])[0].godot)
    args = parser.parse_args()
    # Refuse contention rather than benchmark beside another game/test.
    wait_idle()
    report_bytes = (768 if args.preview_only else 1280)*1024
    allocation = admit(ROOT, report_bytes=report_bytes, scratch_bytes=0, world_bytes=0)
    base = ROOT/'reports/desert_review'; base.mkdir(parents=True, exist_ok=True)
    with lease(base/'review'):
        wait_idle()
        folder = base/str(time.time_ns()); folder.mkdir()
        before = inputs(args.godot)
        command = [str(args.godot), '--path', str(ROOT), '--rendering-method', 'forward_plus',
                   '--resolution', '1920x1080', '--log-file', str(folder/'engine.log'),
                   '--script', 'res://tests/desert_review.gd', '--', '--output='+str(folder)]
        if args.preview_only: command.append('--preview-only')
        if args.texture_cost: command.append('--texture-cost')
        receipt = {'status': 'Running', 'admission': allocation, 'command': command, 'inputs_before': before,
                   'scope': 'Isolated synthetic fixture, no world/scatter/performance acceptance',
                   'lifecycle': 'Two ready generations, verified receipt-owned cold archival; preserve failures'}
        process = None; monitor = None; writer = None
        try:
            writer_deadline = time.monotonic()+180
            while writer is None:
                candidate = lease(ROOT/'reports/retained_artifacts/writer')
                try:
                    candidate.__enter__(); writer = candidate
                except OSError:
                    if time.monotonic() >= writer_deadline: raise
                    time.sleep(2)
            wait_idle()
            before = inputs(args.godot)
            receipt['inputs_before'] = before
            with (folder/'console.log').open('w', encoding='utf-8') as log:
                process = IsolatedRenderProcess(command, cwd=ROOT, stdout=log)
                monitor = ResourceMonitor(process.pid)
                started = time.monotonic()
                next_contention_check = started+2
                receipt['contention_observations'] = []
                while process.poll() is None:
                    monitor.sample()
                    if time.monotonic() >= next_contention_check:
                        jobs = active_render_jobs()
                        jobs = [jobs] if isinstance(jobs, dict) else jobs
                        other = [job for job in jobs if job['ProcessId'] != process.pid]
                        if other: receipt['contention_observations'].append({'unix_s': time.time(), 'jobs': other})
                        next_contention_check = time.monotonic()+2
                    if time.monotonic()-started > 240: raise TimeoutError('Desert review exceeded 240 seconds')
                    time.sleep(.1)
                receipt['exit_code'] = process.wait()
            text = (folder/'console.log').read_text(encoding='utf-8')
            if receipt['exit_code'] or any(marker in text for marker in ('SCRIPT ERROR:', 'ERROR:', 'WARNING:', 'FAIL ')):
                raise ValueError('Strict rendered check failed: '+str(folder/'console.log'))
            if 'DESERT REVIEW COMPLETE; failures=0' not in text: raise ValueError('Missing completion marker')
            result = json.loads((folder/'review.json').read_text(encoding='utf-8'))
            if result['errors'] or len(result['captures']) != 4: raise ValueError('Incomplete visual evidence')
            if any((folder/name).stat().st_size > 128*1024 for name in result['captures']): raise ValueError('Image bound exceeded')
            if (folder/'review.json').stat().st_size > 384*1024: raise ValueError('Timing JSON bound exceeded')
            if sum(p.stat().st_size for p in folder.iterdir() if p.is_file()) > report_bytes-192*1024: raise ValueError('Report bound exceeded')
            after = inputs(args.godot)
            if any(after.get(name) != value for name, value in before.items()): raise ValueError('Inputs changed during rendered review')
            if active_render_jobs(): raise ValueError('Another Godot job is active at exit; measurements require an uncontended rerun')
            receipt.update(status='Ready', inputs=after, preview_only=args.preview_only,
                           timing_acceptance='Not accepted: concurrent engine jobs observed' if receipt['contention_observations'] else 'Uncontended at sampled checks; requires statistical and fixture review')
        except Exception as error:
            receipt.update(status='Failed', error=str(error)); raise
        finally:
            if process:
                if process.poll() is None: process.kill(); process.wait()
                process.close()
            if monitor: receipt['resources'] = monitor.report(); monitor.close()
            if writer: writer.__exit__(None, None, None)
            receipt['members'] = {p.name: digest(p) for p in folder.iterdir() if p.is_file()}
            receipt['outputs'] = dict(receipt['members'])
            (folder/'receipt.json').write_text(json.dumps(receipt, indent=2)+'\n', encoding='utf-8')
        retain_previous(base, folder, 'desert_review')
    print(folder)
    return 0


if __name__ == '__main__': raise SystemExit(main())
