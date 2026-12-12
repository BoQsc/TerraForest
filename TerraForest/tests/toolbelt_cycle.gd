# SPDX-License-Identifier: 0BSD
extends SceneTree
var checks:=0
var failures:=0
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures+=1
	print("PASS " if ok else "FAIL ",label)
func _initialize()->void:
	if not "--isolated-render" in OS.get_cmdline_user_args():root.set_flag(Window.FLAG_NO_FOCUS,true)
	run.call_deferred()

func wheel(direction:MouseButton)->void:
	for pressed:bool in [true,false]:
		var event:=InputEventMouseButton.new()
		event.button_index=direction;event.pressed=pressed
		root.push_input(event,true)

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
		var profiles:=preload("res://addons/addon_coop_gameplay/gameplay_domain.gd").new()
		hud.equip(0)
		var motor:RefCounted=ClassDB.instantiate("NativePlayerReplica")
		check(driver.bind(game,motor) and not hud.enabled,"movement-only session disables inventory")
		wheel(MOUSE_BUTTON_WHEEL_DOWN)
		check(hud.belt_cursor==0 and hud.active_slot==0,"disabled inventory cannot scroll the belt")
		check(profiles.bind_controls(hud),"co-op inventory binds the normal gameplay controls")
		driver.refresh_authority_ui()
		check(hud.enabled and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED,"gameplay has the enabled belt and captured mouse")
		var before:PackedByteArray=hud.capture_snapshot()
		wheel(MOUSE_BUTTON_WHEEL_DOWN)
		check(hud.belt_cursor==1 and hud.active_slot==1 and game.equipped_tool==2,"co-op wheel down equips the hatchet exactly once")
		hud.equip(1)
		wheel(MOUSE_BUTTON_WHEEL_UP)
		check(hud.belt_cursor==0 and hud.active_slot==0 and game.equipped_tool==1,"co-op wheel up equips the pickaxe")
		hud.equip(0)
		game.app_focused=false;wheel(MOUSE_BUTTON_WHEEL_DOWN);game.app_focused=true
		check(hud.belt_cursor==0,"unfocused session leaves the belt alone")
		game.session_menu.set_open(true);wheel(MOUSE_BUTTON_WHEEL_DOWN)
		check(hud.belt_cursor==0 and hud.capture_snapshot()==before,"menu scrolling leaves selection and inventory unchanged")
		hud.clear_transfer_binding(profiles.move_from_controls)
		driver.close()
	game.shutdown_requested=true;await game.terrain.shutdown_after_edits();game.free()
	await process_frame;await process_frame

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
	hud.free();await process_frame
	if "--isolated-render" in OS.get_cmdline_user_args():await session_wheel()
	print("TOOLBELT_CYCLE checks=",checks," failures=",failures);quit(1 if failures else 0)
