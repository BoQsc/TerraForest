# SPDX-License-Identifier: 0BSD
"""Bounded source gameplay performance lab; no export, clone or saved-world write."""
import argparse
import datetime
import json
import re
import time
import subprocess
import uuid
from pathlib import Path

from analyze_walking_performance import analyze, read_run
from development_storage import admit
from maintain_homestead_captures import candidates, no_game_processes, owned_lease
from play_checkpoint import revision_metadata
from retained_artifacts import Store, archive, retire, digest
from run import ROOT, parse_args
from run_godot_check import command_for, execute
from run_vegetation_lab import active_render_jobs


def retain():
    selected = [(folder, members) for folder, members in candidates()
                if 'walking_performance.gd' in members]
    if not selected:
        return []
    no_game_processes()
    result = []
    with owned_lease(ROOT/'reports/retained_artifacts/writer', ROOT):
        store = Store(ROOT/'reports/retained_artifacts/chunks')
        for folder, members in selected:
            no_game_processes()
            record = archive(folder, list(members), folder/'homestead.archive.json', store,
                             dict(kind='completed-object-check-captures', run_sha256=digest(folder/'run.json')))
            result.append({'manifest': str(folder/'homestead.archive.json'), 'retired_bytes': retire(record, store, folder)})
    return result


def analyze_capture(folder, record):
    meta = json.loads((folder/'walking.json').read_text(encoding='utf-8'))
    if not meta.get('frames'):
        return dict(valid=False,frames=0,cadence_ms=None,critical_frames=0,
                    all_frames_headroom=False,capacity_qualification_pass=False,
                    errors=['No captured gameplay frames']+meta.get('failures',[]),
                    engine_check_passed=record['result']['passed'])
    meta,rows=read_run(folder)
    result=analyze(meta,rows)
    result['engine_check_passed']=record['result']['passed']
    return result

