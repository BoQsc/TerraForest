# SPDX-License-Identifier: 0BSD
extends RefCounted
const Surfaces = preload("res://addons/tf_runtime/engine/model_surfaces.gd")

# Godot chooses an index buffer for the entire MultiMesh. Keep it through
# the last individual shrub's fade, even when the roots have mixed scales.
static func fit_shrubs(patch:MultiMeshInstance3D,species:int)->void:
	if species not in [6,8]:return
	patch.lod_bias=2.0
	patch.set_instance_shader_parameter("shrub_lod_bias",patch.lod_bias)

# Startup-only construction. Each original index cutoff still retires its costly
# representation. Only the adjacent tier is added, on the same opaque surface.

static func prepare(arrays:Array,lods:Dictionary,second:bool) -> void:
	var keys:=lods.keys();keys.sort()
	var tiers:=PackedVector2Array();tiers.resize(arrays[Mesh.ARRAY_VERTEX].size())
	var low:PackedInt32Array=lods[keys[0]]
	for index in low:tiers[index]=Vector2(1,0)
	var base:PackedInt32Array=arrays[Mesh.ARRAY_INDEX].duplicate();base.append_array(low)
	arrays[Mesh.ARRAY_INDEX]=base
	if second:
		var far:PackedInt32Array=lods[keys[1]]
		for index in far:tiers[index]=Vector2(2,0)
		# A page can still use its base buffer while distant roots are in tier 2.
		base.append_array(far);arrays[Mesh.ARRAY_INDEX]=base
		low=low.duplicate();low.append_array(far);lods[keys[0]]=low
	arrays[Mesh.ARRAY_TEX_UV2]=tiers

static func finish(mesh:ArrayMesh,authored:Array,lods:Dictionary,material:ShaderMaterial,second:bool) -> void:
	var keys:=lods.keys();keys.sort()
	var first:float=keys[0]
	var next:float=keys[1] if second else 10000.0
	material.set_shader_parameter("cover_lod_edges",Vector4(first-.00275,first-.0002,next-.0055,next-.0002))
	Surfaces.shadows(mesh, authored, lods)
	mesh.set_meta("opaque_lod_fade",true)
