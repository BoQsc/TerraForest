# SPDX-License-Identifier: 0BSD
extends SceneTree
const Capture=preload("res://tests/coop_capture.gd")
var failures:=0
var game:Node
class BodyRoute extends "res://addons/addon_game_session/session_service.gd":
	var center:Vector3
	var accepting:=false
	var watching:=0
	var sent:Array=[]
	func interest_position(_principal:int)->Vector3:return center
	func _control(peer:int,value:Array)->bool:
		if not accepting:return false
		if value[1]!=watching:return true
		sent.append([peer,Wire.encode_value(value)])
		return true

func _initialize()->void:run.call_deferred()
func check(ok:bool,label:String)->void:
	print("PASS " if ok else "FAIL ",label)
	if not ok:failures+=1
func key(code:int,pressed:bool)->void:
	var event:=InputEventKey.new();event.physical_keycode=code;event.pressed=pressed
	event.keycode=code
	if pressed and code>=KEY_A and code<=KEY_Z:event.unicode=code+32
	root.push_input(event,true)
func preview_folder()->String:
	if not "--hud-preview" in OS.get_cmdline_user_args() or DisplayServer.get_name()=="headless":return ""
	for argument:String in OS.get_cmdline_user_args():
		if argument.begins_with("--check-evidence-dir="):return argument.trim_prefix("--check-evidence-dir=")
	return ""
func preview(overlay:Control)->void:
	if preview_folder().is_empty():return
	overlay._message("Fern joined the server.")
	overlay._message("Fern   Meet at the river?")
	await create_timer(0.25).timeout
	check(overlay.visible and overlay.modulate.a==1.0 and not overlay.entry.visible and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED,"incoming lines fade in without taking gameplay focus")
	if "--party-preview" in OS.get_cmdline_user_args() or "--party-chat-preview" in OS.get_cmdline_user_args() or "--seat-preview" in OS.get_cmdline_user_args() or "--console-preview" in OS.get_cmdline_user_args():return
	await process_frame
	await RenderingServer.frame_post_draw
	save_preview(root.get_texture().get_image().get_region(Rect2i(0,0,640,600)))
func save_preview(crop:Image)->void:
	var folder:=preview_folder()
	if folder.is_empty():return
	var jpg:=crop.save_jpg_to_buffer(.88)
	if jpg.size()>160*1024:jpg=crop.save_jpg_to_buffer(.68)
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
	session.social._record("Fern   Ready at camp.")
	key(KEY_W,true)
	key(KEY_T,true);key(KEY_T,false)
	check(overlay.mode=="chat" and overlay.entry.has_focus() and Input.mouse_mode==Input.MOUSE_MODE_VISIBLE,"T opens focused server chat")
	check(game.controls.direction()==Vector3.ZERO and not game._movement_input_available(),"opening chat cancels held movement")
	key(KEY_W,false)
	overlay.entry.release_focus()
	game._restore_gameplay_mouse()
	check(Input.mouse_mode==Input.MOUSE_MODE_VISIBLE and game._ui_owns_cursor(),"returning window focus leaves the cursor with chat")
	Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	key(KEY_W,true)
	check(overlay.entry.has_focus() and overlay.entry.text=="w" and not game._movement_input_available() and not game.controls.held.has(KEY_W),"typing restores entry focus and cannot steer even if the pointer was recaptured")
	key(KEY_W,false)
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	overlay.entry.clear()
	var chat_revision:int=game.player_hud.inventory.snapshot().revision
	key(KEY_G,true);key(KEY_G,false);key(KEY_T,true);key(KEY_T,false)
	check(overlay.entry.text=="gt" and game.player_hud.inventory.snapshot().revision==chat_revision,"typing G and T only edits chat")
	overlay.entry.text="On my way."
	key(KEY_ENTER,true);key(KEY_ENTER,false)
	check(session.social.messages.size()==2 and overlay.mode=="" and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED and game._movement_input_available(),"Enter sends one chat and recaptures input")
	check(overlay.visible and overlay.modulate.a==1 and not overlay.entry.visible and overlay.log_view.get_parsed_text()=="\n".join(session.social.messages),"sending keeps the previous message and the new reply visible without fading back in")
	await preview(overlay)
	await chat_scrollback(session,overlay)
	await party_chat_controls(session.social,overlay)
	key(KEY_F1,true);key(KEY_F1,false)
	check(overlay.mode=="console" and overlay.entry.has_focus() and "admin add" in overlay._command("help"),"F1 opens local command help")
	await console_controls(overlay)
	overlay.entry.text="admin add me"
	key(KEY_ENTER,true);key(KEY_ENTER,false)
	check(session.social.can_develop(),"host can self-grant through F1")
	key(KEY_ESCAPE,true);key(KEY_ESCAPE,false)
	check(overlay.mode=="" and not game.session_menu.opened,"Escape closes only the overlay")
	await create_timer(.25).timeout
	check(not overlay.visible and game._movement_input_available(),"the console retires after sliding up")

func console_click(button:Button)->void:
	var point:=button.get_global_rect().get_center()
	for down in [true,false]:
		var event:=InputEventMouseButton.new()
		event.button_index=MOUSE_BUTTON_LEFT
		event.position=point
		event.global_position=point
		event.pressed=down
		root.push_input(event,true)

func console_controls(overlay:Control)->void:
	var view:Control=overlay._drawer
	var viewport:=overlay.get_viewport_rect().size
	check(overlay.position.y<0 and not overlay.server_tab.is_visible_in_tree(),"console begins above the world without chat tabs")
	await create_timer(.35).timeout
	check(overlay.position.is_zero_approx() and overlay.size.is_equal_approx(Vector2(viewport.x,viewport.y*.25)),"console settles across the top quarter of the viewport")
	var revision:int=game.player_hud.inventory.snapshot().revision
	key(KEY_G,true);key(KEY_G,false)
	check(overlay.entry.text=="g" and game.player_hud.inventory.snapshot().revision==revision and not game._movement_input_available(),"G types in the console without dropping an item")
	# LineEdit publishes text_changed at the end of the input frame.
	await process_frame
	check(view.action.text=="Enter","the help shortcut changes to Enter while typing")
	overlay.entry.text="clear"
	console_click(view.action)
	await process_frame
	check(view.output.get_parsed_text().is_empty() and overlay.entry.has_focus() and view.action.text=="help","the action button submits and restores the help shortcut")
	overlay.entry.text="players"
	key(KEY_ENTER,true);key(KEY_ENTER,false)
	await process_frame
	check("Owner" in view.output.get_parsed_text() and overlay.position.y==0 and overlay.entry.has_focus(),"players shows live roles without replaying the opening animation")
	if not preview_folder().is_empty() and "--console-preview" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		var shot:=root.get_texture().get_image()
		shot.resize(1280,720,Image.INTERPOLATE_LANCZOS)
		save_preview(shot.get_region(Rect2i(0,0,1280,300)))
	console_click(view.action)
	await process_frame
	var scroll:VScrollBar=view.output.get_v_scroll_bar()
	check("admin add" in view.output.get_parsed_text() and scroll.value+scroll.page<scroll.max_value,"clicking help starts at the top of the scrollable command list")
	console_click(view.close_button)
	check(overlay.mode=="" and overlay.visible and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED and not view.entry.has_focus(),"Close releases the command field and restores mouse capture before the slide ends")
	key(KEY_F1,true);key(KEY_F1,false)
	await create_timer(.35).timeout
	check(overlay.visible and overlay.position.y==0 and overlay.entry.has_focus() and "admin add" in view.output.get_parsed_text(),"rapid F1 reopening cancels the previous hide and preserves output")
	key(KEY_F1,true);key(KEY_F1,false)
	key(KEY_T,true);key(KEY_T,false)
	await create_timer(.25).timeout
	check(overlay.mode=="chat" and overlay.visible and overlay.entry.has_focus() and overlay.size==Vector2(446,284) and overlay.position==Vector2(88,258) and not view.visible,"T interrupts a closing console with the original chat layout")
	key(KEY_ESCAPE,true);key(KEY_ESCAPE,false)
	key(KEY_F1,true);key(KEY_F1,false)

func chat_scrollback(session:RefCounted,overlay:Control)->void:
	var social:RefCounted=session.social
	for i in 20:social._record("Fern   Trail %d"%i)
	key(KEY_T,true);key(KEY_T,false)
	await process_frame
	await process_frame
	var bar:VScrollBar=overlay.log_view.get_v_scroll_bar()
	check(bar.max_value>bar.page and bar.value+bar.page>=bar.max_value-1,"opening a long transcript starts at the latest message")
	bar.value=48
	var offset:=bar.value
	var height:float=overlay.log_view.size.y
	overlay.entry.text="Still reading"
	social._record("Birch   Waiting by the lake.")
	await process_frame
	check(is_equal_approx(bar.value,offset) and overlay.entry.text=="Still reading" and overlay.entry.has_focus(),"incoming chat preserves the draft and scrollback position")
	social._last.erase(session.principal)
	key(KEY_ENTER,true);key(KEY_ENTER,false)
	await process_frame
	await process_frame
	check(is_equal_approx(bar.value,offset) and is_equal_approx(overlay.log_view.size.y,height) and overlay.log_view.get_parsed_text()=="\n".join(social.messages),"sending while reading preserves the scrollback position and transcript height")
	key(KEY_T,true);key(KEY_T,false)
	check(is_equal_approx(bar.value,offset),"reopening the visible conversation keeps its scroll position")
	bar.value=bar.max_value
	for i in 50:social._record("Birch   River %d"%i)
	await process_frame
	await process_frame
	check(social.messages.size()==social.HISTORY and overlay.log_view.get_parsed_text()=="\n".join(social.messages) and bar.value+bar.page>=bar.max_value-1,"chat follows the tail and retires only the oldest lines at the history limit")
	key(KEY_ESCAPE,true);key(KEY_ESCAPE,false)
	check(not overlay.visible and game._movement_input_available(),"Escape restores play without sending another message")

func party_chat_controls(social:RefCounted,overlay:Control)->void:
	key(KEY_T,true);key(KEY_T,false)
	key(KEY_TAB,true);key(KEY_TAB,false)
	check(overlay.party_tab.disabled and overlay.server_tab.button_pressed and overlay.entry.has_focus(),"party tab needs membership and Tab never opens the inventory while typing")
	social.admitted(49,49,1)
	social.players[49].name="Fern"
	social._change_party(49,"invite",1)
	key(KEY_N,true);key(KEY_N,false)
	check(social.invitation(1)==49 and overlay.entry.text=="n","typing N in chat does not decline an invitation")
	key(KEY_ESCAPE,true);key(KEY_ESCAPE,false)
	key(KEY_N,true);key(KEY_N,false)
	check(social.invitation(1)==0 and social.party(1)==0,"N declines an invitation during play")
	social._change_party(49,"invite",1)
	key(KEY_Y,true);key(KEY_Y,false)
	check(social.party(1)==49,"Y accepts an invitation during play")
	key(KEY_T,true);key(KEY_T,false)
	overlay.entry.text="Server draft"
	social._say(49,"Meet me at the river?",49)
	check("•" in overlay.party_tab.text and overlay.entry.text=="Server draft" and not "river?" in overlay.log_view.get_parsed_text(),"party activity marks the other tab without changing the public draft or transcript")
	key(KEY_TAB,true);key(KEY_TAB,false)
	key(KEY_W,true);key(KEY_W,false)
	check(overlay.party_tab.button_pressed and overlay.entry.text=="w" and overlay.entry.has_focus() and not game._movement_input_available() and overlay.log_view.get_parsed_text()=="Fern   Meet me at the river?","Tab selects only party history and keeps movement keys in the input")
	overlay.entry.text="Bringing supplies"
	social._record("Birch   Hello everyone")
	check("•" in overlay.server_tab.text and overlay.entry.text=="Bringing supplies" and not "Birch" in overlay.log_view.get_parsed_text(),"an incoming server message cannot redirect a party reply")
	overlay.server_tab.pressed.emit()
	check(overlay.entry.text=="Server draft" and overlay.log_view.get_parsed_text()=="\n".join(social.messages),"Server button restores its own draft and scrollback")
	overlay.party_tab.pressed.emit()
	check(overlay.entry.text=="Bringing supplies" and overlay.entry.has_focus(),"Party button restores its own draft and keyboard focus")
	if not preview_folder().is_empty() and "--party-chat-preview" in OS.get_cmdline_user_args():
		await process_frame
		await RenderingServer.frame_post_draw
		save_preview(root.get_texture().get_image().get_region(Rect2i(0,0,640,600)))
	social._last.erase(1)
	key(KEY_ENTER,true);key(KEY_ENTER,false)
	check(social.party_messages.size()==2 and social.party_messages[-1].ends_with("Bringing supplies") and social.messages[-1].ends_with("Hello everyone") and overlay.visible and "PARTY CHAT" in overlay.title.text and overlay.log_view.get_parsed_text()=="\n".join(social.party_messages),"Enter sends only to Party and keeps the private conversation visible")
	social._record("Birch   Server news")
	check("SERVER CHAT" in overlay.title.text and not "Bringing supplies" in overlay.log_view.get_parsed_text(),"public popups stay separate from the private transcript")
	key(KEY_T,true);key(KEY_T,false)
	check(overlay.party_tab.button_pressed and overlay.entry.text.is_empty() and overlay.log_view.get_parsed_text()=="\n".join(social.party_messages),"reopening remembers the chosen party channel after a public popup")
	overlay.entry.text="Private draft"
	social._change_party(49,"kick",1)
	check(not overlay.visible and overlay.entry.text.is_empty() and overlay.log_view.get_parsed_text().is_empty() and social.party_messages.is_empty(),"losing membership closes party chat and clears private text")
	key(KEY_T,true);key(KEY_T,false)
	check(overlay.party_tab.disabled and overlay.entry.text=="Server draft" and not "Private draft" in overlay.log_view.get_parsed_text(),"leaving never transfers a private draft into Server")
	key(KEY_ESCAPE,true);key(KEY_ESCAPE,false)
	social.departed(49)

