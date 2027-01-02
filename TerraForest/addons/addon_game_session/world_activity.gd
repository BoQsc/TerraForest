# SPDX-License-Identifier: 0BSD
extends RefCounted
## Reliable seat changes bracket disposable vehicle snapshots. No client sends
## a transform, a player identity, or a request to simulate world objects.
const Wire=preload("res://addons/addon_network_peer/wire.gd")
const Seat=preload("res://addons/player_runtime/trader_seat.gd")
const VEHICLES:=65535
const CREATURES:=65534
const EFFECTS:=65533
const PARTY:=65532
var _effects:Array=[]
const CARRIER:="_tf_session_carrier"
const ACTOR_BASE:=0x100000000
var game:Node
var vehicles:Node
var _bridge:WeakRef
var _session:WeakRef
var _rides:Dictionary={}
var _shuttle:Dictionary={}
var _shuttle_end:=0
var _trips:Dictionary={}
var _versions:Dictionary={}
var _received:Dictionary={}
var _candidate:=0
var _next_query:=0
var creatures:=preload("session_creatures.gd").new()

func attach(scene:Node,bridge:RefCounted,session:RefCounted)->void:
	game=scene;vehicles=game.world_vehicle
	_bridge=weakref(bridge);_session=weakref(session)
	creatures.attach(scene,session,bridge)
	if session._server:
		game.terrain.height_received.connect(_travel_height)
		game.ground_cover.boulder_struck.connect(_boulder_struck)
		game.combat.session_effect=_queue_effect
		game.combat.session_blast=creatures.blast
		game.combat.session_hit=creatures.hit_feedback

func _boulder_struck(id:int,hit_from:Vector3,damage:int)->void:
	_session.get_ref().publish_action_effect(["boulder",0,id,hit_from,damage])

func _queue_effect(event:Array)->void:
	if event[0] in ["shot","impact","zombie"]:
		# Glass transitions also update the public window snapshot. Keep
		# distant peers in sync without playing audio outside their radius.
		if _glass_event(event): _session.get_ref().publish_action_effect(event,false)
		else: _session.get_ref().publish_action_effect(event)
		return
	# Only cosmetic events can be dropped. World changes use the journal.
	if _effects.size()<16:_effects.append(event)

const ACTION_RADIUS_SQUARED:=96.0*96.0
static func _glass_event(event:Array)->bool:
	return event[0]=="impact" and event[1]==0 and event[2]==0 and event[4] is Dictionary and event[4].has("stage")

func action_in_range(principal:int,point:Vector3)->bool:
	var bridge:RefCounted=_bridge.get_ref()
	return bridge!=null and bridge.interest_position(principal).distance_squared_to(point)<=ACTION_RADIUS_SQUARED

func present_action(event:Array)->void:
	var session:RefCounted=_session.get_ref()
	if session==null or not is_instance_valid(game) or event.size()!=5 or not event[0] is String:return
	if not event[1] is int or not event[2] is int:return
	if not event[3] is Vector3 or not event[3].is_finite():return
	if game.camera.global_position.distance_squared_to(event[3])>ACTION_RADIUS_SQUARED:
		if not session._server and _glass_event(event): game.combat.present_session_effect(event,false)
		return
	if event[0]=="boulder":
		if not session._server and event[1]==0 and event[4] is int:
			game.ground_cover.present_boulder_hit(event[2],event[3],event[4])
		return
	if event[0]=="zombie":
		if session._server or event[1]!=0 or event[2] not in [0,9]:return
		if event[4] is Vector3 and event[4].is_finite() and event[4].length_squared()>=.01:game.combat.present_session_effect(event)
		return
	if event[0]=="groan":
		if session._server or event[1]!=0 or event[2]!=0 or not event[4] is bool:return
		var audio:=game.get_node_or_null("WorldAudio")
		if audio!=null:
			if event[4]:audio.infected_idle(event[3])
			else:audio.stop_infected_idle()
		return
	# Only the host knows where the projectile landed. The firing guest
	# needs this confirmation too, even if it has no remote avatar.
	if event[0]=="impact":
		if not session._server and event[1]==0 and event[2]==0:game.combat.present_session_effect(event)
		return
	if event[1]<=0 or event[1]==session.principal:return
	# Keep remote events positional, and never route them into local item
	# callbacks. The authority already played the canonical impact sound.
	if event[0]=="tool":
		if not event[4] is Dictionary:return
		var target:Dictionary=event[4]
		if not target.get("normal") is Vector3 or not target.normal.is_finite() or target.normal.length_squared()<.25:return
		if target.get("kind") not in ["terrain","block","cover","tree","model","zombie"]:return
		for key:String in ["material","surface","impact_material","asset"]:
			if target.has(key) and (not target[key] is String or target[key].length()>256):return
		for key:String in ["material_id","species"]:
			if target.has(key) and not target[key] is int:return
		for key:String in ["destroyed","repairing"]:
			if target.has(key) and not target[key] is bool:return
		target=target.duplicate();target.position=event[3]
		if not session._server or target.get("repairing",false):game.world_attack.break_sound(target,false)
		if game.impact_effects!=null:game.impact_effects.contact(target)
		if target.kind=="terrain" and event[2]>0:
			var observer:=_remote_view(session,event[1])
			if observer and observer.has_method("present_shovel_contact"):observer.present_shovel_contact(event[2])
		return
	if event[2] not in [7,8,9] or event[0] not in ["shot","reload","cancel_reload"]:return
	if event[0]=="shot":
		if not event[4] is Vector3 or not event[4].is_finite():return
		if not session._server:game.combat.present_session_effect(event)
	elif not event[4] is bool:return
	var remote:=_remote_view(session,event[1])
	if remote and remote.has_method("present_weapon"):
		remote.present_weapon(event[0],event[2],event[4] if event[4] is bool else false)

