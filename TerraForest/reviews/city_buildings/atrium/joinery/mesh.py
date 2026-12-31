# SPDX-License-Identifier: 0BSD
"""Offline indexed mesh authoring for the reception fixtures. Metres, +Z to viewer."""
from array import array
from collections import defaultdict
from math import cos, sin, sqrt, pi, atan2, exp
from pathlib import Path
from struct import pack
from sys import byteorder
from zlib import compress

HERE = Path(__file__).parent
WHITE = "ffffff"
METAL = "d1d1cb"
FULL = (.001, .001, .999, .999)
MODELS = {}
VIEWS = defaultdict(list)


def add(a,b):
    return tuple(i+j for i,j in zip(a,b))


def sub(a,b):
    return tuple(i-j for i,j in zip(a,b))


def mul(a,f):
    return tuple(i*f for i in a)


def cross(a,b):
    x,y,z = a
    u,v,w = b
    return y*w-z*v, z*u-x*w, x*v-y*u


def unit(a):
    mag = sqrt(sum(i*i for i in a))
    assert mag > 1e-12
    return mul(a,1/mag)


def linear(rgb):
    return tuple((int(rgb[i:i+2],16)/255)**2.2 for i in (0,2,4))


def place(name, x, y, z, turn=0., lean=0., tint=WHITE, cell=0):
    c,s,r,t = cos(turn),sin(turn),cos(lean),sin(lean)
    VIEWS[name].extend((c*r,-c*t,s,x, t,r,0,y, -s*r,s*t,c,z, *linear(tint),float(cell)))


def uvrect(rect):
    x,y,u,v = rect
    return ((x,v),(u,v),(u,y),(x,y))


class Surface:
    def __init__(self):
        self.data = [array("f") for _ in range(4)]
        self.index = array("I")
        self.table = {}

    def vertex(self, p, n, uv, color):
        token = p,n,uv,color
        if token not in self.table:
            self.table[token] = len(self.table)
            for out,v in zip(self.data,token):
                out.extend(v)
        return self.table[token]


