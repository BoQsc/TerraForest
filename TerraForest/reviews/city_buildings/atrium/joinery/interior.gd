# SPDX-License-Identifier: 0BSD
extends Node3D
## Read offline-baked indexed meshes and upload each complete transform buffer.
const DIR := "res://reviews/city_buildings/atrium/joinery/"
const FINISH := preload("res://reviews/city_buildings/atrium/joinery/finish.gdshader")
const MAPS := ["veneer","powder","bookcloth","shelftimber","cutpaper","nickel","indexes","signs","archive"]
var valid := false
var stats := {"models":0,"surfaces":0,"instances":0,"triangles":0,"textures":0}
var materials := {}

func _ready() -> void:
	var maps := {}
	for key in MAPS:
		var img := Image.new()
		if img.load_png_from_buffer(FileAccess.get_file_as_bytes(DIR + key + ".trtex")) != OK: return
		# Preserve the aspect of non-repeating prints. Keep lettering sharp in close-ups.
		var size := 1024 if key in ["indexes","signs","veneer"] else 512
		var scale_factor := float(size) / maxi(img.get_width(), img.get_height())
		img.resize(roundi(img.get_width()*scale_factor), roundi(img.get_height()*scale_factor), Image.INTERPOLATE_LANCZOS)
		img.generate_mipmaps()
		maps[key] = ImageTexture.create_from_image(img)
	stats.textures = maps.size()
	var keys := MAPS.duplicate()
	keys.append_array(["trim","seal","led"])
	for i in keys.size():
		var mat := ShaderMaterial.new()
		mat.shader = FINISH
		mat.set_shader_parameter("map", maps.get(keys[i], maps.powder))
		mat.set_shader_parameter("detail_map", maps.nickel)
		mat.set_shader_parameter("kind", i)
		materials[keys[i]] = mat
	var pane := StandardMaterial3D.new()
	pane.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pane.albedo_color = Color(.29,.417,.44,.28)
	pane.roughness = .128
	pane.metallic = .21
	pane.cull_mode = BaseMaterial3D.CULL_DISABLED
	materials.glass = pane
	var data := FileAccess.get_file_as_bytes(DIR+"assets.tfmesh")
	if data.size() < 12 or data.decode_u32(0) > 16000000: return
	var bytes := data.slice(4).decompress(data.decode_u32(0),FileAccess.COMPRESSION_DEFLATE)
	if bytes.size() < 8 or bytes.slice(0,4).get_string_from_ascii() != "OBJ3": return
	var src := StreamPeerBuffer.new()
	src.data_array = bytes
	src.seek(4)
	var count := src.get_u32()
	if count < 1 or count > 96: return
	for batch in count:
		if not read_batch(src): return
	valid = src.get_available_bytes()==0 and stats.models==count and stats.textures==9

func read_batch(src:StreamPeerBuffer) -> bool:
	var key := src.get_string()
	var copies := src.get_u32()
	var surfaces := src.get_u32()
	if copies == 0 or copies > 4096 or surfaces == 0 or surfaces > 24: return false
	var transforms:PackedByteArray = src.get_data(copies*64)[1]
	var model := ArrayMesh.new()
	for i in surfaces:
		var material := src.get_string()
		var v := src.get_u32()
		var n := src.get_u32()
		if v < 3 or n%3 or v*48+n*4 > src.get_available_bytes() or not materials.has(material): return false
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		# PackedVector3Array, PackedColorArray and PackedVector2Array use
		# Godot's Variant array header followed by contiguous float32 elements.
		for spec in [[Mesh.ARRAY_VERTEX,TYPE_PACKED_VECTOR3_ARRAY,12],
				[Mesh.ARRAY_NORMAL,TYPE_PACKED_VECTOR3_ARRAY,12],
				[Mesh.ARRAY_TEX_UV,TYPE_PACKED_VECTOR2_ARRAY,8],
				[Mesh.ARRAY_COLOR,TYPE_PACKED_COLOR_ARRAY,16]]:
			var encoded := PackedByteArray()
			encoded.resize(8)
			encoded.encode_u32(0,spec[1])
			encoded.encode_u32(4,v)
			encoded.append_array(src.get_data(v*spec[2])[1])
			arrays[spec[0]] = bytes_to_var(encoded)
			if typeof(arrays[spec[0]]) != spec[1]: return false
		var indices:PackedByteArray = src.get_data(n*4)[1]
		arrays[Mesh.ARRAY_INDEX] = indices.to_int32_array()
		model.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		if model.get_surface_count() != i+1: return false
		model.surface_set_material(i, materials[material])
		stats.triangles += copies * int(n/3.0)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = model
	mm.instance_count = copies
	mm.buffer = transforms.to_float32_array()
	var node := MultiMeshInstance3D.new()
	node.name = key
	node.multimesh = mm
	if key == "Glazing":
		node.layers = 4
	# Stationery sits in enclosed recesses with baked contact weights.
	if key in ["Glazing", "LeverArch", "OfficeFiles", "ArchiveCarton"]:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	stats.models += 1
	stats.surfaces += surfaces
	stats.instances += copies
	return true
