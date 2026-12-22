# SPDX-License-Identifier: 0BSD
# Local yard studies. The mounted player and H01 keep their own rigs.
extends "../yard.gd"

var anatomy:Skeleton3D
var fitting:=0
const HandRest=preload("hand_rest.gd")
var _rest:HandRest

func command(key:int) -> void:
	if key==KEY_O and not paused:
		if not body.human or body.survivor_library!=body.STUDY:
			say("05B needs the study human   /   P to switch")
			return
		if not _rest:_rest=HandRest.new(body.parts.HandL.mesh,body.open_right_hand())
		body.empty_pose=null if body.empty_pose else _rest
		say("Empty hands   /   "+("05B" if body.empty_pose else "Standard"))
		return
	if key!=KEY_K or paused or zone()!=0 or course.sample!=null:
		super.command(key)
		return
	if anatomy==null:
		var script=load("res://addons/addon_character_calibration/anatomy/human.gd")
		anatomy=script.new()
		if not anatomy.build():
			anatomy.free()
			say("Local anatomy study is unavailable")
			return
		anatomy.name="Anatomy"
		anatomy.position=Vector3(-1.91,0,.32)
		anatomy.rotation.y=PI
		course.add_child(anatomy)
	fitting=(fitting+1)%3
	anatomy.visible=fitting!=0
	if anatomy.visible:anatomy.set_stance(1. if fitting==1 else 0.)
	_show_survivor()
	say(["Player reference","Anatomy   /   Relaxed","Anatomy   /   T-pose"][fitting])

func _show_survivor() -> void:
	super._show_survivor()
	if fitting!=0 and course.survivor_datum!=null:course.survivor_datum.hide()

func refresh_readouts() -> void:
	super.refresh_readouts()
	if body.human and body.survivor_library==body.STUDY:
		hud.text+="\nO   Empty hands    /    "+("05B" if body.empty_pose else "Standard")
	if zone()==0 and course.sample==null:hud.text+="\nK   Anatomy reference   /   Relaxed, T-pose, restore"