class Model:
    def __init__(self, name, shade=None):
        self.parts = defaultdict(Surface)
        assert name not in MODELS
        MODELS[name] = self
        self.shade = shade

    def face(self, mat, pts, rgb=WHITE, uv=None, normals=None, ao=1.):
        """Ordered CCW outside, reversed once for Godot's clockwise winding."""
        if normals is None:
            n = unit(cross(sub(pts[1],pts[0]),sub(pts[2],pts[0])))
            normals = [n]*len(pts)
        if uv is None:
            uv = uvrect(FULL)
        surface = self.parts[mat]
        ids = []
        col = linear(rgb)
        for p,n,tex in zip(pts,normals,uv):
            occlusion = self.shade(p,n,mat) if self.shade else 1.
            ids.append(surface.vertex(p,n,tex,(*col, min(1.,max(.05,ao*occlusion)))))
        for i in range(2,len(ids)):
            surface.index.extend((ids[0],ids[i],ids[i-1]))

    def plane(self, mat, x,y,z,w,h, rgb=WHITE, uv=FULL, ao=1., segments=(1,1)):
        sx,sy = segments
        u,v,u1,v1 = uv
        for a in range(sx):
            for b in range(sy):
                x0 = x+w*(a/sx-.5)
                y0 = y+h*(b/sy-.5)
                x1,y1 = x0+w/sx, y0+h/sy
                self.face(mat,[(x0,y0,z),(x1,y0,z),(x1,y1,z),(x0,y1,z)],rgb,
                          uvrect((u+(u1-u)*a/sx,v1+(v-v1)*(b+1)/sy,u+(u1-u)*(a+1)/sx,v1+(v-v1)*b/sy)),ao=ao)

    def panel(self, mat, x,y,z,w,h,d, rgb=WHITE, uv=FULL, ao=1., segments=(1,1), turn_grain=False):
        assert min(w,h,d)>0
        l,r,b,t,k,f = x-w*.5,x+w*.5,y-h*.5,y+h*.5,z-d*.5,z+d*.5
        rect = uvrect(uv)
        if turn_grain:
            rect = rect[1:]+rect[:1]
            self.face(mat,[(l,b,f),(r,b,f),(r,t,f),(l,t,f)],rgb,rect,ao=ao)
        else:
            self.plane(mat,x,y,f,w,h,rgb,uv,ao,segments)
        self.face(mat,[(r,b,k),(l,b,k),(l,t,k),(r,t,k)],rgb,rect,ao=ao)
        self.face(mat,[(l,t,f),(r,t,f),(r,t,k),(l,t,k)],rgb,rect,ao=ao)
        self.face(mat,[(l,b,k),(r,b,k),(r,b,f),(l,b,f)],rgb,rect,ao=ao*.81)
        self.face(mat,[(l,b,k),(l,b,f),(l,t,f),(l,t,k)],rgb,rect,ao=ao)
        self.face(mat,[(r,b,f),(r,b,k),(r,t,k),(r,t,f)],rgb,rect,ao=ao)

    def plate(self, mat, x,y,z,w,h,depth,radius,rgb=WHITE,bevel=.001,steps=4,uv=FULL):
        """Extrude a radiused outline with a rolled edge and continuous face UVs."""
        assert 0<radius<=min(w,h)/2
        bevel = min(bevel,depth*.44,radius*.7)
        outline = []
        for j,(sx,sy) in enumerate(((1,1),(-1,1),(-1,-1),(1,-1))):
            for i in range(steps+1):
                a = (j+i/steps)*pi*.5
                outline.append((x+sx*(w*.5-radius), y+sy*(h*.5-radius),cos(a),sin(a)))
        def ring(b, level):
            return [(a+dx*(radius-b),c+dy*(radius-b),z+level) for a,c,dx,dy in outline]
        def st(p):
            u,v,m,n=uv
            return u+(m-u)*(.5+(p[0]-x)/w),v+(n-v)*(.5-(p[1]-y)/h)
        k=depth*.5
        outer,shoulder,front = ring(0,-k),ring(0,k-bevel),ring(bevel,k)
        for i,p in enumerate(front):
            j=(i+1)%len(front)
            mid=(x,y,z+k)
            self.face(mat,[mid,p,front[j]],rgb,[st(mid),st(p),st(front[j])])
            self.face(mat,[outer[i],outer[j],shoulder[j],shoulder[i]],rgb,ao=.87)
            self.face(mat,[shoulder[i],shoulder[j],front[j],p],rgb)
        self.face(mat,list(reversed(outer)),rgb,list(map(st,reversed(outer))),ao=.74)

    def lathe(self, mat,x,y,profile,rgb=METAL,steps=20):
        """Rotate an axial section about Z. Profile pairs are (radius, depth)."""
        for (r0,z0),(r1,z1) in zip(profile,profile[1:]):
            norm = unit((z1-z0,0,r0-r1))
            for i in range(steps):
                a,b = i*2*pi/steps,(i+1)*2*pi/steps
                pts,ns,uv = [],[],[]
                for angle,r,z in ((a,r0,z0),(b,r0,z0),(b,r1,z1),(a,r1,z1)):
                    if r==0 and angle==b: continue
                    co,si=cos(angle),sin(angle)
                    pts.append((x+r*co,y+r*si,z))
                    ns.append((norm[0]*co,norm[0]*si,norm[2]))
                    uv.append((.5+co*r*3,.5+si*r*3+z))
                self.face(mat,pts,rgb,uv,ns)

    def tube(self, mat, path, radius, rgb=METAL, sides=12, oval=1.):
        """Parallel-transport a smooth elliptical section down a bent centreline."""
        prev = None
        distance = 0.
        for i,p in enumerate(path):
            tangent = unit(sub(path[min(i+1,len(path)-1)],path[max(i-1,0)]))
            if i==0: up = (0,1,0) if abs(tangent[1])<.96 else (0,0,1)
            across = unit(cross(up,tangent))
            up = unit(cross(tangent,across))
            ring,normals = [],[]
            for j in range(sides):
                a = j*2*pi/sides
                ring.append(add(p,add(mul(across,radius*cos(a)),mul(up,radius*oval*sin(a)))))
                normals.append(unit(add(mul(across,cos(a)),mul(up,sin(a)/oval))))
            if prev:
                old,ns = prev
                end=distance+sqrt(sum(x*x for x in sub(p,path[i-1])))*2
                for j in range(sides):
                    q=(j+1)%sides
                    self.face(mat,[old[j],old[q],ring[q],ring[j]],rgb,
                              [(distance,j/sides),(distance,(j+1)/sides),(end,(j+1)/sides),(end,j/sides)],
                              [ns[j],ns[q],normals[q],normals[j]])
                distance=end
            else:
                self.face(mat,list(reversed(ring)),rgb,[(.5,.5)]*sides)
            prev = ring,normals
        self.face(mat,ring,rgb,[(.5,.5)]*sides)


def save():
    assert byteorder == "little" and array("f").itemsize==array("I").itemsize==4
    raw=bytearray(b"OBJ3"+pack("<I",len(MODELS)))
    def label(s):
        raw.extend(pack("<I",len(s))+s.encode("ascii"))
    tris=0
    assert MODELS.keys()==VIEWS.keys()
    for name,obj in MODELS.items():
        label(name)
        buf=VIEWS[name]
        assert len(buf)%16==0 and len(buf)>0
        raw.extend(pack("<II",len(buf)//16,len(obj.parts)))
        raw.extend(array("f",buf).tobytes())
        for mat,s in obj.parts.items():
            label(mat)
            count=len(s.table)
            assert max(s.index)<count and len(s.index)%3==0
            raw.extend(pack("<II",count,len(s.index)))
            tris+=len(s.index)//3
            for values in s.data+[s.index]:
                raw.extend(values.tobytes())
    blob=pack("<I",len(raw))+compress(raw,6)
    target=HERE/"assets.tfmesh"
    if not target.exists() or target.read_bytes()!=blob:
        target.write_bytes(blob)
    print(len(MODELS),"assets,",sum(map(len,VIEWS.values()))//16,"placements,",tris,"unique triangles,",len(blob),"bytes")
