# SPDX-License-Identifier: 0BSD
"""Bounded network-document controls with current save and input identities."""
import argparse
import json
import os
from pathlib import Path
import re
import socket
import statistics
import subprocess
import time

from check_workshop_variant import ROOT, REPO, ENGINE, sha, git, put_compressed, run_test, user_files, protection_bytes
from check_building_addon import protected
from development_storage import admit
from runtime_slot import RuntimeSlot
from resource_limits import ResourceMonitor
from generate_api_reference import identity as api_identity
from retained_artifacts import Store, archive, retire
from maintain_homestead_captures import owned_lease

BASELINE = ('building_authoring', 'addon_loopback', 'package_lifecycle', 'package_save_retention')
ALLOWED = set(BASELINE) | {'network_wire', 'network_document', 'network_replication', 'network_replica_bounds', 'network_restart', 'network_lifecycle', 'network_client_ui', 'network_impairment', 'network_cost'}


def wait_project_runtime(timeout=900):
    """Functional checks serialize shared sources, not unrelated open projects.

    Ambiguous engine invocations and all native builders still block. Concurrent
    unrelated projects are retained as a qualification limit, never terminated.
    """
    deadline = time.monotonic()+timeout
    while True:
        command = ("Get-CimInstance Win32_Process | Where-Object { "
                   "$_.Name -match 'godot|TerraForest|zig|clang|ld.lld' } | "
                   "Select-Object ProcessId,Name,CommandLine | ConvertTo-Json -Compress")
        raw = subprocess.check_output(['powershell','-NoProfile','-Command',command],text=True).strip()
        rows = json.loads(raw) if raw else []
        if isinstance(rows,dict):rows=[rows]
        blocked=[];foreign=[]
        for row in rows:
            line=row.get('CommandLine') or ''
            projects=re.findall(r'"([^"\r\n]+[/\\]project\.godot)"',line,re.I)
            if ('godot' in row['Name'].lower() and len(projects)==1
                and Path(projects[0]).is_absolute() and Path(projects[0]).is_file()
                and not Path(projects[0]).resolve().is_relative_to(REPO.resolve())
                and str(REPO).lower() not in line.lower()):
                foreign.append({'pid':row['ProcessId'],'name':row['Name'],'scope':'separate explicit project; no performance qualification'})
            else:blocked.append(row['ProcessId'])
        if not blocked:return foreign
        if time.monotonic()>=deadline:raise RuntimeError('Shared project/build runtime remains occupied')
        time.sleep(2)


def retain_outputs(tests):
    """Keep two ready runs; pin the shared immutable protection baseline.

    Completed failed attempts remain failed in their ready receipt. Their exact
    output can be reconstructed from evidence.archive.json like passing output.
    """
    groups = []
    for path in (ROOT/'reports/network_document').glob('*/*/run.json'):
        value = json.loads(path.read_text())
        if value.get('status') != 'Completed' or (path.parent/'evidence.archive.json').exists():continue
        if 'stage' not in value or 'source_manifest' not in value:continue  # Protection/parser metadata is not a functional capture batch.
        if path.parent.parent.name == 's00_before':continue  # Shared protection pin.
        if sorted(row['test'] for row in value.get('checks', [])) == sorted(tests):groups.append(path)
    for path in sorted(groups)[:-1]:
        folder = path.parent
        if (folder/'.retain').exists():continue
        admit(ROOT, report_bytes=16*1024, world_bytes=0)
        with owned_lease(ROOT/'reports/retained_artifacts/writer', ROOT):
            store = Store(ROOT/'reports/retained_artifacts/chunks')
            record = archive(folder, [p.name for p in folder.iterdir()], folder/'evidence.archive.json',store,
                             {'kind':'completed-network-document','run_sha256':sha(path)})
            retire(record,store,folder,keep=('run.json',))


