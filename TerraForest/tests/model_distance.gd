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
	GDExtensionManager.load_extension("res://addons/tf_vehicles/vehicle_runtime.gdextension")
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
	var expected := 1 if CACHE.current else 32
	check(original_parts.size()==32 and part.size()==expected, "shipping provider chose the expected tier")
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
	if "--inspect-distance" in args:
		await inspect()
	else:
		await measure()
	check(not root.use_occlusion_culling, "no streamed occlusion")
	host.free()
	await process_frame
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

func populate(side: int, spacing: float) -> void:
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

func measure() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var viewport := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport,true)
	var spread := "--world-spread" in args
	var side := 64 if spread else 32
	var spacing := 30.0 if spread else 6.0
	var mid := 8+(side-1)*spacing*.5
	var focus := Vector3(mid,4,mid)
	var eye := 3100.0 if spread else 590.0
	var pitch := .61 if spread else .33
	toward(camera,focus,0,pitch,eye)
	await populate(side,spacing)
	var current: Dictionary = batch.statistics()
	var ids: PackedInt64Array = batch.represented_ids()
	var first := Time.get_ticks_usec()
	await sample_frames(60)
	info.warmup_us = Time.get_ticks_usec()-first
	# Hold, approach, orbit, then reverse to the exact original camera.
	# Retain the consuming draw, the next two, and every other interval.
	var frames := SEGMENT * 4 + 3
	var views: Array[Transform3D] = []
	for i in frames:
		var fraction := clampf((i-SEGMENT)/float(SEGMENT-1),0,1)
		var heading := clampf((i-2*SEGMENT)/float(SEGMENT-1),0,1)
		var back := clampf((i-3*SEGMENT)/float(SEGMENT-1),0,1)
		toward(camera,focus,(heading-back)*TAU*.6,pitch,eye*(1.0-.52*(fraction-back)))
		views.append(camera.transform)
	camera.transform = views[0]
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
	var parts := []
	for node: MeshInstance3D in car.find_children("*","MeshInstance3D",true,false):
		if node.mesh != null and node.is_visible_in_tree():
			parts.append({"mesh":node.mesh,"transform":car.global_transform.affine_inverse()*node.global_transform,"material":node.material_override})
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

func inspect() -> void:
	var position := Vector3(512,4,512)
	var id: int = fleet.spawn(Transform3D(Basis.IDENTITY,position))
	var baked: Dictionary = ClassDB.instantiate("NativeVehiclePrototype").bake(original_parts)
	check(baked.ok and baked.parts.size()==1,"recreate original 32-part mesh without changing its materials")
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
