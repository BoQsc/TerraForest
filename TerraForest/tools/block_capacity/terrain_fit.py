# SPDX-License-Identifier: 0BSD
"""Isolated metric check using the reviewed block extensions and the real terrain core."""
import datetime
import json
from pathlib import Path
import cemetery as site
import build as lab
from development_storage import ROOT, admit
from retained_artifacts import ordinary_ancestors
from run import parse_args
from run_godot_check import command_for, execute, cemetery_terrain_bytes, loading_experiment_limits

SCRIPT = ROOT/"tests/cemetery_terrain.gd"


def run():
    record = site.verify_project()
    files = {path:(site.PROJECT/path).read_bytes() for path in record['files']
             if 'prefabs/' not in path}
    files['cemetery_review.gd'] = site.SCRIPT.read_bytes()
    for path in ('volumetric_terrain/terrain_core.gdextension','volumetric_terrain/bin/terrain_core.windows.x86_64.dll',
                 'world_runtime/world_runtime.gdextension','world_runtime/bin/world_runtime.windows.template_debug.x86_64.dll',
                 'volumetric_terrain/mesh_codec.gd'):
        key = 'addons/'+path
        files[key] = (ROOT/key).read_bytes()
        if path.endswith('.gdextension'):
            files['.godot/extension_list.cfg'] += ('res://'+key+'\n').encode()
    manifest = {k:lab.sha(v) for k,v in files.items()}
    fid = lab.sha(json.dumps(manifest,sort_keys=True).encode())[:20]
    project = lab.BASE/'terrain'/fid
    ordinary_ancestors(project)
    owner = project.with_suffix('.json')
    if not owner.exists() and len(list(project.parent.glob('*.json'))) >= 2:
        raise ValueError('Two owned check projects already exist')
    stamp = datetime.datetime.now(datetime.timezone.utc).strftime('%Y%m%dT%H%M%S%fZ')
    folder = ROOT/'reports/checks'/stamp
    engine = parse_args([])[0].godot
    cmd,_ = command_for(engine, 'cemetery_terrain', folder, [], headless=True)
    cmd[cmd.index('--path')+1] = str(project)
    cmd[cmd.index('--script')+1] = str(SCRIPT)
    size = cemetery_terrain_bytes(cmd)
    if not size:
        raise ValueError('Not a temporary terrain check')
    needed = 2*lab.MIB + sum(len(v) for k,v in files.items() if not (project/k).is_file())
    gate = admit(ROOT,report_bytes=size,scratch_bytes=needed,world_bytes=0,limits=loading_experiment_limits(cmd))
    for k,data in files.items():
        lab.immutable(project/k,data)
    lab.immutable(owner,json.dumps(dict(build=record['build'],files=manifest),indent=2).encode())
    folder.mkdir(parents=True)
    (folder/'.retain').write_text('Hollow Yew terrain survey. Keep until integration decision.\n')
    print('Terrain project',fid,'check',stamp,flush=True)
    sha = lab.native.digest(SCRIPT)
    result = execute(cmd,folder,120,'SURVEY COMPLETE')
    valid = (sha==lab.native.digest(SCRIPT) and site.verify_project()==record and
             all(lab.native.digest(project/k)==h for k,h in manifest.items()) and (folder/'results.json').is_file())
    if valid:
        data = json.loads((folder/'results.json').read_bytes())
        valid = not data['failures'] and len(data['sites']) >= 2
        print([(r.get('origin'),r.get('failed')) for r in data['sites']])
    result['passed'] = bool(result['passed'] and result.get('private_desktop') and valid)
    receipt = dict(utc=stamp,command=cmd,engine=lab.native.digest(Path(engine)),fixture=fid,files=manifest,
                   prefab=record['prefab'],script=sha,admission=gate,result=result)
    lab.immutable(folder/'run.json',json.dumps(receipt,indent=2).encode())
    print('Survey executed:',result['passed'],result.get('diagnostics',[])[:2])
    return result['passed']


if __name__ == '__main__':
    raise SystemExit(0 if run() else 1)
