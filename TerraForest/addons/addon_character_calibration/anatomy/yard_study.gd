# SPDX-License-Identifier: 0BSD
# Local yard comparisons. The player supplies its own human hand poses.
extends "../yard.gd"

var anatomy:Skeleton3D
var fitting:=0
const Hands=preload("survivor_hands.gd")
const Straight=preload("right_straight.gd")
const Motion=preload("tool_motion.gd")
var _punch:=Straight.new()
var _motion:=Motion.new()
var belt:CanvasLayer
var supplies:=false
var _tools_slot:=9
var _supplies_slot:=0

func _ready()->void:
	super._ready()
	if study_gait:body.crouch_pose=preload("crouch.gd").new(body.parts)
	if interactive:mount_belt()

func mount_belt()->void:
	if belt or not ResourceLoader.exists("res://addons/addon_player_hud/toolbelt.gd") \
			or not ResourceLoader.exists(MODEL_SOURCE) or not ClassDB.class_exists("NativePlayerInventory"):return
	var rack=load("res://addons/addon_character_calibration/anatomy/study_belt.gd").new()
	if not rack.stock(ITEMS):
		rack.free()
		return
	belt=rack
	add_child(belt)
	hud.visibility_changed.connect(func():belt.visible=hud.visible)
	belt.tool_requested.connect(_equip_sample)
	belt.select_belt_slot(sample_index-1 if sample_index else 9)

func _cancel_supply()->void:
	if supplies and character.action_presenter():character.action_presenter().cancel()

func switch_rack()->void:
	if not belt:return
	if not supplies and not character.enable_study_actions():
		say("P   Select the study survivor to try supplies")
		return
	_cancel_supply()
	_punch.cancel(body)
	_motion.cancel(character)
	if not belt.show_supplies(not supplies):return
	if supplies:_supplies_slot=belt.belt_cursor
	else:_tools_slot=belt.belt_cursor
	supplies=not supplies
	belt.select_belt_slot(_supplies_slot if supplies else _tools_slot)
	refresh_readouts()

func _equip_sample(item:int)->void:
	if item==character.held_item:return
	if _punch.active:_punch.cancel(body)
	_cancel_supply()
	if supplies and item:
		_motion.cancel(character)
		_motion.bucket.fill(character,-1.)
		sample_index=0
		belt.show_item(character.action_presenter(),item)
	else:_select_sample(ITEMS.find(item))

func _select_sample(index:int)->void:
	if index<0:return
	if supplies and index>0:switch_rack()
	_motion.cancel(character)
	if belt and belt.active_item!=ITEMS[index]:
		belt.select_belt_slot(index-1 if index else 9)
		return
	super._select_sample(index)
	if character.held_item==401 and body.carry_pose and character.study_hands.shared_carry:
		_motion.bucket.rehearsal=true
		_motion.bucket.fill(character,1. if _motion.bucket.next_pour else 0.)
	else:_motion.bucket.fill(character,-1.)

func belt_input(event:InputEvent)->bool:
	if not belt or paused or not event.is_pressed() or event.is_echo():return false
	if event is InputEventKey and not event.alt_pressed:
		var k:int=event.physical_keycode if event.physical_keycode else event.keycode
		if k==KEY_TAB:
			switch_rack()
			return true
		if k>=KEY_0 and k<=KEY_9:
			belt.select_belt_slot(9 if k==KEY_0 else k-KEY_1)
			return true
	if event is InputEventMouseButton and not event.alt_pressed:
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			belt.cycle_toolbelt(1 if event.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1)
			return true
	return false

func _input(event:InputEvent)->void:
	if event is InputEventKey and not event.pressed and (event.physical_keycode if event.physical_keycode else event.keycode)==KEY_L:
		_motion.release()
	if interactive and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED and belt_input(event):return
	# Resume clicks still belong to the yard. Aiming at a block must never
	# turn a punch into a destructive edit.
	if interactive and not paused and event is InputEventMouseButton and event.pressed \
			and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
		if event.button_index==MOUSE_BUTTON_LEFT:
			# The placement gesture is cosmetic. It cannot consume the next
			# real action, even if a block was accepted only one tick ago.
			if _motion.kind==Motion.Action.POINT:_motion.cancel(character)
			if supplies and character.held_item:
				if not character.action_presenter().begin_use(1,character.held_item):
					say("Wait for the current gesture or finish climbing or swimming")
			elif character.held_item and _can_use() and body.gripping:
				_motion.start(character,false)
			else:request_straight()
			return
		if event.button_index==MOUSE_BUTTON_RIGHT:
			if character.held_item==401 and not bench.enabled:
				if _motion.bucket.next_pour and _can_use() and body.gripping:
					_motion.start(character,false)
				else:say("Left click   Scoop before pouring")
			elif bench.enabled:action="place"
			else:say("B   Enable building to place blocks")
			return
	super._input(event)

func _can_use()->bool:
	return body.human and character.study_hands and character.study_hands.shared_carry \
		and (third_ready() or (body.local_view and not character.third and character.hands and body.reach>=.999)) \
		and not player.climbing and not player.swimming and not _punch.active \
		and not (supplies and character.action_presenter().active)

func third_ready()->bool:
	# Wait for the chase camera to clear an obstruction or finish switching.
	return character.third and not body.local_view and body.study_gait

func warp(index:int)->void:
	_cancel_supply()
	_motion.cancel(character)
	super.warp(index)

func pause_lab(value:bool)->void:
	# Focus loss clears keys, so a held point can miss its key-up event.
	if value:
		_cancel_supply()
		_motion.release()
	super.pause_lab(value)

