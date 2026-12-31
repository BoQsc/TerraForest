# SPDX-License-Identifier: 0BSD
extends SceneTree
var checks:=0
var failures:=0
class Host extends RefCounted:
	var mode:="hosting"
class LocalProfiles extends "res://addons/addon_coop_gameplay/gameplay_domain.gd":
	var game:Node
	func _context()->RefCounted:return game.package_context
	func state_revision(_component:String,local_revision:int)->int:return local_revision
	func actor_context(actor:int)->Dictionary:
		var hud:Node=game.player_hud
		return {"ok":actor==1,"input_ready":true,"profile":actor,"world":game,"generation":1,"body":game.player,"origin":game.camera.global_position,"direction":-game.camera.global_basis.z,"inventory":hud.inventory,"survival":hud.survival,"progression":hud.progression,"rewards":hud.reward_inbox}
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures+=1
	print("PASS " if ok else "FAIL ",label)
func _initialize()->void:
	if not "--isolated-render" in OS.get_cmdline_user_args():root.set_flag(Window.FLAG_NO_FOCUS,true)
	run.call_deferred()

func press(key:Key)->void:
	for pressed:bool in [true,false]:
		var event:=InputEventKey.new()
		event.physical_keycode=key;event.keycode=key;event.pressed=pressed
		root.push_input(event,true)
func mouse(direction:MouseButton)->void:
	for pressed:bool in [true,false]:
		var event:=InputEventMouseButton.new()
		event.button_index=direction;event.pressed=pressed
		root.push_input(event,true)

