# SPDX-License-Identifier: 0BSD
"""Bake the original CC0 skiff as portable Godot 4 ArrayMesh resources."""
from base64 import b64encode
from hashlib import sha256
import json
from math import cos, sin, tau
from pathlib import Path
from struct import pack

OUT = Path(__file__).resolve().parents[1] / "addons/addon_boats"
OAK, HONEY, END, SEAM = "b56a36", "e3a358", "884326", "4d2b22"
IVORY, TAR, BRASS, RED = "fff0cc", "162d32", "dfaa52", "f45527"
PLANKS = ["c27a44", "ad6136", "d68a4c", "bd7038", "d08240"]


def sub(a, b):
    return tuple(x-y for x, y in zip(a, b))


def dot(a, b):
    return sum(x*y for x, y in zip(a, b))


def cross(a, b):
    x, y, z = a
    u, v, w = b
    return y*w-z*v, z*u-x*w, x*v-y*u


def octahedral(v):
    # Godot 4 packs unit normals into two unsigned 16-bit components.
    x, y, z = (c / sum(map(abs, v)) for c in v)
    if z < 0:
        x, y = (1-abs(y)) * (-1 if x < 0 else 1), (1-abs(x)) * (-1 if y < 0 else 1)
    return round((x+1)*32767.5), round((y+1)*32767.5)


