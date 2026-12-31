# SPDX-License-Identifier: 0BSD
"""Clyoan package and saved-world checks. Private desktop, bounded receipts."""
import argparse
import datetime
import hashlib
import json
from pathlib import Path
import subprocess
import sys

from check import ROOT, RuntimeSlot, checks, godot_process, scan_session, storage, wait_with_cost

MIB = 1024**2
BUDGET = 16*MIB
TEMP = 12*MIB
TESTS = ('drop_key_standard', 'universal_item_drop', 'physical_item_drops', 'runtime_action_log')
MODES = ('bake', 'baseline', 'world', 'cost', 'gates', 'switch', 'switch-depth', 'switch-phases', 'switch-catalog', 'actions', *TESTS)


def used(path):
    return storage._subtree(path, reject_links=True)[0] if path.exists() else 0


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def check_messages(lines):
    # Compare the console with the exact on-screen text in input order,
    # including consecutive switches to the same weapon.
    messages = []
    expected = None
    for line in lines.splitlines():
        if line.startswith("WEAPON save="):
            messages.clear()
        if line.startswith("PLAYER_ACTION "):
            entry = json.loads(line.removeprefix("PLAYER_ACTION "))
            if entry["event"] == "game.message":
                messages.append(entry["details"]["text"])
        if line.startswith("MESSAGES "):
            expected = line
    digest = hashlib.sha256("\n".join(messages).encode()).hexdigest()
    return bool(messages) and expected == f"MESSAGES {len(messages)} {digest}"


