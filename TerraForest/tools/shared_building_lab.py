# SPDX-License-Identifier: 0BSD
"""Receipt-owned M05 ensemble; no source/world copies or personal writes."""
import json
import re
import socket
import subprocess
import time

from check_workshop_variant import ROOT, ENGINE, put_compressed, output_bytes
from resource_limits import ResourceMonitor


def prepared_pack():
    import hashlib,zlib
    candidates=sorted((ROOT/'reports/shared_building').glob('s07_export_and_patches/*/run.json'),reverse=True)
    for path in candidates:
        receipt=json.loads(path.read_text())
        if not receipt.get('passed'):continue
        relative='building_addon_export/user/building_addon_export/export/addon_building_pack.zip'
        scratch=ROOT/receipt['scratch_root'];artifact=scratch/relative
        if not artifact.is_file():continue
        manifest=json.loads(zlib.decompress((path.parent/'scratch.json.z').read_bytes()))
        expected=manifest.get(relative,{})
        digest=hashlib.sha256(artifact.read_bytes()).hexdigest()
        if artifact.stat().st_size>8*1024**2 or expected.get('sha256')!=digest:
            raise ValueError('Prepared export artifact identity differs')
        return artifact,digest,path.relative_to(ROOT).as_posix()
    raise ValueError('Run the admitted original building export control before the ensemble')


def run_legacy_restart(folder, scratch):
    """Unchanged restart assertions with an explicit initial-state test barrier."""
    from unittest.mock import patch
    from check_network_document import run_transport
    original = subprocess.Popen
    observed = False

    def launch(command, *args, **kwargs):
        nonlocal observed
        if '--network-role=writer' in command:
            deadline=time.monotonic()+20
            while time.monotonic()<deadline:
                path=scratch/'observer.log'
                if path.exists() and 'PASS first native snapshot converges over actual ENet' in path.read_text(errors='replace'):
                    observed=True;break
                time.sleep(.02)
            if not observed:raise RuntimeError('Observer initial snapshot acknowledgment did not arrive')
        return original(command,*args,**kwargs)
    with patch('subprocess.Popen',launch):
        result=run_transport(folder,scratch,'network_restart')
    result['initial_observer_ack_before_writer_launch']=observed
    result['qualification']='Original test/production source unchanged; explicit initial-state test ordering. Earlier ungated54/56 failure remains unresolved evidence.'
    result['passed']=result['passed'] and observed
    return result


def run_saved_shoreline(folder,scratch,slot,ceiling,without_shared=False):
    import hashlib,os
    from pathlib import Path
    from unittest.mock import patch
    from check_workshop_variant import run_test
    from isolated_render_process import IsolatedRenderProcess
    source=ROOT/'tests/water_player_world.gd'
    if source.read_text().count('user://')!=1:raise ValueError('Reaudit shoreline filesystem access')
    world=Path(os.environ['APPDATA'])/'Godot/app_userdata/TerraForest/worlds'/(slot+'.trw')
    digest=hashlib.sha256(world.read_bytes()).hexdigest()
    def launch(command,*args,**kwargs):
        driver=Path(command[command.index('--script')+1])
        if driver.parent!=scratch or driver.name!='water_player_world.gd':raise ValueError('Wrong owned shoreline driver')
        text=driver.read_text();prefix=(scratch/'user').as_posix()+'/worlds/'
        if text.count(prefix)!=1:raise ValueError('Expected exactly one protected read path')
        text=text.replace(prefix,'user://worlds/')
        if without_shared:
            target='if failures==0:\n  game.player_view.entry.finish();'
            if text.count(target)!=1:raise ValueError('Reaudit negative-control readiness boundary')
            text=text.replace(target,'if failures==0:\n  check(game.package_context.packages.disable("example.shared_building").ok,"Shared-building addon disabled before original shoreline actions")\n  game.player_view.entry.finish();')
        driver.write_text(text)
        return IsolatedRenderProcess(command,*args,**kwargs)
    with patch('isolated_render_process.IsolatedRenderProcess',launch):
        result=run_test('water_player_world',folder,scratch,True,
                        ['--water-source-slot='+slot,'--water-source-sha256='+digest,
                         '--check-evidence-dir='+(scratch/'outputs').as_posix()],max_output_bytes=ceiling)
    result['readonly_source']=dict(slot=slot,sha256=digest,unchanged=hashlib.sha256(world.read_bytes()).hexdigest()==digest)
    result['shared_building_disabled_control']=without_shared
    result['passed']=result['passed'] and result['readonly_source']['unchanged']
    return result


