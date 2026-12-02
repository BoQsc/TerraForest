# SPDX-License-Identifier: 0BSD
"""Match the user-supplied BG5 two-view grip reference as a static study.

No animation export, source .blend save, runtime replacement or commit.
The first run admits 3 MiB; follow-ups reuse its reference PNG by hash.
Revisions 02/03 admit 1 MiB; revisions 04–06 admit 512 KiB for four 960x800
JPEGs and small JSON/logs/recipe, based on the measured preceding captures.
All reserve zero world/scratch bytes. The exact receipt
owns its output; pin until review, then keep two ordinary ready family members
and cold-retain older evidence with the existing archive/verify/retire tools.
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
REFERENCE=Path(r'C:\Users\WINDOW~1\AppData\Local\Temp\codex-clipboard-129a7a21-02c3-41ef-9bbd-07f70e573340.png')
REVISION=next((v.split('=',1)[1] for v in sys.argv if v.startswith('--revision=')),'01')
if REVISION not in ('01','02','03','04','05','06'):raise ValueError('Unknown reference review revision')
OUT=ROOT/('reports/px9_grip_review/reference_'+REVISION)
USED_REFERENCE=OUT/'reference.png' if REVISION=='01' else OUT.parent/'reference_01/reference.png'


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def fit_index(human,item):
    import bpy
    from mathutils import Vector,Quaternion
    inverse=item.evaluated_get(bpy.context.evaluated_depsgraph_get()).matrix_world.inverted()
    hand=inverse@human.matrix_world@human.pose.bones['RightHand'].matrix
    bones=[human.data.bones[f'RightHandIndex{j}'] for j in (1,2,3)]
    parents=[human.data.bones['RightHand'],*bones[:2]]
    rests=[p.matrix_local.inverted()@b.matrix_local for p,b in zip(parents,bones)]
    targets=[Vector(v) for v in (((.040,-.045,.022),(.025,-.017,.015),(.001,-.012,.004))
        if REVISION=='02' else ((.040,-.045,.030),(.025,-.017,.022),(.001,-.012,.011)))]
    reference=(-28.8735,27.5762,58.5661,-20.7508)
    def chain(values):
        at=hand;points=[];qs=[]
        for j,(rest,bone) in enumerate(zip(rests,bones)):
            q=Quaternion((1,0,0),math.radians(-values[j]))
            if j==0:q=Quaternion((0,0,1),math.radians(values[3]))@q
            qs.append(q);at=at@rest@q.to_matrix().to_4x4()
            points.append(at@Vector((0,bone.length,0)))
        return points,qs
    def cost(values):
        points,_=chain(values)
        return sum((p-t).length_squared*w for p,t,w in zip(points,targets,(.25,.5,2)))+sum((a-b)**2 for a,b in zip(values,reference))*1e-9
    best=None
    limits=((-45,30),(-5,85),(5,100),(-30,30))
    for start in (reference,(-5,35,65,0),(-10,45,65,15)):
        values=list(start);score=cost(values)
        for step in (12,6,3,1,.25):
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
    for j,q in enumerate(qs,1):human.pose.bones[f'RightHandIndex{j}'].rotation_quaternion=q
    bpy.context.view_layer.update()
    return dict(curl_degrees=best[1][:3],splay_degrees=best[1][3],
                tip_item=list(points[-1]),tip_target_error_mm=(points[-1]-targets[-1]).length*1000)


def mask_torso(body):
    """Use an in-memory transparent material, matching the runtime arms view.

    Preserve the audited mesh, skin and pose; exclude chest/shoulder surfaces
    that obscure the inspection camera from behind the player.
    """
    import bpy
    mask=bpy.data.materials.new('Review only - hide torso');mask.use_nodes=True
    nodes=mask.node_tree.nodes;nodes.clear()
    transparent=nodes.new('ShaderNodeBsdfTransparent');output=nodes.new('ShaderNodeOutputMaterial')
    mask.node_tree.links.new(transparent.outputs[0],output.inputs['Surface'])
    slot=len(body.data.materials);body.data.materials.append(mask)
    names={g.index:g.name for g in body.vertex_groups}
    visible={v.index for v in body.data.vertices if sum(g.weight for g in v.groups
        if any(names[g.group].startswith(side+'Hand') or names[g.group]==side+'ForeArm' for side in ('Right','Left')))>.45}
    for polygon in body.data.polygons:
        if not all(j in visible for j in polygon.vertices):polygon.material_index=slot


def seat_hands(human,item,solver,millimeters=3):
    import bpy
    from mathutils import Vector
    import author_px9_first_person as author
    weapon=item.evaluated_get(bpy.context.evaluated_depsgraph_get()).matrix_world.copy()
    delta=weapon.to_quaternion()@Vector((-millimeters/1000,0,0))
    stations={}
    for side in ('Right','Left'):
        target=human.pose.bones[side+'Hand'].matrix.copy();target.translation+=delta
        solver.solve_arm(side,target,pole=author.motion.arm_pole(side,target,human.data.bones[side+'ForeArm'].length))
        station=weapon.inverted()@target
        stations['right_hand_in_item' if side=='Right' else 'left_support_in_item']=[list(row) for row in station]
        if side=='Right':item.matrix_world=station.inverted()
    bpy.context.view_layer.update()
    return stations


def render():
    import bpy
    from mathutils import Matrix,Vector,Quaternion
    sys.path.insert(0,str(SOURCE))
    sys.path.insert(0,str(Path(__file__).parent))
    import author_px9_first_person as author
    from audit_grip_pose import audit
    from grip_pose_preview import anatomy_metrics
    scene,human,item,solver,attachment=author.setup()
    author.pose_idle(human,item,solver)
    original_thumb=human.pose.bones['RightHandThumb1'].matrix.copy()
    prior=json.loads((OUT.parent/('reference_04/pose.json' if REVISION in ('05','06') else 'candidate_11/pose.json')).read_text())
    item.matrix_world=Matrix(prior['right_hand_in_item']).inverted()
    for name,basis in prior['candidate_basis'].items():
        human.pose.bones[name].matrix_basis=Matrix(basis)
    # The reference's right index curls into the guard. Use the retained
    # authored trigger articulation; the lower fingers keep the fitted wrap.
    for j,angle in enumerate(author.motion.RIGHT_INDEX_TRIGGER,1):
        bone=human.pose.bones[f'RightHandIndex{j}']
        bone.rotation_quaternion=Quaternion((1,0,0),math.radians(-angle))
        if j==1:
            bone.rotation_quaternion=Quaternion((0,0,1),math.radians(author.motion.RIGHT_INDEX_SPLAY['trigger']))@bone.rotation_quaternion
    bpy.context.view_layer.update()
    index_fit=fit_index(human,item) if REVISION!='01' else None
    if REVISION in ('05','06'):
        for j in (1,2,3):
            name=f'RightHandIndex{j}'
            human.pose.bones[name].matrix_basis=Matrix(prior['candidate_basis'][name])
        if REVISION=='05':human.pose.bones['RightHandThumb1'].matrix=original_thumb
        bpy.context.view_layer.update()
        index_fit=prior['index_fit']
        if REVISION=='06':prior.update(seat_hands(human,item,solver,3))
    thumb=human.pose.bones['LeftHandThumb1'];base=thumb.matrix.copy()
    weapon=author.motion.idle_transform().to_quaternion()
    options=[]
    def apply_index_mix(mix):
        lower=json.loads((OUT.parent/'reference_02/pose.json').read_text())
        upper=json.loads((OUT.parent/'reference_03/pose.json').read_text())
        for j in (1,2,3):
            name=f'RightHandIndex{j}'
            first=Matrix(lower['candidate_basis'][name]).to_quaternion()
            second=Matrix(upper['candidate_basis'][name]).to_quaternion()
            human.pose.bones[name].rotation_quaternion=first.slerp(second,mix)
    specs=[(a,None) for a in ((10,15,20) if REVISION=='01' else (15,))]
    if REVISION=='04':specs=[(15,mix) for mix in (.25,.5,.75)]
    if REVISION in ('05','06'):specs=[(0,None)] # The saved support thumb already has its cleared 15-degree placement.
    for angle,index_mix in specs:
        if index_mix is not None:apply_index_mix(index_mix)
        turn=weapon@Quaternion((1,0,0),math.radians(angle))@weapon.inverted()
        thumb.matrix=Matrix.LocRotScale(base.translation,turn@base.to_quaternion(),Vector((1,1,1)))
        bpy.context.view_layer.update()
        finding=audit(human,item)
        crossing=sum(finding['distal_crossings'].values())+finding['whole_interhand_crossings']
        depth=max(finding['complete_weapon_depth_mm'].values())
        options.append(dict(left_thumb_angle=angle,index_mix=index_mix,audit=finding,score=crossing*100+max(0,depth-1)**2))
    chosen=min(options,key=lambda row:row['score'])
    angle=chosen['left_thumb_angle']
    if chosen['index_mix'] is not None:
        apply_index_mix(chosen['index_mix'])
        index_fit=dict(connected_joint_mix=chosen['index_mix'],lower='reference_02',upper='reference_03')
    turn=weapon@Quaternion((1,0,0),math.radians(angle))@weapon.inverted()
    thumb.matrix=Matrix.LocRotScale(base.translation,turn@base.to_quaternion(),Vector((1,1,1)))
    bpy.context.view_layer.update()
    record=dict(status='Internal reference-matching study; not accepted',
        reference_sha256=sha(USED_REFERENCE),options=options,chosen=chosen,index_fit=index_fit,
        anatomy=anatomy_metrics(human,item),rest_unchanged=solver.rest_unchanged(),
        right_hand_in_item=prior['right_hand_in_item'],
        left_support_in_item=prior['left_support_in_item'],
        candidate_basis={b.name:[list(row) for row in b.matrix_basis] for b in human.pose.bones
            if any(t in b.name for t in ('Hand','Arm','Shoulder'))})
    (OUT/'pose.json').write_text(json.dumps(record,indent=2)+'\n')
    if REVISION!='01':
        finding=chosen['audit']
        if finding['distal_crossings'] or finding['whole_interhand_crossings'] or max(finding['complete_weapon_depth_mm'].values())>2 or max(finding['palm_weapon_max_depth_mm'].values())>2:
            print('REFERENCE_POSE_REJECTED',json.dumps(finding),flush=True)
            raise RuntimeError('Static skin gate failed; retain the pose diagnostic, do not render a review candidate.')
    author.stage(scene)
    scene.cycles.samples=12;scene.cycles.use_denoising=True
    scene.render.resolution_x=960 if REVISION in ('04','05','06') else 1100
    scene.render.resolution_y=800 if REVISION in ('04','05','06') else 900
    scene.render.image_settings.file_format='JPEG';scene.render.image_settings.quality=93
    author.head_mask_for_render(bpy.data.objects['Human_FP_Hands'])
    if REVISION!='01':mask_torso(bpy.data.objects['Human_FP_Hands'])
    # Match the supplied side/rear relationships instead of using a dramatic
    # camera that hides thumb/finger contact. Include the opposite side too.
    weapon_matrix=author.motion.idle_transform()
    for name,position,target,fov in [
        ('side',(-.68,0,.065),(0,-.005,-.025),32),
        ('rear',(0,-.62,.105),(0,-.07,-.018),34),
        ('opposite',(.68,0,.065),(0,-.005,-.025),32)]:
        scene.camera=author.camera(scene,'Reference '+name,weapon_matrix@Vector(position),weapon_matrix@Vector(target),fov)
        scene.render.filepath=str(OUT/(name+'.jpg'));bpy.ops.render.render(write_still=True)
    scene.camera=author.camera(scene,'Source FP',(0,.03,1.65),(0,-1,1.65),60)
    scene.render.filepath=str(OUT/'first_person.jpg');bpy.ops.render.render(write_still=True)
    print('REFERENCE_STUDY',json.dumps(dict(chosen=angle,audit=chosen['audit'])),flush=True)


def launch():
    sys.path.insert(0,str(ROOT/'tools'))
    from development_storage import admit
    planned=512*1024 if REVISION in ('04','05','06') else (3 if REVISION=='01' else 1)*2**20
    admission=admit(ROOT,report_bytes=planned,scratch_bytes=0,world_bytes=0)
    if OUT.exists():raise RuntimeError('Preserve the existing reference study; use a new reviewed revision.')
    inputs=[SOURCE/'Human.px9_eclipse.blend',SOURCE/'px9_motion.py',SOURCE/'human_arm_solver.py',
            SOURCE/'hand_weight_patch.json',OUT.parent/'candidate_11/pose.json',Path(__file__),
            Path(__file__).with_name('audit_grip_pose.py')]
    if REVISION!='01':inputs.append(USED_REFERENCE)
    if REVISION=='04':inputs.extend(OUT.parent/f'reference_{v}/pose.json' for v in ('02','03'))
    if REVISION in ('05','06'):inputs.append(OUT.parent/'reference_04/pose.json')
    identities={str(p.relative_to(ROOT)):sha(p) for p in inputs}
    OUT.mkdir(parents=True)
    if REVISION=='01':shutil.copyfile(REFERENCE,OUT/'reference.png')
    shutil.copyfile(Path(__file__),OUT/'authoring_recipe.py')
    (OUT/'.retain').write_text('User-supplied reference match; preserve pending visual validation.\n')
    command=[r'C:\Program Files (x86)\Steam\steamapps\common\Blender\blender.exe',
        '--background','--factory-startup','--python-exit-code','3','--python',str(Path(__file__).resolve()),'--','--render','--revision='+REVISION]
    with (OUT/'blender.log').open('w') as log:
        result=subprocess.run(command,stdout=log,stderr=subprocess.STDOUT,timeout=240)
    unchanged=identities=={str(p.relative_to(ROOT)):sha(p) for p in inputs}
    output_bytes=sum(p.stat().st_size for p in OUT.iterdir() if p.is_file())
    if output_bytes+16*1024>planned:raise RuntimeError('Capture exceeded its bounded forecast; preserve for inspection.')
    (OUT/'run.json').write_text(json.dumps(dict(exit_code=result.returncode,inputs=identities,
        unchanged_inputs=unchanged,admission=admission,
        status='Unreviewed reference-matching study; user acceptance required' if result.returncode==0 else 'Rejected or failed internal study; not ready for user acceptance',
        provenance=dict(reference='User attachment, BG5 / Terraforest — Game animation reference — CC0 1.0 footer',
            source_path=str(REFERENCE),reference_sha256=sha(USED_REFERENCE),retained_reference=str(USED_REFERENCE.relative_to(ROOT)),
            use='Pose/camera reference only; no reference pixels imported into runtime meshes/textures',
            new_pose_and_renders='CC0-1.0',new_code='0BSD'),
        owned_files={p.name:sha(p) for p in OUT.iterdir() if p.is_file()},
        retention='Pinned for review; then two ordinary ready studies, exact receipt-owned verified cold retention for older evidence.'),indent=2)+'\n')
    print(json.dumps(dict(output=str(OUT),exit_code=result.returncode,unchanged_inputs=unchanged)))


if __name__=='__main__':
    render() if '--render' in sys.argv else launch()
