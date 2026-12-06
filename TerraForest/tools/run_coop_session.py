# SPDX-License-Identifier: 0BSD
"""M07 actual host/browser-client integration, not physical-device acceptance.

2MiB reports (1792KiB for one profile epoch;1664KiB dedicated),96MiB ordinary join work;128MiB one-epoch profile or160MiB two-epoch profile gameplay (two epochs;
one host delta/client userdata, at most two processes) or live shoreline work including
61MiB owned host save/preview records,38MiB complete island products,16MiB
combined derived caches,32MiB isolated shader caches and13MiB publication margin,
within M07's planned192MiB aggregate ceiling. The dedicated-pair mode admits
192MiB work/2MiB reports for one host and two independent rendered clients;
closed client renderer caches retire only after that epoch's process exits.
Optional raw UDP impairment reuses the bounded512-datagram/2MiB-per-link
M06 fault proxy; no protocol decoder or modified game transport is introduced.
Zero new islands,
exports or source copies. Shared storage limits are unchanged.
Uses one protected immutable island and owned host delta/client cache. Invitations
exist only in loopback orchestration memory and the child environment. Exact
completed artifacts are receipt-owned and cold-retained; keep one ready ensemble.
"""
import json
import argparse
import os
from pathlib import Path
import re
import socket
import time

from check_coop_gameplay import ROOT,BASE,FIXTURE,PROTECTION,inputs,retain_previous
from check_shared_building import fixture_selection,scratch_identity,output_bytes
from check_building_addon import protected
from check_workshop_variant import ENGINE,sha,user_files,protection_bytes,put_compressed,git
from check_network_document import wait_project_runtime
from development_storage import admit
from isolated_render_process import IsolatedRenderProcess
from resource_limits import ResourceMonitor
from runtime_slot import RuntimeSlot
from retained_artifacts import Store,archive,retire
from maintain_performance_artifacts import owned_lease

def retain_closed_client_renderer(scratch,folder,epoch=0,userdata='client_userdata',label='client'):
    # Called only after this owned client process exits, before the host's
    # persistence phase. Keep the actual used cache, with exact reconstruction.
    # Never retire its session cache, worlds, or files owned by another process.
    cache=scratch/userdata/'Godot/app_userdata/TerraForest/vulkan'
    if not cache.is_dir():return None
    if any((cache/p).exists() for p in ('.retain','RETAIN_READY')):return None
    manifest=folder/(label+'_renderer_cache'+('_restart' if epoch else '')+'.archive.json')
    with owned_lease(ROOT/'reports/retained_artifacts/writer',ROOT):
        store=Store(ROOT/'reports/retained_artifacts/chunks')
        record=archive(cache,[p.name for p in cache.iterdir()],manifest,store,
                       {'kind':'exited-owned-render-client-cache','lifecycle':'Actual rendered client exited; exact cache retired before owned host save/reload; no runtime cache disabled'})
        retired=retire(record,store,cache)
    return {'path':manifest.relative_to(ROOT).as_posix(),'retired_bytes':retired}

