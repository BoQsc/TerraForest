# SPDX-License-Identifier: 0BSD
extends Node3D
## Presentation lighting and texture bindings for the isolated art scene.
const DIR := "res://reviews/city_buildings/atrium/"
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
			if img.load_png_from_buffer(FileAccess.get_file_as_bytes(DIR + key + ".trtex")) != OK:
				valid = false
				continue
			img.resize(512, 512, Image.INTERPOLATE_LANCZOS)
			img.generate_mipmaps()
			maps[key] = ImageTexture.create_from_image(img)
		mat.set_shader_parameter("finish", maps[key])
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
	env.ambient_light_energy = .162
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.16
	env.background_energy_multiplier = 1.24
	env.tonemap_white = 4.5
	env.ssao_enabled = true
	env.ssao_radius = .91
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
	sun.rotation_degrees = Vector3(-20, -32, 0)
	sun.light_color = Color("ffecd3")
	sun.light_energy = 1.46
	sun.light_angular_distance = 1.5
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

func _exit_tree() -> void:
	$floor_flat.material_override.set_shader_parameter("bounce", null)
