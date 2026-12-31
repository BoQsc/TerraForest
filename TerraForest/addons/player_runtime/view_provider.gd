# SPDX-License-Identifier: 0BSD
extends RefCounted
## A full player scene owns its model, local motor, look and camera.
## Original uses the existing equipment rig and native movement adapter.
var character_scene: PackedScene
var fov_pulse := 0.0
var optional_feel := false

func reset() -> void: pass
func shot(_aiming: bool) -> void: pass
func step(_delta: float, _velocity: Vector3, _grounded: bool, _turn_rate: float,
		_aiming: bool, _allow_sway: bool = true) -> Transform3D:
	return Transform3D.IDENTITY

# In a session the native predictor owns the eye. A mounted character
# still supplies the body, but its solo motor no longer controls a camera.
func update_camera(host:Node,game:Node,_delta:float)->void:
	var scene:Node3D=host.network_character
	if not scene:return
	var wanted:bool=host.enabled and not game.world_vehicle.driving and not game.player.has_meta("_tf_session_carrier")
	if host.active!=wanted:
		host.active=wanted
		host.arm.process_mode=Node.PROCESS_MODE_INHERIT if wanted else Node.PROCESS_MODE_DISABLED
		scene.third=wanted
		scene.presentation.valid=false
		host._bind_view(host.third_camera if wanted else game.camera)
	if wanted:
		_sync_lens(host,game)
		_update_shoulder(host,game)

func _sync_lens(host:Node,game:Node)->void:
	host.third_camera.fov=game.camera.fov
	host.third_camera.far=game.camera.far
	host.third_camera.cull_mask=game.camera.cull_mask
	if host.arm.get_hit_length()<.8:host.third_camera.cull_mask&=~(1<<19)

func _update_shoulder(host:Node,game:Node)->void:
	host.arm.spring_length=3.4
	host.arm.rotation=Vector3(-atan2(.25,3.4),atan2(.6,3.4),0)
	var eye:Vector3=game.camera.global_position
	var end:Vector3=eye-game.camera.global_basis.z*120
	var hit:Dictionary=game.structures.blocks.raycast_scene(eye,end,15|(1<<16)|(1<<18),[game.player.get_rid()])
	host.aim_point=hit.position if not hit.is_empty() else end
	if host.third_camera.global_position.distance_squared_to(host.aim_point)>.01:host.third_camera.look_at(host.aim_point,game.camera.global_basis.y)

func present_equipment(_host:Node,_game:Node,_delta:float,_fov_locked:bool)->void: pass