func _remote_view(session:RefCounted,principal:int)->Node:
	var bridge:RefCounted=_bridge.get_ref() if _bridge else null
	if bridge==null:return null
	var actor:Dictionary=bridge._actors.get(principal,{}) if session._server else session.social.players.get(principal,{})
	var view:Dictionary=bridge.presentation_views().get(actor.get("entity",0),{})
	return view.node if not view.is_empty() and view.generation==actor.get("generation") else null

func _receive_effects(events:Array)->void:
	for event:Variant in events:
		if not event is Array or event.size()!=5 or not event[0] is String or not event[1] is int or not event[2] is int:continue
		if not event[3] is Vector3 or not event[3].is_finite() or not event[4] is Vector3 or not event[4].is_finite():continue
		game.combat.present_session_effect(event)

func seated()->bool:
	var session:RefCounted=_session.get_ref()
	return session!=null and _rides.has(session.principal)

func _body(id:int)->RigidBody3D:
	if vehicles.fleet_enabled:return vehicles.activation.residents.get(id)
	return vehicles.car if vehicles.car_identity==id else null

func update_saved_vehicle(key:String,kind:String,pose:Transform3D)->bool:
	if not key.begins_with("v") or not key.substr(1).is_valid_int():return false
	var id:=int(key.substr(1))
	if id<=0:return false
	var body:=_body(id)
	if not is_instance_valid(body) or vehicles.kind_of(body)!=kind:return false
	# A checkpoint may already contain the parked body. Keep one view when
	# a late join also receives a newer pose for that same identity.
	body.global_transform=pose
	vehicles.fleet.set_pose(id,pose)
	return true

func retire_vehicle(id:int)->void:
	# Fleet IDs are never reused in the current world. A delayed seat update
	# must not recreate a picked-up car after its model request was cancelled.
	_versions[id]=9223372036854775807
	game.session_menu.spawner.forget_replica("v%d"%id)
	if vehicles.fleet.get_record(id).get("present",false):vehicles.remove_vehicle(id)
	game.world_attack.durability.forget("vehicle:%d"%id)
	if _candidate==id:_candidate=0
	if game.vehicle_radial.identity==id:game.vehicle_radial.cancel()

func vehicle_candidate()->int:
	return 0 if seated() else _nearest()

func trader_vehicle(id:int)->bool:
	return _shuttle.get("id",0)==id or vehicles.is_service(id)

func _nearest()->int:
	var point:Vector3=game.player.global_position
	var nearest:=0;var distance:=3.5
	var records:Dictionary=vehicles.fleet.query_near(point,distance,16,4096)
	if records.ok and records.complete and not records.get("truncated",false):
		for id:int in records.ids:
			if not vehicles.is_service(id) and vehicles.reachable(game,id):
				nearest=id;distance=point.distance_to(vehicles.vehicle_position(id));break
	for key:String in game.session_menu.spawner._replicas:
		if not key.begins_with("v"):continue
		var model:Node3D=game.session_menu.spawner._replicas[key]
		if not is_instance_valid(model):continue
		var d:=point.distance_to(model.global_position)
		if d<=distance:distance=d;nearest=int(key.substr(1))
	if not _shuttle.is_empty() and is_instance_valid(_shuttle.car) and point.distance_to(_shuttle.car.global_position)<=distance:
		nearest=_shuttle.id;distance=point.distance_to(_shuttle.car.global_position)
	# A checkpoint's parked index can still point at the previous stop.
	for ride_row:Dictionary in _rides.values():
		if not is_instance_valid(ride_row.car):continue
		var d:=point.distance_to(ride_row.car.global_position)
		if d<=distance:distance=d;nearest=ride_row.id
	# Only offer the proximity shortcut when it will actually own E.
	# A nearby parked car must not eat an aimed search, trade or door action.
	if nearest>0 and game.player_hud.supply_collect_request.is_valid():
		var hit:Dictionary=game.world_interaction.hit(game)
		if game.quests.rally.aimed(hit):return 0
		if game.trader.aimed(hit) or game.corpse_loot.aimed_id(hit)>0 or game.storage.aimed_id(hit)>0 or game.pack_storage.aimed_id(hit)>0 or not game.doors.aimed(hit).is_empty():return 0
	return nearest

func _boarding_hint(id:int)->String:
	if not _shuttle.is_empty() and _shuttle.id==id:
		return "E  Board trader ride" if _shuttle.customer==_session.get_ref().principal else "Trader’s car"
	var driver:=false
	var count:=0
	var capacity:=1
	for row:Dictionary in _rides.values():
		if row.id!=id:continue
		if row.seat==0:driver=true
		count+=1
		capacity=vehicles.seat_count(row.kind)
	if not driver:return "E  Drive vehicle · Hold E for options" if count==0 else "E  Drive vehicle"
	return "E  Ride as passenger" if count<capacity else "Vehicle full"

