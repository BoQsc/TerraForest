# SPDX-License-Identifier: 0BSD
extends "res://tests/city_buildings.gd"
## Current furnished catalog buildings. Never open a world.
const City = preload("res://addons/structures/city_catalog.gd")
const E2 = preload("res://addons/structures/expansion_catalog.gd")
const NEIGHBOURS := {
	"cottage_a2":[Vector3(14, 8, 24), Vector3(.5, 4.7, 1), 30, Vector3(.5, 2, 6)],
	"house_c1":[Vector3(20, 12, 34), Vector3(3.5, 6.7, 3), 32, Vector3(.5, 1, 8)],
	"shop_b1":[Vector3(19, 12, 30), Vector3(.5, 5, 2), 32, Vector3(.5, 1, 9)],
	"shop_b2":[Vector3(18, 11, 30), Vector3(.5, 5.3, 2), 32, Vector3(.5, 1, 9)],
	"trader_t1":[Vector3(23, 11, 39), Vector3(6.5, 5.3, 10), 30, Vector3(6.5, 1, 17)],
	"church_c1":[Vector3(44, 18, 69), Vector3(9, 8, 21), 31, Vector3(6.5, 1, 35)],
	"school_s2":[Vector3(37, 14, 49), Vector3(14, 4.6, 12), 30, Vector3(15.5, 1, 13)],
	"town_hall_t1":[Vector3(38, 17, 56), Vector3(12.5, 6.7, 13), 29, Vector3(11.5, 1, 21)],
	"warehouse_w1":[Vector3(42, 18, 66), Vector3(13.5, 5.3, 17), 28, Vector3(5.5, 1, 29)],
}
const SHOTS := ["exterior", "arrival", "interior", "detail"]
const EXTERIORS := [
	[Vector3(32, 14, 53), Vector3(9, 5, 16), 33.0],
	[Vector3(36, 12, 49), Vector3(13.5, 4.6, 11), 30.0],
	[Vector3(36, 14, 54), Vector3(12.5, 4.5, 16), 28.0],
	[Vector3(35, 15, 52), Vector3(10, 6, 13), 32.0],
	[Vector3(45, 18, 68), Vector3(17, 6, 15), 29.0],
	[Vector3(36, 18, 54), Vector3(11.5, 8, 12), 34.0],
]
const INTERIORS := [
	[Vector3(13, 2.65, 24), Vector3(6, 3.2, 6)],
	[Vector3(10.2, 2.65, 16.8), Vector3(4, 2.2, 12)],
	[Vector3(10, 2.65, 18), Vector3(14, 2.4, 22)],
	[Vector3(2, 2.65, 9.5), Vector3(5, 2.2, 3)],
	[Vector3(16, 2.65, 21), Vector3(7, 3, 5)],
	[Vector3(7, 2.65, 16), Vector3(3, 2, 12)],
]
const DETAILS := [
	[Vector3(11, 12.8, 34), Vector3(6.5, 8.6, 25)],
	[Vector3(31, 5, 28), Vector3(20, 3.5, 18)],
	[Vector3(20, 6, 34), Vector3(12, 5, 25)],
	[Vector3(24, 10, 33), Vector3(12, 8, 22)],
	[Vector3(6, 16, 35), Vector3(14, 9, 23)],
	[Vector3(22, 10, 30), Vector3(16, 8, 20)],
]

class Stage extends "res://reviews/city_buildings/viewer.gd":
	func _ready() -> void:
		set_process_unhandled_input(false)
		structures = preload("res://addons/structures/structures_world.gd").new()
		add_child(structures)
		if not structures.prepare(): return
		preload("res://addons/structures/pack_registry.gd").register(structures)
		preload("res://addons/structures/furniture_catalog.gd").register(structures)
		preload("res://addons/structures/storage_catalog.gd").register(structures)
		preload("res://addons/structures/door_catalog.gd").register_all(structures)
		preload("res://addons/structures/window_catalog.gd").register(structures)
		empty = structures.capture_storage_snapshot()
		lighting()
		camera = Camera3D.new()
		camera.near = .04
		camera.far = 250
		add_child(camera)
		camera.current = true
		ready_ok = not empty.is_empty()

