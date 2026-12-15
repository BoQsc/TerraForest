# SPDX-License-Identifier: 0BSD
# Single local vehicle interaction adapter. Driving physics lives in the native addon.
extends "res://addons/tf_vehicles/vehicle_world.gd"
var car: RigidBody3D
var driving:=false
var actor_id:=1
var service:Node
var passenger:Node
func is_service(id:int)->bool:return service!=null and id>0 and service.identity()==id
func hit_identity(body:Object,shape:RID=RID())->int:
	if body!=null and body==car:return car_identity
	return super.hit_identity(body,shape) if fleet_enabled else 0
func pinned_service()->int:return service.identity() if service!=null and service.active() else 0
var _obstacle_sync_time:=0.0
var _camera_local: Transform3D
var _player_layer:=0
var _player_mask:=0
## The owning host arbitrates global cadence; clients only hold a demand.
var physics_schedule: Callable
var commands: RefCounted
const Command = preload("res://addons/tf_runtime/api/command.gd")
var car_identity:=0
var fleet_enabled:=false
var _world: Node
var interaction_available: Callable
var coasting:Dictionary={}
var _coast_quiet:Dictionary={}
var _exit_contacts:Dictionary={}
const PARK_QUIET_SECONDS:=0.25
func _ready() -> void:
	# Observe this tick's suspension samples after the vehicle's physics pass.
	process_physics_priority=1
	set_physics_process(false)
func can_interact() -> bool:
	return authority_idle() and (not interaction_available.is_valid() or interaction_available.call())
func prepare(world: Node,persistence: RefCounted) -> bool:
	request_scene()
	if not _packs_ready:return false
	if not initialize_native():return false
	_world=world
	if commands != null:
		var revision := func() -> int: return seat_revision
		if not commands.register(claim_seat,revision):return false
		if not commands.register(release_seat,revision):
			commands.unregister(claim_seat.get_method());return false
		if not commands.bind_actor(self,actor_id):
			commands.unregister(claim_seat.get_method());commands.unregister(release_seat.get_method());return false
	fleet_enabled="--vehicle-fleet" in PackedStringArray(ProjectSettings.get_setting("terraforest/session_arguments",OS.get_cmdline_user_args()))
	if fleet_enabled and not configure_pool(world,world_queries,world):return false
	return persistence.register_component("vehicles",capture_snapshot,restore_snapshot,fleet,PackedByteArray(),true)
func capture_snapshot() -> PackedByteArray:
	if not fleet_enabled and is_instance_valid(car):
		if car_identity==0:car_identity=fleet.spawn_module(car.global_transform,kind_of(car))
		if car_identity==0 or not sync_body(car_identity,car):return PackedByteArray([0])
	return super.capture_snapshot()
func restore_snapshot(data: PackedByteArray) -> bool:
	if not authority_idle():return false
	var decoded: Dictionary=storage.decode_fleet(data)
	if not decoded.ok:return false
	if not fleet.restore_storage_snapshot(data):return false
	clear_seats()
	coasting.clear()
	_coast_quiet.clear();_clear_exit_contacts();set_physics_process(false)
	if driving:
		_world.player.collision_layer=_player_layer;_world.player.collision_mask=_player_mask
		_world.camera.transform=_camera_local;_release_physics()
		driving=false;release_seat(actor_id)
	passenger=null
	if fleet_enabled:
		activation.reset();car=null;car_identity=0;return true
	# Preserve every parked record while the scene still has one live slot.
	# Multiple-body activation will replace this explicit first-record policy.
	var present: bool=not decoded.records.is_empty()
	car_identity=decoded.records[0].identity if present else 0
	if present and is_instance_valid(car):
		var record: Dictionary = fleet.get_record(car_identity)
		if kind_of(car)==record.kind and adapter(car).restore_state(car,record.state):
			adapter(car).restore_parked(car,record.pose);return true
	if is_instance_valid(car):car.free()
	car=null
	if present:
		var record: Dictionary = fleet.get_record(car_identity)
		if not packs.vehicles.has(record.kind): return true
		return _install_vehicle(_world,record.pose,record.kind,record.state)
	return true
