extends SceneTree
const Stream = preload("res://addons/volumetric_terrain/terrain_stream.gd")
const Codec = preload("res://addons/volumetric_terrain/mesh_codec.gd")

class FixedCut extends Stream:
	# Isolate publication from the quadtree's whole-world coverage requirement.
	func _update_cut(_covered:Dictionary={}) -> void:
		pass

class BudgetedCut extends FixedCut:
	# Original 0BSD regression: simulate one indivisible collision preparation
	# overrunning its slice, while retaining the real mesh/body publication path.
	var force_budget_overrun:=false
	func _prepare_piece()->bool:
		var finished:bool=super._prepare_piece()
		if finished and force_budget_overrun:
			OS.delay_usec(main_build_budget_us+1000)
			force_budget_overrun=false
		return finished

var world: Stream
var core: RefCounted
var recipes: RefCounted
var checks: Array[Dictionary] = []
var failures := 0
var timings: Array[Dictionary] = []

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks.append({"pass":ok,"name":label})
	if not ok: failures += 1
	print("PASS " if ok else "FAIL ",label)

func build(key: Vector3i, stamp: int) -> Dictionary:
	var start := Time.get_ticks_usec()
	var reply: PackedByteArray = core.execute(Codec.command(1,[key.x,key.y,key.z,1]))
	assert(Codec.reply_ok(reply))
	var data: Dictionary = Codec.decode_mesh(reply.slice(16))
	assert(not data.has("error"))
	var prepared: Dictionary = recipes.prepare(data.faces,1024)
	data.merge({"kind":"mesh","epoch":world.epoch,"stamp":stamp,"worker_ms":0.0,"collision_pieces":prepared.pieces})
	timings.append({"stage":"build_decode_recipes","ms":(Time.get_ticks_usec()-start)/1000.0})
	return data

func drain() -> void:
	var start := Time.get_ticks_usec()
	var calls := 0
	while not world.staging.is_empty() or not world.preparation.is_empty():
		world._drain_staging()
		calls += 1
		assert(calls<1000)
	timings.append({"stage":"drain_staging","ms":(Time.get_ticks_usec()-start)/1000.0,"calls":calls})

func physics_hits(entries: Dictionary, label: String) -> Array[float]:
	# physics_frame fires before simulation; observe after it has processed updates.
	await physics_frame
	await process_frame
	var heights: Array[float] = []
	for key in world.visible_cut:
		var x: float = 1295.0 if key.x==1280 else 1297.0
		var z: float = 1295.0 if key.y==1280 else 1297.0
		var query := PhysicsRayQueryParameters3D.create(Vector3(x,300,z),Vector3(x,0,z),1)
		var hit: Dictionary = world.get_world_3d().direct_space_state.intersect_ray(query)
		var matches: bool=not hit.is_empty() and hit.get("collider")==entries[key].body
		if entries[key].has("bricks"):
			for child: Dictionary in entries[key].bricks.values(): matches=matches or (not hit.is_empty() and hit.get("collider")==child.body)
		check(matches,label+" %s" % key)
		heights.append(float(hit.position.y) if not hit.is_empty() else -1.0)
	return heights

