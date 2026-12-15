# SPDX-License-Identifier: 0BSD
"""M03 bounded stage checks, explicit owned fixtures and original-data guards."""
import argparse
import hashlib
from contextlib import contextmanager
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import os
import json
from pathlib import Path
import re
import subprocess
import time
from threading import Thread, Event

from development_storage import admit
import check_workshop_variant as guard
from check_workshop_variant import (ROOT, REPO, protection_bytes, sha,
                                    user_files, put_compressed, run_test, FOCUSED)

BASE = ROOT / 'reports/building_addon'
SUPPORTED = set(FOCUSED) | {'construction_inventory', 'content_models', 'world_persistence',
    'package_download', 'prepared_addon_download',
    'building_addon_export', 'building_addon_roundtrip', 'building_addon_lifecycle',
    'building_addon_world'}
# The performance chat explicitly owns these diagnostic files. They are not
# inputs to the selected M03 drivers. Record concurrent revisions, never reset
# them or call an intentional external edit an M03 preservation pass by itself.
LIVE_EXTERNAL = {'TerraForest/tests/walking_performance.gd',
                 'TerraForest/tools/run_walking_lab.py',
                 'TerraForest/tools/run_godot_check.py',
                 'TerraForest/tools/development_storage.py',
                 'TerraForest/tools/retained_artifacts.py',
                 'TerraForest/docs/DEVELOPMENT_RETENTION.md'}


@contextmanager
def serve_archive(path):
    """Serve only the admitted artifact on loopback; no directory or write API."""
    path = path.resolve()
    if not path.is_relative_to(ROOT/'.build/building_addon') or not path.is_file() or path.stat().st_size>64*1024*1024:
        raise ValueError('Expected one receipt-owned bounded building archive')
    class Handler(BaseHTTPRequestHandler):
        def do_GET(self):
            if self.path!='/building.zip':self.send_error(404);return
            self.send_response(200)
            self.send_header('Content-Length', str(path.stat().st_size))
            self.end_headers()
            with path.open('rb') as stream:
                while data:=stream.read(65536):self.wfile.write(data)
        def log_message(self, *_):pass
    server=ThreadingHTTPServer(('127.0.0.1',0),Handler)
    worker=Thread(target=server.serve_forever,daemon=True);worker.start()
    try:yield f'http://127.0.0.1:{server.server_port}/building.zip'
    finally:server.shutdown();server.server_close();worker.join()


