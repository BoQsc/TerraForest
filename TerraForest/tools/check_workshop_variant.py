# SPDX-License-Identifier: 0BSD
"""Bounded M02 before/after checks in the main checkout, with protected user data."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import time
import uuid
import zlib

from development_storage import admit
from resource_limits import ResourceMonitor

ROOT=Path(__file__).resolve().parents[1]
REPO=ROOT.parent
ENGINE=Path(r'C:/Program Files (x86)/Steam/steamapps/common/Godot Engine/Godot Engine.exe')
PROTECTED_SLOT='Island_1703_b743c970'
_protected_identities={}
_protected_hashes={}
FOCUSED=(
    'building_authoring','package_lifecycle','package_save_retention','addon_loopback',
    'prefab_building','prefab_composition','prefab_model_attachments','prefab_envelope',
    'prefab_model_only','prefab_library','prefab_library_envelope','prefab_transaction',
    'prefab_staged','prefab_publication','model_admission_history','prefab_clearance',
    'prefab_foundation','water_building_admission','terrain_block_contract',
    'terrain_field_patch','terrain_hit_sound','universal_item_drop','physical_item_drops',
    'original_size_drops','production_building_catalog','presentation_packages',
    'input_surface_regression','text_input_focus','drop_key_standard','prefab_preview_feedback',
    'workshop_prefab_roundtrip','workshop_variant_library','workshop_variant_world','workshop_variant_input')
WORLD_TESTS={'water_player_world','shared_building_world','input_surface_regression','text_input_focus','drop_key_standard','prefab_preview_feedback','workshop_variant_input',
             'direct_prefab_staging','direct_prefab_cost'}


def sha(path):
    with path.open('rb') as stream:return hashlib.file_digest(stream,'sha256').hexdigest()


def git(*args):return subprocess.check_output(['git',*args],cwd=REPO)


def protected(full=False):
    """All saved roots, full latest-world companions, personal library and settings.

    Other historical/test world trees are not enumerated or modified by these
    checks. Full-game selectors require read-only saved-world loading.
    """
    home=Path(os.environ['APPDATA'])/'Godot/app_userdata/TerraForest'
    worlds=home/'worlds'
    paths={p for p in worlds.iterdir() if p.is_file()} if worlds.exists() else set()
    for path in worlds.glob(PROTECTED_SLOT+'.*'):
        if path.is_dir():paths.update(p for p in path.rglob('*') if p.is_file())
    library=home/'building_prefabs'
    if library.exists():paths.update(p for p in library.rglob('*') if p.is_file())
    for pattern in ['*.cfg','*.json']:
        paths.update(p for p in home.glob(pattern) if p.is_file())
    mods=home/'mods'
    if mods.exists():paths.update(p for p in mods.glob('*.cfg') if p.is_file())
    result={}
    for p in sorted(paths):
        info=p.stat();identity=(info.st_dev,info.st_ino,info.st_size,info.st_mtime_ns)
        key=p.relative_to(home).as_posix()
        if full or _protected_identities.get(key)!=identity:
            _protected_hashes[key]=sha(p);_protected_identities[key]=identity
        result[key]=_protected_hashes[key]
    return result


def user_files():
    rows=[r for r in git('status','--porcelain=v1','-z').decode().split('\0') if r]
    return {r[3:]:sha(REPO/r[3:]) for r in rows if (REPO/r[3:]).is_file()}


def put_compressed(path,data):
    payload=zlib.compress(data,9);path.write_bytes(payload)
    assert zlib.decompress(path.read_bytes())==data
    return {'path':path.name,'bytes':len(data),'sha256':hashlib.sha256(data).hexdigest(),'compressed_bytes':len(payload)}


def protection_bytes(path):
    """Resolve an exact ready or receipt-owned cold protection manifest."""
    if path.name.endswith('.archive.json'):
        from retained_artifacts import Store,load_manifest,verify
        record=load_manifest(path);store=Store(ROOT/'reports/retained_artifacts/chunks')
        verify(record,store)
        rows=[row for row in record['files'] if row['path']=='protected.json.z']
        if len(rows)!=1:raise ValueError('Expected one archived protection manifest')
        data=b''.join(store.get(key) for key in rows[0]['chunks'])
    else:data=path.read_bytes()
    return zlib.decompress(data)


def output_bytes(folder):
    total=0
    for path in folder.rglob('*'):
        try:
            if path.is_file():total+=path.stat().st_size
        except FileNotFoundError:
            # The live bounded terrain cache can evict a file between directory
            # enumeration and stat. A file already removed occupies no output.
            continue
    return total


def run_test(name,folder,scratch,render=False,arguments=(),*,max_output_bytes=32*1024*1024,io_literals=(),saved_water_fixture=False,watchdog_seconds=None,stop_on_script_error=False):
    if watchdog_seconds is not None and (type(watchdog_seconds) is not int or not 1<=watchdog_seconds<=360):
        raise ValueError('Explicit check watchdog must be an integer within 1–360 seconds')
    if saved_water_fixture and (name not in ('water_barrel_world','water_swimming_world') or not render):
        raise ValueError('Saved-water fixture requires its audited rendered selector')
    # M07's owned real save/reload fixture declares and admits 64 MiB total
    # scratch. A generated-water save can publish >32 MiB before its compound
    # root; preserve that bounded work instead of killing its publication.
    ceiling=(64 if name=='coop_fixture_world' and render else 48 if saved_water_fixture or name=='water_player_world' else 32)*1024*1024
    if not 0 < max_output_bytes <= ceiling:
        raise ValueError('Per-check output bound exceeds the audited selector forecast')
    source=ROOT/'tests'/(name+'.gd')
    if not source.is_file():raise ValueError('Missing audited selector: '+name)
    text=source.read_text()
    # These are fixture/report path substitutions only. No assertions, operation
    # arguments, result handling or test bodies are changed.
    user=scratch/'user';user.mkdir(exist_ok=True)
    output=scratch/'outputs';output.mkdir(exist_ok=True)
    adapted=text.replace('user://',user.as_posix()+'/').replace('res://reports',output.as_posix())
    for original,replacement in io_literals:
        if not original.startswith('"res://') or not original.endswith('"') or original not in adapted:
            raise ValueError('Expected an audited resource I/O literal')
        adapted=adapted.replace(original,replacement)
    backend_io_adapter=False
    if name in ('inventory_drop_persistence','world_persistence'):
        # TerrainWorld chooses user:// internally, after the test assigns its
        # slot. Redirect only Backend.start's storage paths; keep the actual
        # terrain, autosave, native worker/archive, reload and assertions.
        marker=('terrain=load("res://addons/volumetric_terrain/terrain_world.gd").new()' if name=='inventory_drop_persistence' else 'terrain = Terrain.new()')
        if adapted.count(marker)!=1 or adapted.count('extends SceneTree')!=1:
            raise ValueError('Reaudit the drop-persistence I/O fixture')
        fixture='''class ReceiptBackend extends "res://addons/volumetric_terrain/terrain_backend.gd":
    func start(use_temporary:bool)->Error:
        var owned_root:String="'''+user.as_posix()+'''"
        DirAccess.make_dir_recursive_absolute(owned_root.path_join("worlds"))
        save_path=owned_root.path_join("worlds").path_join(save_path.get_file())
        cache_path=owned_root.path_join("terrain_cache")
        return super.start(use_temporary)
'''
        adapted=adapted.replace('extends SceneTree','extends SceneTree\n'+fixture.replace('    ','\t'),1)
        adapted=adapted.replace(marker,marker+'\n\tterrain.backend=ReceiptBackend.new()',1)
        backend_io_adapter=True
    if name in WORLD_TESTS:
        if not render:raise ValueError('World/input selectors require isolated rendering')
        if saved_water_fixture:
            if name not in ('water_barrel_world','water_swimming_world') or 'func _initialize(' in adapted:
                raise ValueError('Reaudit inherited saved-water fixture initialization')
            adapted=adapted.replace('extends "water_static_mining.gd"','extends "res://tests/water_static_mining.gd"')
            adapted=adapted.replace('preload("water_pool_topology.gd")','preload("res://tests/water_pool_topology.gd")')
            # Saved lakes skip the fresh review-world authoring helper. Observe
            # actual saved-world readiness before setting its test-only marker.
            # Leave every original operation and assertion unchanged.
            adapted+='''
func _initialize()->void:
 ProjectSettings.set_setting("terraforest/offscreen_session",true)
 super._initialize()
 call_deferred("_receipt_saved_water_ready")
func _receipt_saved_water_ready()->void:
 var deadline:=Time.get_ticks_msec()+110000
 while Time.get_ticks_msec()<deadline:
  if is_instance_valid(game) and game.startup_complete and not game.loading_active and game.terrain.world_ready and game.terrain.snapshot_restore_ok:
   var state:Dictionary=game.lakes.statistics()
   if state.lakes>0 and state.render_ready:
    game.player_hud.equip_item(401)
    game.set_meta("water_bucket_review_ready",true)
    return
  await process_frame
'''
        heading=re.search(r'func _initialize\([^\n]*?\)\s*(?:->\s*void\s*)?:',adapted)
        if not heading:raise ValueError('Expected audited initialization hook')
        following=adapted[heading.end():]
        # Match the source's indentation, including one-space legacy tests.
        indentation=re.search(r'(?m)^([ \t]+)\S',text).group(1)
        injection='\n'+indentation+'ProjectSettings.set_setting("terraforest/offscreen_session",true)'
        if following.split('\n',1)[0].strip():injection+='\n'+indentation
        adapted=adapted[:heading.end()]+injection+following
        adapted=adapted.replace('root.add_child(game)','game.terrain.backend.disk_cache.byte_limit=8388608;root.add_child(game)')
        if name=='prefab_preview_feedback':
            # Loaded saves can have another camera presentation. Reapply the
            # original test's camera fixture after its settling frames.
            adapted=adapted.replace('var hit: Dictionary=game._structure_target(false)',
                'game.camera.global_position=Vector3(.5,65,4);game.camera.look_at(Vector3(.5,60.5,.5))\n'+indentation+
                'print("PREVIEW_FIXTURE cell=",game.structures.blocks.get_cell(Vector3i(0,60,0))," camera=",game.camera.global_position," cell_ray=",game.structures.blocks.raycast_cells(game.camera.global_position,game.camera.global_position-game.camera.global_basis.z*48))\n'+indentation+
                'var hit: Dictionary=game._structure_target(false)')
    driver=scratch/(name+'.gd');driver.write_text(adapted,encoding='utf-8')
    log=scratch/'console.log';engine_log=scratch/'engine.log'
    display=['--fullscreen','--resolution','1920x1080','--max-fps','60'] if name=='input_surface_regression' else ['--resolution','1280x720','--max-fps','60']
    command=[str(ENGINE),*(display if render else ['--headless']),
             '--path',str(ROOT),'--log-file',str(engine_log),'--script',str(driver)]
    if name in WORLD_TESTS:
        command+=['--','--world-slot='+PROTECTED_SLOT,'--snapshot-readonly','--temporary','--derived-cache='+(scratch/'cache').as_posix()]
    if arguments:
        if '--' not in command:command.append('--')
        command.extend(arguments)
    if render:
        from isolated_render_process import IsolatedRenderProcess
        process_type=IsolatedRenderProcess
    else:process_type=subprocess.Popen
    started=time.monotonic();timed_out=False;limit_reason=None
    with log.open('w') as stream:
        process=process_type(command,cwd=ROOT,stdout=stream,stderr=subprocess.STDOUT,
                             creationflags=getattr(subprocess,'CREATE_NO_WINDOW',0))
        monitor=ResourceMonitor(process.pid)
        try:
            while process.poll() is None:
                monitor.sample()
                if (name.startswith('shared_building') or stop_on_script_error) and log.exists() and 'SCRIPT ERROR:' in log.read_text(errors='replace'):
                    limit_reason=('M05 driver/runtime error; stopped owned process before watchdog' if name.startswith('shared_building')
                                  else 'Driver/runtime error; stopped owned process before watchdog')
                    process.kill();break
                # The integrated driver includes startup, twelve bounded paging
                # waits and lifecycle checks; this watchdog is not a CPU/frame gate.
                watchdog=watchdog_seconds if watchdog_seconds is not None else (360 if name in ['workshop_variant_world','shared_building_world'] else 120)
                if time.monotonic()-started>watchdog:timed_out=True;process.kill();break
                if output_bytes(scratch)>max_output_bytes:
                    limit_reason=('32 MiB per-check output exceeded' if max_output_bytes==32*1024*1024
                                  else f'{max_output_bytes} byte per-check output bound exceeded')
                    process.kill();break
                if log.stat().st_size>192*1024 or (engine_log.exists() and engine_log.stat().st_size>192*1024):
                    limit_reason='192 KiB per-log output exceeded';process.kill();break
                time.sleep(.2)
            code=process.wait();resources=monitor.report()
        finally:
            if process.poll() is None:process.kill();process.wait()
            monitor.close()
            if render:process.close()
    content=log.read_text(errors='replace')
    diagnostics=sorted(set(re.findall(r'(?m)^\s*(?:SCRIPT ERROR:|ERROR:|FAIL\b|WARNING: .*leaked)[^\r\n]*',content)))
    row={'test':name,'mode':'rendered' if render else 'headless','source_sha256':sha(source),
         'driver_sha256':sha(driver),'adaptation':'Direct user/report I/O literals relocated. World selectors use offscreen presentation, a read-only existing-world fixture and bounded 8 MiB derived cache. Prefab-preview camera fixture is reapplied after settling saved presentation; original assertions and consumer operations unchanged.',
         'exit':code,'seconds':time.monotonic()-started,'timeout':timed_out,'output_limit':limit_reason,
         'watchdog_seconds':watchdog_seconds if watchdog_seconds is not None else (360 if name in ['workshop_variant_world','shared_building_world'] else 120),
         'assertions_passed':len(re.findall(r'(?m)^PASS\b',content)),
         'diagnostics':diagnostics,'resources':resources,
         'command':command,'outputs':[]}
    if io_literals:row['additional_io_literals']=[original for original,_ in io_literals]
    if backend_io_adapter:row['backend_io_adapter']='Only save/cache paths relocated at the actual Backend.start seam; original terrain/autosave/worker/archive/reload operations and assertions unchanged'
    # Keep every sample without expanding long-run telemetry in each receipt.
    intervals=row['resources'].pop('sample_intervals',[])
    if intervals:
        row['resources']['sample_intervals_evidence']=put_compressed(
            folder/'resource_samples.json.z',json.dumps(intervals,separators=(',',':')).encode())
    for p in sorted(scratch.rglob('*')):
        if p.is_file():
            rel=p.relative_to(scratch).as_posix()
            # Large capture telemetry stays in the exact scratch manifest and
            # is cold-archived after exit; do not duplicate it in hot reports.
            if p==driver or p in [log,engine_log] or (p.suffix=='.json' and p.stat().st_size<=65536):
                target=folder/(rel.replace('/','_')+'.z')
                row['outputs'].append({'source':rel,**put_compressed(target,p.read_bytes())})
    scratch_manifest={p.relative_to(scratch).as_posix():{'bytes':p.stat().st_size,'sha256':sha(p)} for p in sorted(scratch.rglob('*')) if p.is_file()}
    row['scratch_files']=len(scratch_manifest)
    row['scratch_bytes']=sum(value['bytes'] for value in scratch_manifest.values())
    row['scratch_manifest_evidence']=put_compressed(folder/'scratch_manifest.json.z',json.dumps(scratch_manifest,separators=(',',':')).encode())
    if saved_water_fixture:row['saved_water_fixture']='Existing read-only lake; original operations/assertions unchanged; inherited initialization observes actual startup/terrain restore/lake render readiness before setting only the test review sentinel. Captures/large telemetry remain in cold-retained scratch.'
    row['passed']=code==0 and not timed_out and not limit_reason and not diagnostics and row['assertions_passed']>0 and not resources.get('exceeded',False)
    return row


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--stage',required=True)
    parser.add_argument('--tests',nargs='+',choices=FOCUSED)
    parser.add_argument('--rendered',action='store_true')
    parser.add_argument('--report-kib',type=int,help='Declared bounded report forecast for this selected batch; does not change storage limits')
    parser.add_argument('--reuse-protection',type=Path,help='Exact ready protected.json.z from an earlier stage; verified against current data before reuse')
    parser.add_argument('--argument',action='append',default=[],help='Recorded test fixture/phase argument; repeat for multiple arguments')
    args=parser.parse_args()
    if args.tests is None:args.tests=[name for name in FOCUSED if args.rendered or name not in WORLD_TESTS]
    if not re.fullmatch(r'[a-z0-9_]{1,48}',args.stage):parser.error('Use a short stage label')
    if args.report_kib is not None and not 64<=args.report_kib<=4096:parser.error('Report forecast must be 64..4096 KiB')
    report_bytes=(args.report_kib or (256 if args.reuse_protection else 768))*1024
    allocation=admit(ROOT,report_bytes=report_bytes,scratch_bytes=128*1024*1024,world_bytes=0)
    token=time.strftime('%Y%m%dT%H%M%S',time.gmtime())+'_'+uuid.uuid4().hex[:6]
    folder=ROOT/'reports/workshop_variant'/args.stage/token
    scratch=ROOT/'.build/workshop_variant'/args.stage/token
    folder.mkdir(parents=True,exist_ok=False);scratch.mkdir(parents=True,exist_ok=False)
    saves=protected(full=True);working=user_files()
    serialized=json.dumps(saves,separators=(',',':')).encode()
    if args.reuse_protection:
        prior=args.reuse_protection.resolve()
        if not prior.is_relative_to((ROOT/'reports/workshop_variant').resolve()) or not prior.is_file():
            raise ValueError('Protection reuse must refer to this check family')
        if protection_bytes(prior)!=serialized:
            raise ValueError('Protected data differs from the earlier immutable baseline')
        protected_manifest={'external_path':prior.relative_to(ROOT).as_posix(),'bytes':len(serialized),
                            'sha256':hashlib.sha256(serialized).hexdigest(),'compressed_bytes':prior.stat().st_size}
    else:protected_manifest=put_compressed(folder/'protected.json.z',serialized)
    record={'stage':args.stage,'status':'Running','head':git('rev-parse','HEAD').decode().strip(),
            'admission':allocation,'scope':'Focused authored document/prefab/native controls. Rendered world selectors load the protected latest world read-only, with an owned bounded derived cache; no new world, source copy or export.',
            'lifecycle':'Keep at most two ordinary ready results per stage. Compressed raw logs retain exact hashes; scratch paths are receipt-owned. Cold-retain or remove only exact recorded disposable fixture/build output after process exit. Never retire original user files, worlds, library or regression evidence.',
            'protected_manifest':protected_manifest,
            'working_files':working,'checks':[]}
    (folder/'run.json').write_text(json.dumps(record,indent=2)+'\n')
    for name in args.tests:
        before=protected();assert before==saves,'Protected data changed before check; preserve and investigate'
        check_folder=folder/name;check_scratch=scratch/name
        check_folder.mkdir();check_scratch.mkdir()
        row=run_test(name,check_folder,check_scratch,args.rendered,args.argument)
        row['protected_unchanged']=protected()==saves
        row['original_working_files_unchanged']=all(sha(REPO/p)==v for p,v in working.items())
        if not row['protected_unchanged'] or not row['original_working_files_unchanged']:row['passed']=False
        record['checks'].append(row)
        (folder/'run.json').write_text(json.dumps(record,indent=2)+'\n')
        print(json.dumps({k:row[k] for k in ['test','mode','exit','assertions_passed','passed','protected_unchanged','original_working_files_unchanged']}),flush=True)
        if not row['protected_unchanged'] or not row['original_working_files_unchanged']:
            raise RuntimeError('Preservation comparison changed; stop without rewriting original data')
        if sum(p.stat().st_size for p in folder.rglob('*') if p.is_file())>report_bytes:
            raise RuntimeError('Admitted report reservation exceeded; retain and stop')
    record['status']='Completed';record['functional_results_passed']=all(x['passed'] for x in record['checks'])
    record['protected_unchanged']=protected(full=True)==saves
    record['report_bytes']=sum(p.stat().st_size for p in folder.rglob('*') if p.is_file())
    (folder/'run.json').write_text(json.dumps(record,indent=2)+'\n')
    print(json.dumps({'report':str(folder/'run.json'),'checks':len(record['checks']),'passed':record['functional_results_passed'],'protected_unchanged':record['protected_unchanged']}),flush=True)
    return 0 if record['functional_results_passed'] and record['protected_unchanged'] else 1


if __name__=='__main__':raise SystemExit(main())
