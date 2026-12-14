# SPDX-License-Identifier: 0BSD
extends Node
## Per-world vehicle storage and seat authority. Actor positions come from the
## owning host; this service never reads a local player, camera or input device.
signal seat_changed(actor: int, vehicle: int, seat: int, occupied: bool, revision: int)
signal catalog_changed()
const MAX_ACTORS := 128
const MAX_SEATS := 32
var storage: RefCounted
var fleet: RefCounted
var seat_capacity: Callable
var seat_revision := 0
var _actors: Dictionary = {}
var _leases: Dictionary = {}
var _occupants: Dictionary = {}
var _announcing := false

func initialize_native() -> bool:
	if storage != null or fleet != null: return storage != null and fleet != null
	var status := GDExtensionManager.load_extension("res://addons/tf_vehicles/vehicle_runtime.gdextension")
	if status not in [GDExtensionManager.LOAD_STATUS_OK, GDExtensionManager.LOAD_STATUS_ALREADY_LOADED]: return false
	storage = ClassDB.instantiate("NativeVehicleStorage")
	fleet = ClassDB.instantiate("NativeVehicleFleet")
	return storage != null and fleet != null

func adapter(body: RigidBody3D) -> RefCounted:
	return body.get_meta("vehicle_adapter")

func sync_body(identity: int, body: RigidBody3D) -> bool:
	return fleet.set_pose(identity, body.global_transform) and fleet.set_module_state(identity, adapter(body).capture_state(body))

func capture_snapshot() -> PackedByteArray:
	if activation != null and not activation.sync_records(): return PackedByteArray([0])
	var info: Dictionary = fleet.statistics()
	if info.records == 0 and info.next_identity == 1: return PackedByteArray()
	return fleet.capture_storage_snapshot()

func restore_snapshot(data: PackedByteArray) -> bool:
	if not authority_idle() or not fleet.restore_storage_snapshot(data): return false
	clear_seats()
	if activation != null: activation.reset()
	return true

## Register authoritative position queries once, at actor/session admission.
## Transport identity binding belongs to the host's command boundary.
func register_actor(identity: int, position: Callable) -> bool:
	if not authority_idle() or identity <= 0 or not position.is_valid() or _actors.has(identity) or _actors.size() >= MAX_ACTORS: return false
	_actors[identity] = position
	return true

func has_actor(identity: int) -> bool: return _actors.has(identity)
func authority_idle() -> bool: return not _announcing

func unregister_actor(identity: int) -> bool:
	if not authority_idle() or not _actors.erase(identity): return false
	release_seat(identity)
	return true

func actor_seat(identity: int) -> Dictionary:
	return _leases[identity].duplicate() if _leases.has(identity) else {}

func occupant(vehicle: int, seat: int = 0) -> int:
	return _occupants.get(vehicle, {}).get(seat, 0)

func seat_count(kind: String) -> int:
	var provider: RefCounted = packs.preparation.get(kind)
	var count: Variant = 1
	if seat_capacity.is_valid(): count = seat_capacity.call(kind)
	elif provider != null and provider.has_method("seat_count"): count = provider.seat_count()
	return count if count is int and count >= 1 and count <= MAX_SEATS else 0

func occupied_vehicle_ids() -> PackedInt64Array:
	var result := PackedInt64Array(_occupants.keys()); result.sort()
	return result

## A host with live bodies overrides this lookup with their current pose. The
## native fleet remains the fallback for dormant vehicles and data-only hosts.
func vehicle_position(identity: int) -> Vector3:
	if activation != null and activation.residents.has(identity):
		var body: RigidBody3D = activation.residents[identity]
		if is_instance_valid(body): return body.global_position
	var record: Dictionary = fleet.get_record(identity)
	return record.pose.origin if record.get("present", false) else Vector3.INF

func claim_seat(actor: int, vehicle: int, seat: int = 0) -> Dictionary:
	if not authority_idle(): return _refused("Authority notification in progress")
	if not _actors.has(actor) or not _actors[actor].is_valid(): return _refused("Actor unavailable")
	var record: Dictionary = fleet.get_record(vehicle)
	if not record.get("present", false) or (_packs_ready and not packs.vehicles.has(record.kind)): return _refused("Vehicle unavailable")
	if seat < 0 or seat >= seat_count(record.kind): return _refused("Seat unavailable")
	if _leases.has(actor):
		var previous: Dictionary = _leases[actor]
		return {"ok": true, "changed": false, "revision": seat_revision} if previous.vehicle == vehicle and previous.seat == seat else _refused("Actor already seated")
	if occupant(vehicle, seat) != 0: return _refused("Seat occupied")
	var position: Variant = _actors[actor].call()
	var target := vehicle_position(vehicle)
	if not position is Vector3 or not position.is_finite() or not target.is_finite() or position.distance_to(target) > 3.5: return _refused("Vehicle out of reach")
	var lease := {"actor": actor, "vehicle": vehicle, "seat": seat}
	_leases[actor] = lease
	if not _occupants.has(vehicle): _occupants[vehicle] = {}
	_occupants[vehicle][seat] = actor
	seat_revision += 1
	_announce([lease], true)
	return {"ok": true, "changed": true, "revision": seat_revision}

