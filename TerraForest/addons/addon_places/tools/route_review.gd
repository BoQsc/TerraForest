# SPDX-License-Identifier: 0BSD
extends RefCounted
## One two-way presentation check shared by normal browser loads and
## read-only regional checkpoints. The player movement test is separate.
const Capture=preload("route_capture.gd")
const Review=preload("site_review.gd")
const Survey=preload("res://addons/world_runtime/survey_cache.gd")

static func memory()->Dictionary:
	return {"static":OS.get_static_memory_usage(),"peak":OS.get_static_memory_peak_usage(),
		"objects":Performance.get_monitor(Performance.OBJECT_COUNT),
		"resources":Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT),
		"tex":Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED),
		"buffers":Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED)}

# The real character remains simulated while a detached camera follows
# the review path. An optional supported perch keeps a stationary actor
# away from attackers without changing damage, AI or collision settings.
static func position_observer(flow:RefCounted)->bool:
	var location:Array=Review.recipe(flow.entry.site).get("observer",[])
	if location.is_empty():return true
	var tree:SceneTree=flow.tree
	var game:Node=flow.game
	var report:Dictionary=flow.report
	var floor_point:Vector3=flow.site_frame*Review.point(location)
	game.teleport(floor_point,floor_point.y+.25)
	var until:=Time.get_ticks_msec()+30000
	while Time.get_ticks_msec()<until:
		await tree.process_frame
		if game.shutdown_requested or game.player_life.dead:break
		if game.loading_active or game.waiting_spawn or game.needs_floor_spawn:continue
		if game.player.is_on_floor():
			report.observer=str(game.player.global_position)
			return flow.check(game.player.global_position.distance_to(floor_point)<.12,"supported observer "+report.observer)
	return flow.check(false,"observer did not settle on an authored floor")

static func actor(world:Node)->Dictionary:
	var life:Dictionary=world.player_life.state.snapshot()
	return {"deaths":life.deaths,"health":life.health,"position":str(world.player.global_position)}

static func path_for(flow:RefCounted)->Array[Transform3D]:
	# Precompute the full route. Never query geometry inside a timed window.
	var path:Array[Transform3D]=[]
	var local:Transform3D=flow.site_frame
	var profile:Array=flow.entry.site.PROFILE
	var legacy:bool=flow.request.has("checkpoint")
	var start:float=profile[8]+22.
	var stop:float=5.0 if legacy else profile[7]+1.0
	for i in 608:
		var t:=clampf(float(i if i<304 else 543-i)/239.0,0.0,1.0)
		var z:=start-(start-stop)*t
		var w:=smoothstep(profile[8]-2.,profile[8]+6.,z)
		var lateral:=lerpf(.34*sin(6.283185*t),.79*sin((z-profile[8]-7.)*.27)+.13*sin(z*.91),w)
		var y:float
		if legacy:
			# Preserve the original bank experiment's camera over both surfaces.
			y=1.81+.24*w-1.94*smoothstep(40.0,47.0,z)
		else:
			var ground:=Review.height(flow.game.terrain.backend.native,local*Vector3(lateral,0,z))
			if not is_finite(ground):return []
			y=ground+1.81
		var pos:=Vector3(lateral,y,z)
		var phase:=smoothstep(239,303,i)+smoothstep(543,607,i)
		var direction:=Basis(Vector3.UP,PI*phase)*Vector3(0,.91-pos.y,-9)
		path.append(Transform3D(local.basis*Basis.looking_at(direction),local*pos))
	return path

