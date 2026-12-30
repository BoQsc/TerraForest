# SPDX-License-Identifier: 0BSD
# Original static pose data CC0-1.0. Use the existing studio and cameras.
# No grip bake, hand sculpt, custom material, colour pass or action clips.
extends "res://authoring/ranged_weapons/still.gd"

const Surface=preload("res://authoring/hand_rig/grasp_surface.gd")
const FIRST:=921
const SIZE:=241
const VERTICES:=2126
const MM:=1000.

class OriginalLayout:
	var vertex_count:=2126
	var duplicates:=PackedInt32Array()

var rest:=PackedVector3Array()
var guide:=PackedVector3Array()
var axis:=PackedVector3Array()
var radius:=PackedFloat32Array()
var lengths:=PackedFloat32Array()
var worst_section:=0.
var worst_link:=0.

# Use the earlier pose as a set of directions only. Get all the section
# lengths, widths, centres and surface geometry from the open hands.
func landmarks(source:Mesh,left:bool)->void:
	var raw:PackedVector3Array=source.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	for digit in 5:
		var first:=FIRST+SIZE*digit
		var path:Array=Pose.PATHS[digit+(5 if left else 0)].duplicate()
		var base:=rest.size()
		var total:=0.
		for k in 16:
			var c:=Vector3.ZERO
			var start:=first+16*k
			var n:=1 if k==15 else 16
			for i in n:c+=raw[start+i]*MM/n
			rest.append(c)
			var span:=0. if k==0 else rest[-2].distance_to(c)
			lengths.append(span)
			total+=span
			var width:=0.
			for j in 8 if k<15 else 0:
				width=maxf(width,raw[start+j].distance_to(raw[start+j+8])*500.)
			radius.append(width)
		# Evenly sample the guide by arc length. Place the original bone
		# pivots at their own distances along it.
		var curve:=PackedVector3Array()
		var arc:=PackedFloat32Array()
		for q in 97:
			curve.append(Pose.at(path,q/32.))
			arc.append(arc[-1]+curve[-1].distance_to(curve[-2]) if q else 0.)
		var t:=0.
		var j:=1
		for k in 16:
			t+=lengths[base+k]*arc[-1]/total
			while j<96 and arc[j]<t:j+=1
			guide.append(curve[j-1].lerp(curve[j],inverse_lerp(arc[j-1],arc[j],t)))

func links(backwards:bool)->void:
	for d in 10:
		for i in 15:
			var a:=16*d+(14-i if backwards else i)
			var b:=a+1
			var delta:=axis[b]-axis[a]
			var offset:=delta-delta.normalized()*lengths[b]
			axis[a]+=offset*.5
			axis[b]-=offset*.5

# Solve translations of the joints, never push, shrink or recolour the skin.
func settle()->void:
	var surface:=Surface.new()
	surface.add_model(Transform3D.IDENTITY,prop)
	axis=guide.duplicate()
	for step in 32:
		var pull:=.07*(1.-smoothstep(0.,19.,step))
		for a in 160:
			if pull>0.:axis[a]=axis[a].lerp(guide[a],pull)
			if a%16==15:continue
			var r:=radius[a]
			var q:Vector3=surface.nearest(axis[a],r+1.)
			if q.is_finite():
				var push:=r+.70-axis[a].distance_to(q)
				if push>0.:axis[a]+=q.direction_to(axis[a])*push
			for b in range((a/16+1)*16,160):
				var gap:=r+radius[b]+.62
				if axis[a].distance_squared_to(axis[b])>=gap*gap:continue
				var sep:=axis[b]-axis[a]
				var offset:=(sep.normalized()*gap-sep)*.45
				axis[a]-=offset
				axis[b]+=offset
		for j in 3:
			links(true)
			links(false)
	for j in 70:
		links(true)
		links(false)
	for i in 160:
		if i%16:worst_link=maxf(worst_link,absf(axis[i].distance_to(axis[i-1])-lengths[i]))

# Rotate each source section in a local orthonormal frame. Opposite chords
# and every point on the skin retain their original distances to the joint.
func rotate_digit(points:PackedVector3Array,raw:PackedVector3Array,normals:PackedVector3Array,digit:int,left:bool)->Transform3D:
	var base:=16*(digit+(5 if left else 0))
	var root_pose:=Transform3D.IDENTITY
	var transform:=Basis.IDENTITY
	for k in 16:
		var a:=base+k
		var start:=FIRST+SIZE*digit+16*k
		if k<15:
			var tangent:=(axis[a+1]-axis[maxi(a-1,base)]).normalized()
			var normal:=Vector3.DOWN.cross(tangent)*(-1. if left else 1.)
			if digit==4:
				normal=Vector3(-.70,.69,.1) if left else Vector3(-.75,.65,.05)
			elif left:normal=normal.rotated(tangent,-.17*smoothstep(4.,11.,k))
			var z:=normal.slide(tangent).normalized()
			var source_z:=(raw[start+10]-raw[start+2]).normalized()
			var source_x:=(raw[start+6]-raw[start+14]).slide(source_z).normalized()
			if left:source_x=-source_x
			var from:=Basis(source_x,source_z.cross(source_x),source_z)
			transform=Basis(tangent.cross(z),tangent,z)*from.transposed()
			if k==0:root_pose=Transform3D(transform,axis[a]-transform*rest[a])
		for j in 16 if k<15 else 1:
			var i:=start+j
			var v:=raw[i]*MM-rest[a]
			points[i]=axis[a]+transform*v
			normals[i]=transform*normals[i]
			worst_section=maxf(worst_section,absf(v.length()-points[i].distance_to(axis[a])))
	return root_pose

