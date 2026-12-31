# SPDX-License-Identifier: 0BSD
# Local yard comparisons. The player supplies its own human hand poses.
extends "../yard.gd"

var anatomy:Skeleton3D
var player_rig:Skeleton3D
var rig_enabled := false
var fitting:=0
const Straight=preload("right_straight.gd")
const Motion=preload("tool_motion.gd")
var _punch:=Straight.new()
var _motion:=Motion.new()
var belt:CanvasLayer
var supplies:=false
var _tools_slot:=9
var _supplies_slot:=0
var infected
var handling
var pick:RefCounted
var quarry:Node3D
const Contact = Motion.Contact
var shovel_study := "--shovel-study" in OS.get_cmdline_user_args()
var load_comparison := "--pick-grip" in OS.get_cmdline_user_args()
var loaded_pick := load_comparison
var pick_comparison := load_comparison or "--diagonal-pick" in OS.get_cmdline_user_args()
var diagonal_pick := pick_comparison
var axe_study := pick_comparison or shovel_study or "--axe-study" in OS.get_cmdline_user_args()
var wrist_study := pick_comparison or shovel_study or "--wrist-study" in OS.get_cmdline_user_args()
var material_contacts := axe_study or "--material-contact" in OS.get_cmdline_user_args()
var body_study := axe_study or "--body-study" in OS.get_cmdline_user_args()
var steady_hands := body_study
var single_pass_arms := "--single-pass-arms" in OS.get_cmdline_user_args()
var _arm_pass:Node
var _arm_shadows:Array[MeshInstance3D]
var _held_strike := -1
var pick_trial := true
var long_axe := false
var moving_grip := false
# Only the protected historical comparisons replay the retired F6 order.
var archive_swings := false
var prior_drive := false
var _torch_choice := 3
var _rack_choice := 0
const VOICE_SCRIPT := "res://addons/addon_character_calibration/infected/lab_voice.gd"
var _voice_wanted := false
var _voice_loading := false
var resistant_zombie := true
var upright_zombie := true
var _bench_before := false
var _round_pending := false

func _sync_foreground() -> void:
	if not _arm_pass:
		super._sync_foreground()
		return
	var wanted:bool = _foreground.wanted()
	var separate:bool = body_study and infected!=null and not rig_enabled and wanted
	_foreground.sync(wanted and not separate,_arm_pass.Meshes.ARM_LAYER if separate else 0)
	if separate:_sync_arm_shadows(_foreground.arm_meshes())
	elif _arm_pass.overlay_active:
		for caster in _arm_shadows:caster.hide()
	_arm_pass.set_layer(view,separate)
	if separate:_arm_pass.sync_camera(view)

# The world camera no longer sees the arm layer, even during its shadow
# pass. Keep shadow-only instances outside the tracked equipment tree.
# They share the original geometry and follow the same wrist and grip.
func _sync_arm_shadows(sources:Array[MeshInstance3D]) -> void:
	while _arm_shadows.size()<sources.size():
		var child := MeshInstance3D.new()
		child.layers = _arm_pass.Meshes.BODY_LAYER
		child.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		_arm_pass.add_child(child)
		_arm_shadows.append(child)
	for i in _arm_shadows.size():
		var caster := _arm_shadows[i]
		if i>=sources.size():
			caster.hide()
			caster.mesh = null
			continue
		var source := sources[i]
		caster.visible = source.mesh!=null and source.is_visible_in_tree() and source.cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if not caster.visible:continue
		if caster.mesh!=source.mesh:
			caster.mesh=source.mesh
			caster.material_override=source.material_override
		caster.global_transform=source.global_transform
		for shape in source.get_blend_shape_count():
			caster.set_blend_shape_value(shape,source.get_blend_shape_value(shape))
		for key in [&"joint_turn",&"joint_end",&"sleeve_root"]:
			var value:Variant = source.get_instance_shader_parameter(key)
			if value!=null:caster.set_instance_shader_parameter(key,value)

