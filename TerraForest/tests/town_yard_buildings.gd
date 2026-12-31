# SPDX-License-Identifier: 0BSD
extends "res://tests/town_and_yard.gd"
## Review a single finish at a time on the actual furnished catalogue.
## No settings, prefab files, persistent texture resources or user worlds are edited.
const E2 = preload("res://addons/structures/expansion_catalog.gd")
const City = preload("res://addons/structures/city_catalog.gd")
const Stage = preload("res://tests/city_redesign.gd").Stage
const IDS := ["church_c1", "cottage_a2", "town_hall_t1", "warehouse_w1",
	"shop_b2", "house_c1", "school_s2", "factory_f1"]
const KEYS := ["fieldstone", "tarred_pine", "granite_setts", "corrugated_iron",
	"kiln_tile", "oak_parquet", "linoleum", "tread_plate"]
# Spare appearance channels except for warehouse zinc, which is already the
# native metal roof material. In the town hall 7 is in use, but 0 is free.
const CHANNELS := [7, 7, 0, 5, 7, 7, 7, 5]
# Additional warehouse close-ups for the single-building run. Show how
# the flutes terminate at the eaves and meet the opposed roof slope.
const ROOF := [
	[Vector3(30.7, 12.9, 34.1), Vector3(23.1, 8.44, 27.65), 46],
	[Vector3(23.82, 14.45, 28.5), Vector3(22.45, 11.46, 25.9), 60],
]
const ANGLES := [
	[[Vector3(20, 3.2, 57), Vector3(6, 10.1, 31), 46], [Vector3(7.85, 2.64, 38.2), Vector3(8.15, 2.57, 34.8), 49]],
	[[Vector3(10, 3.5, 20.25), Vector3(0, 5.16, 1), 40], [Vector3(-2.85, 3.2, 9.6), Vector3(-1.3, 3.52, 5.7), 46]],
	[[Vector3(16, 3.4, 33), Vector3(11.9, 2.48, 22.7), 54], [Vector3(13.45, 2.62, 26.65), Vector3(12.1, 1, 23.8), 53]],
	[[Vector3(42, 19.8, 56), Vector3(13.5, 6, 16), 40], [Vector3(29, 13.8, 27.1), Vector3(24.45, 8.95, 25.9), 38]],
	[[Vector3(-7.3, 2.55, 22.7), Vector3(0.3, 5.58, 8.3), 48], [Vector3(3.65, 2.72, 12.15), Vector3(2.12, 2.09, 8.98), 45]],
	[[Vector3(0.45, 2.65, 6.63), Vector3(2.16, 1.65, 1.1), 66], [Vector3(0.35, 2.53, 5.38), Vector3(1.13, 1.05, 3.16), 53]],
	[[Vector3(11.73, 2.65, 7.65), Vector3(15.65, 1.55, 3.0), 67], [Vector3(17.92, 2.48, 7.4), Vector3(17.52, 1.0, 5.33), 54]],
	[[Vector3(12.08, 2.65, 26.38), Vector3(13.76, 1.86, 18.28), 63], [Vector3(11.58, 2.56, 23.94), Vector3(13.1, 1.04, 21.97), 50]],
]
var viewer: Node3D
var scout := false
var native_pack := false
var focus_index := -1
var layers: Array[Image] = []
var trees: Mesh
var shrub: Mesh
var grass: Mesh
var scenery: Node3D

func forest() -> void:
	var src := preload("res://addons/vegetation/source.gd").new()
	if not check(src.open(), "spruce source"):
		return
	trees = src.mesh([src.material("res://addons/vegetation/bark.gdshader", 0),
		src.material("res://addons/vegetation/surface.gdshader", 1)])
	shrub = preload("res://addons/world_ecosystem/woodland_mesh.gd").build(8, false)
	grass = preload("res://addons/world_ecosystem/woodland_mesh.gd").build(2, false)
	for mesh in [shrub, grass]:
		mesh.surface_get_material(0).set_shader_parameter("wind_strength", 0.0)

