# SPDX-License-Identifier: 0BSD
# Offline thumb landmarks and thenar sculpt. Shape parameters CC0-1.0.
# Input and output use the fitted wrist space. Never run on a player.
extends RefCounted
const Layout=preload("../hand_rig/fitted_layout.gd")

# Resolve mirror and bind angle from the loaded hand, including the
# Cup pose. Each rotation is relative to that specific fitted shape.
static func hinges(layout:Layout,points:PackedVector3Array)->Array[Vector4]:
	var chain:=layout.centers(points,4)
	var a:=layout.landmark(4,.409)
	var b:=layout.landmark(4,.704)
	var links:=[chain[a]-chain[0],chain[b]-chain[a],chain[-1]-chain[b]]
	var result:Array[Vector4]=[]
	for i in 2:
		var first:Vector3=links[i]
		var second:Vector3=links[i+1]
		var axis:=first.cross(second).normalized()
		if axis.is_zero_approx():return []
		result.append(Vector4(axis.x,axis.y,axis.z,first.angle_to(second)))
	return result

# Restore the lost projection of the thumb pad when the metacarpal
# rotates across the palm. The smooth brush ends before the cuff and
# the fingers. Transport normals by the inverse transpose of the local
# derivative so the whole patch receives coherent highlights.
static func sculpt(layout:Layout,surface:Array,right:bool,loss_mm:float)->Array:
	var out:=surface.duplicate(true)
	if loss_mm<=0.:return out
	var x:float=-1. if right else 1.
	var centre:=Vector3(.026*x,.028,-.021)
	var span:=Vector3(.026,.034,.033)
	var offset:=Vector3(.56*x,.08,-1.)*minf(5.,loss_mm)*.001
	var p:PackedVector3Array=out[Mesh.ARRAY_VERTEX]
	var n:PackedVector3Array=out[Mesh.ARRAY_NORMAL]
	var socket:=layout.centers(p,4)[0]
	for i in layout.palm:
		var d:Vector3=(p[i]-centre)/span
		var t:=1.-d.length_squared()
		if t<=0.:continue
		# Leave the attachment and the first thumb crease in place.
		var radius:=p[i].distance_to(socket)
		if radius<=.018:continue
		var u:=clampf((radius-.018)/.014,0.,1.)
		var weight:=smoothstep(0.,1.,u)
		var taper:=socket.direction_to(p[i])*6.*u*(1.-u)/.014
		var grad:Vector3=(-4.*t*weight)*d/span+t*t*taper
		var det:=1.+offset.dot(grad)
		if det<=0.:return []
		p[i]+=offset*t*t*weight
		n[i]=(n[i]-grad*(offset.dot(n[i])/det)).normalized()
	for i in layout.seams:
		p[i]=p[layout.seams[i]]
		n[i]=n[layout.seams[i]]
	out[Mesh.ARRAY_VERTEX]=p
	out[Mesh.ARRAY_NORMAL]=n
	return out
