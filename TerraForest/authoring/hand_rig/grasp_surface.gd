# SPDX-License-Identifier: 0BSD
# A grasp target is a set of triangles in the wrist's local frame. Accept
# separate mesh parts, primitive proxies or a posed second hand as needed.
extends RefCounted


# Independent check on the finished skin, including real contact direction.
# A point must face into the selected surface to qualify as a load contact.
func pad_gaps(p:PackedVector3Array)->Array:
	var gaps:=[]
	for d in 5:
		var start:=921+241*d
		var distance:=INF
		for k in range(4,15):
			var first:=start+16*k
			var center:=Vector3.ZERO
			for i in 16:center+=p[first+i]*62.5
			for i in 16:
				var point:=p[first+i]*1000.
				var q:=nearest(point,minf(distance,16.))
				if not q.is_finite():continue
				if (point-center).dot(q-point)<0.:continue
				distance=minf(distance,q.distance_to(point))
		gaps.append(snappedf(distance,.01) if is_finite(distance) else -1.)
	return gaps
const CELL:=20.
const RANGE:=28.
var faces:=PackedVector3Array()
var bins:={}
var boxes:Array[AABB]=[]
var visits:=0

static func cell(p:Vector3)->Vector3i:
	return Vector3i((p/CELL).floor())

func add_triangles(local:Transform3D,vertices:PackedVector3Array)->void:
	var mm:=Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*1000.),Vector3.ZERO)
	var pts:PackedVector3Array=(mm*local)*vertices
	var reach:=AABB(Vector3(-150,-140,-175),Vector3(300,360,315))
	for i in range(0,pts.size(),3):
		var a:=pts[i]
		var b:=pts[i+1]
		var c:=pts[i+2]
		if (b-a).cross(c-a).length_squared()<.000001:continue
		var box:=AABB(a,Vector3.ZERO).expand(b).expand(c).grow(.001)
		if not box.intersects(reach):continue
		var lo:=cell(box.position.max(reach.position))
		var hi:=cell(box.end.min(reach.end))
		var key:=boxes.size()
		boxes.append(box)
		faces.append(a)
		faces.append(b)
		faces.append(c)
		for y in range(lo.y,hi.y+1):
			for z in range(lo.z,hi.z+1):
				for x in range(lo.x,hi.x+1):
					var bin:=Vector3i(x,y,z)
					if not bins.has(bin):bins[bin]=[]
					bins[bin].append(key)

func add_model(wrist:Transform3D,root:Node3D)->void:
	var to_hand:=wrist.affine_inverse()
	var parts:=root.find_children("*","MeshInstance3D",true,false)
	if root is MeshInstance3D:parts.append(root)
	for part:MeshInstance3D in parts:
		if not part.visible or not part.mesh or absf(part.global_transform.basis.determinant())<.1:continue
		add_triangles(to_hand*part.global_transform,part.mesh.get_faces())

# Voronoi regions of a triangle, including the edge and corner cases.
static func closest(p:Vector3,a:Vector3,b:Vector3,c:Vector3)->Vector3:
	var ab:=b-a
	var ac:=c-a
	var v:=p-a
	var d1:=ab.dot(v)
	var d2:=ac.dot(v)
	if d1<=0. and d2<=0.:return a
	var d3:=ab.dot(p-b)
	var d4:=ac.dot(p-b)
	if d3>=0. and d4<=d3:return b
	var vc:=d1*d4-d3*d2
	if vc<=0. and d1>=0. and d3<=0.:return a+ab*(d1/(d1-d3))
	var d5:=ab.dot(p-c)
	var d6:=ac.dot(p-c)
	if d6>=0. and d5<=d6:return c
	var vb:=d5*d2-d1*d6
	if vb<=0. and d2>=0. and d6<=0.:return a+ac*(d2/(d2-d6))
	var va:=d3*d6-d5*d4
	if va<=0. and d4>=d3 and d5>=d6:return b+(c-b)*((d4-d3)/(d4-d3+d5-d6))
	return a+(ab*vb+ac*vc)/(va+vb+vc)

func nearest(p:Vector3,radius:=RANGE)->Vector3:
	var lo:=cell(p-Vector3.ONE*radius)
	var hi:=cell(p+Vector3.ONE*radius)
	var best:=radius*radius
	var result:=Vector3.INF
	for y in range(lo.y,hi.y+1):
		for z in range(lo.z,hi.z+1):
			for x in range(lo.x,hi.x+1):
				var bin:=Vector3i(x,y,z)
				if not bins.has(bin):continue
				for key:int in bins[bin]:
					var box:=boxes[key]
					if p.distance_squared_to(p.clamp(box.position,box.end))>=best:continue
					var j:=key*3
					var q:=closest(p,faces[j],faces[j+1],faces[j+2])
					visits+=1
					var dd:=p.distance_squared_to(q)
					if dd<best:
						best=dd
						result=q
	return result
