# SPDX-License-Identifier: 0BSD
extends Node3D
## Passive, clothed world visual. The host owns motion, collision and inventory.
const Selection = preload("view_selection.gd")
const WOVEN = [{"item":301,"count":1},{"item":302,"count":1},{"item":303,"count":1}]
var rig:Node3D
var clothing:Node
var _slots:Array
var _seat_pose:Callable
var _walking:=false
var _original:=false

static func create(parent:Node3D,slots:Array,selection:Selection=null,seat_pose:=Callable()) -> Node3D:
	var display=new()
	display._slots=slots
	display._seat_pose=seat_pose
	parent.add_child(display)
	if selection:selection.changed.connect(display._select)
	display._select(selection.active if selection else Selection.DEFAULT)
	return display

func _select(provider:String) -> void:
	var next:=Selection.world_display(provider)
	if not next:
		if not rig:set_process(false)
		push_error("Missing human presentation for "+provider)
		return
	if rig:rig.free()
	rig=next
	_original=provider=="original"
	if not _original:rig.unarmed_only=true
	add_child(rig)
	rig.set_process(false)
	if _original:
		rig.transform=Transform3D.IDENTITY
		rig.set_third_person(true)
		clothing=rig.clothing
		clothing.set_slots(_slots)
		rig.animation_player.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
		rig.animation_player.play(rig.clips["Walk" if _walking else "Idle"])
	else:
		# The lab faces -Z. Trader motion and vehicle sockets face +Z.
		rig.rotation.y=PI
		# A seat can legitimately be empty of clothing. Preserve the three
		# authoritative zero IDs for observers without allocating any garments.
		rig.show_equipment(_slots)
		clothing=rig.wardrobe
		if not clothing:
			clothing=preload("res://addons/characters/wearables/clothing.gd").new()
			rig.add_child(clothing)
	if _seat_pose.is_valid():_seat_pose.call(rig,_original)
	Selection.world_layers(rig)
	set_process(not _original and not _seat_pose.is_valid())

func walk(moving:bool) -> void:
	if _walking==moving:return
	_walking=moving
	if _original:rig.animation_player.play(rig.clips["Walk" if moving else "Idle"],.15)

func animating() -> bool:
	return rig.animation_player.is_playing() if _original else is_processing()

func _process(dt:float) -> void:
	if not is_visible_in_tree():return
	# These actors have no interpolated player transform, held item or camera.
	# Solve the same body in actor space so a moving parent remains authoritative.
	var body:Node3D=rig.body
	body.pose(dt,0.,Vector3.FORWARD*2.1 if _walking else Vector3.ZERO,true,false,0.,0.)
	if not body.pose_reused:
		body.fit_skin()
	if clothing:clothing.sync_pose()
