# SPDX-License-Identifier: 0BSD
# Surface tests in millimetres. Use the actual triangles for this GLB chart.
extends RefCounted

const Layout=preload("fitted_layout.gd")
const Controls=preload("hand_controls.gd")
const Separate=preload("finger_clearance.gd")
const MM:=Transform3D(Basis(Vector3(1000,0,0),Vector3(0,1000,0),Vector3(0,0,1000)),Vector3.ZERO)
# The approved grip's socket runs diagonally across the hand. Align the
# wrist to the shaft before measuring radial clearances in the YZ plane.
const SEAT_ANGLE:=.235
const BAR:=Vector2(52.30,-22.595)
const RAD:=10.
const WEB_ALLOWANCE:=7.

var layout:Layout
var index:PackedInt32Array
var colors:PackedColorArray
var palm:Array[PackedInt32Array]=[]
var patches:Array[PackedInt32Array]=[]
var owner:=PackedInt32Array()
var rows:=PackedInt32Array()
var bind:PackedVector3Array
var inherited:={}
var web_edges:=PackedInt32Array()
var dimensions:Array[Vector2]=[]
var alignment:=Basis.IDENTITY
var valid:=false

func _init(raw:Array,chart:Layout,handed:float)->void:
	layout=chart
	if layout.shaft:alignment=Basis(Vector3.BACK,handed*SEAT_ANGLE)
	index=raw[Mesh.ARRAY_INDEX]
	bind=raw[Mesh.ARRAY_VERTEX]
	colors=raw[Mesh.ARRAY_COLOR]
	var offsets:=PackedInt32Array()
	for d in 5:
		dimensions.append(layout.profile(bind,d))
		offsets.append(patches.size())
		for k in layout.rings[d].size()-1:
			patches.append(PackedInt32Array())
			owner.append(d)
			rows.append(k)
	var groups:={}
	for j in range(0,index.size(),3):
		var a:=index[j]
		var b:=index[j+1]
		var c:=index[j+2]
		var digit:=mini(layout.digit[a],mini(layout.digit[b],layout.digit[c]))
		var last:=maxi(layout.digit[a],maxi(layout.digit[b],layout.digit[c]))
		if digit>=0:
			if digit!=last:return
			var k:=mini(layout.row[a],mini(layout.row[b],layout.row[c]))
			if k<0 or k+1>=layout.rings[digit].size():return
			patches[offsets[digit]+k].append_array(index.slice(j,j+3))
			continue
		if last>=0:
			for edge in [Vector2i(a,b),Vector2i(b,c),Vector2i(c,a)]:
				if layout.digit[edge.x]<0 and layout.digit[edge.y]>=0:
					web_edges.append_array([edge.x,edge.y])
		var cell:=Vector3i(((bind[a]+bind[b]+bind[c])/.045).floor())
		if not groups.has(cell):groups[cell]=PackedInt32Array()
		groups[cell].append_array(index.slice(j,j+3))
	for ids in groups.values():palm.append(ids)
	for ids in patches:
		if ids.is_empty():return
	# Keep exact inherited face pairs only. Adjacent strips share their
	# boundary by construction. Do not forgive a new pair in the same patch.
	self_contact(bind,true)
	valid=true

# Compare actual triangle pairs within a patch, including the inherited
# thumb attachment. An edit cannot introduce crossings on a different face.
static func web_crossings(p:PackedVector3Array,strip:PackedInt32Array,region:PackedInt32Array)->Dictionary:
	var hits:={}
	for j in range(0,strip.size(),3):
		var face:=strip.slice(j,j+3)
		for i in range(0,region.size(),3):
			var other:=region.slice(i,i+3)
			if Separate.crosses(p,face,other) or Separate.crosses(p,other,face):hits[Vector2i(j,i)]=true
	return hits

func stretch(p:PackedVector3Array)->float:
	var mm:=0.
	for i in range(0,web_edges.size(),2):
		var a:=web_edges[i]
		var b:=web_edges[i+1]
		mm=maxf(mm,p[a].distance_to(p[b])-bind[a].distance_to(bind[b]))
	return mm*1000.

# Mirror grip.gdshader's default (identity wrist) trail on a private copy.
# Changing the encoded weight to zero would also change the supplied skin.
func passive(vertices:PackedVector3Array)->PackedVector3Array:
	if layout.shaft:return vertices
	var p:=vertices.duplicate()
	var pivot:=Vector3(0,.092,0)
	for i in p.size():
		if colors[i].a<1. and p[i].y>.08:
			p[i]=pivot+Quaternion(.05*(1.-colors[i].a),0.,0.,1.).normalized()*(p[i]-pivot)
	return p

static func bounds(p:PackedVector3Array,ids:PackedInt32Array)->AABB:
	var box:=AABB(p[ids[0]],Vector3.ZERO)
	for i in ids:box=box.expand(p[i])
	return box

