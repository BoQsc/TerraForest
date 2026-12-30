# SPDX-License-Identifier: 0BSD
"""Author the calibration survivor. Coordinates below are joint-local millimetres.
The GLB contains the unmodified concept as its UV source and opens in a T pose.
Rebuilds can retrieve that source from the previous GLB, without editing pixels.
"""
import argparse
from hashlib import sha256
import json
from math import cos, exp, pi, sin, sqrt
from pathlib import Path
import struct
import sys
import zlib

import numpy as np
import lower_body
import check_hands

ROOT = Path(__file__).resolve().parents[2]
TARGET = Path(__file__).with_name("survivor.glb")
ART = "214f7391dc13da67ff3ae1d3e8416f7af4cfe34bc6a8faa31f8ba28cb8dfd0da"
HAND = "ba9fdc510f05b1349eb5dccf88b36da656f90ce89f57c747cc841ac827b3916d"
DETAIL = "887851dcd1b167c2003c793937b7763b247a57b795de4a882ef292d85a91cb36"
FACE = "f1440985eb669b69a43a3ca554045c07f8f06ca9765886d92f8416bc72e51854"
SIZE = 1254
SCALE = .001
PLAID = 4
HEAD_SIDES = 48
EYES = np.array([0,1680,0])
SHOULDERS = np.array([0,1450,0])
parts = {}


def unit(v):
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-12)


def power(x, exponent):
    return np.sign(x) * abs(x)**exponent


class Part:
    def __init__(self, name, joint, axes=np.eye(3), material=0):
        self.name = name
        self.joint = np.array(joint)
        self.axes = np.array(axes)
        self.material = material
        self.points, self.faces, self.paint = [], [], []
        self.detail = {}
        self.collar = []
        self.blend = []
        self.ear_roots = {}
        parts[name] = self

    def grid(self, rows, close=True, caps=True):
        # Shared vertices around a continuous contour, with separate end fans.
        start = len(self.points)
        count = len(rows[0])
        for r, row in enumerate(rows):
            assert len(row) == count
            for i, (position, paint, *alternate) in enumerate(row):
                if alternate:
                    self.detail[len(self.points)]=alternate[0]
                self.points.append(position)
                self.paint.append(paint)
                if r > 0 and (close or i+1 < count):
                    a, b = start+(r-1)*count+i, start+(r-1)*count+(i+1)%count
                    self.faces.extend([(a, a+count, b), (b, a+count, b+count)])
        if caps:
            for index in (start, start+count*(len(rows)-1)):
                for i in range(1, count-1):
                    face = (index, index+i, index+i+1)
                    self.faces.append(face if index == start else face[::-1])

    def loft(self, profile, paint, n=16, power_x=1, shape=None):
        # Cross-section at Y with X/Z radii, Z and X offsets, and texture row.
        rings = []
        for y, rx, rz, cz, cx, v in profile:
            ring = []
            for i in range(n):
                t = 2*pi*i/n
                a, b = power(sin(t), power_x), power(cos(t), power_x)
                p = (cx+rx*a, y, cz-rz*b)
                if shape:
                    p = shape(*p, a, b, v)
                colour=paint(a,b,v,p)
                ring.append((p,*colour) if len(colour)==2 else (p,colour))
            rings.append(ring)
        self.grid(rings)


    def arrays(self):
        points = np.array(self.points, dtype=float)*SCALE
        faces = np.array(self.faces, dtype=np.uint16)
        p0, p1, p2 = (points[faces[:, i]] for i in range(3))
        normal = unit(np.cross(p1-p0, p2-p0))
        normals = np.zeros_like(points)
        for corners in faces.T:
            np.add.at(normals, corners, normal)
        normals = unit(normals)
        # Turn the front attachment into the adjoining cheek. Leave the
        # normals on the free edge and the groove behind each ear intact.
        for i,weight in self.ear_roots.items():
            cheek = unit(np.array([np.sign(points[i,0]),-.15,-.17]))
            normals[i] = unit((1-weight)*normals[i]+weight*cheek)
        assert np.all(np.linalg.norm(normals, axis=1) > .999)
        paint = np.array(self.paint)
        attributes = {"POSITION": points, "NORMAL": normals}
        attributes["TEXCOORD_0"] = paint[:, :2]/([1024,1536] if self.material==1 else SIZE)
        attributes["COLOR_0"] = np.clip(paint[:,2:], 0, 1)
        return attributes, faces

    def surfaces(self):
        # Form a UV seam only after generating continuous geometry normals.
        data,faces=self.arrays()
        if not self.detail:
            if self.material==PLAID:
                unwrap_sleeve(data,faces)
            yield self.material,data,faces
            return
        covered=np.isin(faces,list(self.detail)).all(axis=1)
        assert covered.any() and not covered.all()
        if self.collar:
            # Preserve the same bend and complexion on both sides of the
            # UV boundary. Ears are rigid and keep the original atlas.
            weights = np.zeros((len(self.points), 2))
            weights[:len(self.collar), 0] = self.collar
            weights[:len(self.blend), 1] = self.blend
            boundary = np.intersect1d(faces[~covered],faces[covered])
            weights[boundary,1] = 1
            for index, motion in self.lids.items():
                weights[index] = motion
        for material,group in ((self.material,faces[~covered]),(2,faces[covered])):
            used,inverse=np.unique(group.ravel(),return_inverse=True)
            arrays={key:value[used] for key,value in data.items()}
            if self.collar:
                arrays["TEXCOORD_1"] = weights[used]
            if material==3 or (self.name=="Torso" and material==0):
                # Opaque. Alpha carries the skin projection mask on the
                # moving lid loops, facial roughness or the hardware mask.
                arrays["COLOR_0"]=np.column_stack((arrays["COLOR_0"],self.roughness[used]))
            if material==2:
                colours=np.array([self.detail[i] for i in used])
                arrays["TEXCOORD_0"]=colours[:,:2]/SIZE
                arrays["COLOR_0"]=np.clip(colours[:,2:],0,1)
            yield material,arrays,inverse.reshape(group.shape)


def uv(x, y, value=1):
    return (x, y, value, value, value)


def vest(neck):
    chest = Part("Torso", (0, 980, 0))

    # Draped canvas follows the scapulae and turns over each clavicle.
    # Side and back panels use their own continuous cloth coordinates.
    rings=[]
    def canvas(p,tone=1):
        x,y,z=p
        u=940+174*np.arctan2(x,abs(z)+.1)
        v=1218-.94*y+.13*abs(z)
        return u,v,.72*tone,.81*tone,.99*tone
    for y,rx,rz,cz in [(-8,172,132,2),(0,183,140,1),(14,184,141,1),
                       (18,182,139,1),(24,179,138,2),(54,177,137,2),
                       (94,174,134,2),(152,170,132,3),(204,169,132,4),
                       (232,171,134,3),(255,172,135,3),(277,175,138,2),
                       (300,178,140,2),(349,183,144,0),(383,184,141,1),
                       (410,185,137,1),(437,183,131,1)]:
        ring=[]
        for i in range(48):
            a,b=power(sin(2*pi*i/48),.82),power(cos(2*pi*i/48),.82)
            x=rx*a
            scapula=8*exp(-((abs(x)-95)/73)**2)-4*exp(-(x/28)**2)
            z=cz-rz*b+max(0,-b)*scapula*exp(-((y-384)/114)**2)
            # Bias folds toward the armholes and hem. Leave the zipper bed flat.
            slack=abs(a)**1.4*exp(-((y-196)/176)**2)
            fold=slack*(3.3*sin(y*.052+3*b)+2.6*sin(.026*y+7*a-2*b))
            p=(x+a*fold,y, z-b*fold)
            tone={-8:.63,0:.83,14:1.05,18:.72}.get(y,.97)
            ring.append((p,uv(627,333),canvas(p,tone+.023*fold)))
        rings.append(ring)
    # Distinct shoulder, front and rear heights. The yoke curves downward
    # toward the end of the clavicle rather than terminating in a flat band.
    for rx,rz,side,front,back,tone in [
            (181,125,465,454,465,.99),(178,119,492,466,492,1),
            (173,113,514,475,515,1),(161,105,535,480,535,1),
            (142,97,545,484,550,1),(118,92,554,487,565,1),
            (98,91,563,489,575,1),(89,88,567,490,580,.86),
            (87,88,568,491,581,.47),(86,88,570,492,583,.68),
            (83,86,573,494,585,1.04),(77,81,577,498,588,.70),
            (75,80,578,499,589,.90),(73,78,577,498,588,.51),
            (71,76,561,482,570,.23)]:
        ring=[]
        for i in range(48):
            a,b=sin(2*pi*i/48),cos(2*pi*i/48)
            q=np.clip((rx-84)/94,0,1)
            x=rx*power(a,1-.18*q)
            y=side+((front if b>0 else back)-side)*b*b
            z=5-rz*power(b,1-.18*q)
            if b<0:
                z+=q*(-6*exp(-(x/27)**2)+7*exp(-((abs(x)-83)/58)**2))*(-b)
            else:
                y+=q*3*b*exp(-((abs(x)-74)/38)**2)
            p=(x,y,z)
            ring.append((p,uv(627,333),canvas(p,tone)))
        rings.append(ring)
    chest.grid(rings)

    tailoring(chest,rings,canvas)
    # Test the visible binding only. Its last folded edge is deliberately
    # buried against the neck. Compare in torso space at each collar height.
    verify_collar(rings[-8:-1], neck, SHOULDERS - chest.joint)


