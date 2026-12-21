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

func update_camera(_host:Node,_game:Node,_delta:float)->void: pass
func present_equipment(_host:Node,_game:Node,_delta:float,_fov_locked:bool)->void: pass