@contextmanager
def process_cpu_probe(folder):
    """Test-only process and newly owned export-thread CPU counters."""
    import ctypes
    from ctypes import wintypes
    from windows_process_metrics import ProcessMetrics
    folder.mkdir(parents=True);stop=Event();rows=[]
    def observe():
        reader=None;pid=None;start=None;index=0;baseline=set();handles=[];worker_starts=[]
        class Entry(ctypes.Structure):
            _fields_=[('size',wintypes.DWORD),('usage',wintypes.DWORD),('tid',wintypes.DWORD),('pid',wintypes.DWORD),('base',wintypes.LONG),('delta',wintypes.LONG),('flags',wintypes.DWORD)]
        def threads():
            kernel=reader.kernel
            kernel.CreateToolhelp32Snapshot.argtypes=[wintypes.DWORD,wintypes.DWORD];kernel.CreateToolhelp32Snapshot.restype=wintypes.HANDLE
            kernel.Thread32First.argtypes=[wintypes.HANDLE,ctypes.POINTER(Entry)];kernel.Thread32Next.argtypes=kernel.Thread32First.argtypes
            snapshot=kernel.CreateToolhelp32Snapshot(4,0)
            if snapshot==wintypes.HANDLE(-1).value:raise ctypes.WinError(ctypes.get_last_error())
            result=set();entry=Entry();entry.size=ctypes.sizeof(entry)
            try:
                valid=kernel.Thread32First(snapshot,ctypes.byref(entry))
                while valid:
                    if entry.pid==pid:result.add(entry.tid)
                    valid=kernel.Thread32Next(snapshot,ctypes.byref(entry))
            finally:kernel.CloseHandle(snapshot)
            return result
        def thread_cpu(handle):
            values=[wintypes.FILETIME() for _ in range(4)]
            if not reader.kernel.GetThreadTimes(handle,*[ctypes.byref(v) for v in values]):raise ctypes.WinError(ctypes.get_last_error())
            return sum((v.dwHighDateTime<<32)|v.dwLowDateTime for v in values[2:])/10
        try:
            while not stop.wait(.001) and index<15:
                trial=index//3;point=('begin','worker','end')[index%3]
                request=folder/f'{trial}_{point}.request.json'
                if not request.is_file():continue
                response={'ok':False}
                try:
                    if request.stat().st_size>1024:raise ValueError('CPU boundary request limit')
                    value=json.loads(request.read_bytes())
                    if type(value.get('pid')) is not int or value['pid']<=0:raise ValueError('Invalid owned process')
                    if reader is None:
                        pid=value['pid'];reader=ProcessMetrics(pid)
                        reader.kernel.OpenThread.argtypes=[wintypes.DWORD,wintypes.BOOL,wintypes.DWORD];reader.kernel.OpenThread.restype=wintypes.HANDLE
                        reader.kernel.GetThreadTimes.argtypes=[wintypes.HANDLE]+[ctypes.POINTER(wintypes.FILETIME)]*4;reader.kernel.GetThreadTimes.restype=wintypes.BOOL
                    if value['pid']!=pid:raise ValueError('CPU boundary PID changed')
                    reader.sample();ticks=reader.previous['process_cpu_100ns']
                    if point=='begin':start=ticks;baseline=threads()
                    response={'ok':True,'pid':pid,'trial':trial,'point':point,'cpu_us':0 if point=='begin' else (ticks-start)/10,'ticks_100ns':ticks}
                    if point=='worker':
                        added=threads()-baseline
                        if not added:raise ValueError('No newly owned export thread')
                        for tid in added:
                            handle=reader.kernel.OpenThread(0x40,False,tid)
                            if not handle:raise ctypes.WinError(ctypes.get_last_error())
                            handles.append(handle)
                        worker_starts=[thread_cpu(handle) for handle in handles]
                        response['worker_threads']=sorted(added)
                        response['probe_setup_cpu_us']=sum(worker_starts)
                    if point=='end':
                        if not handles:raise ValueError('Export CPU handles unavailable')
                        ended=[thread_cpu(handle) for handle in handles]
                        if len(ended)!=len(worker_starts) or any(value<began for value,began in zip(ended,worker_starts)):
                            raise ValueError('Invalid owned-worker CPU interval')
                        response['worker_lifetime_cpu_us']=sum(ended)
                        response['probe_setup_cpu_us']=sum(worker_starts)
                        response['worker_cpu_us']=sum(value-began for value,began in zip(ended,worker_starts))
                        for handle in handles:reader.kernel.CloseHandle(handle)
                        handles=[];worker_starts=[]
                except Exception as error:response={'ok':False,'reason':str(error)}
                rows.append(response)
                temporary=folder/f'{trial}_{point}.ack.pending'
                temporary.write_text(json.dumps(response))
                temporary.replace(folder/f'{trial}_{point}.ack.json')
                index+=1
        finally:
            if reader is not None:
                for handle in handles:reader.kernel.CloseHandle(handle)
                reader.close()
    worker=Thread(target=observe,daemon=True);worker.start()
    try:yield rows
    finally:stop.set();worker.join()


