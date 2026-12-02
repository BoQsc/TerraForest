# SPDX-License-Identifier: 0BSD
"""Static, landmark-directed Eclipse grasp study. Never export animations.

512 KiB reports: four 900x850 JPEGs, pose/fit/audit JSON, log and exact recipe.
Zero worlds, scratch, source copies or saved blends. Reuse the pinned reference
PNG by hash. Keep the candidate pinned until review; completed rejected studies
use exact receipt-owned archive/verify/retire, with two ordinary ready captures.
"""
from pathlib import Path
import hashlib
import json
import math
import shutil
import subprocess
import sys

ROOT=Path(__file__).resolve().parents[2]
SOURCE=ROOT/'addons/characters/runtime/px9/source'
REVISION=next((v.split('=',1)[1] for v in sys.argv if v.startswith('--revision=')),'01')
if REVISION not in ('01','02','03'):raise ValueError('Unknown silhouette study')
OUT=ROOT/('reports/px9_grip_review/silhouette_'+REVISION)
REFERENCE_HASH='7b4b1a3a52512d07081f17e34e01a9ed9600068f4442dfdb9f2bf3a4c2f04927'
CACHED_REFERENCE=ROOT/'issues/px9-handgun/reference/grip-helper.png'
REFERENCE=Path(next((v.split('=',1)[1] for v in sys.argv if v.startswith('--reference=')),
    str(CACHED_REFERENCE if CACHED_REFERENCE.exists() else
        Path(r'C:\Users\WINDOW~1\AppData\Local\Temp\codex-clipboard-d0a16f77-da64-4de7-8d6b-b3ccac0e2c04.png'))))
BASE=OUT.parent/'reference_06/pose.json'


def sha(path):return hashlib.sha256(path.read_bytes()).hexdigest()


def fit_finger(human,item,side,family,targets):
    import bpy
    from mathutils import Vector,Quaternion,Matrix
    inv=item.evaluated_get(bpy.context.evaluated_depsgraph_get()).matrix_world.inverted()
    hand=inv@human.matrix_world@human.pose.bones[side+'Hand'].matrix
    names=[f'{side}Hand{family}{j}' for j in (1,2,3)]
    bones=[human.data.bones[n] for n in names]
    parents=[human.data.bones[side+'Hand'],*bones[:2]]
    rests=[p.matrix_local.inverted()@b.matrix_local for p,b in zip(parents,bones)]
    locations=[human.pose.bones[n].location.copy() for n in names]
    goals=[Vector(v) for v in targets]
    def chain(values):
        at=hand;points=[];qs=[]
        for j,(rest,bone,location) in enumerate(zip(rests,bones,locations)):
            q=Quaternion((1,0,0),math.radians(-values[j]))
            if j==0:q=Quaternion((0,0,1),math.radians(values[3]))@q
            at=at@rest@Matrix.LocRotScale(location,q,Vector((1,1,1)))
            qs.append(q);points.append(at@Vector((0,bone.length,0)))
        return points,qs
    def cost(values):
        points,_=chain(values)
        return sum((p-t).length_squared*w for p,t,w in zip(points,goals,(.35,.5,2)))+sum(v*v for v in values)*1e-10
    best=None
    limits=((-35,90),(-35,100),(-25,85),(-45,45)) if REVISION!='01' else ((-35,90),(0,100),(0,85),(-45,45))
    for seed in ((10,20,15,0),(35,50,20,-15),(-10,30,10,15)):
        values=list(seed);score=cost(values)
        for step in (15,7,3,1,.25):
            for sweep in range(20):
                changed=False
                for axis,(lo,hi) in enumerate(limits):
                    for direction in (-1,1):
                        trial=list(values);trial[axis]=max(lo,min(hi,values[axis]+direction*step))
                        attempt=cost(trial)
                        if attempt<score:values,score,changed=trial,attempt,True
                if not changed:break
        if best is None or score<best[0]:best=score,values
    points,qs=chain(best[1])
    for name,q in zip(names,qs):human.pose.bones[name].rotation_quaternion=q
    bpy.context.view_layer.update()
    return dict(curl_degrees=best[1][:3],splay_degrees=best[1][3],
        target_points=targets,actual_points=[list(p) for p in points],
        target_errors_mm=[(p-t).length*1000 for p,t in zip(points,goals)])


def pose_thumb(human,item,side,directions,distal_scale=1.0):
    """Connected segments with a coherent pad/bend plane.

    The earlier world-direction edits preserved unrelated rolls on each thumb
    segment. Here the proximal/distal bend plane supplies their common across
    axis; each segment is projected into that plane without hemisphere flips.
    """
    import bpy
    from mathutils import Vector
    from human_arm_solver import bone_transform
    weapon=item.evaluated_get(bpy.context.evaluated_depsgraph_get()).matrix_world
    rot=weapon.to_quaternion()
    directions=[Vector(v).normalized() for v in directions]
    across=directions[1].cross(directions[2]).normalized()
    original=human.pose.bones[side+'HandThumb2'].matrix.to_3x3().col[0]
    if (rot@across).dot(original)<0:across=-across
    for j,direction in enumerate(directions,1):
        bone=human.pose.bones[f'{side}HandThumb{j}']
        bone.matrix=bone_transform(bone.head.copy(),rot@direction,rot@across)
        if j==3:bone.scale.y*=distal_scale
        bpy.context.view_layer.update()
    inv=weapon.inverted()
    return {f'Thumb{j}':dict(head=list(inv@human.pose.bones[f'{side}HandThumb{j}'].head),
                           tail=list(inv@human.pose.bones[f'{side}HandThumb{j}'].tail)) for j in (1,2,3)}