def tailoring(chest,rings,canvas):
    # Sample the actual triangles so the pockets and trim sit on the
    # draped panel. Coordinates are measured in the torso's local frame.
    tri=np.array(chest.points)[np.array(chest.faces)]
    origin=tri[:,0]
    ab,ac=tri[:,1]-origin,tri[:,2]-origin
    det=ab[:,0]*ac[:,1]-ab[:,1]*ac[:,0]
    inv=np.divide(1.,det,out=np.zeros_like(det),where=abs(det)>1e-6)

    def front(x,y):
        dx,dy=x-origin[:,0],y-origin[:,1]
        u=(dx*ac[:,1]-dy*ac[:,0])*inv
        v=(dy*ab[:,0]-dx*ab[:,1])*inv
        live=(inv!=0)&(u>=-1e-6)&(v>=-1e-6)&(u+v<=1.000001)
        z=np.min((origin[:,2]+u*ab[:,2]+v*ac[:,2])[live])
        assert z<0,(x,y,z)
        return z

    # Project across the crown of the shoulder as well as down each
    # side. A chord across the top would sink into the vest between rows.
    area=ab[:,0]*ac[:,2]-ab[:,2]*ac[:,0]
    inv_top=np.divide(1.,area,out=np.zeros_like(area),where=abs(area)>1e-6)
    def shoulder(x,z):
        dx,dz=x-origin[:,0],z-origin[:,2]
        u=(dx*ac[:,2]-dz*ac[:,0])*inv_top
        v=(dz*ab[:,0]-dx*ab[:,2])*inv_top
        live=(inv_top!=0)&(u>=-1e-6)&(v>=-1e-6)&(u+v<=1.000001)
        return np.max((origin[:,1]+u*ab[:,1]+v*ac[:,1])[live])

    for sign in (-1,1):
        trim=[]
        for j in range(12,37):
            row=min(j,48-j)
            band=[]
            x0=[177,172,157,145,137,133,132,132,132,132,132,132,132][row-12]
            for w,h,tone in [(-5,-1,.49),(-4,1.8,.82),(-3,3,1.08),(3,3,.78),(5,-1,.48)]:
                x=x0+w
                if row>=19:
                    z=5+(j-24)*17
                    p=np.array([x,shoulder(x,z),z])
                else:
                    contour=np.array([v[0] for v in rings[row]])
                    edge=contour[:13] if j<=24 else contour[24:11:-1]
                    p=np.array([x,*[np.interp(x,edge[:,0],edge[:,k]) for k in (1,2)]])
                p+=h*unit(np.array([x*.46,max(0,p[1]-425)*1.3,p[2]]))
                if row==12:p[0]-=4
                p[0]*=sign
                band.append((tuple(p),uv(627,333),canvas(p,tone)))
            if sign<0:band.reverse()
            trim.append(band)
        chest.grid(trim,close=False,caps=False)

    metal=[]
    # Flaps are distinct from the pouches. Keep the stitched edges of
    # the original workwear print registered to each raised piece.
    def patch(xc,yc,w,h,top_uv,bottom_uv,half,centre,flap):
        panel=[]
        for v in (0,.055,.15,.55,.88,.96,1):
            row=[]
            for u in (-1,-.91,-.76,-.34,0,.34,.76,.91,1):
                corner=(abs(u)**9)*(abs(v*2-1)**7)
                x=xc+u*(w/2-3*corner)
                y=yc+(v-.5)*(h-9*corner)-(1-u*u)*(3 if flap else 2)
                welt=abs(u)**12
                soft=1-(2*v-1)**8
                lift=(1-welt)*soft
                depth=11+4*lift-2*v-3*welt if flap else 1.4+8*lift+1.6*soft
                if not flap:depth+=lift*(1.9*sin(6*u+v)+1.3*sin(7*v-2*u))
                shade=.69+.31*lift if not flap else .75+.25*lift
                row.append(((x,y,front(x,y)-depth),uv(centre-half*u,bottom_uv+(top_uv-bottom_uv)*v,shade)))
            panel.append(row)
        chest.grid(panel,close=False,caps=False)
        # Return the lip and both sides into the cloth instead of leaving
        # a disconnected sheet at grazing angles.
        border=panel[0]+[r[-1] for r in panel[1:]]+panel[-1][-2::-1]+[r[0] for r in panel[-2:0:-1]]
        inset=[((x,y,front(x,y)+2),uv(st[0],st[1],.37)) for (x,y,z),st in border]
        chest.grid([inset,border],caps=False)
        if flap:
            # Low domed press studs on the free edge. A single workwear
            # surface carries the oxidised metal and the surrounding cloth.
            stud=[]
            for radius,depth,tone in [(4.8,11,.16),(4.5,15,.35),(3.2,16,.50),(.7,16.5,.58)]:
                loop=[]
                for j in range(10):
                    a=j*pi/5
                    x,y=xc+radius*cos(a),yc-6+radius*sin(a)
                    loop.append(((x,y,front(x,y)-depth),uv(627,238,tone)))
                stud.append(loop)
            metal.extend(range(len(chest.points),len(chest.points)+40))
            chest.grid(stud)

    for s in (-1,1):
        patch(s*92,350,83,100,278,338,24,627-s*66,False)
        patch(s*92,394,87,27,267,285,25,627-s*66,True)
        patch(s*96,158,103,127,411,489,33,627-s*73,False)
        patch(s*96,217,106,32,398,419,34,627-s*73,True)

    start=len(chest.points)
    tape=[]
    for j in range(1,26):
        x,y,z=rings[j][0][0]
        v=np.interp(y,[0,437,492],[546,258,229])
        row=[]
        for x,d,tint in [(-13,-1,.52),(-11,2,.84),(-6,3,.99),(-3,4,.69),(0,5,1),(3,4,.69),(6,3,.99),(11,2,.84),(13,-1,.52)]:
            if abs(x)<=3:metal.append(len(chest.points)+len(tape)*9+len(row))
            row.append(((x,y,z-d),uv(627-.66*x,v,tint)))
        tape.append(row)
    chest.grid(tape,close=False,caps=False)
    assert len(chest.points)==start+9*len(tape)
    pull=len(chest.points)
    chest.loft([(y,w,2.2,front(0,y)-d,0,v) for y,w,d,v in
                [(431,4,10,255),(433,5,11,254),(451,4,10,244),(456,5,8,239),(463,5,6,234)]],
               lambda a,b,v,p: uv(627-a*3,v),8,.65)
    chest.roughness=np.ones(len(chest.points))
    chest.roughness[metal]=.38
    chest.roughness[pull:]=.25


def verify_collar(binding, neck, offset):
    contour = np.array([[point for point, _ in ring] for ring in neck]) + offset
    for ring in binding:
        for i, ((x, y, z), *_) in enumerate(ring):
            # Interpolate between neck meridians, then up the chosen line.
            index, t = divmod(i * contour.shape[1] / len(ring), 1)
            a = int(index)
            line = (1-t)*contour[:, a] + t*contour[:, (a+1) % contour.shape[1]]
            radius = np.interp(y, line[:, 1], np.hypot(line[:, 0], line[:, 2]-5))
            if np.hypot(x, z-5) - radius < 1:
                raise ValueError(f"Less than 1 mm clearance at collar vertex {i}")


def neck_surface():
    # The upper trapezius broadens at the nape, wrapping into the vest.
    # Two tapered sternocleidomastoids run from behind the ears to the
    # notch between the clavicles. The caller continues these loops to
    # the chin and places the whole surface relative to the eye pivot.
    rings=[]
    # The lower rings sit inside the turned binding and follow its opening
    # all the way around. The throat emerges lower than the nape.
    for y,rx,rz,cz,fore,back in [
            (76,74,78,5,-4,85),(91,72,76,5,12,100),(102,71,75,5,23,112),
            (109,69,74,5,32,118),(115,64,70,7,46,122),(121,60,67,8,61,126),
            (127,57,64,9,78,131),(134,54,62,10,97,137),
            (141,53,61,11,107,143)]:
        ring=[]
        for i in range(HEAD_SIDES):
            a,b=sin(2*pi*i/HEAD_SIDES),cos(2*pi*i/HEAD_SIDES)
            front=max(0,b)
            rear=max(0,-b)
            rise=y+(fore-y)*front**2+(back-y)*rear**2
            tendon=exp(-((abs(a)-(.13+.0052*rise))/.154)**2-((rise-109)/70)**2)
            notch=exp(-(a/.16)**2-((rise-64)/19)**2)
            throat=exp(-(a/.23)**2-((rise-116)/12)**2)
            clavicle=exp(-((rise-59-abs(a)*24)/7.0)**2)*(1-exp(-(a/.19)**2))
            trap=exp(-((abs(a)-.45)/.30)**2-((rise-130)/37)**2)
            relief=front*(5.2*tendon+3.1*throat-4*notch+4*clavicle)
            p=(a*(rx+1.8*tendon),rise,cz-rz*b-relief+rear*(4*trap-1.6*exp(-(a/.16)**2)))
            light=.88+.094*tendon+.12*clavicle-.19*notch-.16*exp(-((rise-156)/26)**2)
            light-=.08*rear*exp(-(a/.15)**2)+.18*exp(-((y-102)/9)**2)
            # Use uninterrupted cheek skin from the same portrait on the throat.
            paint=(284-a*115,570+.74*rise+8*b,.74*light,.83*light,.95*light)
            ring.append((p,paint))
        rings.append(ring)
    return rings