func _ready()->void:
	super._ready()
	body.stable_view_arms=steady_hands
	if study_gait:body.crouch_pose=preload("crouch.gd").new(body.parts)
	if interactive:mount_belt()
	if interactive and "--zombie-a" in OS.get_cmdline_user_args():
		# Enter the same F1 encounter without changing saved player preferences.
		character.settings_path = ""
		if not body.human and character.change_model(true):_show_survivor()
		character.hands = true
		var grounded := "--grounded-voice" in OS.get_cmdline_user_args()
		if grounded:
			character.third = false
			_select_sample(0)
		command(KEY_F1)
		if grounded and infected and infected.impact:
			handling = preload("unarmed_study.gd").new()
			handling.select(self,2)
		await get_tree().physics_frame
		await get_tree().physics_frame
		if grounded and infected:
			if material_contacts or "--pickaxe" in OS.get_cmdline_user_args():
				_work_preset()
				character.reset_pose()
				infected.restart()
			elif "--hand-tools" in OS.get_cmdline_user_args():
				_hand_tool_preset()
			# Leave the opening exchange for the player, including the first call.
			pause_lab(true)
			await _toggle_voice()
			if infected and handling:
				print("Lab preset: ",handling.NAMES[handling.style]," voice=",infected.voice!=null,
					" first_person=",not character.third," hands=",character.hands,
					" item=",character.held_item," belt=",belt!=null," paused=",paused,
					" swing=",_motion.arc.style if _motion.arc else 0," sliding=",moving_grip,
					" steady_hands=",body.using_view_arms()," single_pass=",single_pass_arms)
		if infected:
			print("Zombie A lab ready, state=",infected.STATES[infected.state]," HP=",infected.hp)
		return
	if interactive and "--compare-humanoid57" in OS.get_cmdline_user_args():
		# Use the saved lens and sensitivity, but keep this comparison session local.
		character.settings_path = ""
		if not body.human and character.change_model(true):_show_survivor()
		character.third = true
		character.hands = false
		await RenderingServer.frame_post_draw
		if not rig_enabled:_compare_rig()
		refresh_readouts()
		if rig_enabled:
			print("Lab comparison ready, bones=", player_rig.get_bone_count(), " third=", character.third)

func _work_preset()->void:
	_pick_preset()
	character.look_yaw = PI-.51
	character.look_pitch = -.388
	player.reset_at(Vector3(-2.6,.004,2.8),character.look_yaw)
	if shovel_study:
		_mount_samples()
		_select_sample(5)
		character.look_pitch = -1.02
		character.look_yaw = PI
		player.reset_at(quarry.soil.SITE+Vector3.FORWARD*.88,PI)
	elif axe_study and not pick_comparison:
		command(KEY_F7)
		character.look_yaw = PI+.39
		character.look_pitch = -.46
		var wood:Vector3 = quarry.LOG_SITE+Basis(Vector3.UP,character.look_yaw).z*1.40
		player.reset_at(wood,character.look_yaw)

func _pick_preset()->void:
	_select_sample(1)
	command(KEY_F6)
	command(KEY_F8)

func _hand_tool_preset()->void:
	_select_sample(2)
	command(KEY_F6)
	command(KEY_F8)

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
	_held_strike = -1
	if not belt:return
	long_axe = false
	if pick:pick.release(character)
	if handling: handling.clear(self)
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
	if pick:pick.release(character)
	if handling: handling.clear(self)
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
	_held_strike = -1
	long_axe = false
	if pick:pick.release(character)
	if handling: handling.clear(self)
	if supplies and index>0:switch_rack()
	_motion.cancel(character)
	if belt and belt.active_item!=ITEMS[index]:
		belt.select_belt_slot(index-1 if index else 9)
		return
	super._select_sample(index)
	if _motion.arc and not archive_swings:
		_motion.arc.select(_torch_choice if character.held_item==6 else _rack_choice)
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
	# Release is valid even when a menu or focus change released the mouse.
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and not event.pressed:
		strike_button(false)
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
			else:strike_button(true)
			return
		if event.button_index==MOUSE_BUTTON_RIGHT:
			if handling and handling.style and not character.held_item and not character.third:
				request_shove()
				return
			if character.held_item==401 and not bench.enabled:
				if _motion.bucket.next_pour and _can_use() and body.gripping:
					_motion.start(character,false)
				else:say("Left click   Scoop before pouring")
			elif bench.enabled:action="place"
			else:say("B   Enable building to place blocks")
			return
	super._input(event)

