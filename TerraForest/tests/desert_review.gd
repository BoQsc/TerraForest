# SPDX-License-Identifier: 0BSD
extends SceneTree
## Synthetic rendered qualification fixture only; no gameplay or scatter changes.
const Context = preload("res://addons/tf_runtime/engine/world_context.gd")
const PACKAGE := "terraforest.desert_content"
const DIRECTORY := "res://authoring/desert_content/package/"
var output := ""
var preview_only := false
var texture_cost := false
var world: Node3D
var camera: Camera3D
var caption: Label
var definitions: Array = []
var errors: Array[String] = []
var report := {"scope": "Synthetic native model batches; not whole-world acceptance", "windows": [], "captures": []}

func _initialize() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--output="): output = argument.trim_prefix("--output=")
		if argument == "--preview-only": preview_only = true
		if argument == "--texture-cost": texture_cost = true
	run.call_deferred()

func require(value: bool, label: String) -> bool:
	if not value:
		errors.append(label)
		printerr("FAIL ", label)
	return value

func frames(count: int) -> void:
	for index in count: await RenderingServer.frame_post_draw

func scene() -> void:
	root.size = Vector2i(1920, 1080)
	Engine.max_fps = 0
	OS.low_processor_usage_mode = false
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	world = Node3D.new(); root.add_child(world)
	camera = Camera3D.new(); world.add_child(camera); camera.current = true
	camera.fov = 65.0; camera.far = 1024.0
	var environment_node := WorldEnvironment.new()
	var environment := Environment.new()
	var sky := Sky.new()
	var material := ProceduralSkyMaterial.new()
	material.sky_top_color = Color("527b9a"); material.sky_horizon_color = Color("c4d6d8")
	material.ground_bottom_color = Color("303d37"); material.ground_horizon_color = Color("c4d6d8")
	sky.sky_material = material; sky.radiance_size = Sky.RADIANCE_SIZE_128
	environment.sky = sky; environment.background_mode = Environment.BG_SKY
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	environment.ambient_light_energy = 0.35; environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.fog_enabled = true; environment.fog_density = 0.00055
	environment.fog_light_color = Color("a7c4cd"); environment.fog_sky_affect = 0.2
	environment_node.environment = environment; world.add_child(environment_node)
	var sun := DirectionalLight3D.new(); world.add_child(sun)
	sun.rotation_degrees = Vector3(-48, -28, 0); sun.light_energy = 0.95
	sun.shadow_enabled = true; sun.directional_shadow_max_distance = 256.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	var ground := MeshInstance3D.new(); var plane := PlaneMesh.new()
	plane.size = Vector2(1024, 1024); ground.mesh = plane
	var sand := StandardMaterial3D.new(); sand.albedo_color = Color("9c896b"); sand.roughness = 1.0
	ground.material_override = sand; world.add_child(ground)
	caption = Label.new(); caption.position = Vector2(32, 24)
	caption.add_theme_font_size_override("font_size", 26); root.add_child(caption)
	caption.hide()

func create_rig(mode: String) -> Dictionary:
	var begin := Time.get_ticks_usec()
	var batches: Array[Node3D] = []
	var context: RefCounted
	if mode == "pack":
		context = Context.new()
		for path: String in ["res://addons/tf_runtime/module.json", "res://addons/tf_content/module.json", DIRECTORY + "module.json"]:
			if not require(context.packages.stage(path, true).ok, "stage " + path): return {}
		if not require(context.packages.activate(PACKAGE).ok, "activate actual desert package"): return {}
		var entries: Array = context.packages.entries("world.model")
		for definition: Dictionary in definitions:
			for entry: Dictionary in entries:
				if entry.value.identity == definition.id: batches.append(entry.value.collection)
	else:
		for definition: Dictionary in definitions:
			var mesh: Mesh = load(DIRECTORY + definition.mesh)
			if texture_cost:
				mesh = mesh.duplicate()
				var control_material: StandardMaterial3D = mesh.surface_get_material(0).duplicate()
				control_material.albedo_texture = null
				mesh.surface_set_material(0, control_material)
			var batch: Node3D = ClassDB.instantiate("NativeStaticBatch")
			var boxes: Array[AABB] = []
			for box: AABB in mesh.get_meta("collision_boxes"): boxes.append(box)
			if not require(batch.configure_asset(definition.id, mesh) and batch.configure_compound_collision(boxes, 48.0, 128, 2, 64, maxi(8, boxes.size())), "matching direct native configuration"): return {}
			batch.lock_asset_identity(); batch.configure_render_streaming(true, 384, 128, 4*1024*1024, 2, 256*1024)
			batches.append(batch)
	if not require(batches.size() == 3, "three native collections"): return {}
	for batch: Node3D in batches: world.add_child(batch)
	return {"batches": batches, "context": context, "prepare_us": Time.get_ticks_usec() - begin}

