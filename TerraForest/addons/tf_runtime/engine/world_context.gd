# SPDX-License-Identifier: 0BSD
extends RefCounted
## Explicit owner for one world's packages, saves and simulation scheduling.
## Constructing a context never changes the process clock; the active host must
## acquire it explicitly. Package providers cannot select global scheduling.
const Host = preload("package_host.gd")
const SaveStore = preload("save_store.gd")
var saves := SaveStore.new()
var packages: Host
var commands := preload("command_dispatch.gd").new()
const WorldQueries = preload("../api/world_queries.gd")
var queries: WorldQueries

# The menu can transfer its newly discovered, inactive catalog before activation.
func _init(role: String = "client", discovered: Host = null) -> void:
	packages = discovered if discovered != null else Host.new()
	packages.role = role
	packages.saves = saves
	packages._world = weakref(self)

var downloads: Node

## Storage is an explicit host choice. Tests and temporary worlds can omit it.
## The context drains installation before releasing providers and saved state.
func attach_installer(owner: Node, root: String, work: String) -> Dictionary:
	if is_instance_valid(downloads) or not is_instance_valid(owner) or not owner.is_inside_tree():return {"ok":false,"reason":"Installer owner unavailable or already configured"}
	var service := preload("package_download.gd").new(); owner.add_child(service)
	var result := service.configure(packages,root,work)
	if not result.ok:service.shutdown(); service.queue_free(); return result
	downloads=service
	return result

func start_packages(owner: Node, root: String = "", work: String = "") -> Dictionary:
	if root.is_empty():return packages.start_project()
	var attached := attach_installer(owner,root,work)
	if not attached.ok:return {"ok":false,"activated":[],"failures":[attached],"storage_unavailable":true}
	return downloads.start_project()

func close() -> void:
	_scene=null
	if is_instance_valid(downloads):downloads.shutdown()
	downloads=null
	stop_simulation()
	commands.close()
	packages.close()
	packages._world = null
	queries = null
	saves.close()

signal authority_tick(tick: int, delta: float)
signal physics_tick(frame:int,delta:float)
const MAX_SIMULATION_DEMANDS := 128
const MAX_AUTHORITY_STEPS := 4
static var _simulation_owner_id := 0
var _clock_identity := 0
var authority_ticks := 0
var dropped_authority_ticks := 0
var _previous_physics := 60
var _base_physics := 60
var _authority_hz := 30
var _period := 1.0 / 30
var _hosted := false
var _elapsed := 0.0
var _advancing := false
var _physics_frame:=-1
var _demands: Dictionary = {}

## The live scene and both server entry points use engine turns. Manual
## clocks remain available for tools that supply their own elapsed time.
func start_host(tree: SceneTree, physics_hz: int, authority_hz: int) -> bool:
	if tree == null or tree != Engine.get_main_loop() or _owns_clock():
		return false
	if not start_simulation(physics_hz, authority_hz):
		return false
	_hosted = true
	return true

## One active world owns Godot's process-global physics clock. Each body can
## request a bounded cadence; the host selects the highest active demand.
func start_simulation(physics_hz: int = 60, authority_hz: int = 30) -> bool:
	if packages._world == null or _hosted or _advancing or physics_hz < 30 or physics_hz > 120 or authority_hz < 1 or authority_hz > physics_hz: return false
	if _simulation_owner_id != 0:
		return _owns_clock() and _base_physics == physics_hz and _authority_hz == authority_hz
	_previous_physics = Engine.physics_ticks_per_second
	_base_physics = physics_hz
	_authority_hz = authority_hz
	_period = 1.0 / authority_hz
	_elapsed = 0.0
	authority_ticks = 0
	dropped_authority_ticks = 0
	_physics_frame=-1
	_clock_identity = get_instance_id()
	_simulation_owner_id = _clock_identity
	Engine.physics_ticks_per_second = _base_physics
	return true

## A zero demand releases only this owner. This is a trusted local simulation
## service, not a transport endpoint. Weak ownership cannot retain dead bodies.
func schedule_physics(owner: Object, hz: int) -> bool:
	if not _owns_clock() or not is_instance_valid(owner) or (hz != 0 and (hz < 30 or hz > 120)): return false
	_prune_demands()
	var identity := owner.get_instance_id()
	if hz == 0:
		_demands.erase(identity)
	else:
		if not _demands.has(identity) and _demands.size() >= MAX_SIMULATION_DEMANDS: return false
		_demands[identity] = hz
	_apply_physics()
	return true

