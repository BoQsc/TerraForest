# SPDX-License-Identifier: 0BSD
extends RefCounted
## A host implements bounded queries; consumers never need its concrete scene.
## A host defines its revision scope (publication or observation frame). Results
## describe one synchronous observation, not a promise of future readiness.
const MAX_BATCH := 64
const MAX_EXTENT := 4096.0
var revision := 0

func collision(bounds: Array[AABB], expected_revision: int = -1) -> Dictionary:
	if bounds.size() > MAX_BATCH: return _unavailable("batch_limit")
	for box: AABB in bounds:
		if not valid_bounds(box):
			return _unavailable("invalid_bounds")
	if expected_revision >= 0 and expected_revision != revision: return _unavailable("stale_revision")
	var observed := revision
	var ready := _collision(bounds)
	if observed != revision: return _unavailable("changed_revision")
	if ready.size() != bounds.size(): return _unavailable("unavailable")
	for value: int in ready:
		if value > 1: return _unavailable("invalid_response")
	return {"ok": true, "revision": observed, "ready": ready}

## Return one 0/1 readiness value per bound, or no values when unavailable.
## Implementations retain native spatial work and must not yield mid-query.
func _collision(_bounds: Array[AABB]) -> PackedByteArray:
	return PackedByteArray()

func _unavailable(reason: String) -> Dictionary:
	return {"ok": false, "reason": reason, "revision": revision, "ready": PackedByteArray()}

## Scalar hot path: a host overrides this without allocating batch/result data.
func collision_ready(_bounds: AABB) -> bool:
	return false

static func valid_bounds(box: AABB) -> bool:
	return box.position.is_finite() and box.size.is_finite() and box.end.is_finite() and box.size.x >= 0 and box.size.y >= 0 and box.size.z >= 0 and box.size.x <= MAX_EXTENT and box.size.y <= MAX_EXTENT and box.size.z <= MAX_EXTENT

## Host reset invalidates held motion. A host forwards its actual reload boundary.
signal collision_reset()

## Request primary collision residency; acceptance is not collision readiness.
## Trusted local simulation only. The host owns focus policy and scheduling;
## secondary bodies query their separately admitted region without this request.
func request_collision(_position: Vector3, _velocity: Vector3) -> bool:
	return false

const MAX_RAY_EXCLUSIONS := 32

## Trusted local physics query. Native collider objects/RIDs stay local; a
## transport must translate them to authoritative IDs. A miss is distinct from
## an unavailable provider. Host revisions describe one synchronous observation.
func raycast(from: Vector3, to: Vector3, mask: int = 0xffffffff, excluded: Array = [], expected_revision: int = -1) -> Dictionary:
	if not from.is_finite() or not to.is_finite() or from.distance_squared_to(to) > MAX_EXTENT * MAX_EXTENT: return _ray_unavailable("invalid_segment")
	if mask < 0 or mask > 0xffffffff or excluded.size() > MAX_RAY_EXCLUSIONS: return _ray_unavailable("query_limit")
	for handle: Variant in excluded:
		if not handle is RID or not handle.is_valid(): return _ray_unavailable("invalid_exclusion")
	if expected_revision >= 0 and expected_revision != revision: return _ray_unavailable("stale_revision")
	var observed := revision
	var handles: Array[RID] = []; handles.assign(excluded)
	var hit: Variant = _raycast(from,to,mask,handles)
	if observed != revision: return _ray_unavailable("changed_revision")
	if not hit is Dictionary: return _ray_unavailable("unavailable")
	if not hit.is_empty():
		if not hit.get("position") is Vector3 or not hit.get("normal") is Vector3: return _ray_unavailable("invalid_response")
		if not hit.position.is_finite() or not hit.normal.is_finite(): return _ray_unavailable("invalid_response")
	return {"ok":true,"revision":observed,"hit":hit}

## Return the native hit dictionary, an empty dictionary for a clear segment,
## or null when no physics provider is available. Implementations must not yield.
func _raycast(_from: Vector3, _to: Vector3, _mask: int, _excluded: Array[RID]) -> Variant:
	return null

func _ray_unavailable(reason: String) -> Dictionary:
	return {"ok":false,"reason":reason,"revision":revision,"hit":{}}

## Upright capsule occupancy, with the native default margins and one blocker.
## Centre is the capsule centre, not an actor's feet. A clear result is distinct
## from unavailable physics. Local blocker RIDs/objects retain native meaning.
func capsule_overlap(center: Vector3, radius: float, height: float, mask: int = 0xffffffff, excluded: Array = [], expected_revision: int = -1) -> Dictionary:
	if not center.is_finite() or not is_finite(radius) or not is_finite(height): return _capsule_unavailable("invalid_capsule")
	if radius <= 0.0 or height < radius*2.0 or height > MAX_EXTENT: return _capsule_unavailable("invalid_capsule")
	if mask < 0 or mask > 0xffffffff or excluded.size() > MAX_RAY_EXCLUSIONS: return _capsule_unavailable("query_limit")
	for handle: Variant in excluded:
		if not handle is RID or not handle.is_valid(): return _capsule_unavailable("invalid_exclusion")
	if expected_revision >= 0 and expected_revision != revision: return _capsule_unavailable("stale_revision")
	var observed := revision
	var handles: Array[RID] = []; handles.assign(excluded)
	var hits: Variant = _capsule_overlap(center,radius,height,mask,handles)
	if observed != revision: return _capsule_unavailable("changed_revision")
	if not hits is Array: return _capsule_unavailable("unavailable")
	if hits.size() > 1: return _capsule_unavailable("invalid_response")
	for hit: Variant in hits:
		if not hit is Dictionary or not hit.get("rid") is RID: return _capsule_unavailable("invalid_response")
	return {"ok":true,"revision":observed,"hits":hits}

