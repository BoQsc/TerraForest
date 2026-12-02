# SPDX-License-Identifier: 0BSD
import sys,json
from pathlib import Path
import bpy
from mathutils import Matrix
root=Path.cwd()/'TerraForest';sys.path.insert(0,str(root/'addons/characters/runtime/px9/source'))
import author_px9_first_person as a
s,h,item,solver,_=a.setup();p=json.loads((root/'reports/px9_grip_review/projected_fit07/pose.json').read_text());item.matrix_world=Matrix(p['fit']['Right']['station']).inverted()
for n,m in p['basis'].items():h.pose.bones[n].matrix_basis=Matrix(m)
bpy.context.view_layer.update();inv=a.motion.idle_transform().inverted()
for side in ('Right','Left'):
 for fam in ('Thumb','Index','Middle','Ring','Pinky'):
  print(side+fam,json.dumps([[round(x*1000,2) for x in inv@v] for j in (1,2,3) for v in (h.pose.bones[side+'Hand'+fam+str(j)].head,h.pose.bones[side+'Hand'+fam+str(j)].tail)]))
