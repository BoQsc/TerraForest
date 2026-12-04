# SPDX-License-Identifier: 0BSD
extends SceneTree
## S02 component proof only. Real native collision owners, no saved/generated
## world and no claim of a complete headless multiplayer world/session yet.
class SurfaceField extends Node3D:
	signal surface_batch_ready(token:int,points:PackedVector3Array,normals:PackedVector3Array,epoch:int,revision:int)
	signal density_batch_ready(result:Dictionary)
	signal region_changed(bounds:AABB,revision:int)
	signal reload_started
	var world_ready:=false
	var pending_edit:=false
	var stopping:=false
	func register_edit_support(_capture:Callable,_apply:Callable)->bool:return true
	func register_reload_preparation(_begin:Callable,_step:Callable)->bool:return true
var failures:=0
func check(ok:bool,label:String)->void:
	print("PASS " if ok else "FAIL ",label)
	if not ok:failures+=1
func _initialize()->void:run.call_deferred()
func run()->void:
	for extension in ["structures/structures","vegetation_runtime/vegetation_runtime"]:GDExtensionManager.load_extension("res://addons/"+extension+".gdextension")
	var forest=load("res://addons/vegetation/vegetation_world.gd").new();forest.collision_only=true;root.add_child(forest)
	check(forest.initialize()==OK and forest.camera==null and forest.assets.meshes.is_empty() and forest.renderer.meshes.is_empty(),"authority forest initializes its actual collision owner without a camera or visual assets")
	var poses:Array[Transform3D]=[Transform3D(Basis.IDENTITY,Vector3(5,0,0))]
	check(forest.upsert_chunk("proof",PackedInt64Array([1]),poses),"collision-only forest accepts canonical native owner poses")
	forest.trunk_collision.set_collision_focus(Vector3(5,0,0))
	for tick in 8:await physics_frame
	var hit:Dictionary=root.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(5,1,-2),Vector3(5,1,2),2))
	check(not hit.is_empty() and forest.is_collision_region_ready(AABB(Vector3(4,0,-1),Vector3(2,2,2))),"authority trunk is present in the real physics space with ready collision")
	check(forest.trunk_collision.render_stats().resident_batches==0 and forest.trunk_collision.render_stats().resident_transform_bytes==0,"authority forest allocates no native render batches")
	forest.remove_chunk("proof");await physics_frame;await physics_frame
	hit=root.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(5,1,-2),Vector3(5,1,2),2))
	check(hit.is_empty() and forest.statistics().trees==0,"owner removal leaves neither ghost collision nor retained forest data")
	var structures=load("res://addons/structures/structures_world.gd").new();structures.collision_only=true
	check(structures.prepare() and structures.blocks.is_collision_only(),"headless structures select the native collision-only role before attachment")
	root.add_child(structures)
	check(structures.blocks.set_cells(PackedInt32Array([0,0,0,1])),"collision-only blocks accept the same canonical native cells")
	structures.blocks.flush_bakes()
	for tick in 24:await physics_frame
	hit=root.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(.5,3,.5),Vector3(.5,-1,.5),2))
	check(not hit.is_empty() and structures.is_collision_region_ready(AABB(Vector3(-1,-1,-1),Vector3(3,3,3))),"headless blocks cook and publish actual ready collision from the shared native bake")
	var visual_free:=true
	for instance:MeshInstance3D in structures.find_children("*","MeshInstance3D",true,false):visual_free=visual_free and instance.mesh==null
	check(visual_free and not structures.blocks.configure_collision_only(),"headless blocks allocate no visual mesh and cannot change role after attachment")
	var terrain:=SurfaceField.new();root.add_child(terrain)
	var cover=load("res://addons/world_ecosystem/ground_cover.gd").new();cover.terrain=terrain;cover.collision_only=true;cover.world_boulders=true;cover.focus_source=func()->Vector3:return Vector3.ZERO
	var persistence=load("res://addons/world_runtime/world_persistence.gd").new()
	check(cover.prepare(persistence) and cover.removed.bind_world(1703,1),"collision-only cover uses the real native saved-state owner")
	root.add_child(cover)
	check(cover.rock_collision!=null and cover.boulders!=null and cover.fractures==null and cover.batches.is_empty() and cover.camera==null,"authority boulders need no camera, foliage renderer or fracture visuals")
	var key:=Vector2i.ZERO;var candidates:Dictionary=cover.native.boulder_candidates(key,1703)
	var normals:=PackedVector3Array();normals.resize(candidates.ids.size());normals.fill(Vector3.UP)
	var placed:Dictionary=cover.native.place(candidates.ids,candidates.points,normals)
	cover.boulders._samples[key]=placed;cover.boulders._publish(key)
	# Exclusion bytes are explicit even when no placement is blocked.
	var excluded:=PackedByteArray();excluded.resize(placed.ids.size())
	var expected:Dictionary=cover.native.pack_boulders(placed.ids,placed.transforms,excluded,[PackedVector3Array(),PackedVector3Array(),PackedVector3Array(),PackedVector3Array()])
	var exact:=not expected.is_empty()
	for part in expected.get("owners",[]):
		for i in part.ids.size():exact=cover.rock_collision.get_instance(part.ids[i])==part.transforms.slice(i*12,i*12+12) and exact
	check(exact and cover.boulders._published.has(key),"headless natural boulders retain the exact shared native IDs and transforms")
	var authored:=Transform3D(Basis.IDENTITY.scaled(Vector3(3,3,3)),Vector3(10,0,10));var identity:int=cover.removed.add(0,authored)
	var authored_poses:Array[Transform3D]=cover.removed.sample_transforms(key);var unsupported:=PackedByteArray();unsupported.resize(authored_poses.size())
	cover._publish(key,load("res://addons/world_ecosystem/boulder_horizon.gd").empty_rows(),authored_poses,unsupported)
	var authored_rows:Array=cover.removed.query(key);var physical:Dictionary=cover.native.boulder_rows(authored_rows[0])
	check(identity>0 and cover.resident[key][0]==authored_rows[0] and physical.ids.is_empty() and cover.rock_collision.get_instance(identity).is_empty(),"saved authored cover preserves the existing native collision-selection policy")
	check(cover.rock_collision.render_stats().resident_batches==0 and cover.rock_collision.render_stats().resident_transform_bytes==0,"authority natural/authored boulders allocate no render data")
	check(root.find_children("*","Camera3D",true,false).is_empty() and root.find_children("*","CanvasLayer",true,false).is_empty(),"collision composition creates no fake camera or HUD")
	forest.clear();forest.free();cover.free();terrain.free();structures.free();await process_frame;quit(1 if failures else 0)
