# SPDX-License-Identifier: 0BSD
extends Node

const Blackridge=preload("res://addons/exploration/coal_mine.gd")
const Plan = preload("res://addons/world_runtime/location_reset_plan.gd")
const Capture = preload("res://addons/world_runtime/location_capture.gd")
signal completed(result: Dictionary)
var game: Node
var busy := false
var phase := "idle"
var last_result: Dictionary = {}
var plan: RefCounted
var batch: RefCounted
var worker: Thread
var cancelled := false
var _paused: Dictionary = {}
var _streaming_paused := false
var _started := 0
var _checkpoint := false
var _mutated := false
var _epoch := -1
var _physics_enabled := false
var _shared:Dictionary={}
var _pages:Array=[]

# Only the repeatable quest reset requires a vacant site. A confirmed
# world update runs while simulation and input are suspended.
func exclusion(location: Dictionary) -> String:
	var bounds:AABB=location.bounds.grow(1.0)
	if bounds.intersects(AABB(game.player.global_position-Vector3(.34,0,.34),Vector3(.68,1.8,.68))):return "Step outside the location before resetting it."
	if game.world_vehicle.overlaps_edit(bounds):return "Move vehicles outside the location before resetting it."
	var occupied:="Another inhabitant is inside the location."
	var owned: PackedInt64Array = game.zombies.population.store.authored_identities(location.residents)
	if game.corpse_loot.store.foreign_corpse_in_region(bounds,owned):return "An unrelated corpse is inside the location."
	var radius: float = Vector2(bounds.size.x,bounds.size.z).length()*.5+3
	var residents: Array = game.zombies.population.store.nearby(bounds.get_center(),radius)
	if radius>96 or residents.size()>=32:return "Location occupancy exceeds the checked query budget."
	for resident: Dictionary in residents:
		if not owned.has(int(resident.id)) and resident.state<2 and bounds.grow(2).has_point(resident.position):return occupied
	var actors: Dictionary = game.actors.store.query_sphere(bounds.get_center(),radius,1024,4096)
	if not actors.ok or not actors.complete:return "Location occupancy is not ready."
	for identity: int in actors.ids:
		if bounds.grow(1).has_point(game.actors.store.get_position(identity)):return occupied
	var query := PhysicsShapeQueryParameters3D.new()
	var shape := BoxShape3D.new();shape.size=bounds.size
	query.shape=shape;query.transform=Transform3D(Basis.IDENTITY,bounds.get_center())
	query.collision_mask=8|game.zombies.CHARACTER_LAYER|game.zombies.RAGDOLL_LAYER
	var excluded: Array[RID] = []
	var bodies: Array = game.zombies.residents.duplicate()
	bodies.append_array(game.corpse_loot.active.values())
	for zombie: Node3D in bodies:
		if not is_instance_valid(zombie) or not owned.has(int(zombie.get_meta("world_zombie_id",0))):continue
		excluded.append(zombie.get_rid())
		for bone: PhysicalBone3D in zombie.physical_bones.values():excluded.append(bone.get_rid())
		for detached: RigidBody3D in zombie.detached_parts:
			if is_instance_valid(detached):excluded.append(detached.get_rid())
	query.exclude=excluded
	if not game.get_world_3d().direct_space_state.intersect_shape(query,1).is_empty():return "Another body is inside the location."
	return ""

var upgrading:=false
var stocking:=false
var _mine_interest:=false
var _previous_interest:=PackedVector3Array()

func _mine_pages(bounds:AABB)->bool:
	var buildings:Node=game.structures
	var center:=bounds.get_center()
	if not _mine_interest:
		_previous_interest=game.navigation_residency.service_points
		_mine_interest=true
		game.navigation_residency.set_service(PackedVector3Array([center]))
	buildings.step_region_paging(center)
	var first:Vector3i=Vector3i((bounds.position/64).floor())
	var last:Vector3i=Vector3i((bounds.end/64).ceil())
	for x in range(first.x,last.x):
		for z in range(first.z,last.z):
			for y in range(first.y,last.y):
				if not buildings.blocks.is_region_loaded(Vector3i(x,y,z)):return false
	for model:Node in buildings.model_collections().values():
		if not model.placement_neighborhood_ready(center,42):return false
	return true

