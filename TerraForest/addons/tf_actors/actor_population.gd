# SPDX-License-Identifier: 0BSD
extends "res://addons/tf_runtime/api/state_provider.gd"
## One immutable archetype, native canonical arrays, bounded native bodies/batch.
## Script coordinates a population; it never iterates or integrates its entities.
const Extension=preload("res://addons/world_runtime/world_runtime.gdextension")
const PAYLOAD_HEADER:=16
const MAGIC:=0x50414654
var store:RefCounted
var orders:RefCounted
var active_capacity:=4
var population_capacity:=1024
var movement:="ground.walker.v1"
var behavior:="orders"
var interest_radius:=48.0
var owner_actor:=1
var role:="client"
var pool:Node3D
var renderer:MultiMeshInstance3D
var status:Dictionary={}
var _mesh:Mesh
var _root:WeakRef
var _revision:=0
var _last_spatial:=0
var _count:=0
var _count_spatial:=0
var _selection_time:=0.0
var _render_time:=0.0
var _suspended:=true
var _busy:=false
var _closed:=false
func prepare_definition(definition:Dictionary,directory:String)->bool:
	if store!=null or not Manifest.valid_id(definition.get("id")) or definition.get("movement")!="ground.walker.v1" or definition.get("behavior") not in ["orders","stationary"]:return false
	for field:String in ["capacity","active"]:
		var number:Variant=definition.get(field)
		if (not number is int and not number is float) or not is_finite(float(number)) or float(number)<1 or float(number)>(262144 if field=="capacity" else 16) or int(number)!=number:return false
	population_capacity=int(definition.capacity);active_capacity=int(definition.active)
	if population_capacity<1 or population_capacity>262144 or active_capacity<1 or active_capacity>16 or active_capacity>population_capacity:return false
	var path:Variant=definition.get("mesh","")
	if not path is String or (not path.is_empty() and not Manifest.local_path(path)):return false
	var resource:Resource
	if path.is_empty():
		var fallback:=CapsuleMesh.new();fallback.radius=0.35;fallback.height=1.8;resource=fallback
	else:resource=load(directory.path_join(path))
	if not resource is Mesh:return false
	var bounds:AABB=resource.get_aabb()
	if not bounds.position.is_finite() or not bounds.size.is_finite() or bounds.size==Vector3.ZERO or bounds.size.x<0 or bounds.size.y<0 or bounds.size.z<0:return false
	_mesh=resource;identity=definition.id;movement=definition.movement;behavior=definition.behavior
	store=ClassDB.instantiate("NativeEntityStore");orders=ClassDB.instantiate("NativeActorOrders")
	if not store.configure(population_capacity) or not orders.configure(store):store=null;orders=null;return false
	return true
func attach(owner:Node3D)->bool:
	if _closed or _root!=null or not is_instance_valid(owner) or not owner.register_population(self):return false
	_root=weakref(owner);return true
func revision()->int:return _revision
func quiesce()->bool:return not _busy
func spawn(actor:int,position:Vector3)->Dictionary:
	if _closed or _busy or actor!=owner_actor or not position.is_finite():return {"ok":false,"reason":"Actor or population unavailable"}
	_busy=true;var handle:int=store.spawn(position,Vector3.ZERO)
	if handle==0:_busy=false;return {"ok":false,"reason":"Population capacity reached"}
	var stable:int=store.persistent_id(handle);_publish();_busy=false
	return {"ok":true,"changed":true,"identity":stable,"revision":_revision}
func order(actor:int,identity:int,target:Vector3,patrol:bool=false)->Dictionary:
	if _closed or _busy or actor!=owner_actor or behavior!="orders" or not target.is_finite():return {"ok":false,"reason":"Order unavailable for actor/profile"}
	var old:Dictionary=orders.get_target(identity)
	if old.get("present",false) and old.target==target and old.get("patrol",false)==patrol:return {"ok":true,"changed":false,"revision":_revision}
	_busy=true;var ok:bool=orders.set_patrol(identity,target) if patrol else orders.set_target(identity,target)
	if ok:_publish()
	_busy=false;return {"ok":ok,"changed":ok,"revision":_revision}
func erase(actor:int,identity:int)->Dictionary:
	if _closed or _busy or actor!=owner_actor:return {"ok":false,"reason":"Actor or population unavailable"}
	var handle:int=store.resolve_identity(identity)
	if handle==0:return {"ok":false,"reason":"Unknown persistent entity"}
	_busy=true;orders.clear_target(identity);var ok:bool=store.despawn(handle)
	if ok:_publish()
	_busy=false;return {"ok":ok,"changed":ok,"revision":_revision}
