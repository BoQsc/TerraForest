# SPDX-License-Identifier: 0BSD
"""Human-operated M07 devices. Never converts localhost/lab runs into acceptance.

Each device admits2MiB reports/128MiB scratch, four gameplay JPEGs sharing768KiB,
and independent userdata. No island, export, installation or source copy is made.
Completed output is receipt-owned and exactly cold-retained; keep two ordinary
ready generations. Source/saves stay frozen until every owned process exits.
Normal render-bake preparation reuses64MiB of phase work and128KiB report
margin before launching gameplay; compiler-owned generated catalogs stay bounded.
"""
import argparse
import hashlib
import ipaddress
import json
import os
from pathlib import Path
import re
import secrets
import socket
import godot_process
import subprocess
import time
import zlib

from check_workshop_variant import ROOT, ENGINE, user_files, sha, put_compressed
from check_coop_gameplay import inputs
from check_shared_building import fixture_selection, output_bytes, scratch_identity
from development_storage import admit
from runtime_slot import RuntimeSlot, runtime_processes
from resource_limits import ResourceMonitor
from retained_artifacts import Store, archive, retire
from maintain_performance_artifacts import owned_lease
from prepare_render_catalog import ensure as prepare_render_catalog,signature as render_catalog_signature

BASE=ROOT/'reports/coop_two_computer'
FIXTURE=ROOT/'reports/inhabited_island_world/m05_fixture_20261203T163419Z/m05_fixture.json'
CASES=tuple('PC%02d'%i for i in range(1,13))
REPORT_LIMIT=2*1024**2
SCRATCH_LIMIT=128*1024**2

def encoded(value):return (json.dumps(value,separators=(',',':'),ensure_ascii=False)+'\n').encode()
def atomic(path,value,limit=256*1024):
    raw=encoded(value)
    if len(raw)>limit:raise ValueError('Bounded metadata exhausted')
    temporary=path.with_name(path.name+'.next');temporary.write_bytes(raw);temporary.replace(path)
def identifier(value):
    if not re.fullmatch(r'[A-Za-z0-9][A-Za-z0-9_-]{0,47}',value):raise argparse.ArgumentTypeError('Use an anonymous1–48 character tag')
    return value
def personal_saves():
    result={}
    parent=Path(os.environ['APPDATA'])/'Godot/app_userdata'
    for name in ('TerraForest','CopperGlen'):
        root=parent/name
        if not root.exists():continue
        paths=list(root.glob('*.cfg'))+list(root.glob('*.json'))
        worlds=root/'worlds'
        if worlds.exists():paths.extend(worlds.rglob('*'))
        for path in paths:
            if path.is_symlink() or getattr(path.lstat(),'st_file_attributes',0)&0x400:raise ValueError('Linked personal save retained; inspect before running')
            if path.is_file():result[name+'/'+path.relative_to(root).as_posix()]=sha(path)
    return dict(sorted(result.items()))
def candidate():
    files=inputs(['coop_fixture_world','coop_join_client'])
    for name in ('tools/coop_two_computer.py','tests/coop_two_computer_world.gd','tests/coop_two_computer_world.gd.uid'):
        files[name]=sha(ROOT/name)
    return hashlib.sha256(encoded(files)).hexdigest(),files
def retained():
    closed=[]
    for path in BASE.glob('*/*/run.json'):
        row=json.loads(path.read_text())
        if row.get('status')!='Completed' or (path.parent/'evidence.archive.json').exists() or any((path.parent/n).exists() for n in ('.retain','RETAIN_READY')):continue
        closed.append(path)
    for path in sorted(closed,key=lambda p:p.stat().st_mtime_ns)[:-1]:
        # A new run plus one existing ready generation obeys the two-ready cap.
        with owned_lease(ROOT/'reports/retained_artifacts/writer',ROOT):
            store=Store(ROOT/'reports/retained_artifacts/chunks');row=json.loads(path.read_text())
            scratch=(ROOT/row['scratch_root']).resolve();boundary=(ROOT/'.build/coop_two_computer').resolve()
            if not scratch.is_relative_to(boundary) or len(scratch.relative_to(boundary).parts)!=2:raise ValueError('Invalid owned scratch boundary')
            if any((scratch/n).exists() for n in ('.retain','RETAIN_READY')):continue
            manifest=ROOT/'reports/retained_artifacts/manifests/coop_two_computer'/path.parent.parent.name/path.parent.name/'scratch.archive.json'
            if scratch.exists() and any(scratch.iterdir()):
                record=archive(scratch,[p.name for p in scratch.iterdir()],manifest,store,{'scope':__doc__});retire(record,store,scratch)
                atomic(path.parent/'scratch.archive.link.json',{'path':manifest.relative_to(ROOT).as_posix(),'sha256':sha(manifest)})
            record=archive(path.parent,[p.name for p in path.parent.iterdir()],path.parent/'evidence.archive.json',store,{'scope':__doc__});retire(record,store,path.parent,keep=('run.json',))
