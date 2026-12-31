# SPDX-License-Identifier: 0BSD
extends RefCounted
## Input/presentation binding only. The shared clock and native component own
## physical integration; UI events never write its velocity or body transform.
var _game:WeakRef
var _owner:WeakRef
var _collider:CollisionShape3D
var _standing:=1.8
var _saved:Dictionary={}
var _modes:Dictionary={}
var _flags:Dictionary={}
var _buttons:Dictionary={}
var _selection:Resource
var _selection_checked:=false
var _eye_height:=1.68
var _entity:=0
var _held_button:=0
var _held_slot:=-1
var _held_item:=-1
var _second_click:Dictionary={}
var _dig_view:=-1
var _dig_swing:=0
var _dig_deadline:=0
var _dig_recovered_at:=0
var activity:RefCounted
func seated()->bool:return activity!=null and activity.seated()
func player_near(point:Vector3,distance:float)->bool:
	var owner:RefCounted=_owner.get_ref() if _owner!=null else null
	if owner!=null:
		for position:Vector3 in owner.physical_positions():
			if position.distance_squared_to(point)<distance*distance:return true
	return false
func bind(game:Node,owner:RefCounted)->bool:
	if _game!=null or game==null or owner==null or game.motion_driver!=null or game.loading_active or game.shutdown_requested or game.world_vehicle.driving or game.player_view.entry.blocks_actions():return false
	for child:Node in game.player.get_children():
		if child is CollisionShape3D and child.shape is CapsuleShape3D:_collider=child;break
	if _collider==null:return false
	# Network prediction and the local lab must never integrate one body together.
	var local_view:=""
	if game.get("character_driver")!=null:
		local_view=game.player_view.selection.active
		var scene:Node3D=game.character_driver
		if not scene.has_method("present_replica"):return false
		if not scene.survivor and not scene.change_model(true):return false
		game.player_view.start_prediction()
	game.world_item_use.cancel();game.world_attack.cancel();game.terrain_placement.cancel()
	game.vehicle_radial.cancel()
	_standing=_collider.shape.height;_game=weakref(game);_owner=weakref(owner)
	_eye_height=game.camera.position.y
	for name:String in ["SPRINT","JUMP","CROUCH"]:_flags[name]=ClassDB.class_get_integer_constant("NativePlayerReplica",name)
	_saved={"layer":game.player.collision_layer,"mask":game.player.collision_mask,"fly":game.fly,"hud":game.player_hud.enabled,"survival":game.player_hud.survival_active}
	if not local_view.is_empty():_saved.local_view=local_view
	_saved.building=game.structure_mode;_saved.prefab=game.structure_prefab_index;_saved.rotation=game.structure_rotation
	_saved.hud_visible=game.player_hud.visible;game.player_hud.show()
	# Joining always uses the ordinary paid toolbelt. The offline editor mode
	# would otherwise disable object placement and the shared reload animation.
	_saved.developer=game.session_menu.developer
	if _saved.developer:game.session_menu.toggle_developer()
	game.package_context.packages.changed.connect(_catalog_changed)
	_saved.navigation={}
	for key:String in game.session_menu.navigation:
		var button:Button=game.session_menu.navigation[key];_saved.navigation[key]=button.disabled
		button.disabled=key not in ["Session","Graphics","Usage","Multiplayer","Authoring","Addons"] and not (key=="Building" and construction_available())
	_saved.mode_disabled=game.session_menu.mode_button.disabled;game.session_menu.mode_button.disabled=true
	for button:BaseButton in game.session_menu.pages.Session.find_children("*","BaseButton",true,false):
		_buttons[button]=button.disabled;button.disabled=true
	game.player_hud.set_open(false);game.player_hud.enabled=inventory_available()
	# The shared clock replaces only the solo combat tick. Disabling the
	# subtree also stalls spatial voices and the lifetime of impact marks.
	_saved.combat_physics=game.combat.is_physics_processing()
	game.combat.set_physics_process(false)
	for key:String in ["actors","zombies","player_actions","world_vehicle","pickups"]:
		var node:Node=game.session_menu.player_actions if key=="player_actions" else game.get(key)
		if is_instance_valid(node):_modes[key]=node.process_mode;node.process_mode=Node.PROCESS_MODE_DISABLED
	game.fly=false;game.motion_driver=self;game._clear_motion()
	game.player_hud.session_hint=item_hint
	game.player_hud.refresh_action_hint()
	game._refresh_frame_cap()
	game.tool_view.hide()
	return true