func local_player_controls(game:Node)->void:
	var view=game.player_view
	if "lab" not in view.selection.installed or "original" not in view.selection.installed:return
	var hud:Node=game.player_hud
	var original_hint:String=hud.action_hint.text
	var mode_hint:String=hud.mode_hint.text
	check(view.switch_view("lab")==OK,"calibration player mounts on the existing belt")
	var avatar:Node=game.character_driver
	if avatar==null:return
	var lens:float=avatar.view.fov
	# New profiles start on Survivor. Prove the active action before setting
	# up the inactive H01 comparison through the actual Player controls.
	check(avatar.body.human and avatar.survivor,"fresh calibration player starts on Survivor")
	var sequence:int=game.world_attack.sequence
	mouse(MOUSE_BUTTON_LEFT)
	check(game.world_attack.sequence==sequence+1 and not game.world_attack.pending.is_empty() and not game.world_attack.queued_click,"Survivor starts exactly one equipped pickaxe swing")
	game.world_attack.cancel()
	game.session_menu.set_open(true)
	game.session_menu.show_page("Player")
	var survivor:CheckBox=game.session_menu.player_options.get_node("survivor")
	survivor.button_pressed=false
	game.session_menu.set_open(false)
	check(not avatar.body.human and not avatar.survivor and game.world_attack.pending.is_empty(),"Player switches to inactive H01 without a pending swing")
	check(avatar.held_item==1 and avatar.body.gripping and avatar.held_visual.visible,"initial H01 grip matches pickaxe")
	check(hud.action_hint.text==original_hint and hud.mode_hint.text==mode_hint,"changing player does not replace the HUD")
	var turn:=InputEventMouseMotion.new()
	turn.screen_relative=Vector2(3,2)
	var before_yaw:float=game.yaw
	root.push_input(turn,true)
	check(is_equal_approx(game.yaw,wrapf(before_yaw-deg_to_rad(3*avatar.sensitivity),-PI,PI)),"one look update uses the character sensitivity")
	for locked in [false,true]:
		view.set_fov_lock(locked,61)
		var before:float=avatar.view.fov
		mouse(MOUSE_BUTTON_WHEEL_DOWN)
		check(hud.belt_cursor==1 and hud.active_slot==1 and game.equipped_tool==2,"H01 wheel down equips once, locked="+str(locked))
		check(avatar.held_item==2 and avatar.held_visual.mesh==game.pickups.meshes[2],"H01 hand follows belt hatchet")
		mouse(MOUSE_BUTTON_WHEEL_UP)
		check(hud.belt_cursor==0 and hud.active_slot==0 and game.equipped_tool==1,"H01 wheel up returns to pickaxe")
		check(avatar.held_item==1 and avatar.held_visual.mesh==game.pickups.meshes[1],"H01 hand follows belt pickaxe")
		check(avatar.view.fov==before and avatar.vertical_fov==lens,"belt wheel leaves both lenses alone")
		hud.equip(0)
	view.set_fov_lock(false,61)
	game.app_focused=false
	mouse(MOUSE_BUTTON_WHEEL_DOWN)
	game.app_focused=true
	check(hud.belt_cursor==0 and avatar.view.fov==lens,"unfocused game ignores wheel")
	mouse(MOUSE_BUTTON_LEFT)
	check(game.world_attack.pending.is_empty() and not game.world_attack.queued_click,"no attack from inactive equipment")
	var lamp:bool=game.headlamp.visible
	var hands:bool=avatar.hands
	press(KEY_F)
	check(game.headlamp.visible!=lamp and avatar.hands==hands,"F operates the headlamp")
	press(KEY_F)
	var settings:=[avatar.eye_target,avatar.third,avatar.interpolate_motion,avatar.allow_ledge_jump]
	for key in [KEY_P,KEY_E,KEY_V,KEY_I,KEY_J,KEY_BRACKETLEFT,KEY_BRACKETRIGHT]:
		var event:=InputEventKey.new()
		event.physical_keycode=key
		event.pressed=true
		check(not view.consume(event),"no lab shortcut for "+OS.get_keycode_string(key))
	check(settings==[avatar.eye_target,avatar.third,avatar.interpolate_motion,avatar.allow_ledge_jump],"gameplay leaves lab settings intact")
	check(game.world_interaction.available(game),"H01 can use world interactions")
	var taps:Array[int]=[]
	var collect:Callable=hud.supply_collect_request
	hud.supply_collect_request=func(revision:int)->Dictionary:
		taps.append(revision)
		return {"reason":"H01 interaction test"}
	press(KEY_E)
	hud.supply_collect_request=collect
	check(taps.size()==1,"E reaches the existing interaction handler once")
	press(KEY_SPACE)
	check(avatar.jump_requested,"Space reaches the standalone motor")
	game.session_menu.set_open(true)
	var paused_yaw:float=game.yaw
	root.push_input(turn,true)
	check(is_equal_approx(game.yaw,paused_yaw),"menu owns look input")
	game.session_menu.show_page("Player")
	var options:GridContainer=game.session_menu.player_options
	var model:CheckBox=options.get_node("survivor")
	var original_hand:Mesh=avatar.body.parts.HandR.mesh
	var selected:int=avatar.held_item
	var eye_camera:Camera3D=avatar.view
	model.button_pressed=true
	check(avatar.body.human and avatar.body.parts.HandR.mesh!=original_hand,"menu swaps the gripped hand")
	check(avatar.view==eye_camera and avatar.held_item==selected and game.equipped_tool==selected,"keep lens and item")
	model.button_pressed=false
	check(not avatar.body.human and avatar.body.parts.HandR.mesh==original_hand,"return to H01 with same grip")
	var pose:CheckBox=options.get_node("hands")
	pose.button_pressed=not hands
	check(avatar.hands!=hands,"host menu changes hands")
	pose.button_pressed=hands
	var lens_control:SpinBox=options.get_node("vertical_fov")
	lens_control.value=lens-1
	check(avatar.view.fov==lens-1,"host menu adjusts lab FOV")
	lens_control.value=lens
	var eye:SpinBox=options.get_node("eye_target")
	eye.value=1.65
	check(is_equal_approx(avatar.eye_target,1.65),"exact lab eye setting")
	eye.value=1.68
	var ledge:CheckBox=options.get_node("allow_ledge_jump")
	ledge.button_pressed=false
	check(not avatar.player.allow_ledge_jump,"player option updates the live motor")
	ledge.button_pressed=true
	game.session_menu.show_page("Graphics")
	game.session_menu.fov_toggle.button_pressed=true
	game.session_menu.show_page("Player")
	check(not options.get_node("vertical_fov").editable and avatar.view.fov==61.0,"Graphics lock protects the personal lens")
	view.set_fov_lock(false,61)
	mouse(MOUSE_BUTTON_WHEEL_DOWN)
	check(hud.belt_cursor==0 and not avatar.jump_requested,"menu scroll stays in UI and opening clears jump")
	game.session_menu.set_open(false)
	check(view.switch_view("original")==OK and hud.action_hint.text==original_hint,"Original retains its HUD")
	game.app_focused=true
	Input.mouse_mode=Input.MOUSE_MODE_CAPTURED

