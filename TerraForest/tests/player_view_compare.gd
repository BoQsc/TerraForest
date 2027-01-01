# SPDX-License-Identifier: 0BSD
extends SceneTree
## Replay the same view inputs on the selected player base, with the saved world frozen.
const Options = preload("res://addons/world_runtime/session_options.gd")
const FRAMES := 120
const REPEATS := 400
const DT := 1.0 / 60.0
var game: Node
var failures := 0
var review_folder := ""

# Use the browser's real catalog, Continue command and WorldSession transition.
# Only the catalog is private. The selected world itself opens read-only.
class ResumeBrowser extends "res://demo/worlds.gd":
	var catalog: String
	var expected: String
	func refresh() -> void:
		library.directory = catalog
		super.refresh()
	func _open_game(args: PackedStringArray, update: Dictionary={}) -> void:
		if not update.is_empty() or not ("--world-slot="+expected) in args or not session.continue_consumed:
			printerr("FAIL unexpected Last World dispatch")
			get_tree().quit(1)
			return
		args.append_array(PackedStringArray(["--snapshot-readonly", "--temporary", "--no-derived-cache"]))
		super._open_game(args, update)

func resume_saved_world(folder:String, slot:String) -> Node:
	if folder.is_empty():return null
	var browser:=ResumeBrowser.new()
	browser.expected=slot
	browser.catalog=folder.path_join("resume")
	if DirAccess.make_dir_absolute(browser.catalog)!=OK:return null
	var marker:=FileAccess.open(browser.catalog.path_join(slot+".trw"),FileAccess.WRITE)
	if not marker:return null
	marker.close()
	root.add_child(browser)
	current_scene=browser
	var deadline:=Time.get_ticks_msec()+120000
	while Time.get_ticks_msec()<deadline:
		await process_frame
		if is_instance_valid(current_scene) and current_scene.scene_file_path=="res://demo/world.tscn" and current_scene.startup_complete:
			if current_scene.terrain.save_slot!=slot or not current_scene.terrain.backend.readonly_snapshot:return null
			print("PASS Last World opened playable snapshot ",slot)
			return current_scene
	return null

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL ", label)

func sample(view: Node, i: int) -> void:
	game.player.velocity = Vector3(1, 0, -5.5) if i < 60 else Vector3.ZERO
	game.camera.rotation.y = float(mini(i, 30)) * 0.008
	if i == 30: view.shot_feedback()
	if game.character_driver!=null:
		var avatar=game.character_driver
		avatar.player.last_motion=game.player.velocity
		avatar.look_pitch=game.pitch
		avatar.sample(DT)
		avatar.look_yaw=game.yaw+game.camera.rotation.y
		avatar.present(1.0)
	else:
		view._step_feel(DT)

func measure(view: Node) -> void:
	var probe: Object = ClassDB.instantiate("NativeResourceUsage")
	var poses := PackedByteArray()
	var eye: Vector3 = game.camera.global_position
	view.set_feel_enabled(true, false)
	for i in FRAMES:
		sample(view, i)
		if game.character_driver==null:
			poses.append_array(var_to_bytes([game.tool_view.transform, game.camera.fov]))
		else:
			var avatar=game.character_driver
			poses.append_array(var_to_bytes([avatar.body.parts.HandR.transform, avatar.view.transform, avatar.view.fov]))
		check(game.camera.global_position == eye, "aim origin")
	var before: PackedInt64Array = probe.thread_work()
	var objects := Performance.get_monitor(Performance.OBJECT_COUNT)
	var memory := OS.get_static_memory_usage()
	var started := Time.get_ticks_usec()
	for repeat in REPEATS:
		view._clear_feel()
		for i in FRAMES: sample(view, i)
	var elapsed := Time.get_ticks_usec() - started
	var retained := OS.get_static_memory_usage() - memory
	var created := Performance.get_monitor(Performance.OBJECT_COUNT) - objects
	var after: PackedInt64Array = probe.thread_work()
	print("VIEW_COST ", {"samples": FRAMES * REPEATS, "shot_requests": REPEATS, "pose_hash": hash(poses),
		"elapsed_us": elapsed, "cycles": after[0]-before[0], "cpu_us": after[1]-before[1],
		"net_objects": created, "net_bytes": retained, "peak_bytes": OS.get_static_memory_peak_usage()})
	view._clear_feel()

func render_samples(view: Node, frames:=FRAMES, warmup:=24) -> void:
	var viewport := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport, true)
	var gpu := 0.0
	var cpu := 0.0
	var draws := 0
	var primitives := 0
	for i in frames + warmup:
		if i >= warmup and view!=null: sample(view, i - warmup)
		await RenderingServer.frame_post_draw
		if i < warmup: continue
		cpu += RenderingServer.viewport_get_measured_render_time_cpu(viewport)
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(viewport)
		draws += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		primitives += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	print("VIEW_RENDER " if view!=null else "ADDONS_RENDER ", {"frames": frames, "cpu_ms": cpu, "gpu_ms": gpu, "draws": draws, "primitives": primitives})
	check(draws > 0 and gpu > 0, "render timing")

