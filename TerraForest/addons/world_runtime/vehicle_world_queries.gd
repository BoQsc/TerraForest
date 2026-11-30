# SPDX-License-Identifier: 0BSD
extends "res://addons/tf_runtime/api/world_queries.gd"
## Composition adapter for the existing native-backed world providers. Scalar
## physics queries allocate no batch or result. Batch revisions identify a host
## observation frame, not a replacement for each domain's transaction revision.
var _terrain: Node
var _structures: Node
var _vegetation: Node
var _structures_required := false
var _vegetation_required := false
var _valid := false
var _focus_available := false
var _require_collision := false
var _process_frame := -1
var _physics_frame := -1

func _init(terrain: Node, structures: Node = null, vegetation: Node = null) -> void:
	_terrain = terrain; _structures = structures; _vegetation = vegetation
	_structures_required = structures != null; _vegetation_required = vegetation != null
	_valid = is_instance_valid(terrain) and terrain.has_method("is_collision_region_ready")
	_valid = _valid and (not _structures_required or structures.has_method("is_collision_region_ready")) and (not _vegetation_required or vegetation.has_method("is_collision_region_ready"))
	_focus_available = is_instance_valid(terrain) and "focus" in terrain and "travel_velocity" in terrain
	_require_collision = is_instance_valid(terrain) and "require_collision" in terrain
	if is_instance_valid(terrain) and terrain.has_signal("reload_started"):
		terrain.connect("reload_started", _reset_collision)


func collision_ready(bounds: AABB) -> bool:
	return valid_bounds(bounds) and _ready(bounds)

func _observe_revision() -> void:
	var process_frame := Engine.get_process_frames()
	var physics_frame := Engine.get_physics_frames()
	if process_frame != _process_frame or physics_frame != _physics_frame:
		_process_frame = process_frame; _physics_frame = physics_frame; revision += 1

func collision(bounds: Array[AABB], expected_revision: int = -1) -> Dictionary:
	_observe_revision()
	var result := super.collision(bounds, expected_revision)
	result["revision_scope"] = "readiness_frame"
	return result

func _available() -> bool:
	return _valid and is_instance_valid(_terrain) and (not _structures_required or is_instance_valid(_structures)) and (not _vegetation_required or is_instance_valid(_vegetation))

func _ready(bounds: AABB) -> bool:
	return _available() and _terrain.is_collision_region_ready(bounds) and (not _structures_required or _structures.is_collision_region_ready(bounds)) and (not _vegetation_required or _vegetation.is_collision_region_ready(bounds))

func _collision(bounds: Array[AABB]) -> PackedByteArray:
	if not _available(): return PackedByteArray()
	var ready := PackedByteArray(); ready.resize(bounds.size())
	for index: int in bounds.size(): ready[index] = int(_ready(bounds[index]))
	return ready

func request_collision(position: Vector3, velocity: Vector3) -> bool:
	if not _focus_available or not is_instance_valid(_terrain) or not position.is_finite() or not velocity.is_finite(): return false
	_terrain.focus = position
	if _require_collision: _terrain.require_collision = true
	_terrain.travel_velocity = velocity
	return true

func _reset_collision() -> void:
	revision += 1
	collision_reset.emit()

var _physics: World3D

## Composition explicitly supplies the owning world resource. Null releases it.
## Retaining this query intentionally retains that space until release/teardown.
func bind_physics(world: World3D) -> bool:
	_physics = world
	return true

func raycast(from: Vector3, to: Vector3, mask: int = 0xffffffff, excluded: Array = [], expected_revision: int = -1) -> Dictionary:
	_observe_revision()
	var result := super.raycast(from,to,mask,excluded,expected_revision)
	result["revision_scope"] = "world_observation_frame"
	return result

func _raycast(from: Vector3, to: Vector3, mask: int, excluded: Array[RID]) -> Variant:
	if _physics == null: return null
	var space := _physics.direct_space_state
	if space == null: return null
	return space.intersect_ray(PhysicsRayQueryParameters3D.create(from,to,mask,excluded))

func capsule_overlap(center: Vector3, radius: float, height: float, mask: int = 0xffffffff, excluded: Array = [], expected_revision: int = -1) -> Dictionary:
	_observe_revision()
	var result := super.capsule_overlap(center,radius,height,mask,excluded,expected_revision)
	result["revision_scope"] = "world_observation_frame"
	return result