func release_rig(rig: Dictionary) -> Dictionary:
	var began := Time.get_ticks_usec()
	if rig.context != null: rig.context.close()
	else:
		for batch: Node3D in rig.batches: batch.free()
	rig.clear()
	var synchronous := Time.get_ticks_usec() - began
	await frames(8)
	return {"synchronous_us": synchronous, "drain_wall_us": Time.get_ticks_usec() - began}

func populate(rig: Dictionary, count: int, spread: bool = false) -> Dictionary:
	var begin := Time.get_ticks_usec()
	var snapshots := {}
	for species in 3:
		var mesh: Mesh = load(DIRECTORY + definitions[species].mesh)
		var poses: Array[Transform3D] = []
		var ids := PackedInt64Array()
		for index in count:
			var spacing := 8.0 if spread else 1.8
			var point := Vector3(float(index % 16) * spacing - 7.5 * spacing, -mesh.get_aabb().position.y, float(index / 16) * spacing - 7.0 + float(species) * 15.0)
			poses.append(Transform3D(Basis(Vector3.UP, float(index % 7) * 0.43), point))
			ids.append(index + 1)
		var batch: Node3D = rig.batches[species]
		if count > 0: require(batch.upsert_transforms(ids, poses), "native deterministic fixture publication")
		batch.set_render_focus(Vector3.ZERO); batch.set_collision_focus(Vector3.ZERO)
		snapshots[definitions[species].id] = batch.capture_snapshot().hex_encode()
	return {"publish_us": Time.get_ticks_usec() - begin, "snapshots": snapshots}

func settle(rig: Dictionary) -> int:
	var begin := Time.get_ticks_usec()
	for attempt in 180:
		await physics_frame
		var ready := true
		for batch: Node3D in rig.batches:
			var render: Dictionary = batch.render_stats(); var collision: Dictionary = batch.collision_stats()
			ready = ready and render.pending_batches == 0 and not render.selection_pending and collision.pending_bodies == 0 and not collision.selection_pending
		if ready:
			await frames(24)
			return Time.get_ticks_usec() - begin
	require(false, "native render/collision queues settle within 180 physics ticks")
	return Time.get_ticks_usec() - begin

func totals(rig: Dictionary) -> Dictionary:
	var result := {"resident_instances": 0, "resident_batches": 0, "resident_transform_bytes": 0, "uploaded_transform_bytes": 0, "budget_deferred": 0, "pending_batches": 0, "resident_bodies": 0, "collision_deferred": 0, "resident_shapes": 0, "retired_render_bytes": 0, "evictions": 0, "body_builds": 0, "body_evictions": 0}
	for batch: Node3D in rig.batches:
		var render: Dictionary = batch.render_stats(); var collision: Dictionary = batch.collision_stats()
		for key: String in ["resident_instances", "resident_batches", "resident_transform_bytes", "uploaded_transform_bytes", "budget_deferred", "pending_batches", "retired_render_bytes", "evictions"]: result[key] += render[key]
		result.resident_bodies += collision.resident_bodies; result.resident_shapes += collision.resident_shapes
		result.collision_deferred += collision.budget_deferred
		result.body_builds += collision.body_builds; result.body_evictions += collision.body_evictions
	return result

