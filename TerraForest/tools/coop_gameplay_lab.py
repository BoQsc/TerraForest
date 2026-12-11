# SPDX-License-Identifier: 0BSD
"""M07 entry point and bounded direct-transport diagnosis.

The diagnostic admits512KiB reports/32MiB scratch, zero worlds/media/exports.
It uses the original native scheduler and raw bounded UDP fault link. Four
fresh headless comparisons hold identical canonical products, socket bandwidth,
native windows and source hashes; only the declared fault/data-channel case
changes. Two further comparisons use the existing session/worker bridge with
those same products and one data lane. This is not the five whole-world cost pairs or physical acceptance.
Existing delegated controls/session launchers retain their own admission and
exact cold-retention lifecycles. Diagnostic output is receipt-owned; keep one
ready selector generation and reconstruct older bytes through cold manifests.
An optional return-channel diagnosis uses six direct cases within the same
512KiB/32MiB forecast. It holds17 physical channels fixed and compares native
digest keyed return/data ordering with the original single return lane. It
never selects a production routing policy.
"""
import argparse
import hashlib
import json
from pathlib import Path
import runpy
import socket
import sys
import time
import zlib

from check_coop_gameplay import ROOT,BASE,FIXTURE,PROTECTION,inputs,retain_previous
from check_shared_building import fixture_selection,scratch_identity,output_bytes
from check_building_addon import protected
from check_workshop_variant import protection_bytes,user_files,put_compressed,run_test,sha
from check_network_document import wait_project_runtime
from development_storage import admit
from runtime_slot import RuntimeSlot
from game_session_fault_link import FaultLink


def bulk_diagnostic(shape='large',worker_only=False,return_channel_diagnostic=False):
    if return_channel_diagnostic and worker_only:raise ValueError('Return-channel comparison requires direct diagnostic cases')
    names=('coop_world_scheduler',)
    products,product_bytes,metadata_records={'large':(128,16384,128),'small':(512,4096,512),'catalog':(512,4096,8835)}[shape]
    with RuntimeSlot(ROOT,exclusive=True,timeout=900),fixture_selection(FIXTURE):
        wait_project_runtime();retain_previous(names,ready_limit=1)
        admission=admit(ROOT,report_bytes=512*1024,scratch_bytes=32*1024**2,world_bytes=0)
        before=protected(full=True);work=user_files();source=inputs(names)
        if before!=json.loads(protection_bytes(PROTECTION)):raise ValueError('Protected data differs from explicit guard')
        stamp=time.strftime('%Y%m%dT%H%M%SZ',time.gmtime());folder=BASE/'s06_bulk_transport'/stamp;scratch=ROOT/'.build/coop_gameplay/s06_bulk_transport'/stamp
        folder.mkdir(parents=True);scratch.mkdir(parents=True)
        record=dict(status='Running',tests=list(names),admission=admission,scope=__doc__,shape=shape,products=products,product_bytes=product_bytes,metadata_records=metadata_records,worker_only=worker_only,return_channel_diagnostic=return_channel_diagnostic,checks=[],scratch_root=scratch.relative_to(ROOT).as_posix(),protection_receipt=PROTECTION.relative_to(ROOT).as_posix(),protection_sha256=sha(PROTECTION),protected_entries=len(before),source_manifest=put_compressed(folder/'sources.json.z',json.dumps(source,separators=(',',':')).encode()),milestone_passed=False,physical_computers=1)
        def publish():(folder/'run.json').write_text(json.dumps(record,separators=(',',':'))+'\n')
        publish()
        try:
            cases=[('clean',1,'bridge'),('severe',1,'bridge')] if worker_only else [('clean',1,'direct'),('severe',1,'direct'),('severe',4,'direct'),('clean',4,'direct'),('clean',1,'bridge'),('severe',1,'bridge')]
            cases=[(*case,False) for case in cases]
            if return_channel_diagnostic:cases=[('clean',1,'direct',False),('severe',1,'direct',False),('severe',4,'direct',True),('severe',16,'direct',True),('severe',1,'direct',True),('clean',16,'direct',True)]
            for label,lanes,transport,return_stripes in cases:
                if inputs(names)!=source or user_files()!=work or protected(full=True)!=before:raise ValueError('Inputs/save guard changed between diagnostic phases')
                name=f'{transport}_{label}_{lanes}'+('_return' if return_stripes else '');output=folder/name;temporary=scratch/name;output.mkdir();temporary.mkdir()
                with socket.socket(socket.AF_INET,socket.SOCK_DGRAM) as probe:
                    probe.bind(('127.0.0.1',0));server_port=probe.getsockname()[1]
                settings=dict(rtt_ms=100 if label=='severe' else 0,jitter_ms=20 if label=='severe' else 0,loss=.05 if label=='severe' else 0,duplicate=.02 if label=='severe' else 0,bursts=label=='severe')
                (temporary/'fault_profile_0.json').write_text(json.dumps(settings))
                link=FaultLink(server_port,'writer',temporary)
                try:
                    config=temporary/'diagnostic.json';config.write_text(json.dumps(dict(server_port=server_port,proxy_port=link.port,data_lanes=lanes,physical_channels=17 if return_channel_diagnostic else 8,return_stripes=return_stripes,transport=transport,products=products,product_bytes=product_bytes,metadata_records=metadata_records,cache=(temporary/'products.session-cache').as_posix())))
                    result=run_test('coop_world_scheduler',output,temporary,arguments=('--bulk-diagnostic-config='+config.as_posix(),),max_output_bytes=min(8*1024**2,32*1024**2-output_bytes(scratch)),watchdog_seconds=90,stop_on_script_error=True)
                finally:network=link.close()
                console=zlib.decompress((output/'console.log.z').read_bytes()).decode(errors='replace')
                lines=[line.removeprefix('BULK_DIAGNOSTIC ') for line in console.splitlines() if line.startswith('BULK_DIAGNOSTIC ')]
                diagnostic=json.loads(lines[0]) if len(lines)==1 else None
                fault_ok=not network['error'] and (label!='severe' or network['dropped']>0 and network['duplicated']>0)
                record['checks'].append(dict(case=name,result=result,network=network,diagnostic=diagnostic,passed=result['passed'] and fault_ok and diagnostic is not None and diagnostic['complete'] and diagnostic['exact']));publish()
                print(json.dumps(dict(case=name,passed=record['checks'][-1]['passed'],elapsed_us=diagnostic['elapsed_us'] if diagnostic else None)),flush=True)
                if not record['checks'][-1]['passed']:raise ValueError('Diagnostic phase failed: '+name)
                if output_bytes(folder)>512*1024 or output_bytes(scratch)>32*1024**2:raise ValueError('Declared diagnostic output exceeded')
            identities={c['diagnostic']['manifest_sha256'] for c in record['checks']}
            if len(identities)!=1:raise ValueError('Diagnostic phases have different native canonical products')
        except Exception as error:record['error']=str(error)
        finally:
            record.update(status='Completed',protected_unchanged=protected(full=True)==before,inputs_unchanged=inputs(names)==source,working_unchanged=user_files()==work)
            payload=json.dumps(scratch_identity(scratch),separators=(',',':')).encode();record['scratch_identity']=hashlib.sha256(payload).hexdigest();record['scratch_manifest']=put_compressed(folder/'scratch.json.z',payload)
            record['passed']=not record.get('error') and all(record[k] for k in ('protected_unchanged','inputs_unchanged','working_unchanged')) and len(record['checks'])==(2 if worker_only else 6) and all(c['passed'] for c in record['checks']);publish()
        print(folder/'run.json',flush=True)
        return int(not record['passed'])


