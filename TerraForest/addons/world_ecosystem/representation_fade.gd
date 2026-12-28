# SPDX-License-Identifier: 0BSD
extends RefCounted

# Resolve the final program once, after the provider has settled on its
# actual surfaces. Replacements can supply different source for the same
# flags. Only identical finished programs may share a shader.
static var shaders: Dictionary = {}

static func variant(source: Shader, features: Array[String]) -> Shader:
	var code := source.code
	for feature in features:
		var flag := "const bool " + feature + " = "
		code = code.replace(flag + "false;", flag + "true;")
	if not shaders.has(code):
		var result := Shader.new()
		result.code = code
		shaders[code] = result
	return shaders[code]

# The proxy provider already knows the complete program when its geometry
# succeeds. Binding a temporary shader first would compile both programs.
static func proxy_shader(source: Shader, seamless: bool, horizon := false) -> Shader:
	if not seamless:
		return source
	var features: Array[String] = ["proxy_lod_transition"]
	if horizon:
		features.append("horizon_lod_transition")
	return variant(source, features)

static func apply(mesh: ArrayMesh, species: int, seamless := true, second := false,
		source: Shader = null) -> void:
	var opaque: ShaderMaterial = mesh.surface_get_material(0)
	var features: Array[String] = []
	if mesh.has_meta("near_lod_transition"):
		features.append("near_lod_transition")
	if mesh.has_meta("opaque_lod_fade"):
		features.append("cover_lod_transition")
		if second:
			features.append("cover_lod_far_transition")
	var has_proxy := mesh.has_meta("surface_lod_error")
	if seamless:
		features.append("shadow_distance_transition")
		if has_proxy:
			features.append("proxy_lod_transition")
	# Builders supply the unbound opaque source after the actual surface
	# layout is known. Existing materials can still be updated in place.
	var base := source if source != null else opaque.shader
	if not features.is_empty():
		opaque.shader = variant(base, features)
	elif source != null:
		opaque.shader = source
	if not seamless:
		return
	opaque.set_shader_parameter("shadow_fade_edges", Vector2(16, 24) if species == 2 else Vector2(36, 48))
	if has_proxy:
		var end: float = mesh.get_meta("surface_lod_error")
		var begin := end - .008
		var edges := Vector2(begin, end - .0002)
		# A near-only page is safe when its farthest point is inside the
		# overlap start. Far-only uses the closest point at the end.
		mesh.set_meta("surface_lod_begin", begin)
		opaque.set_shader_parameter("proxy_lod_edges", edges)
		var filtered: ShaderMaterial = mesh.surface_get_material(1)
		if source == null:
			filtered.shader = proxy_shader(filtered.shader, true, species == 2)
		filtered.set_shader_parameter("proxy_lod_edges", edges)
	mesh.set_meta("representation_fade", true)
