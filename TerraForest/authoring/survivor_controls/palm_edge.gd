# SPDX-License-Identifier: 0BSD
# Offline trial on the open chart. Change one contour, then transfer it
# only if every gesture has the very same original patch in bind space.
extends RefCounted

const Layout=preload("../hand_rig/fitted_layout.gd")
const Reader=preload("../lab_survivor/fitted.gd")
# Outermost point of each cross-section, from wrist to little knuckle.
const ROWS:=[498,538,578,618,658,695,732,769,809,849,889]
const TEST:=[656,693,730]

static func angles(p:PackedVector3Array)->Vector3:
	var result:=Vector3.ZERO
	for j in 3:
		var i:int=TEST[j]
		result[j]=rad_to_deg((p[i]-p[i-1]).angle_to(p[i+1]-p[i]))
	return result

static func fair(p:PackedVector3Array)->PackedVector3Array:
	var q:=p.duplicate()
	for r in range(1,ROWS.size()):
		var mid:int=ROWS[r]
		var y:=p[mid].y
		var strength:=smoothstep(-.005,.014,y)
		# Chord-length weighting keeps unevenly spaced samples in place
		# along the arc. Fix the outside landmark and feather both ends.
		for step in 3:
			var last:=q.duplicate()
			for col in range(-5,6):
				var i:=mid+col
				var d:=last[i].distance_to(last[i-1])
				var e:=last[i].distance_to(last[i+1])
				var target:=last[i-1].lerp(last[i+1],d/(d+e))
				q[i]=last[i].lerp(target,.58*(1.-smoothstep(3.,6.,absf(col))))
		var shift:=p[mid]-q[mid]
		for col in range(-5,6):
			var i:=mid+col
			# Preserve the bearing face under the palm. Rounding that face
			# too pulls the dominant palm off a narrow handle.
			var weight:=strength*smoothstep(-3.,-1.7,col)
			# Carry the curvature up to the last palm ring. Stopping one
			# row short moved the sharp edge to the little-finger socket.
			if col==-3:weight=.50*smoothstep(.062,.078,y)
			if col==-2:weight=lerpf(weight,.90,smoothstep(.074,.078,y))
			q[i]=p[i].lerp(q[i]+shift*(1.-smoothstep(0.,6.,absf(col))),weight)
		q[mid]=p[mid]
	return q

static func face(p:PackedVector3Array,a:int,b:int,c:int)->Vector3:
	return (p[b]-p[a]).cross(p[c]-p[a])

static func put(raw:PackedByteArray,ref:Array,id:int,v:Vector3)->void:
	for axis in 3:raw.encode_float(int(ref[0])+12*id+4*axis,v[axis])