func inventory_available()->bool:
	var game:Node=_game.get_ref() if _game!=null else null
	if game==null:return false
	for name:String in ["transfer_request","craft_request","skill_request","equipment_request","use_request"]:
		if not game.player_hud.get(name).is_valid():return false
	return true
func construction_available()->bool:
	var game:Node=_game.get_ref() if _game!=null else null
	return game!=null and game.get("construction_inventory")!=null and game.construction_inventory.action_request.is_valid()
func _ground_available(game:Node,item:int)->bool:
	if not construction_available() or not game.construction_inventory.ground_request.is_valid():return false
	return item in game.mining_rewards.TERRAIN_ITEMS or (item in game.player_hud.GROUND_ITEMS and game.ground_enabled)
func item_hint(item:int)->String:
	var game:Node=_game.get_ref()
	var hud:Node=game.player_hud
	if shared_asset()!=null:return "Shared building | Right click to place | R to rotate"
	if not inventory_available():return "Movement only · Inventory unavailable in this session"
	if item==0:return "Empty hands | Left click to punch / dig | E interact" if game.world_attack.action_request.is_valid() else "Empty hands | E interact"
	if item>=401 and item<=411 and hud.bucket_request.is_valid():return "Water bucket | Left click to fill | Right click to pour | G drop"
	if item==501 and hud.vehicle_request.is_valid():return "Vehicle | Right click on level ground to place | G drop"
	var title:String=hud.tool_names.get(item,hud.MATERIALS.get(item,hud.RESOURCES.get(item,"Item")))
	if hud.addon_catalog!=null and hud.addon_catalog.can_use(item):return title+" | Left click to use | G drop"
	if item in hud.MATERIALS and construction_available():
		return title+" | Right click to build | R to rotate | G drop"
	if item in game.combat.WEAPONS and game.combat.session_reload.is_valid():return title+" | Hold left to fire | Right to aim | R reload | G drop"
	if hud.ItemCatalog.Objects.supports(item) and construction_available() and game.construction_inventory.object_request.is_valid():
		return title+" | Right click to place | R rotate | H grid/free | G drop"
	if _ground_available(game,item):return title+" | Right click to place"+(" using 1 wood" if item==210 else "")+" | G drop"
	if item in game.world_attack.TOOLS and game.world_attack.action_request.is_valid():
		return title+" | Hold left to gather"+(" | Right click to repair" if item==3 else "")+" | G drop"
	if item in hud.Consumables.ITEMS:return title+" | Left click to "+hud.Consumables.verb(item)+" | G drop"
	return title+" | No toolbelt action in co-op | G drop"
func refresh_authority_ui()->void:
	var game:Node=_game.get_ref() if _game!=null else null
	if game==null:return
	game.player_hud.enabled=inventory_available() and not game.session_menu.visible_ui()
	game.player_hud.refresh_action_hint()
	if game.session_menu.navigation.has("Building"):game.session_menu.navigation.Building.disabled=not construction_available()
	game.session_menu.refresh_server_access()
func sample(sequence:int,view:int=0)->PackedByteArray:
	var game:Node=_game.get_ref() if _game!=null else null;var owner:RefCounted=_owner.get_ref() if _owner!=null else null
	if game==null or owner==null:return PackedByteArray()
	var available:bool=not game.player_life.dead and game.app_focused and game._movement_input_available() and not game.loading_active and not game.shutdown_requested
	var direction:Vector3=game.controls.direction() if available else Vector3.ZERO
	var flags:=0
	if available:
		if game.controls.sprint():flags|=_flags.SPRINT
		if game.controls.held.has(KEY_SPACE):flags|=_flags.JUMP
		if game.controls.held.has(KEY_CTRL):flags|=_flags.CROUCH
	return owner.make_input(sequence,direction,game.yaw,game.pitch,flags,game.controls.vertical() if available else 0.0,view)
