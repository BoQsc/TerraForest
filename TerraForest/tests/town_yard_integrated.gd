# SPDX-License-Identifier: 0BSD
extends "res://tests/town_and_yard.gd"
## Identical control workload before and after the word/renderer extension.

func samples(first: int) -> PackedInt32Array:
	var cells := PackedInt32Array()
	for x in range(-7, 7):
		var coating: int = first + (x + 7) / 2
		for y in range(-1, 3):
			var word: int = blocks.encode_block(1, 0, (x + 7) % 4, coating)
			cells.append_array(PackedInt32Array([x, y, -1, word]))
		for z in range(2):
			cells.append_array(PackedInt32Array([x, -1, z, blocks.encode_block(8, 0, 2, coating)]))
	return cells

func benchmark(label: String, start: int) -> void:
	var cells := samples(start)
	var empty: PackedByteArray = blocks.capture_snapshot()
	var row := {"cells": cells.size() / 4, "before": memory(), "bake_us": [], "save_us": []}
	var ok := true
	for i in 25:
		var begin := Time.get_ticks_usec()
		ok = blocks.set_cells(cells) and ok
		blocks.flush_bakes()
		var baked := Time.get_ticks_usec()
		var snap: PackedByteArray = blocks.capture_snapshot()
		var saved := Time.get_ticks_usec()
		row.bake_us.append(baked - begin)
		row.save_us.append(saved - baked)
		if i < 24:
			ok = blocks.restore_snapshot(empty) and ok
			blocks.flush_bakes()
		else:
			row.snapshot = digest(snap)
	check(ok, "repeated placement " + label)
	camera.size = 8.53
	camera.position = Vector3(-3.9, 4.65, 12.5)
	camera.look_at(Vector3(-0.2, 0.94, 0.55))
	row.stats = blocks.stats()
	row.render = await measure()
	var image := root.get_texture().get_image()
	row.frame = digest(image.get_data())
	row.after = memory()
	report.runs[label] = row
	if start == 8:
		capture("town_yard", image)
	check(blocks.restore_snapshot(empty), "reset " + label)
	blocks.flush_bakes()

func run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--check-evidence-dir="):
			output = arg.get_slice("=", 1)
	if output.is_empty() or not args.has("--temporary") or not args.has("--isolated-render"):
		quit(2)
		return
	var uid := "res://tests/town_yard_integrated.gd.uid"
	if not FileAccess.file_exists(uid):
		FileAccess.open(uid, FileAccess.WRITE).store_line(ResourceUID.id_to_text(ResourceUID.create_id()))
	FileAccess.open(output.path_join(".retain"), FileAccess.WRITE).store_line("Block integration controls")
	if not ClassDB.class_exists("NativeBlockWorld"):
		GDExtensionManager.load_extension("res://addons/structures/structures.gdextension")
	stage()
	blocks = ClassDB.instantiate("NativeBlockWorld")
	root.add_child(blocks)
	check(not root.use_occlusion_culling, "occlusion remains off")
	await benchmark("control_a", 0)
	await benchmark("control_b", 0)
	check(report.runs.control_a.frame == report.runs.control_b.frame, "control pixels")
	check(report.runs.control_a.snapshot == report.runs.control_b.snapshot, "control snapshot")
	if args.has("--ty-after"):
		await benchmark("town_yard", 8)
		await verify_integration()
	report.checks = checks
	report.failures = failures
	FileAccess.open(output.path_join("results.json"), FileAccess.WRITE).store_string(JSON.stringify(report))
	blocks.free()
	print("INTEGRATED checks=", checks, " failures=", failures.size())
	quit(0 if failures.is_empty() else 1)