def render():
    import bpy
    from mathutils import Matrix,Vector
    sys.path.insert(0,str(SOURCE));sys.path.insert(0,str(Path(__file__).parent))
    import author_px9_first_person as author
    from reference_grip_preview import mask_torso
    from audit_grip_pose import audit
    from grip_pose_preview import fit_lower_fingers
    scene,human,item,solver,attachment=author.setup()
    prior=json.loads(BASE.read_text())
    item.matrix_world=Matrix(prior['right_hand_in_item']).inverted()
    for name,basis in prior['candidate_basis'].items():human.pose.bones[name].matrix_basis=Matrix(basis)
    bpy.context.view_layer.update()
    weapon=item.evaluated_get(bpy.context.evaluated_depsgraph_get()).matrix_world.copy()
    right_station=Matrix(prior['right_hand_in_item'])
    if REVISION!='01':
        # The rejected grip pitched the primary palm upward by about thirty
        # degrees. Level it so the right wrist enters from the side as shown
        # by the helper, while keeping the weapon in its original placement.
        right_station=Matrix.Rotation(math.radians(-30 if REVISION=='02' else -15),4,'X')@right_station
        right_station.translation=Matrix(prior['right_hand_in_item']).translation+Vector((0,-.012,.045) if REVISION=='02' else (0,-.006,.015))
        right_target=weapon@right_station
        solver.solve_arm('Right',right_target,pole=author.motion.arm_pole('Right',right_target,human.data.bones['RightForeArm'].length))
        item.matrix_world=right_station.inverted()
    target=human.pose.bones['LeftHand'].matrix.copy()
    if REVISION=='01':target.translation+=weapon.to_quaternion()@Vector((.010,-.030,-.010))
    else:
        pitch=math.atan2(.20,.98);s,c=math.sin(pitch),math.cos(pitch)
        target=weapon@author.motion.rigid(((0,-s,c),(0,c,s),(-1,0,0)),(-.060,-.195,-.090))
    solver.solve_arm('Left',target,pole=author.motion.arm_pole('Left',target,human.data.bones['LeftForeArm'].length))
    left_station=weapon.inverted()@target
    targets={
        'RightMiddle':((.017,-.044,-.013),(-.010,-.028,-.019),(-.030,-.015,-.025)),
        'RightRing':((.020,-.041,-.041),(-.006,-.022,-.045),(-.026,-.011,-.050)),
        'RightPinky':((.018,-.052,-.068),(-.005,-.041,-.072),(-.024,-.026,-.077)),
        'LeftIndex':((-.033,-.010,-.037),(-.006,-.013,-.034),(.014,-.027,-.036)),
        'LeftMiddle':((-.023,0,-.060),(.008,-.009,-.058),(.020,-.030,-.062)),
        'LeftRing':((-.014,-.001,-.088),(.014,-.012,-.086),(.021,-.034,-.090)),
        'LeftPinky':((-.016,-.016,-.109),(.010,-.022,-.108),(.020,-.044,-.114)),
    }
    if REVISION!='01':
        targets={
            'RightIndex':((.036,-.036,.010),(.013,-.016,.014),(-.008,-.015,.006)),
            'LeftIndex':((-.060,-.052,-.047),(-.055,-.028,-.041),(-.045,-.004,-.034)),
            'LeftMiddle':((-.058,-.043,-.067),(-.051,-.014,-.061),(-.039,.009,-.054)),
            'LeftRing':((-.052,-.047,-.092),(-.047,-.020,-.080),(-.035,.002,-.071)),
            'LeftPinky':((-.046,-.067,-.110),(-.043,-.043,-.101),(-.034,-.023,-.091)),
        }
        if REVISION=='03':targets['LeftRing']=((-.052,-.047,-.092),(-.047,-.025,-.080),(-.035,-.010,-.071))
    fits={}
    for name,points in targets.items():
        side='Right' if name.startswith('Right') else 'Left'
        fits[name]=fit_finger(human,item,side,name[len(side):],points)
    if REVISION=='03':fits['right_grip_surface']=fit_lower_fingers(human,item,complete_weapon=True)
    thumbs={
        'Right':pose_thumb(human,item,'Right',((-.644,.257,.720),(-.622,.661,.419),(-.15,.75,-.65))
            if REVISION=='01' else ((-.78,.18,.60),(-.45,.84,-.30),(-.15,.81,-.57))
            if REVISION=='02' else ((-.644,.257,.720),(-.61,.745,.27),(-.15,.82,-.55)),
            distal_scale=1.2 if REVISION=='03' else 1.0),
        'Left':pose_thumb(human,item,'Left',((.78,-.20,.60),(.70,.05,.70),(.05,.95,.30))
            if REVISION=='01' else ((.312,.766,.567),(-.024,.958,.287),(-.04,.986,.158))
            if REVISION=='02' else ((.12,.79,.60),(-.024,.958,.287),(-.04,.986,.158))),
    }
    record=dict(status='Internal visual silhouette study; not yet review-qualified',
        reference_sha256=sha(REFERENCE),fits=fits,thumbs=thumbs,audit=audit(human,item),
        rest_unchanged=solver.rest_unchanged(),right_hand_in_item=[list(row) for row in right_station],
        thumb_distal_scale={'Right':1.2 if REVISION=='03' else 1.0,'Left':1.0},
        left_support_in_item=[list(row) for row in left_station],
        candidate_basis={b.name:[list(row) for row in b.matrix_basis] for b in human.pose.bones
            if any(t in b.name for t in ('Hand','Arm','Shoulder'))})
    (OUT/'pose.json').write_text(json.dumps(record,indent=2)+'\n')
    author.stage(scene);scene.cycles.samples=12;scene.cycles.use_denoising=True
    scene.render.resolution_x=900;scene.render.resolution_y=850
    scene.render.image_settings.file_format='JPEG';scene.render.image_settings.quality=93
    body=bpy.data.objects['Human_FP_Hands'];author.head_mask_for_render(body);mask_torso(body)
    for name,location,look,fov in [
        ('side',(-.56,.14,.075),(0,-.015,0),32),
        ('rear',(0,-.50,.12),(0,-.07,-.01),28),
        ('opposite',(.56,.14,.075),(0,-.015,0),32)]:
        scene.camera=author.camera(scene,'Silhouette '+name,weapon@Vector(location),weapon@Vector(look),fov)
        if REVISION=='03':scene.camera.data.shift_y=-.12 if name!='rear' else -.025
        scene.render.filepath=str(OUT/(name+'.jpg'));bpy.ops.render.render(write_still=True)
    scene.camera=author.camera(scene,'Source FP',(0,.03,1.65),(0,-1,1.65),60)
    scene.render.filepath=str(OUT/'first_person.jpg');bpy.ops.render.render(write_still=True)
    print('SILHOUETTE_STUDY rendered',flush=True)