func measure_addons() -> void:
	var menu = game.session_menu
	var probe: Object = ClassDB.instantiate("NativeResourceUsage")
	var before: PackedInt64Array = probe.thread_work()
	var objects := Performance.get_monitor(Performance.OBJECT_COUNT)
	var memory := OS.get_static_memory_usage()
	var start := Time.get_ticks_usec()
	for i in 2000: menu.sync_view_controls()
	var elapsed := Time.get_ticks_usec() - start
	var after: PackedInt64Array = probe.thread_work()
	print("ADDONS_SYNC 2000 cpu_us=", after[1]-before[1], " cycles=", after[0]-before[0], " elapsed_us=", elapsed,
		" net=", Performance.get_monitor(Performance.OBJECT_COUNT)-objects, " bytes=", OS.get_static_memory_usage()-memory,
		" peak=", OS.get_static_memory_peak_usage())
	await render_samples(null,60,12)

func capture(name: String) -> void:
	for i in 3: await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	frame.resize(960, roundi(960.0 * frame.get_height() / frame.get_width()), Image.INTERPOLATE_LANCZOS)
	var jpg := frame.save_jpg_to_buffer(.88)
	if jpg.is_empty() or jpg.size() > 300 * 1024:
		check(false, "bounded " + name + " capture")
		return
	var file := FileAccess.open(review_folder.path_join(name + ".jpg"), FileAccess.WRITE)
	check(file != null and file.store_buffer(jpg), "save " + name)

# Run the installed presenter on the frozen world. Leave mutation to
# world_player_actions, which drives the live inventory and target query.
func replay_first_person(cost:bool,control:=false,round_id:=0,only:=-1,first:=0) -> void:
	var c=game.character_driver
	if c==null or not c.body.human or c.third or not c.hands:return
	var prior:bool=c.shared_motion
	if control:
		c.shared_motion=false
		c.body.stable_view_arms=false
	var tool=game.tool_view
	var allowed:Callable=tool.attack_allowed
	var previous:int=tool.current
	var view:=root.get_viewport_rid()
	var render:=cost and DisplayServer.get_name()!="headless"
	var sheet:Image
	if DisplayServer.get_name()!="headless" and only<0 and not control and not review_folder.is_empty():
		sheet=Image.create_empty(4*320,7*180,false,Image.FORMAT_RGB8)
	var row:=0
	var meter:Object=ClassDB.instantiate("NativeResourceUsage")
	var hits:=[0,0,0]
	var mark:=func(_identity:int):hits[0]+=1;hits[1]=hits[2]
	tool.attack_contact.connect(mark)
	tool.attack_allowed=Callable()
	if render:RenderingServer.viewport_set_measure_render_time(view,true)
	c.player.last_motion=Vector3.ZERO
	for item:int in [0,1,2,5,3,4,6]:
		if only>=0 and item!=only:continue
		tool.equip(item)
		for i in 48:
			c.sample(DT)
			c.present(1.,DT)
		check(c.held_item==item and c.body.local_view,"first-person equip "+str(item))
		var profile:Dictionary=tool.attack_profile()
		check(not profile.is_empty(),"profile "+str(item))
		if profile.is_empty():break
		var samples:=126
		var runs:=8 if cost and only<0 else 1
		var window:=21 if only>=0 else samples
		if only>=0:
			# Retire material changes and the previous GPU timestamps.
			for warm in 4:
				game.first_person_view.update()
				await RenderingServer.frame_post_draw
		for cycle in runs:
			hits[0]=0
			hits[1]=0
			var bytes:=OS.get_static_memory_usage()
			var objects:=Performance.get_monitor(Performance.OBJECT_COUNT)
			var cpu:PackedInt64Array=meter.thread_work()
			var start:=Time.get_ticks_usec()
			var gpu:=0.
			var draws:=0
			var left:MeshInstance3D=c.body.parts.HandL
			var right:MeshInstance3D=c.body.parts.HandR
			var rest:=left.position
			var lead:=right.position
			var travel:=0.
			var reach:=0.
			var drawing:=render and (cycle==1 or only>=0)
			check(tool.begin_attack(100+item),"begin "+str(item))
			for i in samples:
				hits[2]=i+1
				c.sample(DT)
				c.present(1.,DT)
				travel=maxf(travel,left.position.distance_to(rest))
				reach=maxf(reach,right.position.distance_to(lead))
				if drawing and i>=first and i<first+window:
					game.first_person_view.update()
					await RenderingServer.frame_post_draw
					gpu+=RenderingServer.viewport_get_measured_render_time_gpu(view)
					draws+=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
			var elapsed:=Time.get_ticks_usec()-start
			var end:PackedInt64Array=meter.thread_work()
			var retained:=OS.get_static_memory_usage()-bytes
			var growth:=Performance.get_monitor(Performance.OBJECT_COUNT)-objects
			check(hits[0]==1 and tool.attack_identity==0,"one contact and recovery "+str(item))
			print("SURVIVOR_ACTION item=",item," pass=",cycle," contact=",hits[1]," frames=",samples,
				" left=",snappedf(travel,.001)," right=",snappedf(reach,.001)," slot=",left.mesh.get_meta("survivor_slot","-"),
				" us=",elapsed," cycles=",end[0]-cpu[0]," cpu_us=",end[1]-cpu[1]," bytes=",retained,
				" objects=",growth," peak=",OS.get_static_memory_peak_usage()," gpu_ms=",gpu," draws=",draws," control=",control," native_fit=",not control and c.body.arm_linkage!=null," round=",round_id,
				" first=",first," draws_timed=",window if drawing else 0)
			if drawing:check(gpu>0 and draws>0,"timed world draws")
			if control:continue
			var expected:int=[19 if c.open_palm_strike else 14,38,40 if c.two_handed_axe else 27,28,6,36,26][item]
			check(hits[1]==expected,"reviewed contact "+str(item))
			if item==1 or item==5 or (item==2 and c.two_handed_axe):
				check(travel>.06 and left.mesh.get_meta("survivor_slot","")=="SlideL","working support hand "+str(item))
			check(reach>.035,"working hand "+str(item))
		if sheet:
			check(tool.begin_attack(200+item),"repeat for review")
			var contact_tick:=roundi(profile.contact*60.)
			var marks:=[1,roundi(contact_tick*.6),contact_tick,contact_tick+6]
			for tick in range(1,samples+1):
				c.sample(DT)
				c.present(1.,DT)
				if tick in marks:
					game.first_person_view.update()
					await RenderingServer.frame_post_draw
					var frame:=root.get_texture().get_image()
					frame.convert(Image.FORMAT_RGB8)
					frame.resize(320,180,Image.INTERPOLATE_LANCZOS)
					sheet.blit_rect(frame,Rect2i(0,0,320,180),Vector2i(marks.find(tick)*320,row*180))
		row+=1
	if sheet:
		var jpg:=sheet.save_jpg_to_buffer(.84)
		if jpg.size()>300*1024:jpg=sheet.save_jpg_to_buffer(.64)
		if jpg.is_empty() or jpg.size()>300*1024:check(false,"bounded first-person review")
		else:
			var file:=FileAccess.open(review_folder.path_join("player.jpg"),FileAccess.WRITE)
			check(file!=null and file.store_buffer(jpg),"first-person review")
		review_folder=""
	if only<0 and not control and failures==0:print("PASS Gameplay Survivor first-person actions and contacts")
	if control:c.shared_motion=prior
	tool.equip(previous)
	tool.attack_contact.disconnect(mark)
	tool.attack_allowed=allowed
	if render:RenderingServer.viewport_set_measure_render_time(view,false)

