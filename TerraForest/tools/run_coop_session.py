# SPDX-License-Identifier: 0BSD
"""M07 actual host/browser-client integration, not physical-device acceptance.

2MiB reports (1792KiB for one profile epoch;1664KiB dedicated; moving-view2MiB;
explicit verbose diagnostics add1280KiB),96MiB ordinary join work;128MiB one-epoch profile or160MiB two-epoch profile gameplay (two epochs;
one host delta/client userdata, at most two processes) or live shoreline work including
61MiB owned host save/preview records,38MiB complete island products,16MiB
combined derived caches,32MiB isolated shader caches and13MiB publication margin,
within M07's planned192MiB aggregate ceiling. The dedicated-pair mode admits
192MiB work/2MiB reports for one host and two independent rendered clients;
closed client renderer caches retire only after that epoch's process exits.
Optional raw UDP impairment reuses the bounded512-datagram/2MiB-per-link
M06 fault proxy; no protocol decoder or modified game transport is introduced.
With --dedicated-session, a fault profile runs the writer alone as a lower-memory
diagnostic under the one-client budget. It never produces a pair receipt.
Required-source refusal cases reuse128MiB work/1792KiB reports, one host/client
and two tiny owned trusted addon ZIPs; no extra image or native codec.
Container contention reuses the192MiB/2MiB pair ceiling. Prior closed scratch
may be exactly cold-retained through the existing receipt-owned lifecycle.
Natural gathering contention uses that same ceiling and normal E input; its
bounded coordination markers contain only identities, coordinates and counts.
The after-Save crash case reuses the160MiB/2MiB two-epoch scope. Only an owned
host with a verified PID/saved-root marker receives intentional termination;
its explicit exit1 is recorded, never applied to other roles or errors.
Unsaved rollback uses that same scope with one earlier ordinary checkpoint
after profile admission, then compares restored native owners and pre-action
observations. Its extra JSON markers contain only bounded hashes/coordinates.
The pre-publication case uses the same160MiB/2MiB scope and the existing
logical-port polling boundary after actual preparation dispatch but before
native source advancement. The prior ordinary Save includes real gathering
and paid construction; only its owned host is intentionally terminated.
The optional warm-rejoin observation reuses that original two-epoch scope and
stores two admission-counter records capped at2KiB each inside the existing
160MiB work/2MiB report forecasts; exact receipt retention is unchanged.
Zero new islands,
exports or source copies. Shared storage limits are unchanged.
Before gameplay, the normal object render-bake preflight reuses64MiB of phase
work and128KiB of report margin within these existing forecasts. Generated
current/previous catalogs retain their ordinary compiler-owned32MiB bounds.
Uses one protected immutable island and owned host delta/client cache. Invitations
exist only in loopback orchestration memory and the child environment. Exact
completed artifacts are receipt-owned and cold-retained; keep one ready ensemble.
"""
import hashlib
import json
import zlib
import lzma
import argparse
from contextlib import ExitStack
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
from retained_artifacts import Store,archive,retire,tree_bytes
from maintain_performance_artifacts import owned_lease
from prepare_render_catalog import ensure as prepare_render_catalog,signature as render_catalog_signature


def put_scratch_manifest(folder, payload):
    # Two clients can share thousands of product hashes far apart in the
    # sorted manifest. Use a larger compression window after all games exit.
    # The receipt and retirement guard still hash the exact same JSON bytes.
    if len(payload) < 1024**2:
        return put_compressed(folder/'scratch.json.z', payload)
    path = folder/'scratch.json.xz'
    compressed = lzma.compress(payload, preset=4)
    path.write_bytes(compressed)
    if lzma.decompress(path.read_bytes()) != payload:
        raise ValueError('Scratch manifest did not round-trip')
    return dict(path=path.name, bytes=len(payload), sha256=hashlib.sha256(payload).hexdigest(),
                compressed_bytes=len(compressed), codec='xz')

def live_output_bytes(folder):
    # Windows provides sizes and reparse flags in the directory listing. Avoid
    # opening thousands of cache files for metadata on each watchdog iteration.
    try:
        return tree_bytes(folder)
    except FileNotFoundError:
        # During live eviction, rescan with the per-entry race handling. Keep
        # link failures fatal and retain the independent post-exit stat pass.
        return output_bytes(folder)

def retain_closed_client_renderer(scratch,folder,epoch=0,userdata='client_userdata',label='client'):
    # Called only after this owned client process exits. Keep the actual used
    # cache, with exact reconstruction.
    # Never retire its session cache, worlds, or files owned by another process.
    cache=scratch/userdata/'Godot/app_userdata/TerraForest/vulkan'
    if not cache.is_dir():return None
    if any((cache/p).exists() for p in ('.retain','RETAIN_READY')):return None
    manifest=folder/(label+'_renderer_cache'+('_restart' if epoch else '')+'.archive.json')
    with owned_lease(ROOT/'reports/retained_artifacts/writer',ROOT):
        store=Store(ROOT/'reports/retained_artifacts/chunks')
        record=archive(cache,[p.name for p in cache.iterdir()],manifest,store,
                       {'kind':'exited-owned-render-client-cache','lifecycle':'Actual rendered client exited; exact cache retired before any next epoch; no runtime cache disabled'})
        retired=retire(record,store,cache)
    return {'path':manifest.relative_to(ROOT).as_posix(),'retired_bytes':retired}

