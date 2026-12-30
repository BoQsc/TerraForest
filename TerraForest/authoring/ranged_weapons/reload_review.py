# SPDX-License-Identifier: 0BSD
"""Protected offline weapon reload review. No project import or saved world."""
import argparse
import datetime
import hashlib
import json
from pathlib import Path
import subprocess
import sys

from check import (HERE, ROOT, RuntimeSlot, checks, godot_process, scan_session,
                   storage, wait_with_cost)

FAMILY = ROOT / 'reports/weapon_reload'
LIMIT = 32 * 1024**2
PLANS = dict(play=128,angles=1536,trial=1536,film=5376,rest=128,profile=128)


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def sources(mode, model):
    names = ['reload_review.py','reload_review.gd','reload_action.gd','korven_bake.gd','check.py',
             'audio/load_rifle.wav','audio/load_pistol.wav','weapon_hands.json',
             'KORVEN_K20_Iron.scn' if model=='korven' else 'VORAN_Motion.scn']
    if mode=='play':
        names += ['reload_scene.gd',model.upper()+'_Reload.tscn']
    if mode=='angles':
        names += ['reload_angles.gd','voran_movie.gd','../lab_survivor/fitted.gd','../lab_survivor/survivor.glb']
    if mode=='trial':
        names += ['clyoan/'+model+'.glb']
    if mode=='film':
        names += ['reload_movie.py']
    return {f:sha(HERE/f) for f in names}


def run(task, render=True):
    model,mode = task.split('-')
    if model not in ('korven','voran') or not render:
        raise ValueError('Specify korven or voran and --isolated-render')
    config, _ = checks.parse_args([])
    engine = Path(config.godot).resolve(strict=True)
    plan = PLANS[mode] * 1024
    before = sources(mode, model)
    print('Queued',task,flush=True)
    with RuntimeSlot(ROOT, exclusive=True) as slot:
        used = storage._subtree(FAMILY, reject_links=True)[0] if FAMILY.exists() else 0
        if plan + used > LIMIT:
            raise OSError('Weapon reload allowance exhausted')
        with scan_session() as session:
            size = storage.usage(ROOT, session=session)
            limits = dict(storage.LIMITS, reports=size['reports']-used+LIMIT,
                          scratch=size['scratch'], compiler_cache=size['compiler_cache'])
            admission = storage.admit(ROOT, report_bytes=plan, scratch_bytes=0,
                                      world_bytes=0, limits=limits)
        storage.require_free_space(ROOT, plan)
        stamp = datetime.datetime.now(datetime.timezone.utc).strftime('%Y%m%dT%H%M%S%fZ')
        folder = FAMILY / stamp
        driver = 'reload_review.gd'
        args = [str(engine), '--path', str(ROOT), '--log-file', str(folder/'engine.log'),
                '--audio-driver', 'Dummy', '--max-fps', '120',
                '--windowed', '--resolution', '1920x1080',
                '--script', 'res://authoring/ranged_weapons/'+driver, '--',
                '--temporary', '--check-evidence-dir='+str(folder), '--take='+task]
        result = dict(private_desktop=False, passed=False)
        receipt = dict(command=args, mode=mode, model=model, used=used, planned_bytes=plan,
                       family_limit_bytes=LIMIT, storage=admission,
                       engine_sha256=sha(engine), sources=before, result=result)
        folder.mkdir(parents=True)
        print('Started',task,stamp,flush=True)
        (folder/'.retain').write_text('VORAN motion. Pin for visual review and archive by receipt after exit.\n')
        manifest = folder/'run.json'
        manifest.write_text(json.dumps(receipt,indent=2))
        try:
            with (folder/'console.log').open('w', encoding='utf-8') as log:
                def launch():
                    if sources(mode, model) != before:
                        raise ValueError('Inputs changed while queued')
                    return godot_process.start(args, cwd=ROOT, stdout=log, stderr=subprocess.STDOUT,
                                               isolated_render=True)
                proc = slot.launch(launch)
                try:
                    result['private_desktop'] = getattr(proc,'private_desktop',False) is True
                    if not result['private_desktop']:
                        raise RuntimeError('No private desktop')
                    wait_with_cost(proc,folder/'console.log',result)
                finally:
                    if proc.poll() is None:
                        proc.kill()
                        proc.wait()
                    proc.close()
            lines = (folder/'console.log').read_text('utf-8',errors='replace')
            print('\n'.join(x for x in lines.splitlines() if x.startswith(
                ('RELOAD ', 'METRIC ', 'SCRIPT ERROR:', 'ERROR:', 'SHADER ERROR:')))[:1450])
            outputs = {'angles':['support.jpg','primary.jpg'],
                       'trial':['poses.bin','sequence.jpg'],'film':[model+'.mp4']}.get(mode, [])
            result['files'] = {name:sha(folder/name) for name in outputs if (folder/name).is_file()}
            if mode=='film' and result['files']:
                from reload_movie import verify
                result['streams'] = verify(folder/outputs[0],model)
            passed = 'RELOAD PASS '+task in lines
            result['passed'] = (result['exit_code']==0 and 'ERROR:' not in lines and
                                'leaked at exit' not in lines and
                                passed and sources(mode, model)==before and
                                len(result['files'])==len(outputs))
        finally:
            result['members'] = {p.name:p.stat().st_size for p in folder.iterdir() if p!=manifest}
            if sum(result['members'].values())+16384>plan:
                result['passed'] = False
            receipt['runtime_slot'] = slot.stats
            manifest.write_text(json.dumps(receipt, indent=2))
    if mode in ('rest','profile') and not slot.stats.get('qualified'):
        result['passed'] = False
    manifest.write_text(json.dumps(receipt, indent=2))
    print('Finished',task,stamp,result['passed'],flush=True)
    return result['passed']


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('task', choices=[weapon+'-'+k for weapon in ('korven','voran') for k in PLANS])
    parser.add_argument('--isolated-render', action='store_true')
    opts = parser.parse_args()
    sys.exit(0 if run(opts.task, opts.isolated_render) else 1)