func verify_lab() -> void:
	var avatar=game.character_driver
	if avatar==null:
		check(false, "lab mounted")
		return
	check(avatar.player==game.player and avatar.player.native==null and avatar.player.backend=="Lab motor", "standalone lab movement on the one player body")
	check(not game.tool_view.is_visible_in_tree() and not game.tool_view.can_process(), "old player inactive")
	avatar.player.last_motion=Vector3.ZERO
	for i in 18:game.player_view._physics_process(DT)
	game.player_view.update()
	var survivor:bool=avatar.body.human
	if survivor:
		check(game.tool_view.presenter==avatar.action_presenter() and game.tool_view.presenter.available(),"mounted presenter")
		check(game.tool_view.begin_attack(123) and avatar.action_presenter().active,"survivor takes the action")
		game.tool_view.cancel_attack()
		check(not avatar.action_presenter().active and game.tool_view.attack_identity==0,"cancel survivor action")
		game._equip_player_tool(9)
		# A resumed inventory can already have a visible VORAN mounted.
		# Remove just the view to test denial without changing addon settings.
		if game.combat.mounted_weapon():
			var weapon:Node3D=game.combat.weapon_view()
			check(weapon.current==9 and weapon.model.is_visible_in_tree(),"visible mounted pistol")
			check(not game._model_edit_available(true) and not game.tool_view.begin_attack(124),"pistol cannot swing tools")
			game.combat.weapon_addon.withdraw()
			check(not game.combat.mounted_weapon() and not weapon.is_visible_in_tree(),"pistol withdrawn")
		check(not game._model_edit_available(true) and not game.combat.can_use() and not game.tool_view.begin_attack(124),"no invisible weapon")
		game._equip_player_tool(1)
	else:
		check(not game.tool_view.begin_attack(123) and not game._model_edit_available(true) and not game.combat.can_use(),"reference cannot attack")
	check(avatar.body.name=="H01" and avatar.body.vertex_count==2485 and avatar.body.visible, "actual H01")
	check(avatar.view.current and not game.camera.current and avatar.view.fov==75, "lab lens")
	check(not ResourceLoader.has_cached("res://addons/addon_character_calibration/course.gd"), "no yard in world")
	avatar.player.last_motion=Vector3.ZERO
	for i in 18: game.player_view._physics_process(DT)
	game.player_view.update()
	check(avatar.body.parts.HandR.is_visible_in_tree() and avatar.body.parts.HandL.is_visible_in_tree(), "H01 hands")
	check(avatar.held_item==1 and avatar.held_visual.mesh==game.pickups.meshes[1] and avatar.body.gripping and avatar.held_visual.is_visible_in_tree(),"H01 starts with the selected pickaxe")
	for side in [-1,1]:
		var tag:="L" if side<0 else "R"
		var hand:MeshInstance3D=avatar.body.parts["Hand"+tag]
		if survivor:
			var forearm:Node3D=avatar.body.parts["Forearm"+tag]
			check(absf(forearm.position.distance_to(hand.position)-.26)<.002,"fitted forearm length "+tag)
			check(hand.mesh.get_meta("survivor_slot","")==("SlideL" if side<0 else "SlideR"),"packaged two-handed pickaxe "+tag)
		else:
			var expected:Vector3=avatar.view.transform*Vector3(.18*side,-.226,-.268)
			check(hand.position.distance_to(expected)<.002,"lab wrist target")
	avatar.command(KEY_V)
	game.player_view._physics_process(DT)
	game.player_view.update()
	check(not avatar.body.local_view and avatar.view.current, "H01 third person")
	check(avatar.held_visual.get_parent()==avatar.body.parts.HandR and avatar.held_visual.visible,"third person grip")
	avatar.command(KEY_V)
	avatar.command(KEY_F)
	avatar.command(KEY_E)
	for i in 18: game.player_view._physics_process(DT)
	check(avatar.body.reach==0 and is_equal_approx(avatar.eye_actual,1.65), "same lab controls")
	avatar.command(KEY_E)
	avatar.command(KEY_F)
	for i in 18: game.player_view._physics_process(DT)
	game.player_view.update()