func hint()->void:
	if game.session_menu.visible_ui() or game.player_hud.inventory_open or game.storage.opened:return
	if seated():
		if not _shuttle.is_empty() and _shuttle.customer==_session.get_ref().principal:
			game.player_hud.show_interaction_hint(_shuttle.status)
			return
		var seat:int=_rides[_session.get_ref().principal].seat
		game.player_hud.show_interaction_hint("Passenger · E exit when stopped" if seat>0 else "WASD drive · Space brake · E exit when stopped")
		return
	if Time.get_ticks_msec()>=_next_query:
		_candidate=_nearest();_next_query=Time.get_ticks_msec()+150
	if _candidate>0:game.player_hud.show_interaction_hint(_boarding_hint(_candidate))

func interact()->bool:
	var session:RefCounted=_session.get_ref()
	var id:int=0 if seated() else _nearest()
	if id==0 and not seated():return false
	var fields:=["seat_request",id]
	if session._server:request(session.principal,fields)
	elif not session._control(1,fields):game._show_lake_notice("Vehicle request unavailable")
	return true

func travel(destination:Vector3)->bool:
	var session:RefCounted=_session.get_ref()
	if not session.social.can_develop() or game.player_life.dead or seated():return false
	var point:=Vector3(destination.x,0,destination.z)
	if session._server:return _request_travel(session.principal,point)
	return session._control(1,["travel_request",point])

func _request_travel(id:int,point:Vector3)->bool:
	var session:RefCounted=_session.get_ref()
	if not session._server or session.mode!="hosting" or not session.social.is_admin(id):return false
	if not point.is_finite() or point.y!=0 or point.x<0 or point.x>2000 or point.z<0 or point.z>2000:return false
	if _trips.has(id) or _rides.has(id) or game.loading_active or game.shutdown_requested or game.terrain.pending_edit:return false
	var actor:Dictionary=_bridge.get_ref().authoritative_actor(id)
	if not actor.get("ok",false) or actor.body.has_meta(creatures.RETURN_SPAWN):return false
	# Solo spawn queries use positive tokens. Resolve height on the host even
	# when the destination came from the guest's directory or map.
	var token:=-Time.get_ticks_usec()
	_trips[id]={"token":token,"point":point,"body":actor.body,"entity":actor.entity,"generation":actor.generation,
		"role":session.social.players[id].role_revision,"deadline":Time.get_ticks_msec()+15000,"next":0}
	game.terrain.request_height(point,token)
	session.spawn_notice(id,"Preparing destination…")
	return true

func _travel_height(point:Vector3,height:float,token:int)->void:
	if not is_finite(height):return
	for trip:Dictionary in _trips.values():
		if trip.token==token and trip.point==point:
			trip.target=point+Vector3.UP*(height+2)
			return

func _cancel_travel(id:int)->void:
	if not _trips.has(id):return
	var trip:Dictionary=_trips[id]
	_trips.erase(id)
	if trip.get("loading",false) and is_instance_valid(trip.body) and trip.body.has_meta(creatures.RETURN_SPAWN) and trip.body.get_meta(creatures.RETURN_SPAWN)==trip.target:
		trip.body.remove_meta(creatures.RETURN_SPAWN)

func _advance_travel()->void:
	var session:RefCounted=_session.get_ref()
	var bridge:RefCounted=_bridge.get_ref()
	var now:=Time.get_ticks_msec()
	for id:int in _trips.keys():
		var trip:Dictionary=_trips[id]
		var body:CharacterBody3D=bridge.authoritative_body(id)
		var role:Dictionary=session.social.players.get(id,{})
		if not role.get("admin",false) or role.role_revision!=trip.role or body==null or body!=trip.body or _rides.has(id) or now>=trip.deadline or game.shutdown_requested:
			_cancel_travel(id);session.spawn_notice(id,"Travel cancelled. Check your role and destination.");continue
		# A real return to spawn always takes priority over a pending trip.
		if creatures._players.get(id,{}).get("recover",0.0)>0:
			_trips.erase(id);continue
		if not trip.has("target") or game.terrain.pending_edit or now<trip.next:continue
		if not trip.get("loading",false):
			if body.has_meta(creatures.RETURN_SPAWN):_trips.erase(id);continue
			# The native motor consumes inputs while its existing collision
			# interest loads the destination, with no extra player slot.
			body.set_meta(creatures.RETURN_SPAWN,trip.target)
			trip.loading=true
			continue
		trip.next=now+125
		if not bridge.native_owner.respawn_actor(trip.entity,trip.generation):continue
		_trips.erase(id)
		if id!=session.principal:creatures._private(id,["travel_arrived",body.global_position])
		session.spawn_notice(id,"Arrived at destination")

func arrived(point:Vector3)->void:
	if game.player_life.dead or seated():return
	game.player.global_position=point
	game.player.velocity=Vector3.ZERO
	game.player_view.correction_offset=Vector3.ZERO