func session_wheel()->void:
	# Use the actual input chain on the isolated desktop, without opening a
	# socket or checkpointing a player save.
	var game:Node=load("res://demo/world.tscn").instantiate()
	game.temporary_world=true;game.terrain.backend.disk_cache.enabled=false
	root.add_child(game)
	var deadline:=Time.get_ticks_msec()+60000
	while game.loading_active and Time.get_ticks_msec()<deadline:await process_frame
	check(not game.loading_active,"temporary world reaches gameplay")
	if not game.loading_active:
		game.player_view.entry.finish()
		if game.session_menu.developer:game.session_menu.toggle_developer()
		game.app_focused=true;Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
		var hud:Node=game.player_hud
		var driver:=preload("res://addons/player_runtime/player_driver.gd").new()
		var profiles:=LocalProfiles.new();var session:=Host.new()
		profiles.game=game;profiles._session=weakref(session);profiles._host_principal=1
		check(hud.inventory.grant(701,1,hud.inventory.get_revision()).ok and hud.equip_item(701),"a carried table starts on the ordinary belt")
		var table_slot:int=hud.active_slot
		var solo_hint:String=hud.action_hint.text
		hud.equip(0)
		local_player_controls(game)
		var motor:RefCounted=ClassDB.instantiate("NativePlayerReplica")
		check(driver.bind(game,motor) and not hud.enabled,"movement-only session disables inventory")
		var unbound:PackedByteArray=hud.capture_snapshot()
		press(KEY_G);press(KEY_E);mouse(MOUSE_BUTTON_LEFT)
		check(unbound==hud.capture_snapshot() and game.world_attack.pending.is_empty() and game.vehicle_radial.held_since<0,"movement-only controls cannot fall through to local drop, interaction or gathering")
		mouse(MOUSE_BUTTON_WHEEL_DOWN)
		check(hud.belt_cursor==0 and hud.active_slot==0,"disabled inventory cannot scroll the belt")
		check(profiles.bind_controls(hud) and profiles.bind_attack(game.world_attack),"co-op inventory binds the normal gameplay controls")
		driver.refresh_authority_ui()
		check(hud.enabled and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED,"gameplay has the enabled belt and captured mouse")
		var before:PackedByteArray=hud.capture_snapshot()
		mouse(MOUSE_BUTTON_WHEEL_DOWN)
		check(hud.belt_cursor==1 and hud.active_slot==1 and game.equipped_tool==2,"co-op wheel down equips the hatchet exactly once")
		hud.equip(1)
		mouse(MOUSE_BUTTON_WHEEL_UP)
		check(hud.belt_cursor==0 and hud.active_slot==0 and game.equipped_tool==1,"co-op wheel up equips the pickaxe")
		check("gather" in hud.action_hint.text,"co-op tool hint reflects the bound gathering action")
		var modules: RefCounted = game.package_context.packages
		check(modules.activate("addon.player_hud").ok, "survival HUD attaches during co-op")
		var strip: Control = hud.presentation.view("toolbelt")
		if strip != null:
			press(KEY_0)
			check(strip.is_visible_in_tree() and strip.selected == 9 and hud.belt_cursor == 9, "number 0 highlights the tenth slot")
			mouse(MOUSE_BUTTON_WHEEL_DOWN)
			check(strip.selected == 0 and hud.active_slot == 0 and game.equipped_tool == 1, "wheel wraps from tenth to first in co-op")
			press(KEY_2)
			check(strip.selected == 1 and hud.active_slot == 1 and game.equipped_tool == 2, "key and equipped tool agree")
			press(KEY_1)
		check(modules.disable("addon.player_hud").ok and not is_instance_valid(strip) and hud.belt[0].is_visible_in_tree() and hud.capture_snapshot() == before, "classic belt and exact co-op loadout return")
		hud.equip(table_slot)
		check("No toolbelt action" in hud.action_hint.text and "Right mouse" not in hud.action_hint.text and game._lake_notice==hud.action_hint.text,"an unsupported item never advertises solo placement in co-op")
		var right:=InputEventMouseButton.new();right.button_index=MOUSE_BUTTON_RIGHT;right.pressed=true
		root.push_input(right,true)
		var notice:Label=game.player_notices.general
		check("Right click" in notice.text,"unmapped right click explains the co-op limitation")
		right.pressed=false;root.push_input(right,true)
		var key:=InputEventKey.new();key.physical_keycode=KEY_R;key.keycode=KEY_R;key.pressed=true
		root.push_input(key,true)
		check(notice.text.begins_with("R is unavailable") and hud.capture_snapshot()==before,"unmapped R gives feedback without local inventory mutation")
		key.pressed=false;root.push_input(key,true)
		hud.equip(0)
		game.app_focused=false;mouse(MOUSE_BUTTON_WHEEL_DOWN);game.app_focused=true
		check(hud.belt_cursor==0,"unfocused session leaves the belt alone")
		game.session_menu.set_open(true);mouse(MOUSE_BUTTON_WHEEL_DOWN)
		check(hud.belt_cursor==0 and hud.capture_snapshot()==before,"menu scrolling leaves selection and inventory unchanged")
		notice.text="";right.pressed=true;root.push_input(right,true)
		check(notice.text.is_empty(),"menu input does not trigger co-op feedback")
		right.pressed=false;root.push_input(right,true)
		game.session_menu.set_open(false);hud.equip(table_slot)
		game.construction_inventory.gameplay=true
		check(profiles.bind_construction(game.construction_inventory),"shared construction controls attach")
		driver.refresh_authority_ui();driver.world_process(0.0)
		check("Right click to place" in hud.action_hint.text and game.object_placement.active(),"a bound table has placement controls and a live preview")
		var rotation:int=game.object_placement.quarter_turns;var free_mode:bool=game.object_placement.free_placement
		press(KEY_R);press(KEY_H)
		check(game.object_placement.quarter_turns==(rotation+1)%4 and game.object_placement.free_placement!=free_mode,"R rotates and H toggles grid mode once each")
		mouse(MOUSE_BUTTON_RIGHT)
		check("Shared object unavailable" in game._lake_notice and hud.capture_snapshot()==before,"a missing shared journal refuses right click through host dispatch without a solo edit")
		var lit:bool=game.headlamp.visible;press(KEY_F)
		check(game.headlamp.visible!=lit,"F toggles the local headlamp")
		game.session_menu.set_open(true);press(KEY_F);press(KEY_R);press(KEY_H);mouse(MOUSE_BUTTON_RIGHT)
		check(game.headlamp.visible!=lit and game.object_placement.quarter_turns==(rotation+1)%4 and game.object_placement.free_placement!=free_mode and hud.capture_snapshot()==before,"the menu owns all placement and headlamp controls")
		game.session_menu.set_open(false);hud.equip(2);driver.world_process(0.0)
		mouse(MOUSE_BUTTON_RIGHT)
		check("repair" in hud.action_hint.text and profiles._strikes.get(1,{}).get("repairing",false),"hammer right click reaches the host as repair")
		mouse(MOUSE_BUTTON_RIGHT)
		check(game.world_attack.queued_click and game.world_attack.queued_repair,"a buffered second repair retains its action")
		game.world_attack.cancel()
		check(not game.world_attack.queued_click and game.world_attack.pending.is_empty(),"cancel clears the buffered repair")
		check(hud.inventory.grant(214,1,hud.inventory.get_revision()).ok and hud.equip_item(214),"a field manual can be selected in co-op")
		driver.world_process(0.0)
		var manual_slot:int=hud.active_slot
		var held:PackedByteArray=hud.capture_snapshot()
		mouse(MOUSE_BUTTON_LEFT)
		check("Left click to read" in hud.action_hint.text and not game.world_item_use.pending.is_empty() and hud.capture_snapshot()==held,"reading starts without an early debit")
		hud.equip(0);await process_frame
		check(game.world_item_use.pending.is_empty() and hud.capture_snapshot()==held,"changing selection cancels the gesture without consuming the item")
		hud.equip(manual_slot);mouse(MOUSE_BUTTON_LEFT)
		var stop:=Time.get_ticks_msec()+4000
		while not game.world_item_use.pending.is_empty() and Time.get_ticks_msec()<stop:await process_frame
		check(hud.inventory.snapshot().slots[manual_slot].count==0 and "Read Field manual" in hud.message.text,"the actual reading animation completes one host transaction")
		await terrain_payment(game,hud,driver)
		hud.equip(table_slot)
		profiles._clear_construction()
		check(not game.construction_inventory.object_request.is_valid() and not game.object_placement.active(),"detaching shared construction disables placement before solo play resumes")
		hud.clear_transfer_binding(profiles.move_from_controls)
		game.world_attack.action_request=Callable();game.world_attack.action_cancel=Callable()
		driver.close()
		check(hud.action_hint.text==solo_hint and "Right mouse" in solo_hint,"leaving co-op restores the solo item controls")
	game.shutdown_requested=true;await game.terrain.shutdown_after_edits();game.free()
	await process_frame;await process_frame