def facts(folder,roles):
    result={}
    for role in roles:
        path=folder/(role+'.facts.json')
        if path.is_file() and path.stat().st_size<=48*1024:result[role]=json.loads(path.read_text())
    return result
def case_facts(value):
    result={k:v for k,v in value.items() if k not in ('frame_histogram_500usec','events','saves')}
    result['events']=value.get('events',[])[-8:];result['saves']=value.get('saves',[])[-4:]
    if len(encoded(result))>8*1024:raise ValueError('Case observation exceeds its8KiB bound')
    return result
def proof_file(folder,name):
    path=(folder/name).resolve()
    if not path.is_relative_to(folder.resolve()) or path.is_symlink():raise ValueError('Evidence path leaves its receipt folder')
    return path
def run(args):
    if args.role=='client' and args.local_client:raise ValueError('Only a dedicated authority can add its local normal client')
    if not 1024<=args.port<=65535 or not 1<=args.max_seconds<=7200 or not 0<=args.smoke_seconds<=30:raise ValueError('Invalid port or bounded run duration')
    if args.headless and not args.lab:raise ValueError('Physical rendered acceptance cannot use --headless')
    if not args.lab and not args.confirm_physical:raise ValueError('Confirm the actual physical device, or use --lab for nonacceptance checks')
    if args.smoke_seconds and not args.lab:raise ValueError('Automatic smoke termination is lab-only')
    address=ipaddress.ip_address(args.bind)
    if args.role=='dedicated' and address.is_loopback and not args.lab:raise ValueError('Physical dedicated authority needs its reachable LAN bind address')
    with RuntimeSlot(ROOT,exclusive=True,timeout=900):
        if runtime_processes():raise ValueError('Another Godot/native job is active; use the cooperative queue')
        retained();allocation=admit(ROOT,report_bytes=REPORT_LIMIT,scratch_bytes=SCRATCH_LIMIT,world_bytes=0)
        before=personal_saves();work=user_files();identity,source=candidate()
        stamp=time.strftime('%Y%m%dT%H%M%SZ',time.gmtime());folder=BASE/args.run_id/stamp;scratch=ROOT/'.build/coop_two_computer'/args.run_id/stamp
        folder.mkdir(parents=True);scratch.mkdir(parents=True)
        put_compressed(folder/'personal_before.json.z',encoded(before));put_compressed(folder/'sources.json.z',encoded(source))
        atomic(folder/'cases.json',{case:{'status':'not_run','notes':''} for case in CASES});atomic(folder/'capture_budget.json',{'count':0,'bytes':0})
        row=dict(status='Running',schema=1,run_id=args.run_id,device_tag=args.device_tag,physical_attested=bool(args.confirm_physical and not args.lab),lab=args.lab,candidate=identity,head=subprocess.check_output(['git','rev-parse','HEAD'],cwd=ROOT,text=True).strip(),engine_sha256=sha(ENGINE),admission=allocation,scratch_root=scratch.relative_to(ROOT).as_posix(),protection_entries=len(before),roles=[],scope=__doc__,physical_cases_passed=False)
        atomic(folder/'run.json',row)
        members=[];control=None;window=None;failure=None;start=time.monotonic();last_sample=0;finish_requested=False;epochs={};authority_role=args.role;control_peer=None
        def launch(role,source_world=None):
            nonlocal authority_role
            if any(m['base_role']==role and m['process'].poll() is None for m in members):return
            if role in ('host','dedicated') and any(m['base_role'] in ('host','dedicated') and m['process'].poll() is None for m in members):return
            if role=='local_client' and authority_role!='dedicated':return
            epoch=epochs.get(role,0);epochs[role]=epoch+1;label=role+'_epoch_'+str(epoch)
            owned=scratch/(('authority' if role in ('host','dedicated') else role)+'_userdata');owned.mkdir(exist_ok=True)
            uri=lambda path:'res://'+path.relative_to(ROOT).as_posix()
            stop_path=scratch/(label+'.stop')
            config=dict(role='client' if role=='local_client' else role,facts=uri(folder/(label+'.facts.json')),capture_prefix=uri(folder/(label+'.capture_')),capture_budget=uri(folder/'capture_budget.json'),stop=uri(stop_path),smoke_seconds=args.smoke_seconds)
            if source_world:config.update({k:v for k,v in source_world.items() if k!='source'})
            environment=os.environ.copy();environment['APPDATA']=str(owned)
            environment.pop('TF_PHYSICAL_SOURCE',None)
            if source_world:environment['TF_PHYSICAL_SOURCE']=source_world['source']
            if role=='dedicated':
                config.update(bind=args.bind,port=args.port,control_port=control.getsockname()[1]);environment['TF_PHYSICAL_CONTROL']=control_nonce
            path=scratch/(label+'.json');atomic(path,config)
            display=['--headless'] if role=='dedicated' or args.headless else ['--resolution','1280x720','--max-fps','60']
            stream=(folder/(label+'.log')).open('w',encoding='utf-8')
            process=godot_process.start([str(ENGINE),*display,'--path',str(ROOT),'--log-file',str(folder/(label+'.engine.log')),'--script','res://tests/coop_two_computer_world.gd','--','--physical-config='+path.as_posix()],isolated_render=None if args.lab else False,cwd=ROOT,env=environment,stdout=stream,stderr=subprocess.STDOUT,creationflags=getattr(subprocess,'CREATE_NO_WINDOW',0))
            if role in ('host','dedicated'):authority_role=role
            members.append(dict(role=label,base_role=role,process=process,stream=stream,monitor=ResourceMonitor(process.pid),config=config,stop_path=stop_path));row['roles'].append(label);atomic(folder/'run.json',row)
        try:
            row['render_bake']=prepare_render_catalog(ENGINE,folder/'render_bake',scratch/'render_bake_userdata');atomic(folder/'run.json',row)
            source_world=None
            if args.role!='client':
                with fixture_selection(Path(args.fixture)) as selected:
                    slot=selected[0]['slot'];original=Path(os.environ['APPDATA'])/'Godot/app_userdata/TerraForest/worlds'/(slot+'.trw')
                    source_world=dict(slot=slot,source=original.as_posix(),identity=sha(original))
            if args.role!='client':
                control=socket.socket(socket.AF_INET,socket.SOCK_DGRAM);control.bind(('127.0.0.1',0));control.setblocking(False);control_nonce=secrets.token_hex(16)
            if not args.lab:
                import tkinter as tk
                window=tk.Tk();window.title('M07 physical check controller')
                if args.role!='client':
                    tk.Label(window,text='One-use invitations stay in this local control window.').pack()
                    labels=[]
                    for title in ('Local client invitation','Computer B invitation'):
                        tk.Label(window,text=title).pack();entry=tk.Entry(window,width=68);entry.pack();labels.append(entry)
                    if args.local_client:tk.Button(window,text='Open normal local client browser',command=lambda:launch('local_client')).pack()
                    tk.Label(window,text='Retained principal (0 creates a player)').pack();principal=tk.Entry(window);principal.insert(0,'0');principal.pack()
                    def grant():
                        if control_peer is not None and principal.get().isdigit():control.sendto(encoded({'nonce':control_nonce,'operation':'grant','principal':int(principal.get())}),control_peer)
                    tk.Button(window,text='Create dedicated invitation for retained/new principal',command=grant).pack()
                def stop():
                    for member in members:
                        if member['process'].poll() is None:member['stop_path'].touch()
                def finish():
                    nonlocal finish_requested
                    finish_requested=True;stop()
                tk.Label(window,text='F9 captures active gameplay. Record actual PC outcomes from another terminal.').pack()
                tk.Button(window,text='Save and stop current processes',command=stop).pack()
                tk.Button(window,text='Reopen same owned save/cache',command=lambda:launch(authority_role,source_world)).pack()
                if args.role!='client':
                    tk.Button(window,text='Open dedicated authority from same owned world (stop current authority first)',command=lambda:launch('dedicated',source_world)).pack()
                    tk.Button(window,text='Open normal host world again (stop current authority first)',command=lambda:launch('host',source_world)).pack()
                tk.Button(window,text='Finish this device run',command=finish).pack();window.protocol('WM_DELETE_WINDOW',finish)
            launch(args.role,source_world)
            print(json.dumps({'status':'Running','receipt':str(folder/'run.json'),'role':args.role,'physical_acceptance':False,'instructions':'Use normal Host/Join controls. F9 captures active gameplay only. Record PC outcomes with the case command after observing both computers.'}),flush=True)
            while (window is not None and not finish_requested) or any(m['process'].poll() is None for m in members):
                now=time.monotonic()
                if now-last_sample>=max(5,args.max_seconds/360):
                    last_sample=now
                    for member in members:member['monitor'].sample()
                if window is not None:window.update_idletasks();window.update()
                if control is not None:
                    try:
                        packet,peer=control.recvfrom(4096);message=json.loads(packet)
                        if peer[0]=='127.0.0.1' and message.get('nonce')==control_nonce and len(message.get('invites',[]))==2:
                            control_peer=peer
                            if window is not None:
                                for entry,token in zip(labels,message['invites']):entry.delete(0,'end');entry.insert(0,token)
                            message.clear();packet=b''
                        elif peer[0]=='127.0.0.1' and message.get('nonce')==control_nonce and 'invitation' in message:
                            if window is not None:labels[-1].delete(0,'end');labels[-1].insert(0,message['invitation'])
                            message.clear();packet=b''
                    except BlockingIOError:pass
                if now-start>args.max_seconds:failure='Declared manual-run watchdog';break
                if output_bytes(folder)>REPORT_LIMIT or output_bytes(scratch)>SCRATCH_LIMIT:failure='Declared device output limit';break
                if sum(p.stat().st_size for p in folder.glob('*.log'))>112*1024:failure='Declared device log limit';break
                for member in members:
                    text=(folder/(member['role']+'.log')).read_text(errors='replace')
                    if 'SCRIPT ERROR:' in text or re.search(r'(?m)^\s*ERROR:',text):failure='Owned engine reported an error'
                    if member['monitor'].report().get('exceeded'):failure='Repository process resource limit'
                if failure:break
                time.sleep(.1)
        except Exception as error:failure=str(error)
        finally:
            if window is not None:
                try:window.destroy()
                except Exception:pass
            if control is not None:control.close()
            checks=[]
            for member in members:
                process=member['process']
                if process.poll() is None:
                    member['stop_path'].touch()
                    try:process.wait(timeout=30)
                    except subprocess.TimeoutExpired:process.kill();process.wait();failure=failure or 'Owned shutdown did not finish'
                if hasattr(process, 'close'):process.close()
                member['stream'].close();resources=member['monitor'].report();member['monitor'].close()
                intervals=resources.pop('sample_intervals',[])
                if intervals:resources['interval_evidence']=put_compressed(folder/(member['role']+'.samples.json.z'),encoded(intervals))
                text=(folder/(member['role']+'.log')).read_text(errors='replace');diagnostics=sorted(set(re.findall(r'(?m)^\s*(?:SCRIPT ERROR:|ERROR:|FAIL\b|WARNING: .*leaked)[^\r\n]*',text)))
                checks.append(dict(role=member['role'],exit=process.returncode,diagnostics=diagnostics,resources=resources,protected_unchanged=personal_saves()==before,source_unchanged=candidate()[0]==identity))
            try:row['render_bake_unchanged']='render_bake' in row and render_catalog_signature()==row['render_bake']['catalog']
            except Exception as error:row['render_bake_unchanged']=False;failure=failure or str(error)
            row.update(status='Completed',error=failure,checks=checks,facts=facts(folder,row['roles']),protected_unchanged=personal_saves()==before,working_unchanged=user_files()==work,source_unchanged=candidate()[0]==identity)
            row['functional_run_passed']=bool(checks) and not failure and all(c['exit']==0 and not any('ERROR:' in d or d.lstrip().startswith('FAIL') for d in c['diagnostics']) for c in checks) and all(row[k] for k in ('protected_unchanged','working_unchanged','source_unchanged','render_bake_unchanged'))
            row['strict_passed']=row['functional_run_passed'] and all(not c['diagnostics'] for c in checks)
            put_compressed(folder/'scratch.json.z',encoded(scratch_identity(scratch)));atomic(folder/'run.json',row)
            if output_bytes(folder)>REPORT_LIMIT or output_bytes(scratch)>SCRATCH_LIMIT:raise ValueError('Device final output exceeds admission; evidence retained')
        print(json.dumps({'receipt':str(folder/'run.json'),'functional_run_passed':row['functional_run_passed'],'strict_passed':row['strict_passed'],'physical_acceptance':False,'error':failure}),flush=True)
        return 0 if row['functional_run_passed'] else 1

