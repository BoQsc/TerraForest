# SPDX-License-Identifier: 0BSD
extends SceneTree
## Real solo gameplay scene on a read-only world. Only the in-memory simulation
## moves. Use the avatar's own body, weapon projectiles and terrain worker.
const Barrel=preload("res://addons/player_runtime/combat_barrel.gd")
var slot:="Blue_Grove"
var game:Node
var checks:=0
var failures:=0
var digest:String
var output:=""
func _initialize()->void:run.call_deferred()
func check(ok:bool,label:String)->bool:
	checks+=1
	if not ok:failures+=1
	print("PASS " if ok else "FAIL ",label)
	return ok

func run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--check-evidence-dir="):output=arg.trim_prefix("--check-evidence-dir=")
		if arg.begins_with("--layout-source-slot="):slot=arg.trim_prefix("--layout-source-slot=")
	if not check(slot.is_valid_filename(),"valid fixture slot"):quit(1);return
	var save:="user://worlds/"+slot+".trw"
	digest=FileAccess.get_sha256(save)
	if not check(not digest.is_empty(),"read-only world fixture available"):quit(1);return
	ProjectSettings.set_setting("terraforest/offscreen_session",true)
	var options:=PackedStringArray(["--temporary","--snapshot-readonly","--world-slot="+slot,"--gameplay-construction","--no-zombies","--no-derived-cache"])
	preload("res://addons/world_runtime/session_options.gd").set_arguments(options,true)
	game=load("res://demo/world.tscn").instantiate()
	game.temporary_world=true;game._recorded_world_visit=true
	game.terrain.backend.disk_cache.enabled=false
	game.player_view.settings_path="";game.first_person_view.settings_path=""
	game.background_fps=60
	root.add_child(game)
	var deadline:=Time.get_ticks_msec()+130000
	while (game.loading_active or game.needs_floor_spawn) and game.terrain.latest_error.is_empty() and Time.get_ticks_msec()<deadline:
		game.app_focused=true
		await process_frame
	if check(not game.loading_active and not game.needs_floor_spawn and game.terrain.backend.readonly_snapshot,"world ready and read-only"):
		game.set_physics_process(false);game.player.set_physics_process(false)
		game.combat.set_physics_process(false)
		game.player_view.entry.finish()
		game._clear_motion()
		await exercise()
	else:print("STAGE ",game.loading_stage_text," ",game.terrain.latest_error)
	game.shutdown_requested=true
	await game.terrain.shutdown_after_edits()
	game.free();await process_frame;await process_frame
	check(FileAccess.get_sha256(save)==digest,"original world unchanged")
	print("WORLD_LAYOUT checks=",checks," failures=",failures)
	quit(int(failures>0))

func capture(label:String,at:Vector3=Vector3.ZERO,look:Vector3=Vector3.ZERO)->void:
	if DisplayServer.get_name()=="headless" or output.is_empty():return
	var surface:Viewport=root
	if at!=look:
		var survey:=SubViewport.new()
		survey.size=Vector2i(1440,810)
		survey.render_target_update_mode=SubViewport.UPDATE_ALWAYS
		survey.world_3d=game.get_world_3d()
		root.add_child(survey)
		var observer:=Camera3D.new()
		survey.add_child(observer)
		observer.global_position=at
		observer.look_at(look)
		observer.make_current()
		surface=survey
	var camera:Camera3D=surface.get_camera_3d()
	var viewport:=surface.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport,true)
	var gpu:Array[float]=[]
	for tick in 9:
		await RenderingServer.frame_post_draw
		if tick>=3:gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(viewport))
	RenderingServer.viewport_set_measure_render_time(viewport,false)
	gpu.sort()
	print("LAYOUT gpu ",label," view=",camera.name," median_ms=",(gpu[2]+gpu[3])*.5," peak_ms=",gpu.back())
	var view:=surface.get_texture().get_image()
	if surface!=root:surface.free()
	view.resize(1440,810,Image.INTERPOLATE_LANCZOS)
	var jpg:=view.save_jpg_to_buffer(.91)
	if jpg.size()>1048576:check(false,"capture budget");return
	var file:=FileAccess.open(output.path_join(label+".jpg"),FileAccess.WRITE)
	check(file!=null and file.store_buffer(jpg),"bounded capture "+label)
	if file!=null:file.close()

