extends Node3D
## Terrain-independent renderer with optional native nearby trunk collision.
signal initialization_failed(message: String)
const Renderer = preload("res://addons/vegetation/forest.gd")
const Assets = preload("res://addons/vegetation/assets.gd")
# Construction and the native trunk proxy must reserve the same solid volume.
# A canopy/wind render bound is not an obstruction: using it here erases nearby
# trees when a single brick is placed underneath their overhanging branches.
const TRUNK_BOUNDS := AABB(Vector3(-0.35, 0, -0.35), Vector3(0.7, 8, 0.7))
@export var camera: Camera3D
var collision_camera: Camera3D
## Select before initialization. Canonical native trunk poses remain the same;
## an authority needs no forest mesh, texture arrays, camera or render tick.
var collision_only:=false
var _collision_owners:Dictionary={}
var _collision_count:=0
var coverage_bounds:=AABB()
var visual_distance_override:=0.0
func set_visual_distance(distance:float)->void:
	visual_distance_override=distance
	if not ready_to_render:return
	renderer.set_draw_distance(distance if distance>0 else draw_distance)
@export_range(64.0, 6000.0, 16.0) var draw_distance: float = 576.0
@export_range(0.0, 256.0, 8.0) var shadow_distance: float = 128.0
@export_range(0.0, 2.0, 0.05) var wind_strength: float = 0.3
@export var sun_direction := Vector3(-0.35, 0.75, 0.55).normalized()
@export_range(64, 65536, 64) var root_limit: int = 16384
var renderer = Renderer.new()
var assets = Assets.new()
var ready_to_render: bool = false
var _clock: float = 0.0
var trunk_collision: Node3D
var falling_trees:Node3D
var _collision_sync_ok:=true
func enable_trunk_collision() -> bool:
	if trunk_collision!=null: return true
	if not ClassDB.class_exists("NativeStaticBatch") or not renderer.roots.is_empty(): return false
	trunk_collision=ClassDB.instantiate("NativeStaticBatch")
	var proxy:=BoxMesh.new()
	if not trunk_collision.configure_asset("vegetation/trunk_proxy/v1",proxy) or not trunk_collision.configure_collision_only() or not trunk_collision.configure_collision(TRUNK_BOUNDS,96,256,16):
		trunk_collision.free();trunk_collision=null;return false
	add_child(trunk_collision)
	return true
func is_collision_region_ready(bounds: AABB) -> bool:
	return _collision_sync_ok and (trunk_collision==null or trunk_collision.is_collision_region_ready(bounds))

func _init() -> void:
	# Parent owns the renderer even if the facade is freed before entering a tree.
	renderer.name = "CellRenderer"
	add_child(renderer)

func _ready() -> void:
	set_process(false)

func initialize(prepared_assets:RefCounted=null) -> Error:
	if ready_to_render:
		return ERR_ALREADY_IN_USE
	if transform != Transform3D.IDENTITY or (is_inside_tree() and global_transform != Transform3D.IDENTITY):
		return ERR_INVALID_PARAMETER
	if collision_only:
		if not enable_trunk_collision():return ERR_CANT_CREATE
		ready_to_render=true;set_process(false);return OK
	assets = prepared_assets if prepared_assets!=null else Assets.new()
	if prepared_assets==null and not assets.build():
		initialization_failed.emit("Vegetation geometry or view data could not be loaded")
		return ERR_FILE_CORRUPT
	renderer.setup(assets.meshes, visual_distance_override if visual_distance_override>0 else draw_distance)
	if not ClassDB.class_exists("NativeTreeFall"):GDExtensionManager.load_extension("res://addons/vegetation_runtime/vegetation_runtime.gdextension")
	falling_trees=ClassDB.instantiate("NativeTreeFall");add_child(falling_trees)
	if not falling_trees.configure(assets.meshes[0]):return ERR_CANT_CREATE
	assets.release_upload_geometry()
	renderer.shadow_reach = shadow_distance
	ready_to_render = true
	set_process(true)
	return OK

func upsert_chunk(key: String, ids: PackedInt64Array, transforms: Array[Transform3D]) -> bool:
	if not ready_to_render:
		return false
	if collision_only:
		var previous:PackedInt64Array=_collision_owners.get(key,PackedInt64Array())
		if trunk_collision==null or _collision_count-previous.size()+ids.size()>root_limit or not trunk_collision.upsert_transforms(ids,transforms):return false
		var retired:=PackedInt64Array()
		for identity:int in previous:
			# Harvest already retires its native trunk before the owner republishes.
			# Keep reservation counts until here, but delete only live placements.
			if not ids.has(identity) and has_root(identity):retired.append(identity)
		if not retired.is_empty() and not trunk_collision.remove_instances(retired):_collision_sync_ok=false;return false
		_collision_owners[key]=ids;_collision_count+=ids.size()-previous.size();return true
	var old_size: int = 0
	for id in renderer.owners.get(key, PackedInt64Array()):
		if renderer.roots.has(id):
			old_size += 1
	if renderer.roots.size() - old_size + ids.size() > root_limit:
		return false
	var previous:=PackedInt64Array()
	for id in renderer.owners.get(key,PackedInt64Array()):
		if renderer.roots.has(id): previous.append(id)
	if trunk_collision!=null:
		for id in ids:
			if id<=0: return false
	if not renderer.upsert_chunk(key, ids, transforms): return false
	if trunk_collision!=null:
		if not trunk_collision.upsert_transforms(ids,transforms): _collision_sync_ok=false;return false
		var removed:=PackedInt64Array()
		for id in previous:
			if not ids.has(id): removed.append(id)
		if not removed.is_empty() and not trunk_collision.remove_instances(removed): _collision_sync_ok=false;return false
	return true