static func matches_update(request:Dictionary,slot:String,archive:RefCounted)->bool:
	var mine:bool=request.get("lower_workings",false)==true or request.has("stop_at")
	if request.has("stop_at") and (not request.stop_at is Vector3 or not request.stop_at.is_finite()):return false
	if request.has("key")!=mine:return false
	if not mine and request.get("town_supplies",false)!=true:return false
	return request.has_all(["slot","checkpoint"]) and request.slot==slot \
		and request.checkpoint is PackedByteArray and request.checkpoint.size()==32 \
		and archive!=null and archive.checkpoint_identity()==request.checkpoint

func begin(shared:Dictionary={},update:Dictionary={}) -> Dictionary:
	if busy or game.loading_active or game.shutdown_requested or game.temporary_world or game.terrain.backend.readonly_snapshot or not game.terrain.world_ready or not game.terrain.latest_error.is_empty():return {"ok":false,"reason":"World is not ready to reset a location."}
	var state: Dictionary = game.quests.store.snapshot() if shared.is_empty() else shared.state
	var supplies:bool=update.get("town_supplies",false)==true
	if not update.is_empty():
		if not shared.is_empty() or game.motion_driver!=null or game.quests.session_view!=null or game.get_meta("session_view",false):
			return {"ok":false,"reason":"World updates require solo play."}
		if not game.terrain.snapshot_restore_ok or not matches_update(update,game.terrain.save_slot,game.terrain.backend.snapshot_codec):
			return {"ok":false,"reason":"The save changed. Review it again in Manage world."}
	if supplies and not game.storage.town_loot.can_enable_in(game):
		return {"ok":false,"reason":"Town supplies are already installed or no towns are available."}
	if update.has("key"):
		var old:Dictionary=game.quests.mine_entry()
		if old.is_empty() or old.key!=update.key:return {"ok":false,"reason":"The selected mine changed."}
		if update.get("lower_workings",false)==true:
			if old.residents.size()!=13 or old.containers.size()!=5 or not game.quests.can_restore_site(old):
				return {"ok":false,"reason":"This mine is already updated or has no matching original."}
			state["upgrade"]=true
		if update.has("stop_at"):
			if Blackridge.road_stop(game.generated_region.store.get_plan(),old).is_finite():
				return {"ok":false,"reason":"The road stop is already registered."}
			state["stop_at"]=update.stop_at
		state.key=old.key;state.location=old
	if update.is_empty():
		if state.phase!=1 or game.terrain.pending_edit or game.world_vehicle.driving or game.player_life.dead or not game._foundation_placement.is_empty() or game.site_preparation.status=="running":return {"ok":false,"reason":"Finish the current action before resetting the location."}
		if not game.world_vehicle.coasting.is_empty() or game.trader.ride.active():return {"ok":false,"reason":"Wait for moving vehicles before resetting the location."}
		var reason:=exclusion(state.location)
		if not reason.is_empty():return {"ok":false,"reason":reason}
	if not shared.is_empty() and not shared.source.reserve_location():return {"ok":false,"reason":"Wait for previous world updates to finish."}
	upgrading=not update.is_empty()
	stocking=supplies
	_shared=shared;_pages=[]
	busy=true;phase="checkpoint";cancelled=false;_checkpoint=false;_mutated=false;_started=Time.get_ticks_usec();_epoch=game.terrain.epoch
	last_result={};plan=null;batch=null
	game.trader.ui.close();game.storage.close();game.pack_storage.close();game.corpse_loot.ui.close()
	game.player_hud.set_open(false);game.session_menu.set_open(false)
	game._cancel_edit_input();game._begin_loading(loading_title())
	_physics_enabled=game.is_physics_processing();game.set_physics_process(false)
	game.zombies.update(0,game.player.global_position,false)
	game.actors.update_simulation(0,game.terrain.focus,false,game._actor_collision_ready)
	_run.call_deferred(state)
	return {"ok":true,"reason":""}