class Mesh:
    def __init__(self):
        self.points = []
        self.normals = bytearray()
        self.colors = bytearray()
        self.indices = []

    def face(self, color, points, outward):
        # The sole narrows to a triangle against the stem.
        points = list(dict.fromkeys(points))
        a, b, c = points[:3]
        normal = cross(sub(b, a), sub(c, a))
        if dot(normal, outward) < 0:
            normal = tuple(-n for n in normal)
            points = points[::-1]
        # Clockwise triangles. The tangent shares the normal stream.
        tangent = cross(normal, (0, 1, 0) if abs(normal[1]) < .9*sum(map(abs, normal)) else (1, 0, 0))
        u, v = octahedral(tangent)
        first = len(self.points)
        self.points.extend(points)
        self.normals.extend(pack("<4H", *octahedral(normal), u, 32768+v//2)*len(points))
        self.colors.extend(bytes.fromhex(color+"ff")*len(points))
        for i in range(2, len(points)):
            edge = cross(sub(points[i-1], points[0]), sub(points[i], points[0]))
            assert dot(edge, edge) > 1e-16, "degenerate hull face"
            self.indices.extend((first, first+i, first+i-1))

    def loft(self, rings, colors, cap=None):
        """Join convex sections in order, e.g. a tapered plank or a shaft."""
        for a, b in zip(rings, rings[1:]):
            middle = tuple(sum(axis)/len(a) for axis in zip(*a))
            for i, p in enumerate(a):
                j = (i+1) % len(a)
                self.face(colors[i % len(colors)], [p, a[j], b[j], b[i]], sub(p, middle))
        if cap:
            for end, neighbor in ((0, 1), (-1, -2)):
                self.face(cap, rings[end], sub(rings[end][0], rings[neighbor][0]))

    def block(self, x, y, z, width, height, length, color, top=None):
        self.loft([[(x+i*width/2, y+j*height/2, z+k*length/2)
                    for i, j in [(-1,-1), (1,-1), (1,1), (-1,1)]] for k in (-1,1)],
                  [color, color, top or color, color], color)

    def save(self, name):
        lo = tuple(map(min, zip(*self.points)))
        size = sub(tuple(map(max, zip(*self.points))), lo)
        bounds = ", ".join(f"{n:.6f}" for n in lo+size)
        positions = b"".join(pack("<3f", *p) for p in self.points)
        indices = pack(f"<{len(self.indices)}H", *self.indices)
        # Array format version 2, position, normal, tangent, color and index.
        fmt = (1 << 35) | (1 << 12) | 15
        data = f'''[gd_resource type="ArrayMesh" format=4]

[resource]
_surfaces = [{{
"aabb": AABB({bounds}),
"attribute_data": PackedByteArray("{b64encode(self.colors).decode()}"),
"format": {fmt},
"index_count": {len(self.indices)},
"index_data": PackedByteArray("{b64encode(indices).decode()}"),
"primitive": 3,
"vertex_count": {len(self.points)},
"vertex_data": PackedByteArray("{b64encode(positions+self.normals).decode()}")
}}]
metadata/asset_license = "CC0-1.0"
'''
        (OUT / name).write_bytes(data.encode())
        print(name, len(self.indices)//3, "triangles", len(data), "bytes")


# Transom to stem (+Z). Half beam, sheer height and keel rise in metres.
STATIONS = [
    (-1.84,.555,.416,.105), (-1.56,.650,.371,.052),
    (-1.16,.736,.338,.023), (-.68,.798,.315,.005),
    (-.14,.822,.308,0), (.40,.809,.323,.007),
    (.88,.738,.355,.027), (1.25,.601,.404,.065),
    (1.56,.412,.466,.124), (1.79,.215,.523,.193),
    (1.96,.041,.575,.275),
]


def hull(paint, trim):
    # The outer strakes tint with saved paint. Rails, sheer stripe and inside
    # share the fixed timber mesh. Ends rake inwards towards the keel.
    for sign in (-1, 1):
        sections = []
        rails = []
        for z, w, h, rise in STATIONS:
            def pt(width, y, rake=0):
                return (sign*width, y, z-rake*z*.072)
            sections.append([
                pt(0,-.344+rise,1), pt(w*.60,-.282+rise,1),
                pt(w*.84,-.104+rise*.85,.6), pt(w*.925,.075+rise*.65,.35),
                pt(w*.965,h-.159,.15), pt(w*.974,h-.137,.12),
                pt(w*.99,h-.064,.05), pt(w,h), pt(max(0,w-.048),h),
                pt(max(0,w*.925-.048),.018+rise*.6,.35), pt(0,.018+rise*.6,.35),
            ])
            rails.append([pt(max(0,w-.068),h-.022), pt(w+.023,h-.022),
                          pt(w+.028,h+.017), pt(w+.012,h+.033), pt(max(0,w-.068),h+.033)])
        for a, b in zip(sections, sections[1:]):
            for j, color in enumerate(["667276","a0aeaf","dce5e4","ffffff",HONEY,
                                       IVORY,TAR,OAK,"627769",SEAM]):
                outside = (sign, -1 if j < 2 else 0, 0)
                if j >= 7:
                    outside = (-sign if j == 8 else 0, 1, 0)
                target = paint if j < 4 else trim
                target.face(color,[a[j],a[j+1],b[j+1],b[j]],outside)
        for end, direction in [(sections[0], -1), (sections[-1], 1)]:
            for j, color in enumerate(["889696","bbc4c5","e1e8e8","ffffff",HONEY,IVORY,TAR]):
                a, b = end[j:j+2]
                points = [a,b,(0,*b[1:])]
                if j:
                    points.append((0,*a[1:]))
                (paint if j < 4 else trim).face(color,points,(0,0,direction))
        trim.loft(rails, [SEAM,END,HONEY,"f0b467",OAK], END)
        for z, w, h, rise in STATIONS[1:-2]:
            trim.loft([[(sign*(x+dx),y,at+dz) for dx,dz in
                        [(-.022,-.025),(.022,-.025),(.022,.025),(-.022,.025)]]
                       for x,y,at in [(w*.90-.057,.019+rise*.6,z*.975),(w-.061,h-.012,z)]],
                      [END,OAK,END,OAK])
        # Bronze oarlock and the dark socket under each pivot.
        trim.block(sign*.725,.398,.94,.103,.071,.128,TAR,BRASS)
        trim.block(sign*.725,.446,.94,.044,.058,.043,BRASS)
    trim.block(0,.421,-1.839,1.148,.067,.097,END,HONEY)
    trim.block(0,.541,1.94,.118,.123,.082,END,HONEY)


def interior(mesh):
    # Slatted sole, two split thwarts with fastenings and end decks.
    for i, length in enumerate([1.62,2.14,2.48,2.55,2.58,2.55,2.48,2.14,1.62]):
        mesh.block((i-4)*.141,.053,.026,.134,.05,length,SEAM,PLANKS[i%5])
    for z, width in [(-.75,1.405),(.75,1.30)]:
        for side in (-1,1):
            mesh.block(side*.465,.133,z,.075,.19,.276,END)
            mesh.block(0,.194,z+side*.091,width,.075,.176,END,HONEY if side<0 else "dc9350")
            for dz in (-.105,.105):
                mesh.block(side*.585,.234,z+dz,.029,.006,.029,BRASS,TAR)
    for start, end in [(0,2),(7,10)]:
        for i in range(start,end):
            for k in range(3):
                rings = []
                for t in (k/3+.008, (k+1)/3-.008):
                    z,w,h,_ = (a*(1-t)+b*t for a,b in zip(STATIONS[i],STATIONS[i+1]))
                    rings.append([(s*(w-.036),h+offset,z) for s,offset in
                                  [(-1,-.068),(1,-.068),(1,-.013),(-1,-.013)]])
                mesh.loft(rings,[END,END,PLANKS[(i*3+k)%5],END],SEAM)
    # Low mooring cleat at the bow and a quartered rescue ring on the aft deck.
    for x in (-.069,.069):
        mesh.block(x,.49,1.565,.046,.09,.062,TAR)
    mesh.block(0,.543,1.565,.356,.041,.055,TAR,BRASS)
    for i in range(24):
        rings = []
        for j in (i,i+1):
            a = tau*j/24
            ring = []
            for k in range(8):
                b = tau*k/8
                radius = .224+.060*cos(b)
                x, z = cos(a)*radius, sin(a)*radius
                ring.append((x,.417-.114*z+.055*sin(b),z-1.493))
            rings.append(ring)
        mesh.loft(rings,[IVORY if i%6 in (0,5) else RED])


def oar(mesh):
    # Local +X runs from the rowlock towards the blade. Slightly ridged spoon.
    for start, end, r, color in [
            (-.63,-.44,.029,END),(-.44,-.075,.026,HONEY),(-.075,.075,.035,TAR),
            (.075,.106,.037,BRASS),(.106,.933,.027,HONEY)]:
        mesh.loft([[(x,r*cos(tau*i/8),r*sin(tau*i/8)) for i in range(8)]
                   for x in (start,end)], [color], color)
    blade = [(.90,.024),(.999,.063),(1.21,.097),(1.29,.102),(1.43,.107),(1.49,.082)]
    for (x,w),(x2,w2),color in zip(blade,blade[1:],[OAK,HONEY,IVORY,"197073",RED]):
        mesh.loft([[(at,dy,span*mult) for dy,mult in
                    [(.024,0),(.009,-1),(-.009,-1),(-.02,0),(-.009,1),(.009,1)]]
                   for at,span in ((x,w),(x2,w2))],[color],color if x2==1.49 else None)


if __name__ == "__main__":
    paint, trim, blade = Mesh(), Mesh(), Mesh()
    hull(paint,trim)
    interior(trim)
    oar(blade)
    paint.save("hull.tres")
    trim.save("joinery.tres")
    blade.save("oar.tres")
    manifest = OUT/"provenance.json"
    record = json.loads(manifest.read_text())
    for asset in record["assets"]:
        asset["sha256"] = sha256((OUT/asset["path"]).read_bytes()).hexdigest()
    manifest.write_bytes((json.dumps(record,indent=2)+"\n").encode())
    assert sum(p.stat().st_size for p in OUT.iterdir() if p.is_file()) <= 262144