## Admission precedes demand expiry, elapsed time and every callback. A
## valid turn may have zero authority deliveries. Closing during a callback
## also cancels the caller's remaining domain work.
func advance_host(delta: float) -> bool:
	if not _hosted or _advancing or not Engine.is_in_physics_frame() or not (delta > 0.0 and delta <= 60.0):
		return false
	var frame := Engine.get_physics_frames()
	if frame <= _physics_frame:
		return false
	_advance_clock(delta, frame)
	return _hosted

func advance_simulation(delta: float) -> int:
	if _hosted or not _owns_clock() or _advancing or not is_finite(delta) or delta < 0.0 or delta > 60.0: return 0
	return _advance_clock(delta, Engine.get_physics_frames())

func _advance_clock(delta: float, frame: int) -> int:
	if not _demands.is_empty() and _prune_demands():
		_apply_physics()
	_elapsed += delta
	var steps := 0
	if _elapsed + 1e-10 >= _period:
		var due := int(floor((_elapsed + 1e-10) / _period))
		_elapsed = maxf(0.0, _elapsed - due * _period)
		steps = mini(due, MAX_AUTHORITY_STEPS)
		dropped_authority_ticks += due - steps
	var completed := 0
	_advancing = true
	if frame != _physics_frame:
		_physics_frame = frame
		physics_tick.emit(frame, delta)
	for index in steps:
		if _clock_identity == 0: break
		authority_ticks += 1
		completed += 1
		authority_tick.emit(authority_ticks, _period)
	_advancing = false
	return completed

func stop_simulation() -> void:
	_hosted = false
	if _owns_clock():
		Engine.physics_ticks_per_second = _previous_physics
		_simulation_owner_id = 0
	_clock_identity = 0
	_demands.clear()
	_elapsed = 0.0

func _owns_clock() -> bool:
	return _clock_identity != 0 and _simulation_owner_id == _clock_identity

## Instance IDs identify a single object lifetime without retaining it.
## Only expiry needs a snapshot, since removal invalidates an iterator.
func _prune_demands() -> bool:
	for identity: int in _demands:
		if not is_instance_id_valid(identity):
			for key: int in _demands.keys():
				if not is_instance_id_valid(key):
					_demands.erase(key)
			return true
	return false

func _apply_physics() -> void:
	var hz := _base_physics
	for identity: int in _demands:
		hz = maxi(hz, _demands[identity])
	Engine.physics_ticks_per_second = hz

func _notification(what: int) -> void:
	# GDScript methods cannot be called through a dying RefCounted instance.
	# Primitive ownership state lets destruction restore the clock directly.
	if what == NOTIFICATION_PREDELETE and _clock_identity != 0 and _simulation_owner_id == _clock_identity:
		Engine.physics_ticks_per_second = _previous_physics
		_simulation_owner_id = 0

## Bind once to this world's actual scene. Public script-owned component objects
## are discovered from their defining source, not a parallel domain/member list.
## Resolve at activation/edit boundaries and retain weak ownership, not per actor.
var _scene:WeakRef
var scene:Node:
	get:return _scene.get_ref() if _scene!=null else null
func bind_scene(owner:Node)->bool:
	if _scene!=null or packages._world==null or not is_instance_valid(owner):return false
	_scene=weakref(owner);return true
func component(identity:StringName)->Object:
	var owner:Node=scene
	if owner==null or identity.is_empty() or String(identity).begins_with("_"):return null
	for property:Dictionary in owner.get_property_list():
		if property.name==identity and int(property.usage)&PROPERTY_USAGE_SCRIPT_VARIABLE:
			var value:Variant=owner.get(identity)
			return value if value is Object else null
	return null

## The actual registered capture owner; no parallel list of game data owners.
## Resolve at composition/admission boundaries, never per actor/tick.
func state_owner(section:String)->Object:
	var provider:Dictionary=saves.providers.get(section,{})
	# Presentation adapters can wrap capture/restore without owning the data.
	# The registered native storage validator is then the canonical component;
	# discover it through the existing registration, not a second owner table.
	var component:Object=provider.get("validator")
	if component!=null and component.get_script()==null and component.has_method("capture_storage_snapshot"):return component
	var capture:Callable=provider.get("capture",Callable())
	return capture.get_object() if capture.is_valid() else null