func loading_title()->String:
	if stocking:return "Applying world updates"
	return "Updating Blackridge" if upgrading else "Restoring quest location"

func cancel() -> void:
	if busy:cancelled=true

func _alive() -> bool:
	return is_inside_tree() and is_instance_valid(game) and not game.shutdown_requested and not game.terrain.stopping

func _wait(predicate: Callable, seconds: int = 60, allow_cancel: bool = true) -> bool:
	var deadline := Time.get_ticks_msec()+seconds*1000
	while _alive() and game.terrain.epoch==_epoch and game.terrain.latest_error.is_empty() and (not allow_cancel or not cancelled):
		if predicate.call():return true
		if Time.get_ticks_msec()>=deadline:return false
		await get_tree().process_frame
	return false

func _pause(node: Node) -> void:
	if _paused.has(node):return
	_paused[node]=node.process_mode;node.process_mode=Node.PROCESS_MODE_DISABLED

func _resume() -> void:
	for node: Node in _paused:
		if is_instance_valid(node):node.process_mode=_paused[node]
	_paused.clear()
	game.terrain.diagnostics_pause_streaming=_streaming_paused
	game.set_physics_process(_physics_enabled)
	game.lakes.release_location_reset()
	if game.model_paging!=null:game.model_paging.release_location()

func _idle() -> bool:
	return game.terrain.backend.status() in ["idle","cache_accounting"] and game.terrain.backend.queued()==0 and not game.terrain.pending_edit and not game.terrain.backend.publication_pending() and not game.terrain._manual_save_requested

func _save() -> bool:
	if not await _wait(_idle):return false
	var reply := {"received":false,"ok":false}
	var listener := func(ok:bool):reply.received=true;reply.ok=ok
	game.terrain.save_completed.connect(listener)
	game.terrain.save_world()
	var received := await _wait(func()->bool:return reply.received,60,false)
	if game.terrain.save_completed.is_connected(listener):game.terrain.save_completed.disconnect(listener)
	return received and reply.ok

