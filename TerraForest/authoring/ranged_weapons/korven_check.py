# SPDX-License-Identifier: 0BSD
"""Admit and run only the isolated KORVEN idle-to-burst study."""
import argparse
import datetime
import hashlib
import json
from pathlib import Path
import subprocess
import sys
import time

from check import (HERE, ROOT, RuntimeSlot, checks, godot_process, scan_session,
                   static_sources, storage, wait_with_cost)

K = 1024
LIMIT = 32 * K * K
FAMILY = ROOT / 'reports/korven_motion'
PLANS = dict(sweep=1920, rest=96, check=128, pack=128, play=128, profile=128, inspect=1420, angles=2050,
             film=6500, detail=3328, bake=13824)
SOURCE = 'aa1b99408b9987e8efe1ff7dc8c86a004b2f7bb024ad51be5ec76d4cbba87b2f'
PARENT = '054f05506563dcdbabcf34ec2c7035839a3e3ba0919f65d669d45c91de1a08ff'

APPROVED = {
    'korven': ('KORVEN_K20_Iron.scn',
        '2e10560820aa6d3245c93b01de08d5616ea716f40f449ce218a1285daae05df8'),
    'korven_holo': ('KORVEN_K20_Holo.scn',
        'bc473855f4b162c9e0efc4ca547d4c2f4e82fe9484ea4ebba347d27363797243'),
}


def inputs(playback=None):
    if playback is not None:
        # The approved scenes contain the rig, materials and animation.
        # A fresh checkout can play them without the fitted survivor GLB.
        return {p.name: hashlib.sha256(p.read_bytes()).hexdigest() for p in
                (playback, HERE/'korven_replay.gd', HERE/'korven_check.py', HERE/'check.py')}
    files = static_sources(True, True, True)
    for path in (HERE/'effects').glob('*.png'):
        files['effects/'+path.name] = hashlib.sha256(path.read_bytes()).hexdigest()
    if files['survivor.glb'] != SOURCE or files['korven_palm.obj'] != PARENT:
        raise ValueError('This take requires the fitted K20 source and rounded palm.')
    return files


def scene_input(stamp, name):
    if stamp is None:
        filename, digest = APPROVED[name]
        path = (HERE / filename).resolve(strict=True)
        if path.parent != HERE or hashlib.sha256(path.read_bytes()).hexdigest() != digest:
            raise ValueError('The approved KORVEN scene changed.')
        return path
    if not stamp or Path(stamp).name != stamp or not stamp[0].isdigit():
        raise ValueError('Specify the timestamp of a completed bake')
    folder = (FAMILY/stamp).resolve(strict=True)
    if folder.parent != FAMILY.resolve(strict=True):
        raise ValueError('Not a motion report')
    receipt = json.loads((folder/'run.json').read_bytes())
    path = (folder/'KORVEN_K20.scn').resolve(strict=True)
    if (path.parent!=folder or receipt['mode']!='bake' or receipt['model']!=name or
            not receipt['result']['passed'] or not receipt['result']['private_desktop'] or
            hashlib.sha256(path.read_bytes()).hexdigest()!=receipt['result']['scene_sha256']):
        raise ValueError('Unverified animation scene')
    return path