func strike_button(pressed:bool) -> void:
	_held_strike = -1
	if not pressed or paused:return
	var item:int = character.held_item
	if item and _can_use() and body.gripping:request_tool_strike()
	else:request_straight()
	# A held press belongs to this item and this encounter. Bucket use,
	# placement, shoving and supply actions remain single gestures.
	if supplies or not material_contacts or not infected or infected.player_hp<=0:return
	if (item==0 or Motion.SWING.has(item)) and (_motion.active or _punch.active or
			(handling and handling.busy() and (handling.carrying or not handling.pushing))):
		_held_strike = item

func _repeat_strike() -> void:
	if paused or supplies or _held_strike!=character.held_item or not infected or infected.player_hp<=0 \
			or player.swimming or player.climbing or (not character.third and not character.hands):
		_held_strike = -1
		return
	if _motion.active or _punch.active or (handling and handling.busy()):return
	strike_button(true)

func request_tool_strike()->void:
	if paused or _motion.active or not character.held_item or not _can_use() or not body.gripping:return
	if handling and handling.can_chop(self):handling.chop(self)
	else:
		_motion.start(character,false)
		if pick and pick.mounted and _motion.kind==Motion.Action.STRIKE:
			if pick.full_body or pick.shovel:
				# Preview the surface for the swing arc. Only resolve_contact
				# at the physics mark can apply actual damage or feedback.
				var start:Vector3 = player.global_position+Vector3.UP*eye_actual
				var ray:Vector3 = -(player.global_basis*Basis(Vector3.RIGHT,character.look_pitch)).z
				var target:Dictionary = quarry.probe(start,ray,character.held_item)
				var sample:bool = not target.is_empty() and (target.collider==quarry.solid or target.collider==quarry.post)
				if pick.shovel:
					pick.haft.digging = not target.is_empty() and target.collider==quarry.soil
					sample = sample or pick.haft.digging
				pick.strike_goal = player.to_local(target.position) if sample else Vector3.ZERO
				if (pick.axe or pick.shovel) and not sample and infected and infected.hp>0:
					# Set the arc from the visible chest without changing the ray,
					# damage or opponent motion. At reach the arm solver limits it.
					var actor:Skeleton3D = infected.actor
					var chest := actor.global_transform*actor.get_bone_global_pose(infected.gait.joints.Chest).origin
					var along := (chest-start).dot(ray)
					var axis := start+ray*along
					if along>.5 and along<1.6 and chest.distance_to(axis)<.4:
						var down:Vector3 = player.global_basis*Basis(Vector3.RIGHT,character.look_pitch)*Vector3.DOWN
						pick.strike_goal = player.to_local(axis if pick.shovel else axis+down*clampf((chest-axis).dot(down),-.04,.24))
			pick.begin(character)
		if _motion.kind==Motion.Action.STRIKE:_prepare_melee()

func _prepare_melee() -> void:
	if not infected or not infected.shared_melee or not infected.impact:return
	if not handling:handling = preload("unarmed_study.gd").new()
	handling.begin_regular(self)

func _mount_samples() -> void:
	if quarry:return
	quarry = preload("pick_stone.gd").new()
	quarry.live = interactive
	quarry.work_ray.exclude = [player.get_rid()]
	quarry.work_ray.collision_mask = 1 | (infected.Physical.LAYER if material_contacts else 0)
	quarry.materials = material_contacts
	add_child(quarry)
	if shovel_study:
		quarry.soil = preload("soil_bed.gd").new()
		quarry.add_child(quarry.soil)

# Called once at each gesture's contact mark. Limit the body sweep to the
# first solid surface. Only the winner may play effects or spend durability.
func resolve_contact(item:int,hand:=0.,hatchet:=false) -> int:
	if not infected or infected.player_hp<=0:return Contact.AIR
	var origin:Vector3 = player.global_position+Vector3.UP*eye_actual
	var aim:Vector3 = -(player.global_basis*Basis(Vector3.RIGHT,character.look_pitch)).z
	var hit:Dictionary = {}
	var limit := INF
	if quarry and (material_contacts or item==1):
		hit = quarry.probe(origin,aim,item)
		if item==5 and not hit.is_empty() and hit.collider==quarry.soil and not (pick and pick.mounted and pick.shovel):
			hit = {}
		if not hit.is_empty():limit = origin.distance_to(hit.position)
	if material_contacts and infected.ragdoll:
		if infected.strike_body(self,hit,limit,aim,item!=0):return Contact.FLESH
	elif infected.melee_target(self,origin,aim,limit,item!=0,hand,hatchet):
		return Contact.FLESH
	if not hit.is_empty():
		var surface:int = quarry.contact(self,hit,item)
		if surface!=Contact.AIR:
			# Steering a thrust onto soil still collects a load. Keep the
			# contact mark and give it the same lift and spill as a planned dig.
			if surface==Contact.SOIL:
				_motion.duration = _motion.contact+pick.haft.SCOOP_RECOVERY
			if handling and (item!=1 or not pick or not pick.mounted):handling.surface_hit(item)
			return surface
	infected.message("Out of reach or off target")
	return Contact.AIR