func _run(state: Dictionary) -> void:
	_streaming_paused=game.terrain.diagnostics_pause_streaming
	game.terrain.diagnostics_pause_streaming=true
	_pause(game.ecosystem);_pause(game.ground_cover)
	if not await _wait(func()->bool:return not game.lakes._busy and game.lakes._builder==null and game.lakes._cached_task<0):
		await _recover("Water preparation did not settle.");return
	_pause(game.lakes)
	if not await _save():await _recover("Could not save the starting checkpoint.");return
	_checkpoint=true
	if upgrading and not state.get("upgrade",false):
		if game.quests.store.snapshot().revision!=state.revision:
			await _recover("The quest changed before the update.");return
		await _commit_updates(state)
		return
	if state.get("upgrade",false):
		phase="reading Blackridge"
		var lower:=Blackridge.layout(state.location)
		var entry:=Blackridge.lower_entry(state.location,lower) if not lower.is_empty() else {}
		if entry.is_empty() or not await _wait(_mine_pages.bind(entry.bounds),60):
			await _recover("Could not load the complete mine area.");return
	phase="preparing"
	if game.model_paging!=null and not await _wait(game.model_paging.hold_location):await _recover("Object pages did not settle.");return
	if not await _wait(_idle):await _recover("World work did not settle.");return
	worker=Thread.new()
	if worker.start(game.persistence.location_baselines.load_baseline.bind(state.key,Capture.definition(state.location)))!=OK:await _recover("Location original could not be read.");return
	while worker.is_alive():await get_tree().process_frame
	var original: Dictionary = worker.wait_to_finish();worker=null
	if not _alive():return
	if cancelled or game.terrain.epoch!=_epoch or not original.get("ok",false):await _recover("Location original is unavailable or the reset was cancelled.");return
	if not upgrading:
		var reason:=exclusion(state.location)
		if not reason.is_empty():await _recover(reason);return
	var current: Dictionary = game.quests.store.snapshot()
	if state.get("upgrade",false):
		var error:=await _upgrade(state,original.sections)
		if not error.is_empty():await _recover(error);return
		await _commit_updates(state);return
	if not _shared.is_empty():
		if not _shared.valid.call():await _recover("Party or quest changed before reset.");return
		_pages=Plan.public_pages(state.location.bounds,original.sections)
		if _pages.is_empty():await _recover("Location exceeds the shared update budget.");return
	elif current.revision!=state.revision or not game.quests.store.begin_reset(current.revision).ok:await _recover("Quest changed before reset.");return
	_mutated=true
	game.lakes.location_reset_hold=true
	var owned: PackedInt64Array = game.zombies.population.store.authored_identities(state.location.residents)
	game.corpse_loot.retire_location(owned);game.zombies.retire_location(owned)
	await get_tree().physics_frame
	await get_tree().process_frame
	if not _alive():return
	plan=Plan.new()
	var prepared: Dictionary = plan.prepare(Plan.context(game),state.location,original.sections)
	if not prepared.ok:await _recover("Location ownership: "+str(prepared.reason));return
	batch=plan.create_batch()
	if batch.status().phase!="prepared":await _recover("Reset plan is no longer current.");return
	for record: Dictionary in plan.protections:record.target.set_removal_protected(record.id,false)
	phase="restoring"
	while not batch.status().terminal and _alive() and not cancelled:
		batch.advance()
		await get_tree().process_frame
	if not _alive():return
	if cancelled or batch.status().phase!="restored":await _recover("Location reset cancelled or an owner rejected restoration.");return
	for record: Dictionary in plan.protections:record.target.set_removal_protected(record.id,record.original)
	if game.vegetation.falling_trees!=null:game.vegetation.falling_trees.clear_region(state.location.bounds)
	if game.ground_cover.fractures!=null:
		for operation: Dictionary in plan.operations:
			if operation.kind=="ground":game.ground_cover.fractures.refresh_damage(operation.arguments[1])
	game.doors.update(0)
	game.doors.refresh_locks()
	game.zombies.invalidate_navigation(state.location.bounds)
	phase="publishing"
	var revision: int = game.terrain.backend.native.field_patch_state().revision
	if not game.terrain.republish_native_region(state.location.bounds,revision):await _recover("Local terrain publication was unavailable.");return
	_resume()
	if not await _wait(func()->bool:return not game.terrain.pending_edit,120):await _recover("Local terrain publication did not complete.");return
	if not await _wait(func()->bool:return game._actor_collision_ready(state.location.bounds) and game.lakes.statistics().pending_regions==0 and not game.lakes._busy and game.lakes._builder==null,120):await _recover("Local contacts did not become ready.");return
	phase="saving"
	current=game.quests.store.snapshot()
	if not _shared.is_empty():
		if not _shared.valid.call() or not _shared.activate.call():await _recover("Party changed before activation.");return
	elif not game.quests.store.finish_reset(current.cycle,true,current.revision).ok:await _recover("Quest activation failed.");return
	game.terrain.changed_since_save=true
	if not await _save():await _recover("Reset save did not complete; reopening the authoritative checkpoint.");return
	_finish(true,"")

