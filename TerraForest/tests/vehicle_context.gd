# SPDX-License-Identifier: 0BSD
extends SceneTree
const World = preload("res://addons/tf_vehicles/vehicle_world.gd")
var checks := 0
var failures := 0
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures += 1
	print("PASS " if ok else "FAIL ", message)
func _initialize() -> void: run.call_deferred()
func run() -> void:
	var first := World.new(); var second := World.new(); root.add_child(first); root.add_child(second)
	check(first.initialize_native() and second.initialize_native() and first.fleet != second.fleet, "worlds own independent native vehicle state")
	var a := Node3D.new(); var b := Node3D.new(); root.add_child(a); root.add_child(b)
	var origin := Vector3(100, 50, 100)
	a.position = origin + Vector3.RIGHT; b.position = origin - Vector3.RIGHT
	var boat: int = first.fleet.spawn_module(Transform3D(Basis.IDENTITY, origin), "test.boat.v1", PackedByteArray([9, 3]))
	var other: int = first.fleet.spawn_module(Transform3D(Basis.IDENTITY, origin + Vector3(8, 0, 0)), "test.cart.v1", PackedByteArray())
	var elsewhere: int = second.fleet.spawn_module(Transform3D(Basis.IDENTITY, origin), "test.boat.v1", PackedByteArray([5]))
	check(boat > 0 and other > 0 and elsewhere > 0, "fixture records satisfy the existing native world bounds")
	if boat == 0 or other == 0 or elsewhere == 0:
		first.free(); second.free(); a.free(); b.free(); quit(1); return
	check(boat == elsewhere and first.fleet.get_record(boat).state != second.fleet.get_record(elsewhere).state, "equal vehicle identities in different worlds do not share data")
	check(first.register_actor(11, Callable(a, "get_global_position")) and first.register_actor(22, Callable(b, "get_global_position")), "authority accepts explicit actor position queries")
	check(not first.register_actor(11, Callable(b, "get_global_position")) and not first.register_actor(0, Callable(a, "get_global_position")) and not first.register_actor(33, Callable()), "duplicate and invalid actor admissions leave bindings intact")
	check(first.claim_seat(11, boat).ok and first.occupant(boat) == 11, "first actor claims a vehicle seat")
	var revision: int = first.seat_revision
	check(not first.claim_seat(22, boat).ok and first.seat_revision == revision and first.actor_seat(22).is_empty(), "contested seat rejects atomically without changing its owner")
	check(first.claim_seat(11, boat).ok and first.seat_revision == revision, "repeated same-seat claim is idempotent")
	check(not first.claim_seat(11, other).ok and first.occupant(boat) == 11, "one actor cannot occupy two vehicles")
	check(not first.claim_seat(22, other).ok and first.seat_revision == revision, "host-supplied actor position enforces reach")
	b.position = origin + Vector3(8, 0, 0)
	check(first.claim_seat(22, other).ok and first.occupied_vehicle_ids() == PackedInt64Array([boat, other]), "two actors retain independent occupied vehicles")
	check(second.register_actor(11, Callable(a, "get_global_position")) and second.claim_seat(11, elsewhere).ok, "same actor identity in a second context remains independent")
	check(not first.remove_record(boat) and first.fleet.get_record(boat).present, "ordinary authority removal refuses an occupied vehicle")
	check(first.unregister_actor(11) and first.occupant(boat) == 0 and first.occupant(other) == 22 and second.occupant(elsewhere) == 11, "disconnect releases only that actor in that world")
	check(first.register_actor(11, Callable(a, "get_global_position")), "a new actor admission can reuse a released identity")
	check(not first.claim_seat(11, boat, 1).ok, "provider seat capacity is enforced")
	first.seat_capacity = func(kind: String) -> int: return 2 if kind == "test.boat.v1" else 1
	check(first.claim_seat(11, boat, 1).ok and first.occupant(boat, 1) == 11, "injected provider capacity supports additional seats")
	var borrowed: Dictionary = first.actor_seat(11); borrowed.vehicle = other
	check(first.actor_seat(11).vehicle == boat, "readback cannot mutate authority ownership")
	var saved: PackedByteArray = first.capture_snapshot(); revision = first.seat_revision
	check(not first.restore_snapshot(PackedByteArray([0])) and first.seat_revision == revision and first.occupant(boat, 1) == 11, "invalid restoration preserves all active leases")
	check(first.restore_snapshot(saved) and first.occupied_vehicle_ids().is_empty() and first.capture_snapshot() == saved, "restoration clears transient seats without changing persistent vehicle bytes")
	check(first.fleet.get_record(boat).kind == "test.boat.v1" and first.fleet.get_record(boat).state == PackedByteArray([9, 3]), "unknown vehicle controller data survives the authority snapshot")
	var observed: Array = []
	var callback: Callable = func(actor: int, vehicle: int, seat: int, occupied: bool, version: int) -> void:
		observed.append({"committed": first.occupant(vehicle, seat) == actor if occupied else first.occupant(vehicle, seat) == 0, "reentrant": first.release_seat(actor), "revision": version})
	first.seat_changed.connect(callback)
	check(first.claim_seat(11, boat).ok and observed.size() == 1 and observed[0].committed and not observed[0].reentrant and first.occupant(boat) == 11, "events observe committed ownership and reject reentrant mutation")
	first.seat_changed.disconnect(callback); callback = Callable()
	check(first.release_seat(11) and not first.release_seat(11), "seat release is bounded and cannot release another actor")
	b.free()
	check(not first.claim_seat(22, other).ok and first.unregister_actor(22), "expired actor queries cannot authorize a new claim")
	for identity: int in range(1000, 1000 + World.MAX_ACTORS - 1):
		if not first.register_actor(identity, Callable(a, "get_global_position")): check(false, "bounded actor fixture admission"); break
	check(not first.register_actor(9999, Callable(a, "get_global_position")), "actor admission has an explicit capacity bound")
	check(not ResourceLoader.has_cached("res://addons/tf_ranger/car.tscn") and not ResourceLoader.has_cached("res://addons/vehicle_runtime/vehicle_adapter.gd"), "authority needs no Ranger scene or API-1 adapter")
	await catalogue_checks()
	await pool_checks()
	await native_query_checks()
	ranger_query_checks()
	ranger_package_checks()
	host_schedule_checks()
	command_boundary_checks()
	command_lifecycle_checks()
	await physics_query_checks()
	await capsule_query_checks()
	await water_revision_checks()
	water_query_checks()
	dedicated_water_checks()
	boolean_command_checks()
	await client_release_checks()
	water_owner_checks()
	first.free(); second.free(); a.free()
	print("VEHICLE_CONTEXT checks=", checks, " failures=", failures)
	quit(int(failures > 0))

func catalogue_checks() -> void:
	var host := preload("res://addons/tf_runtime/engine/package_host.gd").new()
	var catalog := preload("res://addons/tf_vehicles/vehicle_catalog.gd").new(host)
	check(catalog.prepare() and catalog.vehicles.is_empty(), "empty injected host is usable without installing Ranger")
	var directory := "user://vehicle_catalogue_%d" % OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(directory)
	var script_path := directory.path_join("adapter.gd")
	var scene_path := directory.path_join("boat.tscn")
	var file := FileAccess.open(script_path, FileAccess.WRITE)
	file.store_string("extends \"res://addons/tf_vehicles/vehicle_adapter.gd\"\nfunc _init() -> void: Engine.set_meta(\"vehicle_catalogue_constructed\", true)\nfunc install(body: RigidBody3D, queries: RefCounted) -> bool:\n body.set_meta(\"installed_queries\", queries); return true\n")
	file.close()
	var body := RigidBody3D.new(); var scene := PackedScene.new()
	var mesh := MeshInstance3D.new(); mesh.mesh = BoxMesh.new(); mesh.mesh.size = Vector3(2, 1, 4)
	body.add_child(mesh); mesh.owner = body
	var chassis := CollisionShape3D.new(); chassis.name = "ChassisCollision"; chassis.shape = BoxShape3D.new(); chassis.shape.size = Vector3(2, 1, 4)
	body.add_child(chassis); chassis.owner = body
	var saved: bool = scene.pack(body) == OK and ResourceSaver.save(scene, scene_path) == OK
	body.free()
	check(saved, "API-2 fixture supplies an actual scene and adapter")
	var manifest := {"schema": 2, "api": 2, "id": "test.boats", "version": "1.0.0", "role": "shared", "activation": "live", "providers": [{"capability": "vehicle", "id": "test.boat.v2", "name": "Test boat", "scene": scene_path, "adapter": script_path}]}
	var normalized: Dictionary = preload("res://addons/tf_runtime/engine/package_manifest.gd").normalize(manifest)
	check(host.stage_manifest(normalized).ok and host.activate("test.boats").ok and catalog.prepare() and catalog.vehicles.is_empty() and not Engine.has_meta("vehicle_catalogue_constructed"), "untrusted data descriptors cannot cause script construction")
	host.disable("test.boats"); host.forget("test.boats")
	check(host.stage_manifest(normalized, true).ok and host.activate("test.boats").ok and catalog.prepare() and catalog.vehicles.has("test.boat.v2") and Engine.has_meta("vehicle_catalogue_constructed"), "trusted API-2 vehicle is discovered from its actual active provider")
	check(catalog.request("test.boat.v2") and catalog.take("test.boat.v2") != null and catalog.requested.is_empty(), "API-2 provider uses the existing deduplicated scene loader")
	var driver: RefCounted = catalog.adapter("test.boat.v2")
	var loaded: PackedScene = catalog.take("test.boat.v2")
	body = loaded.instantiate() if loaded != null else null
	check(driver != null and body != null and driver.accepts(body), "API-2 body receives its actual domain adapter")
	if body != null: body.free()
	driver = null
	await factory_checks(catalog)
	check(not ResourceLoader.has_cached("res://addons/tf_ranger/ranger_adapter.gd") and not ResourceLoader.has_cached("res://addons/vehicle_runtime/vehicle_adapter.gd") and not ResourceLoader.has_cached("res://addons/tf_vehicles/legacy_vehicle_adapter.gd"), "API-2-only catalogue loads neither Ranger nor the legacy bridge")
	check(host.disable("test.boats").ok and catalog.prepare() and catalog.vehicles.is_empty() and catalog.unavailable("test.boat.v2"), "explicit catalogue refresh removes disabled provider availability")
	catalog.finish(); host.close(); Engine.remove_meta("vehicle_catalogue_constructed")
	DirAccess.remove_absolute(script_path); DirAccess.remove_absolute(scene_path); DirAccess.remove_absolute(directory)

class ReadyPoolProvider extends Node:
	var focus := Vector3(400, 60, 400)
	var travel_velocity := Vector3.ZERO
	func is_collision_region_ready(_bounds: AABB) -> bool: return true

