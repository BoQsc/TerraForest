# SPDX-License-Identifier: 0BSD
"""Static source-rig study only; never export or modify the shipped animations.

Run with normal Python. Output is receipt-owned and pinned for human review.
Only two ordinary studies may remain ready; pins require an explicit disposition.
"""
from pathlib import Path
import hashlib
import json
import math
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[2]
SOURCE = ROOT / 'addons/characters/runtime/px9/source'
REVISION = next((v.split('=',1)[1] for v in sys.argv if v.startswith('--revision=')), '01')
if REVISION not in ('01','02','03','04','05','06','07','08','09','10','11'):
    raise ValueError('Unknown study revision')
OUT = ROOT / ('reports/px9_grip_review/candidate_' + REVISION)


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def anatomy_metrics(human, item):
    import bpy
    sys.path.insert(0,str(SOURCE/'validation'))
    import contact_probe as probe
    body = bpy.data.objects['Human_FP_Hands']
    inverse = item.evaluated_get(bpy.context.evaluated_depsgraph_get()).matrix_world.inverted()
    points, faces = probe.evaluated_mesh(body,inverse)
    families = ('Index','Middle','Ring','Pinky','Thumb')
    regions, weights = probe.finger_regions(body,families)
    pairs = tuple((a,b) for i,a in enumerate(families) for b in families[i+1:])
    contacts = probe.distal_self_contacts(points,faces,regions,weights,pairs)
    frame = probe.MeshVolume(*probe.evaluated_mesh(bpy.data.objects['Frame'],inverse))
    samples = probe.surface_samples(points,faces,regions)
    contact = probe.summarize_samples(samples,frame)
    ratios = []
    for edge in body.data.edges:
        a,b = edge.vertices
        if not any(weights[j].get('RightHandThumb1',0)>.05 for j in (a,b)):
            continue
        rest = (body.data.vertices[a].co-body.data.vertices[b].co).length
        if rest > .001:
            ratios.append((points[a]-points[b]).length/rest)
    return dict(right_distal_crossing_pairs={k:v['strict_crossing_triangle_pairs'] for k,v in contacts.items()},
        right_frame_contact={k:dict(inside_samples=v['inside_samples'],max_depth_mm=v['max_inside_distance_mm'],
                                    outer_grip_depth_mm=v['outer_grip_max_orthogonal_exit_mm']) for k,v in contact.items()},
        thumb_web_edge_max_ratio=max(ratios),thumb_web_edges_over_2x=sum(v>2 for v in ratios),
        thumb_joint_local_degrees={f'Thumb{j}':[math.degrees(v) for v in human.pose.bones[f'RightHandThumb{j}'].rotation_quaternion.to_euler()] for j in (1,2,3)})


def fit_thumb(human,item):
    """Fit a connected CMC + two hinge chain, never independent world segments."""
    import bpy
    import random
    from mathutils import Matrix, Vector, Euler, Quaternion
    inverse = item.evaluated_get(bpy.context.evaluated_depsgraph_get()).matrix_world.inverted()
    hand = inverse @ human.matrix_world @ human.pose.bones['RightHand'].matrix
    bones = [human.data.bones[f'RightHandThumb{j}'] for j in (1,2,3)]
    parents = [human.data.bones['RightHand'],*bones[:2]]
    rests = [p.matrix_local.inverted() @ b.matrix_local for p,b in zip(parents,bones)]
    targets = [Vector(v) for v in ((-.002,-.133,-.015),(-.032,-.108,-.004),(-.035,-.080,-.004))]
    limits = [(-40,40),(-35,35),(-40,40),(-25,40),(-25,45)]
    def chain(values):
        qs = [Euler(tuple(math.radians(v) for v in values[:3]),'XYZ').to_quaternion(),
              Quaternion((1,0,0),math.radians(values[3])),Quaternion((1,0,0),math.radians(values[4]))]
        at = hand
        points = []
        for index,(rest,q) in enumerate(zip(rests,qs)):
            at = at @ rest @ q.to_matrix().to_4x4()
            if index:points.append(at.translation.copy())
        points.append(at @ Vector((0,bones[2].length,0)))
        return points,qs
    def cost(values):
        points,_ = chain(values)
        return sum((p-t).length_squared*w for p,t,w in zip(points,targets,(1,1,2))) + 1e-8*sum(v*v for v in values)
    randomizer = random.Random(901)
    starts = [[-17,2,9,15,3],[0,0,0,0,0]]
    starts += [[randomizer.uniform(a,b) for a,b in limits] for _ in range(10)]
    best = None
    for values in starts:
        score = cost(values)
        for step in (12,6,3,1,.3):
            for sweep in range(25):
                changed = False
                for axis,(lo,hi) in enumerate(limits):
                    for direction in (-1,1):
                        trial = list(values)
                        trial[axis] = max(lo,min(hi,values[axis]+direction*step))
                        attempt = cost(trial)
                        if attempt < score:
                            values,score,changed = trial,attempt,True
                if not changed:break
        if best is None or score < best[0]:best = score,values
    points,qs = chain(best[1])
    for j,q in enumerate(qs,1):human.pose.bones[f'RightHandThumb{j}'].rotation_quaternion=q
    bpy.context.view_layer.update()
    return dict(local_degrees=best[1],target_error_mm=[(p-t).length*1000 for p,t in zip(points,targets)])