func _install_vehicle(world: Node,pose: Transform3D,kind: String = Packs.DEFAULT,state: PackedByteArray = PackedByteArray()) -> bool:
	var body := create_body(world,pose,kind,state,world_queries,world)
	if body == null: return false
	var begin := Time.get_ticks_usec() if profile_install else 0
	if car_identity == 0: car_identity = fleet.spawn_module(pose,kind,state)
	if car_identity == 0: body.free(); return false
	car = body
	if profile_install: install_timings.bind_us += Time.get_ticks_usec() - begin
	return true
func ready_bounds(world: Node,bounds: AABB) -> bool:
	if world_queries != null: return world_queries.collision_ready(bounds)
	return world.terrain.is_collision_region_ready(bounds) and world.structures.is_collision_region_ready(bounds) and (not "vegetation" in world or world.vegetation.is_collision_region_ready(bounds))
func overlaps_edit(world_bounds: AABB) -> bool:
	if fleet_enabled:return activation.overlaps_edit(world_bounds)
	if not is_instance_valid(car): return false
	# Reuse the native orientation-independent chassis/suspension envelope.
	# This includes the support immediately beneath the parked vehicle.
	var bounds: AABB=adapter(car).bounds(car)
	return not bounds.position.is_finite() or bounds.intersects(world_bounds)
func spawn_requested(world:Node,kind: String = Packs.DEFAULT,actor:CharacterBody3D=null,direction:Vector3=Vector3.ZERO)->String:
	# Explicit Developer-menu request. This is not paid item placement and must
	# not depend on aim, gameplay/development mode, focus or collision publication.
	last_spawn_identity=0
	request_scene(kind)
	if not scene_ready(kind):return "Vehicle model is loading or its pack is unavailable"
	if actor==null:actor=world.player
	var pose:Transform3D=preload("res://addons/tf_vehicles/vehicle_placement.gd").requested_pose(world,actor,direction)
	if fleet_enabled:
		var message:String=activation.place_requested(actor.global_position,world.terrain.focus,pose,kind)
		if last_spawn_identity==0:return message
	else:
		if is_instance_valid(car):
			if kind_of(car)!=kind:return "Enable the vehicle fleet to spawn a different pack"
			if not driving:coasting.erase(car_identity);adapter(car).restore_parked(car,pose);fleet.set_pose(car_identity,pose)
		elif not _install_vehicle(world,pose,kind):return "Vehicle model could not be loaded"
		last_spawn_identity=car_identity
	world.terrain.changed_since_save=true
	return "Vehicle spawned nearby · E nearby to enter · F5 saves world"
func spawn(world: Node,carried_slot:int=-1,nearby:bool=false) -> String:
	last_spawn_identity=0
	if not can_interact():return "Vehicle interaction unavailable"
	var inventory:RefCounted
	var state:Dictionary={}
	if carried_slot<0:
		if "session_menu" in world and not world.session_menu.developer:return "Equip an owned vehicle item to place it"
	else:
		inventory=world.player_hud.inventory;state=inventory.snapshot()
		if carried_slot>=32 or state.slots[carried_slot].item!=501:return "Equip an owned vehicle item to place it"
	if nearby and carried_slot>=0:return "Nearby spawning is a development action"
	var message:=_spawn(world,nearby)
	if last_spawn_identity==0:return message
	if carried_slot>=0:
		var row:Dictionary=state.slots[carried_slot]
		if not inventory.consume(carried_slot,1,state.revision).ok:
			remove_vehicle(last_spawn_identity);return "Inventory changed; vehicle placement cancelled"
		if row.wear>0:world.world_attack.durability.hit("vehicle:%d"%last_spawn_identity,300,row.wear)
	if "changed_since_save" in world.terrain:world.terrain.changed_since_save=true
	if "player_hud" in world:world.player_hud.refresh()
	return message