# All selected changes share the original checkpoint, one final save and
# the same recovery path. Never add a road stop as a side effect of mining.
func _commit_updates(state:Dictionary)->void:
	if cancelled or game.motion_driver!=null:
		await _recover("World update cancelled.");return
	if state.get("upgrade",false) and not Blackridge.extended(game.quests.mine_entry()):
		await _recover("The upgraded mine was missing from the quest journal.");return
	if state.has("stop_at"):
		var region:RefCounted=game.generated_region.store
		var placed:=Blackridge.install_stop(region,state.location,state.stop_at)
		if not placed or Blackridge.road_stop(region.get_plan(),state.location)!=state.stop_at:
			_mutated=_mutated or placed
			await _recover("The road stop could not be registered on the saved route.");return
		_mutated=true
	if stocking:
		await _stock_towns()
		return
	await _save_updates()

func _stock_towns()->void:
	phase="placing food and reading material"
	var ledger:RefCounted=game.storage.town_loot
	if cancelled or game.motion_driver!=null or not ledger.enable_supplies(game):
		await _recover("Could not start the town supply update.");return
	_mutated=true
	# Capture original furniture IDs while input is paused.
	if not ledger.stock_surfaces(game).ok:
		await _recover("Could not place town supplies.");return
	await _save_updates()

func _save_updates()->void:
	_resume()
	phase="saving"
	game.terrain.changed_since_save=true
	if not await _save():
		await _recover("World update could not be saved. Restoring checkpoint.");return
	if stocking:game.storage.set_process(true)
	_finish(true,"")

func _recover(reason: String) -> void:
	if not _alive():
		if is_instance_valid(game):game.terrain.backend.disable_snapshot_writes("Location reset interrupted")
		return
	if not game.terrain.latest_error.is_empty():reason+=" "+game.terrain.latest_error
	phase="recovering";_resume()
	if not _mutated:
		_finish(false,reason);return
	if not _checkpoint:
		game.terrain.backend.disable_snapshot_writes("Location reset has no verified checkpoint")
		game.terrain.latest_error=reason;_finish(false,reason);return
	game.terrain.recover_native_region()
	var deadline:=Time.get_ticks_msec()+120000
	while _alive() and (game.terrain.epoch==_epoch or not game.terrain.world_ready):
		if Time.get_ticks_msec()>=deadline or not game.terrain.latest_error.is_empty():
			game.terrain.backend.disable_snapshot_writes("Location recovery did not finish")
			game.terrain.latest_error="Location recovery failed; saved checkpoint preserved. "+reason
			_finish(false,game.terrain.latest_error);return
		await get_tree().process_frame
	if not _alive():return
	if not game.terrain.snapshot_restore_ok or not game.terrain.latest_error.is_empty():
		game.terrain.backend.disable_snapshot_writes("Location recovery rejected the saved checkpoint")
		game.terrain.latest_error="Location recovery failed; saved checkpoint preserved. "+reason
		_finish(false,game.terrain.latest_error);return
	_finish(false,reason)

func _finish(ok: bool, reason: String) -> void:
	busy=false;phase="complete" if ok else "cancelled" if cancelled else "failed"
	last_result={"ok":ok,"reason":reason,"phase":phase,"elapsed_us":Time.get_ticks_usec()-_started,"checkpoint":_checkpoint,"mutation_started":_mutated,"operations":plan.operations.size() if plan!=null else 0}
	if batch!=null:last_result["batch"]=batch.status()
	if not _shared.is_empty():
		var request:=_shared
		_shared={};request.source.finish_location(_pages if ok else [])
		_pages=[]
		request.finish.call(ok,reason)
	if _mine_interest:
		game.navigation_residency.set_service(_previous_interest)
		_mine_interest=false
	if upgrading:
		last_result["upgrade"]=true;upgrading=false
		if game.get("destination_guide")!=null:game.destination_guide.refresh()
		stocking=false
	else:game._show_lake_notice("Quest location restored" if ok else reason)
	completed.emit(last_result)

func _exit_tree() -> void:
	if worker!=null and worker.is_started():worker.wait_to_finish()