class PoolFixture extends Node3D:
	var terrain := ReadyPoolProvider.new()
	var structures := ReadyPoolProvider.new()
	var player := CharacterBody3D.new()
	var camera := Camera3D.new()

func pool_checks() -> void:
	var world := PoolFixture.new(); root.add_child(world)
	world.add_child(world.terrain); world.add_child(world.structures); world.add_child(world.player); world.player.add_child(world.camera)
	var packages = load("res://addons/world_runtime/runtime_modules.gd").new()
	var staged: Dictionary = packages.register_manifest("res://tests/fixtures/vehicles.module.json", true)
	var session = load("res://addons/tf_vehicles/vehicle_client.gd").new(); world.add_child(session)
	var physics_host = load("res://addons/tf_runtime/engine/world_context.gd").new()
	physics_host.start_simulation(Engine.physics_ticks_per_second,30)
	world.tree_exiting.connect(physics_host.close)
	session.commands = physics_host.commands
	session.physics_schedule = physics_host.schedule_physics
	session.packs.registry = packages.host
	session.world_queries = load("res://addons/world_runtime/vehicle_world_queries.gd").new(world.terrain,world.structures)
	session.world_queries.bind_physics(world.get_world_3d())
	var persistence = load("res://addons/world_runtime/world_persistence.gd").new()
	check(staged.ok and session.prepare(world, persistence), "independent pooled fixture composes explicit providers without Ranger")
	session.fleet_enabled = true
	session.configure_pool(world,session.world_queries,world)
	var origin := Vector3(400, 60, 400); var ids := PackedInt64Array()
	for index in 5: ids.append(session.fleet.spawn_module(Transform3D(Basis.IDENTITY, origin + Vector3(index * 8, 0, 0)), "test.cart.v1"))
	session.request_scene("test.cart.v1")
	var deadline := Time.get_ticks_msec() + 10000
	while not session.scene_ready("test.cart.v1") and Time.get_ticks_msec() < deadline: await process_frame
	var ready: bool = session.scene_ready("test.cart.v1") and ids[0] > 0
	check(ready, "pooled fixture loads the existing independent vehicle scene")
	if not ready: world.free(); return
	for tick in 6:
		session.activation.timer = 0; session.activation.update(world.terrain.focus, 0.2); await process_frame
	check(session.activation.bodies.size() == 4 and session.activation.residents.size() == 4, "legacy pool keeps four live bodies for five nearby records")
	check(session.fleet.get_record(ids[4]).present and not session.activation.residents.has(ids[4]) and session.activation.parked_status.rendered == 1, "unadmitted fifth record retains parked representation and identity")
	if not session.activation.residents.has(ids[0]) or not session.activation.residents.has(ids[1]): world.free(); return
	var saved: PackedByteArray = session.capture_snapshot()
	var first: RigidBody3D = session.activation.residents[ids[0]]
	world.player.position = first.position + Vector3.RIGHT * 2.8
	await physics_frame; await physics_frame
	exit_occupancy_checks(session,world,first)
	client_ray_checks(session,world,ids[0])
	command_client_checks(session,world,ids[0],physics_host)
	var scheduler: Callable = session.physics_schedule
	var notifications: Array[bool] = []
	var observe_seat := func(_actor: int, _vehicle: int, _seat: int, occupied: bool, _revision: int) -> void: notifications.append(occupied)
	session.seat_changed.connect(observe_seat)
	var cadence := Engine.physics_ticks_per_second
	session.physics_schedule = Callable()
	check(not session.enter(world, ids[0]) and notifications.is_empty() and session.occupied_vehicle_ids().is_empty() and not session.driving and Engine.physics_ticks_per_second == cadence, "missing host scheduling cannot publish a temporary seat claim")
	session.physics_schedule = func(_owner: Object, _hz: int) -> bool: return false
	check(not session.enter(world, ids[0]) and notifications.is_empty() and session.occupied_vehicle_ids().is_empty() and not session.driving and Engine.physics_ticks_per_second == cadence, "rejected host scheduling leaves seat ownership and physics unchanged")
	session.seat_changed.disconnect(observe_seat); observe_seat = Callable()
	session.physics_schedule = scheduler
	check(session.enter(world, ids[0]), "local client acquires the first pooled vehicle through shared seat authority")
	first.freeze = true; first.set_physics_process(false)
	var actor := Node3D.new(); world.add_child(actor)
	actor.position = session.activation.residents[ids[1]].position + Vector3.RIGHT * 2.8
	check(session.register_actor(22, Callable(actor, "get_global_position")) and session.claim_seat(22, ids[1]).ok, "second explicit actor owns a different live pooled vehicle")
	world.terrain.focus = origin + Vector3(800, 0, 0)
	session.activation.timer = 0; session.activation.update(world.terrain.focus, 0.2)
	check(session.activation.residents.has(ids[0]) and session.activation.residents.has(ids[1]), "all occupied actor vehicles remain resident outside local selection radius")
	session.release_seat(22); session.activation.timer = 0; session.activation.update(world.terrain.focus, 0.2)
	check(session.activation.residents.has(ids[0]) and not session.activation.residents.has(ids[1]), "releasing one actor unpins only that actor's pooled body")
	check(session.restore_snapshot(saved) and not session.driving and session.activation.residents.is_empty() and session.occupied_vehicle_ids().is_empty() and session.fleet.statistics().records == 5, "snapshot restoration releases pool leases while retaining all five records")
	world.free(); packages.host.close()

func factory_checks(catalog: RefCounted) -> void:
	var core := World.new(); root.add_child(core)
	var available := core.has_method("create_body")
	check(available, "shared vehicle authority creates bodies without a local controller")
	var query_path := "res://addons/tf_runtime/api/world_queries.gd"
	var queries_available := ResourceLoader.exists(query_path, "Script")
	check(queries_available, "world query contract is available to API-2 vehicle providers")
	if not available or not queries_available: core.free(); return
	var query_script: Script = load(query_path)
	var fixture := GDScript.new()
	fixture.source_code = "extends \"res://addons/tf_runtime/api/world_queries.gd\"\nvar ready := true\nfunc collision_ready(_bounds: AABB) -> bool: return ready\nfunc _collision(bounds: Array[AABB]) -> PackedByteArray:\n var flags := PackedByteArray(); flags.resize(bounds.size()); flags.fill(int(ready)); return flags\n"
	check(fixture.reload() == OK, "host implements the actual query contract without a scene dependency")
	var queries: RefCounted = fixture.new()
	var box := AABB(Vector3(100, 50, 100), Vector3.ONE)
	var bounds: Array[AABB] = [box]
	var result: Dictionary = queries.collision(bounds)
	check(result.ok and result.ready == PackedByteArray([1]) and result.revision == queries.revision, "bounded collision batch exposes the injected host revision and readiness")
	queries.ready = false
	check(queries.collision(bounds).ok and queries.collision(bounds).ready == PackedByteArray([0]), "available but blocked collision remains distinct from an unavailable provider")
	queries.revision += 1
	check(not queries.collision(bounds, result.revision).ok, "query rejects a stale explicitly requested host revision")
	var excessive: Array[AABB] = []; excessive.resize(query_script.MAX_BATCH + 1); excessive.fill(box)
	var infinite: Array[AABB] = [AABB(Vector3.INF, Vector3.ONE)]
	var negative: Array[AABB] = [AABB(Vector3.ZERO, Vector3(-1, 1, 1))]
	check(not queries.collision(excessive).ok and not queries.collision(infinite).ok and not queries.collision(negative).ok, "query rejects oversized batches and invalid bounds before provider calls")
	var absent: RefCounted = query_script.new()
	check(not absent.collision(bounds).ok, "unbound query service fails closed")
	queries.ready = true
	core.set("packs", catalog)
	check(core.initialize_native(), "body factory uses the authority's independent native storage")
	var before: PackedByteArray = core.capture_snapshot()
	var parent := Node3D.new(); root.add_child(parent)
	var pose := Transform3D(Basis.IDENTITY, Vector3(100, 50, 100))
	var body: RigidBody3D = core.call("create_body", parent, pose, "test.boat.v2", PackedByteArray(), queries)
	check(body != null and body.get_parent() == parent and body.get_meta("installed_queries", null) == queries and body.global_transform == pose and body.freeze, "API-2 body receives explicit queries and parent, then restores its parked pose")
	check(core.capture_snapshot() == before, "body construction does not allocate or change persistent vehicle identities")
	var count := parent.get_child_count()
	var rejected: Variant = core.call("create_body", parent, pose, "test.boat.v2", PackedByteArray([255]), queries)
	check(rejected == null and parent.get_child_count() == count and core.capture_snapshot() == before, "rejected provider state releases its body without changing the scene or native snapshot")
	rejected = core.call("create_body", parent, pose, "test.boat.v2")
	check(rejected == null and parent.get_child_count() == count, "API-2 installation cannot fall back to an implicit world scene")
	var second: RigidBody3D = core.call("create_body", parent, pose.translated(Vector3(8, 0, 0)), "test.boat.v2", PackedByteArray(), queries)
	check(second != null and second != body and core.capture_snapshot() == before and parent.get_child_count() == count + 1, "two independent API-2 bodies share a host service without selected-car state")
	check(not ResourceLoader.has_cached("res://addons/tf_ranger/ranger_adapter.gd") and not ResourceLoader.has_cached("res://addons/vehicle_runtime/vehicle_adapter.gd"), "standalone API-2 body construction needs no Ranger or API-1 adapter")
	parent.free()
	catalog.prepare(); core.request_scene("test.boat.v2")
	check(not catalog.requested.is_empty(), "standalone factory owns a newly accepted pending scene request")
	core.free()
	check(catalog.requested.is_empty(), "shared authority teardown drains accepted scene requests")
	await shared_pool_checks(catalog, queries)