func terrain_payment(game:Node,hud:Node,driver:RefCounted)->void:
	game.mining_rewards.enabled=true
	check(hud.inventory.grant(211,1,hud.inventory.get_revision()).ok and hud.equip_item(211),"topsoil can be selected in co-op")
	driver.world_process(0.0)
	var untouched:PackedByteArray=hud.capture_snapshot()
	mouse(MOUSE_BUTTON_RIGHT)
	check("Right click to place" in hud.action_hint.text and "Shared terrain unavailable" in game._lake_notice and hud.capture_snapshot()==untouched,"right click on soil needs a shared world owner")
	var actor:=preload("res://addons/player_runtime/world_action_context.gd").new()
	actor.inventory=hud.ItemCatalog.create_inventory();actor.reward_inbox=ClassDB.instantiate("NativeRewardInbox")
	actor.inventory.grant(211,2,actor.inventory.snapshot().revision)
	var cell:=Vector3i(game.player.global_position.round())+Vector3i(0,12,0)
	for attempt in 2:
		var placed:bool=game.mining_rewards.place(cell,211,0,actor)
		var stop:=Time.get_ticks_msec()+12000
		while game.terrain.pending_edit and Time.get_ticks_msec()<stop:await process_frame
		check(placed and not game.terrain.pending_edit and game.mining_rewards.payment.is_empty() and actor.inventory.snapshot().slots[0].count==1 and actor.reward_inbox.get_pending().is_empty() and hud.capture_snapshot()==untouched,"native terrain worker spends one peer soil on first edit and refunds a repeated stamp, attempt "+str(attempt+1))

