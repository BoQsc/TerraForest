# SPDX-License-Identifier: 0BSD
"""Whole support-section revision on the unmodified skin; static preview only.

Run inside Blender after report admission. Writes two small pose JSON records
inside the caller's 512 KiB review allocation; no blend/animation/mesh is saved.
"""
from pathlib import Path
import json,sys,math
import bpy
from mathutils import Matrix,Vector,Quaternion
ROOT=Path(__file__).resolve().parents[2]
OUT=ROOT/'reports/px9_grip_review/support_contact03'
variant=next((int(x.split('=')[1]) for x in sys.argv if x.startswith('--variant=')),3)
assert variant in (2,3,4,5,6,7)
sys.path[:0]=[str(ROOT/'addons/characters/runtime/px9/source'),str(Path(__file__).parent)]
import author_px9_first_person as author
from audit_grip_pose import audit
scene,human,item,solver,_=author.setup()
prior=json.loads((ROOT/'reports/px9_grip_review/sections_formation02/pose.json').read_text())
for name,basis in prior['basis'].items():human.pose.bones[name].matrix_basis=Matrix(basis)
bpy.context.view_layer.update()
weapon=author.motion.idle_transform()
right=weapon.inverted()@human.pose.bones['RightHand'].matrix
item.matrix_world=right.inverted()
left=weapon.inverted()@human.pose.bones['LeftHand'].matrix
left=Matrix.LocRotScale(left.translation+Vector({2:(0,0,0),3:(-.008,-.027,.028),4:(.006,-.005,.006),5:(-.003,0,-.012),6:(-.004,-.005,0),7:(-.004,-.005,-.006)}[variant]),
    Quaternion((0,1,0),math.radians(25 if variant==3 else 0))@left.to_quaternion(),Vector((1,1,1)))
target=weapon@left
solver.solve_arm('Left',target,pole=author.motion.arm_pole('Left',target,human.data.bones['LeftForeArm'].length))
for i,family in enumerate(('Index','Middle','Ring','Pinky')):
    for j,degrees in ((2,35+i*3),(3,20+i*3)):
        if variant==3:human.pose.bones[f'LeftHand{family}{j}'].rotation_quaternion=Quaternion((1,0,0),math.radians(-degrees))
bpy.context.view_layer.update()
thumbs={'Right':[(-.004,-.127,-.007),(-.027,-.095,-.007),(-.031,-.068,-.009)],
        'Left':[(-.038,-.107,-.019),(-.035,-.069,-.018),(-.035,-.042,-.018)]}
if variant==4:thumbs={'Left':[(-.041,-.100,-.021),(-.039,-.060,-.010),(-.038,-.033,-.012)]}
if variant==2:thumbs={}
if variant in (5,6,7):
    thumbs={}
    # Raise and oppose the thumb as one chain while seating the support
    # fingers below the primary wrap; directions respect unchanged lengths.
    directions=((.4,.1,.91),(.1,.94,.33),(.02,1,0)) if variant==5 else ((.2,.82,.54),(.56,.75,.35),(.05,1,.05))
    if variant==7:directions=((.2,.78,.59),(.44,.63,.64),(.05,1,0))
    for j,direction in enumerate(directions,1):
        solver.orient_finger_segment('Left','Thumb',j,weapon.to_3x3()@Vector(direction),space='ARMATURE')
        bpy.context.view_layer.update()
for side,ends in thumbs.items():
    for j,end in enumerate(ends,1):
        head=human.pose.bones[f'{side}HandThumb{j}'].head.copy()
        solver.orient_finger_segment(side,'Thumb',j,(weapon@Vector(end))-head,space='ARMATURE')
        bpy.context.view_layer.update()
conversion=Matrix(((1,0,0,0),(0,0,1,0),(0,-1,0,0),(0,0,0,1)))
data=json.loads((ROOT/'addons/characters/runtime/assets/px9_grip_preview.json').read_text())
data['candidate']={b.name:[list(row) for row in conversion@b.matrix] for b in human.pose.bones
    if b.name.startswith(('RightArm','RightForeArm','RightHand','LeftArm','LeftForeArm','LeftHand'))}
data['provenance']=f'CC0-1.0 original TerraForest AI-assisted static support_contact0{variant} pose; unchanged supplied CC0 Eclipse/Human mesh and rest rig. Recipe issues/px9-handgun/close_support_grip.py --variant={variant}. Prior formation02 and helper provenance retained in grip review. No animation/mesh edits.'
suffix='' if variant==3 else f'{variant:02}'
(OUT/f'poses{suffix}.json').write_text(json.dumps(data,separators=(',',':')))
record={'basis':{b.name:[list(row) for row in b.matrix_basis] for b in human.pose.bones},
    'rest_unchanged':solver.rest_unchanged(),'mesh':'Original source skin, no seam merge or smoothing',
    'audit':audit(human,item)}
(OUT/f'authoring{suffix}.json').write_text(json.dumps(record,separators=(',',':')))
print('SUPPORT_CONTACT03',json.dumps(record['audit']),flush=True)
