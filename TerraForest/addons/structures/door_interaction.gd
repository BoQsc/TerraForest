# SPDX-License-Identifier: 0BSD
extends Node
## Native motion/collision; compact authored door hardware rigs only while moving.
const LEGACY_KEY := "architecture/wooden_door/v1"
const MOTION := preload("res://addons/structures/props/world_art.gd").MOTION
signal motion_changed(entry:Dictionary,ids:PackedInt64Array)
# Separate starts from per-frame collision transitions and late-join restore.
signal swing_started(point:Vector3,opening:bool)
var advancing:Node3D
var _shared:=false
var _authority:=true
# Retain these aliases for existing world-generation clients and saved worlds.
var state: RefCounted
var collection: Node3D
var game: Node
var types: Dictionary = {}
var _by_collection: Dictionary = {}

func prepare(world: Node) -> bool:
	game = world
	game.add_child(self)
	set_physics_process(game.has_method("_model_edit_available"))
	var providers: Array[Dictionary] = []
	for id: String in game.structures.object_definitions:
		var definition: Dictionary = game.structures.object_definitions[id]
		if definition.behavior.type != "hinged_door": continue
		var batch: Node3D = game.structures.model(id)
		var hinges: RefCounted = ClassDB.instantiate("NativeHingedDoors")
		var pivot: Array = definition.behavior.pivot
		if batch == null or not hinges.configure(definition.bounds, Vector3(pivot[0], pivot[1], pivot[2]), definition.behavior.opening_degrees): return false
		if not hinges.configure_animation(MOTION.get_meta("open_curve"),MOTION.get_meta("close_curve")):return false
		var entry := {"id":id, "collection":batch, "state":hinges, "definition":definition,"visuals":{},"held":{}}
		if ClassDB.class_exists("NativeContainerStore") and ClassDB.class_exists("NativePlayerInventory"):
			var locks=preload("res://addons/structures/door_locks.gd").new()
			if locks.store==null:return false
			entry.locks=locks
			var reinforcement=preload("res://addons/structures/door_reinforcement.gd").new()
			add_child(reinforcement);reinforcement.configure(batch,locks,definition.bounds);entry.reinforcement=reinforcement
			providers.append({"name":"door_lock_"+id.sha256_text().left(32),"capture":locks.capture_storage_snapshot,"restore":locks.restore_storage_snapshot,"validator":locks,"empty":locks.capture_storage_snapshot()})
		types[id] = entry
		_by_collection[batch.get_instance_id()] = entry
		# Stable model-ID digest avoids cross-type placement-ID collisions.
		var section := "door_hinges" if id == LEGACY_KEY else "door_" + id.sha256_text().left(40)
		# A joining player needs the closed reference and clip time alongside
		# the model pose. The lock ledger remains a separate private owner.
		providers.append({"name":section, "capture":hinges.capture_storage_snapshot, "restore":hinges.restore_storage_snapshot, "validator":hinges, "empty":hinges.capture_storage_snapshot(), "public_state":true})
		if id == LEGACY_KEY:
			state = hinges
			collection = batch
	return collection != null and game.persistence.register_components(providers)

func for_collection(batch: Object) -> Dictionary:
	return _by_collection.get(batch.get_instance_id(), {}) if is_instance_valid(batch) else {}

func aimed(hit: Dictionary) -> Dictionary:
	var entry := for_collection(hit.get("collider"))
	if entry.is_empty() or not hit.has("rid"): return {}
	var identity: int = entry.collection.placement_for_body(hit.rid)
	if identity <= 0: return {}
	return {"identity":identity, "type":entry}

func aimed_id(hit: Dictionary) -> int:
	return aimed(hit).get("identity", 0)

