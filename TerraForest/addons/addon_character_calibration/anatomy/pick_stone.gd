# SPDX-License-Identifier: 0BSD
# Disposable stone sample. Original choreography and sound effects CC0-1.0.
extends Node3D

const Attack = preload("res://addons/player_runtime/world_attack.gd")
const Woodland = preload("res://addons/world_ecosystem/woodland_mesh.gd")
const Stroke = preload("hatchet_stroke.gd")
const SITE := Vector3(-3.56,.004,4.52)
const HEALTH := 60
const SIZE := Vector3(2.85,4.9,2.95)
const CHIPS := 22
signal cue(wave:AudioStreamWAV,pitch:float)

var remaining := HEALTH
var durability:RefCounted = ClassDB.instantiate("NativeWorldDurability")
var solid := StaticBody3D.new()
var stone := MultiMesh.new()
var fragments := MultiMesh.new()
var surfaces:Array[Mesh] = []
var granite:ShaderMaterial
var age := 4.
var spot:Vector3
var normal:Vector3
var sounds:Array[AudioStreamPlayer] = []
var live := false
var rush := false
var tug := false
var warm := 0

func _ready() -> void:
	position = SITE
	var source := Woodland.build(0,false)
	granite = preload("res://addons/world_ecosystem/boulder_material.tres").duplicate()
	# Reuse the game's actual cut geometry. Drive the scaled specimen from
	# simulation time so the same fractures play in interactive and fixed ticks.
	var cutter = ClassDB.instantiate("NativeBoulderFracture")
	if not cutter.configure(source,granite,durability):
		cutter.free()
		push_error("Missing granite fracture mesh")
		return
	for i in 4:surfaces.append(cutter.stage_mesh(i))
	cutter.free()
	_batch(stone,surfaces[0],1)
	stone.set_instance_transform(0,Transform3D(Basis.from_scale(SIZE),Vector3.UP*.60))
	stone.set_instance_custom_data(0,Color(0,0,0,0))
	granite.set_shader_parameter("cover_clock",4.)
	_batch(fragments,Woodland.build(0,false,false,true),CHIPS)
	fragments.visible_instance_count = 0
	add_child(solid)
	solid.position.y = .60
	var shape := CollisionShape3D.new()
	var faces := source.get_faces()
	for i in faces.size():faces[i] *= SIZE
	var shell := ConcavePolygonShape3D.new()
	shell.backface_collision = true
	shell.set_faces(faces)
	shape.shape = shell
	solid.add_child(shape)
	for i in 4:
		var speaker := AudioStreamPlayer.new()
		add_child(speaker)
		sounds.append(speaker)

func _batch(batch:MultiMesh,mesh:Mesh,count:int) -> void:
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_custom_data = true
	batch.mesh = mesh
	batch.instance_count = count
	var renderer := MultiMeshInstance3D.new()
	renderer.multimesh = batch
	renderer.material_override = granite
	add_child(renderer)

func restore() -> void:
	durability.forget("sample")
	remaining = HEALTH
	solid.collision_layer = 1
	stone.mesh = surfaces[0]
	stone.set_instance_transform(0,Transform3D(Basis.from_scale(SIZE),Vector3.UP*.60))
	stone.set_instance_custom_data(0,Color(0,0,0,0))
	granite.set_shader_parameter("cover_clock",4.)
	fragments.visible_instance_count = 0
	age = 4.

