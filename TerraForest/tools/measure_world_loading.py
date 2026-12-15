# SPDX-License-Identifier: 0BSD
"""Paired full saved-world loads; fresh processes, owned cold/warm mesh caches.

No saved-world copy or full export. Canonical fixtures remain read-only.
Each mode retains one post-measurement JPEG capped at 256 KiB for inspection.
Declare <=512 KiB per trial plus 256 KiB metadata and 128 MiB cache headroom.
Owned successful caches retire after their warm partner; logs follow the existing
two-ready receipt-owned lifecycle. Cold means absent task-owned terrain cache,
not an OS/driver flush or a reboot. Baked content is present in both cache states.
"""
import argparse
import datetime
import hashlib
import importlib
import json
import os
from pathlib import Path
import godot_process
import uuid
import time
import threading
from contextlib import contextmanager
import ctypes as C
from ctypes import wintypes as W

from cache_retention import finalize_cache
from development_storage import admit
from run import ROOT, parse_args
from run_godot_check import execute, revision_metadata, loading_experiment_limits
from run_vegetation_lab import active_render_jobs


def sha(path):
    with path.open('rb') as stream:
        return hashlib.file_digest(stream, 'sha256').hexdigest()


def harness_identity():
    # Bind the actual launch/monitor implementation as well as game resources.
    names=('measure_world_loading.py','run_godot_check.py','runtime_slot.py',
           'resource_limits.py','cache_retention.py','isolated_render_process.py',
           'run.py','check_generation_interruption.py','run_vegetation_lab.py',
           'maintain_performance_artifacts.py','cleanup_generation_copies.py')
    return {name:sha(ROOT/'tools'/name) for name in names if (ROOT/'tools'/name).is_file()}


def wait_idle():
    deadline = time.monotonic() + 180
    while active_render_jobs():
        if time.monotonic() >= deadline:
            raise RuntimeError('Another Godot render job remains active; no concurrent loading measurement started')
        time.sleep(2)


_archive_scope=threading.local()


@contextmanager
def measurement_lease():
    # Existing labs/retention share this lease. Prevent archive I/O that began
    # before the render-idle check from contaminating the measured engine run.
    from maintain_performance_artifacts import owned_lease
    previous=getattr(_archive_scope,'root',None)
    if previous==ROOT:
        yield
        return
    deadline=time.monotonic()+180
    while True:
        guard=owned_lease(ROOT/'reports/retained_artifacts/writer',ROOT)
        try:
            guard.__enter__()
            break
        except OSError as error:
            if not str(error).startswith('World is in use:') or time.monotonic()>=deadline:raise
            time.sleep(2)
    _archive_scope.root=ROOT
    try:
        yield
    finally:
        _archive_scope.root=previous
        guard.__exit__(None,None,None)


