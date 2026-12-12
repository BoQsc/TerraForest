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
var _elapsed := 0.0
var _advancing := false
var _physics_frame:=-1
var _demands: Dictionary = {}

## One active world owns Godot's process-global physics clock. Each body can
## request a bounded cadence; the host selects the highest active demand.
func start_simulation(physics_hz: int = 60, authority_hz: int = 30) -> bool:
	if _advancing or physics_hz < 30 or physics_hz > 120 or authority_hz < 1 or authority_hz > physics_hz: return false
	if _simulation_owner_id != 0:
		return _owns_clock() and _base_physics == physics_hz and _authority_hz == authority_hz
	_previous_physics = Engine.physics_ticks_per_second
	_base_physics = physics_hz
	_authority_hz = authority_hz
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
		_demands[identity] = {"owner": weakref(owner), "hz": hz}
	_apply_physics()
	return true

## Called once by the host per physics step. Only bounded authority callbacks
## catch up after a stall; dropped work is reported rather than queued forever.
func advance_simulation(delta: float) -> int:
	if not _owns_clock() or _advancing or not is_finite(delta) or delta < 0.0 or delta > 60.0: return 0
	if _prune_demands(): _apply_physics()
	_elapsed += delta
	var interval := 1.0 / _authority_hz
	var due := int(floor((_elapsed + 1e-10) / interval))
	_elapsed = maxf(0.0, _elapsed - due * interval)
	var steps := mini(due, MAX_AUTHORITY_STEPS)
	dropped_authority_ticks += due - steps
	var completed := 0
	_advancing = true
	var frame:=Engine.get_physics_frames()
	if frame!=_physics_frame:
		_physics_frame=frame
		physics_tick.emit(frame,delta)
	for index in steps:
		if not _owns_clock(): break
		authority_ticks += 1
		completed += 1
		authority_tick.emit(authority_ticks, interval)
	_advancing = false
	return completed

func stop_simulation() -> void:
	if _owns_clock():
		Engine.physics_ticks_per_second = _previous_physics
		_simulation_owner_id = 0
	_clock_identity = 0
	_demands.clear()
	_elapsed = 0.0

func _owns_clock() -> bool:
	return _clock_identity != 0 and _simulation_owner_id == _clock_identity

func _prune_demands() -> bool:
	var changed := false
	for identity: int in _demands.keys():
		if _demands[identity].owner.get_ref() == null:
			_demands.erase(identity)
			changed = true
	return changed

func _apply_physics() -> void:
	var hz := _base_physics
	for demand: Dictionary in _demands.values(): hz = maxi(hz, demand.hz)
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
