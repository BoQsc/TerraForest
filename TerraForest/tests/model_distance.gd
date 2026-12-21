# SPDX-License-Identifier: 0BSD
extends SceneTree
# Drive the shipping fleet and its distant pages. Keep readbacks out of
# the timing loop. Use --inspect-distance separately for paired views.
const CACHE = preload("res://addons/tf_ranger/parked_prototype_cache.gd")
const KIND := "terraforest.ranger.v1"
const SEGMENT := 90
const STRIDE := 9
const WIDTH := 64
var folder := ""
var failed := 0
var checks := 0
var fleet: RefCounted
var host: Node3D
var batch: Node3D
var camera: Camera3D
var info := {}
var mesh: ArrayMesh
var part: Array
var original_parts: Array
var args := OS.get_cmdline_user_args()
var spread := "--world-spread" in args
var side := 64 if spread else 32
var spacing := 30.0 if spread else 6.0

func _initialize() -> void:
	ProjectSettings.set_setting("terraforest/offscreen_session", true)
	for arg in args:
		if arg.begins_with("--check-evidence-dir="):
			folder = arg.trim_prefix("--check-evidence-dir=")
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		print("FAIL ", label)

func run() -> void:
	if folder.is_empty() or DisplayServer.get_name() == "headless" or not "--isolated-render" in args:
		push_error("Use the protected rendered check with an evidence directory")
		quit(2)
		return
	if "--actor-views" in args:
		check("--inspect-distance" in args, "the actor check needs --inspect-distance for image retention")
		if not failed:
			var exercise: RefCounted = load("res://tests/detail_roles.gd").new()
			await exercise.run(self)
		finish()
		return
	GDExtensionManager.load_extension("res://addons/tf_vehicles/vehicle_runtime.gdextension")
	if "--world-transfer" in args:
		check("--inspect-distance" in args, "the world check needs --inspect-distance for image retention")
		if not failed:
			await check_world()
		finish()
		return
	var receipt: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(CACHE.RECEIPT))
	var path: String = CACHE.PATH
	host = Node3D.new()
	root.add_child(host)
	var begin := Time.get_ticks_usec()
	var original_bytes := OS.get_static_memory_usage()
	var objects := int(Performance.get_monitor(Performance.OBJECT_COUNT))
	CACHE.request()
	original_parts = await vehicle_parts()
	while not CACHE.ready():
		await process_frame
	part = CACHE.parts(original_parts)
	var expected := 1 if CACHE.current else original_parts.size()
	check(not original_parts.is_empty() and part.size()==expected, "shipping provider chose the expected tier")
	if "--expect-source-parts" in args:
		check(not CACHE.current, "explicit control uses all source parts")
	if "--expect-baked" in args:
		check(CACHE.current, "explicit baked check rejects a fallback")
	info.setup = [part.size(), Time.get_ticks_usec() - begin, OS.get_static_memory_usage() - original_bytes,
		int(Performance.get_monitor(Performance.OBJECT_COUNT)) - objects]
	check(CACHE.current == CACHE.valid_receipt(receipt), "loaded prototype agrees with its source and output digests")
	info.input = [FileAccess.get_sha256(path), receipt.get("schema"), Engine.get_version_info().string,
		RenderingServer.get_video_adapter_name(), str(root.size), root.msaa_3d, root.scaling_3d_scale, root.mesh_lod_threshold]
	camera = Camera3D.new()
	camera.far = 6000.0
	host.add_child(camera)
	camera.current = true
	var sky := WorldEnvironment.new()
	sky.environment = Environment.new()
	sky.environment.background_mode = Environment.BG_COLOR
	sky.environment.background_color = Color("7c96a6")
	sky.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	sky.environment.ambient_light_color = Color.WHITE
	sky.environment.ambient_light_energy = .66
	host.add_child(sky)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50,-25,0)
	sun.shadow_enabled = true
	host.add_child(sun)
	fleet = ClassDB.instantiate("NativeVehicleFleet")
	batch = published(part)
	if "--compare-views" in args:
		await measure_pair()
	elif "--inspect-distance" in args:
		check_model_bake()
		await inspect()
	else:
		await measure()
	check(not root.use_occlusion_culling, "no streamed occlusion")
	host.free()
	await process_frame
	finish()