def launch():
    sys.path.insert(0,str(ROOT/'tools'))
    from development_storage import admit
    admission=admit(ROOT,report_bytes=512*1024,scratch_bytes=0,world_bytes=0)
    if not REFERENCE.is_file():raise RuntimeError('Restore reference_input.archive.json into a new inspection directory and pass --reference=PATH.')
    if sha(REFERENCE)!=REFERENCE_HASH:raise RuntimeError('Reference identity differs from the supplied helper.')
    if OUT.exists():raise RuntimeError('Preserve the previous study; never overwrite review evidence.')
    inputs=[SOURCE/'Human.px9_eclipse.blend',SOURCE/'px9_motion.py',SOURCE/'human_arm_solver.py',
        SOURCE/'hand_weight_patch.json',BASE,REFERENCE,Path(__file__),Path(__file__).with_name('audit_grip_pose.py'),
        Path(__file__).with_name('reference_grip_preview.py'),Path(__file__).with_name('grip_pose_preview.py'),
        SOURCE/'author_px9_first_person.py',SOURCE/'human_hand_weights.py']
    def key(path):return str(path.relative_to(ROOT)) if path.is_relative_to(ROOT) else str(path)
    identities={key(p):sha(p) for p in inputs}
    OUT.mkdir(parents=True)
    (OUT/'.retain').write_text('Pinned internal silhouette comparison; do not treat as accepted artwork.\n')
    shutil.copyfile(Path(__file__),OUT/'authoring_recipe.py')
    command=[r'C:\Program Files (x86)\Steam\steamapps\common\Blender\blender.exe','--background',
        '--factory-startup','--python-exit-code','3','--python',str(Path(__file__).resolve()),'--','--render','--revision='+REVISION,'--reference='+str(REFERENCE)]
    with (OUT/'blender.log').open('w') as log:
        result=subprocess.run(command,stdout=log,stderr=subprocess.STDOUT,timeout=240)
    record=dict(exit_code=result.returncode,inputs=identities,
        unchanged_inputs=identities=={key(p):sha(p) for p in inputs},
        admission=admission,status='Internal visual study; not accepted',
        provenance='Existing CC0 Human R11 / Eclipse source; supplied BG5 CC0 two-view helper used as visual reference only. New original pose/render data CC0-1.0; code 0BSD.',
        owned_files={p.name:sha(p) for p in OUT.iterdir() if p.is_file()},
        retention='Pin until internal review; retain failed comparisons with exact receipt-owned cold storage; two ordinary ready capture sets.')
    assert sum(p.stat().st_size for p in OUT.iterdir() if p.is_file())+16*1024<=512*1024
    (OUT/'run.json').write_text(json.dumps(record,indent=2)+'\n')
    print(json.dumps(dict(output=str(OUT),exit_code=result.returncode)))


if __name__=='__main__':render() if '--render' in sys.argv else launch()