def identity():
    # Draft runtime sources also affect a shared checkout before their first commit.
    paths = subprocess.check_output(['git','ls-files','--cached','--others','--exclude-standard','-z'], cwd=ROOT).decode().split('\0')
    # Native runtime identity is the DLL actually loaded. An uncompiled C++ edit
    # cannot change a running engine; its compiler provenance lives in build receipts.
    suffixes = {'.gd','.gdshader','.gdshaderinc','.dll','.godot','.tscn','.tres','.res','.json'}
    relevant = {name for name in paths if Path(name).suffix in suffixes and (ROOT/name).is_file()}
    # Keep production sources and runtime catalogs; follow literal dependencies
    # into test, authoring and tool resources. A directory reference expands that
    # subtree, not unrelated checks, authoring packages or documentation.
    selected = {name for name in relevant if not name.startswith(('tests/','authoring/','tools/','issues/','docs/'))
                and (Path(name).suffix != '.json' or name.startswith(('addons/','assets/','demo/')))}
    selected.add('tests/walking_performance.gd')
    pending = list(selected)
    seen = set()
    while pending:
        name = pending.pop()
        if name in seen or not (ROOT/name).is_file():
            continue
        seen.add(name)
        if Path(name).suffix not in {'.gd','.gdshader','.gdshaderinc','.tscn','.tres','.godot','.json'}:
            continue
        source = (ROOT/name).read_text(encoding='utf-8', errors='replace')
        if re.search(r'(?m)^extends\s+Editor(?:Export)?Plugin\b', source):
            continue  # Export/editor tooling does not execute in the game.
        if any(value in source for value in ('"authoring/', "'authoring/", '../authoring/')):
            extra = {path for path in relevant if path.startswith('authoring/')} - selected
            selected.update(extra); pending.extend(extra)
        for match in re.finditer(r'res://((?:tests|authoring|tools|issues|docs)/[A-Za-z0-9_./-]*)', source):
            dependency = match.group(1)
            if not Path(dependency).suffix:
                prefix = dependency.rstrip('/')+'/'
                extra = {path for path in relevant if path.startswith(prefix)} - selected
                selected.update(extra); pending.extend(extra)
                continue
            if dependency not in selected and (ROOT/dependency).is_file():
                selected.add(dependency);pending.append(dependency)
    return {name:digest(ROOT/name) for name in selected if (ROOT/name).is_file()}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--godot')
    parser.add_argument('--source', default='Homestead_Valley')
    parser.add_argument('--start', choices=['outdoor', 'saved', 'trader', 'flats', 'cathedral', 'tower'], default='outdoor')
    parser.add_argument('--seconds', type=int, default=30, choices=range(30,121))
    parser.add_argument('--diagnostic', action='store_true')
    parser.add_argument('--stack-sample', action='store_true', help='Diagnostic-only external sampling of this owned game main thread; no heavy in-game counters required')
    parser.add_argument('--render-control', action='store_true')
    parser.add_argument('--mesh-cache-control', action='store_true')
    parser.add_argument('--callback-profile', action='store_true', help='Diagnostic-only per-node physics and process callback attribution')
    parser.add_argument('--readiness-detail', action='store_true', help='Opt-in per-model readiness counters/timers; more intrusive than aggregate diagnostics')
    parser.add_argument('--readiness-control', action='store_true', help='Frozen post-route replay of sampled gameplay query bounds with alternating instrumentation and model-bypass controls')
    parser.add_argument('--occlusion-publication-control', action='store_true', help='Frozen alternating exact-geometry occluder replacement/no-op; retains the submission and following frame costs')
    parser.add_argument('--pacing-control', action='store_true', help='Frozen alternating 60/61/uncapped and VSync controls, including ordinary 60-cap VSync')
    parser.add_argument('--render-stages', action='store_true', help='Diagnostic completed-device CPU markers and bounded engine GPU-profile log')
    parser.add_argument('--render-gpu-stages', action='store_true', help='Also retain completed-device GPU spans and match CPU marker bounds to the recorded draw interval')
    parser.add_argument('--quiet-render-profile', action='store_true', help='Diagnostic control: suppress profiler stdout, retain engine errors and completed-device samples')
    parser.add_argument('--look-around', action='store_true', help='Append an eight-second ordinary full-turn view survey')
    parser.add_argument('--building-front', action='store_true', help='Keep the camera facing the building while physically strafing along its street, then retreating')
    parser.add_argument('--respawn-before-route', action='store_true', help='Explicitly prepare a separate post-respawn fixture through normal defeat/respawn before timing')
    parser.add_argument('--actions', action='store_true', help='Append continuous pickaxe mining and paid barrel/projectile explosion phases')
    parser.add_argument('--barrel-render-control', action='store_true', help='Diagnostic actions plus frozen post-route owner visibility comparisons')
    parser.add_argument('--scene-render-control', action='store_true', help='Frozen post-route owner comparisons without requiring an action route')
    parser.add_argument('--visible-render', action='store_true',
                        help='Run on the interactive desktop for an attended presentation comparison')
    parser.add_argument('--pacing', choices=['uncapped','cap61','gameplay'], default='uncapped', help='Capacity, experimental 61-cap, or ordinary 60-cap VSync gameplay')
    parser.add_argument('--runtime-package',type=Path,help='Frozen package receipt; verify package/native hashes before and after the route')
    parser.add_argument('--runtime-watch',action='store_true',help='Diagnostic one-second process sampling')
    parser.add_argument('--separate-render-control',action='store_true',help='Diagnostic separate rendering thread; never a default quality change')
    parser.add_argument('--wait-idle',action='store_true',help='Wait for a quiet engine/build slot')
    args = parser.parse_args()
    if args.stack_sample and (args.seconds != 30 or args.look_around or not args.visible_render):
        parser.error('--stack-sample requires --seconds 30, --visible-render and no --look-around (bounded snapshots)')
    if args.render_gpu_stages:
        args.render_stages = True
    if args.quiet_render_profile and not args.render_stages:
        parser.error('--quiet-render-profile requires --render-stages or --render-gpu-stages')
    if args.building_front and args.start not in ('flats','cathedral','tower'):
        parser.error('--building-front requires --start flats/cathedral/tower')
    from runtime_slot import RuntimeSlot
    with RuntimeSlot(ROOT,exclusive=True):
        return _run(args)


