# SPDX-License-Identifier: 0BSD
"""VORAN F267 guides, static hand fit and isolated authoring review."""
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
FIT_BUDGET={'base':96,'cost':96,'preview':575,'compare':1820,'views':1600,'bake':3280,'reopen':540}
FIT_BUDGET.update({'profile':1330,'side-trial':400})
FIT_PICTURES={'base':[],'cost':[],'preview':['fit-compare'],
              'profile':['right-profile','right-quarter','right-compare'],'side-trial':['right-compare'],
              'compare':['fit-compare','fit-detail','fit-eye','fit-overlay'],
              'views':['voran-left','voran-right'],'bake':['fit-reopened'],'reopen':['fit-reopened']}
REF='d255f8c1030bcd97de3afe097e2a3802a7ca5ce18da7693ace70b9f23c7759ea'
WEB_FAMILY=ROOT/'reports/voran_web'
WEB_CONTROL='a00aa15c649a2e0075fb04627d4945d78475ffbfbd3a51f2058aeb2db815c3cf'
KNUCKLE_FAMILY=ROOT/'reports/voran_knuckle'
KNUCKLE_CONTROL='f83d38bb67c654f83518510d727a0e13a3bc2806a3fcdb8408a654cc129769b5'
SIDE_FAMILY=ROOT/'reports/voran_side_fit'
SIDE_CONTROL='7735d502af2f42eddbf82b1a3dd1699f218be4b8c1545da07f0345ea41b5f803'
SIDE_PHOTO=ROOT/'reports/voran_right_side/20261230T173655202251Z/voran-right-profile.jpg'
SIDE_PHOTO_SHA='9e6b3dae44457d881afb388e0e16a9955de27c0bec2f282f27c40a7bf33f92c6'
INDEX_FAMILY=ROOT/'reports/voran_index'
INDEX_CONTROL='850f6565d5ee210ca6f0f442a36a19f45295a5188d1aedeefd7c5bd2fbcee338'
INDEX_PHOTO=ROOT/'reports/voran_side_fit/20261230T175909478844Z/right-profile.jpg'
INDEX_PHOTO_SHA='41f37d010bf04c0a98f7894f38a034d40474fe4dcbd5428b0e66fbb2d81b2064'
SHAPE_FAMILY=ROOT/'reports/voran_index_shape'
SHAPE_CONTROL='3dbfd3d6e4da6d5207b34d37370f0934755f20db16ef650cfc128d64fcdbfc3b'
SHAPE_PHOTO=ROOT/'reports/voran_index/20261230T184636493542Z/right-profile.jpg'
SHAPE_PHOTO_SHA='b7ef63d79a678670429c7c040b3c9a400ed66e149341b59bcaa44a21bacaaa6a'
BACK_FAMILY=ROOT/'reports/voran_dorsum'
BACK_CONTROL='a9b7828745b548272f3f5f04c2468372c06f9faac0d48cec7a0ba219a9c9f4c0'
BACK_PHOTO=ROOT/'reports/voran_index_shape/20261230T191626587631Z/right-profile.jpg'
BACK_PHOTO_SHA='e95765dc0308488f4f8e50b7d62c859435abb5c6b966cfb65e6c264d82f1ad54'
LEVEL_FAMILY=ROOT/'reports/voran_level'
LEVEL_CONTROL='feed85fc91f12c95428a27f6a42e6dd1159a6fe300bc6907eb07062c84f27b09'
LEVEL_PHOTO=ROOT/'reports/voran_dorsum/20261230T193327790747Z/right-profile.jpg'
LEVEL_PHOTO_SHA='6ccde3f4a42391dfdfcc6fa1147638dc41403a07d3e3bbde2c71601b6330f3f5'
SKIN_FAMILY=ROOT/'reports/voran_thumb_skin'
SKIN_CONTROL='422aecd006412c7ce48ee061dcbf8cc23a37ae02721c7e0425cc04ddcbac6fba'
SKIN_PHOTO=ROOT/'reports/voran_level/20261230T194201305742Z/right-profile.jpg'
SKIN_PHOTO_SHA='7aec7ad4841c62f42ed61700b7c404cfde28af9a4d578da0bf6dba7f8bf65e16'
REAR_FAMILY=ROOT/'reports/voran_rear_frame'
REAR_CONTROL='a884574e64b9379aa6d88d13bb1ce882af3da0a271fb96d952a4216d406d4233'
REAR_PHOTO=ROOT/'reports/voran_thumb_skin/20261230T195749734357Z/right-profile.jpg'
REAR_PHOTO_SHA='309be3ca268c41d9b2721eaa10eb6322404b58a8f7765d6a09e35b54940df06b'
RIGHT='voran_right_fit.obj'
CONTACT_FAMILY=ROOT/'reports/voran_web_contact'
CONTACT_CONTROL='b185677f5ae1cc2b8de9bbbe4782ebaedc6cbf94e65f13db35ddbcbe93de7324'
CONTACT_PHOTO=ROOT/'reports/voran_rear_frame/20261230T201927011874Z/right-profile.jpg'
CONTACT_PHOTO_SHA='f92bf8fb1e608c1770c6617f01335311edadf0f34f24fbece4ffabb3603a9314'
SKIN_DETAIL_FAMILY=ROOT/'reports/voran_skin_detail'
SKIN_DETAIL_PHOTO=ROOT/'reports/voran_web_contact/20261230T210318769320Z/right-profile.jpg'
SKIN_DETAIL_PHOTO_SHA='2ec915032e849d17f95f8c532999b0973bd11af039f36c7a1690c0019e5336fe'
SKIN_DETAIL_CONTROL='86c972b7e99e3e1c15c99412562939df5c9bf998f079e134a6002169a47c8e6a'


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
    parser.add_argument('mode',choices=[*BUDGET,*FIT_BUDGET,'detail'])
    study=parser.add_mutually_exclusive_group()
    study.add_argument('--web',action='store_true',help='Right web refinement review only.')
    study.add_argument('--knuckle',action='store_true',help='Outer knuckle with the prior web fit as control.')
    study.add_argument('--side-fit',action='store_true',help='Smooth the right profile while preserving the previous grip.')
    study.add_argument('--index',action='store_true',help='Straight resting index with the smooth right profile as control.')
    study.add_argument('--index-shape',action='store_true',help='Lower and taper the index against the original straight fit.')
    study.add_argument('--dorsum',action='store_true',help='Back of the hand and skin next to the slide.')
    study.add_argument('--level',action='store_true',help='Level the back of the hand with the index.')
    study.add_argument('--thumb-skin',action='store_true',help='Check the thumb skin against the level profile.')
    study.add_argument('--rear-frame',action='store_true',help='Check the new web guides against the retained thumb skin profile.')
    study.add_argument('--web-contact',action='store_true',help='Fit the web to the contact guide and hold the profile.')
    parser.add_argument('--isolated-render',action='store_true',required=True)
    study.add_argument('--skin-detail',action='store_true',help='Inspect the thumb joint and back of the hand with the grip fixed.')
    parser.add_argument('--reference',type=Path)
    parser.add_argument('--scene',type=Path,help='Recheck the authored scene or a previous bake in this family.')
    opts=parser.parse_args()
    ref=opts.reference.resolve(strict=True) if opts.reference else None
    fit=opts.mode in FIT_BUDGET or opts.mode=='detail'
    profile=opts.mode in ('profile','side-trial')
    photo,photo_sha=(INDEX_PHOTO,INDEX_PHOTO_SHA) if opts.index else (SIDE_PHOTO,SIDE_PHOTO_SHA)
    if opts.index_shape:photo,photo_sha=SHAPE_PHOTO,SHAPE_PHOTO_SHA
    if opts.dorsum:photo,photo_sha=BACK_PHOTO,BACK_PHOTO_SHA
    if opts.level:photo,photo_sha=LEVEL_PHOTO,LEVEL_PHOTO_SHA
    if opts.thumb_skin:photo,photo_sha=SKIN_PHOTO,SKIN_PHOTO_SHA
    if opts.rear_frame:photo,photo_sha=REAR_PHOTO,REAR_PHOTO_SHA
    if opts.web_contact:photo,photo_sha=CONTACT_PHOTO,CONTACT_PHOTO_SHA
    if opts.skin_detail:photo,photo_sha=SKIN_DETAIL_PHOTO,SKIN_DETAIL_PHOTO_SHA
    right_review=opts.skin_detail or opts.side_fit or opts.index or opts.index_shape or opts.dorsum or opts.level or opts.thumb_skin or opts.rear_frame or opts.web_contact
    if profile and not right_review:parser.error('Select a right profile study.')
    if profile and (not photo.is_file() or sha(photo)!=photo_sha):
        parser.error('Expected the verified right view of the previous fit.')
    locally_fitted=opts.web or opts.knuckle or right_review
    expected=INDEX_CONTROL if opts.index else SIDE_CONTROL if opts.side_fit else KNUCKLE_CONTROL if opts.knuckle else WEB_CONTROL
    if opts.index_shape:expected=SHAPE_CONTROL
    if opts.dorsum:expected=BACK_CONTROL
    if opts.level:expected=LEVEL_CONTROL
    if opts.thumb_skin:expected=SKIN_CONTROL
    if opts.rear_frame:expected=REAR_CONTROL
    if opts.web_contact:expected=CONTACT_CONTROL
    control_name='voran_skin.gdshader' if opts.skin_detail else RIGHT
    if opts.skin_detail:expected=SKIN_DETAIL_CONTROL
    if locally_fitted and (not fit or opts.mode=='base'):parser.error('Choose a fitted hand check.')
    if opts.mode=='detail' and not (opts.web or opts.knuckle):parser.error('Use detail with --web or --knuckle.')
    if (opts.mode in ('front','preview','compare','detail'))!=bool(ref):
        parser.error('Only front, preview, compare and detail require --reference.')
    family=ROOT/'reports/voran_fit' if fit else FAMILY
    if opts.web:family=WEB_FAMILY
    if opts.knuckle:family=KNUCKLE_FAMILY
    if opts.side_fit:family=SIDE_FAMILY
    if opts.index:family=INDEX_FAMILY
    if opts.index_shape:family=SHAPE_FAMILY
    if opts.dorsum:family=BACK_FAMILY
    if opts.level:family=LEVEL_FAMILY
    if opts.thumb_skin:family=SKIN_FAMILY
    if opts.rear_frame:family=REAR_FAMILY
    if opts.web_contact:family=CONTACT_FAMILY
    if opts.skin_detail:family=SKIN_DETAIL_FAMILY
    if opts.scene and opts.mode!='reopen':parser.error('Only reopen accepts --scene.')
    saved=None
    if opts.mode=='reopen':
        authored=Path(__file__).with_name('VORAN_Fitted.scn').resolve()
        saved=(opts.scene or authored).resolve(strict=True)
        if saved!=authored:
            if saved.name!=authored.name or saved.parent.parent!=family:parser.error('Unknown scene source')
            prior=json.loads((saved.parent/'run.json').read_bytes())
            if prior['mode']!='bake' or prior['result']['scene_sha256']!=sha(saved):
                parser.error('Scene differs from the original bake receipt.')
        identity=sha(saved)
    limit=(8 if opts.index else 9 if right_review else 7 if locally_fitted else 12)*1024**2 if fit else LIMIT
    plan=420*1024 if opts.mode=='detail' else (FIT_BUDGET if fit else BUDGET)[opts.mode]*1024
    resolution='1920x1080'
    if opts.mode in ('angles','views'):resolution='1520x855'
    script='voran_fitting.gd' if fit else 'voran_view.gd'
    config,_=checks.parse_args([])
    engine=Path(config.godot).resolve(strict=True)
    before=sources(ref)
    if opts.skin_detail and before[RIGHT]!='181267701316264cf319d062a4dec2a641626ca50e2674a6fd25fcdcbe3baab6':
        raise ValueError('Expected the verified web contact mesh.')
    print('VORAN F267 protected render queued',flush=True)
    profiling=opts.mode in ('base','cost')
    with RuntimeSlot(ROOT,exclusive=profiling) as slot:
        control=None
        keep=False
        if locally_fitted:
            for path in sorted(family.glob('*/'+control_name)):
                prior=json.loads((path.parent/'run.json').read_bytes())
                if prior['mode']=='cost' and prior['result'].get('passed') and prior['result'].get('private_desktop') and prior['source_hashes'][control_name]==sha(path)==expected:
                    control=path
                    break
            keep=opts.mode=='cost' and before[control_name]==expected and not control
            if keep:plan+=(16 if opts.skin_detail else 512)*1024
            if opts.mode=='detail' and not control:raise ValueError('Missing original timing receipt.')
        used=storage._subtree(family,reject_links=True)[0] if family.exists() else 0
        if used+plan>limit:raise OSError('VORAN review allowance exhausted. Retain earlier evidence.')
        with scan_session() as session:
            size=storage.usage(ROOT,session=session)
            limits=dict(storage.LIMITS,reports=size['reports']-used+limit,scratch=size['scratch'],compiler_cache=size['compiler_cache'])
            admission=storage.admit(ROOT,report_bytes=plan,scratch_bytes=0,world_bytes=0,limits=limits)
        storage.require_free_space(ROOT,plan)
        stamp=datetime.datetime.now(datetime.timezone.utc).strftime('%Y%m%dT%H%M%S%fZ')
        folder=family/stamp
        folder.mkdir(parents=True)
        (folder/'.retain').write_text('VORAN hands. Retain private review until accepted. Archive by receipt after exit.')
        cmd=[str(engine),'--path',str(ROOT),'--log-file',str(folder/'engine.log'),
             '--audio-driver','Dummy','--max-fps','90','--windowed','--resolution',
             resolution,'--script',
             'res://authoring/ranged_weapons/'+script,'--','--temporary','--check-evidence-dir='+str(folder),'--rigid',
             '--alternate','--opposition','--refined','--registered-static','--contact-static','--shaft-preview']
        if fit:cmd.append('--fit='+opts.mode)
        if profile:cmd.append('--side-photo='+str(photo))
        if profile and opts.index:cmd.append('--index-profile')
        if profile and opts.index_shape:cmd.append('--shape-profile')
        if profile and opts.dorsum:cmd.append('--dorsum-profile')
        if profile and opts.level:cmd.append('--level-profile')
        if profile and opts.thumb_skin:cmd.append('--skin-profile')
        if profile and opts.rear_frame:cmd.append('--rear-profile')
        if profile and opts.web_contact:cmd.append('--contact-profile')
        if profile and opts.skin_detail:cmd.append('--skin-detail-profile')
        if opts.mode=='detail':cmd.append('--web-control='+str(control))
        if opts.knuckle and opts.mode=='detail':cmd.append('--knuckle')
        if saved:cmd.append('--scene='+str(saved))
        cmd.append('--review='+('angles' if opts.mode=='views' else 'front' if fit else opts.mode))
        if ref:cmd.append('--reference='+str(ref))
        result=dict(private_desktop=False,passed=False)
        if profile:result['comparison_sha256']=photo_sha
        receipt=dict(mode=opts.mode,profile='F267',model='voran',source_hashes=before,command=cmd,
                     planned_bytes=plan,used=used,family_limit_bytes=limit,
                     engine_sha256=sha(engine),storage=admission,result=result)
        mark=folder/'run.json'
        mark.write_text(json.dumps(receipt,indent=2))
        print(stamp,flush=True)
        try:
            if keep:
                data=Path(__file__).with_name(control_name).read_bytes()
                if len(data)>(16 if opts.skin_detail else 512)*1024 or hashlib.sha256(data).hexdigest()!=expected:
                    raise ValueError('Hand control changed.')
                (folder/control_name).write_bytes(data)
                result['control_sha256']=sha(folder/control_name)
                if opts.web_contact:
                    guide='voran_web_guide.obj'
                    source=Path(__file__).with_name(guide).read_bytes()
                    if len(data)+len(source)>512*1024 or hashlib.sha256(source).hexdigest()!=before[guide]:
                        raise ValueError('Contact guides changed or too large.')
                    (folder/guide).write_bytes(source)
            log=folder/'console.log'
            with log.open('w',encoding='utf-8') as stream:
                def launch():
                    if sources(ref)!=before:raise ValueError('Inputs changed while queued.')
                    if saved and sha(saved)!=identity:raise ValueError('Scene changed while queued.')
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
            print(*[s[:300] for s in lines.splitlines() if s.startswith(('VORAN ','SCRIPT ERROR','ERROR:','WARNING:','FIT left / right','FIT rigid ','FIT mounted ','FIT paired ','FIT cost '))][:23],sep='\n')
            names=['voran-guides','voran-match'] if opts.mode=='front' else ['voran-left','voran-right']
            if opts.mode=='detail':
                names=['voran-knuckle' if opts.knuckle else 'voran-web']
                result['control_sha256']=sha(control)
            elif fit:names=FIT_PICTURES[opts.mode]
            pictures=[folder/(p+'.jpg') for p in names]
            result['images']={p.name:sha(p) for p in pictures if p.is_file()}
            if opts.mode=='bake':
                scene=folder/'VORAN_Fitted.scn'
                if scene.is_file():result['scene_sha256']=sha(scene)
            if saved and sha(saved)==identity:result['scene_sha256']=identity
            result['passed']=(result['exit_code']==0 and 'ERROR:' not in lines and
                              'VORAN GUIDES PASS' in lines and 'VORAN mounted=67 ' in lines and
                              'FIT left / right crossings=0' in lines and lines.count('FIT rigid ')==2 and
                              (not fit or opts.mode=='base' or 'VORAN SURFACE PASS' in lines) and
                              (not profiling or 'FIT cost ' in lines) and
                              (not (opts.rear_frame or opts.web_contact or opts.skin_detail) or profiling or 'VORAN web verified 10 surface guides' in lines) and
                              (not (opts.index or opts.index_shape or opts.dorsum or opts.level or opts.thumb_skin or opts.rear_frame or opts.web_contact or opts.skin_detail) or profiling or 'VORAN fitted index guides verified' in lines) and
                              (not profile or (sha(photo)==photo_sha and 'VORAN RIGHT PASS' in lines)) and
                              (opts.mode!='detail' or (result['control_sha256']==expected and 'VORAN web control restored' in lines)) and
                              (opts.mode not in ('bake','reopen') or ('scene_sha256' in result and 'VORAN reopened ' in lines)) and
                              sources(ref)==before and len(result['images'])==len(names))
        finally:
            receipt['runtime_slot']=slot.stats
            result['members']={p.name:p.stat().st_size for p in folder.iterdir() if p!=mark}
            if sum(result['members'].values())+16384>plan:result['passed']=False
            mark.write_text(json.dumps(receipt,indent=2))
            print('isolated',result['private_desktop'],'success',result['passed'],'bytes',sum(result['members'].values()))
    # The exclusive slot captures its last process sample on exit.
    # Preserve the closed interval for performance comparisons.
    if profiling:
        mark.write_text(json.dumps(receipt,indent=2))
    return 0 if result['passed'] else 1


if __name__ == '__main__':
    sys.exit(main())
