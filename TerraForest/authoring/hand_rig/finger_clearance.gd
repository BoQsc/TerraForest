# SPDX-License-Identifier: 0BSD
# Surface checks are independent of the joint solver and its contact proxies.
extends RefCounted

const FIRST:=921
const SIZE:=241
const NAMES:=["index","middle","ring","little","thumb"]
var patches:Array[PackedInt32Array]=[]

func _init(index:PackedInt32Array,layout:RefCounted)->void:
	# Use the actual triangle diagonal and weld the atlas seams. Each patch
	# joins two consecutive rings of one digit, including the terminal fan.
	for i in 75:patches.append(PackedInt32Array())
	var ids:=index.duplicate()
	for i in ids.size():
		if ids[i]>=layout.vertex_count:ids[i]=layout.duplicates[ids[i]-layout.vertex_count]
	for i in range(0,ids.size(),3):
		var a:=ids[i]-FIRST
		var b:=ids[i+1]-FIRST
		var c:=ids[i+2]-FIRST
		var low:=mini(a,mini(b,c))
		if low<0 or low/SIZE!=maxi(a,maxi(b,c))/SIZE:continue
		var j:=low/SIZE*15+low%SIZE/16
		patches[j].append_array(ids.slice(i,i+3))

static func crosses(p:PackedVector3Array,edges:PackedInt32Array,faces:PackedInt32Array)->bool:
	for u in range(0,edges.size(),3):
		var a:=p[edges[u]]
		var b:=p[edges[u+1]]
		var c:=p[edges[u+2]]
		var lo:=a.min(b).min(c)
		var hi:=a.max(b).max(c)
		for v in range(0,faces.size(),3):
			var x:=p[faces[v]]
			var y:=p[faces[v+1]]
			var z:=p[faces[v+2]]
			var near:=x.min(y).min(z)
			var far:=x.max(y).max(z)
			if near.x>hi.x or near.y>hi.y or near.z>hi.z or far.x<lo.x or far.y<lo.y or far.z<lo.z:continue
			if Geometry3D.segment_intersects_triangle(a,b,x,y,z)!=null or \
					Geometry3D.segment_intersects_triangle(b,c,x,y,z)!=null or \
					Geometry3D.segment_intersects_triangle(c,a,x,y,z)!=null:return true
	return false

func pairs(points:PackedVector3Array)->Dictionary:
	# Millimetres keep the small triangles above determinant tolerances.
	var p:=Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*1000.),Vector3.ZERO)*points
	var spans:Array[AABB]=[]
	var boxes:Array[AABB]=[]
	for d in 5:
		var start:=FIRST+SIZE*d
		var bounds:=AABB(p[start],Vector3.ZERO)
		var prev:=bounds
		for k in 16:
			var first:=start+16*k
			var rect:=AABB(p[first],Vector3.ZERO)
			if k<15:
				for i in range(1,16):rect=rect.expand(p[first+i])
			if k:spans.append(rect.merge(prev))
			bounds=bounds.merge(rect)
			prev=rect
		boxes.append(bounds)
	var found:={}
	for a in 4:
		for b in range(a+1,5):
			if not boxes[a].intersects(boxes[b]):continue
			for i in range(15*a,15*a+15):
				if not spans[i].intersects(boxes[b]):continue
				for j in range(15*b,15*b+15):
					if not spans[i].intersects(spans[j]):continue
					if crosses(p,patches[i],patches[j]) or crosses(p,patches[j],patches[i]):
						found[NAMES[a]+"/"+NAMES[b]]=Vector2i(i%15,j%15)
						break
				if found.has(NAMES[a]+"/"+NAMES[b]):break
	return found