func finish() -> void:
	info.released = [OS.get_static_memory_usage(), OS.get_static_memory_peak_usage(), int(Performance.get_monitor(Performance.OBJECT_COUNT))]
	info.checks = checks
	info.failures = failed
	var file := FileAccess.open(folder.path_join("distance.json"), FileAccess.WRITE)
	if file == null:
		quit(2)
		return
	file.store_string(JSON.stringify(info))
	file.close()
	print("MODEL_DISTANCE checks=", checks, " failures=", failed)
	quit(0 if failed == 0 else 1)

func published(parts: Array) -> Node3D:
	var page: Node3D = ClassDB.instantiate("NativeVehicleHorizon")
	host.add_child(page)
	check(page.configure(fleet,parts,KIND), "horizon accepts the provider's parts")
	return page

func toward(eye: Camera3D, position: Vector3, yaw: float, pitch: float, distance: float) -> void:
	var turn := Basis.from_euler(Vector3(-pitch,yaw,0))
	eye.transform = Transform3D(turn, position + turn.z * distance)

func sample_frames(count: int) -> void:
	for frame in count:
		await RenderingServer.frame_post_draw

func populate() -> void:
	check(fleet.restore_storage_snapshot(PackedByteArray()), "clear the previous canonical fleet")
	var ids := PackedInt64Array()
	for i in side * side:
		var col := i % side
		@warning_ignore("integer_division")
		var row := i / side
		var point := Vector3(8+col*spacing, 4, 8+row*spacing)
		ids.append(fleet.spawn(Transform3D(Basis(Vector3.UP, (i%32)*TAU/32),point)))
	# Start each view with the same number of draws, including the first
	# consuming draw and its two successors. Separate loading from travel.
	var admissions := []
	var viewport := root.get_viewport_rid()
	var ready := -1
	var previous := Time.get_ticks_usec()
	info.loading_begin = Time.get_unix_time_from_system()
	for frame in 96:
		await RenderingServer.frame_post_draw
		var stats: Dictionary = batch.statistics()
		var now := Time.get_ticks_usec()
		admissions.append([stats.last_us, stats.last_records, stats.last_uploads, stats.pending_pages,
			stats.rendered, stats.pending_changes, now-previous,
			RenderingServer.viewport_get_measured_render_time_cpu(viewport),
			RenderingServer.viewport_get_measured_render_time_gpu(viewport),
			OS.get_static_memory_usage(), Performance.get_monitor(Performance.OBJECT_COUNT),
			root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
			root.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)])
		previous = now
		if stats.ready and ready < 0:
			ready = frame+1
	info.loading_end = Time.get_unix_time_from_system()
	info.ready = ready
	check(ready > 0 and ready + 2 <= admissions.size(), "loading includes two draws after readiness")
	check(ids.size() == side * side and not ids.has(0) and batch.represented_ids() == ids, "every offered car resident")
	check(batch.statistics().ready, "page work drains")
	for child: MultiMeshInstance3D in batch.get_children():
		check(child.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "the horizon adds no casters")
	info["admit_"+str(side)] = [batch.statistics(), admissions]

# Hold, approach, orbit, then reverse to the exact original camera.
func camera_path() -> Array[Transform3D]:
	var mid := 8+(side-1)*spacing*.5
	var focus := Vector3(mid,4,mid)
	var eye := 3100.0 if spread else 590.0
	var pitch := .61 if spread else .33
	var frames := SEGMENT * 4 + 3
	var views: Array[Transform3D] = []
	for i in frames:
		var fraction := clampf((i-SEGMENT)/float(SEGMENT-1),0,1)
		var heading := clampf((i-2*SEGMENT)/float(SEGMENT-1),0,1)
		var back := clampf((i-3*SEGMENT)/float(SEGMENT-1),0,1)
		toward(camera,focus,(heading-back)*TAU*.6,pitch,eye*(1.0-.52*(fraction-back)))
		views.append(camera.transform)
	camera.transform = views[0]
	return views