func release_seat(actor: int) -> bool:
	if not authority_idle() or not _leases.has(actor): return false
	var lease: Dictionary = _leases[actor]; _leases.erase(actor)
	_occupants[lease.vehicle].erase(lease.seat)
	if _occupants[lease.vehicle].is_empty(): _occupants.erase(lease.vehicle)
	seat_revision += 1; _announce([lease], false)
	return true

func clear_seats() -> void:
	if not authority_idle() or _leases.is_empty(): return
	var released: Array = _leases.values()
	_leases.clear(); _occupants.clear(); seat_revision += 1
	_announce(released, false)

func forget_vehicle_seats(vehicle: int) -> void:
	if not authority_idle() or not _occupants.has(vehicle): return
	var released: Array = []
	for actor: int in _occupants[vehicle].values():
		released.append(_leases[actor]); _leases.erase(actor)
	_occupants.erase(vehicle); seat_revision += 1
	_announce(released, false)

func remove_record(vehicle: int) -> bool:
	return authority_idle() and not _occupants.has(vehicle) and fleet.remove(vehicle)

func _announce(changes: Array, occupied: bool) -> void:
	_announcing = true
	for lease: Dictionary in changes: seat_changed.emit(lease.actor, lease.vehicle, lease.seat, occupied, seat_revision)
	_announcing = false

func _refused(reason: String) -> Dictionary:
	return {"ok": false, "reason": reason, "revision": seat_revision}

func _exit_tree() -> void:
	if _package_host != null:
		_package_host.unguard_removal(_can_remove_packages)
		if _package_host.changed.is_connected(_packages_changed): _package_host.changed.disconnect(_packages_changed)
		_package_host=null
	_created_bodies.clear()
	# Every accepted resource job must be consumed, including early host exit.
	_take_requested_scene()
	packs.finish()
	_actors.clear(); _leases.clear(); _occupants.clear()
	if activation != null: activation.close()

const Packs = preload("res://addons/tf_vehicles/vehicle_catalog.gd")
var packs = Packs.new()
var _packs_ready := false
var _package_host: RefCounted
var _created_bodies: Array[WeakRef] = []
var _vehicle_scene: PackedScene
var _scene_requested:=false
var profile_install:=false
var install_timings: Dictionary={}
const WorldQueries = preload("res://addons/tf_runtime/api/world_queries.gd")
var world_queries: WorldQueries

func request_scene(kind: String = Packs.DEFAULT) -> void:
	if _package_host == null:
		if not packs.registry.guard_removal(_can_remove_packages): return
		_package_host=packs.registry; _package_host.changed.connect(_packages_changed)
	if not _packs_ready: _packs_ready = packs.prepare()
	if not _packs_ready: return
	var accepted: bool = packs.request(kind)
	if kind == Packs.DEFAULT: _scene_requested = accepted and _vehicle_scene == null
func scene_ready(kind: String = Packs.DEFAULT) -> bool:
	if not _packs_ready: return false
	if not packs.ready(kind): return false
	if kind == Packs.DEFAULT:
		_vehicle_scene = packs.take(kind); _scene_requested = false
	return true
func _take_requested_scene() -> void:
	if _scene_requested:
		_vehicle_scene = packs.take(Packs.DEFAULT); _scene_requested = false
func kind_of(body: RigidBody3D) -> String:
	return body.get_meta("vehicle_kind", Packs.DEFAULT)

