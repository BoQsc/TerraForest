# SPDX-License-Identifier: 0BSD
"""Private in-memory actor checks. Keep pinned receipts through the world review."""
import argparse
import datetime
import hashlib
import json
import re
from pathlib import Path
import subprocess
import time

import development_storage as storage
import godot_process
import run_godot_check as checks
from runtime_slot import RuntimeSlot
from storage_scan_session import scan_session

ROOT = Path(__file__).resolve().parents[1]
FAMILY = ROOT / 'reports/zombie_a_world'
CAP = 6 * 1024**2  # 2026-12-30, includes rejected attempts. No scratch, worlds or builds.


BAKER = 'tools/bake_zombie_a.gd'
PACKAGE = 'addons/characters/runtime/assets/ZombieA.res'
IMPORT = re.compile(r"""(?:\bextends\s+|\b(?:preload|load)\s*\(\s*|#include\s+)["']([^"']+)["']""")

def recipe():
    """Follow the baker's source graph, stopping at the world and library interfaces."""
    paths, todo = set(), [ROOT / BAKER]
    while todo:
        path = todo.pop().resolve(strict=True)
        key = path.relative_to(ROOT).as_posix()
        if key in paths:
            continue
        if key == PACKAGE:
            raise RuntimeError('The Zombie A bake depends on its own output')
        paths.add(key)
        if path.suffix not in ('.gd', '.gdshader', '.gdshaderinc'):
            continue
        # The world ABI supplies PARTS and the reference playback speed.
        # Its inherited R4 art and resident lifecycle are not A's source.
        if key == 'addons/characters/runtime/zombie.gd':
            continue
        text = path.read_text(encoding='utf-8-sig')
        if key == 'addons/addon_character_calibration/mannequin.gd':
            # Human uses survivor_path(). Follow CURRENT, never a local study bake.
            selector = re.search(r'(?m)^const\s+CURRENT\s*:?=\s*preload\("([^"]+)"\)\.PATH\s*$', text)
            if not selector:
                raise ValueError(f'Cannot resolve the production survivor package in {key}')
            ref = selector[1]
            package_script = (ROOT / ref[6:] if ref.startswith('res://') else path.parent / ref).resolve(strict=True)
            source = package_script.read_text(encoding='utf-8-sig')
            asset = re.search(r'(?m)^const\s+PATH\s*:?=\s*"(res://[^"]+\.res)"\s*$', source)
            if not asset:
                raise ValueError(f'Cannot resolve the production survivor library in {ref}')
            todo.extend((package_script, ROOT / asset[1][6:]))
            continue
        refs = IMPORT.findall(text)
        for ref in refs:
            todo.append(ROOT / ref[6:] if ref.startswith('res://') else path.parent / ref)
    return sorted(paths)


def fingerprint(inputs, hashes):
    digest = hashlib.sha256()
    for name in inputs:
        digest.update((name + '\0' + hashes[name] + '\n').encode())
    return digest.hexdigest()


