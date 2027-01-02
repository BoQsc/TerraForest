extends "res://tests/combined_resource_route.gd"

var view:=SubViewport.new()
var samples:Array=[]
var publications:Array=[]
var impacts:Array=[]

func probe()->Dictionary:
	var origin:Vector3=game.camera.global_position
	var endpoint:Vector3=origin-game.camera.global_basis.z*game.world_attack.reach()
	var solid:Dictionary=game.structures.blocks.raycast_scene(origin,endpoint,0xFFFFFFFF,[game.player.get_rid()])
	var terrain_hit:Dictionary=game.structures.blocks.raycast_scene(origin,endpoint,1,[game.player.get_rid()])
	var selected:Dictionary=game.world_attack.target()
	return {"solid":solid,"terrain_hit":terrain_hit,"selected":selected,"available":game._model_edit_available(),"error":game.terrain.latest_error,"pending":game.terrain.pending_edit,"revision":game.terrain.native_revision,"dirty_cover":game.ground_cover._dirty.size(),"pending_cover":game.ground_cover._pending.size()}

func picture(label:String)->void:
	if DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	check(game.get_viewport().get_texture().get_image().save_png(evidence.path_join(label+".png"))==OK,"capture "+label)

func run()->void:
	var arguments:=OS.get_cmdline_user_args()
	if arguments.has("--excavation-review"):
		await excavation_review(arguments)
		return
	var slot:=""
	for argument in arguments:
		if argument.begins_with("--mining-evidence="):evidence=argument.trim_prefix("--mining-evidence=")
		if argument.begins_with("--world-slot="):slot=argument.trim_prefix("--world-slot=")
	if evidence.is_empty() or not slot.begins_with("mining_target_") or "--snapshot-readonly" not in arguments or "--temporary" not in arguments:quit(2);return
	var animated:bool="--mining-input" in arguments
	ProjectSettings.set_setting("terraforest/offscreen_session",not animated)
	if not animated:
		view.size=Vector2i(1920,1080);view.own_world_3d=true;view.render_target_update_mode=SubViewport.UPDATE_ALWAYS;root.add_child(view)
	else:view.free()
	game=load("res://demo/world.tscn").instantiate();game.temporary_world=true;game.background_fps=60;game.player_view.settings_path=""
	if animated:root.add_child(game)
	else:view.add_child(game)
	game.set_physics_process(false)
	if not check(await wait_for(func():return not game.loading_active and not game.waiting_spawn and game.terrain.snapshot_restore_ok,90),"saved mining spot loads read-only"):await finish();return
	game.set_physics_process(false);game._clear_motion();game.app_focused=true;game.session_menu.set_open(false)
	game.zombies.set_process(false);game.zombies.set_physics_process(false)
	for zombie:Node in game.zombies.residents:zombie.set_physics_process(false)
	game.player_hud.equip(0)
	game.terrain.edit_measured.connect(func(row:Dictionary):publications.append(row))
	game.world_attack.impact_resolved.connect(func(identity:int,accepted:bool):impacts.append({"identity":identity,"accepted":accepted,"clip_time":game.tool_view.human.animation_player.current_animation_position}))
	for frame in 180:
		await process_frame
		if frame%30==0:
			var sample:=probe();samples.append(sample);print("MINING_PROBE ",JSON.stringify(sample))
	await picture("before")
	if animated:
		root.grab_focus()
		check(await wait_for(func():return game.app_focused,3),"input test window has real focus")
		Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	for attempt in 3:
		var selected:Dictionary=game.world_attack.target()
		var previous_count:=publications.size()
		var accepted:=false
		if animated:
			var wear:int=game.player_hud.inventory.snapshot().slots[0].wear
			var event:=InputEventMouseButton.new();event.button_index=MOUSE_BUTTON_LEFT;event.pressed=true
			game._unhandled_input(event)
			check(not game.world_attack.pending.is_empty() and publications.size()==previous_count,"input starts windup without early mining")
			await wait_for(func():return game.world_attack.pending.is_empty(),4)
			accepted=game.world_attack.last_hit
			check(impacts.size()==attempt+1 and impacts.back().accepted and game.player_hud.inventory.snapshot().slots[0].wear==wear+1,"one contact and wear point per animated strike")
			check(not impacts.is_empty() and is_equal_approx(impacts.back().clip_time,game.tool_view.attack_profile().contact),"mining resolves at the authored animation contact time")
		else:
			accepted=not selected.is_empty() and game.world_attack.apply_target(selected)
		print("MINING_APPLY ",attempt," accepted=",accepted," target=",selected)
		check(accepted and selected.get("kind")=="terrain","saved aim accepts terrain strike %d"%attempt)
		check(await wait_for(func():return not game.terrain.pending_edit,10),"strike %d completes"%attempt)
		for frame in 30:await process_frame
		check(publications.size()==previous_count+1 and publications.back().changed,"strike %d changes terrain instead of accepting a no-op"%attempt)
		var next:Dictionary=game.world_attack.target()
		check(next.get("kind")=="terrain" and next.position.distance_to(selected.position)>0.03,"strike %d moves visible matching collision"%attempt)
		samples.append(probe())
	await picture("after")
	FileAccess.open(evidence.path_join("result.json"),FileAccess.WRITE).store_string(JSON.stringify({"player":game.player.position,"camera":game.camera.global_transform,"samples":samples,"publications":publications,"impacts":impacts,"failures":failures},"  "))
	await finish()