func run() -> void:
	GDExtensionManager.load_extension("res://addons/volumetric_terrain/terrain_core.gdextension")
	core = ClassDB.instantiate("TerrainCore")
	recipes = ClassDB.instantiate("NativeTerrainCollision")
	world = BudgetedCut.new()
	world.backend.collision_recipes=recipes
	root.add_child(world)
	world.set_process(false)
	world.material = StandardMaterial3D.new()
	for z in [1280,1296]:
		for x in [1280,1296]: world.visible_cut.append(Vector3i(x,z,16))
	var originals: Dictionary = {}
	for key in world.visible_cut:
		world._receive(build(key,0))
		drain()
		originals[key] = world.tiles[key]
	check(world.tiles.size()==4,"four native fine regions installed")
	for key in world.visible_cut:
		check(originals[key].node.visible and originals[key].body.collision_layer==1,"initial visual and collider active %s" % key)
		check(PhysicsServer3D.body_get_space(originals[key].body.get_rid()).is_valid(),"published terrain compound is registered in physics")
	var old_heights: Array[float] = await physics_hits(originals,"physics ray sees original collider")
	for key in world.visible_cut:
		world._set_active(originals[key],false)
		check(originals[key].body.collision_layer==0 and PhysicsServer3D.body_get_space(originals[key].body.get_rid()).is_valid(),"cached compound stays registered without collision participation")
		world._set_active(originals[key],true)
		check(originals[key].body.process_mode==Node.PROCESS_MODE_INHERIT and originals[key].body.collision_layer==1,"cached compound reactivation preserves prepared physics ownership")
	# An obsolete reply must not clear a newer in-flight request or enter staging.
	var first: Vector3i = world.visible_cut[0]
	world.stamps[first] = 1
	world.in_flight[first] = Vector2i(world.epoch,1)
	world._receive({"kind":"mesh","key":first,"epoch":world.epoch,"stamp":0})
	world._receive({"kind":"mesh","key":first,"epoch":world.epoch-1,"stamp":1})
	check(world.staging.is_empty() and world.in_flight[first]==Vector2i(world.epoch,1),"obsolete stamp and epoch preserve newer request")
	# Invalidate after upload starts but before collision preparation completes.
	var stale := build(first,1)
	var abandoned: Dictionary = world._begin_entry(stale)
	world.preparation = {"data":stale,"entry":abandoned,"piece_at":0}
	world.stamps[first] = 2
	drain()
	check(world.tiles[first]==originals[first] and not abandoned.node.visible and abandoned.body.collision_layer==0,"stale preparation cannot replace live visual or collision")
	var point := Vector3(1296,0,1296)
	point.y = core.execute(Codec.point_command(point)).decode_float(12)
	var edit: PackedByteArray = core.execute(Codec.brush(point,point,4,0,false,1))
	check(Codec.reply_ok(edit) and edit.decode_u32(16)>0,"boundary excavation changes native field")
	world.pending_edit = true
	world.edit_ticket = 3
	world.edit_started_us = Time.get_ticks_usec()
	world.batch_remaining = 4
	world.geometry_lo = point-Vector3.ONE*9
	world.geometry_hi = point+Vector3.ONE*9
	for owner:Vector3i in world.visible_cut:
		world._edit_visible_owners[owner]=true
		world._edit_owner_cells[Vector2i(owner.x,owner.y)]=owner
	world.reserve_joint_edit(3,[AABB(point-Vector3.ONE*9,Vector3.ONE*18)])
	var changed := 0
	for key in world.visible_cut:
		world.stamps[key] = 3
		var data := build(key,3)
		if data.arrays[Mesh.ARRAY_VERTEX] != originals[key].arrays[Mesh.ARRAY_VERTEX]: changed += 1
		data.kind = "edit_chunk"
		data.ticket = 3
		world._receive(data)
		drain()
		var prepared_body:StaticBody3D=world.staged_batch[key].body
		if world.staged_batch[key].has("resident_swap"):
			var slot:Dictionary=world.staged_batch[key].resident_swap
			check(not slot.applied and prepared_body==originals[key].body and prepared_body.collision_layer==1,"resident body keeps its old shapes during preparation")
		else:
			check(prepared_body.collision_layer==0 and PhysicsServer3D.body_get_space(prepared_body.get_rid()).is_valid(),"replacement compound prepares incrementally on collision layer zero")
		var untouched := true
		for old_key in originals:
			untouched = untouched and world.tiles[old_key]==originals[old_key] and originals[old_key].node.visible and originals[old_key].body.collision_layer==1
		check(untouched,"old complete batch stays active during preparation %s" % key)
	check(changed==4,"excavation changes all four neighboring meshes")
	check(world.batch_remaining==0 and world.staged_batch.size()==4 and world.pending_edit,"prepared batch waits for worker completion")
	var held_heights: Array[float] = await physics_hits(originals,"prepared replacement remains absent from physics queries")
	check(old_heights==held_heights,"physics surface remains unchanged before commit")
	world._receive({"kind":"edit_done","epoch":world.epoch,"ticket":2})
	check(world.pending_edit and world.staged_batch.size()==4,"obsolete completion cannot publish batch")
	world._receive({"kind":"edit_done","epoch":world.epoch,"ticket":3,"build_total_ms":0.0,"worker_finished_us":Time.get_ticks_usec()})
	check(world.pending_edit and world.joint_edit_pending(),"terrain completion waits for joint water readiness")
	check(not world.publish_joint_edit(3,func()->bool:return false),"failed water handoff retains the prior revision")
	check(world.publish_joint_edit(3,func()->bool:return true),"matching water and terrain hand off together")
	world._drain_staging()
	check(not world.pending_edit and world.published_revision==1 and world.staged_batch.is_empty(),"matching completion publishes once")
	for old_key in originals:
		check((originals[old_key].body==world.tiles[old_key].body or not PhysicsServer3D.body_get_space(originals[old_key].body.get_rid()).is_valid()) and PhysicsServer3D.body_get_space(world.tiles[old_key].body.get_rid()).is_valid(),"publication replaces physics ownership without a ghost compound")
	world._receive({"kind":"edit_done","epoch":world.epoch,"ticket":3,"build_total_ms":0.0,"worker_finished_us":Time.get_ticks_usec()})
	check(world.published_revision==1,"duplicate completion cannot republish the finished transaction")
	for key in world.visible_cut:
		var current: Dictionary = world.tiles[key]
		check(current.stamp==3 and current.node.visible and current.body.collision_layer==1 and (originals[key].node==current.node or (not originals[key].node.visible and originals[key].body.collision_layer==0)),"visual and collision activation switch together %s" % key)
	var new_heights: Array[float] = await physics_hits(world.tiles,"physics ray sees replacement collider")
	var lower_hits := 0
	for i in range(4):
		if new_heights[i]<old_heights[i]-0.01: lower_hits += 1
	check(lower_hits==4,"all four physics rays observe the excavated surface")
	world._edit_visible_owners.clear()
	world._edit_owner_cells.clear()
	await check_publication_budget(point)
	check_streamed_return()
	world.shutdown()
	world.free()
	await process_frame
	DirAccess.make_dir_recursive_absolute("res://reports")
	var file := FileAccess.open("res://reports/terrain_publication_probe.json",FileAccess.WRITE)
	file.store_string(JSON.stringify({"failures":failures,"checks":checks,"timings":timings,"old_ray_heights":old_heights,"new_ray_heights":new_heights,"scope":"Headless existing-stream publication with four native 16 m fixtures, fixed visible cut and physics-step ray queries. No worker scheduling, quadtree transitions, draw/GPU, new mesher, endurance or FPS qualification."},"  "))
	file.close()
	print("TERRAIN_PUBLICATION_PROBE failures=",failures," checks=",checks.size())
	quit(0 if failures==0 else 1)

