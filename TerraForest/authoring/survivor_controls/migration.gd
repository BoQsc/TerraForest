# SPDX-License-Identifier: 0BSD
# Compare the live paths with fixed inputs on a private viewport.
extends SceneTree

const Figure=preload("../../addons/addon_character_calibration/mannequin.gd")
const Hands=preload("../../addons/addon_character_calibration/anatomy/survivor_hands.gd")
const Remote=preload("../../addons/characters/runtime/remote_avatar.gd")
const Portrait=preload("../../addons/player_runtime/character_portrait.gd")
const Selection=preload("../../addons/player_runtime/view_selection.gd")
const Bake=preload("hand_bake.gd")
const Reader=Bake.Reader
var folder:=""
var stage:=""
var checks:=0
var failed:=0

func _initialize()->void:
	var args:=OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--check-evidence-dir="):folder=arg.trim_prefix("--check-evidence-dir=")
		if arg.begins_with("--presentation-stage="):stage=arg.trim_prefix("--presentation-stage=")
	if not "--temporary" in args or folder.is_empty():
		quit(2)
		return
	run.call_deferred()

func expect(ok:bool,label:String)->bool:
	checks+=1
	if not ok:
		failed+=1
		print("FAIL ",label)
	return ok

func run()->void:
	var args:=OS.get_cmdline_user_args()
	if "--player-after" in args:
		await measure()
	else:expect(false,"unimplemented mode")
	print("CONTROL ", "PASS" if not failed else "FAIL"," checks=",checks)
	quit(1 if failed else 0)

func measure()->void:
	var load_start:=Time.get_ticks_usec()
	var base:=load(Figure.survivor_path()) as MeshLibrary
	print("AUDIT load us ",Time.get_ticks_usec()-load_start)
	print("AUDIT body ",base.get_meta("source_sha256","none")," ",base.get_item_list().size())
	var choose:=Selection.new()
	expect(choose.open([],"")!=null,"provider")
	print("AUDIT provider ",choose.active)
	var camera:=Camera3D.new()
	root.add_child(camera)
	camera.position=Vector3(0,1.08,-3.3)
	camera.look_at(Vector3(0,.94,0))
	camera.fov=38.
	var env:=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("4e6066")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("dce7ff")
	env.ambient_light_energy=.66
	camera.environment=env
	var sun:=DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-36.,153.,0)
	root.add_child(sun)
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	var mem:=OS.get_static_memory_usage()
	var objects:=Performance.get_monitor(Performance.OBJECT_COUNT)
	var start:=Time.get_ticks_usec()
	var body:=Figure.new()
	root.add_child(body)
	body.construct()
	body.survivor_library=Figure.survivor_path()
	body.study_gait=true
	body.crouch_pose=preload("../../addons/addon_character_calibration/anatomy/crouch.gd").new(body.parts)
	if not expect(body.use_survivor(true),"survivor"):return
	var hands:=Hands.new(body)
	body.position.x=.59
	var slide:=hands.sliding_grip()
	var standard:=hands.right_hand()
	print("AUDIT vertex counts ",hands.rest.right.surface_get_array_len(0)," ",slide.left.surface_get_array_len(0))
	var local_time:=Time.get_ticks_usec()-start
	var remote:=Remote.new()
	root.add_child(remote)
	remote.position.x=-.59
	remote.rotation.y=PI
	remote.present_motion(Vector3.ZERO,true,false,0.)
	var portrait:=Portrait.new()
	root.add_child(portrait)
	portrait.set_active(true)
	portrait.hide()
	var elapsed:=Time.get_ticks_usec()-start
	var allocated:=OS.get_static_memory_usage()-mem
	var added:=Performance.get_monitor(Performance.OBJECT_COUNT)-objects
	var step:=0
	var checksum:=0.
	var gpu:=0.
	var render:=0.
	var draws:=0
	var triangles:=0
	var rid:=root.get_viewport_rid()
	var dt:=1./60.
	for frame in 112:
		var moving:=frame>=24 and frame<96
		var forward:=Vector3.FORWARD*(1.3 if moving else 0.)
		var t:=Time.get_ticks_usec()
		body.pose(dt,0.,forward*dt,true,false,0.,0.)
		body.fit_skin()
		remote.present_motion(forward,true,false,0.)
		var holder:=standard.posed(standard.Form.CUP,214)
		checksum+=body.parts.HandR.position.y+holder.surface_get_array_len(0)
		if frame>=16:step+=Time.get_ticks_usec()-t
		await RenderingServer.frame_post_draw
		if frame==19:expect(root.get_texture().get_image().save_jpg(folder.path_join("actors.jpg"),.91)==OK,"save actors")
		if frame<16:continue
		gpu+=RenderingServer.viewport_get_measured_render_time_gpu(rid)
		render+=RenderingServer.viewport_get_measured_render_time_cpu(rid)
		draws+=int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		triangles+=int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	print("COST ",JSON.stringify({"frames":96,"build_us":elapsed,"local_us":local_time,"calls_us":step,"sum":checksum,"objects":added,"bytes":allocated,"peak":OS.get_static_memory_peak_usage(),"gpu_ms":gpu/96.,"render_ms":render/96.,"draws":draws/96.,"primitives":triangles/96.}))
	var display:=Selection.display_script()
	expect(display!=null and choose.active=="lab" and choose.create("original")!=null,"current and legacy provider")
	expect(remote.human.get_script()==display and portrait.actor.get_script()==display,"same display")
	expect(choose.open(["--player-view=original"],"")!=null and choose.active=="original","explicit legacy")
	if display:
		expect(remote.human.study_hands.current==hands.current and portrait.actor.study_hands.current==hands.current,"shared hand")
		expect(remote.present_carried(2,1,0) and remote.human.held_item==2,"axe")
		remote.human._process(.05)
		expect(remote.human.action_presenter().active,"action")
		remote.present_carried(214,0,0)
		expect(remote.human.held_item==214,"supply")
		remote.present_carried(0,0,0)
		expect(remote.human.body.parts.HandR.mesh==hands.current,"return")
	await verify_views(remote,portrait,hands)
	portrait.free()
	remote.free()
	body.free()