func exercise()->void:
	var packages:RefCounted=game.package_context.packages
	var tool:="example.scene_workshop"
	if not packages.is_active(tool):
		var active:Dictionary=packages.activate(tool)
		if not check(active.ok,"activate installed workshop "+str(active.get("reason",""))):return
	var session:RefCounted
	for entry:Dictionary in packages.entries("editor.tool"):
		if entry.id==tool:session=entry.value
	if not check(session!=null,"workshop discovered through gameplay host"):return
	game.session_menu.set_open(false)
	if not game.session_menu.developer:game.session_menu.toggle_developer()
	if not check(game.session_menu.developer,"solo developer tools available"):return
	game.fly=true
	var p:Vector3=game.player.global_position.round()
	p.y=210
	game.player.global_position=p
	var forward:Vector3=Vector3.BACK if p.z<1800 else Vector3.FORWARD
	game.camera.look_at(game.camera.global_position+forward)
	game.session_menu.set_open(true)
	game.session_menu.show_page("Authoring")
	await process_frame
	game.authoring_panel._ensure(tool)
	var panel:Control=game.authoring_panel.tools[tool].control
	if not panel.is_visible_in_tree() and game.authoring_panel._tabs!=null:
		game.authoring_panel._tabs.current_tab=game.authoring_panel.tools[tool].slot.get_index()
	await process_frame
	if not check(panel.is_visible_in_tree() and panel._build_button!=null and panel._build_button.is_visible_in_tree(),"world action visible without trial flags"):return
	if not check(session.new_scene(1,true).ok,"empty local scene"):return
	var index:=-1
	for i in panel.objects.item_count:
		if panel.objects.get_item_metadata(i)==Barrel.KEY:index=i
	if not check(index>=0,"barrel from game catalog"):return
	panel.objects.select(index);panel.add_object()
	await exercise_layout(session,panel,p,forward)