def wait_runtime(timeout=900):
    """Observe the shared queue; never stop another game or compiler process."""
    if os.name!='nt':return
    command=("Get-CimInstance Win32_Process | Where-Object { "
             "$_.Name -match 'godot|TerraForest|zig|clang|ld.lld' } | "
             "Select-Object ProcessId,Name | ConvertTo-Json -Compress")
    deadline=time.monotonic()+timeout;quiet=None;announced=False
    while time.monotonic()<deadline:
        value=subprocess.check_output(['powershell','-NoProfile','-Command',command],text=True).strip()
        jobs=json.loads(value) if value else []
        if jobs:
            quiet=None
            if not announced:print('Waiting for the shared game/build queue',flush=True);announced=True
        elif quiet is None:quiet=time.monotonic()
        elif time.monotonic()-quiet>=6:return
        time.sleep(2)
    raise RuntimeError('Shared game/build queue remains occupied; no M03 engine started')


def protected(full=False):
    # Native read-only archive owners may exclusively hold an empty .lock.
    # Its digest is exactly SHA256(empty), determined by current zero size;
    # every payload and nonempty lock still receives the normal byte read.
    ordinary_sha = guard.sha
    def content_sha(path):
        if path.name.endswith('.lock') and path.stat().st_size == 0:
            return hashlib.sha256(b'').hexdigest()
        return ordinary_sha(path)
    guard.sha = content_sha
    try:
        return guard.protected(full)
    finally:
        guard.sha = ordinary_sha


def original_files():
    """Keep S00 immutable; explicit later user revisions form a checked chain."""
    baseline = BASE/'baseline.json'
    values = json.loads(baseline.read_bytes())['original_files'].copy()
    reconciliation = BASE/'user_revisions.json'
    if reconciliation.is_file():
        record = json.loads(reconciliation.read_bytes())
        if record['baseline_sha256'] != sha(baseline):
            raise ValueError('User revision chain has another original baseline')
        for name,value in record.get('extra_original_files', {}).items():
            if name in values or not name.startswith('TerraForest/addons/volumetric_terrain/bin/'):
                raise ValueError('Unexpected additional user-owned path: '+name)
            values[name]=value
        for revision in record['revisions']:
            for name, row in revision['files'].items():
                if name not in values or values[name] != row['before']:
                    raise ValueError('Unmapped or discontinuous user revision: '+name)
                values[name] = row['after']
    return values


def expected_protection():
    baseline=BASE/'baseline.json'
    reference=json.loads(baseline.read_bytes())['protected']
    revisions=BASE/'protection_revisions.json'
    if revisions.is_file():
        record=json.loads(revisions.read_bytes())
        if record['baseline_sha256']!=sha(baseline):
            raise ValueError('Saved-data revision chain has another original baseline')
        for revision in record['revisions']:
            if revision['before']!=reference:
                raise ValueError('Discontinuous saved-data revision chain')
            reference=revision['after']
    path=ROOT/reference['path']
    if sha(path)!=reference['sha256']:raise ValueError('Saved-data manifest changed')
    return json.loads(protection_bytes(path))