func _capsule_overlap(center: Vector3, radius: float, height: float, mask: int, excluded: Array[RID]) -> Variant:
	if _physics == null: return null
	var space := _physics.direct_space_state
	if space == null: return null
	var shape := CapsuleShape3D.new(); shape.radius = radius; shape.height = height
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape; query.transform = Transform3D(Basis.IDENTITY,center)
	query.collision_mask = mask; query.exclude = excluded
	return space.intersect_shape(query,1)

var _water_source: RefCounted
var _water_bounds: AABB
var _water_surface_limit := 5.0

## Host composition owns this source reference. Null releases it. The default
## surface reach matches the existing five-metre native provider; alternate
## providers may declare a different bounded reach without changing the API.
func bind_water(source: RefCounted, bounds: AABB = AABB(), surface_limit: float = 5.0) -> bool:
	if source == null:
		_water_source = null; _water_bounds = AABB(); return true
	if not bounds.position.is_finite() or not bounds.size.is_finite() or not bounds.end.is_finite() or bounds.size.x <= 0.0 or bounds.size.y <= 0.0 or bounds.size.z <= 0.0: return false
	if not is_finite(surface_limit) or surface_limit <= 0.0 or surface_limit > MAX_EXTENT: return false
	if source == _water_source and bounds == _water_bounds and surface_limit == _water_surface_limit: return true
	for method: StringName in [&"query_revision",&"depth_at",&"raycast_surface",&"has_deferred_overlap"]:
		if not source.has_method(method): return false
	_water_source = source; _water_bounds = bounds; _water_surface_limit = surface_limit
	return true

func _water_samples(points: PackedVector3Array, expected_revision: Dictionary) -> Variant:
	if _water_source == null: return _water_unavailable("unavailable")
	var observed: Variant = _water_source.query_revision()
	if not valid_water_revision(observed): return _water_unavailable("invalid_revision")
	if not expected_revision.is_empty() and expected_revision != observed: return _water_unavailable("stale_water_revision")
	var depths := PackedFloat64Array(); depths.resize(points.size())
	for index in points.size():
		var value := _water_depth(points[index])
		if not is_finite(value) or value < 0.0: return _water_unavailable("unavailable")
		depths[index] = value
	if observed != _water_source.query_revision(): return _water_unavailable("changed_water_revision")
	return {"ok":true,"revision":observed,"depths":depths}

# Water's declared coordinate domain includes its maximum boundary, matching
# existing headless v1 queries. Geometry AABB.has_point has different end rules.
func _water_contains(point: Vector3) -> bool:
	return point.is_finite() and point == point.clamp(_water_bounds.position,_water_bounds.end)

func _water_depth(point: Vector3) -> float:
	if _water_source == null or not _water_contains(point): return NAN
	if _water_source.has_deferred_overlap(AABB(point-Vector3.ONE*0.5,Vector3.ONE)): return NAN
	var value: Variant = _water_source.depth_at(point)
	if not (value is float or value is int) or not is_finite(float(value)) or value < 0: return NAN
	# The native depth follows contiguous wet cells upwards. Unknown data at
	# its terminal surface must not silently truncate that observed column.
	if value > 0.0:
		var top := point+Vector3.UP*float(value)
		if not top.is_finite() or _water_source.has_deferred_overlap(AABB(top-Vector3.ONE*0.5,Vector3(1,1.5,1))): return NAN
	return float(value)

func _water_surface(from: Vector3, to: Vector3, expected_revision: Dictionary) -> Variant:
	if _water_source == null or not _water_contains(from) or not _water_contains(to): return _water_unavailable("unavailable")
	if from.distance_squared_to(to) > _water_surface_limit*_water_surface_limit: return _water_unavailable("surface_range")
	var observed: Variant = _water_source.query_revision()
	if not valid_water_revision(observed): return _water_unavailable("invalid_revision")
	if not expected_revision.is_empty() and expected_revision != observed: return _water_unavailable("stale_water_revision")
	var footprint := AABB(from,(to-from)).abs().grow(0.5)
	if _water_source.has_deferred_overlap(footprint): return _water_unavailable("unavailable")
	var surface: Variant = _water_source.raycast_surface(from,to)
	if observed != _water_source.query_revision(): return _water_unavailable("changed_water_revision")
	return {"ok":true,"revision":observed,"surface":surface}