func present_local(delta:float)->void:
	var game:Node=_game.get_ref() if _game!=null else null
	if game==null:return
	game.crouched=game.movement.is_crouched()
	_eye_height=move_toward(_eye_height,1.0 if game.crouched else 1.68,delta*6.0)
	if not seated():game.camera.rotation.y=wrapf(game.yaw-game.player.rotation.y,-PI,PI)
	game.input_vector=game.controls.direction() if game.app_focused and game._movement_input_available() else Vector3.ZERO
	var velocity:Vector3=game.player.get_real_velocity();game.planar_speed=Vector2(velocity.x,velocity.z).length()
	game.terrain.focus=game.player.global_position;game.terrain.require_collision=true;game.terrain.travel_velocity=game.player.velocity
func await_pickaxe_contact(identity:int,view:int)->void:
	# The reply and terrain use separate channels. Either may arrive first.
	_dig_swing=identity
	_dig_view=view
	_dig_deadline=Time.get_ticks_msec()+6000
func finish_pickaxe_contact(identity:int,excavated:bool,recovery_ms:int=0)->void:
	if _dig_swing!=identity:return
	_dig_swing=0
	_dig_recovered_at=Time.get_ticks_msec()+recovery_ms
	if not excavated:_dig_view=-1
func _tool_waiting(game:Node)->bool:
	if game.terrain.pending_edit:return true
	if game.equipped_tool==1 and Time.get_ticks_msec()<_dig_recovered_at:return true
	var owner:RefCounted=_owner.get_ref() if _owner!=null else null
	if owner==null or _entity<=0:return false
	var state:Dictionary=owner.actor_state(_entity)
	if _dig_view>=0 and game.equipped_tool==1:
		if (_dig_swing>0 or state.get("view",-1)==_dig_view) and Time.get_ticks_msec()<_dig_deadline:return true
		_dig_view=-1
		_dig_swing=0
	return not state.get("input_ready",false)
func _remember_hold(game:Node,button:int)->void:
	_held_button=button;_held_slot=game.player_hud.active_slot;_held_item=game.equipped_tool
func defer_second_click(game:Node,finished:Dictionary,repair:bool)->bool:
	# Only the explicit second click already buffered by WorldAttack can
	# survive release. A held-button poll must never manufacture another hit.
	if not _tool_waiting(game):return false
	var expires:=_dig_deadline if finished.item==1 and _dig_view>=0 else Time.get_ticks_msec()+1200
	_second_click={"finished":finished,"repair":repair,"expires":expires,"aim":-game.camera.global_basis.z,"eye":game.camera.global_position}
	return true
func _resume_second_click(game:Node)->void:
	var prior:Dictionary=_second_click.finished
	var attack:RefCounted=game.world_attack
	if (Time.get_ticks_msec()>_second_click.expires or prior.identity!=attack.sequence
			or prior.binding!=attack.action_request or prior.epoch!=game.terrain.epoch
			or prior.slot!=game.player_hud.active_slot or prior.item!=game.equipped_tool
			or not attack.pending.is_empty() or not game._model_edit_available(true)
			or game.session_menu.visible_ui() or game.storage.opened or shared_asset()!=null
			or Input.mouse_mode!=Input.MOUSE_MODE_CAPTURED or _second_click.aim.dot(-game.camera.global_basis.z)<.98
			or _second_click.eye.distance_to(game.camera.global_position)>.4):
		_second_click.clear();return
	if _tool_waiting(game):return
	var repair:bool=_second_click.repair
	_second_click.clear()
	attack.attack(repair)
func _repeat_tool(game:Node)->void:
	# A fresh collision view needs its first acknowledged input. Keep the
	# existing held gesture through this gap, without queueing extra hits.
	if not game.world_attack.pending.is_empty() or Time.get_ticks_msec()<game.world_attack.next_attack or _tool_waiting(game):return
	if not game.world_attack.attack(_held_button==MOUSE_BUTTON_RIGHT):_held_button=0
