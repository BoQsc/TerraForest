# SPDX-License-Identifier: 0BSD
extends SceneTree
const Preparation=preload("res://addons/vegetation/startup_preparation.gd")
var checks:=0
var failures:=0
class Controlled:
	extends "res://addons/vegetation/startup_preparation.gd"
	var entered:=Semaphore.new()
	var release:=Semaphore.new()
	var succeeds:=true
	func _build()->Dictionary:
		entered.post();release.wait()
		return {"ok":succeeds,"finished_us":Time.get_ticks_usec()}
	func _publish()->bool:return true

func check(value:bool,label:String)->void:
	checks+=1
	if not value:failures+=1
	print("PASS " if value else "FAIL ",label)

func _initialize()->void:run.call_deferred()
func check_buffers() -> void:
	const Buffers = preload("res://addons/tf_runtime/engine/model_buffers.gd")
	const DATA = "res://addons/vegetation/data/"
	var file := FileAccess.open(DATA + "source.bin", FileAccess.READ)
	file.seek(8)
	var vertices := file.get_32()
	var indices := file.get_32()
	file.get_32()
	var packet := Buffers.surface(file, vertices, indices)
	check(packet.size() == Mesh.ARRAY_MAX and packet[Mesh.ARRAY_VERTEX].size() == vertices
			and packet[Mesh.ARRAY_INDEX].size() == indices, "planar buffers decode the complete first surface")
	file.seek(file.get_length() - 3)
	check(Buffers.surface(file, vertices, indices).is_empty(), "a truncated surface cannot become ready")
	file = FileAccess.open(DATA + "views.color.bin", FileAccess.READ)
	check(Buffers.views(file, "F11N", Vector2i(128, 256), 320, 43728, true, Image.FORMAT_DXT5).is_empty(),
			"an impostor channel cannot be substituted under another header")
	file.seek(0)
	check(Buffers.views(file, "F11V", Vector2i(128, 256), 319, 43728, true, Image.FORMAT_DXT5).is_empty(),
			"all channels must supply the declared view count")

