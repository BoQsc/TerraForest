# SPDX-License-Identifier: 0BSD
extends Node
# Local player host. The active addon drives movement and presentation.
const Selection = preload("res://addons/player_runtime/view_selection.gd")
const Supplies=preload("res://addons/player_runtime/held_supplies.gd")
var selection := Selection.new()
var _prepared_revision:=-1
var _warm_tools:Array[Mesh]=[]
var _sample:MeshInstance3D
var feel: Selection.Provider
var _rig_mode:int
var _saved_overview:=false
var _saved_eye:=Vector3.ZERO
var _last_position:=Vector3.INF
var feel_enabled:=true
var _apply_pose:=true
var feel_toggle:CheckButton
var feel_settings_path:="user://player_feel_trial.cfg"
var _original_default_fov:float
var _feel_base_fov:=75.0
var _feel_fov:=0.0
var _last_feel_fov:=-1.0
var _feel_yaw:=0.0
var game:Node
var network_character:Node3D
var _original_third:=false
var enabled:=false
var active:=false
var overview:=false
var editor_camera:Camera3D
var overview_distance:=32.0
var zoom_distance:=3.4
var orbit_yaw:=0.0
var orbit_pitch:=-0.85
var _bound_overview:=false
var _overview_environment:Environment
var _overview_fog_density:=0.0
var settings_path:="user://player_view.cfg"
var arm:SpringArm3D
var third_camera:Camera3D
var aim_point:=Vector3.ZERO
var correction_offset:=Vector3.ZERO
var entry=preload("res://addons/player_runtime/entry_fly_in.gd").new()
func _init()->void:
	set_process(false)
	set_physics_process(false)
func select_initial(args: PackedStringArray, temporary: bool) -> bool:
	var local: bool = not temporary and not ProjectSettings.get_setting("terraforest/offscreen_session", false)
	# The world browser rebuilds the session arguments on each new scene.
	# Keep a process override available for comparisons through the browser.
	feel = selection.open(args + OS.get_cmdline_user_args(), settings_path if local else "")
	if feel == null: return false
	if not selection.message.is_empty(): push_warning(selection.message)
	return true

func switch_view(id: String, persist:=true) -> Error:
	if id == selection.active: return OK
	if network_character!=null:return ERR_BUSY
	if game.motion_driver!=null or game.world_vehicle.driving or editor_camera!=null or entry.active:
		return ERR_BUSY
	var next := selection.create(id)
	if next == null: return ERR_UNAVAILABLE
	var scene := _new_character(next)
	if next.character_scene!=null and scene==null:return ERR_CANT_CREATE
	var error := selection.save(id) if persist else OK
	if error != OK:
		if scene!=null:scene.free()
		return error
	_clear_feel()
	if game.character_driver!=null:_leave_character()
	feel = next
	selection.active = id
	selection.message = ""
	if scene!=null:_enter_character(scene)
	_sync_feel()
	refresh_processing()
	update()
	game.session_menu.sync_view_controls()
	return OK

func _new_character(provider:Selection.Provider) -> Node3D:
	if provider.character_scene==null:return null
	var node:=provider.character_scene.instantiate()
	if node is Node3D and node.has_method("can_mount") and node.can_mount(game.player,game.character_driver!=null):return node
	if node!=null:node.free()
	return null

func current_fov() -> float:
	if game.character_driver!=null: return game.character_driver.view.fov
	return game.camera.fov

func default_fov() -> int:
	var scene:Node3D = game.character_driver
	if scene!=null and scene.has_method("default_fov"):
		return roundi(scene.default_fov())
	return roundi(_original_default_fov)

func set_fov_lock(locked:bool, degrees:int) -> Error:
	var was_locked := selection.fov_locked
	var error := selection.set_fov_lock(locked, degrees)
	if error != OK: return error
	if locked or was_locked:
		_apply_camera_fov(was_locked)
		if game.character_driver!=null: _sync_character_fov()
	return OK

func _apply_camera_fov(was_locked:bool) -> void:
	# Retain Original's lens without a temporary landing or recoil pulse.
	if not was_locked and not is_equal_approx(game.camera.fov, _last_feel_fov):
		_feel_base_fov = game.camera.fov
	_last_feel_fov = -1.0
	_feel_fov = 0.0
	game.camera.fov = float(selection.fixed_fov) if selection.fov_locked else _feel_base_fov
	third_camera.fov = game.camera.fov