static func run(flow:RefCounted,garden:Node3D)->void:
	var tree:SceneTree=flow.tree
	var world:Node=flow.game
	var root:=tree.root
	var report:Dictionary=flow.report
	if flow.request.get("snapshot",false) or flow.request.has("checkpoint"):
		if not await position_observer(flow):return
	var path:=path_for(flow)
	var original:Camera3D=root.get_camera_3d()
	if not flow.check(original!=null and path.size()==608 and root.size==Vector2i(1920,1080)
			and not root.use_occlusion_culling,"full route and viewport"):return
	var until:=Time.get_ticks_msec()+90000
	while Time.get_ticks_msec()<until and not world.ecosystem.coverage_status().ready:
		await tree.process_frame
	if not flow.check(world.ecosystem.coverage_status().ready and (garden==null or garden.ready_for_view and garden.visible),
			"all landscape owners ready"):return
	# Extra samples are available only on read-only replay checkpoints.
	# Normal creation, saved preferences and Last World always stay intact.
	var old_msaa:=root.msaa_3d
	var requested:=int(flow.request.get("route_msaa",0))
	if requested!=0:
		if not flow.check(flow.request.mode=="replay" and flow.request.has("checkpoint")
				and OS.get_cmdline_user_args().has("--isolated-render") and requested in [4,8],
				"private multisampling request"):return
		root.msaa_3d=Viewport.MSAA_4X if requested==4 else Viewport.MSAA_8X
		if not flow.check(root.msaa_3d>=old_msaa,"full image quality"):
			root.msaa_3d=old_msaa
			return
	var camera:=Camera3D.new()
	world.add_child(camera)
	camera.global_transform=path[0]
	camera.fov=69
	camera.current=true
	var visible:bool=world.player.visible
	world.player.visible=false
	world.ground_cover.camera=camera
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	report.route_sha=Survey.digest(var_to_bytes(path)).hex_encode()
	report.quality=[root.size.x,root.size.y,root.scaling_3d_scale,root.msaa_3d,root.screen_space_aa,camera.fov,camera.far]
	report.coverage=world.ecosystem.coverage_status()
	report.terrain_revision=world.terrain.published_revision
	report.foliage=garden.placed if garden!=null else 0
	report.memory=memory()
	var original_path:bool=flow.request.get("checkpoint",{}).get("phase","")=="A"
	var observer:Vector3=world.player.global_position
	report.actor_before=actor(world)
	var plants:Node3D=null if original_path else garden
	# Warm both directions, including reverse-facing geometry, before either sample.
	for pose:Transform3D in path:
		camera.global_transform=pose
		await RenderingServer.frame_post_draw
	var timing:Dictionary=await Capture.both(tree,world,camera,path,memory,plants,flow.request.get("phase_timing",false))
	report.motion=Capture.archive(timing,tree.output.path_join("route.deflate"))
	report.memory_end=memory()
	report.actor_after=actor(world)
	flow.check(report.actor_before.deaths==report.actor_after.deaths
			and report.actor_before.health==report.actor_after.health and report.actor_before.health>0
			and observer.distance_to(world.player.global_position)<.12,
			"actor damaged or relocated during the camera trip")
	flow.check(not report.motion.is_empty() and not root.use_occlusion_culling
			and root.msaa_3d==report.quality[3] and world.terrain.published_revision==report.terrain_revision
			and world.ecosystem.coverage_status()==report.coverage
			and (garden==null or garden.placed==report.foliage),"complete uncapped and gameplay recordings")
	# Untimed samples of both directions at the road, the gate and the turn.
	# Capture outside the measured span so JPG encoding cannot stall a lap.
	var frames:Array=[0,107,222,291,415,531] if flow.request.motion_stills else []
	for index:int in frames:
		camera.global_transform=path[index]
		for tick in 3:await RenderingServer.frame_post_draw
		var rgb:Image=root.get_texture().get_image()
		if not flow.check(rgb!=null and rgb.get_size()==Vector2i(1920,1080),"full motion view"):break
		if not flow.check(rgb.save_jpg(tree.output.path_join("route_%03d.jpg"%index),.88)==OK,"motion view"):break
	world.ground_cover.camera=original
	world.player.visible=visible
	original.current=true
	camera.free()
	if requested!=0:root.msaa_3d=old_msaa
