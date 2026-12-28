# SPDX-License-Identifier: 0BSD
extends RefCounted
const Fade = preload("res://addons/world_ecosystem/representation_fade.gd")
const Surfaces = preload("res://addons/tf_runtime/engine/model_surfaces.gd")
const Impostors = preload("res://addons/tf_runtime/engine/triangle_impostors.gd")
const FAR_ERROR := 0.045
static var coverage_variants:Dictionary={}
const COVER_VARYING="\nvarying flat float cover_sample_seed;"
const COVER_VERTEX="\n    cover_sample_seed=dot(MODEL_MATRIX[3].xz,vec2(0.71,0.43))+dot(CUSTOM0.xyz+CUSTOM1.xyz+CUSTOM2.xyz,vec3(19.3,17.1,13.7));"
const COVER_FRAGMENT="\n    ALPHA_SCISSOR_THRESHOLD=max(0.00001,fract(52.9829189*fract(dot(floor(FRAGCOORD.xy),vec2(0.06711056,0.00583715))+cover_sample_seed)));"

static func reference_shader(source:Shader)->Shader:
	if not source.code.contains(COVER_VARYING):return source
	var code:=source.code.replace(COVER_VARYING,"").replace(COVER_VERTEX,"").replace(COVER_FRAGMENT,"")
	if not coverage_variants.has(code):
		var reference:=Shader.new();reference.code=code;coverage_variants[code]=reference
	return coverage_variants[code]

static func coverage_shader(source:Shader,force:bool=false)->Shader:
	# Experimental depth-writing analytic coverage. Projected quads have a
	# constant lighting position, so seed the per-pixel coverage explicitly
	# per authored triangle instead of relying on spatial-hash derivatives.
	if not force and not OS.get_cmdline_user_args().has("--opaque-cover-control"):return source
	source=reference_shader(source)
	var code:=source.code
	if not code.contains("ALPHA=") or not code.contains("CUSTOM0") or not code.contains("proxy_triangle_in_view"):return source
	code=code.replace("shader_type spatial;","shader_type spatial;"+COVER_VARYING)
	for opening:String in ["void vertex() {","void vertex(){"]:code=code.replace(opening,opening+COVER_VERTEX)
	for opening:String in ["void fragment() {","void fragment(){"]:code=code.replace(opening,opening+COVER_FRAGMENT)
	if not coverage_variants.has(code):
		var variant:=Shader.new();variant.code=code;coverage_variants[code]=variant
	return coverage_variants[code]

# Startup-only construction. Native pages retain ownership of instance buffers.
# Near/low geometry and its opaque material are preserved. Far triangles become
# analytic coverage quads; no atlas, temporal history or per-instance CPU updates.
static func apply(mesh: ArrayMesh, authored: Array, original_lods: Dictionary, material: ShaderMaterial, far_error := FAR_ERROR, horizon_error := 0.10, near_fade := false, seamless := false) -> ShaderMaterial:
	# Freeze the automatic bounds of the opaque layer before adding quads.
	mesh.custom_aabb = AABB()
	var inactive := PackedInt32Array([0,0,0])
	var shadow_authored:=authored
	var opaque_lods := {0.02:original_lods[0.02],far_error:inactive,horizon_error:inactive}
	if near_fade:
		# Startup only. The native owner still submits one opaque surface. Low
		# geometry replaces the pair only after every plant has finished fading.
		authored=authored.duplicate()
		var tiers:=PackedVector2Array();tiers.resize(authored[Mesh.ARRAY_VERTEX].size())
		for index in original_lods[0.02]:tiers[index]=Vector2(1,0)
		authored[Mesh.ARRAY_TEX_UV2]=tiers
		var combined:PackedInt32Array=authored[Mesh.ARRAY_INDEX].duplicate()
		combined.append_array(original_lods[0.02]);authored[Mesh.ARRAY_INDEX]=combined
	var proxies := Impostors.new()
	var vertices: PackedVector3Array = authored[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = authored[Mesh.ARRAY_NORMAL]
	var colors: PackedColorArray = authored[Mesh.ARRAY_COLOR]
	var lods := {}
	for pair in [[far_error, 0.12], [horizon_error, 0.2]]:
		var original: PackedInt32Array = original_lods[pair[1]]
		var tier := Vector3.ONE if pair[0] == horizon_error else Vector3.ZERO
		for offset in range(0, original.size(), 3):
			var first := original[offset]
			proxies.add(vertices[first], vertices[original[offset + 1]], vertices[original[offset + 2]],
					normals[first], colors[first], tier)
		lods[pair[0]] = proxies.finish_level()
	var filtered := ShaderMaterial.new()
	var source := coverage_shader(preload("res://addons/world_ecosystem/filtered_grass.gdshader"))
	filtered.shader = Fade.proxy_shader(source, seamless, true)
	Surfaces.publish(mesh, Surfaces.Layer.new(authored, opaque_lods, material),
			Surfaces.impostor_layer(proxies.channels(), lods, filtered, seamless, Impostors.FLAGS), far_error)
	if near_fade:
		mesh.set_meta("near_lod_transition", true)
	Surfaces.shadows(mesh, shadow_authored, original_lods)
	return filtered

static func configure_batch(batch: Node, mesh: ArrayMesh, enabled := true) -> bool:
	return Surfaces.configure_batch(batch, mesh, enabled)
