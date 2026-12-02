# SPDX-License-Identifier: 0BSD
extends SceneTree
const Context = preload("res://addons/tf_runtime/engine/world_context.gd")
const PACKAGE := "terraforest.desert_content"
const MANIFEST := "res://authoring/desert_content/package/module.json"
var checks := 0
var failures := 0

func check(value: bool, label: String) -> void:
	checks += 1
	if not value: failures += 1
	print("PASS " if value else "FAIL ", label)

func _initialize() -> void:
	run.call_deferred()

func stage(context: RefCounted, include_pack: bool) -> bool:
	for path: String in ["res://addons/tf_runtime/module.json", "res://addons/tf_content/module.json"]:
		if not context.packages.stage(path, true).ok: return false
	return context.packages.stage(MANIFEST, true).ok if include_pack else true

func run() -> void:
	var context := Context.new()
	check(not DirAccess.dir_exists_absolute("res://addons/addon_desert_content"), "prototype remains outside automatic bundled discovery")
	check(stage(context, true) and context.packages.activate(PACKAGE).ok, "original pack activates through the existing canonical package and native model providers")
	var entries: Array = context.packages.entries("world.model")
	check(entries.size() == 3 and context.packages.entries("world.biome").is_empty(), "three definitions and no generation/biome contribution")
	if entries.size() != 3:
		context.close(); quit(1); return
	check(context.saves.begin_restore({}, 1) and context.saves.advance_restore(0), "ordinary empty save restore boundary")
	var snapshots := {}
	var triangles := 0
	for entry: Dictionary in entries:
		var model: RefCounted = entry.value
		var mesh: Mesh = model.mesh
		check(mesh is ArrayMesh and mesh.get_surface_count() == 1, model.identity + " has one prepared surface")
		var data: Array = mesh.surface_get_arrays(0)
		var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = data[Mesh.ARRAY_INDEX] if data[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		var count := (indices.size() if not indices.is_empty() else vertices.size()) / 3
		triangles += count
		check(count == mesh.get_meta("triangle_count") and count <= 600 and mesh.get_aabb().size.length() < 2.0, model.identity + " stays inside the declared prototype geometry/scale bound")
		check(model.biome_id.is_empty() and model.recipe.is_empty() and model.collection.stats().instances == 0, model.identity + " starts empty with no scatter or paid-use claim")
		var pose := Transform3D(Basis(Vector3.UP, 0.37), Vector3(8.0, 1.0, 12.0))
		check(not model.place(2, pose).ok, model.identity + " refuses unauthorized actor")
		var result: Dictionary = model.place(1, pose)
		check(result.ok and result.identity > 0 and model.collection.stats().instances == 1, model.identity + " places through native persistent ownership")
		var saved: PackedByteArray = model.capture_state()
		check(model.erase(1, result.identity).ok and model.collection.stats().instances == 0 and model.restore_state(saved, 1) and model.capture_state() == saved, model.identity + " removal and restore preserve exact native bytes")
		snapshots[model.identity] = saved
	check(triangles <= 750, "combined source geometry is bounded to 750 triangles; not a frame-time benchmark")
	var sections: Dictionary = context.saves.capture().sections
	check(context.packages.disable(PACKAGE).ok and context.packages.entries("world.model").is_empty(), "disable unpublishes all prototype model providers")
	check(context.packages.activate(PACKAGE).ok, "reactivation uses original stable package identity")
	for entry: Dictionary in context.packages.entries("world.model"):
		check(entry.value.capture_state() == snapshots[entry.value.identity], "same-context retained poses restored exactly: " + entry.value.identity)
	context.close()
	var absent := Context.new()
	check(stage(absent, false) and absent.saves.begin_restore(sections, 1) and absent.saves.advance_restore(0), "fresh context retains sections while desert package is absent")
	check(absent.packages.stage(MANIFEST, true).ok and absent.packages.activate(PACKAGE).ok, "reinstall after absent load claims retained native states")
	for entry: Dictionary in absent.packages.entries("world.model"):
		check(entry.value.capture_state() == snapshots[entry.value.identity], "missing/reinstall preserves native bytes: " + entry.value.identity)
	absent.close()
	print("DESERT CONTENT: ", checks, " checks, ", failures, " failures; ", triangles, " source triangles")
	quit(1 if failures else 0)
