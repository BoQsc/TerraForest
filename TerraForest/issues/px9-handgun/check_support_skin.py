# SPDX-License-Identifier: 0BSD
"""Read-only thumb clearance and skin strain comparison; stdout only."""
from pathlib import Path
import json,sys
import bpy
from mathutils import Matrix
from mathutils.bvhtree import BVHTree
root=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(root/'addons/characters/runtime/px9/source'))
import author_px9_first_person as author
scene,human,item,solver,_=author.setup()
body=bpy.data.objects['Human_FP_Hands']
weights=[{body.vertex_groups[g.group].name:g.weight for g in v.groups} for v in body.data.vertices]
right={i for i,w in enumerate(weights) if sum(v for n,v in w.items() if n.startswith('RightHandThumb'))>.4}
left_tip={i for i,w in enumerate(weights) if sum(w.get('LeftHandThumb'+str(j),0) for j in (2,3))>.5}
left={i for i,w in enumerate(weights) if sum(v for n,v in w.items() if n.startswith('LeftHand'))>.95}
faces=[tuple(p.vertices) for p in body.data.polygons if all(i in right for i in p.vertices)]
for revision in ('02','08'):
    pose=json.loads((root/f'reports/px9_grip_review/support_contact03/authoring{revision}.json').read_text())
    for name,basis in pose['basis'].items():human.pose.bones[name].matrix_basis=Matrix(basis)
    bpy.context.view_layer.update()
    evaluated=body.evaluated_get(bpy.context.evaluated_depsgraph_get());mesh=evaluated.to_mesh()
    points=[v.co.copy() for v in mesh.vertices]
    surface=BVHTree.FromPolygons(points,faces)
    gaps=sorted(surface.find_nearest(points[i])[3]*1000 for i in left_tip)
    ratios=[]
    for edge in body.data.edges:
        a,b=edge.vertices
        if a not in left or b not in left:continue
        rest=(body.data.vertices[a].co-body.data.vertices[b].co).length
        if rest>.001:ratios.append((points[a]-points[b]).length/rest)
    print('SUPPORT_SKIN',revision,json.dumps({'thumb_min_gap_mm':gaps[0],
        'thumb_nearest_8_mean_mm':sum(gaps[:8])/8,'max_edge_ratio':max(ratios),
        'edges_over_1_6':sum(r>1.6 for r in ratios)}),flush=True)
    evaluated.to_mesh_clear()