func _fit_pick() -> void:
	var spade:bool = shovel_study and moving_grip and character.held_item==5
	var back:bool = body_study and material_contacts and not rig_enabled and moving_grip and (spade or character.held_item==1 or (axe_study and long_axe)) and third_ready()
	var enabled:bool = pick_trial and handling and handling.style==2 and (spade or character.held_item==1 or (long_axe and character.held_item==2)) \
		and (back or (not character.third and body.local_view and character.hands and body.reach>=.999)) \
		and body.gripping and not player.swimming and not player.climbing
	if enabled and not _motion.active:
		if not pick or pick.shovel!=spade:
			pick = preload("pickaxe.gd").new()
			pick.shovel = spade
			if moving_grip:
				pick.haft = preload("spade.gd").new() if spade else preload("haft.gd").new()
				pick.haft.previous = archive_swings
		_mount_samples()
		if not pick.mounted:
			if pick.haft:
				pick.haft.drive_pick = not (long_axe or archive_swings or prior_drive)
				pick.haft.quick = pick.haft.drive_pick and not spade
				pick.haft.chop = axe_study and long_axe
				pick.haft.wrist_study = axe_study and wrist_study
				pick.haft.diagonal = diagonal_pick and pick.haft.quick
				pick.haft.loaded_pick = loaded_pick and pick.haft.diagonal
			pick.mount(character,_motion,long_axe)
			if spade:quarry.soil.bind(character.held_visual)
		elif character.presentation.gesture!=pick:character.presentation.gesture = pick
	elif not enabled and pick and pick.mounted:
		if pick.haft and pick.haft.physics_drive() and _motion.kind==Motion.Action.STRIKE:
			_motion.cancel(character)
		pick.release(character)

func _can_use()->bool:
	return body.human and character.study_hands and character.study_hands.shared_carry \
		and (third_ready() or (body.local_view and not character.third and character.hands and body.reach>=.999)) \
		and not player.climbing and not player.swimming and not _punch.active \
		and not (supplies and character.action_presenter().active)

func third_ready()->bool:
	# Wait for the chase camera to clear an obstruction or finish switching.
	return character.third and not body.local_view and body.study_gait

func warp(index:int)->void:
	_leave_encounter()
	_cancel_supply()
	_motion.cancel(character)
	super.warp(index)

func pause_lab(value:bool)->void:
	if value:_held_strike = -1
	if quarry:
		for sound in quarry.sounds:sound.stream_paused = value
		if quarry.soil:
			for sound in quarry.soil.cues:sound.stream_paused = value
	if infected and infected.ragdoll: infected.ragdoll.pause(value)
	if infected and infected.voice: infected.voice.stream_paused = value
	# Focus loss clears keys, so a held point can miss its key-up event.
	if value:
		_cancel_supply()
		_motion.release()
	super.pause_lab(value)

func advance(dt:float,dir:Vector3,fast:bool,jump:bool,low:bool)->void:
	if infected and _round_pending:
		_round_pending = false
		_held_strike = -1
		if quarry:quarry.restore()
		if pick:pick.release(character)
		if handling: handling.select(self,handling.style)
		_punch.cancel(body)
		_motion.cancel(character)
		_cancel_supply()
		keys.clear()
		action = ""
		character.jump_requested = false
		character.look_yaw = PI
		character.look_pitch = -.13
		player.reset_at(infected.PLAYER,PI)
		character.reset_pose()
		infected.restart()
		dir = Vector3.ZERO
		jump = false
	var placing:=action=="place" and bench.enabled
	var count:int=bench.history.size() if placing else 0
	super.advance(dt,dir,fast,jump,low)
	if infected:
		if pick or character.held_item==1 or long_axe or (shovel_study and character.held_item==5):_fit_pick()
		if _held_strike>=0:_repeat_strike()
		if handling: handling.tick(self,dt)
		if pick and pick.mounted:pick.drive_tick(character,dt)
		infected.player_action(self,dt)
		if quarry:quarry.advance(pick,dt)
		infected.tick(dt)
		if infected.voice:infected.voice.advance(infected,dt)
		if handling: handling.react(infected)
	if placing and bench.history.size()>count and _can_use() and not _motion.active:
		_motion.start(character,true)

