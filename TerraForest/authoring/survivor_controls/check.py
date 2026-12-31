# SPDX-License-Identifier: 0BSD
"""Private desktop only. Retained receipt per run. No saved worlds. One bounded player publication stage."""
import argparse
import datetime
import hashlib
import json
import os
from pathlib import Path
import subprocess
import sys
import time

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(ROOT / 'tools'))
import development_storage as storage
import godot_process
import handoff
from run import parse_args
from runtime_slot import RuntimeSlot, runtime_processes
from storage_scan_session import scan_session

FAMILY = ROOT / 'reports/survivor_controls'
PLANS = dict(control=64, test=80, views=780, preview=2280)
ITEMS = dict(handling=96, gallery=2600, pairs=2140, reel=5560)
PLANS.update(ITEMS)
SHARED = dict(bake=128, pad=1152, surfaces=1480, heel=1270)
PLANS.update(SHARED)
PLANS.update(handoff.PLANS)
# December 30 survivor publication. Single reusable stage, no save or build.
MIGRATION = {'player-bake': 128, 'player-audit': 192, 'player-after': 540, 'player-pair': 1840,
             'player-selection': 240, 'player-world': 720, 'player-replica': 320, 'player-yard': 256}
PLAYER_TESTS = {'player-selection': ('player_view_selection.gd', 'VIEW_SELECTION failures=0'),
                'player-world': ('player_view_compare.gd', 'VIEW_COMPARE failures=0'),
                'player-replica': ('player_presentation.gd', 'PASS '),
                'player-yard': ('character_calibration.gd', 'CALIBRATION failures=0')}
FIREARMS = {'player-firearms': 960, 'player-tracks': 2000, 'player-cues': 240}
MIGRATION.update(FIREARMS)
PLANS.update(MIGRATION)
PLAYER_STAGE = ROOT/'.build/survivor_player'
PLAYER_FILE = PLAYER_STAGE/'presentation.res'
HAND_STAGE = ROOT/'.build/survivor_hands'
HAND_BUDGET = 12 * 1024**2
BUDGET = 5 * 1024**2


def digest(path):
    with path.open('rb') as stream:
        return hashlib.file_digest(stream, 'sha256').hexdigest()


# Process sampling adapted from ../ranged_weapons/check.py (0BSD).
def wait_with_cost(proc, log, result, timeout=480):
    """Measure only our isolated child. The runner releases its handle at poll()."""
    import ctypes as c
    from ctypes import wintypes as w

    class Memory(c.Structure):
        _fields_ = [('size', w.DWORD), ('faults', w.DWORD),
                    ('peak', c.c_size_t), ('working', c.c_size_t),
                    ('additional', c.c_size_t * 6)]

    kernel = c.WinDLL('kernel32', use_last_error=True)
    kernel.OpenProcess.argtypes = [w.DWORD, w.BOOL, w.DWORD]
    kernel.OpenProcess.restype = w.HANDLE
    kernel.GetProcessTimes.argtypes = [w.HANDLE] + [c.POINTER(c.c_uint64)] * 4
    kernel.K32GetProcessMemoryInfo.argtypes = [w.HANDLE, c.POINTER(Memory), w.DWORD]
    kernel.CloseHandle.argtypes = [w.HANDLE]
    handle = kernel.OpenProcess(0x410, False, proc.pid)
    try:
        deadline = time.monotonic() + timeout
        peak = 0
        memory = Memory()
        memory.size = c.sizeof(memory)
        with log.open(encoding='utf-8',errors='replace') as diagnostic:
            while proc.poll() is None:
                if handle and kernel.K32GetProcessMemoryInfo(handle, c.byref(memory), memory.size):
                    peak = max(peak, memory.peak)
                if 'SCRIPT ERROR:' in diagnostic.read() or time.monotonic() >= deadline:
                    proc.kill()
                    break
                time.sleep(.2)
        result['exit_code'] = proc.wait(timeout=10)
        values = [c.c_uint64() for _ in range(4)]
        if handle and kernel.GetProcessTimes(handle, *(c.byref(x) for x in values)):
            result['whole_process_cpu_us'] = (values[2].value + values[3].value) // 10
        if peak:
            result['sampled_peak_working_set'] = peak
    finally:
        if handle:
            kernel.CloseHandle(handle)