func sample(rig: Dictionary, label: String, count: int, repeat: int, moving: bool = false) -> Dictionary:
	# Startup/focus presentation hooks may have restored synchronization after scene().
	# Change only this fixture's timing settings, outside measured frames.
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	await frames(24)
	var row := {"label": label, "count_per_species": count, "repeat": repeat, "columns": ["cadence_ms", "gpu_ms", "render_cpu_ms", "draw_calls", "native_process_us", "native_upload_us"], "frames": [], "before": totals(rig)}
	row["timing_settings"] = {"max_fps": Engine.max_fps, "vsync": DisplayServer.window_get_vsync_mode(), "render_scale": root.scaling_3d_scale, "msaa": root.msaa_3d}
	row["start_unix_s"] = Time.get_unix_time_from_system()
	var previous := Time.get_ticks_usec()
	for index in 120:
		if moving:
			var point := Vector3(-480.0 + float(index) * 8.0, 0, 0)
			camera.position = point + Vector3(0, 9, 20); camera.look_at(point + Vector3(0, 0, -5))
			for batch: Node3D in rig.batches: batch.set_render_focus(point); batch.set_collision_focus(point)
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		var native_us := 0; var upload_us := 0
		for batch: Node3D in rig.batches:
			var profile: Dictionary = batch.render_frame_profile()
			native_us += profile.process_us; upload_us += profile.upload_us
		row.frames.append([float(now - previous) / 1000.0, RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()), RenderingServer.viewport_get_measured_render_time_cpu(root.get_viewport_rid()), Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), native_us, upload_us])
		previous = now
	row["after"] = totals(rig)
	row["end_unix_s"] = Time.get_unix_time_from_system()
	require(Engine.max_fps == 0 and DisplayServer.window_get_vsync_mode() == DisplayServer.VSYNC_DISABLED, "timing settings remain uncapped and unsynchronized")
	print("DESERT WINDOW ", label, " count=", count, " repeat=", repeat)
	return row

func capture(name: String) -> void:
	await frames(30)
	var image := root.get_texture().get_image()
	var path := output.path_join(name + ".jpg")
	require(image.save_jpg(path, 0.9) == OK, "save review image")
	report.captures.append(name + ".jpg")

func review() -> void:
	var rig := create_rig("pack")
	if rig.is_empty(): return
	for species in 3:
		var mesh: Mesh = load(DIRECTORY + definitions[species].mesh)
		var pose := Transform3D(Basis.IDENTITY, Vector3(float(species - 1) * 1.8, -mesh.get_aabb().position.y, 0))
		require(rig.batches[species].upsert_transforms(PackedInt64Array([1]), [pose]), "review native placement")
		rig.batches[species].set_render_focus(Vector3.ZERO)
	await settle(rig)
	caption.show(); caption.text = "DESERT R6  |  unchanged shrub / split hollow deadwood / unchanged rock\nOriginal scale, matte earth tones, solid-core proxies only. Automatic scatter disabled."
	camera.position = Vector3(2.8, 2.0, 5.2); camera.look_at(Vector3(0, 0.22, 0))
	await capture("contact_sheet")
	for species in 3:
		var mesh: Mesh = load(DIRECTORY + definitions[species].mesh)
		var center := Vector3(float(species - 1) * 1.8, mesh.get_aabb().size.y * 0.5, 0)
		camera.position = center + Vector3(0.9, 0.95 if definitions[species].id.ends_with(".deadwood") else 0.65, 1.45); camera.look_at(center)
		caption.text = "%s %s  |  %d triangles  |  %.2f m high\nInset solid-core collider; fine branches do not block movement. No automatic scatter." % [definitions[species].id.get_slice(".", 2), mesh.get_meta("art_revision"), mesh.get_meta("triangle_count"), mesh.get_aabb().size.y]
		await capture(definitions[species].id.get_slice(".", 2))
	caption.hide(); await release_rig(rig)