func remove_chunk(key: String) -> void:
	if collision_only:
		var ids:PackedInt64Array=_collision_owners.get(key,PackedInt64Array())
		var live:=PackedInt64Array()
		for identity:int in ids:
			if has_root(identity):live.append(identity)
		if not live.is_empty() and not trunk_collision.remove_instances(live):_collision_sync_ok=false;return
		_collision_count-=ids.size();_collision_owners.erase(key);return
	if trunk_collision!=null:
		var ids:=PackedInt64Array()
		for id in renderer.owners.get(key,PackedInt64Array()):
			if renderer.roots.has(id): ids.append(id)
		if not ids.is_empty() and not trunk_collision.remove_instances(ids): _collision_sync_ok=false
	renderer.remove_chunk(key)

func placement_bounds() -> AABB:
	# Reserve solid wood, not empty space beneath the crown. Rendering retains
	# its independent, wind-safe cell bounds in forest.gd.
	return TRUNK_BOUNDS if ready_to_render else AABB()

func has_root(id:int)->bool:
	return not trunk_collision.get_instance(id).is_empty() if collision_only and trunk_collision!=null else renderer.roots.has(id)

func remove_root(id: int) -> bool:
	if collision_only:
		# Keep owner reservation counts until its next canonical publication;
		# the native store immediately retires both the placement and collision.
		return trunk_collision!=null and has_root(id) and trunk_collision.remove_instances(PackedInt64Array([id]))
	if not renderer.roots.has(id): return false
	if trunk_collision!=null and not trunk_collision.remove_instances(PackedInt64Array([id])): return false
	renderer.remove_root(id)
	return true

func topple(pose:Transform3D,direction:Vector3,id:int)->void:
	if falling_trees!=null:falling_trees.start(pose,direction,float(posmod(id*48271,2147483647))/2147483647.0)

func remove_roots_in_bounds(bounds: AABB) -> int:
	# Spatial lookup touches only intersecting render cells. Surviving roots keep
	# their current LOD/fade state and owner, avoiding cell-wide disappearance.
	if not bounds.position.is_finite() or not bounds.size.is_finite() or bounds.size.x < 0.0 or bounds.size.y < 0.0 or bounds.size.z < 0.0:
		return 0
	var removed: int = 0
	# Walk resident cells, not the area of arbitrary caller-provided bounds.
	for cell in renderer.cells.values():
		var origin: Vector3 = cell["origin"]
		if origin.x > bounds.end.x or origin.z > bounds.end.z or origin.x + Renderer.CELL < bounds.position.x or origin.z + Renderer.CELL < bounds.position.z:
			continue
		for id in cell["rows"].keys():
			if bounds.has_point((renderer.roots[id]["t"] as Transform3D).origin):
				if trunk_collision!=null and not trunk_collision.remove_instances(PackedInt64Array([id])): _collision_sync_ok=false
				renderer.remove_root(id)
				removed += 1
	return removed

func clear() -> void:
	if collision_only:
		if trunk_collision!=null:trunk_collision.clear_instances()
		_collision_owners.clear();_collision_count=0;return
	if falling_trees!=null:falling_trees.clear()
	for key in renderer.owners.keys():
		remove_chunk(key)
	# Flush even without a camera so unloaded GPU batches do not remain visible.
	renderer._clear_events()
	renderer._flush()
	renderer.max_scale = 1.0

func statistics() -> Dictionary:
	if collision_only:return {"trees":_collision_count,"owners":_collision_owners.size(),"collision_only":true,"resident_cells":0,"event_heap":0}
	var result: Dictionary = renderer.stats.duplicate()
	result["resident_cells"] = renderer.cells.size()
	result["owners"] = renderer.owners.size()
	result["event_heap"] = renderer._heap_id.size()
	return result

var last_process_us:int=0
func _process(delta: float) -> void:
	var measured_begin:=Time.get_ticks_usec()
	_measured_step(delta)
	last_process_us=Time.get_ticks_usec()-measured_begin

func _measured_step(delta:float)->void:
	if not ready_to_render or not is_instance_valid(camera):
		return
	if coverage_bounds.size!=Vector3.ZERO:
		var base_range:float=visual_distance_override if visual_distance_override>0 else draw_distance
		var required_range:float=(camera.global_position.distance_to(coverage_bounds.get_center())+coverage_bounds.size.length()*.5+32.0)/.93
		renderer.set_draw_distance(base_range if required_range<=base_range else ceilf(required_range/512.0)*512.0)
	_clock += delta
	if falling_trees!=null:falling_trees.advance(delta,_clock)
	if trunk_collision!=null: trunk_collision.set_collision_focus(collision_camera.global_position if is_instance_valid(collision_camera) else camera.global_position)
	var height: float = camera.get_viewport().get_visible_rect().size.y
	var projection: float = height / (2.0 * tan(deg_to_rad(camera.fov) * 0.5))
	renderer.tick(camera.global_position, projection, _clock)
	assets.uniforms(camera.global_position, sun_direction, _clock, wind_strength, renderer.far_distance, wind_strength > 0.0)

func _exit_tree() -> void:
	set_process(false)
