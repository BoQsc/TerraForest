# SPDX-License-Identifier: 0BSD
"""One existing island, native immutable base, owned normal rendered save.

384KiB reports (one192KiB JPEG),64MiB scratch (8MiB real derived cache), zero
new worlds/exports/source copies. Exact completed receipt-owned cold retention;
at most two ordinary ready family runs. Source/save guards before and after.
"""
import json
import os
import time
from pathlib import Path
from check_coop_gameplay import ROOT,BASE,FIXTURE,PROTECTION,inputs,retain_previous
from check_shared_building import fixture_selection,scratch_identity,output_bytes
from check_building_addon import protected
from check_workshop_variant import sha,user_files,protection_bytes,put_compressed,run_test,git
from check_network_document import wait_project_runtime
from runtime_slot import RuntimeSlot
from development_storage import admit
import hashlib
import argparse

def execute(shoreline=False,source_control=False,public_source=False):
    if public_source and (shoreline or source_control): raise ValueError('Public-source and shoreline modes require separate owned receipts')
    shoreline=shoreline or source_control
    names=('coop_fixture_world',);stage='s01_rendered_public_source' if public_source else 's00_shoreline_source_control' if source_control else 's00_shoreline_roundtrip' if shoreline else 's00_rendered_fixture'
    with RuntimeSlot(ROOT,exclusive=True,timeout=900),fixture_selection(FIXTURE) as selected:
        # Retain exact completed captures cold before admitting the next one.
        # Keep one ordinary ready rendered run; every earlier failure/image is
        # still hash-restorable and its original run receipt remains visible.
        others=wait_project_runtime();retain_previous(names,ready_limit=1)
        allocation=admit(ROOT,report_bytes=384*1024,scratch_bytes=64*1024**2,world_bytes=0)
        before=protected(full=True)
        if before!=json.loads(protection_bytes(PROTECTION)):raise ValueError('Protected input changed; do not restore an older baseline')
        stamp=time.strftime('%Y%m%dT%H%M%SZ',time.gmtime());folder=BASE/stage/stamp;scratch=ROOT/'.build/coop_gameplay'/stage/stamp
        folder.mkdir(parents=True,exist_ok=False);scratch.mkdir(parents=True,exist_ok=False)
        source,work=inputs(names),user_files();slot=selected[0]['slot']
        original=Path(os.environ['APPDATA'])/'Godot/app_userdata/TerraForest/worlds'/(slot+'.trw')
        if sha(original)!=before['worlds/'+slot+'.trw']:raise ValueError('Original source identity differs')
        config=dict(slot=slot,source=original.as_posix(),identity=sha(original),owned=(scratch/'owned').as_posix(),picture=(folder/'baseline.jpg').as_posix(),facts=(folder/'facts.json').as_posix(),shoreline=shoreline,source_control=source_control,public_source=public_source)
        config_path=scratch/'launch.json';config_path.write_text(json.dumps(config,separators=(',',':')))
        record=dict(status='Running',stage=stage,tests=list(names),head=git('rev-parse','HEAD').decode().strip(),admission=allocation,other_project_processes=others,fixture=selected[0],protection_entries=len(before),source_manifest=put_compressed(folder/'sources.json.z',json.dumps(source,separators=(',',':')).encode()),scope='Normal rendered immutable-base/owned-delta scene. Mode: '+('public source via actual owner policy' if public_source else 'shoreline with real blast/save/reload' if shoreline else 'baseline load and real shutdown save')+'. No multiplayer, performance or device qualification inferred.',lifecycle=__doc__,checks=[])
        def publish():(folder/'run.json').write_text(json.dumps(record,separators=(',',':'))+'\n')
        publish()
        try:
            # Use this selector's explicitly audited, already admitted 64 MiB
            # scratch forecast, including actual native water publication.
            row=run_test(names[0],folder,scratch,True,arguments=('--coop-fixture-config='+config_path.as_posix(),),max_output_bytes=64*1024**2,watchdog_seconds=360 if shoreline else 120,stop_on_script_error=True)
            row['adaptation']='Only test literals are confined; normal gameplay stays enabled. World directory, packages, configuration, cache and actual native base/delta save are explicitly owned.'
            record['checks']=[row]
            record['outputs_within_forecast']=output_bytes(folder)<=384*1024 and output_bytes(scratch)<=64*1024**2
        except Exception as error:record['error']=str(error)
        finally:
            record.update(status='Completed',protected_unchanged=protected(full=True)==before,inputs_unchanged=inputs(names)==source,working_unchanged=user_files()==work)
            payload=json.dumps(scratch_identity(scratch),separators=(',',':')).encode();identity=hashlib.sha256(payload).hexdigest()
            existing=record['checks'][0].get('scratch_manifest_evidence',{}) if record['checks'] else {}
            # The shared runner already retained this exact immutable manifest.
            # Reference it when byte-identical instead of writing a second copy.
            manifest=existing if existing.get('sha256')==identity else put_compressed(folder/'scratch.json.z',payload)
            record.update(scratch_root=scratch.relative_to(ROOT).as_posix(),scratch_identity=identity,scratch_manifest=manifest)
            record['passed']=not record.get('error') and all(record.get(k,False) for k in ('outputs_within_forecast','protected_unchanged','inputs_unchanged','working_unchanged')) and len(record['checks'])==1 and record['checks'][0]['passed'];publish()
            if output_bytes(folder)>384*1024 or output_bytes(scratch)>64*1024**2:
                record.update(outputs_within_forecast=False,passed=False);publish()
        print(json.dumps({k:v for k,v in record.items() if k not in ('admission','checks','source_manifest','fixture','lifecycle')}));print(folder/'run.json',flush=True)
        return int(not record['passed'])
if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--shoreline',action='store_true')
    parser.add_argument('--source-control',action='store_true')
    parser.add_argument('--public-source',action='store_true')
    args=parser.parse_args()
    raise SystemExit(execute(args.shoreline,args.source_control,args.public_source))
