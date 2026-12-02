# SPDX-License-Identifier: 0BSD
"""Restart static grip authoring from shipped source; no rejected pose input.

224 KiB admitted report budget for two JPEGs and metadata, zero scratch/worlds/exports. Receipt-owned
captures are pinned for the requested comparison, then cold retained using the
repository retention lifecycle. Source assets and animation files stay unchanged.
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
REV=next((x.split('=',1)[1] for x in sys.argv if x.startswith('--study=')),'baseline')
assert REV in ('baseline','baseline_retry','01','02','03','04','05')
OUT=ROOT/('reports/px9_grip_review/reset_'+REV)
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()

def render():
    import bpy
    from mathutils import Vector,Matrix
    sys.path.insert(0,str(SOURCE));sys.path.insert(0,str(Path(__file__).parent))
    import author_px9_first_person as author
    from reference_grip_preview import mask_torso
    from audit_grip_pose import audit
    scene,human,item,solver,_=author.setup()
    author.pose_idle(human,item,solver)
    weapon=author.motion.idle_transform()
    right=author.motion.RIGHT_HAND_IN_ITEM.copy()
    left=author.motion.LEFT_SUPPORT_IN_ITEM.copy()
    fits={}
    source_thumbs={s:[human.pose.bones[s+'HandThumb'+str(j)].matrix_basis.copy() for j in (1,2,3)] for s in ('Right','Left')}
    if REV in ('01','02','03','04','05'):
        import match_grip_silhouette as fitting
        fitting.REVISION='02'
        from reference_grip_preview import fit_index
        right=Matrix.Rotation(math.radians(-5),4,'X')@right
        right.translation=author.motion.RIGHT_HAND_IN_ITEM.translation+Vector((0,-.005,.005))
        if REV in ('02','03','04','05'):right.translation=author.motion.RIGHT_HAND_IN_ITEM.translation+Vector((.006 if REV in ('03','04','05') else .003,.010,.008))
        if REV=='05':
            pivot=Vector((0,-.080,-.020))
            turn=Matrix.Rotation(math.radians(-12),4,'X')
            right=turn@author.motion.RIGHT_HAND_IN_ITEM
            right.translation=pivot+turn.to_3x3()@(author.motion.RIGHT_HAND_IN_ITEM.translation-pivot)
        # Place the support palm below the gripping hand, then form its fingers
        # forward around the outside. All transforms start from source idle.
        y=Vector((.18,.92,.35)).normalized()
        x=Vector((0,0,1));x=(x-y*x.dot(y)).normalized()
        z=x.cross(y).normalized()
        left=author.motion.rigid((x,y,z),(-.066,-.178,-.117))
        if REV in ('02','03','04','05'):left.translation+=Vector((.006 if REV in ('03','04','05') else .012,.010,.004))
        for side,station in [('Right',right),('Left',left)]:
            target=weapon@station
            solver.solve_arm(side,target,pole=author.motion.arm_pole(side,target,human.data.bones[side+'ForeArm'].length))
        item.matrix_world=right.inverted();bpy.context.view_layer.update()
        author.motion.pose_fingers(solver,weapon)
        fits['RightIndex']=fit_index(human,item)
        for family,points in {
            'Index':((-.055,-.044,-.040),(-.047,-.019,-.034),(-.027,-.008,-.038)),
            'Middle':((-.051,-.039,-.062),(-.040,-.013,-.057),(-.018,-.008,-.061)),
            'Ring':((-.046,-.048,-.085),(-.032,-.026,-.081),(-.014,-.023,-.087)),
            'Pinky':((-.040,-.067,-.107),(-.028,-.047,-.102),(-.014,-.042,-.109)),
        }.items():
            if REV in ('02','03','04','05'):
                points=[tuple(Vector(p)+Vector((.006 if REV in ('03','04','05') else .012,.010 if family!='Ring' else -.002,.004))) for p in points]
            fits['Left'+family]=fitting.fit_finger(human,item,'Left',family,points)
        if REV in ('02','03','04','05'):
            from grip_pose_preview import fit_lower_fingers
            fits['right_contact']=fit_lower_fingers(human,item,complete_weapon=True)
        for side,directions in {
            'Right':(author.motion.RIGHT_THUMB_HOLD[0],(-.60,.79,.05),(-.20,.70,-.68)),
            'Left':((.55,.50,.66),(.35,.91,.20),(.10,.99,.02)),
        }.items():
            if REV in ('02','03','04','05'):directions=((-.64,.45,.62),(-.70,.65,.30),(-.18,.94,-.30)) if side=='Right' else ((-.15,.80,.55),(0,.98,.20),(0,.99,-.10))
            if REV in ('03','04','05'):directions=((-.80,.15,.58),(-.45,.85,.25),(0,.90,-.43)) if side=='Right' else ((.25,.70,.67),(.10,.98,.15),(0,.99,-.10))
            if REV=='04':directions=((-.70,-.10,.70),(-.90,.40,.15),(0,.92,-.39)) if side=='Right' else ((.05,.70,.70),(0,.98,.20),(0,.99,-.10))
            for j,direction in enumerate(directions,1):
                solver.orient_finger_segment(side,'Thumb',j,weapon.to_quaternion()@Vector(direction),space='ARMATURE')
        if REV=='05':
            from mathutils import Quaternion
            for side,bases in source_thumbs.items():
                for j,basis in enumerate(bases,1):human.pose.bones[side+'HandThumb'+str(j)].matrix_basis=basis
            bpy.context.view_layer.update()
            bone=human.pose.bones['RightHandThumb3']
            initial=bone.rotation_quaternion.copy();inv=weapon.inverted()
            best=None
            for angle in range(-45,46,3):
                bone.rotation_quaternion=initial@Quaternion((1,0,0),math.radians(angle))
                bpy.context.view_layer.update()
                tip=inv@bone.tail
                score=(tip-Vector((-.035,-.080,-.005))).length_squared
                if best is None or score<best[0]:best=(score,angle)
            bone.rotation_quaternion=initial@Quaternion((1,0,0),math.radians(best[1]))
            fits['right_thumb_hinge_degrees']=best[1]
        bpy.context.view_layer.update()
    record={'status':'Original source baseline; not a proposed correction',
        'baseline':'author.pose_idle; no prior study loaded',
        'rest_unchanged':solver.rest_unchanged(),
        'right_hand_in_item':[list(r) for r in right],
        'left_support_in_item':[list(r) for r in left],
        'candidate_basis':{b.name:[list(r) for r in b.matrix_basis] for b in human.pose.bones},
        'audit':audit(human,item),'fits':fits}
    if fits:record['status']='Fresh source-baseline study; awaiting internal visual review'
    (OUT/'pose.json').write_text(json.dumps(record,indent=2)+'\n')
    author.stage(scene);scene.cycles.samples=12;scene.cycles.use_denoising=True
    scene.render.resolution_x=900;scene.render.resolution_y=850
    scene.render.image_settings.file_format='JPEG';scene.render.image_settings.quality=93
    body=bpy.data.objects['Human_FP_Hands'];author.head_mask_for_render(body);mask_torso(body)
    for name,location,look,fov in [('side',(-.56,.14,.075),(0,-.015,0),32),
        ('rear',(0,-.50,.12),(0,-.07,-.01),28)]:
        scene.camera=author.camera(scene,'Baseline '+name,weapon@Vector(location),weapon@Vector(look),fov)
        scene.camera.data.shift_y=-.12 if name=='side' else -.025
        scene.render.filepath=str(OUT/(name+'.jpg'));bpy.ops.render.render(write_still=True)

def launch():
    sys.path.insert(0,str(ROOT/'tools'))
    from development_storage import admit
    admission=admit(ROOT,report_bytes=224*1024,scratch_bytes=0,world_bytes=0)
    if OUT.exists():raise RuntimeError('Preserve previous evidence')
    inputs=[SOURCE/n for n in ('Human.px9_eclipse.blend','px9_motion.py','human_arm_solver.py',
        'author_px9_first_person.py','human_hand_weights.py','hand_weight_patch.json')]
    inputs += [Path(__file__),Path(__file__).with_name('audit_grip_pose.py'),
        Path(__file__).with_name('reference_grip_preview.py'),
        Path(__file__).with_name('match_grip_silhouette.py'),Path(__file__).with_name('grip_pose_preview.py'),
        ROOT/'issues/px9-handgun/reference/grip-helper.png']
    identities={str(p.relative_to(ROOT)):sha(p) for p in inputs}
    OUT.mkdir(parents=True)
    (OUT/'.retain').write_text('Pinned baseline restart comparison requested by user.\n')
    shutil.copyfile(__file__,OUT/'authoring_recipe.py')
    command=[r'C:\Program Files (x86)\Steam\steamapps\common\Blender\blender.exe',
        '--background','--factory-startup','--python-exit-code','3','--python',str(Path(__file__).resolve()),
        '--','--render','--study='+REV]
    with (OUT/'blender.log').open('w') as log:
        try:exit_code=subprocess.run(command,stdout=log,stderr=subprocess.STDOUT,timeout=240).returncode
        except subprocess.TimeoutExpired:exit_code='timeout'
    record=dict(exit_code=exit_code,admission=admission,inputs=identities,
        unchanged_inputs=all(sha(ROOT/p)==v for p,v in identities.items()),
        provenance='Existing CC0 Eclipse/Human source; supplied BG5 CC0 helper. New static poses/renders CC0-1.0; original script 0BSD.',
        owned_files={p.name:sha(p) for p in OUT.iterdir() if p.is_file()})
    assert sum(p.stat().st_size for p in OUT.iterdir() if p.is_file())+16384<=224*1024
    (OUT/'run.json').write_text(json.dumps(record,indent=2)+'\n')
    print(json.dumps({'output':str(OUT),'exit_code':exit_code}))

if __name__=='__main__':render() if '--render' in sys.argv else launch()
