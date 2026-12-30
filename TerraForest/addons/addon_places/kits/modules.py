# SPDX-License-Identifier: 0BSD
"""Offline Places components. Distances are in cell metres, ranges half open."""
from itertools import product

# Ordered like TownYard.IDS. Keep physical damage materials distinct.
STONE, PINE, SETTS, ROOF, PARQUET, LINO, TREAD = range(7)
PHYSICAL = (2, 1, 2, 3, 1, 1, 3)


def word(finish, shape=1, turn=0):
    """Emit the installed Town & Yard 16-bit pose, including the upper bank."""
    if not (0 <= finish < 7 and 1 <= shape <= 36 and 0 <= turn < (4 if shape <= 8 else 24)):
        raise ValueError("Invalid native pose")
    pose = 4*(shape-1)+turn if shape <= 8 else 32+24*(shape-9)+turn
    return (0x800 if pose < 448 else 0xa800) + (pose << 5) + PHYSICAL[finish]*8 + finish


class Structure:
    def __init__(self, namespace):
        self.namespace = namespace
        self.cells = {}
        self.parts = []

    def cell(self, x, y, z, finish, shape=1, turn=0):
        pos = x, y, z
        if pos in self.cells:
            raise ValueError(f"Duplicate block at {pos}")
        self.cells[pos] = word(finish, shape, turn)

    def deck(self, x0, x1, z0, z1, elevation, finish, shape=8):
        for x, z in product(range(x0,x1), range(z0,z1)):
            self.cell(x, elevation-1, z, finish, shape)

    def part(self, model, x, y, z, turn=0):
        c, s = [(1,0),(0,1),(-1,0),(0,-1)][turn]
        self.parts.append((model, (c,0,s,0,1,0,-s,0,c,x,y,z)))

    def assemble(self, module, offset, turns=0, route=()):
        """Join a module, rotating about its grid origin (a corner, not a cell centre)."""
        if turns not in range(4) or not all(isinstance(n, int) for n in offset):
            raise ValueError("Placement requires whole cells and quarter turns")
        dx, dy, dz = offset

        def point(x, y, z):
            for _ in range(turns):
                x, z = -z, x
            return [x + dx, y + dy, z + dz]

        incoming = {}
        for (x,y,z), value in module.cells.items():
            cx,cy,cz = point(x+.5,y,z+.5)
            pos = int(cx-.5), cy, int(cz-.5)
            if pos in self.cells:
                raise ValueError(f"Duplicate block at {pos}")
            # In both Town & Yard banks the low two pose bits encode native yaw.
            incoming[pos] = (value & ~(3 << 5)) | ((((value >> 5)+turns) & 3) << 5)
        self.cells.update(incoming)
        for key, transform in module.parts:
            # Godot Transform3D text stores basis rows followed by origin.
            xrow, yrow, zrow = transform[:3], transform[3:6], transform[6:9]
            for _ in range(turns):
                xrow, zrow = tuple(-n for n in zrow), xrow
            self.parts.append((key, (*xrow, *yrow, *zrow, *point(*transform[9:]))))
        return [point(*p) for p in route]

    def serialize(self, title, envelope):
        records = ", ".join(str(n) for xyz, value in sorted(self.cells.items()) for n in (*xyz,value))
        parts = ",\n".join('{"model": "%s/%s/v1", "transform": Transform3D(%s)}' %
                            (self.namespace,key,", ".join(f"{n:.6g}" for n in pose))
                            for key,pose in self.parts)
        return ('[gd_resource type="NativeBlockPrefab" format=3]\n\n[resource]\n'
                f'resource_name = "{title}"\nattachment_envelope = AABB({", ".join(map(str,envelope))})\n'
                f'records = PackedInt32Array({records})\nmodel_attachments = [\n{parts}\n]\n').encode()


def flight(site, x, y, z, rise, width, reverse=False):
    """Straight run rising along X. Allow 10 cm clear each side for independent rails."""
    if rise < 1 or width < 1:
        raise ValueError("Positive rise and width required")
    for step in range(rise):
        at = x + (rise-1-step if reverse else step)
        for lane in range(width):
            site.cell(at,y+step,z+lane,TREAD,3,1 if reverse else 3)
            # An inverted closed gable fills precisely the wedge beneath each run.
            if y+step>0:
                site.cell(at,y+step-1,z+lane,TREAD,35,8 if reverse else 10)
        for side in (z-.075,z+width+.075):
            site.part("stair_side",at+.5,y+step,side,2 if reverse else 0)


def guard(site, x, y, z, count, along_z=False):
    for i in range(count):
        step = i+.5
        site.part("guard",x if along_z else x+step,y,z+step if along_z else z,int(along_z))


def switchback(site, x, y, z, pairs=1, rise=3, width=2, rear_exits=(), frame=False):
    """Two side-by-side runs per storey, one service gap and full turn landings.
    Start on the front left. Leave the last landing open to a rear floor.
    Return the centreline route at floor height for authoring checks.
    """
    if pairs < 1 or width < 2 or rise < 2:
        raise ValueError("Need a storey and clearance for the returning flight")
    if frame and (width != 2 or rise != 3):
        raise ValueError("The steel frame fits 2 m wide flights with 3 m rise")
    a,b = x+width,x+width+rise
    front = z+2*width+1
    near,far = front-width*.5,z+width*.5
    west,east = x+width*.5,b+width*.5
    route = [[west,y,near]]
    for pair in range(pairs):
        floor = y+2*rise*pair
        flight(site,a,floor,front-width,rise,width)
        flight(site,a,floor+rise,z,rise,width,True)
        for left, level in [(b,floor+rise),(x,floor+2*rise)]:
            site.deck(left,left+width,z,front,level,TREAD)
            outer = left+width-.06 if left==b else left+.06
            guard(site,outer,level,z,2*width+1,True)
            guard(site,left,level,front+.075,width)
            if left==b or pair+1<pairs and level not in rear_exits:
                guard(site,left,level,z-.075,width)
            guard(site,b+.075 if left==b else a-.075,level,z+width,1,True)
        route.extend([[east,floor+rise,near],[east,floor+rise,far],
                      [west,floor+2*rise,far]])
        if pair+1<pairs:
            route.append([west,floor+2*rise,near])
    guard(site,a-.075,y+2*rise*pairs,front-width,width,True)
    if frame:
        # Bolted columns stop at the last landing on their respective sides.
        for post, levels in [(x-.12, 2*pairs), (b+width+.12, 2*pairs-1)]:
            for side in (z+.28, front-.28):
                for i in range(levels):
                    site.part("leg",post,y+rise*i,side)
            for i in range(levels):
                site.part("cross_brace",post,y+rise*i,(z+front)/2,1)
    return route


def hip(site,x,z,y,side):
    """Square 1:2 hipped sheet roof with native low, high, hip and seam pieces."""
    if side < 4 or side%4:
        raise ValueError("Use full two-cell phases on each side")
    for i,j in product(range(side),repeat=2):
        distances = [i,j,side-1-i,side-1-j]
        ring = min(distances)
        sides = {n for n,d in enumerate(distances) if d==ring}
        corner = len(sides)>1
        turn = next(n for n in sides if not corner or (n+1)%4 in sides)
        h = y+ring//2
        site.cell(x+i,h,z+j,ROOF,(24 if corner else 19)+ring%2,turn)
        if ring and ring%2==0 and not corner:
            site.cell(x+i,h-1,z+j,ROOF,21,turn)
