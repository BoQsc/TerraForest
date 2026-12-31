# SPDX-License-Identifier: 0BSD
extends RefCounted
## Isolated construction check. All visible geometry belongs to StructuresWorld.
const DIR := "res://reviews/city_buildings/atrium/construction/"
const City = preload("res://addons/structures/city_catalog.gd")
const Door = preload("res://addons/structures/door_catalog.gd")
const Packs = preload("res://addons/structures/pack_registry.gd")
const NEW_DOOR := "architecture/office_door/v1"
const CASE := "packs/office/files/v1"
const POSES := [
	["reception",Vector3(.735,1.53,-.102),Vector3(-.953,1.57,-5.8),49.0],
	["door",Vector3(1.13,1.55,-5.012),Vector3(.3,1.254,-7.95),53.0],
	["archive",Vector3(-2.942,1.45,-8.007),Vector3(-2.04,1.276,-9.843),56.0],
	["corridor",Vector3(1.225,1.57,-5.597),Vector3(4.874,1.229,-9.41),50.0]]
var test
var stage:Node3D
var world:Node3D
var blocks:Node3D
var camera:Camera3D
var report := {}
var control:bool
var stock:bool
var full:bool
var measurements_only:bool
const STONE_VIEWS := ["reception", "door"]
var stone:bool
var office:RefCounted

func run(suite, mode:String) -> void:
	test = suite
	control = mode=="--city-block-control"
	stock = mode in ["--city-block-stock", "--city-finish-stock"]
	stone = mode=="--city-finish-travertine"
	full = stone or mode in ["--city-block", "--city-finish-stock", "--city-finish-previous", "--city-finish", "--city-finish-b6"]
	measurements_only = mode in ["--city-finish-noise", "--city-finish-b5-control"]
	report = {"mode":mode,"gpu":RenderingServer.get_video_adapter_name(),"viewport":test.root.size}
	var start := OS.get_static_memory_usage()
	var objects := Performance.get_monitor(Performance.OBJECT_COUNT)
	stage = Node3D.new()
	test.root.add_child(stage)
	await verify()
	report.static_delta = OS.get_static_memory_usage()-start
	report.object_delta = Performance.get_monitor(Performance.OBJECT_COUNT)-objects
	report.peak_static = OS.get_static_memory_peak_usage()
	report.samples = test.metrics
	report.images = test.manifest
	report.failures = test.failures
	FileAccess.open(test.output.path_join("review.json"),FileAccess.WRITE).store_string(JSON.stringify(report,"  "))
	stage.free()
	office = null
	for tick in 8: await RenderingServer.frame_post_draw

