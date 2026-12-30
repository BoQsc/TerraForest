# SPDX-License-Identifier: 0BSD
# Pose construction for the standalone study. Limits are artistic guardrails
# for the survivor's ring layout. Source dimensions come from check_hands.py.
extends RefCounted

const Hand=preload("res://addons/addon_character_calibration/anatomy/hand_rest.gd")
const Detail=preload("res://authoring/hand_rig/hand_detail.gd")
const STEPS:=28
const FIRST:=921
const LENGTHS:=[76.86,80.64,74.96,61.19,61.97]
const RING_LIMIT:=78.
const PIP_LIMIT:=116.
const DIP_LIMIT:=100.

static func centers(points:PackedVector3Array,start:int)->PackedVector3Array:
	var result:=PackedVector3Array()
	for k in 15:
		var p:=Vector3.ZERO
		for i in 16:p+=points[start+16*k+i]
		result.append(p/16.)
	result.append(points[start+240])
	return result

static func frame(p:PackedVector3Array,chain:PackedVector3Array,start:int,k:int)->Basis:
	k=mini(k,14)
	var y:=chain[maxi(0,k-1)].direction_to(chain[k+1])
	var x:=(p[start+16*k+6]-p[start+16*k+14]).slide(y).normalized()
	return Basis(x,y,x.cross(y))

static func carry(axes:Basis,tangent:Vector3)->Basis:
	return Basis(Quaternion(axes.y,tangent))*axes

# Interpolate joint frames, then reconstruct the chain from the unbent
# link lengths. Direct vertex interpolation collapses the inside of a bend.
static func solve(a:Array,b:Array,t:float,source:PackedVector3Array,layout:RefCounted,guard_axis:Vector3)->Array:
	if not guard_axis.is_zero_approx():t=smoothstep(0.,1.,t)
	var pa:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
	var pb:PackedVector3Array=b[Mesh.ARRAY_VERTEX]
	var na:PackedVector3Array=a[Mesh.ARRAY_NORMAL]
	var nb:PackedVector3Array=b[Mesh.ARRAY_NORMAL]
	var p:=pa.duplicate()
	var n:=na.duplicate()
	for i in FIRST:
		p[i]=pa[i].lerp(pb[i],t)
		n[i]=na[i].lerp(nb[i],t).normalized()
	for d in 5:
		var first:=FIRST+d*Hand.DIGIT
		var ca:=centers(pa,first)
		var cb:=centers(pb,first)
		var rest:=centers(source,first)
		var pos:=ca[0].lerp(cb[0],t)
		var first_a:=carry(frame(pa,ca,first,0),ca[0].direction_to(ca[1]))
		var first_b:=carry(frame(pb,cb,first,0),cb[0].direction_to(cb[1]))
		var mid:=first_a.slerp(first_b,t)
		var segments:Array[Basis]=[mid]
		var repr_a:Array[Basis]=[first_a]
		var repr_b:Array[Basis]=[first_b]
		var positions:=PackedVector3Array([pos])
		for k in range(1,16):
			# Express each bend in its parent's moving frame. Interpolating
			# absolute directions can flip neighbouring links opposite ways.
			var root_a:=carry(first_a,ca[k-1].direction_to(ca[k]))
			var root_b:=carry(first_b,cb[k-1].direction_to(cb[k]))
			var bend:=t
			if d==0 and not guard_axis.is_zero_approx():
				# Fold the distal joint before turning in toward the guard.
				# The proximal link stays outside until the tip has cleared.
				bend+=t*(1.-t)*(1.98+.07*smoothstep(4.,8.,k))
			var relative:=(first_a.transposed()*root_a).slerp(first_b.transposed()*root_b,bend)
			var angle:=Vector3.UP.angle_to(relative.y)
			if angle>deg_to_rad(RING_LIMIT):
				relative=Basis.IDENTITY.slerp(relative,deg_to_rad(RING_LIMIT)/angle)
			mid=(mid*relative).orthonormalized()
			first_a=root_a
			first_b=root_b
			repr_a.append(root_a)
			repr_b.append(root_b)
			segments.append(mid)
			positions.append(positions[k-1]+mid.y*rest[k-1].distance_to(rest[k]))
		for k in 16:
			pos=positions[k]
			var fa:=frame(pa,ca,first,k)
			var fb:=frame(pb,cb,first,k)
			var anchor:=mini(14,k)
			var tangent:=positions[maxi(0,anchor-1)].direction_to(positions[anchor+1])
			var local_a:=carry(segments[k]*repr_a[k].transposed()*fa,tangent)
			var local_b:=carry(segments[k]*repr_b[k].transposed()*fb,tangent)
			var axes:=local_a.slerp(local_b,t)
			var ra:=axes*fa.transposed()
			var rb:=axes*fb.transposed()
			for i in (1 if k==15 else 16):
				var j:=first+16*k+i
				p[j]=pos+(ra*(pa[j]-ca[k])).lerp(rb*(pb[j]-cb[k]),t)
				n[j]=(ra*na[j]).lerp(rb*nb[j],t).normalized()
	# Sweep the index around the outside of the guard before flexing.
	# Rotate the entire chain at its base. Never push individual pads.
	if not guard_axis.is_zero_approx():
		var turn:=Basis(guard_axis,-.87*sin(PI*t))
		var pivot:=centers(p,FIRST)[0]
		for i in range(FIRST,FIRST+Hand.DIGIT):
			p[i]=pivot+turn*(p[i]-pivot)
			n[i]=turn*n[i]
	for i in layout.duplicates.size():
		var j:int=layout.vertex_count+i
		p[j]=p[layout.duplicates[i]]
		n[j]=n[layout.duplicates[i]]
	var target:=[]
	target.resize(Mesh.ARRAY_MAX)
	target[Mesh.ARRAY_VERTEX]=p
	target[Mesh.ARRAY_NORMAL]=n
	return target

