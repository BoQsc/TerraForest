# SPDX-License-Identifier: 0BSD
extends SceneTree
## Matched wall and paving studies. All visible surfaces are NativeBlockWorld cells.

const PACK := "res://reviews/block_materials/town_and_yard/pack.gd"
const VIEWS := ["overview", "wall", "ground", "angle"]
const MAX_JPEG := 384 * 1024
var output := ""
var checks := 0
var failures: Array[String] = []
var camera := Camera3D.new()
var sun := DirectionalLight3D.new()
var verify := false
var blocks: Node3D
var report := {"runs": {}, "images": {}}

func _initialize() -> void:
	root.set_flag(Window.FLAG_NO_FOCUS, true)
	run.call_deferred()

func check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		failures.append(label)
		print("FAIL ", label)
	return ok

func digest(bytes: PackedByteArray) -> String:
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(bytes)
	return hash.finish().hex_encode()

func stage() -> void:
	root.msaa_3d = Viewport.MSAA_4X
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("212527")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("e4edff")
	env.ambient_light_energy = 0.62
	env.ssao_enabled = true
	env.ssao_radius = 0.52
	env.ssao_intensity = 2.0
	world.environment = env
	root.add_child(world)
	sun.light_energy = 1.65
	sun.light_color = Color("ffefda")
	sun.rotation_degrees = Vector3(-42, -34, 0)
	sun.shadow_enabled = true
	root.add_child(sun)
	root.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.current = true
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)

func make_wall() -> Mesh:
	blocks = ClassDB.instantiate("NativeBlockWorld")
	root.add_child(blocks)
	var cells := PackedInt32Array()
	for slot in 4:
		var word: int = blocks.encode_block(1, 0, slot)
		for x in range(-4 + 2 * slot, -2 + 2 * slot):
			for y in range(-1, 2):
				cells.append_array(PackedInt32Array([x, y, -1, word]))
			for z in range(2):
				cells.append_array(PackedInt32Array([x, -1, z, word]))
	report.cells = cells.size() / 4
	check(blocks.set_cells(cells), "build native wall and return")
	blocks.flush_bakes()
	for child in blocks.get_children():
		if child is MeshInstance3D:
			return child.mesh
	return null

func pose(view: String) -> void:
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	sun.rotation_degrees = Vector3(-42, -34, 0)
	var center := Vector3(0, 0.5, 0.5)
	var eye := Vector3(0, 5, 11)
	camera.size = 4.86
	if view == "wall":
		center = Vector3(-2, 0.96, 0)
		eye = Vector3(0, 1, 11)
		camera.size = 2.19
	elif view == "ground":
		center = Vector3(2, 0.16, 0.75)
		eye = Vector3(0, 10, 7)
		camera.size = 2.2
	elif view == "angle":
		center = Vector3(-0.54, 0.46, 0.54)
		eye = Vector3(-4.2, 3.2, 8.6)
		camera.projection = Camera3D.PROJECTION_PERSPECTIVE
		camera.fov = 30
		sun.rotation_degrees = Vector3(-66, -22, 0)
	camera.position = center + eye
	camera.look_at(center)

func memory() -> Dictionary:
	return {
		"static_bytes": OS.get_static_memory_usage(), "peak_bytes": OS.get_static_memory_peak_usage(),
		"objects": Performance.get_monitor(Performance.OBJECT_COUNT),
		"resources": Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT),
		"textures": Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED),
		"buffers": Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED),
	}

func measure() -> Dictionary:
	for frame in 36:
		await RenderingServer.frame_post_draw
	var row := {"cpu_ms": [], "gpu_ms": [], "interval_us": [], "before": memory()}
	var rid := root.get_viewport_rid()
	var last := Time.get_ticks_usec()
	for frame in 32:
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		row.interval_us.append(now - last)
		last = now
		row.cpu_ms.append(snappedf(RenderingServer.viewport_get_measured_render_time_cpu(rid), 0.001))
		row.gpu_ms.append(snappedf(RenderingServer.viewport_get_measured_render_time_gpu(rid), 0.001))
	row.draws = Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	row.primitives = Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
	row.after = memory()
	return row

func capture(label: String, image: Image) -> void:
	var bytes := PackedByteArray()
	for q in [0.96, 0.93, 0.90, 0.86, 0.82, 0.77, 0.71, 0.64, 0.55, 0.45, 0.35]:
		bytes = image.save_jpg_to_buffer(q)
		if not bytes.is_empty() and bytes.size() <= MAX_JPEG:
			var file := FileAccess.open(output.path_join(label + ".jpg"), FileAccess.WRITE)
			if not check(file != null, "create " + label):
				return
			file.store_buffer(bytes)
			file.close()
			report.images[label] = {"sha256": digest(bytes), "size": bytes.size(), "quality": q}
			return
	check(false, "JPEG limit " + label)