func native_query_checks() -> void:
	var path := "res://addons/world_runtime/vehicle_world_queries.gd"
	var exists := ResourceLoader.exists(path, "Script")
	check(exists, "world composition supplies concrete vehicle collision queries")
	var contract: RefCounted = load("res://addons/tf_runtime/api/world_queries.gd").new()
	check(contract.has_method("collision_ready"), "vehicle physics has a scalar readiness query without a batch allocation")
	if not exists or not contract.has_method("collision_ready"): return
	check(not contract.call("collision_ready", AABB(Vector3.ZERO, Vector3.ONE)), "unbound scalar collision query fails closed")
	GDExtensionManager.load_extension("res://addons/volumetric_terrain/terrain_core.gdextension")
	var terrain = load("res://addons/volumetric_terrain/terrain_stream.gd").new()
	terrain.planner = ClassDB.instantiate("NativeTerrainPlanner"); terrain.world_ready = true
	var structures := QueryGate.new(); var vegetation := QueryGate.new()
	var queries: RefCounted = load(path).new(terrain, structures, vegetation)
	var bounds: Array[AABB] = [AABB(Vector3(2, 49, 2), Vector3(4, 3, 4)), AABB(Vector3(14, 49, 14), Vector3(4, 3, 4))]
	terrain.active_leaves[Vector2i(0, 0)] = true
	var result: Dictionary = queries.collision(bounds)
	var scalar: bool = queries.call("collision_ready", bounds[0])
	check(result.ok and result.ready == PackedByteArray([1, 0]) and scalar and not queries.call("collision_ready", bounds[1]), "scalar and batched queries preserve actual native terrain neighbor readiness")
	for z in 2:
		for x in 2: terrain.active_leaves[Vector2i(x, z)] = true
	check(queries.collision(bounds).ready == PackedByteArray([1, 1]), "published native terrain neighbors release the same query bounds")
	structures.available = false
	check(not queries.call("collision_ready", bounds[0]) and queries.collision(bounds).ready == PackedByteArray([0, 0]), "required structure provider blocks both scalar and batch readiness")
	structures.available = true; vegetation.available = false
	check(not queries.call("collision_ready", bounds[0]), "required vegetation provider participates in scalar readiness")
	vegetation.available = true
	var previous: Dictionary = queries.collision(bounds)
	await physics_frame
	check(not queries.collision(bounds, previous.revision).ok and queries.collision(bounds).ok, "readiness observation revision rejects a previous host frame")
	vegetation.free()
	check(not queries.call("collision_ready", bounds[0]) and not queries.collision(bounds).ok, "lost required vegetation provider is unavailable rather than empty collision")
	var terrain_only: RefCounted = load(path).new(terrain)
	check(terrain_only.call("collision_ready", bounds[0]), "explicit terrain-only composition needs no structures or vegetation addon")
	terrain.free()
	check(not terrain_only.call("collision_ready", bounds[0]) and not terrain_only.collision(bounds).ok, "expired terrain provider fails closed in both query forms")
	structures.free()

class QueryGate extends Node:
	var available := true
	func is_collision_region_ready(_bounds: AABB) -> bool: return available

func shared_pool_checks(catalog: RefCounted, queries: RefCounted) -> void:
	var service := World.new(); root.add_child(service)
	var supported := service.has_method("configure_pool")
	check(supported, "shared vehicle authority owns a pool without local player or camera state")
	if not supported: service.free(); return
	var parent := Node3D.new(); root.add_child(parent)
	service.set("packs", catalog)
	check(service.initialize_native() and service.call("configure_pool", parent, queries), "headless pool receives only its parent, queries and active provider catalogue")
	var pool: RefCounted = service.get("activation")
	if pool == null: service.free(); parent.free(); return
	var point := Vector3(400, 60, 400)
	var ids := PackedInt64Array()
	for index in 5: ids.append(service.fleet.spawn_module(Transform3D(Basis.IDENTITY, point + Vector3(index * 8, 0, 0)), "test.boat.v2"))
	service.request_scene("test.boat.v2"); catalog.take("test.boat.v2")
	for tick in 6:
		pool.timer = 0; pool.update(point, 0.2)
	check(pool.residents.size() == 4 and pool.bodies.size() == 4 and pool.parked_views.has("test.boat.v2"), "standalone API-2 pool retains the four-body policy and an independent parked prototype")
	if not pool.residents.has(ids[0]) or not pool.residents.has(ids[1]): service.free(); parent.free(); return
	var distant_focus := point + Vector3(800, 0, 0)
	pool.refresh_parked(distant_focus)
	var selected: int = pool.select_for_entry(point + Vector3(33, 0, 0), distant_focus, ids[4])
	check(selected == ids[4] and pool.parked_status.rendered == 0, "entry admission preserves parked rendering at the independent host focus")
	pool.timer = 0; pool.update(point, 0.2)
	pool.refresh_parked(distant_focus)
	var placed: String = pool.place_requested(point, distant_focus, Transform3D(Basis.IDENTITY, point + Vector3(0, 0, 40)), "test.boat.v2")
	check(placed == "Vehicle spawned nearby" and service.get("last_spawn_identity") > 0 and pool.parked_status.rendered == 0, "requested placement preserves parked rendering at the independent host focus")
	var a := Node3D.new(); var b := Node3D.new(); root.add_child(a); root.add_child(b)
	a.position = pool.residents[ids[0]].position + Vector3.RIGHT
	b.position = pool.residents[ids[1]].position + Vector3.RIGHT
	check(service.register_actor(101, Callable(a, "get_global_position")) and service.register_actor(202, Callable(b, "get_global_position")) and service.claim_seat(101, ids[0]).ok and service.claim_seat(202, ids[1]).ok, "standalone pool admits two independent actor seat leases")
	pool.timer = 0; pool.update(point + Vector3(800, 0, 0), 0.2)
	check(pool.residents.has(ids[0]) and pool.residents.has(ids[1]), "standalone authority retains both occupied bodies outside selection focus")
	var snapshot: PackedByteArray = service.capture_snapshot()
	check(service.restore_snapshot(snapshot) and pool.residents.is_empty() and service.occupied_vehicle_ids().is_empty() and service.capture_snapshot() == snapshot, "standalone restore clears transient pool ownership without losing persistent records")
	service.free()
	await process_frame
	check(parent.get_child_count() == 0, "shared pool teardown releases its bodies and renderers while the supplied parent survives")
	a.free(); b.free(); parent.free()

func ranger_query_checks() -> void:
	var car = load("res://addons/tf_ranger/car.tscn").instantiate()
	root.add_child(car); car.set_physics_process(false)
	var contract: RefCounted = load("res://addons/tf_runtime/api/world_queries.gd").new()
	var binding: bool = car.has_method("bind_world_queries")
	var residency: bool = contract.has_method("request_collision") and contract.has_signal("collision_reset")
	check(binding, "Ranger accepts explicit query services without a concrete game world")
	check(residency, "host collision services expose residency requests and reset notifications")
	if not binding or not residency: car.free(); return
	check(not contract.call("request_collision", Vector3.ZERO, Vector3.ZERO), "unbound collision residency requests fail closed")
	GDExtensionManager.load_extension("res://addons/volumetric_terrain/terrain_core.gdextension")
	var terrain = load("res://addons/volumetric_terrain/terrain_stream.gd").new()
	terrain.planner = ClassDB.instantiate("NativeTerrainPlanner"); terrain.world_ready = true
	var structures := QueryGate.new(); var vegetation := QueryGate.new()
	var queries: RefCounted = load("res://addons/world_runtime/vehicle_world_queries.gd").new(terrain, structures, vegetation)
	var rate := Engine.physics_ticks_per_second
	check(not car.call("bind_world_queries", null) and car.call("bind_world_queries", queries) and car.streaming.queries == queries and Engine.physics_ticks_per_second == rate, "query binding is explicit and leaves host physics cadence unchanged")
	car.position = Vector3(14, 50, 14); car.linear_velocity = Vector3(60, 0, 0)
	terrain.active_leaves[Vector2i(0, 0)] = true
	check(not car.streaming.update(car, car.driving_policy, 1.0 / 120) and car.freeze and car.streaming.waiting, "query-bound Ranger holds before missing native terrain neighbors")
	check(terrain.focus == car.position and terrain.require_collision and terrain.travel_velocity == Vector3(60, 0, 0), "host residency requests retain Ranger position and held travel velocity")
	check(not car.call("bind_world_queries", queries) and not car.bind_streamed_world(terrain), "both query and legacy rebinding preserve held momentum")
	for z in 2:
		for x in 2: terrain.active_leaves[Vector2i(x, z)] = true
	check(car.streaming.update(car, car.driving_policy, 1.0 / 120) and not car.freeze and car.linear_velocity == Vector3(60, 0, 0), "query-bound native publication restores the held velocity")
	car._drive_speed = 60
	terrain.reload_started.emit(); terrain.world_ready = false
	check(car.freeze and car._drive_speed == 0 and car.linear_velocity == Vector3.ZERO, "host reset notification clears query-bound driving momentum")
	terrain.world_ready = true
	check(car.streaming.update(car, car.driving_policy, 1.0 / 120) and not car.freeze and car.linear_velocity == Vector3.ZERO, "query-bound reload resumes at rest")
	var focus: Vector3 = terrain.focus; var velocity: Vector3 = terrain.travel_velocity
	check(not queries.call("request_collision", Vector3.INF, Vector3.ZERO) and not queries.call("request_collision", focus, Vector3(NAN, 0, 0)) and terrain.focus == focus and terrain.travel_velocity == velocity, "invalid residency coordinates never reach the native host")
	car.streaming.owns_focus = false; car.position += Vector3.ONE
	check(car.streaming.update(car, car.driving_policy, 1.0 / 120) and terrain.focus == focus and terrain.travel_velocity == velocity, "secondary vehicle residency does not overwrite the host's primary focus")
	car.freeze = true; structures.available = false
	car.streaming.update(car, car.driving_policy, 1.0 / 120); structures.available = true
	check(car.streaming.update(car, car.driving_policy, 1.0 / 120) and car.freeze, "query readiness preserves an externally owned body freeze")
	car.freeze = false
	var replacement: RefCounted = load("res://addons/world_runtime/vehicle_world_queries.gd").new(terrain)
	check(car.call("bind_world_queries", replacement), "idle query service can be replaced explicitly")
	car._drive_speed = 12; queries.emit_signal("collision_reset")
	check(not car.freeze and car._drive_speed == 12, "replaced query service cannot reset the vehicle")
	check(car.call("bind_world_queries", queries), "complete native query composition can be restored")
	vegetation.free()
	check(not car.streaming.update(car, car.driving_policy, 1.0 / 120) and car.freeze, "query-bound Ranger fails closed after required provider loss")
	car.free(); terrain.free(); structures.free()

