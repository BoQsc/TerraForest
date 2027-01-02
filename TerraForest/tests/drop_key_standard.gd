# SPDX-License-Identifier: 0BSD
extends SceneTree
var checks:=0
var failures:=0
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures+=1
	print("PASS " if ok else "FAIL ",label)
func key(pressed:bool=true,echo:bool=false,ctrl:bool=false)->void:
	var event:=InputEventKey.new();event.physical_keycode=KEY_G;event.keycode=KEY_G
	event.unicode=103
	event.pressed=pressed;event.echo=echo;event.ctrl_pressed=ctrl
	Input.parse_input_event(event);Input.flush_buffered_events()
func tap()->void:key();key(false)
func gameplay_tap()->void:
	# Set the gameplay precondition; OS focus restoration has its own regressions.
	Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	tap()
func collect()->void:
	Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	for pressed:bool in [true,false]:
		var event:=InputEventKey.new()
		event.physical_keycode=KEY_E;event.keycode=KEY_E;event.pressed=pressed
		root.push_input(event,true)
func rifle_visible(game:Node)->bool:
	var deadline:=Time.get_ticks_msec()+4000
	while game.equipped_tool==8 and not game.combat.mounted_weapon() and Time.get_ticks_msec()<deadline:
		await process_frame
	return game.combat.mounted_weapon() and game.combat.weapon_view().current==8 and game.combat.weapon_view().is_visible_in_tree()