func _spawn(world: Node,nearby:bool=false,acting:Dictionary={}) -> String:
	if not authority_idle() or (acting.is_empty() and not can_interact()): return "Vehicle interaction unavailable"
	if not fleet_enabled and is_instance_valid(car): return "Vehicle already placed · E nearby to enter"
	request_scene()
	if not scene_ready():
		if not _scene_requested or packs.unavailable(Packs.DEFAULT):
			return "Vehicle resource could not be loaded"
		return "Vehicle model is still loading; try again shortly"
	var placement:Dictionary=preload("res://addons/tf_vehicles/vehicle_placement.gd").find(world,self,nearby,acting)
	if not placement.ok:return placement.reason
	if fleet_enabled:return activation.place(placement.pose)
	if not _install_vehicle(world,placement.pose): return "Vehicle resource could not be loaded"
	last_spawn_identity=car_identity
	return "Vehicle placed · E nearby to enter · F5 saves world"
func candidate(world:Node)->int:
	if driving or not can_interact():return 0
	var result:Dictionary=fleet.query_near(world.player.global_position,3.5,16,4096)
	if not result.ok or not result.complete or result.get("truncated",false):return 0
	for id:int in result.ids:
		if reachable(world,id):return id
	return 0
func reachable(world:Node,id:int,actor:CharacterBody3D=null)->bool:
	if actor==null:actor=world.player
	var record:Dictionary=fleet.get_record(id)
	if not record.get("present",false):return false
	var at:Vector3=record.pose.origin
	var body:RigidBody3D=activation.residents.get(id) if fleet_enabled else car
	if is_instance_valid(body):at=body.global_position
	if actor.global_position.distance_to(at)>3.5:return false
	var exclusions:Array[RID]=[actor.get_rid()]
	if is_instance_valid(body):exclusions.append(body.get_rid())
	var observation := _query_ray(world,actor.global_position+Vector3.UP,at,7,exclusions)
	if not observation.ok:return false
	var hit:Dictionary=observation.hit
	if hit.is_empty():return true
	return fleet_enabled and activation.parked_identity(hit.collider,hit.rid)==id
func remove_vehicle(id:int)->bool:
	if not authority_idle():return false
	if is_service(id):return false
	if not fleet.remove(id):return false
	forget_vehicle_seats(id)
	coasting.erase(id)
	if fleet_enabled:
		if activation.residents.has(id):activation.retire(id)
		activation.refresh_parked(_world.terrain.focus)
	elif car_identity==id:
		car.collision_layer=0;car.collision_mask=0;car.freeze=true;car.queue_free();car=null;car_identity=0
	return true
func pickup(world:Node,id:int)->String:
	if is_service(id):return service.cancel_reservation() if reachable(world,id) else "The trader's car is out of reach."
	if driving or not can_interact() or not reachable(world,id):return "Vehicle is no longer reachable"
	if fleet.get_record(id).kind != Packs.DEFAULT: return "This vehicle pack has no inventory item; it remains saved in the world"
	var body:RigidBody3D=activation.residents.get(id) if fleet_enabled else car
	if is_instance_valid(body) and body.linear_velocity.length()>.5:return "Wait for the vehicle to stop before picking it up"
	var inventory:RefCounted=world.player_hud.inventory
	var state:Dictionary=inventory.snapshot()
	var key:="vehicle:%d"%id
	var wear:int=world.world_attack.durability.damage(key,300)
	if not inventory.grant_durable(501,wear,state.revision).ok:return "Make an empty inventory slot for the vehicle"
	if not remove_vehicle(id):
		inventory.restore(state,inventory.snapshot().revision);return "Vehicle pickup cancelled"
	world.world_attack.durability.forget(key)
	world.terrain.changed_since_save=true;world.player_hud.refresh()
	return "Vehicle picked up · equip it and right mouse to place"
func enter(world: Node,expected:int=0) -> bool:
	if expected==0:expected=candidate(world)
	if is_service(expected):return service.board()
	return _enter(world,expected)
func enter_passenger(world:Node,id:int,owner_service:Node)->bool:
	if owner_service!=service or not is_service(id) or not _enter(world,id):return false
	passenger=owner_service;adapter(car).controls(car,false);return true
