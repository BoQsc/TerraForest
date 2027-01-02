# SPDX-License-Identifier: 0BSD
extends SceneTree
const Supplies=preload("res://addons/player_runtime/held_supplies.gd")
const Selection = preload("res://addons/player_runtime/view_selection.gd")
var failures := 0

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL ", label)

func _initialize() -> void:
	run.call_deferred()

func check_continuation(id:String, path:String) -> void:
	# Use the actual host's local startup route with an isolated preference
	# file. The temporary test process never reads the user's model settings.
	var host=load("res://addons/player_runtime/player_view.gd").new()
	host.settings_path=path
	var launch=load("res://demo/world_launch.gd")
	# The browser only needs an existence marker to resolve a slot. Keep it
	# in the check receipt, never in the save directory. No world is opened.
	var folder:=path.get_base_dir()
	var marker:=FileAccess.open(folder.path_join("selection_test.trw"),FileAccess.WRITE)
	marker.close()
	var result:Dictionary=launch.command("selection_test",false,launch.INTEGRATED_PRESET,1703,true,folder)
	check(result.ok,"Last World builds the saved-slot command")
	if not result.ok:
		host.free()
		return
	var arguments:PackedStringArray=result.args
	var session:=arguments.slice(arguments.find("--")+1)
	check("--temporary" not in session and "--snapshot-readonly" not in session,"ordinary local session")
	var ready:bool=host.select_initial(session,false)
	check(ready and host.selection.active==id and host.selection.settings_path==path,"Last World restores "+id)
	if ready:
		check((host.feel.character_scene!=null)==(id=="lab"),"Last World provider "+id)
	if ready and id=="lab":
		var player:=CharacterBody3D.new()
		var collision:=CollisionShape3D.new()
		collision.shape=CapsuleShape3D.new()
		player.add_child(collision)
		root.add_child(player)
		var lab=host.feel.character_scene.instantiate()
		lab.mount(player,false,15)
		lab.reset_pose()
		check(lab.body.human and lab.study_hands!=null and lab.action_presenter()!=null,"human with 05B and gestures on first mount")
		check(lab.body.survivor_library==lab.body.CURRENT,"packaged survivor without authoring output")
		check_first_person(lab)
		check(lab.change_model(false) and not lab.body.human and not lab.action_presenter().available(),"switch to H01")
		check(lab.change_model(true) and lab.action_presenter().available(),"restore survivor actions")
		lab.unmount()
		player.free()
	host.free()