func vehicle_action(id:int,slot:int)->void:
	var game:Node=_game.get_ref()
	var hud:Node=game.player_hud
	if not hud.vehicle_request.is_valid() or not inventory_available():
		game._show_lake_notice("Vehicle inventory unavailable in this session");return
	var result:Dictionary=hud.vehicle_request.call(id,slot,hud.inventory.snapshot().revision)
	if result.ok and not result.get("pending",false):hud.refresh()
	game._show_lake_notice(result.reason)

func world_input(event:InputEvent)->void:
	var game:Node=_game.get_ref() if _game!=null else null
	if event is InputEventMouseButton and event.button_index==_held_button and not event.pressed:_held_button=0
	if game==null or not game.app_focused or game.loading_active or game.shutdown_requested or game.session_menu.visible_ui() or game.player_hud.inventory_open or game.storage.opened:return
	if game._capture_mouse_click(event):return
	if not seated():game._look_input(event,false)
	if Input.mouse_mode!=Input.MOUSE_MODE_CAPTURED or game.player_life.dead or game.player_view.entry.blocks_actions() or game.player_view.overview:return
	if event is InputEventKey and (event.echo or event.ctrl_pressed or event.alt_pressed or event.meta_pressed or preload("text_input_focus.gd").owns(game.get_viewport())):return
	if event is InputEventKey and event.pressed and event.physical_keycode==KEY_E and activity!=null and activity.interact():return
	if seated():return
	if event is InputEventKey and event.pressed and event.physical_keycode==KEY_F and game.session_menu.tilde_down<0:
		var on:bool=game.headlamp.toggle()
		if game.player_hud.social!=null:game.player_hud.social.set_lamp(on)
		game._show_lake_notice("Headlamp on" if on else "Headlamp off");return
	if event is InputEventKey and event.pressed and event.physical_keycode in [KEY_1,KEY_2,KEY_3,KEY_4,KEY_5,KEY_6,KEY_7,KEY_8,KEY_9,KEY_0]:
		game.structure_mode=false;game.player_hud.equip(9 if event.physical_keycode==KEY_0 else event.physical_keycode-KEY_1);return
	var blocks:bool=construction_available() and game.structure_mode and game.structure_prefab_index<0
	if not blocks and shared_asset()==null and game.equipped_tool in game.combat.WEAPONS and game.combat.session_input(event):return
	if not blocks and shared_asset()==null and game.object_placement.handle_input(event):return
	if blocks and event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_RIGHT:
		game._edit_structure(false);return
	if shared_asset()==null and event is InputEventMouseButton and event.pressed:
		if game.equipped_tool==501 and event.button_index==MOUSE_BUTTON_RIGHT:
			vehicle_action(0,game.player_hud.active_slot);return
		if game.equipped_tool>=401 and game.equipped_tool<=411 and event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT] and game.player_hud.bucket_request.is_valid():
			var hud:Node=game.player_hud
			var result:Dictionary=hud.bucket_request.call(hud.active_slot,event.button_index==MOUSE_BUTTON_RIGHT,hud.inventory.snapshot().revision)
			if result.ok and not result.get("pending",false):hud.equip_inventory(hud.active_slot);game.tool_view.swing()
			game._show_lake_notice(result.reason);return
		if event.button_index==MOUSE_BUTTON_RIGHT and _ground_available(game,game.equipped_tool):
			var hud:Node=game.player_hud
			var result:Dictionary=game.construction_inventory.ground_request.call(hud.active_slot,game.equipped_tool,hud.inventory.snapshot().revision)
			if result.ok and not result.get("pending",false):hud.refresh()
			game._show_lake_notice(result.get("reason","Ground placement unavailable"));return
		var repair:bool=event.button_index==MOUSE_BUTTON_RIGHT and game.equipped_tool==3
		var catalog:RefCounted=game.player_hud.addon_catalog
		if event.button_index==MOUSE_BUTTON_LEFT and (game.equipped_tool in game.player_hud.Consumables.ITEMS or (catalog!=null and catalog.can_use(game.equipped_tool))) and inventory_available():
			game.world_item_use.begin();return
		if (event.button_index==MOUSE_BUTTON_LEFT or repair) and game.world_attack.action_request.is_valid() and game.equipped_tool in game.world_attack.TOOLS:
			_second_click.clear()
			if _tool_waiting(game):
				_remember_hold(game,event.button_index)
				if not game.world_attack.pending.is_empty():game.world_attack.attack(repair,true)
				elif game.equipped_tool==1 and Time.get_ticks_msec()<_dig_recovered_at:
					# A fresh press in the short gap after local animation
					# recovery has the same lifetime and aim checks as a buffered press.
					var prior:={"identity":game.world_attack.sequence,"item":1,"slot":_held_slot,"epoch":game.terrain.epoch,"binding":game.world_attack.action_request}
					if defer_second_click(game,prior,false):return
				if game.equipped_tool==1 and Time.get_ticks_msec()<_dig_recovered_at:return
				game.player_notices.notify("Waiting for the world update. Hold left click to gather when ready." if not repair else "Waiting for the world update before repairing.","input")
				return
			if game.world_attack.attack(repair,true) or not game.world_attack.pending.is_empty():_remember_hold(game,event.button_index)
			return
	if event is InputEventKey and event.pressed and event.physical_keycode==KEY_E:
		if game.player_hud.supply_collect_request.is_valid():game._interact_on_foot()
		return
	if shared_asset()==null and not blocks:
		if not event.is_pressed():return
		if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_RIGHT:
			if game.player_hud.ItemCatalog.Objects.supports(game.player_hud.active_item):
				game.player_notices.notify("Right click needs shared object placement. You can still drop this item with G.","input")
			elif game.equipped_tool in game.world_attack.TOOLS and game.world_attack.action_request.is_valid():
				game.player_notices.notify("Hold left click to dig or gather." if game.equipped_tool!=0 else "Equip a tool and hold left click to gather.","input")
			else:game.player_notices.notify(item_hint(game.equipped_tool),"input")
		elif event is InputEventKey and event.physical_keycode==KEY_R:
			game.player_notices.notify("R is unavailable for this selection in co-op.","input")
		return
	if event is InputEventKey and event.pressed and event.physical_keycode==KEY_R:
		game.structure_rotation=(game.structure_rotation+1)%(preload("res://addons/structures/shape_catalog.gd").rotation_count(game.structure_shape) if blocks else 4);game._invalidate_prefab_preview()
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_RIGHT and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
		var hit:Dictionary=game._structure_target(false)
		if not hit.is_empty():game._route_shared_placement(shared_asset(),hit.target,game.structure_rotation)