class RenderIsolation:
    """Low-cost process snapshots stay in RAM until after the measured run."""
    def __init__(self, process, _folder):
        self.pid=process.pid
        self.started=time.monotonic()
        self.stop=threading.Event()
        self.seen={}
        self.errors=[]
        self.thread=threading.Thread(target=self.watch,daemon=True)
        self.thread.start()

    def watch(self):
        class Entry(C.Structure):
            _fields_=[('size',W.DWORD),('usage',W.DWORD),('pid',W.DWORD),('heap',C.c_size_t),('module',W.DWORD),('threads',W.DWORD),('parent',W.DWORD),('priority',W.LONG),('flags',W.DWORD),('exe',W.WCHAR*260)]
        kernel=C.WinDLL('kernel32',use_last_error=True)
        kernel.CreateToolhelp32Snapshot.argtypes=[W.DWORD,W.DWORD];kernel.CreateToolhelp32Snapshot.restype=W.HANDLE
        kernel.Process32FirstW.argtypes=[W.HANDLE,C.POINTER(Entry)];kernel.Process32FirstW.restype=W.BOOL
        kernel.Process32NextW.argtypes=[W.HANDLE,C.POINTER(Entry)];kernel.Process32NextW.restype=W.BOOL
        kernel.CloseHandle.argtypes=[W.HANDLE];kernel.CloseHandle.restype=W.BOOL
        try:
            while not self.stop.is_set():
                handle=kernel.CreateToolhelp32Snapshot(2,0)
                if handle==C.c_void_p(-1).value:raise OSError(C.get_last_error(),'process snapshot failed')
                try:
                    entry=Entry();entry.size=C.sizeof(Entry)
                    ok=kernel.Process32FirstW(handle,C.byref(entry))
                    while ok:
                        if entry.pid!=self.pid and any(name in entry.exe.lower() for name in ('godot','terraforest','zig.exe','clang','lld.exe')) and len(self.seen)<32:
                            self.seen.setdefault(entry.pid,dict(pid=entry.pid,name=entry.exe,first_seen_ms=round((time.monotonic()-self.started)*1000)))
                        ok=kernel.Process32NextW(handle,C.byref(entry))
                finally:kernel.CloseHandle(handle)
                self.stop.wait(.5)
        except Exception as error:self.errors.append(str(error))

    def close(self):
        self.stop.set();self.thread.join()
        return dict(passed=not self.seen and not self.errors,other_render_processes=list(self.seen.values()),errors=self.errors,source_after=source_identity(),scope='0.5-second process-name snapshots; other Godot/TerraForest/native compiler processes conservatively reject isolation')


def retain_logs(folder, record):
    # Exact receipt-owned logs only; each full comparison retains two passing
    # ready report sets. Failed receipts remain visible and are never selected.
    from retained_artifacts import Store, archive, retire
    from maintain_performance_artifacts import owned_lease, no_game_processes
    ready=[]
    for p in sorted(folder.parent.glob('*/run.json')):
        value=json.loads(p.read_text())
        if value.get('schema')==1 and value.get('passed') is True and not (p.parent/'logs.archive.json').exists() and not any((p.parent/pin).exists() for pin in ('.retain','RETAIN_READY')):
            ready.append((p.parent,value))
    selected=ready[:-2]
    if not selected:return {'archived':[]}
    no_game_processes()
    result=[]
    with owned_lease(ROOT/'reports/retained_artifacts/writer',ROOT):
        store=Store(ROOT/'reports/retained_artifacts/chunks')
        for root, receipt in selected:
            members=[]
            for trial in receipt['trials']:
                target=Path(trial['command'][trial['command'].index('--log-file')+1]).parent
                target.resolve().relative_to(root.resolve())
                members.extend(str((target/name).relative_to(root)) for name in ('console.log','engine.log') if (target/name).is_file())
            if members:
                manifest=root/'logs.archive.json'
                archived=archive(root,members,manifest,store,{'kind':'completed-world-loading-comparison','run_sha256':sha(root/'run.json')})
                result.append({'manifest':str(manifest),'retired_bytes':retire(archived,store,root)})
    return {'archived':result}


def execute_measurement(command, target, launch_inputs):
    # execute() reserves profiling before its launch hook. Archive exclusion
    # must come second, and survive process exit even if input capture refuses.
    guards=[]
    def pre_launch():
        guard=measurement_lease()
        guard.__enter__()
        guards.append(guard)
        wait_idle()
        return launch_inputs()
    try:
        wait_idle()
        return execute(command,target,300,'STARTUP_BENCHMARK ok=true',
                       isolated_render=True,process_observer=RenderIsolation,pre_launch=pre_launch)
    except (OSError,RuntimeError) as error:
        return {'passed':False,'exit_code':None,'timed_out':False,'launch_error':str(error),'diagnostics':[]}
    finally:
        for guard in reversed(guards):guard.__exit__(None,None,None)


