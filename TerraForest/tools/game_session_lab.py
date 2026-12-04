# SPDX-License-Identifier: 0BSD
"""Bounded real-process M06 session qualification; no export/world/source copy.

Called under check_game_session's source/save guard and exclusive runtime slot.
Owns only its process tree and <=32MiB disposable native caches/logs/barriers.
The caller cold-retains exact receipt-owned output after every process exits.
"""
import json
import re
import socket
import subprocess
import time

from check_workshop_variant import ROOT, ENGINE, put_compressed
from check_shared_building import output_bytes
from resource_limits import ResourceMonitor


def run_ensemble(folder, scratch, name, slot, rendered=False):
    with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as probe:
        probe.bind(('127.0.0.1', 0))
        port = probe.getsockname()[1]
    members = []
    links={};link_results=[]
    failure = None
    started = time.monotonic()
    aggregate_peak=0
    memory_samples=0
    # Three complete normal scenes need a different aggregate forecast from
    # collision-only data hosts. Preserve the repository's 6GiB per-process
    # limit; this functional fixture does not change the frozen cost gates.
    aggregate_limit=(8 if rendered else 6)*1024**3
    pending_roles=['server','observer','writer']
    restarted=False
    rendered_role='writer' if name in ('game_session_client_scene_process','game_session_ownership','game_session_qos') else 'server'
    try:
        if name in ('game_session_faults','game_session_qos'):
            from game_session_fault_link import FaultLink
            for role in ('writer','observer'):links[role]=FaultLink(port,role,scratch)
        def launch(role,restart=False):
            label=role+'_restarted' if restart else role
            path = scratch / (label+'.log')
            draw=rendered and role==rendered_role
            display=['--resolution','960x540','--max-fps','60'] if draw else ['--headless']
            command = [str(ENGINE), *display, '--path', str(ROOT),
                       '--log-file', str(scratch/(label+'_engine.log')),
                       '--script', str(ROOT/'tests'/(name+'.gd')), '--',
                       '--network-role='+role, '--network-port='+str(links[role].port if role in links else port),
                       '--network-output='+scratch.as_posix(), '--world-slot='+slot,
                       '--snapshot-readonly', '--temporary']
            if name in ('game_session_client_scene_process','game_session_ownership','game_session_qos'):command.append('--game-headless-host')
            if restart:command.append('--game-restarted')
            stream = path.open('w')
            try:
                if draw:
                    from isolated_render_process import IsolatedRenderProcess
                    factory=IsolatedRenderProcess
                else:factory=subprocess.Popen
                process = factory(command, cwd=ROOT, stdout=stream, stderr=subprocess.STDOUT,
                                           creationflags=getattr(subprocess, 'CREATE_NO_WINDOW', 0))
            except BaseException:
                stream.close()
                raise
            members.append(dict(role=label, process=process, stream=stream, path=path,
                                monitor=ResourceMonitor(process.pid), command=command))
        launch(pending_roles.pop(0))
        while pending_roles or any(row['process'].poll() is None for row in members):
            # Serialize heavyweight scene preparation; all three live peers run
            # together after preparation, under the declared aggregate bound.
            if pending_roles and (scratch/(members[-1]['role']+'_prepared.json')).is_file():launch(pending_roles.pop(0))
            if name=='game_session_restart' and not restarted and members[0]['process'].poll() is not None:
                restarted=True
                if members[0]['process'].returncode==0 and (scratch/'server_restart_ready.json').is_file():launch('server',True)
                else:failure='First actual authority failed before restart'
            aggregate=0
            for row in members:
                row['monitor'].sample()
                if row['process'].poll() is None and row['monitor'].process is not None:
                    try:aggregate+=row['monitor'].process.sample()['private_commit_bytes']
                    except OSError:
                        if row['process'].poll() is None:failure='Live process memory telemetry unavailable'
            memory_samples+=1;aggregate_peak=max(aggregate_peak,aggregate)
            if any(link.error for link in links.values()):failure='Bounded raw UDP impairment failed'
            if time.monotonic()-started > 240:
                failure = '240-second actual-world ensemble watchdog'
            if output_bytes(scratch) > 32*1024**2:
                failure = '32MiB declared aggregate output limit'
            if any(row['path'].stat().st_size > 256*1024 for row in members):
                failure = '256KiB per-process log limit'
            # Summed lifetime per-process maxima can occur at different times;
            # they are not a measurement of concurrent aggregate memory.
            if aggregate > aggregate_limit:
                failure = 'Declared aggregate sampled private-memory limit'
            if any((row['monitor'].private_peak or 0)>row['monitor'].limits['ram_limit_bytes'] for row in members):failure='Repository per-process private-memory limit'
            if failure:
                break
            time.sleep(.2)
    finally:
        for row in members:
            if row['process'].poll() is None:
                row['process'].kill()
            row['process'].wait()
            row['stream'].close()
            row['monitor'].close()
            if hasattr(row['process'],'close'):row['process'].close()
        for link in links.values():link_results.append(link.close())
    results = []
    for row in members:
        content = row['path'].read_text(errors='replace')
        diagnostics = sorted(set(re.findall(r'(?m)^\s*(?:SCRIPT ERROR:|ERROR:|FAIL\b|WARNING: .*leaked)[^\r\n]*', content)))
        resources = row['monitor'].report()
        samples = resources.pop('sample_intervals', [])
        if samples:
            resources['samples'] = put_compressed(folder/(row['role']+'_samples.json.z'), json.dumps(samples,separators=(',',':')).encode())
        results.append(dict(role=row['role'], command=row['command'], exit=row['process'].returncode,
                            assertions_passed=len(re.findall(r'(?m)^PASS\b', content)),
                            diagnostics=diagnostics, resources=resources))
        for path in (row['path'], scratch/(row['role']+'_engine.log')):
            if path.exists():
                put_compressed(folder/(path.name+'.z'), path.read_bytes())
    if links and not all(not row['error'] and len(row['profiles'])==3 and row['dropped']>0 and row['duplicated']>0 for row in link_results):failure=failure or 'All declared UDP impairments must actually occur'
    if name=='game_session_faults' and not any(row['role']=='writer' and row['blackout_dropped']>0 for row in link_results):failure=failure or 'Declared input blackout did not occur'
    expected=4 if name=='game_session_restart' else 3
    return dict(test=name, passed=not failure and len(results)==expected and all(
        row['exit']==0 and row['assertions_passed']>0 and not row['diagnostics'] for row in results),
        assertions_passed=sum(row['assertions_passed'] for row in results),
        seconds=time.monotonic()-started, failure=failure, processes=results,
        aggregate_private_peak_bytes=aggregate_peak,aggregate_private_limit_bytes=aggregate_limit,aggregate_memory_samples=memory_samples,
        fault_links=link_results,
        scope=(f'Three actual island/session processes: {rendered_role} uses the normal rendered world/controls; remaining peers use the production data/physics host. Listen-host three players or dedicated authority/two players, including the shared building domain.' if rendered else 'Three real localhost processes, production collision-only pinned island and session/native owners.')+' Cost/fault qualification is separate.')