func request(principal:int,fields:Array)->void:
	var session:RefCounted=_session.get_ref()
	if fields[0]=="travel_request":
		if fields.size()==2 and fields[1] is Vector3 and session.social.is_admin(principal):
			if not _request_travel(principal,fields[1]):session.spawn_notice(principal,"Travel unavailable. Finish your current action first.")
		return
	if not session._server or session.mode!="hosting" or principal<=0 or fields.size()!=2 or not fields[1] is int or fields[1]<0:return
	var actor:CharacterBody3D=_bridge.get_ref().authoritative_body(principal)
	if not is_instance_valid(actor) or game.loading_active or game.shutdown_requested:return
	if actor.has_meta("_tf_return_spawn"):return
	var id:int=fields[1]
	if _rides.has(principal):
		if id!=0:return
		var car:RigidBody3D=_rides[principal].car
		if _rides[principal].get("service",false):
			if vehicles.service.stop_shared():session.spawn_notice(principal,"Stopping. Press E again once stopped.");return
			if car.linear_velocity.length()>.25:session.spawn_notice(principal,"Wait for the car to stop.");return
		if car.linear_velocity.length()>2.0:session.spawn_notice(principal,"Stop before exiting");return
		var feet:Vector3=vehicles.safe_exit_for(game,car,actor.get_rid())
		if not feet.is_finite():session.spawn_notice(principal,"No clear exit nearby");return
		_disembark(principal,feet,false)
		return
	if id==0 or not vehicles.reachable(game,id,actor):
		session.spawn_notice(principal,"Walk closer to the vehicle");return
	if vehicles.fleet_enabled and not is_instance_valid(_body(id)):
		vehicles.activation.select_for_entry(actor.global_position,game.terrain.focus,id)
	var car:=_body(id)
	if not is_instance_valid(car) or not ("session_controls" in car or car.has_method("set_drive")):
		session.spawn_notice(principal,"Vehicle unavailable");return
	if car.linear_velocity.length()>2.0:session.spawn_notice(principal,"Stop before boarding");return
	var kind:String=vehicles.fleet.get_record(id).kind
	var capacity:int=vehicles.seat_count(kind)
	var service:bool=vehicles.is_service(id)
	var seat:=1 if service else 0
	while seat<capacity and vehicles.occupant(id,seat)!=0:seat+=1
	if seat>=capacity:session.spawn_notice(principal,"Vehicle full");return
	var owner:=ACTOR_BASE+principal
	if not vehicles.register_actor(owner,actor.get_global_position):return
	var claim:Dictionary=vehicles.claim_seat(owner,id,seat)
	if not claim.ok:
		vehicles.unregister_actor(owner);session.spawn_notice(principal,claim.get("reason","Seat unavailable"));return
	var row:Dictionary={"id":id,"seat":seat,"kind":kind,"car":car,"revision":vehicles.seat_revision,"pose":car.global_transform,"look":_clothing(principal)}
	if service:
		var reason:String=vehicles.service.board_shared(principal,actor)
		if not reason.is_empty():
			vehicles.unregister_actor(owner);session.spawn_notice(principal,reason);return
		row.service=true
	_rides[principal]=row
	_mount(principal,row,actor)
	if seat!=0:
		_announce(row,actor.global_position)
		return
	vehicles.coasting.erase(id)
	vehicles.adapter(car).controls(car,false)
	# A remote driver's interest already follows the seated player body.
	# Keep the listen player's main terrain focus independent.
	if "streaming" in car and car.streaming!=null:
		row.focus=car.streaming.owns_focus
		car.streaming.owns_focus=principal==session.principal
	if "session_controls" in car:car.session_controls=_axes.bind(principal)
	car.freeze=false;car.sleeping=false;car.set_physics_process(true)
	_announce(row,actor.global_position)

func _axes(principal:int)->Vector3:
	if _rides.has(principal) and _rides[principal].seat!=0:return Vector3.ZERO
	var bridge:RefCounted=_bridge.get_ref()
	if bridge==null or not bridge._actors.has(principal):return Vector3.ZERO
	var input:Dictionary=bridge.native_owner.actor_state(bridge._actors[principal].entity)
	if not input.get("input_ready",false):return Vector3.ZERO
	var flags:int=input.control_flags;var direction:Vector3=input.control_direction
	return Vector3(-signf(direction.x),-1 if flags&bridge._constants.JUMP else (1 if flags&bridge._constants.SPRINT else 0),-signf(direction.z))

# A mounted actor cannot change equipment. Sample once at boarding and
# replay only the three visible IDs, including empty slots, to late arrivals.
const Wearables=preload("res://addons/characters/wearables/clothing.gd")
static func clothing_ids(slots:Array)->Array:
	var look:=[0,0,0]
	for index in mini(slots.size(),3):
		var id:int=slots[index].get("item",0)
		if Wearables.SLOTS.get(id,-1)==index and slots[index].get("count",0)>0:look[index]=id
	return look

func _clothing(principal:int)->Array:
	var profiles:RefCounted=creatures._profiles.get_ref() if creatures._profiles!=null else null
	var owner:Dictionary=profiles.owners(principal) if profiles!=null else {}
	var equipment:RefCounted=owner.get("equipment")
	if equipment==null and principal==_session.get_ref().principal:equipment=game.player_hud.equipment
	return clothing_ids(equipment.snapshot(1).slots) if equipment!=null else [0,0,0]