# Authored checkpoints in sixtieths of a second. Neither the reported
# profile nor the presenter's own tables supply the expected values.
func check_first_person(lab:Node)->void:
	const DT:=1./60.
	var actions=lab.action_presenter()
	var tool=load("res://addons/player_runtime/tool_view.gd").new()
	root.add_child(tool)
	tool.process_mode=Node.PROCESS_MODE_DISABLED
	tool.bind_presenter(actions)
	tool.equipped.connect(func(item:int):Supplies.carry(lab,actions,item,null))
	var before:=failures
	var contacts:=[0,0,0]
	var rushes:Array[Vector2i]=[]
	tool.pick_rush.connect(func(serial:int):rushes.append(Vector2i(serial,contacts[2])))
	var mark:=func(serial:int):
		check(tool.contact_ready(serial),"contact at the rendered pose")
		contacts[0]+=1
		contacts[1]=contacts[2]
		if serial==5:actions.impact(serial,"terrain","stone")
		elif serial==1:actions.impact(serial,"block","stone")
		elif serial==2:actions.impact(serial,"tree","wood")
	tool.attack_contact.connect(mark)
	var original_near:float=lab.view.near
	for spec:Vector3i in [Vector3i(1,38,84),Vector3i(2,40,90),Vector3i(5,36,120),
			Vector3i(0,14,36),Vector3i(3,28,60),Vector3i(4,6,17),Vector3i(6,26,66)]:
		var item:=spec.x
		var label:="Last World item "+str(item)
		tool.equip(item)
		for i in 48:
			lab.sample(DT)
			lab.present(1.,DT)
		var l:MeshInstance3D=lab.body.parts.HandL
		var r:MeshInstance3D=lab.body.parts.HandR
		var paired:=item in [1,2,5]
		if paired:
			check(l.mesh.get_meta("survivor_slot","")=="SlideL" and r.mesh.get_meta("survivor_slot","")=="SlideR",label+" both gripping")
		else:
			check(l.mesh.get_meta("survivor_slot","")=="RelaxedL" and lab.view.near==original_near,label+" restores support and lens")
		var rest:=l.position
		var lead:=r.position
		var travel:=0.
		var swing:=0.
		var release:=0
		var feed:=0.
		contacts.fill(0)
		check(tool.begin_attack(item if item else 10),label+" starts")
		for i in range(1,spec.z+2):
			contacts[2]=i
			lab.sample(DT)
			lab.present(1.,DT)
			if not actions.active and not release:release=i
			travel=maxf(travel,l.position.distance_to(rest))
			swing=maxf(swing,r.position.distance_to(lead))
			if paired and l.mesh.get_blend_shape_count():feed=maxf(feed,l.get_blend_shape_value(0))
			if paired and i in [1,spec.y/2,spec.y,spec.y+6]:check_arm_fit(lab,label)
		check(contacts[0]==1 and contacts[1]==spec.y,label+" one contact at "+str(spec.y))
		check(release==spec.z and not actions.active and not tool.attack_identity,label+" recovery at "+str(spec.z))
		# The generic one-handed swing has the same contact time for
		# hammer, assembly and torch, but a much shorter wrist path.
		var minimum:float=[.20,.32,.30,.18,.10,.14,.165][item]
		check(swing>minimum,label+" working hand moves "+str(swing))
		if paired:check(travel>.06 and feed>.25,label+" sliding support moves and flexes")
		check(lab.view.h_offset==0. and lab.view.v_offset==0.,label+" optical recovery")
		actions.cancel()
	# A held action can cross the contact boundary between two draws.
	# The current surface, not the pre-swing aim, owns the follow-through.
	for option:Vector3i in [Vector3i(2,27,0),Vector3i(5,23,1),Vector3i(0,19,0)]:
		var item:=option.x
		lab.two_handed_axe=false
		lab.open_palm_strike=true
		tool.equip(item)
		for i in 45:
			lab.sample(DT)
			lab.present(1.,DT)
		if item==5:actions.preview_dig(false)
		var timing:Dictionary=tool.attack_profile()
		check(ceili(timing.contact*60.-.00001)==option.y,"alternate approach "+str(item))
		contacts.fill(0)
		check(tool.begin_attack(item if item else 10),"alternate strike "+str(item))
		lab.present(1.,timing.contact-.002)
		check(not contacts[0],"no early contact")
		lab.present(1.,.017)
		check(contacts[0]==1 and actions.active,"one split-frame contact")
		if option.z:
			check(actions.pair.response==actions.Motion.Contact.SOIL and is_equal_approx(actions.motion.duration,107./60.),"thrust picks up soil without another strike")
		lab.present(1.,2.)
		check(not actions.active and contacts[0]==1,"finish after one contact")
		actions.cancel()
	lab.two_handed_axe=true
	lab.open_palm_strike=false
	tool.equip(1)
	for i in 24:
		lab.sample(DT)
		lab.present(1.,DT)
	contacts.fill(0)
	check(tool.begin_attack(1),"pickaxe before cancellation")
	lab.present(1.,.42)
	tool.cancel_attack()
	check(rushes==[Vector2i(1,30)],"one pick rush eight ticks before contact, none on other tools or early cancellation")
	check(not tool.attack_identity and not actions.active and actions.pair==null and not contacts[0] and lab.view.near==original_near,"cancel frees both wrists before contact")
	tool.attack_contact.disconnect(mark)
	check_shovel(lab,tool)
	tool.equip(0)
	tool.bind_presenter(null,false)
	tool.free()
	if failures==before:print("PASS Last World Survivor first-person contacts, support grip and recovery")

