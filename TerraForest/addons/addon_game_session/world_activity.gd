# SPDX-License-Identifier: 0BSD
extends RefCounted
## Reliable driver transitions bracket disposable snapshots. No client sends
## a transform, a player identity, or a request to simulate world objects.
const Wire=preload("res://addons/addon_network_peer/wire.gd")
const VEHICLES:=65535
const CREATURES:=65534
const EFFECTS:=65533
var _effects:Array=[]
const CARRIER:="_tf_session_carrier"
const ACTOR_BASE:=0x100000000
var game:Node
var vehicles:Node
var _bridge:WeakRef
var _session:WeakRef
var _rides:Dictionary={}
var _versions:Dictionary={}
var _received:Dictionary={}
var _camera:Transform3D
var _candidate:=0
var _next_query:=0
var creatures:=preload("session_creatures.gd").new()

func attach(scene:Node,bridge:RefCounted,session:RefCounted)->void:
	game=scene;vehicles=game.world_vehicle
	_bridge=weakref(bridge);_session=weakref(session)
	creatures.attach(scene,session,bridge)
	if session._server:
		game.combat.session_effect=_queue_effect
		game.combat.session_blast=creatures.blast
		game.combat.session_hit=creatures.hit_feedback

func _queue_effect(event:Array)->void:
	# Only cosmetic events can be dropped. World changes use the journal.
	if _effects.size()<16:_effects.append(event)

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
	return nearest

func hint()->void:
	if game.session_menu.visible_ui() or game.player_hud.inventory_open or game.storage.opened:return
	if seated():
		game.player_hud.show_interaction_hint("WASD drive · Space brake · E exit when stopped")
		return
	if Time.get_ticks_msec()>=_next_query:
		_candidate=_nearest();_next_query=Time.get_ticks_msec()+150
	if _candidate>0:game.player_hud.show_interaction_hint("E  Drive vehicle")

func interact()->bool:
	var session:RefCounted=_session.get_ref()
	var id:int=0 if seated() else _nearest()
	if id==0 and not seated():return false
	var fields:=["seat_request",id]
	if session._server:request(session.principal,fields)
	elif not session._control(1,fields):game._show_lake_notice("Vehicle request unavailable")
	return true

func request(principal:int,fields:Array)->void:
	var session:RefCounted=_session.get_ref()
	if not session._server or session.mode!="hosting" or principal<=0 or fields.size()!=2 or not fields[1] is int or fields[1]<0:return
	var actor:CharacterBody3D=_bridge.get_ref().authoritative_body(principal)
	if not is_instance_valid(actor) or game.loading_active or game.shutdown_requested:return
	if actor.has_meta("_tf_return_spawn"):return
	var id:int=fields[1]
	if _rides.has(principal):
		if id!=0:return
		var car:RigidBody3D=_rides[principal].car
		if car.linear_velocity.length()>2.0:session.spawn_notice(principal,"Stop before exiting");return
		var feet:Vector3=vehicles.safe_exit_for(game,car,actor.get_rid())
		if not feet.is_finite():session.spawn_notice(principal,"No clear exit nearby");return
		_park(principal,feet)
		return
	if id==0 or vehicles.is_service(id) or not vehicles.reachable(game,id,actor):
		session.spawn_notice(principal,"Walk closer to the vehicle");return
	if vehicles.occupant(id)>0:session.spawn_notice(principal,"Seat occupied");return
	if vehicles.fleet_enabled and not is_instance_valid(_body(id)):
		vehicles.activation.select_for_entry(actor.global_position,game.terrain.focus,id)
	var car:=_body(id)
	if not is_instance_valid(car) or not ("session_controls" in car or car.has_method("set_drive")):
		session.spawn_notice(principal,"Vehicle unavailable");return
	var owner:=ACTOR_BASE+principal
	if not vehicles.register_actor(owner,actor.get_global_position):return
	var claim:Dictionary=vehicles.claim_seat(owner,id)
	if not claim.ok:
		vehicles.unregister_actor(owner);session.spawn_notice(principal,claim.get("reason","Seat unavailable"));return
	var row:Dictionary={"id":id,"kind":vehicles.fleet.get_record(id).kind,"car":car,"revision":vehicles.seat_revision,"pose":car.global_transform}
	_rides[principal]=row
	_mount(principal,row,actor)
	vehicles.coasting.erase(id)
	vehicles.adapter(car).controls(car,false)
	# A remote driver's interest already follows the seated player body.
	# Keep the listen player's main terrain focus independent.
	if "streaming" in car and car.streaming!=null:
		row.focus=car.streaming.owns_focus
		car.streaming.owns_focus=principal==session.principal
	if "session_controls" in car:car.session_controls=_axes.bind(principal)
	car.freeze=false;car.sleeping=false;car.set_physics_process(true)
	_announce(row,principal,actor.global_position)

