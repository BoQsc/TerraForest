# SPDX-License-Identifier: 0BSD
"""Linear skin evaluation for private static grasp fitting; no mesh mutation."""
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

class ClosedSkin:
    """Temporary capped analysis surface; never changes the rendered mesh."""
    def __init__(self,points,faces):
        points=[Vector(p) for p in points];faces=[tuple(f) for f in faces]
        counts={}
        for f in faces:
            for a,b in zip(f,f[1:]+f[:1]):
                key=tuple(sorted((a,b)));counts[key]=counts.get(key,0)+1
        edges={e for e,n in counts.items() if n==1}
        while edges:
            a,b=edges.pop();loop=[a,b]
            while loop[-1]!=loop[0]:
                choices=[e for e in edges if loop[-1] in e]
                if not choices:break
                edge=choices[0];edges.remove(edge);loop.append(edge[1] if edge[0]==loop[-1] else edge[0])
            if loop[-1]==loop[0] and len(loop)>3:
                center=sum((points[i] for i in loop[:-1]),Vector())/(len(loop)-1)
                k=len(points);points.append(center)
                faces.extend((a,b,k) for a,b in zip(loop,loop[1:]))
        ids={i for f in faces for i in f}
        self.valid=bool(ids)
        if not ids:return
        self.lo=np.min([points[i] for i in ids],axis=0);self.hi=np.max([points[i] for i in ids],axis=0)
        self.bvh=BVHTree.FromPolygons(points,faces)
        self.ray=Vector((1,.371,.217)).normalized()
    def depths(self,points):
        if not self.valid:return []
        candidates=points[np.all((points>=self.lo)&(points<=self.hi),axis=1)]
        result=[]
        for p in candidates:
            origin=Vector(p);count=0
            for _ in range(32):
                hit,_,_,_=self.bvh.ray_cast(origin,self.ray,2)
                if hit is None:break
                count+=1;origin=hit+self.ray*2e-7
            if count%2:
                nearest=self.bvh.find_nearest(Vector(p))
                if nearest[0] is not None:result.append(nearest[3]*1000)
        return result

class HandSkin:
    def __init__(self,body,rig,weapon,side,probe):
        self.probe=probe;self.side=side;self.other_radius=.006;self.exact=False;self.other=None;self.weapon_weight=30
        self.names={g.index:g.name for g in body.vertex_groups}
        weights=[{self.names[g.group]:g.weight for g in v.groups} for v in body.data.vertices]
        self.ids=[i for i,w in enumerate(weights) if sum(v for n,v in w.items() if n.startswith(side+'Hand'))>.995]
        self.index={v:i for i,v in enumerate(self.ids)}
        rest=rig.matrix_world.inverted()@body.matrix_world
        coords=np.array([list(rest@body.data.vertices[i].co)+[1] for i in self.ids])
        self.parts={};self.fixed=np.zeros((len(self.ids),4))
        inv=weapon.inverted()@rig.matrix_world
        self.labels=[]
        for i in self.ids:
            w=weights[i];scores={f:sum(v for n,v in w.items() if n.startswith(side+'Hand'+f)) for f in ('Thumb','Index','Middle','Ring','Pinky')}
            f=max(scores,key=scores.get);self.labels.append(f if scores[f]>.65 else 'Palm')
        for bone in rig.pose.bones:
            mass=np.array([weights[i].get(bone.name,0) for i in self.ids])
            if not np.any(mass):continue
            data=(coords@np.array(rig.data.bones[bone.name].matrix_local.inverted()).T)*mass[:,None]
            if bone.name.startswith(side+'Hand'):self.parts[bone.name]=data
            else:self.fixed+=data@np.array(inv@bone.matrix).T
        self.edges=[]
        for e in body.data.edges:
            a,b=e.vertices
            if a in self.index and b in self.index:
                length=(body.data.vertices[a].co-body.data.vertices[b].co).length
                if length>.001:self.edges.append((self.index[a],self.index[b],length))
        self.faces=[tuple(self.index[i] for i in p.vertices) for p in body.data.polygons if all(i in self.index for i in p.vertices)]
        self.family_faces={f:[face for face in self.faces if sum(self.labels[i]==f for i in face)>=len(face)-1] for f in ('Thumb','Index','Middle','Ring','Pinky')}
    def points(self,matrices):
        out=self.fixed.copy()
        for name,data in self.parts.items():out+=data@np.array(matrices[name]).T
        return out[:,:3]
    def cost(self,matrices,segments,other_segments=()):
        pts=self.points(matrices);score=0
        # Vertices and face centres are evaluated from the actual skin weights.
        samples=list(pts)+[np.mean(pts[list(f)],axis=0) for f in self.faces]
        for p in samples:
            point=Vector(p);r=self.probe.probe(point,rays=1)
            depth=r['nearest_distance_mm'] if r['inside'] is True else 0
            env=self.probe.outer_grip_span(point)
            if env.get('inside_outer_grip'):depth=max(depth,env['span_depth_mm'])
            score+=max(0,depth-.5)**2*self.weapon_weight
        for a,b,length in self.edges:
            ratio=np.linalg.norm(pts[a]-pts[b])/length
            score+=max(0,ratio-1.6)**2*2000
        # Skin must stay outside the interior of a different distal digit.
        for family,a,b in ([] if self.exact else list(segments)+list(other_segments)):
            a=np.array(a);d=np.array(b)-a;denom=float(d@d)
            if denom<1e-10:continue
            t=np.clip(((pts-a)@d)/denom,0,1)
            dist=np.linalg.norm(pts-a-t[:,None]*d,axis=1)
            allowed=np.array([label not in (family,'Palm') for label in self.labels])
            score+=float(np.sum(np.maximum(0,self.other_radius-dist[allowed])**2))*1e9
        if self.exact:
            for family,faces in self.family_faces.items():
                volume=ClosedSkin(pts,faces)
                selected=pts[np.array([label not in (family,'Palm') for label in self.labels])]
                score+=sum(max(0,d-.25)**2 for d in volume.depths(selected))*120
            if self.other is not None:
                score+=sum(max(0,d-.25)**2 for d in self.other.depths(np.array(samples)))*150
                palm=pts[np.array([label=='Palm' for label in self.labels])]
                gaps=sorted(self.other.bvh.find_nearest(Vector(p))[3]*1000 for p in palm)
                score+=sum(max(0,d-1)**2 for d in gaps[:12])*2
        return score