func verify() -> void:
	var start := Time.get_ticks_usec()
	world = preload("res://addons/structures/structures_world.gd").new()
	stage.add_child(world)
	test.check(world.prepare() and not test.root.use_occlusion_culling,"native structures, occlusion disabled")
	if test.failures: return
	blocks = world.blocks
	test.check(not Packs.register(world).is_empty(),"base pack registry")
	preload("res://addons/structures/furniture_catalog.gd").register(world)
	preload("res://addons/structures/storage_catalog.gd").register(world)
	preload("res://addons/structures/window_catalog.gd").register(world)
	if control:
		Door.register_all(world)
	else:
		var script_path := DIR+"office_catalog.gd"
		if not FileAccess.file_exists(script_path+".uid"):
			FileAccess.open(script_path+".uid", FileAccess.WRITE).store_line(ResourceUID.id_to_text(ResourceUID.create_id()))
		office = load(script_path).new()
		var selection:String = "terraforest" if stock else office.TILE_ID
		if report.mode in ["--city-finish-draft", "--city-finish", "--city-finish-b5-control"]:
			selection = office.MAINTAINED_ID
		if report.mode in ["--city-finish-b6-draft", "--city-finish-b6"]:
			selection = office.CLINICAL_ID
		if stone: selection = office.STONE_ID
		test.check(office.register(world,selection),"pack validation, textured assets, collisions and hinged leaf")
		if test.failures: return
		report.pack = office.summary
		if stone:
			test.check(report.pack.hashes.has(office.STONE[0]) and not report.pack.hashes.has(office.CLINICAL[0]),
				"standalone travertine layer without the B6 wall texture")
		if selection in [office.CLINICAL_ID, office.STONE_ID]:
			test.check(blocks.get_texture_set()==selection and office.textures.has(office.DOOR_SKIN)
				and office.materials.veneer.albedo_texture==office.textures[office.DOOR_SKIN]
				and office.textures[office.DOOR_SKIN].get_width()==1024,
				"clinical block palette and dedicated laminate on the hinged leaf")
	var asset:Resource = City.asset(3) if control else load(DIR+"atrium.tres")
	if asset==null:
		test.check(false,"native resource")
		return
	var initial:PackedByteArray = world.capture_storage_snapshot()
	test.check(not initial.is_empty() and asset.is_class("NativeBlockPrefab"),"native prefab and empty snapshot")
	report.setup_us = Time.get_ticks_usec()-start
	report.source_sha256 = FileAccess.get_sha256(asset.resource_path)
	report.texture_set = blocks.get_texture_set()
	var center:Vector3 = asset.get_bounds().get_center()
	blocks.set_focus(center)
	blocks.set_collision_radius(80)
	var placer:RefCounted = ClassDB.instantiate("NativePrefabPlacement")
	if not control:
		var recipes:Dictionary = Packs.recipes()
		recipes[NEW_DOOR] = preload("res://addons/structures/object_catalog.gd").recipe(world.object_definitions[NEW_DOOR].recipe)
		report.recipe = placer.compile_costs(asset,recipes)
		test.check(report.recipe.get("ok",false),"native material and attachment recipe")
	var begin := Time.get_ticks_usec()
	var result:Dictionary = placer.place(blocks,asset,Vector3i.ZERO,0,world.model_collections(),[])
	report.place_us = Time.get_ticks_usec()-begin
	test.check(result.get("ok",false),"native transaction "+str(result.get("reason","")))
	if test.failures: return
	var placed := Time.get_ticks_usec()
	blocks.flush_bakes()
	world.set_model_focus(center)
	report.bake_us = Time.get_ticks_usec()-placed
	report.blocks = blocks.stats()
	report.attachments = asset.get_model_attachments().size()
	test.check(report.blocks.cells==asset.get_cell_count() and report.blocks.dirty_chunks==0 and report.blocks.worker_jobs==0,"published complete prefab")
	var snap:PackedByteArray = world.capture_storage_snapshot()
	report.snapshot_bytes = snap.size()
	report.snapshot_sha256 = snap.hex_encode().sha256_text()
	var shelf:Node3D = world.model("furniture/shelf/v1" if control else CASE)
	var leaves:Node3D = world.model(Door.KEY if control else NEW_DOOR)
	test.check(not shelf.get_ids().is_empty() and not leaves.get_ids().is_empty(),"native shelves and door placements")
	if test.failures: return
	var def:Dictionary = world.object_definitions[Door.KEY if control else NEW_DOOR]
	var pivot:Array = def.behavior.pivot
	var hinges:RefCounted = ClassDB.instantiate("NativeHingedDoors")
	test.check(hinges.configure(def.bounds,Vector3(pivot[0],pivot[1],pivot[2]),def.behavior.opening_degrees),"configured hinge")
	lighting()
	camera = Camera3D.new()
	camera.near = .035
	camera.far = 140
	stage.add_child(camera)
	camera.current = true
	RenderingServer.viewport_set_measure_render_time(test.root.get_viewport_rid(),true)
	for pose in POSES: await view(pose)
	if report.mode.begins_with("--city-finish"):
		var view_count := STONE_VIEWS.size() if stone else POSES.size()
		test.check(test.manifest.size()==(0 if measurements_only else view_count),"all material comparison frames")
	report.collision = blocks.collision_stats()
	var ids:PackedInt64Array = leaves.get_ids()
	var who:int = ids[0]
	if not control:
		for id in ids:
			var pose:PackedFloat32Array = leaves.get_instance(id)
			if absf(pose[3]-.5)<.001 and absf(pose[11]+7.969)<.001: who = id
		test.check(leaves.get_ids().size()==6 and is_equal_approx(leaves.get_instance(who)[3],.5),"archive leaf, four corridor leaves and front door")
	var closed:PackedFloat32Array = leaves.get_instance(who)
	var change := Time.get_ticks_usec()
	var opened:Dictionary = hinges.toggle(leaves,who,AABB())
	report.open_us = Time.get_ticks_usec()-change
	test.check(opened.get("open",false) and closed!=leaves.get_instance(who),"hinge opens independently "+str(opened.get("reason","")))
	var r:PackedInt32Array = asset.get_records()
	var cell:=Vector3i(r[0],r[1],r[2]) if control else Vector3i(1,0,-9)
	var original:int = blocks.get_cell(cell)
	var wall:=Vector3i(r[4],r[5],r[6]) if control else Vector3i(-1,2,-9)
	var wall_word:int = blocks.get_cell(wall)
	var probes:=PackedVector3Array([Vector3(1.5,.12,-8.08),Vector3(1.5,.86,-8.08),Vector3(1.5,.86,-8.91),Vector3(-.5,2.5,-8.5)])
	if not control:
		test.check(original==blocks.encode_block(3,2,2) and wall_word==blocks.encode_block(1,0,0),"stair and wall words")
		test.check(blocks.sample_solid(probes)==PackedByteArray([1,0,1,1]),"native tread and partition solids")
	var take:PackedInt64Array = shelf.get_ids().slice(0,1)
	if not control:
		for id in shelf.get_ids():
			if shelf.get_instance(id)[3]>0: take = PackedInt64Array([id])
	var remaining:int = shelf.get_ids().size()-1
	change = Time.get_ticks_usec()
	test.check(blocks.set_cells(PackedInt32Array([cell.x,cell.y,cell.z,0,wall.x,wall.y,wall.z,0])),"remove two independent structure cells")
	shelf.remove_instances(take)
	blocks.flush_bakes()
	report.edit_us = Time.get_ticks_usec()-change
	test.check(blocks.stats().cells==report.blocks.cells-2 and shelf.get_ids().size()==remaining and shelf.get_instance(take[0]).is_empty(),"shelf removal and local block count")
	if not control: test.check(blocks.sample_solid(probes)==PackedByteArray([0,0,0,0]),"removed geometry also loses collision")
	await view(["edit",POSES[1][1],POSES[1][2],POSES[1][3]])
	var shut:Dictionary = hinges.toggle(leaves,who,AABB())
	test.check(shut.get("ok",false) and not hinges.is_open(who) and leaves.get_instance(who)==closed,"hinge closes exactly")
	change = Time.get_ticks_usec()
	test.check(world.restore_storage_snapshot(snap),"native in-memory restoration")
	blocks.flush_bakes()
	world.set_model_focus(center)
	report.restore_us = Time.get_ticks_usec()-change
	test.check(world.capture_storage_snapshot()==snap and blocks.get_cell(cell)==original and blocks.get_cell(wall)==wall_word and shelf.get_ids().has(take[0]),"byte-exact prefab restoration")
	if not control: test.check(blocks.sample_solid(probes)==PackedByteArray([1,0,1,1]),"restored collision")
	test.check(world.restore_storage_snapshot(initial) and world.capture_storage_snapshot()==initial,"restore empty construction stage")

