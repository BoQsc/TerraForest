# SPDX-License-Identifier: 0BSD
extends SceneTree
var game:Node
var checks:=0
var failures:=0

func _initialize()->void:run.call_deferred()
func check(condition:bool,message:String)->bool:
	checks+=1
	if not condition:failures+=1
	print("PASS " if condition else "FAIL ",message)
	return condition
func until(predicate:Callable,seconds:int)->bool:
	var deadline:=Time.get_ticks_msec()+seconds*1000
	while not predicate.call() and Time.get_ticks_msec()<deadline:await process_frame
	return predicate.call()
func click(control:Control)->void:
	var point:=control.get_global_rect().get_center()
	var motion:=InputEventMouseMotion.new();motion.position=point;motion.global_position=point;root.push_input(motion,true)
	for pressed:bool in [true,false]:
		var event:=InputEventMouseButton.new()
		event.button_index=MOUSE_BUTTON_LEFT;event.position=point;event.global_position=point;event.pressed=pressed
		root.push_input(event,true)
	await process_frame
func type_key(code:int,unicode_value:int)->void:
	for pressed:bool in [true,false]:
		var event:=InputEventKey.new()
		event.physical_keycode=code;event.keycode=code;event.unicode=unicode_value;event.pressed=pressed
		Input.parse_input_event(event);Input.flush_buffered_events()
func tab_button(hud:Node,title:String)->Button:
	for child in hud.side_tabs.get_children():
		if child is Button and child.text==title:return child
	return null
func run()->void:
	game=load("res://demo/world.tscn").instantiate()
	game.temporary_world=true;game.background_fps=60;game.zombies.population_enabled=false
	root.add_child(game)
	if not check(await until(func():return not game.loading_active and game.session_menu.ready_to_dock,60),"world ready"):
		finish();return
	game.set_physics_process(false);game._clear_motion();game.app_focused=true;game.needs_floor_spawn=false
	game.player_view.entry.finish()
	var menu=game.session_menu
	var hud=game.player_hud
	var inventory:PackedByteArray=hud.capture_snapshot()
	var searches:Dictionary={"Dev Bag":menu.dev_bag.search,"Dev Shapes":menu.dev_shapes.search,"Dev Spawner":menu.spawner.search}
	for title:String in searches:
		type_key(KEY_TAB,0);await process_frame
		check(hud.inventory_open and hud.active_tab=="Backpack","Tab opens Backpack before "+title)
		await click(tab_button(hud,title))
		check(hud.active_tab==title,title+" tab receives the mouse click")
		var field:LineEdit=searches[title]
		check(field.is_visible_in_tree(),title+" search is visible")
		check(root.gui_get_focus_owner()==field,title+" search owns focus immediately after selecting the tab")
		var catalog:RefCounted=menu.dev_bag if title=="Dev Bag" else (menu.dev_shapes if title=="Dev Shapes" else menu.spawner)
		var packs:HBoxContainer=catalog.pack_selector
		check(packs.selected.is_empty() and packs.buttons[""].button_pressed,title+" starts with All packs selected")
		check(packs.sidebar.is_visible_in_tree() and packs.sidebar.get_global_rect().end.x<packs.content.global_position.x,title+" shows the pack buttons to the left of the catalog")
		for id:String in packs.buttons:
			if not id.is_empty():await click(packs.buttons[id]);break
		check(root.gui_get_focus_owner()==field,title+" pack click preserves search focus")
		type_key(KEY_M,109);await process_frame
		check(field.text=="m" and not game.world_map.opened,title+" M is text, not the map")
		field.deselect();menu.refresh()
		check(not field.has_selection(),title+" refresh does not reselect the query while editing")
		await click(tab_button(hud,"Backpack"));await click(tab_button(hud,title))
		check(root.gui_get_focus_owner()==field and field.get_selected_text()=="m",title+" reselects the previous query on entry")
		type_key(KEY_G,103);await process_frame
		check(field.text=="g" and hud.capture_snapshot()==inventory,title+" typing replaces the selected query without dropping items")
		type_key(KEY_TAB,0);await process_frame
		check(not hud.inventory_open and not hud.modal.visible,title+" focused search still allows Tab to close inventory")
		type_key(KEY_TAB,0);await process_frame
		check(hud.inventory_open and hud.active_tab=="Backpack" and hud.crafting_content.visible and not hud.developer_panel.visible,"Tab returns to Backpack after "+title)
		type_key(KEY_TAB,0);await process_frame
	type_key(KEY_TAB,0);await process_frame
	await click(tab_button(hud,"Journal"))
	type_key(KEY_TAB,0);type_key(KEY_TAB,0);await process_frame
	check(hud.inventory_open and hud.active_tab=="Backpack","Tab also resets a regular inventory page to Backpack")
	hud.set_open(false)
	finish()
func finish()->void:
	if is_instance_valid(game):
		game.shutdown_requested=true;await game.terrain.shutdown_after_edits();game.free()
	await process_frame;await process_frame
	print("TEXT_INPUT_FOCUS checks=",checks," failures=",failures)
	quit(1 if failures else 0)