static func valid_look(look:Variant)->bool:
	if not look is Array or look.size()!=3:return false
	for i in 3:
		if not look[i] is int or (look[i]!=0 and Wearables.SLOTS.get(look[i],-1)!=i):return false
	return true

func _show_rider(row:Dictionary)->void:
	if is_instance_valid(row.get("visual")) and row.visual.get_parent()==row.car:return
	_hide_rider(row)
	var outfit:Array=[]
	for id:int in row.get("look",[0,0,0]):outfit.append({"item":id,"count":int(id!=0)})
	var selection:RefCounted=game.player_view.selection if game and game.get("player_view") else null
	row.visual=Seat.create(row.car,outfit,row.seat==0,row.car.has_method("set_drive"),selection)

func _hide_rider(row:Dictionary)->void:
	if is_instance_valid(row.get("visual")):
		row.visual.hide()
		row.visual.queue_free()
	row.erase("visual")

func _mount(principal:int,row:Dictionary,actor:CharacterBody3D)->void:
	_show_rider(row)
	row.actor=actor;row.layer=actor.collision_layer;row.mask=actor.collision_mask;row.start=actor.global_position
	actor.collision_layer=0;actor.collision_mask=0;actor.velocity=Vector3.ZERO
	actor.set_meta(CARRIER,row.car.get_instance_id())
	if principal==_session.get_ref().principal:
		row.camera_local=game.camera.transform
		row.camera_top_level=game.camera.top_level
		game.camera.top_level=true
		game.player_view.correction_offset=Vector3.ZERO
		var crosshair:CanvasItem=game.help.get_parent().get_node_or_null("Crosshair")
		if crosshair!=null:
			row.crosshair=crosshair.visible or game.combat.pistol_reticle.owns_baseline
			crosshair.hide()
		game.world_attack.cancel();game.world_item_use.cancel();game.combat.cancel_reload()
		game.terrain_placement_preview.clear()
	else:actor.hide()

func _unmount(principal:int,feet:Vector3)->void:
	var row:Dictionary=_rides[principal]
	_hide_rider(row)
	_rides.erase(principal)
	if principal==_session.get_ref().principal and row.has("camera_local"):
		game.camera.top_level=row.camera_top_level
		game.camera.transform=row.camera_local
		game.camera.reset_physics_interpolation()
		if row.has("crosshair"):
			var crosshair:CanvasItem=game.help.get_parent().get_node_or_null("Crosshair")
			if crosshair!=null:crosshair.visible=row.crosshair
		_next_query=0
	var actor:CharacterBody3D=row.get("actor")
	if not is_instance_valid(actor):return
	actor.remove_meta(CARRIER)
	actor.collision_layer=row.layer;actor.collision_mask=row.mask;actor.velocity=Vector3.ZERO
	actor.global_position=feet
	if principal!=_session.get_ref().principal:actor.show()

func _disembark(principal:int,feet:Vector3,departing:bool=true)->void:
	var row:Dictionary=_rides[principal];var car:RigidBody3D=row.car
	if row.get("service",false):vehicles.service.leave_shared(principal,departing)
	if row.seat==0:_park(row,car)
	vehicles.unregister_actor(ACTOR_BASE+principal)
	row.revision=vehicles.seat_revision
	_unmount(principal,feet)
	_announce(row,feet)

func _park(row:Dictionary,car:RigidBody3D)->void:
	if "session_controls" in car:car.session_controls=Callable()
	if car.has_method("set_drive"):car.set_drive(0,0)
	if row.has("focus"):car.streaming.owns_focus=row.focus
	vehicles.adapter(car).restore_parked(car,car.global_transform)
	vehicles.sync_body(row.id,car)
	game.terrain.changed_since_save=true
	var session:RefCounted=_session.get_ref()
	var key:="v%d"%row.id
	if session._spawn_poses.has(key) or session.spawn_capacity_available():
		session._spawn_poses[key]=["spawn_pose",key,row.kind,car.global_transform]

# One complete roster and one motion revision per vehicle. Seat zero
# exclusively owns controls. Clothing travels in seat order, including gaps.
func _transition(row:Dictionary,feet:Vector3)->Array:
	var packet:=["ride",row.id,0,row.car.global_transform,feet,row.revision,row.kind]
	var passengers:Array=[]
	var looks:=[[0,0,0]]
	for id:int in _rides:
		var rider:Dictionary=_rides[id]
		if rider.id!=row.id:continue
		while looks.size()<=rider.seat:looks.append([0,0,0])
		looks[rider.seat]=rider.get("look",[0,0,0])
		if rider.seat==0:packet[2]=id
		else:
			while passengers.size()<rider.seat:passengers.append(0)
			passengers[rider.seat-1]=id
	if packet[2]!=0 or not passengers.is_empty():
		packet.append(passengers);packet.append(looks)
	return packet
func _announce(row:Dictionary,feet:Vector3)->void:
	var session:RefCounted=_session.get_ref()
	for rider:Dictionary in _rides.values():
		if rider.id==row.id:rider.revision=row.revision
	var packet:=_transition(row,feet)
	for peer:int in session._peers:
		if session.connection_principal(peer)>0:session._control(peer,packet)