func _enter(world: Node,expected:int=0) -> bool:
	if not can_interact(): return false
	if expected>0 and not reachable(world,expected):return false
	if fleet_enabled and not driving:select_for_entry(world.player.global_position,expected)
	if expected>0 and car_identity!=expected:return false
	if driving or not is_instance_valid(car) or world.player.global_position.distance_to(car.position)>3.5: return false
	var observation := _query_ray(world,world.player.global_position+Vector3.UP,car.position,7,[world.player.get_rid(),car.get_rid()])
	if not observation.ok or not observation.hit.is_empty(): return false
	if not has_actor(actor_id) and not register_actor(actor_id,Callable(world.player,"get_global_position")):return false
	if not physics_schedule.is_valid() or not physics_schedule.call(self,clampi(adapter(car).physics_rate(),60,120)):return false
	if commands == null:
		_release_physics();return false
	var request := Command.new(commands.last_request(self)+1,claim_seat.get_method(),[car_identity],seat_revision)
	if not commands.execute(self,request).ok:
		_release_physics();return false
	_camera_local=world.camera.transform
	_player_layer=world.player.collision_layer;_player_mask=world.player.collision_mask
	world.player.collision_layer=0;world.player.collision_mask=0
	world.player.velocity=Vector3.ZERO
	coasting.erase(car_identity);_coast_quiet.erase(car_identity)
	if "streaming" in car and car.streaming!=null:car.streaming.owns_focus=true
	car.freeze=false;adapter(car).controls(car,true);car.set_physics_process(true)
	driving=true
	return true
func safe_exit_position(world: Node) -> Vector3:
	return safe_exit_for(world,car,world.player.get_rid())
func safe_exit_for(world:Node,body:RigidBody3D,occupant:RID)->Vector3:
	if not is_instance_valid(body): return Vector3.INF
	return safe_access(world,body.global_transform,occupant,body.get_rid())

func safe_access(world:Node,pose:Transform3D,occupant:RID,vehicle:RID=RID(),skip:PackedVector3Array=PackedVector3Array())->Vector3:
	var excluded:Array[RID]=[occupant]
	if vehicle.is_valid():excluded.append(vehicle)
	for offset:Vector3 in [Vector3(2.8,0,0),Vector3(-2.8,0,0),Vector3(0,0,-3.8),Vector3(3.8,0,0),Vector3(-3.8,0,0)]:
		var desired:Vector3=pose*offset
		var tried:=false
		for previous:Vector3 in skip:
			if Vector2(desired.x,desired.z).distance_squared_to(Vector2(previous.x,previous.z))<.25:tried=true;break
		if tried:continue
		var observation := _query_ray(world,desired+Vector3.UP*2,desired-Vector3.UP*3,3,excluded)
		if not observation.ok:continue
		var hit:Dictionary=observation.hit
		if hit.is_empty() or hit.normal.dot(Vector3.UP)<0.7: continue
		var feet: Vector3=hit.position+Vector3.UP*0.06
		if not ready_bounds(world,AABB(feet-Vector3(.4,.1,.4),Vector3(.8,2,.8))): continue
		var occupancy := _query_capsule(world,feet+Vector3.UP*.9,.34,1.8,15,[occupant])
		if not occupancy.ok or not occupancy.hits.is_empty(): continue
		return feet
	return Vector3.INF
func exit_vehicle(world: Node) -> String:
	if passenger!=null:return passenger.request_exit()
	return _exit_vehicle(world)
func exit_passenger(world:Node,owner_service:Node)->String:
	if passenger!=owner_service:return "No passenger ride is active."
	passenger=null
	var message:=_exit_vehicle(world)
	if driving:passenger=owner_service
	else:coasting.erase(car_identity);_coast_quiet.erase(car_identity)
	return message