def _barrier(path, value):
    temporary=path.with_name(path.name+'.pending')
    temporary.write_text(json.dumps(value,separators=(',',':')))
    temporary.replace(path)


def _paired_cost(phases):
    """Frozen scoped cost gate, not a whole-game frame/latency claim."""
    pairs=[]
    if len(phases)!=10:
        return dict(passed=False,reason='All ten measured phases are required',phases=phases)
    for pair in range(5):
        rows=[row for row in phases if row['pair']==pair]
        before=next((r for r in rows if r['active'] is False),None)
        after=next((r for r in rows if r['active'] is True),None)
        if before is None or after is None or min(before['process_cpu_ms'],after['process_cpu_ms'])<=0:
            return dict(passed=False,reason='Each pair needs two positive process CPU observations',phases=phases)
        pairs.append(dict(pair=pair,cpu_ratio=after['process_cpu_ms']/before['process_cpu_ms'],
                          cpu_delta_ms=after['process_cpu_ms']-before['process_cpu_ms'],
                          private_delta_bytes=after['private_commit_bytes']-before['private_commit_bytes']))
    median_ratio=statistics.median(r['cpu_ratio'] for r in pairs)
    memory_delta=statistics.median(r['private_delta_bytes'] for r in pairs)
    repeatable=all(r['cpu_delta_ms']>15.625 for r in pairs)
    passed=(all(r['valid'] and r['native_unchanged'] and r['idle_nodes_unchanged'] for r in phases)
            and median_ratio<=1.05 and not repeatable and memory_delta<=1024**2)
    return dict(passed=passed,phases=phases,pairs=pairs,median_cpu_ratio=median_ratio,
                median_private_delta_bytes=memory_delta,all_five_slower_than_cpu_tick=repeatable,
                frozen_gate='Five alternating identical native workloads: median process CPU ratio <=1.05, not all five slower by more than15.625ms, median private-memory delta <=1MiB; all native bytes and idle node counts unchanged.',
                scope='Warm local native dispatch with the optional addon absent or active/idle; explicit Windows process CPU phase boundaries include bounded barrier bookkeeping. Wall time/system load are recorded separately. Cold activation, network latency, frame pacing, WAN and capacity are separate measurements.')


