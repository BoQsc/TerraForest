# SPDX-License-Identifier: 0BSD
"""M06 bounded source-bound checks; no new playable world, export or source copy.

Each family admits512KiB reports/16MiB work; rendered controls admit1MiB
reports and8MiB fixture-cache headroom per world control plus8MiB launcher
reserve, capped at32MiB. The three-control baseline used19.7MiB. Zero worlds.
Original water capture selectors declare48MiB scratch for PNGs/telemetry;
repository category ceilings remain unchanged and all bytes are cold-retained.
Only relocated individual test drivers and <=2MiB owned native archives may be
written. Two ordinary ready runs per selector family; exact evidence is cold
retained after processes exit. Failed checks never authorize restoring saves.
"""
import argparse
import hashlib
import json
from pathlib import Path
import re
import time

from check_workshop_variant import ROOT,git,sha,user_files,put_compressed,protection_bytes,run_test,WORLD_TESTS
from check_building_addon import protected
from check_shared_building import fixture_selection,scratch_identity,output_bytes
from check_network_document import wait_project_runtime,run_transport
from development_storage import admit
from runtime_slot import RuntimeSlot
from retained_artifacts import Store,archive,retire,load_manifest
from maintain_performance_artifacts import owned_lease

BASE=ROOT/'reports/game_session'
MAP=ROOT/'docs/GAME_SESSION_FILE_MAP.json'
FIXTURE=ROOT/'reports/inhabited_island_world/m05_fixture_20261203T163419Z/m05_fixture.json'
PROTECTION=ROOT/'reports/shared_building/fixture_protection/20261203T164603Z/protected.json.z'
READONLY_DATA_TESTS={'game_authority_world'}
ENSEMBLE_TESTS={'game_session_process','game_session_domain','game_session_addons','game_session_readers','game_session_concurrent','game_session_scene_process','game_session_client_scene_process','game_session_ownership','game_session_faults','game_session_restart','game_session_policy','game_session_source_rate','game_session_qos'}
RENDERED_ENSEMBLES={'game_session_scene_process','game_session_client_scene_process','game_session_ownership','game_session_qos'}
# Audited original controls use the same narrow I/O/read-only fixture adapter.
# No assertion, camera, focus event or consumer operation is changed.
WORLD_TESTS.update({'focus_return','third_person_view','game_session_controls','water_swimming_world','water_barrel_world'})


def selectors(names,rendered):
    plan=json.loads(MAP.read_text())
    allowed={Path(path).stem for suite in plan['regression_suites']
             for path in suite.get('original_controls',[])+suite.get('planned_controls',[])
             if path.startswith('tests/') and path.endswith('.gd')}
    if not names or len(set(names))!=len(names):raise ValueError('Select distinct audited controls')
    for name in names:
        if name not in allowed or not re.fullmatch('[a-z][a-z0-9_]{0,63}',name):raise ValueError('Unmapped control: '+name)
        source=ROOT/'tests'/f'{name}.gd'
        if not source.is_file():raise ValueError('Unimplemented control: '+name)
        if name in WORLD_TESTS and not rendered:raise ValueError('World/input controls require rendered fixture')
        if name in RENDERED_ENSEMBLES and not rendered:raise ValueError('Shared scene proof requires rendered processes')
        if 'res://demo/world.tscn' in source.read_text() and name not in WORLD_TESTS and name not in RENDERED_ENSEMBLES:raise ValueError('World driver requires an explicit read-only adapter: '+name)
    return tuple(names)


def inputs(names):
    plan=json.loads(MAP.read_text());paths={ROOT/r['path'] for r in plan['rows'] if not r['path'].startswith('docs/')}
    paths|={ROOT/'tests'/f'{name}.gd' for name in names}
    return {p.relative_to(ROOT).as_posix():sha(p) if p.is_file() else None for p in sorted(paths)}


