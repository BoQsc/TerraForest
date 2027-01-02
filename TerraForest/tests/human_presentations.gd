# SPDX-License-Identifier: 0BSD
extends SceneTree
## Fixed resident, walking and two-occupant workload. No player saves or input.
const Selection = preload("res://addons/player_runtime/view_selection.gd")
const Seat = preload("res://addons/player_runtime/trader_seat.gd")
const WOVEN = Seat.Display.WOVEN
const TRAIL = [{"item":304,"count":1},{"item":305,"count":1},{"item":306,"count":1}]
const FRAMES := 120
var failures := 0
var output := ""
var camera:Camera3D

class Fixture extends Node3D:
	var player_view := {"selection":Selection.new()}

class Shop extends "res://addons/player_runtime/trader_world.gd":
	func _ready() -> void:
		set_process(false)
		ui.free()
		ride.free()
		_prepare_appearance()

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--check-evidence-dir="):output=arg.trim_prefix("--check-evidence-dir=")
	run.call_deferred()

func check(ok:bool,label:String) -> void:
	print("PASS " if ok else "FAIL ",label)
	if not ok:failures+=1

func capture(label:String) -> void:
	if DisplayServer.get_name()=="headless" or output.is_empty():return
	await RenderingServer.frame_post_draw
	var frame:=root.get_texture().get_image()
	frame.resize(960,540,Image.INTERPOLATE_LANCZOS)
	frame.save_jpg(output.path_join(label+".jpg"),.94)

func sample(shop:Shop,phase:String,pair:="") -> void:
	var rig:Node3D=shop.human
	var model:Node3D=rig.rig if "rig" in rig else rig
	var legacy:bool="animation_player" in model
	var seated:=phase=="seated"
	if legacy:
		model.animation_player.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	rig.set_process(false)
	var rid:=root.get_viewport_rid()
	var cpu:=0
	var gpu:=0.
	var submit:=0.
	var draws:=0
	var primitives:=0
	var intervals:=PackedInt64Array()
	var last:=Time.get_ticks_usec()
	for tick in range(-24,FRAMES):
		var start:=Time.get_ticks_usec()
		if not seated:
			shop.animate_walk(phase=="walk")
			if legacy:model.animation_player.advance(1./60.)
			else:rig._process(1./60.)
		var elapsed:=Time.get_ticks_usec()-start
		await process_frame
		var now:=Time.get_ticks_usec()
		if tick>=0:
			cpu+=elapsed
			intervals.append(now-last)
			gpu+=RenderingServer.viewport_get_measured_render_time_gpu(rid)
			submit+=RenderingServer.viewport_get_measured_render_time_cpu(rid)
			draws+=int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
			primitives+=int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
		last=now
	print("HUMAN_COST ",pair,phase," ",JSON.stringify({"frames":FRAMES,"cpu_us":cpu,"submit_ms":submit/FRAMES,"gpu_ms":gpu/FRAMES,"draws":draws/float(FRAMES),"primitives":primitives/float(FRAMES),"peak":OS.get_static_memory_peak_usage()}))
	print("HUMAN_INTERVALS_US ",pair,phase," ",intervals)
	if pair.is_empty():await capture(phase)

func compare(shop:Shop,carrier:Node3D,selection:Selection) -> void:
	# Compare the two supported settings on the same renderer after warm-up.
	for phase in ["idle","walk","seated"]:
		var seated:bool=phase=="seated"
		shop.actor.visible=not seated
		carrier.visible=seated
		if not seated:camera.look_at_from_position(Vector3(1.05,1.3,3.1),Vector3(0,.92,0))
		else:camera.look_at_from_position(Vector3(1.75,1.12,2.4),Vector3(0,.6,.15))
		for provider:String in ["original","lab","lab","original","original","lab","lab","original"]:
			shop.animate_walk(false)
			if selection.active==provider:selection.active="lab" if provider=="original" else "original"
			var start:=Time.get_ticks_usec()
			selection.active=provider
			print("HUMAN_REBIND ",provider," ",Time.get_ticks_usec()-start)
			await sample(shop,phase,provider+"_")
	selection.active="lab"

