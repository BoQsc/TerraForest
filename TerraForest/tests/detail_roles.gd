# SPDX-License-Identifier: 0BSD
# Compare stock gameplay rigs in simultaneously focused and distant views.
extends RefCounted

const TOOLS = preload("res://addons/player_runtime/tool_view.gd")
const ZOMBIE = preload("res://addons/characters/runtime/zombie.gd")
const BODY := "res://addons/characters/runtime/px9/Human.px9_eclipse.body.res"
const TILE := 256
const SIZE := Vector2i(TILE,TILE)

var test: SceneTree
var stage: Node3D
var main: Camera3D
var side: Camera3D
var sheet: Image
var shots := []
var actions := []
var reloads := 0

func run(tree: SceneTree) -> void:
	test = tree
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var setup := Time.get_ticks_usec()
	var memory := OS.get_static_memory_usage()
	var objects := int(Performance.get_monitor(Performance.OBJECT_COUNT))
	stage = Node3D.new()
	test.root.add_child(stage)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-47, -38, 0)
	light.light_energy = 1.65
	light.shadow_enabled = true
	light.directional_shadow_max_distance = 110
	stage.add_child(light)
	var sky := WorldEnvironment.new()
	sky.environment = Environment.new()
	sky.environment.background_mode = Environment.BG_COLOR
	sky.environment.background_color = Color("7c96a6")
	sky.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	sky.environment.ambient_light_color = Color.WHITE
	sky.environment.ambient_light_energy = .66
	stage.add_child(sky)
	main = Camera3D.new()
	stage.add_child(main)
	main.current = true
	var rig := TOOLS.new()
	rig.position = Vector3(0,1.65,-.03)
	stage.add_child(rig)
	rig.set_process(false)
	var player: Node3D = rig.human
	player.set_process(false)
	player.set_third_person(true)
	player.handgun_event.connect(event)
	player.rifle_reload_finished.connect(reloaded)
	test.info.setup = [1,Time.get_ticks_usec()-setup,OS.get_static_memory_usage()-memory,
		int(Performance.get_monitor(Performance.OBJECT_COUNT))-objects]
	test.info.input = [FileAccess.get_sha256(BODY),Engine.get_version_info().string,RenderingServer.get_video_adapter_name(),
		str(test.root.size),test.root.msaa_3d,test.root.scaling_3d_scale,test.root.mesh_lod_threshold]
	await inspect(rig)
	test.info.events = [actions,reloads]
	test.check(not test.root.use_occlusion_culling,"streamed occlusion stays disabled")
	stage.free()
	await test.process_frame
	await test.process_frame

func event(name: String, _data: Dictionary) -> void:
	actions.append(name)

func reloaded() -> void:
	reloads += 1

func equip(rig: Node3D, item: int) -> void:
	rig.equip(item)
	var human: Node3D = rig.human
	for step in 3:
		human._process(.8)
	test.check(human.current == item and human.body_mesh.is_visible_in_tree(),"equipped body visible")
	if item == 9:
		human.handgun_flash.random.seed = 1317
		human.handgun_flash.set_process(false)
		test.check(human.px9 != null and human.body_mesh.mesh == human.handgun_body_mesh,"the adapter applied the grip mesh")