func run()->void:
	check_buffers()
	var job:=Controlled.new()
	check(job.begin(),"one independent worker starts")
	job.entered.wait()
	check(job.busy() and not job.begin(),"owner can continue while preparation runs; duplicate start is refused")
	job.release.post()
	while job.busy():await process_frame
	job.request()
	check(job.take()!=null and job.stats.ready_before_needed,"completed private data is published only on consumption")
	check(job.worker==null and job.assets==null and job.take()==null,"consumption joins worker and transfers ownership exactly once")
	job.free()
	job=Controlled.new();job.succeeds=false
	check(job.begin(),"failure fixture starts")
	job.entered.wait();job.release.post()
	while job.busy():await process_frame
	check(job.take()==null and not job.stats.ok and job.worker==null,"failed preparation never publishes an asset")
	job.free()
	job=Controlled.new();job.begin();job.entered.wait();job.release.post();job.cancel()
	check(job.worker==null and job.assets==null and job.take()==null and not job.begin(),"cancellation joins submitted work and prevents later publication or restart")
	job.free()
	var real:=Preparation.new()
	check(real.begin(),"real forest assets start on private worker")
	while real.busy():await process_frame
	real.request()
	var assets:RefCounted=real.take()
	var reference:=Preparation.Assets.new()
	check(assets!=null and reference.build(),"threaded and original forest builds complete")
	if assets!=null:
		check(var_to_bytes(assets.source.arrays)==var_to_bytes(reference.source.arrays),"all source vertex/index data is unchanged")
		check(assets.meshes.size()==5 and assets.materials.size()==7 and assets.material_payload()==reference.material_payload(),"all mesh/material slots and exact source texture payload metadata are preserved")
		check(assets.prepared_images.is_empty() and not assets.publish_data() and not assets.build(),
				"consumed images are released and a second delivery cannot append another model")
		var matches := true
		for i in assets.materials.size():
			var first: ShaderMaterial = assets.materials[i]
			var other: ShaderMaterial = reference.materials[i]
			matches = matches and first.shader == other.shader
			for uniform in first.shader.get_shader_uniform_list():
				var a: Variant = first.get_shader_parameter(uniform.name)
				var b: Variant = other.get_shader_parameter(uniform.name)
				if a is TextureLayered:
					matches = matches and b is TextureLayered and a.get_layers() == b.get_layers() and a.get_format() == b.get_format()
				elif a is Texture2D:
					matches = matches and b is Texture2D and a.get_size() == b.get_size()
				else:
					matches = matches and a == b
		check(matches, "threaded and synchronous model materials use the same shaders and bindings")
		var same:=true
		for i in assets.meshes.size():
			var mesh:Mesh=assets.meshes[i];var other:Mesh=reference.meshes[i]
			same=same and mesh.get_aabb()==other.get_aabb() and mesh.get_surface_count()==other.get_surface_count()
			for surface in mesh.get_surface_count():same=same and var_to_bytes(mesh.surface_get_arrays(surface))==var_to_bytes(other.surface_get_arrays(surface))
		check(same,"all five prepared mesh surface buffers and bounds are identical")
		const World = preload("res://addons/vegetation/vegetation_world.gd")
		var world := World.new()
		root.add_child(world)
		world.position = Vector3.RIGHT
		check(world.initialize(assets) == ERR_INVALID_PARAMETER and assets.source.arrays.size() == 2,
				"a rejected handoff preserves both source parts for a retry")
		world.position = Vector3.ZERO
		check(world.initialize(assets) == OK and assets.source.arrays.is_empty()
				and world.ready_to_render and world.falling_trees != null,
				"renderer and falling trees take the meshes before staging geometry is released")
		check(assets.meshes[0].get_surface_count() == 2 and assets.meshes[3].get_surface_count() == 2
				and assets.set_compact_materials(true) and assets.source.maps.size() == 6,
				"color, shadow and material switching survive release")
		world.free()
	# Use the actual scene-owned coordinator; no partially initialized world with
	# unrelated preconstructed, not-yet-parented gameplay nodes is destroyed.
	var host:=Node.new();root.add_child(host)
	var owned:=Preparation.new();host.add_child(owned)
	check(owned.begin() and owned.is_inside_tree(),"real scene owner starts independent CPU preparation")
	host.remove_child(owned)
	check(owned.cancelled and owned.worker==null and owned.assets==null,"real scene exit joins and releases unpublished preparation")
	owned.free();host.free()
	var session:Node=load("res://addons/world_runtime/world_session.gd").new()
	var consumer:=Node.new();root.add_child(session);root.add_child(consumer)
	var transferred:=Controlled.new();session.add_child(transferred);transferred.begin();transferred.entered.wait()
	session.startup_forest_preparation=transferred
	check(session.take_forest_preparation(consumer)==transferred and transferred.get_parent()==consumer and not transferred.cancelled,"real session transfers a running private job without cancellation")
	check(session.take_forest_preparation(consumer)==null,"session hands preparation to exactly one consumer")
	transferred.release.post()
	while transferred.busy():await process_frame
	check(transferred.take()!=null,"transferred CPU result publishes at its original consumer")
	consumer.free();session.free()
	session=load("res://addons/world_runtime/world_session.gd").new();root.add_child(session)
	transferred=Controlled.new();session.add_child(transferred);transferred.begin();transferred.entered.wait();transferred.release.post()
	session.startup_forest_preparation=transferred;session.cancel_startup_preparation()
	check(transferred.cancelled and transferred.worker==null and session.startup_forest_preparation==null,"session cancellation joins and clears unclaimed preparation")
	session.free()
	var world:Script=load("res://demo/world.gd")
	check(world!=null and world.can_instantiate(),"production world bridge compiles with early preparation")
	print("FOREST_STARTUP checks=",checks," failures=",failures," build_ms=",real.stats.get("build_ms",0))
	real.free()
	quit(1 if failures else 0)