func replay(peer:int)->void:
	if is_instance_valid(game) and "combat" in game and game.combat!=null:
		var row:Dictionary=_session.get_ref()._peers[peer]
		row.window_replay={}
		send_glass(peer,row)
	var sent:Dictionary={}
	for row:Dictionary in _rides.values():
		if sent.has(row.id):continue
		sent[row.id]=true
		_session.get_ref()._control(peer,_transition(row,row.start))

# The join checkpoint can be older than the last shot. Send one page at a
# time on the same ordered lane as live impacts, retrying refused writes.
func send_glass(peer:int,row:Dictionary)->void:
	var cursor:Dictionary=row.window_replay
	var glass:RefCounted=game.combat.glass
	var bytes:PackedByteArray=cursor.bytes if cursor.has("bytes") else glass.capture_snapshot()
	var offset:int=cursor.get("offset",0)
	var end:=mini(offset+glass.PAGE_BYTES,bytes.size())
	if not _session.get_ref()._control(peer,["window_state",offset,end==bytes.size(),bytes.slice(offset,end)]):return
	if end==bytes.size():row.erase("window_replay")
	else:row.window_replay={"bytes":bytes,"offset":end}

func receive_glass(fields:Array)->void:
	if fields.size()!=4 or not fields[1] is int or not fields[2] is bool or not fields[3] is PackedByteArray:return
	if is_instance_valid(game) and "combat" in game and game.combat!=null:
		game.combat.glass.receive_page(fields[1],fields[2],fields[3])

func ride(fields:Array)->void:
	if fields.size() not in [7,8,9] or not fields[1] is int or not fields[2] is int or not fields[3] is Transform3D or not fields[4] is Vector3 or not fields[5] is int or not fields[6] is String:return
	var id:int=fields[1];var pose:Transform3D=fields[3]
	if id<=0 or fields[5]<=_versions.get(id,0) or not pose.is_finite() or not fields[4].is_finite() or not vehicles.packs.vehicles.has(fields[6]):return
	var seats:=[fields[2]]
	if fields.size()>=8:
		if not fields[7] is Array or fields[7].size()>=vehicles.seat_count(fields[6]):return
		seats.append_array(fields[7])
	if fields.size()==9:
		if not fields[8] is Array or fields[8].size()!=seats.size():return
		for look:Variant in fields[8]:
			if not valid_look(look):return
	var aboard:Dictionary={}
	for seat in seats.size():
		if not seats[seat] is int or seats[seat]<0:return
		var rider:int=seats[seat]
		if rider==0:continue
		if aboard.has(rider) or (_rides.has(rider) and _rides[rider].id!=id):return
		aboard[rider]=seat
	_versions[id]=fields[5]
	var spawner:RefCounted=game.session_menu.spawner;var key:="v%d"%id
	var car:=_body(id)
	if is_instance_valid(car):
		# Keep the client checkpoint's proximity index at the parking point.
		# Otherwise the second driver would have to walk to the old position.
		if seats[0]==0:vehicles.fleet.set_pose(id,pose)
	else:car=spawner._replicas.get(key)
	if not is_instance_valid(car):
		spawner.present_spawn(key,fields[6],pose)
	else:car.global_transform=pose
	for other:int in _rides.keys():
		if _rides[other].id==id and not aboard.has(other):_unmount(other,fields[4])
	for rider:int in aboard:
		var row:Dictionary=_rides.get(rider,{})
		var look:Array=fields[8][aboard[rider]] if fields.size()==9 else [0,0,0]
		if row.get("look",[])!=look or row.get("seat",-1)!=aboard[rider]:_hide_rider(row)
		row.look=look
		row.merge({"id":id,"seat":aboard[rider],"kind":fields[6],"pose":pose,"revision":fields[5],"car":car},true)
		_rides[rider]=row

# A service driver is an NPC, so there is no player input or seat-zero
# principal. Replicate its walk and vehicle independently of the passenger.
func _service_frame(tick:int,moving:Array)->void:
	if not "service" in vehicles or vehicles.service==null:return
	var service:Node=vehicles.service
	if not service.active():
		if not _shuttle.is_empty():
			var session:RefCounted=_session.get_ref()
			for peer:int in session._peers:
				if session.connection_principal(peer)>0:session._control(peer,["service_park",tick,_shuttle.id,_shuttle.pose])
			_shuttle={}
		return
	if not is_instance_valid(service.car):return
	var id:int=service.identity()
	var status:String=service.status_text.get_slice("\n",0)
	if service.state.passenger and service.state.phase in [service.OUTBOUND,service.RETURNING]:status+=" · E to stop"
	_shuttle={"id":id,"customer":service.customer,"status":status,"car":service.car,"pose":service.car.global_transform}
	moving.append([id,0,service.car.global_transform,vehicles.fleet.get_record(id).kind,service.state.seated,service.state.driver_position,float(service.state.driver_yaw),service.customer,status.left(112)])