def retain_scratch(record,folder,store):
    scratch=(ROOT/record['scratch_root']).resolve();boundary=(ROOT/'.build/game_session').resolve()
    if not scratch.is_relative_to(boundary) or len(scratch.relative_to(boundary).parts)!=2:raise ValueError('Scratch retirement must stay in the M06 runner family')
    # Cache trees have thousands of members. Keep their reconstruction index
    # in the bounded cold store, not as a multi-MiB hot report per tiny run.
    legacy=folder/'scratch.archive.json'
    manifest=legacy if legacy.exists() else ROOT/'reports/retained_artifacts/manifests/game_session'/folder.parent.name/folder.name/'scratch.archive.json'
    actual=scratch_identity(scratch)
    if manifest.exists():
        retained=load_manifest(manifest);expected={r['path']:{'bytes':r['bytes'],'sha256':r['sha256']} for r in retained['files']}
        if any(expected.get(name)!=value for name,value in actual.items()):raise ValueError('Changed scratch retained without retirement')
    else:
        payload=json.dumps(actual,separators=(',',':')).encode()
        if hashlib.sha256(payload).hexdigest()!=record['scratch_identity']:raise ValueError('Receipt-owned scratch changed; no retirement')
        retained=archive(scratch,[p.name for p in scratch.iterdir()],manifest,store,{'kind':'completed-game-session-scratch','identity':record['scratch_identity']})
    retire(retained,store,scratch)
    if manifest!=legacy:
        (folder/'scratch.archive.link.json').write_text(json.dumps({'path':manifest.relative_to(ROOT).as_posix(),'sha256':sha(manifest)},separators=(',',':'))+'\n')
    return manifest


def retain_previous(names):
    ready=[]
    for path in BASE.glob('*/*/run.json'):
        row=json.loads(path.read_text())
        if row.get('status')=='Completed' and row.get('tests')==list(names) and not (path.parent/'evidence.archive.json').exists() and not any((path.parent/p).exists() for p in ('.retain','RETAIN_READY')):ready.append(path)
    for path in sorted(ready,key=lambda p:p.stat().st_mtime_ns)[:-1]:
        admit(ROOT,report_bytes=16*1024,scratch_bytes=0,world_bytes=0)
        with owned_lease(ROOT/'reports/retained_artifacts/writer',ROOT):
            store=Store(ROOT/'reports/retained_artifacts/chunks')
            retain_scratch(json.loads(path.read_text()),path.parent,store)
            record=archive(path.parent,[p.name for p in path.parent.iterdir()],path.parent/'evidence.archive.json',store,{'kind':'completed-game-session-control','receipt_sha256':sha(path)})
            retire(record,store,path.parent,keep=('run.json',))


