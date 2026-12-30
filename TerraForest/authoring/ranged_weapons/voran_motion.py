# SPDX-License-Identifier: 0BSD
"""Protected offline VORAN animation review. No project import or saved world."""
import argparse
import datetime
import hashlib
import json
from pathlib import Path
import subprocess
import sys

from check import (HERE, ROOT, RuntimeSlot, checks, godot_process, scan_session,
                   storage, wait_with_cost)

FAMILY = ROOT / 'reports/voran_motion'
LIMIT = 32 * 1024**2
PLANS = dict(rest=128, profile=128, check=128, assembly=128, play=128, bake=4608, inspect=2300, film=6500, detail=3328, sweep=640)
STATIC = '99ac0716f18566a960a797092d08515502f1fc976fb3e52a4b519ce2a61b477e'
SCENE = 'VORAN_Motion.scn'


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def sources(mode):
    names = ['voran_motion.py', 'voran_motion.gd', 'check.py', 'VORAN_Fitted.scn']
    if mode != 'rest':
        names += ['voran_action.gd', 'voran_rig.gd', 'korven_bake.gd', 'korven_skin.gd', 'effects.gd',
                  'audio/pistol_field.wav', 'audio/sidearm.wav']
        names += ['effects/'+name+'.png' for name in ('ignition','jet','puff','drift')]
        if mode!='bake':
            names += [SCENE]
        if mode in ('inspect','film','detail'):
            names += ['voran_movie.gd']
        if mode == 'inspect':
            names += ['../lab_survivor/fitted.gd', '../lab_survivor/survivor.glb']
        if mode == 'assembly':
            names += ['weapon_hands.json','check_weapon_hands.gd','weapon_hand_assembly.gd',
                      'KORVEN_K20_Holo.scn','KORVEN_K20_Iron.scn']
        if mode in ('film','detail'):
            names += ['voran_movie.py']
    files = {f:sha(HERE/f) for f in names}
    if files['VORAN_Fitted.scn'] != STATIC:
        raise ValueError('The VORAN rest pose changed')
    return files


def run(mode, render):
    if render != (mode not in ('bake','sweep','check','assembly')):
        raise ValueError('Graphics checks require --isolated-render. Other modes are headless.')
    config, _ = checks.parse_args([])
    engine = Path(config.godot).resolve(strict=True)
    plan = PLANS[mode] * 1024
    before = sources(mode)
    print('Queued',mode,flush=True)
    with RuntimeSlot(ROOT, exclusive=True) as slot:
        used = storage._subtree(FAMILY, reject_links=True)[0] if FAMILY.exists() else 0
        if plan + used > LIMIT:
            raise OSError('VORAN motion review allowance exhausted')
        with scan_session() as session:
            size = storage.usage(ROOT, session=session)
            limits = dict(storage.LIMITS, reports=size['reports']-used+LIMIT,
                          scratch=size['scratch'], compiler_cache=size['compiler_cache'])
            admission = storage.admit(ROOT, report_bytes=plan, scratch_bytes=0,
                                      world_bytes=0, limits=limits)
        storage.require_free_space(ROOT, plan)
        stamp = datetime.datetime.now(datetime.timezone.utc).strftime('%Y%m%dT%H%M%S%fZ')
        folder = FAMILY / stamp
        driver = 'check_weapon_hands.gd' if mode=='assembly' else 'voran_motion.gd'
        args = [str(engine), '--path', str(ROOT), '--log-file', str(folder/'engine.log'),
                '--audio-driver', 'Dummy', '--max-fps', '120',
                *(['--windowed', '--resolution', '1920x1080'] if render else ['--headless']),
                '--script', 'res://authoring/ranged_weapons/'+driver, '--',
                '--temporary', '--check-evidence-dir='+str(folder), '--take='+mode]
        result = dict(private_desktop=False, passed=False)
        receipt = dict(command=args, mode=mode, used=used, planned_bytes=plan,
                       family_limit_bytes=LIMIT, storage=admission,
                       engine_sha256=sha(engine), sources=before, result=result)
        folder.mkdir(parents=True)
        print('Started',mode,stamp,flush=True)
        (folder/'.retain').write_text('VORAN motion. Pin for visual review and archive by receipt after exit.\n')
        manifest = folder/'run.json'
        manifest.write_text(json.dumps(receipt,indent=2))
        try:
            with (folder/'console.log').open('w', encoding='utf-8') as log:
                def launch():
                    if sources(mode) != before:
                        raise ValueError('Inputs changed while queued')
                    return godot_process.start(args, cwd=ROOT, stdout=log, stderr=subprocess.STDOUT,
                                               isolated_render=True if render else None)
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
                ('VORAN ', 'Weapon hands ', 'METRIC ', 'SCRIPT ERROR:', 'ERROR:', 'SHADER ERROR:')))[:1450])
            outputs = {'bake':[SCENE], 'sweep':['poses.bin'],
                       'inspect':['sequence.jpg','trigger.jpg','support.jpg','primary.jpg'],
                       'film':['voran.mp4'], 'detail':['trigger.mp4']}.get(mode, [])
            result['files'] = {name:sha(folder/name) for name in outputs if (folder/name).is_file()}
            if mode in ('film','detail') and result['files']:
                from voran_movie import verify
                result['streams'] = verify(folder/outputs[0], mode)
            passed = 'VORAN PASS '+mode in lines
            if mode=='assembly':
                passed = all('Weapon hands '+name+' passed=true' in lines for name in
                             ('korven/iron','korven/holo','voran/standard'))
            result['passed'] = (result['exit_code']==0 and 'ERROR:' not in lines and
                                'leaked at exit' not in lines and
                                passed and sources(mode)==before and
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
    print('Finished',mode,stamp,result['passed'],flush=True)
    return result['passed']


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('mode', choices=PLANS)
    parser.add_argument('--isolated-render', action='store_true')
    opts = parser.parse_args()
    sys.exit(0 if run(opts.mode, opts.isolated_render) else 1)