func populate(mesh: Mesh, transforms: Array[Transform3D]) -> void:
	var instances := MultiMesh.new()
	instances.transform_format = MultiMesh.TRANSFORM_3D
	instances.use_custom_data = true
	instances.mesh = mesh
	instances.instance_count = transforms.size()
	for i in transforms.size():
		instances.set_instance_transform(i, transforms[i])
		instances.set_instance_custom_data(i, Color(0.42, 0, 0, 0))
	var node := MultiMeshInstance3D.new()
	node.multimesh = instances
	scenery.add_child(node)

func transform_at(at: Vector3, size: float, angle: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, angle).scaled(Vector3.ONE * size), at)

func setting(i: int, bounds: AABB) -> void:
	if scenery != null:
		scenery.free()
	scenery = Node3D.new()
	viewer.add_child(scenery)
	var industrial := i in [2, 3, 4, 7]
	var ground := "gravel" if industrial else "grass"
	var img := Image.new()
	var path := "res://addons/volumetric_terrain/terrain_textures/" + ground + "_albedo.trtex"
	check(img.load_png_from_buffer(FileAccess.get_file_as_bytes(path)) == OK, "ground texture")
	img.generate_mipmaps()
	for child in viewer.get_children():
		if child is MeshInstance3D and child.mesh is PlaneMesh:
			var mat: StandardMaterial3D = child.mesh.material
			mat.albedo_texture = ImageTexture.create_from_image(img)
			mat.albedo_color = Color("a89e91") if industrial else Color("878876")
			mat.uv1_scale = Vector3(42, 42, 1)
			mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		if child is WorldEnvironment:
			var env: Environment = child.environment
			env.background_mode = Environment.BG_SKY
			env.sky = Sky.new()
			var sky_mat := ProceduralSkyMaterial.new()
			sky_mat.sky_top_color = Color("536683")
			sky_mat.sky_horizon_color = Color("d7d3c9")
			env.sky.sky_material = sky_mat
			env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			env.ambient_light_color = Color("dce5ef")
			env.ambient_light_energy = 0.32 if i < 5 else 0.52
			env.ssao_radius = 0.62
			env.ssao_intensity = 3.0
			env.ssao_power = 1.8
			env.ssao_light_affect = 0.48
			env.tonemap_exposure = 0.89 if i < 5 else 0.96
			env.adjustment_enabled = true
			env.adjustment_saturation = 0.9
			env.adjustment_contrast = 1.065
			env.fog_enabled = true
			env.fog_density = 0.00062 if i < 5 else 0.00015
			env.fog_light_color = Color("afbcc4")
		if child is DirectionalLight3D:
			sun = child
			sun.rotation_degrees = Vector3(-29, 32 if i in [0, 3, 4, 5] else -35, 0)
			if i == 6:
				sun.rotation_degrees = Vector3(-26, 155, 0)
			sun.light_energy = 1.31
			sun.light_color = Color("ffe9c9")
			sun.light_angular_distance = 0.9
			sun.directional_shadow_max_distance = 95 if i in [0, 3] else 54
	var rng := RandomNumberGenerator.new()
	rng.seed = 73485 + i
	var grove: Array[Transform3D] = []
	var bushes: Array[Transform3D] = []
	var clumps: Array[Transform3D] = []
	for n in 96:
		var a := PI * (0.36 + 1.28 * n / 95.0)
		var d := Vector3(sin(a), 0, cos(a))
		var p := bounds.get_center() + d * (bounds.size.length() * 0.54 + rng.randf_range(3, 18))
		p.y = 0.92
		grove.append(transform_at(p, rng.randf_range(0.64, 1.24), rng.randf_range(-PI, PI)))
	populate(trees, grove)
	for n in 70:
		var side := -1 if n % 2 == 0 else 1
		var x := bounds.position.x if side == -1 else bounds.end.x
		var point := Vector3(x + side * rng.randf_range(0.45, 4.8), 0.94, rng.randf_range(bounds.position.z, bounds.end.z))
		bushes.append(transform_at(point, rng.randf_range(0.67, 1.9), rng.randf_range(-PI, PI)))
		for j in 6:
			clumps.append(transform_at(point + Vector3(rng.randf_range(-0.4, 0.4), 0, rng.randf_range(-1, 1)),
				rng.randf_range(0.6, 1.5), rng.randf_range(-PI, PI)))
	if i in [0, 1]:
		var entrance := 6.5 if i == 0 else 0.5
		var threshold := 35.0 if i == 0 else 6.0
		for j in 340:
			var side := 1 if j % 2 else -1
			var distance := rng.randf_range(2.25, 6.9)
			var at := Vector3(entrance + side * distance, 0.94, threshold + rng.randf_range(0.12, 3.5))
			if i == 0 and distance < 3.7:
				continue
			clumps.append(transform_at(at, rng.randf_range(0.3, 1.25), rng.randf_range(-PI, PI)))
			if j % 13 == 0 and distance > 3.25:
				bushes.append(transform_at(at, rng.randf_range(0.58, 1.44), rng.randf_range(-PI, PI)))
	populate(shrub, bushes)
	populate(grass, clumps)

