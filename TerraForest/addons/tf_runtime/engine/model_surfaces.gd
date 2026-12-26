# SPDX-License-Identifier: 0BSD
extends RefCounted

## Startup contract for a model with a near mesh and a far impostor.
## The page renderer keeps one instance buffer. It can select either side
## or the full pair where a page intersects the blend or a shadow boundary.
class Layer:
	var arrays: Array
	var lods: Dictionary
	var material: Material
	var flags: int

	func _init(geometry: Array, levels: Dictionary, appearance: Material, format_flags := 0) -> void:
		arrays = geometry
		lods = levels
		material = appearance
		flags = format_flags

	func append_to(mesh: ArrayMesh, levels: Dictionary) -> void:
		var index := mesh.get_surface_count()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], levels, flags)
		mesh.surface_set_material(index, material)

## Install only final surfaces. A separate near index schedule can retain
## authored shadow cutoffs even after the color layer switches to a proxy.
static func publish(mesh: ArrayMesh, opaque: Layer, impostor: Layer, cutoff: float, near_lods: Dictionary = {}) -> void:
	if mesh.get_surface_count():
		mesh.clear_surfaces()
		if mesh.has_meta("surface_lod_begin"):
			mesh.remove_meta("surface_lod_begin")
	opaque.append_to(mesh, opaque.lods)
	if mesh.custom_aabb == AABB():
		mesh.custom_aabb = mesh.get_aabb()
	impostor.append_to(mesh, impostor.lods)

	var near_only := ArrayMesh.new()
	opaque.append_to(near_only, opaque.lods if near_lods.is_empty() else near_lods)
	near_only.custom_aabb = mesh.custom_aabb
	var far_only := ArrayMesh.new()
	impostor.append_to(far_only, impostor.lods)
	far_only.custom_aabb = mesh.custom_aabb
	mesh.set_meta("surface_lod_near", near_only)
	mesh.set_meta("surface_lod_far", far_only)
	mesh.set_meta("surface_lod_error", cutoff)

## Casters use the authored geometry, before any fade duplicates indices.
## Godot expects the same number of surfaces in the color and shadow mesh.
## A degenerate second surface keeps the impostor from casting twice.
static func shadows(mesh: ArrayMesh, authored: Array, levels: Dictionary, cast_near := true) -> void:
	var shadow := ArrayMesh.new()
	shadow.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, authored, [], levels)
	shadow.custom_aabb = mesh.custom_aabb
	if mesh.get_surface_count() == 2:
		if cast_near:
			var near_shadow := ArrayMesh.new()
			near_shadow.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, authored, [], levels)
			near_shadow.custom_aabb = mesh.custom_aabb
			mesh.get_meta("surface_lod_near").shadow_mesh = near_shadow
		var empty := []
		empty.resize(Mesh.ARRAY_MAX)
		empty[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3.ZERO, Vector3.ZERO, Vector3.ZERO])
		shadow.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, empty)
	mesh.shadow_mesh = shadow

static func configure_batch(batch: Node, mesh: ArrayMesh, enabled := true) -> bool:
	if not enabled or not mesh.has_meta("surface_lod_error"):
		return batch.configure_surface_lod(null, null, 0.0)
	var near_only: Variant = mesh.get_meta("surface_lod_near", false)
	var far_only: Variant = mesh.get_meta("surface_lod_far", false)
	var cutoff: Variant = mesh.get_meta("surface_lod_error")
	if not near_only is ArrayMesh or not far_only is ArrayMesh:
		return false
	if not cutoff is float or not is_finite(cutoff) or cutoff <= 0.0:
		return false
	# NativeStaticBatch validates the surface counts, identical bounds and
	# start of the overlap against its configured asset before switching.
	return batch.configure_surface_lod(near_only, far_only, cutoff)