# Round trip, jitter, loss, duplication and burst loss. The listen-host cases
# change only the local test relay, never public listing or gameplay traffic.
LINK_PROFILES = {
    'moderate': (50, 20, .01, .02, False),
    'severe': (100, 20, .05, .02, True),
    'good': (40, 0, 0, 0, False),
    'distant': (100, 0, 0, 0, False),
    'poor': (200, 0, .02, 0, False),
    'unstable': (100, 20, .01, .02, True),
}
LISTEN_PROFILES = ('good', 'distant', 'poor', 'unstable')


def link_settings(profile):
    return dict(zip(('rtt_ms','jitter_ms','loss','duplicate','bursts'), LINK_PROFILES[profile]))


def exercised(links, profile):
    expected = link_settings(profile)
    if not links or not any(link['role']=='writer' for link in links):
        return False
    for link in links:
        if link['error'] or link['profiles'] != [expected] or not link['delivered'] or not link['shaped']:
            return False
        if expected['loss'] and not link['dropped'] or expected['duplicate'] and not link['duplicated']:
            return False
        if link['role']=='writer' and profile in ('moderate','severe','unstable') and not link['blackout_dropped']:
            return False
    return True


def lab_guard(original, fixture, current):
    """Keep every original digest. Only additional files can extend a lab snapshot."""
    for required in (original, fixture):
        if not required or any(current.get(name)!=digest for name,digest in required.items()):
            raise ValueError('Protected source changed; reconcile without restoring it')
    payload=zlib.compress(json.dumps(current,sort_keys=True,separators=(',',':')).encode())
    if len(payload)>512*1024:
        raise ValueError('Lab guard exceeds the 512 KiB reservation')
    return payload