def fit_thumb_surface(human,item):
    """Retain the complete original thumb chain; fit only CMC opposition.

    Score the actual skinned vertices, frame parity and web-edge strain at
    every trial, rather than assuming a skeleton endpoint proves contact.
    """
    import bpy
    from mathutils import Vector, Euler
    sys.path.insert(0,str(SOURCE/'validation'))
    import contact_probe as probe
    body = bpy.data.objects['Human_FP_Hands']
    inverse = item.evaluated_get(bpy.context.evaluated_depsgraph_get()).matrix_world.inverted()
    frame = probe.MeshVolume(*probe.evaluated_mesh(bpy.data.objects['Frame'],inverse))
    regions,weights = probe.finger_regions(body,('Thumb',))
    thumb_ids = sorted(regions['Thumb'])
    edges = []
    for edge in body.data.edges:
        a,b = edge.vertices
        if not any(weights[j].get('RightHandThumb1',0)>.05 for j in (a,b)):continue
        rest = (body.data.vertices[a].co-body.data.vertices[b].co).length
        if rest>.001:edges.append((a,b,rest))
    ids = set(thumb_ids)|{j for a,b,_ in edges for j in (a,b)}
    cmc = human.pose.bones['RightHandThumb1']
    original = cmc.rotation_quaternion.copy()
    target = Vector((-.036,-.075,-.004))
    evaluation_count = 0
    def evaluate(values):
        nonlocal evaluation_count
        evaluation_count += 1
        cmc.rotation_quaternion = original @ Euler(tuple(math.radians(v) for v in values),'XYZ').to_quaternion()
        bpy.context.view_layer.update()
        evaluated = body.evaluated_get(bpy.context.evaluated_depsgraph_get())
        mesh = evaluated.to_mesh()
        matrix = inverse @ evaluated.matrix_world
        points = {j:matrix@mesh.vertices[j].co for j in ids}
        evaluated.to_mesh_clear()
        depths = []
        for j in thumb_ids:
            finding = frame.probe(points[j],rays=1)
            envelope = frame.outer_grip_span(points[j])
            depth = finding['nearest_distance_mm'] if finding['inside'] is True else 0
            if envelope.get('inside_outer_grip'):depth = max(depth,envelope['span_depth_mm'])
            depths.append(depth)
        strain = max((points[a]-points[b]).length/rest for a,b,rest in edges)
        tip = inverse @ human.matrix_world @ human.pose.bones['RightHandThumb3'].tail
        score = sum(max(0,d-.25)**2 for d in depths)*30
        score += max(0,strain-1.8)**2*1000
        score += (tip-target).length_squared*1e6*.035
        score += sum(v*v for v in values)*.003
        return score,dict(cmc_delta_degrees=values,max_sampled_penetration_mm=max(depths),
                          web_max_edge_ratio=strain,tip_item=list(tip))
    best = None
    for values in ([0.,0.,0.],[-12.,0.,12.],[12.,0.,-12.]):
        score,detail = evaluate(values)
        for step in (10,5,2,1):
            for sweep in range(8):
                changed = False
                for axis in range(3):
                    for direction in (-1,1):
                        trial = list(values)
                        trial[axis] = max(-25,min(25,values[axis]+direction*step))
                        attempt,row = evaluate(trial)
                        if attempt<score:
                            values,score,detail,changed = trial,attempt,row,True
                if not changed:break
        if best is None or score<best[0]:best = score,values,detail
    evaluate(best[1])
    return dict(**best[2],evaluations=evaluation_count)