func measure() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var viewport := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport,true)
	var views := camera_path()
	var frames := views.size()
	await populate()
	var current: Dictionary = batch.statistics()
	var ids: PackedInt64Array = batch.represented_ids()
	var first := Time.get_ticks_usec()
	await sample_frames(60)
	info.warmup_us = Time.get_ticks_usec()-first
	# Retain the consuming draw, the next two, and every other interval.
	await sample_frames(3)
	var rows := PackedFloat64Array()
	rows.resize(STRIDE * frames)
	var previous := Time.get_ticks_usec()
	info.begin = Time.get_unix_time_from_system()
	for i in frames:
		camera.transform = views[i]
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		var base := i*STRIDE
		rows[base] = now-previous
		rows[base+1] = RenderingServer.viewport_get_measured_render_time_cpu(viewport)
		rows[base+2] = RenderingServer.viewport_get_measured_render_time_gpu(viewport)
		rows[base+3] = root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
		rows[base+4] = root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)
		rows[base+5] = root.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
		rows[base+6] = OS.get_static_memory_usage()
		rows[base+7] = Performance.get_monitor(Performance.OBJECT_COUNT)
		rows[base+8] = Engine.get_frames_drawn()
		previous = now
	info.end = Time.get_unix_time_from_system()
	info.rows = rows
	info.work = [side,spacing,STRIDE,SEGMENT,hash(views),hash(ids),batch.statistics()]
	check(batch.statistics().upload_bytes==current.upload_bytes and batch.represented_ids()==ids, "camera-only movement keeps all instances and buffers")
	check(rows[STRIDE*SEGMENT+2]>0 and rows[STRIDE*SEGMENT+3]>0, "the measured draw reached the device")
	RenderingServer.viewport_set_measure_render_time(viewport,false)

func vehicle_parts() -> Array:
	var car: RigidBody3D = load("res://addons/tf_ranger/car.tscn").instantiate()
	car.freeze = true
	car.process_mode = Node.PROCESS_MODE_DISABLED
	host.add_child(car)
	car.set_controls_enabled(false)
	car.set_physics_process(false)
	await process_frame
	var parts := CACHE.ModelBake.visible_parts(car)
	car.free()
	return parts

func visible_tile(eye: Viewport) -> Image:
	var source := eye.get_texture().get_image()
	var pos := (source.get_size()-Vector2i(WIDTH,WIDTH))/2
	var tile := source.get_region(Rect2i(pos,Vector2i(WIDTH,WIDTH)))
	tile.convert(Image.FORMAT_RGB8)
	return tile

func compare(a: Image, b: Image) -> Array:
	var background := a.get_pixel(0,0)
	var mask_a := 0
	var mask_b := 0
	var diff := 0
	var energy := 0.0
	for y in WIDTH:
		for x in WIDTH:
			var u := a.get_pixel(x,y)
			var v := b.get_pixel(x,y)
			var left := Vector3(u.r-background.r,u.g-background.g,u.b-background.b).length() > .055
			var right := Vector3(v.r-background.r,v.g-background.g,v.b-background.b).length() > .055
			mask_a += int(left)
			mask_b += int(right)
			diff += int(left != right)
			energy += absf(u.r-v.r)+absf(u.g-v.g)+absf(u.b-v.b)
	return [mask_a,mask_b,diff,energy/(3.0*maxi(1,mask_a)),a.get_data()==b.get_data()]

# Verify recipe changes without substituting a generated mesh in the game.
func check_model_bake() -> void:
	var record: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(CACHE.RECEIPT))
	var inputs := {}
	for path: String in CACHE.RECIPE + CACHE.MODELS:
		inputs[path] = FileAccess.get_sha256(path)
	record.sources = inputs
	record.output_sha256 = FileAccess.get_sha256(CACHE.PATH)
	# Exercise metadata validation with two different contributor counts.
	for count in [2, 17]:
		record.bake = {"ok":true, "source_parts":count}
		check(CACHE.valid_receipt(record), "complete recipe with %d contributors" % count)
	for invalid in [0, 1, 2.5, 65, "2", null]:
		record.bake.source_parts = invalid
		check(not CACHE.valid_receipt(record), "invalid contributor count rejected")
	record.bake.source_parts = 2
	var key: String = CACHE.MODELS[0]
	inputs.erase(key)
	check(not CACHE.valid_receipt(record), "missing model dependency rejected")
	inputs["res://unrelated.glb"] = "0".repeat(64)
	check(not CACHE.valid_receipt(record), "substituted model dependency rejected")
	inputs.erase("res://unrelated.glb")
	inputs[key] = "0".repeat(64)
	check(not CACHE.valid_receipt(record), "replaced model rejected")
	inputs[key] = FileAccess.get_sha256(key)
	var collector := "res://addons/tf_runtime/engine/model_bake.gd"
	inputs.erase(collector)
	check(not CACHE.valid_receipt(record), "a bake made without the shared collector cannot supply parts")
	inputs[collector] = FileAccess.get_sha256(collector)
	record.output_sha256 = "0".repeat(64)
	check(not CACHE.valid_receipt(record), "wrong artifact rejected")
	var extra := original_parts.duplicate()
	extra.append(original_parts.front())
	check(is_same(CACHE.parts(extra), extra), "layout change retains the source view")