func _can_punch()->bool:
	return body.human and body.uses_current_survivor() and body.local_view and not character.third \
		and character.hands and body.reach>=.999 and not body.gripping and character.held_item==0 \
		and not player.climbing and not player.swimming

func request_straight()->void:
	if paused or _punch.active or _motion.active:return
	if handling and handling.style and _can_punch():
		handling.start(self,false)
		return
	if third_ready() and _can_use() and not body.gripping and not character.held_item:
		_motion.start(character,false)
		_prepare_melee()
	elif _can_punch():
		_punch.start(body)
		_prepare_melee()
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

func request_shove()->void:
	_held_strike = -1
	if paused or not handling or not handling.style:return
	if _can_punch():handling.start(self,true)
	else:say("Empty hands   /   F to raise   /   V for first person")

func _process(dt:float)->void:
	super._process(dt)
	if not paused and (_punch.active or handling):animate_hands(dt)
	if rig_enabled and not paused and _punch.active:player_rig.follow()

func present_rig() -> void:
	character.present_humanoid()

func _compare_rig() -> void:
	if not body.human or not body.uses_current_survivor():
		say("P   Select the survivor first")
		return
	if not character.use_humanoid(not rig_enabled):
		say("Humanoid rig unavailable")
		return
	player_rig = character.humanoid
	rig_enabled = character.rig_enabled
	say("Survivor   /   "+("57-bone rig" if rig_enabled else "Current"))

func animate_hands(dt:float)->void:
	# Presentation has solved both grips for this draw, including look input.
	if shovel_study and quarry and quarry.soil and quarry.soil.pending:
		quarry.soil.spill(pick,presentation.global_basis.x)
	if handling and (handling.style or handling.regular):
		handling.present(self)
		if handling.style:return
	if not _punch.active:return
	if not _can_punch():
		_punch.cancel(body)
		return
	_punch.sample(body,view.transform,dt)
	# A stationary view would otherwise reuse the previous draw's arm.
	# Leave the recorded player pose and all physics anchors untouched.
	presentation.invalidate_pose()