def fit_connected_thumb(human,item):
    import bpy
    from mathutils import Vector, Euler, Quaternion
    sys.path.insert(0,str(SOURCE/'validation'))
    import contact_probe as probe
    body=bpy.data.objects['Human_FP_Hands']
    inverse=item.evaluated_get(bpy.context.evaluated_depsgraph_get()).matrix_world.inverted()
    frame=probe.MeshVolume(*probe.evaluated_mesh(bpy.data.objects['Frame'],inverse))
    regions,weights=probe.finger_regions(body,('Thumb',))
    bones=[human.pose.bones[f'RightHandThumb{j}'] for j in (1,2,3)]
    initial=[b.rotation_quaternion.copy() for b in bones]
    edges=[]
    for edge in body.data.edges:
        a,b=edge.vertices
        if not any(weights[j].get('RightHandThumb1',0)>.05 for j in (a,b)):continue
        rest=(body.data.vertices[a].co-body.data.vertices[b].co).length
        if rest>.001:edges.append((a,b,rest))
    target=Vector((-.045,-.065,-.018))
    def evaluate(values):
        bones[0].rotation_quaternion=initial[0]@Euler(tuple(math.radians(v) for v in values[:3]),'XYZ').to_quaternion()
        for j in (1,2):bones[j].rotation_quaternion=initial[j]@Quaternion((1,0,0),math.radians(values[j+2]))
        bpy.context.view_layer.update()
        points,faces=probe.evaluated_mesh(body,inverse)
        samples=probe.surface_samples(points,faces,regions,'centroids')['Thumb']
        depths=[]
        for row in samples:
            finding=frame.probe(row['point'],rays=1);envelope=frame.outer_grip_span(row['point'])
            depth=finding['nearest_distance_mm'] if finding['inside'] is True else 0
            if envelope.get('inside_outer_grip'):depth=max(depth,envelope['span_depth_mm'])
            depths.append(depth)
        strain=max((points[a]-points[b]).length/rest for a,b,rest in edges)
        tip=inverse@human.matrix_world@bones[2].tail
        score=sum(max(0,d-.5)**2 for d in depths)*100
        score+=max(0,strain-2)**2*1000
        score+=(tip-target).length_squared*1e6*.35
        score+=sum(v*v for v in values)*.0005
        return score,dict(delta_degrees=values,max_sampled_depth_mm=max(depths),
                          thumb_web_max_ratio=strain,tip_item=list(tip),target_error_mm=(tip-target).length*1000)
    limits=((-45,45),(-45,45),(-45,45),(-40,50),(-30,50))
    best=None
    for start in ([0.,0.,0.,0.,0.],[-20.,10.,-20.,10.,0.]):
        values=list(start);score,detail=evaluate(values)
        for step in (15,7,3,1):
            for sweep in range(10):
                changed=False
                for axis,(lo,hi) in enumerate(limits):
                    for direction in (-1,1):
                        trial=list(values);trial[axis]=max(lo,min(hi,values[axis]+direction*step))
                        attempt,row=evaluate(trial)
                        if attempt<score:values,score,detail,changed=trial,attempt,row,True
                if not changed:break
        if best is None or score<best[0]:best=score,values,detail
    evaluate(best[1])
    return best[2]