var images := 0
var manifest := {}

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.has("--isolated-render") or not args.has("--temporary"):
		quit(2)
		return
	for arg in args:
		if arg.begins_with("--check-evidence-dir="): output = arg.get_slice("=", 1)
		if arg.ends_with("-views"): images = 4
	var uid_path := "res://tests/city_redesign.gd.uid"
	if not FileAccess.file_exists(uid_path):
		FileAccess.open(uid_path, FileAccess.WRITE).store_line(ResourceUID.id_to_text(ResourceUID.create_id()))
	FileAccess.open(output.path_join(".retain"), FileAccess.WRITE).store_line("Current building review pending")
	for mode in ["--city-block-control", "--city-block-stock", "--city-block-draft", "--city-block",
			"--city-finish-b5-control", "--city-finish-b6-draft", "--city-finish-b6",
			"--city-finish-travertine",
			"--city-finish-noise", "--city-finish-previous", "--city-finish-stock", "--city-finish-draft", "--city-finish"]:
		if args.has(mode):
			var script_path := "res://reviews/city_buildings/atrium/construction/native_review.gd"
			if not FileAccess.file_exists(script_path+".uid"):
				FileAccess.open(script_path+".uid", FileAccess.WRITE).store_line(ResourceUID.id_to_text(ResourceUID.create_id()))
			var study:RefCounted = load(script_path).new()
			await study.run(self, mode)
			print("CITY_REDESIGN checks=", checks, " failures=", failures)
			quit(0 if failures == 0 else 1)
			return
	for mode in ["--city-object-noise", "--city-object-before", "--city-object-draft", "--city-object"]:
		if args.has(mode):
			await atrium(mode == "--city-object-draft", true, false, mode)
			return
	if args.has("--city-study-control") or args.has("--city-study") or args.has("--city-study-draft"):
		await atrium(args.has("--city-study-draft"), true, args.has("--city-study-control"))
		return
	if args.has("--city-entrance") or args.has("--city-entrance-draft"):
		await atrium(args.has("--city-entrance-draft"))
		return
	viewer = Stage.new()
	root.add_child(viewer)
	check(viewer.ready_ok and not root.use_occlusion_culling, "isolated architecture stage, occlusion disabled")
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	if viewer.ready_ok and args.has("--city-neighbours"):
		for id:String in NEIGHBOURS:
			await photograph_neighbour(id)
	elif viewer.ready_ok:
		for i in City.IDS.size():
			await inspect(i)
	var report := {"revision":"E2" if args.has("--city-neighbours") else "R1", "buildings":metrics, "images":manifest,
		"checks":checks, "failures":failures, "viewport":root.size, "gpu":RenderingServer.get_video_adapter_name(),
		"peak_static":OS.get_static_memory_peak_usage()}
	FileAccess.open(output.path_join("review.json"), FileAccess.WRITE).store_string(JSON.stringify(report, "  "))
	viewer.free()
	await process_frame
	print("CITY_REDESIGN checks=", checks, " failures=", failures)
	quit(0 if failures == 0 else 1)