def ear(head,side):
    # Helix outline in the atlas. The rim stands away from the head,
    # curling back into a lower lobe. The concha seats inside the rim.
    outline=[(310,644),(355,647),(398,665),(443,700),(477,747),(500,810),
             (508,869),(498,928),(478,997),(444,1053),(397,1097),(349,1131),
             (312,1176),(287,1200),(263,1215),(238,1221),(213,1218),
             (190,1205),(172,1182),(157,1138),
             (160,1057),(142,1015),(156,969),(171,895),(194,851),(181,784),
             (190,728),(212,690),(255,659),(283,648)]
    rows=[]
    # Distance along the concha, helix relief, then lobe depth relative
    # to its free edge. The softer lobe rounds into the cheek instead of
    # inheriting the curled cartilage or doubling back on the inner wall.
    # Redistribute a tiny ring inside the ear to the lobe outline. The two
    # fans and 13 rings of 30 still use 392 vertices per ear.
    start=len(head.points)
    for r,lip,depth in [(.19,0,0),(.34,0,0),(.46,0,0),
                         (.56,0,2.4),(.65,0,3.3),(.72,.3,3.9),(.80,2,4.2),
                         (.88,5.1,3.9),(.95,4.7,2.7),(1,1.3,0),
                         (.98,-2.5,-2.4),(.85,-6,-5.2),(.52,-14,-10)]:
        row=[]
        for i,(edge_u,edge_v) in enumerate(outline):
            # Round the lobe and the edge at the tragus independently of
            # the folds inside it. The rim rolls behind the skull at front.
            a,b=outline[i-1]
            c,d=outline[(i+1)%len(outline)]
            edge_u+=.20*(a+c-2*edge_u)
            edge_v+=.20*(b+d-2*edge_v)
            u=278+(edge_u-278)*r
            v=927+(edge_v-927)*r
            def bulge(a,b,w,h):
                return exp(-((u-a)/w)**2-((v-b)/h)**2)
            ridge=bulge(399,904,46,124)+bulge(362,838,55,59)+bulge(302,793,71,35)
            bowl=bulge(269,926,79,71)+.5*bulge(270,751,55,37)
            lobe=bulge(223,1137,96,95)
            tragus=bulge(183,926,42,66)
            curl=np.clip((u-184)/123,0,1)*np.clip((1160-v)/175,0,1)
            fork=bulge(310,855,39,47)+bulge(332,967,56,86)
            height=(69+.035*(u-182)-max(v-966,0)*.019+lip*(.50+.50*curl)
                    +4.9*ridge+2.7*fork-4.1*bowl+5.7*lobe+5.4*tragus)
            height+=3*bulge(272,927,122,155)+2.6*bulge(269,762,110,110)
            # A broad recessed attachment disappears inside the cheek and
            # the lobe, leaving only the free edge proud of the skin.
            height-=np.clip((r-.72)*4,0,1)*(6*bulge(166,938,65,194)+5*bulge(184,1155,69,101))
            if lip<0:height-=max(0,u-260)*.023
            lower=np.clip((edge_v-1020)/120,0,1)
            lower*=lower*(3-2*lower)
            roll=lower*(1 if lip<0 else np.clip((r-.46)/.26,0,1))
            root=np.interp(edge_u,[150,180,215,254,300,350,400],[64,67,69,69.9,71,73.6,76])
            cushion=depth if depth<=0 else depth*np.clip((edge_u-144)/65,.48,1)
            height+=roll*(root+cushion-height)
            y=(794-v)*.105+1.7*lobe
            z=1+(u-317)*.103+.006*(943-v)+2*lobe
            # Sweep the lowest point toward the free edge. Its underside
            # turns in over several loops rather than meeting at a cusp.
            y+=roll*(1.9-.009*(edge_u-227)+max(0,-depth)*.24)
            z+=roll*(1.2-.004*(edge_u-227))
            p=(side*height,y,z)
            shade=.81+.09*min(1,ridge)-.14*bowl+.06*lobe
            # Use the same neutral sample as the cheek where the ear
            # meets the jaw. Keep the shading in the concha untouched.
            attachment=np.clip((234-u)/65,0,1)*np.clip((v-984)/85,0,1)
            tint=attachment*.88
            if lip<0:
                # Continue past the coloured rim into the adjacent skin.
                # Fade into the nape projection before reaching the root.
                u=edge_u+(edge_u-278)*min(.27,1-r)
                v=min(1248,edge_v+(edge_v-927)*min(.27,1-r))
                tint=max(tint,np.interp(r,[.52,.85,.98],[1,.85,.42]))
            if attachment>0 and lip>=0:
                index=i if side>0 else len(outline)-1-i
                head.ear_roots[start+len(rows)*len(outline)+index]=attachment
            row.append((p,uv(625,189),(u,v,.55*shade,.73*shade,.90*shade),tint))
        if side<0:row.reverse()
        head.blend.extend([sample[3] for sample in row])
        rows.append([sample[:3] for sample in row])
    head.grid(rows,caps=False)
    for back,ring in enumerate((rows[0],rows[-1])):
        centre=len(head.points)
        point=np.mean([v[0] for v in ring],axis=0)
        point[0]-=side*(4 if back else 1)
        head.points.append(tuple(point))
        head.paint.append(uv(625,189))
        head.detail[centre]=(278,927,.38,.50,.61)
        head.blend.append(float(back))
        base=start+back*(len(rows)-1)*len(ring)
        for i in range(len(ring)):
            triangle=(centre,base+i,base+(i+1)%len(ring))
            head.faces.append(triangle[::-1] if back else triangle)
    # The lobe must round inwards from its lowest point on both sides.
    rim=np.array([[p for p,*_ in row] for row in rows[-4:]])
    tip=np.argmin(rim[0,:,1])
    assert np.all(np.diff(side*rim[:,tip,0])<0)
    assert np.all(np.diff(rim[:,tip,1])>0)


def smooth_nape(rings):
    # Fit the contour as a function of height. A local linear fit handles
    # the uneven spacing of the chin loops without flattening the jaw.
    # Keep the collar samples and the actual face fixed.
    for i in range(HEAD_SIDES):
        anterior = cos(2*pi*i/HEAD_SIDES)
        amount = np.clip((.83-anterior)/.54, 0, 1)
        if not amount:
            continue
        line = np.array([row[i][0] for row in rings])
        for j in range(5,24):
            dy = line[:,1]-line[j,1]
            weight = np.exp(-.5*(dy/11)**2)
            # Fit through the centre of the closely spaced loops. The
            # intercept is the smoothed position at the original height.
            basis = np.stack((np.ones_like(dy),dy),axis=1)
            fit = np.linalg.solve(basis.T @ (basis*weight[:,None]),basis.T @ (line*weight[:,None]))
            strength = amount*min(1,(j-4)/3,(24-j)/3)
            p = line[j]+strength*(fit[0]-line[j])
            rings[j][i] = (tuple(p),*rings[j][i][1:])


def refine_face(head):
    # Subdivide only the feature area. Share a midpoint on each selected
    # edge, including the coarse neighbour, to keep the surface watertight.
    head.blend.extend([1]*(len(head.points)-len(head.blend)))
    for level in range(3):
        points = np.array(head.points)
        edges = sorted({tuple(sorted((i,j))) for tri in head.faces
                        for i,j in zip(tri,tri[1:]+tri[:1])})
        ends = points[np.array(edges)]
        x,y,z = ends.mean(axis=1).T
        x = abs(x)
        if level == 0:
            region = (x < 53) & (y > -85) & (y < 19)
        elif level == 1:
            region = (((x < 19) & (abs(y+29) < 23)) |
                      ((x < 29) & (abs(y+65) < 12)))
        else:
            # Keep horizontal samples on the lips coarser than vertical
            # samples. The finest spacing follows the nostrils and lip folds.
            region = (((abs(x-10) < 6) & (abs(y+41) < 4)) |
                      ((x < 22) & (abs(y+65.6) < 3) & (ends[:,0,1] != ends[:,1,1])))
        mid = {}
        for k in np.flatnonzero(region & (z < -43)):
            a,b = edges[k]
            if a in head.detail or b in head.detail:
                continue
            mid[a,b] = mid[b,a] = len(head.points)
            head.points.append(tuple(ends[k].mean(axis=0)))
            head.paint.append(None)  # Assigned after sculpting.
            head.blend.append((head.blend[a]+head.blend[b])*.5)
        triangles = []
        for tri in head.faces:
            cuts = [mid.get((a,b)) for a,b in zip(tri,tri[1:]+tri[:1])]
            count = 3-cuts.count(None)
            if not count:
                triangles.append(tri)
                continue
            # Rotate so that cuts, if any, start on edge AB.
            start = next(i for i in range(3) if cuts[i] and (count==3 or not cuts[i-1]))
            a,b,c = tri[start:]+tri[:start]
            ab,bc,ca = cuts[start:]+cuts[:start]
            if count == 1:
                triangles.extend([(a,ab,c),(ab,b,c)])
            elif count == 2:
                triangles.extend([(a,ab,c),(ab,b,bc),(ab,bc,c)])
            else:
                triangles.extend([(a,ab,ca),(ab,b,bc),(ca,bc,c),(ab,bc,ca)])
        head.faces = triangles

    head.roughness = np.ones(len(head.points))
    for i,(x,y,z) in enumerate(head.points):
        if z >= -29 or y < -107 or y > 35:
            assert head.paint[i] is not None
            continue
        offset,gloss = features(abs(x),y)
        amount = np.clip((-29-z)/31,0,1)*np.clip((y+107)/13,0,1)
        head.points[i] = (x,y,z-offset*amount)
        head.roughness[i] = 1-gloss*amount
        head.paint[i] = portrait(x,y,1+.32*gloss*amount)
    assert np.min(head.roughness) >= .25


def portrait(x,y,light=1):
    # Orthographic registration in millimetres. Pupil centres (386,419)
    # and (885,419) lie 63 mm apart. Lip contact is on row 944.
    return (np.clip(636-7.9*x,100,1150),np.clip(419-8*y,123,1230),.82*light,.91*light,light)


