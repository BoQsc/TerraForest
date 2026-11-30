# SPDX-License-Identifier: 0BSD
# Orchestration only: terrain and structure bounds queries run in native code.
extends RefCounted
const WorldQueries = preload("res://addons/tf_runtime/api/world_queries.gd")
var queries: WorldQueries
# API-1 binding fields remain only for published legacy callers.
var terrain: Node
var structures: Node
var structures_required:=false
var vegetation: Node
var vegetation_required:=false
# Unoccupied service cars use the host's bounded secondary residency, never the
# player's terrain focus. Ordinary player/coasting vehicles retain their policy.
var owns_focus:=true
func bind_vegetation(provider: Node) -> bool:
	if queries != null or waiting or not is_instance_valid(provider) or not provider.has_method("is_collision_region_ready"): return false
	vegetation=provider;vegetation_required=true
	return true
var waiting:=false
var _linear:=Vector3.ZERO
var _angular:=Vector3.ZERO
func restore_parked(car: RigidBody3D) -> void:
	_linear=Vector3.ZERO;_angular=Vector3.ZERO;waiting=false
	car.linear_velocity=Vector3.ZERO;car.angular_velocity=Vector3.ZERO;car.freeze=true
func discard_motion(car: RigidBody3D) -> void:
	_linear=Vector3.ZERO;_angular=Vector3.ZERO
	car.linear_velocity=Vector3.ZERO;car.angular_velocity=Vector3.ZERO
	# Retain ownership of an existing hold; otherwise acquire a zero-speed hold
	# until the next readiness check. External freezes remain externally owned.
	_hold(car)
func update(car: RigidBody3D,policy: RefCounted,delta: float) -> bool:
	if queries == null and not is_instance_valid(terrain):
		# Loss of the bound world must not silently disable the readiness guard.
		_hold(car)
		return false
	var velocity: Vector3=_linear if waiting else car.linear_velocity
	if queries != null:
		if owns_focus and not queries.request_collision(car.global_position,velocity):
			_hold(car); return false
	elif owns_focus:
		terrain.focus=car.global_position
		terrain.require_collision=true
		terrain.travel_velocity=velocity
	var bounds: AABB=policy.travel_bounds(car.global_position,velocity,delta)
	var ready: bool=queries.collision_ready(bounds) if queries != null else terrain.is_collision_region_ready(bounds)
	if queries == null and structures_required:
		ready=ready and is_instance_valid(structures) and structures.is_collision_region_ready(bounds)
	if queries == null and vegetation_required: ready=ready and is_instance_valid(vegetation) and vegetation.is_collision_region_ready(bounds)
	if not ready:
		_hold(car)
		return false
	if waiting:
		car.freeze=false
		car.linear_velocity=_linear;car.angular_velocity=_angular
		waiting=false
	return true
func _hold(car: RigidBody3D) -> void:
	if waiting or car.freeze: return
	_linear=car.linear_velocity;_angular=car.angular_velocity
	car.freeze=true
	waiting=true
