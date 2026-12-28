# SPDX-License-Identifier: 0BSD
# Local scripted pair, independent of the original encounter.
extends "study.gd"

const Impact = preload("impact_score.gd")
@export var pursuit := false

func _ready() -> void:
	super()
	if actor != null:
		motion = preload("struggle.gd").new(actor)
		play_at(0.)

func _physics_process(dt:float) -> void:
	if clock >= Impact.LENGTH:
		clock = 0.
		pursuit = not pursuit
	play_at(minf(clock+dt,Impact.LENGTH))

func play_at(t:float) -> void:
	clock = t
	motion.perform(clock,pursuit,Impact.distance(clock,pursuit))
	Impact.lens(clock,pursuit,camera,actor)