def source_identity():
    digest = hashlib.sha256()
    count = 0
    for folder in ('addons', 'demo'):
        for path in sorted((ROOT / folder).rglob('*')):
            if not path.is_file() or path.suffix not in {'.gd', '.gdshader', '.gdshaderinc', '.dll', '.res', '.tres', '.tscn', '.json', '.import', '.png', '.trtex'}:
                continue
            if 'derived_render' in path.parts and path.name != 'current.json':
                continue
            digest.update(path.relative_to(ROOT).as_posix().encode() + b'\0' + sha(path).encode() + b'\0')
            count += 1
    digest.update((ROOT / 'project.godot').read_bytes())
    # These modules are eagerly loaded once. Editing their files while this
    # controller is queued does not change its already loaded implementation.
    for name,value in sorted(LOADED_HARNESS.items()):
        digest.update(name.encode()+b'\0'+value.encode()+b'\0')
        count+=1
    return dict(sha256=digest.hexdigest(), files=count)


def fixture_identity(slot):
    worlds = Path(os.environ['APPDATA']) / 'Godot/app_userdata/TerraForest/worlds'
    result = {}
    for member in sorted(worlds.glob(slot + '.*')):
        for path in sorted(member.rglob('*')) if member.is_dir() else [member]:
            if not path.is_file():
                continue
            if path.stat().st_size == 0 and ('lease' in path.name or 'lock' in path.name):
                continue
            result[path.relative_to(worlds).as_posix()] = sha(path)
    return result


def main():
    # Keep one reservation across cold and warm, including their preparation.
    # Inner executions borrow it; another native build cannot split a pair.
    from runtime_slot import RuntimeSlot
    with RuntimeSlot(ROOT,exclusive=True):
        with measurement_lease():
            return _measure_main()


def loading_schedule_arguments(landscape,startup):
    flags=[]
    if landscape in ("pipeline","gpu"):flags.append("--benchmark-pipeline-landscape")
    if landscape=="gpu":flags.append("--benchmark-gpu-landscape")
    if startup=="overlap":flags.append("--benchmark-parallel-startup")
    return flags


def loading_schedule_matches(command,landscape,startup):
    flags={"--benchmark-pipeline-landscape","--benchmark-gpu-landscape","--benchmark-parallel-startup"}
    return flags.intersection(command)==set(loading_schedule_arguments(landscape,startup))


def loading_schedule_verified(loading,landscape,startup):
    if landscape=='gpu':
        profiles=[r.get('region_stages',{}).get('pipeline',{}).get('gpu',{}) for r in loading.get('profile',{}).get('work',[])]
        if not any(p.get('calls',0)>0 for p in profiles) or any(p.get('failures',0)>0 for p in profiles):return False
    if startup=='overlap':
        forest=loading.get('forest_preparation',{}).get('timings',{})
        if not loading.get('resources',{}).get('parallel_decode') or not forest.get('cpu_only') or not forest.get('published') or forest.get('overlap_ms',0)<=0:return False
    return True


