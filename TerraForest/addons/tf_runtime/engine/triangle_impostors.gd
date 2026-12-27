# SPDX-License-Identifier: 0BSD
extends RefCounted

## Analytic triangle impostors. A coverage shader expands four coincident
## vertices into a screen quad. Each corner carries the same three original
## points and one provider-defined scalar per point. No instance data here.
const FLAGS := (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) \
		| (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT) \
		| (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT)

var _centers := PackedVector3Array()
var _normals := PackedVector3Array()
var _colors := PackedColorArray()
var _corners := PackedVector2Array()
var _source_uv := PackedVector2Array()
var _a := PackedFloat32Array()
var _b := PackedFloat32Array()
var _c := PackedFloat32Array()
var _first := 0
var _textured: bool

func _init(textured := false) -> void:
	_textured = textured

static func _point(channel: PackedFloat32Array, point: Vector3, w: float) -> void:
	for i in 4:
		channel.append(point.x)
		channel.append(point.y)
		channel.append(point.z)
		channel.append(w)

func add(a: Vector3, b: Vector3, c: Vector3, normal: Vector3, tint: Color,
		payload := Vector3.ZERO, uv := Vector2.ZERO) -> void:
	var center := (a + b + c) / 3.0
	for i in 4:
		_centers.append(center)
		_normals.append(normal)
		_colors.append(tint)
		if _textured:
			_source_uv.append(uv)
	_corners.append(Vector2.ZERO)
	_corners.append(Vector2.RIGHT)
	_corners.append(Vector2.ONE)
	_corners.append(Vector2.DOWN)
	_point(_a, a, payload.x)
	_point(_b, b, payload.y)
	_point(_c, c, payload.z)

## Return only the new quads, in the same model-local coordinate space.
func finish_level() -> PackedInt32Array:
	var indices := PackedInt32Array()
	indices.resize((_centers.size() - _first) / 4 * 6)
	var i := 0
	for vertex in range(_first, _centers.size(), 4):
		indices[i] = vertex
		indices[i + 1] = vertex + 2
		indices[i + 2] = vertex + 1
		indices[i + 3] = vertex
		indices[i + 4] = vertex + 3
		indices[i + 5] = vertex + 2
		i += 6
	_first = _centers.size()
	return indices

func channels() -> Array:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _centers
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_COLOR] = _colors
	arrays[Mesh.ARRAY_TEX_UV] = _corners
	if _textured:
		arrays[Mesh.ARRAY_TEX_UV2] = _source_uv
	arrays[Mesh.ARRAY_CUSTOM0] = _a
	arrays[Mesh.ARRAY_CUSTOM1] = _b
	arrays[Mesh.ARRAY_CUSTOM2] = _c
	return arrays

## Fit a triangle to the area-weighted center and second moments of
## faces. Keep the two passes in source order so the result is stable.
class Fit:
	var area := 0.0
	var _weighted_center := Vector3.ZERO
	var _centroids := PackedVector3Array()
	var _deltas := PackedVector3Array()
	var _weights := PackedFloat64Array()

	func include(a: Vector3, b: Vector3, c: Vector3) -> float:
		var weight := (b - a).cross(c - a).length() * 0.5
		if weight < 1e-9:
			return 0.0
		var centroid := (a + b + c) / 3.0
		_weighted_center += centroid * weight
		_centroids.append(centroid)
		_deltas.append(a - centroid)
		_deltas.append(b - centroid)
		_deltas.append(c - centroid)
		_weights.append(weight)
		area += weight
		return weight

	static func product(columns: Array[Vector3], v: Vector3) -> Vector3:
		return columns[0] * v.x + columns[1] * v.y + columns[2] * v.z

	func points(first := Vector3.ZERO) -> PackedVector3Array:
		if area == 0.0:
			return PackedVector3Array()
		var center := _weighted_center / area
		var cov: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
		for i in _weights.size():
			var offset := _centroids[i] - center
			for axis in 3:
				var moment := offset * offset[axis]
				for corner in 3:
					var d := _deltas[i * 3 + corner]
					moment += d * d[axis] / 12.0
				cov[axis] += moment * (_weights[i] / area)
		# Two principal axes by orthogonal iteration. Some providers
		# specify a preferred direction to keep their orientation stable.
		if first == Vector3.ZERO or product(cov, first) == Vector3.ZERO:
			first = Vector3.RIGHT if cov[0].x >= maxf(cov[1].y, cov[2].z) else (
					Vector3.UP if cov[1].y >= cov[2].z else Vector3.FORWARD)
		for iteration in 20:
			first = product(cov, first).normalized()
		var second := Vector3.RIGHT if absf(first.x) < 0.8 else Vector3.FORWARD
		second = (second - first * second.dot(first)).normalized()
		# A planar model may have no extent along this seed. Start in
		# its plane so the second axis cannot collapse to the zero vector.
		if product(cov, second) == Vector3.ZERO:
			second = first.cross(second)
		for iteration in 20:
			var projected := product(cov, second)
			second = (projected - first * projected.dot(first)).normalized()
		if first == Vector3.ZERO or second == Vector3.ZERO:
			return PackedVector3Array()
		var major := maxf(first.dot(product(cov, first)), 1e-8)
		var minor := maxf(second.dot(product(cov, second)), 1e-8)
		var a := first * sqrt(8.0 * major)
		var b := first * sqrt(2.0 * major)
		var c := second * sqrt(6.0 * minor)
		return PackedVector3Array([center + a, center - b + c, center - b - c])