func inspect() -> void:
	var position := Vector3(512,4,512)
	var id: int = fleet.spawn(Transform3D(Basis.IDENTITY,position))
	var baked: Dictionary = ClassDB.instantiate("NativeVehiclePrototype").bake(original_parts)
	check(baked.ok and baked.parts.size()==1,"recreate original parts without changing its materials")
	mesh = baked.parts[0].mesh
	var original := published(baked.parts)
	original.hide()
	var peer := SubViewport.new()
	peer.size = Vector2i(640,360)
	peer.msaa_3d = root.msaa_3d
	peer.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(peer)
	var close := Camera3D.new()
	close.far = 6000.0
	peer.add_child(close)
	close.current = true
	check(peer.find_world_3d() == root.find_world_3d(), "two observers in one world")
	var focus := position + mesh.get_aabb().get_center()
	toward(close,focus,.78,.26,28)
	toward(camera,focus,.68,.26,148)
	await sample_frames(18)
	var ids := PackedInt64Array([id])
	check(id>0 and original.represented_ids()==ids and batch.represented_ids()==ids, "one parked identity in both paths")
	var sheet := Image.create_empty(WIDTH*16,WIDTH*8,false,Image.FORMAT_RGB8)
	var stats := []
	var near_change := 0
	var near_mismatch := 0
	var missed := 0
	var ordered := [96.,128.,150.,166.,178.,190.,208.,226.,244.,256.,270.,285.,300.,324.,360.,420.,
		500.,450.,375.,350.,324.,302.,285.,268.,250.,228.,200.,184.,165.,145.,128.,96.]
	for step in 64:
		var distance: float = ordered[step] if step<32 else 380.
		var turn := float(step-32)*TAU/24 if step>=32 else .67
		var pitch := .16 if step<32 else (.09 if step<44 else (.6 if step<56 else 1.49))
		if step>=56:
			camera.fov = [72.,56.,44.,29.,17.,32.,55.,72.][step-56]
		toward(camera,focus,turn,pitch,distance)
		original.show()
		batch.hide()
		await sample_frames(2)
		var a := visible_tile(root)
		var c := visible_tile(peer)
		original.hide()
		batch.show()
		await sample_frames(2)
		var b := visible_tile(root)
		var d := visible_tile(peer)
		var cost := compare(a,b)
		var other := compare(c,d)
		missed += int(cost[0]==0 or cost[1]==0 or other[0]==0 or other[1]==0)
		near_change += int(not other[4])
		near_mismatch += int(other[2]>1 or other[3]>.01)
		var origin := Vector2i((step%8)*2,step>>3)*WIDTH
		sheet.blit_rect(a,Rect2i(0,0,WIDTH,WIDTH),origin)
		sheet.blit_rect(b,Rect2i(0,0,WIDTH,WIDTH),origin+Vector2i(WIDTH,0))
		stats.append([step,distance,cost,other])
	check(missed==0, "no missing image under zoom, reversal, or simultaneous close and distant views")
	check(near_mismatch==0, "the second view retains the close model across all detail changes")
	info.visual = stats
	info.near_changes = near_change
	info.missing = missed
	peer.queue_free()
	await process_frame
	var bytes := sheet.get_region(Rect2i(0,0,WIDTH*16,WIDTH*8)).save_png_to_buffer()
	check(bytes.size()<1024*1024,"bounded paired contact sheet")
	if bytes.size()<1024*1024:
		FileAccess.open(folder.path_join("distance.png"), FileAccess.WRITE).store_buffer(bytes)
	check(batch.set_excluded(ids) and batch.represented_ids().is_empty(),"remove far copy before interaction")
	check(batch.set_excluded(PackedInt64Array()) and batch.represented_ids()==ids, "restore a single image when released")
	check(fleet.remove(id),"destroy the record")
	await sample_frames(3)
	check(batch.statistics().ready and batch.represented_ids().is_empty(), "retirement leaves no late image")