func shared_asset()->Resource:
	var game:Node=_game.get_ref() if _game!=null else null
	if game==null or not game.structure_mode or game.structure_prefab_index<0 or game.structure_prefab_index>=game.structure_prefabs.size():return null
	var asset:Resource=game.structure_prefabs[game.structure_prefab_index]
	if asset==_selection and _selection_checked:return _selection
	_selection=null;_selection_checked=false
	# M07 gameplay validates publication and private costs on the authority.
	# This selection boundary also serves ordinary installed definition packs,
	# which are not owned by M05's authoring-session placement store.
	if construction_available() and game.construction_inventory.prefab_request.is_valid() and preload("res://addons/tf_content/prefab_definition.gd").identity(asset).get("ok",false):
		_selection=asset;_selection_checked=true;return asset
	for provider:Dictionary in game.package_context.packages.entries("construction.authority"):
		if provider.value.owns_placement(asset):_selection=asset;_selection_checked=true;return asset
	return null
func _catalog_changed(_revision:int)->void:_selection=null;_selection_checked=false
func place_variant(asset:Resource)->Dictionary:
	var game:Node=_game.get_ref() if _game!=null else null
	if game==null:return {"ok":false,"reason":"Session view unavailable"}
	var owned:=false
	for provider:Dictionary in game.package_context.packages.entries("construction.authority"):
		owned=provider.value.owns_placement(asset) or owned
	if not owned:return {"ok":false,"reason":"Choose a variant published by this session"}
	game.session_menu.set_open(false)
	if game.session_menu.opened:return {"ok":false,"reason":"Resolve the authoring draft before placing"}
	game.structure_mode=true;game.model_tool.set_active(false)
	game.publish_authoring_variant(asset);game.structure_prefab_index=game.structure_prefabs.find(asset);game.structure_rotation=0
	game.player_hud.refresh_action_hint()
	game._invalidate_prefab_preview()
	return {"ok":true,"reason":"Aim to preview · R rotate · right mouse place through the host"}
