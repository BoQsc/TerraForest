# SPDX-License-Identifier: 0BSD
"""Restart static grip authoring from shipped source; no rejected pose input.

320 KiB admitted report budget for section and combined JPEGs and metadata, zero scratch/worlds/exports. Receipt-owned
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
REV=next((x.split('=',1)[1] for x in sys.argv if x.startswith('--study=')),'formation01')
assert REV in ('formation01','formation02')
BASE=ROOT/'reports/px9_grip_review/projected_fit07/pose.json'
OUT=ROOT/('reports/px9_grip_review/sections_'+REV)
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()

def render():
    import bpy,bmesh
    from mathutils import Matrix,Vector,Quaternion
    sys.path[:0]=[str(SOURCE),str(Path(__file__).parent)]
    import author_px9_first_person as author
    from reference_grip_preview import mask_torso
    from audit_grip_pose import audit
    scene,human,item,solver,_=author.setup()
    p=json.loads(BASE.read_text())
    item.matrix_world=Matrix(p['fit']['Right']['station']).inverted()
    for name,basis in p['basis'].items():human.pose.bones[name].matrix_basis=Matrix(basis)
    bpy.context.view_layer.update();weapon=author.motion.idle_transform()
    # Complete anatomical sections in weapon coordinates. The fitted support
    # MCPs were ~50 mm ahead of the primary MCPs, forming a fist in front of
    # the grip. Seat the palm behind them and open the proximal hinges so the
    # distal segments can wrap the outside of the primary fingers.
    if REV=='formation02':
        right=weapon.inverted()@human.pose.bones['RightHand'].matrix
        right.translation.x-=.006
        target=weapon@right
        solver.solve_arm('Right',target,pole=author.motion.arm_pole('Right',target,human.data.bones['RightForeArm'].length))
        item.matrix_world=right.inverted()
        bpy.context.view_layer.update()
    left=weapon.inverted()@human.pose.bones['LeftHand'].matrix
    left.translation+=Vector((0,-.020 if REV=='formation02' else -.030,.008))
    target=weapon@left
    solver.solve_arm('Left',target,pole=author.motion.arm_pole('Left',target,human.data.bones['LeftForeArm'].length))
    for i,family in enumerate(('Index','Middle','Ring','Pinky')):
        for j,degrees in enumerate((15+i*5,65+i*2,35),1):
            b=human.pose.bones[f'LeftHand{family}{j}']
            b.rotation_quaternion=Quaternion((1,0,0),math.radians(-degrees))
            if j==1:b.rotation_quaternion=Quaternion((0,0,1),math.radians(2))@b.rotation_quaternion
    wrap={'Middle':(21,59,12.5),'Ring':(26,55,24),'Pinky':(20,61,24)} if REV=='formation02' else {'Middle':(31,84,20),'Ring':(36,85,24),'Pinky':(30,86,24)}
    for family,angles in wrap.items():
        for j,degrees in enumerate(angles,1):
            b=human.pose.bones[f'RightHand{family}{j}']
            splay=b.rotation_quaternion.to_euler().z if j==1 else 0
            b.rotation_quaternion=Quaternion((0,0,1),splay)@Quaternion((1,0,0),math.radians(-degrees))
    bpy.context.view_layer.update()
    thumb_ends={'Right':[(-.007,-.122,.008),(-.031,-.090,.009),(-.034,-.064,.006)],
                'Left':[(-.045,-.095,-.025),(-.045,-.056,-.026),(-.045,-.029,-.026)]}
    if REV=='formation02':thumb_ends['Left']=[(-.045,-.080,-.025),(-.045,-.040,-.026),(-.045,-.013,-.026)]
    for side,ends in thumb_ends.items():
        for j,end in enumerate(ends,1):
            head=human.pose.bones[f'{side}HandThumb{j}'].head.copy()
            solver.orient_finger_segment(side,'Thumb',j,(weapon@Vector(end))-head,space='ARMATURE')
            bpy.context.view_layer.update()
    contact_fit=None
    if REV=='formation02':
        from solve_section_contacts import solve
        contact_fit=solve(human,item,weapon,solver,author)
    body=bpy.data.objects['Human_FP_Hands']
    # Repair only a private preview mesh; source blend and weight patch remain
    # byte-identical. All shape values are zero in this authoring preview.
    body.shape_key_clear()
    bm=bmesh.new();bm.from_mesh(body.data);bm.verts.ensure_lookup_table()
    eligible=[v for v in bm.verts if v.is_boundary and sum(g.weight for g in body.data.vertices[v.index].groups if 'Hand' in body.vertex_groups[g.group].name)>.5]
    before=len(bm.verts);ids=[v.index for v in eligible]
    bmesh.ops.remove_doubles(bm,verts=eligible,dist=.002)
    bm.to_mesh(body.data);bm.free();body.data.update()
    group=body.vertex_groups.new(name='Preview skin correction')
    for v in body.data.vertices:
        mass=sum(g.weight for g in v.groups if 'Hand' in body.vertex_groups[g.group].name)
        if mass>.1:group.add([v.index],min(1,mass),'REPLACE')
    modifier=body.modifiers.new('Preview corrective skin','CORRECTIVE_SMOOTH')
    modifier.factor=.7;modifier.iterations=8;modifier.vertex_group=group.name
    modifier.smooth_type='LENGTH_WEIGHTED';modifier.use_pin_boundary=True
    bpy.context.view_layer.update()
    record={'status':'Private static corrective-mesh study; requires visual review',
        'source_pose':str(BASE.relative_to(ROOT)),'contact_fit':contact_fit,'formation':'Complete primary finger wrap and support palm/MCP alignment; authored 3D thumb paths','basis':{b.name:[list(r) for r in b.matrix_basis] for b in human.pose.bones},'boundary_vertices_considered':ids,
        'vertices_before':before,'vertices_after':len(body.data.vertices),
        'shape_keys':'Cleared on private preview copy only; pose values were zero',
        'corrective_smooth':{'factor':.7,'iterations':8,'vertex_group':group.name},
        'rest_unchanged':solver.rest_unchanged(),'audit':audit(human,item)}
    (OUT/'pose.json').write_text(json.dumps(record,indent=2)+'\n')
    author.stage(scene);scene.cycles.samples=16;scene.cycles.use_denoising=True
    scene.render.resolution_x=900;scene.render.resolution_y=850
    scene.render.image_settings.file_format='JPEG';scene.render.image_settings.quality=93
    author.head_mask_for_render(body);mask_torso(body)
    for name,location,look,fov in [('side',(-.56,.14,.075),(0,-.015,0),32),('rear',(0,-.55,.133),(0,-.07,-.01),28)]:
        cam=author.camera(scene,name,weapon@Vector(location),weapon@Vector(look),fov)
        cam.data.shift_y=-.12 if name=='side' else -.025;scene.camera=cam
        scene.render.filepath=str(OUT/(name+'.jpg'));bpy.ops.render.render(write_still=True)
        if name=='side':
            original=[p.material_index for p in body.data.polygons]
            mask=next(i for i,m in enumerate(body.data.materials) if m.name.startswith('Review only'))
            for show in ('Right','Left'):
                hide='Left' if show=='Right' else 'Right'
                hidden={v.index for v in body.data.vertices if sum(g.weight for g in v.groups if body.vertex_groups[g.group].name.startswith(hide+'Hand') or body.vertex_groups[g.group].name==hide+'ForeArm')>.3}
                for polygon,index in zip(body.data.polygons,original):
                    polygon.material_index=mask if any(i in hidden for i in polygon.vertices) else index
                scene.render.filepath=str(OUT/(show.lower()+'_section.jpg'));bpy.ops.render.render(write_still=True)
            for polygon,index in zip(body.data.polygons,original):polygon.material_index=index


def launch():
    sys.path.insert(0,str(ROOT/'tools'))
    from development_storage import admit,LIMITS
    limits=dict(LIMITS)
    limits['reports']+=2*1024*1024  # Explicit user approval, 2026-12-02; process local.
    admission=admit(ROOT,report_bytes=320*1024,scratch_bytes=0,world_bytes=0,limits=limits)
    if OUT.exists():raise RuntimeError('Preserve previous evidence')
    inputs=[SOURCE/n for n in ('Human.px9_eclipse.blend','px9_motion.py','human_arm_solver.py',
        'author_px9_first_person.py','human_hand_weights.py','hand_weight_patch.json')]
    inputs += [BASE,Path(__file__),Path(__file__).with_name('audit_grip_pose.py'),Path(__file__).with_name('skin_pose_cost.py'),Path(__file__).with_name('solve_section_contacts.py'),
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
        try:exit_code=subprocess.run(command,stdout=log,stderr=subprocess.STDOUT,timeout=900).returncode
        except subprocess.TimeoutExpired:exit_code='timeout'
    record=dict(exit_code=exit_code,admission=admission,inputs=identities,
        unchanged_inputs=all(sha(ROOT/p)==v for p,v in identities.items()),
        provenance='Existing CC0 Eclipse/Human source; supplied BG5 CC0 helper. New static poses/renders CC0-1.0; original script 0BSD.',
        owned_files={p.name:sha(p) for p in OUT.iterdir() if p.is_file()})
    assert sum(p.stat().st_size for p in OUT.iterdir() if p.is_file())+16384<=320*1024
    (OUT/'run.json').write_text(json.dumps(record,indent=2)+'\n')
    print(json.dumps({'output':str(OUT),'exit_code':exit_code}))

if __name__=='__main__':render() if '--render' in sys.argv else launch()