func compare_in_place() -> void:
	var view=game.player_view
	var initial:String=view.selection.active
	var alternate:="lab" if initial=="original" else "original"
	var body:CharacterBody3D=game.player
	var camera:Camera3D=game.camera
	camera.rotation.y=0
	var inventory:PackedByteArray=game.player_hud.capture_snapshot()
	var progression:PackedByteArray=game.player_hud.progression.capture_storage_snapshot()
	var profiles:={initial:game.tool_view.attack_profile()}
	var reviewing:=not review_folder.is_empty() and DisplayServer.get_name()!="headless" and "--compare-fov" not in OS.get_cmdline_user_args()
	var both:bool=alternate in view.selection.installed
	var menu=game.session_menu
	var planned:Node=menu.pages["Addons"].get_node("PlannedDeprecations")
	check(planned.has_node("UseOriginal")==("original" in view.selection.installed),"show installed human view only")
	if not both:
		check(game.session_menu.view_picker==null or game.session_menu.view_picker.disabled,"only installed base selectable")
	var order:=[initial,alternate,initial] if both else [initial]
	var retired:WeakRef
	for i in order.size():
		var id:String=order[i]
		var old:=weakref(view.feel) as WeakRef
		if game.character_driver!=null:retired=weakref(game.character_driver)
		game.session_menu.set_open(true)
		game.session_menu.show_page("Addons" if i<2 else "Player")
		if both:
			var toggle:CheckButton=game.session_menu.view_toggles[0 if i<2 else 1]
			if i>0 and id=="original" and "--measure-addons" in OS.get_cmdline_user_args():
				menu.show_page("Addons")
				check(not menu.restore_original.disabled,"Original can be restored")
				menu.restore_original.pressed.emit()
			else:
				toggle.button_pressed=id=="lab"
			for peer in game.session_menu.view_toggles:check(peer.button_pressed==(id=="lab"),"toggle sync")
		if menu.restore_original!=null:check(menu.restore_original.disabled==(id=="original"),"Original state")
		check(view.selection.active==id,"select "+id)
		if id=="lab" and "--survivor" in OS.get_cmdline_user_args():
			menu.show_page("Player")
			var choice:CheckBox=menu.player_options.get_node("survivor")
			choice.button_pressed=true
			check(game.character_driver.body.human,"select survivor on lab mount")
		if i>0:check(old.get_ref()==null,"retired provider released")
		if reviewing and id=="lab" and i<2:
			if "--player-options" in OS.get_cmdline_user_args():game.session_menu.show_page("Player")
			elif "--measure-addons" in OS.get_cmdline_user_args():await measure_addons()
			await capture("player")
		if i==0:
			planned.get_node("PistolTrial").pressed.emit()
			check(menu.current_page=="Pistol trial" and view.selection.active==id,"pistol link leaves player alone")
		game.session_menu.set_open(false)
		game.app_focused=true
		game._sync_tool_visibility()
		view._clear_feel()
		if id=="lab":
			verify_lab()
		else:
			check(game.character_driver==null and body.get_script()==null and camera.current,"original native controller restored")
			check(retired==null or retired.get_ref()==null,"H01 released")
			check(game.tool_view.is_visible_in_tree() and game.tool_view.process_mode!=Node.PROCESS_MODE_DISABLED, "old rig restored")
			view.shot_feedback()
			view._step_feel(DT)
			check(game.tool_view.transform!=Transform3D.IDENTITY,"original firing feedback")
			view._clear_feel()
			view.set_enabled(true,false)
			check(view.active and game.tool_view.human.third_person,"original third person")
			view.set_enabled(false,false)
			check(camera.current,"original first person")
			check(game.tool_view.begin_attack(123),"restored pickaxe can start attack")
			game.tool_view.cancel_attack()
			game.tool_view.human._play(game.tool_view.human._motion_clip("Idle"),false,0)
			game.tool_view.human.animation_player.advance(.2)
		game.first_person_view.update()
		if reviewing and i<2:await capture("calibrated" if id=="lab" else id)
		check(game.player==body and game.camera==camera,"same character body and original camera")
		check(game.player_hud.capture_snapshot()==inventory and game.player_hud.progression.capture_storage_snapshot()==progression,"inventory and progression")
		# Each rig owns its own timing. Require a working profile on entry
		# and the identical profile on return to that provider.
		var profile:Dictionary=game.tool_view.attack_profile()
		if id=="original":check(profile==game.tool_view.human.swing_profile(),"legacy pickaxe profile")
		else:check(profile==game.character_driver.action_presenter().profile(1),"survivor pickaxe profile")
		check(not profile.is_empty() and profile==profiles.get(id,profile),"pickaxe profile "+id)
		profiles[id]=profile
		check(view.feel_toggle.visible==(id=="original"),"original controls")
	print("VIEW_SWITCH ",order)

