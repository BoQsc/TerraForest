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
const Straight=preload("right_straight.gd")
var _punch:=Straight.new()

func _input(event:InputEvent)->void:
	# Resume clicks still belong to the yard. Aiming at a block must never
	# turn a punch into a destructive edit.
	if interactive and not paused and event is InputEventMouseButton and event.pressed \
			and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
		if event.button_index==MOUSE_BUTTON_LEFT:
			request_straight()
			return
		if event.button_index==MOUSE_BUTTON_RIGHT:
			if bench.enabled:action="place"
			else:say("B   Enable building to place blocks")
			return
	super._input(event)

func _can_punch()->bool:
	return body.human and body.survivor_library==body.STUDY and body.local_view and not character.third \
		and character.hands and body.reach>=.999 and not body.gripping and character.held_item==0 \
		and not player.climbing and not player.swimming

func request_straight()->void:
	if paused or _punch.active:return
	if _can_punch():
		_punch.start(body)
	elif character.held_item:
		say("Y   Cycle to empty hands")
	elif not character.hands:
		say("F   Raise hands to punch")
	elif not body.human or character.third:
		say("Right straight   /   P for human, V for first person")
	elif body.reach<.999:
		say("Right straight   /   Give your arm room to extend")

func _process(dt:float)->void:
	super._process(dt)
	if not paused and _punch.active:animate_hands(dt)

func animate_hands(dt:float)->void:
	if not _punch.active:return
	if not _can_punch():
		_punch.cancel(body)
		return
	_punch.sample(body,view.transform,dt)
	# A stationary view would otherwise reuse the previous draw's arm.
	# Leave the recorded player pose and all physics anchors untouched.
	presentation.invalidate_pose()

func command(key:int) -> void:
	if key==KEY_DELETE and not paused and bench.enabled:
		action="remove"
		return
	if _punch.active and ((key>=KEY_0 and key<=KEY_9) or (not paused and
			key in [KEY_O,KEY_N,KEY_U,KEY_F,KEY_V,KEY_P,KEY_Y,KEY_T,KEY_C])):
		_punch.cancel(body)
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
	if _punch.active:return "Right straight"
	if not body.empty_pose:return "Standard"
	if _rest.right==_thumb_right:return "05B revised index and thumb"
	return "05B revised index" if _rest.right==_index_right else "05B"

func refresh_readouts() -> void:
	super.refresh_readouts()
	if zone()==5:hud.text=hud.text.replace("Left place   Right remove","Right place   Del remove")
	if body.human and body.survivor_library==body.STUDY:
		hud.text+="\nO   Empty hands    /    "+_hand_name()+"     N   Compare index     U   Compare thumb"
		hud.text+="\nLeft click   /   Punch with raised empty hands"
	if zone()==0 and course.sample==null:hud.text+="\nK   Anatomy reference   /   Relaxed, T-pose, restore"