func verify_integration() -> void:
	# Keep UI dependencies out of the matched block-only measurements.
	var palette = load("res://addons/structures/construction_palette.gd").new()
	root.gui_embed_subwindows = true
	root.add_child(palette)
	var assets: Array[Resource] = []
	palette.configure(assets)
	for item in palette.editor_controls:
		item.hide()
	var chosen := [-99]
	palette.selection_requested.connect(func(field: String, value: int):
		if field == "appearance":
			chosen[0] = value - 1)
	var menu: OptionButton = palette.appearance
	check(menu.get_popup().is_item_separator(9) and menu.item_count == 17, "separate pack after all legacy options")
	var colors: Array = load("res://addons/structures/shape_catalog.gd").APPEARANCES
	var records := PackedInt32Array()
	for id in 16:
		var index := menu.get_item_index(id)
		menu.select(index)
		menu.item_selected.emit(index)
		palette.synchronize(true, 1, 2, 0, -1, true, chosen[0])
		check(chosen[0] == id - 1 and menu.get_selected_id() == id and menu.get_item_text(index) == colors[id], "stable menu id %d" % id)
		if id >= 9:
			check(menu.get_item_icon(index) != null, "approved swatch %d" % id)
	# Top row has all four base textures plus six E2 finishes. Bottom row
	# has the last two E2 finishes and all seven Town & Yard finishes.
	for column in 19:
		var coating := -1 if column < 4 else column - 4
		var m := column if column < 4 else 2
		var start := column - 5 if column < 10 else column - 15
		for h in 2:
			var y := (2 if column < 10 else 0) + h
			records.append_array(PackedInt32Array([start, y, -1, blocks.encode_block(1, 0, m, coating)]))
	check(blocks.set_cells(records), "place all nineteen on one wall")
	blocks.flush_bakes()
	var saved: PackedByteArray = blocks.capture_snapshot()
	var shared: ShaderMaterial
	var codes := {}
	for child in blocks.get_children():
		if child is MeshInstance3D:
			var mat: ShaderMaterial = child.mesh.surface_get_material(0)
			if shared == null:
				shared = mat
			check(shared == mat and child.mesh.get_surface_count() == 1, "one shared native material")
			for uv: Vector2 in child.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2]:
				codes[int(uv.x)] = true
	check(codes.size() == 19, "render codes remain distinct")
	check(report.runs.control_b.stats.town_yard_layers == 0 and blocks.stats().town_yard_layers == 7, "lazy pack")
	var pack: Texture2DArray = shared.get_shader_parameter("town_yard")
	var previous: Texture2DArray = shared.get_shader_parameter("appearances")
	var spec: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://addons/structures/textures/town_and_yard/provenance.json"))
	var e2: Resource = load("res://addons/structures/textures/arrays/expansion_v2.res")
	for i in 8:
		check(previous.get_layer_data(i).get_data() == e2.get_meta("images")[i].get_data(), "unchanged E2 layer %d" % i)
	for i in 7:
		var raw := pack.get_layer_data(i)
		check(raw.has_mipmaps() and digest(raw.get_data()) == spec.layers[i].rgb8_mips_sha256, "approved mip chain %d" % i)
	for set_id in ["original", "terraforest"]:
		check(blocks.set_texture_set(set_id) and shared.get_shader_parameter("town_yard") == pack and shared.get_shader_parameter("appearances") == previous, "independent of " + set_id)
		var data: Resource = load("res://addons/structures/textures/arrays/" + set_id + ".res")
		var base: Texture2DArray = shared.get_shader_parameter("tiles")
		for i in 4:
			check(base.get_layer_data(i).get_data() == data.get_meta("images")[i].get_data(), "retained base bytes")
	check(blocks.capture_snapshot() == saved and blocks.restore_snapshot(saved), "unchanged mixed cells and reload")
	blocks.flush_bakes()
	palette.panel.hide()
	camera.size = 6.05
	camera.position = Vector3(0, 2, 11)
	camera.look_at(Vector3(0, 2, 0))
	for f in 20:
		await RenderingServer.frame_post_draw
	capture("mixed", root.get_texture().get_image())
	camera.size = 8.35
	camera.position = Vector3(2.24, 2.45, 11)
	camera.look_at(Vector3(2.24, 2, 0))
	palette.synchronize(true, 1, 2, 0, -1, true, 8)
	for f in 6:
		await RenderingServer.frame_post_draw
	menu.show_popup()
	for f in 8:
		await RenderingServer.frame_post_draw
	capture("palette", root.get_texture().get_image())
	menu.get_popup().hide()
	palette.free()