def run_drop_persistence(folder,scratch,ceiling):
    from pathlib import Path
    from unittest.mock import patch
    from check_workshop_variant import run_test
    facade=ROOT/'addons/volumetric_terrain/terrain_world.gd'
    text=facade.read_text()
    if text.count('user://')!=3:raise ValueError('Reaudit component save roots')
    adapted=scratch/'terrain_world.gd';adapted.write_text(text.replace('user://',(scratch/'user').as_posix()+'/'))
    original=subprocess.Popen
    def launch(command,*args,**kwargs):
        driver=Path(command[command.index('--script')+1]);body=driver.read_text()
        target='res://addons/volumetric_terrain/terrain_world.gd'
        if driver.parent!=scratch or driver.name!='inventory_drop_persistence.gd' or body.count(target)!=1:raise ValueError('Wrong owned component driver')
        driver.write_text(body.replace(target,adapted.as_posix()))
        return original(command,*args,**kwargs)
    with patch('subprocess.Popen',launch):
        return run_test('inventory_drop_persistence',folder,scratch,False,max_output_bytes=ceiling)


def run_ensemble(folder, scratch, rendered=False, cost=False):
    with socket.socket() as reservation:
        reservation.bind(('127.0.0.1', 0))
        port = reservation.getsockname()[1]
    started = time.monotonic()
    members, failure = [], None
    phases, phase, cpu_start = [], 1, None
    forced_checkpoint_exit = False
    artifact,digest,export_receipt=prepared_pack() if not cost else (None,None,None)

    def launch(role):
        log = scratch/(role+'.log')
        display = ['--resolution','960x540','--max-fps','60'] if rendered and role in ('writer','observer') else ['--headless']
        command = [str(ENGINE), *display, '--path', str(ROOT), '--log-file', str(scratch/(role+'_engine.log')),
                   '--script', str(ROOT/'tests'/('shared_building_cost.gd' if cost else 'shared_building_ensemble.gd')), '--',
                   '--network-role='+role, '--network-port='+str(port), '--network-output='+scratch.as_posix()]
        if artifact is not None:command += ['--shared-pack='+artifact.as_posix(),'--shared-pack-sha256='+digest]
        stream = log.open('w')
        process_type = subprocess.Popen
        if rendered and role in ('writer','observer'):
            from isolated_render_process import IsolatedRenderProcess
            process_type = IsolatedRenderProcess
        process = process_type(command,cwd=ROOT,stdout=stream,stderr=subprocess.STDOUT,
                               creationflags=getattr(subprocess,'CREATE_NO_WINDOW',0))
        members.append(dict(role=role,process=process,stream=stream,log=log,command=command,
                            monitor=ResourceMonitor(process.pid)))
    try:
        for role in (('server',) if cost else ('server','observer','writer')):
            launch(role)
        while any(row['process'].poll() is None for row in members):
            if not cost and len(members)==3 and (scratch/'kill_ready.json').is_file() and members[0]['process'].poll() is None:
                import hashlib
                ready=json.loads((scratch/'kill_ready.json').read_text())
                if ready['pid']!=members[0]['process'].pid or hashlib.sha256((scratch/'authority.bin').read_bytes()).hexdigest()!=ready['checkpoint_sha256']:
                    failure='Owned crash checkpoint identity differs';break
                members[0]['process'].kill();members[0]['process'].wait();forced_checkpoint_exit=True
            if not cost and len(members)==3 and members[0]['process'].poll() is not None:
                if forced_checkpoint_exit and (scratch/'authority.bin').is_file():
                    launch('server_restarted')
                else:
                    failure='First authority failed before the complete checkpoint';break
            for row in members:
                row['monitor'].sample()
                if row['log'].stat().st_size>192*1024:failure='192 KiB per-log limit'
                text = row['log'].read_text(errors='replace')
                if re.search(r'(?m)^\s*(SCRIPT ERROR:|ERROR:|FAIL\b)',text):failure='Strict engine/assertion diagnostic'
            if cost and phase<=10:
                from check_network_document import _barrier
                ready,done=scratch/f'phase_ready_{phase}.json',scratch/f'phase_done_{phase}.json'
                reader=members[0]['monitor'].process
                if cpu_start is None and ready.is_file():
                    cpu_start=reader.sample();_barrier(scratch/f'phase_go_{phase}.json',{'phase':phase})
                if cpu_start is not None and done.is_file():
                    end=reader.sample();value=json.loads(done.read_text())
                    value.update(process_cpu_ms=(end['process_cpu_100ns']-cpu_start['process_cpu_100ns'])/10000,
                                 private_commit_bytes=end['private_commit_bytes'])
                    phases.append(value);_barrier(scratch/f'phase_next_{phase}.json',{'phase':phase})
                    phase+=1;cpu_start=None
            if sum(row['monitor'].private_peak or 0 for row in members)>6*1024**3:failure='6 GiB aggregate private limit'
            if output_bytes(scratch)>16*1024**2:failure='16 MiB scratch limit'
            if time.monotonic()-started>100:failure='100-second ensemble watchdog'
            if failure:break
            time.sleep(.1)
    finally:
        for row in members:
            if row['process'].poll() is None:row['process'].kill()
            row['process'].wait();row['stream'].close();row['monitor'].close()
            if hasattr(row['process'],'close'):row['process'].close()
    results=[]
    for row in members:
        text=row['log'].read_text(errors='replace')
        diagnostics=sorted(set(re.findall(r'(?m)^\s*(?:SCRIPT ERROR:|ERROR:|FAIL\b|WARNING: .*leaked)[^\r\n]*',text)))
        resources=row['monitor'].report();samples=resources.pop('sample_intervals',[])
        if samples:resources['samples_evidence']=put_compressed(folder/(row['role']+'_samples.json.z'),json.dumps(samples,separators=(',',':')).encode())
        results.append(dict(role=row['role'],pid=row['process'].pid,exit=row['process'].returncode,command=row['command'],
                            assertions_passed=len(re.findall(r'(?m)^PASS\b',text)),diagnostics=diagnostics,resources=resources))
    outputs=[]
    for path in scratch.rglob('*'):
        if path.is_file():
            name=path.relative_to(scratch).as_posix()
            outputs.append(dict(source=name,**put_compressed(folder/(name.replace('/','_')+'.z'),path.read_bytes())))
    paired=None
    if cost:
        from check_network_document import _paired_cost
        paired=_paired_cost(phases)
    return dict(test='shared_building_cost' if cost else 'shared_building_ensemble',passed=not failure and len(results)==(1 if cost else 4) and all((r['exit']==0 or (r['role']=='server' and forced_checkpoint_exit)) and r['assertions_passed'] and not r['diagnostics'] for r in results) and (paired is None or paired['passed']),
                assertions_passed=sum(r['assertions_passed'] for r in results),seconds=time.monotonic()-started,failure=failure,
                processes=results,outputs=outputs,paired_cost=paired,forced_checkpoint_exit=forced_checkpoint_exit,prepared_export_receipt=export_receipt,prepared_pack_sha256=digest,scope='Source-bound five paired local costs or four actual processes/persistent clients using the same installed prepared building addon, with an owned forced authority exit after verified publication. Full workspaces rendered when requested; full island Construction is separately source-bound.')