func supply(inventory:RefCounted,item:int,count:int=1)->int:
	var index:int=inventory.snapshot().slots.find_custom(func(slot):return slot.item==item and slot.count>=count)
	if index<0:
		inventory.grant(item,count,inventory.snapshot().revision)
		index=inventory.snapshot().slots.find_custom(func(slot):return slot.item==item and slot.count>=count)
	return index

class TestProbe extends RefCounted:
	var uses:=0
	func use(queries:RefCounted,start:Vector3,end:Vector3)->Dictionary:
		if queries!=null and is_equal_approx(start.distance_to(end),8.0):uses+=1
		return {"ok":true,"reason":"Survey complete"}

func shared_probe(hud:Node,bag:RefCounted)->void:
	# Exercise the read-only addon hook with a hand-held book. Placement
	# materials can have no hand animation and cannot stand in for a tool.
	const BOOK:=214
	var probe:=TestProbe.new()
	var catalog:RefCounted=hud.addon_catalog
	if catalog==null or catalog.definitions.has(BOOK):
		check(false,"survey test requires an available provider and unused test hook");return
	hud.equip_inventory(supply(bag,BOOK))
	for i in 65:await physics_frame
	var revision:int=bag.snapshot().revision
	catalog.definitions[BOOK]={"action":probe}
	var click:=InputEventMouseButton.new();click.button_index=MOUSE_BUTTON_LEFT;click.pressed=true
	root.push_input(click,true);click.pressed=false;root.push_input(click,true)
	for i in 130:
		if probe.uses>0:break
		await physics_frame
	catalog.definitions.erase(BOOK)
	check(probe.uses==1 and bag.snapshot().revision==revision,"shared left click performs one read-only addon observation without consuming the item")

func shared_items()->void:
	var hud:Node=game.player_hud
	var bag:RefCounted=hud.inventory
	var combat:Node=game.combat
	var headless:=DisplayServer.get_name()=="headless"
	var combat_input:Callable=combat.action_input_owned
	var placement_input:Callable=game.object_placement.action_input_owned
	if headless:
		combat.action_input_owned=func():return true
		game.object_placement.action_input_owned=func():return true
	var slot:=supply(bag,9)
	supply(bag,228,15)
	# Stage the pending receipt before the first frame eligible for auto reload.
	combat.session_reload_request=27
	hud.equip_inventory(slot)
	for i in 72:await physics_frame
	var reserve:int=combat.rounds_in_bag(9)
	var loaded:int=combat.state.get_rounds(9)
	game.app_focused=true;Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	check(not combat.reload() and combat.reload_slot<0,"an outstanding reload receipt blocks another animation and payment")
	combat.session_reload_request=-1
	if headless:combat.reload()
	else:key(KEY_R,true);key(KEY_R,false)
	check(combat.reload_slot>=0,"headless reload starts the animation" if headless else "co-op R reaches the existing reload animation")
	for i in 220:
		if combat.reload_slot<0:break
		await physics_frame
	check(combat.state.get_rounds(9)==15 and combat.displayed_count(9)==15 and combat.rounds_in_bag(9)==reserve-(15-loaded),"host reload updates the HUD and consumes the correct private stack once")
	var fired:int=combat.shots
	var capture:=Capture.begin_shot_capture()
	var trigger:=InputEventMouseButton.new();trigger.button_index=MOUSE_BUTTON_LEFT;trigger.pressed=true
	if headless:combat.session_input(trigger)
	else:root.push_input(trigger,true)
	trigger.pressed=false
	if headless:combat.session_input(trigger)
	else:root.push_input(trigger,true)
	check(combat.shots==fired+1 and combat.displayed_count(9)==14,"shared input fires once through the authoritative host item")
	for i in 20:await physics_frame
	check_shot_capture(capture,"host trigger")
	check(combat.shots==fired+1,"release stops shared fire and no second offline loop consumes rounds")
	if not headless:
		var fern:=supply(bag,204)
		hud.equip_inventory(fern)
		game.pitch=-.95;game.camera.rotation.x=game.pitch
		for i in 10:await physics_frame
		check(game.ground_mode and game.ground_preview.last_species==1 and game.ground_preview.is_visible_in_tree(),"shared ground cover restores the fern placement ghost")
		slot=supply(bag,9)
		hud.equip_inventory(slot)
		for i in 4:await physics_frame
		check(hud.active_item==9 and not game.ground_preview.visible and game.ground_preview.result.is_empty(),"switching items clears the shared ground preview")
	var old_revision:int=bag.snapshot().revision
	check(not hud.bucket_request.call(slot,false,old_revision).ok and bag.snapshot().revision==old_revision,"shared water refuses a non-bucket without changing the inventory")
	if not headless:await shared_probe(hud,bag)
	slot=supply(bag,222)
	hud.equip_inventory(slot)
	game.pitch=-.70;game.camera.rotation.x=game.pitch
	game.object_placement.free_placement=true
	for i in 8:await physics_frame
	var before:int=combat.barrels.region_stats().logical_instances
	var revision:int=bag.snapshot().revision
	var target:Dictionary=game.object_placement.target()
	var click:=InputEventMouseButton.new();click.button_index=MOUSE_BUTTON_RIGHT;click.pressed=true
	if headless:game.object_placement.place()
	else:root.push_input(click,true);click.pressed=false;root.push_input(click,true)
	for i in 4:await physics_frame
	check(combat.barrels.region_stats().logical_instances==before+1 and bag.snapshot().revision>revision,"shared barrel click commits one paid native model · "+str(target.get("reason","clear")))
	game.pitch=0;game.camera.rotation.x=0;hud.equip_inventory(0)
	combat.action_input_owned=combat_input
	game.object_placement.action_input_owned=placement_input

func check_shot_capture(capture:AudioEffectCapture,label:String)->void:
	var peak:=Capture.finish_shot_capture(capture)
	check(peak>=.001,label+" reaches the weapons mixer, peak "+str(peak))

func observe_actions(guest:RefCounted)->void:
	var effects:Node=game.impact_effects
	var audio:Node=game.get_node_or_null("WorldAudio")
	if effects==null or audio==null:check(false,"observer has world sound and particles");return
	var point:Vector3=game.camera.global_position-game.camera.global_basis.z*2
	var count:int=effects.emitted_events
	for kind:String in ["terrain","block"]:
		var event:="work/dig" if kind=="terrain" else "work/hammer"
		var sound_before:int=audio.audio.played
		var target:={"kind":kind,"normal":Vector3.UP,"material":"wood","material_id":1,"surface":"dirt" if kind=="terrain" else ""}
		guest._client_control(["action_fx",["tool",1,0,point,target]])
		guest._client_control(["action_fx",["tool",guest.principal,0,point,target]])
		count+=1
		check(effects.emitted_events==count and audio.audio.played==sound_before+1 and Capture.spatial_handle(audio,event,point)>0,"observer emits one positional sound and particle burst without self echo for "+kind)
	var capture:=Capture.begin_shot_capture()
	guest._client_control(["action_fx",["shot",1,9,point,Vector3.FORWARD]])
	var heard:=Capture.spatial_handle(audio,"gun/sidearm",point)>0
	check(heard,"the host shot starts a spatial audio voice at the replicated position")
	for i in 16:await physics_frame
	check_shot_capture(capture,"observer shot")
	var combat:Node=game.combat
	var publish:Callable=combat.session_effect
	var events:Array=[]
	combat.session_effect=func(event:Array):events.append(event)
	for kind:String in ["block","terrain"]:
		var before:int=combat.holes.holes.size()
		var normal:=Vector3.UP if kind=="terrain" else Vector3.BACK
		var material:="soil" if kind=="terrain" else "wood"
		events.clear()
		combat.resolve_impact_feedback({"kind":kind,"material_id":1,"position":point,"normal":normal})
		check(events.size()==1 and combat.holes.holes.size()==before+1,"authority marks and publishes one "+kind+" contact")
		if events.size()!=1:continue
		var decoded:Dictionary=guest.Wire.decode_value(guest.Wire.encode_value(["action_fx",events[0]]))
		var sound:="strike/chip" if kind=="terrain" else "strike/pine"
		var prior:=Capture.spatial_handle(audio,sound,point)
		if decoded.ok:guest._client_control(decoded.value)
		check(decoded.ok and events.size()==1 and combat.holes.holes.size()==before+2 and Capture.spatial_handle(audio,sound,point)>prior and effects.last_event.material==material,"guest mirrors "+kind+" mark and material once without publishing")
		if combat.holes.holes.size()!=before+2:continue
		var hole:Dictionary=combat.holes.holes.back()
		await process_frame
		await process_frame
		check(hole.age>0 and hole.node.is_visible_in_tree() and hole.node.global_position.distance_to(point)<.005 and hole.node.global_basis.z.normalized().dot(normal)>.99,"replicated "+kind+" mark faces out and ages in co-op")
	var total:int=combat.holes.holes.size()
	guest._client_control(["action_fx",["impact",0,0,point,{"kind":"terrain","normal":Vector3.ZERO,"material":"stone","mark":true}]])
	check(combat.holes.holes.size()==total and total>0 and combat.holes.holes.back().node.scale.x>1.0,"invalid contact leaves the soft terrain mark intact")
	combat.session_effect=publish
	var blood:bool=combat.pistol_trial.values.blood
	combat.pistol_trial.set_option("blood",false,false)
	var bursts:int=effects.emitted_events
	guest._client_control(["action_fx",["zombie",0,9,point,Vector3.UP]])
	check(Capture.spatial_handle(audio,"fight/strike",point)>0 and effects.emitted_events==bursts and combat.holes.holes.size()==total,"guest respects local effects preferences for a replicated zombie contact")
	combat.pistol_trial.set_option("blood",blood,false)
	audio.stop_infected_idle()
	var voices:=Capture.begin_shot_capture("TerraForestVoices")
	guest._client_control(["action_fx",["groan",0,0,point,true]])
	for i in 24:await physics_frame
	var peak:=Capture.finish_shot_capture(voices,"TerraForestVoices")
	check(peak>.00001,"observer zombie vocal produces mixed voice samples "+str(peak))
	guest._client_control(["action_fx",["groan",0,0,point,false]])
	check(not audio.audio._channels.any(func(row):return row.key in ["infected/breath","infected/rest","infected/cough"] and row.handle>0),"a replicated interruption stops the idle voice")

func remote_walk(session:RefCounted)->void:
	var audio:Node=game.get_node("WorldAudio")
	var avatar:Node3D=session.activity._bridge.get_ref()._make_avatar(85,1)
	game.add_child(avatar)
	var id:=avatar.get_instance_id()
	avatar.global_position=game.player.global_position
	avatar.present_motion(Vector3.RIGHT*4,true,false,0.0)
	audio._remote_steps()
	var before:int=audio.audio.played
	avatar.global_position+=Vector3.RIGHT*.24
	audio._remote_steps()
	check(audio.audio.played==before+1 and Capture.spatial_handle(audio,"sole/",avatar.global_position,.7)>0,"a grounded remote stride emits a surface footstep at the observed player")
	before=audio.audio.played
	avatar.present_motion(Vector3.RIGHT*4,false,false,0.0)
	avatar.global_position+=Vector3.RIGHT*.24;audio._remote_steps()
	avatar.present_motion(Vector3.RIGHT*4,true,false,0.0)
	audio._remote_steps();avatar.global_position+=Vector3.RIGHT*6;audio._remote_steps()
	check(audio.audio.played==before,"airborne travel and corrections produce no phantom steps")
	avatar.global_position=game.player.global_position+Vector3.RIGHT*2
	avatar.present_carried(6,0,0)
	var torch:Node=avatar.human.torch_effects
	var key:="torch:"+str(id)
	for i in 5:await process_frame
	audio.soundscape()
	check(torch.burning and torch.clock>0 and torch.lamp.light_energy>0 and torch.get_node("Flame").layers==1 and audio.fire_handles.has(key),"visible remote torch burns, lights and plays its spatial loop")
	avatar.hide();audio.soundscape()
	check(not audio.fire_handles.has(key),"hidden vehicle occupant loses the remote torch loop")
	avatar.show();audio.soundscape();avatar.free()
	check(not audio._avatars.has(id) and not audio.fire_handles.has(key),"departed avatar releases its sound and stride state")