# Render the same frame through two independent viewports. Both share the
# device clock and scheduler. Swap providers to check for pass-order bias.
func paired_views() -> void:
	# Separate throughput measurements from the 60 Hz gameplay samples.
	var throughput:bool="--gpu-humans" in OS.get_cmdline_user_args()
	var frames:=FRAMES*3 if throughput else FRAMES
	if throughput:
		Engine.max_fps=0
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		print("HUMAN_THROUGHPUT ",[Engine.max_fps,DisplayServer.window_get_vsync_mode(),root.size])
	var views:Array[SubViewport]=[]
	for index in 2:
		var view:=SubViewport.new()
		view.own_world_3d=true
		view.size=root.size
		view.msaa_3d=root.msaa_3d
		view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
		root.add_child(view)
		var eye:=Camera3D.new()
		eye.environment=camera.environment
		eye.fov=camera.fov
		view.add_child(eye)
		var sun:=DirectionalLight3D.new()
		sun.rotation=Vector3(-.7,-.5,0)
		view.add_child(sun)
		RenderingServer.viewport_set_measure_render_time(view.get_viewport_rid(),true)
		views.append(view)
	for phase:String in ["idle","walk","seated"]:
		for trial:int in ([-2,-1,0,1,1,0,0,1,1,0] if throughput else [0,1,1,0]):
			var control:=trial<0
			var swap:=trial&1
			var subjects:Array[Node3D]=[]
			var seated:=phase=="seated"
			for i in 2:
				var view:=views[i^swap]
				var selection:=Selection.new()
				selection.active="original" if i==0 or control else "lab"
				var carrier:=Node3D.new()
				view.add_child(carrier)
				var eye:=view.get_camera_3d()
				var actor:Node3D
				if seated:
					eye.look_at_from_position(Vector3(1.75,1.12,2.4),Vector3(0,.6,.15))
					actor=Seat.create(carrier,WOVEN,true,false,selection)
					Seat.create(carrier,TRAIL,false,false,selection)
				else:
					eye.look_at_from_position(Vector3(1.05,1.3,3.1),Vector3(0,.92,0))
					actor=Seat.Display.create(carrier,WOVEN,selection)
					actor.walk(phase=="walk")
					actor.set_process(false)
					if i==0 or control:actor.rig.animation_player.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
				subjects.append(actor)
			var gpu:=[0.,0.]
			var submit:=[0.,0.]
			var draws:=[0,0]
			var prim:=[0,0]
			for tick in range(-48,frames):
				if not seated:
					subjects[0].rig.animation_player.advance(1./60.)
					if control:subjects[1].rig.animation_player.advance(1./60.)
					else:subjects[1]._process(1./60.)
				await process_frame
				if tick<0:continue
				for i in 2:
					var v:=views[i^swap]
					gpu[i]+=RenderingServer.viewport_get_measured_render_time_gpu(v.get_viewport_rid())/frames
					submit[i]+=RenderingServer.viewport_get_measured_render_time_cpu(v.get_viewport_rid())/frames
					draws[i]+=v.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
					prim[i]+=v.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)
			print("HUMAN_PAIR ","same_" if control else "",phase," ",JSON.stringify({"swap":swap,"gpu_ms":gpu,"submit_ms":submit,"draws":draws,"primitives":prim,"frames":frames}))
			for i in 2:
				check(gpu[i]>0. and draws[i]>frames*10 and prim[i]>frames*15000,"paired viewport renders the full subject")
				subjects[i].get_parent().free()
	for view in views:view.free()

func check_seats(driver:Node3D,passenger:Node3D)->void:
	const Package=preload("res://addons/addon_character_calibration/anatomy/survivor_package.gd")
	var meshes:=Package.seated_meshes()
	var sources:=Package.seated_sources()
	var shared:=meshes.size()==8 and sources.size()==8
	for part:String in sources:
		var source:Mesh=sources[part]
		var mesh:=meshes.get(part) as ArrayMesh
		if not mesh:
			shared=false
			continue
		for i in source.get_surface_count():
			shared=shared and source.surface_get_material(i)==mesh.surface_get_material(i)
			shared=shared and source.surface_get_arrays(i)[Mesh.ARRAY_INDEX].size()==mesh.surface_get_array_index_len(i)
		for person:Node3D in [driver,passenger]:
			var parts:Dictionary=person.rig.body.parts
			var node:MeshInstance3D=parts[part] if parts.has(part) else parts.Head.get_node(part)
			shared=shared and node.mesh==mesh and node.lod_bias>0.
	check(shared,"both seats share distance meshes with full detail and player materials")
	check(driver.rig.body.parts.Head.get_surface_override_material(2)!=null and passenger.rig.body.parts.Head.get_surface_override_material(2)!=null,"both outfits keep the covered scalp mask")