static func set_phase(hand:MeshInstance3D,phase:float,previous:int)->int:
	var cursor:=clampf(phase,0.,2.)*STEPS
	var key:=mini(floori(cursor),STEPS*2-1)
	if previous!=key and previous>=0:
		if previous:hand.set_blend_shape_value(previous-1,0.)
		hand.set_blend_shape_value(previous,0.)
	if key:hand.set_blend_shape_value(key-1,1.-(cursor-key))
	hand.set_blend_shape_value(key,cursor-key)
	return key

# Verify what the renderer will use, including the midpoint between every
# adjacent key. Measure the narrowest projected chord across the nail pad.
static func inspect(mesh:Mesh,layout:RefCounted)->bool:
	var samples:Array[PackedVector3Array]=[mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]]
	for shape in mesh.surface_get_blend_shape_arrays(0):samples.append(shape[Mesh.ARRAY_VERTEX])
	var length_error:=0.
	var pad_error:=0.
	var turns:=Vector3.ZERO
	var clear:=preload("res://authoring/hand_rig/finger_clearance.gd").new(mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX],layout)
	var collisions:={}
	var crossed:=0
	for key in (samples.size()*2-1):
		var p:=samples[key/2]
		if key%2:
			p=p.duplicate()
			for i in p.size():p[i]=p[i].lerp(samples[key/2+1][i],.5)
		var clashes:=clear.pairs(p)
		if clashes:
			crossed+=1
			for pair in clashes:
				if not collisions.has(pair):collisions[pair]=[key,key,clashes[pair]]
				collisions[pair][1]=key
		for j in layout.duplicates.size():
			if p[layout.vertex_count+j]!=p[layout.duplicates[j]]:return false
		for d in 5:
			var first:=FIRST+d*Hand.DIGIT
			var c:=centers(p,first)
			var length:=0.
			for i in range(1,16):
				length+=c[i-1].distance_to(c[i])
				if i>=2:turns.x=maxf(turns.x,(c[i-1]-c[i-2]).angle_to(c[i]-c[i-1]))
			turns.y=maxf(turns.y,(c[3]-c[0]).angle_to(c[7]-c[3]))
			turns.z=maxf(turns.z,(c[7]-c[3]).angle_to(c[15]-c[7]))
			length_error=maxf(length_error,absf(length*1000.-LENGTHS[d]))
			var axis:=c[10].direction_to(c[12])
			var pad:=INF
			for i in 8:
				var chord:=p[first+176+i]-p[first+184+i]
				pad=minf(pad,chord.slide(axis).length())
			pad_error=maxf(pad_error,absf(pad*1000.-Detail.PADS[d]))
	turns*=180./PI
	print("FINGERS bad=",crossed,"/",samples.size()*2-1," first_last_rings=",collisions)
	print("LIMITS chain_mm=",length_error," pad_mm=",pad_error," turns_deg=",turns)
	return not crossed and length_error<=.30 and pad_error<=.30 and turns.x<=RING_LIMIT+.1 and turns.y<=PIP_LIMIT and turns.z<=DIP_LIMIT
