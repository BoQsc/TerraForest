# SPDX-License-Identifier: 0BSD
# Offline extraction only. The GLB is the only geometry input. A plain
# MeshLibrary can be loaded by Godot without any fitting scripts.
extends RefCounted
const Reader=preload("../lab_survivor/fitted.gd")
var reader:=Reader.new()
var library:=MeshLibrary.new()
var slots:={}
var free:ShaderMaterial

func add(label:String,mesh:ArrayMesh,loose:=false)->void:
	var i:=slots.size()
	slots[label]=i
	library.create_item(i)
	library.set_item_name(i,label)
	mesh.surface_set_material(0,free if loose else reader.material)
	library.set_item_mesh(i,mesh)

func gesture(label:String,pose:Dictionary)->void:
	# A gesture animates from the open surface. Read the actual stored
	# endpoint and release weights instead of running the finger solver.
	var left:bool=pose.left
	var bind:=reader.hand(not left).surface_get_arrays(0)
	bind[Mesh.ARRAY_COLOR]=reader.bytes(pose.c).to_color_array()
	var mesh:=ArrayMesh.new()
	var shape:Dictionary={"Cradle":"Support","LeftPoint":"Point"}
	mesh.add_blend_shape(shape.get(label,label))
	mesh.blend_shape_mode=Mesh.BLEND_SHAPE_MODE_NORMALIZED
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,bind,[reader.vertices(pose,false)])
	add(label,mesh,true)

# Feed is baked from a closed mesh that was itself packed by Godot.
# Preserve the sampled normal's 16-bit cell across another upload.
func shaft(right:bool)->ArrayMesh:
	var a:=reader.hand(right,"PowerGrip").surface_get_arrays(0)
	var normals:=reader.bytes(reader.data.hands.closed.n).to_vector3_array()
	if not right:normals=Transform3D.FLIP_X*normals
	for i in normals.size():
		var cell:=(normals[i].octahedron_encode()*65535.).round()
		normals[i]=Vector3.octahedron_decode((cell+Vector2(.25,.25)).clamp(Vector2.ZERO,Vector2.ONE*65535.)/65535.)
	a[Mesh.ARRAY_NORMAL]=normals
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	return mesh

func build(source:=Reader.CURRENT)->MeshLibrary:
	if not reader.read_current(FileAccess.get_file_as_bytes(source)):return null
	# Only the small palm texture travels with these surfaces. During
	# loading bind the survivor skin already used by the rest of the body.
	reader.material.set_shader_parameter("cloth_or_skin",null)
	free=reader.material.duplicate()
	free.set_shader_parameter("free_fingers",true)
	var packet:Dictionary=reader.data.hands
	for right in [false,true]:
		var suffix:="R" if right else "L"
		for name in ["Relaxed","PowerGrip","Slide"]:
			add(name+suffix,shaft(right) if name=="PowerGrip" else reader.hand(right,name),name=="Relaxed")
	# Static supply grips have no free-finger drag. Store the lab's fully
	# constrained alpha once on the bind rather than modifying it on load.
	var base:Array=reader.hand(true).surface_get_arrays(0)
	var colors:PackedColorArray=base[Mesh.ARRAY_COLOR]
	for i in colors.size():colors[i].a=1.
	base[Mesh.ARRAY_COLOR]=colors
	base[Mesh.ARRAY_TEX_UV2]=reader.bytes(packet.chart).to_vector2_array()
	for name in packet.poses:
		var pose:Dictionary=packet.poses[name]
		if pose.has("left"):
			gesture(name,pose)
		else:
			var surface:=base.duplicate()
			surface[Mesh.ARRAY_VERTEX]=reader.bytes(pose.v).to_vector3_array()
			surface[Mesh.ARRAY_NORMAL]=reader.bytes(pose.n).to_vector3_array()
			var mesh:=ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,surface)
			add(name,mesh)
	var items:={}
	for id in packet.inventory:items[int(id)]=slots[packet.inventory[id]]
	library.set_meta("slots",slots)
	library.set_meta("items",items)
	library.set_meta("source_sha256",FileAccess.get_sha256(source))
	return library
