# SPDX-License-Identifier: 0BSD
extends SceneTree

const HUD = preload("res://addons/player_runtime/player_hud.gd")
const BASELINE = "bb11e19ca89affe05d13cb1f65e425aef121502b"
var failures := 0
var checks := 0
var folder := ""

func _initialize() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--check-evidence-dir="):
			folder = argument.trim_prefix("--check-evidence-dir=")
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL ", label)

func sample(hud: CanvasLayer) -> int:
	var start := Time.get_ticks_usec()
	for i in 100:
		hud.refresh()
	return Time.get_ticks_usec() - start

func pairs(a: CanvasLayer, b: CanvasLayer) -> Array:
	var result := []
	for i in 35:
		result.append([sample(a), sample(b)] if i % 2 == 0 else [sample(b), sample(a)])
		if i % 2 == 1:
			result.back().reverse()
	return result

func viewport_bytes() -> PackedByteArray:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image().get_data()

func compare() -> void:
	var process := OS.execute_with_pipe("git", ["cat-file", "blob", BASELINE])
	if process.is_empty():
		check(false, "HUD comparison requires the source checkout and original blob")
		return
	var reference := GDScript.new()
	var source: PackedByteArray = process.stdio.get_buffer(128 * 1024)
	while not process.stdio.eof_reached():
		var more: PackedByteArray = process.stdio.get_buffer(128 * 1024)
		if more.is_empty(): break
		source.append_array(more)
	reference.source_code = source.get_string_from_utf8()
	check("1–9" in reference.source_code, "control preserves UTF-8")
	if reference.reload() != OK:
		check(false, "original HUD compiles")
		return
	var a: CanvasLayer = reference.new()
	var b: CanvasLayer = HUD.new()
	root.add_child(a)
	root.add_child(b)
	await process_frame
	a.refresh()
	b.refresh()
	check(a.capture_snapshot() == b.capture_snapshot(), "starter inventories match")
	print("CONTROL_US ", pairs(a, a))
	print("PAIRED_US ", pairs(a, b))
	if DisplayServer.get_name() != "headless":
		b.hide()
		var original := await viewport_bytes()
		a.hide()
		b.show()
		var current := await viewport_bytes()
		if original != current:
			print("HUD_PIXEL_DEBUG ", a.action_hint.text, " / ", b.action_hint.text, " / ", a.mode_hint.text, " / ", b.mode_hint.text)
		check(original == current, "classic HUD matches original pixels")
	a.free()
	b.free()

const CLASSIC := "terraforest.player_hud"
const CUSTOM := "addon.player_hud"
const Host = preload("res://addons/tf_runtime/engine/package_host.gd")
const Manifest = preload("res://addons/tf_runtime/engine/package_manifest.gd")
const Manager = preload("res://addons/tf_runtime/engine/package_download.gd")

func stage(host: RefCounted, id: String, slot: String, mode: String, scene: String, trusted: bool = true) -> void:
	var definition := {"schema":2, "api":2, "id":id, "role":"client", "version":"1.0.0", "activation":"live",
		"providers":[{"id":id + ".view", "capability":"player.hud", "slot":slot, "mode":mode, "priority":300, "scene":scene}]}
	var parsed := Manifest.normalize(definition, "res://tests/fixtures/menu_proof/module.json")
	check(host.stage_manifest(parsed, trusted).ok and host.activate(id).ok, "stage " + id)