func run() -> void:
	if output.is_empty() or DisplayServer.get_name() == "headless": quit(2); return
	definitions = JSON.parse_string(FileAccess.get_file_as_string(DIRECTORY + "models.json"))
	scene()
	report["comparison"] = "Untextured direct R3 versus textured pack R3; texture cost plus package overhead, not equal visual quality" if texture_cost else "Identical textured R3 direct versus pack"
	report["hardware"] = {"engine": Engine.get_version_info(), "adapter": RenderingServer.get_video_adapter_name(), "api": RenderingServer.get_current_rendering_method(), "size": root.size, "vsync": DisplayServer.window_get_vsync_mode(), "processor": OS.get_processor_name()}
	var material_rows: Array = []
	for definition: Dictionary in definitions:
		var mesh: Mesh = load(DIRECTORY + definition.mesh)
		var arrays: Array = mesh.surface_get_arrays(0)
		var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR] if arrays[Mesh.ARRAY_COLOR] != null else PackedColorArray()
		var material: StandardMaterial3D = mesh.surface_get_material(0)
		material_rows.append({"id": definition.id, "vertices": arrays[Mesh.ARRAY_VERTEX].size(), "colors": colors.size(), "first_color": colors[0] if not colors.is_empty() else Color.WHITE, "material_vertex_color": material.vertex_color_use_as_albedo, "material_albedo": material.albedo_color})
	report["source_materials"] = material_rows
	if not FileAccess.file_exists("res://tests/desert_review.gd.uid"):
		var sidecar := FileAccess.open("res://tests/desert_review.gd.uid", FileAccess.WRITE)
		sidecar.store_line(ResourceUID.id_to_text(ResourceUID.create_id()))
	# Compile and warm fixture rendering before control variability is established.
	camera.position = Vector3(0, 12, 38); camera.look_at(Vector3(0, 0, 5))
	var warm := create_rig("pack")
	var first_publication := populate(warm, 32)
	var first_settle: int = await settle(warm)
	report["first_use"] = {"prepare_us": warm.prepare_us, "publish_us": first_publication.publish_us, "settle_us": first_settle, "stats": totals(warm), "scope": "First resource use in this process; not verified OS-cold I/O"}
	await release_rig(warm)
	if not preview_only:
		for repeat in 5:
			var control := create_rig("direct"); populate(control, 32); await settle(control)
			report.windows.append(await sample(control, "control_repeatability", 32, repeat)); await release_rig(control)
		for count: int in [0, 32, 128]:
			for repeat in 5:
				var oracle := {}
				var order := ["direct", "pack"] if repeat % 2 == 0 else ["pack", "direct"]
				for mode: String in order:
					var rig := create_rig(mode); var prepared: Dictionary = populate(rig, count)
					if oracle.is_empty(): oracle = prepared.snapshots
					else: require(oracle == prepared.snapshots, "exact direct/pack native snapshot equality")
					var settling: int = await settle(rig)
					var row: Dictionary = await sample(rig, mode, count, repeat)
					row["prepare_us"] = rig.prepare_us; row["publish_us"] = prepared.publish_us; row["settle_us"] = settling
					report.windows.append(row); row["release"] = await release_rig(rig)
		var moving := create_rig("pack"); populate(moving, 128, true); await settle(moving)
		var motion: Dictionary = await sample(moving, "streaming_motion", 128, 0, true)
		report.windows.append(motion)
		require(motion.after.evictions > motion.before.evictions, "motion crosses actual render residency boundaries")
		motion["settled_after_us"] = await settle(moving); motion["settled_after"] = totals(moving)
		await release_rig(moving)
	# Image readback/encoding happens only after all timing windows.
	await review()
	report["errors"] = errors; report["preview_only"] = preview_only
	var file := FileAccess.open(output.path_join("review.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(report)); file.close()
	world.free(); caption.free(); await process_frame
	print("DESERT REVIEW COMPLETE; failures=", errors.size())
	quit(0 if errors.is_empty() else 1)