def run(mode, render, iron, sample, control, reopen):
    if (mode not in ('check','sweep')) != render:
        raise ValueError('Use --isolated-render for graphics and check alone for headless.')
    if sample and mode != 'rest':
        raise ValueError('Only the unchanged rest run can record bind points.')
    if control and mode not in ('profile', 'check'):
        raise ValueError('Use --control with profile or check.')
    # The optional bind sample is a small numerical fixture, not a second GLB.
    plan = (PLANS[mode] + 768*sample) * K
    config, _ = checks.parse_args([])
    engine = Path(config.godot).resolve(strict=True)
    name = 'korven' if iron else 'korven_holo'
    if mode in ('angles','play'):
        path = scene_input(reopen,name)
    elif reopen:
        raise ValueError('Use --reopen only with angles or play.')
    playback = path if mode == 'play' else None
    sources = inputs(playback)
    with RuntimeSlot(ROOT, exclusive=True) as slot:
        used = storage._subtree(FAMILY, reject_links=True)[0] if FAMILY.exists() else 0
        if plan + used > LIMIT:
            raise OSError('KORVEN motion evidence limit. Retain all earlier receipts.')
        with scan_session() as session:
            before = storage.usage(ROOT, session=session)
            # Charge only this motion study. Prior static receipts and other
            # studies retain their existing budgets. No world or build output.
            limits = dict(storage.LIMITS, reports=before['reports']-used+LIMIT,
                          scratch=before['scratch'], compiler_cache=before['compiler_cache'])
            admission = storage.admit(ROOT, report_bytes=plan, scratch_bytes=0,
                                      world_bytes=0, limits=limits)
        storage.require_free_space(ROOT, plan)
        stamp = datetime.datetime.now(datetime.timezone.utc).strftime('%Y%m%dT%H%M%S%fZ')
        folder = FAMILY / stamp
        args = [str(engine), '--path', str(ROOT), '--log-file', str(folder/'engine.log'),
                '--audio-driver', 'Dummy', '--max-fps', '120',
                *(['--windowed', '--resolution', '1920x1080'] if render else ['--headless']),
                '--script', 'res://authoring/ranged_weapons/korven_take.gd', '--',
                '--temporary', '--check-evidence-dir='+str(folder), '--take='+mode,
                '--sculpt', '--rigid', '--alternate', '--opposition', '--refined',
                '--registered-static', '--shaft-preview', '--narrow']
        if mode in ('angles','play'):
            args[args.index('--script')+1]='res://authoring/ranged_weapons/korven_replay.gd'
            args.append('--reopen='+str(path))
        if iron:
            args.append('--iron')
        if sample:
            args.append('--sample')
        if control:
            args.append('--control')
        folder.mkdir(parents=True)
        print('KORVEN', mode, name, stamp, flush=True)
        result = dict(private_desktop=False, passed=False)
        receipt = dict(command=args, mode=mode, model=name, control=control, used=used,
                       planned_bytes=plan, family_limit_bytes=LIMIT, storage=admission,
                       engine_sha256=hashlib.sha256(engine.read_bytes()).hexdigest(),
                       sources=sources, result=result)
        if mode in ('angles','play'):
            receipt['replay_sha256'] = hashlib.sha256(path.read_bytes()).hexdigest()
        (folder/'.retain').write_text('KORVEN rig review. Retain through visual review, then archive by receipt.\n')
        manifest = folder/'run.json'
        manifest.write_text(json.dumps(receipt, indent=2))
        start = time.monotonic()
        try:
            with (folder/'console.log').open('w', encoding='utf-8') as log:
                def launch():
                    if inputs(playback) != sources:
                        raise RuntimeError('Rig inputs changed in queue.')
                    if mode in ('angles','play') and scene_input(reopen,name)!=path:
                        raise ValueError('Replay source changed')
                    return godot_process.start(args, cwd=ROOT, stdout=log, stderr=subprocess.STDOUT,
                                               isolated_render=True if render else None)
                proc = slot.launch(launch)
                try:
                    result['private_desktop'] = getattr(proc, 'private_desktop', False) is True
                    if not result['private_desktop']:
                        raise RuntimeError('No private desktop')
                    wait_with_cost(proc, folder/'console.log', result)
                finally:
                    if proc.poll() is None:
                        proc.kill()
                        proc.wait()
                    proc.close()
            lines = (folder/'console.log').read_text(encoding='utf-8', errors='replace')
            now = inputs(playback)
            result['changed_sources'] = sorted(k for k in set(sources)|set(now) if sources.get(k)!=now.get(k))
            print('\n'.join(x for x in lines.splitlines() if x.startswith(
                ('K20 ', 'TAKE ', 'RIG ', 'TRACK ', 'METRIC ', 'SCRIPT ERROR:', 'ERROR:')))[:1900])
            result['passed'] = (not result['changed_sources'] and result['exit_code']==0 and
                'ERROR:' not in lines and 'TAKE PASS '+name+' '+mode in lines and
                'THENAR local width rate=0.065' in lines and 'PALM vertices=11070' in lines and
                'FIT left / right crossings=0' in lines and lines.count('FIT rigid ')==2)
            if mode in ('angles','play'):
                expected = ['reopened','sequence'] if iron else ['reopened','sequence','support','primary']
                if mode=='play':
                    expected = []
                result['passed'] = (not result['changed_sources'] and result['exit_code']==0 and
                    'ERROR:' not in lines and 'TAKE REPLAY PASS' in lines and
                    (mode!='play' or 'TAKE autoplay loop' in lines) and
                    all((folder/(p+'.jpg')).is_file() for p in expected) and
                    receipt['replay_sha256']==hashlib.sha256(path.read_bytes()).hexdigest())
            if result['passed'] and mode in ('film','detail'):
                from korven_movie import verify
                result['passed'] = False
                result['movie'] = verify(folder/(name+'-'+mode+'.mp4'),mode)
                result['passed'] = 'TAKE stream frames=300' in lines
            if result['passed'] and mode=='pack':
                result['passed'] = lines.count('TAKE bake replay')==1
            if result['passed'] and mode=='bake':
                scene = folder/'KORVEN_K20.scn'
                result['passed'] = (scene.is_file() and 1000000 <= scene.stat().st_size <= 13500*K
                                    and lines.count('TAKE bake replay')==2)
                if scene.is_file():
                    result['scene_sha256'] = hashlib.sha256(scene.read_bytes()).hexdigest()
            if result['passed'] and mode=='sweep':
                result['passed'] = ('TAKE palettes=' in lines and (folder/'hands.bin').is_file()
                                    and (folder/'movement.bin').is_file() and 'tests=301' in lines)
            if sample and not (folder/'hands.bin').is_file():
                result['passed'] = False
        finally:
            result['seconds'] = round(time.monotonic()-start, 3)
            result['members'] = {p.name:p.stat().st_size for p in folder.iterdir() if p!=manifest}
            if sum(result['members'].values()) + 16384 > plan:
                result['passed'] = False
            manifest.write_text(json.dumps(receipt, indent=2))
            print('KORVEN', stamp, 'private_desktop', result['private_desktop'], 'passed',
                  result['passed'], 'time', result['seconds'], 'bytes', sum(result['members'].values()))
    return 0 if result['passed'] else 1


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('mode', choices=PLANS)
    parser.add_argument('--isolated-render', action='store_true')
    parser.add_argument('--iron', action='store_true')
    parser.add_argument('--sample', action='store_true')
    parser.add_argument('--control', action='store_true')
    parser.add_argument('--reopen', help='Use a passed bake receipt instead of the approved scene.')
    a = parser.parse_args()
    sys.exit(run(a.mode, a.isolated_render, a.iron, a.sample, a.control, a.reopen))