func shared_gaits(session:RefCounted,activity:RefCounted)->void:
	var zombie:Node=game.session_menu.spawner.last_spawn
	if not is_instance_valid(zombie):check(false,"shared animation fixture exists");return
	var original:String=zombie._current_clip
	var speed:float=zombie.animation_player.speed_scale
	var key:="z%d"%zombie.get_meta("world_zombie_id",zombie.get_instance_id())
	for clip:String in ["Zombie_Walk_Drag_Right","Zombie_Alert_Walk"]:
		zombie._play_animation(clip,true)
		zombie.animation_player.seek(.35,true)
		zombie.animation_player.speed_scale=0.0
		activity.creatures.receive(session.activity.creatures.snapshot())
		activity.creatures.present(.04)
		var animation:AnimationPlayer=game.session_menu.spawner._replicas[key].get_meta("session_animation")
		check(String(animation.current_animation).get_file()==clip and absf(animation.current_animation_position-.35)<.003,"guest holds the host's blocked "+clip+" pose")
		zombie.animation_player.speed_scale=1.5
		activity.creatures.receive(session.activity.creatures.snapshot())
		activity.creatures.present(.1)
		check(absf(animation.current_animation_position-.5)<.004,"guest resumes "+clip+" at host speed without restarting")
	if not original.is_empty():zombie._play_animation(original,true)
	zombie.animation_player.speed_scale=speed

func preview_frames()->void:
	if DisplayServer.get_name()=="headless":return
	game.app_focused=true;Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	var pitch:float=game.pitch
	var target:Dictionary={}
	for angle:float in [-.9,-1.25,-.65,-1.5]:
		game.pitch=angle;game.camera.rotation.x=game.pitch
		for i in 3:await physics_frame
		target=game._structure_target(false)
		if not target.is_empty():break
	check(not target.is_empty() and game.structure_mode and game.structure_prefab_index<0,"equipped block has a live construction target")
	game._prefab_preview_timer=0
	game.motion_driver.world_process(.005)
	var stable:bool=game.shape_preview.visible and game.prefab_preview.visible
	for i in 22:
		game.motion_driver.world_process(.005)
		if not game.shape_preview.visible or not game.prefab_preview.visible:stable=false
	if not stable:print("BLOCK_PREVIEW ",[game.structure_mode,game.structure_prefab_index,game.model_tool.active,game.player_hud.inventory_open,game.app_focused,Input.mouse_mode,game.motion_driver.construction_available(),game._prefab_preview_timer,game.camera.global_position,target.get("target")])
	game.structure_mode=false;game.motion_driver.world_process(.005)
	check(stable and not game.shape_preview.visible,"block preview persists between target queries and clears when leaving placement")
	game.structure_mode=true;game.pitch=pitch;game.camera.rotation.x=pitch;game._prefab_preview_timer=0

func client_frames(session:RefCounted)->void:
	var spawner:RefCounted=game.session_menu.spawner
	var guest:=preload("res://addons/addon_game_session/session_service.gd").new()
	guest.mode="joined";guest.principal=42
	var activity:=preload("res://addons/addon_game_session/world_activity.gd").new()
	activity.attach(game,session.activity._bridge.get_ref(),guest)
	guest.activity=activity
	await observe_actions(guest)
	await remote_walk(session)
	var id:int=game.world_vehicle.last_spawn_identity
	var remote_id:=id+10000
	var frame:Array=session._spawn_poses["v%d"%id]
	var existing:RigidBody3D=activity._body(id)
	var parked:=existing.global_transform
	var changed:=parked.translated(Vector3.RIGHT*5)
	var adopted:=activity.update_saved_vehicle(frame[1],frame[2],parked)
	activity.ride(["ride",id,0,changed,game.player.global_position,1,frame[2]])
	check(adopted and game.world_vehicle.fleet.get_record(id).pose.origin.is_equal_approx(changed.origin),"parking a checkpoint vehicle updates the local proximity index")
	activity.update_saved_vehicle(frame[1],frame[2],parked)
	var key:="v%d"%remote_id
	await spawner.present_spawn(key,frame[2],frame[3])
	var car:RigidBody3D=spawner._replicas[key]
	var origin:=car.global_position
	var camera_local:Transform3D=game.camera.transform
	var preferred:bool=game.player_view.enabled
	game.player_view.set_enabled(true,false)
	activity.ride(["ride",remote_id,42,car.global_transform,game.player.global_position,2,frame[2]])
	var moved:=car.global_transform.translated(car.global_basis.z*1.25)
	var wheels:PackedByteArray=game.world_vehicle.adapter(car).wheel_pose(car)
	var y:float=car.wheel_steer_pivots[0].position.y
	wheels.encode_half(0,y+.1);wheels.encode_half(8,.3)
	activity.receive(activity.VEHICLES,8,session.Wire.encode_value([[remote_id,2,moved,wheels]]))
	activity.receive(activity.VEHICLES,7,session.Wire.encode_value([[remote_id,2,car.global_transform]]))
	var snapshot:PackedByteArray=session.activity.creatures.snapshot()
	activity.receive(activity.CREATURES,8,snapshot)
	activity.present(.05)
	check(activity.seated() and game.player.has_meta(activity.CARRIER) and car.freeze and car.global_position.distance_to(origin)>.5,"client seat follows newest host pose without local vehicle physics")
	check(car.wheel_steer_pivots[0].rotation.y>.1 and car.wheel_steer_pivots[0].position.y>y+.04 and absf(car.wheel_spin_pivots[0].rotation.x)>.1,"a frozen replica steers, compresses and rolls from host motion")
	for i in 12:activity.present(.05)
	game.player_view.update()
	check(game.camera.current and not game.player_view.active,"guest chase camera takes over from third person")
	check(game.camera.top_level and game.camera.global_position.distance_to(car.global_position)>2.5,"guest chase camera clears the cab")
	var zkey:="z%d"%snapshot.decode_s64(1)
	check(is_instance_valid(spawner._replicas.get(zkey)) and spawner._replicas[zkey].has_meta("session_animation"),"joining player presents animated server resident")
	shared_gaits(session,activity)
	activity.ride(["ride",remote_id,0,moved,game.player.global_position,3,frame[2]])
	game.player_view.update()
	check(game.player_view.active and game.player_view.third_camera.current,"guest third-person view returns after leaving the seat")
	game.player_view.set_enabled(preferred,false)
	check(not game.camera.top_level and game.camera.transform.is_equal_approx(camera_local),"leaving the guest seat restores the local eye transform")
	activity.receive(activity.VEHICLES,9,session.Wire.encode_value([[remote_id,2,frame[3]]]))
	activity.receive(activity.CREATURES,9,PackedByteArray([0]))
	activity.present(.05)
	check(not activity.seated() and not game.player.has_meta(activity.CARRIER) and car.global_transform.is_equal_approx(moved) and not spawner._replicas.has(zkey),"parking wins over delayed motion and a full empty snapshot retires the resident")
	var driver:Array=activity.clothing_ids([{"item":301,"count":1,"private":91},{"item":302,"count":1},{"item":303,"count":1}])
	var rider:Array=activity.clothing_ids([{"item":304,"count":1},{"item":305,"count":1},{"item":306,"count":1}])
	var seats:Array=["ride",remote_id,1,moved,game.player.global_position,4,frame[2],[42],[driver,rider]]
	activity.ride(session.Wire.decode_value(session.Wire.encode_value(seats)).value)
	activity.present(.05)
	check(activity.seated() and activity._rides[42].seat==1 and activity._rides[1].seat==0 and game.camera.top_level,"a joining passenger takes the chase camera alongside the existing driver")
	check(visible_seats(activity,car),"guest sees two distinct seated poses attached to the vehicle")
	check(activity._rides[1].visual.clothing.worn==PackedInt32Array([301,302,303]) and activity._rides[42].visual.clothing.worn==PackedInt32Array([304,305,306]),"guest renders each rider’s own three garment IDs")
	var replay:Array=activity._transition(activity._rides[42],game.player.global_position)
	check(replay[8]==[[301,302,303],[304,305,306]] and session.Wire.encode_value(replay).size()<1168,"late arrivals get seat-ordered clothing without stack metadata")
	activity.ride(["ride",remote_id,1,moved,game.player.global_position,5,frame[2],[42],[driver,[302,0,0]]])
	check(activity._versions[remote_id]==4,"invalid head slot cannot replace an occupied seat")
	if not preview_folder().is_empty() and "--seat-preview" in OS.get_cmdline_user_args():
		var feet:Vector3=game.player.global_position
		var shown:bool=game.player_hud.visible
		game.player_hud.hide()
		var inspect:=Camera3D.new();game.add_child(inspect)
		inspect.global_position=car.to_global(Vector3(-.18,1.05,2.4))
		inspect.look_at(car.to_global(Vector3(0,.74,.1)),Vector3.UP)
		inspect.current=true
		await process_frame
		await RenderingServer.frame_post_draw
		var shot:Image=root.get_texture().get_image()
		save_preview(shot.get_region(Rect2i(shot.get_width()/2-320,shot.get_height()/2-300,640,600)))
		inspect.free();game.camera.current=true
		game.player_hud.visible=shown
		game.player.global_position=feet;game.player.reset_physics_interpolation()
	activity.ride(["ride",remote_id,42,moved,game.player.global_position,5,frame[2],[42]])
	activity.ride(["ride",remote_id,0,moved,game.player.global_position,5,frame[2],[42,43]])
	check(activity._versions[remote_id]==4 and activity._rides[42].seat==1,"duplicate and excess seats cannot replace the last valid roster")
	activity.ride(["ride",remote_id,0,moved,game.player.global_position,5,frame[2],[42]])
	activity.ride(["ride",remote_id,1,moved,game.player.global_position,4,frame[2]])
	activity.present(.05)
	check(activity.seated() and game.player.has_meta(activity.CARRIER) and not activity._rides.has(1),"driver departure and stale seat updates preserve the passenger")
	activity.ride(["ride",remote_id,0,moved,game.player.global_position,6,frame[2]])
	check(not activity.seated() and not game.camera.top_level and game.camera.transform.is_equal_approx(camera_local),"passenger exit restores the original camera")
	var trip:=[remote_id,0,moved,frame[2],true,moved.origin,0.0,42,"E to stop"]
	activity.ride(["ride",remote_id,0,moved,game.player.global_position,7,frame[2],[42]])
	activity.receive(activity.VEHICLES,10,session.Wire.encode_value([trip]))
	activity.present(.05)
	check(activity.seated() and game.trader.ride.active() and game.trader.ride.seated() and is_instance_valid(activity._shuttle.get("visual")) and activity._shuttle.visual.get_parent()==car and activity._rides[42].visual!=activity._shuttle.visual,"guest sees a separate trader driver and seated passenger")
	activity.ride(["ride",remote_id,0,moved,game.player.global_position,8,frame[2]])
	activity.service_park(["service_park",12,remote_id,moved])
	activity.receive(activity.VEHICLES,11,session.Wire.encode_value([trip]))
	check(activity._shuttle.is_empty() and game.trader.ride.remote_trip.is_empty() and not activity.seated(),"delayed service motion cannot bring back a parked trader ride")
	guest._client_control(session.Wire.decode_value(session.Wire.encode_value(["vehicle_removed",remote_id])).value)
	guest._client_control(["spawn_pose",key,frame[2],moved])
	activity.ride(["ride",remote_id,42,moved,game.player.global_position,99,frame[2]])
	check(not spawner._replicas.has(key) and not spawner._requests.has(key) and not activity.seated() and guest._spawn_poses.get(key)==["vehicle_removed",remote_id],"guest retires a picked-up replica and ignores delayed parking and seat messages")
	activity.close()

