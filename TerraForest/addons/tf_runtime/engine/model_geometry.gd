# SPDX-License-Identifier: 0BSD
extends RefCounted

## Model-local triangle stream. Finish a level after each group of faces.
## Only the returned index lists differ between levels. All tiers, shadow
## casters and derived impostors can read the same packed vertex channels.
var vertices := PackedVector3Array()
var normals := PackedVector3Array()
var colors := PackedColorArray()
var uvs := PackedVector2Array()
var tangents := PackedFloat32Array()
var _first := 0

## Inputs follow the author's face normal. Reverse the winding for Godot.
## A face without corner normals is flat. Color is linear.
func triangle(a: Vector3, b: Vector3, c: Vector3, tint: Color,
		ta: Vector2, tb: Vector2, tc: Vector2,
		na := Vector3.ZERO, nb := Vector3.ZERO, nc := Vector3.ZERO) -> void:
	var ab := b - a
	var ac := c - a
	var du := tb - ta
	var dv := tc - ta
	var det := du.x * dv.y - du.y * dv.x
	var tangent := Vector3.RIGHT
	var bitangent := Vector3.FORWARD
	if absf(det) > 0.000001:
		tangent = (ab * dv.y - ac * du.y) / det
		bitangent = (ac * du.x - ab * dv.x) / det
	var flat := na == Vector3.ZERO and nb == Vector3.ZERO and nc == Vector3.ZERO
	if flat:
		na = ab.cross(ac).normalized()
		nb = na
		nc = na
	vertices.append(a)
	vertices.append(c)
	vertices.append(b)
	uvs.append(ta)
	uvs.append(tc)
	uvs.append(tb)
	var t := Vector3.ZERO
	var sign_w := 1.0
	for i in 3:
		var n := na if i == 0 else (nc if i == 1 else nb)
		if i == 0 or not flat:
			t = (tangent - n * n.dot(tangent)).normalized()
			sign_w = -1.0 if n.cross(t).dot(bitangent) < 0 else 1.0
		normals.append(n)
		colors.append(tint)
		tangents.append(t.x)
		tangents.append(t.y)
		tangents.append(t.z)
		tangents.append(sign_w)

func finish_level() -> PackedInt32Array:
	var indices := PackedInt32Array()
	indices.resize(vertices.size() - _first)
	for i in indices.size():
		indices[i] = _first + i
	_first = vertices.size()
	return indices

func channels(base: PackedInt32Array) -> Array:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TANGENT] = tangents
	arrays[Mesh.ARRAY_INDEX] = base
	return arrays
