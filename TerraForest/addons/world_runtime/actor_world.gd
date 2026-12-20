# SPDX-License-Identifier: 0BSD
extends Node3D
# Persistent ownership is always registered, independently of simulation activation.
var navigation_admission: Callable
var orders: RefCounted
var store: RefCounted
var pool: Node3D
var selection_marker: MeshInstance3D
var renderer: MultiMeshInstance3D
var status: Dictionary={}
var simulation_status: Dictionary={}
var _selection_time:=0.0
var _render_time:=0.0
var simulation_steps:=0
var _suspended:=true
func prepare(persistence: RefCounted) -> bool:
	if store!=null:return false
	if not ClassDB.class_exists("NativeEntityStore"):
		GDExtensionManager.load_extension("res://addons/world_runtime/world_runtime.gdextension")
	store=ClassDB.instantiate("NativeEntityStore")
	if not store.configure(1024):return false
	if not persistence.register_component("world_actors",store.capture_storage_snapshot,_restore,store,store.capture_storage_snapshot()):return false
	orders=ClassDB.instantiate("NativeActorOrders")
	return orders.configure(store) and persistence.register_component("actor_orders",orders.capture_storage_snapshot,orders.restore_storage_snapshot,orders,orders.capture_storage_snapshot())
func enable(capacity: int=16) -> bool:
	if store==null or pool!=null or not is_inside_tree():return false
	pool=ClassDB.instantiate("NativeEntityActivation");add_child(pool)
	if not pool.configure(store,capacity):pool.free();pool=null;return false
	if not pool.set_orders(orders):pool.free();pool=null;return false
	pool.enable_navigation(navigation_admission)
	renderer=ClassDB.instantiate("NativeEntityRenderer");add_child(renderer)
	var mesh=preload("res://addons/world_runtime/actor_mesh.gd").build()
	if not renderer.configure(store,mesh,256,true):renderer.free();renderer=null;pool.free();pool=null;return false
	selection_marker=MeshInstance3D.new();selection_marker.name="ActorSelection";add_child(selection_marker)
	var ring:=TorusMesh.new();ring.inner_radius=0.38;ring.outer_radius=0.46;ring.rings=16;ring.ring_segments=6
	var highlight:=StandardMaterial3D.new();highlight.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;highlight.albedo_color=Color("65ffe0");ring.material=highlight
	selection_marker.mesh=ring;selection_marker.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;selection_marker.hide()
	return true
func set_navigation_admission(admission: Callable) -> void:
	for population:RefCounted in populations():population.set_navigation_admission(admission)
	navigation_admission=admission
	if pool!=null:pool.enable_navigation(admission)
func suspend() -> void:
	for population:RefCounted in populations():population.suspend()
	_suspend_local()

func _suspend_local() -> void:
	if pool!=null:pool.select(Vector3(NAN,0,0),0,1)
	if renderer!=null:
		renderer.set_selection_marker(selection_marker,0)
		renderer.refresh(Vector3(NAN,0,0),0,1)
	status={};simulation_status={};_suspended=true;_selection_time=0;_render_time=0
func _restore(data: PackedByteArray) -> bool:
	if not store.validate_snapshot(data):return false
	suspend()
	return store.restore_storage_snapshot(data)
func select_near(focus: Vector3) -> Dictionary:
	if pool==null:return {"ok":false,"reason":"simulation_disabled"}
	status=pool.select(focus,48,4096)
	renderer.refresh(focus,64,4096)
	return status
func spawn(point: Vector3) -> int:
	if store==null:return 0
	var handle: int=store.spawn(point,Vector3.ZERO)
	return store.persistent_id(handle) if handle!=0 else 0

func update_simulation(delta: float,focus: Vector3,available: bool,readiness: Callable) -> void:
	for reference:WeakRef in _population_snapshot:
		var population:RefCounted=reference.get_ref()
		if population!=null:population.update_simulation(delta,focus,available,readiness)
	if pool==null:return
	if not available:
		# Each package above handled its own availability. An explicit world
		# suspension or restore still retires all populations together.
		if not _suspended:_suspend_local()
		return
	_selection_time-=delta;_render_time-=delta
	if _suspended or _selection_time<=0:
		status=pool.select(focus,48,4096);_selection_time=0.2;_suspended=false
	# CharacterBody movement uses the engine timestep; skipping120Hz calls
	# while passing1/60 here halves travel. Keep cadence aligned until replaced.
	simulation_status=pool.settle(delta,readiness);simulation_steps+=1
	if _render_time<=0:
		renderer.refresh(focus,64,4096);_render_time=0.1
	renderer.refresh_animated_positions(delta)

# Optional archetypes own separate native stores and stable package save sections.
# Budget is16 additional bodies/8 native batches, independent of legacy actors.
const PopulationType=preload("res://addons/tf_actors/actor_population.gd")
const MAX_POPULATIONS:=8
const MAX_PACKAGE_BODIES:=16
var _populations:Dictionary={}
var _population_snapshot:Array[WeakRef]=[]
func register_population(value:RefCounted)->bool:
	if not value is PopulationType:return false
	# Only a live registration can reserve a package identity.
	if _populations.has(value.identity) and _populations[value.identity].get_ref()!=null:return false
	var capacity:int=value.active_capacity;var count:=0
	for identity:String in _populations.keys():
		var population:RefCounted=_populations[identity].get_ref()
		if population==null:_populations.erase(identity);continue
		count+=1;capacity+=population.active_capacity
	if count>=MAX_POPULATIONS or capacity>MAX_PACKAGE_BODIES:return false
	_populations[value.identity]=weakref(value);_refresh_population_snapshot();return true
func unregister_population(value:RefCounted)->bool:
	if not _populations.has(value.identity) or _populations[value.identity].get_ref()!=value:return false
	var removed:bool=_populations.erase(value.identity);_refresh_population_snapshot();return removed
func populations()->Array[RefCounted]:
	var result:Array[RefCounted]=[]
	for reference:WeakRef in _populations.values():
		var value:RefCounted=reference.get_ref()
		if value!=null:result.append(value)
	return result
func invalidate_navigation(bounds:AABB=AABB())->void:
	if pool!=null:pool.invalidate_navigation(bounds)
	for population:RefCounted in populations():population.invalidate_navigation(bounds)

func _refresh_population_snapshot()->void:
	var next:Array[WeakRef]=[];next.assign(_populations.values());_population_snapshot=next