# Restore sample spacing across the outer edge. The original planar
# projection clamps several distinct points to one column of the atlas.
# In UV2 only fractional UV changes. Keep pigment, blend and signed nail flags.
static func spread(reader:Reader,raw:PackedByteArray,q:PackedVector3Array,map:Layout)->bool:
	var ref:Array=reader.data.hands.base.uv2
	var chart:=reader.bytes(ref).to_vector2_array()
	var outer:Array=reader.data.hands.base.uv
	var back:=reader.bytes(outer).to_vector2_array()
	var collapsed:=0
	var least:=INF
	for r in range(1,ROWS.size()):
		var mid:int=ROWS[r]
		var first:=mid-9
		var last:=mid+1
		var full:=0.
		for i in range(first+1,last+1):full+=q[i-1].distance_to(q[i])
		var start:=fposmod(chart[first].x,1.)
		var v:=fposmod(chart[mid].y,1.)
		var end:=.027+.115*smoothstep(.15,.43,v)
		var walk:=0.
		var previous:=start
		for i in range(first+1,last+1):
			if map.digit[i]!=-1 or chart[i].x<0. or chart[i].y<0.:return false
			walk+=q[i-1].distance_to(q[i])
			if chart[i].x==chart[i-1].x:collapsed+=1
			var u:=lerpf(start,end,walk/full)
			var pos:=int(ref[0])+8*i
			raw.encode_float(pos,floorf(chart[i].x)+u)
			var value:=raw.decode_float(pos)
			if floorf(value)!=floorf(chart[i].x) or raw.decode_float(pos+4)!=chart[i].y:return false
			least=minf(least,previous-fposmod(value,1.))
			previous=fposmod(value,1.)
		# On the back of the hand the outer samples also pile up at
		# the edge of the texture. Stay inside its original skin strip.
		# Keep the wrist, finger roots and blends fixed.
		first=mid-2
		last=mid+6
		full=0.
		walk=0.
		for i in range(first+1,last+1):full+=q[i-1].distance_to(q[i])
		for i in range(first,last):
			if map.digit[i]!=-1 or i in map.seams.values():return false
			if i>first:walk+=q[i-1].distance_to(q[i])
			# Follow the photographed hand's outside margin, then blend
			# towards the unmodified knuckle instead of stretching its
			# last few texels across the full width of the palm.
			var t:=walk/full
			var margin:=back[mid]+Vector2((3.+2.*r)/1024.,0.)
			var sample:=margin.lerp(back[last],t)
			var tip:=maxf(0.,(r-6.)/4.)
			var blend:=.47*tip*tip*(1.-t*t)*minf(1.,(i-first)*.5)
			sample.x=lerpf(sample.x,back[1423+i-first].x,blend)
			for axis in 2:raw.encode_float(int(outer[0])+8*i+4*axis,sample[axis])
	# Zero palm weight on the little root does not imply unused UVs.
	# Its interpolated neighbours still sample this image. Continue the
	# last row into the root instead of pointing every corner at (.5,.25).
	var base_ring:PackedInt32Array=map.rings[3][0]
	if base_ring[0]!=1419 or base_ring.size()!=16:return false
	for j in 8:
		var id:=base_ring[j]
		if chart[id]!=Vector2(255.5,.25):return false
		var point:=883+j
		var u:=raw.decode_float(int(ref[0])+point*8)
		raw.encode_float(int(ref[0])+id*8,u)
		raw.encode_float(int(ref[0])+id*8+4,.026)
	# The inventory presenter consumes the same packed chart separately.
	var other:Array=reader.data.hands.chart
	if reader.bytes(ref)!=reader.bytes(other):return false
	for i in range(0,int(ref[1]),4):
		raw.encode_float(int(other[0])+i,raw.decode_float(int(ref[0])+i))
	print("ITEM palm columns collapsed ",collapsed," trial minimum U step ",least)
	return collapsed>0 and least>.001

