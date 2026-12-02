# SPDX-License-Identifier: 0BSD
"""Actual rig diagnostic, not inferred image anatomy. Static outputs only.

512 KiB reports, no worlds/scratch/exports. Pin until pose review; then exact
receipt-owned cold retention, preserving two ready ordinary comparisons.
"""
from pathlib import Path
import sys,json,hashlib,subprocess,shutil
ROOT=Path(__file__).resolve().parents[2]
SOURCE=ROOT/'addons/characters/runtime/px9/source'
ADJUST='--adjust' in sys.argv
OUT=ROOT/('reports/px9_grip_review/rig_landmarks_'+('02' if ADJUST else '01'))
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()

def render():
    import bpy
    from mathutils import Vector
    sys.path[:0]=[str(SOURCE),str(Path(__file__).parent)]
    import author_px9_first_person as author
    from reference_grip_preview import mask_torso
    scene,human,item,solver,_=author.setup()
    author.pose_idle(human,item,solver)
    weapon=author.motion.idle_transform();inverse=weapon.inverted()
    author.stage(scene);scene.cycles.samples=12;scene.cycles.use_denoising=True
    scene.render.resolution_x=900;scene.render.resolution_y=850
    scene.render.image_settings.file_format='JPEG';scene.render.image_settings.quality=93
    body=bpy.data.objects['Human_FP_Hands'];author.head_mask_for_render(body);mask_torso(body)
    # Ghost materials only in this unsaved diagnostic scene. Render real skin
    # first; the skeleton pass uses exact evaluated pose heads/tails.
    views=[('side',(-.56,.14,.075),(0,-.015,0),32),('rear',(0,-.50,.12),(0,-.07,-.01),28)]
    cameras={}
    for name,location,look,fov in views:
        cam=author.camera(scene,'Rig '+name,weapon@Vector(location),weapon@Vector(look),fov)
        cam.data.shift_y=-.12 if name=='side' else -.025;cameras[name]=cam
    fit={}
    if ADJUST:
        from mathutils import Quaternion
        from bpy_extras.object_utils import world_to_camera_view
        target=human.pose.bones['LeftHand'].matrix.copy()
        target.translation+=weapon.to_quaternion()@Vector((0,.028,-.020))
        solver.solve_arm('Left',target,pole=author.motion.arm_pole('Left',target,human.data.bones['LeftForeArm'].length))
        bones=[human.pose.bones['RightHandThumb'+str(j)] for j in (2,3)]
        original=[b.rotation_quaternion.copy() for b in bones]
        best=None
        # Approximate visible landmarks, explicitly not recovered hidden anatomy.
        targets={'side':(570,360),'rear':(350,330)}
        for a in range(-50,51,5):
            for b in range(-50,51,5):
                for bone,q,angle in zip(bones,original,(a,b)):
                    bone.rotation_quaternion=q@Quaternion((1,0,0),__import__('math').radians(angle))
                bpy.context.view_layer.update();score=0
                for name,cam in cameras.items():
                    uv=world_to_camera_view(scene,cam,human.matrix_world@bones[-1].tail)
                    x,y=targets[name];score+=(uv.x*900-x)**2+((1-uv.y)*850-y)**2
                if best is None or score<best[0]:best=(score,a,b)
        for bone,q,angle in zip(bones,original,best[1:]):
            bone.rotation_quaternion=q@Quaternion((1,0,0),__import__('math').radians(angle))
        bpy.context.view_layer.update()
        from audit_grip_pose import audit
        fit={'visible_thumb_targets_px':targets,'hinges_degrees':best[1:],'pixel_cost':best[0],'audit':audit(human,item)}
        for name,cam in cameras.items():
            scene.camera=cam;scene.render.filepath=str(OUT/('solid_'+name+'.jpg'));bpy.ops.render.render(write_still=True)
    joints={}
    for side,color in [('Right',(1,.23,.025,1)),('Left',(.02,.65,1,1))]:
        mat=bpy.data.materials.new(side+' actual rig');mat.use_nodes=True
        nodes=mat.node_tree.nodes;nodes.clear()
        emission=nodes.new('ShaderNodeEmission');emission.inputs[0].default_value=color
        emission.inputs[1].default_value=1.5;out=nodes.new('ShaderNodeOutputMaterial')
        mat.node_tree.links.new(emission.outputs[0],out.inputs['Surface'])
        for bone in human.pose.bones:
            if not bone.name.startswith(side+'Hand'):continue
            a=human.matrix_world@bone.head;b=human.matrix_world@bone.tail
            joints[bone.name]={'head_item':list(inverse@a),'tail_item':list(inverse@b)}
            # Palm rays connect the real wrist to each digit's actual root.
            segments=[(a,b)]
            if bone.name.endswith('1'):segments.append((human.matrix_world@human.pose.bones[side+'Hand'].head,a))
            for start,end in segments:
                delta=end-start
                if delta.length<1e-6:continue
                bpy.ops.mesh.primitive_cylinder_add(vertices=10,radius=.0014,depth=delta.length,location=(start+end)/2)
                obj=bpy.context.object;obj.name='Diagnostic '+bone.name
                obj.rotation_mode='QUATERNION';obj.rotation_quaternion=delta.to_track_quat('Z','Y');obj.data.materials.append(mat)
            for point in (a,b):
                bpy.ops.mesh.primitive_uv_sphere_add(segments=10,ring_count=6,radius=.0025,location=point)
                bpy.context.object.name='Diagnostic joint '+bone.name;bpy.context.object.data.materials.append(mat)
    original_materials=set()
    for obj in [body]+[bpy.data.objects[n] for n in author.PARTS if n!='EjectedCase']:
        for slot in obj.material_slots:
            mat=slot.material
            if mat is None or mat in original_materials or mat.name.startswith('Review only'):continue
            original_materials.add(mat);mat.use_nodes=True
            output=next(n for n in mat.node_tree.nodes if n.type=='OUTPUT_MATERIAL')
            if not output.inputs['Surface'].links:continue
            source=output.inputs['Surface'].links[0].from_socket
            mix=mat.node_tree.nodes.new('ShaderNodeMixShader');mix.inputs[0].default_value=.22
            transparent=mat.node_tree.nodes.new('ShaderNodeBsdfTransparent')
            mat.node_tree.links.new(transparent.outputs[0],mix.inputs[1]);mat.node_tree.links.new(source,mix.inputs[2])
            mat.node_tree.links.new(mix.outputs[0],output.inputs['Surface'])
    from bpy_extras.object_utils import world_to_camera_view
    record={'status':'Actual source-baseline skeleton, diagnostic only','colors':{'Right':'orange','Left':'cyan'},'joints':joints,'rest_unchanged':solver.rest_unchanged(),'projected':{},'adjustment':fit}
    for name,cam in cameras.items():
        scene.camera=cam;record['projected'][name]={}
        for bone,data in joints.items():
            record['projected'][name][bone]={}
            for end in ('head_item','tail_item'):
                uv=world_to_camera_view(scene,cam,weapon@Vector(data[end]))
                record['projected'][name][bone][end]=[uv.x*900,(1-uv.y)*850]
        scene.render.filepath=str(OUT/(name+'.jpg'));bpy.ops.render.render(write_still=True)
    (OUT/'landmarks.json').write_text(json.dumps(record,indent=2)+'\n')