def record_case(args):
    folder=args.receipt.resolve().parent
    if not folder.is_relative_to(BASE.resolve()):raise ValueError('Use this checkout’s receipt-owned physical-test folder')
    if not args.notes.strip() or len(args.notes.encode())>2048:raise ValueError('Record a concise actual observation, not an empty outcome')
    args.notes=re.sub(r'(?i)\b[0-9a-f]{64}\b','[redacted64hex; use structured facts for public hashes]',args.notes)
    with owned_lease(folder/'operator_cases',ROOT):
        cases=json.loads((folder/'cases.json').read_text());run=json.loads(args.receipt.read_text())
        current={role:case_facts(value) for role,value in facts(folder,run['roles']).items()}
        if args.outcome=='passed' and (run.get('lab') or not run.get('physical_attested') or not current):raise ValueError('A lab/tag alone cannot pass a physical case')
        previous=cases.get(args.case,{});attempt=int(previous.get('attempt',0))+1;saved=folder/(args.case+'.'+str(attempt)+'.facts.json')
        history=previous.get('history',[])+([{k:v for k,v in previous.items() if k!='history'}] if previous.get('status')!='not_run' else [])
        observation={'roles':current};cases[args.case]={'status':args.outcome,'notes':args.notes,'facts':saved.name,'facts_sha256':hashlib.sha256(encoded(observation)).hexdigest(),'operator_attested':True,'attempt':attempt,'history':history}
        if output_bytes(folder)+len(encoded(observation))+max(0,len(encoded(cases))-(folder/'cases.json').stat().st_size)>REPORT_LIMIT:raise ValueError('Case evidence would exceed device report admission')
        admit(ROOT,report_bytes=len(encoded(observation)),scratch_bytes=0,world_bytes=0)
        atomic(saved,observation)
        atomic(folder/'cases.json',cases)
    print(json.dumps({'case':args.case,'status':args.outcome,'paired_acceptance':False}))