func ranger_package_checks() -> void:
	const Adapter = preload("res://addons/tf_vehicles/vehicle_adapter.gd")
	var path := "res://addons/tf_ranger/module.json"
	var parsed: Dictionary = load("res://addons/tf_runtime/engine/package_manifest.gd").read_manifest(path)
	var modern: bool = parsed.get("ok", false) and parsed.manifest.source_api == 2
	var driver: RefCounted = load("res://addons/tf_ranger/ranger_adapter.gd").new()
	var actual_api: bool = driver is Adapter
	check(modern, "Ranger declares its API-2 dependency closure in the package manifest")
	check(actual_api, "Ranger implements the actual shared vehicle adapter contract")
	if not modern or not actual_api: return
	var host: RefCounted = load("res://addons/tf_runtime/engine/package_host.gd").new()
	host.role = "server"
	check(host.stage(path, true).ok and not host.activate("terraforest.vehicles").ok and host.entries("vehicle").is_empty(), "Ranger cannot partially publish without its generic runtime dependency")
	check(host.stage("res://addons/tf_runtime/module.json", true).ok and host.stage("res://addons/tf_vehicles/module.json", true).ok and host.activate("terraforest.vehicles").ok, "explicit runtime closure activates Ranger for a headless authority host")
	var providers: Array = host.entries("vehicle")
	check(providers.size() == 1 and providers[0].id == "terraforest.ranger.v1", "API-2 conversion preserves the existing Ranger saved type identity")
	var catalog: RefCounted = load("res://addons/tf_vehicles/vehicle_catalog.gd").new(host)
	check(catalog.prepare() and catalog.errors.is_empty() and catalog.vehicles.size() == 1, "shared catalogue discovers the actual Ranger provider without a legacy adapter bridge")
	GDExtensionManager.load_extension("res://addons/volumetric_terrain/terrain_core.gdextension")
	var terrain = load("res://addons/volumetric_terrain/terrain_stream.gd").new()
	terrain.planner = ClassDB.instantiate("NativeTerrainPlanner"); terrain.world_ready = true
	var queries: RefCounted = load("res://addons/world_runtime/vehicle_world_queries.gd").new(terrain)
	var authority := World.new(); root.add_child(authority); authority.packs = catalog
	var parent := Node3D.new(); root.add_child(parent)
	check(authority.initialize_native(), "Ranger can use native vehicle authority without a local client")
	var saved: PackedByteArray = authority.capture_snapshot()
	var cadence := Engine.physics_ticks_per_second
	var pose := Transform3D(Basis.IDENTITY, Vector3(400, 60, 400))
	var body: RigidBody3D = authority.create_body(parent, pose, "terraforest.ranger.v1", PackedByteArray(), queries)
	check(body != null and body.streaming.queries == queries and body.streaming.terrain == null and body.freeze, "actual Ranger body installs with only a parent and explicit query services")
	check(Engine.physics_ticks_per_second == cadence and authority.capture_snapshot() == saved, "Ranger installation changes neither host cadence nor persistent identities")
	if body != null:
		var adapter: RefCounted = authority.adapter(body)
		check(adapter.physics_rate() == 120 and adapter.capture_state(body).is_empty(), "Ranger retains its physics policy and existing empty opaque state format")
		check(not adapter.install(body, null), "Ranger API-2 install rejects missing services without a scene fallback")
	authority.free(); parent.free(); terrain.free(); host.close()

func host_schedule_checks() -> void:
	var host = load("res://addons/tf_runtime/engine/world_context.gd").new()
	var other = load("res://addons/tf_runtime/engine/world_context.gd").new("server")
	var supported: bool = host.has_method("start_simulation") and host.has_method("schedule_physics") and host.has_method("advance_simulation")
	check(supported, "world host owns physics scheduling independently of command cadence")
	if not supported: host.close(); other.close(); return
	var previous := Engine.physics_ticks_per_second
	var first := Node.new(); var second := Node.new()
	check(not host.schedule_physics(first,120) and Engine.physics_ticks_per_second == previous, "inactive context cannot change global cadence")
	check(host.start_simulation(60,30) and Engine.physics_ticks_per_second == 60, "explicit host starts the normal physics cadence")
	check(not other.start_simulation(30,30) and Engine.physics_ticks_per_second == 60, "second world cannot steal the process physics clock")
	check(not host.start_simulation(120,30) and Engine.physics_ticks_per_second == 60, "active host configuration cannot silently change")
	check(not host.schedule_physics(first,121) and not host.schedule_physics(first,29) and Engine.physics_ticks_per_second == 60, "unsupported cadence requests are rejected without changing the clock")
	check(host.schedule_physics(first,120) and host.schedule_physics(second,90) and Engine.physics_ticks_per_second == 120, "host combines independent simulation demands without lowering a live vehicle rate")
	check(host.schedule_physics(first,0) and Engine.physics_ticks_per_second == 90, "releasing one simulation demand preserves the other")
	check(host.schedule_physics(second,0) and Engine.physics_ticks_per_second == 60, "last release restores the host baseline")
	var ticks: Array[int] = []
	var callback := func(tick: int, step: float) -> void:
		ticks.append(tick)
		if not is_equal_approx(step,1.0/30.0): failures += 1
	host.authority_tick.connect(callback)
	for frame in 60: host.advance_simulation(1.0/60.0)
	check(ticks.size() == 30 and ticks[0] == 1 and ticks[-1] == 30, "sixty physics steps produce thirty ordered authority ticks")
	host.schedule_physics(first,120)
	for frame in 120: host.advance_simulation(1.0/120.0)
	check(ticks.size() == 60 and ticks[-1] == 60, "Ranger physics cadence preserves thirty authority ticks per second")
	check(host.advance_simulation(NAN) == 0 and host.advance_simulation(-1) == 0 and ticks.size() == 60, "invalid elapsed time cannot execute authority work")
	check(host.advance_simulation(1.0) == 4 and ticks.size() == 64 and host.dropped_authority_ticks == 26, "long stalls have bounded catch-up and explicit dropped-work accounting")
	check(host.advance_simulation(0.0) == 0 and ticks.size() == 64, "a stall does not leave unbounded catch-up work queued")
	host.schedule_physics(second,90); first.free()
	host.advance_simulation(1.0/120.0)
	check(Engine.physics_ticks_per_second == 90, "expired simulation owners release their rate demand")
	other.close()
	check(Engine.physics_ticks_per_second == 90, "closing an inactive context leaves the active host clock alone")
	host.authority_tick.disconnect(callback); callback = Callable()
	var reentry: Array[int] = []
	var stop_callback := func(_tick: int, _step: float) -> void:
		reentry.append(host.advance_simulation(1.0))
		host.stop_simulation()
	host.authority_tick.connect(stop_callback)
	check(host.advance_simulation(0.2) == 1 and reentry == [0] and Engine.physics_ticks_per_second == previous, "authority notification cannot recurse and host shutdown stops the current catch-up batch")
	host.authority_tick.disconnect(stop_callback); stop_callback = Callable()
	check(not other.start_simulation(30,30) and Engine.physics_ticks_per_second == previous, "a closed host cannot reacquire the released clock")
	var dedicated = load("res://addons/tf_runtime/engine/world_context.gd").new("server")
	check(dedicated.start_simulation(30,30) and Engine.physics_ticks_per_second == 30, "dedicated host can acquire a released clock at its own baseline")
	dedicated.close(); host.close(); second.free()
	check(Engine.physics_ticks_per_second == previous, "host teardown restores the exact prior process rate")
	var transient = load("res://addons/tf_runtime/engine/world_context.gd").new()
	transient.start_simulation(120,30)
	transient = null
	check(Engine.physics_ticks_per_second == previous, "destroying an unclosed host restores the clock without calling a dying instance")

func command_boundary_checks() -> void:
	var available := ResourceLoader.exists("res://addons/tf_runtime/api/command.gd", "Script") and ResourceLoader.exists("res://addons/tf_runtime/engine/command_dispatch.gd", "Script")
	check(available, "shared command envelope and actor-bound dispatcher are available")
	if not available: return
	var Request: Script = load("res://addons/tf_runtime/api/command.gd")
	var Dispatch: Script = load("res://addons/tf_runtime/engine/command_dispatch.gd")
	var service := World.new(); root.add_child(service); service.initialize_native()
	var actor := Node3D.new(); var second_actor := Node3D.new(); root.add_child(actor); root.add_child(second_actor)
	actor.position = Vector3(100,50,100); second_actor.position = actor.position
	service.register_actor(11,Callable(actor,"get_global_position")); service.register_actor(22,Callable(second_actor,"get_global_position"))
	var vehicle: int = service.fleet.spawn_module(Transform3D(Basis.IDENTITY,actor.position),"test.cart.v1")
	var dispatch = Dispatch.new(); var session := Node.new(); var second_session := Node.new(); var stranger := Node.new()
	var revision := func() -> int: return service.seat_revision
	check(dispatch.register(service.claim_seat,revision) and not dispatch.register(service.claim_seat,revision), "command binding derives its name and signature from the actual domain method")
	check(dispatch.bind_actor(session,11) and dispatch.bind_actor(second_session,22) and not dispatch.bind_actor(stranger,11), "host binds each live command session to one unique actor")
	var request = Request.new(1,&"claim_seat",[vehicle,0],0)
	check(not dispatch.execute(stranger,request).ok and service.occupied_vehicle_ids().is_empty(), "unbound callers cannot choose an actor through request data")
	check(not dispatch.execute(session,Request.new(2,&"claim_seat",[vehicle,0],0)).ok and service.seat_revision == 0, "skipped command IDs cannot mutate the domain")
	check(not dispatch.execute(session,Request.new(1,&"claim_seat",[vehicle,0],9)).ok and service.seat_revision == 0, "stale revision is rejected before invoking the actual handler")
	check(not dispatch.execute(session,Request.new(1,&"claim_seat",["wrong",0],0)).ok and service.seat_revision == 0, "argument types come from the actual method rather than a second schema")
	check(not dispatch.execute(session,Request.new(1,&"claim_seat",[11,vehicle,0],0)).ok, "request arguments cannot supply the host-owned actor parameter")
	var observations: Array[Dictionary] = []
	var callback := func(identity: int, operation: StringName, number: int, result: Dictionary) -> void:
		observations.append({"actor":identity,"operation":operation,"id":number,"occupied":service.occupant(vehicle),"high_water":dispatch.last_request(session),"reentrant":dispatch.execute(session,request).ok})
		result.revision = 999
	dispatch.committed.connect(callback)
	var result: Dictionary = dispatch.execute(session,request)
	check(result.ok and result.changed and result.revision == 1 and service.occupant(vehicle) == 11, "shared command invokes the actual native-backed seat authority")
	check(observations.size() == 1 and observations[0].actor == 11 and observations[0].operation == &"claim_seat" and observations[0].id == 1 and observations[0].occupied == 11 and observations[0].high_water == 1 and not observations[0].reentrant, "command events observe committed domain and receipt state and refuse reentrant mutation")
	result.revision = 777
	var retry: Dictionary = dispatch.execute(session,request)
	check(retry.ok and retry.revision == 1 and observations.size() == 1 and service.seat_revision == 1, "identical retries return isolated original receipts without another event")
	check(not dispatch.execute(session,Request.new(1,&"claim_seat",[vehicle,1],0)).ok and service.seat_revision == 1, "conflicting arguments cannot reuse a successful request ID")
	check(not dispatch.execute(second_session,Request.new(1,&"claim_seat",[vehicle,0],1)).ok and dispatch.last_request(second_session) == 0, "independent actor stream cannot occupy another actor's seat")
	for number in range(2,35):
		if not dispatch.execute(session,Request.new(number,&"claim_seat",[vehicle,0],1)).ok: check(false,"receipt window fixture"); break
	check(dispatch.last_request(session) == 34 and observations.size() == 1 and not dispatch.execute(session,request).ok, "bounded retry history retains a high-water mark after old receipts expire")
	check(dispatch.execute(session,Request.new(3,&"claim_seat",[vehicle,0],1)).ok, "oldest retained receipt still replays after the retry window fills")
	check(not Request.new(35,&"claim_seat",[actor],1).snapshot().ok and not Request.new(35,&"claim_seat",[NAN],1).snapshot().ok, "command packets reject live objects and nonfinite arguments")
	check(not Request.new(35,&"claim_seat",["x".repeat(4097)],1).snapshot().ok and not Request.new(35,&"claim_seat",[1,2,3,4,5,6,7,8,9],1).snapshot().ok, "command arguments and encoded payload have explicit size bounds")
	var source: Array = [vehicle,0]; var frozen = Request.new(35,&"claim_seat",source,1); source[0] = 0
	check(dispatch.execute(session,frozen).ok and dispatch.last_request(session) == 35, "request construction snapshots caller arguments")
	dispatch.committed.disconnect(callback); callback = Callable()
	check(dispatch.unregister(&"claim_seat") and not dispatch.execute(session,Request.new(36,&"claim_seat",[vehicle,0],1)).ok and dispatch.last_request(session) == 35, "removing a provider stops new commands without consuming their IDs")
	check(dispatch.register(service.claim_seat,revision) and dispatch.execute(session,Request.new(36,&"claim_seat",[vehicle,0],1)).ok, "restored actual provider can accept the unconsumed request")
	check(dispatch.unbind_actor(session) and not dispatch.execute(session,Request.new(37,&"claim_seat",[vehicle,0],1)).ok, "disconnected session loses command access")
	check(not dispatch.bind_actor(stranger,11), "retired actor stream cannot restart its request IDs inside the same dispatcher")
	check(dispatch.close() and not dispatch.register(service.claim_seat,revision) and not dispatch.bind_actor(stranger,33), "closed dispatcher releases handlers and refuses later admission")
	session.free(); second_session.free(); stranger.free(); service.free(); actor.free(); second_actor.free()

