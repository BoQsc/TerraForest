extends "res://addons/tf_vehicles/vehicle_adapter.gd"

var follow: RefCounted
const ParkedPrototype=preload("res://addons/tf_ranger/parked_prototype_cache.gd")
var _parked_visuals := true

func use_collision_only() -> void:
	_parked_visuals = false

func prepare_resources() -> void:
	if _parked_visuals:
		ParkedPrototype.request()

func preparation_ready() -> bool:
	return not _parked_visuals or ParkedPrototype.ready()

func finish_resources() -> void:
	if _parked_visuals:
		ParkedPrototype.finish()
func seat_count()->int:return 2

func parked_render_parts(_body: RigidBody3D, original: Array) -> Array:
	return ParkedPrototype.parts(original)

func accepts(body: Node) -> bool:
	return super.accepts(body) and body.has_method("bind_world_queries") and body.has_method("set_controls_enabled")

func install(body: RigidBody3D, queries: RefCounted) -> bool:
	if not body.bind_world_queries(queries): return false
	for wheel in body.wheel_rays:
		wheel.collision_mask = 7
		wheel.add_exception(body)
	follow = ClassDB.instantiate("NativeVehicleCamera")
	return true

func controls(body: RigidBody3D, enabled: bool) -> void:
	body.set_controls_enabled(enabled)

func restore_parked(body: RigidBody3D, pose: Transform3D) -> void:
	body.restore_parked(pose)

func can_park(body: RigidBody3D, frame: int) -> bool:
	return not body.freeze and body.contact_physics_frame == frame and body.loaded_wheels >= 2 and body._has_drive_support() and body.linear_velocity.length() < .15 and body.angular_velocity.length() < .1

func bounds(body: RigidBody3D) -> AABB:
	return body.driving_policy.travel_bounds(body.global_position, Vector3.ZERO, 1.0 / 120.0)

func camera_update(body: RigidBody3D, camera: Camera3D, delta: float) -> void:
	follow.update(body, camera, delta)

# Only the host simulates suspension and steering. Sample the four visible
# spring heights and the two front steering angles alongside the body pose.
func wheel_pose(body:RigidBody3D)->PackedByteArray:
	var pose:=PackedByteArray()
	pose.resize(12)
	for i in 4:pose.encode_half(i*2,body.wheel_steer_pivots[i].position.y)
	for i in 2:pose.encode_half(8+i*2,body.wheel_steer_pivots[i].rotation.y)
	return pose

func present_wheels(body:RigidBody3D,previous:Transform3D,pose:PackedByteArray,weight:float)->void:
	# Signed travel of each hub avoids phase wrap at high speeds and stops
	# with the interpolated chassis, including on packet gaps and reversals.
	var current:=body.global_transform
	var apply_pose:=pose.size()==12
	if apply_pose:
		for i in 6:
			var value:=pose.decode_half(i*2)
			if not is_finite(value) or absf(value)>2.0:apply_pose=false;break
	for i in 4:
		var pivot:Node3D=body.wheel_steer_pivots[i]
		if apply_pose:
			pivot.position.y=lerpf(pivot.position.y,pose.decode_half(i*2),weight)
			if i<2:pivot.rotation.y=lerp_angle(pivot.rotation.y,pose.decode_half(8+i*2),weight)
		var hub:Vector3=body.to_local(pivot.global_position)
		var travel:Vector3=current*hub-previous*hub
		var spin:Node3D=body.wheel_spin_pivots[i]
		spin.rotation.x=wrapf(spin.rotation.x+travel.dot(pivot.global_basis.z.normalized())/body.WHEEL_RADIUS,-PI,PI)

func physics_rate() -> int:
	return 120

func status_text(body: RigidBody3D) -> String:
	return "Waiting for terrain/building collision…" if body.streaming.waiting else super.status_text(body)
