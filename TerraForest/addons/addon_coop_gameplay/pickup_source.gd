# SPDX-License-Identifier: 0BSD
extends "res://addons/tf_runtime/api/replication_source.gd"
## The shared clock advances the existing pool once on authority. Native owners
## do all interest filtering, metadata coding and public-view record work.
var _scene:WeakRef
var _authority:=false
var _players:WeakRef
var _ready:Callable
func prepare(context:RefCounted)->bool:
	world_view_required=true;interest_radius=64
	return register_source(context,context.package_id+".pickups")
func begin(scene:Node,authority:bool)->bool:
	if scene==null or native_owner!=null or not "pickups" in scene:return false
	var owner:RefCounted=ClassDB.instantiate("NativePickupReplica")
	if owner==null or not owner.configure(authority,scene.pickups.global_transform):return false
	if not authority:scene.pickups.physics.reset()
	for batch:int in scene.pickups.stores:
		if not owner.bind_batch(batch,scene.pickups.stores[batch],scene.pickups.stacks[batch]):return false
	_scene=weakref(scene);_authority=authority
	_ready=scene.collision_ready if scene.has_method("collision_ready") else scene._actor_collision_ready
	return bind_owner(owner)
func simulate(_tick:int,_view:int)->bool:
	var scene:Node=_scene.get_ref() if _scene!=null else null
	if scene==null or native_owner==null:return false
	if not _authority:return true
	if _players==null:
		var scope:RefCounted=_scope.get_ref() if _scope!=null else null
		if scope!=null:
			for provider:Dictionary in scope.world.packages.entries("replication.source"):
				if provider.value.has_method("authoritative_actor") and provider.value.native_owner!=null:_players=weakref(provider.value.native_owner);break
	var players:RefCounted=_players.get_ref() if _players!=null else null
	if players==null:return false
	if not native_owner.set_interest(players.physical_positions()):return false
	scene.pickups.step_physics(1.0/Engine.physics_ticks_per_second,scene.startup_complete and not scene.loading_active and not scene.shutdown_requested and scene.terrain.world_ready and not scene.terrain.pending_edit,_ready)
	return true
func received()->void:
	var scene:Node=_scene.get_ref() if _scene!=null else null
	if scene!=null:scene.pickups.projection_changed()
func present(_tick:float)->void:
	var scene:Node=_scene.get_ref() if _scene!=null else null
	if scene==null:return
	var focus:Vector3=scene.player.global_position if "player" in scene else scene.focus
	# Presentation receives an absolute session tick. Only elapsed frame time
	# belongs in the pickup refresh timer. Dirty projections still draw now.
	scene.pickups.update_view(scene.get_process_delta_time(),focus,scene.startup_complete and not scene.loading_active and not scene.shutdown_requested)
func stop()->void:
	var scene:Node=_scene.get_ref() if _scene!=null else null
	if scene!=null and _authority and _ready.is_valid():scene.pickups.step_physics(1.0/Engine.physics_ticks_per_second,false,_ready)
	_scene=null;_players=null;_ready=Callable();super.stop()