func _sync_character_fov() -> void:
	var scene:Node3D = game.character_driver
	if scene.has_method("set_fov_override"):
		scene.set_fov_override(selection.fixed_fov if selection.fov_locked else 0)

func _ladder_frame(batch:Node3D,rid:RID)->Transform3D:
	var row:PackedFloat32Array=batch.get_instance(batch.placement_for_body(rid))
	if row.size()!=12:return Transform3D(Basis.IDENTITY,Vector3.INF)
	var frame:=Transform3D(Vector3(row[0],row[4],row[8]),Vector3(row[1],row[5],row[9]),
		Vector3(row[2],row[6],row[10]),Vector3(row[3],row[7],row[11]))
	return batch.global_transform*frame

func _swim_axis()->float:
	return game.controls.vertical() if game.app_focused and game._movement_input_available() else 0.0

# Only the exposed bottom quarter of an upright stair can bridge a
# terrain seam. Slabs and walls can share its chunk and collision RID.
static func _stair_entry(hit:Dictionary,motion:Vector3,blocks:Node3D)->bool:
	if hit.collider==null or hit.collider.get_parent()!=blocks:return false
	var top:Vector3=hit.position
	var cell:=Vector3i(top.floor())
	if absf(top.y-cell.y-.25)>.002:return false
	var block:Dictionary=blocks.decode_block(blocks.get_cell(cell))
	if block.get("shape",0)!=3:return false
	var uphill:Vector3=blocks.shape_orientation(block.rotation)*Vector3.BACK
	return uphill.dot(motion)>0.0

# One ownership scan for the whole inventory, independent of which
# presentation is active. The catalog and pickup system already own meshes.
func prepare_equipment(force:=false)->void:
	if not game.startup_complete or game.shutdown_requested:return
	var hud:Node=game.player_hud
	var bag:RefCounted=hud.inventory
	if not bag or (not force and _prepared_revision==bag.get_revision()):return
	_prepared_revision=bag.get_revision()
	var state:Dictionary=hud.state if hud.state.get("revision",-1)==_prepared_revision else bag.snapshot()
	var items:Dictionary={}
	for row:Dictionary in state.slots:
		if row.count>0:items[row.item]=true
	_warm_tools.clear()
	for id:int in items:
		var mesh:Mesh=hud.addon_catalog.mesh_for(id) if hud.addon_catalog else null
		if not game.loading_active or not game.character_driver:continue
		if not mesh and hud.tool_names.has(id):mesh=game.pickups.meshes.get(id)
		if mesh and not _warm_tools.has(mesh):_warm_tools.append(mesh)
	if game.combat.weapon_addon:game.combat.weapon_addon.inventory_changed(items)

func preparing_equipment()->bool:
	return _sample!=null or not _warm_tools.is_empty() or (game.combat.weapon_addon!=null and game.combat.weapon_addon.warming())

# Use the same camera and material overrides as live play. A single
# temporary mesh slot cycles the catalog references, never the player's
# hand, item selection or animation state.
func warm_equipment()->void:
	var renderer:Node=game.first_person_view
	var parts:RefCounted=renderer.parts
	var addon:RefCounted=game.combat.weapon_addon
	if addon and addon.warming():
		_end_sample()
		addon.warm_loading()
		return
	if _warm_tools.is_empty():
		_end_sample()
		return
	if DisplayServer.get_name()=="headless" or not game.character_driver or not parts or not game.character_driver.view.current \
			or not game.loading_layer.visible or game.loading_layer.layer<=renderer.canvas.layer:
		_warm_tools.clear()
		_end_sample()
		return
	var mesh:Mesh=_warm_tools.pop_back()
	if not _sample:
		_sample=MeshInstance3D.new()
		game.character_driver.view.add_child(_sample)
	_sample.mesh=mesh
	var bounds:=mesh.get_aabb()
	var basis:=Basis.IDENTITY.scaled(Vector3.ONE*.2/maxf(.001,bounds.get_longest_axis_size()))
	_sample.transform=Transform3D(basis,Vector3(0,0,-.5)-basis*bounds.get_center())
	parts.replace_arms(_sample)

func _end_sample()->void:
	if is_instance_valid(_sample):_sample.free()
	_sample=null

var _carrying_world_weapon:=false
var _torch:Node3D
var _torch_socket:Node3D

