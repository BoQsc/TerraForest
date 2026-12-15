# SPDX-License-Identifier: 0BSD
"""Complete the existing admitted 512 KiB review under one engine reservation.

Reuses existing authoring evidence. Two <=32 KiB mesh crops, one <=128 KiB
world capture, bounded logs and receipt; zero worlds/builds/exports/imports.
Receipt-owned evidence remains pinned for review, then cold retained. A short
inspection handoff waits for a local marker; it is not user visual acceptance.
"""
from pathlib import Path
import hashlib,json,subprocess,sys,time
ROOT=Path(__file__).resolve().parents[2]
OUT=ROOT/'reports/px9_grip_review/support_contact03'
sys.path.insert(0,str(ROOT/'tools'))
import godot_process
from runtime_slot import RuntimeSlot
from run import parse_args
engine=parse_args([])[0].godot
record=json.loads((OUT/'run.json').read_text())
def sha(path):return hashlib.sha256(path.read_bytes()).hexdigest()
def receipt():
    record['owned_files']={p.name:sha(p) for p in OUT.iterdir() if p.is_file() and p.name!='run.json'}
    record['bytes']=sum(p.stat().st_size for p in OUT.iterdir() if p.is_file())
    assert record['bytes']+8192<=512*1024
    (OUT/'run.json').write_text(json.dumps(record,indent=2))
def run(slot,name,args,timeout):
    with (OUT/(name+'.log')).open('w') as log:
        p=slot.launch(godot_process.start,[engine,'--path',str(ROOT),'--log-file',str(OUT/(name+'_engine.log')),*args],stdout=log,stderr=subprocess.STDOUT)
        try:code=p.wait(timeout=timeout)
        except subprocess.TimeoutExpired:p.terminate();p.wait(timeout=10);code='timeout'
        finally:
            if hasattr(p,'close'):p.close()
    record[name+'_exit']=code;receipt()
    if code!=0:raise RuntimeError(name+' failed: '+str(code))
with RuntimeSlot(ROOT,exclusive=True,timeout=900) as slot:
    run(slot,'render',['--rendering-method','gl_compatibility','--resolution','1280x720','--position','80,80','--script','res://issues/px9-handgun/review_grip_contact.gd'],45)
    assert all((OUT/(name+'_game_mesh.jpg')).exists() for name in ('current','08'))
    print('CONTACT_RENDER_READY',str(OUT),flush=True)
    deadline=time.monotonic()+120
    while not (OUT/'preview_installed.flag').exists():
        if time.monotonic()>deadline:raise RuntimeError('Inspection handoff expired; preview not installed')
        time.sleep(.2)
    runtime=ROOT/'addons/characters/runtime/assets/px9_grip_preview.json'
    assert sha(runtime)==sha(OUT/'poses08.json')
    record['runtime_pose_sha256']=sha(runtime)
    run(slot,'checks',['--headless','--script','res://tests/px9_handgun.gd'],90)
    check_log=(OUT/'checks.log').read_text()
    assert 'PX9_HANDGUN checks=107 failures=0' in check_log and 'SCRIPT ERROR' not in check_log and '\nFAIL ' not in check_log
    run(slot,'world',['--rendering-method','forward_plus','--resolution','1280x720','--position','80,80','--max-fps','60','--script','res://issues/px9-handgun/game_grip_preview.gd','--','--grip-output='+str(OUT),'--grip-poses='+str(OUT/'poses08.json'),'--grip-candidate-only','--grip-runtime-toggle'],180)
    assert (OUT/'candidate.jpg').exists()
    record['complete']=True;record['scope']='Static preview only; no animation propagation or commit. Actual runtime toggle on original mesh; normal temporary game world, 75 degree camera, hotbar hidden.'
    receipt();print('CONTACT_REVIEW_COMPLETE',str(OUT),flush=True)
