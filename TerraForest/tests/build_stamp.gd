# SPDX-License-Identifier: 0BSD
extends SceneTree
const Identity = preload("res://addons/world_runtime/build_identity.gd")
const Stamp = preload("res://addons/presentation/build_stamp.gd")
const NativeLibraries = preload("res://addons/world_runtime/native_libraries.gd")
const SHA := "0123456789abcdef0123456789abcdef01234567"
const LEGACY := SHA + " 2026-12-12"
const COMMIT := LEGACY + "T20:09:59+02:00"
const STATUS := "# branch.oid " + SHA + "\r\n# branch.head master\r\n"
var failures := 0

class Menu extends Node:
	var pages := {"Graphics": VBoxContainer.new()}
	var session_message := Label.new()

func check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failures += 1

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var folder := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--check-evidence-dir="):
			folder = arg.trim_prefix("--check-evidence-dir=")
	if folder.is_empty():
		quit(1)
		return
	var settings_path := folder.path_join("graphics.cfg")
	ProjectSettings.set_setting("terraforest/graphics_settings_path", settings_path)
	var config := ConfigFile.new()
	config.set_value("graphics", "fullscreen", true)
	check(config.save(settings_path) == OK, "creating disposable settings")
	var clean := Identity.from_git(COMMIT, STATUS)
	check(clean == COMMIT + " clean", "clean checkout")
	check(Identity.from_git(LEGACY + "T24:60:00+02:00", STATUS) == Identity.UNKNOWN, "invalid time")
	for row in ["1 M. staged", "1 .M unstaged", "? new.gd", "u UU conflict"]:
		check(Identity.from_git(COMMIT, STATUS + row) == COMMIT + " modified", row)
	check(Identity.from_git(COMMIT, "") == Identity.UNKNOWN, "failed Git status")
	check(Identity.from_git(COMMIT, STATUS.replace(SHA, "another")) == Identity.UNKNOWN, "HEAD changed")
	var fixture := folder.path_join("test.revision")
	check(Identity.packed_revision(fixture) == Identity.UNKNOWN, "unstamped pack never uses checkout")
	for value in [clean, COMMIT + " modified", LEGACY + " clean", "invalid stamp"]:
		var file := FileAccess.open(fixture, FileAccess.WRITE)
		file.store_string(value)
		file.close()
		check(Identity.packed_revision(fixture) == (Identity.UNKNOWN if value == "invalid stamp" else value), "pack round trip")
	DirAccess.remove_absolute(fixture)

	var service := root.get_node("BuildIdentity")
	service.start()
	var game: Node
	var hud: CanvasLayer
	var menu: Node
	var stamp: Stamp
	if DisplayServer.get_name() == "headless":
		hud = preload("res://addons/player_runtime/player_hud.gd").new()
		root.add_child(hud)
		menu = Menu.new()
		root.add_child(menu)
		menu.add_child(menu.pages.Graphics)
		menu.add_child(menu.session_message)
		stamp = Stamp.new()
		stamp.attach(hud, menu)
	else:
		game = load("res://demo/world.tscn").instantiate()
		game.temporary_world = true
		game.terrain.backend.disk_cache.enabled = false
		root.add_child(game)
		var deadline := Time.get_ticks_msec() + 60000
		while game.loading_active and Time.get_ticks_msec() < deadline:
			await process_frame
		if game.loading_active:
			check(false, "temporary world did not finish loading")
			await shutdown_world(game)
			quit(1)
			return
		game.player_view.entry.finish()
		hud = game.player_hud
		menu = game.session_menu
		stamp = hud.get_node("BuildStamp")
	if not service.complete:
		await service.resolved
	await process_frame
	var snapshot: String = service.revision
	if "--expect-git" in OS.get_cmdline_user_args():
		check(snapshot != Identity.UNKNOWN and snapshot == Identity.source_revision(ProjectSettings.globalize_path("res://")), "launch Git snapshot")
		check(snapshot.get_slice(" ", 1).contains("T"), "Git includes the commit time")
		check(stamp.caption.text.contains(snapshot.left(8)), "HUD received the launch revision")
	var extensions := GDExtensionManager.get_loaded_extensions()
	var hashes := NativeLibraries.launch_hashes(extensions)
	check(not hashes.is_empty() and not hashes.values().has("UNKNOWN"), "selected native libraries hashed")
	check(hashes == NativeLibraries.launch_hashes(extensions, ProjectSettings.globalize_path("res://")), "pack-only library layout")
	check(stamp.visible and stamp.mouse_filter == Control.MOUSE_FILTER_IGNORE, "visible by default, ignores clicks")
	stamp._refresh(Identity.UNKNOWN)
	check(stamp.caption.text.contains("UNKNOWN") and not stamp.modified.visible, "unknown identity")
	stamp._refresh(LEGACY + " clean")
	check(stamp.caption.text == "2026-12-12  ·  01234567", "older packs have no invented time")
	stamp._refresh(Identity.from_git(LEGACY + "T00:05:01-07:00", STATUS))
	check(stamp.caption.text == "2026-12-12 00:05  ·  01234567", "preserve local date and leading zeros")
	stamp._refresh(clean)
	check(stamp.caption.text == "2026-12-12 20:09  ·  01234567" and not stamp.modified.visible, "commit time to the minute")
	stamp._refresh(COMMIT + " modified")
	await process_frame
	await process_frame
	check(stamp.modified.visible and stamp.modified.get_theme_color("font_color") == Color("ffbf55"), "amber marker")
	var rect := stamp.get_global_rect()
	check(rect.encloses(stamp.caption.get_global_rect()) and rect.encloses(stamp.modified.get_global_rect()), "date, time and marker fit")
	check(is_equal_approx(rect.end.x, root.get_visible_rect().end.x - 25) and rect.position.y >= 0 and rect.end.y <= 36,
		"stamp stays above the tool palettes and survival HUD: " + str(rect))
	if DisplayServer.get_name() != "headless":
		stamp._refresh(snapshot)
		await process_frame
		await process_frame
		await RenderingServer.frame_post_draw
		var crop := root.get_texture().get_image().get_region(Rect2i(1490, 0, 430, 136)).save_png_to_buffer()
		check(crop.size() > 0 and crop.size() <= 192 * 1024, "bounded HUD preview")
		if failures == 0:
			var preview := FileAccess.open(folder.path_join("build_stamp.png"), FileAccess.WRITE)
			preview.store_buffer(crop)
			preview.close()
	var toggle: CheckButton = menu.pages.Graphics.get_node("ShowBuildStamp")
	toggle.button_pressed = false
	check(not stamp.visible and config.load(settings_path) == OK and not config.get_value("graphics", "show_build_stamp", true)
		and config.get_value("graphics", "fullscreen", false), "toggle preserves unrelated settings")
	stamp.free()
	toggle.free()
	stamp = Stamp.new()
	stamp.attach(hud, menu)
	check(not stamp.visible, "new HUD restores hidden preference")
	menu.pages.Graphics.get_node("ShowBuildStamp").button_pressed = true
	check(stamp.visible and service.revision == snapshot, "re-enable without refreshing the launch revision")
	DirAccess.remove_absolute(settings_path)
	if game != null:
		await shutdown_world(game)
	else:
		menu.free()
		hud.free()
	if failures == 0:
		print("BUILD_STAMP_PASS ", snapshot, " libraries=", hashes.size(), " bounds=", rect)
	quit(0 if failures == 0 else 1)

func shutdown_world(game: Node) -> void:
	game.shutdown_requested = true
	check(await game.terrain.shutdown_after_edits(), "temporary world shut down")
	game.free()
	await process_frame
	await process_frame
