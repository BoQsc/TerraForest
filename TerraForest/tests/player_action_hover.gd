extends SceneTree

var game:Node
var checks:=0
var failures:=0
var samples:Array=[]
var folder:="res://reports/player_action_hover"
var log_only:="--no-captures" in OS.get_cmdline_user_args()

func _initialize()->void:run.call_deferred()
func check(condition:bool,label:String)->bool:
	checks+=1;print("PASS " if condition else "FAIL ",label)
	if not condition:failures+=1
	return condition
func key(code:int,pressed:bool)->void:
	if code==KEY_QUOTELEFT and not pressed:sample("before-release")
	var event:=InputEventKey.new();event.physical_keycode=code;event.pressed=pressed
	if pressed and code==KEY_3:event.keycode=code;event.unicode=51
	Input.parse_input_event(event);Input.flush_buffered_events()
	if code==KEY_QUOTELEFT and not pressed:sample("after-release")
func sample(label:String)->void:
	var actions:CanvasLayer=game.session_menu.player_actions
	var row:={"phase":label,"cursor":str(root.get_mouse_position()),"center":str(root.get_visible_rect().size*.5),"choice":actions.choice,"opened":actions.opened,"focused":game.app_focused,"held_since":game.session_menu.tilde_down,"mouse_mode":Input.mouse_mode,"available":actions.available(),"fly":game.fly}
	samples.append(row);print("PLAYER_ACTION_STATE ",JSON.stringify(row))
func pointer(point:Vector2)->void:
	Input.warp_mouse(point)
	check(await wait_for(func():return root.get_mouse_position().distance_to(point)<8),"actual cursor reaches the requested wheel region")
	await process_frame
func click(button:int)->void:
	for pressed in [true,false]:
		var event:=InputEventMouseButton.new();event.button_index=button;event.pressed=pressed;event.position=root.get_mouse_position();event.global_position=event.position;Input.parse_input_event(event);Input.flush_buffered_events()
func wait_for(predicate:Callable,seconds:float=3)->bool:
	var deadline:=Time.get_ticks_msec()+int(seconds*1000)
	while not predicate.call() and Time.get_ticks_msec()<deadline:await process_frame
	return predicate.call()
func hold()->bool:
	key(KEY_QUOTELEFT,true)
	return check(await wait_for(func():return game.session_menu.player_actions.opened),"holding backtick opens the actual player action wheel")
func capture(label:String)->void:
	await RenderingServer.frame_post_draw
	sample(label)
	check(root.get_texture().get_image().save_png(folder.path_join(label+".png"))==OK,"capture saved: "+label)