def fit_lower_fingers(human,item,complete_weapon=False):
    import bpy
    from mathutils import Quaternion
    sys.path.insert(0,str(SOURCE/'validation'))
    import contact_probe as probe
    body=bpy.data.objects['Human_FP_Hands']
    inverse=item.evaluated_get(bpy.context.evaluated_depsgraph_get()).matrix_world.inverted()
    if complete_weapon:
        points=[];faces=[]
        for name in ('Frame','Slide','Barrel','MuzzleHousing','GuideRod','Magazine','MagazineBase',
                     'Trigger','GripPanel_Left','GripPanel_Right','Takedown','SlideStop','MagazineRelease','FramePins','FrontSight','RearSight'):
            part_points,part_faces=probe.evaluated_mesh(bpy.data.objects[name],inverse);offset=len(points)
            points.extend(part_points);faces.extend(tuple(i+offset for i in face) for face in part_faces)
        frame=probe.MeshVolume(points,faces,'Complete held pistol')
    else:frame=probe.MeshVolume(*probe.evaluated_mesh(bpy.data.objects['Frame'],inverse))
    regions,weights=probe.finger_regions(body,('Middle','Ring','Pinky'))
    reports={}
    for family in ('Middle','Ring','Pinky'):
        bones=[human.pose.bones[f'RightHand{family}{j}'] for j in (1,2,3)]
        q=bones[0].rotation_quaternion.to_euler()
        values=[-math.degrees(q.x),-math.degrees(bones[1].rotation_quaternion.to_euler().x),
                -math.degrees(bones[2].rotation_quaternion.to_euler().x),math.degrees(q.z)]
        start=list(values)
        limits=((-10,80),(5,100),(0,65),(-35,10))
        def evaluate(values):
            for j,bone in enumerate(bones):
                bone.rotation_quaternion=Quaternion((1,0,0),math.radians(-values[j]))
                if j==0:bone.rotation_quaternion=Quaternion((0,0,1),math.radians(values[3]))@bone.rotation_quaternion
            bpy.context.view_layer.update()
            points,faces=probe.evaluated_mesh(body,inverse)
            samples=probe.surface_samples(points,faces,{family:regions[family]},'centroids')[family]
            depths=[];gaps=[]
            for row in samples:
                p=row['point'];finding=frame.probe(p,rays=1);envelope=frame.outer_grip_span(p)
                depth=finding['nearest_distance_mm'] if finding['inside'] is True else 0
                if envelope.get('inside_outer_grip'):depth=max(depth,envelope['span_depth_mm'])
                depths.append(depth)
                if depth==0:gaps.append(finding['nearest_distance_mm'])
            score=sum(max(0,d-.20)**2 for d in depths)*80
            score+=sum((a-b)**2 for a,b in zip(values,start))*.008
            # A useful curl contacts the grip, rather than escaping by
            # extending all three joints into open space.
            score+=max(0,min(gaps,default=10)-.8)**2*2
            return score,dict(curl_degrees=values[:3],splay_degrees=values[3],
                              max_sampled_depth_mm=max(depths),nearest_outside_mm=min(gaps,default=None))
        score,detail=evaluate(values)
        for step in (12,6,3,1,.3):
            for sweep in range(10):
                changed=False
                for axis,(lo,hi) in enumerate(limits):
                    for direction in (-1,1):
                        trial=list(values);trial[axis]=max(lo,min(hi,values[axis]+direction*step))
                        attempt,row=evaluate(trial)
                        if attempt<score:values,score,detail,changed=trial,attempt,row,True
                if not changed:break
        evaluate(values)
        reports[family]=detail
    return reports


