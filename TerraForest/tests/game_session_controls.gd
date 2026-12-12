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
	event.keycode=code
	if pressed and code>=KEY_A and code<=KEY_Z:event.unicode=code+32
	root.push_input(event,true)
func preview(overlay:Control)->void:
	if not "--hud-preview" in OS.get_cmdline_user_args() or DisplayServer.get_name()=="headless":return
	var folder:=""
	for argument:String in OS.get_cmdline_user_args():
		if argument.begins_with("--check-evidence-dir="):folder=argument.trim_prefix("--check-evidence-dir=")
	if folder.is_empty():return
	overlay._display(PackedStringArray(["Fern   Meet at the river?","Birch   Coming down the hill now."]))
	await process_frame
	await RenderingServer.frame_post_draw
	var jpg:=root.get_texture().get_image().get_region(Rect2i(0,0,640,600)).save_jpg_to_buffer(.88)
	check(jpg.size()>0 and jpg.size()<=160*1024,"HUD preview stays inside its receipt budget")
	if jpg.size()>0 and jpg.size()<=160*1024:
		var file:=FileAccess.open(folder.path_join("server_hud.jpg"),FileAccess.WRITE)
		file.store_buffer(jpg)
		file.close()
func chat_controls(session:RefCounted)->void:
	var overlay:Control=game.session_menu.server_hud
	if DisplayServer.get_name()=="headless":
		# There is no captured pointer or keyboard focus in this driver.
		# The isolated desktop branch exercises the physical event chain.
		check(overlay._command("say test").is_empty() and session.social.messages.size()==1,"headless console delivers server chat")
		check("admin add" in overlay._command("help") and "enabled" in overlay._command("admin add me") and session.social.can_develop(),"headless console grants the owner access")
		return
	key(KEY_T,true);key(KEY_T,false)
	check(overlay.mode=="chat" and overlay.entry.has_focus() and Input.mouse_mode==Input.MOUSE_MODE_VISIBLE,"T opens focused server chat")
	var chat_revision:int=game.player_hud.inventory.snapshot().revision
	key(KEY_G,true);key(KEY_G,false);key(KEY_T,true);key(KEY_T,false)
	check(overlay.entry.text=="gt" and game.player_hud.inventory.snapshot().revision==chat_revision,"typing G and T only edits chat")
	await preview(overlay)
	overlay.entry.text="test message"
	key(KEY_ENTER,true);key(KEY_ENTER,false)
	check(session.social.messages.size()==1 and overlay.mode=="" and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED,"Enter sends one chat and recaptures input")
	key(KEY_F1,true);key(KEY_F1,false)
	check(overlay.mode=="console" and overlay.entry.has_focus() and "admin add" in overlay._command("help"),"F1 opens local command help")
	overlay.entry.text="admin add me"
	key(KEY_ENTER,true);key(KEY_ENTER,false)
	check(session.social.can_develop(),"host can self-grant through F1")
	key(KEY_ESCAPE,true);key(KEY_ESCAPE,false)
	check(overlay.mode=="" and not game.session_menu.opened,"Escape closes only the overlay")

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
			var socket:=PacketPeerUDP.new()
			socket.bind(0,"127.0.0.1")
			var port:=socket.get_local_port()
			socket.close()
			for argument:String in OS.get_cmdline_user_args():
				if argument.begins_with("--game-port="):port=int(argument.trim_prefix("--game-port="))
			# This regression must stay local regardless of the player's preferences.
			panel.public_host.set_pressed_no_signal(false)
			panel.port.value=port;await panel._host()
			check(session.listing_status().is_empty(),"private host opens no public listing or gateway mapping")
			check(session.mode=="hosting" and session.entity==1 and game.motion_driver!=null,"normal Host action binds the existing local player through the shared native motor")
			if session.mode=="hosting":
				check(game.movement.has_meta("_tf_player_motor_owner") and not game.player_hud.enabled and game.session_menu.mode_button.disabled,"joined movement profile leases the original motor and disables unsupported gameplay controls centrally")
				game.player_view.entry.finish()
				game.session_menu.set_open(false)
				await process_frame
				game.app_focused=true;Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
				await chat_controls(session)
				var hud:Node=game.player_hud
				key(KEY_TAB,true);key(KEY_TAB,false)
				hud.show_side("Players")
				check(hud.inventory_open and hud.player_list.is_visible_in_tree() and "Owner" in hud.player_list.text and "Admin" in hud.player_list.text,"TAB player list shows the current role")
				hud.show_side("Dev Bag")
				check(hud.active_tab=="Dev Bag","admin receives developer tabs")
				var before_rev:int=hud.inventory.snapshot().revision
				game.session_menu.dev_bag.give(101)
				check(hud.inventory.snapshot().revision>before_rev,"admin grant reaches real host inventory")
				hud.show_side("Dev Shapes")
				game.session_menu.dev_shapes.material.select(0)
				game.session_menu.dev_shapes.use_shape(2)
				check(not hud.inventory_open and hud.active_item==101 and game.structure_shape==2,"authorized Dev Shapes equips the requested material and shape")
				hud.set_open(true)
				hud.show_side("Dev Bag")
				before_rev=hud.inventory.snapshot().revision
				game.session_menu.dev_bag.give(701)
				check(hud.inventory.snapshot().revision>before_rev and hud.inventory.snapshot().slots.any(func(slot):return slot.item==701),"authorized Dev Bag supplies a furniture object")
				var spawner:RefCounted=game.session_menu.spawner
				var result:Dictionary=hud.spawn_request.call("zombie")
				check(result.ok and is_instance_valid(spawner.last_spawn) and session._spawn_poses.size()==1,"admin creates host resident and shared zombie pose · "+result.reason)
				result=hud.spawn_request.call(game.world_vehicle.Packs.DEFAULT)
				while spawner.vehicle_busy and Time.get_ticks_msec()<deadline:await process_frame
				check(result.ok and game.world_vehicle.last_spawn_identity>0 and session._spawn_poses.size()==2,"admin creates parked host vehicle and shared pose · "+result.reason)
				for frame:Array in session._spawn_poses.values():
					var decoded:Dictionary=session.Wire.decode_value(session.Wire.encode_value(frame))
					if decoded.ok:await spawner.present_spawn(frame[1],frame[2],frame[3])
					check(decoded.ok and is_instance_valid(spawner._replicas.get(frame[1])),"late peer can present the host spawn from catalog")
				spawner.clear_shared()
				session.social.admin("remove","me")
				check(not hud.developer_allowed(),"removing self closes developer access")
				before_rev=hud.inventory.snapshot().revision
				check(hud.developer_request.call(101,1,before_rev).reason=="Server admin required" and hud.spawn_request.call("zombie").reason=="Server admin required" and before_rev==hud.inventory.snapshot().revision,"authority refuses direct grants and spawns after revocation")
				hud.set_open(false)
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