def collect(args):
    rows=[];cases={case:[] for case in CASES};images=[];observations={}
    for path in args.receipts:
        if path.stat().st_size>256*1024:raise ValueError('Receipt metadata bound exceeded')
        row=json.loads(path.read_text())
        if row.get('status')!='Completed':raise ValueError('Collect only completed device runs')
        rows.append(row)
        source=json.loads((path.parent/'cases.json').read_text())
        for case in CASES:
            value=source.get(case,{})
            if value.get('status')=='not_run':continue
            copied=dict(value)
            target=proof_file(path.parent,value['facts'])
            if sha(target)!=value['facts_sha256']:raise ValueError('Case facts changed')
            copied['observation']=json.loads(target.read_text());copied['receipt_sha256']=sha(path);cases[case].append(copied)
        for role,value in row.get('facts',{}).items():observations[path.parent.name+'/'+role]=case_facts(value)
        for image in path.parent.glob('*.capture_*.jpg'):images.append({'file':image.name,'sha256':sha(image),'receipt_sha256':sha(path)})
    if len({(r['run_id'],r['device_tag'],r['candidate']) for r in rows})!=1:raise ValueError('One run ID, device and exact candidate per bundle')
    bundle=dict(schema=1,run_id=rows[0]['run_id'],device_tag=rows[0]['device_tag'],candidate=rows[0]['candidate'],status='Completed',lab=any(r['lab'] for r in rows),physical_attested=all(r['physical_attested'] for r in rows),functional_run_passed=all(r['functional_run_passed'] for r in rows),facts=observations,cases=cases,images=images,receipts=[sha(p) for p in args.receipts],scope='Collection of operator/device evidence only; not independent physical, visual, latency or M07 approval.')
    if args.output is None:raise ValueError('Choose an explicit --output inside reports/coop_two_computer')
    output=args.output.resolve()
    if not output.is_relative_to(BASE.resolve()):raise ValueError('Bundle output must remain receipt-owned under reports/coop_two_computer')
    admit(ROOT,report_bytes=256*1024,scratch_bytes=0,world_bytes=0);output.parent.mkdir(parents=True,exist_ok=True);atomic(output,bundle)
    print(json.dumps({'bundle':str(output),'collection_only':True,'physical_acceptance':False}))
