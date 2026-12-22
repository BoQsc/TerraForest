# SPDX-License-Identifier: 0BSD
# 05B pose data CC0-1.0. Fit once in the yard. Keep the survivor's skin,
# forearm shader, wrist origin and every shared vertex at the finger webs.
extends RefCounted

var left:Mesh
var right:Mesh

func _init(left_hand:Mesh,right_hand:Mesh)->void:
	left=fit(left_hand,false)
	right=fit(right_hand,true)

# Wrist frames in metres relative to the optical camera. +Y follows the
# fingers and +X runs across the palm. Both hands use the interpolated
# stride already driving the legs, in opposition, with no free running clock.
func wrist(side:float,beat:float)->Transform3D:
	var position:=Vector3(.191,-.123,-.202) if side>0. else Vector3(-.308,-.157,-.16)
	position+=Vector3(.003*beat,.003*beat+.002*beat*beat,-.005*beat)
	var aim:=Vector3(-.60,.106+.026*beat,-.799) if side>0. else Vector3(-.08,-.376+.019*beat,-.879)
	var across:=Vector3(.76,.145,-.63) if side>0. else Vector3(.74,.29,.29)
	var y:=aim.normalized()
	var x:=across.slide(y).normalized()
	return Transform3D(Basis(x,y,x.cross(y)),position)

func elbow(side:float)->Vector3:
	return Vector3(side,-.19 if side>0. else .11,.32)

static func fit(source:Mesh, is_right:bool)->Mesh:
	var arrays:=source.surface_get_arrays(0)
	var points:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	var normals:PackedVector3Array=arrays[Mesh.ARRAY_NORMAL]
	var colors:PackedColorArray=arrays[Mesh.ARRAY_COLOR]
	for i in points.size():
		var p:=points[i]
		if p.y<.054:continue
		# The authoring mesh carries flex weights only on the four digits.
		# The index stays clear of the thumb. Fold the others in behind it.
		if colors[i].a<.995:
			var curl:=smoothstep(-.021,-.016,p.x if is_right else -p.x)
			var base:=Vector3(0,.092,0)
			var middle:=Vector3(0,.128,-.007)
			var tip:=Vector3(0,.15,-.021)
			var q1:=Quaternion(Vector3.LEFT,((.22+.055*curl) if is_right else .40)*smoothstep(.093,.12,p.y))
			var q2:=Quaternion(Vector3.LEFT,((.03+.36*curl) if is_right else .23)*smoothstep(.114,.141,p.y))
			var q3:=Quaternion(Vector3.LEFT,.065*smoothstep(.143,.158,p.y))
			p=tip+q3*(p-tip)
			p=middle+q2*(p-middle)
			points[i]=base+q1*(p-base)
			normals[i]=q1*(q2*(q3*normals[i]))
		elif is_right and p.x<-.039:
			# Turn the thumb at its saddle. Taper around the distal
			# phalanx and preserve the pad under the nail.
			var hinge:=Vector3(-.043,.056,-.014)
			var angle:=smoothstep(.054,.085,p.y)*smoothstep(.039,.046,-p.x)
			var turn:=Quaternion.from_euler(Vector3(-.235,.47,.16)*angle)
			var distal:=smoothstep(.067,.093,p.y)
			var axis:=Vector3(-.056,p.y,-.026-.29*(p.y-.083))
			var nail:=distal*smoothstep(.57,.89,normals[i].dot(Vector3(-.83,.08,.55)))
			colors[i]=colors[i].lerp(Color(1.,.99,.98),nail)
			p=p.lerp(axis,.14*distal)
			points[i]=hinge+turn*(p-hinge)+Vector3.UP*(.008*angle)
			normals[i]=turn*normals[i]
	arrays[Mesh.ARRAY_VERTEX]=points
	arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_COLOR]=colors
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	mesh.surface_set_material(0,source.surface_get_material(0))
	return mesh