func advance(dt:float,dir:Vector3,fast:bool,jump:bool,low:bool)->void:
	var placing:=action=="place" and bench.enabled
	var count:int=bench.history.size() if placing else 0
	super.advance(dt,dir,fast,jump,low)
	if placing and bench.history.size()>count and _can_use() and not _motion.active:
		_motion.start(character,true)

func _can_punch()->bool:
	return body.human and body.survivor_library==body.STUDY and body.local_view and not character.third \
		and character.hands and body.reach>=.999 and not body.gripping and character.held_item==0 \
		and not player.climbing and not player.swimming

func request_straight()->void:
	if paused or _punch.active or _motion.active:return
	if third_ready() and _can_use() and not body.gripping and not character.held_item:
		_motion.start(character,false)
	elif _can_punch():
		_punch.start(body)
	elif not body.human:
		say("P   Select the study survivor")
	elif player.climbing or player.swimming:
		say("Climb out or leave the ladder to use your hands")
	elif character.third:
		say("Give the chase camera room to follow")
	elif not character.hands:
		say("F   Raise hands")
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
	if supplies and not paused:
		if key==KEY_Y:
			belt.cycle_toolbelt(1)
			return
		if key in [KEY_P,KEY_V,KEY_F,KEY_T,KEY_C]:_cancel_supply()
		if key==KEY_P:switch_rack()
	if key==KEY_L and not paused:
		if _can_use() and character.held_item==0:_motion.start(character,true,keys.has(KEY_L))
		else:say("L   Point with empty hands")
		return
	if key==KEY_DELETE and not paused and bench.enabled:
		action="remove"
		return
	if character.third and not paused and key in [KEY_O,KEY_N,KEY_U]:
		say("V   Compare 05B hands in first person")
		return
	if (_motion.active or _punch.active) and ((key>=KEY_0 and key<=KEY_9) or (not paused and
			key in [KEY_O,KEY_N,KEY_U,KEY_F,KEY_V,KEY_P,KEY_Y,KEY_T,KEY_C])):
		_punch.cancel(body)
		_motion.cancel(character)
	if key in [KEY_O,KEY_N,KEY_U] and not paused:
		var hands:Hands=character.study_hands
		if not body.human or not hands:
			say("05B needs the study human   /   P to switch")
			return
		if character.held_item:
			say("Select an empty slot to compare hands")
			return
		match key:
			KEY_O:hands.select(body,Hands.Pose.CURRENT if hands.selected==Hands.Pose.LEGACY else Hands.Pose.LEGACY)
			KEY_N:hands.select(body,Hands.Pose.FIRST_05B if hands.selected in [Hands.Pose.INDEX,Hands.Pose.CURRENT] else Hands.Pose.INDEX)
			KEY_U:hands.select(body,Hands.Pose.INDEX if hands.selected==Hands.Pose.CURRENT else Hands.Pose.CURRENT)
		presentation.invalidate_pose()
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
	if character.survivor:_motion.prepare(character)
	if fitting!=0 and course.survivor_datum!=null:course.survivor_datum.hide()

func _hand_name()->String:
	if supplies and character.held_item:return belt.supply_hint()
	if character.third:
		match _motion.kind:
			Motion.Action.PUNCH:return "Third person   /   Right straight"
			Motion.Action.POINT:return "Third person   /   Point"
			Motion.Action.STRIKE:return "Third person   /   "+sample_names[sample_index]+(" tap" if character.held_item==4 else " swing")
			Motion.Action.BUCKET:return "Third person   /   "+("Pour" if _motion.bucket.pouring else "Scoop")
		if character.held_item:return "Third person   /   "+sample_names[sample_index]
		return "Third person   /   "+("Hands ready" if character.hands else "Hands lowered")
	if _punch.active:return "Right straight"
	if _motion.kind==Motion.Action.POINT:return "Point"
	if body.carry_pose:return sample_names[sample_index]+"   /   Fitted grip"
	if character.held_item:return "Item grip"
	match character.study_hands.selected:
		Hands.Pose.LEGACY:return "Legacy hands"
		Hands.Pose.FIRST_05B:return "05B original"
		Hands.Pose.INDEX:return "05B revised index"
	return "05B revised index and thumb"

func refresh_readouts() -> void:
	super.refresh_readouts()
	if belt:
		hud.text=hud.text.replace("1–6   Stations","Alt + 1–6   Stations").replace("7   Steps     8   Ladder     9   Swim     0   Items","Alt + 7   Steps     Alt + 8   Ladder     Alt + 9   Swim     Alt + 0   Items")
		if supplies:hud.text+="\nTab   Tools     1   Drink     2–5   Eat     6–8   Read     9–0   Empty"
		else:hud.text+="\nWheel or 1–0   Toolbelt     2   Hatchet     8–0   Empty     Alt + wheel   FOV     Tab   Supplies"
	if zone()==5:hud.text=hud.text.replace("Left place   Right remove","Right place   Del remove")
	if body.human and body.survivor_library==body.STUDY:
		hud.text+="\n"+_hand_name()
		if not character.held_item:
			if not character.third:hud.text+="     O   Legacy / current     N   Compare index     U   Compare thumb"
			hud.text+="\nLeft click   Punch     Hold L   Point"
		elif body.carry_pose and Motion.SWING.has(character.held_item):
			hud.text+="     Left click   "+("Tap" if character.held_item==4 else "Swing")
		elif body.carry_pose and character.held_item==401:
			hud.text+="     Left click   "+("Pour" if _motion.bucket.next_pour else "Scoop")+" pose"
			if _motion.bucket.next_pour and not bench.enabled:hud.text+="     Right click   Pour"
	if zone()==0 and course.sample==null:hud.text+="\nK   Anatomy reference   /   Relaxed, T-pose, restore"