func run()->void:
	var game=load("res://demo/world.tscn").instantiate()
	game.temporary_world=true;game.background_fps=60
	game.terrain.backend.disk_cache.enabled=false
	root.add_child(game)
	var deadline:=Time.get_ticks_msec()+60000
	while game.loading_active and Time.get_ticks_msec()<deadline:await process_frame
	check(not game.loading_active,"actual world starts with universal pickup providers")
	if game.loading_active:
		game.shutdown_requested=true;await game.terrain.shutdown_after_edits();game.free();quit(1);return
	game.set_physics_process(false);game._clear_motion();game.fly=false;game.app_focused=true
	game.player_view.entry.finish() # Test gameplay input after the authored arrival.
	if game.session_menu.developer:game.session_menu.toggle_developer()
	game.needs_floor_spawn=false;game.player.position.y+=10
	var floor_body:=StaticBody3D.new();floor_body.collision_layer=1
	var collider:=CollisionShape3D.new();var box:=BoxShape3D.new();box.size=Vector3(12,.2,12);collider.shape=box
	floor_body.add_child(collider);game.add_child(floor_body);floor_body.global_position=game.player.global_position-Vector3.UP*.2
	await physics_frame;await physics_frame
	var hud=game.player_hud
	check(game.session_menu.pages.has("Pistol trial") and game.session_menu.navigation.has("Pistol trial"),"Esc menu exposes the temporary pistol page")
	var pistol_page:Node=game.session_menu.pages["Pistol trial"]
	var blood_toggle:CheckButton=pistol_page.get_node("Pistol_blood")
	blood_toggle.button_pressed=false
	check(not game.combat.pistol_trial.values.blood,"actual menu controls the live pistol effect adapter")
	blood_toggle.button_pressed=true
	check(game.pickups.physics_enabled and game.session_menu.drop_physics_toggle.button_pressed,"Player physical-drop option defaults enabled")
	check(game.pickups.full_size_enabled and game.session_menu.drop_size_toggle.button_pressed,"Player original-size drop option defaults enabled")
	# Keep the existing belt, place a newly supported firearm in an empty slot.
	check(hud.inventory.grant(8,1,hud.inventory.snapshot().revision).ok,"rifle enters native inventory")
	var slot:=-1
	for i in 32:
		if hud.inventory.snapshot().slots[i].item==8:slot=i
	hud.equip_inventory(slot);Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	check(hud.action_hint.text.contains("G drop"),"firearm hint exposes the standard drop key")
	var fitted:bool=game.character_driver!=null and game.combat.weapon_addon!=null and game.combat.weapon_addon.enabled
	if fitted:check(await rifle_visible(game),"first-person rifle is visible before dropping")
	var before:PackedByteArray=hud.capture_snapshot()
	key(true,true);key(false);check(hud.capture_snapshot()==before,"keyboard repeat never drops")
	key(true,false,true);key(false);check(hud.capture_snapshot()==before,"Ctrl+G never drops")
	game.fly=true;tap();check(game.fly and hud.capture_snapshot()==before,"G in flight keeps the item and never changes flight mode");game.fly=false
	game.player_life.dead=true;tap();check(hud.capture_snapshot()==before,"G cannot discard items while dead");game.player_life.dead=false
	game.app_focused=false;tap();check(hud.capture_snapshot()==before,"unfocused G preserves inventory")
	game.app_focused=true;game.session_menu.set_open(true);tap()
	check(hud.capture_snapshot()==before,"session menu consumes G without dropping")
	game.session_menu.set_open(false);gameplay_tap()
	if hud.inventory.snapshot().slots[slot].count!=0:
		print("DROP_INPUT_CONTEXT ",{"mouse_mode":Input.mouse_mode,"focused_text":preload("res://addons/player_runtime/text_input_focus.gd").owns(root),"developer":game.session_menu.developer,"active_slot":hud.active_slot,"hud_enabled":hud.enabled,"reason":hud.message.text,"ready":game.terrain.world_ready,"entry":game.player_view.entry.blocks_actions()})
	check(hud.inventory.snapshot().slots[slot].count==0 and game.pickups.stores[0].statistics().active==1 and not game.fly,"real G drops the rifle exactly once and never toggles flight")
	game.pickups.update_view(0,game.player.global_position,true)
	check(game.pickups.render_status[0].rendered==1 and game.pickups.renderers[0].multimesh.mesh.get_surface_count()==1,"universal drop renders in one native batched mesh")
	var handles:PackedInt64Array=game.pickups.stores[0].query_sphere(game.pickups.to_local(game.player.global_position),4,4,64).ids
	if handles.is_empty():
		game.shutdown_requested=true;await game.terrain.shutdown_after_edits();game.free()
		await process_frame;await process_frame
		print("DROP_KEY_STANDARD checks=",checks," failures=",failures);quit(1);return
	var launched:Vector3=game.pickups.stores[0].get_position(handles[0])
	for i in 12:
		game.pickups.step_physics(1.0/60,true,game._actor_collision_ready);await physics_frame
	var falling:Vector3=game.pickups.stores[0].get_position(handles[0])
	check(falling.y<launched.y and falling.distance_to(launched)>.05,"real G launch falls through actual-world native physics")
	check(hud.belt_cursor==slot and hud.active_item==0 and game.tool_view.current==0 and not game.combat.mounted_weapon(),"empty belt position clears the held rifle")
	var changes:Array[int]=[]
	var observe:=func(item:int):changes.append(item)
	hud.tool_requested.connect(observe)
	collect()
	check(hud.inventory.snapshot().slots[slot].item==8 and game.pickups.stores[0].statistics().active==0,"rifle recollects through actual-world reach checks")
	hud.refresh()
	check(hud.active_slot==slot and hud.active_item==8 and game.equipped_tool==8 and game.tool_view.current==8 and changes==[8],"E restores the selected rifle exactly once without scrolling")
	hud.tool_requested.disconnect(observe)
	if fitted:check(await rifle_visible(game),"recollected rifle is visible in first person")
	if DisplayServer.get_name()!="headless" and not "--no-captures" in OS.get_cmdline_user_args():
		for i in 60:await RenderingServer.frame_post_draw
		for argument in OS.get_cmdline_user_args():
			if argument.begins_with("--check-evidence-dir="):
				check(root.get_texture().get_image().save_jpg(argument.get_slice("=",1).path_join("recollected.jpg"),.9)==OK,"recollection view saved")
	hud.equip_inventory(0);tap()
	check(hud.inventory.snapshot().slots[0].count==0 and game.pickups.physics.statistics().active==1,"real gameplay G admits the authored-size pickaxe with matching clearance")
	var picked:Dictionary=game.pickups.collect_near(game.player.global_position,hud.inventory,game._pickup_reachable)
	check(picked.ok and picked.item==1 and hud.inventory.snapshot().slots[0].count==1,"authored-size dropped tool remains reachable for recovery")
	hud.refresh()
	check(hud.active_slot==0 and game.equipped_tool==1 and game.tool_view.current==1,"recovered pickaxe returns to the selected slot")
	game.session_menu.drop_physics_toggle.set_pressed(false);hud.equip_inventory(0);tap()
	check(hud.inventory.snapshot().slots[0].count==0 and game.pickups.physics.statistics().active==0 and game.pickups.full_size_enabled,"original-size tools also use valid full bounds with physics disabled")
	hud.equip_inventory(1)
	picked=game.pickups.collect_near(game.player.global_position,hud.inventory,game._pickup_reachable)
	check(picked.ok and picked.item==1,"static original-size tool recovery remains reachable")
	hud.refresh()
	check(hud.active_slot==1 and game.equipped_tool==2,"recovery leaves a newly selected hatchet equipped")
	game.session_menu.drop_physics_toggle.set_pressed(true)
	game.session_menu.drop_size_toggle.set_pressed(false)
	check(not game.pickups.full_size_enabled,"Player original-size checkbox restores compact mode")
	game.session_menu.drop_size_toggle.set_pressed(true)
	# Inventory selections must never become G-drop targets.
	check(hud.inventory.grant(601,3,hud.inventory.snapshot().revision).ok,"coins enter inventory")
	var coins:=-1
	for i in 32:
		if hud.inventory.snapshot().slots[i].item==601:coins=i
	check(hud.inventory.transfer(coins,20,3,hud.inventory.snapshot().revision).ok,"coin stack moves to backpack")
	hud.refresh();hud.set_open(true);hud.select_slot(20)
	before=hud.capture_snapshot()
	var text:=LineEdit.new();hud.add_child(text);text.grab_focus();tap()
	check(hud.capture_snapshot()==before and text.text.to_lower()=="g","typing G enters text without dropping selected item")
	text.release_focus();text.queue_free();tap()
	check(hud.capture_snapshot()==before,"G with a selected backpack slot does not drop anything")
	hud.set_open(false)
	game.session_menu.toggle_developer();hud.set_open(true);hud.select_slot(20);tap()
	check(hud.capture_snapshot()==before and not game.fly,"G in the developer backpack does not drop or toggle flight")
	hud.set_open(false);gameplay_tap()
	check(hud.capture_snapshot()==before and not game.fly,"G on the developer toolbelt does not drop or toggle flight")
	game.session_menu.set_open(true)
	game.session_menu.world_editor_button.pressed.emit()
	tap()
	check(game.world_editor_active() and hud.capture_snapshot()==before,"G in the world editor preserves the backpack and selected item")
	game.world_editor.close()
	game.session_menu.toggle_developer();hud.equip_inventory(20)
	game.session_menu.drop_physics_toggle.set_pressed(false)
	check(not game.pickups.physics_enabled,"Player checkbox disables physics for new drops")
	var held:int=hud.active_slot;gameplay_tap()
	check(hud.inventory.snapshot().slots[held].item==601 and hud.inventory.snapshot().slots[held].count==2,"gameplay G drops exactly one held coin after equipping it")
	check(game.pickups.physics.statistics().active==0,"disabled option uses the original static ground pickup")
	game.session_menu.drop_physics_toggle.set_pressed(true)
	hud.set_open(true);hud.select_slot(held)
	if DisplayServer.get_name()!="headless" and not "--no-captures" in OS.get_cmdline_user_args():
		var capture_directory:="res://reports/universal_item_drop"
		for argument in OS.get_cmdline_user_args():
			if argument.begins_with("--check-evidence-dir="):capture_directory=argument.get_slice("=",1)
			if argument.begins_with("--drop-evidence="):capture_directory=argument.get_slice("=",1)
		DirAccess.make_dir_recursive_absolute(capture_directory)
		for i in 3:await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png(capture_directory.path_join("backpack.png"))==OK,"drop evidence image saves outside packaged resources")
		hud.set_open(false);game.session_menu.set_open(true);game.session_menu.show_page("Player")
		for i in 3:await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png(capture_directory.path_join("player_settings.png"))==OK,"physical-drop setting capture saves")
		game.session_menu.set_open(false)
	hud.set_open(false)
	game.shutdown_requested=true;check(await game.terrain.shutdown_after_edits(),"world shuts down cleanly")
	game.free();await process_frame;await process_frame
	print("DROP_KEY_STANDARD checks=",checks," failures=",failures)
	quit(1 if failures else 0)
func _initialize()->void:
	ProjectSettings.set_setting("terraforest/pistol_trial_settings_path","")
	run.call_deferred()