def run(mode, render):
    release = mode in handoff.PLANS
    player = mode in MIGRATION
    if render != ((release and mode not in ('cache','controls','objects','hinge')) or mode in ('views', 'preview', 'gallery', 'pairs', 'reel', 'identity', 'pad', 'surfaces', 'heel','player-firearms','player-after','player-pair')):
        raise ValueError('Specify --isolated-render only for graphical checks')
    config, _ = parse_args([])
    stamp = datetime.datetime.now(datetime.timezone.utc).strftime('%Y%m%dT%H%M%S%fZ')
    # Separate scope. Earlier receipts never consume an item review slot.
    family = FAMILY / 'handling' if mode in ITEMS else FAMILY
    ceiling = 12 * 1024**2 if mode in ITEMS else BUDGET
    if mode in SHARED:
        family, ceiling = ROOT/'reports/survivor_hand_fit', 8 * 1024**2
    if release:
        family, ceiling = handoff.REPORTS, handoff.ALLOWANCE
    if player:
        family, ceiling = ROOT/'reports/survivor_player', 16 * 1024**2
    folder = family / stamp
    budget = PLANS[mode]*1024
    with RuntimeSlot(ROOT, exclusive=release or player, timeout=3600) as slot:
        if release:
            start = time.monotonic()
            while runtime_processes():
                if time.monotonic()-start>300:
                    raise RuntimeError('Another protected check still running')
                time.sleep(.5)
        used = storage._subtree(family, reject_links=True)[0] if family.exists() else 0
        if family == FAMILY and (FAMILY/'handling').exists():
            used -= storage._subtree(FAMILY/'handling', reject_links=True)[0]
        if used+budget > ceiling:
            raise OSError('Survivor control study cap reached. Keep prior receipts.')
        with scan_session() as session:
            before = storage.usage(ROOT, session=session)
            # The separately owned Hollow Yew fixture is outside this study.
            banks = ROOT / '.build/yew_banks'
            other = storage._subtree(banks, reject_links=True)[0] if banks.exists() else 0
            held = storage._subtree(HAND_STAGE, reject_links=True)[0] if HAND_STAGE.exists() else 0
            if held > HAND_BUDGET:
                raise OSError('Hand staging cap reached')
            limits = dict(storage.LIMITS, reports=before['reports']-used+ceiling,
                          scratch=min(before['scratch'], 3176656215+other+held))
            scratch = 0
            if player:
                staged = storage._subtree(PLAYER_STAGE, reject_links=True)[0] if PLAYER_STAGE.exists() else 0
                if mode == 'player-bake':
                    scratch = 64 * 1024**2 - staged
                    if scratch <= 0:
                        raise OSError('Survivor player staging cap reached')
                limits['scratch'] = before['scratch'] + scratch
            if mode in ('bake','surfaces'):
                # A stage belongs to the receipt that created it. Only a
                # matching source and verified output digest permit reuse.
                inputs = [HERE.parent/'lab_survivor'/f for f in ('survivor.glb','fitted.gd')]
                inputs += [HERE/'hand_bake.gd', ROOT/'addons/addon_character_calibration/anatomy/grip.gdshader']
                source = hashlib.sha256(''.join(map(digest, inputs)).encode()).hexdigest()
                stage = HAND_STAGE/(source+'.res')
                if stage.exists():
                    known = [json.loads(p.read_bytes()).get('stage',{}) for p in family.glob('*/run.json')]
                    if not any(r.get('inputs') == source and r.get('sha256') == digest(stage) for r in known):
                        raise OSError('Unknown hand stage. Preserve it for review.')
                else:
                    if mode == 'surfaces':
                        raise OSError('Bake the current hand inputs before reviewing them')
                    scratch = HAND_BUDGET-held
                    # The first measured resource used 4.22 MiB, including its palm texture.
                    if scratch < 7 * 1024**2:
                        raise OSError('Keep earlier hand stages for review')
                limits['scratch'] += HAND_BUDGET-held
            if release:
                if mode in handoff.EXTRACT:
                    if not handoff.LIBRARY.exists():
                        if mode != 'cache':
                            raise ValueError('Run the hand extraction first')
                        scratch = 7 * 1024**2
                    elif handoff.LIBRARY.is_symlink() or handoff.LIBRARY.stat().st_size>7*1024**2:
                        raise ValueError('Unexpected hand library')
                admission = handoff.reserve(storage, before, budget, scratch)
            else:
                admission = storage.admit(ROOT, report_bytes=budget, scratch_bytes=scratch, world_bytes=0, limits=limits)
        baseline = mode == 'control'
        script = 'hand_rig/workbench.gd' if baseline else 'survivor_controls/studio.gd'
        if player:
            script = ('survivor_controls/player_bake.gd' if mode == 'player-bake'
                      else 'survivor_controls/publication.gd' if mode == 'player-audit'
                      else 'survivor_controls/migration.gd')
            if mode == 'player-pair':
                script = 'survivor_controls/hand_views.gd'
            if mode in FIREARMS:
                script = 'survivor_controls/firearms.gd'
        if mode in ITEMS:
            script = 'survivor_controls/handling.gd'
        if mode == 'bake':
            script = 'survivor_controls/hand_parity.gd'
        if mode == 'surfaces':
            script = 'survivor_controls/hand_views.gd'
        if mode == 'heel':
            script = 'survivor_controls/heel_review.gd'
        if mode == 'pad':
            script = 'survivor_controls/thumb_review.gd'
        if release:
            script = 'survivor_controls/'+handoff.SCRIPTS[mode]+'.gd'
        args = [str(Path(config.godot).resolve(strict=True)), '--path', str(ROOT),
                '--log-file', str(folder/'engine.log'), '--audio-driver', 'Dummy', '--max-fps', '60',
                *(['--windowed','--resolution','1200x720'] if render else ['--headless']),
                '--script', 'res://authoring/'+script, '--', '--temporary', '--check-evidence-dir='+str(folder),
                '--joints' if baseline else '--'+mode]
        lab = HERE.parent/'lab_survivor'
        paths = [lab/'survivor.glb', lab/'fitted.gd', *sorted(HERE.glob('*.py')),
                 *sorted(HERE.glob('*.gd')), *sorted((HERE.parent/'hand_rig').glob('*.gd'))]
        if mode in ('bake','surfaces'):
            HAND_STAGE.mkdir(parents=True,exist_ok=True)
            args.append('--hand-stage=res://'+stage.relative_to(ROOT).as_posix())
            live = ROOT/'addons/addon_character_calibration'
            paths.append(live/'mannequin.gd')
            paths.extend(live/'anatomy'/f for f in
                         ('survivor.res','hatchet_hand.res','grip.gdshader','survivor_hands.gd',
                          'hand_rest.gd','index_fit.gd','hand_standard.gd','palm_item.gd',
                          'right_straight.gd','hatchet.gd'))
        if release:
            anatomy = ROOT/'addons/addon_character_calibration/anatomy'
            paths = [lab/'survivor.glb', lab/'fitted.gd', lab/'construction.gd', anatomy/'grip.gdshader',
                     HERE/'handoff.py', HERE/'check.py', HERE/(handoff.SCRIPTS[mode]+'.gd')]
            if mode in ('wristframes','wristmovie'):
                if not handoff.BACKUP.is_file() or digest(handoff.BACKUP) != handoff.BEFORE:
                    raise ValueError('Missing retained comparison source')
                paths.extend([handoff.BACKUP, HERE/'hand_movie.py', lab/'encode_comparison.py'])
            if mode in handoff.RIG:
                # Replay or re-encode in memory only. Use the existing rig
                # test and validate the temporary arguments with its owner.
                from run_godot_check import humanoid_rig_check
                paths[-1] = ROOT/'tests/humanoid_rig.gd'
                args[args.index('--script')+1] = 'res://tests/humanoid_rig.gd'
                args[-1:] = ['--isolated-render', handoff.RIG[mode]]
                if not humanoid_rig_check(args):
                    raise ValueError('Unexpected rig check')
                paths += [*sorted(lab.glob('*.py')),
                          *sorted(lab.glob('*.gd')), anatomy/'survivor.res', anatomy/'hatchet_hand.res',
                          *sorted(anatomy.parent.rglob('*.gd')), *sorted(anatomy.parent.rglob('*.gdshader'))]
            if mode in ('controls','objects'):
                args[-1] = '--test' if mode=='controls' else '--handling'
                paths.extend(sorted(HERE.glob('*.gd')))
                paths.extend(sorted((HERE.parent/'hand_rig').glob('*.gd')))
            if mode in handoff.WEAPONS:
                args.extend(['--contact-static', '--registered-static', '--shaft-preview'])
                paths.extend(sorted((HERE.parent/'hand_rig').glob('*.gd')))
                paths.extend(HERE/name for name in ('palm_edge.gd','thumb_fit.gd','motion.gd'))
            if mode in ('form','proof','identity','sealed'):
                paths.extend(HERE/name for name in ('static_grips.gd','rigid_thumb.gd','hand_strain.gd','palm_opposition.gd'))
            if mode == 'identity':
                paths.extend([anatomy.parent/'mannequin.gd', HERE/'hand_bake.gd'])
            if mode == 'hinge':
                paths.extend(sorted((HERE.parent/'hand_rig').glob('*.gd')))
                paths.extend(HERE/name for name in ('rigid_thumb.gd','thumb_fit.gd','hand_strain.gd','palm_opposition.gd'))
            if mode in ('form','proof'):
                paths.extend(HERE/name for name in ('skin_review_pose.gd','rigid_thumb.gd','hand_form.py',
                                                    'bind_audit.py','publish.py'))
                paths.extend(lab/name for name in ('hand_source.py','pack_survivor.py'))
            if mode in ('wrist','skin','form','proof'):
                paths.extend([HERE/'hand_strain.gd', HERE/'palm_opposition.gd', HERE/'wrist_review.gd'])
            if mode in ('roundtrip','published'):
                paths.append(lab/'snapshot.gd')
            if mode == 'alternating':
                # Use only the admitted resource from the exact reviewed input.
                signed = {handoff.STAGE.relative_to(ROOT).as_posix():digest(handoff.STAGE),
                          **{p.relative_to(ROOT).as_posix():digest(p)
                             for p in (HERE/'hand_bake.gd', lab/'fitted.gd', anatomy/'grip.gdshader')}}
                known = digest(handoff.LIBRARY)
                def confirmed(run):
                    return run['mode']=='cache' and run['result']['passed'] and run['result']['private_desktop'] \
                        and run['stage']['sha256']==known and all(run['sources'].get(k)==v for k,v in signed.items())
                if not any(confirmed(json.loads(p.read_bytes())) for p in family.glob('*/run.json')):
                    raise ValueError('Missing the approved matching extraction')
                paths.append(HERE/'hand_views.gd')
            if mode in ('cache','lighting','alternating'):
                paths.append(handoff.REFERENCE)
            if mode in handoff.EXTRACT:
                args.append('--hand-stage=res://'+handoff.LIBRARY.relative_to(ROOT).as_posix())
                if not scratch:
                    paths.append(handoff.LIBRARY)
                paths.extend([anatomy.parent/'mannequin.gd', HERE/'hand_parity.gd', HERE/'hand_bake.gd'])
                paths.extend(anatomy/f for f in ('survivor.res','hatchet_hand.res','survivor_hands.gd',
                             'hand_rest.gd','index_fit.gd','hand_standard.gd','palm_item.gd','right_straight.gd','hatchet.gd'))
            if mode in handoff.CANDIDATE:
                paths.append(handoff.STAGE)
                args.append('--hand-glb=res://'+handoff.STAGE.relative_to(ROOT).as_posix())
        if mode in handoff.WEAPONS or mode in ('pad','heel'):
            live = ROOT / 'addons/addon_character_calibration/anatomy'
            paths.extend(live/f for f in ('survivor.res','survivor_hands.gd','hand_rest.gd','index_fit.gd','hatchet.gd'))
            if release or mode == 'heel':
                paths.extend(HERE.parent/'ranged_weapons'/f for f in ('silhouette.gd','static_distances.gd'))
            paths.extend(HERE.parent/'ranged_weapons'/f for f in
                         ('weapon_hand.gd','weapon_poses.gd','fitted_review.gd','fitted_motion.gd',
                          'fit_surface.gd','review_pair.gd','clyoan/korven.glb','clyoan/voran.glb','clyoan/korven_holo.glb'))
        if player:
            if mode in PLAYER_TESTS:
                test=PLAYER_TESTS[mode][0]
                args[args.index('--script')+1]='res://tests/'+test
                if mode=='player-world':
                    args.append('--compare-slot=Island_1703_720fdf74')
            if mode == 'player-bake':
                PLAYER_STAGE.mkdir(parents=True, exist_ok=True)
                if PLAYER_FILE.exists():
                    if PLAYER_FILE.is_symlink() or PLAYER_STAGE.is_symlink():
                        raise ValueError('Refuse linked stage')
                    previous = next((job for job in (json.loads(p.read_text()) for p in
                                     sorted(family.glob('*/run.json'),reverse=True))
                                     if job.get('stage',{}).get('sha256')==digest(PLAYER_FILE)), None)
                    if not previous or previous.get('mode')!='player-bake':
                        raise ValueError('Unknown survivor stage')
                    if any(digest(ROOT/name)!=value for name,value in previous['sources'].items()
                           if name.endswith(('/player_bake.gd','/character_calibration.gd','/hand_bake.gd','/fitted.gd',
                                             '/construction.gd','/survivor.glb','.gdshader','/detail.png','/face.png'))):
                        args.append('--rebuild-player-stage')
            addon = ROOT/'addons/addon_character_calibration'
            paths = [lab/'survivor.glb', lab/'fitted.gd', lab/'construction.gd', HERE/'hand_bake.gd',
                     HERE/'migration.gd', HERE/'publication.gd', HERE/'hand_parity.gd',
                     HERE/'player_bake.gd', ROOT/'tests/character_calibration.gd',
                     HERE/'check.py', addon/'anatomy/survivor.res',
                     *(lab/name for name in ('joint.gdshader','neck.gdshader','lower.gdshader','eye.gdshader','face.png','detail.png')),
                     ROOT/'addons/player_runtime/player_view.gd', ROOT/'addons/player_runtime/character_panel.gd',
                     ROOT/'addons/player_runtime/player_driver.gd', ROOT/'addons/player_runtime/held_supplies.gd',
                     ROOT/'addons/characters/wearables/clothing.gd',
                     addon/'player_view.gd', addon/'mannequin.gd', addon/'presentation.gd',
                     ROOT/'addons/player_runtime/view_selection.gd', ROOT/'addons/player_runtime/character_portrait.gd',
                     ROOT/'addons/characters/runtime/remote_avatar.gd', *sorted((addon/'anatomy').glob('*.gd*'))]
            if mode in PLAYER_TESTS:
                paths.extend([ROOT/'tests'/test, ROOT/'addons/player_runtime/session_menu.gd'])
            if mode == 'player-pair':
                args.append('--hand-stage=res://'+PLAYER_FILE.relative_to(ROOT).as_posix())
                paths.append(HERE/'hand_views.gd')
            if mode == 'player-bake' or (mode == 'player-audit' and PLAYER_FILE.is_file()):
                args.append('--presentation-stage=res://'+PLAYER_FILE.relative_to(ROOT).as_posix())
            if mode != 'player-bake' and PLAYER_FILE.is_file():
                paths.append(PLAYER_FILE)
            published = addon/'anatomy/presentation.res'
            if mode in FIREARMS:
                runtime = ROOT/'addons/characters/runtime'
                paths.extend([HERE/'firearms.gd',ROOT/'addons/player_runtime/tool_view.gd',
                              ROOT/'addons/player_runtime/presentation_cache.gd',runtime/'muzzle_flash.gd',
                              ROOT/'addons/addon_coop_gameplay/actor_presentation.gd',runtime/'human_view.gd',runtime/'px9_aim_layer.gd',runtime/'assets/Human.r11.glb',
                              runtime/'assets/Ranger.body.glb',runtime/'assets/Ranger.magazine.glb',
                              *sorted((runtime/'px9').glob('*.gd')), runtime/'px9/item_px9.json',
                              runtime/'px9/PX9_Eclipse_FP.glb',runtime/'px9/Human.px9_eclipse.res'])
                paths.extend(sorted(runtime.glob('firearm*.gd')))
                paths.extend(sorted((addon/'anatomy').glob('firearm*.res')))
            if published.is_file():
                paths.append(published)
        result = dict(private_desktop=False, passed=False)
        receipt = dict(command=args, mode=mode, storage=admission, used=used, result=result,
                       sources={p.relative_to(ROOT).as_posix():digest(p)
                                for p in paths})
        folder.mkdir(parents=True)
        (folder/'.retain').write_text('Keep survivor control evidence through review.\n')
        manifest = folder/'run.json'
        manifest.write_text(json.dumps(receipt,indent=2))
        log = folder/'console.log'
        start = time.monotonic()
        try:
            with log.open('w',encoding='utf-8') as output:
                if mode == 'form':
                    # Author only an in-memory preview on the registered source.
                    # The immutable receipt holds its compressed difference.
                    python = os.environ.get('TERRAFOREST_SURVIVOR_PYTHON', sys.executable)
                    subprocess.run([python, '-B', str(HERE/'hand_form.py'), str(folder/'form.bin')],
                                   cwd=ROOT, check=True, stdout=output, stderr=subprocess.STDOUT, timeout=100)
                    receipt['form_sha256'] = digest(folder/'form.bin')
                def launch():
                    # Another study can edit the inputs during a long wait for the desktop.
                    if mode in ('bake','surfaces') and hashlib.sha256(''.join(map(digest, inputs)).encode()).hexdigest()!=source:
                        raise OSError('Hand inputs changed during admission')
                    if release or mode in ('identity','bake','pad','surfaces','heel'):
                        receipt['sources'] = {name: digest(ROOT / name) for name in receipt['sources']}
                    return godot_process.start(args, cwd=ROOT, stdout=output, stderr=subprocess.STDOUT,
                                               isolated_render=True if render else None)

                proc = slot.launch(launch)
                try:
                    result['private_desktop'] = getattr(proc,'private_desktop',False) is True
                    if not result['private_desktop']:
                        raise RuntimeError('No private desktop')
                    wait_with_cost(proc, log, result, 600 if mode in handoff.RIG else 480)
                finally:
                    if proc.poll() is None:
                        proc.kill()
                        proc.wait()
                    proc.close()
            lines = log.read_text(encoding='utf-8',errors='replace')
            if release or player or mode in ('identity','pad','heel'):
                result['pose_warnings'] = [x for x in lines.splitlines() if x.startswith('REVIEW ')]
                result['source_changes'] = [p for p, sha in receipt['sources'].items() if digest(ROOT / p) != sha]
            marker = 'RANGED PASS' if baseline else 'CONTROL PASS'
            if mode in handoff.RIG:
                marker = 'HUMANOID failures=0'
                if mode == 'recapture' and 'SHA256='+receipt['sources']['authoring/lab_survivor/survivor.glb'] not in lines:
                    print('FAIL rig did not reproduce the current GLB digest')
                    marker = None
            required = {'test':['motion_audit.csv'], 'control':[],
                        'views':['body.jpg','studio.jpg','hands.jpg'], 'preview':['preview.mp4']}
            required.update(heel=['heel.jpg'], surfaces=['sheet.jpg','lighting.csv'], pad=['support.jpg'], bake=['surface.csv'], handling=['poses.csv','contact.csv'], gallery=['tools.jpg','supplies.jpg','details.jpg','skin.csv'],
                            pairs=['paired.jpg','loaded.jpg'], reel=['handling.mp4'])
            required.update(handoff.OUTPUTS)
            if player:
                required[mode] = ['sheet.jpg','lighting.csv'] if mode=='player-pair' else ['actors.jpg'] if render else ['surface.csv']
                if mode in FIREARMS:
                    required[mode] = ['actors.jpg','reload.jpg','first.jpg'] if render else ['firearm_motion.res'] if mode=='player-tracks' else ['console.log']
                if mode in PLAYER_TESTS:
                    marker=PLAYER_TESTS[mode][1]
                    required[mode]=['console.log']
                if result['source_changes'] or 'Broken external resource' in lines:
                    marker = None
                if mode == 'player-bake' and PLAYER_FILE.is_file():
                    receipt['stage'] = dict(path=PLAYER_FILE.relative_to(ROOT).as_posix(),
                                            sha256=digest(PLAYER_FILE), size=PLAYER_FILE.stat().st_size)
                    if receipt['stage']['size'] > 64*1024**2:
                        marker = None
            result['passed'] = (result['exit_code']==0 and 'ERROR:' not in lines and marker is not None and marker in lines
                                and all((folder/name).is_file() and (folder/name).stat().st_size>100
                                        for name in required[mode]))
            print('\n'.join(x for x in lines.splitlines() if x.startswith(('CONTROL','RIG tests','RIG grasp','FAIL','AUDIT','COST','ITEM','GLB bytes=', 'HUMANOID', 'SCRIPT ERROR','ERROR:','   at:')))[:1450])
        finally:
            if mode in handoff.EXTRACT and handoff.LIBRARY.is_file():
                receipt['stage'] = dict(path=handoff.LIBRARY.relative_to(ROOT).as_posix(),
                    sha256=digest(handoff.LIBRARY), size=handoff.LIBRARY.stat().st_size, created=bool(scratch))
                if receipt['stage']['size']>7*1024**2:
                    result['passed']=False
            if release and result.get('source_changes'):
                result['passed'] = False
            if mode in ('bake','surfaces') and stage.is_file():
                receipt['stage'] = dict(path=stage.relative_to(ROOT).as_posix(), inputs=source,
                                        sha256=digest(stage), size=stage.stat().st_size, created=bool(scratch))
                if (scratch and stage.stat().st_size>scratch) or any(
                        digest(p)!=receipt['sources'][p.relative_to(ROOT).as_posix()] for p in inputs):
                    result['passed'] = False
            result['seconds'] = time.monotonic()-start
            result['members'] = {p.name:p.stat().st_size for p in folder.iterdir() if p!=manifest}
            if sum(result['members'].values())+max(16384,len(json.dumps(receipt,indent=2).encode())+2)>budget:
                result['passed'] = False
            manifest.write_text(json.dumps(receipt,indent=2))
            print(folder, 'private_desktop', result['private_desktop'], 'passed', result['passed'])
    return 0 if result['passed'] else 1