func remote_gathering(world:Node3D,provider:String)->void:
	const Capture=preload("res://tests/coop_capture.gd")
	var avatar=preload("res://addons/characters/runtime/remote_avatar.gd").new(provider)
	world.add_child(avatar)
	var human:=Capture.character(avatar)
	var watch:=Capture.AvatarWatch.new()
	watch.human=human
	check(Capture.character_ready(human) and avatar.find_children("*","CollisionObject3D",true,false).is_empty(),
			"remote display has an animated body without collision for "+provider)
	avatar.present_motion(Vector3.RIGHT*2.,true,false,0.)
	for frame in 15:
		await process_frame
		watch.observe_motion()
		if watch.walking:break
	avatar.present_motion(Vector3.ZERO,true,true,0.)
	for frame in 30:
		await process_frame
		watch.observe_motion()
		if watch.crouching:break
	check(watch.walking and watch.crouching,"remote walking and crouching are visible for "+provider)
	avatar.present_motion(Vector3.ZERO,true,false,0.)
	for item:int in [1,2]:
		avatar.view.present_carried(item,0,0.)
		await process_frame
		check(Capture.visible_tool(human,item) and not Capture.visible_tool(human,3-item),
				"remote tool "+str(item)+" matches the held mesh for "+provider)
		avatar.hide()
		check(not Capture.visible_tool(human,item),"hidden remote tool is excluded for "+provider)
		avatar.show()
	avatar.view.present_carried(2,17,0.)
	check(avatar._action==17 and Capture.action_playing(human,17) and not Capture.action_playing(human,-17),
			"remote swing is distinct from placement for "+provider)
	for frame in 180:
		if not Capture.action_playing(human,17):break
		await physics_frame
	avatar.view.present_carried(2,17,0.)
	check(not Capture.action_playing(human,17),"duplicate swing stays retired for "+provider)
	avatar.view.present_carried(0,-18,0.)
	check(avatar._action==-18 and Capture.action_playing(human,-18) and not Capture.action_playing(human,17),
			"remote placement uses the active hand motion for "+provider)
	avatar.free()