func hold_motion(session:RefCounted,code:int,direction:Vector3,frames:int)->void:
	# Only the desktop driver can capture a pointer. On the headless driver
	# feed the identical native samples into the existing session input port.
	var headless:=DisplayServer.get_name()=="headless"
	var bridge:RefCounted=session.activity._bridge.get_ref()
	if not headless:key(code,true)
	for i in frames:
		if headless:
			var flags:int=bridge._constants.JUMP if code==KEY_SPACE else 0
			var sample:PackedByteArray=bridge.native_owner.make_input(bridge._sequence+1,direction,game.yaw,game.pitch,flags,0,bridge._view)
			if session.submit_intent(bridge.identity,sample):bridge._sequence+=1
		await physics_frame
	if not headless:key(code,false)

func visible_seats(activity:RefCounted,car:RigidBody3D)->bool:
	var first:Node3D=activity._rides[1].get("visual")
	var second:Node3D=activity._rides[42].get("visual")
	if DisplayServer.get_name()!="headless":
		var glass:=car.get_node_or_null("VehicleVisual/RuntimeBody/Glass") as MeshInstance3D
		if glass==null or not glass.material_override is BaseMaterial3D:return false
		var base:=glass.mesh.surface_get_material(0) as BaseMaterial3D
		var tint:=glass.material_override as BaseMaterial3D
		if not base or tint==base or tint.transparency==BaseMaterial3D.TRANSPARENCY_DISABLED or tint.albedo_color.a>=base.albedo_color.a:return false
	for rider in [first,second]:
		if not is_instance_valid(rider) or rider.get_parent()!=car or not rider.is_visible_in_tree():return false
		if rider.animating():return false
		if game.player_view.selection.active=="original":
			if not "animation_player" in rider.rig or rider.rig.animation_player.is_playing():return false
		elif rider.rig.get_script()!=game.player_view.selection.display_script() or rider.rig.is_processing():return false
	return first.position.distance_to(second.position)>.6

func shared_driving(session:RefCounted)->void:
	var activity:RefCounted=session.activity
	var bridge:RefCounted=activity._bridge.get_ref()
	var vehicles:Node=game.world_vehicle
	var id:int=vehicles.last_spawn_identity
	var car:RigidBody3D=activity._body(id)
	if not is_instance_valid(car):check(false,"shared car exists");return
	var original:Vector3=game.player.global_position
	var safe:Vector3=vehicles.safe_exit_for(game,car,game.player.get_rid())
	check(safe.is_finite(),"host finds a clear approach to the parked vehicle")
	if not safe.is_finite():return
	game.player.global_position=safe
	game.app_focused=true;Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	var preferred:bool=game.player_view.enabled
	game.player_view.set_enabled(true,false)
	var crosshair:CanvasItem=game.help.get_parent().get_node("Crosshair")
	var prior_crosshair:bool=crosshair.visible
	if DisplayServer.get_name()!="headless":
		key(KEY_E,true)
		if game.vehicle_radial.held_since>=0:game.vehicle_radial.held_since-=400
		game.vehicle_radial._process(0.0)
		check(game.vehicle_radial.opened and game.vehicle_radial.identity==id and not activity.seated(),"holding E opens the shared wheel without taking the seat")
		key(KEY_ESCAPE,true);key(KEY_ESCAPE,false);key(KEY_E,false)
		check(not game.vehicle_radial.opened and not activity.seated(),"Escape cancels the shared wheel without taking the vehicle")
	if DisplayServer.get_name()=="headless":activity.interact()
	else:key(KEY_E,true);key(KEY_E,false)
	check(activity.seated() and not car.freeze and game.player.has_meta(activity.CARRIER),"host takes the nearby seat")
	var start:Vector3=car.global_position
	await hold_motion(session,KEY_W,Vector3.FORWARD,50)
	check(game.camera.current and not game.player_view.active and not crosshair.visible,"host third-person camera and crosshair yield to the moving vehicle")
	check(game.camera.top_level and game.camera.global_position.distance_to(car.global_position)>2.5,"host chase camera stays clear across movement and render ticks")
	check(activity._axes(session.principal).z==1 and start.distance_to(car.global_position)>.08 and game.player.global_position.distance_to(car.global_position)<1.0,"host input drives the vehicle without walking the occupant")
	for i in 10:
		if car.linear_velocity.length()<1:break
		await hold_motion(session,KEY_SPACE,Vector3.ZERO,10)
	if DisplayServer.get_name()=="headless":activity.interact()
	else:key(KEY_E,true);key(KEY_E,false)
	check(not activity.seated() and not game.camera.top_level and car.freeze and not game.player.has_meta(activity.CARRIER),"host parks and restores on-foot camera and collision")
	if activity.seated():activity.depart(session.principal)
	game.player_view.update()
	check(game.player_view.active and game.player_view.third_camera.current and crosshair.visible==prior_crosshair,"host exit restores third-person view and the previous crosshair")
	game.player_view.set_enabled(preferred,false)
	game.player.global_position=original
	check(bridge.admit_actor(42,42,1,false),"second physical actor admitted beside host")
	var guest:CharacterBody3D=bridge.authoritative_body(42)
	if not is_instance_valid(guest):return
	var guest_spawn:=guest.global_position
	session.social.admitted(42,42,1)
	var zombie:Node3D=game.session_menu.spawner.last_spawn
	if is_instance_valid(zombie):
		var pursuit:bool=game.zombies.force_pursuit
		game.zombies.force_pursuit=true
		guest.global_position=zombie.global_position+Vector3.RIGHT*1.1
		for i in 4:await physics_frame
		var recipient:Node3D=game.zombies.nearest_recipient(zombie.global_position)
		check(recipient.get_parent()==guest and zombie.behavior_enabled and zombie.target==recipient,"host AI pursues the nearer remote player while the owner plays")
		game.zombies.force_pursuit=pursuit
		var snapshot:PackedByteArray=activity.creatures.snapshot()
		check(snapshot[0]>0 and snapshot.size()<=1168,"resident motion fits one bounded session frame")
		recipient.receive_zombie_attack(3)
		check(activity.creatures._players[42].life.snapshot().health==97 and activity.creatures._players[session.principal].life.snapshot().health==100,"contact is charged only to the selected player")
		session.social.party_action("invite",42)
		session.social._change_party(42,"accept",1)
		activity._publish_party(session._tick)
		var team:Array=session.social.teammates()
		check(team.size()==1 and team[0].health==97 and team[0].position==guest.global_position,"party follows the live guest body and damage on the island")
		session.social._change_party(42,"leave",0)
		session.social.party_action("leave")
	guest.global_position=guest_spawn
	var near:Vector3=vehicles.safe_exit_for(game,car,guest.get_rid())
	if near.is_finite():guest.global_position=near
	activity.request(42,["seat_request",id])
	check(activity._rides.has(42) and not activity.seated(),"joining player takes the free seat without changing host mode")
	if activity._rides.has(42):
		game.player.global_position=near
		check("passenger" in activity._boarding_hint(id),"occupied Ranger offers passenger boarding")
		activity.request(session.principal,["seat_request",id])
		check(visible_seats(activity,car),"host sees two distinct seated poses attached to the vehicle")
		var worn:Array=activity.clothing_ids(game.player_hud.equipment.snapshot(1).slots)
		check(activity._rides[1].visual.clothing.worn==PackedInt32Array(worn),"host passenger wears authoritative equipment")
		check(activity.seated() and vehicles.occupant(id)==activity.ACTOR_BASE+42 and vehicles.occupant(id,1)==activity.ACTOR_BASE+1 and activity._boarding_hint(id)=="Vehicle full","second player rides without taking the guest's steering")
		activity.request(session.principal,["seat_request",0])
		check(not activity.seated() and not car.freeze and vehicles.occupant(id,1)==0 and vehicles.occupant(id)==activity.ACTOR_BASE+42,"passenger exit leaves the driver and vehicle active")
		game.player.global_position=near
		if DisplayServer.get_name()=="headless":activity.interact()
		else:key(KEY_E,true);key(KEY_E,false)
		check(activity.seated() and game.player.has_meta(activity.CARRIER),"E boards the available passenger seat")
		start=car.global_position
		for i in 50:
			bridge.accept_intent(42,bridge.native_owner.make_input(i+1,Vector3.FORWARD,0,0,0,0,bridge._view))
			await physics_frame
		var host_input:Vector3=activity._axes(session.principal)
		check(start.distance_to(car.global_position)>.08 and guest.global_position.distance_to(car.global_position)<1 and host_input.is_zero_approx() and game.player.global_position.distance_to(car.global_position)<1 and activity._axes(42).z==1,"driver input moves both riders without a second motor")
		if car.linear_velocity.length()>2:
			activity.request(session.principal,["seat_request",0])
			check(activity.seated(),"passenger cannot leave a moving vehicle")
		activity.depart(42)
		check(vehicles.occupant(id)==0 and car.freeze and not guest.has_meta(activity.CARRIER) and activity.seated(),"driver disconnect parks without ejecting the passenger")
		activity.request(session.principal,["seat_request",0])
		check(not activity.seated() and not game.player.has_meta(activity.CARRIER) and vehicles.occupant(id,1)==0,"passenger can leave a parked vehicle after driver disconnect")
		if activity.seated():activity.depart(session.principal)
		game.player.global_position=original
	guest.global_position=guest_spawn
	for i in 3:
		bridge.accept_intent(42,bridge.native_owner.make_input(i+51,Vector3.ZERO,0,-.7,0,0,bridge._view))
		await physics_frame
	if is_instance_valid(car):
		var glass:=car.get_node_or_null("VehicleVisual/RuntimeBody/Glass") as MeshInstance3D
		check(not car.has_meta("_tf_seated_cabin") and is_instance_valid(glass) and glass.material_override==null,"empty Ranger recovers the original glass after both players leave")
	for provider:RefCounted in session._domain_providers.values():
		if provider.has_method("reload_item"):await remote_items(provider,session)
	await guest_travel(session,guest)
	session.social.departed(42);activity.depart(42);bridge.retire_actor(42,42,1)

func guest_travel(session:RefCounted,guest:CharacterBody3D)->void:
	var region:Dictionary=game.generated_region.describe(game.terrain.backend.world_seed,game.terrain.backend.world_generator)
	var point:=Vector3.ZERO
	for place:Dictionary in region.get("places",[]):
		var position:Vector3=place.position
		if position.distance_to(guest.global_position)>120:
			point=Vector3(position.x,0,position.z);break
	check(point!=Vector3.ZERO,"the saved world has a distant public destination")
	if point==Vector3.ZERO:return
	var origin:Vector3=game.player.global_position
	var activity:RefCounted=session.activity
	var request:=["travel_request",point]
	activity.request(42,request)
	check(not activity._trips.has(42),"a guest cannot travel before the host grants access")
	session.social.admin("add","42")
	activity.request(42,request)
	check(activity._trips.has(42),"the granted guest starts a trip to a distant destination")
	var deadline:=Time.get_ticks_msec()+17000
	while activity._trips.has(42) and Time.get_ticks_msec()<deadline:await physics_frame
	var feet:=guest.global_position
	check(Vector2(feet.x-point.x,feet.z-point.z).length()<=4.6 and not guest.has_meta("_tf_return_spawn") and game.player.global_position.distance_to(origin)<2,"distant admin travel loads collision for the guest alone")

func late_body(id:int,point:Vector3,expected:PackedByteArray)->void:
	# The real body already exists when each connection becomes active.
	# Capture only the outgoing control messages, including a refused send.
	var route:=BodyRoute.new()
	route._server=true;route.center=point;route.watching=id
	var sender:=preload("res://addons/addon_game_session/session_creatures.gd").new()
	sender.attach(game,route,route)
	route._peers[42]={"state":"world_bootstrap","principal":42}
	route.accepting=true;sender.publish_bodies()
	check(route.sent.is_empty(),"a loading peer receives no body updates before admission")
	route._peers[42].state="active";route.accepting=false
	sender.publish_bodies()
	check(route._peers[42].bodies.is_empty(),"a refused pose is retried instead of being marked delivered")
	route.accepting=true
	sender.publish_bodies();sender.publish_bodies()
	check(route.sent.size()==1 and route.sent[0]==[42,expected],"a late join receives the existing pose exactly once while it stays still")
	route._peers[43]={"state":"active","principal":43}
	sender.publish_bodies()
	check(route.sent.size()==2 and route.sent[1]==[43,expected],"a second guest independently receives the same body without a new death")
	route.center=point+Vector3.RIGHT*60.0
	sender.publish_bodies()
	var removed:PackedByteArray=route.Wire.encode_value(["remains",id,PackedByteArray()])
	check(route.sent.size()==4 and route.sent[2]==[42,removed] and route.sent[3]==[43,removed],"leaving range clears the body on both connections")
	route.center=point
	sender.publish_bodies()
	check(route.sent.size()==6 and route.sent[4]==[42,expected] and route.sent[5]==[43,expected],"returning guests can see an unchanged body again")

