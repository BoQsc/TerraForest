# SPDX-License-Identifier: 0BSD
extends RefCounted
## Private actor intent and bounded native preparation; the original native
## prefab, payment, definition and world-journal owners remain authoritative.
const Definitions=preload("res://addons/tf_content/prefab_definition.gd")
var _profiles:WeakRef
var _jobs:Dictionary={}
var _outcomes:Dictionary={}
var _next:=0
var _starting:=-1
var _ticket:=""
var _poll:=-1
var _received:Dictionary={}
func attach(profiles:RefCounted)->void:_profiles=weakref(profiles)
func _owner()->RefCounted:return _profiles.get_ref() if _profiles!=null else null
func _world()->RefCounted:return _owner()._context() if _owner()!=null else null
func _resolve(identity:String,fingerprint:String)->Resource:
	var context:=_world();var selected:Resource
	if context==null:return null
	# Installed definition packs use the same admitted native source capability
	# as the workshop. No per-pack or transport registration list is needed.
	var candidates:Array[Resource]=[]
	for entry:Dictionary in context.packages.entries("prefab.source"):
		if entry.value is Resource and entry.value.get_meta("tf_variant_id","")==identity:candidates.append(entry.value)
	for provider:Dictionary in context.packages.entries("construction.authority"):
		if not provider.value.has_method("resolve_variant"):continue
		var candidate:Resource=provider.value.resolve_variant(identity,fingerprint)
		if candidate!=null and not candidates.has(candidate):candidates.append(candidate)
	var profiles:=_owner()
	var scope:RefCounted=profiles._scope.get_ref() if profiles!=null and profiles._scope!=null else null
	var available:Dictionary=Definitions.models(scope)
	for candidate:Resource in candidates:
		var definition:Dictionary=Definitions.inspect(candidate,available)
		if not definition.get("ok",false) or definition.id!=identity or definition.fingerprint!=fingerprint:return null
		if selected==null:selected=candidate
	return selected
func _replay()->RefCounted:
	var context:=_world();var selected:RefCounted
	if context==null:return null
	for provider:Dictionary in context.packages.entries("world.replay"):
		if selected!=null:return null
		selected=provider.value
	return selected
func request(asset:Resource,rotation:int,revision:int)->Dictionary:
	var profiles:=_owner()
	if profiles==null or not profiles.action_ready():return {"ok":false,"reason":"World updating; try again shortly"}
	if _starting>=0 or not _ticket.is_empty():return {"ok":false,"reason":"Finish the current building placement"}
	var scope:RefCounted=profiles._scope.get_ref() if profiles._scope!=null else null
	var inspected:Dictionary=Definitions.inspect(asset,Definitions.models(scope))
	if not inspected.ok:return inspected
	var result:Dictionary=profiles.submit_action(begin_variant,[inspected.id,inspected.fingerprint,rotation,revision],&"construction")
	if not result.ok:return result
	if result.get("pending",false):_starting=result.request
	else:_ticket=str(result.get("ticket",""))
	return {"ok":true,"pending":true,"reason":"Preparing building with your materials"}
func _target(state:Dictionary)->Dictionary:
	return preload("res://addons/structures/construction_target.gd").query(state.world,state.origin,state.origin+state.direction*4,[state.body.get_rid()],false,1,0,true)
func begin_variant(actor:int,identity:String,fingerprint:String,rotation:int,revision:int)->Dictionary:
	var profiles:=_owner();var state:Dictionary=profiles.actor_context(actor) if profiles!=null else {}
	if not state.get("ok",false) or not state.get("input_ready",false):return {"ok":false,"reason":"Current authoritative player input required"}
	if _jobs.has(actor) or _jobs.size()>=4:return {"ok":false,"reason":"Building preparation is busy"}
	if rotation<0 or rotation>3 or state.inventory.snapshot().revision!=revision:return {"ok":false,"reason":"Construction selection or inventory changed"}
	var asset:=_resolve(identity,fingerprint);var replay:=_replay();var world:Node=state.world
	if asset==null or replay==null:return {"ok":false,"reason":"Published building definition unavailable"}
	var target:Dictionary=_target(state)
	if target.is_empty():return {"ok":false,"reason":"Aim at a nearby supported building location"}
	var bounds:AABB=asset.placement_bounds(target.target,rotation)
	if not world.construction_site_ready(bounds):return {"ok":false,"reason":"Building area unavailable or occupied"}
	var native:RefCounted=ClassDB.instantiate("NativePrefabPlacement")
	var recipe:Dictionary=native.compile_costs(asset,world.construction_recipes())
	if not recipe.ok or recipe.costs.is_empty():return {"ok":false,"reason":recipe.get("reason","Published building needs a gameplay recipe")}
	var begun:Dictionary=native.begin(world.structures.blocks,asset,target.target,rotation,world.structures.all_model_collections(),world.construction_protections())
	if not begun.ok:return begun
	var ticket:=Crypto.new().generate_random_bytes(16).hex_encode()
	_jobs[actor]={"ticket":ticket,"native":native,"identity":identity,"fingerprint":fingerprint,"asset":asset,"inventory":state.inventory,"revision":revision,"generation":state.generation,"world":weakref(world),"epoch":world.terrain.epoch,"target":target.target,"bounds":bounds,"costs":recipe.costs,"replay":replay,"phase":"preparing","deadline":Time.get_ticks_msec()+15000}
	return {"ok":true,"changed":false,"revision":_owner().schema_version,"ticket":ticket,"status":"preparing"}