def execute(client_verbose=False,local_view_control=False,cancel_download=False,live_replay=False,cancel_preparing=False,profile_restart=False,profile_session=False,dedicated_session=False,dedicated_pair=False,fault_profile='none',fault_phase='bootstrap'):
    if sum(map(bool,(local_view_control,cancel_download,live_replay,cancel_preparing,profile_restart,profile_session,dedicated_session,dedicated_pair)))>1:
        raise ValueError('Choose one integration mode')
    dedicated_session=dedicated_session or dedicated_pair
    if fault_profile not in ('none','moderate','severe') or fault_profile!='none' and not dedicated_pair:
        raise ValueError('Raw UDP fault proof requires the planned dedicated pair')
    if fault_phase not in ('bootstrap','gameplay') or fault_phase!='bootstrap' and fault_profile=='none':
        raise ValueError('Fault phase requires an explicit raw UDP fault profile')
    names=('coop_fixture_world','coop_join_client')
    profile_gameplay=profile_restart or profile_session or dedicated_session
    # One-epoch profile receipt 20261206T011207Z retained 68,801,106 bytes
    # plus 22,256,300 bytes of exited renderer cache (<87 MiB combined).
    # Keep >41 MiB headroom; the two-epoch/live-replay forecast stays160 MiB.
    scratch_budget=(192 if dedicated_pair else 128 if profile_session or dedicated_session else 160 if live_replay or profile_restart else 96)*1024**2
    # Exact retained complete profile receipt 20261206T123620Z totals1,160,965
    # report bytes. Add the new remote-view image ceiling196,608 and retain
    # 477,435 bytes (>466KiB) of publication margin. No capture,
    # telemetry or quality is removed; other modes retain their2MiB forecast.
    # Complete dedicated receipt20261206T145834Z retains1,071,856 bytes,
    # including full diagnostics and the628,486-byte scratch identity. Its
    # data-only host produces no host/remote screenshots.1664KiB leaves632,080
    # bytes of margin without omitting logs, captures, hashes or assertions.
    report_budget=(2*1024**2 if dedicated_pair else 1664*1024 if dedicated_session else 1792*1024 if profile_session else 2*1024**2)
    with RuntimeSlot(ROOT,exclusive=True,timeout=900),fixture_selection(FIXTURE) as selected:
        others=wait_project_runtime();retain_previous(names,ready_limit=1)
        allocation=admit(ROOT,report_bytes=report_budget,scratch_bytes=scratch_budget,world_bytes=0)
        before=protected(full=True)
        if before!=json.loads(protection_bytes(PROTECTION)):raise ValueError('Protected source changed; reconcile without restoring it')
        work=user_files();source=inputs(names);stamp=time.strftime('%Y%m%dT%H%M%SZ',time.gmtime())
        stage='s06_fault_'+fault_profile+('_gameplay' if fault_phase=='gameplay' else '') if fault_profile!='none' else 's05_dedicated_pair' if dedicated_pair else 's05_dedicated_scene' if dedicated_session else 's02_profile_restart' if profile_restart else 's05_hud_scene' if profile_session else 's01_production_session'
        folder=BASE/stage/stamp;scratch=ROOT/'.build/coop_gameplay'/stage/stamp
        folder.mkdir(parents=True);scratch.mkdir(parents=True)
        slot=selected[0]['slot'];original=Path(os.environ['APPDATA'])/'Godot/app_userdata/TerraForest/worlds'/(slot+'.trw')
        if sha(original)!=before['worlds/'+slot+'.trw']:raise ValueError('Fixture root identity changed')
        row=dict(status='Running',tests=list(names),admission=allocation,head=git('rev-parse','HEAD').decode().strip(),other_project_processes=others,
                 scope=('Actual data-only dedicated authority plus two independent normal clients; one performs real shared gameplay and the other verifies public results and private isolation. One physical computer; not device/performance acceptance.' if dedicated_pair else 'Actual data-only dedicated authority plus one normal browser/client on one physical computer. Two-client dedicated and physical-device acceptance remain required.' if dedicated_session else 'Actual normal protected-island host plus empty browser/client on one physical computer. Not two-computer/performance acceptance.'),
                 lifecycle=__doc__,checks=[],scratch_root=scratch.relative_to(ROOT).as_posix(),protection_entries=len(before),
                 verbose_client=client_verbose,
                 local_view_control=local_view_control,
                 cancel_download=cancel_download,
                 cancel_preparing=cancel_preparing,
                 live_replay=live_replay,
                 profile_restart=profile_restart,
                 profile_session=profile_session,
                 dedicated_session=dedicated_session,
                 dedicated_pair=dedicated_pair,
                 fault_profile=fault_profile,
                 fault_phase=fault_phase,
                 scratch_forecast_bytes=scratch_budget,
                 report_forecast_bytes=report_budget,
                 source_manifest=put_compressed(folder/'sources.json.z',json.dumps(source,separators=(',',':')).encode()))
        def publish():(folder/'run.json').write_text(json.dumps(row,separators=(',',':'))+'\n')
        publish();processes=[];streams=[];monitors=[];fault_links={};control=socket.socket(socket.AF_INET,socket.SOCK_DGRAM);control.bind(('127.0.0.1',0));control.setblocking(False)
        def launch(role,script,config,extra_env=None):
            path=scratch/(role+'.json');path.write_text(json.dumps(config,separators=(',',':')))
            stream=(folder/(role+'.log')).open('w',encoding='utf-8');streams.append(stream)
            display=['--headless'] if dedicated_session and role.startswith('host') else ['--windowed','--resolution','1280x720']
            command=[str(ENGINE),'--path',str(ROOT),*display,'--max-fps','60','--log-file',str(folder/(role+'.engine.log')),'--script','res://tests/'+script,'--','--coop-'+('fixture' if role.startswith('host') else 'client')+'-config='+path.as_posix()]
            if role.startswith('client') and client_verbose:command.insert(1,'--verbose')
            previous={k:os.environ.get(k) for k in (extra_env or {})}
            try:
                os.environ.update(extra_env or {})
                process=IsolatedRenderProcess(command,cwd=ROOT,stdout=stream)
            finally:
                for k,v in previous.items():
                    if v is None:os.environ.pop(k,None)
                    else:os.environ[k]=v
            processes.append((role,process));monitors.append(ResourceMonitor(process.pid));return process
        endpoint=None;host_finished=False
        try:
            proof=(scratch/'replay_oracle.json').as_posix()
            row['epochs']=[]
            for epoch in range(2 if profile_restart else 1):
                if inputs(names)!=source or user_files()!=work or protected(full=True)!=before:raise ValueError('Inputs/save guards changed before epoch')
                suffix='_restart' if epoch else '';endpoint=None;host_finished=False
                host_role='host'+suffix;client_role='client'+suffix
                host=launch(host_role,'coop_fixture_world.gd',dict(slot=slot,source=original.as_posix(),identity=sha(original),owned=(scratch/'host').as_posix(),picture=(folder/(host_role+'.jpg')).as_posix(),facts=(folder/(host_role+'_facts.json')).as_posix(),production_host=True,control_port=control.getsockname()[1],live_replay=live_replay,cancel_preparing=cancel_preparing,replay_oracle=proof,profile_restart=profile_gameplay,resume_profile=bool(epoch),profile_oracle=(scratch/'host_profiles_oracle.json').as_posix(),dedicated=dedicated_session,dedicated_pair=dedicated_pair))
                started=time.monotonic();client=None;observer=None;retained_roles=set()
                while time.monotonic()-started<360:
                    try:
                        payload,peer=control.recvfrom(4096);message=json.loads(payload)
                        if message.get('kind')=='host_ready' and client is None:
                            endpoint=('127.0.0.1',int(message['control']))
                            fault_root=scratch/'fault_controls'
                            if fault_profile!='none':
                                from game_session_fault_link import FaultLink
                                fault_root.mkdir(exist_ok=True)
                                settings=dict(rtt_ms=50 if fault_profile=='moderate' else 100,jitter_ms=20,loss=.01 if fault_profile=='moderate' else .05,duplicate=.02,bursts=fault_profile=='severe')
                                if fault_phase=='bootstrap':(fault_root/'fault_profile_0.json').write_text(json.dumps(settings,separators=(',',':')))
                                fault_links={role:FaultLink(int(message['port']),role,fault_root) for role in ('writer','observer')}
                            owned=scratch/'client_userdata';owned.mkdir(exist_ok=True)
                            client_config=dict(owned=owned.as_posix(),port=int(message['port']),picture=(folder/(client_role+'.jpg')).as_posix(),local_view_control=local_view_control,cancel_download=cancel_download,cancel_preparing=cancel_preparing,source=original.as_posix(),identity=sha(original),slot=slot,live_replay=live_replay,replay_oracle=proof,profile_restart=profile_gameplay,resume_profile=bool(epoch),profile_oracle=(scratch/'client_profile_oracle.json').as_posix(),building_archive=(scratch/'host/coop_building_export/addon_building_pack.zip').as_posix(),dedicated=dedicated_session,dedicated_pair=dedicated_pair)
                            if fault_links:client_config.update(port=fault_links['writer'].port,fault_control=fault_root.as_posix(),fault_phase=fault_phase,fault_settings=settings)
                            client=launch(client_role,'coop_faults.gd' if fault_links else 'coop_join_client.gd',client_config,{'APPDATA':str(owned),'TF_M07_INVITATION':message['token']})
                            if dedicated_pair:
                                observer_root=scratch/'observer_userdata';observer_root.mkdir(exist_ok=True)
                                observer_config=dict(client_config,owned=observer_root.as_posix(),observer=True,picture=(folder/'client_observer.jpg').as_posix())
                                if fault_links:observer_config['port']=fault_links['observer'].port
                                observer=launch('client_observer','coop_join_client.gd',observer_config,{'APPDATA':str(observer_root),'TF_M07_INVITATION':message['observer_token']})
                            message.clear();payload=b''
                    except BlockingIOError:pass
                    for monitor in monitors:monitor.sample()
                    if any(link.error for link in fault_links.values()):raise ValueError('Bounded raw UDP impairment link failed')
                    if any(m.report().get('exceeded',False) for m in monitors):raise ValueError('Process resource ceiling reached')
                    if output_bytes(scratch)>scratch_budget or output_bytes(folder)>report_budget:raise ValueError('Declared ensemble output exceeded')
                    if any('SCRIPT ERROR:' in (folder/(role+'.log')).read_text(errors='replace') for role,p in processes):raise ValueError('Engine script error; stopped owned ensemble')
                    # A prior epoch's exited process must never retire a cache
                    # now owned by the new client using the same private root.
                    for role,p in ((client_role,client),('client_observer',observer)):
                        if p is not None and p.poll() is not None and role not in retained_roles:
                            label='observer' if role=='client_observer' else 'client'
                            retained=retain_closed_client_renderer(scratch,folder,epoch,'observer_userdata' if label=='observer' else 'client_userdata',label)
                            row['closed_'+label+'_renderer_cache'+suffix]=retained;retained_roles.add(role);publish()
                    if client is not None and client.poll() is not None and (not dedicated_pair or observer is not None and observer.poll() is not None) and not host_finished:
                        control.sendto(b'{"kind":"finish"}',endpoint);host_finished=True
                    if host.poll() is not None and (client is None or client.poll() is not None) and (observer is None or observer.poll() is not None):break
                    time.sleep(.25)
                else:raise ValueError('Production join ensemble watchdog reached')
                guards=dict(protected_unchanged=protected(full=True)==before,inputs_unchanged=inputs(names)==source,working_unchanged=user_files()==work)
                row['epochs'].append(dict(epoch=epoch,host_exit=host.poll(),client_exit=client.poll() if client is not None else None,observer_exit=observer.poll() if observer is not None else None,**guards));publish()
                if host.poll()!=0 or client is None or client.poll()!=0 or dedicated_pair and (observer is None or observer.poll()!=0) or not all(guards.values()):raise ValueError('Epoch functional/preservation check failed; no restart')
        except Exception as error:row['error']=str(error)
        finally:
            if endpoint and not host_finished:control.sendto(b'{"kind":"finish"}',endpoint)
            for role,process in processes:
                if process.poll() is None:process.kill()
                process.wait(timeout=10)
            for stream in streams:stream.close()
            for index,(role,process) in enumerate(processes):
                monitor=monitors[index];monitor.close();text=(folder/(role+'.log')).read_text(errors='replace')
                diagnostics=sorted(set(re.findall(r'(?m)^\s*(?:SCRIPT ERROR:|ERROR:|FAIL\b|WARNING: .*leaked)[^\r\n]*',text)))
                row['checks'].append(dict(test='coop_faults' if fault_links and role=='client' else names[0 if role.startswith('host') else 1],role=role,exit=process.poll(),diagnostics=diagnostics,assertions_passed=len(re.findall(r'(?m)^PASS ',text)),resources=monitor.report(),passed=process.poll()==0 and not diagnostics))
            if fault_links:
                row['fault_links']=[link.close() for link in fault_links.values()]
                if any(link['error'] or not link['profiles'] or not link['dropped'] or not link['duplicated'] for link in row['fault_links']) or not any(link['role']=='writer' and link['blackout_dropped']>0 for link in row['fault_links']):row['error']=row.get('error') or 'Declared raw UDP loss/duplicates/blackout was not exercised'
            control.close();row.update(status='Completed',protected_unchanged=protected(full=True)==before,inputs_unchanged=inputs(names)==source,working_unchanged=user_files()==work)
            payload=json.dumps(scratch_identity(scratch),separators=(',',':')).encode();row['scratch_identity']=__import__('hashlib').sha256(payload).hexdigest();row['scratch_manifest']=put_compressed(folder/'scratch.json.z',payload)
            row['passed']=not row.get('error') and all(row[k] for k in ('protected_unchanged','inputs_unchanged','working_unchanged')) and len(row['checks'])==(4 if profile_restart else 3 if dedicated_pair else 2) and all(r['passed'] for r in row['checks']);publish()
        print(json.dumps({k:v for k,v in row.items() if k not in ('admission','source_manifest','lifecycle','checks')}));print(folder/'run.json',flush=True)
        return int(not row['passed'])

