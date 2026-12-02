# SPDX-License-Identifier: 0BSD
"""Read-only evaluated-skin audit of one saved static study; stdout only."""
import json
from pathlib import Path
import sys

import bpy
from mathutils import Matrix

ROOT = Path(__file__).resolve().parents[2]
SOURCE = ROOT/'addons/characters/runtime/px9/source'
sys.path.insert(0,str(SOURCE))
sys.path.insert(0,str(SOURCE/'validation'))
import author_px9_first_person as author
import contact_probe as probe

def audit(human, item):
    body = bpy.data.objects['Human_FP_Hands']
    inverse = item.evaluated_get(bpy.context.evaluated_depsgraph_get()).matrix_world.inverted()
    points,faces = probe.evaluated_mesh(body,inverse)
    families = ('Index','Middle','Ring','Pinky','Thumb')
    labels = [side+family for side in ('R','L') for family in families]
    regions = {label:set() for label in labels}
    weights = []
    for vertex in body.data.vertices:
        row = {}
        for group in vertex.groups:
            name = body.vertex_groups[group.group].name
            for side,short in (('Right','R'),('Left','L')):
                if name.startswith(side+'Hand') and name[-1:] in ('1','2','3'):
                    name = 'RightHand'+short+name[len(side+'Hand'):]
                    break
            row[name] = group.weight
        weights.append(row)
        masses = {label:sum(row.get('RightHand'+label+str(j),0) for j in (1,2,3)) for label in labels}
        label = max(masses,key=masses.get)
        if masses[label]>=.45:regions[label].add(vertex.index)
    pairs = tuple((a,b) for i,a in enumerate(labels) for b in labels[i+1:])
    crossings = probe.distal_self_contacts(points,faces,regions,weights,pairs)
    whole_regions={'Right':set(),'Left':set()}
    whole_weights=[]
    for vertex in body.data.vertices:
        actual={body.vertex_groups[g.group].name:g.weight for g in vertex.groups}
        row={}
        for side in ('Right','Left'):
            mass=sum(v for name,v in actual.items() if name.startswith(side+'Hand'))
            if mass>=.5:whole_regions[side].add(vertex.index)
            row['RightHand'+side+'2']=mass
        whole_weights.append(row)
    whole_crossings=probe.distal_self_contacts(points,faces,whole_regions,whole_weights,(('Right','Left'),))
    frame = probe.MeshVolume(*probe.evaluated_mesh(bpy.data.objects['Frame'],inverse))
    samples = probe.surface_samples(points,faces,regions,'centroids')
    contacts = probe.summarize_samples(samples,frame)
    weapon_points=[];weapon_faces=[]
    for name in author.PARTS:
        if name=='EjectedCase':continue
        part_points,part_faces=probe.evaluated_mesh(bpy.data.objects[name],inverse)
        offset=len(weapon_points)
        weapon_points.extend(part_points)
        weapon_faces.extend(tuple(j+offset for j in face) for face in part_faces)
    weapon=probe.MeshVolume(weapon_points,weapon_faces,'Complete visible idle weapon')
    weapon_contacts=probe.summarize_samples(samples,weapon)
    palms={side:{vertex.index for vertex in body.data.vertices
        if sum(group.weight for group in vertex.groups
            if body.vertex_groups[group.group].name==side+'Hand')>.5}
        for side in ('Right','Left')}
    palm_contacts=probe.summarize_samples(probe.surface_samples(points,faces,palms,'centroids'),weapon)
    return dict(
        distal_crossings={k:v['strict_crossing_triangle_pairs'] for k,v in crossings.items() if v['strict_crossing_triangle_pairs']},
        whole_interhand_crossings=whole_crossings['Right-Left']['strict_crossing_triangle_pairs'],
        frame_max_depth_mm={k:v['max_inside_distance_mm'] for k,v in contacts.items()},
        frame_outer_grip_depth_mm={k:v['outer_grip_max_orthogonal_exit_mm'] for k,v in contacts.items()},
        complete_weapon_depth_mm={k:v['max_inside_distance_mm'] for k,v in weapon_contacts.items()},
        complete_weapon_samples_over_2mm={k:v['deep_samples_over_2mm'] for k,v in weapon_contacts.items() if v['deep_samples_over_2mm']},
        palm_weapon_max_depth_mm={k:v['max_inside_distance_mm'] for k,v in palm_contacts.items()},
        palm_weapon_min_outside_gap_mm={k:v['outside_min_distance_mm'] for k,v in palm_contacts.items()},
        limits='Finite skin sampling; distal triangle crossings exclude shared proximal webs and tangent contact.')


def main():
    revision = sys.argv[sys.argv.index('--')+1]
    scene,human,item,solver,attachment = author.setup()
    if revision == 'baseline':
        author.pose_idle(human,item,solver)
    else:
        study=revision if revision.startswith('reference_') else 'candidate_'+revision
        record = json.loads((ROOT/f'reports/px9_grip_review/{study}/pose.json').read_text())
        item.matrix_world = Matrix(record['right_hand_in_item']).inverted()
        for name,basis in record['candidate_basis'].items():
            human.pose.bones[name].matrix_basis = Matrix(basis)
    bpy.context.view_layer.update()
    print('STATIC_SKIN_AUDIT',json.dumps(dict(study=revision,**audit(human,item))))


if __name__ == '__main__':
    main()