func selected(i: int, p: Vector3i, part: Dictionary) -> bool:
	match i:
		0: return part.appearance == 2 and p.y > 0 and part.shape == 1
		1: return part.appearance == 0
		2: return part.appearance == 2 and p.y == 0 and p.z >= 21
		3: return part.appearance == 5 and p.y >= 6
		4: return part.appearance == 0 and p.y in [1, 2] and p.z >= 0
		5: return part.appearance == 3 and p.y == 0 and part.shape == 8
		6: return part.appearance == 2 and p.y == 0 and p.x >= 11 and p.x <= 19 and p.z >= 1 and p.z <= 7
		7: return p.y == 0 and p.x >= 11 and p.x <= 15 and p.z >= 11 and p.z <= 24
	return false

func shared_material() -> ShaderMaterial:
	for child in blocks.get_children():
		if child is MeshInstance3D and child.mesh != null and child.mesh.get_surface_count():
			return child.mesh.surface_get_material(0)
	return null

func upload(i: int, material: ShaderMaterial, original: Texture2DArray) -> Texture2DArray:
	var sources: Array[Image] = []
	for n in 8:
		if n == CHANNELS[i]:
			sources.append(layers[i])
		else:
			sources.append(original.get_layer_data(n))
	var active := Texture2DArray.new()
	if not check(active.create_from_images(sources) == OK, "native appearance format " + KEYS[i]):
		return null
	material.set_shader_parameter("appearances", active)
	for n in 8:
		check(active.get_layer_data(n).get_data() == sources[n].get_data(), "GPU layer %d in %s" % [n, KEYS[i]])
	return active

func preview(label: String, image: Image) -> void:
	image.resize(640, 360, Image.INTERPOLATE_LANCZOS)
	for quality in [0.83, 0.73, 0.6, 0.48, 0.35, 0.2]:
		var data := image.save_jpg_to_buffer(quality)
		if data.size() <= 48 * 1024:
			FileAccess.open(output.path_join(label + ".jpg"), FileAccess.WRITE).store_buffer(data)
			report.images[label] = {"size": data.size(), "sha256": digest(data)}
			return
	check(false, "layout image size")

func photograph(i: int, mode: String, row: Dictionary) -> void:
	var shots := {}
	for k in 2:
		var frame: Array = ROOF[k] if focus_index == 3 else ANGLES[i][k]
		camera.position = frame[0]
		camera.fov = frame[2]
		camera.look_at(frame[1])
		viewer.structures.set_model_focus(camera.position)
		var view := "scene" if k == 0 else "detail"
		var label: String = KEYS[i] + "_" + view + "_" + mode
		if scout:
			for warm in 12:
				await RenderingServer.frame_post_draw
			preview(label, root.get_texture().get_image())
			continue
		var sample := await measure()
		var image := root.get_texture().get_image()
		sample.sha256 = digest(image.get_data())
		sample.camera = str(frame)
		shots[view] = sample
		if mode != "noise":
			var baseline: Dictionary = row.noise[view]
			check((sample.sha256 == baseline.sha256) == (mode == "stock"), "pixel comparison " + label)
			if mode == "stock":
				check(sample.draws == baseline.draws and sample.primitives == baseline.primitives, "control work " + label)
			# Native verification compares raw frame hashes to the approved
			# gallery. Don't duplicate the historical JPEGs on disk.
			if not native_pack:
				capture(label, image)
	row[mode] = shots

