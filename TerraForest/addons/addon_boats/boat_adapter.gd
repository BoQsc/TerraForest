# SPDX-License-Identifier: 0BSD
extends "res://addons/tf_vehicles/vehicle_adapter.gd"
const Body = preload("boat_body.gd")
const State = preload("boat_state.gd")
var _camera_heading := 0.0
var _camera_height := 0.0
var _last_view := -1
func seat_count()->int:return 2
func accepts(body: Node) -> bool: return body is Body
func install(body: RigidBody3D, queries: RefCounted) -> bool: return body.bind_world_queries(queries)
func controls(body: RigidBody3D, enabled: bool) -> void: body.set_controls_enabled(enabled)
func requested_spawn_pose(pose: Transform3D, queries: RefCounted) -> Transform3D:
	# The shared ground picker can land on the lake bed. Use only a connected
	# column above that support, preserving dry and unavailable candidates.
	var probe := pose.origin-Vector3.UP*.48
	var depth: float = queries.water_depth(probe)
	if not is_finite(depth) or depth<=0: return pose
	var surface := probe+Vector3.UP*(depth+.04)
	if queries.collision_ready(Body.hull_bounds(surface)): pose.origin=surface
	return pose
func restore_parked(body: RigidBody3D, pose: Transform3D) -> void:
	super.restore_parked(body,pose); body.set_drive(0,0); body.reset_motion(pose)
	_last_view=-1
func can_park(body: RigidBody3D, _frame: int) -> bool:
	return not body.waiting and body.linear_velocity.length()<.15 and body.angular_velocity.length()<.1
func bounds(body: RigidBody3D) -> AABB: return Body.hull_bounds(body.global_position)
func capture_state(body: RigidBody3D) -> PackedByteArray: return State.encode(body.paint,body.boat_name)
func restore_state(body: RigidBody3D, data: PackedByteArray) -> bool:
	var state := State.decode(data)
	if not state.ok: return false
	body.boat_name=state.name
	return body.set_paint(state.paint)
func camera_update(body: RigidBody3D, camera: Camera3D, delta: float) -> void:
	# Follow heading independently of pitch and roll. A fresh boarding or
	# teleport has no previous view to ease from.
	var frame := Engine.get_process_frames()
	var bow := body.global_basis.z
	var heading := atan2(bow.x,bow.z)
	var center := body.global_position
	if _last_view<0 or frame-_last_view>2 or absf(center.y-_camera_height)>2.0:
		_camera_heading=heading
		_camera_height=center.y
	else:
		_camera_heading=lerp_angle(_camera_heading,heading,1.0-exp(-9.0*delta))
		_camera_height=lerpf(_camera_height,center.y,1.0-exp(-5.0*delta))
	_last_view=frame
	var forward := Vector3(sin(_camera_heading),0,cos(_camera_heading))
	center.y=_camera_height
	camera.global_position=center-forward*4.65+Vector3.UP*2.55
	camera.look_at(center+forward*1.1+Vector3.UP*.35,Vector3.UP)
func status_text(body: RigidBody3D) -> String:
	return "Waiting for water/collision" if body.waiting else "%s · W row · S brake / reverse · A/D steer · E exit" % body.boat_name