# In-memory vehicles, read-only Wild Forest. Exercise the normal adapter,
# contact and coverage owners at the same camera across handoff and release.
func check_world() -> void:
	const SAVE := "user://worlds/Wild_Forest.trw"
	var original := FileAccess.get_sha256(SAVE)
	if original.is_empty():
		check(false, "read-only Wild Forest fixture is required")
		return
	var launch := PackedStringArray(["--world-slot=Wild_Forest","--snapshot-readonly","--temporary",
		"--no-derived-cache","--ground-cover","--vehicle-fleet","--no-zombies"])
	preload("res://addons/world_runtime/session_options.gd").set_arguments(launch,true)
	var game:Node3D = load("res://demo/world.tscn").instantiate()
	game.temporary_world = true
	game.background_fps = 60
	game.player_view.settings_path = ""
	var started := Time.get_ticks_usec()
	root.add_child(game)
	var deadline := Time.get_ticks_msec()+180000
	while game.loading_active and Time.get_ticks_msec()<deadline and game.terrain.latest_error.is_empty():
		game.app_focused = true
		await process_frame
	info.ready_us = Time.get_ticks_usec()-started
	check(not game.loading_active and game.terrain.latest_error.is_empty(),"playable world loads")
	check(not root.use_occlusion_culling,"streamed occlusion stays disabled")
	if not failed:
		game.set_process(false)
		game.set_physics_process(false)
		game.player_view.set_process(false)
		game._clear_motion()
		await world_handoff(game)
	game.shutdown_requested = true
	await game.terrain.shutdown_after_edits()
	game.free()
	await process_frame
	await process_frame
	check(FileAccess.get_sha256(SAVE)==original,"no change to Wild Forest")
	info.source = original

var sampled: PackedVector3Array
var token := -1

func terrain_reply(key: int, points: PackedVector3Array, _normals: PackedVector3Array, _epoch: int, _revision: int) -> void:
	if key == token:
		sampled = points

func road_poses(game: Node3D) -> Vector3:
	var plan: Dictionary = game.generated_region.describe(game.terrain.backend.world_seed,game.terrain.backend.world_generator)
	var direction := Vector3.ZERO
	var origin := Vector3.ZERO
	var nearest := INF
	var eye: Vector3 = game.player.global_position
	for road: Dictionary in plan.get("roads",[]):
		var length: float = road.a.distance_to(road.b)
		if float(road.width) < 7 or length < 48: continue
		var forward: Vector3 = (road.b - road.a).normalized()
		var middle: Vector3 = road.a + forward * clampf((eye-road.a).dot(forward),20,length-20)
		if eye.distance_to(middle) < nearest:
			nearest = eye.distance_to(middle)
			direction = forward
			origin = middle
	if direction == Vector3.ZERO: return direction
	var probes := PackedVector3Array()
	for i in 4:
		probes.append(origin + direction*(i*8-12))
	token = preload("res://addons/volumetric_terrain/surface_tokens.gd").allocate()
	game.terrain.surface_batch_ready.connect(terrain_reply)
	if game.terrain.request_surface_batch(probes,token):
		var deadline := Time.get_ticks_msec()+15000
		while sampled.size()!=4 and Time.get_ticks_msec()<deadline:
			await process_frame
	game.terrain.surface_batch_ready.disconnect(terrain_reply)
	return direction