def launch():
    sys.path.insert(0,str(ROOT/'tools'))
    from development_storage import admit
    admission=admit(ROOT,report_bytes=512*1024,scratch_bytes=0,world_bytes=0)
    if OUT.exists():raise RuntimeError('Never overwrite evidence')
    inputs=[Path(__file__),SOURCE/'Human.px9_eclipse.blend',SOURCE/'px9_motion.py',SOURCE/'human_arm_solver.py',SOURCE/'hand_weight_patch.json',SOURCE/'author_px9_first_person.py',SOURCE/'human_hand_weights.py',Path(__file__).with_name('reference_grip_preview.py')]
    hashes={str(p.relative_to(ROOT)):sha(p) for p in inputs};OUT.mkdir(parents=True)
    (OUT/'.retain').write_text('Pin actual skeleton diagnostic until helper alignment review.\n')
    shutil.copyfile(__file__,OUT/'recipe.py')
    with (OUT/'blender.log').open('w') as log:
        result=subprocess.run([r'C:\Program Files (x86)\Steam\steamapps\common\Blender\blender.exe','--background','--factory-startup','--python-exit-code','3','--python',str(Path(__file__).resolve()),'--','--render']+(['--adjust'] if ADJUST else []),stdout=log,stderr=subprocess.STDOUT,timeout=240)
    receipt=dict(exit_code=result.returncode,admission=admission,inputs=hashes,unchanged_inputs=all(sha(ROOT/p)==h for p,h in hashes.items()),owned_files={p.name:sha(p) for p in OUT.iterdir()},provenance='Existing CC0 game rig; actual pose projection, no AI-inferred anatomy. Original diagnostic render/data CC0-1.0; script 0BSD.')
    assert sum(p.stat().st_size for p in OUT.iterdir())+16384<512*1024
    (OUT/'run.json').write_text(json.dumps(receipt,indent=2)+'\n');print(json.dumps({'output':str(OUT),'exit_code':result.returncode}))
if __name__=='__main__':render() if '--render' in sys.argv else launch()