func excavation_review(args:PackedStringArray)->void:
	# Only use a runner-owned Places snapshot. Keep the game, field edits,
	# hand model, landscape, camera and terrain publication on their live paths.
	view.free()
	var slot:=""
	for arg in args:
		if arg.begins_with("--gameplay-source-slot="):slot=arg.get_slice("=",1)
		if arg.begins_with("--check-evidence-dir="):evidence=arg.get_slice("=",1)
	# A mounted revision runs under .build/verify_*. Its protected check
	# and the installed build share the same root for evidence and fixtures.
	var reports:=evidence.simplify_path().get_base_dir().get_base_dir()
	var profile:=OS.get_user_data_dir().get_base_dir().get_base_dir().get_base_dir()
	var stem:="Places_"+profile.get_file().left(16)
	if not args.has("--temporary") or not args.has("--isolated-render") or evidence.is_empty() \
			or reports.get_file()!="reports" or profile.get_file().length()!=32 \
			or profile.get_base_dir()!=reports.get_base_dir().path_join(".build/places_integration/profiles") \
			or FileAccess.get_file_as_string(profile.path_join("owner"))!=profile.get_file() \
			or slot not in [stem,stem+"_2"]:
		printerr("Needs an isolated Places review profile")
		quit(2)
		return
	var source:="user://worlds/"+slot+".trw"
	var saved:=FileAccess.get_sha256(source)
	if saved.is_empty():quit(2);return
	preload("res://addons/world_runtime/session_options.gd").set_arguments(PackedStringArray([
		"--world-slot="+slot,"--snapshot-readonly","--temporary","--no-derived-cache","--ground-cover",
		"--gameplay-construction","--actors","--vehicle-fleet"]),true)
	ProjectSettings.set_setting("terraforest/offscreen_session",true)
	game=load("res://demo/world.tscn").instantiate()
	game.temporary_world=true
	game.background_fps=60
	game.player_view.settings_path=""
	root.add_child(game)
	if not check(await wait_for(func():return not game.loading_active and not game.waiting_spawn and game.terrain.snapshot_restore_ok,120),"game loads read-only"):await finish();return
	var grounds:Node=game.ground_cover.get_node("BrackenHouseGrounds")
	if not check(grounds!=null and await wait_for(func():return grounds.ready_for_view,45),"Bracken woodland ready"):await finish();return
	var frame:Transform3D=grounds.frame
	print("DIG_FRAME ",frame)
	game.session_menu.set_open(false)
	game.set_physics_process(false)
	game._clear_motion()
	game.app_focused=true
	game.zombies.set_process(false)
	game.zombies.set_physics_process(false)
	var hud:Node=game.player_hud
	if slot_of(5)<0:hud.inventory.grant(5,1,hud.inventory.snapshot().revision)
	hud.refresh()
	if not check(hud.equip_item(5),"shovel equipped"):await finish();return
	game.terrain.edit_measured.connect(func(row:Dictionary):publications.append(row))
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	var contacts:={"lawn":Vector3(3,0,9),"path":Vector3(-3,0,8),"wild":Vector3(59,0,8)}
	for area:String in contacts:
		var centre:Vector3=frame*contacts[area]
		var along:=frame.basis.z*(-1. if area=="path" else 1.)
		game.player.global_position=centre+along*1.52
		for i in 45:await physics_frame
		var floor_hit:=ground_ray(centre)
		if not check(not floor_hit.is_empty(),"ground at "+area):continue
		centre.y=floor_hit.position.y
		var feet:=ground_ray(centre+along*1.52)
		if not check(not feet.is_empty(),"footing at "+area):continue
		game.player.global_position=feet.position+Vector3.UP*.04
		game.camera.position=Vector3.UP*1.62
		game.camera.look_at(centre-Vector3.UP*.38)
		var pose:Transform3D=game.camera.global_transform
		game.yaw=pose.basis.get_euler().y
		game.pitch=pose.basis.get_euler().x
		game.player.rotation.y=game.yaw
		game.camera.rotation=Vector3(game.pitch,0,0)
		for i in 40:await process_frame
		await record_ground(area+"_surface",pose)
		var changes:=publications.size()
		for offset:Vector2 in [Vector2.ZERO,Vector2(1,0),Vector2(0,-1),Vector2(1,-1),Vector2(-1,0),Vector2(-1,-1),Vector2.ZERO,Vector2(1,0)]:
			var sample:=ground_ray(centre+frame.basis*Vector3(offset.x,0,offset.y))
			if sample.is_empty():continue
			game.camera.look_at(sample.position)
			var hit:Dictionary=game.world_attack.target()
			for clear in 12:
				if hit.get("kind")!="cover" or hit.get("species",0)==0:break
				if not game.world_attack.apply_target(hit):break
				await physics_frame
				game.camera.look_at(sample.position)
				hit=game.world_attack.target()
			if hit.get("kind")!="terrain":
				print("DIG_MISS ",area," ",offset," ",hit.get("kind"))
				continue
			var prior:=publications.size()
			if not game.world_attack.apply_target(hit):continue
			await wait_for(func():return publications.size()>prior and not game.terrain.pending_edit,5)
			for i in 3:await physics_frame
			print("DIG_HIT ",area," ",hit.position," ",publications.size())
		check(publications.size()-changes>=5,"published cuts "+area)
		await wait_for(func():return grounds.ready_for_view,10)
		await record_ground(area+"_cut",pose)
	check(FileAccess.get_sha256(source)==saved,"source world unchanged")
	await finish()

