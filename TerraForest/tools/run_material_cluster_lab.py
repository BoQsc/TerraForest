# SPDX-License-Identifier: 0BSD
"""Frozen latest-island native renderer comparison, with no generated save.

Reuses the admitted engine/package and canonical incremental native builds.
Each ordinary route admits 2 MiB; paired images/edit verification admits 4 MiB;
GPU material mode adds 1 MiB for four bounded actual-asset crops;
the optional complete-route GPU/body attribution admits 20 MiB. Existing walking
receipts own every output. Explicit review pins preserve this comparison until
timing, images and edit fallback are reviewed, then verified cold retention applies.
This orchestrator allocates no separate output, source copy, world or export.
"""
import argparse
import json
from pathlib import Path
import sys
import time

import development_storage as storage
import run_walking_lab as lab
from maintain_performance_artifacts import owned_lease
from prepare_performance_runtime import prepare
from run import parse_args
from runtime_slot import RuntimeSlot


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--source', default='Crystal_Ridge')
    parser.add_argument('--skip-profile', action='store_true')
    parser.add_argument('--view-buckets', action='store_true', help='Compare shared-geometry LOD instancing instead of copied cell meshes')
    parser.add_argument('--cull-control', action='store_true', help='Compare default and serial engine culling with identical renderer features')
    parser.add_argument('--worker-control',type=int,help='Compare default and bounded worker pools with identical renderer features')
    parser.add_argument('--profile-only',action='store_true',help='One full-route diagnostic using the current frozen fixture')
    parser.add_argument('--stack-sample',action='store_true',help='Bounded owned-main-thread snapshots during the full diagnostic route')
    parser.add_argument('--visible-render',action='store_true',help='Explicitly run an attended foreground comparison')
    parser.add_argument('--complete-material-clusters',action='store_true',help='Use bounded multi-chunk coverage instead of one output per cell')
    parser.add_argument('--instance-occlusion-control',action='store_true',help='Full per-instance route, then balanced exact distant-building occlusion windows')
    parser.add_argument('--gpu-model-batches',action='store_true',help='Compare cross-model GPU geometry streams against original pages')
    parser.add_argument('--candidate-only',action='store_true',help='Resolve an existing candidate verification failure with one complete action route')
    args = parser.parse_args()
    if args.stack_sample and not args.visible_render:
        parser.error('--stack-sample requires an attended --visible-render run')
    if args.cull_control and args.worker_control is not None:parser.error('Culling and worker controls are separate paired objectives')
    if args.complete_material_clusters and (args.view_buckets or args.cull_control or args.worker_control is not None):parser.error('Complete material chunks have their own renderer comparison')
    # Previously approved investigation allowance; never add it twice.
    storage.LIMITS['reports'] = 4*2**30+64*2**20
    writer = lab.ROOT/'reports/retained_artifacts/writer'
    original_execute, original_command = lab.execute, lab.command_for
    mode = ''
    fingerprint = lab.digest(Path(__file__))

    def command(*positional, **keywords):
        value, cache = original_command(*positional, **keywords)
        value.append('--lab-orchestrator-sha256='+fingerprint)
        return value, cache

    def execute(*positional, **keywords):
        deadline = time.monotonic()+240
        while True:
            try:
                with owned_lease(writer, lab.ROOT):
                    result = original_execute(*positional, **keywords)
                    folder = Path(positional[1])
                    if (folder/'walking.json').is_file():
                        (folder/'RETAIN_READY').write_text(
                            'Native spatial material batches: '+mode+
                            '. Keep for paired frame times, images, edit fallback and spike review; '
                            'then verified cold retention.\n', encoding='utf-8')
                    return result
            except OSError as error:
                if 'World is in use:' not in str(error) or time.monotonic()>deadline:
                    raise
                time.sleep(.25)

    lab.command_for, lab.execute = command, execute
    print('MATERIAL_RELEASE_PAIR_WAIT', flush=True)
    with RuntimeSlot(lab.ROOT, exclusive=True, timeout=900):
        print('MATERIAL_RELEASE_PREPARING', flush=True)
        for attempt in range(2):
            try:
                engine = prepare(parse_args([])[0].godot)
                break
            except RuntimeError as error:
                if attempt or 'Runtime source changed while packaging' not in str(error):
                    raise
                print('MATERIAL_PACKAGE_SOURCE_RETRY', flush=True)
        package = engine.parent/'package.json'
        base = ['run_walking_lab.py', '--godot', str(engine), '--runtime-package', str(package),
                '--source', args.source, '--start', 'tower', '--building-front', '--seconds', '30',
                '--respawn-before-route', '--actions', '--wait-idle']
        if args.visible_render:
            base.append('--visible-render')
        if args.instance_occlusion_control:
            mode='individual_instances_with_distant_occlusion'
            sys.argv=base+['--all-model-individuals','--far-building-occlusion-control']
            print('MATERIAL_ROUTE_BEGIN '+mode,flush=True)
            result=lab.main()
            print('MATERIAL_ROUTE_END',mode,'exit',result,flush=True)
            return
        if args.profile_only:
            mode='owned_main_thread_profile'
            features=['--actor-body-profile','--render-gpu-stages','--quiet-render-profile','--model-readiness-envelope']
            if args.view_buckets:features+=['--model-view-buckets']
            if args.gpu_model_batches:features+=['--gpu-model-batches']
            if args.stack_sample:features+=['--stack-sample']
            sys.argv=base+features
            print('MATERIAL_ROUTE_BEGIN '+mode,flush=True)
            result=lab.main()
            print('MATERIAL_ROUTE_END',mode,'exit',result,flush=True)
            return
        for mode in (('material_clusters',) if args.candidate_only else (('default_workers','bounded_workers') if args.worker_control is not None else (('parallel_cull','serial_cull') if args.cull_control else ('reference','material_clusters')))):
            previous = set((lab.ROOT/'reports/checks').glob('*/walking.json'))
            print('MATERIAL_ROUTE_BEGIN '+mode, flush=True)
            if args.worker_control is not None:
                features=['--model-readiness-envelope']+(['--model-view-buckets'] if args.view_buckets else [])
                if mode=='bounded_workers':
                    features+=['--worker-threads',str(args.worker_control)]
                    if args.view_buckets:features+=['--material-cluster-control']
            elif args.cull_control:
                features=['--model-readiness-envelope']+(['--model-view-buckets'] if args.view_buckets else [])
                if mode=='serial_cull':
                    features+=['--cull-min-instances','2147483647']
                    if args.view_buckets:features+=['--material-cluster-control']
            else:
                features=['--material-cluster-control','--model-readiness-envelope']+(['--model-view-buckets'] if args.view_buckets else []) if mode=='material_clusters' else []
                if mode=='material_clusters' and args.complete_material_clusters:features+=['--complete-material-clusters']
                if mode=='material_clusters' and args.gpu_model_batches:features+=['--gpu-model-batches']
            sys.argv=base+features
            result = lab.main()
            created = set((lab.ROOT/'reports/checks').glob('*/walking.json'))-previous
            path = max(created, key=lambda p:p.stat().st_mtime)
            meta = json.loads(path.read_text(encoding='utf-8'))
            analysis = json.loads((path.parent/'walking_analysis.json').read_text(encoding='utf-8'))
            print('MATERIAL_ROUTE_END', mode, 'exit', result, 'receipt', path.parent,
                  'cadence', analysis['cadence_ms'], 'clusters', meta.get('material_model_clusters', {}),
                  'failures', meta.get('failures'), flush=True)
            if not analysis['valid'] or meta.get('failures'):
                raise RuntimeError('Retain and resolve the complete-route failure before further profiling')
        if not args.skip_profile and not analysis['all_frames_headroom']:
            mode = 'remaining_spikes_profile'
            sys.argv = base+['--material-model-clusters', '--model-readiness-envelope', '--actor-body-profile', '--render-gpu-stages',
                             '--quiet-render-profile', '--readiness-control']+(['--model-view-buckets'] if args.view_buckets else [])
            if args.cull_control:sys.argv+=['--cull-min-instances','2147483647']
            if args.worker_control is not None:sys.argv+=['--worker-threads',str(args.worker_control)]
            if args.complete_material_clusters:sys.argv+=['--complete-material-clusters']
            if args.gpu_model_batches:sys.argv+=['--gpu-model-batches']
            print('MATERIAL_ROUTE_BEGIN '+mode, flush=True)
            result = lab.main()
            print('MATERIAL_ROUTE_END', mode, 'exit', result, flush=True)


if __name__ == '__main__':
    main()