func command_client_checks(session: Node, world: Node3D, vehicle: int, host: RefCounted) -> void:
	var available: bool = "commands" in session and "commands" in host
	check(available, "actual vehicle client uses the world's shared command dispatcher")
	if not available: return
	var current: RefCounted = session.commands
	var revision: int = session.seat_revision
	var cadence := Engine.physics_ticks_per_second
	session.commands = null
	check(not session.enter(world,vehicle) and not session.driving and session.seat_revision == revision and Engine.physics_ticks_per_second == cadence, "missing command service preserves ownership and releases the scheduling demand")
	session.commands = current
	check(current == host.commands and current.last_request(session) == 0, "game composition binds the actual client session to its host stream")

func command_lifecycle_checks() -> void:
	var Dispatch: Script = load("res://addons/tf_runtime/engine/command_dispatch.gd")
	var Request: Script = load("res://addons/tf_runtime/api/command.gd")
	var dispatch = Dispatch.new()
	var available: bool = dispatch.has_method("operation_for") and dispatch.has_method("resume_actor")
	check(available, "shared commands support domain namespaces and host-authorized stream resume")
	if not available: dispatch.close(); return
	var first := World.new(); var second := World.new(); root.add_child(first); root.add_child(second)
	first.initialize_native(); second.initialize_native()
	var actor := Node3D.new(); root.add_child(actor); actor.position = Vector3(100,50,100)
	first.register_actor(11,Callable(actor,"get_global_position")); second.register_actor(11,Callable(actor,"get_global_position"))
	var a: int = first.fleet.spawn_module(Transform3D(Basis.IDENTITY,actor.position),"test.cart.v1")
	var b: int = second.fleet.spawn_module(Transform3D(Basis.IDENTITY,actor.position),"test.cart.v1")
	var rev_a := func() -> int: return first.seat_revision
	var rev_b := func() -> int: return second.seat_revision
	var method_a: StringName = dispatch.operation_for(first.claim_seat,&"vehicles.primary")
	var method_b: StringName = dispatch.operation_for(second.claim_seat,&"vehicles.addon")
	check(method_a == &"vehicles.primary.claim_seat" and method_b == &"vehicles.addon.claim_seat" and dispatch.register(first.claim_seat,rev_a,&"vehicles.primary") and dispatch.register(second.claim_seat,rev_b,&"vehicles.addon"), "domain namespaces distinguish identical actual method names without redefining their signatures")
	check(dispatch.operation_for(first.claim_seat,&"bad..scope").is_empty() and not dispatch.register(first.claim_seat,rev_a,&"bad..scope"), "malformed domain identity cannot register an ambiguous operation")
	var session := Node.new(); var replacement := Node.new(); dispatch.bind_actor(session,11)
	var first_request = Request.new(1,method_a,[a],0)
	var first_result: Dictionary = dispatch.execute(session,first_request)
	check(first_result.ok and first.occupant(a) == 11 and second.occupant(b) == 0, "qualified operation reaches only its registered domain")
	check(dispatch.execute(session,Request.new(2,method_b,[b],0)).ok and first.seat_revision == 1 and second.seat_revision == 1, "one ordered actor stream can address independent domain revisions")
	check(not dispatch.resume_actor(replacement,11) and dispatch.last_request(session) == 2, "resume cannot steal an admitted live actor session")
	check(dispatch.unbind_actor(session) and dispatch.resume_actor(replacement,11) and dispatch.last_request(replacement) == 2, "host-authorized resume preserves request high-water mark")
	check(not dispatch.execute(session,Request.new(3,method_a,[a],1)).ok and dispatch.execute(replacement,first_request) == first_result, "resumed stream revokes old access and replays its original receipt")
	check(not dispatch.execute(replacement,Request.new(1,method_b,[b],0)).ok and first.seat_revision == 1 and second.seat_revision == 1, "resume cannot reset IDs or move a prior request to another domain")
	check(dispatch.execute(replacement,Request.new(3,method_a,[a],1)).ok and dispatch.last_request(replacement) == 3, "resumed actor continues at the next ordered request")
	replacement.free()
	check(dispatch.resume_actor(session,11) and dispatch.last_request(session) == 3, "expired weak session can resume without losing its receipts")
	check(dispatch.unregister(method_a) and not dispatch.execute(session,Request.new(4,method_a,[a],1)).ok and dispatch.execute(session,Request.new(4,method_b,[b],1)).ok, "removing one domain preserves another domain's commands and actor stream")
	dispatch.close(); session.free(); first.free(); second.free(); actor.free()

func physics_query_checks() -> void:
	var contract: RefCounted = load("res://addons/tf_runtime/api/world_queries.gd").new()
	var terrain := QueryGate.new()
	var queries: RefCounted = load("res://addons/world_runtime/vehicle_world_queries.gd").new(terrain)
	var available: bool = contract.has_method("raycast") and queries.has_method("bind_physics")
	check(available, "shared world queries provide bounded explicit physics-space rays")
	if not available: terrain.free(); return
	var origin := Vector3(100,55,100); var end := Vector3(100,45,100)
	check(not contract.call("raycast",origin,end,1).ok and not queries.call("raycast",origin,end,1).ok, "unbound physics queries fail closed rather than report a clear ray")
	var parent := Node3D.new(); root.add_child(parent)
	var floor := StaticBody3D.new(); floor.position = Vector3(100,49.5,100); floor.collision_layer = 1
	var shape := CollisionShape3D.new(); var box := BoxShape3D.new(); box.size = Vector3(12,1,12); shape.shape = box; floor.add_child(shape); parent.add_child(floor)
	await physics_frame; await physics_frame
	check(queries.call("bind_physics",parent.get_world_3d()), "physics host injects an actual World3D without a player or camera")
	var native: Dictionary = parent.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(origin,end,1))
	var observed: Dictionary = queries.call("raycast",origin,end,1)
	check(observed.ok and observed.hit == native and observed.hit.get("collider") == floor, "shared physics ray preserves the actual native hit and collider")
	var point_compatible := true
	for point: Vector3 in [origin,Vector3(100,49.5,100),end]:
		var native_point: Dictionary = parent.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(point,point,1))
		var shared_point: Dictionary = queries.call("raycast",point,point,1)
		point_compatible = point_compatible and shared_point.ok and shared_point.hit == native_point
		print("PHYSICS_POINT_NATIVE ",JSON.stringify({"point":[point.x,point.y,point.z],"native_hit":not native_point.is_empty(),"shared_ok":shared_point.ok,"shared_reason":shared_point.get("reason","")}))
	check(point_compatible, "shared physics preserves native degenerate-segment results")
	check(queries.call("raycast",origin,end,2).hit.is_empty() and queries.call("raycast",origin,end,0).hit.is_empty(), "physics ray preserves native collision-mask behavior")
	var exclusions: Array[RID] = [floor.get_rid()]
	check(queries.call("raycast",origin,end,1,exclusions).hit.is_empty(), "host physics query preserves explicit body exclusions")
	check(queries.call("raycast",origin,end,1,[],observed.revision).ok, "same synchronous observation accepts its current query revision")
	await physics_frame
	check(not queries.call("raycast",origin,end,1,[],observed.revision).ok, "physics observation rejects a preceding frame revision")
	check(not queries.call("raycast",Vector3.INF,end,1).ok and not queries.call("raycast",origin,origin+Vector3.UP*5000,1).ok, "physics query bounds reject nonfinite and oversized segments")
	check(not queries.call("raycast",origin,end,-1).ok and not queries.call("raycast",origin,end,0x100000000).ok, "physics query rejects masks outside native unsigned range")
	var too_many: Array[RID] = []; too_many.resize(33); too_many.fill(floor.get_rid())
	var invalid: Array[RID] = [RID()]
	check(not queries.call("raycast",origin,end,1,too_many).ok and not queries.call("raycast",origin,end,1,invalid).ok, "physics exclusions have finite capacity and reject empty handles")
	check(queries.call("bind_physics",null) and not queries.call("raycast",origin,end,1).ok, "host can release its physics provider without reporting an empty world")
	parent.free(); terrain.free()

class EntryRayProbe extends "res://addons/tf_runtime/api/world_queries.gd":
	var calls := 0
	var unavailable := false
	func _raycast(_from: Vector3, _to: Vector3, _mask: int, _excluded: Array[RID]) -> Variant:
		calls += 1
		return null if unavailable else {}