func outcome(actor:int,ticket:String)->Dictionary:
	if _outcomes.has(ticket) and _outcomes[ticket].actor==actor:return _outcomes[ticket].result.duplicate(true)
	if _jobs.has(actor) and _jobs[actor].ticket==ticket:return {"ok":true,"changed":false,"revision":_owner().schema_version,"status":"preparing"}
	return {"ok":false,"reason":"Building outcome unavailable; inspect the current authoritative world"}
func _finish(actor:int,result:Dictionary)->void:
	var job:Dictionary=_jobs[actor];_jobs.erase(actor)
	_outcomes[job.ticket]={"actor":actor,"result":result}
	while _outcomes.size()>32:_outcomes.erase(_outcomes.keys()[0])
func _refuse(actor:int,reason:String)->void:
	_jobs[actor].native.cancel()
	_finish(actor,{"ok":true,"changed":false,"revision":_owner().schema_version,"status":"refused","reason":reason})
func _advance_job()->void:
	if _jobs.is_empty():return
	var actors:Array=_jobs.keys();var actor:int=actors[_next%actors.size()];_next+=1
	var job:Dictionary=_jobs[actor]
	if job.phase=="publication":
		if job.replay.status().failed:
			_finish(actor,{"ok":true,"changed":false,"revision":_owner().schema_version,"status":"resync","reason":"Building committed; refresh the authoritative world projection"});return
		var cursor:int=job.replay.publication_cursor(job.order)
		if cursor>0:_finish(actor,{"ok":true,"changed":false,"revision":_owner().schema_version,"status":"placed","reason":"Building placed with your materials","cursor":cursor,"bounds":job.bounds,"inventory_revision":job.inventory.snapshot().revision})
		return
	var profiles:=_owner();var state:Dictionary=profiles.actor_context(actor)
	var world:Node=job.world.get_ref()
	if world==null or not state.get("ok",false) or state.world!=world or state.generation!=job.generation or state.inventory!=job.inventory or state.inventory.snapshot().revision!=job.revision or world.terrain.epoch!=job.epoch or Time.get_ticks_msec()>job.deadline:
		_refuse(actor,"Player, inventory or world changed during building preparation");return
	if state.origin.distance_to(Vector3(job.target)+Vector3.ONE*.5)>5 or _resolve(job.identity,job.fingerprint)!=job.asset:
		_refuse(actor,"Player moved away or published definition changed");return
	var ready:Dictionary=job.native.advance(2048,16,1000)
	if not ready.ok:_refuse(actor,ready.get("reason","Building preparation refused"));return
	if ready.status!="ready":return
	if not world.construction_site_ready(job.bounds):_refuse(actor,"Building area changed before payment");return
	if not job.replay.begin_structure():return
	var result:Dictionary=job.native.commit_paid(world.construction_protections(),job.inventory,job.costs,job.revision)
	var captured:bool=job.replay.finish_structure()
	if not result.ok:_refuse(actor,result.get("reason","Building refused before payment"));return
	world.terrain.changed_since_save=true;profiles.committed()
	if profiles.presentation()!=null:profiles.presentation().action(state,true)
	job.phase="publication";job.order=job.replay.last_structure_order
	if not captured or job.order<=0:
		_finish(actor,{"ok":true,"changed":false,"revision":profiles.schema_version,"status":"resync","reason":"Building committed; refresh the authoritative world before placing again"})
func receipt(request_id:int,result:Dictionary)->bool:
	if request_id==_starting:
		_starting=-1
		if result.ok:_ticket=str(result.get("ticket",""))
		else:_notify(result)
		return true
	if request_id==_poll:
		_poll=-1
		if result.get("status","")=="preparing":return true
		_received=result;return true
	return false
func _notify(result:Dictionary)->void:
	var context:=_world();var world:Node=context.scene if context!=null else null
	if world!=null and world.has_method("_show_lake_notice"):world._show_lake_notice(result.get("reason","Building request finished"))
	if world!=null and result.get("status","")=="placed" and world.has_method("_terrain_placement_feedback"):world._terrain_placement_feedback()
	if world!=null and world.has_method("_invalidate_prefab_preview"):world._invalidate_prefab_preview()
func advance(tick:int)->void:
	var profiles:=_owner()
	if profiles==null:return
	if profiles._server:_advance_job()
	if _ticket.is_empty():return
	if not _received.is_empty():
		var result:Dictionary=_received
		if result.get("status","")=="placed":
			var context:=_world();var world:Node=context.scene if context!=null else null;var replay:=_replay()
			var source:RefCounted=profiles.private_source("inventory")
			if world==null or source==null or replay==null:return
			if not profiles._server and replay.cursor()<int(result.cursor):return
			var inventory:Object=context.state_owner("player_loadout")
			if inventory==null or profiles.state_revision("inventory",inventory.snapshot().revision)<int(result.inventory_revision):return
			if not world.structures.is_collision_region_ready(result.bounds) or not world.structures.is_model_render_region_ready(result.bounds):return
		_notify(result);_received={};_ticket="";return
	if tick%6!=0 or _poll>=0:return
	var result:Dictionary=profiles.submit_action(outcome,[_ticket],&"construction")
	if result.get("pending",false):_poll=result.request
	elif result.get("status","")!="preparing":_received=result
func release(actor:int)->void:
	if _jobs.has(actor) and _jobs[actor].phase=="preparing":_refuse(actor,"Player disconnected before building payment")
func quiesce()->bool:return _jobs.is_empty()
func close()->void:
	for job:Dictionary in _jobs.values():job.native.cancel()
	_jobs.clear();_outcomes.clear();_starting=-1;_ticket="";_poll=-1;_received={}