func _axes(principal:int)->Vector3:
	var bridge:RefCounted=_bridge.get_ref()
	if bridge==null or not bridge._actors.has(principal):return Vector3.ZERO
	var input:Dictionary=bridge.native_owner.actor_state(bridge._actors[principal].entity)
	if not input.get("input_ready",false):return Vector3.ZERO
	var flags:int=input.control_flags;var direction:Vector3=input.control_direction
	return Vector3(-signf(direction.x),-1 if flags&bridge._constants.JUMP else (1 if flags&bridge._constants.SPRINT else 0),-signf(direction.z))

func _mount(principal:int,row:Dictionary,actor:CharacterBody3D)->void:
	row.actor=actor;row.layer=actor.collision_layer;row.mask=actor.collision_mask;row.start=actor.global_position
	actor.collision_layer=0;actor.collision_mask=0;actor.velocity=Vector3.ZERO
	actor.set_meta(CARRIER,row.car.get_instance_id())
	if principal==_session.get_ref().principal:
		_camera=game.camera.transform
		game.world_attack.cancel();game.world_item_use.cancel();game.combat.cancel_reload()
		game.terrain_placement_preview.clear()
	else:actor.hide()

func _unmount(principal:int,feet:Vector3)->void:
	var row:Dictionary=_rides[principal]
	_rides.erase(principal)
	var actor:CharacterBody3D=row.get("actor")
	if not is_instance_valid(actor):return
	actor.remove_meta(CARRIER)
	actor.collision_layer=row.layer;actor.collision_mask=row.mask;actor.velocity=Vector3.ZERO
	actor.global_position=feet
	if principal==_session.get_ref().principal:game.camera.transform=_camera;_next_query=0
	else:actor.show()

func _park(principal:int,feet:Vector3)->void:
	var row:Dictionary=_rides[principal];var car:RigidBody3D=row.car
	if "session_controls" in car:car.session_controls=Callable()
	if car.has_method("set_drive"):car.set_drive(0,0)
	if row.has("focus"):car.streaming.owns_focus=row.focus
	vehicles.adapter(car).restore_parked(car,car.global_transform)
	vehicles.sync_body(row.id,car);vehicles.unregister_actor(ACTOR_BASE+principal)
	game.terrain.changed_since_save=true
	row.revision=vehicles.seat_revision
	_unmount(principal,feet)
	var session:RefCounted=_session.get_ref()
	var key:="v%d"%row.id
	if session._spawn_poses.has(key) or session.spawn_capacity_available():
		session._spawn_poses[key]=["spawn_pose",key,row.kind,car.global_transform]
	_announce(row,0,feet)

func _transition(row:Dictionary,principal:int,feet:Vector3)->Array:
	return ["ride",row.id,principal,row.car.global_transform,feet,row.revision,row.kind]
func _announce(row:Dictionary,principal:int,feet:Vector3)->void:
	var session:RefCounted=_session.get_ref()
	for peer:int in session._peers:
		if session.connection_principal(peer)>0:session._control(peer,_transition(row,principal,feet))
func replay(peer:int)->void:
	for id:int in _rides:_session.get_ref()._control(peer,_transition(_rides[id],id,_rides[id].start))