func shared_loot(session:RefCounted)->void:
	# Driving and the live ammunition sequence may kill or unload the pursuit
	# actor. Give the loot sequence its own resident via the real admin route.
	session.social.admin("add","me")
	var spawned:Dictionary=game.player_hud.spawn_request.call("zombie")
	session.social.admin("remove","me")
	check(spawned.ok and not game.player_hud.developer_allowed(),"host places a fresh loot target and revokes admin before searching")
	if not spawned.ok:return
	var zombie:Node3D=game.session_menu.spawner.last_spawn
	if not is_instance_valid(zombie):check(false,"shared zombie is available for loot");return
	var loot:Node=game.corpse_loot
	var creatures:RefCounted=session.activity.creatures
	zombie.die()
	for i in 120:await physics_frame
	var id:int=zombie.get_meta("corpse_identity",0)
	check(id>0 and loot.active.has(id) and loot.store.has_contents(id),"defeat retains a searchable native corpse in co-op")
	if id<=0 or not loot.active.has(id):return
	var point:Vector3=loot.search_point(id)
	var pose:PackedByteArray=creatures.body_pose(zombie,point)
	var message:PackedByteArray=session.Wire.encode_value(["remains",id,pose])
	check(pose.size()==creatures.BODY_BYTES and message.size()<=1168,"nearby observers receive a bounded pose without the loot inventory")
	late_body(id,point,message)
	loot.remote_view=true
	creatures.receive_body(session.Wire.decode_value(message).value)
	var replica:Node3D=loot.remote_bodies.get(id)
	check(is_instance_valid(replica) and loot.search_point(id).is_equal_approx(point),"guest sees a stationary replica at the same search point")
	if is_instance_valid(replica):
		var rig:Skeleton3D=replica.get_meta("rig")
		var head:Transform3D=rig.global_transform*rig.get_bone_global_pose(rig.find_bone("Head"))
		var source:PhysicalBone3D=zombie.physical_bones.Head
		check(head.origin.distance_to((source.global_transform*source.body_offset.affine_inverse()).origin)<.025,"guest head pose follows the simulated skeleton without running guest physics")
		var invalid:=pose.duplicate();invalid.encode_float(0,NAN)
		creatures.receive_body(["remains",id,invalid])
		check(loot.search_point(id).is_equal_approx(point),"malformed updates leave the last valid pose intact")
		var shifted:=pose.duplicate();shifted.encode_float(0,point.x+.4)
		creatures.receive_body(["remains",id,shifted])
		creatures._present_bodies(4.0/60)
		var halfway:Transform3D=rig.global_transform*rig.get_bone_global_pose(rig.find_bone("Head"))
		check(absf(halfway.origin.x-head.origin.x-.2)<.01 and absf(loot.search_point(id).x-point.x-.4)<.01,"guest blends the falling skeleton between updates while the search target stays current")
		creatures._present_bodies(5.0/60)
		var settled:Transform3D=rig.global_transform*rig.get_bone_global_pose(rig.find_bone("Head"))
		check(absf(settled.origin.x-head.origin.x-.4)<.01 and creatures._settling.is_empty(),"guest reaches the final body pose and retires smoothing without another packet")
	creatures.receive_body(["remains",id,PackedByteArray()])
	check(loot.remote_bodies.is_empty(),"leaving interest removes the corpse replica")
	loot.remote_view=false
	var original:Vector3=game.player.global_position
	var yaw:float=game.yaw
	var pitch:float=game.pitch
	game.player.global_position=point+Vector3.BACK*1.25
	game.app_focused=true;Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	for i in 24:
		var direction:Vector3=(loot.search_point(id)-game.camera.global_position).normalized()
		game.yaw=atan2(-direction.x,-direction.z);game.pitch=asin(direction.y);game.camera.rotation.x=game.pitch
		await physics_frame
	check(loot.aimed_id()==id and game.world_interaction.describe(game,game.world_interaction.hit(game)).contains("Search zombie"),"an aimed fallen zombie advertises E search to the host")
	var nearby:=Node3D.new()
	game.add_child(nearby);nearby.global_position=game.player.global_position
	game.session_menu.spawner._replicas["v987654"]=nearby
	check(session.activity._nearest()==0,"aimed loot takes priority over a vehicle at the player's feet")
	game.session_menu.spawner._replicas.erase("v987654");nearby.free()
	# Headless has no captured mouse. Use the same shared E binding as the
	# headless trader check, and exercise the physical key on rendered runs.
	if DisplayServer.get_name()=="headless":game.player_hud.supply_collect_request.call(game.player_hud.inventory.get_revision())
	else:key(KEY_E,true);key(KEY_E,false)
	check(loot.ui.opened and loot.ui.identity==id,"the co-op interaction opens the ordinary zombie loot UI")
	if loot.ui.opened:
		var lease:RefCounted=loot.ui.shared_actions
		lease._views[1]["until"]=Time.get_ticks_msec()+10;lease._heartbeat=0
		lease.advance()
		check(loot.ui.opened and lease._views[1]["until"]>Time.get_ticks_msec()+5000,"the host renews an open reachable loot view")
		var slots:Dictionary=loot.store.snapshot(id)
		var before:int=slots.slots[0].count
		var result:Dictionary=lease.request_move(loot.ui,false,0,1,game.player_hud.inventory.snapshot().revision)
		lease.advance()
		check(result.ok and loot.store.snapshot(id).slots[0].count==before-1 and loot.ui.box_state.slots[0].count==before-1,"host loot transfer and UI consume exactly one stored item")
		loot.ui.close()
	game.player.global_position=original;game.yaw=yaw;game.pitch=pitch;game.camera.rotation.x=pitch
	for i in 6:await physics_frame

func party_button(title:String)->bool:
	for button:Button in game.player_hud.party_tools.find_children("*","Button",true,false):
		if button.text==title:
			button.pressed.emit()
			return true
	return false

func party_display(session:RefCounted)->void:
	var social:RefCounted=session.social
	var guide:CanvasLayer=game.destination_guide
	social.players[43].name="Fern"
	for id:int in [44,45]:
		social.admitted(id,id,1)
		social.players[id].name="Birch" if id==44 else "Cedar"
		social.party_action("invite",id)
		social._change_party(id,"accept",1)
	game.player_hud.set_open(false)
	game.app_focused=true
	var at:Vector3=game.player.global_position
	var forward:Vector3=-game.camera.global_basis.z
	forward.y=0;forward=forward.normalized()
	var samples:=[[43,43,1,at+forward*48,84],[44,44,1,at+forward*49,19],[45,45,1,at-forward*1200,100]]
	check(social.update_team([1,samples]),"party accepts live positions for its roster")
	var saved:PackedByteArray=game.map_markers.capture_snapshot()
	for id:int in [43,44]:
		var pins:=preload("res://addons/player_runtime/map_markers.gd").new()
		pins.mark(Vector2(at.x+(-74 if id==43 else 72),at.z+32),"Pine Camp" if id==43 else "Spring",2 if id==43 else 3)
		pins.activate(0)
		social._receive_markers(id,["party_marks",1,pins.capture_snapshot()])
	guide._process(.25)
	check(guide.compass.party_markers.size()==2 and game.map_markers.capture_snapshot()==saved,"remote flags reach the compass without changing personal markers")
	check(guide.compass.party_markers[0].title=="Pine Camp" and guide.compass.party_markers[0].icon==2 and guide.compass.party_markers[1].icon==3,"compass receives both custom names and distinct icons")
	var panel:Control=guide.party_panel
	check(panel.visible and panel.rows.size()==3 and panel.rows[0].name=="Fern" and panel.rows[1].health==19 and panel.ranges==PackedStringArray(["48 m","49 m","1.20 km"]),"HUD shows party names, health and metric distances")
	check(guide.compass.party_bearings.size()==3 and absf(guide.compass.party_bearings[0].x)<.01 and absf(guide.compass.party_bearings[2].x)>3,"compass tracks coincident and rear party bearings")
	var crop:Image
	if not preview_folder().is_empty() and "--party-preview" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		var hud:=root.get_texture().get_image()
		crop=Image.create(1060,480,false,hud.get_format())
		crop.blit_rect(hud,Rect2i(hud.get_width()/2-320,0,640,120),Vector2i.ZERO)
		crop.blit_rect(hud,Rect2i(hud.get_width()-420,0,420,480),Vector2i(640,0))
	game.world_map.set_open(true)
	var view:Control=game.world_map.view
	guide._process(0)
	check(game.world_map.opened and not panel.visible and not guide.compass.visible,"map replaces the party HUD while open")
	if DisplayServer.get_name()!="headless":
		if crop!=null:
			var deadline:=Time.get_ticks_msec()+8000
			while game.world_map.texture==null and game.world_map.worker!=null and Time.get_ticks_msec()<deadline:
				social.update_team([1,samples])
				await process_frame
			view.queue_redraw()
		await process_frame
		await RenderingServer.frame_post_draw
		var labels:Array=view.party_labels
		check(labels.size()==3 and not labels[0].intersects(labels[1]) and not Rect2(Vector2.ZERO,view.size).has_point(view.world_to_map(samples[2][3])),"map separates clustered teammates and marks a distant teammate at the edge")
		check(view.pin_labels.size()==2 and not view.pin_labels[0].rect.intersects(view.pin_labels[1].rect),"map names both authors even when their marker numbers match")
		if crop!=null:
			var middle:=Vector2i(view.get_global_transform_with_canvas()*view.size*.5)
			crop.blit_rect(root.get_texture().get_image(),Rect2i(middle-Vector2i(320,180),Vector2i(640,360)),Vector2i(0,120))
			if "--marker-preview" not in OS.get_cmdline_user_args():save_preview(crop)
		check(view.pin_labels.size()==2 and view._select_pin(view.pin_labels[0].rect.get_center()) and guide.destination.get("pin_owner")==43,"clicking a teammate's flag selects it for navigation")
		var updated:=preload("res://addons/player_runtime/map_markers.gd").new()
		updated.mark(Vector2(at.x-74,at.z+32),"New shelter",1);updated.activate(0)
		social._receive_markers(43,["party_marks",1,updated.capture_snapshot()])
		guide._process(0)
		check(guide.destination.title=="Fern · New shelter" and guide.destination.icon==1,"a remote edit updates the route already being followed")
		social._receive_markers(43,["party_marks",1,PackedByteArray()])
		guide._process(0)
		check(not guide.destination.has("pin_owner") and guide.party_markers.size()==1,"removing a tracked flag releases its guidance")
		view.center=Vector2(0 if at.x>1000 else 2000,0 if at.z>1000 else 2000)
		view.queue_redraw()
		await process_frame
		await RenderingServer.frame_post_draw
		var remote:Vector3=guide.party_markers[0].position
		var outside:Vector2=view.world_to_map(remote)
		check(not Rect2(Vector2.ZERO,view.size).has_point(outside) and view.pin_labels.size()==1 and view._select_pin(view._pin_anchor(outside)) and view.world_to_map(remote).is_equal_approx(view.size*.5),"selecting an edge flag recenters the map on the distant pin")
		view.follow_player()
	var atlas:CanvasLayer=game.world_map
	var location:Vector2=view.world_to_map(at+Vector3(26,0,56))
	atlas.open_context(location)
	check(game.world_map.context_actions.has("mark") and "party marker" in game.world_map.context_actions.mark.text,"the map signals when placing a marker will share it")
	if DisplayServer.get_name()!="headless":
		atlas.marker_name.grab_focus()
		for code:int in [KEY_M,KEY_W,KEY_T,KEY_G]:key(code,true);key(code,false)
		check(atlas.marker_name.text=="mwtg" and atlas.opened and not game._movement_input_available() and game.session_menu.server_hud.mode=="","typing a marker name keeps movement, chat and map shortcuts inactive")
	atlas.marker_name.text="Lookout"
	atlas.icon_choices.get_buttons()[6].button_pressed=true
	game.world_map.context_action("mark")
	var own:int=game.map_markers.active_id
	check(own>0 and social.party_markers.any(func(pin:Dictionary):return pin.mine and pin.id==own),"normal map placement publishes the owner's marker")
	atlas.open_context(location)
	check(atlas.marker_name.text=="Lookout" and atlas.icon_choices.get_pressed_button().choice==6 and guide.destination.title=="Lookout","right-clicking an existing marker restores its name and icon")
	if crop!=null and "--marker-preview" in OS.get_cmdline_user_args():
		await process_frame
		await RenderingServer.frame_post_draw
		var screen:=root.get_texture().get_image()
		var scale:=Vector2(screen.get_size())/root.get_visible_rect().size
		var center:=Vector2i(scale*(atlas.context_menu.get_global_transform_with_canvas()*(atlas.context_menu.size*.5)))
		check(atlas.context_menu.size.y<400 and root.get_visible_rect().encloses(atlas.context_menu.get_global_rect()),"marker editor and actions fit the map viewport")
		var origin:=(center-Vector2i(210,240)).clamp(Vector2i.ZERO,screen.get_size()-Vector2i(420,480))
		crop.blit_rect(screen,Rect2i(origin,Vector2i(420,480)),Vector2i(640,0))
		save_preview(crop)
	atlas.marker_name.text="Forest"
	atlas.icon_choices.get_buttons()[4].button_pressed=true
	atlas.context_actions.save.pressed.emit()
	check(game.map_markers.active_id==own and guide.destination.title=="Forest" and social.party_markers.filter(func(pin:Dictionary):return pin.mine and pin.icon==4 and pin.title=="Forest").size()==1,"saving an edit updates one shared marker and keeps navigation")
	game.map_markers.unmark(own)
	check(not social.party_markers.any(func(pin:Dictionary):return pin.mine),"normal removal withdraws the owner's party marker")
	game.map_markers.restore_snapshot(saved)
	game.world_map.set_open(false)
	social.departed(44);social.departed(45)
	game.player_hud.set_open(true);game.player_hud.show_side("Players")