def evaluate_pair(rows):
    reasons=[]
    if rows[0]['run_id']!=rows[1]['run_id'] or rows[0]['candidate']!=rows[1]['candidate']:reasons.append('Run/candidate identities differ')
    if rows[0]['device_tag']==rows[1]['device_tag']:reasons.append('Distinct anonymous physical-device attestations required')
    for row in rows:
        if row.get('status')!='Completed' or row.get('lab') or not row.get('physical_attested') or not row.get('functional_run_passed'):reasons.append('Completed preserved physical run required')
        cases=row.get('cases',{})
        for case in CASES:
            history=cases.get(case,[]);value=history[-1] if history else {}
            if value.get('status')!='passed' or not value.get('operator_attested') or not value.get('notes'):reasons.append(case+' lacks this device’s actual operator outcome')
        routes=[r['address'] for v in row.get('facts',{}).values() for r in v.get('seen_routes',[])]
        if not any(not ipaddress.ip_address(address).is_loopback for address in routes):reasons.append('Actual nonloopback peer route required')
        if not row.get('images'):reasons.append('Actual rendered-device images required for review')
    worlds=[{world for v in row.get('facts',{}).values() for world in v.get('seen_worlds',[]) if world} for row in rows]
    if not worlds[0].intersection(worlds[1]):reasons.append('No matching actual world identity')
    return reasons