# Manage world requests this for a verified solo save. The ordinary
# checkpoint and recovery barrier owns the entire edit.
# Only the area below the old baseline needs a new rock template. Generate
# it in a detached native field and copy only the selected tiles. No brush
# ever fills outside the mine in the live world.
func _prepare_lower(band:AABB)->String:
	var field:RefCounted=game.terrain.backend.native
	var survey:RefCounted=ClassDB.instantiate("NativeBlackridge")
	var rock:RefCounted
	for tile:Array in Capture.tiles(Vector3i(band.position),Vector3i(band.size)):
		var cubes:=Capture.patch(field,"cube",tile)
		var cells:=Capture.patch(game.structures.blocks,"cell",tile)
		var samples:=Capture.patch(field,"field",tile)
		if cubes.is_empty() or cells.is_empty() or samples.is_empty():return "Could not read the lower mine tiles."
		var refill:bool=not survey.buried(samples)
		var clear_cubes:=cubes.slice(44,-4).count(0)!=cubes.size()-48
		if refill or clear_cubes:
			if rock==null:
				rock=ClassDB.instantiate("TerrainCore")
				if not Capture.Codec.reply_ok(rock.execute(Capture.Codec.command(6,[samples.decode_s32(8),samples.decode_u32(12)]))):return "Could not initialize mine rock."
			if refill:
				var size:=Vector3(tile[1])
				var point:=Vector3(tile[0])+size*.5
				var radius:=size[size.max_axis_index()]*.5+2
				if not Capture.Codec.reply_ok(rock.execute(Capture.Codec.brush(point,point,radius,1,true,1))):return "Could not rebuild the rock below the mine."
				var filled:=Capture.patch(rock,"field",tile)
				if not survey.buried(filled) or plan._append(field,"field",tile,filled).is_empty():return "Cannot repair the lower mine floor."
			if clear_cubes and plan._append(field,"cube",tile,Capture.patch(rock,"cube",tile)).is_empty():return "Cannot clear mine terrain blocks."
		if cells.slice(36,-32).count(0)!=cells.size()-68:
			var empty:Node=ClassDB.instantiate("NativeBlockWorld")
			var blank:=Capture.patch(empty,"cell",tile)
			empty.free()
			if plan._append(game.structures.blocks,"cell",tile,blank).is_empty():return "Cannot clear lower mine construction."
	for tile:Array in Capture.tiles(Vector3i(band.position)*2,Vector3i(band.size)*2):
		var water:=Capture.patch(game.lakes.water,"water",tile)
		if water.is_empty():return "Could not read lower mine water."
		if water.size()==96:continue
		# Keep the world flags and bounds, clear quantity and vacancy records.
		var dry:=water.slice(0,64)
		dry.encode_u32(12,0);dry.encode_u64(40,0)
		dry.append_array(Capture.digest(dry))
		if plan._append(game.lakes.water,"water",tile,dry).is_empty():return "Cannot drain the lower mine."
	return ""

func _prepare_upgrade(old:Dictionary,entry:Dictionary,original:Dictionary)->String:
	if not Capture.valid_bounds(entry.bounds):return "Invalid lower mine bounds."
	for other:Dictionary in game.quests.store.get_locations():
		if other.key!=entry.key and other.bounds.intersects(entry.bounds):return "Another location overlaps Blackridge."
	plan=Plan.new()
	var result:Dictionary=plan.prepare(Plan.context(game),old,original,false,entry.bounds)
	if not result.ok:return "Cannot verify Blackridge ownership. "+str(result.reason)
	var band:=AABB(entry.bounds.position,Vector3(entry.bounds.size.x,old.bounds.position.y-entry.bounds.position.y,entry.bounds.size.z))
	return _prepare_lower(band)