func strike(yard:Node) -> bool:
	if not remaining:return false
	var start:Vector3 = yard.player.global_position+Vector3.UP*yard.eye_actual
	var aim:Vector3 = -(yard.player.global_basis*Basis(Vector3.RIGHT,yard.character.look_pitch)).z
	var ray := PhysicsRayQueryParameters3D.create(start,start+aim*Attack.TOOL_REACH,1,[yard.player.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.get("collider")!=solid:return false
	var result:Dictionary = durability.hit("sample",HEALTH,Attack.TOOLS[1].stone)
	if not result.ok:return false
	remaining = result.remaining
	spot = to_local(hit.position)
	normal = hit.normal
	age = 0.
	var stage := 2 if remaining else 3
	stone.mesh = surfaces[stage]
	var angle := fposmod(atan2(spot.z,spot.x),TAU)*.4/TAU
	stone.set_instance_custom_data(0,Color(0,stage+angle,0,0))
	granite.set_shader_parameter("cover_clock",0.)
	_scatter()
	_sound(1,1. if remaining else .89)
	if not remaining:
		solid.collision_layer = 0
		_sound(3,.92)
	yard.infected.message("Stone   %d / %d" % [remaining,HEALTH] if remaining else "Stone broken")
	return true

func _scatter() -> void:
	if age>.69:
		fragments.visible_instance_count = 0
		return
	var count := 13 if remaining else CHIPS
	fragments.visible_instance_count = count
	for i in count:
		var axis := Vector3(cos(2.4*i),.3,sin(2.4*i)).normalized()
		var speed := normal*(.52+.13*(i%4))+axis*(.68+.21*(i%5))+Vector3.UP*(.33+.24*(i%7))
		var at := spot+normal*.012+age*(speed+Vector3.DOWN*5.7*age)
		var size := (.044+.016*(i%6))*(1.-smoothstep(.42,.69,age))
		at.y = maxf(size*.18,at.y)
		fragments.set_instance_transform(i,Transform3D(Basis(axis,age*(13.+i)).scaled(Vector3.ONE*size),at))

func advance(pick:RefCounted,dt:float) -> void:
	# Cache the four effects on separate ready ticks, outside the impact.
	if warm<4:
		sounds[warm].stream = Stroke.sound(warm) if warm in [0,2] else _granite(warm==3)
		warm += 1
	if age<2.65:
		age += dt
		granite.set_shader_parameter("cover_clock",age)
		if not remaining and age<.88:
			# The final split drops into a low pile. Preserve the shader's
			# independent fragment rolls and move the bed under gravity.
			var drop := clampf((age-.075)/.39,0.,1.)
			var fall := drop*drop
			var size := SIZE*Vector3(1.+.17*fall,1.,1.+.17*fall)
			var bounce := .032*sin(31.*(age-.465))*exp(-12.*(age-.465)) if age>.465 else 0.
			stone.set_instance_transform(0,Transform3D(Basis.from_scale(size),Vector3.UP*(.60-fall*1.04+bounce)))
		if fragments.visible_instance_count:_scatter()
	if not pick or not pick.mounted or not pick.motion.active:
		rush = false
		tug = false
		return
	var elapsed:float = pick.motion.elapsed-pick.motion.contact
	if not rush and elapsed>=-.135:
		_sound(0,.82)
		rush = true
	if not tug and pick.response==pick.FLESH and elapsed>=.19:
		_sound(2,.76)
		tug = true

func _sound(index:int,pitch:float) -> void:
	var player := sounds[index]
	player.pitch_scale = pitch
	if live:player.play()
	cue.emit(player.stream,pitch)

static func _granite(breaking:bool) -> AudioStreamWAV:
	var wave := AudioStreamWAV.new()
	wave.format = AudioStreamWAV.FORMAT_16_BITS
	wave.mix_rate = 24000
	var rng := RandomNumberGenerator.new()
	rng.seed = 1907
	var data := PackedByteArray()
	data.resize(24000)
	var low := 0.
	for i in 12000:
		var t := i/24000.
		var noise := rng.randf_range(-1.,1.)
		low += .133*(noise-low)
		var grit := noise-low
		var sample := 0.
		if breaking:
			var bounce := maxf(0.,sin(89.*t+1.6*sin(47.*t)))
			sample = (low*1.35+.23*grit)*(.31+bounce)*exp(-5.*t)*smoothstep(.01,.05,t)
		else:
			sample = (.52*grit+.37*sin(1441.*t))*exp(-107.*t)
			sample += (.46*sin(649.*t+1.3*sin(124.*t))+1.16*low)*exp(-27.*t)
			sample += .155*(sin(10271.*t)+.53*sin(16615.*t))*exp(-12.*t)
		var fade := smoothstep(0.,.0004,t)*(1.-smoothstep(.39,.5,t))
		data.encode_s16(i*2,roundi(clampf(sample,-1.,1.)*29500.*fade))
	wave.data = data
	return wave
