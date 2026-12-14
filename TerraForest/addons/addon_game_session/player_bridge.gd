# SPDX-License-Identifier: 0BSD
extends "res://addons/tf_runtime/api/replication_source.gd"
const Driver=preload("res://addons/player_runtime/player_driver.gd")
var _scene:WeakRef
var _authority:=false
var _actors:Dictionary={}
var _avatars:Dictionary={}
var _local:=0
var _sequence:=0
var _driver:RefCounted
var _callbacks:RefCounted
var _constants:Dictionary={}
var _interest:=PackedVector3Array()
var _last_tick:=0
var _last_received_us:=0
var _last_prediction_ms:=0
var _missed_steps:=0
var _clock_tick:=-1.0
var _clock_us:=0
var _clock_delay:=3.0
var _clock_jitter:=0.0
# Match the native limit for extrapolating a pose between server samples.
const EXTRAPOLATION_TICKS:=3.0
var _awaiting_view_sample:=false
var _spawn_position:=Vector3.ZERO
var _view:=1
var _current_tick:=0
class Avatar extends Node3D:
	var view_pivot:Node3D
class PresentationCallbacks extends RefCounted:
	var source:WeakRef
	func spawn(entity:int,generation:int)->Node3D:
		var value:RefCounted=source.get_ref()
		return value._spawn_remote(entity,generation) if value!=null else null
	func retire(entity:int,generation:int,hidden:bool)->void:
		var value:RefCounted=source.get_ref()
		if value!=null:value._retire_remote(entity,generation,hidden)
func prepare(context:RefCounted)->bool:
	required=true;world_view_required=true
	return register_source(context,context.package_id+".players")
func max_players()->int:return 8 # Existing shared world collision-interest capacity.
func begin(scene:Node,authority:bool)->bool:
	if native_owner!=null or scene==null:return false
	var owner:RefCounted=ClassDB.instantiate("NativePlayerReplica")
	if owner==null:return false
	if Engine.physics_ticks_per_second!=owner.replication_description().physics_hz:return false
	_scene=weakref(scene);_authority=authority
	_spawn_position=scene.player.global_position if "player" in scene and scene.player is CharacterBody3D else scene.focus
	var scene_ref:=weakref(scene)
	var ready:=func(bounds:AABB)->bool:
		var world:Node=scene_ref.get_ref()
		if world==null or not world.startup_complete or world.loading_active:return false
		if world.has_method("collision_ready"):return world.collision_ready(bounds)
		return world._actor_collision_ready(bounds)
	var wet:=func(point:Vector3)->float:
		var world:Node=scene_ref.get_ref()
		return world.lakes.depth_at(point) if world!=null else NAN
	var ladders:Node3D=scene.world_catalog.get("ladder",{}).get("collection")
	_callbacks=PresentationCallbacks.new();_callbacks.source=weakref(self)
	if not owner.configure(ready,wet,ladders) or not owner.configure_presentation(_callbacks.spawn,_callbacks.retire) or not bind_owner(owner):_callbacks=null;return false
	for name:String in ClassDB.class_get_integer_constant_list("NativePlayerReplica",true):_constants[name]=ClassDB.class_get_integer_constant("NativePlayerReplica",name)
	input_limit=_constants.INPUT_BYTES*3;return true
func _make_avatar(entity:int,generation:int)->Node3D:
	var avatar:=_build_avatar(entity,generation)
	var scene:Node=_scene.get_ref() if _scene!=null else null
	if scene!=null and avatar.has_method("bind_world_feedback"):avatar.bind_world_feedback(scene)
	var scope:RefCounted=_scope.get_ref() if _scope!=null else null
	if scope!=null:
		for provider:Dictionary in scope.entries("game.session"):
			if "social" in provider.value:provider.value.social.tag_avatar(avatar,entity,generation)
	return avatar