func view(pose:Array) -> void:
	camera.position = pose[1]
	camera.fov = pose[3]
	camera.look_at(pose[2])
	for i in 48: await RenderingServer.frame_post_draw
	test.metrics.append({"pose":pose,"cost":await test.measure()})
	if report.mode.begins_with("--city-finish"):
		if not measurements_only and pose[0]!="edit" and (not stone or pose[0] in STONE_VIEWS):
			test.capture(pose[0]+".jpg",480 if full else 160)
	elif not control and (not stock or pose[0]=="reception"):
		test.capture(pose[0]+".jpg",480 if full else 160)

func lighting() -> void:
	test.root.use_taa = true
	var sky := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = ProceduralSkyMaterial.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = .182
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.ssao_enabled = true
	env.ssao_radius = .44
	env.ssao_intensity = 3.2
	env.ssao_power = 2.2
	env.ssao_light_affect = .75
	env.tonemap_exposure = .937
	env.adjustment_enabled = true
	env.adjustment_saturation = .84
	env.adjustment_contrast = 1.095
	env.glow_enabled = true
	env.glow_intensity = .18
	sky.environment = env
	stage.add_child(sky)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-27,-34,0)
	sun.light_energy = 1.165
	sun.light_angular_distance = 1.28
	sun.light_color = Color("fff0d6")
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 42
	stage.add_child(sun)
	for p in [Vector3(-3.04,2.52,-6.1),Vector3(-1.22,2.53,-6.1),Vector3(-2,2.15,-9.15),Vector3(2.1,3.8,-7),Vector3(3.43,3.9,-11.6),Vector3(-2.31,5.63,-6.32),Vector3(1.1,4.2,-2.14)]:
		var light := OmniLight3D.new()
		light.position = p
		light.light_energy = 1.14 if p.z < -9.0 else .79
		light.omni_range = 4.77
		light.light_color = Color("ffead2")
		light.light_specular = .06
		light.shadow_enabled = p.z==-7 or p.z==-2.14
		stage.add_child(light)