func client_ray_checks(session: Node, world: Node3D, vehicle: int) -> void:
	var previous_queries: RefCounted = session.world_queries
	var capacity: Callable = session.seat_capacity
	var probe := EntryRayProbe.new()
	session.world_queries = probe
	# Refuse final seat admission so the unchanged baseline cannot mutate the
	# existing pooled fixture when it still bypasses injected physics queries.
	session.seat_capacity = func(_kind: String) -> int: return 0
	var revision: int = session.seat_revision
	var cadence := Engine.physics_ticks_per_second
	check(not session.enter(world,vehicle) and probe.calls == 2 and session.seat_revision == revision and not session.driving and Engine.physics_ticks_per_second == cadence, "actual vehicle entry uses injected reach and line-of-sight rays")
	probe.unavailable = true
	check(not session.enter(world,vehicle) and probe.calls == 3 and session.seat_revision == revision and not session.driving and Engine.physics_ticks_per_second == cadence, "unavailable injected physics refuses entry before seat or clock changes")
	session.world_queries = previous_queries
	session.seat_capacity = capacity

func capsule_query_checks() -> void:
	var contract: RefCounted = load("res://addons/tf_runtime/api/world_queries.gd").new()
	var terrain := QueryGate.new()
	var queries: RefCounted = load("res://addons/world_runtime/vehicle_world_queries.gd").new(terrain)
	var available := contract.has_method("capsule_overlap")
	check(available, "shared world queries provide bounded upright capsule occupancy")
	if not available: terrain.free(); return
	var center := Vector3(100,50,100)
	check(not contract.call("capsule_overlap",center,0.34,1.8,1).ok and not queries.call("capsule_overlap",center,0.34,1.8,1).ok, "unbound capsule queries fail closed rather than report empty occupancy")
	var parent := Node3D.new(); root.add_child(parent)
	var floor := StaticBody3D.new(); floor.position = Vector3(100,49.5,100); floor.collision_layer = 1
	var collision := CollisionShape3D.new(); var box := BoxShape3D.new(); box.size = Vector3(12,1,12); collision.shape = box; floor.add_child(collision); parent.add_child(floor)
	queries.call("bind_physics",parent.get_world_3d())
	await physics_frame; await physics_frame
	var shape := CapsuleShape3D.new(); shape.radius = 0.34; shape.height = 1.8
	var native_query := PhysicsShapeQueryParameters3D.new(); native_query.shape = shape; native_query.transform = Transform3D(Basis.IDENTITY,center); native_query.collision_mask = 1
	var native: Array[Dictionary] = parent.get_world_3d().direct_space_state.intersect_shape(native_query,1)
	var observed: Dictionary = queries.call("capsule_overlap",center,0.34,1.8,1)
	check(observed.ok and observed.hits == native and observed.hits.size() == 1 and observed.hits[0].collider == floor, "shared capsule occupancy preserves the actual native blocker")
	check(queries.call("capsule_overlap",center+Vector3.UP*4,0.34,1.8,1).hits.is_empty() and queries.call("capsule_overlap",center,0.34,1.8,2).hits.is_empty(), "capsule query preserves clear-space and collision-mask behavior")
	var excluded: Array[RID] = [floor.get_rid()]
	check(queries.call("capsule_overlap",center,0.34,1.8,1,excluded).hits.is_empty(), "capsule query preserves explicit body exclusions")
	check(queries.call("capsule_overlap",center,0.34,1.8,1,[],observed.revision).ok, "capsule query accepts the current synchronous observation")
	await physics_frame
	check(not queries.call("capsule_overlap",center,0.34,1.8,1,[],observed.revision).ok, "capsule query rejects a previous host observation frame")
	check(not queries.call("capsule_overlap",Vector3.INF,0.34,1.8,1).ok and not queries.call("capsule_overlap",center,NAN,1.8,1).ok and not queries.call("capsule_overlap",center,0.34,INF,1).ok, "capsule input rejects nonfinite position and dimensions")
	check(not queries.call("capsule_overlap",center,0.0,1.8,1).ok and not queries.call("capsule_overlap",center,1.0,1.0,1).ok and not queries.call("capsule_overlap",center,0.34,5000.0,1).ok, "capsule dimensions are positive bounded and geometrically consistent")
	var invalid: Array[RID] = [RID()]; var excessive: Array[RID] = []; excessive.resize(33); excessive.fill(floor.get_rid())
	check(not queries.call("capsule_overlap",center,0.34,1.8,-1).ok and not queries.call("capsule_overlap",center,0.34,1.8,1,invalid).ok and not queries.call("capsule_overlap",center,0.34,1.8,1,excessive).ok, "capsule masks and exclusions obey the same bounded native input contract")
	queries.call("bind_physics",null)
	check(not queries.call("capsule_overlap",center,0.34,1.8,1).ok, "released capsule provider remains unavailable rather than clear")
	parent.free(); terrain.free()

class ExitOccupancyProbe extends "res://addons/tf_runtime/api/world_queries.gd":
	var calls := 0
	var unavailable := false
	var blocker: RID
	func collision_ready(_bounds: AABB) -> bool: return true
	func _raycast(_from: Vector3, to: Vector3, _mask: int, _excluded: Array[RID]) -> Variant:
		return {"position":to,"normal":Vector3.UP}
	func _capsule_overlap(_center: Vector3, _radius: float, _height: float, _mask: int, _excluded: Array[RID]) -> Variant:
		calls += 1
		return null if unavailable else [{"rid":blocker}]

func exit_occupancy_checks(session: Node, world: Node3D, body: RigidBody3D) -> void:
	var previous: RefCounted = session.world_queries
	var probe := ExitOccupancyProbe.new(); probe.blocker = body.get_rid()
	var saved: PackedByteArray = session.capture_snapshot()
	session.world_queries = probe
	check(not session.safe_exit_for(world,body,world.player.get_rid()).is_finite() and probe.calls == 5 and session.capture_snapshot() == saved, "actual vehicle exit checks injected capsule blockers at every candidate")
	probe.unavailable = true
	check(not session.safe_exit_for(world,body,world.player.get_rid()).is_finite() and probe.calls == 10 and session.capture_snapshot() == saved, "unavailable injected capsule occupancy cannot authorize a vehicle exit")
	session.world_queries = previous

# Fixed legacy one-cell data fixture, matching the existing water_bucket test.
# Its old version is intentional compatibility coverage, not a runtime schema.
func revision_water_fixture() -> RefCounted:
	var catalog: PackedByteArray = ClassDB.instantiate("NativeLakeCatalog").encode([])
	var bytes := PackedByteArray(); bytes.resize(32+catalog.size()+9076); bytes.fill(0)
	bytes.encode_u32(0,0x31575256); bytes.encode_u32(4,2); bytes.encode_u32(8,catalog.size()); bytes.encode_u32(12,1); bytes.encode_u64(16,62500)
	for index in catalog.size(): bytes[32+index] = catalog[index]
	var base: int = 32+catalog.size(); bytes.encode_u64(base,(10<<24)|(10<<12)|10); bytes.encode_u32(base+8,1); bytes.encode_u32(base+12,1); base += 16
	for index in 512: bytes.encode_u16(base+index*12,500); bytes.encode_u16(base+index*12+2,500)
	var wet := 3+8*3+64*3; bytes.encode_u16(base+wet*12,0); bytes.encode_u64(base+wet*12+4,62500)
	for index in 729: bytes.encode_float(base+6144+index*4,1.0)
	var water: RefCounted = ClassDB.instantiate("NativeRegionalWater")
	return water if water.restore_snapshot(bytes) else null

func water_revision_checks() -> void:
	GDExtensionManager.load_extension("res://addons/volumetric_water/volumetric_water.gdextension")
	var water: RefCounted = ClassDB.instantiate("NativeRegionalWater")
	var available := water.has_method("query_revision")
	check(available, "native water exposes a cheap opaque query-view revision")
	if not available: return
	var first: Dictionary = water.call("query_revision")
	check(not first.is_empty() and first == water.call("query_revision"), "native water query identity is stable on repeated reads")
	check(not water.restore_snapshot(PackedByteArray([1,2,3])) and first == water.call("query_revision"), "rejected corrupt water input leaves query identity unchanged")
	water.set_western_ocean(true)
	var ocean: Dictionary = water.call("query_revision")
	check(ocean != first, "native water configuration changes invalidate the query identity")
	water.set_western_ocean(true)
	check(ocean == water.call("query_revision"), "no-op native configuration keeps the query identity stable")
	water = revision_water_fixture()
	check(water != null, "small legacy water fixture restores for query-view compatibility")
	if water == null: return
	var catalog: PackedByteArray = ClassDB.instantiate("NativeLakeCatalog").encode([])
	var canonical: PackedByteArray = water.capture_snapshot(catalog)
	var stored: Dictionary = water.call("query_revision")
	for iteration in 16: water.call("query_revision")
	check(water.capture_snapshot(catalog) == canonical and water.total_water_ml() == 62500 and stored == water.call("query_revision"), "query revision inspection changes neither water bytes nor quantities")
	check(water.restore_snapshot(canonical) and stored != water.call("query_revision") and water.capture_snapshot(catalog) == canonical, "same-instance restore invalidates old query identity while preserving exact data")
	var before: Dictionary = water.call("query_revision")
	var published := false; var mode_changed := false
	var deadline := Time.get_ticks_msec()+10000
	for iteration in 512:
		if Time.get_ticks_msec() >= deadline: break
		var packet: Dictionary = water.next_mesh_batch(false)
		mode_changed = mode_changed or before != water.call("query_revision")
		if packet.is_empty(): break
		if packet.has("failure"): break
		if packet.get("complete",false):
			var pending: Dictionary = water.call("query_revision")
			if not water.commit_mesh_batch(packet.batch): break
			published = published or pending != water.call("query_revision")
		await process_frame
	check(mode_changed and published, "native visible-water publication changes its actual query-view identity")
	check(water.capture_snapshot(catalog) == canonical and water.total_water_ml() == 62500, "native query-view publication preserves canonical water data")
	var other := revision_water_fixture()
	check(other != null and other.call("query_revision") != water.call("query_revision"), "independent native water stores cannot share a query identity")

class WaterQueryProbe extends RefCounted:
	var version := 0
	var mutate := false
	var invalid := false
	var reads := 0
	func query_revision() -> Dictionary: return {"source":get_instance_id(),"version":version}
	func has_deferred_overlap(_bounds: AABB) -> bool: return false
	func depth_at(_point: Vector3) -> float:
		reads += 1
		if mutate: version += 1
		return NAN if invalid else 1.0
	func raycast_surface(_from: Vector3, _to: Vector3) -> Dictionary:
		if mutate: version += 1
		return {"hit":false}

