# SPDX-License-Identifier: 0BSD
# Reversible thenar preview. All coordinates are wrist-local metres,
# except for the pad frame in which the artist's distances are mm.
extends RefCounted

const GUIDE := "res://authoring/ranged_weapons/korven_thenar.obj"
const PIVOT := Vector3(6.4608632,5.9445529,-56.0696713)
const ACROSS := Vector3(-.8028744,.51846105,-.29426321)
const LENGTH := Vector3(-.42908474,-.15989934,.88899858)
const DEPTH := Vector3(.41385865,.84001806,.35084282)
const RATE := .065

static func offset(p:Vector3) -> float:
	# The gun side bears pressure. Leave it and the wrist intact.
	var w:=smoothstep(-21.,-7.,p.y)*(1.-smoothstep(14.,33.,p.y))
	w*=1.-smoothstep(19.,28.,p.z)
	w*=smoothstep(-32.,-24.,p.x)*(1.-smoothstep(20.,26.,p.x))
	w*=1.-smoothstep(22.,30.,p.y-.31*p.x)
	return RATE*(3.-p.x)*w

static func apply(hand) -> bool:
	var skin:MeshInstance3D=hand.skin
	var source:=skin.mesh.surface_get_arrays(0)
	var original:PackedVector3Array=source[Mesh.ARRAY_VERTEX]
	var points:=original.duplicate()
	var normals:PackedVector3Array=source[Mesh.ARRAY_NORMAL]
	var index:PackedInt32Array=source[Mesh.ARRAY_INDEX]
	var moved:=0
	var most:=0.
	var frame:=Basis(ACROSS,LENGTH,DEPTH)
	for j in points.size():
		var p:=frame.transposed()*(points[j]*1000.-PIVOT)
		var shift:=offset(p)
		if absf(shift)<.00001:continue
		if j<hand.guard.bind.size():
			var digit:int=hand.layout.digit[j]
			if digit in [0,1,2,3] or (digit<0 and hand.guard.bind[j].y<=0.):return false
		if absf(shift)>1.8:return false
		points[j]+=ACROSS*(shift*.001)
		# Inverse transpose of the local stretch. Use the same normal on
		# both sides of each material split. No atlas interpolation changes.
		var gradient:=Vector3.ZERO
		for k in 3:
			var d:=Vector3.ZERO
			d[k]=.025
			gradient[k]=(offset(p+d)-offset(p-d))/.05
		if 1.+gradient.x<.8:return false
		normals[j]=(normals[j]-frame*gradient*(normals[j].dot(ACROSS)/(1.+gradient.x))).normalized()
		most=maxf(most,absf(shift))
		moved+=1
	for id in hand.layout.seams:
		if points[id]!=points[hand.layout.seams[id]]:return false
	for id in hand.NAIL_POINTS:
		if points[id]!=original[id]:return false
	if moved==0:return false
	var low:=1.
	for k in range(0,index.size(),3):
		var a:=index[k]
		var b:=index[k+1]
		var c:=index[k+2]
		var old:=(original[b]-original[a]).cross(original[c]-original[a])
		var now:=(points[b]-points[a]).cross(points[c]-points[a])
		if now.length_squared()<1.e-22 or old.dot(now)<=0.:return false
		low=minf(low,old.normalized().dot(now.normalized()))
	var result:=ArrayMesh.new()
	source[Mesh.ARRAY_VERTEX]=points
	source[Mesh.ARRAY_NORMAL]=normals
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,source,[],{},Mesh.ARRAY_CUSTOM_R_FLOAT<<Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	var shown:=result.surface_get_arrays(0)
	for channel in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_TEX_UV2,Mesh.ARRAY_INDEX,Mesh.ARRAY_CUSTOM0]:
		if shown[channel]!=source[channel]:return false
	skin.mesh=result
	print("THENAR local width rate=",RATE," moved_chart=",moved," maximum_mm=",most," min_face_dot=",low)
	return true