func describe(hit: Dictionary) -> String:
	var target := aimed(hit)
	if target.is_empty(): return ""
	var entry: Dictionary = target.type
	if lock_for(entry.collection,target.identity)!=null:return "E · Unlock reinforced door (lockpick) · Hit to break boards"
	if entry.held.has(target.identity):return "Door swing blocked"
	if entry.id==LEGACY_KEY and not entry.state.is_open(target.identity) and "quests" in game and game.quests.at_shift_gate(hit.get("position",Vector3.INF)):
		return "E · Ring shift bell and open the uphill shortcut"
	return "E · %s %s%s" % ["Close" if entry.state.is_open(target.identity) else "Open", entry.definition.name.to_lower()," (swing blocked)" if entry.state.is_blocked(target.identity) else ""]

func lock_for(batch:Node3D,identity:int)->RefCounted:
	var entry:=for_collection(batch)
	var locks:RefCounted=entry.get("locks")
	return locks if locks!=null and locks.stage(identity)>0 else null

func refresh_locks()->void:
	for entry:Dictionary in types.values():
		if entry.has("locks"):entry.locks.invalidate()
		if entry.has("reinforcement"):entry.reinforcement.invalidate()

func forget(batch: Node3D, identity: int) -> void:
	var entry := for_collection(batch)
	if not entry.is_empty():
		entry.state.forget(identity)
		entry.held.erase(identity)
		if entry.has("locks"):entry.locks.forget(identity)

func _swing_region(entry:Dictionary,leaf:AABB)->AABB:
	var hinge:=_vector(entry.definition.behavior.pivot)
	var extent:Vector3=(leaf.position-hinge).abs().max((leaf.end-hinge).abs())
	var radius:=Vector2(extent.x,extent.z).length()
	var half:=Vector3(radius,extent.y,radius)
	return AABB(hinge-half,half*2.0)

## Session pawns are on their own physics layer. The native hinge accepts
## one protected box, so conservatively merge only nearby other players.
func peer_protection(entry:Dictionary,pose:PackedFloat32Array,operator_body:CharacterBody3D,players:Array)->AABB:
	var transform:Transform3D=entry.collection.global_transform*_pose(pose)
	var nearby:=transform*_swing_region(entry,entry.definition.bounds)
	var operator_box:=AABB(operator_body.global_position+Vector3(-.4,0,-.4),Vector3(.8,1.8,.8))
	var result:=AABB()
	for bounds:AABB in players:
		if bounds==operator_box or not bounds.intersects(nearby):continue
		result=bounds if not result.has_volume() else result.merge(bounds)
	return result

func try_interact(shared_hit: Variant = null) -> bool:
	# E uses the on-foot interaction rules even when the equipped firearm
	# owns both mouse buttons and excludes model editing.
	if not game._on_foot_available(): return false
	var start: Vector3 = game.camera.global_position
	var hit: Dictionary = game.structures.blocks.raycast_scene(start, start-game.camera.global_basis.z*3, 7, [game.player.get_rid()], true) if shared_hit == null else shared_hit
	var target := aimed(hit)
	if target.is_empty(): return false
	var entry: Dictionary = target.type
	var locks:=lock_for(entry.collection,target.identity)
	if locks!=null:
		var unlocked:Dictionary=locks.attempt(target.identity,game.player_hud.inventory)
		if unlocked.ok:game.terrain.changed_since_save=true;game.player_hud.refresh()
		if not unlocked.opened:
			game._show_lake_notice("Lockpick broke · Try another or break the reinforcement" if unlocked.get("broken_pick",false) else "Locked · Use a lockpick or break the reinforcement")
			return true
	var result:=start_swing(entry,target.identity,AABB())
	game._show_lake_notice(result.reason)
	return true

func start_swing(entry:Dictionary,identity:int,guarded:AABB)->Dictionary:
	var result:Dictionary=entry.state.animate_toggle(entry.collection,identity,guarded)
	if result.ok:
		game.terrain.changed_since_save=true
		_sync_visuals(entry)
		if result.open:_shift_bell(entry,identity,true)
		if swing_started.has_connections():
			var pose:PackedFloat32Array=entry.collection.get_instance(identity)
			if pose.size()==12:swing_started.emit(_pose(pose).origin,result.open)
		motion_changed.emit(entry,PackedInt64Array([identity]))
	return result