func water_query_checks() -> void:
	var contract: RefCounted = load("res://addons/tf_runtime/api/world_queries.gd").new()
	var terrain := QueryGate.new()
	var queries: RefCounted = load("res://addons/world_runtime/vehicle_world_queries.gd").new(terrain)
	var available := contract.has_method("water_samples") and contract.has_method("water_depth") and contract.has_method("water_surface") and queries.has_method("bind_water")
	check(available, "shared world queries provide explicit bounded water samples and surfaces")
	if not available: terrain.free(); return
	var points := PackedVector3Array([Vector3(41.75,41.55,41.75),Vector3(41.75,42.0,41.75)])
	var from := Vector3(41.75,42.5,41.75); var to := Vector3(41.75,41.5,41.75)
	check(not contract.call("water_samples",points).ok and is_nan(contract.call("water_depth",points[0])) and not queries.call("water_surface",from,to).ok, "unbound water source is unavailable rather than dry or a surface miss")
	var water := revision_water_fixture(); var bounds := AABB(Vector3.ZERO,Vector3(2000,256,2000))
	if water == null: check(false,"water query fixture restores"); terrain.free(); return
	var catalog: PackedByteArray = ClassDB.instantiate("NativeLakeCatalog").encode([])
	var saved: PackedByteArray = water.capture_snapshot(catalog)
	var cadence := Engine.physics_ticks_per_second
	check(queries.call("bind_water",water,bounds), "water composition binds its actual native source and declared domain")
	var observed: Dictionary = queries.call("water_samples",points)
	var expected := PackedFloat64Array([water.depth_at(points[0]),water.depth_at(points[1])])
	check(observed.ok and observed.depths == expected and observed.revision == water.call("query_revision") and queries.call("water_depth",points[0]) == water.depth_at(points[0]), "scalar and batched water depths preserve actual native values and opaque revision")
	var native_surface: Dictionary = water.raycast_surface(from,to)
	var surface: Dictionary = queries.call("water_surface",from,to)
	check(surface.ok and surface.surface == native_surface and surface.revision == water.call("query_revision"), "water surface query preserves the actual native hit dictionary")
	check(queries.call("water_samples",points,observed.revision).ok and queries.call("water_surface",from,to,surface.revision).ok, "unchanged native water revision admits repeated samples and surfaces")
	check(water.capture_snapshot(catalog) == saved and water.total_water_ml() == 62500 and Engine.physics_ticks_per_second == cadence, "water queries alter neither saved bytes quantities nor host cadence")
	water.set_western_ocean(true)
	check(not queries.call("water_samples",points,observed.revision).ok and not queries.call("water_surface",from,to,surface.revision).ok, "native water changes reject stale opaque query identities")
	var excessive := PackedVector3Array(); excessive.resize(65); excessive.fill(points[0])
	check(not queries.call("water_samples",excessive).ok and not queries.call("water_samples",PackedVector3Array()).ok and not queries.call("water_samples",PackedVector3Array([Vector3.INF])).ok and is_nan(queries.call("water_depth",Vector3.INF)), "water samples have bounded nonempty finite inputs")
	check(not queries.call("water_samples",PackedVector3Array([Vector3(-1,1,1)])).ok and is_nan(queries.call("water_depth",Vector3(-1,1,1))), "positions outside the declared water domain remain unavailable")
	check(not queries.call("water_surface",Vector3.INF,to).ok and not queries.call("water_surface",from,from+Vector3.UP*5000).ok, "water surface rays reject nonfinite and oversized segments")
	var digest := PackedByteArray(); digest.resize(32); digest.fill(7)
	check(water.register_deferred_regions(PackedInt32Array([11,10,10]),digest), "water query fixture declares known unloaded data")
	var missing := Vector3(44.25,41.75,41.75)
	check(water.depth_at(missing) == 0.0 and is_nan(queries.call("water_depth",missing)) and not queries.call("water_samples",PackedVector3Array([points[0],missing])).ok, "deferred water is unavailable and cannot become a dry or partial sample")
	check(not queries.call("water_surface",missing+Vector3.UP,missing-Vector3.UP).ok, "surface queries cannot cross known unloaded water")
	var before: Dictionary = queries.call("water_samples",points)
	check(not queries.call("bind_water",RefCounted.new(),bounds) and not queries.call("bind_water",water,AABB()) and queries.call("water_samples",points).revision == before.revision, "invalid water binding leaves the current provider intact")
	var other := revision_water_fixture()
	check(queries.call("bind_water",other,bounds) and not queries.call("water_samples",points,before.revision).ok, "provider replacement invalidates the old native source identity")
	check(queries.call("bind_water",null,bounds) and not queries.call("water_samples",points).ok and is_nan(queries.call("water_depth",points[0])) and other.total_water_ml() == 62500, "releasing a water provider preserves its data and removes query availability")
	var probe := WaterQueryProbe.new(); queries.call("bind_water",probe,bounds)
	probe.mutate = true
	check(not queries.call("water_samples",points).ok and not queries.call("water_surface",from,to).ok, "water revision changes during a batch reject its entire observation")
	probe.mutate = false; probe.invalid = true
	check(not queries.call("water_samples",points).ok and is_nan(queries.call("water_depth",points[0])), "invalid provider depth cannot enter a successful water query")
	queries.call("bind_water",null,bounds); terrain.free()

func dedicated_water_checks() -> void:
	var authority: RefCounted = load("res://addons/world_runtime/dedicated_world.gd").new()
	var codec: Script = load("res://addons/volumetric_terrain/mesh_codec.gd")
	authority.core = ClassDB.instantiate("TerrainCore")
	var generated: PackedByteArray = authority.core.execute(codec.command(6,[42,19]))
	authority.water = revision_water_fixture(); authority.healthy = codec.reply_ok(generated) and authority.water != null
	check(authority.healthy, "headless water fixture uses real native data without generating a saved world")
	if not authority.healthy: return
	var points := PackedVector3Array([Vector3(41.75,41.55,41.75),Vector3(41.75,42,41.75)])
	var sample: Dictionary = authority.sample_points(points)
	var expected: Array[Dictionary] = []
	for point: Vector3 in points:
		var reply: PackedByteArray = authority.core.execute(codec.point_command(point))
		expected.append({"height":reply.decode_float(12),"density":reply.decode_float(16),"depth":authority.water.depth_at(point)})
	check(sample == {"ok":true,"version":1,"revision":authority.revision(),"water_ml":62500,"samples":expected}, "trusted headless query preserves exact native samples and existing response format")
	var edge := Vector3(2000,256,2000)
	var boundary: Dictionary = authority.sample_points(PackedVector3Array([edge]))
	check(boundary.ok and boundary.samples.size() == 1 and boundary.samples[0].depth == authority.water.depth_at(edge), "trusted headless query retains its closed world-boundary coordinates")
	check(not authority.sample_points(PackedVector3Array([Vector3(-1,0,0)])).ok and not authority.sample_points(PackedVector3Array([Vector3.INF])).ok, "trusted headless query retains invalid-position rejection")
	var from := Vector3(41.75,42.5,41.75); var to := Vector3(41.75,41.5,41.75)
	var raw: Dictionary = authority.water.raycast_surface(from,to)
	var surface: Dictionary = authority.water_surface(from,to)
	var reply: Dictionary = {"ok":true,"version":1,"revision":authority.revision(),"hit":raw.hit}
	if raw.hit:
		reply.point = [raw.point.x,raw.point.y,raw.point.z]
		reply.normal = [raw.normal.x,raw.normal.y,raw.normal.z]
		reply.cell = [raw.cell.x,raw.cell.y,raw.cell.z]
	check(surface == reply and not authority.water_surface(from,from).ok and not authority.water_surface(from,from+Vector3.UP*6).ok, "trusted headless surface retains its native result format and five-metre reach")
	print("DEDICATED_WATER_BASELINE ",JSON.stringify({"samples":sample,"boundary":boundary,"surface":surface}))
	var integrated: bool = "queries" in authority
	check(integrated, "trusted headless authority uses explicit shared water queries")
	if not integrated: return
	var digest := PackedByteArray(); digest.resize(32); digest.fill(7)
	check(authority.water.register_deferred_regions(PackedInt32Array([11,10,10]),digest), "headless fixture admits explicit unloaded water ownership")
	var missing := Vector3(44.25,41.75,41.75)
	check(not authority.sample_points(PackedVector3Array([points[0],missing])).ok and not authority.water_surface(missing+Vector3.UP,missing-Vector3.UP).ok, "shared headless queries reject unloaded data without a partial or dry reply")
	var other := revision_water_fixture(); authority.water = other
	check(authority.sample_points(points).ok and authority.sample_points(points).samples == expected, "headless query binding follows actual native source replacement")
	authority.water = null
	check(not authority.sample_points(points).ok and not authority.water_surface(from,to).ok, "headless water provider loss produces a bounded unavailable reply")

class BooleanDomain extends RefCounted:
	var revision := 0
	func acknowledge(_actor: int) -> bool: return true
	func reject_after_mutation(_actor: int) -> bool:
		revision += 1
		return false

