# SPDX-License-Identifier: 0BSD
"""Offline art helpers. Write native Godot MultiMeshes in metres, +Z to the street."""
from collections import defaultdict
from contextlib import contextmanager
from math import cos, sin, sqrt
from pathlib import Path

HERE = Path(__file__).parent
ROOT = "res://reviews/city_buildings/atrium/"
batches = defaultdict(list)
lights = []
origin = (0, 0, 0, 0)
counts = defaultdict(int)


def point(x, y, z):
    a, b, c, r = origin
    return a+x*cos(r)+z*sin(r), b+y, c+z*cos(r)-x*sin(r)


@contextmanager
def at(x, y, z, turn=0):
    global origin
    old = origin
    origin = (*point(x, y, z), old[3]+turn)
    try:
        yield
    finally:
        origin = old


def colour(rgb):
    return [(int(rgb[k:k+2], 16)/255)**2.2 for k in (0, 2, 4)]


def part(surface, rgb, x, y, z, w, h, d, turn=0, tilt=0, roll=0, shape="edge"):
    assert min(w, h, d) > 0
    angle = origin[3]+turn
    u, v, s, t, j, k = cos(angle), sin(angle), sin(tilt), cos(tilt), sin(roll), cos(roll)
    a, b, c = point(x, y, z)
    batches[(shape, surface)].extend([
        w*(u*k+v*s*j), h*(v*s*k-u*j), d*v*t, a,
        w*t*j, h*t*k, -d*s, b,
        w*(u*s*j-v*k), h*(u*s*k+v*j), d*u*t, c,
        *colour(rgb), 1])
    counts[surface] += 1


def box(rgb, *args, **kw):
    part("paint", rgb, *args, **kw)


def steel(rgb, *args, **kw):
    part("steel", rgb, *args, **kw)


def tube(rgb, x, y, z, diameter, height, surface="steel", **kw):
    part(surface, rgb, x, y, z, diameter, height, diameter, shape="round", **kw)


def rod(rgb, start, end, diameter, surface="steel"):
    from math import atan2, hypot
    dx, dy, dz = [b-a for a, b in zip(start, end)]
    tube(rgb, *[(a+b)/2 for a, b in zip(start, end)], diameter, sqrt(dx*dx+dy*dy+dz*dz),
         surface, turn=atan2(dx, dz), tilt=atan2(hypot(dx, dz), dy))


def lamp(x, y, z, strength=1, reach=4, tint="ffdfb6"):
    lights.append((point(x, y, z), strength, reach, tint))


# Albedo source, metallic, roughness, edge radius in metres, light emission.
surfaces = {
    "fibre": ("fibre", 0, .74, .002, 0),
    "stone": ("paving", 0, .68, .005, 0),
    "floor": ("resin", 0, .164, 0, 0),
    "grade": ("resin", 0, .66, 0, 0),
    "paint": ("resin", .07, .52, .0035, 0),
    "enamel": ("metal", .064, .43, .004, 0),
    "blue": ("metal", .29, .41, .003, 0),
    "steel": ("resin", .68, .325, .002, 0),
    "fabric": ("paving", 0, .84, .042, 0),
    "light": ("", 0, .3, .003, 3.88),
    "leaf": ("", 0, .48, 0, 0),
    "glass": ("", .14, .085, 0, 0),
    "frost": ("", .08, .55, 0, 0),
}
shapes = {
    "edge": ('BoxMesh', "subdivide_width = 2\nsubdivide_height = 2\nsubdivide_depth = 2"),
    "flat": ('BoxMesh', ""),
    "round": ('CylinderMesh', "height = 1.0\nradial_segments = 24\nrings = 0"),
    "oval": ('SphereMesh', "radial_segments = 10\nrings = 4"),
}


def fmt(n):
    return "0" if abs(n) < .0000005 else ("%.6f" % n).rstrip("0").rstrip(".")


def numbers(values):
    return ", ".join(map(fmt, values))


def export(detail=False, joinery=False):
    root = ROOT + ("detail/" if detail else "")
    lines = ["[gd_scene format=3]", "", "; SPDX-License-Identifier: CC0-1.0",
             "; Generated from the editable atrium.py study. See provenance.json."]
    for name in ("surface", "glass", "stage") + (("foliage",) if detail else ()):
        kind, ext = ("Script", "gd") if name == "stage" else ("Shader", "gdshader")
        lines.append(f'[ext_resource type="{kind}" path="{root}{name}.{ext}" id="{name}"]')
    nodes = ['[node name="Atrium" type="Node3D"]', 'script = ExtResource("stage")']
    if joinery:
        lines.append(f'[ext_resource type="Script" path="{ROOT}joinery/interior.gd" id="joinery"]')
        nodes.extend(["", '[node name="Joinery" type="Node3D" parent="."]', 'script = ExtResource("joinery")'])
    for shape, (kind, props) in shapes.items():
        lines.extend(["", f'[sub_resource type="{kind}" id="{shape}"]', props])
    for (shape, surf), buf in sorted(batches.items()):
        key = surf+"_"+shape
        tex, metal, rough, bevel, glow = surfaces[surf]
        clear = surf in ("glass", "frost", "front")
        shader = "glass" if clear else "surface"
        if detail and surf in ("tree", "leaf"):
            shader = "foliage"
        lines.extend(["", f'[sub_resource type="ShaderMaterial" id="mat_{key}"]',
                      f'shader = ExtResource("{shader}")',
                      f'shader_parameter/metal = {metal}', f'shader_parameter/sheen = {rough}'])
        if clear:
            lines.append(f'shader_parameter/opacity = {.57 if surf == "frost" else .16}')
        else:
            lines.extend([f'shader_parameter/edge = {bevel if shape == "edge" else 0}',
                          f'shader_parameter/power = {glow}', f'metadata/map = "{tex}"',
                          f'shader_parameter/boost = {1.56 if surf == "enamel" else 1.0}',
                          f'shader_parameter/polished = {str(surf=="floor").lower()}'])
        if detail:
            lines.append(f'metadata/finish = "{surf}"')
        assert len(buf) % 16 == 0
        lines.extend(["", f'[sub_resource type="MultiMesh" id="batch_{key}"]',
                      "transform_format = 1", "use_custom_data = true",
                      f'instance_count = {len(buf)//16}', f'mesh = SubResource("{shape}")',
                      "buffer = PackedFloat32Array("+numbers(buf)+")"])
        nodes.extend(["", f'[node name="{key}" type="MultiMeshInstance3D" parent="."]',
                      f'multimesh = SubResource("batch_{key}")',
                      f'material_override = SubResource("mat_{key}")'])
        if clear or glow:
            nodes.append("cast_shadow = 0")
    for number, (p, energy, size, tint) in enumerate(lights):
        nodes.extend(["", f'[node name="Pool{number}" type="OmniLight3D" parent="."]',
                      f'position = Vector3({numbers(p)})', f'light_energy = {energy}',
                      f'omni_range = {size}', 'omni_attenuation = 1.22', 'light_size = 0.0',
                      'light_specular = 0.0', f'shadow_enabled = {str(energy > 1.51).lower()}', f'light_color = Color({numbers(v**(1/2.2) for v in colour(tint))}, 1)'])
    target = (HERE / "detail" if detail else HERE) / "atrium.tscn"
    if joinery:
        target = HERE / "joinery" / "atrium.tscn"
    data = "\n".join(lines+[""]+nodes+[""]).encode()
    if not target.exists() or target.read_bytes() != data:
        target.write_bytes(data)
    print(sum(counts.values()), "instances in", len(batches), "batches,", len(lights), "lights,", len(data), "bytes")
