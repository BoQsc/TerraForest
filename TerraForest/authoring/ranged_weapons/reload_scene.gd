# SPDX-License-Identifier: 0BSD
# Attach only to the trial scene. The source player keeps its firing clip.
extends Node3D

@export var automatic:=false
var take=preload("reload_action.gd").new()

func _enter_tree()->void:
	get_node("AnimationPlayer").autoplay=""

func _ready()->void:
	if not take.build(self,automatic):
		push_error("Reload could not bind to this grip.")