func _restore_mine(old:Dictionary)->String:
	# Leave live combat and the five quest chests alone. Other changes in
	# the selected footprint yield to the authored mine, including broken
	# doors, extra models, construction, altered terrain and flooded cells.
	var repairs:Array=[]
	var original_chests:=Plan.ordered(old.containers)
	for op:Dictionary in plan.operations:
		if op.captured==op.original or op.kind in ["resident","corpse","damage"]:continue
		if op.target==game.storage.store and op.arguments[0]==original_chests:continue
		repairs.append(op)
	if repairs.is_empty():return ""
	phase="rebuilding Blackridge"
	batch=Plan.Batch.new()
	if batch.prepare(repairs,plan.guards).phase!="prepared":return "The mine repair plan is invalid."
	for record:Dictionary in plan.protections:record.target.set_removal_protected(record.id,false)
	while not batch.status().terminal and _alive() and not cancelled:
		batch.advance()
		await get_tree().process_frame
	if not _alive() or cancelled or batch.status().phase!="restored":return "Could not rebuild Blackridge. "+str(batch.status().reason)
	for record:Dictionary in plan.protections:record.target.set_removal_protected(record.id,record.original)
	if game.vegetation.falling_trees!=null:game.vegetation.falling_trees.clear_region(old.bounds)
	if game.ground_cover.fractures!=null:
		for op:Dictionary in repairs:
			if op.kind=="ground":game.ground_cover.fractures.refresh_damage(op.arguments[1])
	return ""

func _upgrade_store()->RefCounted:
	return game.persistence.location_baselines

func _publish_upgrade(old:Dictionary,entry:Dictionary,sections:Dictionary)->bool:
	var store:RefCounted=_upgrade_store()
	var token:Dictionary=store.state()
	worker=Thread.new()
	if worker.start(store.upgrade_baseline.bind(entry.key,Capture.definition(entry),sections,token.revision,token.owner,Capture.definition(old)))!=OK:return false
	while worker.is_alive():await get_tree().process_frame
	var result:Dictionary=worker.wait_to_finish();worker=null
	return result.get("ok",false) and store.has_baseline_reference(entry.key,Capture.definition(entry))

# Reuse native identity checks for the original 13 sleepers. Only these
# detached owners ever see the reset state. The live world keeps its visit.
func _encounter_original(old:Dictionary,original:Dictionary)->Dictionary:
	var population:RefCounted=ClassDB.instantiate("NativeZombiePopulation")
	if not population.restore_snapshot(game.zombies.population.store.capture_snapshot()):return {}
	var corpses:RefCounted=ClassDB.instantiate("NativeCorpseStore")
	if not corpses.configure(game.player_hud.inventory,4096,8):return {}
	for kind:String in ["resident","corpse"]:
		var owner:RefCounted=population if kind=="resident" else corpses
		var section:=Capture.unpack(original[kind+"s"],kind+"s",old.bounds)
		if section.is_empty() or section.records.size()!=1:return {}
		var token:Dictionary=owner.call(kind+"_patch_state")
		var result:Dictionary=owner.call("restore_"+kind+"_patch",section.records[0],token.revision,token.owner)
		if not result.get("ok",false):return {}
	return {"residents":population,"corpses":corpses}