func _return_torch()->void:
	if not is_instance_valid(_torch):return
	_torch.set_burning(false)
	_torch.reparent(_torch_socket,false)
	_torch.transform=Transform3D.IDENTITY
	_torch=null
	_torch_socket=null

func _light_torch(scene:Node3D)->void:
	# Keep the existing light, animated flame and sound source together.
	# The local and predicted hands use a pickup mesh with a different origin.
	if not _torch:
		_torch=game.tool_view.human.torch_effects
		_torch_socket=_torch.get_parent()
		_torch.reparent(scene.held_visual,false)
	var bounds:AABB=scene.held_visual.mesh.get_aabb()
	var crown:=bounds.get_center()
	crown.y=bounds.end.y
	_torch.position=crown-Vector3.UP*.36
	_torch.set_burning(true)

func _world_weapon(scene:Node3D,item:int)->bool:
	return item in [8,9] and scene!=null and scene.survivor and scene.third and game.combat.weapon_addon!=null \
		and game.combat.weapon_addon.enabled and item in game.combat.weapon_addon.ASSETS

func _carry(item:int)->void:
	if _torch and item!=6:_torch.set_burning(false)
	var scene:Node3D=game.character_driver
	var world:=_world_weapon(scene,item)
	if game.combat.weapon_addon:
		game.combat.weapon_addon.show_world_item(item if world or network_character!=null else 0,world)
	if network_character!=null:
		scene=network_character
		if scene.carry_firearm(item,_carry):return
	elif world:
		_carrying_world_weapon=true
		if scene.carry_firearm(item,_carry):return
	elif _carrying_world_weapon:
		_carrying_world_weapon=false
		if scene and scene.firearm and scene.firearm.current:scene.firearm.release_visual()
	if scene==null or not scene.has_method("hold_item"):return
	Supplies.carry(scene,game.tool_view.presenter,item,game.pickups.item_catalog,game.pickups,game.tool_view.water_fraction())
	if item==6 and scene.held_item==6:_light_torch(scene)

func _enter_character(scene:Node3D)->void:
	_saved_overview=overview
	_saved_eye=game.camera.position
	overview=false
	active=false
	_bound_overview=false
	arm.process_mode=Node.PROCESS_MODE_DISABLED
	game.terrain.render_view=Vector3.INF
	game.terrain.render_projection_scale=1.0
	game._clear_motion()
	game.pointer.hide()
	game.terrain.set_attack_active(false)
	_rig_mode=game.tool_view.process_mode
	game.tool_view.hide()
	game.tool_view.process_mode=Node.PROCESS_MODE_DISABLED
	# Record the original standing shape before the alternate motor crouches.
	game.movement.update_crouch(game.player,game.crouched)
	game.character_driver=scene
	scene.mount(game.player,not selection.settings_path.is_empty(),15)
	if game.fly:scene.begin_flight()
	if scene.has_method("show_equipment"):
		game.player_hud.character_panel.equipment_presented.connect(scene.show_equipment)
		scene.show_equipment(game.player_hud.equipment.snapshot(1).slots)
	if scene.has_method("configure_traversal"):
		scene.configure_traversal(game.world_catalog.ladder.collection,_ladder_frame,game._player_water_depth,_swim_axis)
	if scene.has_method("configure_stair_entry"):
		scene.configure_stair_entry(_stair_entry.bind(game.structures.blocks))
	var source:RefCounted=scene.action_presenter() if scene.has_method("action_presenter") else null
	if source:game.tool_view.bind_presenter(source)
	else:
		game.tool_view.cancel_attack()
		game.tool_view.human.cancel_item_use()
	_carry(game.equipped_tool)
	_sync_character_fov()
	scene.look_yaw=game.yaw
	scene.look_pitch=game.pitch
	scene.view.rotation.x=game.pitch
	game.water_camera.restore()
	scene.view.environment=game.camera.environment
	_bind_view(scene.view)
	game.first_person_view.bind_character(scene)
	prepare_equipment(true)
	_last_position=Vector3.INF
	set_physics_process(true)