func ride(fields:Array)->void:
	if fields.size()!=7 or not fields[1] is int or not fields[2] is int or not fields[3] is Transform3D or not fields[4] is Vector3 or not fields[5] is int or not fields[6] is String:return
	var id:int=fields[1];var principal:int=fields[2];var pose:Transform3D=fields[3]
	if id<=0 or principal<0 or fields[5]<=_versions.get(id,0) or not pose.is_finite() or not fields[4].is_finite() or not vehicles.packs.vehicles.has(fields[6]):return
	_versions[id]=fields[5]
	var spawner:RefCounted=game.session_menu.spawner;var key:="v%d"%id
	var car:=_body(id)
	if is_instance_valid(car):
		# Keep the client checkpoint's proximity index at the parking point.
		# Otherwise the second driver would have to walk to the old position.
		if principal==0:vehicles.fleet.set_pose(id,pose)
	else:car=spawner._replicas.get(key)
	if not is_instance_valid(car):
		spawner.present_spawn(key,fields[6],pose)
	else:car.global_transform=pose
	for other:int in _rides.keys():
		if _rides[other].id==id:_unmount(other,fields[4])
	if principal==0:return
	_rides[principal]={"id":id,"pose":pose,"revision":fields[5],"car":car}

func step(tick:int,delta:float)->void:
	if not is_instance_valid(game) or game.motion_driver==null:return
	game.motion_driver.activity=self
	var session:RefCounted=_session.get_ref()
	game.combat.session_step(delta,session._server)
	if not session._server:
		creatures.client_begin()
		return
	# The native queue shares its bandwidth budget across peers. Reduce
	# disposable full-set frequency as fanout grows, never the physics rate.
	var scale:=maxi(1,ceili(session._peers.size()/3.0))
	var moving:Array=[]
	for principal:int in _rides:
		var row:Dictionary=_rides[principal];var car:RigidBody3D=row.car
		if car.has_method("set_drive"):
			var axes:=_axes(principal);car.set_drive(axes.z,axes.x)
		if tick%12==0:vehicles.sync_body(row.id,car)
		if tick%(3*scale)==0:moving.append([row.id,row.revision,car.global_transform])
	if not moving.is_empty():_broadcast(VEHICLES,tick,Wire.encode_value(moving))
	creatures.simulate(delta,_rides)
	if not _effects.is_empty():
		_broadcast(EFFECTS,tick,Wire.encode_value(_effects.slice(0,6)))
		_effects=_effects.slice(6)
	if tick%(4*scale)==0:_broadcast(CREATURES,tick,creatures.snapshot())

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
	if not decoded.ok or not decoded.value is Array or decoded.value.size()>8:return
	if domain==EFFECTS:
		_receive_effects(decoded.value)
		return
	for entry:Variant in decoded.value:
		if not entry is Array or entry.size()!=3 or not entry[2] is Transform3D or not entry[2].is_finite():continue
		for row:Dictionary in _rides.values():
			if row.id==entry[0] and row.revision==entry[1]:row.pose=entry[2]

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
		for principal:int in _rides:
			var row:Dictionary=_rides[principal]
			if not is_instance_valid(row.car):row.car=game.session_menu.spawner._replicas.get("v%d"%row.id)
			if not is_instance_valid(row.car):continue
			if principal==session.principal and not row.has("actor"):_mount(principal,row,game.player)
			row.car.global_transform=row.car.global_transform.interpolate_with(row.pose,1.0-exp(-delta*20))
	if seated():
		var car:RigidBody3D=_rides[session.principal].car
		if is_instance_valid(car):vehicles.adapter(car).camera_update(car,game.camera,delta)

func depart(id:int)->void:
	creatures.depart(id)
	if not _rides.has(id):return
	var row:Dictionary=_rides[id]
	var feet:Vector3=vehicles.safe_exit_for(game,row.car,row.actor.get_rid())
	_park(id,feet if feet.is_finite() else row.start)

func close()->void:
	if is_instance_valid(game) and game.combat.session_effect==_queue_effect:
		game.combat.session_effect=Callable();game.combat.session_hit=Callable();game.combat.session_blast=Callable()
	_effects.clear()
	for id:int in _rides.keys():
		if _session.get_ref()._server:depart(id)
		else:_unmount(id,_rides[id].get("start",game.player.global_position))
	creatures.close()