# In-memory water volume using the same single-region record as water_bucket.
# Replacing the local reference for a synchronous sample keeps the restored
# lake store, worker jobs and persistence callbacks untouched.
func test_water(region:Vector3i) -> RefCounted:
	var catalog:PackedByteArray=ClassDB.instantiate("NativeLakeCatalog").encode([])
	var data:=PackedByteArray()
	data.resize(32+catalog.size()+6160)
	data.encode_u32(0,0x31575256)
	data.encode_u32(4,1)
	data.encode_u32(8,catalog.size())
	data.encode_u32(12,1)
	data.encode_u64(16,6*64*125000)
	for i in catalog.size():data[32+i]=catalog[i]
	var base:=32+catalog.size()
	data.encode_u64(base,(region.x<<24)|(region.y<<12)|region.z)
	data.encode_u32(base+8,1)
	for i in 512:
		data.encode_u16(base+18+12*i,500)
		if i%64<48:data.encode_u64(base+20+12*i,125000)
	var water:RefCounted=ClassDB.instantiate("NativeRegionalWater")
	check(water.restore_snapshot(data),"temporary native swim volume")
	return water

func world_abilities(avatar:Node) -> void:
	var actor:CharacterBody3D=game.player
	var origin:=actor.global_transform
	var speed:=actor.velocity
	var yaw:float=avatar.look_yaw
	var original_ladder:Node3D=game.world_catalog.ladder.collection
	check(actor.ladder_source==original_ladder,"H01 uses the world ladder collection")
	# Test a native placement without publishing any changes to the restored slot.
	var batch:Node3D=ClassDB.instantiate("NativeStaticBatch")
	root.add_child(batch)
	check(batch.configure_asset("architecture/wooden_ladder/v1",load("res://addons/structures/prefabs/ladder_model.tres")),"ladder asset")
	check(batch.configure_collision(AABB(Vector3(-.45,0,-.06),Vector3(.9,3.6,.12)),64,128,8),"ladder proxy")
	actor.ladder_source=batch
	var ids:=PackedInt64Array([1])
	var base:=actor.global_position+Vector3.UP*10
	var row:=PackedFloat32Array([1,0,0,base.x,0,1,0,base.y,0,0,1,base.z])
	check(batch.upsert_instances(ids,row),"temporary ladder in restored world")
	batch.set_collision_focus(base)
	for i in 12:await physics_frame
	avatar.look_yaw=0.0
	actor.reset_at(base+Vector3(0,.1,.54),0)
	for i in 28:
		await physics_frame
		avatar.simulate(DT,Vector3.FORWARD,false,false)
	avatar.sample(DT)
	print("H01_WORLD_LADDER ",actor.position-base," climb=",actor.climbing)
	check(actor.climbing and actor.global_position.y>base.y+.9 and not avatar.held_visual.visible,"live ladder and automatic stow")
	check(batch.remove_instances(ids),"remove temporary ladder")
	for i in 3:await physics_frame
	avatar.simulate(DT,Vector3.ZERO,false,false)
	check(not actor.climbing,"removed proxy releases climber")
	actor.ladder_source=original_ladder
	batch.free()
	var region:=Vector3i((base/4).floor())
	var lakes:Node=game.lakes
	var sample_lake:Node=game.Lakes.new()
	sample_lake.water=test_water(region)
	actor.reset_at(Vector3(region)*4+Vector3(2,.8,2),0)
	game.lakes=sample_lake
	var depth:float=game._player_water_depth()
	for i in 12:avatar.simulate(DT,Vector3.FORWARD,false,false)
	game.lakes=lakes
	sample_lake.free()
	avatar.sample(DT)
	print("H01_WORLD_SWIM depth=",depth," speed=",actor.velocity)
	check(depth>.5 and actor.swimming and actor.velocity.z< -1.5 and actor.velocity.y>0 and not avatar.held_visual.visible,"native water, buoyancy and stow")
	actor.reset_at(origin.origin-Vector3.UP*actor.margin,yaw)
	actor.global_transform=origin
	actor.velocity=speed
	avatar.look_yaw=yaw
	avatar.reset_pose()
	avatar.sample(DT)
	check(avatar.held_item==1 and avatar.held_visual.visible,"back on land with same tool")
	game.tool_view.equip(102)
	check(avatar.held_item==102 and avatar.held_visual.mesh==game.pickups.meshes[102],"resource mesh in hand")
	game.tool_view.equip(411)
	check(avatar.held_item==411 and avatar.held_visual.mesh==game.pickups.meshes[401],"filled bucket uses the world bucket")
	game.tool_view.equip(701)
	check(avatar.held_item==701 and avatar.held_visual.mesh!=null,"packed fallback")
	game.tool_view.equip(0)
	check(not avatar.held_visual.visible and not avatar.body.gripping,"empty slot clears grip")
	game.tool_view.equip(1)