func start_prediction()->void:
	var scene:Node3D=game.character_driver
	_leave_character(true)
	# Keep the compatibility renderer suspended during prediction.
	game.tool_view.hide()
	game.tool_view.process_mode=Node.PROCESS_MODE_DISABLED
	network_character=scene
	scene.firearm_ready.connect(_bind_firearm)
	scene.view=game.camera
	# The two providers store separate preferences. Keep Survivor's view
	# across the motor handoff without overwriting Original's setting.
	_original_third=enabled
	scene.body.first_person(not scene.third)
	scene.presentation.valid=false
	scene.hide()
	game.first_person_view.bind_character(scene)
	# A third-person offline draw can have created this presenter already.
	if scene.firearm:_bind_firearm(scene.firearm)
	_carry(game.equipped_tool)
	set_enabled(scene.third,false)

func _bind_firearm(channel:Node3D)->void:
	game.tool_view.bind_firearm(channel)
	game.first_person_view.bind_character(network_character)

func show_prediction(delta:float,show_player:bool)->bool:
	if not network_character or not game.tool_view.presenter:return false
	network_character.visible=show_player
	if show_player:
		var pawn:CharacterBody3D=game.player
		network_character.present_replica(delta,pawn.global_position+correction_offset,pawn.get_real_velocity(),pawn.is_on_floor(),game.crouched)
	else:game.tool_view.presenter.cancel()
	return true

func end_prediction()->void:
	if not network_character:return
	_return_torch()
	var scene:=network_character
	network_character=null
	enabled=_original_third
	game.session_menu.third_person_toggle.set_pressed_no_signal(enabled)
	game.first_person_view.bind_character(null)
	game.tool_view.bind_firearm(null)
	game.tool_view.process_mode=_rig_mode
	if game.tool_view.presenter:game.tool_view.bind_presenter(null,false)
	scene.free()
	if game.shutdown_requested:return
	_enter_character(_new_character(feel))
	refresh_processing()
	update()

func _leave_character(keep_view:=false)->void:
	_return_torch()
	_end_sample()
	_warm_tools.clear()
	if game.combat.weapon_addon:game.combat.weapon_addon.leave_character()
	if _carrying_world_weapon:
		_carrying_world_weapon=false
		if game.character_driver.firearm:game.character_driver.firearm.release_visual()
	set_physics_process(false)
	var scene:Node3D=game.character_driver
	game.character_driver=null
	game.first_person_view.bind_character(null)
	if not keep_view and game.tool_view.presenter:game.tool_view.bind_presenter(null)
	_bind_view(game.camera)
	scene.unmount()
	if not keep_view:scene.free()
	game.camera.position=_saved_eye
	game.camera.rotation=Vector3(game.pitch,0,0)
	game.player.rotation.y=game.yaw
	game.crouched=game.movement.update_crouch(game.player,game.crouched)
	game.camera.position.y=1.0 if game.crouched else 1.68
	game.movement.refresh_contacts(game.player)
	overview=_saved_overview
	game.tool_view.process_mode=_rig_mode
	game.tool_view.human.set_third_person(false)
	game.tool_view.transform=Transform3D.IDENTITY
	game.tool_view.visible=not game.session_menu.visible_ui() and not game.player_hud.inventory_open
	_feel_yaw=game.camera.global_rotation.y

func _physics_process(delta:float)->void:
	if game.character_driver==null or game.loading_active or game.shutdown_requested or game.needs_floor_spawn or game.player_life.dead or game.world_vehicle.driving:return
	var scene:Node3D=game.character_driver
	var at:Vector3=game.player.global_position
	scene.look_yaw=game.yaw
	scene.look_pitch=game.pitch
	if at.distance_squared_to(_last_position)>4.0:scene.reset_pose()
	_last_position=at
	scene.sample(delta)
	game.camera.position.y=scene.eye_actual

func _sync_feel() -> void:
	_apply_pose = feel.character_scene==null and feel_enabled
	if feel_toggle != null:
		feel_toggle.visible = feel.optional_feel
		feel_toggle.set_pressed_no_signal(feel_enabled)

