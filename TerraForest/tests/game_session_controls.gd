# SPDX-License-Identifier: 0BSD
extends SceneTree
var failures:=0
var game:Node
func _initialize()->void:run.call_deferred()
func check(ok:bool,label:String)->void:
	print("PASS " if ok else "FAIL ",label)
	if not ok:failures+=1
func key(code:int,pressed:bool)->void:
	var event:=InputEventKey.new();event.physical_keycode=code;event.pressed=pressed
	Input.parse_input_event(event);Input.flush_buffered_events()
func run()->void:
	game=load("res://demo/world.tscn").instantiate();game.temporary_world=true;root.add_child(game)
	var deadline:=Time.get_ticks_msec()+60000
	while game.loading_active and Time.get_ticks_msec()<deadline:await process_frame
	check(not game.loading_active,"normal saved island reaches play before session UI binding")
	if not game.loading_active:
		var session:RefCounted
		for provider:Dictionary in game.package_context.packages.entries("game.session"):session=provider.value
		check(session!=null and session.mode=="idle" and game.motion_driver==null,"discovered idle session creates no movement driver or physical socket")
		if session!=null:
			game.session_menu.set_open(true);game.session_menu.show_page("Multiplayer");await process_frame;await process_frame
			var browser:Control=game.session_menu.pages.Multiplayer.get_child(0)
			var panel:Control=browser.tools["example.game_session"].control
			check(panel!=null and panel.address.text=="127.0.0.1" and panel.capacity.value==3,"normal Multiplayer page discovers actual addon Host/Join/Leave controls")
			var port:=0
			for argument:String in OS.get_cmdline_user_args():
				if argument.begins_with("--game-port="):port=int(argument.trim_prefix("--game-port="))
			# This regression must stay local regardless of the player's preferences.
			panel.public_host.set_pressed_no_signal(false)
			panel.port.value=port;await panel._host()
			check(session.listing_status().is_empty(),"private host opens no public listing or gateway mapping")
			check(session.mode=="hosting" and session.entity==1 and game.motion_driver!=null,"normal Host action binds the existing local player through the shared native motor")
			if session.mode=="hosting":
				check(game.movement.has_meta("_tf_player_motor_owner") and not game.player_hud.enabled and game.session_menu.mode_button.disabled,"joined movement profile leases the original motor and disables unsupported gameplay controls centrally")
				game.session_menu.set_open(false);game.app_focused=true;Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
				var before:Vector3=game.player.global_position
				key(KEY_D,true)
				for i in 45:await physics_frame
				key(KEY_D,false)
				check(game.player.global_position.distance_to(before)>.1,"normal movement controls reach the native authority through the single existing world clock")
				var flight:bool=game.fly;key(KEY_G,true);key(KEY_G,false);key(KEY_F9,true);key(KEY_F9,false)
				check(game.fly==flight and not game.terrain.pending_edit,"unsupported flight/drop/reload shortcuts cannot mutate a joined world")
				game.session_menu.set_open(true)
				for i in 10:await physics_frame
				check(session.stats().steps>45 and not game.player_hud.enabled,"opening menus neutralizes local input while authority cadence continues")
				panel._grant();check(panel.token.text.length()==64,"normal invitation action creates a one-use host-owned player token")
				check(session.stop() and game.motion_driver==null and not game.movement.has_meta("_tf_player_motor_owner"),"normal Leave releases native movement ownership and restores offline control")
	game.shutdown_requested=true;await game.terrain.shutdown_after_edits();game.free();await process_frame
	quit(1 if failures else 0)