func _build_avatar(entity:int,generation:int)->Node3D:
	var scope:RefCounted=_scope.get_ref() if _scope!=null else null
	if scope!=null:
		# Explicit mod providers precede the installed default; fallback stays usable
		# in a minimal project without the optional character presentation package.
		for provider:Dictionary in scope.entries("player.avatar")+scope.entries("player.avatar.default"):
			if provider.value is Object and provider.value.has_method("create_avatar"):
				var supplied:Variant=provider.value.create_avatar(entity,generation)
				if supplied is Node3D and not supplied is CollisionObject3D:return supplied
	var avatar:=Avatar.new();avatar.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	var pose:=Node3D.new();avatar.add_child(pose)
	var body:=MeshInstance3D.new();var mesh:=CapsuleMesh.new();mesh.radius=.34;mesh.height=1.8;body.mesh=mesh;body.position.y=.9
	var material:=StandardMaterial3D.new();material.albedo_color=Color.from_hsv(fmod(entity*.381966,1.0),.55,.85);body.material_override=material;pose.add_child(body)
	avatar.view_pivot=Node3D.new();avatar.view_pivot.position.y=1.55;pose.add_child(avatar.view_pivot)
	var facing:=MeshInstance3D.new();var marker:=BoxMesh.new();marker.size=Vector3(.18,.12,.28);facing.mesh=marker;facing.position.z=-.33;facing.material_override=material;avatar.view_pivot.add_child(facing)
	avatar.set_meta("_tf_player_view",avatar.view_pivot.get_instance_id());avatar.set_meta("_tf_player_visual",pose.get_instance_id());return avatar
func _spawn_remote(entity:int,generation:int)->Node3D:
	var scene:Node=_scene.get_ref() if _scene!=null else null
	if scene==null or _avatars.has(entity):return null
	var avatar:=_make_avatar(entity,generation);avatar.set_meta("player_generation",generation);scene.add_child(avatar);_avatars[entity]=avatar;return avatar
func _retire_remote(entity:int,_generation:int,_hidden:bool)->void:
	if _avatars.has(entity):
		var avatar:Node=_avatars[entity];_avatars.erase(entity)
		if is_instance_valid(avatar):avatar.queue_free()
func admit_actor(principal:int,entity:int,generation:int,local:bool)->bool:
	var scene:Node=_scene.get_ref() if _scene!=null else null
	if scene==null or native_owner==null or (not _authority and not local) or _actors.has(principal) or _actors.size()>=max_players():return false
	var has_controller:bool="player" in scene and scene.player is CharacterBody3D
	var body:CharacterBody3D;var owned:=true
	if local and has_controller:
		_driver=Driver.new()
		if not _driver.bind(scene,native_owner):_driver=null;return false
		body=scene.player;owned=false
	else:
		body=CharacterBody3D.new()
		var motor:RefCounted=ClassDB.instantiate("NativePlayerMovement")
		if not motor.configure_body(body):body.free();return false
		scene.add_child(body)
		if _authority:
			var placed:Dictionary=native_owner.prepare_spawn(body,_spawn_position)
			if not placed.ok:body.queue_free();return false
		else:body.global_position=_spawn_position
		if has_controller and _authority:
			var avatar:=_make_avatar(entity,generation);body.add_child(avatar)
			if avatar.has_method("watch_host_edits"):avatar.watch_host_edits(entity)
			if avatar.has_meta("_tf_player_view"):body.set_meta("_tf_player_view",avatar.get_meta("_tf_player_view"))
			if avatar.has_meta("_tf_player_visual"):body.set_meta("_tf_player_visual",avatar.get_meta("_tf_player_visual"))
			if avatar.has_method("present_motion"):body.set_meta("_tf_player_pose",avatar.get_instance_id())
	var mode:int=_constants.AUTHORITY if _authority else _constants.PREDICTED
	if not native_owner.attach(entity,generation,body,mode,scene.movement if not owned else null):
		if owned:body.queue_free()
		elif _driver!=null:_driver.close();_driver=null
		return false
	_actors[principal]={"entity":entity,"generation":generation,"body":body,"owned":owned}
	if local:
		_local=principal;_sequence=0
		if _driver!=null:
			_driver._entity=entity
			# Hosting starts inside the open Multiplayer menu. Apply the same
			# visibility guard when controls bound before the motion driver.
			_driver.refresh_authority_ui()
	return true
func suspend_actor(principal:int)->void:
	if _authority and _actors.has(principal):
		var row:Dictionary=_actors[principal];native_owner.resume_input(row.entity,row.generation)
## Trusted domain lookup. Remote requests cannot supply body transforms or RIDs.
func authoritative_body(principal:int)->CharacterBody3D:
	return _actors[principal].body if _authority and _actors.has(principal) else null
func local_action_ready()->bool:
	if native_owner==null or not _actors.has(_local):return false
	var state:Dictionary=native_owner.actor_state(_actors[_local].entity)
	return state.get("input_ready",false) and state.get("view",0)==_view