def features(x,y):
    # Positive distances project towards the viewer.
    def g(cx,cy,w,h):
        return exp(-((x-cx)/w)**2-((y-cy)/h)**2)
    # Glabella, orbital rim, nasal root and the sweep of the cheekbone.
    # Let the cheek turn back under the arch before it reaches the jaw.
    socket = (5.4*g(27,14,24,9) + 1.1*g(7,18,14,10)
              - 3.1*g(0,2,11,8.5) - 5.7*g(30,1,20,12)
              + 5.9*g(31.6,-1,12,8) + 7.7*g(41,-22,23,20)
              + 2.1*g(23,-24,16,24) - 1.1*g(48,-46,17,21)
              - .9*g(32,-10,13,5))
    # Bridge, tip, septum, nostril arches and wings.
    nose = (17.7*g(0,-25,9.5,20) + 15.1*g(0,-37,10.5,9)
            + 3.7*g(0,-43,4,4.7) + 11.6*g(12,-38,6,6)
            - 3.6*g(9,-41+(x-9)*.26,4,2) - 1.2*g(18,-39,2.4,6))
    # Shape the philtrum, two upper lobes and lower lip around the
    # contact line, then recess the corners and the groove above the chin.
    seam = -65.6+.55*(x/25)**2
    mouth = (6.2*g(0,-60,28,16) + 1.6*g(4,-54,2.7,7)
             + 4.3*g(6,seam+3,14,3.6) + 4.4*g(0,seam-4,17,4)
             - 1.6*g(0,seam,20,1.5) - 2.2*g(25,-65,5,4)
             - 1.8*g(0,-77,16,4.5) + 7.5*g(0,-91,25,11.8)
             - 1.6*g(17-.37*(y+43),-53,4.5,11))
    return socket+nose+mouth, .21*g(0,seam-2,20,6)


def cut_sockets(head):
    # Remove the old portrait patches bounded by the cheek and brow loops.
    def patch(i):
        row,col = divmod(i,HEAD_SIDES)
        return -12 <= head.points[i][1] <= 9 and 1 <= min(col,HEAD_SIDES-col) <= 6
    faces = [f for f in head.faces if not all(map(patch,f))]
    keep = sorted({i for f in faces for i in f})
    remap = {i:j for j,i in enumerate(keep)}
    head.faces = [tuple(remap[i] for i in f) for f in faces]
    head.points = [head.points[i] for i in keep]
    head.paint = [head.paint[i] for i in keep]
    head.detail = {remap[i]:v for i,v in head.detail.items()}
    for weights in (head.collar,head.blend):
        weights[:] = [weights[i] if i<len(weights) else 0 for i in keep]


def eyelids(head):
    # Sew a concentric series of loops from the cheek to the lash line
    # and back inside the globe. Each socket is a recess in the same skin.
    edges = {(a,b) for f in head.faces for a,b in zip(f,f[1:]+f[:1])}
    border = [a for a,b in edges if (b,a) not in edges]
    head.lids = {}
    count = 48
    projection = {}
    for side in (-1,1):
        cx = side*31.5
        def angle(i):
            x,y,z = head.points[i]
            return np.arctan2((y+1.6)/8,(x-cx)/17) % (2*pi)
        boundary = sorted((i for i in border if head.points[i][0]*side>0),key=angle)
        assert len(boundary)>=16
        rings = [[] for _ in range(10)]
        for j in range(count):
            theta = 2*pi*j/count
            u,v = cos(theta),sin(theta)
            upper = j<=count//2
            # Ease the nasal end of the opening inward over a rounded
            # tear duct. Keep the two arcs tangent where they meet.
            nasal = max(0,-side*u)
            end = nasal**10
            f = abs(v)**(1.5-.5*end)
            corner = -3.4+.88*u*side+.56*end
            aperture = 12.5-1.3*nasal**4
            open_y = corner+(6.05 if upper else -1.95)*f
            contact = corner-.7*f
            # Map the lip of the opening just beyond the painted lashes.
            # Only skin is sampled here, including when both lids meet.
            edge_y = corner+(8.0 if upper else -3.4)*abs(v)**1.1
            edge_x = cx+15.35*u
            # A broad outer transition flattens into the cheek and brow.
            # The inner edge stays just outside the 14 mm globe as it rolls.
            for k,(spread,rise,depth,weight,shade) in enumerate((
                    (1,1,1,0,1),(.75,.78,.81,.04,.98),(.50,.54,.60,.21,.94),
                    (.31,.35,.42,.49,1),(.17,.18,.23,.78,.98),(.075,.085,.09,1,.73),
                    (0,0,0,1,.40),(0,0,-.8,1,.66),(.10,.18,-2,0,.37),(.2,.35,-3,0,.24))):
                x = cx+(aperture+(17-aperture)*spread)*u
                y = open_y+rise*(-1.6+7.9*v-open_y)
                # Curve the margin toward the nose without a sharp upward
                # turn at the point where the two lid loops join.
                y -= end*(0,.18,.54,.66,.55,.31,0,0,0,0)[k]
                d = 14**2-(x-cx)**2-(y+1)**2
                shell = 75.5+sqrt(max(0,d))
                cheek = 88.2-.34*(abs(x)-31.5)+.17*y
                cheek += (1.5 if upper else .48)*abs(v)-3.4*max(0,u*side)**4
                if k<7:
                    z = -max(shell+.85,(shell+.85)*(1-depth)+cheek*depth)
                    z -= (1.0 if upper else .52)*f*exp(-((rise-.17)/.15)**2)
                    # Blend the steep sphere tangent into the side of the
                    # bridge, with a small convex pad at the inner corner.
                    arc = (92.6,91.85,90.3,89.1,88.4,87.2,85.5)[k]
                    z = min(-shell-.72,z-(arc+z)*nasal**5)
                elif k==7:
                    z = -shell+1
                else:
                    z = -73 if k==8 else -63
                i=len(head.points)
                rings[k].append(i)
                head.points.append((x,y,z))
                tx=edge_x+(x-edge_x)*spread
                ty=edge_y+rise*(-1.6+7.9*v-edge_y)
                if upper and k<=4:
                    ty+=1.15*f
                tint = end*(0,.04,.28,.7,1,.82,.48,.25,0,0)[k]
                light = shade if upper else .18+.82*shade
                light += (.96-light)*tint
                px,py,r,g,b = portrait(tx,ty,light)
                head.paint.append((px,py,r*(1+.17*tint),g*(1-.25*tint),b*(1-.19*tint)))
                if weight:
                    projection[i] = (0,.27,.84,1,1,.9,.42,.21,0,0)[k]
                    # UV2.x above one marks moving skin. Store travel in mm
                    # and a falloff for vertical tracking in the second UV.
                    sign=1 if upper else -1
                    head.lids[i]=(3+sign*weight*f,(contact-open_y-sign*.16*f)*weight)
        # Match unequal loop counts without T-junctions.
        i=j=0
        while i<len(boundary) or j<count:
            a = boundary[i%len(boundary)]
            b = rings[0][j%count]
            if j==count or (i<len(boundary) and
                    (angle(boundary[i+1]) if i+1<len(boundary) else 2*pi+angle(boundary[0])) < 2*pi*(j+1)/count):
                i+=1
                head.faces.append((a,b,boundary[i%len(boundary)]))
            else:
                j+=1
                head.faces.append((a,b,rings[0][j%count]))
        for row,nxt in zip(rings,rings[1:]):
            for i in range(count):
                j=(i+1)%count
                head.faces.extend([(row[i],nxt[i],row[j]),(row[j],nxt[i],nxt[j])])
        centre=len(head.points)
        head.points.append((cx,-1,-59))
        head.paint.append(portrait(cx,8,.35))
        for i in range(count):
            head.faces.append((rings[-1][i],centre,rings[-1][(i+1)%count]))
        globe=Part("Eye"+("R" if side<0 else "L"),EYES+(cx,-1,-75.5),material=3)
        # A complete sphere with its own local centre and rigid transform.
        # Front projection in the source file, procedural iris in the game.
        rows=[]
        for lat in range(1,20):
            phi=pi*lat/20
            row=[]
            for n in range(36):
                t=2*pi*n/36
                x,y,z=14*sin(phi)*sin(t),-14*cos(phi),-14*sin(phi)*cos(t)
                row.append(((x,y,z),portrait(cx+x,y-1)))
            rows.append(row)
        globe.grid(rows,caps=False)
        for end in (0,1):
            pole=len(globe.points)
            globe.points.append((0,28*end-14,0))
            globe.paint.append(portrait(cx,28*end-14))
            start=36*(len(rows)-1)*end
            for i in range(36):
                face=(pole,start+i,start+(i+1)%36)
                globe.faces.append(face[::-1] if end else face)
    head.roughness=np.pad(head.roughness,(0,len(head.points)-len(head.roughness)),constant_values=1)
    for i,mask in projection.items():
        head.roughness[i]=mask