func check_shovel(lab:Node,tool:Node)->void:
	var actions=lab.action_presenter()
	tool.equip(5)
	for i in 45:
		lab.sample(1./60.)
		lab.present(1.,1./60.)
	var blade:MeshInstance3D=lab.held_visual
	var earth:=blade.get_node_or_null("ShovelLoad") as MultiMeshInstance3D
	var spill:=lab.get_node_or_null("ShovelSpill") as MultiMeshInstance3D
	check(earth!=null and spill!=null,"shovel prepares reusable load and clods")
	if not earth or not spill:return
	for serial in range(51,56):
		actions.preview_dig(serial!=53)
		check(tool.begin_attack(serial),"start shovel "+str(serial))
		lab.present(1.,actions.motion.contact+.01)
		check(not earth.visible and not spill.visible,"preview and contact alone leave the blade empty")
		actions.impact(serial-1,"terrain","stone")
		if serial==52:actions.impact(serial,"zombie","other")
		elif serial>=53:actions.impact(serial,"terrain","stone")
		lab.present(1.,.34)
		if serial<=52:
			check(not earth.visible and not spill.visible,"miss, stale contact and melee stay clean")
			lab.present(1.,2.)
			continue
		check(earth.is_visible_in_tree() and earth.get_parent()==blade and not spill.visible,"confirmed soil rides the moving blade")
		if serial==55:
			tool.cancel_attack()
			check(not earth.visible and not spill.visible,"cancel clears a lifted load")
			break
		lab.present(1.,.50)
		check(earth.visible and not spill.visible,"no gap before wrist roll")
		lab.present(1.,.04)
		var origin:=spill.global_position
		check(not earth.visible and spill.visible and spill.multimesh.visible_instance_count>0
			and origin.distance_to(blade.to_global(Vector3(.027,.143,0)))<.002,"release from the displayed blade")
		lab.look_yaw+=.36
		lab.sample(1./60.)
		lab.present(1.,.15)
		# The headless renderer does not retain per-instance transforms.
		# Verify the batch here and inspect individual clods in the live replay.
		check(spill.visible and spill.global_position.is_equal_approx(origin),"turning leaves released soil in world space")
		lab.present(1.,1.)
		check(not actions.active and not spill.visible and not earth.visible,"recovery clears debris")
	check(blade.get_node("ShovelLoad")==earth and lab.get_node("ShovelSpill")==spill,"repeat reuses both renderers")
	lab.third=true
	for i in 4:
		lab.sample(1./60.)
		lab.present(1.,1./60.)
	check(tool.begin_attack(56),"third-person shovel")
	lab.present(1.,.57)
	check(tool.contact_ready(56) and not earth.visible,"third person keeps its contact mark")
	actions.impact(56,"terrain","stone")
	lab.present(1.,.35)
	check(earth.is_visible_in_tree() and actions.pair.full_body,"third person lifts the same bowl")
	lab.present(1.,.24)
	check(not earth.visible and spill.visible,"third person spills at its own wrist roll")
	lab.third=false
	lab.sample(1./60.)
	lab.present(1.,1./60.)
	check(not actions.active and not spill.visible and not earth.visible,"camera cut cancels airborne debris")