func ground_ray(p:Vector3)->Dictionary:
	return game.structures.blocks.raycast_scene(p+Vector3.UP*10.,p-Vector3.UP*10.,1,[game.player.get_rid()])

func record_ground(label:String,pose:Transform3D)->void:
	game.camera.global_transform=pose
	var timings:=[]
	var cpu:=[]
	var rid:=root.get_viewport_rid()
	for i in 36:
		await RenderingServer.frame_post_draw
		if i>=12:
			timings.append(RenderingServer.viewport_get_measured_render_time_gpu(rid))
			cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(rid))
	timings.sort()
	cpu.sort()
	print("DIG_RENDER ",label," cpu_ms=",cpu[12]," draws=",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)," objects=",Performance.get_monitor(Performance.OBJECT_COUNT)," peak=",OS.get_static_memory_peak_usage())
	print("DIG_VIEW ",label," ",game.camera.global_transform," gpu_ms=",timings[12]," peak=",OS.get_static_memory_peak_usage())
	check(root.get_texture().get_image().save_jpg(evidence.path_join(label+".jpg"),.96)==OK,"capture "+label)

func finish()->void:
	if is_instance_valid(game):
		game.shutdown_requested=true;await game.terrain.shutdown_after_edits()
		game.free();await process_frame;await process_frame
	print("MINING_SAVED_TARGET failures=",failures);quit(1 if failures else 0)