func _upgrade(state:Dictionary,original:Dictionary)->String:
	var old:Dictionary=state.location
	var lower:=Blackridge.layout(old)
	if lower.is_empty():return "This mine is too shallow to extend."
	var entry:=Blackridge.lower_entry(old,lower)
	if entry.is_empty():return "Invalid mine depth."
	var error:=_prepare_upgrade(old,entry,original)
	if not error.is_empty():return error
	if game.quests.store.snapshot().revision!=state.revision or game.motion_driver!=null or cancelled:return "The world changed during the preview."
	var commands:=preload("res://addons/world_runtime/generation_earthworks.gd").packets(lower.segments)
	if commands.size()!=lower.segments.size():return "Invalid mine excavation."
	_mutated=true
	game.lakes.location_reset_hold=true
	error=await _restore_mine(old)
	if not error.is_empty():return error
	phase="excavating Blackridge"
	for command:PackedByteArray in commands:
		if not Capture.Codec.reply_ok(game.terrain.backend.native.execute(command)):return "Excavation failed."
		await get_tree().process_frame
		if not _alive() or cancelled or game.terrain.epoch!=_epoch:return "Excavation interrupted."
	var placed:=Blackridge.install(game,old,lower)
	if not placed.ok:return str(placed.reason)
	if not game.zombies.population.store.register_sleepers(lower.sleepers).get("ok",false):return "Unable to register the lower shift."
	game.zombies.population.reset_stream();game.zombies.invalidate_navigation(entry.bounds)
	game.doors.update(0);game.doors.refresh_locks()
	var revision:int=game.terrain.backend.native.field_patch_state().revision
	if not game.terrain.republish_native_region(entry.bounds,revision):return "Blackridge terrain publication failed."
	phase="filling the mine sump"
	_resume()
	# Moving the player is part of the checkpointed update. The entrance
	# marker stays on the original approach outside the new tunnels.
	if not game.world_vehicle.driving and entry.bounds.has_point(game.player.global_position):
		game.teleport(old.marker,old.marker.y+.25)
		if not await _wait(func()->bool:return not game.waiting_spawn,30):return "Could not return to the mine entrance."
	var contacts:AABB=entry.bounds.grow(4.0)
	var next_check:=[0]
	var ready:=func()->bool:
		if game.terrain.pending_edit or game.lakes._lakes.get(placed.lake,{}).get("dirty",true):return false
		if Time.get_ticks_msec()<next_check[0]:return false
		next_check[0]=Time.get_ticks_msec()+250
		return game.lakes.preparation_ready(contacts)
	if not await _wait(ready,120):return "The mine water did not settle."
	if Blackridge.water_volume(game,lower)<=0:return "The mine sump could not hold water. "+str(game.lakes._lakes.get(placed.lake,{}).get("failure",""))
	phase="preserving Last Shift"
	game.terrain.diagnostics_pause_streaming=true
	_pause(game.lakes);_pause(game.ecosystem);_pause(game.ground_cover)
	if game.model_paging!=null and not await _wait(game.model_paging.hold_location):return "Object pages did not settle."
	var damage:=Capture.unpack(original.damage,"damage",old.bounds)
	var encounter:=_encounter_original(old,original)
	if encounter.is_empty():return "Cannot verify the original mine encounter."
	var captured:=Capture.capture_scene(game,entry,damage.records,encounter)
	if not captured.ok:return "Updated mine validation failed. "+str(captured.reason)
	# Reset loot comes from the original, never from a player's live inventory.
	var storage:=Capture.unpack(original.containers,"containers",old.bounds)
	captured.sections.containers=Capture.envelope("containers",entry.bounds,storage.records)
	var expected:=Capture.owner_tokens(game)
	worker=Thread.new()
	if worker.start(Capture.capture_fields.bind(Capture.field_config(game),entry.bounds))!=OK:return "Field capture unavailable."
	while worker.is_alive():await get_tree().process_frame
	var fields:Dictionary=worker.wait_to_finish();worker=null
	if not fields.ok or Capture.owner_tokens(game)!=expected or cancelled:return "The mine changed during capture."
	captured.sections.merge(fields.sections)
	var validate:=Plan.new()
	var validation:Dictionary=validate.prepare(Plan.context(game),entry,captured.sections)
	if not validation.ok or Plan.public_pages(entry.bounds,captured.sections).is_empty():return "New mine cannot be restored for the party. "+str(validation.get("reason",""))
	if not await _publish_upgrade(old,entry,captured.sections):return "Cannot publish the updated Blackridge original."
	if game.quests.store.snapshot().revision!=state.revision or not Blackridge.upgrade_journal(game.quests.store,entry,true):return "Cannot migrate the quest journal."
	game.quests.offer_token=[];game.quests._reading=0;game.quests._original={}
	return ""