func building(i: int) -> void:
	var name_id: String = IDS[i]
	var finish: int = CHANNELS[i]
	if native_pack:
		var pack = load("res://addons/structures/textures/town_and_yard/catalog.gd")
		var layer: int = pack.IDS.find(KEYS[i])
		if not check(layer >= 0, "approved layer " + KEYS[i]):
			return
		finish = pack.FIRST + layer
	var world: Node3D = viewer.structures
	var asset: Resource = City.asset(4) if i == 7 else E2.asset(name_id)
	var origin := Vector3i(0, 1 - int(asset.get_meta("site_surface_offset", 1)), 0)
	var bounds: AABB = asset.placement_bounds(origin, 0)
	if not check(world.restore_storage_snapshot(viewer.empty), "fresh stage " + name_id):
		return
	setting(i, bounds)
	blocks.set_focus(bounds.get_center())
	blocks.set_collision_radius(90)
	var placer: RefCounted = ClassDB.instantiate("NativePrefabPlacement")
	var result: Dictionary = placer.place(blocks, asset, origin, 0, world.model_collections(), [])
	if not check(result.get("ok", false), "place " + name_id + str(result.get("reason", ""))):
		return
	blocks.flush_bakes()
	world.set_model_focus(bounds.get_center())
	var records: PackedInt32Array = asset.get_records()
	var path: String = "res://addons/structures/prefabs/" + ("city_factory_f1" if i == 7 else "expansion_" + name_id + "_e2") + ".tres"
	var row := {"id": name_id, "source": path, "sha256": FileAccess.get_sha256(path), "origin": str(origin),
		"models": asset.get_model_attachments().size(), "baseline": blocks.stats(), "channel": finish}
	report.runs[KEYS[i]] = row
	print("STUDY ", name_id, " ", KEYS[i])
	check(row.baseline.cells == asset.get_cell_count() and blocks.get_texture_set() == "terraforest", "stock placement " + name_id)
	var snapshot: PackedByteArray = world.capture_storage_snapshot()
	var edits := PackedInt32Array()
	var revert := PackedInt32Array()
	var matched := 0
	var valid := true
	for k in range(0, records.size(), 4):
		var pos := Vector3i(records[k], records[k+1], records[k+2]) + origin
		var part: Dictionary = blocks.decode_block(records[k+3])
		if not selected(i, pos, part):
			# The warehouse also has zinc railings in the basement, outside both views.
			if part.appearance == finish and not (i == 3 and pos.y <= 1):
				valid = false
			continue
		matched += 1
		if part.appearance == finish:
			continue
		var word: int = blocks.encode_block(part.shape, part.rotation, part.material, finish)
		var updated: Dictionary = blocks.decode_block(word)
		valid = valid and updated.shape == part.shape and updated.rotation == part.rotation and updated.material == part.material and updated.appearance == finish
		edits.append_array(PackedInt32Array([pos.x, pos.y, pos.z, word]))
		revert.append_array(PackedInt32Array([pos.x, pos.y, pos.z, records[k+3]]))
	row.selected = matched
	if not check(matched > 0 and valid, "isolated appearance and physical identity " + name_id):
		return
	if not scout:
		await photograph(i, "noise", row)
		await photograph(i, "stock", row)
	var previous: Texture2DArray = shared_material().get_shader_parameter("appearances") if native_pack else null
	var start := Time.get_ticks_usec()
	if edits.size():
		check(blocks.set_cells(edits), "apply finish " + name_id)
		blocks.flush_bakes()
	var mat := shared_material()
	var prior: Texture2DArray = mat.get_shader_parameter("appearances")
	if not check(prior != null and prior.get_layers() == 8 and prior.get_width() == 512, "appearance array " + name_id):
		return
	var current: Texture2DArray = mat.get_shader_parameter("town_yard") if native_pack else upload(i, mat, prior)
	if not check(current != null, "finish loaded " + name_id):
		return
	row.switch_us = Time.get_ticks_usec() - start
	if native_pack:
		check(previous == prior and current.get_layers() == 7, "separate live array " + name_id)
		var mixed: PackedByteArray = world.capture_storage_snapshot()
		check(mixed != snapshot and world.restore_storage_snapshot(mixed) and world.capture_storage_snapshot() == mixed, "furnished reload " + name_id)
		blocks.flush_bakes()
		world.set_model_focus(bounds.get_center())
	row.candidate = blocks.stats()
	check(row.candidate.cells == row.baseline.cells and row.candidate.dirty_chunks == 0, "native coverage " + name_id)
	await photograph(i, "new", row)
	if not native_pack:
		mat.set_shader_parameter("appearances", prior)
	if revert.size():
		check(blocks.set_cells(revert), "restore finish " + name_id)
		blocks.flush_bakes()
	check(snapshot == world.capture_storage_snapshot() and mat.get_shader_parameter("appearances") == prior, "stock restored " + name_id)

