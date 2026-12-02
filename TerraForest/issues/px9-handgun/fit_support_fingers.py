# SPDX-License-Identifier: 0BSD
"""Fit the remaining support-finger contacts against the actual unchanged skin.

Uses the admitted support_contact03 review allocation. Bounded rigid joint
rotations only; no mesh deformation, bone scaling, animation or rest edits.
"""
from pathlib import Path
import json,sys,math
import bpy
from mathutils import Matrix,Quaternion,Vector
from mathutils.bvhtree import BVHTree
ROOT=Path(__file__).resolve().parents[2];OUT=ROOT/'reports/px9_grip_review/support_contact03'
sys.path[:0]=[str(ROOT/'addons/characters/runtime/px9/source'),str(Path(__file__).parent)]
import author_px9_first_person as author
from audit_grip_pose import audit,probe
scene,human,item,solver,_=author.setup()
prior=json.loads((OUT/'authoring07.json').read_text())
for name,basis in prior['basis'].items():human.pose.bones[name].matrix_basis=Matrix(basis)
bpy.context.view_layer.update();weapon=author.motion.idle_transform()
item.matrix_world=(weapon.inverted()@human.pose.bones['RightHand'].matrix).inverted()
body=bpy.data.objects['Human_FP_Hands']
weights=[{body.vertex_groups[g.group].name:g.weight for g in v.groups} for v in body.data.vertices]
points,faces=probe.evaluated_mesh(body,Matrix.Identity(4))
def region(prefix):return {i for i,w in enumerate(weights) if sum(v for n,v in w.items() if n.startswith(prefix))>=.5}
def subset(ids):return [f for f in faces if all(i in ids for i in f)]
right_faces=subset(region('RightHand'));right=BVHTree.FromPolygons(points,right_faces,all_triangles=True)
gun_points=[];gun_faces=[]
for name in author.PARTS:
    if name=='EjectedCase':continue
    pp,ff=probe.evaluated_mesh(bpy.data.objects[name],Matrix.Identity(4));offset=len(gun_points)
    gun_points.extend(pp);gun_faces.extend(tuple(i+offset for i in f) for f in ff)
gun=BVHTree.FromPolygons(gun_points,gun_faces,all_triangles=True)
results={}
for family in ('Index','Ring'):
    ids=region('LeftHand'+family);selected=subset(ids)
    others=[f for f in subset(region('LeftHand')) if not any(i in ids for i in f)]
    bones=[human.pose.bones[f'LeftHand{family}{j}'] for j in (1,2,3)]
    original=[b.rotation_quaternion.copy() for b in bones]
    edges=[(e.vertices[0],e.vertices[1],(body.data.vertices[e.vertices[0]].co-body.data.vertices[e.vertices[1]].co).length)
        for e in body.data.edges if any(i in ids for i in e.vertices)]
    def evaluate(values):
        for bone,q,angle in zip(bones,original,values):bone.rotation_quaternion=q@Quaternion((1,0,0),math.radians(angle))
        bpy.context.view_layer.update();pp,_=probe.evaluated_mesh(body,Matrix.Identity(4))
        skin=BVHTree.FromPolygons(pp,selected,all_triangles=True)
        other=BVHTree.FromPolygons(pp,others,all_triangles=True)
        contacts=len(skin.overlap(right))+len(skin.overlap(gun))+len(skin.overlap(other))
        strain=sum(max(0,(pp[a]-pp[b]).length/length-2.39)**2 for a,b,length in edges if length>.001)
        return contacts*1000+strain*1000+sum(v*v*.1 for v in values),contacts
    values=[0.,0.,0.];initial=evaluate(values);best=initial
    for step in (10,5,2):
        for sweep in range(3):
            improved=False
            for axis in range(3):
                for sign in (-1,1):
                    trial=list(values);trial[axis]=max(-20,min(20,trial[axis]+sign*step))
                    score=evaluate(trial)
                    if score[0]<best[0]:values,best,improved=trial,score,True
            if not improved:break
    evaluate(values)
    results[family]={'joint_delta_degrees':values,'initial':initial,'final':best}
    print('FINGER_SECTION_FIT',family,json.dumps(results[family]),flush=True)
conversion=Matrix(((1,0,0,0),(0,0,1,0),(0,-1,0,0),(0,0,0,1)))
data=json.loads((OUT/'poses07.json').read_text())
data['candidate']={b.name:[list(row) for row in conversion@b.matrix] for b in human.pose.bones
    if b.name.startswith(('RightArm','RightForeArm','RightHand','LeftArm','LeftForeArm','LeftHand'))}
data['provenance']='CC0-1.0 original TerraForest AI-assisted support_contact08 static pose. Recipe issues/px9-handgun/close_support_grip.py --variant=7 followed by fit_support_fingers.py. Existing supplied CC0 rig/skin and helper provenance unchanged; no mesh or animation edits.'
(OUT/'poses08.json').write_text(json.dumps(data,separators=(',',':')))
record={'basis':{b.name:[list(row) for row in b.matrix_basis] for b in human.pose.bones},
    'rest_unchanged':solver.rest_unchanged(),'fit':results,'audit':audit(human,item)}
(OUT/'authoring08.json').write_text(json.dumps(record,separators=(',',':')))
print('CONTACT08_AUDIT',json.dumps(record['audit']),flush=True)
