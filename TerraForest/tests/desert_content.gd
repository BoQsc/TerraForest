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
		var cores: Array = mesh.get_meta("collision_boxes")
		var core: AABB = cores[0]
		check(cores.size() == 1 and mesh.get_meta("collision_policy") == "solid_core_v1" and mesh.get_aabb().grow(0.001).encloses(core) and core.get_volume() < mesh.get_aabb().get_volume() * 0.3, model.identity + " uses one inset solid core instead of a whole silhouette collider")
		var material: StandardMaterial3D = mesh.surface_get_material(0)
		check(material.vertex_color_use_as_albedo and material.vertex_color_is_srgb and material.albedo_color != Color.WHITE and material.roughness >= 0.9, model.identity + " retains a matte tinted material")
		if not model.identity.ends_with(".dry_shrub"):
			var texture := material.albedo_texture as PortableCompressedTexture2D
			check(texture != null and texture.get_size() == Vector2(512,512) and texture.get_compression_mode() == PortableCompressedTexture2D.COMPRESSION_MODE_S3TC and material.texture_filter == BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS and data[Mesh.ARRAY_TEX_UV].size() == vertices.size(), model.identity + " has a prepared bounded compressed texture and offline UVs")
		else:
			check(material.albedo_texture == null, "accepted shrub remains untextured")
		check(model.biome_id.is_empty() and model.recipe.is_empty() and model.collection.stats().instances == 0, model.identity + " starts empty with no scatter or paid-use claim")
		root.add_child(model.collection)
		var pose := Transform3D(Basis(Vector3.UP, 0.37), Vector3(8.0 + 3.0 * float(snapshots.size()), 1.0, 12.0))
		check(not model.place(2, pose).ok, model.identity + " refuses unauthorized actor")
		var result: Dictionary = model.place(1, pose)
		check(result.ok and result.identity > 0 and model.collection.stats().instances == 1, model.identity + " places through native persistent ownership")
		var oracle: Node3D = ClassDB.instantiate("NativeStaticBatch")
		var oracle_poses: Array[Transform3D] = [pose]
		check(oracle.configure_asset(model.identity, mesh) and oracle.upsert_transforms(PackedInt64Array([result.identity]), oracle_poses) and oracle.get_instance(result.identity) == model.collection.get_instance(result.identity), model.identity + " placement rotation matches the independent native transform path")
		oracle.free()
		model.collection.set_collision_focus(pose.origin)
		for frame in 6: await physics_frame
		var center: Vector3 = pose * core.get_center()
		var space: PhysicsDirectSpaceState3D = model.collection.get_world_3d().direct_space_state
		var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(center + Vector3.UP, center - Vector3.UP, 2))
		var free_point: Vector3 = pose * Vector3(mesh.get_aabb().end.x - 0.01, core.get_center().y, mesh.get_aabb().end.z - 0.01)
		var gap: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(free_point + Vector3.UP, free_point - Vector3.UP, 2))
		if hit.is_empty() or not gap.is_empty() or model.collection.collision_stats().resident_bodies != 1:
			print("DESERT CORE DIAGNOSTIC ", model.identity, " hit=", not hit.is_empty(), " gap=", not gap.is_empty(), " stats=", model.collection.collision_stats())
		check(not hit.is_empty() and gap.is_empty() and model.collection.collision_stats().resident_bodies == 1, model.identity + " native physics hits the core and leaves silhouette-corner air unblocked")
		if model.identity.ends_with(".deadwood"):
			var through_cavity: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(pose * Vector3(-1,0.20,0.015), pose * Vector3(1,0.20,0.015), 2))
			check(through_cavity.is_empty(), "split deadwood cavity remains open through the rotated native collider")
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