def publish_player():
    """Only promote the exact stage which passed extraction and five-angle checks."""
    published = ROOT/'addons/addon_character_calibration/anatomy/presentation.res'
    if not PLAYER_FILE.is_file() or PLAYER_FILE.is_symlink() or published.is_symlink():
        raise ValueError('Run player-bake, player-audit then player-pair --isolated-render')
    package = digest(PLAYER_FILE)
    required = {'player-bake', 'player-audit', 'player-pair'}
    for path in sorted((ROOT/'reports/survivor_player').glob('*/run.json'), reverse=True):
        job = json.loads(path.read_text())
        result = job['result']
        mode = job['mode']
        if mode not in required or not result['passed'] or not result['private_desktop'] or result.get('source_changes'):
            continue
        checked = job.get('stage', {}).get('sha256') if mode=='player-bake' else job['sources'].get(PLAYER_FILE.relative_to(ROOT).as_posix())
        if checked != package:
            continue
        if not all(digest(ROOT/name)==identity for name,identity in job['sources'].items()
                   if name.endswith(('/player_bake.gd','/character_calibration.gd','/hand_bake.gd','/fitted.gd','/construction.gd',
                                     '/survivor.glb','/survivor.res','.gdshader','/detail.png','/face.png'))):
            continue
        required.remove(mode)
    if required:
        raise ValueError('Missing current evidence for '+str(required))
    if digest(PLAYER_FILE)!=package:
        raise ValueError('Stage changed')
    # One file, same volume. Only the derived presentation resource is replaced.
    PLAYER_FILE.replace(published)
    if digest(published)!=package:
        raise ValueError('Installed package mismatch')
    print('Published', package)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('mode', choices=[*PLANS, 'player-publish'])
    parser.add_argument('--isolated-render', action='store_true')
    options = parser.parse_args()
    if options.mode == 'player-publish':
        publish_player()
    else:
        sys.exit(run(options.mode, options.isolated_render))
