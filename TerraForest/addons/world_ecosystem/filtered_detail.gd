# SPDX-License-Identifier: 0BSD
extends RefCounted
const Fade = preload("res://addons/world_ecosystem/representation_fade.gd")
const Surfaces = preload("res://addons/tf_runtime/engine/model_surfaces.gd")
const Fern = preload("res://addons/world_ecosystem/filtered_fern.gd")
# Shared startup-only far details. Authored near geometry, shadows and materials
# stay intact; no new textures, per-instance CPU updates or temporal buffers.
static func split(mesh: ArrayMesh,saved: Dictionary,arrays: Array,indices: PackedInt32Array,flags: int,material: ShaderMaterial,far_error: float,seamless:bool=false) -> ShaderMaterial:
	var opaque_lods: Dictionary=saved.lods.duplicate();opaque_lods[far_error]=PackedInt32Array([0,0,0])
	Surfaces.publish(mesh, Surfaces.Layer.new(saved.arrays, opaque_lods, saved.material),
			Surfaces.impostor_layer(arrays, {far_error:indices}, material, seamless, flags), far_error)
	if saved.get("build_shadows", true):
		var shadow_lods: Dictionary = saved.lods.duplicate()
		shadow_lods[far_error] = saved.lods.values()[0]
		Surfaces.shadows(mesh, saved.arrays, shadow_lods)
	for parameter in ["stone_color","stone_normal","distance_fade_start","distance_fade_end","cover_eye","cover_clock","wind_strength","distant_self_shade"]:
		var value: Variant=saved.material.get_shader_parameter(parameter)
		if value!=null:material.set_shader_parameter(parameter,value)
	return material

static func install_stone(mesh: ArrayMesh,saved: Dictionary,seamless:bool=false) -> ShaderMaterial:
	var areas: Array[Vector3]=[];var low: PackedInt32Array=saved.lods.values()[0]
	# The shader has 48 area slots. Other models keep the authored mesh.
	if low.size() != 48 * 3:
		return null
	for i in range(0,low.size(),3):
		var a: Vector3=saved.arrays[Mesh.ARRAY_VERTEX][low[i]];var b: Vector3=saved.arrays[Mesh.ARRAY_VERTEX][low[i+1]];var c: Vector3=saved.arrays[Mesh.ARRAY_VERTEX][low[i+2]]
		areas.append((b-a).cross(c-a)*0.5)
	var arrays := [];arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=PackedVector3Array([Vector3.ZERO,Vector3.ZERO,Vector3.ZERO,Vector3.ZERO])
	arrays[Mesh.ARRAY_TEX_UV]=PackedVector2Array([Vector2(0,0),Vector2(1,0),Vector2(1,1),Vector2(0,1)])
	var material := ShaderMaterial.new()
	material.shader = Fade.proxy_shader(preload("res://addons/world_ecosystem/filtered_stone.gdshader"), seamless)
	material.set_shader_parameter("stone_area_vectors",areas)
	return split(mesh,saved,arrays,PackedInt32Array([0,2,1,0,3,2]),0,material,0.045,seamless)

static func install_flower(mesh: ArrayMesh, saved: Dictionary, seamless := false) -> ShaderMaterial:
	var original: PackedInt32Array = saved.lods.values()[0]
	var per_head := original.size() / 6
	if per_head not in [27, 33] or original.size() != per_head * 6:
		return null
	var foliage := Fern.Foliage.new(saved.arrays, original)
	for cluster in 4:
		var begin := (cluster / 2) * per_head + (12 if cluster % 2 else 0)
		var count := per_head - 12 if cluster % 2 else 12
		var groups := PackedByteArray()
		for face in count:
			var n := foliage.face_normal(begin + face)
			if absf(n.y) > 0.98:
				groups.append(0)
			elif absf(n.x) >= absf(n.z):
				groups.append(1 if n.x >= 0 else 2)
			else:
				groups.append(3 if n.z >= 0 else 4)
		if not foliage.add(begin, groups):
			return null
	var proxies := foliage.proxies
	return split(mesh, saved, proxies.channels(), proxies.finish_level(),
			Fern.Impostors.FLAGS, foliage.material(seamless), 0.04, seamless)

static func apply(mesh: ArrayMesh,authored: Array,lods: Dictionary,source_material: ShaderMaterial,species: int,seamless:bool=false,build_shadows:=true) -> ShaderMaterial:
	var saved := {"arrays":authored,"lods":lods,"material":source_material,"build_shadows":build_shadows}
	return install_stone(mesh,saved,seamless) if species==0 else install_flower(mesh,saved,seamless)