func menu_input(event:InputEvent)->bool:
	if seated() and not _game.get_ref().session_menu.opened:
		if event is InputEventKey and event.physical_keycode in [KEY_G,KEY_TAB]:return true
		if event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:return true
	if event is InputEventKey:
		# Releases still reach the controller's existing _input handler first.
		if event.physical_keycode==KEY_M:return false
		return event.physical_keycode not in [KEY_W,KEY_A,KEY_S,KEY_D,KEY_SPACE,KEY_SHIFT,KEY_CTRL,KEY_F11,KEY_R,KEY_I,KEY_H,KEY_F,KEY_G,KEY_E,KEY_TAB,KEY_ESCAPE,KEY_1,KEY_2,KEY_3,KEY_4,KEY_5,KEY_6,KEY_7,KEY_8,KEY_9,KEY_0] and not preload("text_input_focus.gd").owns(_game.get_ref().get_viewport())
	if event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		# Let the session menu route wheel input to the active co-op toolbelt.
		var game:Node=_game.get_ref()
		return not game.session_menu.opened and not game.player_hud.enabled
	return false
func default_page()->String:return "Multiplayer"
static func _constrain_offset(body:CharacterBody3D,eye_height:float,offset:Vector3)->Vector3:
	if offset.length_squared()<.00000001:return Vector3.ZERO
	var origin:Vector3=body.to_global(Vector3(0,eye_height,0))
	var query:=PhysicsRayQueryParameters3D.create(origin,origin+offset,body.collision_mask,[body.get_rid()])
	query.hit_from_inside=true
	var hit:=body.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():return offset
	return offset.normalized()*maxf(0.0,origin.distance_to(hit.position)-.08)
func world_process(_delta:float)->void:
	var game:Node=_game.get_ref() if _game!=null else null
	if game==null or game.shutdown_requested:return
	var owner:RefCounted=_owner.get_ref() if _owner!=null else null
	# The chase camera sweeps from its previous position. Writing the driver's
	# eye pose here every frame would restart that sweep inside the car.
	if not seated():
		var offset:Vector3=owner.presentation_offset(_entity,_delta) if owner!=null and _entity>0 else Vector3.ZERO
		offset=_constrain_offset(game.player,_eye_height,offset)
		game.camera.position=Vector3(0,_eye_height,0)+game.player.global_basis.inverse()*offset
		game.player_view.correction_offset=offset
	if activity!=null:activity.present(_delta)
	game.water_camera.update()
	var shown:bool=shared_asset()==null and not game.loading_active and not seated()
	var mounted:bool=game.player_view.show_prediction(_delta,shown)
	game.tool_view.visible=shown and not mounted
	game.combat.session_hud(seated(),_delta)
	if game.ground_mode and not seated() and shared_asset()==null and _ground_available(game,game.equipped_tool):
		game.ground_preview.update(game,_delta)
	elif game.ground_preview.last_species>=0:game.ground_preview.clear(game)
	if seated():
		_held_button=0
		_second_click.clear()
		game.terrain_placement_preview.clear()
		for preview:Node3D in [game.road_preview,game.site_preview,game.prefab_preview,game.shape_preview,game.capture_selection]:preview.hide()
		activity.hint()
		_update_focus(game)
		return
	game.world_item_use.advance_equip()
	if game.player_hud.supply_collect_request.is_valid():game.world_interaction.update(game,_delta)
	else:game.player_hud.show_interaction_hint("")
	if activity!=null:activity.hint()
	if game.equipped_tool in game.mining_rewards.TERRAIN_ITEMS and shared_asset()==null and _ground_available(game,game.equipped_tool):
		game.terrain_placement_preview.update(game,_delta)
	elif game.terrain_placement_preview.visible:game.terrain_placement_preview.clear()
	# Repeat only gestures started in this view. A menu click or a button
	# already down at join must never become a gathering request.
	if not _second_click.is_empty():_resume_second_click(game)
	if _held_button!=0:
		if not Input.is_mouse_button_pressed(_held_button) or _held_slot!=game.player_hud.active_slot or _held_item!=game.equipped_tool or not game.world_attack.action_request.is_valid() or not game._model_edit_available(true) or game.session_menu.visible_ui() or game.storage.opened or Input.mouse_mode!=Input.MOUSE_MODE_CAPTURED or shared_asset()!=null:
			_held_button=0
		else:_repeat_tool(game)
	for preview:Node3D in [game.road_preview,game.site_preview]:preview.hide()
	# Placement caches its target for 50 ms. Preserve the last accepted
	# preview on frames where the target query is skipped.
	if not seated() and (shared_asset()!=null or (construction_available() and game.structure_mode and game.structure_prefab_index<0)):
		game._update_prefab_preview(_delta)
	else:
		for preview:Node3D in [game.prefab_preview,game.shape_preview,game.capture_selection]:preview.hide()
	_update_focus(game)