func pose_palm(p:PackedVector3Array,raw:PackedVector3Array,roots:Array[Transform3D],left:bool)->void:
	var side:=int(left)
	var wrist:=Transform3D(Pose.frame(left),Pose.WRIST[side])
	var sign_x:=-1. if left else 1.
	var bases:=[-30.5,-8.5,13.,32.]
	for i in FIRST:
		var v:=raw[i]*MM
		var x:=v.x*sign_x
		var j:=0
		while j<2 and x>bases[j+1]:j+=1
		var lane:=smoothstep(bases[j],bases[j+1],x)
		var knuckle:=roots[j].interpolate_with(roots[j+1],lane)
		var wrap:=Transform3D.IDENTITY
		if left:
			wrap=Transform3D(Basis(Vector3.UP,-.22)*wrist.basis,Vector3(-54,-50,-17))
		else:
			wrap=Transform3D(Basis(Vector3.UP,.43)*wrist.basis,Vector3(35,-29,40))
		wrap.origin-=wrap.basis*Vector3(0,55,0)
		var pos:=wrist*v
		if v.y>0.:
			pos=pos.lerp(wrap*v,smoothstep(0.,55.,v.y))
			pos=pos.lerp(knuckle*v,smoothstep(66. if left else 64.,101.,v.y))
			var oppose:=smoothstep(12.,42.,-x)*smoothstep(9.,36.,v.y)*(1.-smoothstep(55.,89.,v.y))
			pos=pos.lerp(roots[4]*v,oppose)
		p[i]=pos
	# Web vertices are attached to both adjacent proximal joints.
	for d in 3:
		for k in 3:
			p[912+3*d+k]=p[875+4*d].lerp(p[903-4*d],(k+1)/4.)+Vector3(0,0,-1.7)

func pose_hand(source:Mesh,left:bool)->ArrayMesh:
	var a:=source.surface_get_arrays(0)
	var raw:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
	var p:=raw.duplicate()
	var n:PackedVector3Array=a[Mesh.ARRAY_NORMAL].duplicate()
	var roots:Array[Transform3D]=[]
	for d in 5:roots.append(rotate_digit(p,raw,n,d,left))
	pose_palm(p,raw,roots,left)
	for i in VERTICES:p[i]/=MM
	for i in FIRST:n[i]=Pose.frame(left)*n[i]
	# Recompute the bent palm's normals only, keeping rotated finger normals.
	var faces:PackedInt32Array=a[Mesh.ARRAY_INDEX]
	var smooth:=n.duplicate()
	Source.normals_for_pose(p,smooth,faces,OriginalLayout.new())
	for i in FIRST:n[i]=smooth[i]
	# Tangents belong to the moving surface too. Rotate the tangent frame
	# with the bent normals and retain the handedness of the original UVs.
	if a[Mesh.ARRAY_TANGENT]!=null:
		var old:PackedVector3Array=a[Mesh.ARRAY_NORMAL]
		var tangents:PackedFloat32Array=a[Mesh.ARRAY_TANGENT]
		for i in VERTICES:
			var j:=4*i
			var tangent:=Vector3(tangents[j],tangents[j+1],tangents[j+2])
			tangent=Quaternion(old[i].normalized(),n[i].normalized())*tangent
			for c in 3:tangents[j+c]=tangent[c]
		a[Mesh.ARRAY_TANGENT]=tangents
	a[Mesh.ARRAY_VERTEX]=p
	a[Mesh.ARRAY_NORMAL]=n
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	mesh.surface_set_material(0,source.surface_get_material(0))
	var src:=source.surface_get_arrays(0)
	var dst:=mesh.surface_get_arrays(0)
	for i in Mesh.ARRAY_MAX:
		if i not in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_TANGENT]:
			check(src[i]==dst[i],"Different source channel "+str(i))
	check(mesh.surface_get_material(0)==source.surface_get_material(0),"Material identity")
	print("SOURCE ",source.resource_name," vertices=",p.size()," material=",mesh.surface_get_material(0).get_class())
	return mesh

func run()->void:
	full="--original" in args
	root.add_child(stage)
	stage.add_child(camera)
	studio()
	var doc:=GLTFDocument.new()
	var state:=GLTFState.new()
	state.create_animations=false
	check(doc.append_from_buffer(FileAccess.get_file_as_bytes(DIR+"clyoan/voran.glb"),DIR,state)==OK,"VORAN")
	prop=doc.generate_scene(state,30.,false,false)
	stage.add_child(prop)
	var original:=Reference.new()
	var pair:=[original.open_right_hand(),original.source.get_item_mesh(original.source.find_item_by_name("HandL"))]
	var before:=OS.get_static_memory_usage()
	var tick:=Time.get_ticks_usec()
	for i in 2:landmarks(pair[i],i!=0)
	settle()
	for i in 2:
		hands[i].mesh=pose_hand(pair[i],i!=0)
		stage.add_child(hands[i])
	print("STATIC built_us=",Time.get_ticks_usec()-tick," retained=",OS.get_static_memory_usage()-before," peak=",OS.get_static_memory_peak_usage())
	print("SOURCE section_error_mm=",worst_section," link_error_mm=",worst_link)
	check(worst_section<.001 and worst_link<.01,"Original sections or lengths changed")
	diagnostics(OriginalLayout.new())
	dimensions(pair[0])
	await capture()
	if full:
		await paired(original)
		check(valid,"Inspect static hand surfaces and digit dimensions")
	original.free()
	stage.free()
	if not failed:print("RANGED PASS")
	quit(1 if failed else 0)