def _run(args):
    jobs = active_render_jobs()
    if jobs and args.wait_idle:
        print('WALKING_WAIT_IDLE', flush=True)
        deadline = time.monotonic()+180
        quiet_since = None
        while time.monotonic() < deadline:
            jobs = active_render_jobs()
            if jobs:
                quiet_since = None
            elif quiet_since is None:
                quiet_since = time.monotonic()
            elif time.monotonic()-quiet_since >= 6:
                break
            time.sleep(2)
    if jobs:
        raise RuntimeError('Timing requires idle game/build jobs: '+json.dumps(jobs))
    retain()
    probe_dll = None
    if args.stack_sample:
        from frame_stack_probe import build
        probe_dll = build()
    # Reserve output before allocating the owning receipt. No new world/scratch.
    planned_bytes = (4 if args.barrel_render_control or args.scene_render_control else 2)*2**20
    if args.stack_sample:
        planned_bytes += 8*2**20
    if args.render_stages:
        planned_bytes += 16*2**20
    admission = admit(ROOT, report_bytes=planned_bytes, world_bytes=0)
    config, _ = parse_args(['--godot',args.godot] if args.godot else [])
    engine = Path(config.godot).resolve()
    stamp = datetime.datetime.now(datetime.timezone.utc).strftime('%Y%m%dT%H%M%S%fZ')
    folder = ROOT/'reports/checks'/stamp
    extra = ['--gameplay-source-slot='+args.source,'--lab-start='+args.start,'--lab-seconds='+str(args.seconds),
             '--lab-pacing='+args.pacing,'--lab-run-id='+uuid.uuid4().hex]
    if args.wait_idle:
        extra.append('--lab-wait-launch')
    if args.runtime_watch:
        extra.append('--lab-runtime-watch')
    if args.separate_render_control:
        extra.append('--lab-separate-render-control')
    if args.diagnostic or args.runtime_watch or args.separate_render_control or args.callback_profile or args.readiness_detail or args.readiness_control or args.occlusion_publication_control or args.pacing_control or args.render_stages or args.barrel_render_control or args.scene_render_control:
        extra.append('--lab-diagnostic')
    if args.stack_sample:
        extra.append('--lab-stack-sample')
    if args.callback_profile:
        extra.append('--lab-callback-profile')
    if args.readiness_detail:
        extra.append('--lab-readiness-detail')
    if args.readiness_control:
        extra.append('--lab-readiness-control')
    if args.occlusion_publication_control:
        extra.append('--lab-occlusion-publication-control')
    if args.pacing_control:
        extra.append('--lab-pacing-control')
    if args.render_stages:
        extra.append('--lab-render-stages')
    if args.render_gpu_stages:
        extra.append('--frame-trace-render-gpu-stages')
    if args.quiet_render_profile:
        extra.append('--lab-quiet-profile')
    if args.look_around:
        extra.append('--lab-look-around')
    if args.building_front:
        extra.append('--lab-building-front')
    if args.respawn_before_route:
        extra.append('--lab-respawn-before-route')
    if args.actions or args.barrel_render_control:
        extra.append('--lab-actions')
    if args.barrel_render_control or args.scene_render_control:
        extra.append('--lab-barrel-render-control')
    if args.render_control:
        extra.append('--lab-render-control')
    if args.mesh_cache_control:
        extra.append('--lab-mesh-cache-control')
    command, cache = command_for(engine,'walking_performance',folder,extra,headless=False)
    package = None
    if args.runtime_package:
        package = json.loads(args.runtime_package.read_text(encoding='utf-8'))
        package_root = Path(package['stage'])
        package_file = package_root/'TerraForestSource.pck'
        if not package.get('passed') or package['pack_sha256'] != digest(package_file):
            raise ValueError('Runtime package does not match its verified receipt')
        for name, sha in package['native'].items():
            if digest(package_root/name) != sha:
                raise ValueError('Packaged native library changed: '+name)
        if package['source']['tests/walking_performance.gd'] != digest(ROOT/'tests/walking_performance.gd'):
            raise ValueError('Harness changed after packaging')
        pos = command.index('--path')
        if digest(engine) == package['engine_sha256']:
            del command[pos:pos+2]  # Production templates disallow source path overrides.
        else:
            command[pos+1] = str(package_root)
            command[1:1] = ['--main-pack',str(package_file)]
        # The release template ignores --script and uses the packaged entry.
        # Keep the script identity for forecasting, retention and editor control.
        command.extend(['--performance-qualification','--lab-exclusive-runtime'])
    if args.separate_render_control:
        command[1:1] = ['--render-thread','separate']
    if args.render_stages:
        command.insert(1, '--gpu-profile')
    if args.quiet_render_profile:
        command.insert(1, '--quiet')
    if not args.visible_render:
        command[command.index('--fullscreen')] = '--windowed'
        command.append('--isolated-render')
    before = package['source'] if package else identity()
    folder.mkdir(parents=True)
    (folder/'source_identity.json').write_text(json.dumps(before, sort_keys=True)+'\n')
    source = ROOT/'tests/walking_performance.gd'
    (folder/'walking_performance.gd').write_bytes(source.read_bytes())
    record = dict(command=command, cache=cache, utc=stamp, runtime_isolation_required=True, isolated_render=not args.visible_render,
                  admission=admission, engine_sha256=digest(engine), test_sha256=digest(source),
                  source_identity_sha256=digest(folder/'source_identity.json'), **revision_metadata())
    if package:
        record['runtime_package'] = dict(pack_sha256=package['pack_sha256'],native=package['native'],stage=str(package_root),receipt_sha256=digest(args.runtime_package))
    record['tool_sha256'] = {name: digest(ROOT/'tools'/name) for name in
                            ('run_walking_lab.py','analyze_walking_performance.py','run_godot_check.py','runtime_slot.py','frame_stack_probe.py','frame_stack_probe.cpp')}
    receipt = folder/'run.json'
    receipt.write_text(json.dumps(record, indent=2)+'\n')
    print('WALKING_LAB '+str(folder), flush=True)
    observer = None
    if probe_dll is not None:
        from frame_stack_probe import Probe
        record['stack_probe_sha256'] = digest(probe_dll)
        observer = lambda process, report: Probe(process, report, probe_dll)
    record['result'] = execute(command, folder, 360, 'WALKING_LAB_COMPLETE', isolated_render=not args.visible_render, process_observer=observer)
    if package:
        intact = package['pack_sha256'] == digest(package_file) and all(digest(package_root/name) == sha for name,sha in package['native'].items())
        after = before if intact else {}
        record['runtime_package']['unchanged'] = intact
    else:
        after = identity()
    record['source_unchanged'] = before == after and record['test_sha256'] == digest(source)
    record['source_changed_paths'] = sorted(name for name in before.keys() | after.keys() if before.get(name) != after.get(name))
    record['jobs_after'] = active_render_jobs()
    receipt.write_text(json.dumps(record, indent=2)+'\n')
    if (folder/'walking.json').is_file():
        result = analyze_capture(folder,record)
        (folder/'walking_analysis.json').write_text(json.dumps(result, indent=2)+'\n')
        print(json.dumps({k:result[k] for k in ('valid','frames','cadence_ms','critical_frames','capacity_qualification_pass')}), flush=True)
    else:
        result = {'valid': False, 'capacity_qualification_pass': False}
    # Only this family's completed receipts; retain two ready, preserve pins.
    record['retention_after'] = retain()
    receipt.write_text(json.dumps(record, indent=2)+'\n')
    return 0 if result['capacity_qualification_pass'] else (2 if result['valid'] else 1)


if __name__ == '__main__':
    raise SystemExit(main())