func command(key:int) -> void:
	if not paused:
		if key == KEY_F1:
			if infected:
				_leave_encounter()
				travel = selected
			else:
				_start_encounter()
			return
		if infected:
			match key:
				KEY_F10:
					if not pick_comparison or character.held_item!=1 or not moving_grip:return
					if not pick or not pick.mounted or _motion.active or _held_strike>=0:return
					pick.release(character)
					if load_comparison:loaded_pick = not loaded_pick
					else:diagonal_pick = not diagonal_pick
					_fit_pick()
					refresh_readouts()
					return
				KEY_F9:
					if not material_contacts or not body.crouch_pose:return
					if character.third or not body.human or rig_enabled:
						say("Select the first-person survivor with the fitted body")
						return
					if _punch.active or _motion.active or (handling and handling.busy()):
						say("Finish the movement before changing crouch")
						return
					var trial = body.crouch_pose
					body.select_crouch((trial.choice+1)%(trial.NAMES.size() if trial.working else trial.Stance.WORKING))
					presentation.invalidate_pose()
					say("Crouch   "+trial.NAMES[trial.choice])
					refresh_readouts()
					return
				KEY_F6,KEY_F7,KEY_F8:
					var rear_axe:bool = axe_study and key==KEY_F7 and moving_grip and third_ready() and not rig_enabled
					if not infected.impact or not body.human or supplies or (not rear_axe and (character.third or not character.hands)):
						say("Select the first-person survivor with hands and the tool rack")
						return
					if _punch.active or _motion.active or (handling and handling.busy()):
						say("Finish the movement before changing the swing")
						return
					if not handling:handling = preload("unarmed_study.gd").new()
					if handling.style!=2:handling.select(self,2)
					if not _motion.arc:
						_motion.arc = preload("swing_arc.gd").new()
						_motion.arc.align_tools = material_contacts
						_motion.arc.previous = archive_swings
						if not archive_swings and key!=KEY_F6 and character.held_item==6:
							_motion.arc.select(_torch_choice)
					if key==KEY_F8:
						if pick:pick.release(character)
						pick = null
						moving_grip = not moving_grip
					elif key==KEY_F6:
						var arc = _motion.arc
						if archive_swings:
							arc.select((arc.style+1)%4)
						else:
							arc.select(arc.next_style())
							if character.held_item==6:_torch_choice = arc.style
							else:_rack_choice = arc.style
						if not _motion.arc.style and long_axe and not moving_grip:_select_sample(2)
						if handling.carrying:handling.hatchet.arc = _motion.arc
						if pick:pick.arc = _motion.arc
					else:
						var use_axe := not long_axe
						_select_sample(2)
						long_axe = use_axe
						if not _motion.arc.style and not moving_grip:_motion.arc.select(1)
					_fit_pick()
					refresh_readouts()
					return
				KEY_F4:
					if not infected.impact:
						say("The handling study uses the physical Zombie A encounter")
						return
					if _punch.active or _motion.active or (handling and handling.busy()):
						say("Finish the movement before changing style")
						return
					if not handling: handling=preload("unarmed_study.gd").new()
					if long_axe:_select_sample(2)
					if moving_grip:
						if pick:pick.release(character)
						pick = null
						moving_grip = false
					_motion.arc = null
					_torch_choice = 3
					_rack_choice = 0
					handling.select(self,(handling.style+1)%4)
					refresh_readouts()
					return
				KEY_T:
					_round_pending = true
					return
				KEY_F5:
					_toggle_voice()
					refresh_readouts()
					return
				KEY_U, KEY_O, KEY_BACKSPACE:
					if not _round_pending:
						infected.receive(100 if key==KEY_BACKSPACE else (30 if key==KEY_O else 10),key==KEY_O)
					return
				KEY_BRACKETLEFT, KEY_BRACKETRIGHT, KEY_COMMA, KEY_PERIOD:
					if not _round_pending and infected.injury:
						infected.injury.hit(infected,key in [KEY_COMMA,KEY_PERIOD],key in [KEY_PERIOD,KEY_BRACKETRIGHT],10,false)
					return
				KEY_B, KEY_DELETE:
					say("F1   Leave the encounter to build")
					return
	if handling and not paused:
		if key==KEY_L and handling.carrying and handling.busy():return
		if key==KEY_L and handling.style and not character.held_item and not character.third:return
		if key in [KEY_V,KEY_P,KEY_F,KEY_Y,KEY_C,KEY_K,KEY_F2]:
			if pick:pick.release(character)
			handling.clear(self)
	if key==KEY_F2 and not paused:
		_compare_rig()
		return
	if key==KEY_F3 and not paused and rig_enabled and body.human:
		if body.local_view:say("V   Third person to inspect bones")
		else:player_rig.toggle_bones()
		return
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
	if (_motion.active or _punch.active) and ((key>=KEY_0 and key<=KEY_9) or (not paused and
			key in [KEY_F,KEY_V,KEY_P,KEY_Y,KEY_T,KEY_C])):
		_punch.cancel(body)
		_motion.cancel(character)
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
	if player_rig:player_rig.enable(rig_enabled and body.human)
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
	return "Empty hands"