func exercise_layout(session:RefCounted,panel:Control,p:Vector3,forward:Vector3)->void:
	panel.open_repeat()
	panel._repeat_size[0].value=50;panel._repeat_size[1].value=40
	panel._repeat_dialog.hide()
	panel._repeat_dialog.confirmed.emit()
	if not check(session.document_stats().models==2000,"exact 50 by 40 workshop draft"):return
	var rev:int=session.revision()
	var batch:Node3D=game.combat.barrels
	var original:PackedInt64Array=batch.get_ids(true)
	check(not session.begin_layout(2,rev).ok and not session.begin_layout(1,rev-1).ok,"deny foreign and stale requests")
	var prior:RefCounted=game.motion_driver
	game.motion_driver=RefCounted.new()
	var network:Dictionary=session.begin_layout(1,rev,"platform")
	var ground:Dictionary=session.begin_layout(1,rev,"ground")
	var level:Dictionary=session.begin_layout(1,rev,"level")
	game.motion_driver=prior
	check(not network.ok and network.reason.contains("solo Developer"),"network authority cannot use solo layout placement")
	check(not ground.ok and not level.ok and ground.reason==network.reason and level.reason==network.reason
			and batch.get_ids(true)==original and session.revision()==rev,"network sessions reject ground and floor placement without mutation")
	game.fly=false
	check(not session.begin_layout(1,rev,"platform").ok,"reject non-flight placement")
	game.fly=true
	var pending:Dictionary=session.begin_layout(1,rev,"platform")
	if not check(pending.ok,"start layout "+str(pending.get("reason",""))):return
	check(not session.begin_layout(1,rev,"platform").ok,"reject duplicate preparation")
	game.session_menu.developer=false
	check(not session.advance_layout(1).ok and batch.get_ids(true)==original,"revoked permission cancels without publication")
	game.session_menu.developer=true
	var prepared:Dictionary=session.begin_layout(1,rev,"platform")
	game.motion_driver=RefCounted.new()
	var interrupted:Dictionary=session.advance_layout(1)
	game.motion_driver=prior
	check(prepared.ok and not interrupted.ok and interrupted.reason==network.reason
			and not session.advance_layout(1).ok and batch.get_ids(true)==original
			and session.revision()==rev,"joining a session cancels pending layout publication")
	var started:=Time.get_ticks_usec()
	var memory:=OS.get_static_memory_usage()
	panel._build_button.pressed.emit()
	panel._build_mode.select(2)
	panel._build_dialog.hide()
	panel._build_dialog.confirmed.emit()
	var frames:=0
	while panel._building and frames<180:
		await process_frame
		frames+=1
	print("LAYOUT publication_us=",Time.get_ticks_usec()-started," frames=",frames," live_delta=",OS.get_static_memory_usage()-memory," feedback=",panel.feedback.text)
	if not check(batch.get_ids(true).size()==original.size()+2000 and not panel._building,"all 2000 objects committed once"):return
	var count:int=batch.get_ids(true).size()
	var replay:Dictionary=session.begin_layout(1,rev,"platform")
	for step in 100:
		if not replay.ok or replay.status!="preparing":break
		replay=session.advance_layout(1)
	check(not replay.ok and batch.get_ids(true).size()==count,"occupied layout refused without a second copy")
	game.session_menu.set_open(false)
	game.session_menu.toggle_developer()
	check(not game.session_menu.developer,"return to ordinary play")
	game.app_focused=true
	var first:int=batch.get_ids()[-2000]
	var base:Vector3=game.combat.barrel_position(first)
	var inward:Vector3=Vector3.RIGHT if forward.z>0 else Vector3.LEFT
	var lane:=base+inward*49
	print("STAGE entry=",p," base=",base," lane=",lane)
	# Approach on the clear side. The player stands 1 m from either row.
	game.player.global_position=lane-forward*8+Vector3.UP*.05
	game.fly=false
	game.structures.set_model_focus(game.player.global_position)
	for tick in 360:
		await physics_frame
		if tick%10==0 and batch.collision_stats().resident_bodies>=2000:break
	var stats:Dictionary=batch.collision_stats()
	print("LAYOUT collision=",stats)
	if not check(stats.resident_bodies>=2000 and stats.budget_deferred==0,"2000 solid barrels in the live world"):return
	var start:=game.player.global_position as Vector3
	await capture("field",start-forward*33+Vector3.UP*69,lane+forward*29)
	var motion_us:=0
	var captured:=false
	# Drive the same movement, world readiness and motor code as normal play.
	# Supply a held direction to the game only, on the private desktop.
	game.session_menu.developer_hud.mouse_access=true
	face(forward)
	for tick in 2400:
		await physics_frame
		var before:=Time.get_ticks_usec()
		walk_tick()
		motion_us+=Time.get_ticks_usec()-before
		var distance:float=(game.player.global_position-start).dot(forward)
		if distance>=87.75:break
		if distance>40 and not captured and DisplayServer.get_name()!="headless":
			captured=true
			await capture("aisle")
	game.controls.clear(Time.get_ticks_usec())
	var end:=game.player.global_position as Vector3
	print("LAYOUT walk start=",start," end=",end," grounded=",game.player.is_on_floor()," movement_us=",motion_us)
	if not check((end-start).dot(forward)>86 and absf(end.y-lane.y)<.1 and game.player.is_on_floor(),"walk through the rows on a solid floor"):return
	game.player.global_position=lane+forward*78+Vector3.UP*.03
	var side_start:Vector3=game.player.global_position
	face(inward)
	for tick in 24:
		await physics_frame
		walk_tick()
	game.controls.clear(Time.get_ticks_usec())
	game.session_menu.developer_hud.mouse_access=false
	var drift:float=(game.player.global_position-side_start).dot(inward)
	if not check(drift>0 and drift<.65,"sideways movement stops against the barrel"):return
	game.player.global_position=start
	game.player.velocity=Vector3.ZERO
	game.structures.set_model_focus(start)
	face(forward)
	await shoot(lane+inward,first)

func face(direction:Vector3)->void:
	game.yaw=atan2(-direction.x,-direction.z)
	game.player.rotation.y=game.yaw
	game.player.velocity=Vector3.ZERO
	if game.character_driver!=null:
		game.character_driver.begin_flight()
		game.character_driver.look_yaw=game.yaw
		game.character_driver.look_pitch=-.12

func walk_tick()->void:
	game.app_focused=true
	game.controls.set_key(KEY_W,true,Time.get_ticks_usec())
	game._physics_process(1./60.)