func world_handoff(game: Node3D) -> void:
	var session: Node = game.world_vehicle
	var owner: RefCounted = session.activation
	check(session.fleet_enabled and session.restore_snapshot(PackedByteArray()),"only the session copy is reset")
	if failed: return
	var direction := await road_poses(game)
	check(sampled.size()==4 and direction != Vector3.ZERO,"actual road surface points received")
	if failed: return
	var centre := sampled[0] + Vector3.UP*.85
	var focus := (sampled[0] + sampled[3])*.5 + Vector3.UP*.85
	var yaw := atan2(-direction.z,direction.x)
	var alignment := Basis.looking_at(Vector3(direction.x,0,direction.z),Vector3.UP)
	var ids := PackedInt64Array()
	for i in 4:
		var pose := Transform3D(alignment,sampled[i]+Vector3.UP*.85)
		ids.append(session.fleet.spawn(pose))
	var prior: PackedByteArray = session.fleet.capture_storage_snapshot()
	var remote := Vector3(1920,80,1920) if centre.x<1520 else Vector3(64,80,64)
	var deadline := Time.get_ticks_msec()+60000
	while Time.get_ticks_msec()<deadline:
		if owner.prepare_from_saved() and owner.coverage_status().ready:
			break
		await process_frame
	check(owner.coverage_status().ready and owner.coverage_status().rendered==4 and owner.residents.is_empty(),"all four vehicles visible before interaction")
	if failed: return
	var display: Node3D = owner.parked_view
	var parts: int = display.horizon_statistics().parts
	var near_parts := 0
	for child in display.get_children():
		if child is MultiMeshInstance3D:
			near_parts += 1
	check(near_parts > 0 and parts==(1 if CACHE.current else near_parts),"the game provider owns the published mesh")
	if "--expect-baked" in args:check(CACHE.current,"production cache selected")
	if "--expect-source-parts" in args:check(not CACHE.current,"source control")
	camera = Camera3D.new()
	camera.far = 6000.
	game.add_child(camera)
	camera.current = true
	# Keep the crosshair out of the inspection images. Look down onto the
	# road to avoid a nearer building obscuring one of the four vehicles.
	root.canvas_cull_mask = 0
	var sheet := Image.create_empty(4*320,180,false,Image.FORMAT_RGB8)
	var checksums := []
	var visible := []
	for i in 4:
		var close := i==1
		var point := centre if close else remote
		var t := Time.get_ticks_usec()
		owner.refresh_parked(point)
		var us := Time.get_ticks_usec()-t
		var near:Dictionary = owner.parked_status
		var far:Dictionary = owner.coverage_status()
		check(near.ok and near.rendered==(4 if close else 0) and far.ready and near.rendered+far.rendered==4, "one visual owner per vehicle at step "+str(i))
		var distance := 380.0 if i == 3 else 84.0
		toward(camera,focus,yaw,1.08,distance)
		await sample_frames(3)
		await physics_frame
		var hit: Dictionary = game.get_world_3d().direct_space_state.intersect_ray(
			PhysicsRayQueryParameters3D.create(centre+Vector3.UP*3,centre-Vector3.UP*2,4))
		var picked: int = 0 if hit.is_empty() else owner.parked_identity(hit.collider,hit.rid)
		check(picked==(ids[0] if close else 0),"correct parked collision and picking at step "+str(i))
		var frame := root.get_texture().get_image()
		frame.convert(Image.FORMAT_RGB8)
		# Visibility counts alone can pass when a card is edge-on or a
		# roof overlaps the fleet. Compare each car with the road beneath.
		display.hide()
		await sample_frames(3)
		var empty := root.get_texture().get_image()
		empty.convert(Image.FORMAT_RGB8)
		await sample_frames(3)
		var repeat := root.get_texture().get_image()
		repeat.convert(Image.FORMAT_RGB8)
		display.show()
		var pixels := []
		for location in sampled:
			var pixel := Vector2i(camera.unproject_position(location + Vector3.UP*1.1))
			var radius := 5 if i == 3 else 18
			var noise := changed_pixels(empty, repeat, pixel, radius)
			var changed := changed_pixels(frame, empty, pixel, radius)
			check(changed - noise >= (3 if i == 3 else 48), "individual vehicle visible at step " + str(i))
			pixels.append([changed, noise])
		visible.append(pixels)
		var crop := Rect2i((frame.get_size()-Vector2i(320,180))/2,Vector2i(320,180))
		sheet.blit_rect(frame,crop,Vector2i(i*320,0))
		checksums.append([us,near.rendered,far.rendered,picked,hash(session.fleet.capture_storage_snapshot())])
	check(prior==session.fleet.capture_storage_snapshot(),"handoff preserves all stored bytes")
	check(session.fleet.remove(ids[0]),"remove a distant vehicle")
	await sample_frames(3)
	check(owner.coverage_status().ready and owner.coverage_status().rendered==3,"no retired copy appears after delivery")
	check(sheet.save_png(folder.path_join("distance.png"))==OK,"saved handoff views")
	info.world = [parts,checksums]
	info.visible = visible