def execute(client_verbose=False,local_view_control=False,cancel_download=False,live_replay=False,cancel_preparing=False,profile_restart=False,profile_session=False,dedicated_session=False,dedicated_pair=False,fault_profile='none',fault_phase='bootstrap',optional_items=False,compatibility_refusal='',container_contention=False,crash_after_save=False,crash_unsaved=False,crash_unacknowledged=False,gathering_contention=False,crash_before_publication=False,tool_contention=False,terrain_collateral=False,warm_rejoin=False,construction_refusal=False,moving_views=False,moving_distance=128,public_water_regions=False,cancel_water=False,partial_water_view=False,partial_water_source=False,*,walk_trace=False,lab_pair=False,shot_feedback=False,runtime_tree=""):
    if shot_feedback and (not profile_session or optional_items or construction_refusal or fault_profile!='none' or moving_views):
        raise ValueError('Shot feedback requires the ordinary one-epoch profile session')
    if lab_pair and not (profile_session and moving_views and walk_trace):
        raise ValueError('The lab guard is specific to local movement traces')
    if walk_trace and not moving_views:raise ValueError('Walk tracing requires a moving-view route')
    if sum(map(bool,(local_view_control,cancel_download,live_replay,cancel_preparing,profile_restart,profile_session,dedicated_session,dedicated_pair,compatibility_refusal,cancel_water)))>1:
        raise ValueError('Choose one integration mode')
    if compatibility_refusal not in ('','missing','incompatible') or compatibility_refusal and (optional_items or fault_profile!='none'):
        raise ValueError('Required-source refusal is a separate owned host/browser case')
    dedicated_session=dedicated_session or dedicated_pair
    if sum(map(bool,(crash_after_save,crash_unsaved,crash_unacknowledged,crash_before_publication)))>1:raise ValueError('Choose one intentional crash checkpoint')
    unsaved_mode=crash_unsaved or crash_unacknowledged or crash_before_publication
    early_cut=crash_unacknowledged or crash_before_publication
    if warm_rejoin and (not profile_restart or optional_items or compatibility_refusal or crash_after_save or unsaved_mode):
        raise ValueError('Warm rejoin requires the ordinary two-epoch profile restart')
    if (crash_after_save or unsaved_mode) and (not profile_restart or dedicated_session or optional_items or compatibility_refusal or fault_profile!='none'):
        raise ValueError('Saved-host crash proof requires the ordinary two-epoch profile restart')
    if container_contention and (not dedicated_pair or optional_items or fault_profile!='none'):
        raise ValueError('Container contention requires the ordinary dedicated pair without other optional cases')
    if gathering_contention and (not dedicated_pair or optional_items or container_contention or fault_profile!='none'):
        raise ValueError('Gathering contention requires the ordinary dedicated pair without other optional cases')
    if terrain_collateral and not live_replay:raise ValueError('Terrain collateral requires the original live-replay mode')
    if tool_contention and (not dedicated_pair or optional_items or container_contention or gathering_contention or fault_profile!='none'):
        raise ValueError('Tool contention requires the ordinary dedicated pair without other optional cases')
    listen_fault = fault_profile in LISTEN_PROFILES
    if listen_fault:
        if not (live_replay or profile_session) or fault_phase!='gameplay' or optional_items or terrain_collateral or moving_views:
            raise ValueError('Listen-host impairment requires --live-replay or --profile-session and --fault-phase gameplay')
    elif fault_profile not in ('none','moderate','severe') or fault_profile!='none' and not dedicated_session:
        raise ValueError('Raw UDP faults require the dedicated pair or a dedicated-session diagnostic')
    writer_probe=dedicated_session and not dedicated_pair and fault_profile!='none'
    if fault_phase not in ('bootstrap','gameplay') or fault_phase!='bootstrap' and fault_profile=='none':
        raise ValueError('Fault phase requires an explicit raw UDP fault profile')
    if construction_refusal and (not profile_session or optional_items or fault_profile!='none'):
        raise ValueError('Construction refusal requires the ordinary one-epoch profile session')
    if public_water_regions and (local_view_control or compatibility_refusal):
        raise ValueError("Public water validation requires an actual downloaded scene")
    if cancel_water and not public_water_regions:raise ValueError("Water cancellation requires explicit projected water validation")
    if partial_water_view and not public_water_regions:raise ValueError("Partial water view requires explicit native public-water validation")
    if partial_water_source and not partial_water_view:raise ValueError("Streamed source proof requires the verified partial native water view")
    names=('coop_fixture_world','coop_join_client')
    if moving_views and (not (profile_session or dedicated_pair or writer_probe) or optional_items or construction_refusal or container_contention or gathering_contention or tool_contention):
        raise ValueError('Moving-view proof requires a profile session or dedicated pair without another contention/addon case')
    if moving_distance not in (128,384) or moving_distance!=128 and not moving_views:
        raise ValueError('Moving distance must be128 or384 within the explicit moving-view proof')
    profile_gameplay=profile_restart or profile_session or dedicated_session
    if optional_items and not profile_gameplay:raise ValueError('Optional-item proof requires actual profile gameplay')
    # One-epoch profile receipt 20261206T011207Z retained 68,801,106 bytes
    # plus 22,256,300 bytes of exited renderer cache (<87 MiB combined).
    # Keep >41 MiB headroom; the two-epoch/live-replay forecast stays160 MiB.
    scratch_budget=(192 if dedicated_pair else 128 if profile_session or dedicated_session or compatibility_refusal else 160 if live_replay or profile_restart else 96)*1024**2
    # Exact retained complete profile receipt 20261206T123620Z totals1,160,965
    # report bytes. Add the new remote-view image ceiling196,608 and retain
    # 477,435 bytes (>466KiB) of publication margin. No capture,
    # telemetry or quality is removed; other modes retain their2MiB forecast.
    # Complete dedicated receipt20261206T145834Z retains1,071,856 bytes,
    # including full diagnostics and the628,486-byte scratch identity. Its
    # data-only host produces no host/remote screenshots.1664KiB leaves632,080
    # bytes of margin without omitting logs, captures, hashes or assertions.
    report_budget=(2*1024**2 if dedicated_pair else 1664*1024 if dedicated_session else 1792*1024 if profile_session or compatibility_refusal else 2*1024**2)
    # Moving-view captures add two bounded JPEGs. Verbose client resource logs
    # measured2,531,908 bytes including final manifests in receipt172952Z;
    # admit their real footprint, never alter the shared storage ceiling.
    if moving_views:report_budget=max(report_budget,2*1024**2)
    if client_verbose:report_budget+=1280*1024
    if lab_pair:report_budget+=512*1024  # archived alongside the ordinary receipt
    with RuntimeSlot(ROOT,exclusive=True,timeout=900),fixture_selection(FIXTURE) as selected,ExitStack() as stack:
        others=wait_project_runtime();retain_previous(names,ready_limit=1)
        project=ROOT
        if runtime_tree:
            # Keep the working tests and use the same verified game inputs
            # on both peers, even with unrelated local trials in the checkout.
            from play_pushed import prepare_view,VIEW
            if not re.fullmatch(r'[0-9a-f]{40}',runtime_tree):raise ValueError('Expected a full Git object ID')
        allocation=admit(ROOT,report_bytes=report_budget,scratch_bytes=scratch_budget,world_bytes=0)
        before=protected(full=True)
        original_guard=json.loads(protection_bytes(PROTECTION))
        if lab_pair:
            snapshot=lab_guard(original_guard,selected[1],before)
        elif before!=original_guard:raise ValueError('Protected source changed; reconcile without restoring it')
        work=user_files();source=inputs(names);stamp=time.strftime('%Y%m%dT%H%M%SZ',time.gmtime())
        stage='s06_fault_'+fault_profile+('_gameplay' if fault_phase=='gameplay' else '') if fault_profile!='none' else 's05_dedicated_pair' if dedicated_pair else 's05_dedicated_scene' if dedicated_session else 's02_profile_restart' if profile_restart else 's05_hud_scene' if profile_session else 's01_production_session'
        if compatibility_refusal:stage='s06_required_'+compatibility_refusal
        if container_contention:stage='s06_container_contention'
        if gathering_contention:stage='s04_gather_contention'
        if tool_contention:stage='s04_tool_contention'
        if terrain_collateral:stage='s04_terrain_collateral'
        if warm_rejoin:stage='s06_warm_rejoin'
        if construction_refusal:stage='s06_build_refusal'
        if moving_views:stage='s06_moving_views' if moving_distance==128 else 's06_moving_views_far'
        if public_water_regions:stage="s06_public_water_replay" if live_replay else "s06_public_water_far" if moving_views and moving_distance==384 else "s06_public_water_moving" if moving_views else "s06_public_water_cancel" if cancel_preparing or cancel_download or cancel_water else "s06_public_water_session"
        if partial_water_view:stage=stage.replace('public_water','partial_water')
        if partial_water_source:stage=stage.replace('partial_water','streamed_water')
        if writer_probe:stage='s06_writer_probe_'+fault_profile+('_far' if moving_views else '')
        if listen_fault:stage='s06_listen_'+('shore_' if live_replay else 'profile_')+fault_profile
        if crash_after_save:stage='s06_crash_saved_restart'
        if crash_unsaved:stage='s06_crash_unsaved_restart'
        if crash_unacknowledged:stage='s06_crash_unacknowledged_restart'
        if crash_before_publication:stage='s06_crash_prepublication_restart'
        folder=BASE/stage/stamp;scratch=ROOT/'.build/coop_gameplay'/stage/stamp
        folder.mkdir(parents=True);scratch.mkdir(parents=True)
        guard_path=PROTECTION
        if lab_pair:
            guard_path=folder/'protected.json.z'
            guard_path.write_bytes(snapshot)
        slot=selected[0]['slot'];original=Path(os.environ['APPDATA'])/'Godot/app_userdata/TerraForest/worlds'/(slot+'.trw')
        if sha(original)!=before['worlds/'+slot+'.trw']:raise ValueError('Fixture root identity changed')
        row=dict(status='Running',tests=list(names),admission=allocation,head=git('rev-parse','HEAD').decode().strip(),other_project_processes=others,
                 scope=('Actual data-only dedicated authority plus two independent normal clients; one performs real shared gameplay and the other verifies public results and private isolation. One physical computer; not device/performance acceptance.' if dedicated_pair else 'Actual data-only dedicated authority plus one normal browser/client on one physical computer. Two-client dedicated and physical-device acceptance remain required.' if dedicated_session else 'Actual normal protected-island host plus empty browser/client on one physical computer. Not two-computer/performance acceptance.'),
                 lifecycle=__doc__,checks=[],scratch_root=scratch.relative_to(ROOT).as_posix(),protection_entries=len(before),protection_receipt=guard_path.relative_to(ROOT).as_posix(),protection_sha256=sha(guard_path),
                 verbose_client=client_verbose,walk_trace=walk_trace,
                 local_view_control=local_view_control,
                 cancel_download=cancel_download,
                 cancel_preparing=cancel_preparing,
                 live_replay=live_replay,
                 profile_restart=profile_restart,
                 profile_session=profile_session,
                 shot_feedback=shot_feedback,
                 dedicated_session=dedicated_session,
                 dedicated_pair=dedicated_pair,
                 writer_only_diagnostic=writer_probe,
                 fault_profile=fault_profile,
                 fault_phase=fault_phase,
                 optional_items=optional_items,
                 container_contention=container_contention,
                 crash_after_save=crash_after_save,
                 crash_unsaved=crash_unsaved,
                 crash_unacknowledged=crash_unacknowledged,
                 gathering_contention=gathering_contention,
                 tool_contention=tool_contention,
                 terrain_collateral=terrain_collateral,
                 warm_rejoin=warm_rejoin,
                 construction_refusal=construction_refusal,
                 moving_views=moving_views,
                 moving_distance=moving_distance,
                 public_water_regions=public_water_regions,partial_water_view=partial_water_view,partial_water_source=partial_water_source,
                 cancel_water=cancel_water,
                 crash_before_publication=crash_before_publication,
                 compatibility_refusal=compatibility_refusal,
                 scratch_forecast_bytes=scratch_budget,
                 report_forecast_bytes=report_budget,
                 source_manifest=put_compressed(folder/'sources.json.z',json.dumps(source,separators=(',',':')).encode()))
        if lab_pair:row.update(performance_lab=True,original_guard_sha256=sha(PROTECTION))
        def publish():(folder/'run.json').write_text(json.dumps(row,separators=(',',':'))+'\n')
        publish();processes=[];streams=[];monitors=[];fault_links={};control=socket.socket(socket.AF_INET,socket.SOCK_DGRAM);control.bind(('127.0.0.1',0));control.setblocking(False)
        def launch(role,script,config,extra_env=None):
            # Two optional 256 px close-ups, at most 64 KiB each, inside
            # the existing profile report allowance and retention receipt.
            if shot_feedback:config['shot_feedback']=True
            if role == 'host' and stage == 's05_hud_scene' and not optional_items:
                config['check_zombie_loot'] = True
            path=scratch/(role+'.json');path.write_text(json.dumps(config,separators=(',',':')))
            stream=(folder/(role+'.log')).open('w',encoding='utf-8');streams.append(stream)
            display=['--headless'] if dedicated_session and role.startswith('host') else ['--windowed','--resolution','1280x720']
            command=[str(ENGINE),'--path',str(project),*display,'--max-fps','60','--log-file',str(folder/(role+'.engine.log')),'--script','res://tests/'+script,'--','--coop-'+('fixture' if role.startswith('host') else 'client')+'-config='+path.as_posix()]
            if role=='client' and walk_trace:command.append('--coop-walk-trace')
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
        endpoint=None;host_finished=False;crashed_roles=set()
        try:
            if runtime_tree:
                # The render key includes the native binaries. Use this run's
                # scratch allowance and retention for the matching catalog.
                catalog=scratch/'render_catalog'
                catalog.mkdir()
                row['verified_runtime']=stack.enter_context(prepare_view(runtime_tree,True,test_catalog=catalog))
                project=VIEW
            row['render_bake']=prepare_render_catalog(ENGINE,folder/'render_bake',scratch/'render_bake_userdata',project=project);publish()
            proof=(scratch/'replay_oracle.json').as_posix()
            row['epochs']=[]
            for epoch in range(2 if profile_restart else 1):
                if inputs(names)!=source or user_files()!=work or protected(full=True)!=before:raise ValueError('Inputs/save guards changed before epoch')
                suffix='_restart' if epoch else '';endpoint=None;host_finished=False
                host_role='host'+suffix;client_role='client'+suffix
                if unsaved_mode and epoch==1:
                    baseline=json.loads((scratch/'unsaved_baseline.json').read_text())
                    if sha(scratch/'host/worlds'/(slot+'.trw'))!=baseline['root_sha256']:
                        raise ValueError('Unsaved crash changed the earlier completed disk checkpoint')
                    row['rollback_saved_root_verified']=True;publish()
                host=launch(host_role,'coop_fixture_world.gd',dict(slot=slot,source=original.as_posix(),identity=sha(original),owned=(scratch/'host').as_posix(),picture=(folder/(host_role+'.jpg')).as_posix(),facts=(folder/(host_role+'_facts.json')).as_posix(),production_host=True,control_port=control.getsockname()[1],live_replay=live_replay,cancel_preparing=cancel_preparing,replay_oracle=proof,profile_restart=profile_gameplay,resume_profile=bool(epoch),profile_oracle=(scratch/'host_profiles_oracle.json').as_posix(),dedicated=dedicated_session,dedicated_pair=dedicated_pair,optional_items=optional_items,compatibility_refusal=compatibility_refusal,container_contention=container_contention,gathering_contention=gathering_contention,tool_contention=tool_contention,terrain_collateral=terrain_collateral,construction_refusal=construction_refusal,moving_views=moving_views,moving_distance=moving_distance,cancel_water=cancel_water,partial_water_source=partial_water_source,crash_after_save=crash_after_save,saved_crash_marker=(scratch/'saved_before_crash.json').as_posix(),crash_unsaved=unsaved_mode,crash_unacknowledged=crash_unacknowledged,crash_before_publication=crash_before_publication,prepublication_marker=(scratch/'prepublication_before_crash.json').as_posix(),unacknowledged_marker=(scratch/'unacknowledged_before_crash.json').as_posix(),unsaved_baseline=(scratch/'unsaved_baseline.json').as_posix(),unsaved_client_baseline=(scratch/'unsaved_client_baseline.json').as_posix(),unsaved_crash_marker=(scratch/'unsaved_before_crash.json').as_posix()))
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
                                settings=link_settings(fault_profile)
                                if fault_phase=='bootstrap':(fault_root/'fault_profile_0.json').write_text(json.dumps(settings,separators=(',',':')))
                                roles=('writer','observer') if dedicated_pair else ('writer',)
                                fault_links={role:FaultLink(int(message['port']),role,fault_root) for role in roles}
                            owned=scratch/'client_userdata';owned.mkdir(exist_ok=True)
                            client_config=dict(owned=owned.as_posix(),port=int(message['port']),picture=(folder/(client_role+'.jpg')).as_posix(),local_view_control=local_view_control,cancel_download=cancel_download,cancel_preparing=cancel_preparing,source=original.as_posix(),identity=sha(original),slot=slot,live_replay=live_replay,replay_oracle=proof,profile_restart=profile_gameplay,resume_profile=bool(epoch),profile_oracle=(scratch/'client_profile_oracle.json').as_posix(),building_archive=(scratch/'host/coop_building_export/addon_building_pack.zip').as_posix(),dedicated=dedicated_session,dedicated_pair=dedicated_pair)
                            client_config.update(optional_items=optional_items,item_archive=(scratch/'host/coop_item_export/addon_coop_items.zip').as_posix())
                            client_config['motion_control_port']=endpoint[1] # Test-only walk boundaries, never the game protocol.
                            client_config['container_contention']=container_contention
                            client_config['gathering_contention']=gathering_contention
                            client_config['tool_contention']=tool_contention
                            client_config['terrain_collateral']=terrain_collateral
                            client_config['warm_rejoin']=warm_rejoin
                            client_config['construction_refusal']=construction_refusal
                            client_config['moving_views']=moving_views
                            client_config['moving_distance']=moving_distance
                            client_config['public_water_regions']=public_water_regions
                            client_config['partial_water_view']=partial_water_view
                            client_config['partial_water_source']=partial_water_source
                            client_config['cancel_water']=cancel_water
                            client_config.update(compatibility_refusal=compatibility_refusal,required_source_archive=(scratch/'host/coop_source_export/required_incompatible.zip').as_posix())
                            client_config.update(crash_unsaved=unsaved_mode,crash_unacknowledged=crash_unacknowledged,crash_before_publication=crash_before_publication,prepublication_marker=(scratch/'prepublication_before_crash.json').as_posix(),unsaved_baseline=(scratch/'unsaved_baseline.json').as_posix(),unsaved_client_baseline=(scratch/'unsaved_client_baseline.json').as_posix(),unacknowledged_marker=(scratch/'unacknowledged_before_crash.json').as_posix())
                            if fault_links:client_config.update(port=fault_links['writer'].port,fault_control=fault_root.as_posix(),fault_phase=fault_phase,fault_settings=settings,fault_blackout=not listen_fault or fault_profile=='unstable')
                            client=launch(client_role,'coop_faults.gd' if fault_links else 'coop_addons.gd' if optional_items else 'coop_join_client.gd',client_config,{'APPDATA':str(owned),'TF_M07_INVITATION':message['token']})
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
                    if live_output_bytes(scratch)>scratch_budget or live_output_bytes(folder)>report_budget:raise ValueError('Declared ensemble output exceeded')
                    if any('SCRIPT ERROR:' in (folder/(role+'.log')).read_text(errors='replace') for role,p in processes):raise ValueError('Engine script error; stopped owned ensemble')
                    marker=scratch/('prepublication_before_crash.json' if crash_before_publication else 'unacknowledged_before_crash.json' if crash_unacknowledged else 'unsaved_before_crash.json' if crash_unsaved else 'saved_before_crash.json')
                    if (crash_after_save or unsaved_mode) and epoch==0 and host_role not in crashed_roles and marker.exists():
                        if marker.stat().st_size>1024:raise ValueError('Owned crash marker exceeds its bounded schema')
                        checkpoint=json.loads(marker.read_text())
                        saved_root=scratch/'host/worlds'/(slot+'.trw')
                        if checkpoint.get('phase')!=('prepublication' if crash_before_publication else 'unacknowledged' if crash_unacknowledged else 'unsaved' if crash_unsaved else 'saved') or checkpoint.get('pid')!=host.pid or checkpoint.get('bytes')!=saved_root.stat().st_size or checkpoint.get('sha256')!=sha(saved_root):
                            raise ValueError('Intentional crash marker does not match the owned host and actual saved root')
                        if client is None or host.poll() is not None or (client.poll() is not None if early_cut else not host_finished or client.poll()!=0):
                            raise ValueError('Intentional crash client/host state differs from the declared checkpoint')
                        host.kill();host.wait(timeout=10)
                        if host.poll()!=1:raise ValueError('Owned host did not report the explicit intentional termination exit')
                        crashed_roles.add(host_role);host_finished=True
                        row['intentional_prepublication_crash' if crash_before_publication else 'intentional_unacknowledged_crash' if crash_unacknowledged else 'intentional_unsaved_crash' if crash_unsaved else 'intentional_saved_crash']=dict(role=host_role,exit=host.poll(),marker=marker.relative_to(scratch).as_posix(),**checkpoint);publish()
                    failed=next(((role,p.poll()) for role,p in processes if p.poll() not in (None,0) and role not in crashed_roles),None)
                    if failed:raise ValueError('Owned '+failed[0]+' exited '+str(failed[1])+'; dependent ensemble stopped')
                    # A prior epoch's exited process must never retire a cache
                    # now owned by the new client using the same private root.
                    for role,p in ((client_role,client),('client_observer',observer)):
                        # On reconnect, let the host finish its Save and release
                        # memory before archival. Keep charging the exited cache
                        # to this epoch until then, and retire before root reuse.
                        if warm_rejoin and host.poll() is None:continue
                        if p is not None and p.poll() is not None and role not in retained_roles:
                            label='observer' if role=='client_observer' else 'client'
                            retained=retain_closed_client_renderer(scratch,folder,epoch,'observer_userdata' if label=='observer' else 'client_userdata',label)
                            row['closed_'+label+'_renderer_cache'+suffix]=retained;retained_roles.add(role);publish()
                    if client is not None and client.poll() is not None and (not dedicated_pair or observer is not None and observer.poll() is not None) and not host_finished:
                        control.sendto(b'{"kind":"finish"}',endpoint);host_finished=True
                    if host.poll() is not None and (client is None or client_role in retained_roles) and (observer is None or 'client_observer' in retained_roles):break
                    time.sleep(.25)
                else:raise ValueError('Production join ensemble watchdog reached')
                guards=dict(protected_unchanged=protected(full=True)==before,inputs_unchanged=inputs(names)==source,working_unchanged=user_files()==work)
                row['epochs'].append(dict(epoch=epoch,host_exit=host.poll(),intentional_host_crash=host_role in crashed_roles,client_exit=client.poll() if client is not None else None,observer_exit=observer.poll() if observer is not None else None,**guards));publish()
                if (crash_after_save or unsaved_mode) and epoch==0 and host_role not in crashed_roles:raise ValueError('Declared owned-host crash was not exercised; no restart qualification')
                if host.poll()!=(1 if host_role in crashed_roles else 0) or client is None or client.poll()!=0 or dedicated_pair and (observer is None or observer.poll()!=0) or not all(guards.values()):raise ValueError('Epoch functional/preservation check failed; no restart')
            if warm_rejoin:
                deliveries=[]
                for suffix in ('first','restart'):
                    path=Path(proof+'.delivery_'+suffix)
                    if not path.is_file() or path.stat().st_size>2048:raise ValueError('Warm-rejoin delivery evidence missing or oversized')
                    value=json.loads(path.read_text())
                    fields={'schema','cache_present_before','elapsed_ms','received_bytes','verified_bytes','manifest_bytes','critical_bytes','cache_bytes','ready','critical_ready','world','epoch'}
                    if not isinstance(value,dict) or set(value)!=fields or value['schema']!=1:raise ValueError('Warm-rejoin delivery schema differs')
                    for key in ('elapsed_ms','received_bytes','verified_bytes','manifest_bytes','critical_bytes','cache_bytes'):
                        if type(value[key]) is not int or value[key]<0:raise ValueError('Warm-rejoin counters are invalid')
                    if type(value['cache_present_before']) is not bool or value['ready'] is not True or value['critical_ready'] is not True or not isinstance(value['world'],str) or not re.fullmatch('[0-9a-f]{64}',value['world']) or not isinstance(value['epoch'],str) or not re.fullmatch('[0-9]+',value['epoch']):
                        raise ValueError('Warm-rejoin identity/readiness evidence is invalid')
                    deliveries.append(value)
                cold,warm=deliveries
                row['warm_rejoin_delivery']=deliveries
                row['warm_rejoin_reuse_passed']=not cold['cache_present_before'] and warm['cache_present_before'] and cold['world']==warm['world'] and cold['epoch']!=warm['epoch'] and warm['received_bytes']<cold['received_bytes']
                publish()
                if not row['warm_rejoin_reuse_passed']:raise ValueError('Warm rejoin did not prove stable public lineage, fresh epoch and reduced delivery')
        except Exception as error:row['error']=str(error)
        finally:
            if endpoint and not host_finished and any(role.startswith('host') and process.poll() is None for role,process in processes):
                try:control.sendto(b'{"kind":"finish"}',endpoint)
                except OSError as error:row['error']=row.get('error') or 'Owned finish control failed: '+str(error)
            for role,process in processes:
                if process.poll() is None:process.kill()
                process.wait(timeout=10)
            for stream in streams:stream.close()
            for index,(role,process) in enumerate(processes):
                monitor=monitors[index];monitor.close();text=(folder/(role+'.log')).read_text(errors='replace')
                diagnostics=sorted(set(re.findall(r'(?m)^\s*(?:SCRIPT ERROR:|ERROR:|FAIL\b|WARNING: .*leaked)[^\r\n]*',text)))
                if listen_fault and live_replay and role=='host':
                    events=[json.loads(line[len('PLAYER_ACTION '):]) for line in text.splitlines()
                            if line.startswith('PLAYER_ACTION ') and 'shoreline check' in line]
                    reports=[event['details'] for event in events if event['event']=='session.report']
                    if (len(reports)!=1 or reports[0].get('principal',0)<=1 or 'Pending' not in reports[0].get('context','')
                            or any(event['event']=='session.chat' for event in events)):
                        diagnostics.append('Guest report did not reach the host privately exactly once')
                expected_exit=1 if role in crashed_roles else 0
                row['checks'].append(dict(test='coop_faults' if fault_links and role=='client' else names[0 if role.startswith('host') else 1],role=role,exit=process.poll(),expected_exit=expected_exit,intentional_host_crash=role in crashed_roles,diagnostics=diagnostics,assertions_passed=len(re.findall(r'(?m)^PASS ',text)),resources=monitor.report(),passed=process.poll()==expected_exit and not diagnostics))
            if fault_links:
                row['fault_links']=[link.close() for link in fault_links.values()]
                if not exercised(row['fault_links'],fault_profile):row['error']=row.get('error') or 'Declared raw UDP impairment was not exercised'
            try:row['render_bake_unchanged']='render_bake' in row and render_catalog_signature(project)==row['render_bake']['catalog']
            except Exception as error:row['render_bake_unchanged']=False;row['error']=row.get('error') or str(error)
            control.close();row.update(status='Completed',protected_unchanged=protected(full=True)==before,inputs_unchanged=inputs(names)==source,working_unchanged=user_files()==work)
            payload=json.dumps(scratch_identity(scratch),separators=(',',':')).encode()
            row['scratch_manifest']=put_scratch_manifest(folder,payload)
            row['scratch_identity']=row['scratch_manifest']['sha256']
            row['passed']=not row.get('error') and all(row[k] for k in ('protected_unchanged','inputs_unchanged','working_unchanged','render_bake_unchanged')) and len(row['checks'])==(4 if profile_restart else 3 if dedicated_pair else 2) and all(r['passed'] for r in row['checks']);publish()
            # Include final identities and resource histories in the output
            # check, which previously ran only while the processes were alive.
            if output_bytes(scratch)>scratch_budget or output_bytes(folder)>report_budget:
                row['error']=row.get('error') or 'Declared ensemble output exceeded during finalization'
                row['passed']=False;publish()
        print(json.dumps({k:v for k,v in row.items() if k not in ('admission','source_manifest','lifecycle','checks')}));print(folder/'run.json',flush=True)
        return int(not row['passed'])