func publish_boards(cursors:Dictionary,send:Callable)->void:
	for asset:String in types:
		var locks:RefCounted=types[asset].get("locks")
		if locks==null:continue
		if not cursors.has(asset):cursors[asset]={}
		if locks.publish(asset,cursors[asset],send):return

func receive_boards(fields:Array)->void:
	if fields.size()!=5 or not fields[1] is String or not fields[2] is int or not fields[3] is bool or not fields[4] is PackedByteArray:return
	var locks:RefCounted=types.get(fields[1],{}).get("locks")
	if locks!=null:locks.receive(fields[2],fields[3],fields[4])

func set_shared(active:bool,authority:bool=false)->void:
	if not active:
		for entry:Dictionary in types.values():
			if entry.has("locks"):entry.locks.detach()
	_shared=active
	_authority=not active or authority
	set_physics_process(active or game.has_method("_model_edit_available"))

func _physics_process(delta:float)->void:
	if not is_instance_valid(game) or game.loading_active or game.shutdown_requested or not game.terrain.world_ready:return
	if not _shared and (game.session_menu.pauses_world() or not game.app_focused):return
	update(delta)

func update(delta:float)->void:
	for entry:Dictionary in types.values():
		if entry.has("reinforcement") and game.get("player")!=null:entry.reinforcement.set_focus(game.player.global_position)
		if entry.state.moving_count()>0:_advance(entry,delta)
		_sync_visuals(entry)

func _advance(entry:Dictionary,delta:float)->void:
	var before:Dictionary={}
	if motion_changed.has_connections():
		for identity:int in entry.state.moving_ids():before[identity]=entry.state.is_blocked(identity)
	# The native owner emits synchronous obstacle updates for collision and
	# navigation. Only transitions belong in the shared world journal.
	advancing=entry.collection
	var changed:int=entry.state.advance(entry.collection,delta,_authority)
	advancing=null
	if changed>0:game.terrain.changed_since_save=true
	if before.is_empty():return
	var transitions:=PackedInt64Array()
	for identity:int in before:
		if not entry.state.is_moving(identity) or before[identity]!=entry.state.is_blocked(identity):
			if entry.collection.get_instance(identity).size()==12:transitions.append(identity)
	if not transitions.is_empty():motion_changed.emit(entry,transitions)

func _shift_bell(entry:Dictionary,identity:int,authority:bool)->void:
	if entry.get("id","")!=LEGACY_KEY or not is_instance_valid(game) or not "quests" in game or not is_instance_valid(game.quests):return
	var pose:PackedFloat32Array=entry.collection.get_instance(identity)
	if pose.size()==12:game.quests.ring_shift_bell(_pose(pose).origin,authority)

func sync_shared_motion(entry:Dictionary,ids:PackedInt64Array)->void:
	# Only the host knows when its blocker leaves. Keep the rig at the
	# received time without letting local physics restart that leaf.
	for identity:int in ids:
		entry.held.erase(identity)
		if entry.state.is_moving(identity) and entry.state.is_open(identity) and not entry.state.is_blocked(identity):_shift_bell(entry,identity,false)
	_sync_visuals(entry)
	for identity:int in ids:
		if entry.state.is_blocked(identity):
			entry.held[identity]=true
			entry.state.forget(identity)

func shared_edit_bounds(batch:Node3D,bounds:AABB)->AABB:
	# Removal publishes the collider alone. A guest may still have the lever
	# outside that box or be at another angle. Include the whole moving rig
	# before the synchronous removal callback retires its last transform.
	var entry:=for_collection(batch)
	if entry.is_empty():return bounds
	for identity:int in entry.visuals:
		if not batch.get_instance(identity).is_empty():continue
		var rig:Node3D=entry.visuals[identity]
		var pose:=rig.transform*_visual_fit(entry.definition.visual).affine_inverse()
		var full:AABB=entry.definition.bounds.merge(batch.survey_prototype_bounds())
		var swept:=pose*_swing_region(entry,full)
		if swept.intersects(bounds):bounds=bounds.merge(swept)
	return bounds