func verify_views(remote:Node3D,portrait:Control,hands:RefCounted)->void:
	var slots:=[{"item":301,"count":1},{"item":302,"count":1},{"item":303,"count":1}]
	var clothing:=preload("../../addons/characters/wearables/clothing.gd").new()
	portrait.actor.add_child(clothing)
	expect(clothing.prepare(portrait.actor) and clothing.set_slots(slots),"portrait gear")
	portrait.rotate_view(1)
	for i in 3:await RenderingServer.frame_post_draw
	expect(portrait.viewport.get_texture().get_image().save_jpg(folder.path_join("portrait.jpg"),.91)==OK,"portrait capture")
	var trail:=[{"item":304,"count":1},{"item":305,"count":1},{"item":306,"count":1}]
	expect(clothing.set_slots(trail) and clothing.garments[306].visible and not clothing.garments[303].visible,"trail gear")
	portrait.rotate_view(-1)
	for i in 3:await RenderingServer.frame_post_draw
	expect(portrait.viewport.get_texture().get_image().save_jpg(folder.path_join("trail.jpg"),.91)==OK,"trail capture")
	expect(clothing.set_slots([]) and portrait.actor.body.parts.BootR.visible,"portrait unequip")
	var selection:=Selection.new()
	var provider:=selection.open([],"")
	var scene:Node3D=provider.character_scene.instantiate()
	var physics:=CharacterBody3D.new()
	var capsule:=CollisionShape3D.new()
	capsule.shape=CapsuleShape3D.new()
	capsule.shape.height=1.8
	capsule.shape.radius=.34
	physics.add_child(capsule)
	root.add_child(physics)
	expect(scene.can_mount(physics),"mountable")
	scene.mount(physics,false)
	expect(scene.study_hands.current==hands.current and scene.action_presenter()!=null,"normal gameplay mount")
	expect(scene.body.parts.Pelvis.material_override==null,"no cloth override")
	scene.show_equipment(slots)
	for local in [true,false]:
		scene.third=not local
		scene.body.first_person(local)
		scene.body.pose(.02,0.,Vector3.ZERO,true,true,0.,0.)
		scene.presentation.record(Vector3.ZERO,Transform3D.IDENTITY,local,0)
		scene.present(1.,.02)
		expect(scene.wardrobe.garments[301].is_visible_in_tree()!=local,"wardrobe view")
	scene.show_equipment([])
	expect(scene.change_model(false) and scene.change_model(true) and scene.study_hands.current==hands.current,"reference round trip")
	scene.unmount()
	physics.free()
	portrait.selection=selection
	selection.open(["--player-view=original"],"")
	portrait.set_active(true)
	expect(portrait.actor.get_script()!=Selection.display_script() and portrait.animation_player!=null,"legacy preview")
	expect(remote.present_carried(9,0,0) and remote.human==remote._original,"existing handgun")
	remote.present_carried(0,0,0)
	for i in 120:
		if remote.human==remote._survivor:break
		remote.human._process(.016667)
		remote._process(.016667)
	expect(remote.human==remote._survivor and remote.human.visible,"holster restores survivor")