func _exit_vehicle(world: Node) -> String:
	if not can_interact(): return "Vehicle interaction unavailable"
	if not driving: return ""
	var feet:=safe_exit_position(world)
	if not feet.is_finite(): return "No clear, loaded exit beside the vehicle"
	if commands == null: return "Vehicle interaction unavailable"
	var request := Command.new(commands.last_request(self)+1,release_seat.get_method(),[],seat_revision)
	if not commands.execute(self,request).ok: return "Vehicle interaction unavailable"
	# CharacterBody relocation is a kinematic target, consumed by the next
	# physics step. Do not let the still-seated proxy hit the chassis en route.
	_guard_exit_contact(world.player)
	adapter(car).controls(car,false);coasting[car_identity]=car;_coast_quiet[car_identity]=0.0
	set_physics_process(true)
	world.player.position=feet;world.player.velocity=car.linear_velocity
	world.player.collision_layer=_player_layer;world.player.collision_mask=_player_mask
	world.camera.transform=_camera_local
	# Vehicle forward is +Z; walking/view forward is -Z. Keep the character
	# upright and retain look pitch, while aligning both view and input heading.
	var forward:Vector3=car.global_basis.z;forward.y=0
	if forward.length_squared()<.0001:forward=car.global_basis.x.cross(Vector3.UP)
	var heading:=atan2(-forward.x,-forward.z)
	world.player.rotation=Vector3(0,heading,0)
	var look_pitch:=clampf(world.camera.rotation.x,-1.53,1.53)
	world.camera.rotation=Vector3(look_pitch,0,0)
	if "yaw" in world:world.yaw=heading
	if "pitch" in world:world.pitch=look_pitch
	driving=false
	_release_physics()
	world.terrain.focus=feet;world.terrain.travel_velocity=Vector3.ZERO
	return "On foot · E nearby to enter vehicle"
func release_for_respawn(world:Node)->void:
	if not driving:return
	var service_driven:bool=passenger!=null
	if passenger!=null:passenger.abandon_for_respawn()
	passenger=null
	if is_instance_valid(car):
		adapter(car).controls(car,false)
		if not service_driven:coasting[car_identity]=car;_coast_quiet[car_identity]=0.0;set_physics_process(true)
	world.player.collision_layer=_player_layer;world.player.collision_mask=_player_mask
	world.camera.transform=_camera_local;world.player.velocity=Vector3.ZERO
	driving=false;release_seat(actor_id);_release_physics()

func _guard_exit_contact(player:PhysicsBody3D) -> void:
	var key:=car.get_instance_id()
	# An existing host-owned exception must survive our temporary transition.
	if not _exit_contacts.has(key) and player in car.get_collision_exceptions():return
	car.add_collision_exception_with(player)
	_exit_contacts[key]={"body":car,"player":player,"release_frame":Engine.get_physics_frames()+2}
func _release_exit_contact(key:int) -> void:
	var pending:Dictionary=_exit_contacts[key]
	if is_instance_valid(pending.body) and is_instance_valid(pending.player):
		pending.body.remove_collision_exception_with(pending.player)
	_exit_contacts.erase(key)
func _clear_exit_contacts() -> void:
	for key:int in _exit_contacts.keys():_release_exit_contact(key)
func _physics_process(delta:float) -> void:
	var frame:=Engine.get_physics_frames()
	for key:int in _exit_contacts.keys():
		if frame>=_exit_contacts[key].release_frame:_release_exit_contact(key)
	for id:int in _coast_quiet.keys():
		if not coasting.has(id):_coast_quiet.erase(id)
	for id:int in coasting.keys():
		var body:RigidBody3D=coasting[id]
		if not is_instance_valid(body):coasting.erase(id);_coast_quiet.erase(id);continue
		# A readiness hold or a skipped suspension pass cannot count as resting.
		var quiet:bool=adapter(body).can_park(body,frame)
		_coast_quiet[id]=float(_coast_quiet.get(id,0.0))+delta if quiet else 0.0
		if _coast_quiet[id]>=PARK_QUIET_SECONDS:
			body.freeze=true;body.set_physics_process(false);coasting.erase(id);_coast_quiet.erase(id)
	set_physics_process(not coasting.is_empty() or not _exit_contacts.is_empty())
func _exit_tree() -> void:
	if commands != null:
		commands.unbind_actor(self)
		commands.unregister(claim_seat.get_method())
		commands.unregister(release_seat.get_method())
	super._exit_tree()
	_clear_exit_contacts()
	_release_physics()