# Fit the same sample again with the yard's general linkage. This checks
# the accelerated solver, including both sleeve and wrist shader rotations.
func check_arm_fit(lab:Node,label:String)->void:
	var body=lab.body
	var stroke=body.shaft_motion
	if not stroke:
		check(false,label+" missing shaft motion")
		return
	var poses:={}
	var joints:={}
	for part in ["UpperArmL","UpperArmR","ForearmL","ForearmR","HandL","HandR"]:
		var node:MeshInstance3D=body.parts[part]
		poses[node]=node.transform
		if node.mesh:
			joints[node]=[node.get_instance_shader_parameter(&"joint_turn"),node.get_instance_shader_parameter(&"joint_end")]
	body.shaft_motion=null
	body.solve_hands(body.arm_state,lab.view.transform,body.parts.Pelvis.position,body.parts.Head.position,false,stroke)
	body.fit_skin(stroke.twist)
	body.shaft_motion=stroke
	for node in poses:
		var expected:Transform3D=poses[node]
		check(expected.origin.distance_to(node.position)<.0001 and expected.basis.get_rotation_quaternion().angle_to(
			node.basis.get_rotation_quaternion())<.002,label+" arm fit "+node.name)
		if not joints.has(node):continue
		for k in 2:
			var current=node.get_instance_shader_parameter(&"joint_turn" if k==0 else &"joint_end")
			var shown=joints[node][k]
			if current is Vector4 and shown is Vector4:
				check(absf(current.dot(shown))>.9999,label+" skin fit "+node.name)

func solid(at:Vector3, size:Vector3)->StaticBody3D:
	var body:=StaticBody3D.new()
	var collider:=CollisionShape3D.new()
	var shape:=BoxShape3D.new()
	shape.size=size
	collider.shape=shape
	body.position=at
	body.add_child(collider)
	root.add_child(body)
	return body

func raised_entry(player:CharacterBody3D,hz:int,meter:Object,enabled:bool)->void:
	var ticks:=0
	var passed:=0
	var highest:=0.
	var mem:=OS.get_static_memory_usage()
	var objects:=Performance.get_monitor(Performance.OBJECT_COUNT)
	var before:PackedInt64Array=meter.thread_work()
	for mode in ["walk","crouch","sprint"]:
		var speed:=2.6 if mode=="crouch" else (9.9 if mode=="sprint" else 5.5)
		var count:=0
		var peak:=0.
		for phase in 64:
			var dist:float=.345+phase*(speed/hz)/64.
			player.reset_at(Vector3(10.5,-.123,7.+dist),0)
			var frames:=8+ceili((dist+.5)*hz/speed)
			ticks+=frames
			for t in frames:
				player.simulate(1./hz,Vector3.FORWARD if t>=8 else Vector3.ZERO,mode=="sprint",false,mode=="crouch")
				peak=maxf(peak,player.delta_y)
			count+=int(player.position.y>.22 and player.position.z<6.95 and player.supported)
		if enabled:
			check(count==64 and peak<=.301,"exposed bottom stair %s %d"%[mode,hz])
		passed+=count
		highest=maxf(highest,peak)
	var after:PackedInt64Array=meter.thread_work()
	print("RAISED ",hz," enabled=",enabled," pass=",passed," ticks=",ticks," rise=",highest,
		" cycles=",after[0]-before[0]," cpu=",after[1]-before[1]," net=",Performance.get_monitor(Performance.OBJECT_COUNT)-objects,
		" bytes=",OS.get_static_memory_usage()-mem," peak=",OS.get_static_memory_peak_usage())