def face(neck):
    head = Part("Head", EYES, material=3)

    def relief(x,y,z,b):
        # Break up the cylindrical side wall at the temples. The parietal
        # bulge sits behind the ears, with a round occiput above the nape.
        z+=max(-b,0)*(6*exp(-((y+37)/37)**2)-2*exp(-((y-27)/26)**2))
        temple=exp(-((y-14)/27)**2-((z+37)/26)**2)
        arch=exp(-((y+18)/11)**2-((z+44)/31)**2)
        x+=np.sign(x)*(2.2*arch-4.9*temple+2.6*exp(-((y-43)/25)**2-((z-23)/48)**2))
        # Seat the auricle in a shallow depression behind the jaw hinge.
        x-=np.sign(x)*5.5*exp(-((y+15)/22)**2-((z-2)/13)**2)
        return x,y,z

    # Each horizontal loop continues the same vertices around the throat,
    # jaw, cheeks and nape. The forehead and crown are complete beneath the cap.
    rings = [[(tuple(SHOULDERS - EYES + p), paint) for p,paint in row] for row in neck]
    for weight,tint in zip((1,1,1,1,.95,.81,.62,.40,.22),(.08,.14,.23,.32,.41,.53,.64,.76,.89)):
        head.collar.extend([weight] * HEAD_SIDES)
        head.blend.extend([tint] * HEAD_SIDES)

    def scalp(p,theta,skin,shade):
        # The hair follows the temple, rises over the ear, then tapers into
        # the nape. Use a second UV at the edge without splitting the normals.
        x,y,z = p
        arc = abs(theta)*180/pi
        line = np.interp(arc,[0,16,30,39,49,56,62,69,75,82,90,105,125,155,180],
                             [56,59,65,58,44,37,29,-18,-9,12,14,2,-38,-61,-66])
        line += 2.2*sin(theta*4)+1.4*sin(theta*8)+.82*sin(theta*19)
        above = y-line
        if above < -17:
            head.blend.append(shade)
            return p,skin
        # Keep the chart boundary fixed. Shape the short sideburn with
        # a separate taper so a single column cannot expose a square
        # block of long crown strands beside the cheekbone.
        temple=np.clip((arc-60)/7.5,0,1)*np.clip((90-arc)/7.5,0,1)
        temple*=np.clip((50-y)/21,0,1)
        if temple:
            edge_y=np.interp(arc,[60,67.5,75,82.5,90],[31,12,-10,11,16])
            line+=temple*(edge_y+1.15*sin(5*theta)-line)
            above=y-line
        blend=np.clip((13-above)/24,0,1)
        if temple:
            falloff=np.clip((23-above)/36,0,1)
            blend+=temple*(falloff*falloff*(3-2*falloff)-blend)
        head.blend.append(blend)
        # Map by angle over the dome to give the entire crown useful UV
        # area. Keep the falloff at the hairline close to the forehead.
        phi = np.arccos(np.clip((y-12)/100,-1,1))
        edge = np.arccos((line-12)/100)
        progress = max(0,1-phi/edge)
        # The crown uses a separate planar projection in neck.gdshader.
        u = 627+325*np.arcsin(sin(theta))+39*progress**2
        v = 396-344*progress**.86
        # Continue into the fine ends of the existing hair swatch.
        # Angle the strands back toward the ear as they descend.
        u += temple*np.sign(theta)*(12-.47*y)
        v += temple*min(53,max(0,-above)*3)
        fade = np.clip((v-286)/120,0,1)
        return p,skin,(u,v,.82-.42*fade,.97-.45*fade,1-.23*fade)

    # Rise behind the chin, then roll outward under the mandible. All
    # depths and heights are relative to the eyes, in millimetres. UV rows
    # follow the skin under the chin instead of ending at the jaw outline.
    for front,side,back,width,chin,nape,weight in [
            (-116,-85,-83,53,-53,73,.085),
            (-112,-82,-80,54,-57,74,.025),
            (-109,-79,-77,55,-64,75,0),
            (-106,-76,-74,56,-72,76,0),
            (-101,-73,-71,58,-80,77,0),
            (-98,-71.5,-69.5,58.5,-82,77.5,0),
            (-94,-70,-68,59,-83,78,0),
            (-90,-68.5,-67,60,-84,78.5,0),
            (-86,-67.5,-66,60.5,-84,78.8,0),
            (-82,-66,-65,61,-84,79,0),
            (-70,-62,-62,62,-87,80,0)]:
        row=[]
        for i in range(HEAD_SIDES):
            t=2*pi*(i if i<=HEAD_SIDES//2 else i-HEAD_SIDES)/HEAD_SIDES
            a,b=sin(t),cos(t)
            q=max(0,b)
            y=side+(front-side)*q**2+(back-side)*min(b,0)**2
            # Broader mandibular angle at the ear, tapering to the chin.
            angle=exp(-((side+69)/8)**2)
            x=(width+3.2*angle)*power(a,.91)
            y-=4*angle*exp(-((b-.14)/.34)**2)
            centre = np.interp(front,[-116,-94,-70],[10,0,-6])
            z=centre+((chin if b>0 else nape)-centre)*abs(b)**.95
            # A broad chin and a recessed floor to the mouth.
            z-=q*exp(-((front+97)/13)**2)*(4*exp(-(x/28)**2)+2*abs(a))
            chin_mix = np.interp(front,[-116,-106,-100,-94,-82,-70],[1,1,.62,.18,.04,0])
            jaw = np.clip((.72-b)/.64,0,1)
            row.append(scalp((x,y,z),t,portrait(x,y),chin_mix+(1-chin_mix)*jaw))
        head.collar.extend([weight] * HEAD_SIDES)
        rings.append(row)

    for y,rx,rz,cz in [
            (-58,63,82,-6),(-51,64,83,-4),(-44,66,85,-2),
            (-38,68,85,0),(-33,69,87,1),(-24,71,91,3),
            (-12,73,95,5),(-4,73,98,6),(2,73,99,6),
            (9,74,101,6),(13,74.5,101.5,5.6),(17,75,102,5),(24,75,102,5),
            (32,76,101,7),(42,76,100,9),(49,76,98,10),
            (56,75,96,11),(62,74,94,12),(68,72,91,13),
            (74,69,88,14),(80,66,84,14),(87,61,78,15),
            (94,55,71,16),(100,48,62,17),(105,39,52,18),
            (109,28,40,19),(112,17,25,19),(113,6,9,19)]:
        row=[]
        for i in range(HEAD_SIDES):
            t=2*pi*(i if i<=HEAD_SIDES//2 else i-HEAD_SIDES)/HEAD_SIDES
            a,b=power(sin(t),.92),power(cos(t),.92)
            p=relief(rx*a,y,cz-rz*b,b)
            # Low swept crest with an off-centre part and a short fade.
            crown=np.clip((y-52)/24,0,1)
            wave=exp(-((p[0]+20)/44)**2-((p[2]+53)/35)**2)
            part=exp(-((p[0]-34)/9)**2-((p[2]+44)/44)**2)
            lift=crown*(4.7*wave-1.6*part+.64*sin(6*t+y*.024)+.52*sin(13*t))*min(1,rx/30)
            p=(p[0]+a*lift,p[1]+lift*(y-33)/82,p[2]-b*lift)
            side = np.clip((.72-b)/.53,0,1)
            forehead = np.clip((y-27)/17,0,1)
            row.append(scalp(p,t,portrait(p[0],p[1]),max(side,forehead)))
        rings.append(row)
    smooth_nape(rings)
    head.grid(rings,caps=False)
    # Close the non-planar collar and crown with interior vertices. A
    # fan rooted at one corner would cut through the back of the neck.
    for end,ring in enumerate((rings[0],rings[-1])):
        centre = len(head.points)
        point = np.mean([p[0] for p in ring],axis=0)
        if end:
            point[1] = 113.4
            head.detail[centre] = uv(693,53,.92)
        else:
            # All the weighted collar loops precede the rigid cranium.
            head.collar.extend([0]*(centre-len(head.collar)))
            head.collar.append(1)
        head.points.append(tuple(point))
        head.paint.append(uv(627,195))
        start = (len(rings)-1)*HEAD_SIDES if end else 0
        for i in range(HEAD_SIDES):
            edge=(centre,start+i,start+(i+1)%HEAD_SIDES)
            head.faces.append(edge[::-1] if end else edge)
    cut_sockets(head)
    refine_face(head)
    eyelids(head)
    # Before adding ears or splitting texture charts, prove that the entire
    # neck, face and scalp form one closed, consistently wound surface.
    edges = {(a,b) for face in head.faces for a,b in zip(face,face[1:]+face[:1])}
    assert len(edges) == 3*len(head.faces) and all((b,a) in edges for a,b in edges)
    assert len(head.points)-len(edges)//2+len(head.faces) == 2
    head.blend.extend([0]*(len(head.points)-len(head.blend)))
    for side in (-1,1):
        ear(head,side)
    assert len(head.blend)==len(head.points)
    # The cap remains separately editable and removable for studio checks.
    hat = Part("Cap", EYES)
    def cap(a,b,v,p):
        extent=np.interp(v,[13,17,28,45,68],[10,22,33,43,47])
        return uv(627-a*extent,min(v,46+18*abs(a)**2), .91 if b<0 else 1)

    hat.loft([(23,85,108,5,0,65),(29,86,111,6,0,59),(38,85,111,6,0,54),
               (69,81,106,5,0,36),(92,72,92,5,0,25),(110,50,63,4,0,18),
               (118,21,30,4,0,13),(120,5,6,4,0,13)],cap,28)
    rows=[]
    for t,dy in [(0,0),(.5,0),(1,0),(1,-4),(.5,-4),(0,-4)]:
        row=[]
        for i in range(-10,11):
            a=i/10
            x=a*(80+5*t)
            z=-24-t*75-71*(1-.68*a*a)
            y=45-19*a*a-7*t+dy
            row.append(((x,y,z),uv(627-46*a,45+13*a*a+2*t,.50 if dy<0 else .9)))
        rows.append(row)
    hat.grid(rows,close=False,caps=False)


def woven_plaid():
    """Original seamless 56 mm flannel repeat. One RGB swatch shared by both sleeves."""
    size=128
    y,x=np.indices((size,size))
    def stripe(t):
        # Paired narrow warp threads border the wide check.
        d=abs((t+64)%128-64)
        return (-10*np.clip(19-d,0,1)-12*np.clip(5-d,0,1)
                +11*np.clip(2-abs(d-13),0,1)-8*np.clip(2-abs(d-25),0,1)
                +6*np.clip(d-38,0,1)+13*np.clip(2-abs(d-51),0,1)
                -7*np.clip(3-abs(d-56),0,1))
    # Offset a 2/2 twill by one thread on each pass. Mild, deterministic
    # variation between yarns breaks up the grid at close range.
    warp=stripe(x+.54*np.sin(y*pi/32)+.37*np.sin(y*pi/8))
    weft=stripe(y+.62*np.sin(x*pi/64)+.41*np.sin(x*pi/16))
    grain=np.random.default_rng(42)
    yarn=grain.normal(0,2.1,(1,size))+grain.normal(0,2.1,(size,1))
    crossing=((x+y)%4<2)*2.-1
    dye=warp+weft+crossing*(4+.32*(warp-weft))+yarn+grain.normal(0,3.8,(size,size))
    rgb=np.clip([75,69,63]+dye[:,:,None]*[1,.89,.76],0,255).astype('u1')
    return rgb_tile(rgb)


def rgb_tile(rgb):
    size=rgb.shape[0]
    assert rgb.shape==(size,size,3)
    def chunk(name,payload):
        return struct.pack('>I',len(payload))+name+payload+struct.pack('>I',zlib.crc32(name+payload))
    rows=b''.join(b'\0'+row.tobytes() for row in rgb)
    return (b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',struct.pack('>IIBBBBB',size,size,8,2,0,0,0))
            +chunk(b'IDAT',zlib.compress(rows,9))+chunk(b'IEND',b''))


def sleeve_pattern():
    # Half of a flat sleeve pattern in mm, measured across the dropped
    # shoulder at 30 degree intervals. Fit the crown on the bias and keep
    # six checks around the straight sleeve. Mirror over the outer ridge.
    panel = np.array([
        [0,  0,58,102,134,148,159,168, -375,-358,-326,-279,-240,-206,-177],
        [1,  0,54, 96,128,143,156,168, -337,-323,-291,-245,-218,-190,-159],
        [3,  0,47, 86,114,133,151,168, -288,-279,-256,-222,-201,-175,-146],
        [4,  0,39, 73,106,129,149,168, -258,-253,-237,-211,-189,-166,-141],
        [5,  0,34, 65, 98,123,146,168, -221,-218,-209,-195,-175,-155,-135],
        [6,  0,31, 61, 94,120,143,168, -188,-187,-184,-178,-162,-145,-129],
        [7,  0,31, 62, 95,121,143,168, -158,-159,-161,-162,-150,-137,-123],
        [8,  0,33, 65, 98,123,145,168, -132,-134,-140,-145,-137,-126,-114],
        [9,  0,33, 65, 96,122,144,168, -109,-111,-117,-122,-117,-109,-101],
        [10, 0,31, 61, 90,116,142,168,  -88, -90, -94, -98, -97, -94, -89],
        [12, 0,30, 58, 85,113,141,168,  -44, -44, -46, -48, -48, -46, -44],
        [13, 0,29, 56, 84,112,140,168,  -27, -27, -27, -29, -28, -26, -25],
        [15, 0,28, 56, 84,112,140,168,    0,   0,   0,   0,   0,   0,   0]])
    pattern=np.array([np.interp(np.arange(16),panel[:,0],c)
                      for c in panel.T[1:]]).T.reshape(16,2,7)
    half=np.array([[np.interp(np.arange(13),np.arange(0,13,2),c) for c in row]
                   for row in pattern]).transpose(0,2,1)
    roll=np.zeros((8,13,2))
    roll[:,:,0]=14*np.arange(13)
    roll[:,:,1]=np.array([9,17,24,36,39,44,51,60])[:,None]
    return np.concatenate([half,roll])


def unwrap_sleeve(data,faces):
    # Cut only the inner seam after generating normals on the continuous
    # surface. The two sides of the cut have identical thread phase.
    panel=sleeve_pattern()
    uv=np.concatenate([panel[:,12:0:-1]*[-1,1],panel],axis=1)
    assert np.allclose(uv[:,24]-uv[:,0],[336,0])
    count=len(data['POSITION'])
    seam=np.arange(0,count,24)
    assert count==24*len(uv)
    for name,attribute in data.items():
        data[name]=np.concatenate([attribute,attribute[seam]])
    coords=uv/56+[3.14,7.36]
    data["TEXCOORD_0"]=np.concatenate([coords[:,:24].reshape(-1,2),coords[:,24]])
    # Keep both hidden cap fans intact. Redirect each closing quad to
    # the duplicated column so no triangle crosses the full texture.
    wrap=faces[:(len(uv)-1)*48].reshape(-1,24,2,3)[:,-1]
    mask=wrap%24==0
    wrap[mask]=count+wrap[mask]//24


def sleeves(s, tag):
    basis=[(0,0,s),(s,0,0),(0,1,0)]
    arm=Part("UpperArm"+tag,(210*s,1450,0),basis,PLAID)
    # The sleeve extends under the vest to the armpit. Keep the highest
    # point at the shoulder and grade the cloth down to a turned-back cuff.
    def plaid(a,b,v,p):
        shade=np.interp(v,[104,151,213,268,280,288,295,312,322,330,334],
                         [.85,1,.97,.94,.71,1,.92,.99,.78,1,.76])
        # A dropped sleeve needs more length under the arm than a simple
        # shoulder rotation allows. Redistribute the inner rows along the
        # side seam, easing into the front and back faces of the plaid.
        # Store the signed vertical correction in opaque vertex alpha.
        under=max(b,0)
        lift=np.interp(v,[104,114,120,128,136,146,159,172,185,198,211,225],
                        [65,65,58,46,31,16,3,-7,-13,-10,-4,0])
        ease=24*exp(-((v-150)/30)**2)*under*(1-under)
        shade*=1-.30*under**2*exp(-((v-166)/61)**2)
        return (*uv(0,0,shade),(16+under*lift-ease)/100)
    def folds(x,y,z,a,b,v):
        # Front and rear fullness peak at different heights. The outside
        # shoulder overlaps the upper arm, flattening toward the insertion.
        front=-s*a
        outer=max(0,-b)
        cap=exp(-((y-46)/54)**2)
        biceps=exp(-((y-170)/49)**2)
        triceps=exp(-((y-132)/61)**2)
        if v<280:
            x+=a*(max(front,0)**2*(10*biceps+3*cap)+max(-front,0)**2*8*triceps)
            z+=outer**2*(3.3*cap-1.6*exp(-((y-113)/29)**2)+biceps)
            # Cloth catches on the inside of the elbow. Break up the long
            # straight grain with two crossing compression folds.
            slack=exp(-((y-204)/45)**2)
            ridge=slack*(3.3*sin(.14*y-3*b+front)+2*sin(.21*y+2.7*front))
            x+=a*ridge
            z-=b*ridge
            return x,y+front*3+slack*(front*4+5*b),z
        # A sloping rolled edge with a doubled turn. Extra fabric gathers
        # on the inner seam and the lower lip settles over the skin.
        seam=exp(-((front+.32)/.44)**2)*max(0,b)
        gather=2.4*sin(4*front+1.6*b+.4*s)+3.6*seam
        slant=5.1*b-4*front+2.8*sin(3*front+.6*s)+1.2*s
        return x+a*gather,y+slant*(.66 if v<=288 else 1),z-b*gather
    # Reuse the old sleeve's vertex budget for three skin loops at the
    # elbow. The rolled edge ends above the hinge, including on the inside.
    arm.loft([(-103,54,67,-24,0,104),(-68,85,94,-21,0,114),(-44,91,92,-18,0,120),
              (-22,89,87,-14,0,128),(-4,84,81,-10,0,136),(16,80,74,-6,0,146),
              (35,74,70,-3,0,159),(56,69,67,-1,0,172),(78,64,62,0,0,185),
              (101,59,57,0,0,198),(123,56,54,0,0,211),(147,55,53,0,0,225),
              (170,54,52,0,0,237),(188,52,50,0,0,249),(202,51,49,0,0,258),
              (214,49,47,0,0,268),(224,48,46,0,0,280),(229,55,52,0,0,288),
              (236,56,53,0,0,295),(248,53,50,0,0,312),(250,54,51,0,0,322),
              (255,55,52,0,0,330),(262,52,49,0,0,334),(260,43,41,0,0,327)],
             plaid,24,.94,folds)


def thumb_web(hand,root,start,rows):
    # A thumb grows out of an oblique opening spanning the whole thenar
    # pad. A circular tube here folds back into the index metacarpal.
    # Shape the first three rings around a saddle, keeping the distal
    # joint, thumbnail and outer palm boundary in place.
    saddle=np.array([
        (-44,38,-24),(-42,45,-25),(-39,52,-24),(-38,58,-22),
        (-37,63,-19),(-39,66,-15),(-41,67,-10),(-43,68,-6),
        (-46,67,-1),(-48,63,4),(-51,56,6),(-52,49,7.5),
        (-54,43,5.6),(-54,38,1.3),(-52,35,-7),(-49,35,-16)])
    # Follow the skin between the thumb pad and the index knuckle.
    base_uv=np.array([
        (350,1058),(337,1032),(321,989),(309,946),
        (310,876),(287,837),(274,804),(290,779),
        (311,762),(298,816),(302,886),(324,968),
        (353,1037),(329,1037),(322,1037),(342,1067)])
    saddle_uv=np.array([
        (215,933),(239,920),(256,899),(263,875),
        (262,846),(256,822),(247,799),(244,787),
        (239,782),(230,792),(215,814),(199,841),
        (184,867),(176,891),(178,914),(193,930)])
    for j,index in enumerate(root):
        x,y,z=hand.points[index]
        # A rounded free edge between the mobile thumb and index.
        y+=max(0,1-abs(j-6)/2)*4
        hand.points[index]=(x,y,z)
        hand.paint[index]=(*base_uv[j],*hand.paint[index][2:])
        end=start+3*16+j
        for k,t in enumerate([.46,1,1.54]):
            i=start+16*k+j
            other=index if t<=1 else end
            amount=abs(1-t)
            hand.points[i]=saddle[j]*(1-amount)+np.array(hand.points[other])*amount
            st=saddle_uv[j]*(1-amount)+np.array(hand.paint[other][:2])*amount
            hand.paint[i]=(*st,*hand.paint[i][2:])
    # The old planar projection collapsed three radial vertices onto one
    # texel at every row. Give the edge of the index its own skin samples.
    for row,st in zip(rows[17:20],[
            [(350,786),(321,756),(302,735),(317,720),(335,709)],
            [(356,716),(330,694),(306,677),(321,665),(337,656)],
            [(348,640),(326,626),(309,615),(318,607),(330,601)]]):
        for i,coords in zip([0,39,38,37,36],st):
            index=row[i]
            hand.paint[index]=(*coords,*hand.paint[index][2:])
        for i,blend in enumerate([.85,.56,.26],1):
            u,v,*colour=hand.paint[row[i]]
            hand.paint[row[i]]=(u,v+(st[0][1]-v)*blend,*colour)


def hands(s,tag,grip=False):
    """Build a closed skin from the elbow through all five fingertips.

    Work from the dorsum of the right hand. Each finger grows directly from
    an opening in the palm. Adjacent openings share a single strip of web.
    Mirror once for the left hand and turn the palm toward the tool for GripR.
    """
    hand=Part("GripR" if grip else "Hand"+tag,(770*s,1450,0),
              [(0,0,s),(s,0,0),(0,1,0)],1)

    def point(p,st):
        hand.points.append(p)
        hand.paint.append(st)
        return len(hand.points)-1

    def strip(first,second,thumb_hole=False):
        assert len(first)==len(second)
        for i in range(len(first)):
            if thumb_hole and i>=36:
                continue
            j=(i+1)%len(first)
            a,b,c,d=first[i],second[i],second[j],first[j]
            hand.faces.extend([(a,b,d),(d,b,c)])

    def cover(edge,centre,reverse=False):
        for i,a in enumerate(edge):
            b=edge[(i+1)%len(edge)]
            hand.faces.append((a,b,centre) if reverse else (b,a,centre))

    # From the cuff to the metacarpals. The transverse arch rises over the
    # index and middle fingers and drops toward the heel of the little finger.
    rows=[]
    profile=[(-326,40,38),(-303,43,40),(-279,40,37),(-264,41,37),
             (-249,40,37),(-213,44,40),(-176,42,38),
             (-133,37,33),(-93,33,28),(-53,31,24),(-27,30,22),
             (-13,30.5,21),(-5,29.8,20.2),(3,30,20),(11,32,20),
             (17,34,20.5),(29,37,21),(43,39.5,20),(55,40.5,18.3),
             (65,42,16.3),(76,43,15),(85,42.7,13.4),(96,42,11)]
    # Sixteen intervals across each face and four around each edge.
    perimeter=([(i,-2) for i in range(-8,8)]+[(8,i) for i in range(-2,2)]
               +[(i,2) for i in range(8,-8,-1)]+[(-8,i) for i in range(2,-2,-1)])
    finger_x=[-30.5,-8.5,13,32]
    for k,(y,rx,rz) in enumerate(profile,start=-3):
        ring=[]
        flatten=np.clip((y+50)/126,0,1)
        for i,j in perimeter:
            a,b=i/8,j/2
            # Transition from an elliptical radius/ulna section to a broad,
            # slightly cupped palm with individual tendons over the knuckles.
            x=rx*a*sqrt(1-(.52-.44*flatten)*b*b)
            z=rz*b*sqrt(1-(.59-.33*flatten)*a*a)
            x-=3.4*exp(-((y-39)/22)**2)*max(0,-a)
            x+=2.6*exp(-((y+160)/72)**2)
            # Offset the extensor mass from the flexors. Fade out before
            # the hand so that the original wrist and grip stay in place.
            if y<-27:
                radius=exp(-((y+200)/56)**2)
                hinge=exp(-((y+263)/22)**2)
                x+=5*radius*max(0,a)**2-2.1*exp(-((y+87)/36)**2)
                x+=hinge*(2*a+1.6*a*a)
                z+=radius*(2*b-3*a)+2*a*exp(-((y+117)/43)**2)
                z+=hinge*(4*max(0,b)**3+2*(1-b*b))
            z+=1.7*exp(-((y+20)/15)**2-((a-.68)/.31)**2)
            if y>0:
                z-=flatten*(3.3*a*a+1.7*a)
                z-=max(0,-b)*exp(-((y-35)/22)**2)*(6*exp(-((a+.54)/.35)**2)
                    +3*exp(-((a-.6)/.28)**2)-3*exp(-(a/.3)**2))
                for n,axis in enumerate(finger_x):
                    z+=max(0,b)*(3.1*exp(-((x-axis)/7)**2-((y-79+n*1.1)/9)**2)
                         +1.4*exp(-((x-axis*min(1,y/75))/3.5)**2-((y-54)/29)**2))
            end=np.clip((y-65)/31,0,1)
            if end>0:
                x+=end*(np.interp(i,[-8,-4,0,4,8],[-41.5,-19.5,2.5,23.5,40.5])-x)
            tip=y+end*(2-3*a-8*a*a-2.5*(i%4==0))
            u=532+x*min(5.96,166/rx+flatten*2.35)
            if tip<0:
                # Unwrap the broadest side of the forearm instead of
                # flattening the entire outer edge into one column of UVs.
                u=530+165*a*(1-.18*b*b)
                # Monotone distance along the forearm. The old sine
                # reversed halfway to the cuff, stretching the same band.
                v=1136+min(370,-tip*1.12)
            else:
                v=1136-5.81*tip
                u=max(u,np.interp(tip,[0,45,65,84,100],[333,287,308,313,319]))
                if 20<x<26 and tip>78:v=max(627,v)
            # The same uninterrupted texture continues up both sides of
            # the wrist. Keep dorsal detail off the ball of the thumb.
            if b<0 and tip>0:
                v+=(1180+tip*1.46-v)*min(1,tip/48)*(-b)
                u+=(523+x*3.6-u)*min(1,tip/48)*(-b)
            ring.append(point((x,tip,z),uv(u,v,.79 if j>=0 else .76)))
        if rows:strip(rows[-1],ring,13<=k<=16)
        rows.append(ring)
    cover(rows[0],point((0,-326,0),uv(530,1480,.72)),True)
    rows=rows[3:]  # Keep the existing palm and thumb loop numbering.

    # Root loops share the three interior webs, including both knuckle rows.
    last=rows[-1]
    webs=[[*last[36:],last[0]][::-1]]
    for i in (4,8,12):
        bottom,top=last[i],last[36-i]
        web=[bottom]
        for j in (1,2,3):
            p=np.array(hand.points[bottom])*(1-j/4)+np.array(hand.points[top])*j/4
            p[1]+=1.7*sin(pi*j/4)
            web.append(point(p,uv(534+p[0]*5.85,626,.76)))
        webs.append(web+[top])
    webs.append(last[16:21])
    # Each cross section has a flatter nail bed and a round, deeper pad.
    # Sample both joints and both edges of the nail fold explicitly.
    sections=[(.064,.96),(.19,.89),(.34,.85),(.409,.923),(.46,.93),(.53,.827),
              (.63,.78),(.704,.799),(.746,.777),(.785,.737),(.835,.74),
              (.900,.732),(.945,.67),(.976,.493),(.993,.263)]
    def digit(root,centres,widths,coords,thumb=False,flex=0):
        prev=root
        along=np.array([.78,.53,.14]) if thumb else np.array([1.,0.,0.])
        for k,(t,r) in enumerate(sections):
            direction=unit(centres[min(k+1,len(centres)-1)]-centres[max(0,k-1)])
            along=unit(along-direction*np.dot(along,direction))
            up=np.cross(along,direction)
            ring=[]
            for j in range(16):
                phi=(j-2)*pi/8
                a,b=sin(phi),-cos(phi)
                dx=power(a,.86)
                nail=max(0,(min(t,.94)-.78)/.16)*max(0,b)
                dz=power(b,.89-.26*max(b,0))
                depth=1.03+.09*exp(-((t-.895)/.094)**2)*max(0,-b)
                p=centres[k]+widths*r*(dx*along+depth*dz*up)
                u,v=coords(t,dx,b,r)
                shade=.81+.09*nail-.06*exp(-((t-.46)/.033)**2)
                if b<-.01:
                    u,v=coords(t*(1+.43*b),dx,b,r)
                    shade-=.043
                colour=uv(u,v,shade)
                if not grip:
                    # Fade in passive flexion over the proximal phalanx.
                    # Keep the thumb saddle and all shared web vertices fixed.
                    colour=(*colour,1-min(1,t/.42)*flex)
                ring.append(point(p,colour))
            strip(prev,ring)
            prev=ring
        colour=uv(*coords(1,0,.1,0),.81)
        if not grip:colour=(*colour,1-flex)
        cover(prev,point(centres[-1]+direction*.82,colour))

    for n,(x,length,width) in enumerate(zip(finger_x,[83,87,81,66],[10.45,10.65,9.95,8.49])):
        root=(last[4*n:4*n+4]+webs[n+1][:-1]
              +[last[36-4*(n+1)+i] for i in range(4)]+webs[n][:0:-1])
        base=np.mean([hand.points[i] for i in root],axis=0)
        centres=[]
        for t,r in sections:
            if grip:
                angle=t*(3.49-.27*(n==3))+.19
                p=[x-.9*t,86.5+27*sin(angle)-n*.76,26*cos(angle)-23]
            else:
                # Loosely cupped palm. Keep space at the first knuckles,
                # then let the fingertips converge toward the scaphoid.
                spread=[-.018,-.003,.003,.012][n]
                bend=[.16,.25,.32,.375][n]
                middle=bend+[.38,.46,.52,.56][n]
                p=base.copy()
                p[0]+=length*(spread*t+(.06-.051*n)*t*t)
                for lo,hi,angle in [(0,.421,bend),(.421,.718,middle),
                                    (.718,1,middle+.20+.033*n)]:
                    travel=length*max(0,min(t,hi)-lo)
                    p[1]+=cos(angle)*travel
                    p[2]-=sin(angle)*travel
            centres.append(np.array(p))
        def mapping(t,a,b,r):
            u0,um,ut,y0,ym,yd,yt=[(366,355,358,546,368,217,89),
                                (507,509,515,534,334,157,21),
                                (638,651,660,545,364,214,78),
                                (753,775,792,603,499,367,247)][n]
            return (np.interp(t,[0,.426,1],[u0,um,ut])+a*r*width*5.26+2.6,
                    np.interp(t,[0,.426,.723,.933,1],[y0+27,ym,yd,yt+17,yt]))
        digit(root,centres,width,mapping,flex=.71+.095*n)

    # Extrude the thumb out of the side of the thenar pad. The base loop
    # shares all sixteen vertices with the palm, down to the web crease.
    root=([rows[k][0] for k in range(12,16)]+[rows[16][i] for i in (0,39,38,37)]
          +[rows[k][36] for k in range(16,12,-1)]+rows[12][36:])
    if grip:
        control=[(-36,42,1),(-44,52,-15),(-40,65,-32),(-28,80,-47),(-12,89,-54)]
    else:
        control=[(-35,42,-2),(-45,54,-10),(-52,68,-18),(-57,83,-26),(-56,100,-31)]
    centres=[np.array([np.interp(t,[0,.22,.47,.74,1],axis) for axis in zip(*control)])
             for t,r in sections]
    def thumb_mapping(t,a,b,r):
        return 224-151*t+a*r*50,860-305*t-a*r*18
    thumb_start=len(hand.points)
    digit(root,centres,14.4,thumb_mapping,True)
    if not grip:thumb_web(hand,root,thumb_start,rows)

    # Relax the base of each finger, the webbing and the thumb saddle
    # without softening the finger joints or changing the grip centre.
    pts=np.asarray(hand.points,dtype=float)
    faces=np.array(hand.faces)
    used,remap=np.unique(faces.ravel(),return_inverse=True)
    faces=remap.reshape(faces.shape)
    pts=pts[used]
    edges=np.vstack([faces[:,[0,1]],faces[:,[1,2]],faces[:,[2,0]]])
    # Closed, consistently oriented sphere topology, including the thumb.
    directed=set(map(tuple,edges))
    assert len(directed)==len(edges) and all((v,u) in directed for u,v in edges)
    assert len(pts)-len(edges)//2+len(faces)==2
    for _ in range(3):
        avg=np.zeros_like(pts)
        np.add.at(avg,edges[:,0],pts[edges[:,1]])
        avg/=np.bincount(edges[:,0])[:,None]
        factor=np.maximum(.39*np.exp(-((pts[:,1]-94)/10)**2),
                          .52*np.exp(-((pts[:,0]+39)/10)**2-((pts[:,1]-44)/26)**2))
        pts+=(avg-pts)*factor[:,None]
    pts[:,0]*=s
    if grip:pts[:,2]*=-1
    if (s<0)!=grip:faces=faces[:,::-1]
    hand.points=pts
    hand.faces=faces
    if not grip:
        hand.paint=[(*c,1.) if len(c)==5 else c for c in hand.paint]
    hand.paint=np.array(hand.paint)[used]

def build():
    neck = neck_surface()
    face(neck)
    vest(neck)
    lower_body.trousers(Part("Pelvis",(0,980,0),material=5))
    for side,tag in [(-1,"L"),(1,"R")]:
        sleeves(side,tag)
        hands(side,tag)
        lower_body.boot(Part("Boot"+tag,(side*98,90,0),material=6),side)
    hands(1,"R",True)


def encode(png,hand_png):
    # glTF uses CCW triangles and linear RGB vertex colours. Each node pivots
    # at the corresponding joint. GripR is an alternative, outside the rest scene.
    blob=bytearray()
    doc={"asset":{"version":"2.0","generator":"TerraForest lab survivor",
                  "copyright":"CC0-1.0, TerraForest contributors"},
         "scene":0,"scenes":[{"name":"Survivor","nodes":[]}],"nodes":[],"meshes":[],
         "accessors":[],"bufferViews":[],"images":[],"textures":[],"materials":[]}

    def append(raw):
        blob.extend(bytes(-len(blob)%4))
        doc["bufferViews"].append({"buffer":0,"byteOffset":len(blob),"byteLength":len(raw)})
        blob.extend(raw)
        return len(doc["bufferViews"])-1

    def attribute(values):
        indices=values.ndim==1
        array=values.astype("<u2" if indices else "<f4")
        entry={"bufferView":append(array.tobytes()),"count":len(values),
               "componentType":5123 if indices else 5126,
               "type":"SCALAR" if indices else "VEC"+str(array.shape[1])}
        if not indices:
            entry.update(min=array.min(axis=0).tolist(),max=array.max(axis=0).tolist())
        doc["accessors"].append(entry)
        return len(doc["accessors"])-1

    doc["images"].append({"name":"Survivor canvas","bufferView":append(png),"mimeType":"image/png"})
    doc["images"].append({"name":"Bare hands","bufferView":append(hand_png),"mimeType":"image/png"})
    doc["images"].append({"name":"Nape ear and canvas","uri":"detail.png","mimeType":"image/png"})
    doc["images"].append({"name":"Survivor face","uri":"face.png","mimeType":"image/png"})
    doc["images"].append({"name":"Woven plaid","bufferView":append(woven_plaid()),"mimeType":"image/png"})
    for leather in (False,True):
        tile=rgb_tile(lower_body.material_tile(leather))
        doc["images"].append({"name":"Leather" if leather else "Twill","bufferView":append(tile),"mimeType":"image/png"})
    for i,label in enumerate(["Workwear","Hands","SurvivorDetail","SurvivorFace","SleevePlaid","TrouserTwill","BootLeather"]):
        doc["textures"].append({"source":i})
        pbr={"metallicFactor":0,"roughnessFactor":[.84,.62,.83,.69,.84,.83,.59][i]}
        pbr["baseColorTexture"]={"index":i}
        doc["materials"].append({"name":label,"pbrMetallicRoughness":pbr})
    for i,part in enumerate(parts.values()):
        surfaces=[]
        for material,data,indices in part.surfaces():
            surfaces.append({"attributes":{key:attribute(value) for key,value in data.items()},
                             "indices":attribute(indices.flatten()),"material":material})
        doc["meshes"].append({"name":part.name,"primitives":surfaces})
        if part.name=="GripR":
            continue
        matrix=np.eye(4)
        matrix[:3,:3]=part.axes.T
        matrix[:3,3]=part.joint*SCALE
        assert np.isclose(np.linalg.det(matrix),1)
        doc["nodes"].append({"name":part.name,"mesh":i,"matrix":matrix.T.flatten().tolist()})
        doc["scenes"][0]["nodes"].append(i)
    doc["buffers"]=[{"byteLength":len(blob)}]
    blob.extend(bytes(-len(blob)%4))
    header=json.dumps(doc,separators=(",",":")).encode()
    header+=b" "*(-len(header)%4)
    start=struct.pack("<4sIII4s",b"glTF",2,28+len(header)+len(blob),len(header),b"JSON")
    return start+header+struct.pack("<I4s",len(blob),b"BIN\0")+blob


def embedded(image):
    source=check_hands.construction(TARGET.read_bytes())
    size=struct.unpack_from("<I",source,12)[0]
    doc=json.loads(source[20:20+size])
    view=doc["bufferViews"][doc["images"][image]["bufferView"]]
    start=28+size+view["byteOffset"]
    return source[start:start+view["byteLength"]]


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--concept",type=Path,help="Original PNG on the first build")
    parser.add_argument("--hand",type=Path,help="Original dorsal hand PNG on the first build")
    parser.add_argument("--check",action="store_true")
    args=parser.parse_args()
    art=args.concept.read_bytes() if args.concept else embedded(0)
    hand=args.hand.read_bytes() if args.hand else embedded(1)
    detail=TARGET.with_name("detail.png").read_bytes()
    if any(sha256(data).hexdigest()!=expected for data,expected in
           [(art,ART),(hand,HAND),(detail,DETAIL),(TARGET.with_name("face.png").read_bytes(),FACE)]):
        raise ValueError("Unexpected survivor texture digest")
    build()
    output=encode(art,hand)
    check_hands.validate(output)
    print(len(parts),"joint meshes (including grip)",sum(len(p.faces) for p in parts.values()),
          "triangles",len(output),"bytes",sha256(output).hexdigest())
    if TARGET.exists():
        saved=TARGET.read_bytes()
        construction=check_hands.construction(saved)
        if construction==output:
            return
        if construction!=saved:
            raise SystemExit("Construction mesh changed. Refusing to overwrite the rigged survivor. See README.md.")
    if args.check:
        raise SystemExit("Rebuild survivor.glb")
    sys.path.insert(0,str(ROOT/"tools"))
    from development_storage import admit
    # Validate in memory, stage one complete file and publish it atomically.
    # Preserve the previous editable model on a failed or interrupted write.
    admit(ROOT,report_bytes=0,scratch_bytes=len(output),world_bytes=0)
    stage=ROOT/".build"/"survivor.glb.part"
    stage.parent.mkdir(exist_ok=True)
    with stage.open("xb") as stream:
        stream.write(output)
    if sha256(stage.read_bytes()).digest()!=sha256(output).digest():
        raise ValueError("Incomplete survivor staging file")
    stage.replace(TARGET)


if __name__=="__main__":
    main()