func live_motion() -> void:
	var view=game.player_view
	if "lab" not in view.selection.installed:return
	check(view.switch_view("lab")==OK,"motor trial")
	var avatar=game.character_driver
	if avatar==null:return
	# Resume the actual terrain and character after the frozen render comparison.
	if "--abilities" in OS.get_cmdline_user_args():await world_abilities(avatar)
	game.process_mode=Node.PROCESS_MODE_INHERIT
	for i in 90:
		await physics_frame
		game.app_focused=true
		if avatar.player.supported:break
	var body:CharacterBody3D=game.player
	var start:=body.global_position
	print("LAB_FLOOR ",start," supported=",avatar.player.supported," blocked=",game.structure_motion_blocked)
	check(avatar.player.supported,"standing on actual terrain")
	var foreground=game.first_person_view
	check(not game.tool_view.visible and avatar.view.current and not foreground.meshes.active,"live lab owns rendering")
	if avatar.body.human:
		check(foreground.parts!=null and foreground.parts.source==avatar,"foreground follows mounted survivor")
	avatar.command(KEY_SPACE)
	await physics_frame
	check(avatar.player.jump_kind==1 and body.velocity.y>0 and body.global_position.y>start.y,"standalone jump in world physics")
	for i in 90:
		await physics_frame
		if avatar.player.supported:break
	check(avatar.player.supported,"lab lands")
	if "original" in view.selection.installed:
		var driver:=preload("res://addons/player_runtime/player_driver.gd").new()
		var owner:=RefCounted.new()
		var bound:bool=driver.bind(game,owner)
		check(bound and game.character_driver==null and game.player.get_script()==null,"network driver suspends local motor")
		if bound:
			if view.network_character!=null:
				var retained:Node3D=view.network_character
				var feet:Transform3D=body.global_transform
				var lens:Transform3D=game.camera.transform
				check(view.selection.active=="lab" and retained==avatar and retained.player==null,"network retains the selected survivor without a motor")
				for frame in 24:check(view.show_prediction(DT,true),"replicated survivor")
				check(feet==body.global_transform and lens==game.camera.transform and game.camera.current,"passive presentation preserves native pose and eye")
				check(game.tool_view.presenter==retained.action_presenter() and retained.held_item==1 and retained.action_presenter().available(),"replica reuses live hands and pickaxe")
				var identity:int=retained.body.get_instance_id()
				for firearm in [9,7,8]:
					game._equip_player_tool(firearm)
					for tick in 105:view.show_prediction(DT,true)
					var channel:Node=game.combat.weapon_view()
					check(channel==retained.firearm and channel.current==firearm and channel.visible,"session weapon clock "+str(firearm))
					check(retained.visible and game.tool_view.presenter==retained.action_presenter() and retained.body.get_instance_id()==identity,"same survivor")
					check(channel.rifle_action("HipFire"),"confirmed shot")
					for tick in 36:view.show_prediction(DT,true)
					check(channel.rifle_action("Reload"),"reload")
					view.show_prediction(DT,true)
					channel.cancel_rifle_reload()
					check(channel.action_remaining==0. and lens==game.camera.transform and feet==body.global_transform,"cancel leaves physics and camera untouched")
				game._equip_player_tool(1)
				for tick in 64:view.show_prediction(DT,true)
				check(retained.visible and retained.held_item==1 and not retained.firearm.visible,"network restores tool after holster")
				check(view.switch_view("original")==ERR_BUSY,"no duplicate motor while network driver owns movement")
			else:
				check(view.selection.active=="original" and view.switch_view("lab")==ERR_BUSY,"no duplicate legacy motor while network driver owns movement")
			driver.close()
			check(game.character_driver!=null and view.selection.active=="lab","return to local lab base")
		check(view.switch_view("original")==OK and body.get_script()==null,"return after jumping")
		await process_frame
		await process_frame
		check(game.camera.current and game.tool_view.is_visible_in_tree() and game.tool_view.can_process(),"live original camera and tool restored")

