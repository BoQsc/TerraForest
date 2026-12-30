# SPDX-License-Identifier: 0BSD
"""Protected, authoring-only check. No editor import, game launch or saved world."""
import argparse
import datetime
import hashlib
import json
from pathlib import Path
import subprocess
import sys
import time

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(ROOT / 'tools'))
import development_storage as storage
import godot_process
import run_godot_check as checks
from runtime_slot import RuntimeSlot
from storage_scan_session import scan_session

K = 1024
FAMILY = ROOT / 'reports/ranged_weapons'
# Original 12 MiB plus 16 MiB for sound and 12 MiB each for hand shape and shared rig.
# Includes earlier receipts, rejected views and source movies. No cleanup or new world.
ALLOWANCE = (12 + 16 + 12 + 12) * K * K
STILLS = dict(block=152*K, portrait=400*K)
ORIGINAL = dict(original_preview=144*K, original=400*K)
PLANS = dict(measure=192*K, angles=560*K, voran=1152*K, rig=256*K, probe=256*K, sheet=700*K, hands=900*K, film=8000*K, fit=1320*K, final=10120*K)
PLANS.update(STILLS)
PLANS.update(ORIGINAL)
WORKBENCH = dict(joints=40*K, skeleton=212*K, overview=84*K)
PLANS.update(WORKBENCH)
# Separate 6 MiB cumulative increment only for fitted static weapon reviews.
FITTING = dict(grip_check=64*K, pistol_fit=725*K, rifle_fit=1300*K)
# 12 MiB additional family budget approved for reference fitting and motion.
REVISION = dict(match=1250*K, motion_check=96*K, motion_review=6600*K,
                sidearm=700*K, longarm=1050*K, compact=560*K)
# Additional 5 MiB for wrist and thumb comparisons and replay only.
ALIGN = dict(align=320*K, comparison=2360*K, pairs=284*K, alignment_check=96*K,
             replay=318*K)
REVISION.update(ALIGN)
FITTING.update(REVISION)
PLANS.update(FITTING)


def wait_with_cost(proc, log, result):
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
        deadline = time.monotonic() + 180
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


FAILED_FRAME = '20261230T082620513557Z'
RIFLE_PROFILES = ('seated', 'wrap', 'firm', 'sculpt')
HAND_SHEETS = ('wrap', 'firm', 'sculpt')


def outline_round(mode, profile):
    """One headless validation and one board per approved static round."""
    prior = 0
    for path in FAMILY.glob('*/run.json'):
        receipt = json.loads(path.read_text(encoding='utf-8'))
        if receipt.get('outline_review') and receipt['mode'] == mode:
            prior += 1
    # 2026-12-30. One user-approved retry of the rejected native
    # player frame. Keep the failed receipt and both byte ceilings.
    if prior == 6 and mode == 'pairs' and profile == 'rigid':
        failed = json.loads((FAMILY/FAILED_FRAME/'run.json').read_bytes())
        if failed['result']['full_frame'] is False and not failed['result']['passed']:
            return 7
    # The user continued the rifle-only still review after the full-frame
    # retry. Keep both cumulative byte caps and preserve every old receipt.
    if profile in RIFLE_PROFILES:
        return prior + 1
    if prior >= 6:
        raise OSError('Six static outline checks of this kind already issued.')
    return prior + 1


def static_sources(opposition=False, refined=False, rigid=False):
    """Include the files the GLB reader and any registered mask depend on."""
    lab = HERE.parent / 'lab_survivor'
    files = {p.name: p for base in (HERE, HERE.parent/'hand_rig') for p in base.rglob('*')
             if p.suffix in ('.glb', '.gd', '.py', '.wav', '.obj', '.gdshader')}
    for dep in ('survivor_controls/motion.gd', 'survivor_controls/thumb_fit.gd'):
        files[dep] = HERE.parent / dep
    if opposition:
        dep = 'survivor_controls/palm_opposition.gd'
        files[dep] = HERE.parent / dep
    if refined:
        dep = 'survivor_controls/hand_strain.gd'
        files[dep] = HERE.parent / dep
    if rigid:
        dep = 'survivor_controls/rigid_thumb.gd'
        files[dep] = HERE.parent / dep
    for path in (lab/'survivor.glb', lab/'fitted.gd', lab/'construction.gd',
                 ROOT/'addons/addon_character_calibration/anatomy/grip.gdshader'):
        files[path.name] = path
    return {key:hashlib.sha256(path.read_bytes()).hexdigest() for key, path in files.items()}