def render():
    import bpy
    from mathutils import Matrix, Vector, Quaternion
    sys.path.insert(0, str(SOURCE))
    import author_px9_first_person as author
    motion = author.motion
    scene, human, item, solver, attachment = author.setup()
    author.stage(scene)
    scene.render.engine = 'CYCLES'
    scene.cycles.samples = 12
    scene.cycles.use_denoising = True
    scene.render.resolution_x = 1100
    scene.render.resolution_y = 850
    scene.render.image_settings.file_format = 'JPEG'
    scene.render.image_settings.quality = 90
    author.head_mask_for_render(bpy.data.objects['Human_FP_Hands'])
    views = [
        author.camera(scene, 'Review FP', (0,.03,1.65), (0,-1,1.65), 60),
        author.camera(scene, 'Review rear close', (-.12,.06,1.59), (-.12,-.40,1.425), 30),
        author.camera(scene, 'Review fingers', (.35,-.73,1.52), (-.12,-.40,1.425), 32),
    ]
    records = {}
    author.pose_idle(human,item,solver)
    original_fingers = {b.name:b.rotation_quaternion.copy() for b in human.pose.bones
                        if 'Hand' in b.name and b.name not in ('RightHand','LeftHand')}
    original_thumb_matrix = human.pose.bones['RightHandThumb1'].matrix.copy()
    for kind in (('before', 'candidate') if REVISION == '01' else ('candidate',)):
        if kind == 'candidate' and REVISION in ('08','09','10','11'):
            old=motion.RIGHT_HAND_IN_ITEM.copy()
            pivot=motion.idle_transform().inverted() @ human.pose.bones['RightHandThumb1'].head
            motion.RIGHT_HAND_IN_ITEM=(Matrix.Translation(pivot)
                @ Matrix.Rotation(math.radians(-10),4,'Z') @ Matrix.Translation(-pivot) @ old)
            motion.LEFT_SUPPORT_IN_ITEM.translation += Vector((-.014,.032,-.018))
            item.matrix_world=motion.RIGHT_HAND_IN_ITEM.inverted()
        elif kind == 'candidate' and REVISION == '07':
            old = motion.RIGHT_HAND_IN_ITEM.copy()
            pivot = Vector((0,-.080,-.035))
            motion.RIGHT_HAND_IN_ITEM = (Matrix.Translation(pivot)
                @ Matrix.Rotation(math.radians(20),4,'Z') @ Matrix.Translation(-pivot) @ old)
            motion.RIGHT_HAND_IN_ITEM.translation += Vector((0,.006,0))
            motion.LEFT_SUPPORT_IN_ITEM.translation += Vector((-.020,.040,-.018))
            item.matrix_world = motion.RIGHT_HAND_IN_ITEM.inverted()
        elif kind == 'candidate' and REVISION in ('04','05','06'):
            old = motion.RIGHT_HAND_IN_ITEM.copy()
            pivot = old @ Vector((0,human.data.bones['RightHand'].length,0))
            motion.RIGHT_HAND_IN_ITEM = (Matrix.Translation(pivot)
                @ Matrix.Rotation(math.radians(-6),4,'Z') @ Matrix.Translation(-pivot) @ old)
            motion.RIGHT_HAND_IN_ITEM.translation += Vector((.002,.002,-.004))
            motion.LEFT_SUPPORT_IN_ITEM.translation += Vector((-.008,.020 if REVISION=='06' else -.002,-.014))
            item.matrix_world = motion.RIGHT_HAND_IN_ITEM.inverted()
        elif kind == 'candidate' and REVISION == '03':
            old = motion.RIGHT_HAND_IN_ITEM.copy()
            pivot = old @ Vector((0,human.data.bones['RightHand'].length,0))
            motion.RIGHT_HAND_IN_ITEM = (Matrix.Translation(pivot)
                @ Matrix.Rotation(math.radians(-10),4,'Y') @ Matrix.Translation(-pivot) @ old)
            motion.RIGHT_HAND_IN_ITEM.translation += Vector((.004,.003,-.003))
            motion.LEFT_SUPPORT_IN_ITEM.translation += Vector((-.008,-.002,-.014))
            item.matrix_world = motion.RIGHT_HAND_IN_ITEM.inverted()
        elif kind == 'candidate':
            # Roll the palm around its middle knuckle, bringing its heel into
            # the backstrap; retain the pistol's original world placement.
            old = motion.RIGHT_HAND_IN_ITEM.copy()
            pivot = old @ Vector((0, human.data.bones['RightHand'].length, 0))
            turn = Matrix.Rotation(math.radians(12 if REVISION == '01' else 6), 4, 'Y')
            motion.RIGHT_HAND_IN_ITEM = Matrix.Translation(pivot) @ turn @ Matrix.Translation(-pivot) @ old
            motion.RIGHT_HAND_IN_ITEM.translation += Vector((-.006,.008,-.009))
            motion.LEFT_SUPPORT_IN_ITEM.translation += Vector((-.002,-.008,-.022))
            motion.RIGHT_GRIP = dict(motion.RIGHT_GRIP,
                Middle=(26,65,24), Ring=(34,68,25), Pinky=(38,66,28))
            motion.RIGHT_GRIP_SPLAY = {'Middle':-8, 'Ring':-10, 'Pinky':-8}
            # Cross the backstrap lower, then extend along the side rather
            # than forming the high, raised pinch silhouette.
            motion.RIGHT_THUMB_HOLD = ((-.80,.56,.05),(-.12,.99,.02),(.03,.998,-.02))
            if REVISION == '02':
                motion.RIGHT_HAND_IN_ITEM.translation += Vector((.004,-.002,.003))
                motion.RIGHT_GRIP = dict(motion.RIGHT_GRIP,
                    Middle=(18,70,20), Ring=(29,77,18), Pinky=(32,62,24))
                motion.RIGHT_GRIP_SPLAY = {'Middle':-15, 'Ring':-20, 'Pinky':-15}
                motion.RIGHT_THUMB_HOLD = ((-.90,.05,.43),(-.55,.80,.22),(.05,.99,.10))
            item.matrix_world = motion.RIGHT_HAND_IN_ITEM.inverted()
        records[kind] = author.pose_idle(human,item,solver)
        if REVISION in ('03','04','05','06','07','08','09','10','11'):
            # Keep joint-local digit articulation with the palm. Do not aim
            # each thumb segment independently in weapon/world space.
            for name,q in original_fingers.items():
                human.pose.bones[name].rotation_quaternion = q
            if REVISION == '03':
                human.pose.bones['RightHandThumb2'].rotation_quaternion = Quaternion((1,0,0),math.radians(-10))
                human.pose.bones['RightHandThumb3'].rotation_quaternion = Quaternion((1,0,0),math.radians(-5))
            elif REVISION == '04':
                records['thumb_fit'] = fit_thumb(human,item)
            elif REVISION == '05':
                records['thumb_fit'] = fit_thumb_surface(human,item)
            elif REVISION == '06':
                # Move a connected thumb chain at the CMC; preserve both
                # original distal joint rotations and their skin continuity.
                weapon = motion.idle_transform().to_quaternion()
                for side,rx,rz in (('Right',-20,10),('Left',5,15)):
                    bone = human.pose.bones[side+'HandThumb1']
                    before = bone.matrix.copy()
                    turn = Quaternion((0,0,1),math.radians(rz)) @ Quaternion((1,0,0),math.radians(rx))
                    turn = weapon @ turn @ weapon.inverted()
                    bone.matrix = Matrix.LocRotScale(before.translation,turn@before.to_quaternion(),Vector((1,1,1)))
                    bpy.context.view_layer.update()
                for family in ('Index','Middle','Ring','Pinky'):
                    bone=human.pose.bones['LeftHand'+family+'2']
                    bone.rotation_quaternion = bone.rotation_quaternion @ Quaternion((1,0,0),math.radians(-15))
                bone=human.pose.bones['RightHandIndex1']
                bone.rotation_quaternion = bone.rotation_quaternion @ Quaternion((1,0,0),math.radians(3))
            elif REVISION == '07':
                # Seat the whole right palm around the side of the grip;
                # retain its original connected thumb articulation and web.
                bone=human.pose.bones['LeftHandThumb1']
                before=bone.matrix.copy()
                weapon=motion.idle_transform().to_quaternion()
                turn=Quaternion((0,0,1),math.radians(30))@Quaternion((1,0,0),math.radians(10))
                turn=weapon@turn@weapon.inverted()
                bone.matrix=Matrix.LocRotScale(before.translation,turn@before.to_quaternion(),Vector((1,1,1)))
                bpy.context.view_layer.update()
            else:
                # Keep the web and connected right thumb at the original
                # clear backstrap contact, wrap the palm and lower digits.
                human.pose.bones['RightHandThumb1'].matrix=original_thumb_matrix
                bpy.context.view_layer.update()
                curls={'Middle':(20,60,22.5),'Ring':(35,65,20),'Pinky':(40,50,25)}
                for family,angles in curls.items():
                    for j,angle in enumerate(angles,1):
                        bone=human.pose.bones[f'RightHand{family}{j}']
                        bone.rotation_quaternion=Quaternion((1,0,0),math.radians(-angle))
                        if j==1:
                            bone.rotation_quaternion=Quaternion((0,0,1),math.radians(motion.RIGHT_GRIP_SPLAY[family]))@bone.rotation_quaternion
                human.pose.bones['RightHandIndex1'].rotation_quaternion=(Quaternion((0,0,1),math.radians(motion.RIGHT_INDEX_SPLAY['indexed']))
                    @ Quaternion((1,0,0),math.radians(2)))
                bpy.context.view_layer.update()
                bone=human.pose.bones['LeftHandThumb1'];before=bone.matrix.copy()
                weapon=motion.idle_transform().to_quaternion()
                turn=weapon@Quaternion((1,0,0),math.radians(30))@weapon.inverted()
                bone.matrix=Matrix.LocRotScale(before.translation,turn@before.to_quaternion(),Vector((1,1,1)))
                bpy.context.view_layer.update()
            bpy.context.view_layer.update()
            if REVISION in ('09','10','11'):
                if REVISION == '09':records['finger_fit']=fit_lower_fingers(human,item)
                elif REVISION == '10':
                    prior=json.loads((OUT.parent/'candidate_09/pose.json').read_text())
                    for name,basis in prior['candidate_basis'].items():
                        human.pose.bones[name].matrix_basis=Matrix(basis)
                    bpy.context.view_layer.update()
                    records['finger_fit']=prior['finger_fit']
                    records['thumb_fit']=fit_connected_thumb(human,item)
                else:
                    previous=json.loads((OUT.parent/'candidate_10/pose.json').read_text())
                    baseline=json.loads((OUT.parent/'candidate_09/pose.json').read_text())
                    for name,basis in previous['candidate_basis'].items():
                        human.pose.bones[name].matrix_basis=Matrix(basis)
                    for j in (1,2,3):
                        name=f'RightHandThumb{j}'
                        start=Matrix(baseline['candidate_basis'][name]).to_quaternion()
                        end=human.pose.bones[name].rotation_quaternion.copy()
                        human.pose.bones[name].rotation_quaternion=start.slerp(end,.9)
                    human.pose.bones['LeftHandThumb1'].rotation_quaternion=original_fingers['LeftHandThumb1']
                    bpy.context.view_layer.update()
                    records['finger_fit']=baseline['finger_fit']
            records['anatomy'] = anatomy_metrics(human, item)
        for index, camera in enumerate(views):
            scene.camera = camera
            scene.render.filepath = str(OUT / f'{kind}_{index}.jpg')
            bpy.ops.render.render(write_still=True)
        if kind == 'candidate':
            records['candidate_basis'] = {b.name:[list(row) for row in b.matrix_basis]
                for b in human.pose.bones if any(t in b.name for t in ('Hand','Arm','Shoulder'))}
            records['right_hand_in_item'] = [list(r) for r in motion.RIGHT_HAND_IN_ITEM]
            records['left_support_in_item'] = [list(r) for r in motion.LEFT_SUPPORT_IN_ITEM]
    assert solver.rest_unchanged()
    records['rest_unchanged'] = True
    records['status'] = 'Static candidate; awaiting user approval; no animation export'
    (OUT/'pose.json').write_text(json.dumps(records,indent=2)+'\n')