func refresh_readouts() -> void:
	super.refresh_readouts()
	if infected:
		var phase:String = infected.STATES[infected.state]
		if infected.pressure and infected.state==infected.ATTACK:
			var move = infected.pressure
			phase = "Swipe" if move.kind==move.SWIPE else "Grab"
			if move.caught: phase = "Bite"
			if infected.injury and infected.injury.arms==3: phase = "Bite"
			if infected.attack>move.windup+(.52 if move.kind==move.CLUTCH else 0.): phase = "Recovering"
		var foe := "Zombie A   %d HP     %s     %.1f m" % [infected.hp,phase,infected.distance]
		hud.text = foe+"     You   %d HP"%infected.player_hp
		var mode:String = handling.NAMES[handling.style] if handling else "Original"
		hud.text += "\nF4   Handling   /   "+mode
		hud.text += "     F5   Voice   /   "+("On" if infected.voice else ("Loading" if _voice_wanted else "Off"))
		if handling and handling.style==2 and not character.third:
			var arc_name:String = _motion.arc.NAMES[_motion.arc.style] if _motion.arc else "Original"
			hud.text += ("\nF6   Other tools   /   " if moving_grip else "\nF6   Swing   /   ")+arc_name+"     F7   Axe / hatchet"
			hud.text += "\nF8   Pickaxe and axe   /   "+("Sliding grip" if moving_grip else "Fixed grip")
		if pick_comparison and moving_grip and character.held_item==1:
			var current := "Diagonal" if diagonal_pick else "Original"
			if load_comparison and loaded_pick:current = "Wide grip"
			hud.text += "\nF10   Pickaxe   /   "+current
		if shovel_study and pick and pick.mounted and pick.shovel:
			hud.text += "\nLeft click   Dig soil / thrust     Hold to repeat     Scoops   %d" % quarry.soil.cuts
		elif long_axe and (not character.third or (axe_study and moving_grip)):
			hud.text += "\nLeft click   Two-handed axe"
		elif character.held_item==1 and handling and handling.style==2 and not character.third:
			hud.text += "\nLeft click   Two-handed pickaxe     T   Face Zombie A"
		elif character.held_item==2 and not character.third:
			if handling and handling.style==2:hud.text += "\nLeft click   Hatchet   /   Grounded"
			else:hud.text += "\nLeft click   Hatchet   /   F4 to B for weighted swing"
		elif handling and handling.style and not character.third and not character.held_item:
			hud.text += "\nLeft click   Punch     Right click   Shove"
		else:hud.text += "\nLeft click   Punch / swing     U   Hit     O   Stagger     Backspace   Kill"
		if infected.injury:
			var wounds = infected.injury
			var arm_status:String = ["","   Left arm down","   Right arm down","   Both arms down"][wounds.arms]
			var leg_status := ""
			if wounds.leg_hits>0: leg_status = "   Legs down" if wounds.leg_hits>1 else ("   Left limp" if infected.gait.bad_leg<0. else "   Right limp")
			hud.text += "\n[ / ]   Legs L / R     , / .   Arms L / R"+arm_status+leg_status
		hud.text += "\nT   Restart     F1   Leave     V   View     H   HUD     Esc   Pause"
		if material_contacts and quarry:
			hud.text += "\nGranite   %d / 60     Timber   %d / 60" % [quarry.remaining,quarry.timber]
			if body.crouch_pose:hud.text += "     F9   Crouch   /   "+body.crouch_pose.NAMES[body.crouch_pose.choice]
		if paused: hud.text += "\nPaused     Click or press Esc to resume"
		elif not infected.note.is_empty(): hud.text += "\n"+infected.note
		elif toast_time > 0.: hud.text += "\n"+toast
		elif infected.hp == 0 or infected.player_hp == 0: hud.text += "\nT   Start another round"
		elif infected.state == infected.LOST: hud.text += "\nReturn to the open lane or press T"
		elif not body.human: hud.text += "\nP   Select the survivor for melee"
		elif not character.third and not character.hands: hud.text += "\nF   Raise hands for melee"
		else: hud.text += "\nAim at A and strike up close     U / O / Backspace work at any distance"
		hud.modulate = Color("ff9185") if infected.player_flash>0. else (Color("ffd69a") if infected.hit_flash>0. else Color.WHITE)
		return
	hud.text += "\nF1   Zombie A"
	if belt:
		hud.text=hud.text.replace("1–6   Stations","Alt + 1–6   Stations").replace("7   Steps     8   Ladder     9   Swim     0   Items","Alt + 7   Steps     Alt + 8   Ladder     Alt + 9   Swim     Alt + 0   Items")
		if supplies:hud.text+="\nTab   Tools     1   Drink     2–5   Eat     6–8   Read     9–0   Empty"
		else:hud.text+="\nWheel or 1–0   Toolbelt     2   Hatchet     8–0   Empty     Alt + wheel   FOV     Tab   Supplies"
	if zone()==5:hud.text=hud.text.replace("Left place   Right remove","Right place   Del remove")
	if body.human and body.uses_current_survivor():
		hud.text+="\nF2   Compare survivor     Active   /   "+("57-bone rig" if rig_enabled else "Current")
		if rig_enabled:
			var state := "Shared pose"
			if presentation.independent:
				state = "Independent "+player_rig.locomotion.action_name.to_lower()
			hud.text+="   /   "+state+"     F3   Bones in third person"
		hud.text+="\n"+_hand_name()
		if not character.held_item:
			hud.text+="\nLeft click   Punch     Hold L   Point"
		elif body.carry_pose and Motion.SWING.has(character.held_item):
			hud.text+="     Left click   "+("Tap" if character.held_item==4 else "Swing")
		elif body.carry_pose and character.held_item==401:
			hud.text+="     Left click   "+("Pour" if _motion.bucket.next_pour else "Scoop")+" pose"
			if _motion.bucket.next_pour and not bench.enabled:hud.text+="     Right click   Pour"
	if zone()==0 and course.sample==null:hud.text+="\nK   Anatomy reference   /   Relaxed, T-pose, restore"

