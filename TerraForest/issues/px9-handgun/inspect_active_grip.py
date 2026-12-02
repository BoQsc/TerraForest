# SPDX-License-Identifier: 0BSD
"""Read-only active preview joint inspection; stdout only, no captures."""
from pathlib import Path
import json,sys
import bpy
from mathutils import Matrix
root=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(root/'addons/characters/runtime/px9/source'))
import author_px9_first_person as author
scene,human,item,solver,_=author.setup()
pose=json.loads((root/'reports/px9_grip_review/sections_formation02/pose.json').read_text())
for name,basis in pose['basis'].items():human.pose.bones[name].matrix_basis=Matrix(basis)
bpy.context.view_layer.update()
inv=author.motion.idle_transform().inverted()
for side in ('Right','Left'):
    out={}
    for family in ('Thumb','Index','Middle','Ring','Pinky'):
        out[family]=[[round(x*1000,1) for x in inv@human.pose.bones[side+'Hand'+family+str(j)].head] for j in (1,2,3)]
        out[family].append([round(x*1000,1) for x in inv@human.pose.bones[side+'Hand'+family+'3'].tail])
    out['wrist']=[round(x*1000,1) for x in inv@human.pose.bones[side+'Hand'].head]
    print('ACTIVE_GRIP',side,json.dumps(out),flush=True)