static func preview(reader:Reader)->bool:
	var h:Dictionary=reader.data.hands
	var src:=reader.vertices(h.base,false)
	var p:PackedVector3Array=src[Mesh.ARRAY_VERTEX]
	var n:PackedVector3Array=src[Mesh.ARRAY_NORMAL]
	var map:=Layout.new()
	if not map.decode(h,src,false) or p.size()!=3087:return false
	if p[693].distance_to(Vector3(.04048,.04299,-.02509))>.00002:return false
	var q:=fair(p)
	var m:=n.duplicate()
	var peak:=0.
	var edited:={}
	for r in range(1,ROWS.size()):
		var mid:int=ROWS[r]
		if q[mid]!=p[mid] or (r<7 and q[mid-3]!=p[mid-3]):return false
		for col in range(-5,6):
			var i:=mid+col
			if map.digit[i]!=-1 or i in map.seams.values():return false
			peak=maxf(peak,q[i].distance_to(p[i]))
			var across:=(q[i]-q[i-1]).normalized()+(q[i+1]-q[i]).normalized()
			# Use the tangent into the unmodified little root at the end.
			var ahead:Vector3=q[int(ROWS[r+1])+col] if r+1<ROWS.size() else q[1425+col]
			var along:=ahead-q[int(ROWS[r-1])+col]
			var normal:=along.cross(across).normalized()
			if normal.dot(n[i])<0:normal=-normal
			if not normal.is_normalized() or normal.dot(n[i])<.7:return false
			m[i]=normal
			edited[i]=true
	# Re-run the landmark measurements from the approved 05B preview.
	# They describe width and relief but by themselves miss a sharp ledge.
	var flare:=(q[695].x-q[538].x)*1000.
	var relief:=(q[695].x-q[849].x)*1000.
	var pad:=map.profile(q,3).y
	print("ITEM 05B pad_mm ",pad," flare ",flare," relief ",relief)
	if absf(flare-15.386)>.01 or absf(relief-4.607)>.01 or absf(pad-12.430)>.01:return false
	if q[498]!=p[498] or q[849]!=p[849]:return false
	var index:=reader.bytes(h.base.i).to_int32_array()
	for crease:Vector4i in [Vector4i(886,847,887,848),Vector4i(1422,887,1423,888)]:
		var i:=crease.x
		var j:=crease.y
		var k:=crease.z
		var l:=crease.w
		var old_turn:=rad_to_deg(face(p,j,k,i).angle_to(face(p,j,l,k)))
		var new_turn:=rad_to_deg(face(q,j,k,i).angle_to(face(q,j,l,k)))
		print("ITEM little root ",j," to ",k," turn ",old_turn," to ",new_turn)
		if new_turn>=36. or new_turn>=old_turn:return false
	var faces:=0
	var min_area:=1.
	for j in range(0,index.size(),3):
		var a:=index[j]
		var b:=index[j+1]
		var c:=index[j+2]
		if not (edited.has(a) or edited.has(b) or edited.has(c)):continue
		var before:=face(p,a,b,c)
		var after:=face(q,a,b,c)
		if before.dot(after)<=0:return false
		min_area=minf(min_area,after.length()/before.length())
		faces+=1
	print("ITEM bind degrees ",angles(p)," to ",angles(q)," peak_mm ",peak*1000.," faces ",faces," min_area_ratio ",min_area)
	if min_area<.50 or peak>.004 or angles(q)[angles(q).max_axis_index()]>32.:return false
	# Read the original bytes until validation finishes. No serializer
	# or backup asset. The independent shaft and feed stay put.
	var raw:=reader.blob.duplicate()
	var shapes:Array=[h.base]+h.poses.values()
	for shape:Dictionary in shapes:
		var flip:bool=shape.get("left",false)
		var src_pose:=reader.vertices(shape,flip)
		var pts:PackedVector3Array=src_pose[Mesh.ARRAY_VERTEX]
		var normals:PackedVector3Array=src_pose[Mesh.ARRAY_NORMAL]
		if pts.size()!=p.size() or normals.size()!=n.size():return false
		for i:int in edited:
			if p[i]!=pts[i] or n[i].distance_to(normals[i])>.001:return false
			put(raw,shape.v,i,Transform3D.FLIP_X*q[i] if flip else q[i])
			put(raw,shape.n,i,Transform3D.FLIP_X*m[i] if flip else m[i])
	if not spread(reader,raw,q,map):return false
	var old:=reader.blob
	reader.blob=raw
	var count:=0
	for shape:Dictionary in shapes:
		var pts:=reader.bytes(shape.v).to_vector3_array()
		var normals:=reader.bytes(shape.n).to_vector3_array()
		var src_p:=old.slice(int(shape.v[0]),int(shape.v[0]+shape.v[1])).to_vector3_array()
		var src_n:=old.slice(int(shape.n[0]),int(shape.n[0]+shape.n[1])).to_vector3_array()
		for i in pts.size():
			if edited.has(i):
				if pts[i]!=(Transform3D.FLIP_X*q[i] if shape.get("left",false) else q[i]):return false
			elif pts[i]!=src_p[i] or normals[i]!=src_n[i]:return false
			if map.digit[i]>=0:count+=1
	for shape:Dictionary in [h.closed,h.feed]:
		for ref:Array in [shape.v,shape.n]:
			if reader.bytes(ref)!=old.slice(int(ref[0]),int(ref[0]+ref[1])):return false
	print("ITEM shapes ",shapes.size()," patch samples ",edited.size()," fixed digit samples ",count," shaft and feed unchanged")
	return true