func composition() -> void:
	var host := Host.new()
	for name in ["tf_runtime", "tf_ui", "tf_player_hud", "addon_player_hud"]:
		check(host.stage("res://addons/%s/module.json" % name, true).ok, "stage " + name)
	check(host.activate(CLASSIC).ok, "activate classic")
	var hud := HUD.new()
	hud.packages = host
	root.add_child(hud)
	var base := hud.survival_status
	var original := hud.capture_snapshot()
	var count := hud.get_child_count()
	var views := hud.presentation
	check(base != null and hud.belt[0].is_visible_in_tree() and hud.action_hint != null, "classic has original controls")
	stage(host, "test.bad", "survival", "replace", "wrong.tscn")
	check(views.errors == ["test.bad.view"] and hud.survival_status == base, "invalid scene preserves underlying part")
	host.disable("test.bad")
	stage(host, "test.untrusted", "survival", "replace", "alternate.tscn", false)
	check(hud.survival_status == base, "untrusted scene stays inert")
	stage(host, "test.extra", "survival", "extend", "alternate.tscn")
	check(hud.get_child_count() == count + 1 and hud.survival_status == base, "extension preserves underlying widget")
	await process_frame
	host.disable("test.extra")
	check(hud.get_child_count() == count, "extension removed")
	hud.show_interaction_hint("Fixture")
	var prompt := hud.interaction_hint
	check(host.activate(CUSTOM).ok and views.errors.is_empty(), "activate replacement")
	var replacement := views.view("survival")
	check(replacement != null and not is_instance_valid(base) and hud.interaction_hint == prompt, "only replaced views retire")
	check(hud.action_hint == null and not hud.belt[0].is_visible_in_tree(), "suppressed parts are not interactive")
	hud.set_open(true)
	check(hud.modal.visible and hud.belt[0].is_visible_in_tree(), "inventory still owns the belt")
	hud.set_open(false)
	hud.session_health = 37
	if replacement != null:
		replacement._sample()
		check(is_equal_approx(replacement.health, 0.37), "session health overrides local health")
		var ammo := views.view("ammunition")
		check(hud.resource_feed.get_global_rect().end.y < ammo.get_global_rect().position.y, "reward rows stay above the counter")
		ammo.present_ammunition("Fixture", 9, 12, 36, false)
		check(ammo.loaded == 9 and ammo.spare == 36, "current and reserve remain distinct")
	stage(host, "test.whole", "entire", "whole", "alternate.tscn")
	check(views.view("entire") != null and not is_instance_valid(replacement) and hud.interaction_hint == null and not views.uses_shared("crosshair"), "whole replacement excludes lower layers")
	await process_frame
	host.disable("test.whole")
	check(views.view("minimap") != null and hud.interaction_hint.text == "Fixture", "restoring composition replays interaction")
	host.disable(CLASSIC)
	check(views.view("minimap") != null and views.uses_shared("crosshair") and hud.resource_feed == null, "custom standalone")
	host.disable(CUSTOM)
	check(views.view("survival") == null and not views.uses_shared("crosshair") and hud.belt.size() == 10, "all off leaves controller")
	hud.equip(1)
	hud.show_target_damage("test", 4, 10)
	hud.tick_survival()
	hud.set_open(true)
	check(hud.active_slot == 1 and hud.inventory_open and hud.belt[1].is_visible_in_tree(), "input remains usable when off")
	hud.set_open(false)
	check(hud.restore_snapshot(original) and hud.capture_snapshot() == original, "restore with no HUD")
	for i in 3:
		host.activate(CLASSIC)
		host.activate(CUSTOM)
		host.disable(CUSTOM)
		check(hud.get_child_count() == count and hud.capture_snapshot() == original and hud.action_hint != null, "repeat switch retains one HUD and exact inventory")
	hud.free()
	check(host.changed.get_connections().is_empty(), "no host subscription after teardown")
	host.close()

func preferences() -> void:
	var work := folder.path_join("preferences")
	for pass_index in 3:
		var context := preload("res://addons/tf_runtime/engine/world_context.gd").new()
		var host := context.packages
		var service := Manager.new()
		root.add_child(service)
		if not service.configure(host, folder.path_join("addons"), work).ok:
			check(false, "disposable installation service")
			service.free()
			return
		var result := service.start_project()
		for failure: Dictionary in result.failures:
			print("Package startup failure ", failure.get("reason", "unknown"))
		check(result.ok and host.is_active(CLASSIC) and host.is_active(CUSTOM) == (pass_index == 1), "persistent HUD choice " + str(pass_index))
		if pass_index < 2:
			var request := service.enable(CUSTOM) if pass_index == 0 else service.disable(CUSTOM)
			check(request.ok, "service accepts toggle")
			if request.ok and request.get("pending",false):
				var receipt: Dictionary = await service.finished
				check(receipt.ok and host.is_active(CUSTOM) == (pass_index == 0), "toggle reaches host")
				await process_frame
		service.shutdown()
		context.close()
		service.free()