func photograph_neighbour(id:String) -> void:
	var asset:Resource = E2.asset(id)
	var world:Node3D = viewer.structures
	var blocks:Node3D = world.blocks
	var views:Array = NEIGHBOURS[id]
	var offset := Vector3i(0, 1 - int(asset.get_meta("site_surface_offset", 1)), 0)
	check(world.restore_storage_snapshot(viewer.empty), id + " stage reset")
	var placer:RefCounted = ClassDB.instantiate("NativePrefabPlacement")
	blocks.set_focus(views[1])
	blocks.set_collision_radius(80)
	var result:Dictionary = placer.place(blocks, asset, offset, 0, world.model_collections(), [])
	check(result.get("ok", false), id + " publication " + str(result.get("reason", "")))
	if not result.get("ok", false): return
	blocks.flush_bakes()
	world.set_model_focus(views[1])
	var stats:Dictionary = blocks.stats()
	check(stats.cells == asset.get_cell_count() and stats.appearance_layers == 8, id + " cells and textures")
	var entry:Vector3 = views[3]
	for j in 2:
		viewer.camera.position = views[0] if j == 0 else entry + Vector3(-3.5, 1.65, 10)
		viewer.camera.fov = views[2] if j == 0 else 47
		viewer.camera.look_at(views[1] if j == 0 else entry + Vector3(0, 2.9, 0))
		for frame in 20: await RenderingServer.frame_post_draw
		capture(id + "_" + SHOTS[j] + ".jpg")
	var path := "res://addons/structures/prefabs/expansion_" + id + "_e2.tres"
	metrics.append({"id":id, "sha256":FileAccess.get_sha256(path), "models":asset.get_model_attachments().size(), "stats":stats})

func inspect(i:int) -> void:
	var id:String = City.IDS[i]
	var world:Node3D = viewer.structures
	var blocks:Node3D = world.blocks
	var path:String = "res://addons/structures/prefabs/city_" + id + ".tres"
	var reference:Resource = load(path)
	var asset:Resource = City.asset(i)
	check(asset != null and not asset.get_meta("review_only"), id + " revision")
	if asset == null: return
	viewer.asset = asset
	var inherited:Array = reference.get_model_attachments()
	check(inherited == asset.get_model_attachments().slice(0, inherited.size()), id + " original attachment identities and transforms")
	var same := true
	for turn in 4:
		same = same and reference.placement_bounds(Vector3i.ZERO, turn) == asset.placement_bounds(Vector3i.ZERO, turn)
		same = same and reference.foundation_samples(Vector3i.ZERO, turn, 1) == asset.foundation_samples(Vector3i.ZERO, turn, 1)
	check(same, id + " bounds and foundations, four rotations")
	check(world.restore_storage_snapshot(viewer.empty), id + " stage reset")
	var placer:RefCounted = ClassDB.instantiate("NativePrefabPlacement")
	var center:Vector3 = asset.get_bounds().get_center()
	blocks.set_focus(center)
	blocks.set_collision_radius(80)
	var start := Time.get_ticks_usec()
	var result:Dictionary = placer.place(blocks, asset, Vector3i.ZERO, 0, world.model_collections(), [])
	var placed := Time.get_ticks_usec()
	check(result.get("ok", false), id + " native placement " + str(result.get("reason", "")))
	if not result.get("ok", false): return
	blocks.flush_bakes()
	world.set_model_focus(center)
	var finished := Time.get_ticks_usec()
	var stats:Dictionary = blocks.stats()
	check(stats.cells == asset.get_cell_count() and stats.dirty_chunks == 0 and stats.worker_jobs == 0, id + " complete publication")
	var row := {"id":id, "sha256":FileAccess.get_sha256(path), "models":asset.get_model_attachments().size(),
		"placement_us":placed-start, "bake_us":finished-placed, "stats":stats, "samples":[]}
	var entrance:Vector3 = asset.get_meta("site_entrance")
	var views := [EXTERIORS[i], [entrance + Vector3(2, 1.65, 12), entrance + Vector3(0, 3.7, 0), 51.0],
		[INTERIORS[i][0], INTERIORS[i][1], 68.0], [DETAILS[i][0], DETAILS[i][1], 40.0]]
	for j in views.size():
		var camera:Camera3D = viewer.camera
		camera.position = views[j][0]
		camera.fov = views[j][2]
		camera.look_at(views[j][1])
		for warm in 12: await RenderingServer.frame_post_draw
		row.samples.append(await measure())
		if j < images:
			capture(id + "_" + SHOTS[j] + ".jpg")
	var snapshot:PackedByteArray = world.capture_storage_snapshot()
	row.snapshot_bytes = snapshot.size()
	var records:PackedInt32Array = asset.get_records()
	var top := 0
	var styled := 0
	for k in range(0, records.size(), 4):
		if records[k+1] > records[top+1]: top = k
		if blocks.decode_block(records[k+3]).get("appearance", -1) >= 0: styled += 1
	row.styled = styled
	check(styled == 0, id + " original material coverage")
	var edit := records.slice(top, top+4)
	edit[3] = 0
	check(blocks.set_cells(edit) and blocks.stats().cells == stats.cells-1, id + " local roof edit")
	check(world.restore_storage_snapshot(snapshot) and world.capture_storage_snapshot() == snapshot, id + " exact restoration")
	blocks.flush_bakes()
	for frame in 6: await physics_frame
	check_roof_seams(i)
	viewer.hinges = ClassDB.instantiate("NativeHingedDoors")
	viewer.toggle_doors()
	var doors:Node3D = world.model(preload("res://addons/structures/door_catalog.gd").KEY)
	var opened := 0
	for key in doors.get_ids():
		if viewer.hinges.is_open(key): opened += 1
	check(opened > 0 and opened == doors.get_ids().size(), id + " opens %d doors" % opened)
	row.doors = opened
	metrics.append(row)