func party_controls(session:RefCounted)->void:
	var hud:Node=game.player_hud
	hud.set_open(true);hud.show_side("Players")
	session.social.admitted(43,43,1)
	check(hud.party_tools.is_visible_in_tree() and party_button("Invite to party") and session.social.invitation(43)==1,"Players tab invites another player into a new party")
	session.social._change_party(43,"accept",1)
	await party_display(session)
	check("Your party" in hud.player_list.text and party_button("Remove from party") and session.social.party(43)==0,"leader can see and remove an accepted member")
	check(party_button("Leave party") and session.social.party(1)==0,"Players tab can leave a party")
	session.social._change_party(43,"invite",1)
	check(party_button("Accept") and session.social.party(1)==43,"Players tab accepts an incoming invitation")
	session.social.departed(43)
	check(session.social.party(1)==1,"leader disconnect transfers control to the remaining player")
	hud.set_open(false)
	game.destination_guide._process(.25)
	check(not game.destination_guide.party_panel.visible and game.destination_guide.compass.party_bearings.is_empty() and game.destination_guide.compass.party_markers.is_empty(),"leaving removes HUD and compass teammates and flags")
	game.app_focused=true;Input.mouse_mode=Input.MOUSE_MODE_CAPTURED

func host_merchant(session:RefCounted)->void:
	var shop:Node=game.trader
	var original:CharacterBody3D=shop.actor
	shop.set_process(false)
	var seller:=CharacterBody3D.new();seller.collision_layer=8;seller.collision_mask=0
	var shape:=CollisionShape3D.new();shape.shape=CapsuleShape3D.new();shape.shape.radius=.34;shape.shape.height=1.8
	seller.add_child(shape);shape.position.y=.9;shop.add_child(seller);shop.actor=seller
	seller.global_position=game.camera.global_position-game.camera.global_basis.z*1.6-Vector3.UP*1.45
	var inventory:RefCounted=game.player_hud.inventory
	supply(inventory,601,50)
	var coins:int=shop.trader.count(inventory,601)
	var logbook:RefCounted=game.quests.store
	var saved:PackedByteArray=logbook.capture_storage_snapshot()
	var point:Vector3=game.player.global_position+(-game.camera.global_basis.z*Vector3(1,0,1)).normalized()*2
	var entry:={"key":124,"layout":"coal_mine","title":"Nearby test mine","origin":Vector3i(point),"rotation":0,"marker":point,"bounds":AABB(point+Vector3(-1,0,3),Vector3(5,5,5)),"residents":PackedInt64Array([12401]),"containers":PackedInt64Array(),"coins":20,"xp":80}
	logbook.restore_storage_snapshot(PackedByteArray())
	logbook.register_locations(1703,[entry]);logbook.initialize_introduction(logbook.snapshot().revision)
	for i in 4:await physics_frame
	game.app_focused=true;Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	if DisplayServer.get_name()=="headless":game.player_hud.supply_collect_request.call(inventory.get_revision())
	else:key(KEY_E,true);key(KEY_E,false)
	check(shop.ui.opened and shop.ui.session_request.is_valid(),"owner can open the shared merchant with E before a guest joins")
	if shop.ui.opened:
		shop.ui.select_mode("Trade")
		shop.ui._commit(102,1,true,shop.ui.player_revision,shop.ui.stock_revision)
		check(shop.trader.count(inventory,601)==coins-4,"owner trade goes through the gameplay dispatcher and pays once")
		shop.ui.select_mode("Quests");shop.ui.quest_button.pressed.emit()
		check(game.quests.current().get("party",false) and logbook.snapshot().phase==0 and shop.ui.quest_abandon.visible,"actual trader reserves a party job without starting its encounter")
		shop.ui.close()
	shop.actor=original;seller.free();shop.set_process(true)
	var prior:PackedByteArray=inventory.capture_storage_snapshot()
	var pitch:float=game.pitch
	for i in 3:await physics_frame
	game.quests.rally._process(.5)
	if game.quests.rally.visible:
		var direction:Vector3=(game.quests.rally.global_position-game.camera.global_position).normalized()
		game.pitch=asin(direction.y);game.camera.rotation.x=game.pitch
		for i in 4:await physics_frame
	check("Start party quest" in game.world_interaction.describe(game,game.world_interaction.hit(game)),"shared rally displays the E prompt on real collision")
	if DisplayServer.get_name()=="headless":game.player_hud.supply_collect_request.call(inventory.get_revision())
	else:key(KEY_E,true);key(KEY_E,false)
	check(logbook.snapshot().phase==3 and session.social.reservation(1).is_empty(),"E starts a party quest through the live gameplay dispatcher")
	game.destination_guide.refresh()
	check(game.destination_guide.objective.visible and "remaining" in game.destination_guide.objective.text,"party objective HUD shows remaining targets")
	game.pitch=pitch;game.camera.rotation.x=pitch
	session.social.party_action("leave")
	inventory.restore_storage_snapshot(prior);logbook.restore_storage_snapshot(saved)
	game.destination_guide.refresh();game.player_hud.refresh()

func shared_merchant(provider:RefCounted,state:Dictionary,session:RefCounted)->void:
	var shop:Node=game.trader
	var merchant:RefCounted=shop.trader
	var bag:RefCounted=state.inventory
	var stock:RefCounted=merchant.stock
	var actor:Dictionary=provider.actor_context(state.profile)
	if not state.has("quests") or not actor.get("input_ready",false):
		check(false,"guest has a private quest log and an active pose · "+str([state.has("quests"),actor.keys(),state.profile,provider._principal_for_profile(state.profile)]));return
	var original:CharacterBody3D=shop.actor
	shop.set_process(false)
	var seller:=CharacterBody3D.new();seller.collision_layer=8;seller.collision_mask=0
	var shape:=CollisionShape3D.new();shape.shape=CapsuleShape3D.new();shape.shape.radius=.34;shape.shape.height=1.8
	seller.add_child(shape);shape.position.y=.9;shop.add_child(seller);shop.actor=seller
	seller.global_position=actor.origin+Vector3.RIGHT*6-Vector3.UP*1.45;seller.force_update_transform()
	supply(bag,601,50)
	var coins:int=merchant.count(bag,601)
	var stock_at:int=stock.snapshot().revision
	var items:int=merchant.count(stock,102)
	check(not provider.trade_goods(state.profile,102,2,true,bag.snapshot().revision,stock_at,-1).ok and merchant.count(bag,601)==coins,"trader refuses a remote purchase outside the interaction range")
	seller.global_position=actor.origin+Vector3.RIGHT*1.4-Vector3.UP*1.45;seller.force_update_transform()
	# Let the live physics space publish the interaction capsule. The test
	# guest has no network socket, so bind it only for synchronous requests.
	provider._connections.erase(42);session._peers.erase(42)
	for i in 2:await physics_frame
	session._peers[42]={"state":"active","principal":42,"families":[]}
	provider._connections[42]={"confirmed":true,"principal":42,"profile":state.profile}
	var sight:Dictionary=game.structures.blocks.raycast_scene(actor.origin,actor.origin+Vector3.RIGHT*3,15,[actor.body.get_rid()])
	check(sight.get("collider")==seller,"published trader is the first visible interaction collider · "+str(sight.get("collider")))
	var sale:Dictionary=provider.trade_goods(state.profile,102,2,true,bag.snapshot().revision,stock_at,-1)
	check(sale.ok and merchant.count(bag,601)==coins-8 and merchant.count(stock,102)==items-2,"a reachable guest buys from the canonical finite stock · "+str(sale.get("reason","")))
	check(not provider.trade_goods(state.profile,102,2,true,bag.snapshot().revision,stock_at,-1).ok and merchant.count(stock,102)==items-2,"a stale stock offer cannot charge the guest twice")
	var returned:Dictionary=provider.trade_goods(state.profile,102,2,false,bag.snapshot().revision,stock.snapshot().revision,-1)
	check(returned.ok and merchant.count(bag,601)==coins-4 and merchant.count(stock,102)==items,"selling restores stock and pays only the acting guest")
	var logbook:RefCounted=state.quests
	var catalog:RefCounted=provider._new_quest_log(bag)
	var point:=Vector3(80,40,80)
	var entry:={"key":125,"layout":"coal_mine","title":"Shared mine","origin":Vector3i(point),"rotation":0,"marker":point,"bounds":AABB(point,Vector3(5,5,5)),"residents":PackedInt64Array([12501]),"containers":PackedInt64Array(),"coins":20,"xp":80}
	catalog.register_locations(1703,[entry]);catalog.initialize_introduction(catalog.snapshot().revision)
	var owner_quest:int=game.quests.store.snapshot().revision
	check(provider._prepare_expedition(logbook,catalog) and provider.visit_merchant(state.profile,"visit",bag.snapshot().revision).ok and logbook.snapshot().introduction==2,"guest talks to the trader using a fresh expedition log")
	var booking:Dictionary=provider.visit_merchant(state.profile,"expedition",bag.snapshot().revision)
	check(booking.ok and logbook.snapshot().phase==3 and not provider.visit_merchant(state.profile,"expedition",bag.snapshot().revision).ok,"expedition supplies can be accepted only once")
	logbook.record_defeated(12501,logbook.snapshot().cycle)
	var reward:Dictionary=provider.visit_merchant(state.profile,"claim",bag.snapshot().revision)
	check(reward.ok and not provider.visit_merchant(state.profile,"claim",bag.snapshot().revision).ok and merchant.count(bag,601)==coins+16 and owner_quest==game.quests.store.snapshot().revision,"quest pays the guest once without changing the owner quest")
	var fields:=["merchant.v1",stock.snapshot().revision,stock.capture_storage_snapshot(),logbook.capture_storage_snapshot()]
	var encoded:PackedByteArray=provider.Wire.encode_value(fields)
	game.quests.session_view=provider._new_quest_log(bag)
	check(not encoded.is_empty() and provider._install_shop(provider.Wire.decode_value(encoded).value) and shop.session_stock.stock!=stock and shop.session_stock.stock.snapshot().revision==stock.snapshot().revision and game.quests.current().introduction==4,"private merchant delivery projects stock and quest progress into separate client owners")
	game.quests.session_view=null;shop.session_stock=null
	shop.actor=original;seller.free();shop.set_process(true)

