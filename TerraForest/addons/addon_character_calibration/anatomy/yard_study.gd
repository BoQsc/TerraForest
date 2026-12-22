# SPDX-License-Identifier: 0BSD
# Local yard studies. The mounted player and H01 keep their own rigs.
extends "../yard.gd"

var anatomy:Skeleton3D
var fitting:=0
const HandRest=preload("hand_rest.gd")
const IndexFit=preload("index_fit.gd")
var _rest:HandRest
var _original_right:Mesh
var _index_right:Mesh
var _thumb_right:Mesh
var _index_fit:IndexFit

func command(key:int) -> void:
	if key in [KEY_O,KEY_N,KEY_U] and not paused:
		if not body.human or body.survivor_library!=body.STUDY:
			say("05B needs the study human   /   P to switch")
			return
		if not _rest:
			_rest=HandRest.new(body.parts.HandL.mesh,body.open_right_hand())
			_original_right=_rest.right
		if key==KEY_N or key==KEY_U:
			if not _index_right:
				_index_fit=IndexFit.new()
				_index_right=_index_fit.build(_original_right)
			if key==KEY_U:
				if not _thumb_right:
					_thumb_right=_index_fit.thumb_skin(_index_right)
					_index_fit=null
				_rest.right=_index_right if body.empty_pose and _rest.right==_thumb_right else _thumb_right
			else:
				_rest.right=_original_right if body.empty_pose and _rest.right==_index_right else _index_right
			body.empty_pose=_rest
		else:
			body.empty_pose=null if body.empty_pose else _rest
		say("Empty hands   /   "+_hand_name())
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

func _hand_name()->String:
	if not body.empty_pose:return "Standard"
	if _rest.right==_thumb_right:return "05B revised index and thumb"
	return "05B revised index" if _rest.right==_index_right else "05B"

func refresh_readouts() -> void:
	super.refresh_readouts()
	if body.human and body.survivor_library==body.STUDY:
		hud.text+="\nO   Empty hands    /    "+_hand_name()+"     N   Compare index     U   Compare thumb"
	if zone()==0 and course.sample==null:hud.text+="\nK   Anatomy reference   /   Relaxed, T-pose, restore"