func channel_error(a: Color, b: Color) -> int:
	return maxi(absi(a.r8 - b.r8), maxi(absi(a.g8 - b.g8), absi(a.b8 - b.b8)))

func check_icon_colors(hud: CanvasLayer, strip: Control) -> void:
	# Compare the actual selected and unselected icons to plain canvas draws.
	# Any backing, including the shadow, must put each channel between the
	# black and white references. On opaque pixels those bounds coincide.
	hud.select_belt_slot(0)
	var reference := Node2D.new()
	strip.add_child(reference)
	# Keep the texture sampling phase identical on fractional window scales.
	# E.g. 96 canvas units at 1776x999 is 88.8 physical pixels.
	var canvas := root.get_final_transform() * strip.get_global_transform_with_canvas()
	var offset := Vector2i(0,roundi(96.0*canvas.y.y))
	reference.draw.connect(func():
		for i in 5:
			var texture: Texture2D = hud.belt[i].item_texture
			var bounds: Rect2 = strip.icon_bounds(i, texture)
			for backing in [Color.BLACK, Color.WHITE]:
				bounds.position.y -= offset.y/canvas.y.y
				reference.draw_rect(bounds, backing)
				reference.draw_texture_rect(texture, bounds, false))
	await process_frame
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	print("TOOLBELT_CANVAS ",frame.get_size()," ",canvas," opacity=",strip.modulate.a," visible=",strip.is_visible_in_tree())
	for i in 5:
		var bounds: Rect2 = strip.icon_bounds(i, hud.belt[i].item_texture)
		var pixels := 0
		var opaque := 0
		var error := 0
		# Stay clear of key labels, counts and durability bars.
		for y in range(-25, 26):
			for x in range(-24, 25):
				if x < -13 and y < -7: continue
				if y >= 13 and not hud.belt[i].count_label.text.is_empty(): continue
				var pos := Vector2i(canvas * (bounds.get_center() + Vector2(x, y)))
				var black := frame.get_pixelv(pos-offset)
				var white := frame.get_pixelv(pos-offset*2)
				if channel_error(black, white) == 255: continue
				if black == white: opaque += 1
				pixels += 1
				var actual := frame.get_pixelv(pos)
				error = maxi(error, channel_error(actual, actual.clamp(black, white)))
		check(opaque > 0 and pixels >= 12 and error <= 1, "slot %d preserves inventory colors across %d pixels (%d opaque), max channel error %d" % [i + 1, pixels, opaque, error])
	reference.free()