func capture(name: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var bytes := root.get_texture().get_image().save_jpg_to_buffer(0.94)
	check(bytes.size() > 0 and bytes.size() <= 2 * 1024 * 1024, "bounded " + name)
	if bytes.size() <= 2 * 1024 * 1024:
		var file := FileAccess.open(folder.path_join(name + ".jpg"), FileAccess.WRITE)
		file.store_buffer(bytes)
		file.close()

func world() -> void:
	var game: Node = load("res://demo/world.tscn").instantiate()
	game.temporary_world = true
	game.terrain.backend.disk_cache.enabled = false
	root.add_child(game)
	var deadline := Time.get_ticks_msec() + 70000
	while game.loading_active and Time.get_ticks_msec() < deadline:
		await process_frame
	check(not game.loading_active, "temporary world ready")
	if not game.loading_active:
		game.player_view.entry.finish()
		if game.session_menu.developer: game.session_menu.toggle_developer()
		game.app_focused = true
		var hud: CanvasLayer = game.player_hud
		var host: RefCounted = game.package_context.packages
		var panel: Control = game.session_menu.pages.Addons.get_child(0)
		var original: PackedByteArray = hud.capture_snapshot()
		check(hud.action_hint != null and not host.is_active(CUSTOM), "actual game starts classic")
		await capture("classic")
		check(panel.request_action("enable", CUSTOM).ok, "actual Addons page enables survival")
		var map: Control = hud.presentation.view("minimap")
		var vitals: Control = hud.presentation.view("survival")
		check(map != null and vitals != null and hud.action_hint == null, "real partial override")
		if map != null and vitals != null:
			deadline = Time.get_ticks_msec() + 18000
			while game.world_map.texture == null and Time.get_ticks_msec() < deadline:
				await process_frame
			map._sample()
			vitals._sample()
			check(map.visible and game.world_map.texture != null and map.textures[0] == game.world_map.texture, "real shared map texture")
			check(is_equal_approx(vitals.health, game.player_life.state.snapshot().health / 100.0), "offline life")
			check(not game.destination_guide.compass.visible and not game._world_info_panel.visible, "no conflicting compass or title")
			check(game.help.get_parent().get_node("Crosshair").visibility_layer == 1, "original cursor")
			# Illustrate the counter with synthetic numbers without changing equipment.
			var ammo: Control = hud.presentation.view("ammunition")
			game.combat.set_physics_process(false)
			ammo.present_ammunition("Fixture", 9, 12, 36, false)
			ammo.show()
			await capture("survival")
			game.combat.set_physics_process(true)
			hud.set_open(true)
			check(hud.modal.visible and not map.visible and not vitals.visible, "backpack suppresses survival widgets")
			hud.set_open(false)
			check(panel.request_action("disable", CLASSIC).ok and hud.presentation.view("minimap") == map and hud.interaction_hint == null, "disable only the base layer")
			check(panel.request_action("enable", CLASSIC).ok and hud.presentation.view("minimap") == map and hud.interaction_hint != null, "restored prompts leave the map mounted")
			check(panel.request_action("disable", CUSTOM).ok and not is_instance_valid(map), "menu restores classic")
			check(hud.resource_feed.offset_bottom == -72, "original feed position restored")
			check(hud.action_hint != null and game.destination_guide.show_compass and hud.capture_snapshot() == original, "controls and loadout restored")
			check(panel.request_action("disable", CLASSIC).ok, "turn the last package off")
			await process_frame
			await process_frame
			check(not game._world_info_panel.visible and not game.destination_guide.compass.visible and not game.player_notices.visible and game.help.get_parent().get_node("Crosshair").visibility_layer == 0, "world overlays disappear with both off")
			hud.set_open(true)
			check(hud.modal.visible and hud.belt[0].is_visible_in_tree(), "real backpack remains accessible")
			hud.set_open(false)
			check(panel.request_action("enable", CLASSIC).ok and game.player_notices.visible and hud.capture_snapshot() == original, "real empty HUD restores without state changes")
			if "--measure-minimap" in OS.get_cmdline_user_args():
				await measure_minimap(game)
	game.shutdown_requested = true
	check(await game.terrain.shutdown_after_edits(), "clean temporary shutdown")
	game.free()
	await process_frame
	await process_frame

const MAP_BLOB := "288ecafa92daf6086582d033ef4361060aa5b8d9"
var redraws := 0

func map_drawn() -> void:
	redraws += 1

func turn(game: Node, reference: GDScript, kind: String, phase: String, pair: int) -> void:
	var host: RefCounted = game.package_context.packages
	var hud: CanvasLayer = game.player_hud
	if kind == "classic":
		if host.is_active(CUSTOM): host.disable(CUSTOM)
	elif not host.is_active(CUSTOM):
		host.activate(CUSTOM)
	if kind in ["stock", "without_map"]:
		if not host.is_active("test.mask"): host.activate("test.mask")
	elif host.is_active("test.mask"):
		host.disable("test.mask")
	var widget: Control = hud.presentation.view("minimap")
	if kind == "stock":
		widget = reference.new()
		widget.bind_hud(hud, "minimap")
		hud.add_child(widget)
	if widget != null:
		widget.draw.connect(map_drawn)
	var viewport := root.get_viewport_rid()
	var previous := 0
	var last_heading := INF
	var previous_angle := INF
	var samples := []
	var errors := 0
	var origin: Vector3 = game.player.global_position
	var moving := phase.begins_with("motion")
	var stale := 0
	for tick in range(-30, 90):
		await process_frame
		if moving:
			game.player.global_position = origin + Vector3.RIGHT * (3.0 * maxf(0, tick) / 89.0)
		game.yaw = deg_to_rad(180.0 + tick - 45)
		game.player.rotation.y = game.yaw
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		var facing: Vector3 = -game.camera.global_basis.z
		var angle := atan2(facing.x, -facing.z)
		var heading: float = widget.pointer.rotation if kind == "live" else widget.heading if widget != null else angle
		if tick == -1: redraws = 0
		if tick >= 0:
			if absf(absf(rad_to_deg(angle_difference(previous_angle, angle))) - 1.0) > 0.01:
				errors += 1
			if absf(rad_to_deg(angle_difference(angle, heading))) > 0.01:
				stale += 1
			samples.append([now - previous, roundi(1000 * RenderingServer.viewport_get_measured_render_time_cpu(viewport)),
				roundi(1000 * RenderingServer.viewport_get_measured_render_time_gpu(viewport)),
				int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
				int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)),
				roundi(absf(rad_to_deg(angle_difference(angle, heading))) * 1000), int(heading != last_heading),
				int(Performance.get_monitor(Performance.MEMORY_STATIC) / 1024),
				int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1024)])
		previous = now
		last_heading = heading
		previous_angle = angle
	check(errors == 0, "camera route " + phase + " " + kind + " deviations " + str(errors))
	if kind == "live":
		check(stale == 0, "pointer follows every frame " + phase)
	check((widget != null and widget.is_visible_in_tree() and widget.surface.visible) == (kind in ["stock", "live"]), "map coverage")
	print("MAP_TURN ", JSON.stringify([phase, pair, kind, redraws, Engine.max_fps, DisplayServer.window_get_vsync_mode(), samples]))
	if widget != null:
		widget.draw.disconnect(map_drawn)
	if kind == "stock": widget.free()
	if moving: game.player.global_position = origin

