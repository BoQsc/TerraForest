# SPDX-License-Identifier: 0BSD
## Validate a prepared mesh against the provider's dependencies. A receipt
## cannot choose which files to check or which resource the loader opens.
extends RefCounted

## The offline builder and first live publication must collect the same
## ordered surfaces in model space. This file is itself a bake input.
static func visible_parts(model: Node3D) -> Array:
	var inverse := model.global_transform.affine_inverse()
	var parts := []
	for node: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if node.mesh != null and node.is_visible_in_tree():
			parts.append({"mesh":node.mesh, "material":node.material_override,
				"transform":inverse * node.global_transform})
	return parts

static func current(receipt: Variant, output: String, recipe: Array, models: Array) -> bool:
	if not receipt is Dictionary or receipt.get("schema") != 1:
		return false
	var sources: Variant = receipt.get("sources")
	var digest: Variant = receipt.get("output_sha256")
	if not sources is Dictionary or not digest is String or digest.length() != 64:
		return false
	var inputs := models + recipe
	if models.is_empty() or sources.size() != inputs.size() or sources.size() > 64:
		return false
	for path: String in inputs:
		var expected: Variant = sources.get(path)
		if not expected is String or expected.length() != 64:
			return false

	if not FileAccess.file_exists(output) or FileAccess.get_sha256(output) != digest:
		return false
	# Source projects require every input. An export replaces some original
	# files with imported resources. Keep checking all remaining sources.
	var source_project := OS.has_feature("editor") and FileAccess.file_exists("res://project.godot") and not FileAccess.file_exists("res://project.binary")
	for path: String in inputs:
		if not source_project:
			if path.ends_with(".import") and not FileAccess.file_exists(path.trim_suffix(".import")):
				continue
			if not FileAccess.file_exists(path):
				continue
		elif not FileAccess.file_exists(path):
			return false
		if FileAccess.get_sha256(path) != sources[path]:
			return false
	return true