func boolean_command_checks() -> void:
	var Dispatch: Script = load("res://addons/tf_runtime/engine/command_dispatch.gd")
	var Request: Script = load("res://addons/tf_runtime/api/command.gd")
	var service := World.new(); root.add_child(service); service.initialize_native()
	var dispatch: RefCounted = Dispatch.new()
	var revision := func() -> int: return service.seat_revision
	var supported: bool = dispatch.register(service.release_seat,revision)
	check(supported, "command binding accepts the actual boolean seat-release method without a duplicate wrapper")
	if not supported: dispatch.close(); service.free(); return
	var actor := Node3D.new(); root.add_child(actor); actor.position = Vector3(100,50,100)
	service.register_actor(11,Callable(actor,"get_global_position"))
	var vehicle: int = service.fleet.spawn_module(Transform3D(Basis.IDENTITY,actor.position),"test.cart.v1")
	var session := RefCounted.new(); dispatch.bind_actor(session,11); dispatch.register(service.claim_seat,revision)
	check(not dispatch.execute(session,Request.new(1,&"release_seat",[],0)).ok and dispatch.last_request(session) == 0 and service.seat_revision == 0, "boolean refusal preserves ownership revision and the next command ID")
	check(dispatch.execute(session,Request.new(1,&"claim_seat",[vehicle],0)).ok and service.occupant(vehicle) == 11, "dictionary seat admission and boolean release share one ordered actor stream")
	check(not dispatch.execute(session,Request.new(2,&"release_seat",[],0)).ok and service.occupant(vehicle) == 11 and service.seat_revision == 1, "boolean release rejects a stale revision before changing the occupied seat")
	var observations: Array[Dictionary] = []
	var callback := func(_actor: int, operation: StringName, number: int, result: Dictionary) -> void:
		observations.append({"operation":operation,"id":number,"owner":service.occupant(vehicle),"last":dispatch.last_request(session),"reentrant":dispatch.execute(session,Request.new(3,&"release_seat",[],2)).ok})
		result.revision = 999
	dispatch.committed.connect(callback)
	var request = Request.new(2,&"release_seat",[],1)
	var released: Dictionary = dispatch.execute(session,request)
	check(released == {"ok":true,"changed":true,"revision":2} and service.occupant(vehicle) == 0, "boolean success derives its committed revision and change from the actual domain")
	check(observations == [{"operation":&"release_seat","id":2,"owner":0,"last":2,"reentrant":false}], "boolean release notification follows the domain and receipt commit with isolated data")
	service.claim_seat(11,vehicle)
	check(dispatch.execute(session,request) == released and service.occupant(vehicle) == 11 and service.seat_revision == 3 and observations.size() == 1, "retried boolean release acknowledges its original receipt without releasing a later seat")
	check(not dispatch.execute(session,Request.new(2,&"release_seat",[],3)).ok and service.occupant(vehicle) == 11, "conflicting boolean retry cannot acquire a new precondition")
	check(dispatch.execute(session,Request.new(3,&"release_seat",[],3)).ok and service.occupant(vehicle) == 0 and service.seat_revision == 4, "the next ordered boolean release commits against the current seat revision")
	dispatch.committed.disconnect(callback); callback = Callable(); dispatch.close(); service.free(); actor.free()
	var unchanged := BooleanDomain.new(); var no_op: RefCounted = Dispatch.new(); no_op.bind_actor(session,11)
	no_op.register(unchanged.acknowledge,func() -> int: return unchanged.revision)
	var notices: Array = []
	var listener := func(_actor: int, _operation: StringName, _number: int, _result: Dictionary) -> void: notices.append(true)
	no_op.committed.connect(listener)
	check(no_op.execute(session,Request.new(1,&"acknowledge",[],0)) == {"ok":true,"changed":false,"revision":0} and no_op.last_request(session) == 1 and notices.is_empty(), "successful unchanged boolean commands retain a receipt without a mutation event")
	no_op.committed.disconnect(listener); listener = Callable(); no_op.close()
	var broken := BooleanDomain.new(); var faulted: RefCounted = Dispatch.new(); faulted.bind_actor(session,11)
	faulted.register(broken.reject_after_mutation,func() -> int: return broken.revision)
	var rejected: Dictionary = faulted.execute(session,Request.new(1,&"reject_after_mutation",[],0))
	check(not rejected.ok and broken.revision == 1 and faulted.last_request(session) == 0 and not faulted.execute(session,Request.new(1,&"reject_after_mutation",[],1)).ok and broken.revision == 1, "a broken boolean handler cannot make a changed refusal safely retryable")
	faulted.close()

class ClientExitQueries extends "res://addons/tf_runtime/api/world_queries.gd":
	func collision_ready(bounds: AABB) -> bool: return valid_bounds(bounds)
	func _raycast(_from: Vector3, to: Vector3, mask: int, _excluded: Array[RID]) -> Variant:
		return {} if mask == 7 else {"position":Vector3(to.x,60,to.z),"normal":Vector3.UP}
	func _capsule_overlap(_center: Vector3, _radius: float, _height: float, _mask: int, _excluded: Array[RID]) -> Variant: return []

func client_release_checks() -> void:
	var world := PoolFixture.new(); root.add_child(world)
	world.add_child(world.terrain); world.add_child(world.structures); world.add_child(world.player); world.player.add_child(world.camera)
	var packages: RefCounted = load("res://addons/world_runtime/runtime_modules.gd").new()
	var staged: Dictionary = packages.register_manifest("res://tests/fixtures/vehicles.module.json",true)
	var host: RefCounted = load("res://addons/tf_runtime/engine/world_context.gd").new(); host.start_simulation(60,30)
	world.tree_exiting.connect(host.close)
	var session: Node = load("res://addons/tf_vehicles/vehicle_client.gd").new(); world.add_child(session)
	session.packs.registry = packages.host; session.world_queries = ClientExitQueries.new()
	session.commands = host.commands; session.physics_schedule = host.schedule_physics
	var persistence: RefCounted = load("res://addons/world_runtime/world_persistence.gd").new()
	var ready: bool = staged.ok and session.prepare(world,persistence)
	session.request_scene("test.cart.v1")
	var deadline := Time.get_ticks_msec()+10000
	while not session.scene_ready("test.cart.v1") and Time.get_ticks_msec()<deadline: await process_frame
	ready = ready and session.scene_ready("test.cart.v1") and session._install_vehicle(world,Transform3D(Basis.IDENTITY,Vector3(400,60,400)),"test.cart.v1")
	world.player.position = Vector3(402.8,60,400)
	ready = ready and session.enter(world,session.car_identity)
	check(ready, "normal-exit command fixture composes the actual client body and host with explicit query services")
	if not ready: world.free(); packages.host.close(); return
	var stream: RefCounted = session.commands
	var cadence := Engine.physics_ticks_per_second; var revision: int = session.seat_revision
	var pose := world.player.transform; var camera_pose := world.camera.transform
	var owner: int = session.occupant(session.car_identity); var last: int = stream.last_request(session)
	var contacts: Array[PhysicsBody3D] = session.car.get_collision_exceptions()
	session.commands = null
	session._exit_vehicle(world)
	check(session.driving and session.occupant(session.car_identity) == owner and session.seat_revision == revision and world.player.transform == pose and world.camera.transform == camera_pose and session.car.get_collision_exceptions() == contacts and Engine.physics_ticks_per_second == cadence and stream.last_request(session) == last, "missing command service cannot partially exit or release the actual client seat")
	session.commands = stream
	if not session.driving:
		world.player.position = session.car.position+Vector3.RIGHT*2.8
		if not session.enter(world,session.car_identity): check(false,"client release baseline recovery"); world.free(); packages.host.close(); return
	stream.unregister(session.release_seat.get_method())
	revision = session.seat_revision; pose = world.player.transform; camera_pose = world.camera.transform; last = stream.last_request(session)
	contacts = session.car.get_collision_exceptions()
	session._exit_vehicle(world)
	check(session.driving and session.occupant(session.car_identity) == owner and session.seat_revision == revision and world.player.transform == pose and world.camera.transform == camera_pose and session.car.get_collision_exceptions() == contacts and Engine.physics_ticks_per_second == cadence and stream.last_request(session) == last, "removed command provider cannot partially exit or release the actual client seat")
	stream.register(session.release_seat,func() -> int: return session.seat_revision)
	if not session.driving:
		world.player.position = session.car.position+Vector3.RIGHT*2.8
		if not session.enter(world,session.car_identity): check(false,"client release baseline recovery"); world.free(); packages.host.close(); return
	var saved: PackedByteArray = session.capture_snapshot(); revision = session.seat_revision; last = stream.last_request(session)
	var message: String = session._exit_vehicle(world)
	var committed: bool = not session.driving and session.occupant(session.car_identity) == 0 and session.seat_revision == revision+1 and stream.last_request(session) == last+1 and message == "On foot · E nearby to enter vehicle"
	check(committed, "normal client exit uses the actual bool handler in its existing ordered command stream")
	if not committed: world.free(); packages.host.close(); return
	var Request: Script = load("res://addons/tf_runtime/api/command.gd")
	var replay: Dictionary = stream.execute(session,Request.new(last+1,session.release_seat.get_method(),[],revision))
	check(replay == {"ok":true,"changed":true,"revision":revision+1} and stream.last_request(session) == last+1 and session.seat_revision == revision+1, "actual client release receipt replays without another seat or presentation transition")
	check(session.capture_snapshot() == saved and world.player.collision_layer == session._player_layer and world.player.collision_mask == session._player_mask and world.camera.transform == session._camera_local, "commanded exit preserves native vehicle bytes and restores the existing player presentation")
	world.player.position = session.car.position+Vector3.RIGHT*2.8
	var entered: bool = session.enter(world,session.car_identity)
	stream.unregister(session.release_seat.get_method()); last = stream.last_request(session)
	session.release_for_respawn(world)
	check(entered and not session.driving and session.occupant(session.car_identity) == 0 and stream.last_request(session) == last, "trusted respawn recovery releases transient seats even when ordinary commands are unavailable")
	world.free(); packages.host.close()

func water_owner_checks() -> void:
	var lake: Node3D = load("res://addons/volumetric_water/lake_world.gd").new(); root.add_child(lake)
	var supported: bool = lake.has_signal("water_source_changed")
	check(supported, "actual water owner publishes native store replacement and release from its source property")
	if not supported: lake.free(); return
	var queries: RefCounted = load("res://addons/world_runtime/vehicle_world_queries.gd").new(null)
	var observations: Array[int] = []
	var callback := func(source: RefCounted) -> void:
		observations.append(0 if source == null else source.get_instance_id())
		queries.bind_water(source,AABB(Vector3.ZERO,Vector3(2000,256,2000)))
	lake.connect("water_source_changed",callback)
	check(lake.prepare() and observations.size() == 1 and queries.water_samples(PackedVector3Array([Vector3(1000,255,1000)])).ok, "native water preparation publishes one usable explicitly bound source")
	var source := revision_water_fixture(); var catalog: PackedByteArray = ClassDB.instantiate("NativeLakeCatalog").encode([])
	var bytes: PackedByteArray = source.capture_snapshot(catalog); var amount: int = source.total_water_ml()
	lake.water = source
	var points := PackedVector3Array([Vector3(41.75,41.55,41.75)])
	var observed: Dictionary = queries.water_samples(points)
	check(observations.size() == 2 and observed.ok and observed.revision == source.query_revision() and observed.depths[0] == source.depth_at(points[0]), "water source assignment rebinds actual shared samples without retaining the preceding native store")
	lake.water = source
	check(observations.size() == 2, "assigning the same native water store creates no duplicate lifecycle notification")
	lake.clear(true)
	check(observations.size() == 2 and lake.water == source and queries.water_samples(points).revision == observed.revision, "preserving a native store during clear preserves the existing query binding")
	lake.clear()
	check(observations.size() == 3 and lake.water != source and not queries.water_samples(points,observed.revision).ok and queries.water_samples(points).depths[0] == 0.0, "ordinary water clear replaces the shared source and invalidates the preceding query identity")
	lake.water = source
	check(queries.water_samples(points).revision == observed.revision and source.capture_snapshot(catalog) == bytes and source.total_water_ml() == amount, "reinstalling the retained native source restores its identity without changing saved bytes or quantities")
	lake.free()
	check(observations[-1] == 0 and not queries.water_samples(points).ok and source.capture_snapshot(catalog) == bytes, "actual owner teardown releases shared query availability while preserving retained native data")
	callback = Callable()