func compare_fov() -> void:
	var view=game.player_view
	var menu=game.session_menu
	var reviewing:=not review_folder.is_empty() and DisplayServer.get_name()!="headless"
	var initial:String=view.selection.active
	var wheel:=InputEventMouseButton.new()
	wheel.button_index=MOUSE_BUTTON_WHEEL_UP
	wheel.pressed=true
	for id in ["original","lab"]:
		if id not in view.selection.installed:continue
		check(view.switch_view(id)==OK, "switch for FOV replay")
		game._sync_tool_visibility()
		view._clear_feel()
		game.first_person_view.update()
		var camera:Camera3D=game.camera if id=="original" else game.character_driver.view
		var saved:=camera.fov
		for locked in [false,true]:
			if locked:
				check(view.set_fov_lock(true,61)==OK and camera.fov==61.0,"apply 61° lens")
			print("VIEW_FOV ",id," ",camera.fov)
			measure(view)
			if DisplayServer.get_name()!="headless":await render_samples(view)
			if locked:
				check(camera.fov==61.0,"hold FOV through motion and shots")
				if reviewing:await capture("original" if id=="original" else "calibrated")
			view._clear_feel()
		if id=="lab":
			check(not view.consume(wheel) and camera.fov==61.0,"world retains wheel while locked")
			game.character_driver.adjust(1,-1)
			game.character_driver.command(KEY_F)
			check(game.character_driver.vertical_fov==saved,"lab settings retain unlocked lens")
			game.character_driver.command(KEY_F)
		else:
			view.shot_feedback()
			view._step_feel(DT)
			check(camera.fov==61.0 and game.tool_view.transform!=Transform3D.IDENTITY,"fixed lens retains weapon kick")
			view._clear_feel()
			view.set_enabled(true,false)
			check(view.third_camera.fov==61.0,"fixed third-person lens")
			view.set_enabled(false,false)
		check(view.set_fov_lock(false,61)==OK and camera.fov==saved,"restore player lens")
		if id=="lab":
			check(not view.consume(wheel) and camera.fov==saved,"world retains wheel while unlocked")
			game.character_driver.adjust(1,-1)
			check(view.default_fov()==saved,"wheel cannot replace the lab scene default")
			view.set_fov_lock(true,view.default_fov())
			check(camera.fov==saved,"choose the scene default over the personal lens")
			view.set_fov_lock(false,61)
			check(camera.fov==saved-1,"unlock restores the personal lens")
			game.character_driver.adjust(1,1)
	check(view.switch_view(initial)==OK,"restore player after FOV replay")
	menu.set_open(true)
	menu.show_page("Graphics")
	check(menu.fov_toggle is CheckBox,"FOV lock uses a checkbox")
	check(not menu.fov_toggle.button_pressed and not menu.fov_value.editable and "75°" in menu.fov_note.text,"show current lens when off")
	menu.fov_toggle.button_pressed=true
	check(menu.fov_value.editable and view.current_fov()==61.0,"Graphics enables default lock")
	menu.fov_value.value=67
	for id in view.selection.installed:
		check(view.switch_view(id)==OK and view.current_fov()==67.0,"carry custom lens to "+id)
		check(view.selection.LABELS[id] in menu.fov_note.text and menu.fov_reset.text=="Reset to 75°","show active default for "+id)
		menu.fov_reset.pressed.emit()
		check(view.current_fov()==75.0 and menu.fov_value.value==75 and menu.fov_toggle.button_pressed,"reset to player default for "+id)
		menu.fov_value.value=67
	menu.fov_value.value=61
	if reviewing:await capture("player")
	menu.fov_toggle.button_pressed=false
	check(view.current_fov()==75.0 and not menu.fov_value.editable,"Graphics restores addon lens")
	check(view.switch_view(initial)==OK and view.current_fov()==75.0,"original choices survive switching")
	menu.set_open(false)
	game.app_focused=true