def run(mode, render, references=None, contact_review=False, shaft_preview=False,
        outline_review=False, alternate=False, opposition=False, guide=False, cage=False, narrow=False):
    if narrow and (cage or not guide):
        raise ValueError('Use --narrow with --guide on the rebuilt left hand only.')
    if cage and not guide:
        raise ValueError('The original K20 cage is a control for --guide only.')
    if guide:
        if mode != 'pairs' or not render or any((outline_review, alternate, opposition)):
            raise ValueError('Use pairs --isolated-render --guide with optional registered references.')
        # Share the registered K20 assembly and its cumulative storage cap.
        contact_review = shaft_preview = True
        outline_review = 'sculpt'
    profile = 'opposition' if opposition else 'alternate' if alternate else 'baseline'
    if isinstance(outline_review, str) and outline_review != 'baseline':
        if alternate or opposition:
            raise ValueError('Choose a named profile or the earlier flags, not both.')
        profile = outline_review
        alternate = True
        opposition = profile in ('opposition', 'refined', 'contact', 'rigid', 'candidate') + RIFLE_PROFILES
    rifle_only = profile in RIFLE_PROFILES
    rigid = rifle_only or profile in ('rigid', 'candidate')
    refined = rigid or profile in ('refined', 'contact')
    if opposition and not alternate:
        raise ValueError('The palm opposition trial requires --alternate.')
    if alternate and not (outline_review and shaft_preview):
        raise ValueError('The alternate poses require --outline-review and --shaft-preview.')
    if outline_review and not contact_review:
        raise ValueError('Outline fitting is restricted to the static contact review.')
    if contact_review and mode not in ('grip_check', 'pairs'):
        raise ValueError('Contact review is static only. Use grip_check or pairs.')
    if shaft_preview and not contact_review:
        raise ValueError('PowerGrip is an isolated static contact preview only.')
    plan = PLANS[mode]
    if contact_review and mode == 'pairs':
        # Reuse the same stills for the rigid control or candidate sheet. The
        # six-round limit and cumulative static allowance apply below.
        # Six full-size JPEGs at most 717 KiB combined, plus logs and receipt.
        sizes = dict(seated=306, wrap=664, firm=448, sculpt=766)
        plan = sizes.get(profile, 1160 if rigid else 740 if refined else 460)*K
    if guide:
        # With references, also keep the full camera and lit/clay comparison.
        plan = (435 if references or narrow else 163)*K
    if (mode in ('comparison','pairs')) != bool(references or guide):
        raise ValueError('WARNING: reference unavailable. Provide both local PNGs only with comparison or pairs.')
    refs = [Path(p).resolve() for p in references or ()]
    if refs:
        # The crop transforms, colour trace and seed positions belong to
        # these images. A new photo needs its own registration and review.
        if not all(p.is_file() for p in refs):
            raise ValueError('WARNING: missing reference. Cannot trace the hand outline.')
        registered_hashes = [hashlib.sha256(p.read_bytes()).hexdigest() for p in refs]
        if registered_hashes != [
            'd255f8c1030bcd97de3afe097e2a3802a7ca5ce18da7693ace70b9f23c7759ea',
            'b103d764d40f17d9a16084897ce933ef141508aa9e4a7c09ed7c25b3e8066c3c',
        ]:
            raise ValueError('WARNING: unregistered reference. Cannot trace the hand outline.')
    if (mode not in ('probe','rig','measure','joints','grip_check','motion_check','alignment_check')) != render:
        raise ValueError('Use --isolated-render except for probe, rig, measure, joints, grip_check, motion_check and alignment_check')
    config, _ = checks.parse_args([])
    engine = Path(config.godot).resolve(strict=True)
    if contact_review:
        before_queue = static_sources(opposition, refined, rigid)
        if rigid and before_queue['survivor_controls/rigid_thumb.gd'] != (
                '0cfbf2bbcc220e4a08a213a9638591fa8b5e300ceb5eaafaffff984383214cf6'):
            raise ValueError('Unverified static rigid thumb helper.')
        if rigid:
            table = (HERE / 'weapon_poses.gd').read_text(encoding='utf-8')
            for weapon in (('KORVEN',) if rifle_only else ('VORAN', 'KORVEN')):
                # The mesh comparison must reuse the unchanged K20 controls.
                pose_profile = 'wrap' if profile == 'sculpt' else profile
                key = f'{weapon}_{pose_profile.upper()}'
                fields = [key] + [f'{key}_{role}_{control}'
                                  for role in ('PRIMARY','SUPPORT')
                                  for control in ('PALM','ROLL','THUMB_ROLL','ARM')]
                if weapon == 'KORVEN':
                    fields.append(key + '_SUPPORT_SADDLE')
                    if rifle_only:
                        fields.extend([key + '_SUPPORT_SWING', key + '_SUPPORT_PROXIMAL_TURN'])
                for field in fields:
                    if f'const {field}:=' not in table:
                        raise ValueError('Missing static control ' + field)
    stamp = datetime.datetime.now(datetime.timezone.utc).strftime('%Y%m%dT%H%M%S%fZ')
    folder = FAMILY / stamp
    # Charge only this study. Concurrent checks own their receipts and limits.
    # No extra scratch, compiler, archive or world allocation.
    # Keep the protected slot from admission to exit while sampling GPU
    # timings. A second profiling job must not slip in before process creation.
    with RuntimeSlot(ROOT, exclusive=guide) as slot:
        used = storage._subtree(FAMILY, reject_links=True)[0] if FAMILY.exists() else 0
        cap = ALLOWANCE + (6*K*K if mode in FITTING else 0)
        if mode in REVISION:
            cap += 12*K*K
        if mode in ALIGN:
            cap += 5*K*K
        # Joint review of wrist constraints and whole-hand contact only.
        if mode in ('alignment_check','pairs','replay','align'):
            cap += 2*K*K
        # Scoped, one-time increment for contact correction. Static
        # grip_check can draw on the same cumulative total as pairs.
        if contact_review:
            cap = ALLOWANCE + (6+12+5+2+1)*K*K
        if outline_review:
            index = outline_round(mode, profile)
            # One additional MiB confined to the two-view KORVEN stills.
            increment = (4 if profile in HAND_SHEETS else 3)*K*K
            # Left mesh only. One MiB for the first surface, two more
            # for both close-ups, two for the relief and neutral surface review,
            # and two for the thumb tip and palm definition stills.
            if profile == 'sculpt':
                increment += 7*K*K
            # 2026-12-30. Additional static KORVEN guide checks only.
            if guide:
                # Three more MiB for the thumb-root surface and its control
                # under the same authorization. Preserve all prior receipts.
                increment += (2+3)*K*K
            cap += increment
            spent = sum(storage._subtree(p.parent, reject_links=True)[0]
                        for p in FAMILY.glob('*/run.json')
                        if json.loads(p.read_bytes()).get('outline_review'))
            if spent + plan > increment:
                raise OSError('Static review increment exhausted. Retain all earlier evidence.')
        if used + plan > cap:
            raise OSError('Study report allowance exhausted. Retain all existing work.')
        with scan_session() as session:
            before = storage.usage(ROOT, session=session)
            limits = dict(storage.LIMITS, reports=before['reports'] - used + cap,
                          scratch=before['scratch'], compiler_cache=before['compiler_cache'])
            admission = storage.admit(ROOT, report_bytes=plan, scratch_bytes=0,
                                      world_bytes=0, limits=limits)
        storage.require_free_space(ROOT, plan)
        if contact_review and before_queue != static_sources(opposition, refined, rigid):
            raise RuntimeError('Static inputs changed while waiting for the protected check.')
        folder.mkdir(parents=True)
        script = 'still.gd' if mode in STILLS else 'study.gd'
        if mode in ORIGINAL:
            script = 'original_hands.gd'
        if mode in FITTING:
            script = 'fitted_review.gd'
        resource = ('res://authoring/hand_rig/workbench.gd' if mode in WORKBENCH
                    else 'res://authoring/ranged_weapons/' + script)
        args = [str(engine), '--path', str(ROOT), '--log-file', str(folder/'engine.log'),
                '--audio-driver', 'Dummy', '--max-fps', '60',
                *(['--windowed','--resolution','1280x720' if mode in FITTING or mode in ('voran','portrait','original','skeleton','overview') else '800x450'] if render else ['--headless']),
                '--script', resource, '--', '--temporary',
                '--check-evidence-dir='+str(folder), '--'+mode]
        if contact_review:
            args.append('--contact-static')
        if outline_review:
            args.append('--registered-static')
        if alternate:
            args.append('--alternate')
        if opposition:
            args.append('--opposition')
        if refined:
            args.append('--refined')
        if profile == 'contact':
            args.append('--contact-pose')
        if rigid:
            args.append('--rigid')
        if profile == 'candidate':
            args.append('--candidate')
        if rifle_only:
            args.append('--' + profile)
        if guide:
            args.append('--guide')
            if cage:
                args.append('--cage')
            elif narrow:
                args.append('--narrow')
        if shaft_preview:
            args.append('--shaft-preview')
        args.extend('--reference=' + str(p) for p in refs)
        receipt = dict(command=args, mode=mode, storage=admission, used=used,
                       sources={p.name:hashlib.sha256(p.read_bytes()).hexdigest()
                                for base in (HERE, HERE.parent/'hand_rig') for p in base.rglob('*') if p.suffix in ('.glb','.gd','.py','.wav')})
        if contact_review:
            receipt['contact_review'] = 'Static backstrap and finger contact'
            receipt['planned_bytes'] = plan
        if outline_review:
            receipt['outline_review'] = dict(round=index, limit=6, family_cap_bytes=cap,
                                             profile=profile, prior_bytes=spent, increment_cap_bytes=increment)
            if rifle_only:
                receipt['outline_review'].update(limit='cumulative bytes', scope='KORVEN static only')
                if guide:
                    receipt['outline_review']['profile'] = '3D guide / ' + ('narrow' if narrow else 'cage' if cage else 'palm')
            elif index == 7:
                receipt['outline_review'].update(limit=7, retry_of=FAILED_FRAME,
                    authorization='User approved native KORVEN still retry on 2026-12-30 within existing allowance')
        if contact_review:
            receipt['sources'].update(before_queue)
        if refs:
            receipt['reference_sha256'] = registered_hashes
        if mode in WORKBENCH or mode in FITTING:
            lab = HERE.parent/'lab_survivor'
            if mode in FITTING:
                for dep in ('survivor_controls/motion.gd', 'survivor_controls/thumb_fit.gd'):
                    receipt['sources'][dep] = hashlib.sha256((HERE.parent/dep).read_bytes()).hexdigest()
            grip = ROOT/'addons/addon_character_calibration/anatomy/grip.gdshader'
            for path in (lab/'survivor.glb', lab/'fitted.gd', lab/'construction.gd', grip):
                receipt['sources'][path.name] = hashlib.sha256(path.read_bytes()).hexdigest()
        if mode in ORIGINAL:
            anatomy = ROOT / 'addons/addon_character_calibration/anatomy'
            for path in (anatomy/'survivor.res', anatomy/'joint.gdshader', anatomy/'hatchet_hand.res', HERE.parent/'lab_survivor/survivor.glb'):
                receipt['sources'][path.name] = hashlib.sha256(path.read_bytes()).hexdigest()
        (folder/'.retain').write_text('Ranged study: preserve through visual review.\n')
        manifest = folder/'run.json'
        manifest.write_text(json.dumps(receipt,indent=2))
        result = receipt['result'] = dict(private_desktop=False, passed=False)
        start = time.monotonic()
        try:
            with (folder/'console.log').open('w',encoding='utf-8') as output:
                def launch_checked():
                    # The gate can be held by a profiler after admission.
                    if contact_review and before_queue != static_sources(opposition, refined, rigid):
                        raise RuntimeError('Static inputs changed at the protected launch gate.')
                    if refs and registered_hashes != [hashlib.sha256(p.read_bytes()).hexdigest() for p in refs]:
                        raise RuntimeError('Registered references changed at the protected launch gate.')
                    return godot_process.start(args, cwd=ROOT, stdout=output,
                                               stderr=subprocess.STDOUT,
                                               isolated_render=True if render else None)
                proc = slot.launch(launch_checked)
                try:
                    result['private_desktop'] = getattr(proc,'private_desktop',False) is True
                    if not result['private_desktop']:
                        raise RuntimeError('No private desktop')
                    wait_with_cost(proc, folder/'console.log', result)
                finally:
                    if proc.poll() is None:
                        proc.kill()
                        proc.wait()
                    proc.close()
            log = (folder/'console.log').read_text(encoding='utf-8',errors='replace')
            print('\n'.join(x for x in log.splitlines() if 'RANGED' in x or 'ERROR:' in x
                            or 'WARNING' in x and 'no matching reference' not in x)[:1100])
            result['passed'] = (result['exit_code']==0 and 'ERROR:' not in log and 'RANGED PASS' in log)
            if contact_review:
                after = static_sources(opposition, refined, rigid)
                changed = sorted(k for k in set(after) | set(before_queue) | set(receipt['sources'])
                                 if not (after.get(k) == before_queue.get(k) == receipt['sources'].get(k)))
                if refs and receipt['reference_sha256'] != [hashlib.sha256(p.read_bytes()).hexdigest() for p in refs]:
                    changed.append('registered PNGs')
                result['changed_sources'] = changed
                if changed:
                    result['passed'] = False
                    print('WARNING: source changed during static review', changed)
                if refined:
                    flags = [line for line in log.splitlines() if line.startswith('WARNING GLB strain ')]
                    result['strain_warnings'] = flags
                    result['strain_clear'] = result['passed'] and not flags and 'FIT reviewed both strain stages' in log
                    if 'FIT reviewed both strain stages' not in log:
                        result['passed'] = False
                if rigid:
                    rows = [line for line in log.splitlines() if line.startswith('FIT rigid ')]
                    models = 2 if rifle_only else 3
                    result['rigid_clear'] = len(rows) == 2*models and all(' pass=true' in x for x in rows)
                    result['index_diagnostics'] = log.count('INDEX centreline ') == models and log.count('INDEX row=') == 3*models
                    if not (result['rigid_clear'] and result['strain_clear'] and result['index_diagnostics']):
                        result['passed'] = False
                    if refs and log.count('FIT nail ') != (2 if rifle_only else 4):
                        print('WARNING: incomplete nail visibility measurements')
                        result['passed'] = False
                if profile == 'sculpt':
                    # The rigid comparison covers the original K20 control.
                    # Require the actual new surface on both models as well.
                    result['sculpt_checked'] = (log.count('SCULPT left vertices=2926 faces=5848') == 2
                                                and log.count('SCULPT pads_mm=') == 2)
                    if not result['sculpt_checked']:
                        result['passed'] = False
            if guide:
                sheet = folder / 'korven-guide.jpg'
                result['palm_checked'] = log.count('PALM vertices=11070 welded=10771 faces=21538') == (0 if cage else 2)
                control_frames = 2 if narrow or (refs and not cage) else 0
                result['guide_checked'] = (
                    result['palm_checked'] and log.count('GUIDE cost ') == 2 + control_frames
                    and log.count('GUIDE control frame ') == control_frames
                    and sheet.is_file() and 4 <= sheet.stat().st_size <= (245 if refs or narrow else 116)*K
                    and 'JPEG korven-guide ' in log and 'GUIDE thumb ' in log
                    and 'GUIDE fingers ' in log and 'IoU=' not in log
                    and log.count('FIT nail ') == 2)
                if refs or narrow:
                    eye = folder / 'korven-eye.jpg'
                    result['guide_comparison'] = (
                        eye.is_file() and 4 <= eye.stat().st_size <= 135*K
                        and 'JPEG korven-eye ' in log and (not refs or 'GUIDE reference and clay' in log)
                        and (not narrow or ('GUIDE thenar 3 sections and 3 rails' in log
                                            and log.count('THENAR local width rate=') == 2))
                        and log.count('FIT neutral left surface korven_holo-') == 2)
                    result['passed'] = result['passed'] and result['guide_comparison']
                result['passed'] = result['passed'] and result['guide_checked']
            if refs and not guide:
                if profile == 'rigid' or rifle_only:
                    solo = folder / 'korven-eye.jpg'
                    size = next((line.split('=',1)[1].split(' viewport=')[0] for line in log.splitlines()
                                 if line.startswith('FIT native KORVEN framebuffer=')), '')
                    result['native_frame_size'] = size
                    result['full_frame'] = (solo.is_file() and 4 <= solo.stat().st_size <= 410*K
                                            and bool(size) and f'JPEG korven-eye {size} ' in log)
                    if not result['full_frame']:
                        print('WARNING: missing full KORVEN player frame')
                        result['passed'] = False
                if profile == 'candidate':
                    handling = folder / 'korven-handling.jpg'
                    result['handling_sheet'] = (handling.is_file() and
                                                4 <= handling.stat().st_size <= 410*K and
                                                'JPEG korven-handling ' in log)
                    if not result['handling_sheet']:
                        print('WARNING: missing KORVEN handling sheet')
                        result['passed'] = False
                traces = [x for x in log.splitlines() if x.startswith('PAIR ') and 'IoU=' in x]
                expected = 6 if profile in HAND_SHEETS else 5 if rifle_only else 7
                if profile == 'sculpt':
                    expected += 3
                    result['palm_review'] = ((folder / 'palm-review.jpg').is_file()
                                             and (folder / 'thumb-review.jpg').is_file()
                                             and 'JPEG thumb-review ' in log
                                             and 'FIT neutral left surface korven_holo-eye' in log
                                             and 'FIT neutral left surface korven_holo-support' in log
                                             and 'JPEG palm-review ' in log)
                    if not result['palm_review']:
                        result['passed'] = False
                if profile in HAND_SHEETS:
                    result['whole_hand'] = (folder / 'whole-hand.jpg').is_file() and 'JPEG whole-hand ' in log
                    if not result['whole_hand']:
                        result['passed'] = False
                result['reference_match'] = result['passed'] and len(traces)==expected and all('WARNING' not in x for x in traces)
                if len(traces)!=expected or any('UNAVAILABLE' in x for x in traces):
                    print('WARNING: incomplete hand outline comparison')
                    result['passed'] = False
            if result['passed'] and mode == 'motion_review':
                from fitted_movie import encode
                result['passed'] = False
                encode(folder)
                result['passed'] = True
            if result['passed'] and mode in ('film','final'):
                from soundtrack import finish
                result['passed'] = False
                finish(folder)
                result['passed'] = True
        finally:
            result['seconds'] = time.monotonic()-start
            result['members'] = {p.name:p.stat().st_size for p in folder.iterdir() if p!=manifest}
            if sum(result['members'].values())+16384 > plan:
                result['passed'] = False
            manifest.write_text(json.dumps(receipt,indent=2))
            print(folder, 'private_desktop', result['private_desktop'], 'passed', result['passed'])
    return 0 if result['passed'] else 1


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('mode', choices=PLANS)
    parser.add_argument('--isolated-render', action='store_true')
    parser.add_argument('--guide', action='store_true',
                        help='Static left-hand 3D construction guide. No reference images needed.')
    parser.add_argument('--cage', action='store_true',
                        help='Render the unrefined K20 cage as a control with --guide.')
    parser.add_argument('--narrow', action='store_true',
                        help='Preview the narrower thumb base with six wrist-local 3D guides.')
    parser.add_argument('--contact-review', action='store_true',
                        help='Use the approved backstrap contact review allowance')
    parser.add_argument('--references', nargs=2, metavar=('VORAN', 'KORVEN'))
    parser.add_argument('--shaft-preview', action='store_true',
                        help='Use the static VORAN PowerGrip candidate in the contact review')
    parser.add_argument('--outline-review', nargs='?', const='baseline',
                        choices=('baseline', 'alternate', 'opposition', 'refined', 'contact', 'rigid', 'candidate') + RIFLE_PROFILES,
                        help='Static silhouette review. Seated checks only the two KORVEN models.')
    parser.add_argument('--alternate', action='store_true',
                        help='Select the second registered static fit instead of F66/K12')
    parser.add_argument('--opposition', action='store_true',
                        help='Use the static shared palm trial on the alternate fit')
    options = parser.parse_args()
    sys.exit(run(options.mode, options.isolated_render, options.references, options.contact_review,
                 options.shaft_preview, options.outline_review, options.alternate,
                 options.opposition, options.guide, options.cage, options.narrow))
