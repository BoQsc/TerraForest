# SPDX-License-Identifier: 0BSD
"""Bounded source gameplay performance lab; no export, clone or saved-world write."""
import argparse
import datetime
import json
import re
import subprocess
import time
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


def main(argv=None, *, lab=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--godot')
    parser.add_argument('--source', default='Homestead_Valley')
    parser.add_argument('--start', choices=['outdoor', 'saved', 'trader', 'flats', 'cathedral', 'tower'], default='outdoor')
    parser.add_argument('--seconds', type=int, default=30, choices=range(30,121))
    parser.add_argument('--diagnostic', action='store_true')
    parser.add_argument('--canopy-control', action='store_true', help='Track mask publication and compare identical uploads after the route')
    parser.add_argument('--sample-clocks', action='store_true', help='Sample GPU clocks once a second in the launcher')
    parser.add_argument('--settlement-turn', action='store_true', help='After saved sprint passes, back up 10 m and turn at eye level for eight seconds')
    parser.add_argument('--turn-sweeps', action='store_true', help='Run four alternating settlement turns with a 30-second saved sprint')
    parser.add_argument('--runtime-watch', action='store_true', help='Diagnostic one-second global engine/build process sampling; ordinary capture uses the cooperative exclusion and boundary checks')
    parser.add_argument('--separate-render-control', action='store_true', help='Diagnostic-only separate render thread; same scene/quality, phase markers may be deferred')
    parser.add_argument('--model-page-span', type=int, choices=[1,2,4], help='Diagnostic 32m-cell span for exact model visual batches')
    parser.add_argument('--spatial-model-cost-control', action='store_true', help='Frozen bounded spatial geometry merge, both modes force full-detail LOD; not production qualification')
    parser.add_argument('--material-share-cost-control', action='store_true', help='Frozen balanced shared/private material binding windows after gameplay; unchanged geometry and bounded paired images')
    parser.add_argument('--shared-single-surfaces', action='store_true', help='Diagnostic common materials for supported single-surface props')
    parser.add_argument('--individual-model-control', action='store_true', help='Diagnostic sparse mesh instances for engine automatic batching; dense pages remain MultiMeshes')
    parser.add_argument('--model-draw-cost-control', action='store_true', help='Frozen balanced original/sparse automatic-batching windows, with bounded paired images')
    parser.add_argument('--model-shadow-control', action='store_true', help='Compare original and combined prop shadows after movement at the same camera pose')
    parser.add_argument('--model-shadow-batches', action='store_true', help='Use optional opaque model shadow batches during movement')
    parser.add_argument('--all-model-draw-control',action='store_true',help='Test all eligible static model pages with per-instance culling and automatic instancing')
    parser.add_argument('--all-model-individuals',action='store_true',help='Experimental full-route per-instance culling without post-route controls')
    parser.add_argument('--material-model-clusters',action='store_true',help='Experimental native spatial batches across model assets during the complete route')
    parser.add_argument('--material-cluster-control',action='store_true',help='Full-route native batches plus balanced visual/cost and real-world edit-fallback verification')
    parser.add_argument('--complete-material-clusters',action='store_true',help='Independently bounded chunks cover each material cell; 256 MiB total native horizon, within the unchanged process cap')
    parser.add_argument('--model-view-buckets',action='store_true',help='Shared existing surface LOD geometry with view-filtered spatial MultiMesh draws')
    parser.add_argument('--gpu-model-batches',action='store_true',help='Experimental shared float geometry and compact cross-model GPU instances')
    parser.add_argument('--cull-min-instances',type=int,help='Diagnostic startup-only renderer culling threshold in the owned release fixture; restored after engine exit')
    parser.add_argument('--worker-threads',type=int,help='Diagnostic bounded engine worker pool in the owned release fixture; restored after engine exit')
    parser.add_argument('--ground-owner-control',action='store_true',help='Full action route followed by per-species and world-boulder rendering attribution')
    parser.add_argument('--opaque-cover-control',action='store_true',help='Experimental depth-writing far-cover coverage during the complete route')
    parser.add_argument('--cover-render-control',action='store_true',help='Balanced far-cover coverage cost and visual comparison after the complete route')
    parser.add_argument('--stack-sample', action='store_true', help='Diagnostic-only external sampling of this owned game main thread; no heavy in-game counters required')
    parser.add_argument('--render-control', action='store_true')
    parser.add_argument('--mesh-cache-control', action='store_true')
    parser.add_argument('--disable-model-readiness-cache', action='store_true', help='Diagnostic original model-readiness path for matched cost controls')
    parser.add_argument('--model-readiness-cache', action='store_true', help='Experimental bounded positive model-coverage reuse; light cadence remains diagnostic until promotion')
    parser.add_argument('--model-readiness-envelope', action='store_true', help='Experimental conservative moving-region proofs with exact fallback')
    parser.add_argument('--far-building-occlusion-control', action='store_true', help='Frozen exact distant-building occluders and paired image/cost checks after gameplay')
    parser.add_argument('--model-owner-control', action='store_true', help='Frozen per-family visible draw sweep and balanced cost windows after the complete action route')
    parser.add_argument('--actor-body-profile', action='store_true', help='Opt-in existing internal actor timers, with bounded worst-frame detail and no per-node callback probes')
    parser.add_argument('--callback-profile', action='store_true', help='Diagnostic-only per-node physics and process callback attribution')
    parser.add_argument('--readiness-detail', action='store_true', help='Opt-in per-model readiness counters/timers; more intrusive than aggregate diagnostics')
    parser.add_argument('--readiness-control', action='store_true', help='Frozen post-route replay of sampled gameplay query bounds with alternating instrumentation and model-bypass controls')
    parser.add_argument('--occlusion-publication-control', action='store_true', help='Frozen alternating exact-geometry occluder replacement/no-op; retains the submission and following frame costs')
    parser.add_argument('--pacing-control', action='store_true', help='Frozen alternating 60/61/uncapped and VSync controls, including ordinary 60-cap VSync')
    parser.add_argument('--occlusion-cost-control', action='store_true', help='Opt into streamed occluders at startup, then compare frozen viewport costs and pixels at departure and turn. Diagnostic only.')
    parser.add_argument('--render-stages', action='store_true', help='Diagnostic completed-device CPU markers and bounded engine GPU-profile log')
    parser.add_argument('--render-gpu-stages', action='store_true', help='Also retain completed-device GPU spans and match CPU marker bounds to the recorded draw interval')
    parser.add_argument('--quiet-render-profile', action='store_true', help='Diagnostic control: suppress profiler stdout, retain engine errors and completed-device samples')
    parser.add_argument('--look-around', action='store_true', help='Append an eight-second ordinary full-turn view survey')
    parser.add_argument('--building-front', action='store_true', help='Keep the camera facing the building while physically strafing along its street, then retreating')
    parser.add_argument('--sprint-jump', action='store_true', help='Run three out-and-back passes with jump inputs. Combine with --building-front to face the landmark.')
    parser.add_argument('--local-cover-updates', action='store_true', help='Trial local vegetation invalidation and unchanged species reuse, preserving the full population.')
    parser.add_argument('--respawn-before-route', action='store_true', help='Explicitly prepare a separate post-respawn fixture through normal defeat/respawn before timing')
    parser.add_argument('--actions', action='store_true', help='Append continuous pickaxe mining and paid barrel/projectile explosion phases')
    parser.add_argument('--barrel-render-control', action='store_true', help='Diagnostic actions plus frozen post-route owner visibility comparisons')
    parser.add_argument('--scene-render-control', action='store_true', help='Frozen post-route owner comparisons without requiring an action route')
    parser.add_argument('--visible-render', action='store_true',
                        help='Run on the interactive desktop for an attended presentation comparison')
    parser.add_argument('--runtime-package', type=Path, help='Frozen package receipt; verify package/native hashes before and after the route')
    parser.add_argument('--wait-idle', action='store_true', help='Wait up to three minutes for a quiet engine/build slot, and recheck after storage admission')
    parser.add_argument('--pacing', choices=['uncapped','cap61','gameplay'], default='uncapped', help='Capacity, experimental 61-cap, or ordinary 60-cap VSync gameplay')
    parser.add_argument('--shadow-owners', action='store_true', help='After a settlement turn, measure shadow casters by family in a frozen scene')
    args = parser.parse_args(argv)
    if args.turn_sweeps:
        if args.seconds != 30:
            parser.error('--turn-sweeps requires --seconds 30')
        args.settlement_turn = True
    if args.canopy_control:
        if args.runtime_package or args.actions or args.barrel_render_control or args.model_owner_control or args.far_building_occlusion_control:
            parser.error('Canopy comparison needs a source movement run without action controls')
        args.diagnostic=True
        args.sample_clocks=True
    if args.settlement_turn:
        if (args.start != 'saved' or not args.sprint_jump or args.look_around or args.actions
                or args.barrel_render_control or args.model_owner_control or args.far_building_occlusion_control
                or args.stack_sample or args.runtime_package or lab):
            parser.error('--settlement-turn needs a saved source sprint route without other movement or stack sampling')
        args.sample_clocks = True
    if args.shadow_owners and not (args.settlement_turn and args.render_gpu_stages and args.quiet_render_profile and not args.separate_render_control):
        parser.error('--shadow-owners requires a settlement turn with --render-gpu-stages --quiet-render-profile')
    if args.sample_clocks and (args.stack_sample or lab):
        parser.error('Clock sampling needs a free process observer')
    if args.all_model_draw_control:
        args.model_draw_cost_control=True
    if args.all_model_individuals:
        args.individual_model_control=True
    if args.material_cluster_control:
        args.material_model_clusters=True
    if args.complete_material_clusters:
        args.material_model_clusters=True
        if args.model_view_buckets:parser.error('Complete material chunks and view buckets are separate renderers')
    if args.gpu_model_batches:
        if args.complete_material_clusters:parser.error('GPU geometry and copied material chunks are separate renderers')
        args.model_view_buckets=True
    if args.material_model_clusters and (args.individual_model_control or args.model_draw_cost_control):
        parser.error('Material clusters and individual model controls are separate renderer experiments')
    if args.model_view_buckets and (args.individual_model_control or args.model_draw_cost_control):
        parser.error('View buckets and individual model controls are separate renderer experiments')
    if args.cull_min_instances is not None and (not args.runtime_package or not 1<=args.cull_min_instances<=2147483647):
        parser.error('Culling control requires a frozen release fixture and a positive signed 32-bit threshold')
    if args.worker_threads is not None and (not args.runtime_package or not 1<=args.worker_threads<=64):
        parser.error('Worker control requires a frozen release fixture and 1 to 64 workers')
    if args.ground_owner_control:
        args.diagnostic=True
    if args.runtime_watch:
        args.diagnostic = True
    if args.model_owner_control or args.far_building_occlusion_control:
        args.barrel_render_control = True
    if args.stack_sample and (args.seconds != 30 or args.look_around or not args.visible_render):
        parser.error('--stack-sample requires --seconds 30, --visible-render and no --look-around (bounded snapshots)')
    if args.render_gpu_stages:
        args.render_stages = True
    if args.quiet_render_profile and not args.render_stages:
        parser.error('--quiet-render-profile requires --render-stages or --render-gpu-stages')
    if args.building_front and args.start not in ('flats','cathedral','tower'):
        parser.error('--building-front requires --start flats/cathedral/tower')
    from runtime_slot import RuntimeSlot
    with RuntimeSlot(ROOT, exclusive=True):
        return _run(args, lab=lab)


def _run(args, *, lab=None):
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
    planned_bytes = (4 if args.model_shadow_control or args.material_cluster_control or args.cover_render_control or args.barrel_render_control or args.scene_render_control or args.model_draw_cost_control or args.material_share_cost_control or args.spatial_model_cost_control else 2)*2**20
    if args.gpu_model_batches and args.material_cluster_control:
        planned_bytes += 2**20 # Four <=192 KiB actual-asset near/far crops.
    if args.stack_sample:
        planned_bytes += 8*2**20
    if args.render_stages:
        planned_bytes += 16*2**20
    if lab:
        planned_bytes += lab.reserve
    admission = admit(ROOT, report_bytes=planned_bytes, world_bytes=0)
    config, _ = parse_args(['--godot',args.godot] if args.godot else [])
    engine = Path(config.godot).resolve()
    stamp = datetime.datetime.now(datetime.timezone.utc).strftime('%Y%m%dT%H%M%S%fZ')
    folder = ROOT/'reports/checks'/stamp
    extra = ['--gameplay-source-slot='+args.source,'--lab-start='+args.start,'--lab-seconds='+str(args.seconds),
             '--lab-pacing='+args.pacing,'--lab-run-id='+uuid.uuid4().hex]
    if args.wait_idle:
        extra.append('--lab-wait-launch')
    if args.diagnostic or args.actor_body_profile or args.callback_profile or args.readiness_detail or args.readiness_control or args.occlusion_publication_control or args.pacing_control or args.render_stages or args.barrel_render_control or args.scene_render_control or args.occlusion_cost_control or args.model_draw_cost_control or args.model_shadow_control or args.material_share_cost_control or args.spatial_model_cost_control:
        extra.append('--lab-diagnostic')
    if args.separate_render_control:
        extra.append('--lab-separate-render-control')
    if args.model_page_span:
        extra.append('--model-render-page-span='+str(args.model_page_span))
    if args.shared_single_surfaces:
        extra.append('--shared-single-surfaces')
    if args.gpu_model_batches:
        extra.append('--gpu-model-batches')
    if args.individual_model_control:
        extra.append('--model-individual-draws')
    if args.spatial_model_cost_control:
        extra.append('--lab-spatial-model-cost-control')
    if args.material_share_cost_control:
        extra.append('--lab-material-share-cost-control')
    if args.model_draw_cost_control:
        extra.append('--lab-model-draw-cost-control')
    if args.model_shadow_control:
        extra.append('--lab-model-shadow-control')
    if args.model_shadow_batches:
        extra.append('--model-shadow-batches')
    if args.all_model_draw_control or args.all_model_individuals:
        extra.append('--model-all-individuals')
    if args.ground_owner_control:
        extra.append('--lab-ground-owner-control')
    if args.material_model_clusters:
        extra.append('--model-view-buckets' if args.model_view_buckets else '--model-material-clusters')
        if args.complete_material_clusters:extra.append('--complete-material-clusters')
    elif args.model_view_buckets:
        extra.append('--model-view-buckets')
    if args.cull_min_instances is not None:
        extra.append('--lab-cull-min='+str(args.cull_min_instances))
    if args.worker_threads is not None:
        extra.append('--lab-worker-threads='+str(args.worker_threads))
    if args.material_cluster_control:
        extra.append('--lab-material-cluster-control')
    if args.opaque_cover_control:
        extra.append('--opaque-cover-control')
    if args.cover_render_control:
        extra.append('--lab-cover-render-control')
    if args.runtime_watch:
        extra.append('--lab-runtime-watch')
    if args.stack_sample:
        extra.append('--lab-stack-sample')
    if args.occlusion_cost_control:
        extra.append('--lab-occlusion-cost-control')
    if args.disable_model_readiness_cache:
        extra.append('--disable-model-readiness-cache')
    if args.model_readiness_cache:
        extra.append('--structure-readiness-cache')
    if args.model_readiness_envelope:
        extra.append('--model-readiness-envelope')
    if args.far_building_occlusion_control:
        extra.append('--lab-far-building-occlusion-control')
    if args.model_owner_control:
        extra.append('--lab-model-owner-control')
    if args.local_cover_updates:
        extra.append('--lab-local-cover-updates')
    if args.actor_body_profile:
        extra.append('--lab-actor-body-profile')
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
    if args.shadow_owners:
        extra.append('--lab-shadow-owners')
    if args.quiet_render_profile:
        extra.append('--lab-quiet-profile')
    if args.look_around:
        extra.append('--lab-look-around')
    if args.building_front:
        extra.append('--lab-building-front')
    if args.sprint_jump:
        extra.append('--lab-sprint-jump')
    if args.canopy_control:
        extra.append('--lab-canopy-control')
    if args.settlement_turn:
        extra.append('--lab-settlement-turn')
    if args.turn_sweeps:
        extra.append('--lab-turn-sweeps')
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
    if lab:
        command.extend(lab.arguments())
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
        record['runtime_package'] = dict(pack_sha256=package['pack_sha256'], native=package['native'], stage=str(package_root), receipt_sha256=digest(args.runtime_package))
    record['tool_sha256'] = {name: digest(ROOT/'tools'/name) for name in
                            ('run_walking_lab.py','analyze_walking_performance.py','run_godot_check.py','runtime_slot.py','frame_stack_probe.py','frame_stack_probe.cpp')}
    if args.sample_clocks:
        record['tool_sha256']['performance_lab.py'] = digest(ROOT/'tools/performance_lab.py')
    receipt = folder/'run.json'
    receipt.write_text(json.dumps(record, indent=2)+'\n')
    print('WALKING_LAB '+str(folder), flush=True)
    observer = None
    if args.sample_clocks:
        from performance_lab import ClockSamples
        observer = ClockSamples
    if lab:
        record['lab'] = lab.identity()
        observer = lab.observe
        receipt.write_text(json.dumps(record, indent=2)+'\n')
    if probe_dll is not None:
        from frame_stack_probe import Probe
        record['stack_probe_sha256'] = digest(probe_dll)
        observer = lambda process, report: Probe(process, report, probe_dll)
    override = engine.parent/'override.cfg'
    has_override=args.cull_min_instances is not None or args.worker_threads is not None
    if has_override:
        if not engine.parent.is_relative_to(ROOT/'.build/native/runtime_engine') or override.exists():
            raise RuntimeError('Culling override requires an unmodified, exclusively owned runtime fixture')
        text='; SPDX-License-Identifier: 0BSD\n; Temporary owned walking control; restored after engine exit.\n'
        if args.cull_min_instances is not None:text+='[rendering]\nlimits/spatial_indexer/threaded_cull_minimum_instances='+str(args.cull_min_instances)+'\n'
        if args.worker_threads is not None:text+='[threading]\nworker_pool/max_threads='+str(args.worker_threads)+'\n'
        config=text.encode()
        if len(config)>1024:
            raise RuntimeError('Culling override exceeded its 1 KiB fixture metadata allowance')
        record['renderer_cull_override'] = dict(path=str(override),text=config.decode(),restored=False,
            lifecycle='At most 1 KiB inside the existing admitted package metadata reservation; exact-owned deletion after engine exit. Never replaces an existing override.')
        receipt.write_text(json.dumps(record,indent=2)+'\n')
        override.write_bytes(config)
        record['renderer_cull_override']['sha256']=digest(override)
    elif override.exists():
        raise RuntimeError('Unexpected fixture override would invalidate the reference; preserve and inspect it')
    try:
        record['result'] = execute(command, folder, 360, 'WALKING_LAB_COMPLETE', isolated_render=not args.visible_render, process_observer=observer)
    finally:
        if has_override:
            if not override.is_file() or override.read_bytes()!=config:
                receipt.write_text(json.dumps(record,indent=2)+'\n')
                raise RuntimeError('Owned renderer override changed; preserved for inspection')
            override.unlink()
            record['renderer_cull_override']['restored']=True
            receipt.write_text(json.dumps(record,indent=2)+'\n')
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
    if lab:
        lab.finish(folder, record, result)
    # Only this family's completed receipts; retain two ready, preserve pins.
    record['retention_after'] = retain()
    receipt.write_text(json.dumps(record, indent=2)+'\n')
    if lab:
        return lab.exit_code
    return 0 if result['capacity_qualification_pass'] else (2 if result['valid'] else 1)


if __name__ == '__main__':
    raise SystemExit(main())
