# SPDX-License-Identifier: 0BSD
"""Restart static grip authoring from shipped source; no rejected pose input.

256 KiB admitted report budget for two JPEGs and metadata, zero scratch/worlds/exports. Receipt-owned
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
REV=next((x.split('=',1)[1] for x in sys.argv if x.startswith('--study=')),'fit01')
assert REV in ('baseline','baseline_retry','01','02','03','04','05','fit01','fit02','fit03','fit04','fit05','fit06','fit07')
OUT=ROOT/('reports/px9_grip_review/projected_'+REV)
REPLAY=next((Path(x.split('=',1)[1]).resolve() for x in sys.argv if x.startswith('--replay=')),None)
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()

def render():
    import bpy
    from mathutils import Vector,Matrix,Euler,Quaternion
    from bpy_extras.object_utils import world_to_camera_view
    sys.path[:0]=[str(SOURCE),str(Path(__file__).parent)]
    import author_px9_first_person as author
    from reference_grip_preview import mask_torso
    from audit_grip_pose import audit
    scene,human,item,solver,_=author.setup();author.pose_idle(human,item,solver)
    weapon=author.motion.idle_transform()
    author.stage(scene);scene.cycles.samples=12;scene.cycles.use_denoising=True
    scene.render.resolution_x=900;scene.render.resolution_y=850
    scene.render.image_settings.file_format='JPEG';scene.render.image_settings.quality=93
    cams={}
    for name,location,look,fov in [('side',(-.56,.14,.075),(0,-.015,0),32),('rear',(0,-.55,.133) if REV in ('fit05','fit06','fit07') else (0,-.50,.12),(0,-.07,-.01),28)]:
        cam=author.camera(scene,name,weapon@Vector(location),weapon@Vector(look),fov)
        cam.data.shift_y=-.12 if name=='side' else -.025;cams[name]=cam
    bpy.context.view_layer.update()
    projections={n:c.calc_matrix_camera(bpy.context.evaluated_depsgraph_get(),x=900,y=850)@c.matrix_world.inverted()@weapon for n,c in cams.items()}
    def screen(v,view='side'):
        q=projections[view]@Vector((*v,1));return Vector(((q.x/q.w*.5+.5)*900,(.5-q.y/q.w*.5)*850))
    # Visible surface estimates mapped into the matched side view; hidden
    # joints are soft art-direction targets, never measured anatomy.
    targets={
      'Right':{'Thumb':[(675,320),(625,325),(570,355)],'Index':[(485,305),(460,335),(450,350)],
        'Middle':[(470,405),(470,430),(515,440)],'Ring':[(470,455),(490,480),(535,475)],'Pinky':[(490,505),(515,520),(550,510)]},
      'Left':{'Thumb':[(610,440),(490,430),(405,435)],'Index':[(450,485),(410,500),(430,520)],
        'Middle':[(425,535),(400,555),(430,575)],'Ring':[(450,585),(425,610),(455,625)],'Pinky':[(490,625),(475,650),(505,660)]}}
    if REV in ('fit04','fit05','fit06','fit07'):
        targets['Left'].update({'Index':[(440,485),(460,505),(520,505)],'Middle':[(420,540),(450,560),(520,555)],'Ring':[(445,595),(480,615),(540,605)],'Pinky':[(485,640),(515,655),(565,640)]})
        targets['Right']['Ring']=[(470,465),(490,490),(535,490)]
        targets['Right']['Pinky']=[(490,520),(515,540),(550,535)]
    if REV in ('fit06','fit07'):
        targets={side:{f:[(x,y-45) for x,y in pts] for f,pts in fingers.items()} for side,fingers in targets.items()}
    from mathutils.bvhtree import BVHTree
    sys.path.insert(0,str(SOURCE/'validation'))
    import contact_probe
    verts,faces=contact_probe.evaluated_mesh(bpy.data.objects['Frame'],weapon.inverted())
    volume=BVHTree.FromPolygons(verts,faces,all_triangles=False)
    def clearance(point,radius):
        hit,normal,_,distance=volume.find_nearest(point)
        if hit is None:return 0
        signed=distance if (point-hit).dot(normal)>=0 else -distance
        return max(0,radius-signed)**2
    skin_vertices,skin_faces=verts,faces
    if REV in ('fit06','fit07'):
        skin_vertices=[];skin_faces=[]
        for name in author.PARTS:
            if name=='EjectedCase':continue
            vv,ff=contact_probe.evaluated_mesh(bpy.data.objects[name],weapon.inverted());offset=len(skin_vertices)
            skin_vertices.extend(vv);skin_faces.extend(tuple(i+offset for i in f) for f in ff)
    reports={};other_segments=[];other_volume=None
    skin_stage=False
    for side in ('Right','Left'):
        station=weapon.inverted()@human.pose.bones[side+'Hand'].matrix
        families=list(targets[side]);chains={};original={}
        for family in families:
            chain=[]
            for j in (1,2,3):
                b=human.data.bones[f'{side}Hand{family}{j}'];pb=human.pose.bones[b.name]
                chain.append((b.parent.matrix_local.inverted()@b.matrix_local,b.length,pb.location.copy()))
                original[b.name]=pb.rotation_quaternion.copy()
            chains[family]=chain
        from skin_pose_cost import HandSkin,ClosedSkin
        skin=HandSkin(bpy.data.objects['Human_FP_Hands'],human,weapon,side,contact_probe.MeshVolume(skin_vertices,skin_faces))
        if REV in ('fit04','fit05','fit06','fit07'):skin.other_radius=.0105
        if REV in ('fit05','fit06','fit07'):skin.exact=True;skin.other=other_volume
        values=[0.]*6;spec={}
        for family in families:
            spec[family]=len(values)
            if family=='Thumb':values.extend([0.]*9)
            else:
                values.extend([-math.degrees(human.pose.bones[f'{side}Hand{family}{j}'].rotation_quaternion.to_euler().x) for j in (1,2,3)])
                values.append(math.degrees(human.pose.bones[f'{side}Hand{family}1'].rotation_quaternion.to_euler().z) if REV in ('fit05','fit06','fit07') else 0.)
        start=list(values)
        limits=[(-75,75)]*3+[(-55,55)]*3 if REV=='fit07' and side=='Left' else [(-45,45)]*3+[(-55,55)]*3
        for f in families:
            if f=='Thumb':limits += [(-60,60)]*9
            elif REV=='fit07' and side=='Left':limits += [(40,85),(55,100),(15,55),(-8,8)]
            else:limits += [(-35,100),(-25,115),(-20,100),(-45,45)]
        if REV=='fit07' and side=='Left':
            values[:3]=[58,-5,0]
            for i,f in enumerate(('Index','Middle','Ring','Pinky')):
                k=spec[f];values[k:k+4]=[60+3*i,80,35,-3+2*i]
            start=list(values)
        def evaluate(v,detail=False):
            hand=station.copy();hand.translation+=Vector(v[:3])*.001
            hand=Matrix.LocRotScale(hand.translation,hand.to_quaternion()@Euler(tuple(math.radians(x) for x in v[3:6])).to_quaternion(),Vector((1,1,1)))
            points={};quats={};cost=0;distal={};matrices={side+'Hand':hand};segments=[]
            for family in families:
                at=hand;k=spec[family];points[family]=[]
                for j,(rest,length,loc) in enumerate(chains[family]):
                    name=f'{side}Hand{family}{j+1}'
                    if family=='Thumb':q=original[name]@Euler(tuple(math.radians(x) for x in v[k+3*j:k+3*j+3])).to_quaternion()
                    else:
                        q=Quaternion((1,0,0),math.radians(-v[k+j]))
                        if j==0:q=Quaternion((0,0,1),math.radians(v[k+3]))@q
                    at=at@rest@Matrix.LocRotScale(loc,q,Vector((1,1,1)))
                    matrices[name]=at.copy()
                    end=at@Vector((0,length,0));points[family].append(end);quats[name]=q
                    if j>=1:segments.append((family,at.translation.copy(),end.copy()))
                    if REV=='fit02':
                        radius=.010 if family=='Thumb' else .008
                        cost+=sum(clearance(at.translation.lerp(end,t),radius) for t in (0,.5,1))*2e7
                        if j>=1:distal.setdefault(family,[]).extend([at.translation.lerp(end,.5),end])

                    cost+=(screen(end)-Vector(targets[side][family][j])).length_squared*(1 if j==2 else .35)*(.03 if REV in ('fit05','fit06','fit07') and side=='Right' and family in ('Middle','Ring','Pinky') else .25 if REV=='fit07' and side=='Left' and family!='Thumb' else 1)
            if REV=='fit02':
                for i,f in enumerate(families):
                    for g in families[i+1:]:
                        cost+=sum(max(0,.018-(a-b).length)**2 for a in distal[f] for b in distal[g])*1e7
                cost+=clearance(hand@Vector((0,.065,0)),.019)*2e7
            if skin_stage:cost+=skin.cost(matrices,segments,other_segments)
            # Keep wrist translation and arbitrary thumb twists bounded; fit
            # the entire palm/finger formation together instead of one digit.
            cost+=sum((a-b)**2*.08 for a,b in zip(v,start))
            if REV=='fit07' and side=='Left':
                # Fit a complete support palm with one coherent finger stack.
                # The earlier +/-45 mm station limit forced compensating splay.
                cost+=sum((v[i]-start[i])**2*.8 for i in range(3))
                for a,b in zip(('Index','Middle','Ring'),('Middle','Ring','Pinky')):
                    ka,kb=spec[a],spec[b]
                    cost+=sum(max(0,abs(v[ka+j]-v[kb+j])-12)**2*4 for j in range(3))
                    cost+=(v[ka+3]-v[kb+3])**2*8
            if REV in ('fit04','fit05','fit06','fit07'):
                cost+=(screen(hand.translation)-Vector((820,425 if REV in ('fit06','fit07') else 470) if side=='Right' else (800,605 if REV in ('fit06','fit07') else 650))).length_squared*.5
            wrist_target=(670,695 if REV in ('fit06','fit07') else 740) if side=='Right' else (200,715 if REV in ('fit06','fit07') else 760)
            cost+=(screen(hand.translation,'rear')-Vector(wrist_target)).length_squared*.10
            thumb_target=(330,285 if REV in ('fit06','fit07') else 330) if side=='Right' else (300,360 if REV in ('fit06','fit07') else 405)
            cost+=(screen(points['Thumb'][-1],'rear')-Vector(thumb_target)).length_squared*.35
            return (cost,hand,quats,points) if detail else cost
        if REPLAY is not None:
            values=json.loads(REPLAY.read_text())['parameters'][side]
            assert len(values)==len(limits) and all(lo-1e-4<=x<=hi+1e-4 for x,(lo,hi) in zip(values,limits))
        else:
            score=evaluate(values)
            for step in (15,7,3,1):
                for sweep in range(10):
                    changed=False
                    for axis,(lo,hi) in enumerate(limits):
                        for sign in (-1,1):
                            trial=list(values);trial[axis]=max(lo,min(hi,values[axis]+step*sign));attempt=evaluate(trial)
                            if attempt<score:score,values,changed=attempt,trial,True
                    if not changed:break
            if REV in ('fit03','fit04','fit05','fit06','fit07'):
                skin_stage=True;score=evaluate(values)
                for step in (7,3,1):
                    for sweep in range(4):
                        changed=False
                        for axis,(lo,hi) in enumerate(limits):
                            for sign in (-1,1):
                                trial=list(values);trial[axis]=max(lo,min(hi,values[axis]+step*sign));attempt=evaluate(trial)
                                if attempt<score:score,values,changed=attempt,trial,True
                        if not changed:break
                skin_stage=False
        score,hand,quats,points=evaluate(values,True)
        target=weapon@hand;solver.solve_arm(side,target,pole=author.motion.arm_pole(side,target,human.data.bones[side+'ForeArm'].length))
        for name,q in quats.items():human.pose.bones[name].rotation_quaternion=q
        if side=='Right':item.matrix_world=hand.inverted()
        bpy.context.view_layer.update()
        if REV in ('fit05','fit06','fit07'):
            actual={b.name:weapon.inverted()@human.matrix_world@b.matrix for b in human.pose.bones}
            other_volume=ClosedSkin(skin.points(actual),skin.faces)
        other_segments=[('Other'+f,human.pose.bones[f'{side}Hand{f}{j}'].head.copy(),human.pose.bones[f'{side}Hand{f}{j}'].tail.copy()) for f in families for j in (2,3)]
        other_segments=[(f,weapon.inverted()@a,weapon.inverted()@b) for f,a,b in other_segments]
        reports[side]={'cost':score,'parameters':values,'station':[list(r) for r in hand],'screen_points':{f:[list(screen(p)) for p in pts] for f,pts in points.items()}}
    record={'status':'Internal full-formation fit; not approved','targets_are_estimates':True,'targets':targets,'fit':reports,'rest_unchanged':solver.rest_unchanged(),'audit':audit(human,item),'basis':{b.name:[list(r) for r in b.matrix_basis] for b in human.pose.bones}}
    if '--inspect-only' in sys.argv:
        print(json.dumps({'status':'In-memory section inspection; no capture allocated','fit':reports,'rest_unchanged':record['rest_unchanged'],'audit':record['audit']}))
        return
    (OUT/'pose.json').write_text(json.dumps(record,indent=2)+'\n')
    body=bpy.data.objects['Human_FP_Hands'];author.head_mask_for_render(body);mask_torso(body)
    for name,cam in cams.items():
        scene.camera=cam;scene.render.filepath=str(OUT/(name+'.jpg'));bpy.ops.render.render(write_still=True)

def launch():
    sys.path.insert(0,str(ROOT/'tools'))
    from development_storage import admit,LIMITS
    limits=dict(LIMITS)
    if REV=='fit07':limits['reports']+=2*1024*1024  # Explicit user approval, 2026-12-02; process local.
    admission=admit(ROOT,report_bytes=256*1024,scratch_bytes=0,world_bytes=0,limits=limits)
    if OUT.exists():raise RuntimeError('Preserve previous evidence')
    inputs=[SOURCE/n for n in ('Human.px9_eclipse.blend','px9_motion.py','human_arm_solver.py',
        'author_px9_first_person.py','human_hand_weights.py','hand_weight_patch.json')]
    inputs += [Path(__file__),Path(__file__).with_name('audit_grip_pose.py'),Path(__file__).with_name('skin_pose_cost.py'),
        Path(__file__).with_name('reference_grip_preview.py'),
        Path(__file__).with_name('match_grip_silhouette.py'),Path(__file__).with_name('grip_pose_preview.py'),
        ROOT/'issues/px9-handgun/reference/grip-helper.png']
    if REPLAY is not None:inputs.append(REPLAY)
    identities={str(p.relative_to(ROOT)):sha(p) for p in inputs}
    OUT.mkdir(parents=True)
    (OUT/'.retain').write_text('Pinned baseline restart comparison requested by user.\n')
    shutil.copyfile(__file__,OUT/'authoring_recipe.py')
    command=[r'C:\Program Files (x86)\Steam\steamapps\common\Blender\blender.exe',
        '--background','--factory-startup','--python-exit-code','3','--python',str(Path(__file__).resolve()),
        '--','--render','--study='+REV]+(['--replay='+str(REPLAY)] if REPLAY is not None else [])
    with (OUT/'blender.log').open('w') as log:
        try:exit_code=subprocess.run(command,stdout=log,stderr=subprocess.STDOUT,timeout=900).returncode
        except subprocess.TimeoutExpired:exit_code='timeout'
    record=dict(exit_code=exit_code,admission=admission,inputs=identities,
        unchanged_inputs=all(sha(ROOT/p)==v for p,v in identities.items()),
        provenance='Existing CC0 Eclipse/Human source; supplied BG5 CC0 helper. New static poses/renders CC0-1.0; original script 0BSD.',
        owned_files={p.name:sha(p) for p in OUT.iterdir() if p.is_file()})
    assert sum(p.stat().st_size for p in OUT.iterdir() if p.is_file())+16384<=256*1024
    (OUT/'run.json').write_text(json.dumps(record,indent=2)+'\n')
    print(json.dumps({'output':str(OUT),'exit_code':exit_code}))

if __name__=='__main__':render() if '--render' in sys.argv else launch()
