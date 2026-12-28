# SPDX-License-Identifier: 0BSD
# Standalone turntable. No saved selection, player, encounter or movement controller.
extends Node3D

const Infected = preload("infected_a.gd")
const Shamble = preload("shamble.gd")
const Score = preload("encounter.gd")
@export var show_encounter := false
var actor:Skeleton3D
var motion:Shamble
var camera := Camera3D.new()
var clock := 0.

func _ready() -> void:
	var source := Infected.new()
	if source.build(): actor = source.instantiate_actor()
	source.free()
	if actor == null:
		push_error("Cannot dress infected civilian on Humanoid57")
		set_physics_process(false)
		return
	add_child(actor)
	motion = preload("actions.gd").new(actor) if show_encounter else Shamble.new(actor)
	light_stage(self, camera)
	motion.advance(0., Vector3.ZERO, 0., false, 0)
	motion.sample(1.)

func _physics_process(dt:float) -> void:
	if show_encounter:
		if clock >= Score.LENGTH:
			clock = 0.
			motion.advance(0.,Vector3.ZERO,0.,false,1)
		clock = minf(clock+dt,Score.LENGTH)
		Score.frame(clock,actor,motion,dt)
		Score.lens(clock,camera,actor)
		return
	clock = fposmod(clock + dt, 10.)
	var speed := 0. if clock < 2. else .70
	motion.advance(dt, Vector3.FORWARD * speed, 0., false, 0)
	motion.sample(1.)
	# Keep the body at the origin and examine it from either side.
	var yaw := .83*sin(TAU*clock/10.)
	camera.position = Vector3(0, 1.09, -3.86).rotated(Vector3.UP, yaw)
	camera.look_at(Vector3(0, .90, 0))

static func light_stage(parent:Node, lens:Camera3D) -> void:
	parent.add_child(lens)
	lens.environment = Environment.new()
	lens.environment.background_mode = Environment.BG_COLOR
	lens.environment.background_color = Color("546476")
	lens.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	lens.environment.ambient_light_color = Color("c2d3e4")
	lens.environment.ambient_light_energy = .56
	lens.fov = 29.
	lens.position = Vector3(.35, 1.09, -3.86)
	lens.look_at(Vector3(0, .90, 0))
	for data in [Vector3(-37, 145, 1.35), Vector3(-28, -32, 1.65)]:
		var light := DirectionalLight3D.new()
		light.rotation_degrees = Vector3(data.x, data.y, 0)
		light.light_energy = data.z
		light.light_color = Color("ffe6cc") if data.y > 0 else Color("b2d8ff")
		parent.add_child(light)