func prepare(world:Node)->void:
	game=world
	_original_default_fov = game.camera.fov
	set_physics_process(false)
	game.player_hud.hud_refreshed.connect(prepare_equipment)
	game.tool_view.equipped.connect(func(item:int):_carry(item);_clear_feel();refresh_processing())
	if not game.temporary_world and not settings_path.is_empty() and not ProjectSettings.get_setting("terraforest/offscreen_session",false):
		var feel_config:=ConfigFile.new()
		if feel_config.load(feel_settings_path)==OK:feel_enabled=feel_config.get_value("feel","enabled",true)==true
	_sync_feel()
	_feel_yaw=game.camera.global_rotation.y
	game.player_hud.character_panel.portrait.selection=selection
	game.player_hud.character_panel.equipment_presented.connect(game.tool_view.human.clothing.set_slots)
	game.tool_view.human.clothing.set_slots(game.player_hud.equipment.snapshot(1).slots)
	arm=SpringArm3D.new();arm.name="ThirdPersonBoom"
	# Sweep from the eye to the shoulder view, rather than starting an offset
	# sweep on the far side of a thin wall beside the player's shoulder.
	arm.rotation=Vector3(-atan2(.25,3.4),atan2(.6,3.4),0)
	arm.spring_length=3.4;arm.margin=.08;arm.collision_mask=15|(1<<16)|(1<<18)
	var sphere:=SphereShape3D.new();sphere.radius=.22;arm.shape=sphere
	game.camera.add_child(arm);arm.add_excluded_object(game.player.get_rid())
	third_camera=Camera3D.new();third_camera.name="ThirdPersonCamera";third_camera.near=.08;arm.add_child(third_camera)
	arm.process_mode=Node.PROCESS_MODE_DISABLED
	if selection.fov_locked: _apply_camera_fov(false)
	var value:=false
	if not settings_path.is_empty() and not ProjectSettings.get_setting("terraforest/offscreen_session",false):
		var config:=ConfigFile.new()
		if config.load(settings_path)==OK:value=bool(config.get_value("camera","third_person",false))
	set_enabled(value,false)
	entry.prepare(self)
	if feel.character_scene!=null:
		var scene:=_new_character(feel)
		if scene==null:
			game._abort_startup(ERR_CANT_CREATE,"Could not bind the selected player.")
			return
		_enter_character(scene)
		refresh_processing()
	game.session_menu.sync_view_controls()
func set_enabled(value:bool,persist:bool=true)->void:
	enabled=value
	if persist and not settings_path.is_empty() and not ProjectSettings.get_setting("terraforest/offscreen_session",false):
		var config:=ConfigFile.new();config.load(settings_path)
		config.set_value("camera","third_person",enabled);config.save(settings_path)
	refresh_processing()
	if not is_instance_valid(game) or third_camera==null:return
	game.session_menu.third_person_toggle.set_pressed_no_signal(enabled)
	update()
func _bind_view(view:Camera3D)->void:
	view.make_current()
	game.vegetation.camera=view
	game.vegetation.collision_camera=game.camera
	var distant:bool=overview or entry.active or view==editor_camera
	game.ecosystem.camera=game.camera if distant else view
	game.ground_cover.camera=game.camera if distant else view
	game.ground_cover.boulder_camera=view
	game.vegetation.set_visual_distance(3500.0 if (overview and view==third_camera) or entry.active or view==editor_camera else 0.0)
	var canopy:Node=game.get_node_or_null("CanopyShadows")
	if canopy!=null:canopy.camera=view
	game.water_camera.configure(view,game.lakes)
	if view==third_camera or view==editor_camera:
		# configure() first restores the old camera's dry environment. An
		# overview opened while swimming must not inherit its underwater fog.
		view.environment=game.camera.environment
		if view==third_camera and overview:
			var source:Environment=view.environment if view.environment!=null else game.get_world_3d().environment
			_overview_environment=source.duplicate() if source!=null else Environment.new()
			_overview_fog_density=_overview_environment.fog_density
			view.environment=_overview_environment
	game.water_camera.update()
func set_overview(value:bool)->void:
	if overview==value:return
	overview=value
	if value:
		orbit_yaw=game.player.global_rotation.y;zoom_distance=3.4
	game._clear_motion()
	refresh_processing()
	game.session_menu.overview_toggle.set_pressed_no_signal(value)
	game.terrain.schedule_timer=0.0
	update()

