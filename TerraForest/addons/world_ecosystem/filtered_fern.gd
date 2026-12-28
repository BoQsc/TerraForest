# SPDX-License-Identifier: 0BSD
extends RefCounted
const Fade = preload("res://addons/world_ecosystem/representation_fade.gd")

const Surfaces = preload("res://addons/tf_runtime/engine/model_surfaces.gd")
const Impostors = preload("res://addons/tf_runtime/engine/triangle_impostors.gd")
const Grass = preload("res://addons/world_ecosystem/filtered_grass.gd")
const FAR_ERROR := 0.04

# Also used by the independent foliage comparison fixture.
static func covariance_product(columns: Array[Vector3], v: Vector3) -> Vector3:
	return Impostors.Fit.product(columns, v)

## The foliage shader uses five signed normal-area sums per proxy.
## The provider owns the grouping. The shared fitter owns only geometry.
class Foliage:
	var proxies := Impostors.new(true)
	var _areas: Array[Vector3] = []
	var _vertices: PackedVector3Array
	var _normals: PackedVector3Array
	var _colors: PackedColorArray
	var _uvs: PackedVector2Array
	var _indices: PackedInt32Array

	func _init(arrays: Array, indices: PackedInt32Array) -> void:
		_vertices = arrays[Mesh.ARRAY_VERTEX]
		_normals = arrays[Mesh.ARRAY_NORMAL]
		_colors = arrays[Mesh.ARRAY_COLOR]
		_uvs = arrays[Mesh.ARRAY_TEX_UV]
		_indices = indices

	func face_normal(face: int) -> Vector3:
		return _normals[_indices[face * 3]]

	func add(first: int, groups: PackedByteArray, axis := Vector3.ZERO) -> bool:
		var fit := Impostors.Fit.new()
		var tint := Color(0, 0, 0, 0)
		var normal := Vector3.ZERO
		var mean_uv := Vector2.ZERO
		var bins: Array[Vector3] = []
		var reference: Array[Vector3] = []
		bins.resize(5)
		reference.resize(5)
		for face in groups.size():
			var index := (first + face) * 3
			var a := _indices[index]
			var b := _indices[index + 1]
			var c := _indices[index + 2]
			var area := fit.include(_vertices[a], _vertices[b], _vertices[c])
			if area == 0.0:
				continue
			var n := _normals[a]
			var group := groups[face]
			if reference[group] == Vector3.ZERO:
				reference[group] = n
			bins[group] += n * area * (-1.0 if n.dot(reference[group]) < 0 else 1.0)
			normal += n * area * (-1.0 if n.y < 0 else 1.0)
			tint += _colors[a] * area
			mean_uv += (_uvs[a] / 3.0 + _uvs[b] / 3.0 + _uvs[c] / 3.0) * area
		var points := fit.points(axis)
		if points.is_empty():
			return false
		proxies.add(points[0], points[1], points[2], normal.normalized(), tint / fit.area,
				Vector3(_areas.size(), 0, 0), mean_uv / fit.area)
		_areas.append_array(bins)
		return true

	func material(seamless := false) -> ShaderMaterial:
		var result := ShaderMaterial.new()
		var source := Grass.coverage_shader(preload("res://addons/world_ecosystem/filtered_fern.gdshader"))
		result.shader = Fade.proxy_shader(source, seamless)
		_areas.resize(35)
		result.set_shader_parameter("filter_area_vectors", _areas)
		return result

static func apply(mesh: ArrayMesh, authored: Array, lods: Dictionary, source_material: ShaderMaterial,
		far_error := FAR_ERROR, seamless := false, build_shadows := true) -> ShaderMaterial:
	var indices: PackedInt32Array = lods[0.08]
	if indices.size() != 7 * 22 * 3:
		return null
	var foliage := Foliage.new(authored, indices)
	var groups := PackedByteArray()
	for face in 22:
		groups.append(0 if face < 6 else 1 + (face - 6) % 4)
	for frond in 7:
		if not foliage.add(frond * 22, groups, Vector3.UP):
			return null
	var material := foliage.material(seamless)
	for parameter in ["distance_fade_start","distance_fade_end","wind_strength","distant_self_shade","cover_eye","cover_clock"]:
		material.set_shader_parameter(parameter, source_material.get_shader_parameter(parameter))
	var opaque_lods := {0.025: lods[0.025], far_error: PackedInt32Array([0, 0, 0])}
	var levels := {far_error: foliage.proxies.finish_level()}
	var proxy := Surfaces.impostor_layer(foliage.proxies.channels(), levels, material, seamless, Impostors.FLAGS)
	Surfaces.publish(mesh, Surfaces.Layer.new(authored, opaque_lods, source_material), proxy, far_error, lods)
	if build_shadows:
		Surfaces.shadows(mesh, authored, lods, false)
	return material