func _receive_service(entry:Array,tick:int)->void:
	if tick<=_shuttle_end or not entry[0] is int or entry[0]<=0 or entry[1]!=0 or not entry[2] is Transform3D or not entry[2].is_finite():return
	if not entry[3] is String or not vehicles.packs.vehicles.has(entry[3]) or not entry[4] is bool or not entry[5] is Vector3 or not entry[5].is_finite() or not entry[6] is float or not is_finite(entry[6]) or not entry[7] is int or not entry[8] is String:return
	if _shuttle.get("id",0)!=entry[0]:
		_hide_rider(_shuttle)
		_shuttle={"id":entry[0],"seat":0,"car":null,"look":clothing_ids(Seat.Display.WOVEN)}
	var service:Node=game.trader.ride
	_shuttle.merge({"tick":tick,"seated":entry[4],"pose":entry[2],"customer":entry[7],"status":entry[8]},true)
	service.remote_trip={"at":entry[5],"seated":entry[4]}
	var actor:CharacterBody3D=game.trader.actor
	if is_instance_valid(actor):
		var walked:=actor.global_position.distance_squared_to(entry[5])>.001
		actor.global_position=entry[5];actor.rotation.y=entry[6]
		actor.visible=not entry[4];actor.collision_layer=0 if entry[4] else 8
		if not entry[4]:game.trader.animate_walk(walked)
	if not is_instance_valid(_shuttle.car):
		_shuttle.car=_body(entry[0])
		if not is_instance_valid(_shuttle.car):
			var spawner:RefCounted=game.session_menu.spawner
			var key:="v%d"%entry[0]
			if not spawner._replicas.has(key) and not _shuttle.get("requested",false):
				_shuttle.requested=true
				spawner.present_spawn(key,entry[3],entry[2])
			_shuttle.car=spawner._replicas.get(key)
	if not entry[4]:_hide_rider(_shuttle)
	elif is_instance_valid(_shuttle.car):_show_rider(_shuttle)

func service_park(fields:Array)->void:
	if fields.size()!=4 or not fields[1] is int or not fields[2] is int or not fields[3] is Transform3D or not fields[3].is_finite():return
	if fields[1]<=_shuttle_end or fields[1]<_shuttle.get("tick",0):return
	_shuttle_end=fields[1]
	if _shuttle.get("id",0)!=fields[2]:return
	if is_instance_valid(_shuttle.car):_shuttle.car.global_transform=fields[3]
	_hide_rider(_shuttle);_shuttle={}
	game.trader.ride.remote_trip={}
	game.trader.retire_actor()

func step(tick:int,delta:float)->void:
	if not is_instance_valid(game) or game.motion_driver==null:return
	game.motion_driver.activity=self
	var session:RefCounted=_session.get_ref()
	game.combat.session_step(delta,session._server)
	if not session._server:
		creatures.client_begin()
		return
	if not _trips.is_empty():_advance_travel()
	# The native queue shares its bandwidth budget across peers. Reduce
	# disposable full-set frequency as fanout grows, never the physics rate.
	var scale:=maxi(1,ceili(session._peers.size()/3.0))
	var moving:Array=[]
	for principal:int in _rides:
		var row:Dictionary=_rides[principal];var car:RigidBody3D=row.car
		if row.seat!=0:continue
		if car.has_method("set_drive"):
			var axes:=_axes(principal);car.set_drive(axes.z,axes.x)
		if tick%12==0:vehicles.sync_body(row.id,car)
		if tick%(3*scale)==0:
			var snapshot:Array=[row.id,row.revision,car.global_transform]
			var adapter:RefCounted=vehicles.adapter(car)
			if adapter.has_method("wheel_pose"):snapshot.append(adapter.wheel_pose(car))
			moving.append(snapshot)
	if tick%(3*scale)==0:_service_frame(tick,moving)
	if not moving.is_empty():_broadcast(VEHICLES,tick,Wire.encode_value(moving))
	creatures.simulate(delta,_rides)
	if tick%12==0:_publish_party(tick)
	if tick%(8*scale)==0:creatures.publish_bodies()
	if not _effects.is_empty():
		_broadcast(EFFECTS,tick,Wire.encode_value(_effects.slice(0,6)))
		_effects=_effects.slice(6)
	if tick%(4*scale)==0:_broadcast(CREATURES,tick,creatures.snapshot())

# Positions remain available outside avatar range. Encode one bounded frame
# per party and use the replaceable motion lane, never the public broadcast.
func _publish_party(tick:int)->void:
	var session:RefCounted=_session.get_ref()
	var roster:RefCounted=session.social
	if roster.players.size()<2:return
	var bridge:RefCounted=_bridge.get_ref()
	var frames:Dictionary={}
	for leader:int in roster.players:
		if roster.party(leader)!=leader:continue
		var ids:Array=roster.members(leader)
		if ids.size()<2:continue
		var rows:Array=[]
		for id:int in ids:
			var body:CharacterBody3D=bridge.authoritative_body(id)
			var life:RefCounted=creatures._players.get(id,{}).get("life")
			if not is_instance_valid(body) or life==null:continue
			var player:Dictionary=roster.players[id]
			rows.append([id,player.entity,player.generation,body.global_position,ceili(life.snapshot().health)])
		if rows.size()<2:continue
		var fields:=[leader,rows]
		if roster.party(session.principal)==leader:roster.update_team(fields)
		frames[leader]=Wire.encode_value(fields)
	if frames.is_empty() or session._peers.is_empty():return
	var adapter:RefCounted=session._adapter()
	var c:Dictionary=adapter.session_constants()
	for peer:int in session._peers:
		var leader:int=roster.party(session.connection_principal(peer))
		if frames.has(leader):adapter.send_session(peer,c.STATE,c.MOTION,PARTY,tick,frames[leader],PARTY)

