# SPDX-License-Identifier: 0BSD
extends RefCounted
const STAMP_RADIUS:=.75 # Native terrain command 38: one paid lattice sample.
var clearance:=SphereShape3D.new()
var obstruction:=PhysicsShapeQueryParameters3D.new()
var queried_terrain:Node
var pending:Dictionary={}
var cached:Dictionary={}
var resident:Dictionary={}
var region_pending:Dictionary={}
var region_retry_ms:=0
var last_click_source:=""
var sequence:=0
var queued:Dictionary={}
var held:=false
var last_held_cell:=Vector3i(-1,-1,-1)
func cancel()->void:
	held=false;queued={};last_held_cell=Vector3i(-1,-1,-1)
func begin_hold(game:Node)->bool:
	if not active(game,true):return false
	held=true;last_held_cell=Vector3i(-1,-1,-1)
	return place(game)
func _init()->void:
	clearance.radius=.74;obstruction.shape=clearance;obstruction.collision_mask=6
func active(game:Node,allow_pending:bool=false)->bool:
	if game.get("motion_driver")!=null and not game.construction_inventory.ground_request.is_valid():return false
	return not game.session_menu.developer and game.equipped_tool in game.mining_rewards.TERRAIN_ITEMS and game._model_edit_available(allow_pending) and not game.session_menu.visible_ui() and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED
func receive_target(reply:Dictionary,game:Node)->void:
	if reply.get("region",false):
		if region_pending.is_empty() or reply.token!=region_pending.token:return
		if reply.get("status")=="region" and matches(region_pending,game.terrain):
			resident=region_pending
			resident.empty=reply.empty
		region_pending={}
		return
	if pending.is_empty() or reply.token!=pending.token:return
	cached=pending.duplicate();cached.reply=reply;pending={}
	if reply.get("status") not in ["hit","miss"]:cached={}
	elif not queued.is_empty():update(game) # The stream delivers this reply on the main thread.
func matches(query:Dictionary,terrain:Node)->bool:
	return not query.is_empty() and query.epoch==terrain.epoch and query.revision==terrain.native_revision and query.ticket==terrain.edit_ticket
func prepare_reach(game:Node)->void:
	if queried_terrain!=game.terrain:
		if is_instance_valid(queried_terrain):
			queried_terrain.placement_target_received.disconnect(receive_target.bind(game))
		queried_terrain=game.terrain
		pending={};cached={};resident={};region_pending={};region_retry_ms=0
		queried_terrain.placement_target_received.connect(receive_target.bind(game))
	var terrain=game.terrain
	if terrain.pending_edit or not terrain.planner.has_method("resident_placement_target"):return
	var eye:=Vector3i(game.camera.global_position.round())
	var origin:Vector3i=(eye-Vector3i(8,8,8)).clampi(0,1985)
	origin.y=clampi(eye.y-8,0,241)
	if matches(resident,terrain) and (Vector3i(resident.origin)-origin).length_squared()<=4:return
	if not region_pending.is_empty() or Time.get_ticks_msec()<region_retry_ms:return
	sequence+=1
	region_retry_ms=Time.get_ticks_msec()+150
	if terrain.request_placement_target(Vector3(origin),Vector3.UP,sequence,true):
		region_pending={"token":sequence,"origin":origin,"epoch":terrain.epoch,"revision":terrain.native_revision,"ticket":terrain.edit_ticket}

func update(game:Node)->void:
	if game.get("motion_driver")!=null:cancel();return
	if not active(game,true):cancel();return
	if held and queued.is_empty() and not game.terrain.pending_edit:
		var current:=target(game)
		if current.get("ok",false) and current.cell!=last_held_cell:submit(game,current)
	if queued.is_empty():return
	if not active(game,true) or Time.get_ticks_msec()>queued.deadline or game.equipped_tool!=queued.item or game.player_hud.active_slot!=queued.slot or game.terrain.epoch!=queued.epoch or game.camera.global_position.distance_squared_to(queued.eye)>.0225 or (-game.camera.global_basis.z).dot(queued.direction)<.998:
		queued={};return
	if game.terrain.pending_edit:return
	var selected:=target(game)
	if selected.get("reason")=="Checking terrain":return
	queued={}
	if selected.get("ok",false):submit(game,selected)