func pointer_pixels(game: Node) -> void:
	var widget: Control = game.player_hud.presentation.view("minimap")
	if widget == null:
		check(false, "pointer available for readback")
		return
	# Flip and wrap on consecutive draws. Read pixels after submission to
	# catch a transform that is correct in script but a frame late on screen.
	for degrees in [0.0, 90.0, -90.0, 179.99, -179.99, 0.0, 0.05, 135.0, -45.0]:
		await process_frame
		game.yaw = deg_to_rad(degrees)
		game.player.rotation.y = game.yaw
		await RenderingServer.frame_post_draw
		var facing: Vector3 = -game.camera.global_basis.z
		var angle := atan2(facing.x, -facing.z)
		var image := root.get_texture().get_image()
		var transform := widget.get_global_transform_with_canvas()
		var ray := Vector2.UP.rotated(angle)
		var tip := image.get_pixelv(Vector2i(transform * (widget.CENTER + 12 * ray)))
		var back := image.get_pixelv(Vector2i(transform * (widget.CENTER - 12 * ray)))
		check(absf(rad_to_deg(angle_difference(widget.pointer.rotation, angle))) < 0.01 and
			tip.r > 0.4 and tip.r > 1.12 * tip.g and tip.g > 1.6 * tip.b and
			not (back.r > 0.4 and back.r > 1.12 * back.g and back.g > 1.6 * back.b),
			"arrow points along camera on the displayed frame at " + str(degrees) + " " + str(tip) + " " + str(back))