def isolated_persistence(folder, scratch, arguments):
    """Keep the frozen K05 assertions; relocate its facade's hidden disk roots."""
    facade=ROOT/'addons/volumetric_terrain/terrain_world.gd'
    original=facade.read_text(encoding='utf-8')
    assert original.count('user://')==3, 'Reaudit changed persistence disk roots'
    user=scratch/'user';user.mkdir(exist_ok=True)
    adapted=scratch/'terrain_world.gd'
    adapted.write_text(original.replace('user://',user.as_posix()+'/'),encoding='utf-8')
    ordinary=guard.godot_process.start
    def launch(command,*args,**kwargs):
        driver=Path(command[command.index('--script')+1])
        assert driver.parent==scratch and driver.name=='world_persistence.gd'
        text=driver.read_text(encoding='utf-8')
        source='res://addons/volumetric_terrain/terrain_world.gd'
        assert text.count(source)==1
        driver.write_text(text.replace(source,adapted.as_posix()),encoding='utf-8')
        return ordinary(command,*args,**kwargs)
    guard.godot_process.start=launch
    try:row=run_test('world_persistence',folder,scratch,False,arguments)
    finally:guard.godot_process.start=ordinary
    row['facade_path_only_adaptation']={'source':facade.relative_to(ROOT).as_posix(),
        'source_sha256':sha(facade),'driver_sha256':sha(adapted),
        'edits':'Only three user:// save/cache directory literals relocated; same original native terrain and persistence implementation, unchanged K05 assertions.'}
    row['facade_evidence']=put_compressed(folder/'terrain_world.gd.z',adapted.read_bytes())
    return row


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--stage', required=True)
    parser.add_argument('--tests', nargs='*', default=[])
    parser.add_argument('--rendered', action='store_true')
    parser.add_argument('--argument', action='append', default=[])
    parser.add_argument('--report-kib', type=int, default=128)
    parser.add_argument('--initialize', action='store_true')
    parser.add_argument('--serve-archive', type=Path)
    parser.add_argument('--lifecycle-phases', nargs='+', choices=('cycles','absent','reinstall'))
    parser.add_argument('--world-phases', nargs='+', choices=('export','place','absent','reinstall','paid-controls','inspect','complete-paid'))
    args = parser.parse_args()
    if any(name not in SUPPORTED or not (ROOT/'tests'/f'{name}.gd').is_file()
           for name in args.tests):
        parser.error('Selector needs an audited path-safe M03 adapter before admission')
    if args.lifecycle_phases and args.tests!=['building_addon_lifecycle']:
        parser.error('Fresh-process sequence needs the single lifecycle selector')
    if args.world_phases and (args.tests!=['building_addon_world'] or not args.rendered or args.lifecycle_phases):
        parser.error('World sequence needs its single rendered selector')
    if not re.fullmatch('[a-z0-9_]{1,48}', args.stage):
        parser.error('Invalid stage')
    if not 16 <= args.report_kib <= 2048:
        parser.error('Explicit report forecast must be 16..2048 KiB')
    wait_runtime()
    allocation = admit(ROOT, report_bytes=args.report_kib*1024,
                       scratch_bytes=64*1024*1024, world_bytes=0)
    stamp = time.strftime('%Y%m%dT%H%M%SZ', time.gmtime())
    folder = BASE / args.stage / stamp
    work = ROOT / '.build/building_addon' / args.stage / stamp
    folder.mkdir(parents=True)
    work.mkdir(parents=True)
    saved, working = protected(full=True), user_files()
    path = BASE / 'baseline.json'
    if args.initialize:
        if path.exists():
            raise ValueError('Never overwrite the original baseline')
        originals = {p:v for p,v in working.items()
                     if p != 'TerraForest/tools/check_building_addon.py'}
        old = ROOT/'reports/workshop_variant/s00_focused_repeat/20261130T194453_2b4a69/protected.archive.json'
        if json.loads(protection_bytes(old)) == saved:
            protection = {'path':old.relative_to(ROOT).as_posix(), 'sha256':sha(old)}
        else:
            target = BASE/'protected.json.z'
            put_compressed(target, json.dumps(saved,separators=(',',':')).encode())
            protection = {'path':target.relative_to(ROOT).as_posix(), 'sha256':sha(target)}
        prior = {'head':subprocess.check_output(['git','rev-parse','HEAD'],cwd=REPO).decode().strip(),
                 'original_files':originals, 'protected':protection,
                 'protected_files':len(saved), 'admission':allocation,
                 'scope':'Fresh M03 user baseline; existing uncommitted changes are never restored to older M01/M02 hashes.'}
        path.write_text(json.dumps(prior,indent=2)+'\n')
    prior = json.loads(path.read_bytes())
    expected = expected_protection()
    assert saved == expected, 'Saved data changed; preserve and reconcile'
    def original_changes():
        return {p:{'expected':v,'observed':sha(REPO/p) if (REPO/p).is_file() else None}
                for p,v in original_files().items()
                if not (REPO/p).is_file() or sha(REPO/p)!=v}
    changes=original_changes()
    assert not (set(changes)-LIVE_EXTERNAL), 'Original working edit changed; do not overwrite'
    record = {'stage':args.stage,'status':'Running','admission':allocation,
              'head':subprocess.check_output(['git','rev-parse','HEAD'],cwd=REPO).decode().strip(),
              'engine_sha256':sha(guard.ENGINE),
              'user_revision_sha256':sha(BASE/'user_revisions.json') if (BASE/'user_revisions.json').is_file() else None,
              'checks':[],'working_files':working,
              'concurrent_external_diagnostics':changes,
              'scope':'Explicit selected controls; audited path-only M02 adapter. New world phases require explicit owned roots.',
              'lifecycle':'Main checkout; bounded exact compressed drivers/logs/telemetry, two ready per family; older receipt-owned evidence retained losslessly. No source copy/new world/export.'}
    mapping=json.loads((ROOT/'docs/BUILDING_ADDON_FILE_MAP.json').read_bytes())
    record['source_files']={row['path']:sha(ROOT/row['path']) for row in mapping['rows']
                            if row['action'] not in {'Preserve/Reuse','Reuse'}
                            and not row['path'].startswith(('docs/','issues/','tools/','tests/'))
                            and (ROOT/row['path']).is_file()}
    def publish():
        (folder/'run.json').write_text(json.dumps(record,separators=(',',':'))+'\n')
    publish()
    jobs=[(name,None) for name in args.tests] if not args.lifecycle_phases else [('building_addon_lifecycle',phase) for phase in args.lifecycle_phases]
    if args.world_phases:jobs=[('building_addon_world',phase) for phase in args.world_phases]
    for name,phase in jobs:
        if not re.fullmatch('[a-z0-9_]+',name):
            raise ValueError('Invalid selector')
        label=name if phase is None else name+'_'+phase
        output,scratch=folder/label,work/label
        output.mkdir();scratch.mkdir()
        wait_runtime()
        arguments=[arg.replace('{output}',(scratch/'outputs').as_posix()) for arg in args.argument]
        if phase is not None:arguments.append(('--phase=' if args.world_phases else '--building-phase=')+phase)
        if name=='world_persistence':
            if args.rendered:raise ValueError('Persistence control is headless')
            row=isolated_persistence(output,scratch,arguments)
        elif name=='building_addon_export':
            probe=scratch/'outputs/cpu'
            with process_cpu_probe(probe) as samples:
                row=run_test(name,output,scratch,args.rendered,[*arguments,'--process-cpu-probe='+probe.as_posix()])
            row['process_cpu_boundaries']=samples
        elif args.serve_archive and name=='building_addon_lifecycle':
            with serve_archive(args.serve_archive) as url:
                row=run_test(name,output,scratch,args.rendered,[*arguments,'--building-url='+url])
        else:row=run_test(name,output,scratch,args.rendered,arguments)
        if phase is not None:row['phase']=phase
        changes=original_changes()
        row['original_files_unchanged']=not changes
        row['concurrent_external_diagnostics']=changes
        row['preservation_passed']=not (set(changes)-LIVE_EXTERNAL)
        row['protected_unchanged']=protected()==expected
        record['checks'].append(row);publish()
        print(json.dumps({k:row.get(k) for k in ['test','passed','exit','assertions_passed','diagnostics','original_files_unchanged','protected_unchanged']}),flush=True)
        assert row['preservation_passed'] and row['protected_unchanged']
        if phase is not None and not row['passed']:break
        if sum(p.stat().st_size for p in folder.rglob('*') if p.is_file()) > args.report_kib*1024:
            raise RuntimeError('Report forecast exceeded; exact evidence retained')
    record['status']='Completed'
    record['protected_unchanged']=protected(full=True)==expected
    record['passed']=all(r['passed'] for r in record['checks']) and record['protected_unchanged']
    publish()
    print(json.dumps({'receipt':str(folder/'run.json'),'passed':record['passed']}),flush=True)
    return int(not record['passed'])


if __name__ == '__main__':
    raise SystemExit(main())