func retry_shared_edit(batch:Node3D,patch:PackedByteArray,token:Dictionary)->Dictionary:
	# A rig masks its batched leaf. A host removal can arrive while that
	# visual mask is still active. Release just the rig masks for this
	# synchronous retry. Native removal protections remain in force.
	var entry:=for_collection(batch)
	if entry.is_empty() or entry.visuals.is_empty():return {"ok":false,"reason":"protected"}
	for identity:int in entry.visuals:batch.set_instance_visual_hidden(identity,false)
	var result:Dictionary=batch.restore_placement_patch(patch,token.revision,token.owner)
	if result.ok:
		for identity:int in entry.visuals:
			if batch.get_instance(identity).is_empty():forget(batch,identity)
	_sync_visuals(entry)
	return result

func _vector(value:Array)->Vector3:return Vector3(value[0],value[1],value[2])
func _pose(values:PackedFloat32Array)->Transform3D:
	return Transform3D(Basis(Vector3(values[0],values[4],values[8]),Vector3(values[1],values[5],values[9]),Vector3(values[2],values[6],values[10])),Vector3(values[3],values[7],values[11]))

func _visual_fit(visual:Dictionary)->Transform3D:
	return Transform3D(Basis.from_euler(_vector(visual.get("rotation_degrees",[0,0,0]))*PI/180.0).scaled(_vector(visual.get("scale",[1,1,1]))),_vector(visual.get("offset",[0,0,0])))

func _sync_visuals(entry:Dictionary)->void:
	for identity:int in entry.visuals.keys():
		if entry.held.has(identity) and entry.collection.get_instance(identity).size()==12:
			if not entry.collection.is_instance_visual_hidden(identity):entry.collection.set_instance_visual_hidden(identity,true)
			continue
		if not entry.state.is_moving(identity) or entry.collection.get_instance(identity).size()!=12:
			entry.collection.set_instance_visual_hidden(identity,false)
			entry.visuals[identity].hide();entry.visuals[identity].queue_free();entry.visuals.erase(identity)
	# A loose replacement owns its visual. Never substitute door hardware over it.
	if entry.definition.visual.source!="builtin:wooden_door":return
	for identity:int in entry.state.moving_ids():
		var values:PackedFloat32Array=entry.collection.get_instance(identity)
		if values.size()!=12:continue
		var motion:Dictionary=entry.state.motion_state(identity)
		if not entry.visuals.has(identity):
			var rig:Node3D=MOTION.instantiate();entry.collection.add_child(rig);entry.visuals[identity]=rig
		var rig:Node3D=entry.visuals[identity]
		rig.transform=_pose(values)*_visual_fit(entry.definition.visual)
		var player:AnimationPlayer=rig.get_node("AnimationPlayer")
		if player.assigned_animation!=motion.clip:player.assigned_animation=motion.clip
		player.seek(motion.time,true)
		if not entry.collection.is_instance_visual_hidden(identity):entry.collection.set_instance_visual_hidden(identity,true)

func breakable_bodies(limit: int = 64) -> Array[RID]:
	return breakable_navigation(limit).bodies

func breakable_navigation(limit: int = 64) -> Dictionary:
	var bodies:Array[RID]=[]
	var bounds:Array[AABB]=[]
	var result:Dictionary={"bodies":bodies,"bounds":bounds}
	for entry: Dictionary in types.values():
		if not entry.definition.behavior.zombie_breakable: continue
		for identity: int in entry.collection.collision_identities():
			if bodies.size() >= limit: return result
			if entry.state.is_open(identity) or entry.collection.is_removal_protected(identity): continue
			var rid: RID = entry.collection.collision_body_for(identity)
			if rid.is_valid():
				bodies.append(rid);bounds.append(entry.collection.instance_obstacle_bounds(identity))
	return result