func measure_minimap(game: Node) -> void:
	var process := OS.execute_with_pipe("git", ["cat-file", "blob", MAP_BLOB])
	if process.is_empty():
		check(false, "minimap comparison needs original Git blob")
		return
	var reference := GDScript.new()
	reference.source_code = process.stdio.get_buffer(64 * 1024).get_string_from_utf8().replace(
		'extends "instrument.gd"', 'extends "res://addons/addon_player_hud/instrument.gd"')
	if reference.reload() != OK:
		check(false, "minimap control compiles")
		return
	var host: RefCounted = game.package_context.packages
	stage(host, "test.mask", "minimap", "hide", "")
	var viewport := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport, true)
	var cap := Engine.max_fps
	var sync := DisplayServer.window_get_vsync_mode()
	var start: float = game.yaw
	var hud: CanvasLayer = game.player_hud
	var normal: int = game.process_mode
	var hud_mode: int = hud.process_mode
	var initial: PackedByteArray = hud.capture_snapshot()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	print("MAP_SCENE ", root.size, " seed=", game.terrain.backend.world_seed, " roads=", game.world_map.roads.size())
	for phase in ["ui", "world", "motion"]:
		root.disable_3d = phase == "ui"
		game.process_mode = Node.PROCESS_MODE_DISABLED if phase == "ui" else normal
		hud.process_mode = Node.PROCESS_MODE_ALWAYS if phase == "ui" else hud_mode
		for i in 5:
			await turn(game, reference, "stock", phase + "_control", i)
			await turn(game, reference, "stock", phase + "_control", i)
		for i in 5:
			var order := ["classic", "without_map", "stock", "live"]
			if i % 2: order.reverse()
			for kind: String in order:
				await turn(game, reference, kind, phase, i)
	Engine.max_fps = 60
	await turn(game, reference, "stock", "capped", 0)
	await turn(game, reference, "live", "capped", 0)
	await pointer_pixels(game)
	game.yaw = start
	game.player.rotation.y = start
	Engine.max_fps = cap
	DisplayServer.window_set_vsync_mode(sync)
	RenderingServer.viewport_set_measure_render_time(viewport, false)
	if host.is_active("test.mask"): host.disable("test.mask")
	if host.is_active(CUSTOM): host.disable(CUSTOM)
	check(hud.capture_snapshot() == initial, "turn samples preserve inventory")

func run() -> void:
	if folder.is_empty():
		quit(1)
		return
	await composition()
	await preferences()
	if "--isolated-render" in OS.get_cmdline_user_args():
		await world()
	if "--compare-hud" in OS.get_cmdline_user_args():
		await compare()
	print("HUD_PACKAGES checks=", checks, " failures=", failures)
	quit(1 if failures else 0)