if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--client-verbose',action='store_true',help='Bounded client leak attribution; not a performance qualification.')
    mode=parser.add_mutually_exclusive_group()
    mode.add_argument('--local-view-control',action='store_true',help='Original local readonly scene lifecycle; no join/bootstrap qualification.')
    mode.add_argument('--cancel-download',action='store_true',help='Cancel a real partial public-world transfer before scene/body admission.')
    mode.add_argument('--cancel-preparing',action='store_true',help='Cancel an authenticated join while actual location ownership prevents checkpoint preparation.')
    mode.add_argument('--live-replay',action='store_true',help='Actual saved shoreline changes during download and after entry; oracle is read only and never installs state.')
    mode.add_argument('--profile-restart',action='store_true',help='Two fresh host/client processes on the same owned delta and private userdata; exact profile/inventory restoration, no second world.')
    mode.add_argument('--profile-session',action='store_true',help='One actual normal profile/HUD gameplay epoch with real save; does not qualify fresh-process restoration.')
    mode.add_argument('--dedicated-session',action='store_true',help='One actual data-only authority and normal client gameplay/save epoch. Two-client dedicated and physical-device acceptance remain required.')
    mode.add_argument('--dedicated-pair',action='store_true',help='One actual dedicated authority and two independent normal clients; public world/view convergence and private isolation. Not physical-device acceptance.')
    parser.add_argument('--fault-profile',choices=['none','moderate','severe'],default='none',help='With dedicated-pair: actual bounded raw UDP delay/jitter/loss/duplicates and2.7s input blackout; no protocol mutation.')
    parser.add_argument('--fault-phase',choices=['bootstrap','gameplay'],default='bootstrap',help='Apply before cold transfer or after both real clients enter play. Gameplay-only success never qualifies impaired cold join.')
    args=parser.parse_args()
    raise SystemExit(execute(args.client_verbose,args.local_view_control,args.cancel_download,args.live_replay,args.cancel_preparing,args.profile_restart,args.profile_session,args.dedicated_session,args.dedicated_pair,args.fault_profile,args.fault_phase))