func authoritative_actor(principal:int)->Dictionary:
	if not _authority or not _actors.has(principal):return {"ok":false}
	var row:Dictionary=_actors[principal]
	if not is_instance_valid(row.body) or not row.body.is_inside_tree():return {"ok":false}
	var pose:Dictionary=native_owner.action_pose(row.entity,row.generation)
	if not pose.get("ok",false):return {"ok":false}
	pose.merge({"body":row.body,"entity":row.entity,"generation":row.generation});return pose
func resume_actor(principal:int)->bool:
	if not _authority or not _actors.has(principal):return false
	var row:Dictionary=_actors[principal];return native_owner.resume_input(row.entity,row.generation)
func retire_actor(principal:int,entity:int,generation:int)->void:
	if not _actors.has(principal):return
	var row:Dictionary=_actors[principal]
	if row.entity!=entity or row.generation!=generation:return
	native_owner.detach(entity,generation);_actors.erase(principal)
	if row.owned and is_instance_valid(row.body):row.body.queue_free()
	if principal==_local:
		_local=0
		if _driver!=null:_driver.close();_driver=null
func capture_intent()->PackedByteArray:
	if _driver==null or not _actors.has(_local):return PackedByteArray()
	var state:Dictionary=native_owner.actor_state(_actors[_local].entity)
	if not _authority and not state.get("baseline",false):return PackedByteArray()
	var bytes:PackedByteArray=_driver.sample((_sequence+1)&0xffffffff,_view)
	if _authority and not bytes.is_empty():_sequence=(_sequence+1)&0xffffffff
	return bytes
func accept_intent(principal:int,bytes:PackedByteArray)->bool:
	if not _authority or not _actors.has(principal) or bytes.is_empty() or bytes.size()>input_limit:return false
	var row:Dictionary=_actors[principal];return native_owner.submit_input(row.entity,row.generation,bytes)
func predict_intent(bytes:PackedByteArray,view:int)->bool:
	if _authority or not _actors.has(_local):return false
	var entity:int=_actors[_local].entity
	if not native_owner.actor_state(entity).get("baseline",false):return false
	if not native_owner.predict(entity,bytes,view):
		_missed_steps+=1
		return false
	var now:=Time.get_ticks_msec()
	if _last_prediction_ms>0 and now-_last_prediction_ms>=500:
		preload("res://addons/world_runtime/action_log.gd").record("session.guest_input_gap",{"view":view,"gap_ms":now-_last_prediction_ms,"refused_steps":_missed_steps,"snapshot_age_ms":(Time.get_ticks_usec()-_last_received_us)/1000})
	_last_prediction_ms=now;_missed_steps=0
	_sequence=native_owner.actor_state(entity).head;return true
func intent_packet()->PackedByteArray:return native_owner.input_packet(_actors[_local].entity) if _actors.has(_local) else PackedByteArray()
func interest_position(principal:int)->Vector3:
	return _actors[principal].body.global_position if _actors.has(principal) and is_instance_valid(_actors[principal].body) else Vector3.INF
func protection_bounds()->Array:
	var result:Array=[]
	if native_owner!=null:
		for position:Vector3 in native_owner.physical_positions():result.append(AABB(position+Vector3(-.4,0,-.4),Vector3(.8,1.8,.8)))
	return result
func _update_interest()->void:
	var scene:Node=_scene.get_ref() if _scene!=null else null
	if scene==null:return
	var points:PackedVector3Array=native_owner.physical_positions()
	for index in points.size():points[index]=points[index].snapped(Vector3(4,4,4))
	if points==_interest:return
	_interest=points
	if scene.has_method("set_interest"):scene.set_interest(points);return
	scene.terrain.set_navigation_interest(points,true);scene.structures.blocks.set_navigation_interest(points)
	scene.vegetation.trunk_collision.set_navigation_interest(points)
	if scene.ground_enabled and scene.ground_cover.rock_collision!=null:scene.ground_cover.rock_collision.set_navigation_interest(points)
	for collection:Node3D in scene.structures.all_model_collections().values():collection.set_navigation_interest(points)
func simulate(tick:int,view:int)->bool:
	_current_tick=tick
	_update_interest()
	if _authority:native_owner.authority_tick(tick,view)
	return true # Unready individual bodies wait at the existing native barrier.
func received()->void:
	# A remote pose has its own server tick even if our input cannot yet
	# be acknowledged against the new collision. Never depend on our motor.
	var tick:int=native_owner.presentation_sample()
	if tick>=0:_observe_clock(tick,Time.get_ticks_usec())
