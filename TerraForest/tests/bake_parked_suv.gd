# SPDX-License-Identifier: 0BSD
extends "res://tools/bake_vehicle_prototype.gd"

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if "--temporary" not in args:
		quit(2)
		return
	super._initialize()
