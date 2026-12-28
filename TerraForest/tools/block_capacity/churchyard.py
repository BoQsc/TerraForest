# SPDX-License-Identifier: 0BSD
"""Offline source for the isolated Hollow Yew cemetery. One metre per cell."""
from math import cos, sin, radians
from pathlib import Path
from random import Random

ASSET = Path(__file__).resolve().parents[2] / "reviews/cemetery/hollow_yew.tres"
LIME, SOOT, FIELD, PINE, SETTS = 2, 7, 8, 9, 10


def word(finish, shape, rotation):
    """Emit the native block format, including the three isolated profiles."""
    material = 0 if finish == PINE else 2
    if shape in (37, 38, 512):
        return (1 << 24) | ((finish+1) << 16) | (material << 14) | (rotation << 9) | (shape-1)
    pose = 4*(shape-1)+rotation if shape <= 8 else 32+24*(shape-9)+rotation
    value = (pose << 5) | (material << 3) | (finish & 7)
    if finish >= 8:
        return value + (0x800 if pose < 448 else 0xa800)
    return 0x4000 | (value & 16383) | ((value & 16384) << 1)


class Yard:
    def __init__(self):
        self.cells = {}
        self.props = []

    def cell(self, x, y, z, finish=FIELD, shape=1, rot=0):
        key = x,y,z
        if key in self.cells:
            raise ValueError(f"Duplicate block {key}")
        self.cells[key] = word(finish, shape, rot)

    def prop(self, name, x, y, z, angle=0, size=1):
        a,b = size*cos(radians(angle)),size*sin(radians(angle))
        pose = (a,0,b, 0,size,0, -b,0,a, x,y,z)
        self.props.append((name,pose))

    def grounds(self):
        c, p = self.cell, self.prop
        # The lower level has its own stone ceiling. Leave soil over it.
        for x in range(-14,14):
            for z in range(-14,17):
                if z in (-14,16) or x in (-14,13):
                    if z == 16 and -2 <= x < 2:
                        continue
                    gate = z == 16 and x in (-3,2)
                    pier = gate or (x in (-14,13) and z in (-14,-8,-2,4,10,16)) or (
                        z in (-14,16) and x in (-8,7))
                    c(x,-1,z,SOOT)
                    c(x,0,z)
                    if pier:
                        c(x,1,z,LIME)
                        if gate:
                            c(x,2,z,SOOT)
                            p("gate_finial",x+.5,3,z+.5)
                        else:
                            c(x,2,z,LIME,37)
                    elif z != 16 or x in (-3,2):
                        c(x,1,z,LIME,30,1 if z in (-14,16) else 0)
                elif (1 <= z <= 3 and -6 <= x < 6) or (z >= 4 and -2 <= x < 2):
                    c(x,-1,z,SETTS if x not in (-6,5) else LIME)
        for x in range(-2,2):
            c(x,-1,16,SETTS)
            c(x,-1,17,SETTS)
        rng = Random(1862)
        for side in (-1,1):
            p("gate",side*1.83,0,15.11,90*side)
            for column, offset in enumerate((3.7,6.35,8.85,11.25)):
                for row,z in enumerate((5.15,8.75,12.35,-1.9,-5.7,-9.6)):
                    if (row >= 3 and column < 2) or (row,column,side) in ((0,1,-1),(2,0,1),(4,3,1)):
                        continue
                    name = rng.choice(("stele","cross","round","round","stele"))
                    if column==0 and row==0:
                        name = "cross" if side < 0 else "round"
                    p(name,side*offset+rng.uniform(-.13,.13),0,z+rng.uniform(-.18,.18),
                      rng.uniform(-5,5),rng.uniform(.83,1.08))
            for z in (3.4,13.8):
                p("beacon",side*2.65,0,z)
            # Separate forged railing sections on the front wall.
            for x in range(3,13):
                if x not in (7,):
                    p("railing",side*(x+.5),1,16.5)

    def chapel(self):
        c,p = self.cell,self.prop
        for x in range(-5,5):
            for z in range(-8,1):
                if not (x in (-1,0) and -7<=z<=-2):
                    c(x,-1,z,SETTS if -2<=x<=1 else LIME)
                c(x,4,z,FIELD if z in (-8,0) or x in (-5,4) else LIME)
                if z in (-8,0) or x in (-5,4):
                    for y in range(4):
                        portal = z==0 and x in (-1,0)
                        alcove = z==0 and x in (-4,-3,2,3) and y in (1,2)
                        if portal and y < 2:
                            continue
                        if alcove:
                            c(x,y,0,LIME,37 if y==1 else 512)
                            c(x,y,-1,PINE)
                        else:
                            trim = x in (-5,4) and z in (-8,0) or z==0 and -2<=x<2 and y==2
                            c(x,y,z,LIME if trim else FIELD)
                if z >= -1 and -3 <= x <= 2:
                    if x in (-3,2):
                        c(x,5,z,LIME,35,0 if x<0 else 2)
                    else:
                        c(x,5,z,LIME if z==0 else SOOT)
                elif x in (-5,4) or z in (0,-8):
                    c(x,5,z,LIME,30,1 if z in (0,-8) else 0)
        # Bevelled drip course and four projecting pilasters from the reference.
        for x in range(-5,5):
            c(x,4,1,LIME,512)
            if x in (-5,-2,1,4):
                for y in range(4):
                    c(x,y,1,LIME,38,0 if x<0 else 1)
            if x in (-1,0):
                c(x,2,1,LIME,512)
        p("crest",0,6,-.05,0,1.15)
        p("relief",0,3.55,1.035,0,.76)
        for s in (-1,1):
            p("grille",3*s,1.285,1.074)
            p("leaf",s*.905,0,-.496,90*s)
            p("sconce",s*3.0,2.88,1.06)
            # Solid rails on both sides of the stair opening.
            for z in range(-7,-1):
                x = -2 if s<0 else 1
                c(x,0,z,FIELD)
                c(x,1,z,LIME,30)
                for y in range(-6,-1):
                    c(x,y,z,FIELD if y!=-2 else SOOT)
                c(x,-7,z,SOOT)
            for z in (-3,-6):
                p("sconce",s*3.94,1.62,z+.5,-90*s)
            p("chest",s*3,0,-5.7)
            p("sconce",s*.955,-1.34 if s<0 else -3.64,-3.85 if s<0 else -6.15,-90*s)
        for x in (-1,0):
            for z in range(-7,-1):
                c(x,z+1,z,LIME,3)
                for y in range(-7,z+1):
                    c(x,y,z,FIELD)

    def crypt(self):
        c,p = self.cell,self.prop
        # Nave, paired side galleries and the sanctuary beyond the last ribs.
        for z in range(-24,-7):
            for x in range(-10,10):
                inside = -4<=x<4 or -22<=z<=-10
                if not inside:
                    continue
                edge = (x in (-10,9) or z==-24 or
                        (z in (-22,-10) and (x < -4 or x >= 4)) or
                        (z==-8 and x not in (-1,0)))
                c(x,-7,z,LIME if x in (-2,1) else SETTS)
                c(x,-2,z,SOOT if x in (-4,3) or z in (-22,-18,-14,-10) else FIELD)
                if edge:
                    for y in range(-6,-2):
                        c(x,y,z,LIME if y==-6 else FIELD)
                    continue
                if x in (-4,3):
                    port = z in (-21,-20,-17,-16,-13,-12)
                    for y in range(-6,-2):
                        if port and y<-4:
                            continue
                        if port and y==-4:
                            # Quarter arch extruded along X.
                            c(x,y,z,LIME,11,3 if z in (-21,-17,-13) else 1)
                        else:
                            c(x,y,z,LIME if y==-3 else FIELD)
                elif z in (-22,-18,-14,-10):
                    if x in (-3,2):
                        for y in range(-6,-2):
                            c(x,y,z,SOOT if y==-6 else LIME)
                    elif x in (-2,1):
                        c(x,-4,z,LIME,35,10 if x<0 else 8)
                        c(x,-3,z,LIME)
                    elif x in (-1,0):
                        c(x,-3,z,LIME,11,2 if x<0 else 0)
                    elif x in (-9,8):
                        for y in range(-6,-2):
                            c(x,y,z,LIME)
                    else:
                        c(x,-3,z,LIME,512,0)
        for side in (-1,1):
            for z in (-10,-14,-18,-22):
                p("sconce",side*2.5,-4.43,z+1.055)
            for z in (-12,-16,-20):
                p("chest",side*7.65,-6,z+.47 if z==-20 else z,90*side)
                p("sconce",side*8.94,-4.37,z,-90*side)
            p("ossuary",side*6.45,-6,-20.97)
            p("ossuary",side*6.45,-6,-10.03,180)
            p("vigil",side*1.65,-6,-22.2)
        p("shrine",0,-6,-22.63)
        p("chest",0,-6,-20.4,90,.98)

    def data(self):
        lines = ['[gd_resource type="NativeBlockPrefab" format=3]', '', '[resource]',
                 'resource_name = "Hollow Yew | Cemetery and crypt"',
                 'attachment_envelope = AABB(-14, -7, -24, 28, 16, 42)',
                 'records = PackedInt32Array(' + ', '.join(
                     str(v) for pos,val in sorted(self.cells.items()) for v in (*pos,val)) + ')',
                 'model_attachments = [']
        items = []
        for name,pose in self.props:
            transform = ', '.join(f'{v:.7g}' for v in pose)
            items.append('{"model": "hollow_yew/'+name+'/v1", "transform": Transform3D('+transform+')}')
        lines.extend([',\n'.join(items), ']', ''])
        return '\n'.join(lines).encode()


def prefab():
    yard = Yard()
    yard.grounds()
    yard.chapel()
    yard.crypt()
    return yard.data()


if __name__ == "__main__":
    data = prefab()
    ASSET.parent.mkdir(parents=True,exist_ok=True)
    ASSET.write_bytes(data)
    print(ASSET, len(data))
