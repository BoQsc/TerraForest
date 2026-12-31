# SPDX-License-Identifier: 0BSD
extends Node3D
## Second pass. Presentation lighting and texture bindings for the isolated art scene.
const DIR := "res://reviews/city_buildings/atrium/"
# Finish descriptor, repeats per metre and linear reflectance correction.
const FINISHES := {
	"fibre":[1,1.,1.], "enamel":[2,1.,1.54], "blue":[2,1.,1.07],
	"steel":[3,2.,2.34], "fabric":[4,6.66667,1.52], "top":[5,1.0,1.],
	"stone":[6,1.,1.], "leaf":[7,1.,1.6], "tree":[8,1.,1.],
	"rubber":[9,3.8,1.31], "floor":[0,1.,1.23], "trim":[3,2.,2.37],
	"photo":[10,1.,1.], "print":[10,1.,1.], "oak":[11,1.,1.03]
}
var parts := 0
var batches := 0
var maps := {}
var valid := true

func _ready() -> void:
	for node in get_children():
		if not node is MultiMeshInstance3D: continue
		var m:MultiMesh = node.multimesh
		parts += m.instance_count
		batches += 1
		valid = valid and m.get_instance_transform(0).basis.determinant() > 0.0
		var mat:ShaderMaterial = node.material_override
		var key:String = mat.get_meta("map", "")
		if key.is_empty(): continue
		if not maps.has(key):
			var img := Image.new()
			if img.load_png_from_buffer(FileAccess.get_file_as_bytes((DIR if key in ["fibre", "metal", "resin", "paving"] else DIR+"detail/") + key + ".trtex")) != OK:
				valid = false
				continue
			img.resize(512, 512, Image.INTERPOLATE_LANCZOS)
			img.generate_mipmaps()
			maps[key] = ImageTexture.create_from_image(img)
		mat.set_shader_parameter("finish", maps[key])
	for node in get_children():
		if not node is MultiMeshInstance3D: continue
		var shader:ShaderMaterial = node.material_override
		var tag:String = shader.get_meta("finish")
		if tag in ["glass", "front", "frost"]:
			node.layers = 4
			continue
		shader.set_shader_parameter("wear", maps["epoxy"])
		var props:Array = FINISHES.get(tag, [0, 1., 1.])
		shader.set_shader_parameter("kind", props[0])
		shader.set_shader_parameter("frequency", props[1])
		shader.set_shader_parameter("boost", props[2])
	get_viewport().use_taa = true
	var env := Environment.new()
	var atmosphere := ProceduralSkyMaterial.new()
	atmosphere.sky_horizon_color = Color("e6e5df")
	atmosphere.sky_top_color = Color("5487bd")
	atmosphere.sky_curve = .27
	atmosphere.ground_horizon_color = Color("c5c6c1")
	atmosphere.ground_bottom_color = Color("675e54")
	env.sky = Sky.new()
	env.sky.sky_material = atmosphere
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = .079
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.025
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.205
	env.adjustment_saturation = .872
	env.adjustment_brightness = 1.007
	env.background_energy_multiplier = 1.32
	env.tonemap_white = 4.5
	env.ssao_enabled = true
	env.ssao_radius = .486
	env.ssao_intensity = 3.6
	env.ssao_power = 2.45
	env.ssao_light_affect = .78
	env.ssao_detail = 1.6
	env.ssil_enabled = false
	env.ssil_radius = 2.4
	env.ssil_intensity = 2.0
	env.ssr_enabled = false
	env.glow_enabled = true
	env.glow_intensity = .148
	env.glow_bloom = .02
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-21, -21, 0)
	sun.light_color = Color("ffecd3")
	sun.light_energy = 1.466
	sun.light_angular_distance = .63
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 55
	sun.shadow_bias = .026
	sun.shadow_normal_bias = .7
	add_child(sun)
	# Static stills. Re-render the reflected geometry once whenever a pose changes.
	bounce = SubViewport.new()
	bounce.size = Vector2i(832, 468)
	bounce.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(bounce)
	mirror = Camera3D.new()
	mirror.cull_mask = 1
	mirror.environment = env.duplicate()
	mirror.environment.ssao_enabled = false
	mirror.environment.glow_enabled = false
	bounce.add_child(mirror)
	$floor_flat.layers = 2
	$grade_flat.layers = 2
	$floor_flat.material_override.set_shader_parameter("bounce", bounce.get_texture())

	# Independently reflect the courtyard in the front glazing.
	court = SubViewport.new()
	court.size = Vector2i(992, 558)
	court.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(court)
	exterior = Camera3D.new()
	exterior.cull_mask = 3
	exterior.environment = mirror.environment
	court.add_child(exterior)
	$front_flat.material_override.set_shader_parameter("outside", court.get_texture())

var court:SubViewport
var exterior:Camera3D
var mirror:Camera3D
var bounce:SubViewport
var last_pose := Transform3D()

func _process(_delta:float) -> void:
	var camera := get_viewport().get_camera_3d()
	if not camera or last_pose == camera.global_transform: return
	last_pose = camera.global_transform
	mirror.fov = camera.fov
	mirror.near = camera.near
	mirror.far = camera.far
	mirror.position = camera.global_position.reflect(Vector3.UP) * -1
	mirror.look_at(mirror.position + camera.global_basis.z.reflect(Vector3.UP))
	bounce.render_target_update_mode = SubViewport.UPDATE_ONCE
	var street := camera.global_position.z > 0.
	$front_flat.material_override.set_shader_parameter("street", street)
	if street:
		exterior.fov = camera.fov
		exterior.position = camera.position.bounce(Vector3.BACK)
		exterior.look_at(exterior.position - camera.global_basis.z.bounce(Vector3.BACK))
		# Clip everything on the room side of the glass.
		exterior.near = -exterior.position.z + 1.5
		exterior.far = 140
		court.render_target_update_mode = SubViewport.UPDATE_ONCE

func _exit_tree() -> void:
	$floor_flat.material_override.set_shader_parameter("bounce", null)
	$front_flat.material_override.set_shader_parameter("outside", null)