func run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--check-evidence-dir="):
			output = arg.get_slice("=", 1)
		if arg.begins_with("--building-pair="):
			focus_index = arg.get_slice("=", 1).to_int()
	scout = args.has("--building-layout")
	native_pack = args.has("--building-native")
	if not args.has("--temporary") or not args.has("--isolated-render") or output.is_empty() or not (native_pack or scout or args.has("--building-pairs") or focus_index in range(8)):
		quit(2)
		return
	var uid := "res://tests/town_yard_buildings.gd.uid"
	if not FileAccess.file_exists(uid):
		FileAccess.open(uid, FileAccess.WRITE).store_line(ResourceUID.id_to_text(ResourceUID.create_id()))
	FileAccess.open(output.path_join(".retain"), FileAccess.WRITE).store_line("Town & Yard on buildings pending review")
	var pack: RefCounted = null if native_pack else load(PACK).new()
	for bank in ([] if native_pack else ["yard", "town"]):
		var tiles: Array[Image] = pack.load_layers(bank)
		check(tiles.size() == 4, "verified pack sources " + bank)
		for tile in tiles:
			# The established appearance array is 512 square, exactly mip 1 of the pack.
			tile.generate_mipmaps()
			var mip := Image.create_from_data(512, 512, true, Image.FORMAT_RGB8,
				tile.get_data().slice(tile.get_mipmap_offset(1)))
			layers.append(mip)
	camera.free()
	sun.free()
	viewer = Stage.new()
	root.add_child(viewer)
	camera = viewer.camera
	blocks = viewer.structures.blocks
	root.msaa_3d = Viewport.MSAA_4X
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	report.resolution = str(root.size)
	if check(viewer.ready_ok and not root.use_occlusion_culling and (native_pack or layers.size() == 8), "ready native catalogue"):
		forest()
		for i in IDS.size():
			if native_pack and KEYS[i] == "kiln_tile":
				continue
			if focus_index == -1 or focus_index == i:
				await building(i)
	if native_pack:
		check(report.images.is_empty() and report.runs.size() == 7, "seven approved native buildings")
	else:
		check(report.images.size() == (16 if scout else (4 if focus_index != -1 else 32)), "image count")
	report.checks = checks
	report.failures = failures
	FileAccess.open(output.path_join("review.json"), FileAccess.WRITE).store_string(JSON.stringify(report))
	viewer.free()
	await process_frame
	print("TOWN_BUILDINGS checks=", checks, " failures=", failures.size())
	quit(0 if failures.is_empty() else 1)
