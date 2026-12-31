# SPDX-License-Identifier: 0BSD
# Passive presentation for portraits and replicated motion. No player,
# camera, inventory, input polling or physics integration.
extends "../player_view.gd"

const Package=preload("survivor_package.gd")
const Supplies=preload("res://addons/player_runtime/held_supplies.gd")
var body_mesh:MeshInstance3D
var torch_effects:Node3D
var motion_velocity:=Vector3.ZERO
var motion_grounded:=true
var crouched:=false
var current:=0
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

func swing()->bool:
	return not presentation.firearm and _world_actions.strike(0,held_item)

func place()->bool:
	return not presentation.firearm and _world_actions.place()