func verify_layers(mat: ShaderMaterial, expected: Array[Image], label: String) -> Array:
	var results := []
	var array: Texture2DArray = mat.get_shader_parameter("tiles")
	if not check(array != null and array.get_layers() == 4, "four layers " + label):
		return results
	for layer in 4:
		var image := array.get_layer_data(layer)
		check(image.get_size() == Vector2i(1024, 1024) and image.has_mipmaps(), "size and mips")
		if expected.size() == 4:
			expected[layer].generate_mipmaps()
			check(image.get_data() == expected[layer].get_data(), "%s slot %d full GPU readback" % [label, layer])
		results.append(digest(image.get_data()))
	return results

func collision_geometry() -> Dictionary:
	var stats: Dictionary = blocks.collision_stats()
	# Cumulative per-tick telemetry advances even when no cells change.
	for key in ["ticks", "selection_scans", "last_tick_ms", "max_tick_ms"]:
		stats.erase(key)
	return stats

func compare(mesh: Mesh) -> void:
	var pack: RefCounted = load(PACK).new()
	var mat: ShaderMaterial = mesh.surface_get_material(0)
	var snapshot: PackedByteArray = blocks.capture_snapshot()
	var published: int = blocks.stats().published_bakes
	report.collision = collision_geometry()
	report.bakes = published
	report.snapshot_sha256 = digest(snapshot)
	report.resolution = str(root.size)
	check(not root.use_occlusion_culling, "occlusion remains off")
	check(blocks.set_texture_set("terraforest"), "control loaded")
	var original := verify_layers(mat, [], "stock")
	var known := original.duplicate()
	for label: String in ["noise", "stock", "yard", "town"]:
		var bank := label in ["town", "yard"]
		var run := {"before": memory(), "views": {}}
		var before_switch: Dictionary = blocks.collision_stats()
		var start := Time.get_ticks_usec()
		if bank:
			if not check(pack.activate(blocks, label), "activate " + label):
				return
		run.activate_us = Time.get_ticks_usec() - start
		check(before_switch == blocks.collision_stats(), "no collision changes during switch " + label)
		run.after = memory()
		check(blocks.get_texture_set() == (pack.identity(label) if bank else "terraforest"), "identity " + label)
		var expected: Array[Image] = []
		if bank:
			expected = pack.load_layers(label)
			check(expected.size() == 4, "complete " + label)
		run.hashes = verify_layers(mat, expected, label)
		expected.clear()
		if bank:
			for value in run.hashes:
				check(not known.has(value), "independent layer")
				known.append(value)
		else:
			check(original == run.hashes, "unchanged baseline")
		report.runs[label] = run
		for view: String in VIEWS:
			if view == "angle" and not verify:
				continue
			pose(view)
			var sample := await measure()
			run.views[view] = sample
			var picture := root.get_texture().get_image()
			sample.sha256 = digest(picture.get_data())
			if label != "noise":
				if not verify or view == "angle":
					capture(label + "_" + view, picture)
				var baseline: Dictionary = report.runs.noise.views[view]
				check(baseline.draws == sample.draws and baseline.primitives == sample.primitives, "matched work " + view)
				check((baseline.sha256 != sample.sha256) == bank, "matched control or new pixels " + view)
		check(mesh.surface_get_material(0) == mat and snapshot == blocks.capture_snapshot(), "same mesh material and cells")
		run.collision = blocks.collision_stats()
		check(published == blocks.stats().published_bakes, "same bakes " + label)
		check(report.collision == collision_geometry(), "same collision geometry " + label)
	var active = mat.get_shader_parameter("tiles")
	check(not pack.activate(blocks, "../stock") and mat.get_shader_parameter("tiles") == active, "reject unknown bank atomically")
	check(blocks.set_texture_set("terraforest") and original == verify_layers(mat, [], "restore"), "restore all baseline bytes")
	check(snapshot == blocks.capture_snapshot() and report.images.size() == (3 if verify else 9), "cells and capture count")

func run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--check-evidence-dir="):
			output = arg.get_slice("=", 1)
	verify = args.has("--pack-verify")
	if output.is_empty() or not args.has("--isolated-render") or not args.has("--temporary") or verify == args.has("--pack-review"):
		quit(2)
		return
	for path: String in ["res://tests/town_and_yard.gd", PACK]:
		if not FileAccess.file_exists(path + ".uid"):
			FileAccess.open(path + ".uid", FileAccess.WRITE).store_line(ResourceUID.id_to_text(ResourceUID.create_id()))
	FileAccess.open(output.path_join(".retain"), FileAccess.WRITE).store_line("Town & Yard visual review pending")
	if not ClassDB.class_exists("NativeBlockWorld"):
		GDExtensionManager.load_extension("res://addons/structures/structures.gdextension")
	if check(ClassDB.class_exists("NativeBlockWorld"), "native extension"):
		stage()
		var mesh := make_wall()
		if check(mesh != null, "native fixture"):
			await compare(mesh)
		blocks.free()
	report.checks = checks
	report.failures = failures
	FileAccess.open(output.path_join("review.json"), FileAccess.WRITE).store_string(JSON.stringify(report, "  "))
	print("TOWN_YARD checks=", checks, " failures=", failures.size())
	quit(0 if failures.is_empty() else 1)