## Construct one body without selecting it or allocating a persistent record.
## API-2 receives explicit services; the old scene is required only by API-1.
func create_body(parent: Node, pose: Transform3D, kind: String, state: PackedByteArray = PackedByteArray(), queries: WorldQueries = null, legacy_world: Node = null) -> RigidBody3D:
	if not is_instance_valid(parent) or not parent.is_inside_tree(): return null
	# Restore may wait for the in-flight load. Ordinary admission polls readiness.
	request_scene(kind)
	var scene: PackedScene = packs.take(kind)
	if scene == null: return null
	if kind == Packs.DEFAULT: _vehicle_scene = scene; _scene_requested = false
	var begin := Time.get_ticks_usec() if profile_install else 0
	var instance: Node = scene.instantiate()
	var driver: RefCounted = packs.adapter(kind)
	if driver == null or not driver.accepts(instance): instance.free(); return null
	var body: RigidBody3D = instance
	if "profile_setup" in body: body.profile_setup = profile_install
	var allocated := Time.get_ticks_usec() if profile_install else 0
	body.transform = pose; body.collision_layer = 4; body.collision_mask = 15
	body.set_meta("vehicle_kind", kind); body.set_meta("vehicle_adapter", driver)
	parent.add_child(body)
	var attached := Time.get_ticks_usec() if profile_install else 0
	var installed: bool
	if driver is Packs.Adapter:
		installed = queries != null and driver.install(body, queries)
	else:
		# Catalogue preparation already validated this trusted API-1 inheritance.
		installed = is_instance_valid(legacy_world) and driver.install(body, legacy_world)
	if not installed or not driver.restore_state(body, state): body.free(); return null
	driver.controls(body, false); driver.restore_parked(body, pose)
	_created_bodies = _created_bodies.filter(func(reference: WeakRef): return reference.get_ref()!=null)
	_created_bodies.append(weakref(body))
	if profile_install:
		install_timings = {"instantiate_us": allocated - begin, "attach_ready_us": attached - allocated, "bind_us": Time.get_ticks_usec() - attached, "setup": body.setup_timings if "setup_timings" in body else {}}
	return body

var activation: RefCounted
var last_spawn_identity := 0
## Shared ray-hit identity; presentation and active driving are optional owners.
func hit_identity(body:Object,shape:RID=RID())->int:
	if body==null or activation==null:return 0
	for identity:int in activation.residents:
		if activation.residents[identity]==body:return identity
	return activation.parked_identity(body,shape)
func is_service(_identity:int)->bool:return false

## The host supplies scene ownership and queries; no local player is required.
func configure_pool(parent: Node3D, queries: WorldQueries, legacy_world: Node = null) -> bool:
	if not authority_idle() or activation != null or not is_instance_valid(parent) or not parent.is_inside_tree() or queries == null or not initialize_native(): return false
	world_queries = queries
	activation = preload("res://addons/tf_vehicles/fleet_activation.gd").new(self, parent, queries, legacy_world)
	return true

## Client/service policy may add moving bodies; actual occupied seats always pin.
func pinned_vehicle_ids(_include_motion: bool = true) -> PackedInt64Array:
	return occupied_vehicle_ids()

## The normal bounded pool update/checkpoint mirrors live state first. Removal
## never guesses a new pose or writes saved data from inside a readiness probe.
func _package_bodies() -> Dictionary:
	return activation.residents.duplicate() if activation != null else {}

func _can_remove_packages(identities: Array) -> bool:
	var kinds := {}
	for kind: String in packs.vehicles:
		if packs.vehicles[kind].module in identities: kinds[kind]=true
	if kinds.is_empty(): return true
	if not authority_idle(): return false
	var world: RefCounted = _package_host._world.get_ref() if _package_host._world != null else null
	if world != null and not world.commands.authority_idle(): return false
	for id: int in pinned_vehicle_ids():
		if kinds.has(fleet.get_record(id).get("kind")): return false
	var bodies := _package_bodies()
	for id: int in bodies:
		var body: RigidBody3D = bodies[id]
		if not is_instance_valid(body) or not kinds.has(kind_of(body)): continue
		if not body.freeze and not body.sleeping: return false
		var record: Dictionary = fleet.get_record(id)
		if not record.get("present",false) or record.pose != body.global_transform or record.state != adapter(body).capture_state(body): return false
	# A caller owning a factory-created body must retire it before its provider
	# can disappear. Pooled inactive templates carry no independent saved state.
	for reference: WeakRef in _created_bodies:
		var body: RigidBody3D = reference.get_ref()
		if body == null or not kinds.has(kind_of(body)) or body in bodies.values(): continue
		if activation == null or body not in activation.bodies: return false
	return true

func _packages_changed(_revision: int) -> void:
	var present := {}
	for entry: Dictionary in packs.registry.entries("vehicle"): present[entry.id]=true
	var removed := {}
	for kind: String in packs.vehicles:
		if not present.has(kind): removed[kind]=true
	_drop_package_bodies(removed)
	_packs_ready=packs.refresh()
	if not packs.vehicles.has(Packs.DEFAULT): _vehicle_scene=null; _scene_requested=false
	_created_bodies = _created_bodies.filter(func(reference: WeakRef): return reference.get_ref()!=null)
	catalog_changed.emit()

func _drop_package_bodies(kinds: Dictionary) -> void:
	if activation != null: activation.drop_kinds(kinds)