def execute(stage,names,rendered=False):
    if not re.fullmatch(r's0[0-7]_[a-z0-9_]{1,39}',stage):raise ValueError('Expected s00–s07 stage label')
    names=selectors(names,rendered)
    report_bytes=(1024 if rendered else 512)*1024
    ensemble=bool(ENSEMBLE_TESTS & set(names))
    scratch_mib=32 if ensemble else min(32,max(16,8+8*sum(name in WORLD_TESTS for name in names))) if rendered else 16
    if 'terrain_geometry_cache_probe' in names:scratch_mib=32
    if set(names)&{'water_player_world','water_barrel_world'}:scratch_mib=48
    scratch_bytes=scratch_mib*1024**2
    with RuntimeSlot(ROOT,exclusive=True,timeout=900),fixture_selection(FIXTURE) as selected:
        foreign=wait_project_runtime();retain_previous(names)
        allocation=admit(ROOT,report_bytes=report_bytes,scratch_bytes=scratch_bytes,world_bytes=0)
        before=protected(full=True)
        if before!=json.loads(protection_bytes(PROTECTION)):raise ValueError('Protected data changed; reconcile without restoring older data')
        stamp=time.strftime('%Y%m%dT%H%M%SZ',time.gmtime());folder=BASE/stage/stamp;scratch=ROOT/'.build/game_session'/stage/stamp
        folder.mkdir(parents=True,exist_ok=False);scratch.mkdir(parents=True,exist_ok=False)
        source,work=inputs(names),user_files()
        record=dict(stage=stage,status='Running',tests=list(names),head=git('rev-parse','HEAD').decode().strip(),admission=allocation,other_project_processes=foreign,fixture=selected[0],protection=dict(path=PROTECTION.relative_to(ROOT).as_posix(),sha256=sha(PROTECTION),entries=len(before)),source_manifest=put_compressed(folder/'sources.json.z',json.dumps(source,separators=(',',':')).encode()),work_manifest=put_compressed(folder/'work.json.z',json.dumps(work,separators=(',',':')).encode()),checks=[],scope='Only selected actual original/native controls; no broader M06 qualification inferred.',lifecycle='Two ordinary ready runs per selector family; receipt-owned verified cold retention, including failures; no saves/source tree copies/exports.')
        def publish():(folder/'run.json').write_text(json.dumps(record,separators=(',',':'))+'\n')
        publish()
        try:
            for name in names:
                assert inputs(names)==source and protected()==before,'Sources/preserved data changed while queued'
                output=folder/name;temporary=scratch/name;output.mkdir();temporary.mkdir()
                remaining=scratch_bytes-output_bytes(scratch)
                if remaining<65536:raise ValueError('Declared scratch exhausted')
                if name=='game_session_cost':
                    from game_session_cost_lab import run_cost
                    row=run_cost(output,temporary)
                elif name=='shared_building_cost':
                    from shared_building_lab import run_ensemble as shared_cost
                    row=shared_cost(output,temporary,False,cost=True)
                elif name=='water_player_world':
                    from shared_building_lab import run_saved_shoreline
                    import check_workshop_variant as workshop
                    row=run_saved_shoreline(output,temporary,workshop.PROTECTED_SLOT,remaining)
                elif name in ENSEMBLE_TESTS:
                    from game_session_lab import run_ensemble
                    import check_workshop_variant as workshop
                    row=run_ensemble(output,temporary,name,workshop.PROTECTED_SLOT,rendered)
                elif name in ('network_document','network_replication','network_restart','network_client_ui','network_impairment','network_cost'):
                    row=run_transport(output,temporary,name)
                else:
                    arguments=()
                    saved_water_fixture=name in ('water_barrel_world','water_swimming_world')
                    if name=='water_barrel_world':arguments=('--check-evidence-dir='+(temporary/'outputs').as_posix(),)
                    if name=='terrain_geometry_cache_probe':arguments=('--whole-patch-terrain',)
                    if name=='game_session_scaling':arguments=('--network-output='+temporary.as_posix(),)
                    if name=='game_session_controls':
                        import socket
                        with socket.socket(socket.AF_INET,socket.SOCK_DGRAM) as probe:
                            probe.bind(('127.0.0.1',0));port=probe.getsockname()[1]
                        arguments=('--game-port='+str(port),)
                    if name in READONLY_DATA_TESTS:
                        import check_workshop_variant as workshop
                        arguments=('--world-slot='+workshop.PROTECTED_SLOT,'--snapshot-readonly','--temporary','--derived-cache='+(temporary/'cache').as_posix())
                    io_literals=()
                    if name=='terrain_geometry_cache_probe':
                        io_literals=(('"res://probe_world.trw"','"'+(temporary/'native_probe.trw').as_posix()+'"'),('"res://probe_cache"','"'+(temporary/'probe_cache').as_posix()+'"'))
                    row=run_test(name,output,temporary,rendered,arguments,max_output_bytes=remaining,io_literals=io_literals,saved_water_fixture=saved_water_fixture)
                    if name=='terrain_geometry_cache_probe':
                        archive_bytes=sum(p.stat().st_size for p in temporary.rglob('*') if p.is_file() and p.relative_to(temporary).parts[0].startswith('native_probe.trw'))
                        row['owned_native_archive_bytes']=archive_bytes
                        if archive_bytes>2*1024**2:row['passed']=False;row['archive_limit']='2MiB owned native archive limit'
                record['checks'].append(row);publish()
                assert output_bytes(folder)<=report_bytes and output_bytes(scratch)<=scratch_bytes,'Declared outputs exceeded'
                print(json.dumps({k:row[k] for k in ('test','passed','assertions_passed')}),flush=True)
        except Exception as error:record['error']=str(error)
        finally:
            record.update(status='Completed',protected_unchanged=protected(full=True)==before,inputs_unchanged=inputs(names)==source,working_unchanged=user_files()==work)
            payload=json.dumps(scratch_identity(scratch),separators=(',',':')).encode()
            record.update(scratch_root=scratch.relative_to(ROOT).as_posix(),scratch_identity=hashlib.sha256(payload).hexdigest(),scratch_manifest=put_compressed(folder/'scratch.json.z',payload))
            record['passed']=not record.get('error') and all(record[k] for k in ('protected_unchanged','inputs_unchanged','working_unchanged')) and len(record['checks'])==len(names) and all(c['passed'] for c in record['checks'])
            publish()
        print(folder/'run.json',flush=True)
        return int(not record['passed'])


if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__);parser.add_argument('--stage',required=True);parser.add_argument('--tests',nargs='+',required=True);parser.add_argument('--rendered',action='store_true')
    args=parser.parse_args();raise SystemExit(execute(args.stage,args.tests,args.rendered))