func check_publication_budget(point:Vector3)->void:
	var previous:Dictionary=world.tiles.duplicate()
	var edit:PackedByteArray=core.execute(Codec.brush(point,point,5,0,false,1))
	check(Codec.reply_ok(edit) and edit.decode_u32(16)>0,"second boundary excavation supplies real replacement geometry")
	world.pending_edit=true;world.edit_ticket=4;world.batch_remaining=4
	world.edit_started_us=Time.get_ticks_usec();world.edit_worker_done=false
	world._receive({"kind":"edit_done","epoch":world.epoch,"ticket":4,"build_total_ms":0.0,"worker_finished_us":Time.get_ticks_usec()})
	check(world.pending_edit and world.edit_worker_done,"early worker completion waits for prepared geometry")
	for at in world.visible_cut.size():
		var key:Vector3i=world.visible_cut[at];world.stamps[key]=4
		var data:=build(key,4);data.kind="edit_chunk";data.ticket=4
		world._receive(data)
		if at==world.visible_cut.size()-1:world.set("force_budget_overrun",true)
		drain()
	check(world.pending_edit and world.batch_remaining==0 and world.staged_batch.size()==4 and world.published_revision==1,"exhausted preparation slice defers the atomic publication unit")
	var old_intact:=true
	for key in previous:
		old_intact=old_intact and world.tiles[key]==previous[key] and previous[key].node.visible and previous[key].body.collision_layer==1
	check(old_intact,"overrun cannot partially switch visuals or colliders")
	await physics_hits(previous,"deferred publication keeps the complete old physical surface")
	world._drain_staging()
	check(not world.pending_edit and world.staged_batch.is_empty() and world.published_revision==2,"next available build slice publishes the complete batch once")
	await physics_hits(world.tiles,"budgeted publication exposes all replacement colliders")
	# A small prepared batch still commits in the same drain call when it fits;
	# the correction must not impose an unconditional extra frame of latency.
	world.main_build_budget_us=1000000
	world.pending_edit=true;world.edit_ticket=5;world.batch_remaining=1;world.edit_worker_done=false
	world._receive({"kind":"edit_done","epoch":world.epoch,"ticket":5,"build_total_ms":0.0,"worker_finished_us":Time.get_ticks_usec()})
	var first:Vector3i=world.visible_cut[0];world.stamps[first]=5
	var small:=build(first,5);small.kind="edit_chunk";small.ticket=5
	world._receive(small);world._drain_staging()
	check(not world.pending_edit and world.published_revision==3,"available budget preserves same-call publication")
	world._drain_staging()
	check(world.published_revision==3,"a consumed publication cannot run twice")