def verify_pair(args):
    rows=[]
    for path in args.receipts:
        if path.stat().st_size>256*1024:raise ValueError('Bundle metadata bound exceeded')
        rows.append(json.loads(path.read_text()))
    reasons=evaluate_pair(rows)
    print(json.dumps({'collection_complete':not reasons,'physical_acceptance':False,'milestone_passed':False,'reasons':reasons,'scope':'Operator/device evidence collection only; actual physical/visual review and source/cost/fault/final gates remain independent.'}))
    return 0 if not reasons else 1
def main():
    parser=argparse.ArgumentParser(description=__doc__);commands=parser.add_subparsers(dest='command',required=True)
    launch=commands.add_parser('run');launch.add_argument('--role',choices=['host','client','dedicated'],required=True);launch.add_argument('--run-id',type=identifier,required=True);launch.add_argument('--device-tag',type=identifier,required=True)
    launch.add_argument('--confirm-physical',action='store_true');launch.add_argument('--lab',action='store_true');launch.add_argument('--headless',action='store_true');launch.add_argument('--local-client',action='store_true');launch.add_argument('--bind',default='127.0.0.1');launch.add_argument('--port',type=int,default=29871);launch.add_argument('--fixture',default=str(FIXTURE));launch.add_argument('--smoke-seconds',type=int,default=0);launch.add_argument('--max-seconds',type=int,default=1800)
    case=commands.add_parser('case');case.add_argument('--receipt',type=Path,required=True);case.add_argument('--case',choices=CASES,required=True);case.add_argument('--outcome',choices=['passed','failed','inconclusive','blocked'],required=True);case.add_argument('--notes',required=True)
    pair=commands.add_parser('verify-pair');pair.add_argument('receipts',nargs=2,type=Path)
    bundle=commands.add_parser('collect');bundle.add_argument('receipts',nargs='+',type=Path);bundle.add_argument('--output',type=Path,required=True)
    args=parser.parse_args()
    if args.command=='run':return run(args)
    if args.command=='case':record_case(args);return 0
    if args.command=='collect':collect(args);return 0
    return verify_pair(args)
if __name__=='__main__':raise SystemExit(main())