func run() -> void:
	var slot := ""
	var folder := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--compare-slot="): slot = arg.trim_prefix("--compare-slot=")
		if arg.begins_with("--check-evidence-dir="):folder=arg.trim_prefix("--check-evidence-dir=")
	if "--view-review" in OS.get_cmdline_user_args():review_folder=folder
	var source := "user://worlds/" + slot + ".trw"
	if not slot.is_valid_identifier() or not FileAccess.file_exists(source):
		printerr("Provide an existing --compare-slot=<name> for read-only inspection")
		quit(1)
		return
	var identity := FileAccess.get_sha256(source)
	if "--continue-last" in OS.get_cmdline_user_args():
		game=await resume_saved_world(folder,slot)
	else:
		Options.set_arguments(PackedStringArray(["--world-slot=" + slot, "--snapshot-readonly", "--temporary",
			"--no-derived-cache", "--ground-cover", "--gameplay-construction", "--actors", "--vehicle-fleet"]), true)
		game = load("res://demo/world.tscn").instantiate()
	if game == null or game.get("player_view") == null:
		printerr("World view did not initialize")
		quit(1)
		return
	if not game.is_inside_tree():
		game.temporary_world = true
		root.add_child(game)
	game.background_fps = 60
	var deadline := Time.get_ticks_msec() + 100000
	while (game.loading_active or game.needs_floor_spawn) and game.terrain.latest_error.is_empty() and Time.get_ticks_msec() < deadline:
		await process_frame
	check(game.terrain.latest_error.is_empty() and not game.loading_active and not game.needs_floor_spawn, "saved world ready")
	if not failures:
		game.player_view.entry.finish()
		game.session_menu.set_open(false)
		game.app_focused = true
		game.player.disable_mode=CollisionObject3D.DISABLE_MODE_KEEP_ACTIVE
		game.process_mode = Node.PROCESS_MODE_DISABLED
		game.player_view.set_enabled(false, false)
		game.fly = false
		var pose: PackedByteArray = game._capture_player_pose()
		var inventory: PackedByteArray = game.player_hud.capture_snapshot()
		print("VIEW_SOURCE ", identity, " pose=", hash(pose), " inventory=", hash(inventory), " held=", game.equipped_tool)
		game.tool_view.equip(1)
		game.tool_view.human.animation_player.advance(.2)
		var profile: Dictionary = game.tool_view.attack_profile()
		check(not profile.is_empty(), "R11 pickaxe profile")
		print("VIEW_ACTIVE ", game.player_view.selection.active)
		if "--player-world" in OS.get_cmdline_user_args():
			check(game.player_view.selection.active=="lab" and game.character_driver!=null and game.character_driver.body.human,"fresh world survivor")
		if game.character_driver!=null and "--survivor" in OS.get_cmdline_user_args():
			check(game.character_driver.change_model(true),"survivor before replay")
		if "--motion-cost" in OS.get_cmdline_user_args():
			# Reverse the order on the same frozen scene to expose warmup
			# and changes in GPU clocks across a long series of draws.
			var rounds:=8 if DisplayServer.get_name()=="headless" else 2
			if "--paired-draws" in OS.get_cmdline_user_args() and DisplayServer.get_name()!="headless":
				# Compare adjacent groups of the same frames. Each variant
				# runs a whole stroke so every sample follows the real clock.
				for item:int in [0,1,2,5,3,4,6]:
					for start in range(0,126,21):
						for k in rounds:
							await replay_first_person(true,k==0,k,item,start)
							await replay_first_person(true,k==1,k,item,start)
			else:
				for k in rounds:
					await replay_first_person(true,k%2==0,k)
					await replay_first_person(true,k%2==1,k)
		elif "--compare-fov" in OS.get_cmdline_user_args():
			await compare_fov()
		else:
			await replay_first_person(false)
			measure(game.player_view)
			if DisplayServer.get_name() != "headless": await render_samples(game.player_view)
		await compare_in_place()
		check(pose == game._capture_player_pose() and inventory == game.player_hud.capture_snapshot(), "pose and inventory stable")
		check(profile == game.tool_view.attack_profile(), "attack profile stable")
		await live_motion()
	game.shutdown_requested = true
	await game.terrain.shutdown_after_edits()
	game.free()
	await process_frame
	check(identity == FileAccess.get_sha256(source), "save unchanged")
	print("VIEW_COMPARE failures=", failures)
	quit(1 if failures else 0)