def _measure_main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--slot', required=True)
    parser.add_argument('--repeat', type=int, choices=(1, 2), default=1)
    parser.add_argument('--mode', choices=('both', 'live', 'baked'), default='both')
    parser.add_argument('--forest-schedule', choices=('late', 'early'), default='late', help='Compare the same private forest build launched at its consumer or at scene startup')
    parser.add_argument('--landscape-schedule', choices=('batches', 'pipeline', 'gpu'), default='batches', help='Compare bounded native batches, CPU pipelining or experimental GPU vertex reconstruction')
    parser.add_argument('--startup-schedule', choices=('serial', 'overlap'), default='serial', help='Overlap private forest CPU preparation with scene construction and allow managed resource subthreads')
    parser.add_argument('--resume-warm', type=Path, help='Reuse the verified cold trial cache from this exact completed report; mode must be explicit')
    parser.add_argument('--cold-only', action='store_true', help='Measure one cold trial; keep its owned cache for a separate warm continuation')
    args = parser.parse_args()
    if args.cold_only and (args.mode=='both' or args.repeat!=1 or args.resume_warm):parser.error('Cold-only requires one explicit mode')
    registry = json.loads((ROOT / 'reports/artifact_retention/owned_worlds.json').read_text())
    if not args.slot.startswith('StartupBench_') or args.slot not in registry:
        parser.error('Choose an existing registered StartupBench fixture; this launcher never clones or creates a world')
    fixture = fixture_identity(args.slot)
    if not fixture or args.slot + '.trw' not in fixture:
        parser.error('The fixture is cold archived or absent; choose a ready fixture')
    config, _ = parse_args([])
    resume=None
    if args.resume_warm:
        if args.mode=='both' or args.repeat!=1:parser.error('Warm continuation requires one explicit mode')
        source=args.resume_warm.resolve();source.relative_to((ROOT/'reports/world_loading_bake').resolve())
        previous=json.loads(source.read_text())
        if previous.get('launcher_sha256')!=sha(Path(__file__)):
            parser.error('Continuation launcher identity differs from its cold partner')
        cold=[t for t in previous['trials'] if t['mode']==args.mode and t['temperature']=='cold' and t.get('functional_passed')]
        if len(cold)!=1 or previous['slot']!=args.slot or previous['before']!=source_identity() or cold[0]['test_sha256']!=sha(ROOT/'tests/startup_benchmark.gd'):
            parser.error('Continuation inputs differ from the verified cold source/driver identity')
        if ('--benchmark-early-forest' in cold[0]['command']) != (args.forest_schedule=='early'):
            parser.error('Warm continuation must use its cold partner\'s forest schedule')
        if not loading_schedule_matches(cold[0]['command'],args.landscape_schedule,args.startup_schedule):
            parser.error('Warm continuation must use its cold partner landscape/GPU/startup schedule')
        if previous['fixture_sha256']!=hashlib.sha256(json.dumps(fixture,sort_keys=True).encode()).hexdigest():parser.error('Continuation fixture changed')
        cache=next(x.split('=',1)[1] for x in cold[0]['command'] if x.startswith('--derived-cache='))
        import re
        if not re.fullmatch(r'user://world_loading_[0-9a-f]{32}',cache):parser.error('Invalid owned cache identity')
        cache_path=Path(os.environ['APPDATA'])/'Godot/app_userdata/TerraForest'/cache[7:]
        if not cache_path.is_dir():parser.error('Cold cache is no longer ready')
        resume=dict(source=str(source),cache=cache,cold_trial=cold[0])
    wait_idle()
    mode_count=2 if args.mode=='both' else 1
    trial_count=1 if resume or args.cold_only else args.repeat*mode_count*2
    cache_headroom=64*2**20*(1 if resume else args.repeat*mode_count)
    admission = admit(ROOT, report_bytes=(256+512*trial_count)*2**10, scratch_bytes=cache_headroom, world_bytes=0,
                      limits=loading_experiment_limits(['res://tests/startup_benchmark.gd','--benchmark-complete-load']))
    stamp = datetime.datetime.now(datetime.timezone.utc).strftime('%Y%m%dT%H%M%S%fZ')
    folder = ROOT / 'reports/world_loading_bake' / stamp
    folder.mkdir(parents=True)
    record = dict(schema=1, slot=args.slot, forest_schedule=args.forest_schedule, landscape_schedule=args.landscape_schedule, startup_schedule=args.startup_schedule, launcher_sha256=sha(Path(__file__)), harness=LOADED_HARNESS, admission=admission, before=source_identity(), fixture_sha256=hashlib.sha256(json.dumps(fixture, sort_keys=True).encode()).hexdigest(), fixture_files=len(fixture), trials=[], **revision_metadata())
    if resume:record['warm_continuation']=resume
    receipt = folder / 'run.json'
    prep = godot_process.run([config.godot, '--headless', '--path', str(ROOT), '--log-file', str(folder/'preparation.engine.log'), '--script', 'res://tools/ensure_render_bake.gd'], capture_output=True, text=True, timeout=120)
    record['preparation'] = dict(exit_code=prep.returncode, output=(prep.stdout+prep.stderr)[-65536:])
    if prep.returncode or 'ERROR:' in prep.stdout+prep.stderr:
        receipt.write_text(json.dumps(record,separators=(',',':'))+'\n')
        raise RuntimeError('Render bake preparation failed: '+str(receipt))
    record['before'] = source_identity()
    # Admission and preparation may wait long enough for an authored change or
    # native rebuild. A warm cache must still match its cold partner at launch.
    if resume and record['before'] != previous['before']:
        record.update(passed=False, functional_passed=False,
                      cancelled_before_engine_launch=True,
                      reason='Continuation source changed during admission/preparation; rerun a matching cold trial')
        receipt.write_text(json.dumps(record,separators=(',',':'))+'\n')
        raise RuntimeError(record['reason']+': '+str(receipt))
    receipt.write_text(json.dumps(record,separators=(',',':'))+'\n')
    all_passed = True
    functional_passed = True
    for iteration in range(args.repeat):
        modes = (('live', 'baked') if iteration % 2 == 0 else ('baked', 'live')) if args.mode=='both' else (args.mode,)
        for mode in modes:
            cache = resume['cache'] if resume else 'user://world_loading_' + uuid.uuid4().hex
            pair_ok = True
            pair_supported = True
            for temperature in (('warm',) if resume else ('cold',) if args.cold_only else ('cold','warm')):
                target = folder / f'{iteration}_{mode}_{temperature}'
                target.mkdir()
                command = [config.godot, '--path', str(ROOT), '--log-file', str(target/'engine.log'), '--windowed', '--resolution', '1920x1080', '--max-fps', '60', '--script', 'res://tests/startup_benchmark.gd', '--', '--benchmark-output='+target.as_posix(), '--benchmark-slot='+args.slot, '--benchmark-through-control', '--benchmark-complete-load', '--benchmark-no-captures', '--derived-cache='+cache, '--isolated-render']
                # Reuse the runner's just-before-launch idle recheck, after its
                # storage preflight; a check before preflight alone races labs.
                command.extend(['--lab-run-id='+uuid.uuid4().hex,'--lab-wait-launch'])
                if mode == 'live':
                    command.append('--benchmark-live-render')
                if args.forest_schedule=='early':
                    command.append('--benchmark-early-forest')
                command.append('--benchmark-landscape-profile')
                command.extend(loading_schedule_arguments(args.landscape_schedule,args.startup_schedule))
                if temperature == 'cold':
                    command.append('--benchmark-render-proof')
                trial = dict(mode=mode, temperature=temperature, iteration=iteration, command=command, test_sha256=sha(ROOT/'tests/startup_benchmark.gd'))
                def capture_launch_inputs():
                    actual=source_identity()
                    # Admission can be long. Establish the first cold input at
                    # actual launch, then require that exact identity for warm.
                    if not record['trials'] and not resume:
                        if actual!=record['before']:record['prepared_source']=record['before']
                        record['before']=actual
                    if actual!=record['before']:
                        raise OSError('Loading inputs changed during preflight; no engine launched for this trial')
                    trial['launch_source']=actual
                    trial['archive_writer_lease']=True
                    receipt.write_text(json.dumps(record,separators=(',',':'))+'\n')
                    return actual
                # Refusal follows the normal failed-trial lifecycle, so an
                # interrupted warm pair still registers its unique cache.
                trial['result'] = execute_measurement(command,target,capture_launch_inputs)
                trial['source_unchanged'] = trial['result'].get('process_observer',{}).get('source_after') == trial.get('launch_source',record['before'])
                trial['fixture_unchanged'] = fixture_identity(args.slot) == fixture
                result_file = target/'result.json'
                trial['loading'] = json.loads(result_file.read_text()) if result_file.exists() else {}
                profile = trial['loading'].get('pack_mesh_profile', {})
                bake_profile = trial['loading'].get('render_bake', {})
                trial['render_path_verified'] = (profile.get('lod_calls', 0) > 0) if mode == 'live' else (profile.get('lod_calls', -1) == 0 and bake_profile.get('hits', 0) > 0)
                trial['schedule_verified']=loading_schedule_verified(trial['loading'],args.landscape_schedule,args.startup_schedule)
                trial['passed'] = trial['schedule_verified'] and trial['result']['passed'] and trial['source_unchanged'] and trial['fixture_unchanged'] and trial['render_path_verified']
                trial['functional_passed'] = trial['schedule_verified'] and bool(trial['loading'].get('ok')) and trial['source_unchanged'] and trial['fixture_unchanged'] and trial['render_path_verified'] and trial['result'].get('process_observer',{}).get('passed',False)
                known_warning=['WARNING: 1 ObjectDB instance was leaked at exit (run with `--verbose` for details).']
                trial['diagnostic_continuation'] = trial['functional_passed'] and trial['result'].get('exit_code')==0 and not trial['result'].get('timed_out') and trial['result'].get('diagnostics')==known_warning
                pair_supported = pair_supported and (trial['passed'] or trial['diagnostic_continuation'])
                pair_ok = pair_ok and trial['passed']
                all_passed = all_passed and trial['passed']
                functional_passed = functional_passed and trial['functional_passed']
                record['trials'].append(trial)
                receipt.write_text(json.dumps(record,separators=(',',':'))+'\n')
                print(('PASS' if trial['passed'] else 'FAIL'), mode, temperature, 'control_ms=',trial['loading'].get('controllable_ms'), flush=True)
                if not (trial['passed'] or trial['diagnostic_continuation']):
                    break
            cache_command = ['--temporary', '--derived-cache='+cache]
            try:
                cache_result={'retained_for_warm':True,'cache':cache} if args.cold_only else finalize_cache(cache_command,pair_ok)
            except (OSError,ValueError) as error:
                cache_result={'pending':True,'cache':cache,'reason':str(error),'retry':'Normal cache retention after the recorded owner exits; evidence and worlds remain intact'}
            record.setdefault('cache_retention', []).append(cache_result)
            receipt.write_text(json.dumps(record,separators=(',',':'))+'\n')
            if not pair_supported:
                break
        if not functional_passed:
            break
    record['passed'] = all_passed
    record['functional_passed'] = functional_passed
    record['after'] = source_identity()
    record['harness_on_disk_after']=harness_identity()
    record['harness_changed_on_disk']=record['harness_on_disk_after']!=LOADED_HARNESS
    record['scope'] = 'Full existing furnished-world browser-to-map/readiness/control, normal content and entry enabled, 1920x1080 isolated rendering. Cold=absent task-owned terrain cache; existing OS/driver and certified world-map caches are not flushed. Source engine, not installed export.'
    receipt.write_text(json.dumps(record,separators=(',',':'))+'\n')
    try:
        record['retention']=retain_logs(folder,record)
    except (OSError,ValueError) as error:
        record['retention']={'pending':True,'reason':str(error),'retry':'Next idle world-loading comparison'}
    receipt.write_text(json.dumps(record,separators=(',',':'))+'\n')
    print(('PASS' if all_passed else 'FAIL'), receipt, flush=True)
    return 0 if all_passed else 1


# Eager imports prevent a later native/render launch from picking up a different
# helper midway through cold/warm or a shared-controller landscape comparison.
_binding_before=harness_identity()
for _helper in _binding_before:
    if _helper!='measure_world_loading.py':importlib.import_module(Path(_helper).stem)
LOADED_HARNESS=harness_identity()
if LOADED_HARNESS!=_binding_before:
    raise RuntimeError('Measurement helper changed during import; restart in a fresh process')


if __name__ == '__main__':
    raise SystemExit(main())