def main():
    parser=argparse.ArgumentParser(description=__doc__);commands=parser.add_subparsers(dest='mode',required=True)
    diagnostic=commands.add_parser('bulk-diagnostic',help='Direct ENet/native isolation; never gameplay/cost/device acceptance.')
    diagnostic.add_argument('--shape',choices=['large','small','catalog'],default='large',help='Fixed2MiB payload:128 large or512 small products, optionally8835 logical metadata rows.')
    diagnostic.add_argument('--worker-only',action='store_true',help='Run only the existing bridge clean/severe pair; no extra direct repeats.')
    diagnostic.add_argument('--return-channel-diagnostic',action='store_true',help='Six direct fixed17-channel cases compare original and digest keyed ordered return/data lanes1/4/16. Same forecasts/windows; no production routing change.')
    controls=commands.add_parser('controls',help='Delegate to existing audited M07 native controls.');controls.add_argument('--stage',required=True);controls.add_argument('--tests',nargs='+',required=True)
    session=commands.add_parser('session',help='Delegate to existing owned actual world/session runner; pass its options after --.');session.add_argument('arguments',nargs=argparse.REMAINDER)
    args=parser.parse_args()
    if args.mode=='bulk-diagnostic':return bulk_diagnostic(args.shape,args.worker_only,args.return_channel_diagnostic)
    if args.mode=='controls':
        from check_coop_gameplay import execute
        return execute(args.stage,args.tests)
    arguments=args.arguments[1:] if args.arguments[:1]==['--'] else args.arguments
    entry=Path(__file__).with_name('run_coop_session.py');sys.argv=[str(entry),*arguments]
    runpy.run_path(str(entry),run_name='__main__')
    return 0


if __name__=='__main__':raise SystemExit(main())
