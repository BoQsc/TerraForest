# SPDX-License-Identifier: 0BSD
"""VORAN F267 guide review. No world, player, imported art or input automation."""
import argparse
import datetime
import hashlib
import json
from pathlib import Path
import subprocess
import sys
from check import (ROOT, RuntimeSlot, checks, godot_process, scan_session,
                   static_sources, storage, wait_with_cost)

FAMILY=ROOT/'reports/voran_guides'
LIMIT=6*1024**2
BUDGET={'front':1460,'angles':1490}
REF='d255f8c1030bcd97de3afe097e2a3802a7ca5ce18da7693ace70b9f23c7759ea'


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def sources(ref):
    s=static_sources(True,True,True)
    if s['voran.glb']!='c9961008b9d254f1da5b524410b3b57d0d19148e0d76e3ecb6085dd47b4be866':raise ValueError('VORAN changed')
    if s['survivor.glb']!='aa1b99408b9987e8efe1ff7dc8c86a004b2f7bb024ad51be5ec76d4cbba87b2f':raise ValueError('Survivor source changed')
    if ref:
        s['reference']=sha(ref)
        if s['reference']!=REF:raise ValueError('Use the original 1672 by 941 pistol reference.')
    return s


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('mode',choices=BUDGET)
    parser.add_argument('--isolated-render',action='store_true',required=True)
    parser.add_argument('--reference',type=Path)
    opts=parser.parse_args()
    ref=opts.reference.resolve(strict=True) if opts.reference else None
    if (opts.mode=='front')!=bool(ref):parser.error('Only front requires --reference.')
    plan=BUDGET[opts.mode]*1024
    config,_=checks.parse_args([])
    engine=Path(config.godot).resolve(strict=True)
    before=sources(ref)
    print('VORAN F267 protected render queued',flush=True)
    with RuntimeSlot(ROOT,exclusive=False) as slot:
        used=storage._subtree(FAMILY,reject_links=True)[0] if FAMILY.exists() else 0
        if used+plan>LIMIT:raise OSError('VORAN guide allowance exhausted. Retain earlier evidence.')
        with scan_session() as session:
            size=storage.usage(ROOT,session=session)
            limits=dict(storage.LIMITS,reports=size['reports']-used+LIMIT,scratch=size['scratch'],compiler_cache=size['compiler_cache'])
            admission=storage.admit(ROOT,report_bytes=plan,scratch_bytes=0,world_bytes=0,limits=limits)
        storage.require_free_space(ROOT,plan)
        stamp=datetime.datetime.now(datetime.timezone.utc).strftime('%Y%m%dT%H%M%S%fZ')
        folder=FAMILY/stamp
        folder.mkdir(parents=True)
        (folder/'.retain').write_text('VORAN 3D guides. Retain private review until accepted. Archive by receipt after exit.')
        cmd=[str(engine),'--path',str(ROOT),'--log-file',str(folder/'engine.log'),
             '--audio-driver','Dummy','--max-fps','90','--windowed','--resolution',
             '1920x1080' if opts.mode=='front' else '1520x855','--script',
             'res://authoring/ranged_weapons/voran_view.gd','--','--temporary','--check-evidence-dir='+str(folder),'--rigid',
             '--alternate','--opposition','--refined','--registered-static','--contact-static','--shaft-preview']
        cmd.append('--review='+opts.mode)
        if ref:cmd.append('--reference='+str(ref))
        result=dict(private_desktop=False,passed=False)
        receipt=dict(mode=opts.mode,profile='F267',model='voran',source_hashes=before,command=cmd,
                     planned_bytes=plan,used=used,family_limit_bytes=LIMIT,
                     engine_sha256=sha(engine),storage=admission,result=result)
        mark=folder/'run.json'
        mark.write_text(json.dumps(receipt,indent=2))
        print(stamp,flush=True)
        try:
            log=folder/'console.log'
            with log.open('w',encoding='utf-8') as stream:
                def launch():
                    if sources(ref)!=before:raise ValueError('Inputs changed while queued.')
                    return godot_process.start(cmd,cwd=ROOT,stdout=stream,stderr=subprocess.STDOUT,isolated_render=True)
                proc=slot.launch(launch)
                try:
                    result['private_desktop']=getattr(proc,'private_desktop',False) is True
                    if not result['private_desktop']:raise RuntimeError('No private desktop')
                    wait_with_cost(proc,log,result)
                finally:
                    if proc.poll() is None:
                        proc.kill()
                        proc.wait()
                    proc.close()
            lines=log.read_text(encoding='utf-8',errors='replace')
            print(*[s[:250] for s in lines.splitlines() if s.startswith(('VORAN ','SCRIPT ERROR','ERROR:','WARNING:','FIT left / right','FIT rigid '))][:13],sep='\n')
            names=['voran-guides','voran-match'] if opts.mode=='front' else ['voran-left','voran-right']
            pictures=[folder/(p+'.jpg') for p in names]
            result['images']={p.name:sha(p) for p in pictures if p.is_file()}
            result['passed']=(result['exit_code']==0 and 'ERROR:' not in lines and
                              'VORAN GUIDES PASS' in lines and 'VORAN mounted=67 ' in lines and
                              'FIT left / right crossings=0' in lines and lines.count('FIT rigid ')==2 and
                              sources(ref)==before and len(result['images'])==len(names))
        finally:
            result['members']={p.name:p.stat().st_size for p in folder.iterdir() if p!=mark}
            if sum(result['members'].values())+16384>plan:result['passed']=False
            mark.write_text(json.dumps(receipt,indent=2))
            print('isolated',result['private_desktop'],'success',result['passed'],'bytes',sum(result['members'].values()))
        return 0 if result['passed'] else 1


if __name__ == '__main__':
    sys.exit(main())