def run(mode):
    render = mode in ('baseline', 'trial', 'world', 'review')
    plan = (730 if mode == 'review' else 256 if mode == 'legacy' else 64)*1024
    script, marker = {
        'runtime': ('character_runtime', 'CHARACTER_RUNTIME_OK'),
        'legacy': ('zombie_drag_walk', 'ZOMBIE_DRAG_WALK checks='),
    }.get(mode, ('zombie_a_world', 'ZOMBIE_A PASS'))
    script_path = BAKER if mode == 'bake' else 'tests/'+script+'.gd'
    engine = Path(checks.parse_args([])[0].godot).resolve(strict=True)
    with RuntimeSlot(ROOT, exclusive=render) as slot:
        inputs = recipe()
        with scan_session() as session:
            usage = storage.usage(ROOT, session=session)
            used = storage._subtree(FAMILY, reject_links=True)[0] if FAMILY.exists() else 0
            if used + plan > CAP:
                raise RuntimeError('Zombie A check allowance exhausted')
            limits = dict(storage.LIMITS, reports=usage['reports']-used+CAP,
                          scratch=usage['scratch'], compiler_cache=usage['compiler_cache'])
            admission = storage.admit(ROOT, report_bytes=plan, scratch_bytes=0,
                                      world_bytes=0, limits=limits)
        stamp = datetime.datetime.now(datetime.timezone.utc).strftime('%Y%m%dT%H%M%S%fZ')
        out = FAMILY/stamp
        out.mkdir(parents=True)
        args = [str(engine), '--path', str(ROOT), '--audio-driver', 'Dummy',
                '--log-file', str(out/'engine.log'),
                *(['--windowed','--resolution','960x540','--disable-vsync'] if render else ['--headless']),
                '--script', 'res://'+script_path, '--', '--temporary', '--evidence='+str(out),
                '--check-evidence-dir='+str(out), '--'+mode]
        (out/'.retain').write_text('Keep through Zombie A world review. Archive by receipt only.\n')
        result = dict(private_desktop=False, passed=False)
        receipt = dict(command=args, mode=mode, storage=admission, result=result)
        def hashes():
            paths = inputs + [script_path,'tools/check_zombie_a.py',
                     'addons/player_runtime/corpse_loot.gd','addons/player_runtime/session_menu.gd',
                     'addons/characters/runtime/zombie_a.gd','addons/characters/runtime/zombie_sleeper.gd',
                     'addons/characters/runtime/zombie_world.gd','addons/characters/runtime/zombie.gd',
                     'addons/characters/runtime/zombie_population.gd','addons/characters/runtime/zombie_style.gd',
                     'addons/characters/runtime/assets/Zombie.r4.glb',PACKAGE,
                     'addons/player_runtime/developer_spawn.gd','addons/addon_game_session/session_creatures.gd',
                     'addons/addon_character_calibration/infected/lab_actor.gd']
            return {p:hashlib.sha256((ROOT/p).read_bytes()).hexdigest() for p in sorted(set(paths))
                    if p != PACKAGE or (ROOT/p).is_file()}
        before = receipt['sources'] = hashes()
        receipt['recipe'] = inputs
        args.append('--zombie-a-input='+fingerprint(inputs, before))
        manifest = out/'run.json'
        manifest.write_text(json.dumps(receipt,indent=2))
        print(out,flush=True)
        start = time.monotonic()
        try:
            with (out/'console.log').open('w',encoding='utf-8') as log:
                proc = slot.launch(lambda: godot_process.start(args,cwd=ROOT,stdout=log,
                                   stderr=subprocess.STDOUT,isolated_render=True if render else None))
                try:
                    launched = time.monotonic()
                    result['queue_seconds'] = launched - start
                    result['private_desktop'] = getattr(proc,'private_desktop',False) is True
                    if not result['private_desktop']:
                        raise RuntimeError('Private desktop required')
                    while proc.poll() is None:
                        if time.monotonic()-launched > 160 or 'SCRIPT ERROR:' in (out/'console.log').read_text(errors='replace'):
                            break
                        time.sleep(.15)
                finally:
                    if proc.poll() is None:
                        proc.kill()
                    result['exit_code'] = proc.wait(timeout=10)
                    proc.close()
            log = (out/'console.log').read_text(encoding='utf-8',errors='replace')
            after = hashes()
            result['package_sha256'] = after.get(PACKAGE)
            result['changed'] = [p for p in set(before)|set(after) if before.get(p)!=after.get(p)
                                 and not (mode=='bake' and p == PACKAGE)]
            result['passed'] = (result['exit_code']==0 and 'ERROR:' not in log and marker in log
                                and not result['changed'])
            print('\n'.join(s for s in log.splitlines() if s.startswith(('ZOMBIE_A','ERROR','SCRIPT ERROR','WARNING','METRICS')))[:1100])
        finally:
            result['seconds'] = time.monotonic()-start
            result['members'] = {p.name:p.stat().st_size for p in out.iterdir() if p!=manifest}
            if sum(result['members'].values())+len(json.dumps(receipt,indent=2).encode())+512 > plan:
                result['passed'] = False
            manifest.write_text(json.dumps(receipt,indent=2))
            print('private_desktop',result['private_desktop'],'passed',result['passed'])
    return 0 if result['passed'] else 1


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('mode', choices=['inspect','bake','baseline','trial','world','review','verify','runtime','legacy','rules','sync'])
    mode = parser.parse_args().mode
    for step in (['bake', 'verify', 'runtime', 'legacy'] if mode == 'sync' else [mode]):
        if run(step):
            raise SystemExit(1)