func target(game:Node,on_click:bool=false,actor:RefCounted=null)->Dictionary:
	if actor==null:
		if not active(game,true):return {}
		prepare_reach(game)
	var item:int=game.equipped_tool if actor==null else actor.item
	var start:Vector3=game.camera.global_position if actor==null else actor.origin
	var aim:Vector3=-game.camera.global_basis.z if actor==null else actor.direction
	var body:CharacterBody3D=game.player if actor==null else actor.body
	var hit:Dictionary=game.structures.blocks.raycast_scene(start,start+aim*3.5,7,[body.get_rid()])
	if hit.is_empty() or not hit.has("normal"):return {}
	var cell:=Vector3i((hit.position+hit.normal*.5).round())
	var axis:int=hit.normal.abs().max_axis_index()
	if (Vector3(cell)-hit.position).dot(hit.normal)<.38:cell[axis]+=1 if hit.normal[axis]>0 else -1
	var selection:Dictionary={}
	if on_click:last_click_source="worker"
	if actor!=null:
		# Never reuse a host camera's cached selection or schedule a click
		# against a peer who might disconnect while a worker is busy.
		selection=game.terrain.try_placement_target(hit.position,hit.normal)
		if selection.get("status") not in ["hit","miss"]:return {"ok":false,"reason":"Terrain updating, try again shortly"}
	elif matches(resident,game.terrain):
		selection=game.terrain.planner.resident_placement_target(hit.position,hit.normal,resident.origin,resident.empty)
		if on_click and selection.get("status") in ["hit","miss"]:last_click_source="resident"
	if selection.get("status") not in ["hit","miss"] and matches(cached,game.terrain):
		selection=game.terrain.planner.placement_target(hit.position,hit.normal,cached.reply.origin,cached.reply.empty)
		if on_click and selection.get("status") in ["hit","miss"]:last_click_source="preview"
	if on_click and pending.is_empty() and not game.terrain.pending_edit and selection.get("status") not in ["hit","miss"]:
		var direct:Dictionary=game.terrain.try_placement_target(hit.position,hit.normal)
		if direct.get("status") in ["hit","miss"]:
			cached={"reply":direct,"epoch":game.terrain.epoch,"revision":game.terrain.native_revision,"ticket":game.terrain.edit_ticket}
			selection=direct
			last_click_source="direct"
	var resolved:bool=selection.get("status") in ["hit","miss"]
	if selection.get("status")=="hit":cell=selection.cell
	if not resolved and pending.is_empty() and not game.terrain.pending_edit:
		sequence+=1
		if game.terrain.request_placement_target(hit.position,hit.normal,sequence):
			pending={"token":sequence,"point":hit.position,"normal":hit.normal,"epoch":game.terrain.epoch,"revision":game.terrain.native_revision,"ticket":game.terrain.edit_ticket}
	var bounds:=AABB(Vector3(cell)-Vector3.ONE*.85,Vector3.ONE*1.7)
	var anchor:Vector3=Vector3(cell)+hit.normal*maxf(0,.38-(Vector3(cell)-hit.position).dot(hit.normal))
	var result:={"cell":cell,"position":anchor,"normal":hit.normal,"surface":hit.position,"bounds":bounds,"item":item,"ok":false,"reason":""}
	if game.terrain.pending_edit:result.reason="Terrain is updating";return result
	if cell.x<1 or cell.x>=2000 or cell.z<1 or cell.z>=2000 or cell.y<4 or cell.y>=254:
		result.reason="Outside terrain placement limits";return result
	if not resolved:result.reason="Checking terrain";return result
	if selection.get("status")!="hit":result.reason="No exposed terrain sample";return result
	var player_bounds:=AABB(body.global_position-Vector3(.4,.05,.4),Vector3(.8,1.9,.8))
	var nearest:Vector3=Vector3(cell).clamp(player_bounds.position,player_bounds.end)
	if nearest.distance_squared_to(Vector3(cell))<=STAMP_RADIUS*STAMP_RADIUS:result.reason="Move placement clear of yourself";return result
	if actor!=null:
		if not game.construction_site_ready(bounds) or not preload("res://addons/structures/construction_target.gd").ready(game,bounds):
			result.reason="Placement area unavailable or occupied";return result
		for protected:AABB in game.construction_protections():
			if bounds.intersects(protected):result.reason="Move clear of the placement";return result
		if game.has_method("_actor_collision_ready") and not game._actor_collision_ready(bounds):result.reason="Placement area is still loading";return result
	else:
		if not game.world_vehicle.ready_bounds(game,bounds):result.reason="Placement area is still loading";return result
		if game.world_vehicle.overlaps_edit(bounds):result.reason="Move placement clear of the vehicle";return result
	obstruction.transform.origin=Vector3(cell)
	if not game.get_world_3d().direct_space_state.intersect_shape(obstruction,1).is_empty():result.reason="Blocked by an object";return result
	var rewards=game.mining_rewards
	if not rewards.enabled or rewards.failed or not rewards.payment.is_empty():result.reason="Terrain placement is not ready";return result
	var state:Dictionary=game.player_hud.inventory.snapshot() if actor==null else actor.inventory.snapshot()
	var slot:int=game.player_hud.active_slot if actor==null else actor.active_slot
	if slot<0 or slot>=state.slots.size() or state.slots[slot].item!=item or state.slots[slot].count<1:result.reason="No carried material in this slot";return result
	result.ok=true;return result
func place(game:Node)->bool:
	if game.get("motion_driver")!=null or not active(game,true):return false
	# Re-evaluate the live target on click; the display is never edit authority.
	var selected:=target(game,true)
	if game.terrain.pending_edit or selected.get("reason")=="Checking terrain":
		queued={"deadline":Time.get_ticks_msec()+1500,"item":game.equipped_tool,"slot":game.player_hud.active_slot,"epoch":game.terrain.epoch,"eye":game.camera.global_position,"direction":-game.camera.global_basis.z}
		return true
	# Invalid targets use marker color only, without repeated blocking notices.
	if selected.is_empty() or not selected.ok:return false
	queued={}
	return submit(game,selected)
func submit(game:Node,selected:Dictionary)->bool:
	if game.get("motion_driver")!=null:return false
	var accepted:bool=game.mining_rewards.place(selected.cell,selected.item,game.player_hud.active_slot)
	if accepted:
		last_held_cell=selected.cell
		game._show_lake_notice("Placing "+game.player_hud.RESOURCES[selected.item])
	return accepted