func new_hit(p:PackedVector3Array,i:int,j:int,learn:bool)->bool:
	var first:=patches[i]
	var second:=patches[j] if j>=0 else palm[-1-j]
	if not Separate.crosses(p,first,second) and not Separate.crosses(p,second,first):return false
	var key:=Vector2i(i,j)
	if learn:
		inherited[key]=web_crossings(p,first,second)
		return false
	if not inherited.has(key):return true
	for hit in web_crossings(p,first,second):
		if not inherited[key].has(hit):return true
	return false

func self_contact(screen:PackedVector3Array,learn:=false)->String:
	var p:=MM*screen
	var regions:Array[AABB]=[]
	var boxes:Array[AABB]=[]
	for ids in palm:regions.append(bounds(p,ids))
	for ids in patches:boxes.append(bounds(p,ids))
	for i in patches.size():
		var d:=owner[i]
		var label:String=Controls.DIGITS[d]
		if rows[i]>0:
			for j in palm.size():
				if boxes[i].intersects(regions[j]) and new_hit(p,i,-1-j,learn):
					return label+" into palm"
		for j in i:
			if owner[j]==d and rows[i]-rows[j]<=1:continue
			if not boxes[i].intersects(boxes[j]):continue
			if new_hit(p,i,j,learn):
				if owner[j]==d:return label+" folded into itself"
				return "Finger contact  "+Controls.DIGITS[owner[j]]+"/"+label
	return ""

# Closest point on each projected triangle, including its interior. Slot
# zero is palm, followed by index through thumb. The thumb opposes the
# folded fingers on the outside of this grip.
func gaps(screen:PackedVector3Array)->PackedFloat32Array:
	var g:=PackedFloat32Array([INF,INF,INF,INF,INF,INF])
	var flat:=PackedVector2Array()
	for v in screen:
		var w:=alignment*v
		flat.append(Vector2(w.y,w.z)*1000.-BAR)
	for j in range(0,index.size(),3):
		var a:=flat[index[j]]
		var b:=flat[index[j+1]]
		var c:=flat[index[j+2]]
		var slot:=1+mini(layout.digit[index[j]],mini(layout.digit[index[j+1]],layout.digit[index[j+2]]))
		var limit:=g[slot]+RAD
		var lo:=a.min(b).min(c)
		var hi:=a.max(b).max(c)
		if lo.x>limit or lo.y>limit or hi.x< -limit or hi.y< -limit:continue
		var edges:=Vector3(a.cross(b),b.cross(c),c.cross(a))
		if edges[edges.min_axis_index()]>0. or edges[edges.max_axis_index()]<0.:
			g[slot]=-RAD
			continue
		var nearest:=Geometry2D.get_closest_point_to_segment(Vector2.ZERO,a,b).length()
		nearest=minf(nearest,Geometry2D.get_closest_point_to_segment(Vector2.ZERO,b,c).length())
		nearest=minf(nearest,Geometry2D.get_closest_point_to_segment(Vector2.ZERO,c,a).length())
		g[slot]=minf(g[slot],nearest-RAD)
	return g

func bar_contact(screen:PackedVector3Array)->String:
	for gap in gaps(screen):
		if gap<0.:return "Handle contact"
	return ""

func reject(candidate:Dictionary,bar:bool)->String:
	var p:PackedVector3Array=candidate.arrays[Mesh.ARRAY_VERTEX]
	if not layout.sealed(candidate.arrays):return "Split atlas seam"
	for d in 5:
		var delta:Vector2=(layout.profile(p,d)-dimensions[d]).abs()
		if delta.x>.30 or delta.y>.30:return Controls.DIGITS[d]+" changed length or thickness"
	if stretch(p)>WEB_ALLOWANCE:return "Web stretched too far"
	if bar:
		var contact:=bar_contact(candidate.screen)
		if not contact.is_empty():return contact
	return self_contact(candidate.screen)

# Check the actual left and right skins in one frame. Their triangle indices
# differ only in winding. The palm groups include the web and forearm.
func between(left:PackedVector3Array,right:PackedVector3Array)->bool:
	var a:=MM*left
	var b:=MM*right
	if not bounds(a,index).intersects(bounds(b,index)):return false
	var ids:=palm+patches
	var boxes:Array[AABB]=[]
	for group in ids:boxes.append(bounds(b,group))
	var all:=a+b
	for group in ids:
		var box:=bounds(a,group)
		for j in boxes.size():
			if not box.intersects(boxes[j]):continue
			var other:=ids[j].duplicate()
			for i in other.size():other[i]+=a.size()
			if Separate.crosses(all,group,other) or Separate.crosses(all,other,group):return true
	return false
