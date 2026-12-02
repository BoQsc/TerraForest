# SPDX-License-Identifier: 0BSD
"""Bounded contact deformation on a private, already posed preview mesh."""
from mathutils import Vector
from skin_pose_cost import ClosedSkin

def correct(body, weapon, author):
    import bpy
    import contact_probe
    bpy.context.view_layer.objects.active = body
    body.select_set(True)
    for modifier in list(body.modifiers):
        bpy.ops.object.modifier_apply(modifier=modifier.name)
    body.data.calc_loop_triangles()
    transform = weapon.inverted() @ body.matrix_world
    inverse = transform.inverted()
    points = [transform @ v.co for v in body.data.vertices]
    initial = [p.copy() for p in points]
    faces = [tuple(t.vertices) for t in body.data.loop_triangles]
    sides = {}
    for side in ('Right', 'Left'):
        sides[side] = {v.index for v in body.data.vertices
                       if sum(g.weight for g in v.groups if body.vertex_groups[g.group].name.startswith(side+'Hand')) > .5}
    hand = sides['Right'] | sides['Left']
    selected = [f for f in faces if all(i in hand for i in f)]
    right_faces = [f for f in faces if all(i in sides['Right'] for i in f)]
    vertices, weapon_faces = [], []
    for name in author.PARTS:
        if name == 'EjectedCase':
            continue
        vv, ff = contact_probe.evaluated_mesh(bpy.data.objects[name], weapon.inverted())
        offset = len(vertices)
        vertices.extend(vv)
        weapon_faces.extend(tuple(i+offset for i in f) for f in ff)
    volume = contact_probe.MeshVolume(vertices, weapon_faces)

    def weapon_delta(p):
        result = volume.probe(p, rays=1)
        span = volume.outer_grip_span(p)
        if span.get('inside_outer_grip'):
            exits = []
            for axis, key in ((0, 'x_interval_mm'), (1, 'y_interval_mm')):
                for sign, value in zip((-1, 1), span[key]):
                    delta = Vector()
                    delta[axis] = value*.001 + sign*.0002 - p[axis]
                    exits.append(delta)
            return min(exits, key=lambda d: d.length_squared)
        if result.get('inside') is True:
            delta = Vector(result['nearest_point_mm'])*.001-p
            if delta.length > 1e-8:
                return delta + delta.normalized()*.0002
        return Vector()

    def hand_delta(p, surface):
        if any(p[i] < surface.lo[i] or p[i] > surface.hi[i] for i in range(3)):
            return Vector()
        origin = p.copy()
        count = 0
        for _ in range(32):
            hit = surface.bvh.ray_cast(origin, surface.ray, 2)[0]
            if hit is None:
                break
            count += 1
            origin = hit+surface.ray*2e-7
        if count % 2:
            hit = surface.bvh.find_nearest(p)[0]
            delta = hit-p
            if delta.length > 1e-8:
                return delta+delta.normalized()*.0003
        return Vector()

    for iteration in range(16):
        right = ClosedSkin(points, right_faces)
        changes = {i: Vector() for i in hand}
        counts = dict.fromkeys(hand, 0)
        samples = [((i,), (1.,)) for i in hand]
        for f in selected:
            samples.extend(((f, (1/3, 1/3, 1/3)), (f, (.5, .5, 0)), (f, (.5, 0, .5)), (f, (0, .5, .5))))
        for ids, weights in samples:
            p = sum((points[i]*w for i, w in zip(ids, weights)), Vector())
            delta = weapon_delta(p)
            if all(i in sides['Left'] for i in ids):
                other = hand_delta(p+delta, right)
                delta += other
            if delta.length_squared < 1e-14:
                continue
            for i, w in zip(ids, weights):
                if w:
                    changes[i] += delta
                    counts[i] += 1
        for i in hand:
            if counts[i]:
                target = points[i]+changes[i]*(.85/counts[i])
                displacement = target-initial[i]
                if displacement.length > .006:
                    target = initial[i]+displacement.normalized()*.006
                points[i] = target
    offsets = []
    for i in hand:
        body.data.vertices[i].co = inverse @ points[i]
        delta = points[i]-initial[i]
        if delta.length > 1e-6:
            offsets.append([i, *[round(x*1000, 5) for x in delta]])
    body.data.update()
    bpy.context.view_layer.update()
    return {'scope': 'Private static mesh contact deformation; runtime integration requires a pose corrective after approval',
            'iterations': 16, 'maximum_allowed_displacement_mm': 6,
            'changed_vertices': len(offsets), 'weapon_space_offsets_mm': offsets}
