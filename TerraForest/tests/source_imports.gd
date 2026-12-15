# SPDX-License-Identifier: 0BSD
extends SceneTree
## Only temporary metadata and tiny dummy files. No editor, games or saves.
const Imports = preload("res://addons/world_runtime/source_imports.gd")
var failures := 0
var folder := ProjectSettings.globalize_path("user://imports_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()])
var files: Array[String] = []

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL ", label)

func write(name: String, data: String) -> String:
	var path := folder.path_join(name)
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(data)
	file.close()
	if path not in files:
		files.append(path)
	return path

func _initialize() -> void:
	check(Imports.with_project_path(folder, []) == PackedStringArray(["--path", folder]), "double click reopens this project")
	var last := PackedStringArray(["--path", ".", "res://demo/worlds.tscn", "--", "--continue-last"])
	check(Imports.with_project_path(folder, last) == PackedStringArray(["--path", folder, "res://demo/worlds.tscn", "--", "--continue-last"]), "Steam scene and Last World survive restart")
	var direct := PackedStringArray(["--windowed", "--", "--path", "user value"])
	check(Imports.with_project_path(folder, direct) == PackedStringArray(["--path", folder]) + direct, "preserve engine and user flags")
	check(not Imports.import_succeeded(1, "stopped", []), "failed process")
	check(not Imports.import_succeeded(0, "", []), "missing log")
	check(not Imports.import_succeeded(0, "ERROR: Error importing", []), "zero-exit import error")
	check(not Imports.import_succeeded(0, "done", ["SCRIPT ERROR: Parse Error"]), "zero-exit script error")
	check(Imports.import_succeeded(0, "WARNING: skipped", []), "warnings alone do not block play")

	write("project.godot", "config_version=5")
	write("assets/test.wav", "source")
	var output := write(".godot/imported/test.sample", "compiled")
	var recipe := write("assets/test.wav.import", '[remap]\nimporter="wav"\n[deps]\ndest_files=[' + JSON.stringify(output) + ']')
	for index: String in Imports.INDEXES:
		write(".godot/" + index, "index")
	var recipes := PackedStringArray()
	var baseline := Imports.snapshot(folder, recipes)
	check(recipes == PackedStringArray([recipe]) and Imports.valid_recipe(recipe), "real destination required")
	check(not Imports.current(folder, baseline), "first run")
	write(Imports.RECEIPT, "")
	check(Imports.save_receipt(folder, "failed " + baseline.fingerprint) and not Imports.current(folder, baseline), "failed import cannot become current")
	var gate := Imports.new()
	gate.root = folder
	gate.before = baseline
	check(gate._prepare().begins_with("Fix the failed import"), "no blind retry with stale Godot checksums")
	gate.free()
	check(Imports.save_receipt(folder, baseline.fingerprint), "save completed import")
	write("reports/.gdignore", "")
	write("reports/result.png", "ignored")
	write(".godot/terraforest_import.log", "log")
	check(Imports.current(folder, Imports.snapshot(folder)), "unchanged including ignored trees and logs")
	var script := write("assets/example.gd", "extends Node")
	check(not Imports.current(folder, Imports.snapshot(folder)), "new script")
	DirAccess.remove_absolute(script)
	write("assets/test.wav", "changed source")
	check(not Imports.current(folder, Imports.snapshot(folder)), "changed asset")
	var changed := Imports.snapshot(folder)
	write(Imports.RECEIPT, changed.fingerprint)
	DirAccess.remove_absolute(output)
	var missing := Imports.snapshot(folder)
	check(not Imports.current(folder, missing) and not Imports.valid_recipe(recipe), "missing generated resource")
	check(missing.inputs == changed.inputs, "editor outputs are separate from source inputs")
	write("assets/test.wav.import", '[remap]\nimporter="keep"')
	check(Imports.valid_recipe(recipe), "keep files require no conversion")
	write("assets/test.wav.import", '[remap]\nimporter="wav"\nvalid=false')
	check(not Imports.valid_recipe(recipe), "invalid import sidecar")
	DirAccess.remove_absolute(folder.path_join(".godot/uid_cache.bin"))
	check(not Imports.snapshot(folder).complete, "missing UID index")
	for file in files:
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(file)
	for directory in ["reports", "assets", ".godot/imported", ".godot", ""]:
		check(DirAccess.remove_absolute(folder.path_join(directory)) == OK, "clean up " + directory)
	print("SOURCE_IMPORT_TEST failures=", failures)
	quit(0 if failures == 0 else 1)
