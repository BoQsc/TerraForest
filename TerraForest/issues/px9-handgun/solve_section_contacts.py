# SPDX-License-Identifier: 0BSD
"""Constrain complete authored hand sections against their actual skin surfaces."""
import math
from mathutils import Matrix, Vector, Quaternion
from skin_pose_cost import HandSkin, ClosedSkin

def solve(human, item, weapon, solver, author):
    import bpy
    import contact_probe
    vertices, faces = [], []
    for name in author.PARTS:
        if name == 'EjectedCase':
            continue
        vv, ff = contact_probe.evaluated_mesh(bpy.data.objects[name], weapon.inverted())
        offset = len(vertices)
        vertices.extend(vv)
        faces.extend(tuple(i + offset for i in f) for f in ff)
    probe = contact_probe.MeshVolume(vertices, faces)
    results = {}
    other = None
    for side in ('Right', 'Left'):
        station = weapon.inverted() @ human.pose.bones[side+'Hand'].matrix
        skin = HandSkin(bpy.data.objects['Human_FP_Hands'], human, weapon, side, probe)
        skin.exact = True
        skin.other = other
        skin.weapon_weight = 400
        families = ('Thumb', 'Index', 'Middle', 'Ring', 'Pinky')
        active = ('Middle', 'Ring', 'Pinky') if side == 'Right' else families[1:]
        names = [f'{side}Hand{f}{j}' for f in active for j in (1, 2, 3)]
        original = {f'{side}Hand{f}{j}': human.pose.bones[f'{side}Hand{f}{j}'].rotation_quaternion.copy()
                    for f in families for j in (1, 2, 3)}
        rest = {n: human.data.bones[n].parent.matrix_local.inverted() @ human.data.bones[n].matrix_local
                for n in original}
        locations = {n: human.pose.bones[n].location.copy() for n in original}
        values = [0.] * (3+len(names))
        limits = [(-6, 6)]*3 + [(-12, 12)]*len(names) if side == 'Right' else [(-12, 12)]*3 + [(-15, 15)]*len(names)

        def evaluate(v, detail=False):
            hand = station.copy()
            hand.translation += Vector(v[:3])*.001
            quats = {n: q.copy() for n, q in original.items()}
            for n, angle in zip(names, v[3:]):
                quats[n] = quats[n] @ Quaternion((1, 0, 0), math.radians(-angle))
            matrices = {side+'Hand': hand}
            for f in families:
                at = hand
                for j in (1, 2, 3):
                    n = f'{side}Hand{f}{j}'
                    at = at @ rest[n] @ Matrix.LocRotScale(locations[n], quats[n], Vector((1, 1, 1)))
                    matrices[n] = at
            score = skin.cost(matrices, []) + sum(x*x*3 for x in v[:3]) + sum(x*x*.25 for x in v[3:])
            return (score, hand, quats, matrices) if detail else score

        initial = score = evaluate(values)
        for step in (4, 2, 1):
            for sweep in range(2):
                changed = False
                for axis, (lo, hi) in enumerate(limits):
                    for sign in (-1, 1):
                        trial = list(values)
                        trial[axis] = max(lo, min(hi, values[axis]+sign*step))
                        attempt = evaluate(trial)
                        if attempt < score:
                            score, values, changed = attempt, trial, True
                if not changed:
                    break
        score, hand, quats, matrices = evaluate(values, True)
        target = weapon @ hand
        solver.solve_arm(side, target, pole=author.motion.arm_pole(side, target, human.data.bones[side+'ForeArm'].length))
        for n, q in quats.items():
            human.pose.bones[n].rotation_quaternion = q
        if side == 'Right':
            item.matrix_world = hand.inverted()
        bpy.context.view_layer.update()
        other = ClosedSkin(skin.points(matrices), skin.faces)
        results[side] = {'initial_cost': initial, 'final_cost': score, 'translation_mm_and_curl_deltas_degrees': values}
        print('SECTION_CONTACT_FIT', side, initial, score, flush=True)
    return results
