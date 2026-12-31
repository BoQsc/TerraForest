# SPDX-License-Identifier: 0BSD
"""Re-use the isolated approved trial and terrain dependencies. Never load a save."""
import datetime
import json
from pathlib import Path
import cemetery
import build as lab
from development_storage import ROOT, admit
from retained_artifacts import ordinary_ancestors
from run import parse_args
from run_godot_check import command_for, execute, places_library_bytes, loading_experiment_limits

PROJECT = lab.BASE / 'terrain/80067e135769fbfe1859'
SCRIPT = ROOT/'tests/places_hollow_yew.gd'
RECORD = ROOT/'addons/addon_places/next/hollow_yew/place.json'


def verify():
    ordinary_ancestors(PROJECT)
    source = cemetery.verify_project()
    pins = json.loads((ROOT/'issues/building-expansion/hollow_yew/terrain.json').read_bytes())['inputs']
    for path,sha in pins['files'].items():
        if lab.native.digest(PROJECT/path)!=sha:
            raise ValueError(path)
    if pins['prefab']!=source['prefab'] or lab.native.digest(SCRIPT.with_name('cemetery_terrain.gd'))!=pins['script']:
        raise ValueError('Survey source changed')
    return dict(prefab=pins['prefab'], fixture=PROJECT.name, script=lab.native.digest(SCRIPT), place=lab.native.digest(RECORD))


def run():
    record = verify()
    stamp = datetime.datetime.now(datetime.timezone.utc).strftime('%Y%m%dT%H%M%S%fZ')
    folder = ROOT/'reports/checks'/stamp
    engine = parse_args([])[0].godot
    cmd,_ = command_for(engine, 'places_hollow_yew', folder, [], headless=True)
    cmd[cmd.index('--path')+1] = str(PROJECT)
    cmd[cmd.index('--script')+1] = str(SCRIPT)
    size=places_library_bytes(cmd)
    if not size:
        raise ValueError('Unexpected mode')
    gate=admit(ROOT,report_bytes=size,world_bytes=0,limits=loading_experiment_limits(cmd))
    folder.mkdir(parents=True)
    (folder/'.retain').write_text('Places and Hollow Yew. Keep through review.\n')
    print(stamp,flush=True)
    result=execute(cmd,folder,120,'PLACES SURVEY COMPLETE')
    valid=verify()==record and (folder/'results.json').is_file()
    if valid:
        data=json.loads((folder/'results.json').read_bytes())
        valid=not data['failures'] and len(data['sites'])==12
        print('exceptions', [row['failed'] for row in data['sites']][:2])
    result['passed']=bool(result['passed'] and valid and result.get('private_desktop'))
    record.update(utc=stamp,command=cmd,admission=gate,engine=lab.native.digest(Path(engine)),result=result)
    lab.immutable(folder/'run.json',json.dumps(record,indent=2).encode())
    print(result['passed'],result.get('diagnostics',[])[:2])
    return result['passed']


if __name__=='__main__':
    raise SystemExit(0 if run() else 1)