func consume(event:InputEvent)->bool:
	# Only forward look deltas. The world owns key bindings, buttons and wheel.
	if game.character_driver!=null:
		if not event is InputEventMouseMotion or game.world_vehicle.driving or editor_camera!=null:return false
		if not game.app_focused or game.loading_active or game.shutdown_requested or not game._movement_input_available() or Input.mouse_mode!=Input.MOUSE_MODE_CAPTURED:return false
		var scene:Node3D=game.character_driver
		scene.look(event.screen_relative)
		game.yaw=scene.look_yaw
		game.pitch=scene.look_pitch
		game.player.rotation.y=game.yaw
		game.camera.rotation=Vector3(game.pitch,0,0)
		return true
	if not overview or not active or not game.app_focused or game.loading_active or game.shutdown_requested or game.session_menu.visible_ui() or game.player_hud.inventory_open or Input.mouse_mode!=Input.MOUSE_MODE_CAPTURED:return false
	if event is InputEventMouseMotion:
		orbit_yaw-=event.relative.x*.0025
		orbit_pitch=clampf(orbit_pitch-event.relative.y*.0025,-1.48,-.3)
		return true
	if event is InputEventMouseButton:
		if event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			overview_distance=clampf(overview_distance*(.8 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1.25),3.4,1800)
		return true
	return event is InputEventKey and event.physical_keycode in [KEY_E,KEY_K,KEY_J,KEY_V,KEY_G]

func update(delta:float=0.0)->void:
	if game.character_driver!=null:
		var scene:Node3D=game.character_driver
		# V and live addon changes can swap views without an equipment event.
		if _carrying_world_weapon!=_world_weapon(scene,game.equipped_tool):_carry(game.equipped_tool)
		# A hidden parent also hides its camera children. Permit a covered
		# warm-up without advancing the motor or taking the eye.
		var warming:bool=game.loading_active and (_sample!=null or (game.combat.weapon_addon!=null and game.combat.weapon_addon.previewing()))
		scene.visible=(not game.loading_active or warming) and not game.player_life.dead and not game.world_vehicle.driving and editor_camera==null
		if game.world_vehicle.driving and not game.camera.current:_bind_view(game.camera)
		if scene.visible and not warming:
			if not scene.view.current:_bind_view(scene.view)
			if game.tool_view.presenter:scene.present(Engine.get_physics_interpolation_fraction(),delta)
			else:scene.present(Engine.get_physics_interpolation_fraction())
		elif game.tool_view.presenter:game.tool_view.presenter.cancel()
		return
	feel.update_camera(self,game,delta)

func refresh_processing()->void:set_process(_apply_pose or enabled or overview or entry.pending or entry.active or (is_instance_valid(game) and (game.character_driver!=null or game.equipped_tool==9)))
func _input(event:InputEvent)->void:
	if entry.consume(event):get_viewport().set_input_as_handled()
func _process(delta:float)->void:
	if game.character_driver!=null:
		# A mounted character owns its camera. Keep the saved wake request
		# until the entry controller can hand that camera back to play.
		if entry.waking or (entry.pending and entry.wake_pending):
			entry.step(delta)
		elif entry.pending and not game.loading_active:
			entry.pending=false
			game.loading_layer.hide()
		update(delta)
		return
	entry.step(delta)
	update(delta)
	_step_feel(delta)

func set_feel_enabled(value:bool,persist:bool=true)->void:
	feel_enabled=value;_clear_feel();_sync_feel();refresh_processing()
	if persist and is_instance_valid(game) and not game.temporary_world and not settings_path.is_empty() and not ProjectSettings.get_setting("terraforest/offscreen_session",false):
		var config:=ConfigFile.new();config.set_value("feel","enabled",value);config.save(feel_settings_path)
func _clear_feel()->void:
	feel.reset()
	if is_instance_valid(game) and game.combat!=null:game.combat.pistol_trial.reset_motion()
	if not is_instance_valid(game):return
	if is_equal_approx(game.camera.fov,_last_feel_fov):game.camera.fov=_feel_base_fov
	_feel_fov=0;_last_feel_fov=-1
	if not active:game.tool_view.transform=Transform3D.IDENTITY
	_feel_yaw=game.camera.global_rotation.y
func shot_feedback()->void:
	if _apply_pose and not active and not entry.blocks_actions():feel.shot(game.tool_view.human.rifle_aiming)
func _step_feel(delta:float)->void:
	if editor_camera!=null or game.character_driver!=null:return
	feel.present_equipment(self,game,delta,selection.fov_locked)

func _notification(what:int)->void:
	if what==NOTIFICATION_WM_WINDOW_FOCUS_OUT and not ProjectSettings.get_setting("terraforest/offscreen_session",false):
		entry.held_buttons=0
		if entry.waking:entry.finish()