func remote_vehicle(provider:RefCounted,state:Dictionary,session:RefCounted)->void:
	var vehicles:Node=game.world_vehicle
	var id:int=vehicles.last_spawn_identity
	var car:RigidBody3D=session.activity._body(id)
	var actor:Dictionary=provider.actor_context(state.profile)
	if not is_instance_valid(car) or not actor.get("input_ready",false):
		check(false,"parked vehicle and confirmed guest available for pickup");return
	var guest:CharacterBody3D=actor.body
	var old:Vector3=guest.global_position
	var approach:Vector3=vehicles.safe_exit_for(game,car,guest.get_rid())
	if not approach.is_finite():check(false,"guest can approach the parked vehicle");return
	var bag:RefCounted=state.inventory
	var revision:int=bag.snapshot().revision
	var host_revision:int=game.player_hud.inventory.snapshot().revision
	guest.global_position=approach
	game.world_attack.durability.hit("vehicle:%d"%id,300,17)
	check(not provider.vehicle_item(state.profile,id,-1,revision-1).ok and vehicles.fleet.get_record(id).present,"stale guest pickup preserves the parked vehicle")
	var damage:int=game.world_attack.durability.damage("vehicle:%d"%id,300)
	var result:Dictionary=provider.vehicle_item(state.profile,id,-1,revision)
	var slot:int=bag.snapshot().slots.find_custom(func(row):return row.item==501 and row.wear==damage)
	check(result.ok and slot>=0 and not vehicles.fleet.get_record(id).get("present",false) and session._spawn_poses.get("v%d"%id)==["vehicle_removed",id],"guest pickup preserves wear and replaces the late-join pose · "+result.reason)
	check(not provider.vehicle_item(state.profile,id,-1,bag.snapshot().revision).ok and game.player_hud.inventory.snapshot().revision==host_revision,"guest cannot repeat pickup or charge the host inventory")
	guest.global_position=old
	if slot<0:return
	if slot>=10 and bag.transfer(slot,0,1,bag.snapshot().revision).ok:slot=0
	var bridge:RefCounted=session.activity._bridge.get_ref()
	for i in 4:
		bridge.accept_intent(42,bridge.native_owner.make_input(i+55,Vector3.ZERO,0,-.28,0,0,bridge._view))
		await physics_frame
	revision=bag.snapshot().revision
	check(not provider.vehicle_item(state.profile,0,slot,revision-1).ok and bag.snapshot().revision==revision,"stale vehicle deployment cannot spend the guest item")
	result=provider.vehicle_item(state.profile,0,slot,revision)
	var placed:int=vehicles.last_spawn_identity
	check(result.ok and placed>0 and placed!=id and bag.snapshot().slots[slot].item!=501 and game.world_attack.durability.damage("vehicle:%d"%placed,300)==damage and session._spawn_poses.has("v%d"%placed),"guest deploys one vehicle from its own belt and retains wear · "+result.reason)
	for i in 3:
		bridge.accept_intent(42,bridge.native_owner.make_input(i+59,Vector3.ZERO,0,-.7,0,0,bridge._view))
		await physics_frame

func remote_items(provider:RefCounted,session:RefCounted)->void:
	var profile:Dictionary=provider.create_player(42)
	var state:Dictionary=provider.owners(42)
	if not state.has("combat"):check(false,"guest has private item state");return
	var bag:RefCounted=state.inventory
	var slot:=supply(bag,9)
	supply(bag,228,15)
	var revision:int=bag.snapshot().revision
	var original:int=game.player_hud.inventory.snapshot().revision
	var view:Dictionary=session.activity._bridge.get_ref().presentation_views().get(42,{})
	if view.is_empty():check(false,"host sees the guest rig")
	else:
		var avatar:Node=view.node.get_parent()
		view.node.present_carried(9,0,0)
		for i in 100:
			if avatar.human.current==9 and avatar.human.action_remaining<=0:break
			await physics_frame
	session._peers[42]={"state":"active","principal":42,"families":[]}
	provider._connections[42]={"confirmed":true,"principal":42,"profile":state.profile}
	await shared_merchant(provider,state,session)
	await remote_vehicle(provider,state,session)
	check(game.player_hud.inventory.snapshot().revision==original,"guest purchases and quest claims preserve the host inventory")
	revision=bag.snapshot().revision
	if not view.is_empty():
		var avatar:Node=view.node.get_parent()
		var pose:Dictionary=provider.reload_pose(state.profile,slot,9,revision,true)
		view.node.present_carried(9,0,0)
		check(pose.ok and avatar.human.px9!=null and avatar.human.px9.motion.current_action=="reload_empty" and state.combat.get_rounds(9)==0,"host sees the guest reload before ammo is spent")
		var stage:Node=game.get_node("WorldAudio")
		var prior_release:=Capture.spatial_handle(stage,"gun/release")
		var prior_seat:=Capture.spatial_handle(stage,"gun/seat")
		var capture:=Capture.begin_shot_capture()
		var heard:=false
		for i in 60:
			await physics_frame
			if Capture.spatial_handle(stage,"gun/release",view.node.global_position,.5)>prior_release:
				heard=true
				break
		for i in 8:await physics_frame
		var peak:=Capture.finish_shot_capture(capture)
		check(heard and peak>.00001,"remote magazine release plays at the visible actor, mixer peak "+str(peak))
		var stop:Dictionary=provider.reload_pose(state.profile,slot,9,revision,false)
		check(stop.ok and avatar.human.px9!=null and avatar.human.px9.motion.current_action not in ["reload","reload_empty"],"interruption ends the observer reload")
		for i in 75:await physics_frame
		check(Capture.spatial_handle(stage,"gun/seat")<=prior_seat,"interruption cancels the later remote magazine cue")
	var result:Dictionary=provider.reload_item(state.profile,slot,9,revision)
	check(result.ok and result.get("loaded9")==15 and original==game.player_hud.inventory.snapshot().revision,"guest reload debits only the private profile · "+str(result.get("reason","")))
	check(not provider.reload_item(state.profile,slot,9,revision).ok,"stale guest reload cannot double spend")
	var saved:Dictionary=game.combat.session_counts
	var projection:=preload("res://addons/addon_coop_gameplay/gameplay_domain.gd").new()
	projection._scope=provider._scope
	projection._receipt(199,result)
	check(game.combat.displayed_count(9)==15 and game.combat.state.get_rounds(9)==0,"private receipt projects the remote count without changing solo data")
	game.combat.session_counts=saved
	var stale:Dictionary=provider.fire_item(state.profile,slot,9,revision,false)
	var fired:Dictionary=provider.fire_item(state.profile,slot,9,bag.snapshot().revision,false)
	check(not stale.ok and fired.ok and fired.get("loaded9")==14 and game.combat.state.get_rounds(9)==0,"remote shot validates the original inventory and spends only guest rounds")
	if not view.is_empty():
		var avatar:Node=view.node.get_parent()
		check(avatar.human.px9!=null and avatar.human.px9.motion.current_action=="fire","host sees the guest fire clip")
	check(not provider.fire_item(state.profile,slot,9,bag.snapshot().revision,false).ok and state.combat.get_rounds(9)==14,"immediate repeated fire is refused by the host")
	if fired.ok:
		var projectile:Dictionary=game.combat.projectiles.back()
		check(projectile.principal==42 and projectile.actor.body==session.activity._bridge.get_ref().authoritative_body(42) and projectile.actor.progression==state.progression,"projectile pose and progression belong to the admitted guest")
	slot=supply(bag,222)
	if slot>=10 and bag.transfer(slot,0,bag.snapshot().slots[slot].count,bag.snapshot().revision).ok:slot=0
	var before:int=game.combat.barrels.region_stats().logical_instances
	var before_view:int=session.view
	result=provider._building.place_object(state.profile,slot,222,0,true,bag.snapshot().revision)
	check(result.ok and game.combat.barrels.region_stats().logical_instances==before+1 and original==game.player_hud.inventory.snapshot().revision,"guest barrel uses the guest pose and inventory · "+str(result.get("reason","")))
	check(session.view>before_view and not provider.actor_context(state.profile).get("input_ready",false),"placement fences pre-edit input until the guest sees the changed world")
	provider._connections.erase(42);session._peers.erase(42)
	var creatures:RefCounted=session.activity.creatures
	var bridge:RefCounted=session.activity._bridge.get_ref()
	for i in 4:
		bridge.accept_intent(42,bridge.native_owner.make_input(i+1,Vector3.ZERO,0,-.7,0,0,bridge._view))
		await physics_frame
	check(state.has("life") and creatures._players[42].life==state.life,"guest life binds to the durable private profile")
	if state.has("life"):
		var player:CharacterBody3D=session.activity._bridge.get_ref().authoritative_body(42)
		var saved_spawn:Vector3=state.life.snapshot().spawn
		var saved_revision:int=bag.snapshot().revision
		session._peers[42]={"state":"active","principal":42,"families":[]}
		provider._connections[42]={"confirmed":true,"principal":42,"profile":state.profile}
		check(provider.actor_context(state.profile).get("input_ready",false),"guest regains action authority on the new view before defeat")
		creatures._damage(42,120.0,"Test")
		check(state.life.snapshot().dead and player.has_meta("_tf_return_spawn") and not provider.actor_context(state.profile).ok,"defeated guest loses movement and action authority")
		provider._connections.erase(42);session._peers.erase(42)
		for i in 210:
			if not state.life.snapshot().dead:break
			await physics_frame
		check(not state.life.snapshot().dead and not player.has_meta("_tf_return_spawn") and player.global_position.distance_to(saved_spawn)<6.0 and state.life.snapshot().deaths==1 and bag.snapshot().revision==saved_revision,"guest returns to collision-checked spawn and keeps inventory")
		creatures._damage(42,7.0,"Test")
	provider.release(42)
	check(provider.authenticate(42,profile.credential).ok and provider.owners(42).combat.get_rounds(9)==14,"private item count survives a guest reconnect")
	if state.has("life"):check(provider.owners(42).life.snapshot().health==93 and provider.owners(42).life.snapshot().deaths==1,"private health and defeats survive reconnect")
	if state.has("quests"):check(provider.owners(42).quests.snapshot().introduction==4,"claimed quest survives guest reconnect")
	provider.release(42)

func check_session_flight(admin:bool)->void:
	var menu:Node=game.session_menu
	var role:="admin" if admin else "ordinary player"
	check(menu.server_admin()==admin and game.motion_driver!=null and not menu.visible_ui() and not game.player_hud.inventory_open and not game.fly and not menu.developer,role+" starts in shared gameplay")
	key(KEY_QUOTELEFT,true)
	# Check the press itself. A blocked press must never arm the delayed wheel.
	check(menu.tilde_down<0 and not menu.player_actions.view.visible,role+" cannot arm the solo action wheel")
	key(KEY_QUOTELEFT,false)
	check(not menu.developer and not game.fly,role+" cannot toggle the developer belt")
	key(KEY_QUOTELEFT,true);key(KEY_F,true);key(KEY_F,false);key(KEY_QUOTELEFT,false)
	check(not game.fly and not menu.developer and not menu.player_actions.opened,role+" cannot fly with tilde F")
	menu.toggle_flight()
	check(not game.fly,role+" cannot bypass the flight restriction through the menu")

func admin_travel(session:RefCounted)->void:
	var menu:Node=game.session_menu
	var activity:RefCounted=session.activity
	var original:Vector3=game.player.global_position
	var point:=Vector3(original.x+7,0,original.z)
	check_session_flight(false)
	menu.show_page("World")
	check(menu.navigation.World.disabled and menu.navigation.Developer.disabled and menu.current_page!="World" and not activity._request_travel(1,point),"ordinary players cannot open admin pages or travel directly")
	session.social.admin("add","me")
	check(not menu.navigation.World.disabled and not menu.navigation.Developer.disabled and not menu.developer,"admin gains destinations and diagnostics while keeping gameplay costs")
	menu.set_open(false)
	check_session_flight(true)
	menu.show_page("Developer")
	var prior:bool=game.hud.visible
	menu.developer_command(KEY_F3)
	check(game.hud.visible!=prior and not menu.opened,"admin diagnostic toggles the local display")
	menu.developer_command(KEY_F3)
	menu.developer_command(KEY_F2)
	var page:Node=menu.pages.World.get_child(0)
	check(menu.current_page=="World" and page.is_visible_in_tree() and not page.destinations.is_empty(),"F2 opens the saved destination directory")
	check(not activity._request_travel(1,Vector3(10,100,10)) and not activity._request_travel(1,Vector3(-1,0,0)),"travel refuses client heights and out-of-world points")
	var teleports:=page.find_children("*","Button",true,false).filter(func(button):return button.text=="Teleport")
	check(teleports.size()==page.destinations.size(),"admins can teleport to each listed destination")
	if not teleports.is_empty():
		var target:Vector3=page.destinations[0].position
		teleports[0].pressed.emit()
		check(activity._trips.get(1,{}).get("point")==Vector3(target.x,0,target.z) and not menu.opened,"Teleport queues a host height query for the selected destination")
	menu.show_page("Developer")
	session.social.admin("remove","me")
	await physics_frame;await physics_frame
	check(menu.current_page=="Multiplayer" and not activity._trips.has(1) and not game.player.has_meta("_tf_return_spawn") and game.player.global_position.distance_to(original)<1,"revoking admin closes the page and cancels pending travel")
	session.social.admin("add","me")
	menu.set_open(false);game.world_map.set_open(true)
	check(game.world_map.travel_hint.visible and game.world_map.teleport_to(Vector2(point.x,point.z)) and not game.world_map.opened,"admin map submits travel through the same authority")
	var deadline:=Time.get_ticks_msec()+17000
	while activity._trips.has(1) and Time.get_ticks_msec()<deadline:await physics_frame
	var arrival:Vector3=game.player.global_position
	check(Vector2(arrival.x-point.x,arrival.z-point.z).length()<=4.6 and not game.player.has_meta("_tf_return_spawn") and not game.player_life.dead,"native support check places the admin and releases the travel hold")
	session.social.admin("remove","me")

