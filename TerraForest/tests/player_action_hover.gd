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
	var event:=InputEventKey.new();event.physical_keycode=code;event.pressed=pressed;Input.parse_input_event(event);Input.flush_buffered_events()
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