func measure() -> Dictionary:
	var rid := root.get_viewport_rid()
	var cpu := []
	var gpu := []
	var intervals := []
	var last := Time.get_ticks_usec()
	for frame in 24:
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		intervals.append(now-last)
		last = now
		cpu.append(snappedf(RenderingServer.viewport_get_measured_render_time_cpu(rid), .001))
		gpu.append(snappedf(RenderingServer.viewport_get_measured_render_time_gpu(rid), .001))
	return {"cpu_ms":cpu, "gpu_ms":gpu, "interval_us":intervals,
		"draws":Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		"primitives":Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
		"textures":Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED),
		"buffers":Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED),
		"static":OS.get_static_memory_usage(), "objects":Performance.get_monitor(Performance.OBJECT_COUNT)}

func atrium(draft:bool, study:bool=false, control:bool=false, mode:String="") -> void:
	var folder := "res://reviews/city_buildings/atrium/"
	var revision := study and not control
	var fittings := mode in ["--city-object", "--city-object-draft"]
	if revision: folder += "detail/"
	var sources := ["stage.gd", "surface.gdshader", "glass.gdshader"]
	if revision: sources.append("foliage.gdshader")
	if fittings: sources.append_array(["../joinery/interior.gd", "../joinery/finish.gdshader"])
	for source in sources:
		var uid:String = folder + source + ".uid"
		if not FileAccess.file_exists(uid):
			FileAccess.open(uid, FileAccess.WRITE).store_line(ResourceUID.id_to_text(ResourceUID.create_id()))
	var baseline := OS.get_static_memory_usage()
	var before := Performance.get_monitor(Performance.OBJECT_COUNT)
	var start := Time.get_ticks_usec()
	var scene_path := "res://reviews/city_buildings/atrium/joinery/atrium.tscn" if fittings else folder+"atrium.tscn"
	var scene:PackedScene = load(scene_path)
	if scene == null:
		quit(1)
		return
	viewer = scene.instantiate()
	root.add_child(viewer)
	var setup := Time.get_ticks_usec() - start
	check(viewer.get("valid") == true and viewer.get("maps").size() == (14 if revision else 4), "valid batches and original finishes")
	check(not root.use_occlusion_culling, "occlusion off")
	if fittings:
		check(viewer.has_node("Joinery") and viewer.get_node("Joinery").get("valid") == true, "custom meshes and materials")
	var camera := Camera3D.new()
	camera.near = .035
	camera.far = 140
	viewer.add_child(camera)
	camera.current = true
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	var poses := [
		["entrance", Vector3(2.1, 1.65, 15.92), Vector3(-2.01, 3.62, 0), 31.0],
		["reception", Vector3(.735, 1.53, -.102), Vector3(-.953, 1.57, -5.8), 49.0]]
	if study:
		poses.append(["counter", Vector3(.74, 1.52, -3.64), Vector3(-1.248, 1.082, -5.394), 35.0])
	if not mode.is_empty():
		poses = [poses[1],
			["door", Vector3(.892,1.55,-5.012), Vector3(.044,1.204,-7.621), 54.0],
			["lever", Vector3(-.611,1.229,-6.817), Vector3(-.165,1.135,-7.598), 38.0],
			["corridor", Vector3(1.225,1.57,-5.597), Vector3(4.374,1.229,-9.41), 50.0],
			["cabinet", Vector3(-1.375,1.126,-5.955), Vector3(-1.59,1.077,-7.933), 55.0],
			["shelves", Vector3(-2.836,1.561,-7.551), Vector3(-2.522,1.218,-9.48), 53.0],
			["binders", Vector3(-2.944,1.61,-8.79), Vector3(-2.691,1.442,-9.402), 39.0]]
	for pose in poses:
		camera.position = pose[1]
		camera.fov = pose[3]
		camera.look_at(pose[2])
		for warm in 48: await RenderingServer.frame_post_draw
		metrics.append({"pose":pose, "cost":await measure()})
		if mode == "--city-object-noise" or (mode == "--city-object-before" and pose[0] == "reception"):
			continue
		if not control or pose[0] == "counter":
			capture(pose[0]+".jpg", 160 if draft or control else 480)
	var expected := 1 if control else poses.size()
	if mode == "--city-object-noise": expected = 0
	if mode == "--city-object-before": expected -= 1
	check(metrics.size() == poses.size() and manifest.size() == expected, "all study views")
	var hashes := {}
	if fittings: sources.append_array(["../joinery/assets.tfmesh", "../joinery/provenance.json"])
	for file in sources + ["provenance.json"]:
		hashes[file] = FileAccess.get_sha256(folder+file)
	hashes["atrium.tscn"] = FileAccess.get_sha256(scene_path)
	var report := {"revision":"B2" if revision else "B gallery fixture", "scene":hashes, "samples":metrics, "images":manifest,
		"checks":checks, "failures":failures, "viewport":root.size, "gpu":RenderingServer.get_video_adapter_name(),
		"parts":viewer.parts, "batches":viewer.batches, "setup_us":setup, "peak_static":OS.get_static_memory_peak_usage(),
		"static_delta":OS.get_static_memory_usage()-baseline, "object_delta":Performance.get_monitor(Performance.OBJECT_COUNT)-before}
	if fittings:
		report.revision = "B3"
		report.joinery = viewer.get_node("Joinery").get("stats")
	FileAccess.open(output.path_join("review.json"), FileAccess.WRITE).store_string(JSON.stringify(report, "  "))
	viewer.free()
	scene = null
	for drain in 8: await RenderingServer.frame_post_draw
	print("CITY_REDESIGN checks=", checks, " failures=", failures)
	quit(0 if failures == 0 else 1)

func capture(filename:String, kib:int = 160) -> void:
	var pic:Image = root.get_texture().get_image()
	if kib == 160: pic.resize(1280, 720, Image.INTERPOLATE_LANCZOS)
	var bytes := PackedByteArray()
	for quality in ([.91, .86, .8, .74, .65, .55] if kib == 160 else [.97, .94, .91, .88, .84, .78]):
		bytes = pic.save_jpg_to_buffer(quality)
		if bytes.size() <= kib * 1024: break
	if bytes.is_empty() or bytes.size() > kib * 1024:
		check(false, "image budget " + filename)
		return
	var path := output.path_join(filename)
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_buffer(bytes)
	file.close()
	manifest[filename] = FileAccess.get_sha256(path)