func _broadcast(domain:int,tick:int,data:PackedByteArray)->void:
	var session:RefCounted=_session.get_ref()
	if data.is_empty() or session._peers.is_empty():return
	var adapter:RefCounted=session._adapter()
	var c:Dictionary=adapter.session_constants()
	for peer:int in session._peers:
		if session.connection_principal(peer)>0:adapter.send_session(peer,c.STATE,c.MOTION,domain,tick,data,domain)

func receive(domain:int,tick:int,bytes:PackedByteArray)->void:
	if _received.has(domain):
		var difference:int=(tick-_received[domain])&0xffffffff
		if difference==0 or difference>=0x80000000:return
	_received[domain]=tick
	if domain==CREATURES:creatures.receive(bytes);return
	var decoded:=Wire.decode_value(bytes)
	if not decoded.ok or not decoded.value is Array or decoded.value.size()>9:return
	if domain==PARTY:
		_session.get_ref().social.update_team(decoded.value)
		return
	if domain==EFFECTS:
		_receive_effects(decoded.value)
		return
	for entry:Variant in decoded.value:
		if entry is Array and entry.size()==9:
			_receive_service(entry,tick)
			continue
		if not entry is Array or entry.size() not in [3,4] or not entry[0] is int or not entry[1] is int or not entry[2] is Transform3D or not entry[2].is_finite():continue
		if entry.size()==4 and (not entry[3] is PackedByteArray or entry[3].size()!=12):continue
		for row:Dictionary in _rides.values():
			if row.id==entry[0] and row.revision==entry[1]:
				row.pose=entry[2]
				if entry.size()==4:row.wheels=entry[3]

func hide_drivers()->void:
	var session:RefCounted=_session.get_ref()
	for principal:int in _rides:
		var entity:int=session.social.players.get(principal,{}).get("entity",0)
		var avatar:Node3D=_bridge.get_ref()._avatars.get(entity)
		if is_instance_valid(avatar):avatar.hide()

func present(delta:float)->void:
	var session:RefCounted=_session.get_ref()
	if not session._server:
		creatures.present(delta)
		if not _shuttle.is_empty() and is_instance_valid(_shuttle.car):
			var car:RigidBody3D=_shuttle.car
			car.global_transform=car.global_transform.interpolate_with(_shuttle.pose,1.0-exp(-delta*20))
		for principal:int in _rides:
			var row:Dictionary=_rides[principal]
			if not is_instance_valid(row.car):row.car=_body(row.id)
			if not is_instance_valid(row.car):row.car=game.session_menu.spawner._replicas.get("v%d"%row.id)
			if not is_instance_valid(row.car):continue
			if principal==session.principal and not row.has("actor"):_mount(principal,row,game.player)
			_show_rider(row)
			if row.seat!=0:continue
			var previous:Transform3D=row.car.global_transform
			var weight:=1.0-exp(-delta*20)
			row.car.global_transform=previous.interpolate_with(row.pose,weight)
			var adapter:RefCounted=vehicles.adapter(row.car)
			if adapter.has_method("present_wheels"):adapter.present_wheels(row.car,previous,row.get("wheels",PackedByteArray()),weight)
	if seated():
		var car:RigidBody3D=_rides[session.principal].car
		if is_instance_valid(car):vehicles.adapter(car).camera_update(car,game.camera,delta)

func depart(id:int)->void:
	_cancel_travel(id)
	creatures.depart(id)
	if not _rides.has(id):
		if is_instance_valid(vehicles) and "service" in vehicles and vehicles.service!=null:vehicles.service.leave_shared(id)
		return
	var row:Dictionary=_rides[id]
	var feet:Vector3=vehicles.safe_exit_for(game,row.car,row.actor.get_rid())
	_disembark(id,feet if feet.is_finite() else row.start)

func close()->void:
	if is_instance_valid(game) and "combat" in game and game.combat!=null:game.combat.glass.cancel_replay()
	if is_instance_valid(game) and is_instance_valid(game.ground_cover) and game.ground_cover.boulder_struck.is_connected(_boulder_struck):
		game.ground_cover.boulder_struck.disconnect(_boulder_struck)
	for id:int in _trips.keys():_cancel_travel(id)
	if is_instance_valid(game) and game.terrain.height_received.is_connected(_travel_height):game.terrain.height_received.disconnect(_travel_height)
	if is_instance_valid(game) and game.combat.session_effect==_queue_effect:
		game.combat.session_effect=Callable();game.combat.session_hit=Callable();game.combat.session_blast=Callable()
	_effects.clear()
	for id:int in _rides.keys():
		if _session.get_ref()._server:depart(id)
		else:_unmount(id,_rides[id].get("start",game.player.global_position))
	if is_instance_valid(vehicles) and "service" in vehicles and vehicles.service!=null:
		if _session.get_ref()._server:vehicles.service.leave_shared(vehicles.service.customer)
		else:vehicles.service.remote_trip={}
	_hide_rider(_shuttle);_shuttle={}
	creatures.close()