func run() -> void:
	var world:=Fixture.new()
	root.add_child(world)
	world.player_view.selection.open([], "")
	camera=Camera3D.new()
	world.add_child(camera)
	camera.position=Vector3(1.05,1.3,3.1)
	camera.look_at(Vector3(0,.92,0))
	camera.fov=38.
	var env:=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("87949b")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color.WHITE
	env.ambient_light_energy=.75
	camera.environment=env
	var light:=DirectionalLight3D.new()
	world.add_child(light)
	light.rotation=Vector3(-.7,-.5,0)
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	var display:=Selection.display_script()
	var reference:Node3D=display.new()
	world.add_child(reference)
	reference.hide()
	# Live worlds retain the legacy tool interface alongside the lab character.
	var tools:=preload("res://addons/player_runtime/tool_view.gd").new()
	world.add_child(tools)
	tools.hide()
	tools.process_mode=Node.PROCESS_MODE_DISABLED
	print("HUMAN_SOURCE ",display.Package.library.get_meta("source_sha256"))
	var shop:=Shop.new()
	shop.game=world
	var memory:=OS.get_static_memory_usage()
	var objects:=int(Performance.get_monitor(Performance.OBJECT_COUNT))
	var start:=Time.get_ticks_usec()
	world.add_child(shop)
	print("HUMAN_SETUP resident ",[Time.get_ticks_usec()-start,OS.get_static_memory_usage()-memory,int(Performance.get_monitor(Performance.OBJECT_COUNT))-objects])
	var rig:Node3D=shop.prepared_human
	check(not rig.visible and not rig.can_process(),"offscreen resident sleeps")
	shop.actor=CharacterBody3D.new()
	shop.add_child(shop.actor)
	shop.human=rig
	rig.reparent(shop.actor,false)
	rig.process_mode=Node.PROCESS_MODE_INHERIT
	rig.show()
	shop.animate_walk(false)
	var shared:bool="rig" in rig
	check(shared and rig.rig.get_script()==display and rig.rig.body.parts.Torso.mesh==reference.body.parts.Torso.mesh,"trader shares the published player torso")
	check(rig.clothing.worn==PackedInt32Array([301,302,303]),"trader wears the full role outfit")
	if shared:check(rig.animating() and rig.rig.body_mesh.layers&1 and rig.clothing.garments[301].layers&1,"idle and outfit survive the first-person camera mask")
	var idle:Transform3D=rig.rig.body.parts.ThighL.transform if shared else Transform3D.IDENTITY
	await sample(shop,"idle")
	await sample(shop,"walk")
	if shared:check(rig.rig.body.stride>.9 and rig.rig.body.parts.ThighL.transform!=idle,"resident walks using the Survivor gait")
	check(rig.find_children("*","CollisionObject3D",true,false).is_empty() and rig.find_children("*","Camera3D",true,false).is_empty(),"passive appearance takes no physics or camera ownership")
	var carrier:=Node3D.new()
	world.add_child(carrier)
	shop.actor.hide()
	camera.position=Vector3(1.75,1.12,2.4)
	camera.look_at(Vector3(0,.6,.15))
	memory=OS.get_static_memory_usage()
	objects=int(Performance.get_monitor(Performance.OBJECT_COUNT))
	start=Time.get_ticks_usec()
	var driver:=Seat.create(carrier,WOVEN,true,false,world.player_view.selection)
	var passenger:=Seat.create(carrier,TRAIL,false,false,world.player_view.selection)
	print("HUMAN_SETUP seats ",[Time.get_ticks_usec()-start,OS.get_static_memory_usage()-memory,int(Performance.get_monitor(Performance.OBJECT_COUNT))-objects])
	check(shared and driver.rig.get_script()==display and passenger.rig.get_script()==display and driver.rig.body.parts.Torso.mesh==reference.body.parts.Torso.mesh and passenger.rig.body.parts.Torso.mesh==reference.body.parts.Torso.mesh,"both seats share the published player torso")
	check(driver.clothing.worn[1]==302 and passenger.clothing.worn[1]==305,"seats preserve distinct outfits")
	await sample(shop,"seated")
	if shared:check_seats(driver,passenger)
	if shared and "--compare-humans" in OS.get_cmdline_user_args():
		await compare(shop,carrier,world.player_view.selection)
	if shared:
		for person:Node3D in [driver,passenger]:
			var parts:Dictionary=person.rig.body.parts
			check(not person.animating() and not person.rig.is_processing() and parts.ShinL.position.z<-.4 and parts.BootL.position.y<.56,"seated legs stay bent without an animation tick")
		var location:=driver.transform
		world.player_view.selection.active="original"
		check(rig.rig.clips.has("Walk") and driver.rig.clips.has("Idle") and not driver.animating() and passenger.clothing.worn[1]==305,"explicit Original keeps the walk, seated pose and outfits")
		world.player_view.selection.active="lab"
		check(rig.rig.get_script()==display and passenger.rig.get_script()==display and driver.transform==location and not driver.animating(),"live Survivor switch keeps each attachment")
		check(Selection.world_display("missing")==null,"unknown providers cannot silently request Original")
		var skiff:=Node3D.new()
		world.add_child(skiff)
		var rear:=Seat.create(skiff,TRAIL,true,true)
		var front:=Seat.create(skiff,WOVEN,false,true)
		check(rear.rig.get_script()==display and rear.position.z==.75 and front.position.z==-.75 and not skiff.has_meta(Seat.CABIN),"boat uses both benches without cabin fittings")
	shop.retire_actor()
	check(rig.get_parent()==shop and not rig.can_process() and not rig.visible,"retirement parks the same dormant visual")
	if shared and "--paired-humans" in OS.get_cmdline_user_args():
		world.hide()
		await paired_views()
	world.show()
	for provider:String in ["lab","original"]:await remote_gathering(world,provider)
	world.free()
	await process_frame
	print("HUMAN_PRESENTATIONS failures=",failures)
	quit(1 if failures else 0)
