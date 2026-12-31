# SPDX-License-Identifier: 0BSD
"""Cold-retain verified source-free bake packages, keeping two ordinary ready."""
import json
from pathlib import Path
from development_storage import admit
from maintain_performance_artifacts import no_game_processes, owned_lease
from retained_artifacts import Store, archive, retire, digest, confined
from run import ROOT
from storage_operations import unpinned, regular


def candidates(root=ROOT):
    base=root/'.build/render_bake_package'
    ready=[]
    if not base.exists() or not unpinned(base, root):
        return []
    for path in sorted(base.glob('*/receipt.json'),key=lambda p:p.stat().st_mtime_ns):
        if not unpinned(path.parent, root):
            continue
        confined(path,root)
        regular(path)
        value=json.loads(path.read_text())
        if value.get('schema')!=1 or value.get('family')!='render_bake_package' or not value.get('completed'):
            continue
        if any((path.parent/pin).exists() for pin in ('.retain','RETAIN_READY','package.archive.json')):
            continue
        members=value.get('files',{})
        if not members or not set(members)<={'project.godot','probe.gd','runtime.pck','child.engine.log'}:
            raise ValueError('Unknown package receipt members: '+str(path))
        for name,checksum in members.items():
            target=confined(path.parent/name,base)
            regular(target)
            if digest(target)!=checksum:raise ValueError('Changed package retained: '+str(target))
        ready.append((path,members))
    return ready[:-2]


def maintain():
    selected=candidates()
    if not selected:return {'archived':[]}
    admit(ROOT,report_bytes=64*1024,world_bytes=0)
    no_game_processes()
    result=[]
    with owned_lease(ROOT/'reports/retained_artifacts/writer',ROOT):
        store=Store(ROOT/'reports/retained_artifacts/chunks')
        for path,members in selected:
            manifest=path.parent/'package.archive.json'
            record=archive(path.parent,list(members),manifest,store,{'kind':'completed-source-free-render-bake-package','receipt_sha256':digest(path)})
            if not unpinned(path.parent, ROOT) or any(row['sha256'] != members[row['path']] for row in record['files']):
                raise ValueError('Changed or pinned package retained')
            result.append({'manifest':str(manifest),'retired_bytes':retire(record,store,path.parent)})
    return {'archived':result}


if __name__=='__main__':
    print(json.dumps(maintain(),indent=2))