def run_transport(folder, scratch, name='network_document'):
    """One authority and two real clients; no source/world copy or export."""
    with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as probe:
        probe.bind(('127.0.0.1', 0))
        port = probe.getsockname()[1]
    # A rare intervening port claimant is an explicit failed attempt, not a
    # reason to terminate another process or choose a successful sample silently.
    members = []
    started = time.monotonic()
    failure = None
    cpu_phases = []
    cpu_start = None
    phase = 1
    try:
        def launch(role):
            log, engine_log = scratch/(role+'.log'), scratch/(role+'_engine.log')
            rendered = name == 'network_client_ui' and role != 'server'
            display = ['--resolution','1280x720','--max-fps','60'] if rendered else ['--headless']
            command = [str(ENGINE), *display, '--path', str(ROOT), '--log-file', str(engine_log),
                       '--script', str(ROOT/'tests'/(name+'.gd')), '--',
                       '--network-role='+role, '--network-port='+str(port),
                       '--network-output='+scratch.as_posix()]
            stream = log.open('w')
            try:
                if rendered:
                    from isolated_render_process import IsolatedRenderProcess
                    process_type=IsolatedRenderProcess
                else:process_type=subprocess.Popen
                process = process_type(command, cwd=ROOT, stdout=stream, stderr=subprocess.STDOUT,
                                           creationflags=getattr(subprocess, 'CREATE_NO_WINDOW', 0))
            except BaseException:
                stream.close()
                raise
            members.append(dict(role=role, process=process, stream=stream, command=command,
                                monitor=ResourceMonitor(process.pid), log=log))
        for role in (('server',) if name == 'network_cost' else ('server', 'observer', 'writer')):
            launch(role)
        while any(row['process'].poll() is None for row in members):
            if name == 'network_restart' and len(members) == 3 and members[0]['process'].poll() is not None:
                if members[0]['process'].returncode == 0 and (scratch/'authority.bin').is_file():
                    launch('server_restarted')
                else:
                    failure = 'First authority failed before the restart boundary'
            for row in members:row['monitor'].sample()
            if name == 'network_cost' and phase <= 10:
                ready,done=scratch/f'phase_ready_{phase}.json',scratch/f'phase_done_{phase}.json'
                reader=members[0]['monitor'].process
                if cpu_start is None and ready.is_file():
                    cpu_start=reader.sample()
                    _barrier(scratch/f'phase_go_{phase}.json',{'phase':phase})
                if cpu_start is not None and done.is_file():
                    end=reader.sample();value=json.loads(done.read_text())
                    value.update(process_cpu_ms=(end['process_cpu_100ns']-cpu_start['process_cpu_100ns'])/10000,
                                 private_commit_bytes=end['private_commit_bytes'],
                                 system_busy_percent=(100*(1-(end['system_idle_100ns']-cpu_start['system_idle_100ns'])/(end['system_total_100ns']-cpu_start['system_total_100ns']))
                                                      if end['system_total_100ns']>cpu_start['system_total_100ns'] else None),
                                 phase_wall_ms=(end['monotonic_s']-cpu_start['monotonic_s'])*1000)
                    cpu_phases.append(value);_barrier(scratch/f'phase_next_{phase}.json',{'phase':phase})
                    phase+=1;cpu_start=None
            watchdog=120 if name == 'network_cost' else 45
            if time.monotonic()-started > watchdog:failure = f'{watchdog}-second ensemble watchdog'
            # Windows directory entries already carry sizes. A test barrier can
            # atomically rename .pending between enumeration and a later stat;
            # retain the observed size rather than failing an otherwise valid run.
            with os.scandir(scratch) as entries:
                files = [(entry.name,entry.stat(follow_symlinks=False).st_size)
                         for entry in entries if entry.is_file(follow_symlinks=False)]
            if any(size>192*1024 for name,size in files if name.endswith('.log')):
                failure = '192 KiB per-log output limit'
            if sum(size for _,size in files)>8*1024**2:failure = '8 MiB aggregate scratch limit'
            if sum(row['monitor'].private_peak or 0 for row in members)>6*1024**3:
                failure = '6 GiB aggregate sampled private-memory limit'
            if failure:break
            time.sleep(.1)
    finally:
        for row in members:
            process=row['process']
            if process.poll() is None:process.kill()
            process.wait();row['stream'].close();row['monitor'].close()
            if hasattr(process,'close'):process.close()  # Release an owned render desktop after exit.
    results=[]
    for row in members:
        content=row['log'].read_text(errors='replace')
        diagnostics=sorted(set(re.findall(r'(?m)^\s*(?:SCRIPT ERROR:|ERROR:|FAIL\b|WARNING: .*leaked)[^\r\n]*',content)))
        resources=row['monitor'].report()
        intervals=resources.pop('sample_intervals',[])
        if intervals:resources['samples_evidence']=put_compressed(folder/(row['role']+'_samples.json.z'),json.dumps(intervals,separators=(',',':')).encode())
        results.append(dict(role=row['role'],pid=row['process'].pid,exit=row['process'].returncode,command=row['command'],
                            assertions_passed=len(re.findall(r'(?m)^PASS\b',content)),diagnostics=diagnostics,resources=resources))
    outputs=[]
    for path in scratch.iterdir():
        if path.is_file():outputs.append(dict(source=path.name,**put_compressed(folder/(path.name+'.z'),path.read_bytes())))
    cost = _paired_cost(cpu_phases) if name == 'network_cost' else None
    expected = 1 if name == 'network_cost' else (4 if name == 'network_restart' else 3)
    passed=(not failure and len(results)==expected and all(row['exit']==0 and row['assertions_passed']>0 and not row['diagnostics'] for row in results))
    if cost is not None:passed=passed and cost['passed']
    return dict(test=name,passed=passed,assertions_passed=sum(row['assertions_passed'] for row in results),
                seconds=time.monotonic()-started,failure=failure,processes=results,outputs=outputs,
                paired_cost=cost,
                scope=f'{expected} real localhost processes executing the selected source-bound driver; restart keeps the two original clients alive. Rendered interaction, addon publication, full-game/WAN and capacity qualification remain separate gates.')