def launch():
    sys.path.insert(0,str(ROOT/'tools'))
    from development_storage import admit
    admission = admit(ROOT, report_bytes=1536*1024, scratch_bytes=0, world_bytes=0)
    if OUT.exists():
        raise RuntimeError('Review output already exists; preserve the earlier evidence.')
    ready = [p for p in OUT.parent.glob('*/run.json')
             if not (p.parent/'.retain').exists() and any(p.parent.glob('*.jpg'))]
    if len(ready) >= 2:
        raise RuntimeError('Two studies already ready; archive receipt-owned evidence before another run.')
    OUT.mkdir(parents=True)
    (OUT/'.retain').write_text('Pending user validation of static Eclipse grip. Preserve until reviewed.\n')
    source_files = [SOURCE/'Human.px9_eclipse.blend', SOURCE/'px9_motion.py', Path(__file__)]
    inputs = {str(p.relative_to(ROOT)):sha(p) for p in source_files}
    command = [r'C:\Program Files (x86)\Steam\steamapps\common\Blender\blender.exe',
               '--background','--factory-startup','--python',str(Path(__file__).resolve()),'--','--render','--revision='+REVISION]
    with (OUT/'blender.log').open('w') as log:
        result = subprocess.run(command,stdout=log,stderr=subprocess.STDOUT,timeout=240)
    assert inputs == {str(p.relative_to(ROOT)):sha(p) for p in source_files}
    owned = {p.name:sha(p) for p in OUT.iterdir() if p.is_file()}
    receipt = dict(status='awaiting user validation' if result.returncode==0 else 'render failed',
        exit_code=result.returncode,inputs=inputs,owned_files=owned,admission=admission,
        asset_terms='CC0-1.0; derivative of retained CC0 Human R11 / Eclipse source',
        retention='Pinned pending human review; after review keep at most two ready studies; archive exact receipt-owned files with tools/retained_artifacts.py before retirement.')
    (OUT/'run.json').write_text(json.dumps(receipt,indent=2)+'\n')
    print(json.dumps(dict(output=str(OUT),exit_code=result.returncode,bytes=sum(p.stat().st_size for p in OUT.iterdir() if p.is_file()))))


if __name__ == '__main__':
    render() if '--render' in sys.argv else launch()