func _observe_clock(server_tick:int,now_us:int)->void:
	if _last_received_us>0:
		var ticks:=(server_tick-_last_tick)&0xffffffff
		if ticks==0 or ticks>=0x80000000:return
		if _awaiting_view_sample or now_us-_last_received_us>250000:
			# Re-anchor on a real sample after a fence or a stalled host.
			# Slewing from a stale clock would hide even newly received poses.
			_clock_us=0
		else:
			var jitter:=absf(float(now_us-_last_received_us)*60.0/1000000.0-ticks)
			_clock_jitter=lerpf(_clock_jitter,jitter,.1)
			_clock_delay=clampf(3.0+2.0*_clock_jitter,3.0,9.0)
	_awaiting_view_sample=false
	_last_tick=server_tick;_last_received_us=now_us
func establish_view(view:int)->bool:
	if native_owner==null or not native_owner.set_view(view):return false
	if _view!=view:
		_sequence=0
		_last_prediction_ms=0;_missed_steps=0
		_awaiting_view_sample=not _authority and _last_received_us>0
	_view=view;return true
func resync_required()->bool:return native_owner!=null and native_owner.resynchronization_required()
func present(_tick:float)->void:
	if not _authority and _last_received_us>0:
		native_owner.present(presentation_tick())
		if _driver!=null and _driver.activity!=null:_driver.activity.hide_drivers()
## Addon presentation shares the motion owner's timeline and admitted views.
func presentation_tick(now_us:int=0)->float:
	if _authority:return float(_current_tick)
	if _last_received_us<=0:return -1.0
	if now_us<=0:now_us=Time.get_ticks_usec()
	if _awaiting_view_sample:
		# A reliable fence can arrive first. Only a newer server sample
		# establishes how far time has advanced on the other side.
		return _clock_tick if _clock_tick>=0 else float(_last_tick)
	var target:=fposmod(_last_tick+float(now_us-_last_received_us)*60.0/1000000.0-_clock_delay,4294967296.0)
	var elapsed:=float(maxi(0,now_us-_clock_us))/1000000.0
	if _clock_us==0 or elapsed>.5:_clock_tick=target
	else:
		var advance:=elapsed*60.0
		var estimated:=fposmod(_clock_tick+advance,4294967296.0)
		var error:=fposmod(target-estimated+2147483648.0,4294967296.0)-2147483648.0
		# Slew the render clock; packet jitter must not rewind a visible player.
		_clock_tick=fposmod(estimated+clampf(error,-advance*.1,advance*.1),4294967296.0)
	# When the entire server stalls, local wall time cannot establish that
	# an individual actor went missing. Advance only through extrapolation.
	# Other players' fresh samples still age out an absent actor normally.
	var lead:=fposmod(_clock_tick-_last_tick+2147483648.0,4294967296.0)-2147483648.0
	if lead>EXTRAPOLATION_TICKS:_clock_tick=fposmod(_last_tick+EXTRAPOLATION_TICKS,4294967296.0)
	_clock_us=now_us
	return _clock_tick
func presentation_views()->Dictionary:
	var result:Dictionary={}
	for row:Dictionary in _actors.values():
		if row.owned and is_instance_valid(row.body) and row.body.has_meta("_tf_player_view"):
			var view:Object=instance_from_id(row.body.get_meta("_tf_player_view"))
			if view is Node3D:result[row.entity]={"generation":row.generation,"node":view}
	for entity:int in _avatars:
		var avatar:Node3D=_avatars[entity]
		if is_instance_valid(avatar) and avatar.has_meta("_tf_player_view"):
			var view:Object=instance_from_id(avatar.get_meta("_tf_player_view"))
			if view is Node3D:result[entity]={"generation":int(avatar.get_meta("player_generation",0)),"node":view}
	return result
func stop()->void:
	_last_prediction_ms=0;_missed_steps=0
	for principal:int in _actors.keys():
		var row:Dictionary=_actors[principal];retire_actor(principal,row.entity,row.generation)
	for avatar:Node in _avatars.values():
		if is_instance_valid(avatar):avatar.queue_free()
	_awaiting_view_sample=false
	_avatars.clear();_scene=null;_local=0;_interest=PackedVector3Array();_last_received_us=0;_clock_us=0;_clock_tick=-1.0;_clock_delay=3.0;_clock_jitter=0.0;super.stop();_callbacks=null