## Return up to one native blocker, an empty array for clear occupancy, or null
## when the host has no physics provider. Implementations must not yield.
func _capsule_overlap(_center: Vector3, _radius: float, _height: float, _mask: int, _excluded: Array[RID]) -> Variant:
	return null

func _capsule_unavailable(reason: String) -> Dictionary:
	return {"ok":false,"reason":reason,"revision":revision,"hits":[]}

## Native water samples use their provider's opaque revision, independently of
## the observation-frame counter used by physics/readiness. No revision fields
## are interpreted here. Successful depths retain native double precision.
func water_samples(points: PackedVector3Array, expected_revision: Dictionary = {}) -> Dictionary:
	if points.is_empty() or points.size() > MAX_BATCH: return _water_unavailable("batch_limit")
	for point: Vector3 in points:
		if not point.is_finite(): return _water_unavailable("invalid_position")
	if not expected_revision.is_empty() and not valid_water_revision(expected_revision): return _water_unavailable("invalid_revision")
	var result: Variant = _water_samples(points,expected_revision)
	if not result is Dictionary: return _water_unavailable("unavailable")
	if not result.get("ok") is bool: return _water_unavailable("invalid_response")
	if not result.get("ok",false): return _water_failed(result)
	if not valid_water_revision(result.get("revision")) or not result.get("depths") is PackedFloat64Array or result.depths.size() != points.size(): return _water_unavailable("invalid_response")
	for depth: float in result.depths:
		if not is_finite(depth) or depth < 0.0: return _water_unavailable("invalid_response")
	return {"ok":true,"revision":result.revision.duplicate(true),"depths":result.depths.duplicate()}

## Allocation-free scalar result: NaN means unavailable, zero means known dry.
## A host owns coherent simulation scheduling; revision-sensitive consumers use
## water_samples. This method never requests IO or mutates a provider.
func water_depth(point: Vector3) -> float:
	if not point.is_finite(): return NAN
	var depth := _water_depth(point)
	return depth if is_finite(depth) and depth >= 0.0 else NAN

## Returns the actual native surface-hit dictionary under `surface`, alongside
## an opaque provider revision. The host declares the provider's bounded reach.
func water_surface(from: Vector3, to: Vector3, expected_revision: Dictionary = {}) -> Dictionary:
	if not from.is_finite() or not to.is_finite() or from.distance_squared_to(to) > MAX_EXTENT*MAX_EXTENT: return _water_unavailable("invalid_segment")
	if not expected_revision.is_empty() and not valid_water_revision(expected_revision): return _water_unavailable("invalid_revision")
	var result: Variant = _water_surface(from,to,expected_revision)
	if not result is Dictionary: return _water_unavailable("unavailable")
	if not result.get("ok") is bool: return _water_unavailable("invalid_response")
	if not result.get("ok",false): return _water_failed(result)
	if not valid_water_revision(result.get("revision")) or not result.get("surface") is Dictionary: return _water_unavailable("invalid_response")
	var surface: Dictionary = result.surface
	if not surface.get("hit") is bool: return _water_unavailable("invalid_response")
	if surface.hit:
		if not surface.get("point") is Vector3 or not surface.get("normal") is Vector3: return _water_unavailable("invalid_response")
		if not surface.point.is_finite() or not surface.normal.is_finite(): return _water_unavailable("invalid_response")
	return {"ok":true,"revision":result.revision.duplicate(true),"surface":surface.duplicate(true)}

func _water_samples(_points: PackedVector3Array, _expected_revision: Dictionary) -> Variant: return null
func _water_depth(_point: Vector3) -> float: return NAN
func _water_surface(_from: Vector3, _to: Vector3, _expected_revision: Dictionary) -> Variant: return null

## Opaque identities are small scalar maps. Semantics remain at the actual
## provider; these bounds prevent live objects/recursive data entering results.
static func valid_water_revision(value: Variant) -> bool:
	if not value is Dictionary or value.is_empty() or value.size() > 16: return false
	for key: Variant in value:
		if not (key is String or key is StringName) or str(key).length() > 64: return false
		var member: Variant = value[key]
		match typeof(member):
			TYPE_INT, TYPE_BOOL: pass
			TYPE_FLOAT:
				if not is_finite(member): return false
			TYPE_STRING, TYPE_STRING_NAME:
				if str(member).length() > 128: return false
			TYPE_PACKED_BYTE_ARRAY:
				if member.size() > 128: return false
			_: return false
	return true

func _water_failed(result: Dictionary) -> Dictionary:
	var reason: Variant = result.get("reason","unavailable")
	return _water_unavailable(reason if reason is String and reason.length() <= 128 else "invalid_response")

func _water_unavailable(reason: String) -> Dictionary:
	return {"ok":false,"reason":reason,"revision":{},"depths":PackedFloat64Array(),"surface":{}}