func _update_focus(game:Node)->void:
	game.structures.blocks.set_focus(game.player.global_position);game.structures.set_model_focus(game.player.global_position)
	preload("res://addons/world_runtime/world_services.gd").advance_storage(game.terrain,game.structures,game.player.global_position)
func close()->void:
	activity=null
	_dig_view=-1
	_dig_swing=0
	_dig_recovered_at=0
	_held_button=0
	_second_click.clear()
	var game:Node=_game.get_ref() if _game!=null else null
	if game!=null:
		game.world_item_use.cancel();game.world_attack.cancel()
		game.combat.cancel_reload();game.combat.session_counts.clear()
		game.combat.set_physics_process(_saved.combat_physics)
		game.terrain_placement_preview.clear();game.player_hud.show_interaction_hint("")
		if game.package_context.packages.changed.is_connected(_catalog_changed):game.package_context.packages.changed.disconnect(_catalog_changed)
		if game.motion_driver==self:
			game.vehicle_radial.cancel()
			game.motion_driver=null;game._refresh_frame_cap()
		var motion:PackedByteArray=game.movement.capture_motion(game.player)
		game.movement.set_simulation_tick(-1)
		game.movement.restore_motion(game.player,motion)
		game.player.collision_layer=_saved.layer;game.player.collision_mask=_saved.mask
		game.fly=_saved.fly;game.player_hud.enabled=_saved.hud;game.player_hud.survival_active=_saved.survival
		game.player_hud.session_hint=Callable()
		game.player_hud.refresh_action_hint()
		game.player_hud.visible=_saved.hud_visible
		game.structure_mode=_saved.building;game.structure_prefab_index=_saved.prefab if _saved.prefab<game.structure_prefabs.size() else -1;game.structure_rotation=_saved.rotation
		for key:String in _saved.navigation:
			if game.session_menu.navigation.has(key):game.session_menu.navigation[key].disabled=_saved.navigation[key]
		game.session_menu.mode_button.disabled=_saved.mode_disabled
		for button:BaseButton in _buttons:
			if is_instance_valid(button):button.disabled=_buttons[button]
		for key:String in _modes:
			var node:Node=game.session_menu.player_actions if key=="player_actions" else game.get(key)
			if is_instance_valid(node):node.process_mode=_modes[key]
		if _saved.developer and not game.session_menu.developer and not game.shutdown_requested:game.session_menu.toggle_developer()
		game.camera.rotation.y=0;game.camera.position=Vector3(0,_eye_height,0);game.player_view.correction_offset=Vector3.ZERO;game._clear_motion()
		if game.player_view.network_character!=null:
			game.player_view.end_prediction()
		elif _saved.has("local_view") and not game.shutdown_requested:
			game.player_view.switch_view(_saved.local_view,false)
	_game=null;_owner=null;_saved.clear();_modes.clear();_buttons.clear();_collider=null;_selection=null
