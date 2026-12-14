# SPDX-License-Identifier: 0BSD
extends "res://addons/tf_vehicles/vehicle_adapter.gd"
const Body = preload("boat_body.gd")
const State = preload("boat_state.gd")
func seat_count()->int:return 2
func accepts(body: Node) -> bool: return body is Body
func install(body: RigidBody3D, queries: RefCounted) -> bool: return body.bind_world_queries(queries)
func controls(body: RigidBody3D, enabled: bool) -> void: body.set_controls_enabled(enabled)
func restore_parked(body: RigidBody3D, pose: Transform3D) -> void:
	super.restore_parked(body,pose); body.set_drive(0,0); body.reset_motion(pose)
func can_park(body: RigidBody3D, _frame: int) -> bool:
	return not body.waiting and body.linear_velocity.length()<.15 and body.angular_velocity.length()<.1
func bounds(body: RigidBody3D) -> AABB: return AABB(body.global_position-Vector3(2,1,2.5),Vector3(4,2,5))
func capture_state(body: RigidBody3D) -> PackedByteArray: return State.encode(body.paint,body.boat_name)
func restore_state(body: RigidBody3D, data: PackedByteArray) -> bool:
	var state := State.decode(data)
	if not state.ok: return false
	body.boat_name=state.name
	return body.set_paint(state.paint)
func camera_update(body: RigidBody3D, camera: Camera3D, _delta: float) -> void:
	camera.global_position=body.global_position-body.global_basis.z*6+Vector3.UP*3
	camera.look_at(body.global_position+Vector3.UP*.4,Vector3.UP)
func status_text(body: RigidBody3D) -> String:
	return "Waiting for water/collision" if body.waiting else "%s · W/S paddle · A/D steer · E exit" % body.boat_name
