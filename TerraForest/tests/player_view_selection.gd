# SPDX-License-Identifier: 0BSD
extends SceneTree
const Selection = preload("res://addons/player_runtime/view_selection.gd")
var failures := 0

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL ", label)

func _initialize() -> void:
	var folder := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--check-evidence-dir="): folder = arg.trim_prefix("--check-evidence-dir=")
	if folder.is_empty():
		quit(1)
		return
	var path := folder.path_join("view-test.cfg")
	var selection := Selection.new()
	var args := PackedStringArray()
	var provider := selection.open(args, path)
	check(not selection.fov_locked and selection.fixed_fov == 61, "61 degree lock is optional")
	print("VIEW_INSTALLED ", selection.installed, " selected=", selection.active)
	check(load("res://demo/world.gd").can_instantiate(), "world compiles independently")
	if selection.installed.is_empty():
		check(provider == null and not selection.message.is_empty(), "controlled missing provider")
	else:
		check(provider != null and selection.active == selection.installed[0], "default priority")
		if selection.installed.size() == 2:
			check(selection.active == "original", "original default")
			check(not ResourceLoader.has_cached(Selection.PATHS.lab), "unselected script stays unloaded")
		var config := ConfigFile.new()
		config.set_value("camera", "third_person", true)
		config.set_value("camera", "player_view", "retired")
		check(config.save(path) == OK, "seed isolated preference")
		check(selection.open(args, path) != null and not selection.message.is_empty(), "fallback with warning")
		check(selection.set_fov_lock(true, 64) == OK, "save graphics preference")
		selection.open(args, path)
		check(selection.fov_locked and selection.fixed_fov == 64, "reload graphics preference")
		check(config.load(path) == OK and config.get_value("camera","third_person") == true and
			config.get_value("camera","player_view") == "retired", "FOV leaves camera and view choices intact")
		for id in selection.installed:
			check(selection.save(id) == OK, "save " + id)
			var reopened := Selection.new()
			check(reopened.open(args, path) != null and reopened.active == id, "reopen " + id)
			check(config.load(path) == OK and config.get_value("camera", "third_person") == true, "retain other preferences")
			var before := FileAccess.get_sha256(path)
			provider = selection.open(PackedStringArray(["--player-view=" + id]), path)
			check(selection.active == id and selection.settings_path.is_empty(), "temporary override")
			check(not selection.fov_locked and selection.fixed_fov == 61,"temporary comparison ignores personal lens")
			selection.set_fov_lock(true, 100)
			check(selection.fixed_fov == 95, "limit FOV")
			selection.save(selection.installed.front())
			check(FileAccess.get_sha256(path) == before, "override writes nothing")
			provider.reset()
			if id == "lab":
				check(provider.character_scene != null, "lab provides a full character")
				check(not ResourceLoader.has_cached("res://addons/addon_character_calibration/course.gd"), "no course dependency")
			else:
				check(provider.character_scene == null and provider.optional_feel, "original feedback available")
			selection.open(args, path)
			check(selection.fov_locked and selection.fixed_fov == 64, "switch preserves lock and chosen degrees")
		selection.set_fov_lock(false, 64)
		selection.open(args, path)
		check(not selection.fov_locked and selection.fixed_fov == 64, "remember custom FOV when unlocked")
	for id in ["", "unknown", "../tf_player_view_old", "original", "lab"]:
		if id not in selection.installed:
			check(selection.open(PackedStringArray(["--player-view=" + id]), path) == null, "reject explicit missing view " + id)
	if "lab" in selection.installed:
		var scene:=selection.create("lab").character_scene
		var lab=scene.instantiate()
		lab.settings_path=path
		lab.survivor=true
		lab.command(KEY_F)
		lab.command(KEY_E)
		lab.command(KEY_I)
		lab.allow_ledge_jump=false
		lab.vertical_fov=71.0
		lab.command(KEY_V)
		lab.adjust(2,1)
		lab.free()
		var restored=scene.instantiate()
		restored.load_settings(path)
		check(restored.survivor,"survivor choice persists with the lab preferences")
		check(not restored.hands and not restored.interpolate_motion and restored.third and not restored.allow_ledge_jump, "lab toggles persist")
		check(is_equal_approx(restored.eye_target,1.65) and is_equal_approx(restored.sensitivity,.11) and restored.vertical_fov==71,"shared lab camera settings")
		restored.free()
	print("VIEW_SELECTION failures=", failures)
	quit(1 if failures else 0)
