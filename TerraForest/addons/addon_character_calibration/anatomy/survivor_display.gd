# SPDX-License-Identifier: 0BSD
# Passive presentation for portraits and replicated motion. No player,
# camera, inventory, input polling or physics integration.
extends "../player_view.gd"

const Package=preload("survivor_package.gd")
const Supplies=preload("res://addons/player_runtime/held_supplies.gd")
const Torch=preload("res://addons/characters/runtime/torch_effects.gd")
var body_mesh:MeshInstance3D
var torch_effects:Torch
var motion_velocity:=Vector3.ZERO
var motion_grounded:=true
var unarmed_only:=false
var crouched:=false
var current:=0
# Match the remote equipment interface without a second weapon or timer.
var action_remaining:float:
	get:return firearm.action_remaining if firearm else 0.
var px9:Node3D:
	get:return firearm if firearm and firearm.current==9 else null
var item_catalog:RefCounted:
	set(catalog):
		if item_catalog and item_catalog.changed.is_connected(_refresh_equipment):
			item_catalog.changed.disconnect(_refresh_equipment)
		item_catalog=catalog
		if item_catalog:item_catalog.changed.connect(_refresh_equipment)

static func available()->bool:
	return ResourceLoader.exists(Figure.CURRENT) and Package.ready()

func _ready()->void:
	survivor=true
	third=true
	hands=false
	interpolate_motion=false
	body=Figure.new()
	if unarmed_only:
		# No equipment actions, interpolation history or alternate H01 meshes
		# for a passenger or a civilian. Use the same joints, skin and pose solve.
		add_child(body)
		body.study_gait=true
		for label:String in Figure.UPPER_SHELLS+["Head","Pelvis","ThighL","ThighR","ShinL","ShinR","BootL","BootR"]:
			var part:=MeshInstance3D.new()
			part.name=label
			body.add_child(part)
			body.parts[label]=part
		body.pose(0.,0.,Vector3.ZERO,true,false,0.,0.)
		if not body.use_survivor(true):
			push_error("Missing Survivor world surfaces")
			return
		body.enable_neck_motion()
		body.pose(0.,0.,Vector3.ZERO,true,false,0.,0.)
		body.fit_skin()
		body_mesh=body.parts.Torso
		set_process(false)
		return
	presentation=Presentation.new()
	_build_body(null,true)
	body.first_person(false)
	body_mesh=body.parts.Torso
	presentation.setup(body.parts,body)
	_process(0.)

func _process(dt:float)->void:
	if not is_visible_in_tree():return
	look_yaw=global_rotation.y
	var travel:=global_basis.inverse()*motion_velocity
	travel.y=0.
	advance_firearm(dt,travel.length(),motion_grounded)
	presentation.begin_tick()
	body.pose(dt,float(crouched),travel,motion_grounded,held_item!=0 or _world_actions.active,look_pitch,0.)
	presentation.record(global_position,Transform3D.IDENTITY,false,0,body.pose_reused)
	present(1.,dt)

func _refresh_equipment()->void:
	if current:equip(current)

func equip(item:int)->void:
	current=item
	if _world_actions.active and held_item!=item:_world_actions.cancel()
	if not carry_firearm(item,equip):Supplies.carry(self,_world_actions,item,item_catalog)
	# A holster can defer the actual hand change until the stowed signal.
	var lit:=item==6 and held_item==6
	if lit:
		if not torch_effects:
			torch_effects=Torch.new()
			held_visual.add_child(torch_effects)
			for child:Node in torch_effects.get_children():
				if child is GeometryInstance3D:child.layers=1
		# The shared effect starts .36 m above its local origin.
		torch_effects.position=Vector3.UP*(held_visual.mesh.get_aabb().end.y-.36)
	if torch_effects:torch_effects.set_burning(lit)

func swing()->bool:
	return not presentation.firearm and _world_actions.strike(0,held_item)

func place()->bool:
	return not presentation.firearm and _world_actions.place()