if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--client-verbose',action='store_true',help='Bounded client leak attribution; not a performance qualification.')
    parser.add_argument('--optional-items',action='store_true',help='Actual missing-definition private item transfer and owned live addon lifecycle; existing gameplay/storage budgets unchanged.')
    mode=parser.add_mutually_exclusive_group()
    mode.add_argument('--required-source-refusal',choices=['missing','incompatible'],default='',help='Actual required native simulation-addon incompatibility via normal Host/Join, with owned trusted fixtures and safe refusal before player admission.')
    mode.add_argument('--local-view-control',action='store_true',help='Original local readonly scene lifecycle; no join/bootstrap qualification.')
    mode.add_argument('--cancel-download',action='store_true',help='Cancel a real partial public-world transfer before scene/body admission.')
    mode.add_argument('--cancel-preparing',action='store_true',help='Cancel an authenticated join while actual location ownership prevents checkpoint preparation.')
    mode.add_argument('--live-replay',action='store_true',help='Actual saved shoreline changes during download and after entry; oracle is read only and never installs state.')
    mode.add_argument('--profile-restart',action='store_true',help='Two fresh host/client processes on the same owned delta and private userdata; exact profile/inventory restoration, no second world.')
    parser.add_argument('--shot-feedback',action='store_true',help='With --profile-session, check mixed audio and replicated marks on the paid block and island terrain.')
    mode.add_argument('--profile-session',action='store_true',help='One actual normal profile/HUD gameplay epoch with real save; does not qualify fresh-process restoration.')
    mode.add_argument('--dedicated-session',action='store_true',help='One actual data-only authority and normal client gameplay/save epoch. Two-client dedicated and physical-device acceptance remain required.')
    mode.add_argument('--dedicated-pair',action='store_true',help='One actual dedicated authority and two independent normal clients; public world/view convergence and private isolation. Not physical-device acceptance.')
    parser.add_argument('--fault-profile',choices=['none',*LINK_PROFILES],default='none',help='Listen host: good/distant/poor/unstable with --fault-phase gameplay and --live-replay or --profile-session. Dedicated: moderate/severe. Unstable and dedicated include a 2.7s input blackout.')
    parser.add_argument('--fault-phase',choices=['bootstrap','gameplay'],default='bootstrap',help='Apply before cold transfer or after both real clients enter play. Gameplay-only success never qualifies impaired cold join.')
    parser.add_argument('--container-contention',action='store_true',help='With dedicated-pair: both ordinary clients take the same last chest item, restore via normal Store and continue original gameplay. Existing output ceilings unchanged.')
    parser.add_argument('--gathering-contention',action='store_true',help='With dedicated-pair: normal E on one existing natural resource, actual native reward/depletion conservation, then original gameplay/Save. Same output ceilings.')
    parser.add_argument('--tool-contention',action='store_true',help='With dedicated-pair: two normal pickaxe inputs against one actual resource; same output ceilings and original gameplay/Save.')
    parser.add_argument('--crash-after-save',action='store_true',help='With profile-restart: intentionally terminate only the saved owned host before graceful teardown, then verify exact fresh-process world/profile recovery. Other crash phases are not qualified.')
    parser.add_argument('--crash-unsaved',action='store_true',help='With profile-restart: checkpoint admitted profiles, perform ordinary unsaved gameplay, terminate only the verified owned host and test coherent rollback to that checkpoint.')
    parser.add_argument('--crash-before-publication',action='store_true',help='With profile-restart: real pre-placement Save, terminate only the owned host with its actual native addon job still preparing/unpaid, then restore exact private and geometry checkpoint.')
    parser.add_argument('--crash-unacknowledged',action='store_true',help='With profile-restart: terminate the owned authority after actual inventory mutation and before receipt send; verify safe client cleanup, baseline recovery and old-epoch refusal.')
    parser.add_argument('--terrain-collateral',action='store_true',help='With live-replay: actual nonempty tree/ground consequences, network catch-up/live replay and real Save/reload; same output ceilings.')
    parser.add_argument('--warm-rejoin',action='store_true',help='With profile-restart: preserve the first owned session cache and compare bounded native admission counters after real Save/fresh authority. Same output ceilings; not a timing qualification.')
    parser.add_argument('--construction-refusal',action='store_true',help='With profile-session: real pending addon definition withdrawal, asynchronous refusal without debit, queued compound Save and ordinary paid retry; unchanged output ceilings.')
    parser.add_argument('--moving-views',action='store_true',help='With profile-session: normal-input128m outward/return traversal, actual authority observations and view/collision fences; same output budgets and watchdogs.')
    parser.add_argument('--moving-distance',type=int,choices=(128,384),default=128,help='Bounded moving-view distance in metres;384 uses ordinary sprint beyond the initial256m radius. Existing watchdogs unchanged.')
    parser.add_argument("--public-water-regions",action="store_true",help="Explicit process-local projected native-water validation; canonical default, same budgets/deadlines/readiness.")
    mode.add_argument("--cancel-water-preparing",dest="cancel_water",action="store_true",help="Normal Cancel with actual scene-owned native water I/O outstanding; requires --public-water-regions.")
    parser.add_argument("--partial-water-view",action="store_true",help="Explicit local native water residency/publication proof; requires --public-water-regions, retains original source critical set.")
    parser.add_argument("--partial-water-source",action="store_true",help="Experimental optional generated-water products; requires --partial-water-view and its native readiness fences; original defaults/deadlines/budgets retained.")
    parser.add_argument('--walk-trace',action='store_true',help='Moving views only. Record bounded frame phase summaries on the moving client for diagnosis, with the original caps and output budgets.')
    parser.add_argument('--runtime-tree',default='',help='Full Git commit or tree ID for both peers. Use the multiplayer launcher view with current tests and its ordinary storage limits.')
    args=parser.parse_args()
    raise SystemExit(execute(args.client_verbose,args.local_view_control,args.cancel_download,args.live_replay,args.cancel_preparing,args.profile_restart,args.profile_session,args.dedicated_session,args.dedicated_pair,args.fault_profile,args.fault_phase,args.optional_items,args.required_source_refusal,args.container_contention,args.crash_after_save,args.crash_unsaved,args.crash_unacknowledged,args.gathering_contention,args.crash_before_publication,args.tool_contention,args.terrain_collateral,args.warm_rejoin,args.construction_refusal,args.moving_views,args.moving_distance,args.public_water_regions,args.cancel_water,args.partial_water_view,args.partial_water_source,walk_trace=args.walk_trace,shot_feedback=args.shot_feedback,runtime_tree=args.runtime_tree))