func finish()->void:
	if game!=null:
		game.session_menu.player_actions.cancel();await game.terrain.shutdown_after_edits();game.queue_free();await process_frame;await process_frame
	if not log_only:FileAccess.open(folder.path_join("result.json"),FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failures":failures,"samples":samples},"  "))
	print("PLAYER_ACTION_HOVER checks=",checks," failures=",failures);quit(1 if failures else 0)
func run()->void:
	if "--wheel-preview" in OS.get_cmdline_user_args():log_only=true
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--hover-evidence="):folder=argument.trim_prefix("--hover-evidence=")
	if not log_only:
		folder=ProjectSettings.globalize_path(folder);DirAccess.make_dir_recursive_absolute(folder)
	if DisplayServer.get_name()=="headless":check(false,"hover regression requires a graphical viewport");await finish();return
	game=load("res://demo/world.tscn").instantiate();game.temporary_world=true;game.background_fps=60
	game.terrain.backend.disk_cache.enabled=false;root.add_child(game)
	if not check(await wait_for(func():return not game.loading_active and not game.needs_floor_spawn,60),"temporary world is playable"):await finish();return
	game.player_view.entry.finish()
	game.set_physics_process(false);game._clear_motion();game.app_focused=true;game.zombies.population_enabled=false;game.zombies.clear();game.session_menu.set_open(false)
	if game.session_menu.developer:game.session_menu.toggle_developer()
	game.fly=false;Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	var actions:CanvasLayer=game.session_menu.player_actions
	var inventory:PackedByteArray=game.player_hud.inventory.capture_storage_snapshot()
	if log_only:
		if "--wheel-cost" in OS.get_cmdline_user_args():await measure_wheel()
		await development_controls()
		await console_controls()
		await flight_controls()
		await finish()
		return
	if not await hold():await finish();return
	await capture("stationary-center")
	check(root.get_mouse_position().distance_to(root.get_visible_rect().size*.5)<48 and actions.choice==0,"opening selects the Fly action inside the former centre dead zone")
	key(KEY_QUOTELEFT,false)
	if not check(game.fly and not actions.opened and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED,"stationary release enables flight and restores camera control"):await finish();return
	if not await hold():await finish();return
	key(KEY_QUOTELEFT,false)
	check(not game.fly,"stationary release also returns to walking")
	if not await hold():await finish();return
	await pointer(root.get_visible_rect().size*.5+Vector2(300,0));actions.choice=0;key(KEY_QUOTELEFT,false)
	check(not game.fly and not actions.opened,"release outside the wheel cancels without waiting for another process frame")
	if not await hold():await finish();return
	await pointer(root.get_visible_rect().size*.5+Vector2(300,0));actions._process(0)
	check(actions.choice==-1,"moving outside clears selection")
	await pointer(root.get_visible_rect().size*.5);actions.choice=-1;key(KEY_QUOTELEFT,false)
	check(game.fly,"moving back to the centre and releasing in the same frame selects Fly")
	if not await hold():await finish();return
	click(MOUSE_BUTTON_LEFT);key(KEY_QUOTELEFT,false)
	check(not game.fly and not actions.opened,"clicking the centred Fly action toggles only once")
	if not await hold():await finish();return
	key(KEY_ESCAPE,true);key(KEY_ESCAPE,false);key(KEY_QUOTELEFT,false)
	check(not game.fly and not game.session_menu.opened and not actions.opened,"Escape cancels the wheel without activating flight or opening pause")
	if not await hold():await finish();return
	click(MOUSE_BUTTON_RIGHT);key(KEY_QUOTELEFT,false)
	check(not game.fly and not actions.opened,"right click cancels the selected action")
	if not await hold():await finish();return
	await pointer(root.get_visible_rect().size*.5+Vector2(300,0));actions._process(0)
	key(KEY_F,true);key(KEY_F,false);key(KEY_QUOTELEFT,false)
	check(game.fly and not actions.opened,"keyboard selection still works when the cursor is outside")
	check(not game.session_menu.developer and inventory==game.player_hud.inventory.capture_storage_snapshot(),"Fly actions preserve gameplay mode and inventory")
	game.session_menu.toggle_flight();key(KEY_QUOTELEFT,true);key(KEY_QUOTELEFT,false)
	check(game.session_menu.developer,"a short backtick tap still toggles developer mode")
	await finish()

func tap(code:int)->void:
	key(code,true);key(code,false)

func development_controls()->void:
	var menu:CanvasLayer=game.session_menu
	var actions:CanvasLayer=menu.player_actions
	var hud:CanvasLayer=game.player_hud
	var slot:int=hud.active_slot
	var item:int=hud.active_item
	var inventory:PackedByteArray=hud.inventory.capture_storage_snapshot()
	if not await hold():return
	var pointer_view:=SubViewport.new()
	pointer_view.size=Vector2i(root.get_visible_rect().size)
	pointer_view.render_target_update_mode=SubViewport.UPDATE_DISABLED
	root.add_child(pointer_view)
	actions.view.reparent(pointer_view,false)
	var motion:=InputEventMouseMotion.new()
	motion.position=Vector2(pointer_view.size)*.5+Vector2(0,395)
	pointer_view.push_input(motion,true)
	key(KEY_QUOTELEFT,false)
	actions.view.reparent(actions,false)
	pointer_view.free()
	if not check(menu.developer and hud.developer_belt and not menu.typing() and not actions.opened,"release on Development mode switches to the development belt"):return
	if not await hold():return
	tap(KEY_4);key(KEY_QUOTELEFT,false)
	check(not menu.developer and not hud.developer_belt and hud.active_slot==slot and hud.active_item==item and menu.tilde_down<0,"wheel 4 restores the gameplay belt and item once")
	if not await hold():return
	var busy:bool=game.construction_inventory.busy
	game.construction_inventory.busy=true
	tap(KEY_4);key(KEY_QUOTELEFT,false)
	game.construction_inventory.busy=busy
	check(not menu.developer and not actions.opened and not game.fly and inventory==hud.inventory.capture_storage_snapshot(),"a pending world edit blocks Development mode on the wheel")

func console_controls()->void:
	var menu:CanvasLayer=game.session_menu
	var actions:CanvasLayer=menu.player_actions
	var hud:Control=menu.server_hud
	var inventory:PackedByteArray=game.player_hud.inventory.capture_storage_snapshot()
	var slot:int=game.player_hud.active_slot
	tap(KEY_F1)
	check(hud.mode=="console" and hud.entry.has_focus(),"F1 still opens the console directly")
	tap(KEY_ESCAPE)
	if not await hold():return
	# Drive the actual hit test without moving the desktop pointer.
	var pointer_view:=SubViewport.new()
	pointer_view.size=Vector2i(root.get_visible_rect().size)
	pointer_view.render_target_update_mode=SubViewport.UPDATE_DISABLED
	root.add_child(pointer_view)
	actions.view.reparent(pointer_view,false)
	var motion:=InputEventMouseMotion.new()
	var center:=Vector2(pointer_view.size)*.5
	for region in [[Vector2(0,-290),1],[Vector2(300,0),-1],[Vector2(0,290),2]]:
		motion.position=center+region[0]
		pointer_view.push_input(motion,true)
		actions._update_choice()
		check(actions.choice==region[1],"wheel hit test at "+str(region[0]))
	click(MOUSE_BUTTON_LEFT);key(KEY_QUOTELEFT,false)
	check(hud.mode=="console" and not actions.opened and menu.tilde_down<0,"click opens the console without a second action on release")
	if hud.mode=="console":tap(KEY_ESCAPE)
	if not await hold():
		actions.view.reparent(actions,false)
		pointer_view.free()
		return
	pointer_view.push_input(motion,true)
	actions.choice=0 # Release must sample the current pointer again.
	key(KEY_QUOTELEFT,false)
	actions.view.reparent(actions,false)
	pointer_view.free()
	if not check(hud.mode=="console" and hud.entry.has_focus() and not actions.opened and menu.tilde_down<0,"release on Console focuses the F1 command field"):
		if game.fly:menu.toggle_flight()
		return
	var letter:=InputEventKey.new()
	letter.physical_keycode=KEY_G;letter.keycode=KEY_G;letter.unicode=103;letter.pressed=true
	root.push_input(letter,true);key(KEY_G,false)
	check(hud.entry.text=="g" and not game._movement_input_available() and inventory==game.player_hud.inventory.capture_storage_snapshot(),"G types in the wheel console without dropping an item")
	hud.entry.text="help";tap(KEY_ENTER)
	check("admin add" in hud._drawer.output.get_parsed_text() and hud.entry.has_focus(),"wheel console runs commands through the existing HUD")
	tap(KEY_ESCAPE)
	check(hud.mode=="" and not menu.opened and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED,"Escape returns from the wheel console to gameplay")
	if not await hold():return
	tap(KEY_3);key(KEY_QUOTELEFT,false)
	check(hud.mode=="console" and hud.entry.has_focus() and hud.entry.text.is_empty() and not actions.opened and menu.tilde_down<0,"wheel 3 opens once without typing the shortcut")
	check(not menu.developer and not game.fly and game.player_hud.active_slot==slot,"console selection preserves mode, flight and belt slot")
	tap(KEY_F1)

func flight_controls()->void:
	var menu:CanvasLayer=game.session_menu
	var actions:CanvasLayer=menu.player_actions
	var avatar:Node3D=game.character_driver
	if not check(avatar!=null and avatar.body.human,"default Survivor is mounted"):return
	var inventory:PackedByteArray=game.player_hud.inventory.capture_storage_snapshot()
	if not await hold():return
	# The private desktop blocks cursor warps. Supply only the pointer
	# through an in-engine viewport. The root still handles the keys.
	var pointer_view:=SubViewport.new()
	pointer_view.size=Vector2i(root.get_visible_rect().size)
	pointer_view.render_target_update_mode=SubViewport.UPDATE_DISABLED
	root.add_child(pointer_view)
	actions.view.reparent(pointer_view,false)
	var motion:=InputEventMouseMotion.new()
	motion.position=Vector2(pointer_view.size)*.5
	pointer_view.push_input(motion,true)
	actions._update_choice()
	check(actions.choice==0,"centre selects Fly")
	avatar.player.last_motion=Vector3.FORWARD*5
	avatar.player.supported=true
	key(KEY_QUOTELEFT,false)
	actions.view.reparent(actions,false)
	pointer_view.free()
	check(game.fly and not actions.opened and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED,"release enables flight and restores mouse look")
	check(not avatar.player.supported and avatar.player.last_motion.is_zero_approx(),"takeoff clears stale floor and gait state")
	print("FLIGHT_RELEASE fly=",game.fly," notice=",game._lake_notice)
	check(not menu.developer and inventory==game.player_hud.inventory.capture_storage_snapshot(),"wheel preserves gameplay belt and inventory")
	var before:Vector3=game.player.position
	key(KEY_SPACE,true)
	for i in 6:
		await physics_frame
		game._physics_process(1.0/60)
	key(KEY_SPACE,false)
	check(game.fly and game.player.position.y>before.y+.5 and not avatar.jump_requested and not game.terrain.require_collision,"Space climbs without jumping")
	check(avatar.view.current and game.character_driver==avatar,"flight keeps the Survivor camera")
	if not await hold():return
	tap(KEY_1);key(KEY_QUOTELEFT,false)
	check(not game.fly and not actions.opened,"wheel 1 returns to walking once")
	await physics_frame
	game._physics_process(1.0/60)
	check(game.terrain.require_collision and game.player.velocity.y<0,"Survivor resumes gravity above ground")
	tap(KEY_QUOTELEFT)
	check(menu.developer and not game.fly,"short tap changes only the belt")
	var lamp:bool=game.headlamp.visible
	key(KEY_W,true);key(KEY_QUOTELEFT,true);tap(KEY_F);key(KEY_QUOTELEFT,false)
	check(game.fly and game.controls.direction()!=Vector3.ZERO and game.headlamp.visible==lamp,"tilde F toggles once without losing W or changing the lamp")
	key(KEY_W,false)
	tap(KEY_QUOTELEFT)
	check(not game.fly and not menu.developer,"leaving development ends flight")
	if not await hold():return
	tap(KEY_ESCAPE);key(KEY_QUOTELEFT,false)
	check(not game.fly and not menu.opened,"Escape cancels the wheel")
	# Alternate the existing forced-flight fixture and actual takeoff in
	# one process to separate frame-to-frame load from the mode change.
	for pair in 3:
		await measure_flight(pair%2==1)
		await measure_flight(pair%2==0)
	measure_toggles("survivor")
	check(game.player_view.switch_view("original",false)==OK,"live switch to Original")
	measure_toggles("original")
	menu.toggle_flight()
	check(game.fly,"Original still flies")
	check(game.player_view.switch_view("lab",false)==OK and game.fly,"switching back to Survivor keeps flight")
	menu.toggle_flight()
	check(not game.fly and game.player_view.switch_view("original",false)==OK and not game.fly,"switching views cannot resurrect cancelled flight")
	menu.toggle_developer()
	menu.open_tool_page("World tools")
	var button:Button=menu.tool_workspace.fly_button
	button.pressed.emit()
	check(menu.workspace and game.fly and button.text=="Flight: on","World tools reflects takeoff immediately")
	button.pressed.emit()
	check(not game.fly and button.text=="Flight: off","World tools reflects landing immediately")
	menu.set_open(false)
	if not check(game.player_view.switch_view("lab",false)==OK,"Survivor remounts on the developer belt"):return
	menu.toggle_flight()
	var pose:PackedByteArray=game._capture_player_pose()
	menu.toggle_flight()
	if not check(game._restore_player_pose(pose),"restore the developer flight pose from memory"):return
	game._terrain_initialized("Restoring flight")
	check(await wait_for(func():return not game.loading_active,30) and game.fly and game.character_driver.view.current,"restored flight keeps the Survivor camera")

# Same ObjectID generation counter as stillwood_session_cost, including
# transient Godot objects. Report net heap bytes separately.
func generation()->int:
	return (RefCounted.new().get_instance_id() >> 24) & ((1 << 39)-1)

func measure_flight(via_menu:bool)->void:
	var probe=ClassDB.instantiate("NativeResourceUsage")
	game.player.position.y=160
	var start:Vector3=game.player.position
	game._clear_motion()
	if via_menu:
		game.session_menu.toggle_flight()
		if not check(game.fly,"menu takeoff starts the matched flight replay"):return
	else:
		game.fly=true
		game.player.supported=false
		game.player.last_motion=Vector3.ZERO
	var count:=0
	var physics_us:=0.0
	var cycles:=0
	var created:=0
	var net:=0
	var elapsed:=0
	for i in 4:
		for code in [KEY_SPACE,KEY_CTRL]:
			key(code,true)
			for tick in 8:
				await physics_frame
				var y:float=game.player.position.y
				var heap:=OS.get_static_memory_usage()
				var objects:=generation()
				var cpu:PackedInt64Array=probe.thread_work()
				var begin:=Time.get_ticks_usec()
				game._physics_process(1.0/60)
				elapsed+=Time.get_ticks_usec()-begin
				cycles+=probe.thread_work()[0]-cpu[0]
				created+=generation()-objects-1
				net+=OS.get_static_memory_usage()-heap
				physics_us+=game.physics_cpu_ms*1000
				if absf(game.player.position.y-y-(14.0 if code==KEY_SPACE else -14.0)/60)<.0001:count+=1
			key(code,false)
	print("FLIGHT_MOTION menu=",via_menu," ticks=64 moved=",count," physics_us=",physics_us," cycles=",cycles," us=",elapsed," objects=",created," net=",net," peak=",OS.get_static_memory_peak_usage())
	check(count==64 and game.player.position.is_equal_approx(start),"Space and Ctrl apply a single native flight step each tick")
	if via_menu:game.session_menu.toggle_flight()
	else:game.fly=false

# Isolated wheel redraws. Keep pointer input inside the viewport and
# charge the CPU for both hover processing and the resulting paint calls.
class TimedWheel extends Control:
	var radial:CanvasLayer
	var probe=ClassDB.instantiate("NativeResourceUsage")
	var draws:=0
	var cycles:=0
	var elapsed:=0
	var objects:=0
	var net:=0
	func _draw()->void:
		var heap:=OS.get_static_memory_usage()
		var before:int=get_tree().generation()
		var work:PackedInt64Array=probe.thread_work()
		var start:=Time.get_ticks_usec()
		radial.paint(self)
		elapsed+=Time.get_ticks_usec()-start
		cycles+=probe.thread_work()[0]-work[0]
		objects+=get_tree().generation()-before-1
		net+=OS.get_static_memory_usage()-heap
		draws+=1

func measure_wheel()->void:
	if not await hold():return
	var actions:CanvasLayer=game.session_menu.player_actions
	var original:Control=actions.view
	original.hide()
	actions.set_process(false)
	var viewport:=SubViewport.new()
	viewport.size=Vector2i(root.get_visible_rect().size)
	viewport.disable_3d=true
	viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var rid:=viewport.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid,true)
	var meter:=TimedWheel.new()
	meter.radial=actions
	meter.mouse_filter=Control.MOUSE_FILTER_IGNORE
	viewport.add_child(meter)
	actions.captions.reparent(meter,false)
	actions.view=meter
	var motion:=InputEventMouseMotion.new()
	var center:=Vector2(viewport.size)*.5
	var gpu:=0.0
	var render_cpu:=0.0
	var hits:=0
	for i in range(-24,120):
		var region:=floori(((i+24)%24)/8.0)
		motion.position=center+[Vector2.ZERO,Vector2(0,-290),Vector2(300,0)][region]
		viewport.push_input(motion,true)
		if i==0:
			meter.elapsed=0;meter.cycles=0;meter.draws=0;meter.objects=0;meter.net=0
		var heap:=OS.get_static_memory_usage()
		var before:=generation()
		var work:PackedInt64Array=meter.probe.thread_work()
		var start:=Time.get_ticks_usec()
		actions._process(0)
		meter.elapsed+=Time.get_ticks_usec()-start
		meter.cycles+=meter.probe.thread_work()[0]-work[0]
		meter.objects+=generation()-before-1
		meter.net+=OS.get_static_memory_usage()-heap
		if i>=0 and actions.choice==[0,1,-1][region]:hits+=1
		await RenderingServer.frame_post_draw
		if i>=0:
			render_cpu+=RenderingServer.viewport_get_measured_render_time_cpu(rid)
			gpu+=RenderingServer.viewport_get_measured_render_time_gpu(rid)
	print("WHEEL_COST frames=120 hits=",hits," paints=",meter.draws," us=",meter.elapsed," cycles=",meter.cycles," objects=",meter.objects," net=",meter.net," peak=",OS.get_static_memory_peak_usage()," render_cpu_ms=",render_cpu," gpu_ms=",gpu)
	check(hits==120,"stationary and moving wheel choices match")
	if "--wheel-preview" in OS.get_cmdline_user_args():
		motion.position=center+Vector2(0,395)
		viewport.push_input(motion,true)
		actions._process(0)
		await RenderingServer.frame_post_draw
		for arg in OS.get_cmdline_user_args():
			if arg.begins_with("--check-evidence-dir="):
				var image:=viewport.get_texture().get_image().get_region(Rect2i(Vector2i(center)-Vector2i(250,360),Vector2i(500,820)))
				check(image.save_png(arg.trim_prefix("--check-evidence-dir=").path_join("wheel.png"))==OK,"wheel preview saved")
	actions.view=original
	actions.captions.reparent(original,false)
	viewport.free()
	actions.set_process(true)
	tap(KEY_ESCAPE);key(KEY_QUOTELEFT,false)

func measure_toggles(label:String)->void:
	var probe=ClassDB.instantiate("NativeResourceUsage")
	var menu:CanvasLayer=game.session_menu
	for i in 8:menu.toggle_flight()
	for batch in 5:
		var count:=0
		var heap:=OS.get_static_memory_usage()
		var objects:=generation()
		var cpu:PackedInt64Array=probe.thread_work()
		var start:=Time.get_ticks_usec()
		for i in 64:
			menu.toggle_flight()
			if game.fly:count+=1
		var elapsed:=Time.get_ticks_usec()-start
		var work:PackedInt64Array=probe.thread_work()
		print("FLIGHT_COST ",label," requests=64 on=",count," cycles=",work[0]-cpu[0]," cpu_us=",work[1]-cpu[1]," us=",elapsed," objects=",generation()-objects-1," net=",OS.get_static_memory_usage()-heap," peak=",OS.get_static_memory_peak_usage())