func survival_belt(hud: CanvasLayer) -> void:
	hud.set_open(false)
	var host: RefCounted = hud.packages
	check(host.stage("res://addons/addon_player_hud/module.json", true).ok and host.activate("addon.player_hud").ok, "activate themed toolbelt")
	var strip: Control = hud.presentation.view("toolbelt")
	check(strip != null and strip.visible and not hud.belt[0].is_visible_in_tree(), "only the themed row appears in play")
	if strip == null: return
	var current: PackedByteArray = hud.capture_snapshot()
	if "--isolated-render" in OS.get_cmdline_user_args():
		await check_icon_colors(hud, strip)
	for i in 10:
		hud.select_belt_slot(i)
		check(strip.selected == i and hud.belt_cursor == i, "show slot %d, including empty hands" % i)
	hud.set_open(true)
	check(not strip.visible and hud.belt[0].is_visible_in_tree(), "backpack owns the actual drag targets")
	hud.set_open(false)
	check(strip.visible and not hud.belt[0].is_visible_in_tree(), "closing backpack returns the strip")
	hud.developer_belt = true
	hud.refresh()
	check(not strip.visible and hud.belt[0].is_visible_in_tree(), "editor keeps its interactive tool controls")
	hud.developer_belt = false
	hud.refresh()
	check(strip.visible and hud.capture_snapshot() == current, "switching views preserves inventory")
	var vitals: Control = hud.presentation.view("survival")
	var counter: Control = hud.presentation.view("ammunition")
	var settings := "terraforest/player_hud/scale"
	var original: Variant = ProjectSettings.get_setting(settings, null)
	for factor in [0.65, 1.0, 1.1, 1.6]:
		ProjectSettings.set_setting(settings, factor)
		vitals.layout()
		counter.layout()
		strip._fit()
		var rect := strip.get_global_rect()
		check(root.get_visible_rect().encloses(rect) and not rect.intersects(vitals.get_global_rect()) and not rect.intersects(counter.get_global_rect()), "belt fits between or above corner widgets at scale " + str(factor))
	ProjectSettings.set_setting(settings, original)
	check(host.disable("terraforest.player_hud").ok and strip.visible, "themed belt also works standalone")
	check(host.disable("addon.player_hud").ok and not is_instance_valid(strip) and not hud.belt[0].is_visible_in_tree(), "no belt in play with both packages disabled")

func run()->void:
	var hud=preload("res://addons/player_runtime/player_hud.gd").new()
	root.add_child(hud);await process_frame;await process_frame
	hud.inventory_open=true;hud.active_slot=-1;hud.belt_cursor=-1;hud.selected_slot=-1
	var up:Array[int]=[]
	for i in 10:
		hud.cycle_toolbelt(-1);up.append(hud.belt_cursor)
	check(up==[9,8,7,6,5,4,3,2,1,0],"wheel-up cycles every toolbelt slot")
	hud.belt_cursor=-1;hud.active_slot=-1;hud.selected_slot=-1
	hud.cycle_toolbelt(1)
	check(hud.belt_cursor==0 and hud.selected_slot==0,"wheel-down starts at slot zero")
	var state:Dictionary=hud.inventory.snapshot()
	var empty:=-1
	for i in 10:
		if int(state.slots[i].count)==0:empty=i;break
	if empty>=0:
		var guard:=0
		while hud.belt_cursor!=empty and guard<10:
			hud.cycle_toolbelt(1);guard+=1
		check(hud.belt_cursor==empty and hud.selected_slot==empty,"empty toolbelt slot is selectable")
	await survival_belt(hud)
	hud.free();await process_frame
	if "--isolated-render" in OS.get_cmdline_user_args():await session_wheel()
	print("TOOLBELT_CYCLE checks=",checks," failures=",failures);quit(1 if failures else 0)