def run(mode, render, rifle=False):
    weapon = 'korven' if rifle else 'voran'
    family = ROOT/'reports'/(weapon+'_game')
    scratch = ROOT/'.build'/(weapon+'_game')
    dest = ROOT/'addons/addon_clyoan_weapons'/(weapon+'.scn')
    if mode not in TESTS and not render:
        raise ValueError('Use --isolated-render for graphics and texture checks')
    config, _ = checks.parse_args([])
    engine = Path(config.godot).resolve(strict=True)
    # The switch probes compress the complete trace in memory before writing.
    plan = (2200 if mode=='world' else 128 if mode.startswith('switch') or mode=='runtime_action_log' else 400)*1024
    build = mode == 'bake'
    source = ROOT/'authoring/ranged_weapons'
    stamp = datetime.datetime.now(datetime.timezone.utc).strftime('%Y%m%dT%H%M%S%fZ')
    with RuntimeSlot(ROOT, exclusive=True) as slot:
        current = used(family)
        if current+plan>BUDGET or used(scratch)+(TEMP if build else 0)>TEMP:
            raise OSError(weapon+' task allowance exhausted')
        with scan_session() as session:
            size = storage.usage(ROOT, session=session)
            limits = dict(storage.LIMITS, reports=size['reports']-current+BUDGET,
                          scratch=size['scratch']-used(scratch)+TEMP)
            admission = storage.admit(ROOT, report_bytes=plan, scratch_bytes=TEMP if build else 0,
                                      world_bytes=0, limits=limits)
        folder = family/stamp
        script = ('tests/'+mode if mode in TESTS else 'authoring/ranged_weapons/'+
                  ('bake_pistol' if build else 'play_rifle' if rifle else 'play_pistol'))
        cmd = [str(engine),'--path',str(ROOT),'--log-file',str(folder/'engine.log'),
               '--audio-driver','Dummy','--max-fps','120']
        cmd += ['--windowed','--resolution','1280x720'] if render else ['--headless']
        cmd += ['--script','res://'+script+'.gd','--','--temporary','--check-evidence-dir='+str(folder)]
        if mode == 'drop_key_standard':
            cmd += ['--no-captures']
        if mode not in TESTS:
            cmd += ['--weapon-check='+mode]
        stage = scratch/dest.name
        if build:
            scratch.mkdir(parents=True, exist_ok=True)
            cmd += ['--output='+str(stage), '--weapon='+weapon]
        inputs = [ROOT/(script+'.gd'), Path(__file__)]
        if mode == 'runtime_action_log':
            inputs.append(ROOT/'addons/world_runtime/action_log.gd')
        elif build:
            inputs += [source/('KORVEN_K20_Iron.scn' if rifle else 'VORAN_Motion.scn'),
                       source/'weapon_hand_assembly.gd', source/'korven_bake.gd',
                       source/'reload_action.gd', source/'weapon_hands.json']
        else:
            inputs += [ROOT/'demo/world.gd', source/'play_pistol.gd',
                       ROOT/'addons/player_runtime/combat_world.gd', ROOT/'addons/player_runtime/player_hud.gd',
                       ROOT/'addons/player_runtime/first_person_parts.gd',ROOT/'addons/characters/runtime/muzzle_flash.gd',
                       ROOT/'addons/addon_character_calibration/anatomy/presentation.res',
                       *dest.parent.glob('*.gd'), dest]
            inputs += [ROOT/'addons/player_runtime'/name for name in ('tool_view.gd','player_view.gd','first_person_view.gd','inventory_slot.gd','presentation_cache.gd','developer_hud.gd')]
            if mode.startswith('switch'):
                inputs += [ROOT/part for part in ('addons/structures/construction_palette.gd',
                           'addons/structures/model_tool.gd','addons/world_runtime/action_log.gd',
                           'addons/addon_player_hud/toolbelt.gd','addons/player_runtime/session_menu.gd')]
            if rifle or mode.startswith('switch'):
                inputs.append(dest.with_name('voran.scn' if rifle else 'korven.scn'))
        sources = {str(p.relative_to(ROOT)):sha(p) for p in inputs if p.is_file()}
        result = dict(private_desktop=False, passed=False)
        receipt = dict(command=cmd, weapon=weapon, mode=mode, engine=sha(engine), sources=sources,
                       storage=admission, result=result)
        folder.mkdir(parents=True)
        print('Started',mode,stamp,flush=True)
        manifest = folder/'run.json'
        manifest.write_text(json.dumps(receipt,indent=2))
        (folder/'.retain').write_text(weapon.upper()+' saved-world and cost review. Retain until comparison sign-off.\n')
        try:
            with (folder/'console.log').open('w', encoding='utf-8') as log:
                proc = slot.launch(lambda: godot_process.start(cmd, cwd=ROOT, stdout=log,
                                   stderr=subprocess.STDOUT, isolated_render=render))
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
                ('WEAPON ', 'METRIC ', 'SCRIPT ERROR:', 'ERROR:', 'SHADER ERROR:', 'FAIL ')))[:1800])
            ok = result.get('exit_code')==0 and 'ERROR:' not in lines and 'leaked at exit' not in lines
            marker = mode.upper()+' checks=' if mode in TESTS else 'WEAPON PASS '+mode
            if mode == 'runtime_action_log':
                marker = 'RUNTIME_ACTION_LOG assertions='
            ok &= marker in lines
            if mode in ('switch', 'switch-depth'):
                result['ordered_messages'] = check_messages(lines)
                ok &= result['ordered_messages']
            ok &= all(sha(ROOT/p)==v for p,v in sources.items())
            if build and ok and 0 < stage.stat().st_size <= TEMP:
                result['published'] = sha(stage)
                dest.parent.mkdir(parents=True,exist_ok=True)
                stage.replace(dest)
            result['passed'] = ok and (not build or 'published' in result)
        finally:
            if build and stage.is_file():
                result['rejected_stage'] = sha(stage)
                stage.unlink()
            result['members'] = {p.name:p.stat().st_size for p in folder.iterdir() if p!=manifest}
            if sum(result['members'].values())+16384>plan:
                result['passed'] = False
            receipt['runtime_slot'] = slot.stats
            manifest.write_text(json.dumps(receipt,indent=2))
    if mode in ('baseline','gates','cost','switch','switch-depth','switch-phases','switch-catalog') and not slot.stats.get('qualified'):
        result['passed'] = False
    manifest.write_text(json.dumps(receipt,indent=2))
    print('Finished',mode,stamp,result['passed'],flush=True)
    return result['passed']


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('mode', choices=MODES)
    parser.add_argument('--isolated-render',action='store_true')
    parser.add_argument('--korven',action='store_true',help='Use the KORVEN rifle and its separate allowance')
    args = parser.parse_args()
    sys.exit(0 if run(args.mode,args.isolated_render,args.korven) else 1)