func inspect(rig: Node3D) -> void:
	var peer := SubViewport.new()
	peer.size = test.root.size
	peer.msaa_3d = test.root.msaa_3d
	peer.scaling_3d_scale = test.root.scaling_3d_scale
	peer.mesh_lod_threshold = test.root.mesh_lod_threshold
	peer.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	stage.add_child(peer)
	side = Camera3D.new()
	peer.add_child(side)
	side.current = true
	test.check(peer.find_world_3d() == test.root.find_world_3d(),"independent cameras share the authoritative scene")
	sheet = Image.create_empty(TILE*6,TILE*4,false,Image.FORMAT_RGB8)
	rig.hide()
	var actor := ZOMBIE.new()
	actor.set_simulation_available(false)
	stage.add_child(actor)
	test.check(actor.initialized and actor.part_meshes.size()==14,"complete animated character")
	actor.animation_player.play(actor._animation_key("Zombie_Attack_Left"))
	actor.animation_player.seek(.3,true)
	actor.animation_player.pause()
	actor.skeleton.force_update_all_bone_transforms()
	var vitals: PackedByteArray = actor.anatomy.capture_vitals()
	await pair("left", 88., 75., .62)
	await pair("zoom", 88., 7., .62)
	test.check(actor.anatomy.capture_vitals()==vitals,"zoom leaves anatomy untouched")
	test.check(shots[0][4][1][2]<shots[1][4][1][2],"zoom brings back character detail")
	test.check(shots[0][4][0]==shots[1][4][0],"zoom cannot change the other observer's view")
	actor.sever_limb("forearm_r",Vector3.ZERO,false)
	await pair("arm", 16., 45., -.9)
	test.check(not actor.part_meshes["hand_r"].visible and actor.missing.get("hand_r",false) and actor.part_meshes["hand_l"].visible,"a changed limb stays absent")
	actor.free()
	rig.show()
	for id in [7,8,9]:
		equip(rig,id)
		await pair(str(id), 64., 75., 2.45)
	var human: Node3D = rig.human
	var actual: ArrayMesh = human.body_mesh.mesh
	var lod := ImporterMesh.from_mesh(actual)
	var counts := []
	for index in actual.get_surface_count():
		counts.append(lod.get_surface_lod_count(index))
	test.info.levels = counts
	if "--expect-detail" in test.args:
		test.check(counts == [4,2,2],"all eight source detail levels retained")
	if "--expect-stock" in test.args:
		test.check(counts == [0,0,0],"unchanged shipped skin")
	test.check(human.rifle_action("HipFire"),"one shot")
	human._process(.04)
	human.flash_handgun()
	human.handgun_flash.set_process(false)
	await pair("shot", 24., 50., 2.23)
	test.check(human.handgun_flash.bursts == 1 and human.handgun_flash.cards[0].visible,"one visible muzzle flash")
	human.handgun_flash.advance(2.)
	human.handgun_flash.set_process(false)
	human._process(1.)
	human.handgun_empty = true
	human.action_remaining = 0
	test.check(human.rifle_action("Reload"),"reload starts")
	human._process(.9)
	test.check(reloads == 0 and actions.has("magazine_out"),"magazine removal before completion")
	var time: float = human.px9.motion.time_seconds
	var socket: Transform3D = human.handgun_flash.global_transform
	for shot in [[8.,75.],[32.,75.],[88.,75.],[88.,7.],[8.,75.]]:
		await pair("reload",shot[0],shot[1],2.42)
	test.check(human.px9.motion.time_seconds==time and human.handgun_flash.global_transform.is_equal_approx(socket),"distance and zoom leave reload phase and muzzle unchanged")
	test.check(shots[7][4]==shots[11][4],"returning to the same view restores identical coverage")
	test.check(shots[9][4][1][2]<shots[10][4][1][2],"zoom restores visible weapon detail")
	for i in range(8,12):
		test.check(shots[7][4][0]==shots[i][4][0],"the close observer keeps the same reload")
	human._process(3.)
	test.check(reloads==1 and human.handgun_flash.bursts==1,"one reload and no duplicate flash")
	var packet := sheet.save_png_to_buffer()
	test.check(shots.size()==12 and packet.size()<1024*1024,"bounded paired images")
	if packet.size()<1024*1024:
		var file := FileAccess.open(test.folder.path_join("distance.png"), FileAccess.WRITE)
		file.store_buffer(packet)
		file.close()
	test.info.visual = shots

func pair(label: String, distance: float, fov: float, yaw: float) -> void:
	var target := Vector3(0,.96,0)
	main.fov = fov
	test.toward(main,target,yaw,.12,distance)
	test.toward(side,target,yaw,.12,6.5)
	await test.sample_frames(5)
	@warning_ignore("integer_division")
	var origin := Vector2i((shots.size()%3)*2,shots.size()/3)*TILE
	var costs := []
	for eye: Camera3D in [side, main]:
		var viewport := eye.get_viewport()
		var frame := viewport.get_texture().get_image()
		frame.convert(Image.FORMAT_RGB8)
		var tile := frame.get_region(Rect2i((frame.get_size()-SIZE)/2,SIZE))
		sheet.blit_rect(tile,Rect2i(Vector2i.ZERO,SIZE),origin)
		var bg := tile.get_pixel(0,0)
		var area := 0
		for y in TILE:
			for x in TILE:
				var c := tile.get_pixel(x,y)-bg
				area += int(absf(c.r)+absf(c.g)+absf(c.b)>.16)
		costs.append([area,viewport.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
			viewport.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME),
			viewport.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
			viewport.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME),hash(tile.get_data())])
		origin.x += TILE
	test.check(costs[0][0]>0 and costs[1][0]>0, "both observers see "+label)
	shots.append([label,distance,fov,yaw,costs])