func distant_hinge(key:String)->Array:
	# Capture a final closed pose on the read-only island. The paired
	# session also drives a full swing on a separate host.
	var leaf:=Capture.distant_door(game,game.player.global_position)
	if leaf.is_empty():return []
	var entry:Dictionary=game.doors.types[leaf.model]
	var bounds:AABB=entry.collection.instance_obstacle_bounds(leaf.id)
	check(not entry.collection.collision_body_for(leaf.id).is_valid() and not game.structures.is_collision_region_ready(bounds),"distant leaf has no resident collision on the guest")
	var source:=preload("res://addons/addon_coop_gameplay/world_source.gd").new()
	var journal:RefCounted=ClassDB.instantiate("NativeSessionJournal")
	journal.configure("read-only island door".sha256_buffer(),7)
	source._key=key
	if not source.begin(game,true,journal):return []
	source._motion_published(entry,PackedInt64Array([leaf.id]))
	source.advance()
	source.end()
	return journal.decode_batch(journal.encode_after(0).bytes,0).get("commits",[])

const LocationCapture=preload("res://addons/world_runtime/location_capture.gd")
const LocationPlan=preload("res://addons/world_runtime/location_reset_plan.gd")

func capture_site(point:Vector3)->Dictionary:
	var bounds:=AABB(point.floor()-Vector3(3,4,1),Vector3(6,8,7))
	var site:=LocationCapture.capture_geometry(game,{"bounds":bounds,"layout":"replay"})
	if not site.ok:check(false,"island geometry · "+str(site.reason));return {}
	var terrain:=LocationCapture.capture_fields(LocationCapture.field_config(game),bounds)
	if not terrain.ok:check(false,"island field · "+str(terrain.reason));return {}
	site.sections.merge(terrain.sections)
	var pages:=LocationPlan.public_pages(bounds,site.sections)
	check(not pages.is_empty(),"original island region fits the journal")
	return {"bounds":bounds,"pages":pages,"field":site.sections.terrain}

func restore_site(replay:RefCounted,site:Dictionary)->void:
	var changes:Array=[]
	for i in site.pages.size():
		changes.append({"key":replay._key+"/location/"+str(i),"codec":replay.LOCATION_CODEC,"version":1,"removed":false,"payload":site.pages[i]})
	var config:=LocationCapture.field_config(game)
	var dug:=LocationCapture.capture_fields(config,site.bounds)
	check(dug.ok and dug.sections.terrain!=site.field,"island site changed before the replacement")
	var target:int=replay.cursor()+1
	replay.accept_batch({"ok":true,"after":replay.cursor(),"through":target,"commits":[{"sequence":target,"changes":changes}]})
	var start:=Time.get_ticks_msec()
	while not replay._failed and replay.cursor()<target and Time.get_ticks_msec()-start<20000:
		replay.advance()
		await process_frame
	var restored:=LocationCapture.capture_fields(config,site.bounds)
	if replay.cursor()!=target:print("LOCATION_REPLAY ",[replay.status(),game.terrain.latest_error])
	check(restored.ok and restored.sections.terrain==site.field,"live replay restores the original terrain bytes")
	check(replay.cursor()==target and replay.quiesce() and game.terrain.is_collision_region_ready(site.bounds),"guest confirms the restored site with live collision")

func guest_replay()->void:
	# Apply real paired terrain/water products to the mounted read-only scene.
	# Only the disposable in-memory projection changes.
	var backend:RefCounted=game.terrain.backend
	var replay:=preload("res://addons/addon_coop_gameplay/world_source.gd").new()
	replay._key="fixture.world"
	var prefix:=distant_hinge(replay._key)
	check(prefix.size()==1,"distant hinge precedes the first dig in a shared batch")
	check(replay.begin(game,false),"guest replay joins the loaded island")
	if replay._native==null:return
	replay.failed.connect(func(reason:String):check(false,reason))
	var authority:RefCounted=ClassDB.instantiate("TerrainCore")
	var codec=preload("res://addons/volumetric_terrain/mesh_codec.gd")
	var path:String=ProjectSettings.globalize_path(backend.save_path)
	var archive:RefCounted=ClassDB.instantiate("NativeWorldArchive")
	var saved:Dictionary=archive.decode(backend.snapshot_codec.read(path))
	check(saved.ok and authority.mount_storage_checkpoint(path+".terrain",saved.sections.terrain),"authority mounts the same island checkpoint")
	var point:Vector3=game.player.global_position+Vector3.RIGHT*2
	var site:Dictionary={}
	var wet:PackedByteArray=game.lakes.water.capture_replay_delta(PackedInt32Array())
	var receipts:Array=[]
	replay.batch_applied.connect(func(through:int):receipts.append(through))
	for index in 4:
		if index==2:point.x+=384
		if index==3:point.x-=384
		point.z+=1
		var before:int=authority.field_patch_state().revision
		if before!=backend.native.field_patch_state().revision:check(false,"matching fixture revisions");break
		point.y=authority.execute(codec.point_command(point)).decode_float(12)-.4
		if index==0 and "--site-replay" in OS.get_cmdline_user_args():site=capture_site(point)
		check(codec.reply_ok(authority.execute(codec.brush(point,point,.8,0,false,1))),"authority digs on the shared island")
		var state:Dictionary=authority.field_patch_state()
		var delta:PackedByteArray=authority.capture_replay_delta(Vector3i(point.floor())-Vector3i(4,4,4),Vector3i(10,10,10),before,state.revision,state.epoch)
		var product:PackedByteArray=replay._native.pack(delta,wet)
		check(not product.is_empty(),"terrain dig has a canonical replay product")
		if product.is_empty():break
		var change:={"key":replay._key,"codec":replay._codec,"version":replay._version,"removed":false,"payload":product}
		var target:=index+1+prefix.size()
		var commits:Array=prefix.duplicate() if index==0 else []
		commits.append({"sequence":target,"changes":[change]})
		replay.accept_batch({"ok":true,"after":replay.cursor(),"through":target,"commits":commits})
		var started:=Time.get_ticks_msec()
		while not replay._failed and replay.cursor()<target and Time.get_ticks_msec()-started<8000:
			replay.advance()
			await process_frame
		print("REPLAY_SCENE ",[index,Time.get_ticks_msec()-started,replay.status(),game.terrain.latest_error])
		check(receipts.size()==index+1 and receipts[-1]==target and backend.native.field_patch_state().revision==state.revision,"one confirmation for exactly the installed revision")
		if index!=2:
			check(replay.cursor()==target and replay.quiesce() and game.terrain.is_collision_region_ready(AABB(point-Vector3.ONE,Vector3.ONE*2)),"guest confirms nearby dig with published collision")
		else:
			check(not game.terrain.is_collision_region_ready(AABB(point-Vector3.ONE,Vector3.ONE*2)) and replay.cursor()==target and replay.quiesce() and game.terrain.is_collision_region_ready(AABB(game.player.global_position-Vector3.ONE,Vector3.ONE*2)),"remote dig leaves guest movement available")
		if replay.cursor()<target:break
	if not site.is_empty() and not replay._failed:await restore_site(replay,site)
	replay.end()

func ram_sample(stage:String)->void:
	if not "--ram-stages" in OS.get_cmdline_user_args():return
	var usage:RefCounted=ClassDB.instantiate("NativeResourceUsage")
	var status:Dictionary=usage.sample(ProjectSettings.globalize_path("user://"))
	var row:Array=[stage]
	for bytes in [status.private_bytes,status.private_peak_bytes,Performance.get_monitor(Performance.MEMORY_STATIC),Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED),Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED),game.terrain.cache_bytes]:
		row.append(roundi(float(bytes)/1048576.0))
	print("RAM_STAGE_MIB ",row)

func run()->void:
	ProjectSettings.set_setting("terraforest/impact_effects_settings_path","")
	var options=preload("res://addons/world_runtime/session_options.gd")
	options.set_arguments(options.arguments()+PackedStringArray(["--ground-cover"]))
	game=load("res://demo/world.tscn").instantiate();game.temporary_world=true;root.add_child(game)
	current_scene=game
	ram_sample("start")
	root.get_node("WorldSession")._attach_optional_audio()
	var deadline:=Time.get_ticks_msec()+60000
	while game.loading_active and Time.get_ticks_msec()<deadline:await process_frame
	check(not game.loading_active,"normal saved island reaches play before session UI binding")
	ram_sample("loaded")
	if not game.loading_active and "--island-ride" in OS.get_cmdline_user_args():
		await preload("res://tests/trader_ride_world.gd").island_trip(self,game)
	elif not game.loading_active and "--blackridge-preview" in OS.get_cmdline_user_args():
		await preload("res://tests/coal_mine.gd").preview_island(self,game)
	elif not game.loading_active and "--guest-replay" in OS.get_cmdline_user_args():
		await guest_replay()
	elif not game.loading_active:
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
			var solo_tick:bool=game.combat.is_physics_processing()
			panel.port.value=port;await panel._host()
			ram_sample("host")
			check(session.listing_status().is_empty(),"private host opens no public listing or gateway mapping")
			check(session.mode=="hosting" and session.entity==1 and game.motion_driver!=null,"normal Host action binds the existing local player through the shared native motor")
			if session.mode=="hosting":
				check(not game.combat.is_physics_processing() and game.combat.holes.can_process(),"session replaces only the solo combat tick and keeps presentation running")
				check(game.movement.has_meta("_tf_player_motor_owner") and not game.player_hud.enabled and game.session_menu.mode_button.disabled,"joined movement profile leases the original motor and disables unsupported gameplay controls centrally")
				game.player_view.entry.finish()
				game.session_menu.set_open(false)
				await process_frame
				game.app_focused=true;Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
				await chat_controls(session)
				ram_sample("chat_controls")
				await party_controls(session)
				ram_sample("party_controls")
				await host_merchant(session)
				ram_sample("host_merchant")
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
				await preview_frames()
				ram_sample("preview_frames")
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
				# The authority smoke run exercises the real host, grants, revocation
				# and travel. The normal integration run also requires peer avatars,
				# vehicle handoffs and the full item/loot sequences.
				var authority_only:bool="--experience-authority" in OS.get_cmdline_user_args()
				if not authority_only:
					await client_frames(session)
					ram_sample("client_frames")
				spawner.clear_shared()
				session.social.admin("remove","me")
				check(not hud.developer_allowed(),"removing self closes developer access")
				before_rev=hud.inventory.snapshot().revision
				check(hud.developer_request.call(101,1,before_rev).reason=="Server admin required" and hud.spawn_request.call("zombie").reason=="Server admin required" and before_rev==hud.inventory.snapshot().revision,"authority refuses direct grants and spawns after revocation")
				hud.set_open(false)
				if not authority_only:
					await shared_driving(session)
					ram_sample("shared_driving")
					await shared_items()
					ram_sample("shared_items")
					await shared_loot(session)
					ram_sample("shared_loot")
				key(KEY_M,true);key(KEY_M,false)
				check(game.world_map.opened and not game.world_map.teleport_to(Vector2.ZERO),"M opens the shared world map without allowing local teleport")
				key(KEY_M,true);key(KEY_M,false)
				check(not game.world_map.opened,"M returns to the shared controls")
				var before:Vector3=game.player.global_position
				await hold_motion(session,KEY_D,Vector3.RIGHT,45)
				check(game.player.global_position.distance_to(before)>.1,"on-foot movement reaches the native authority through the single existing world clock")
				var flight:bool=game.fly;key(KEY_G,true);key(KEY_G,false);key(KEY_F9,true);key(KEY_F9,false)
				check(game.fly==flight and not game.terrain.pending_edit,"G and F9 cannot enable flight or start a local edit")
				await admin_travel(session)
				ram_sample("admin_travel")
				game.session_menu.set_open(true)
				for i in 10:await physics_frame
				check(session.stats().steps>45 and not game.player_hud.enabled,"opening menus neutralizes local input while authority cadence continues")
				panel._grant();check(panel.token.text.length()==64,"normal invitation action creates a one-use host-owned player token")
				check(session.stop() and game.motion_driver==null and not game.movement.has_meta("_tf_player_motor_owner"),"normal Leave releases native movement ownership and restores offline control")
				check(game.combat.is_physics_processing()==solo_tick,"Leave restores the original solo combat tick")
	game.shutdown_requested=true;await game.terrain.shutdown_after_edits();game.free();await process_frame
	quit(1 if failures else 0)