func changed_pixels(image: Image, empty: Image, centre: Vector2i, radius: int) -> int:
	var total := 0
	var area := Rect2i(centre-Vector2i.ONE*radius,Vector2i.ONE*2*radius)
	if not Rect2i(Vector2i.ZERO,image.get_size()).encloses(area):
		return 0
	for y in range(area.position.y,area.end.y):
		for x in range(area.position.x,area.end.x):
			var delta := image.get_pixel(x,y)-empty.get_pixel(x,y)
			# A distant truck is fogged. Count changes of at least nine
			# channel levels in RGB8, then subtract empty-road variation.
			if roundi((absf(delta.r)+absf(delta.g)+absf(delta.b))*255.0) >= 9:
				total += 1
	return total

# Compare two submissions of the identical fleet at the same GPU clock.
# Two controls put the source parts in both views. Swap which viewport draws
# the replacement on each subsequent replay. No readback in the timed loop.
func observer(layer: int) -> SubViewport:
	var eye := SubViewport.new()
	eye.size = root.size
	eye.msaa_3d = root.msaa_3d
	eye.mesh_lod_threshold = root.mesh_lod_threshold
	eye.scaling_3d_scale = root.scaling_3d_scale
	eye.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(eye)
	var lens := Camera3D.new()
	lens.far = 6000.
	lens.cull_mask = layer
	eye.add_child(lens)
	lens.current = true
	RenderingServer.viewport_set_measure_render_time(eye.get_viewport_rid(),true)
	return eye

func measure_pair() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var views := camera_path()
	var frames := views.size()
	var a := observer(1)
	var b := observer(2)
	check(a.find_world_3d()==b.find_world_3d() and a.find_world_3d()==root.find_world_3d(),"identical world and lighting")
	var swap := "--baked-first" in args
	var second := published(original_parts)
	var c1 := a.get_camera_3d()
	var c2 := b.get_camera_3d()
	c1.transform=camera.transform
	c2.transform=camera.transform
	camera.cull_mask = 0
	await populate()
	var ids: PackedInt64Array = batch.represented_ids()
	check(second.statistics().ready and ids==second.represented_ids(),"control sends the same records")
	for page: MultiMeshInstance3D in batch.get_children():
		page.layers = 1 if swap else 2
	for page: MultiMeshInstance3D in second.get_children():
		page.layers = 2 if swap else 1
	var before := [batch.statistics(), second.statistics()]
	var warm := Time.get_ticks_usec()
	await sample_frames(900)
	info.warmup_us = Time.get_ticks_usec()-warm
	var stride := 14
	var rows := PackedFloat64Array()
	rows.resize(stride*frames)
	var previous := Time.get_ticks_usec()
	info.begin = Time.get_unix_time_from_system()
	for i in frames:
		c1.transform = views[i]
		c2.transform = views[i]
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		var base := i*stride
		rows[base] = now-previous
		rows[base+1] = Engine.get_frames_drawn()
		rows[base+2] = OS.get_static_memory_usage()
		rows[base+3] = Performance.get_monitor(Performance.OBJECT_COUNT)
		for index in 2:
			var view := a if index==0 else b
			var offset := base+4+5*index
			rows[offset] = RenderingServer.viewport_get_measured_render_time_cpu(view.get_viewport_rid())
			rows[offset+1] = RenderingServer.viewport_get_measured_render_time_gpu(view.get_viewport_rid())
			rows[offset+2] = view.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
			rows[offset+3] = view.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)
			rows[offset+4] = view.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
		previous = now
	info.end = Time.get_unix_time_from_system()
	info.draws = rows
	info.observers = [side,spacing,stride,SEGMENT,hash(views),hash(ids),swap,before]
	check(batch.statistics().upload_bytes==before[0].upload_bytes and second.statistics().upload_bytes==before[1].upload_bytes,"view motion requires no additional buffer")
	check(batch.represented_ids()==ids and second.represented_ids()==ids,"no lost coverage")
	for i in frames:
		var offset := i * stride
		if i > 0 and rows[offset+1] != rows[offset-stride+1]+1:
			check(false, "skipped frame at " + str(i))
			break
		for view in [offset+4,offset+9]:
			if rows[view] <= 0 or rows[view+1] <= 0 or rows[view+2] <= 0 or rows[view+3] <= 0 or rows[view+4] != 0:
				check(false, "missing time, missing draw or unexpected shadow at " + str(i))
				break
	for view: SubViewport in [a,b]:
		RenderingServer.viewport_set_measure_render_time(view.get_viewport_rid(),false)
		view.queue_free()
	await process_frame