func _start_encounter() -> void:
	var script := load("res://addons/addon_character_calibration/infected/lab_actor.gd") as Script
	if not script or not script.can_instantiate():
		say("Zombie A study unavailable")
		return
	var opponent = script.new()
	opponent.name = "ZombieA"
	add_child(opponent)
	# Live rounds use their own sequence. A replay uses a fixed local seed.
	var trial_seed := Time.get_ticks_usec() if interactive else 417
	var classic := "--zombie-classic" in OS.get_cmdline_user_args()
	var resistant := resistant_zombie and "--zombie-light" not in OS.get_cmdline_user_args() \
		and "--zombie-pivot" not in OS.get_cmdline_user_args()
	var upright := upright_zombie and "--zombie-low" not in OS.get_cmdline_user_args()
	if not opponent.setup(player,trial_seed,classic,resistant,upright):
		opponent.queue_free()
		say("Zombie A requires the survivor and TerraForest native movement")
		return
	if opponent.pressure and "--zombie-pivot" in OS.get_cmdline_user_args():
		opponent.pressure.moving_turns = false
	_bench_before = bench.enabled
	bench.enabled = false
	travel = -1
	toast_time = 0.
	infected = opponent
	body.fit_view_vest = material_contacts
	if body.crouch_pose:
		body.crouch_pose.working = body_study and material_contacts
		if body.crouch_pose.working:body.select_crouch(body.crouch_pose.Stance.WORKING)
	if body_study and not single_pass_arms and material_contacts and _foreground and not _arm_pass:
		_arm_pass = load("res://addons/player_runtime/first_person_view.gd").new()
		add_child(_arm_pass)
		_arm_pass.prepare_layer(self)
	if material_contacts:_mount_samples()
	_round_pending = true
	refresh_readouts()

func _toggle_voice() -> void:
	_voice_wanted = not _voice_wanted
	if infected.voice:
		infected.voice.stop()
		infected.voice.queue_free()
		infected.voice = null
	if not _voice_wanted or _voice_loading:return
	# Only the explicit F5 trial requests samples. Drain a pending load
	# even if the player leaves or cancels it before the next frame.
	if ResourceLoader.load_threaded_request(VOICE_SCRIPT,"GDScript")!=OK:
		_voice_wanted = false
		say("Zombie A voice unavailable")
		return
	_voice_loading = true
	while ResourceLoader.load_threaded_get_status(VOICE_SCRIPT)==ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		await get_tree().process_frame
	var source := ResourceLoader.load_threaded_get(VOICE_SCRIPT) as GDScript
	var bank:Array[AudioStreamWAV] = []
	if source and source.can_instantiate() and _voice_wanted and infected:
		bank = await source.samples(get_tree())
	_voice_loading = false
	if not _voice_wanted or not infected:return
	if bank.is_empty():
		_voice_wanted = false
		say("Zombie A voice unavailable")
		return
	infected.voice = source.new()
	infected.actor.add_child(infected.voice)
	infected.voice.setup(view,Time.get_ticks_usec() if interactive else 741,bank)
	infected.voice.stream_paused = paused
	refresh_readouts()

func _leave_encounter() -> void:
	_held_strike = -1
	if body.crouch_pose:body.crouch_pose.working = false
	body.select_crouch(0)
	body.fit_view_vest = false
	_torch_choice = 3
	_rack_choice = 0
	moving_grip = false
	_motion.arc = null
	long_axe = false
	if quarry:
		quarry.queue_free()
		quarry = null
	if pick:
		if pick.mounted:_motion.cancel(character)
		pick.release(character)
		pick = null
	_voice_wanted = false
	if handling:
		handling.leave(self)
		handling = null
	if not infected: return
	infected.release()
	infected = null
	hud.modulate = Color.WHITE
	_round_pending = false
	bench.enabled = _bench_before