func check_entry(scene:PackedScene)->void:
	var player:=CharacterBody3D.new()
	var native:Object=ClassDB.instantiate("NativePlayerMovement")
	native.configure_body(player)
	player.collision_mask=15
	root.add_child(player)
	var lab=scene.instantiate()
	lab.mount(player,false,15)
	check(player.native==null,"mounted lab owns the world capsule")
	var world:Node=ClassDB.instantiate("NativeBlockWorld")
	root.add_child(world)
	world.set_collision_radius(48)
	var cells:PackedInt32Array=load("res://addons/structures/prefabs/brick_cottage.tres").get_records()
	# A flight set above grade, with no slab underneath to hide the first rise.
	cells.append_array(PackedInt32Array([10,0,6,world.encode_block(3,2,2,2)]))
	world.set_cells(cells)
	world.flush_bakes()
	var host=load("res://addons/player_runtime/player_view.gd")
	lab.configure_stair_entry(host._stair_entry.bind(world))
	var ground:=solid(Vector3(0,-.5,2),Vector3(26,1,24))
	var rate:=Engine.physics_ticks_per_second
	Engine.physics_ticks_per_second=60
	var meter:Object=ClassDB.instantiate("NativeResourceUsage")
	# Aim across the middle of the first edge, varying the phase at which
	# the capsule reaches it. A straight walk alone misses side contacts.
	for offset in [0.,-.045]:
		ground.position=Vector3(0,offset-.5,2)
		for i in 3:await physics_frame
		for deg in [0,30,45,-45,60]:
			var dir:=Vector3.FORWARD.rotated(Vector3.UP,deg_to_rad(deg))
			var passed:=0
			var finish:=Vector3.ZERO
			var ticks:=ceili(1.38*60./(-dir.z*5.5))+6
			var moving:=0
			var start:PackedInt64Array=meter.thread_work()
			var mem:=OS.get_static_memory_usage()
			var objects:=Performance.get_monitor(Performance.OBJECT_COUNT)
			for run in 40:
				var distance:=.96+.01*(run%10)
				player.reset_at(Vector3(.5+distance*dir.x/dir.z,offset+.015,7.+distance),0)
				for t in ticks:
					player.simulate(1./60.,dir if t>=6 else Vector3.ZERO,false,false,false)
					moving+=int(player.tread)
				finish=player.position
				passed+=int(finish.y>.21 and finish.z<6.9 and player.supported)
			var end:PackedInt64Array=meter.thread_work()
			print("ENTRY ",offset," ",deg," pass=",passed," end=",finish," ticks=",ticks*40," treads=",moving,
				" cycles=",end[0]-start[0]," cpu=",end[1]-start[1]," net=",Performance.get_monitor(Performance.OBJECT_COUNT)-objects,
				" bytes=",OS.get_static_memory_usage()-mem," peak=",OS.get_static_memory_peak_usage())
			check(passed==40,"enter first tread at %d degrees from %.3f m"%[deg,offset])
	# Tilt the approach around the foot of the stairs, as on a graded lot.
	for grade in [-3.,3.]:
		ground.rotation.x=deg_to_rad(grade)
		ground.position=Vector3(0,0,7)-ground.basis.y*.5
		for i in 2:await physics_frame
		player.reset_at(Vector3(1.5,.08,8.),0)
		for tick in 35:
			player.simulate(1./60.,Vector3(-1,0,-1).normalized() if tick>=12 else Vector3.ZERO,false,false,false)
		check(player.position.y>.21 and player.position.z<6.9 and player.supported,"enter from %.1f degree grade"%grade)
	ground.rotation.x=0.
	ground.position=Vector3(0,-.5,2)
	var high:=solid(Vector3(8,.16,5),Vector3(4,.32,2))
	var step:=solid(Vector3(-8,.125,5),Vector3(4,.25,2))
	var ceiling:=solid(Vector3(-8,2.05,5.5),Vector3(4,.2,3))
	for hz in [60,120]:
		Engine.physics_ticks_per_second=hz
		await process_frame
		for i in 2:await physics_frame
		check(is_equal_approx(player.get_physics_process_delta_time(),1./hz),"matching sweep and slide timestep")
		for x in [8.,-8.]:
			player.reset_at(Vector3(x,.015,7.),0)
			for tick in hz/2:
				await physics_frame
				player.simulate(1./hz,Vector3(-1,0,-1).normalized() if tick>=6 else Vector3.ZERO,false,false,false)
			print("GUARD ",hz," x=",x," end=",player.position)
			check(player.position.z>6. and player.position.y<.05,"oblique 32 cm step or ceiling blocks passage")
		for mode in ["walk","crouch","sprint"]:
			var speed:=2.6 if mode=="crouch" else (9.9 if mode=="sprint" else 5.5)
			player.reset_at(Vector3(1.5,.015,8.),0)
			for tick in 6+ceili(1.9*hz/speed):
				await physics_frame
				player.simulate(1./hz,Vector3(-1,0,-1).normalized() if tick>=6 else Vector3.ZERO,mode=="sprint",false,mode=="crouch")
			print("MODE ",hz," ",mode," end=",player.position)
			check(player.position.y>.21 and player.position.z<6.9 and player.supported,"diagonal entry %s %d"%[mode,hz])
		ground.position.y=-.638
		for i in 2:await physics_frame
		lab.configure_stair_entry(Callable())
		raised_entry(player,hz,meter,false)
		lab.configure_stair_entry(host._stair_entry.bind(world))
		raised_entry(player,hz,meter,true)
		ground.position.y=-.67
		for i in 2:await physics_frame
		player.reset_at(Vector3(10.5,-.155,8.),0)
		for t in hz/2:
			player.simulate(1./hz,Vector3.FORWARD if t>=8 else Vector3.ZERO,false,false,false)
		check(player.position.z>7. and player.position.y<-.15,"42 cm exposed stair blocks passage")
		ground.position.y=-.5
	Engine.physics_ticks_per_second=rate
	ceiling.free()
	step.free()
	high.free()
	lab.unmount()
	player.free()
	world.free()
	ground.free()