def inputs(tests):
    # Reuse automatic production dependency discovery, including native binaries
    # and bound world hosts. The unpublished adapter is explicitly tested below.
    _, discovered, _ = api_identity(ROOT, ENGINE)
    paths = {ROOT/name for name in discovered['sources']}
    paths.update(ROOT/'tests'/f'{name}.gd' for name in tests)
    if {'network_replication','network_replica_bounds','network_restart','network_lifecycle','network_client_ui','network_impairment','network_cost'} & set(tests):paths.add(ROOT/'tests/network_document.gd')
    paths.add(ROOT/'addons/structures/prefabs/brick_cottage.tres')
    paths.update(ROOT/'tools'/name for name in ('check_network_document.py','check_workshop_variant.py',
                 'check_building_addon.py','runtime_slot.py','resource_limits.py','generate_api_reference.py'))
    paths.add(ROOT/'project.godot')
    for folder in ('tf_runtime', 'tf_authoring', 'tf_content', 'addon_scene_workshop',
                   'addon_loopback', 'addon_network_peer'):
        base = ROOT/'addons'/folder
        paths.update(p for p in base.rglob('*') if p.is_file() and p.suffix in {'.gd', '.json', '.uid'})
    paths.update((ROOT/'addons/structures/bin').glob('*.dll'))
    for stem in ('authoring_document', 'block_prefab', 'prefab_transaction'):
        paths.update((ROOT/'addons/structures/native').glob(stem+'.*'))
    return {p.relative_to(ROOT).as_posix(): sha(p) for p in sorted(paths)}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--stage', required=True)
    parser.add_argument('--tests', nargs='+', choices=sorted(ALLOWED), default=list(BASELINE))
    parser.add_argument('--reuse-protection', type=Path, help='Reuse this family\'s exact immutable protection snapshot after full current-data comparison')
    args = parser.parse_args()
    if not re.fullmatch('[a-z0-9_]{1,48}', args.stage):
        parser.error('Expected a bounded stage name')
    # The entire short batch owns the reservation. Existing launch adapters may
    # borrow it; no unrelated engine or compiler is terminated by this launcher.
    with RuntimeSlot(ROOT, exclusive=True, timeout=900):
        foreign = wait_project_runtime()
        retain_outputs(args.tests)
        # Source/work manifests are losslessly compressed; shared protection
        # stays immutable. Bound and check actual output without widening quotas.
        report_bytes = (64+16*len(args.tests))*1024 if args.reuse_protection else 1024**2
        if 'network_client_ui' in args.tests:report_bytes+=304*1024  # Two <=128 KiB JPEGs and bounded rendered process metadata.
        admission = admit(ROOT, report_bytes=report_bytes, scratch_bytes=8*1024**2, world_bytes=0)
        stamp = time.strftime('%Y%m%dT%H%M%SZ', time.gmtime())
        folder = ROOT/'reports/network_document'/args.stage/stamp
        scratch = ROOT/'.build/network_document'/args.stage/stamp
        folder.mkdir(parents=True, exist_ok=False)
        scratch.mkdir(parents=True, exist_ok=False)
        saves = protected(full=True)
        serialized = json.dumps(saves,separators=(',',':')).encode()
        if args.reuse_protection:
            prior = args.reuse_protection.resolve()
            if not prior.is_relative_to((ROOT/'reports/network_document').resolve()) or not prior.is_file():
                raise ValueError('Protection reuse must belong to this check family')
            if protection_bytes(prior)!=serialized:raise ValueError('Saved data differs; preserve it and capture a fresh admitted baseline')
            preservation = dict(external_path=prior.relative_to(ROOT).as_posix(),sha256=sha(prior),bytes=len(serialized))
        else:preservation = put_compressed(folder/'protected.json.z', serialized)
        working = user_files()
        source = inputs(args.tests)
        record = {
            'stage': args.stage, 'status': 'Running', 'head': git('rev-parse', 'HEAD').decode().strip(),
            'other_project_processes_at_start':foreign,
            'performance_qualified':False,
            'admission': admission,
            'source_manifest':put_compressed(folder/'sources.json.z',json.dumps(source,separators=(',',':')).encode()),
            'working_manifest':put_compressed(folder/'working.json.z',json.dumps(working,separators=(',',':')).encode()),
            'protected_manifest': preservation,
            'checks': [],
            'scope': 'Selected unchanged native authoring/authority/package controls or explicit networking drivers. No personal save, new world, full export or native build.',
            'lifecycle': 'At most two ordinary ready outputs per family; exact compressed logs, drivers and snapshots remain receipt-owned. Superseded evidence uses verified lossless cold retention, never deletion of source or saves.'}

        def publish():
            (folder/'run.json').write_text(json.dumps(record,separators=(',',':'))+'\n')

        publish()
        try:
            for name in args.tests:
                assert protected() == saves, 'Current saved data changed; retain and stop without restoring older data'
                assert inputs(args.tests) == source, 'Tested inputs changed while queued; retain an unqualified attempt'
                output, work = folder/name, scratch/name
                output.mkdir(); work.mkdir()
                if name in ('network_document','network_replication','network_restart','network_client_ui','network_impairment','network_cost'):
                    row = run_transport(output, work, name)
                elif name == 'network_lifecycle':
                    with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as probe:
                        probe.bind(('127.0.0.1',0));port=probe.getsockname()[1]
                    row = run_test(name,output,work,False,arguments=('--network-output='+work.as_posix(),'--network-port='+str(port)))
                else:
                    row = run_test(name, output, work, False)
                row['protected_unchanged'] = protected() == saves
                row['inputs_unchanged'] = inputs(args.tests) == source
                record['checks'].append(row)
                publish()
                print(json.dumps({k:row[k] for k in ('test','passed','assertions_passed','protected_unchanged','inputs_unchanged')}),flush=True)
                assert row['protected_unchanged'] and row['inputs_unchanged'], 'Preservation/input guard refused qualification'
                assert sum(p.stat().st_size for p in folder.rglob('*') if p.is_file()) <= report_bytes, 'Receipt exceeds declared report allocation'
                assert sum(p.stat().st_size for p in scratch.rglob('*') if p.is_file()) <= 8*1024**2, 'Fixture exceeds declared scratch allocation'
        except Exception as error:
            record.update(passed=False,error=str(error))
        # Failed runs also receive a final full preservation comparison.
        record['protected_unchanged'] = protected(full=True) == saves
        record['inputs_unchanged'] = inputs(args.tests)==source
        record['external_revisions'] = {name: {'before':value, 'after':sha(REPO/name) if (REPO/name).is_file() else None}
            for name,value in working.items() if not (REPO/name).is_file() or sha(REPO/name)!=value}
        record['passed'] = ('error' not in record and record['protected_unchanged'] and record['inputs_unchanged']
                            and len(record['checks'])==len(args.tests) and all(row['passed'] for row in record['checks']))
        record['status'] = 'Completed'
        publish()
        print(folder/'run.json',flush=True)
        return int(not record['passed'])


if __name__ == '__main__':
    raise SystemExit(main())