func _release_physics() -> void:
	if physics_schedule.is_valid(): physics_schedule.call(self,0)
func update(world: Node,delta: float) -> void:
	if fleet_enabled:activation.update(world.terrain.focus,delta)
	elif is_instance_valid(car):
		_obstacle_sync_time-=delta
		if _obstacle_sync_time<=0:
			_obstacle_sync_time=0.2
			sync_body(car_identity,car)
	if not driving or not is_instance_valid(car): return
	world.player.position=car.position # Existing vegetation/building focus follows the occupant.
	world.player.velocity=Vector3.ZERO
	adapter(car).update_focus(car,world)
	adapter(car).controls(car,passenger==null and can_interact() and world.app_focused and not world.player_hud.inventory_open and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED)
	adapter(car).camera_update(car,world.camera,delta)

func vehicle_position(identity: int) -> Vector3:
	var body: RigidBody3D = activation.residents.get(identity) if fleet_enabled and activation != null else (car if car_identity == identity else null)
	return body.global_position if is_instance_valid(body) else super.vehicle_position(identity)

func configure_pool(parent: Node3D, queries: WorldQueries, legacy_world: Node = null) -> bool:
	if not super.configure_pool(parent,queries,legacy_world): return false
	activation.paused = func() -> bool: return "loading_active" in parent and (parent.loading_active or parent.shutdown_requested)
	activation.body_retired.connect(_pool_retired)
	if "terrain" in parent and parent.terrain.has_method("_record_stage"):
		activation.stage_measured.connect(Callable(parent.terrain,"_record_stage"))
	return true

func pinned_vehicle_ids(include_motion: bool = true) -> PackedInt64Array:
	var pins := PackedInt64Array(coasting.keys()) if include_motion else PackedInt64Array()
	for identity: int in super.pinned_vehicle_ids(include_motion):
		if not pins.has(identity): pins.append(identity)
	if driving: pins.append(car_identity)
	if pinned_service() > 0: pins.append(pinned_service())
	return pins

func _pool_retired(identity: int, body: RigidBody3D) -> void:
	coasting.erase(identity)
	if car == body: car = null; car_identity = 0

func select_for_entry(point: Vector3, expected: int = 0) -> void:
	var identity: int = activation.select_for_entry(point,_world.terrain.focus,expected)
	if identity < 0: return # Full pinned pool leaves the existing selection intact.
	car_identity = identity; car = activation.residents.get(identity)

func _query_ray(world: Node, from: Vector3, to: Vector3, mask: int, excluded: Array[RID]) -> Dictionary:
	if world_queries != null: return world_queries.raycast(from,to,mask,excluded)
	# Explicit legacy hosts retain their Node-based physics binding during the
	# API-1 bridge period. An injected but unavailable API-2 query fails closed.
	return {"ok":true,"hit":world.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from,to,mask,excluded))}

func _query_capsule(world: Node, center: Vector3, radius: float, height: float, mask: int, excluded: Array[RID]) -> Dictionary:
	if world_queries != null: return world_queries.capsule_overlap(center,radius,height,mask,excluded)
	# Preserve the explicit legacy host path until API-1 retirement qualifies.
	var shape := CapsuleShape3D.new(); shape.height = height; shape.radius = radius
	var query := PhysicsShapeQueryParameters3D.new(); query.shape = shape
	query.transform = Transform3D(Basis.IDENTITY,center); query.collision_mask = mask; query.exclude = excluded
	return {"ok":true,"hits":world.get_world_3d().direct_space_state.intersect_shape(query,1)}

func _package_bodies() -> Dictionary:
	var bodies := super._package_bodies()
	if not fleet_enabled and is_instance_valid(car): bodies[car_identity]=car
	return bodies

func _drop_package_bodies(kinds: Dictionary) -> void:
	super._drop_package_bodies(kinds)
	if not fleet_enabled and is_instance_valid(car) and kinds.has(kind_of(car)):
		forget_vehicle_seats(car_identity)
		coasting.erase(car_identity); _coast_quiet.erase(car_identity)
		car.free(); car=null; car_identity=0