func _publish()->void:
	_revision+=1;_last_spatial=store.get_spatial_revision();_count=store.statistics().active;_count_spatial=_last_spatial;changed.emit()
func capture_state()->PackedByteArray:
	if _closed or store==null:return PackedByteArray()
	var entities:PackedByteArray=store.capture_storage_snapshot();var targets:PackedByteArray=orders.capture_storage_snapshot()
	var data:=PackedByteArray();data.resize(PAYLOAD_HEADER);data.encode_u32(0,MAGIC);data.encode_u32(4,1);data.encode_u32(8,entities.size());data.encode_u32(12,targets.size());data.append_array(entities);data.append_array(targets);return data
func _prepare_state(data:PackedByteArray,schema:int)->Dictionary:
	if _closed or schema!=1 or data.size()<PAYLOAD_HEADER or data.size()>MAX_PAYLOAD or data.decode_u32(0)!=MAGIC or data.decode_u32(4)!=1:return {}
	var size:int=data.decode_u32(8);var target_size:int=data.decode_u32(12)
	if size+target_size!=data.size()-PAYLOAD_HEADER:return {}
	var entities:RefCounted=ClassDB.instantiate("NativeEntityStore");var targets:RefCounted=ClassDB.instantiate("NativeActorOrders")
	if not entities.configure(population_capacity) or not entities.restore_storage_snapshot(data.slice(PAYLOAD_HEADER,PAYLOAD_HEADER+size)) or not targets.configure(entities) or not targets.restore_storage_snapshot(data.slice(PAYLOAD_HEADER+size)):return {}
	return {"store":entities,"orders":targets}
func validate_state(data:PackedByteArray,schema:int)->bool:return not _prepare_state(data,schema).is_empty()
func restore_state(data:PackedByteArray,schema:int)->bool:
	if _busy or _closed:return false
	var candidate:Dictionary=_prepare_state(data,schema)
	if candidate.is_empty():return false
	_busy=true;_drop_views();store=candidate.store;orders=candidate.orders;_publish();_busy=false;return true
func _ensure_views()->bool:
	if is_instance_valid(pool):return true
	var owner:Node3D=_root.get_ref() if _root!=null else null
	if owner==null or not owner.is_inside_tree():return false
	pool=ClassDB.instantiate("NativeEntityActivation");owner.add_child(pool)
	if not pool.configure(store,active_capacity) or not pool.set_orders(orders):_drop_views();return false
	pool.enable_navigation(owner.navigation_admission)
	if role!="server":
		renderer=ClassDB.instantiate("NativeEntityRenderer");owner.add_child(renderer)
		if not renderer.configure(store,_mesh,mini(population_capacity,256),false):_drop_views();return false
	return true
func update_simulation(delta:float,focus:Vector3,available:bool,readiness:Callable)->void:
	if _closed or _busy:return
	if _count==0:
		var spatial:int=store.get_spatial_revision()
		if spatial!=_count_spatial:_count=store.statistics().active;_count_spatial=spatial
		if _count==0:
			if is_instance_valid(pool):_drop_views()
			return
	if not available:
		if not _suspended:suspend()
		return
	_busy=true
	if not _ensure_views():_busy=false;return
	_selection_time-=delta;_render_time-=delta
	if _suspended or _selection_time<=0:
		_count=store.statistics().active
		if _count==0:_drop_views();_busy=false;return
		status=pool.select(focus,interest_radius,4096);_selection_time=0.2;_suspended=false
	pool.settle(delta,readiness)
	if _render_time<=0:
		if is_instance_valid(renderer):renderer.refresh(focus,interest_radius+16.0,4096)
		_render_time=0.1
		if store.get_spatial_revision()!=_last_spatial:_publish()
	if is_instance_valid(renderer):renderer.refresh_positions()
	_busy=false
func set_navigation_admission(admission:Callable)->void:
	if is_instance_valid(pool):pool.enable_navigation(admission)
func invalidate_navigation(bounds:AABB=AABB())->void:
	if is_instance_valid(pool):pool.invalidate_navigation(bounds)
func suspend()->void:
	if is_instance_valid(pool):pool.select(Vector3(NAN,0,0),0,1)
	if is_instance_valid(renderer):renderer.refresh(Vector3(NAN,0,0),0,1)
	_suspended=true;_selection_time=0;_render_time=0;status={}
func _drop_views()->void:
	if is_instance_valid(renderer):renderer.free()
	if is_instance_valid(pool):pool.free()
	renderer=null;pool=null;_suspended=true;_selection_time=0;_render_time=0;status={}
func close()->void:
	if _closed:return
	var owner:Node3D=_root.get_ref() if _root!=null else null
	if owner!=null:owner.unregister_population(self)
	_closed=true;_drop_views();_root=null;_mesh=null;store=null;orders=null