func shoot(point:Vector3,first:int)->void:
	var combat:Node=game.combat
	var bag:RefCounted=game.player_hud.inventory
	bag.grant_items(PackedInt64Array([9,1,228,45]),bag.snapshot().revision)
	if not check(game.player_hud.equip_item(9),"equip handgun from ordinary inventory"):return
	combat.action_input_owned=func()->bool:return true
	combat.set_physics_process(true)
	for tick in 90:
		await physics_frame
		game.app_focused=true
	print("STAGE weapon=",game.equipped_tool," active=",combat.active()," usable=",combat.can_use()," mounted=",combat.mounted_weapon()," rounds=",combat.state.get_rounds(9)," reserve=",combat.rounds_in_bag(9)," view=",combat.weapon_view().current," action=",combat.weapon_view().action_remaining)
	if combat.state.get_rounds(9)<2:
		if not check(combat.reload_slot>=0 or combat.reload(),"start reload"):return
		for tick in 290:
			await physics_frame
			game.app_focused=true
			if combat.state.get_rounds(9)>=2:break
	combat.set_physics_process(false)
	var rounds:int=combat.state.get_rounds(9)
	if not check(rounds>=2,"handgun loaded"):return
	var eye:Vector3=game.player.global_position+Vector3.UP*1.55
	var aim:=point+Vector3.UP*.5
	var ray:=AABB(eye.min(aim)-Vector3.ONE*.2,(eye-aim).abs()+Vector3.ONE*.4)
	for tick in 300:
		if game._actor_collision_ready(ray):break
		await physics_frame
	if not check(game._actor_collision_ready(ray),"firing lane collision ready"):return
	for i in 2:
		var camera:Camera3D=game.character_driver.view if combat.mounted_weapon() else game.camera
		camera.global_position=eye
		camera.look_at(aim)
		if not check(combat.fire(),"handgun projectile launched"):return
		for tick in 36:
			await physics_frame
			game.app_focused=true
			combat.timer+=1./60.
			combat.step_projectiles(1./60.)
	check(combat.state.get_rounds(9)==rounds-2,"both shots consume ammunition")
	if not check(combat.detonations.size()==1,"two handgun hits ignite exactly one barrel"):return
	combat.fast_chains=true
	# Keep the world live. Time one whole ordinary combat update per tick.
	game.set_physics_process(true)
	var before:int=combat.explosions
	var times:Array[int]=[]
	var maximum:=0
	var start:=Time.get_ticks_usec()
	for tick in 1200:
		await physics_frame
		game.app_focused=true
		var began:=Time.get_ticks_usec()
		combat._physics_process(1./60.)
		times.append(Time.get_ticks_usec()-began)
		if tick==60:
			var front:=Vector3(0,0,signf(point.z-eye.z))
			await capture("chain",eye-front*9+Vector3.UP*14,point+front*15)
		maximum=maxi(maximum,combat.craters.pending.size())
		if combat.detonations.is_empty():break
	times.sort()
	print("LAYOUT chain=",combat.explosions-before," pending=",combat.craters.pending.size()," peak_queue=",maximum," ticks=",times.size()," elapsed_us=",Time.get_ticks_usec()-start," cpu_step_us=",times.reduce(func(a,b):return a+b,0)," p95_us=",times[floori(.95*(times.size()-1))]," max_us=",times.back()," peak=",OS.get_static_memory_peak_usage())
	check(combat.explosions-before==2000 and combat.detonations.is_empty() and combat.barrels.get_instance(first).is_empty(),"live chain consumes exactly 2000")
	var saved:PackedByteArray=combat.craters.capture_snapshot()
	var restored:=Barrel.CraterQueue.new()
	check(restored.restore_snapshot(saved) and restored.capture_snapshot()==saved,"outstanding terrain backlog round trips exactly")
	var drain:=Time.get_ticks_usec()
	var initial:int=combat.craters.pending.size()
	for tick in 5400:
		if combat.craters.pending.is_empty():break
		await physics_frame
		game.app_focused=true
		combat._physics_process(1./60.)
	game.set_physics_process(false)
	check(not game.player_life.dead and game.player.is_on_floor(),"player remains on the approach after the chain")
	print("DRAIN queued=",initial," remaining=",combat.craters.pending.size()," us=",Time.get_ticks_usec()-drain)
	check(combat.craters.pending.is_empty() and combat.craters.ticket<0 and combat.explosions-before==2000,"all queued terrain work completes without replay")
