# SPDX-License-Identifier: 0BSD
# Direct file loading: launch a fresh extracted project without an editor import.
# Uses only built-in Godot Image/Shader APIs. Mipmaps are still generated in full.
extends RefCounted

const TEXTURE_PATHS: Dictionary = {
	"grass": "res://addons/volumetric_terrain/terrain_textures/grass_albedo.trtex",
	"gravel": "res://addons/volumetric_terrain/terrain_textures/gravel_albedo.trtex",
	"sand": "res://addons/volumetric_terrain/terrain_textures/sand_albedo.trtex",
	"snow": "res://addons/volumetric_terrain/terrain_textures/snow_albedo.trtex",
}

# A single authored finish is inserted verbatim. Give additional finishes
# independent uniforms and evaluate in stable marker order. Each function
# rejects fragments outside its plot before sampling the texture arrays.
static func place_finishes(includes:PackedStringArray) -> String:
	var definitions:="#define PLACE_GROUND\n"
	var body:="vec4 place_ground(vec3 p,float up,float planar,vec2 dx,vec2 dy,float reserved) {\n vec4 layer;\n"
	for i in includes.size():
		var code:=FileAccess.get_file_as_string(includes[i])
		if code.is_empty() or code.count("#define PLACE_GROUND")!=1 or code.count("vec4 place_ground(")!=1:return ""
		if includes.size()==1:return code
		var function:="place_layer_"+str(i)
		var unique:=code.replace("#define PLACE_GROUND","").replace("place_ground(",function+"(")
		if i>0:unique=unique.replace("plot_","plot_"+str(i)+"_")
		definitions+=unique+"\n"
		body+=" layer="+function+"(p,up,planar,dx,dy,reserved);\n if(layer.a>0.0) return layer;\n"
	return definitions+body+" return vec4(0.0);\n}\n"

static func load_terrain_shader(ground_includes: PackedStringArray = PackedStringArray()) -> Shader:
	var path: String = "res://addons/volumetric_terrain/terrain.gdshader"
	if not FileAccess.file_exists(path):
		push_error("Missing terrain shader: " + path)
		return null
	var code: String = FileAccess.get_file_as_string(path)
	if code.is_empty():
		push_error("Terrain shader is empty or unreadable: " + path)
		return null
	# Compile the optional place layer with the original terrain material,
	# before any live terrain pages or material overrides are published.
	if not ground_includes.is_empty():
		var surface := place_finishes(ground_includes)
		if surface.is_empty() or code.count("// PLACE_GROUND_FUNCTION") != 1:
			push_error("Missing or incompatible terrain finish")
			return null
		if surface.contains("place_driveway("):
			var driveway:=FileAccess.get_file_as_string("res://addons/addon_places/runtime/driveway.gdshaderinc")
			if not driveway.contains("vec2 place_driveway("):
				push_error("Missing Place driveway")
				return null
			surface=driveway+"\n"+surface
		if surface.contains("place_verge("):
			var verge:=FileAccess.get_file_as_string("res://addons/addon_places/runtime/roadside.gdshaderinc")
			if not verge.contains("float place_verge("):
				push_error("Missing Place road shoulder")
				return null
			surface=verge+"\n"+surface
		# Use the same slot order as the finish layers and evaluate the
		# undug reference once per vertex, independent of the surface art.
		var grade:="float place_depth(vec3 p,float depth){\n"
		for i in ground_includes.size():
			var prefix:="plot_" if i==0 else "plot_"+str(i)+"_"
			surface+=("\nuniform vec4 plot_pad;\nuniform vec4 plot_walk;\n").replace("plot_",prefix)
			grade+=" depth=grade_depth(depth,p-plot_origin,plot_forward,plot_pad,plot_walk);\n".replace("plot_",prefix)
		code = code.replace("// PLACE_GROUND_FUNCTION",surface)
		code = code.replace("// PLACE_GRADE_FUNCTION",grade+" return depth;\n}")
	var shader := Shader.new()
	shader.code = code
	return shader

static func load_terrain_image(path: String) -> Image:
	var image := Image.new()
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(path)
	if bytes.size() < 8:
		push_error("Missing/empty raw terrain texture: " + path)
		return null
	# .trtex stores the original PNG/JPEG bytes and is explicitly included in
	# export_presets.cfg. This works both in a fresh ZIP and an exported PCK;
	# Image.load(res://addons/volumetric_terrain/*.png) emits the export/import warning seen in v0.4.3.
	var error: Error = ERR_FILE_UNRECOGNIZED
	if bytes[0] == 137 and bytes[1] == 80 and bytes[2] == 78 and bytes[3] == 71:
		error = image.load_png_from_buffer(bytes)
	elif bytes[0] == 255 and bytes[1] == 216:
		error = image.load_jpg_from_buffer(bytes)
	if error != OK or image.is_empty():
		push_error("Cannot decode terrain texture %s (error %d). Extract the complete ZIP." % [path, error])
		return null
	image.convert(Image.FORMAT_RGBA8)
	if not image.has_mipmaps():
		error = image.generate_mipmaps()
		if error != OK:
			push_error("Cannot generate mipmaps for %s (error %d)." % [path, error])
			return null
	return image

static func make_terrain_material(ground_includes: PackedStringArray = PackedStringArray()) -> ShaderMaterial:
	var shader: Shader = load_terrain_shader(ground_includes)
	if shader == null:
		return null
	var material := ShaderMaterial.new()
	material.shader = shader
	for key: String in TEXTURE_PATHS:
		var path: String = TEXTURE_PATHS[key]
		var image: Image = load_terrain_image(path)
		if image == null:
			return null
		var texture: ImageTexture = ImageTexture.create_from_image(image)
		if texture == null:
			push_error("Cannot create terrain texture: " + path)
			return null
		material.set_shader_parameter(key, texture)
	return material