func run() -> void:
	var folder := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--check-evidence-dir="): folder = arg.trim_prefix("--check-evidence-dir=")
	if folder.is_empty():
		quit(1)
		return
	var path := folder.path_join("view-test.cfg")
	var selection := Selection.new()
	var args := PackedStringArray()
	var provider := selection.open(args, path)
	check(not selection.fov_locked and selection.fixed_fov == 61, "61 degree lock is optional")
	print("VIEW_INSTALLED ", selection.installed, " selected=", selection.active)
	check(load("res://demo/world.gd").can_instantiate(), "world compiles independently")
	if not "lab" in selection.installed:
		check(provider == null and not selection.message.is_empty(), "controlled missing provider")
	else:
		check(provider != null and selection.active == selection.installed[0], "default priority")
		if selection.installed.size() == 2:
			check(selection.active == "lab" and provider.character_scene!=null, "survivor default")
			check(not ResourceLoader.has_cached(Selection.PATHS.original), "unselected adapter stays unloaded")
		check_continuation("lab",path)
		var config := ConfigFile.new()
		config.set_value("camera", "third_person", true)
		config.set_value("camera", "player_view", "retired")
		check(config.save(path) == OK, "seed isolated preference")
		check(selection.open(args, path) != null and selection.active=="lab" and not selection.message.is_empty(), "unknown choice uses Survivor with warning")
		check(selection.set_fov_lock(true, 64) == OK, "save graphics preference")
		selection.open(args, path)
		check(selection.fov_locked and selection.fixed_fov == 64, "reload graphics preference")
		check(config.load(path) == OK and config.get_value("camera","third_person") == true and
			config.get_value("camera","player_view") == "retired", "FOV leaves camera and view choices intact")
		for id in selection.installed:
			check(selection.save(id) == OK, "save " + id)
			var reopened := Selection.new()
			check(reopened.open(args, path) != null and reopened.active == id, "reopen " + id)
			var continued:=Selection.new()
			check(continued.open(PackedStringArray(["--continue-last"]),path)!=null and continued.active==id,"continue flag preserves view")
			check_continuation(id,path)
			check(config.load(path) == OK and config.get_value("camera", "third_person") == true, "retain other preferences")
			var before := FileAccess.get_sha256(path)
			provider = selection.open(PackedStringArray(["--player-view=" + id]), path)
			check(selection.active == id and selection.settings_path.is_empty(), "temporary override")
			check(not selection.fov_locked and selection.fixed_fov == 61,"temporary comparison ignores personal lens")
			selection.set_fov_lock(true, 100)
			check(selection.fixed_fov == 95, "limit FOV")
			selection.save(selection.installed.front())
			check(FileAccess.get_sha256(path) == before, "override writes nothing")
			provider.reset()
			if id == "lab":
				check(provider.character_scene != null, "lab provides a full character")
				check(not ResourceLoader.has_cached("res://addons/addon_character_calibration/course.gd"), "no course dependency")
			else:
				check(provider.character_scene == null and provider.optional_feel, "original feedback available")
			selection.open(args, path)
			check(selection.fov_locked and selection.fixed_fov == 64, "switch preserves lock and chosen degrees")
		selection.set_fov_lock(false, 64)
		selection.open(args, path)
		check(not selection.fov_locked and selection.fixed_fov == 64, "remember custom FOV when unlocked")
	for id in ["", "unknown", "../tf_player_view_old", "original", "lab"]:
		if id not in selection.installed:
			check(selection.open(PackedStringArray(["--player-view=" + id]), path) == null, "reject explicit missing view " + id)
	if "lab" in selection.installed:
		var scene:=selection.create("lab").character_scene
		if "--world-hands" in OS.get_cmdline_user_args():await check_entry(scene)
		var lab=scene.instantiate()
		lab.settings_path=path
		lab.survivor=true
		lab.two_handed_axe=false
		lab.open_palm_strike=true
		lab.command(KEY_F)
		lab.command(KEY_E)
		lab.command(KEY_I)
		lab.allow_ledge_jump=false
		lab.vertical_fov=71.0
		lab.command(KEY_V)
		lab.adjust(2,1)
		lab.free()
		var restored=scene.instantiate()
		restored.load_settings(path)
		check(restored.survivor,"survivor choice persists with the lab preferences")
		check(not restored.two_handed_axe and restored.open_palm_strike,"explicit first-person styles persist")
		check(not restored.hands and not restored.interpolate_motion and restored.third and not restored.allow_ledge_jump, "lab toggles persist")
		check(is_equal_approx(restored.eye_target,1.65) and is_equal_approx(restored.sensitivity,.11) and restored.vertical_fov==71,"shared lab camera settings")
		restored.free()
		var yard_path:="res://addons/addon_character_calibration/yard.tscn"
		if DisplayServer.get_name()=="headless" and ResourceLoader.exists(yard_path):
			# F6 runs the yard as the current scene. Embedded calibration
			# fixtures intentionally start on the H01 measurement reference.
			if change_scene_to_file(yard_path)==OK:
				await scene_changed
				var yard=current_scene
				check(not yard.interactive and yard.character.settings_path.is_empty(),"isolated standalone yard")
				check(yard.character.survivor and yard.character.study_hands!=null and yard.body.study_gait,"ordinary yard starts on the active human")
				check(yard.body.survivor_library==yard.body.CURRENT and yard.has_method("mount_belt"),"ordinary yard has packaged model and action rack")
				# The yard already scales its motor. Applying the world animation
				# adjustment here a second time would slow the hands and feet again.
				for low in [false,true]:
					yard.warp(0)
					for i in 16:await physics_frame
					if low:yard.keys[KEY_CTRL]=true
					yard.keys[KEY_W]=true
					var start:float=yard.player.position.z
					var turns:=0.
					for i in 60:
						var angle:float=yard.body.phase
						await physics_frame
						turns+=angle_difference(angle,yard.body.phase)/TAU
					var distance:float=start-yard.player.position.z
					print("YARD_PACE low=",low," distance=",distance," cycles=",turns)
					check(absf(distance-(.8 if low else 1.4))<.01 and absf(turns-distance/1.4)<.01,"natural yard gait")
				unload_current_scene()
			else:check(false,"load the ordinary yard")
	print("VIEW_SELECTION failures=", failures)
	quit(1 if failures else 0)