# Feed a fresh copy from the native decoder each time. Equal version numbers
# or a shared array reference must never be enough to reuse a live collider.
func check_streamed_return() -> void:
	var key := Vector3i(1280, 1344, 32)
	world.visible_cut.append(key)
	world._receive(build(key, 0))
	drain()
	var entry: Dictionary = world.tiles[key]
	var body: StaticBody3D = entry.body
	var mesh: Mesh = entry.node.mesh
	var bytes := world.cache_bytes
	var retired := world.retired_nodes.size()
	var pieces := body.get_child_count()
	check(pieces > 1, "return crosses a native collision piece boundary")

	world._set_active(entry, false)
	entry.dirty = true
	world.stamps[key] = 1
	world._receive(build(key, 1))
	drain()
	var current: Dictionary = world.tiles[key]
	check(current.body == body and current.node.mesh == mesh, "equal return preserves both registered resources")
	check(current.stamp == 1 and not current.dirty and current.node.visible and current.body.collision_layer == 1, "return activates the complete new revision")
	check(world.cache_bytes == bytes and world.retired_nodes.size() == retired and not world.staging_versions.has(key), "return creates no retirement or staging debt")

	world.stamps[key] = 2
	var reversed := build(key, 2)
	reversed.collision_pieces.reverse()
	world._receive(reversed)
	drain()
	current = world.tiles[key]
	check(current.body != body and body.collision_layer == 0, "piece order change replaces the body")
	check(current.body.get_child(0).shape.get_faces() == reversed.collision_pieces[0].get_faces(), "new first piece uses the incoming faces")
	body = current.body
	mesh = current.node.mesh
	world.stamps[key] = 3
	var relit := build(key, 3)
	relit.collision_pieces.reverse()
	var uv: PackedVector2Array = relit.arrays[Mesh.ARRAY_TEX_UV]
	uv[0].x += 0.125
	relit.arrays[Mesh.ARRAY_TEX_UV] = uv
	world._receive(relit)
	drain()
	current = world.tiles[key]
	check(current.body == body and current.node.mesh != mesh and current.arrays[Mesh.ARRAY_TEX_UV] == uv, "changed lighting replaces only the surface")
	body = current.body
	world.stamps[key] = 4
	var obsolete := build(key, 4)
	world._receive(obsolete)
	world.stamps[key] = 5
	drain()
	check(world.tiles[key].stamp == 3 and world.tiles[key].body == body, "stale queued return cannot publish a revision")

	# Changing a shape without changing the saved mesh must still be detected.
	var first := body.get_child(0) as CollisionShape3D
	first.shape.backface_collision = false
	var corrected := build(key, 5)
	corrected.collision_pieces.reverse()
	world._receive(corrected)
	drain()
	current = world.tiles[key]
	check(current.body != body and current.body.get_child(0).shape.backface_collision, "mutated collision shape cannot be retained")
	body = current.body
	world.lighting_in_flight[key] = 6
	world.stamps[key] = 6
	var overlapping := build(key, 6)
	overlapping.collision_pieces.reverse()
	world._receive(overlapping)
	drain()
	check(world.tiles[key].body != body and world.tiles[key].stamp == 6, "pending lighting forces regular publication")
	world.lighting_in_flight.erase(key)

	# A node can remain a child after its collision object leaves the space.
	# Simulate the removal used by budgeted retirement, then return the same
	# complete packet. A reported current stamp must have real support.
	body = world.tiles[key].body
	body.process_mode = Node.PROCESS_MODE_DISABLED
	check(body.is_inside_tree() and not PhysicsServer3D.body_get_space(body.get_rid()).is_valid(), "detached physics owner remains in the scene")
	world.stamps[key] = 7
	var detached := build(key, 7)
	detached.collision_pieces.reverse()
	world._receive(detached)
	drain()
	current = world.tiles[key]
	check(current.body != body and PhysicsServer3D.body_get_space(current.body.get_rid()) == world.get_world_3d().space, "disabled owner cannot claim a current floor")
	body = current.body
	world.stamps[key] = 8
	body.position.y += 0.125
	var shifted := build(key, 8)
	shifted.collision_pieces.reverse()
	world._receive(shifted)
	drain()
	current = world.tiles[key]
	check(current.body != body and current.body.transform == Transform3D.IDENTITY, "translated collider cannot inherit a current stamp")
	var start := Vector3(key.x + 16, 300, key.y + 16)
	var query := PhysicsRayQueryParameters3D.create(start, start - 400.0 * Vector3.UP, 1)
	var hit := world.get_world_3d().direct_space_state.intersect_ray(query)
	check(hit.get("collider") == current.body, "returned support belongs to the published body")
