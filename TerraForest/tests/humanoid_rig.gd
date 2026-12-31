# SPDX-License-Identifier: 0BSD
# Compare the two visual drivers on the same live yard. Never load a save or user settings.
extends SceneTree

const DT := 1.0 / 60.
const LAB := "res://addons/addon_character_calibration/"
var failures := 0
var stage := SubViewport.new()
var yard
var receipt := ""
var args := OS.get_cmdline_user_args()
var baseline := ""

func _initialize() -> void:
	run.call_deferred()

func check(ok:bool, message:String) -> void:
	if not ok:
		if failures < 8: push_error(message)
		failures += 1

func run() -> void:
	for arg in args:
		if arg.begins_with("--check-evidence-dir="): receipt = arg.get_slice("=", 1)
		if arg.begins_with("--rig-after="): baseline = arg.get_slice("=", 1)
	if receipt.is_empty() or "--temporary" not in args or "--isolated-render" not in args:
		quit(2)
		return
	stage.size = Vector2i(960, 720)
	stage.own_world_3d = true
	stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(stage)
	yard = load(LAB+"yard.tscn").instantiate()
	yard.study_gait = true
	yard.survivor_study = true
	stage.add_child(yard)
	yard.set_physics_process(false)
	yard.set_process(false)
	yard.hud.get_parent().hide()
	yard.command(KEY_P)
	yard.character.third = true
	yard.character.hands = false
	yard.character.interpolate_motion = false
	yard.warp(2)
	yard.player.reset_at(Vector3(9,0,8), 0.)
	yard.character.reset_pose()
	check(yard.body.human and not yard.interactive and yard.character.settings_path.is_empty(), "isolated survivor")
	check(not yard.presentation.has_node("Humanoid57"),"normal lab uses the current survivor")
	for i in 12:
		await physics_frame
		step(Vector3.ZERO, false, false, false)
		await RenderingServer.frame_post_draw
	check(not yard.body.local_view, "chase camera")
	var control := "--rig-control" in args
	print("RIG control=",control," source=",FileAccess.get_sha256(yard.body.survivor_library))
	if not control:
		var start := Time.get_ticks_usec()
		var memory := OS.get_static_memory_usage()
		yard.command(KEY_F2)
		print("RIG setup_us=",Time.get_ticks_usec()-start," retained=",OS.get_static_memory_usage()-memory)
		check(yard.get("rig_enabled")==true, "F2 active")
	if not failures and ("--rig-arms" in args or "--rig-arm-views" in args):
		await arm_review()
	elif not failures and "--rig-actors" in args:
		await host_actor()
		if not failures:await second_actor()
		if not failures:await check_contacts()
	elif not failures and ("--rig-route" in args or "--rig-tour" in args):
		await route()
	elif not failures and ("--rig-before" in args or not baseline.is_empty()):
		await stride_comparison()
	elif not failures and "--rig-motion" in args:
		await comparison()
	elif not failures and "--rig-views" in args:
		await views()
	elif not failures and "--rig-source-framing" not in args and "--rig-source-motion" not in args:
		await replay()
	if not control and not failures:
		verify_skin()
		if not failures and ("--rig-source-framing" in args or "--rig-source-motion" in args):
			var compare := load("res://authoring/lab_survivor/compare.gd") as GDScript
			check(compare and compare.can_instantiate(),"survivor comparison")
			if not failures:await compare.new().run(self)
		if not failures and ("--rig-source-stage" in args or "--rig-source-review" in args or "--rig-source-check" in args):
			var snapshot := load("res://authoring/lab_survivor/snapshot.gd") as GDScript
			check(snapshot and snapshot.can_instantiate(),"survivor exporter")
			if not failures:await snapshot.new().run(self)
		if "--rig-trial" in args: await exercise()
	stage.queue_free()
	await process_frame
	await process_frame
	print("HUMANOID failures=", failures)
	quit(1 if failures else 0)

func step(move:Vector3, run_fast:bool, jump:bool, low:bool) -> void:
	yard.advance(DT, move, run_fast, jump, low)
	yard.character.present(1., DT)
	yard.animate_hands(DT)

# Mount the same player scene on the unscripted capsule used by the world.
# Keep the save, inventory, view settings and mouse outside this test.
func host_actor() -> void:
	# Keep the yard's own capsule clear of the world actor's route.
	yard.warp(0)
	var player := CharacterBody3D.new()
	var native = ClassDB.instantiate("NativePlayerMovement")
	native.configure_body(player)
	player.collision_mask = 15
	stage.add_child(player)
	player.position = Vector3(9,0,13)
	var view = load(LAB+"player_view.tscn").instantiate()
	view.mount(player,false,15)
	view.third = true
	view.hands = false
	check(view.use_humanoid(true),"world rig mount")
	var presenter = view.action_presenter()
	var hits := PackedInt32Array()
	presenter.contact.connect(func(serial:int):hits.append(serial))
	yard._load_items()
	for i in 168:
		await physics_frame
		if i==28:
			view.hold_item(2,yard.sample_models[2])
			check(presenter.strike(411,2),"world hatchet")
		if i==104:
			view.hold_item(0)
			check(presenter.strike(412,0),"world empty hand")
		if i==139:view.third = false
		if i==156:view.third = true
		view.simulate(DT,Vector3.FORWARD if i<60 else Vector3.ZERO,false,i>=74 and i<95)
		view.sample(DT)
		view.present(1.,DT)
		check(view.presentation.independent==view.third,"world view selection "+str(i))
		if i==54:check(view.humanoid.locomotion.phase<1.1 and view.held_visual.is_visible_in_tree(),"world tool present")
		if i==88:check(view.humanoid.locomotion.action_name=="Crouch","world crouch")
	check(hits==PackedInt32Array([411,412]) and not presenter.active,"exactly one contact per action")
	check(absf(player.position.z-7.5)<.02,"world travel speed")
	for pickup in [false,true]:
		presenter.reach_for(pickup)
		var before:Vector3 = view.humanoid.socket("Hand_L").origin
		var excursion := 0.
		for i in 45:
			await physics_frame
			view.simulate(DT,Vector3.ZERO,false,false)
			view.sample(DT)
			view.present(1.,DT)
			excursion = maxf(excursion,before.distance_to(view.humanoid.socket("Hand_L").origin))
		check(excursion>.15 and not presenter.active,"host reach and recovery")
	check(view.use_humanoid(false) and not view.humanoid.visible,"world original restored")
	print("HOST actions=",hits," end=",player.position," driver=",view.humanoid.locomotion.ticks)
	view.unmount()
	player.free()
	yard.view.make_current()

func second_actor() -> void:
	var source = load(LAB+"anatomy/human.gd").new()
	check(source.build(),"standalone archetype")
	var driver = load(LAB+"anatomy/survivor_locomotion.gd")
	var actors:Array[Skeleton3D]
	var controls:Array[RefCounted]
	var original:Transform3D = yard.player_rig.socket("Hand_R")
	var cost = load("res://tests/study_tool_actions.gd").new()
	cost.suite = self
	cost.viewport = stage.get_viewport_rid()
	cost.measure = true
	cost.meter = ClassDB.instantiate("NativeResourceUsage")
	RenderingServer.viewport_set_measure_render_time(cost.viewport,true)
	inspection_camera()
	lens.make_current()
	stage.size = Vector2i(960,720)
	lens.global_position = Vector3(9,3.8,1)
	lens.look_at(Vector3(9,1,11))
	for count in [1,8,24]:
		while actors.size()<count:
			var actor:Skeleton3D = source.instantiate_actor()
			check(actor and actor.get_node("Skin").mesh==source.geometry,"shared immutable skin")
			if not actor:source.free();return
			stage.add_child(actor)
			var k := actors.size()
			actor.position = Vector3(6.5+(k%6),0.,10.+floori(k/6.)*1.1)
			actors.append(actor)
			controls.append(driver.new(actor))
		for i in 72:
			await physics_frame
			if i==12:cost.start_cost()
			if i>=12:cost.begin_tick()
			for j in count:
				var c = controls[j]
				c.advance(DT,Vector3.FORWARD*(.58+.18*(j%6)),.08*j/float(count),j%3==2,0,float(j%4==1))
				c.sample(1.)
			if i>=12:cost.end_tick()
			await RenderingServer.frame_post_draw
			if i>=12:cost.sample_draw()
		cost.log_cost("ACTORS "+str(count))
		if count>1:
			check(controls[0].phase!=controls[1].phase and actors[0].socket("Pelvis").origin.y-actors[1].socket("Pelvis").origin.y>.30,"individual clocks and postures")
		check(original.is_equal_approx(yard.player_rig.socket("Hand_R")),"no player pose writes")
	source.free()
	check(actors[0].get_node("Skin").mesh.get_surface_count()==11,"independent lifetime")
	for actor in actors:actor.free()

func check_contacts() -> void:
	var rig:Skeleton3D = yard.player_rig
	var contacts := 0
	var landed := false
	var legs := ["Foot_L","Foot_R"]
	var low_height := 0.
	var clearance := 5.
	for kind in 3:
		yard.warp(6 if kind==1 else 4)
		var start:Vector3 = [Vector3(-15.5,0,.4),Vector3(16.5,1.005,-6.25),Vector3(9,0,10)][kind]
		yard.character.look_yaw = PI if kind==1 else 0.
		yard.player.reset_at(start,yard.character.look_yaw)
		yard.character.reset_pose()
		for i in [125,210,120][kind]:
			await physics_frame
			step(Vector3.FORWARD if i>5 else Vector3.ZERO,false,false,kind==2)
			if not yard.presentation.independent:continue
			if kind==0 and i>65:
				for name in legs:
					var shoe:Transform3D = rig.socket(name)
					if shoe.basis.y.dot(yard.player.normal)>.999 and yard.player.normal.y<.975:contacts+=1
			if kind==1 and yard.body.on_steps and yard.body._step_blend>.999:
				var error := 0.
				for side in 2:
					error = maxf(error,rig.socket(legs[side]).origin.distance_to(yard.body._step_feet[side]))
				check(error<.001,"descending tread targets "+str(error))
				landed = true
			if kind==2 and i>28:
				low_height = maxf(low_height,rig.socket("Head").origin.y)
				for tag in ["_L","_R"]:
					clearance = minf(clearance,rig.socket("Shin"+tag).origin.y)
		if kind==1:check(yard.player.position.y<.1,"stairs down")
	print("CONTACTS incline=",contacts," descent=",landed," crouch head=",low_height," knee clearance=",clearance)
	check(contacts>12 and landed and low_height<.95 and clearance>.10,"slope, descent and crouch clearances")

func route() -> void:
	var movie := "--rig-tour" in args
	var frames:Array[PackedByteArray]
	if movie:
		inspection_camera()
		lens.make_current()
		stage.size = Vector2i(832,540)
		lens.fov = 37.
	var cost = load("res://tests/study_tool_actions.gd").new()
	cost.suite = self
	cost.viewport = stage.get_viewport_rid()
	cost.measure = true
	cost.meter = ClassDB.instantiate("NativeResourceUsage")
	RenderingServer.viewport_set_measure_render_time(cost.viewport,true)
	for shot in 7:
		var title:String = ["low","sprint","jump","tools","stairs","ladder","swim"][shot]
		yard.warp(2 if shot<4 else shot+2)
		if shot<4:
			yard.player.reset_at(Vector3(9,0,13),0.)
			yard.character.reset_pose()
		yard.character.third = true
		yard.character.hands = false
		yard._select_sample(0)
		for i in 12:
			await physics_frame
			step(Vector3.ZERO,false,false,false)
			await RenderingServer.frame_post_draw
		var travel := Vector3.ZERO
		var independent := 0
		var active := 0
		var occupied := 0
		var length:int = [156,108,114,186,346,180,210][shot]
		cost.start_cost()
		for i in length:
			await physics_frame
			if shot==3:
				if i==6:yard.request_straight()
				if i==42:yard.command(KEY_L)
				if i==102:yard._select_sample(2)
				if i==110 and yard._can_use() and yard.body.gripping:yard._motion.start(yard.character,false)
			var moving := i>=6 and (shot>=4 or i<length-23) and (shot!=3 or i>102)
			cost.begin_tick()
			step(Vector3.FORWARD if moving else Vector3.ZERO,shot==1 and i>=18 and i<70,
				shot==2 and i==26,shot==0 and i>=16 and i<121)
			cost.end_tick()
			travel += yard.player.position
			independent += int(yard.presentation.independent)
			active += int(yard._motion.active)
			occupied += int(yard.player.duck or yard.player.swimming or yard.player.climbing or yard.body.on_steps or not yard.player.supported)
			if movie:
				var angle:float = [62.,92.,68.,-39.,-133.,142.,96.][shot]
				var centre:Vector3 = yard.presentation.global_position+Vector3.UP*(.88 if shot!=6 else 1.18)
				var offset := Vector3(0.,.26,-3.56 if shot!=6 else -4.15).rotated(Vector3.UP,deg_to_rad(-angle))
				if shot==5 or shot==6:offset = offset.rotated(Vector3.UP,PI)
				if shot==6:offset.y = 1.3
				lens.global_position = centre+offset
				lens.look_at(centre)
				caption.text = ["Crouch and walk","Sprint and stop","Jump and land","Punch, point and chop","Stairs","Ladder","Swimming"][shot]
				if not yard.body.local_view:verify_pose()
			await RenderingServer.frame_post_draw
			cost.sample_draw()
			if movie and i%2==0 and (shot<4 or i>=100):
				frames.append(stage.get_texture().get_image().save_jpg_to_buffer(.94))
		cost.log_cost("ROUTE "+title)
		print("PATH ",title," ticks=",length," sum=",travel," driven=",independent," active=",active," special=",occupied)
		check(travel.is_finite() and (shot in [1,3] or occupied>5),"visited "+title)
		if shot==3:check(active>115,"punch, point and chop")
		check(independent==length,"no fallback "+title)
	yard.warp(2)
	if movie:
		await tour_actions(frames)
		encode_clip(frames,false)

# A wrist socket can be correct even if the fitted mesh's elbow is off by
# an entire forearm. Reconstruct the two axes used in grip.gdshader.
static func fitted_arm_error(grip:MeshInstance3D, socket:Transform3D, shoulder:Vector3, elbow:Vector3) -> Vector2:
	var turn:Vector4 = grip.get_instance_shader_parameter(&"joint_turn")
	var cuff:Vector4 = grip.get_instance_shader_parameter(&"joint_end")
	var hinge := socket*(Quaternion(turn.x,turn.y,turn.z,turn.w)*Vector3.DOWN*.26)
	var end := socket.basis*(Quaternion(cuff.x,cuff.y,cuff.z,cuff.w)*Vector3.UP)
	return Vector2(hinge.distance_to(elbow),(hinge-end*.30).distance_to(shoulder))

func arm_review() -> void:
	var movie := "--rig-arm-views" in args
	var frames:Array[PackedByteArray]
	var rig:Skeleton3D = yard.player_rig
	inspection_camera()
	lens.make_current()
	stage.size = Vector2i(832,540)
	lens.fov = 36.
	var cost = load("res://tests/study_tool_actions.gd").new()
	cost.suite = self
	cost.viewport = stage.get_viewport_rid()
	cost.measure = true
	cost.meter = ClassDB.instantiate("NativeResourceUsage")
	RenderingServer.viewport_set_measure_render_time(cost.viewport,true)
	yard.warp(8)
	yard._select_sample(0)
	yard.mount_belt()
	yard.belt.hide()
	var names := ["Swim","Scoop","Pour","Drink","Read","Eat","Hatchet"]
	for shot in names.size():
		var title:String = names[shot]
		caption.text = title
		if shot==1:
			yard.warp(2)
			yard.player.reset_at(Vector3(9,0,13),0.)
			yard.character.reset_pose()
			yard.character.look_pitch = 0.
			yard._select_sample(7)
		if shot==3:yard.switch_rack()
		if shot in [3,4,5]:yard.belt.select_belt_slot([0,5,2][shot-3])
		if shot==6:yard._select_sample(2)
		var length:int = [210,156,180,102,102,102,108][shot]
		var max_gap := 0.
		var end_error := 0.
		var bend := 0.
		var peak_wrist_step := 0.
		var peak_tick := -1
		var stroke_step := 0.
		var visible := 0
		var active := 0
		var previous := [Vector3.ZERO,Vector3.ZERO]
		var pivots := [Vector3.ZERO,Vector3.ZERO]
		var arm_step := 0.
		var total := Vector3.ZERO
		var lead := 116 if shot==0 else 12
		for i in range(-lead,length):
			await physics_frame
			if i==6:
				if shot in [1,2,6]:
					yard._motion.start(yard.character,false)
					check(yard._motion.active and (shot==6 or yard._motion.bucket.pouring==(shot==2)),title+" begins")
				elif shot>0:
					check(yard.character.action_presenter().begin_use([1,3,2][shot-3],yard.character.held_item),title+" begins")
			if i==0:cost.start_cost()
			if i>=0:cost.begin_tick()
			step(Vector3.FORWARD if shot==0 and i>=6-lead else Vector3.ZERO,false,false,false)
			if i>=0:cost.end_tick()
			var centre:Vector3 = yard.presentation.global_position+Vector3.UP*(1.28 if shot==0 else 1.16 if shot in [1,2,6] else 1.31)
			var offset:Vector3 = [Vector3(1.86,.55,-1.34),Vector3(-1.04,.12,-2.36),Vector3(1.94,.04,-1.82),
				Vector3(1.39,.19,-1.56),Vector3(-1.29,.17,-1.69),Vector3(.76,.11,-1.91),Vector3(1.5,.23,-2.73)][shot]
			lens.global_position = centre+offset
			lens.look_at(centre)
			await RenderingServer.frame_post_draw
			if i<0:continue
			cost.sample_draw()
			if movie and i%2==0:frames.append(stage.get_texture().get_image().save_jpg_to_buffer(.94))
			check(yard.presentation.independent,title+" independent")
			active+=int(yard.player.swimming if shot==0 else yard.presentation.gesture!=null)
			for j in 2:
				var side:String = ["L","R"][j]
				var shoulder:Vector3 = rig.socket("UpperArm_"+side).origin
				var elbow:Vector3 = rig.socket("Forearm_"+side).origin
				var wrist:Transform3D = rig.socket("Hand_"+side)
				var grip:MeshInstance3D = rig.get_node("Grip"+side).get_child(0)
				var upper := elbow-shoulder
				var fore := wrist.origin-elbow
				total += wrist.origin
				bend = maxf(bend,rad_to_deg(upper.angle_to(fore)))
				if i:
					var delta:float = wrist.origin.distance_to(previous[j])
					var relative:float = (wrist.origin-shoulder).distance_to(previous[j]-pivots[j])
					arm_step=maxf(relative,arm_step)
					if shot==0 and delta>.075:
						print("STROKE tick=",i," side=",side," travel=",rig.locomotion._travel," delta=",delta,
							" relative=",relative," shoulder=",shoulder-pivots[j]," pelvis=",rig.socket("Pelvis").origin)
					if delta>peak_wrist_step:
						peak_wrist_step=delta
						peak_tick=i
					if shot==0 and rig.locomotion._travel.y==1. and rig.locomotion._prior_travel.y==1.:
						stroke_step=maxf(stroke_step,delta)
				previous[j]=wrist.origin
				pivots[j]=shoulder
				var error := Vector2(absf(fore.length()-.26),absf(upper.length()-.30))
				if grip.visible:
					visible+=1
					var socket:Transform3D = rig.global_transform.affine_inverse()*grip.global_transform
					error=fitted_arm_error(grip,socket,shoulder,elbow)
				max_gap=maxf(max_gap,error.x)
				end_error=maxf(end_error,error.y)
		cost.log_cost("ARMS "+title)
		print("CUFF ",title," elbow_mm=",max_gap*1000," upper_mm=",end_error*1000," flex_deg=",bend,
			" wrist_step_mm=",peak_wrist_step*1000," peak_tick=",peak_tick," stroke_mm=",stroke_step*1000,
			" arm_step_mm=",arm_step*1000," fitted=",visible," active=",active," sum=",total)
		check(active>40 and (shot==0 or visible>=length),title+" action and skin")
		check(max_gap<.001 and end_error<.001,title+" forearm reaches the cuff")
		if shot==0:check(bend<123. and peak_wrist_step<.100 and stroke_step<.075,"swim recovery remains continuous")
	if movie:encode_clip(frames,false)

func tour_actions(frames:Array[PackedByteArray]) -> void:
	yard.player.reset_at(Vector3(9,0,13),0.)
	yard.character.reset_pose()
	yard.character.look_pitch = 0.
	yard.mount_belt()
	yard.belt.hide()
	yard._select_sample(7)
	var other:Skeleton3D
	var driver
	for shot in 5:
		var n:int = [156,90,90,90,180][shot]
		if shot==1:yard.switch_rack()
		if shot>0 and shot<4:yard.belt.select_belt_slot([0,0,2,5][shot])
		if shot==4:
			yard.switch_rack()
			yard._select_sample(0)
			var source = load(LAB+"anatomy/human.gd").new()
			check(source.build(),"independent actor skin")
			other = source.instantiate_actor()
			source.free()
			stage.add_child(other)
			other.position = yard.player.position+Vector3(-1.28,0.,-.25)
			driver = load(LAB+"anatomy/survivor_locomotion.gd").new(other)
		caption.text = ["Bucket","Drink","Eat","Read","Two actors   /   independent poses"][shot]
		for i in n:
			await physics_frame
			if i==6 and shot==0:
				yard._motion.start(yard.character,false)
				check(yard._motion.active,"bucket action")
			if i==6 and shot in [1,2,3]:
				check(yard.character.action_presenter().begin_use(shot,yard.character.held_item),"supply action")
			step(Vector3.FORWARD if shot==4 and i<126 else Vector3.ZERO,false,false,false)
			verify_pose()
			var centre:Vector3 = yard.presentation.global_position+Vector3.UP*(.93 if shot==0 else 1.34)
			var offset := Vector3(-1.24,.15,-2.61) if shot==0 else Vector3(-.84,.12,-1.51)
			if shot==4:
				var velocity := Vector3.FORWARD*(.8 if i<115 else 1.4)
				other.position += velocity*DT
				driver.advance(DT,velocity,0.,false,1,1. if i<115 else 0.)
				driver.sample(1.)
				centre = other.position.lerp(yard.presentation.global_position,.5)+Vector3.UP*.95
				offset = Vector3(1.17,.23,-4.)
			lens.global_position = centre+offset
			lens.look_at(centre)
			await RenderingServer.frame_post_draw
			if i%2==0:frames.append(stage.get_texture().get_image().save_jpg_to_buffer(.94))
	other.free()

func replay() -> void:
	var viewport := stage.get_viewport_rid()
	var cost = load("res://tests/study_tool_actions.gd").new()
	cost.suite = self
	cost.viewport = viewport
	cost.measure = true
	cost.meter = ClassDB.instantiate("NativeResourceUsage")
	RenderingServer.viewport_set_measure_render_time(viewport, true)
	for i in 15:
		await physics_frame
		step(Vector3.ZERO, false, false, false)
		await RenderingServer.frame_post_draw
	var sum := Vector3.ZERO
	var wrists := Vector3.ZERO
	cost.start_cost()
	for frame in 180:
		# CharacterBody3D.move_and_slide reads the engine tick duration.
		await physics_frame
		cost.begin_tick()
		step(Vector3.FORWARD if frame < 150 else Vector3.ZERO, frame >= 102 and frame < 136, frame==110, frame>=42 and frame<86)
		cost.end_tick()
		sum += yard.player.position
		wrists += yard.body.parts.HandR.position
		await RenderingServer.frame_post_draw
		cost.sample_draw()
	cost.log_cost("RIG 180 ticks")
	print("RIG travel=",sum," wrist=",wrists," end=",yard.player.position," phase=",yard.body.phase)
	check(sum.is_finite() and yard.player.position.z < 5., "travel")
	await level_walk(cost)

func level_walk(cost) -> void:
	yard.warp(2)
	yard.player.reset_at(Vector3(9,0,8),0.)
	yard.character.reset_pose()
	for i in 18:
		await physics_frame
		step(Vector3.ZERO,false,false,false)
		await RenderingServer.frame_post_draw
	var travel := Vector3.ZERO
	var lens_sum := Vector3.ZERO
	var feet := Vector3.ZERO
	cost.start_cost()
	for frame in 270:
		var move := Vector3.FORWARD if frame>=60 and frame<210 else Vector3.ZERO
		await physics_frame
		cost.begin_tick()
		step(move,false,false,false)
		cost.end_tick()
		travel += yard.player.position
		lens_sum += yard.view.global_position
		if yard.rig_enabled: feet += yard.player_rig.joint_position("Foot_R")
		await RenderingServer.frame_post_draw
		cost.sample_draw()
		if frame in [59,209,269]:
			cost.log_cost("RIG "+("idle" if frame==59 else "walk" if frame==209 else "stop"))
			cost.start_cost()
	print("RIG flat travel=",travel," lens=",lens_sum," foot_R=",feet)
	check(absf(yard.player.position.z-4.5)<.01, "same 3.5 m walk")
	if yard.rig_enabled:await check_driver()

func check_driver() -> void:
	var rig = yard.player_rig
	var driver = rig.locomotion
	var count:int = driver.ticks
	var p:Dictionary = yard.body.parts
	var shell:Transform3D = p.HandR.transform
	var pelvis:Transform3D = p.Pelvis.transform
	var before:Vector3 = rig.joint_position("Chest")
	var slip := 0.
	var planted := 0
	var previous := Vector3.ZERO
	var on_floor := false
	var excursion := 0.
	var min_height := 1.
	var max_height := 0.
	var contacts := 0
	var point := Vector3.ZERO
	var curve := StrideTrace.new()
	# A bare Skeleton3D with only its profile must play the identical clips.
	var skeleton = load(LAB+"anatomy/humanoid_57.gd").new()
	skeleton.build_profile()
	stage.add_child(skeleton)
	var motion = load(LAB+"anatomy/survivor_locomotion.gd").new(skeleton)
	yard.player.reset_at(Vector3(9,0,8),0.)
	yard.character.reset_pose()
	for i in 240:
		await physics_frame
		step(Vector3.FORWARD if i>=72 else Vector3.ZERO,false,false,false)
		if not yard.presentation.independent:
			check(i<3, "driver bypassed at "+str(i))
			continue
		var vel:Vector3 = yard.player.global_basis.inverse()*yard.player.last_motion
		vel.y = 0.
		motion.advance(DT,vel,yard.character.look_pitch,false,yard.player.reset_id)
		motion.sample(1.)
		for bone in ["Pelvis","Chest","Head","Hand_R","Foot_L","Foot_R"]:
			check(skeleton.socket(bone).is_equal_approx(rig.socket(bone)),"standalone motion "+bone)
		if i==5:
			shell = p.HandR.transform
			pelvis = p.Pelvis.transform
			before = rig.joint_position("Chest")
		if i>5:check(p.HandR.transform==shell and p.Pelvis.transform==pelvis,"source shells should be idle")
		if i<72:
			if i>5: excursion = maxf(excursion,before.distance_to(rig.joint_position("Chest")))
			continue
		if i<88: continue
		curve.record(rig)
		var foot:Transform3D = rig.socket("Foot_R")
		var height := foot.origin.y
		min_height = minf(min_height,height)
		max_height = maxf(max_height,height)
		var flat := absf(height-.09)<.00001 and absf(foot.basis.z.y)<.0001
		point = yard.presentation.global_transform*foot.origin
		if flat and on_floor:
			slip = maxf(slip,point.distance_to(previous))
			planted+=1
		if flat and not on_floor:contacts+=1
		on_floor = flat
		previous = point
	skeleton.free()
	curve.report()
	check(curve.bend_low>10. and curve.bend_delta<6.,"smooth knee extension")
	check(curve.peak.x<2. and curve.peak.y<9. and curve.peak.z<9.,"pelvis, knee and boot transitions")
	print("RIG independent ticks=",driver.ticks-count," idle mm=",excursion*1000," contact samples=",planted,
		" contacts=",contacts," flat slip mm=",slip*1000," ankle range=",Vector2(min_height,max_height))
	check(driver.ticks-count>=237 and excursion>.002,"independent moving idle")
	check(planted>=23 and contacts>=2 and slip<.0005,"stationary support")
	check(min_height>=.0899 and max_height>.15,"ankle height")
	# Render-only samples, repeated F2, and the overlay must never advance time.
	var clock:float = driver.time
	var same:Transform3D = rig.socket("Hand_L")
	yard.command(KEY_F3)
	yard.command(KEY_F2)
	yard.command(KEY_F2)
	yard.present_rig()
	yard.command(KEY_F3)
	check(driver.time==clock and same.is_equal_approx(rig.socket("Hand_L")),"F2 continuity")
	for dir in [Vector3.BACK,Vector3.LEFT,Vector3.RIGHT,Vector3.ZERO]:
		for i in 36:
			await physics_frame
			step(dir,false,false,false)
			check(yard.presentation.independent,"level direction")
			for sign_x in [-1,1]:
				var foot:Vector3 = rig.joint_position("Foot_L" if sign_x<0 else "Foot_R")
				check(sign_x*foot.x>.01 and foot.is_finite(),"crossed feet")
	yard.command(KEY_F2)
	await physics_frame
	step(Vector3.ZERO,false,false,false)
	check(not yard.presentation.independent and not rig.visible and p.Head.visible,"original resumes")
	yard.command(KEY_F2)
	yard.character.interpolate_motion = true
	yard.command(KEY_F)
	var old_ticks:int = driver.ticks
	for i in 30:
		await physics_frame
		yard.advance(DT,Vector3.FORWARD,false,false,false)
		for alpha in [.2,.7]:
			yard.character.present(alpha,DT*.5)
			check(yard.presentation.independent and is_equal_approx(yard.presentation.pose_fraction,alpha),"render phase")
			verify_pose()
	check(driver.ticks==old_ticks+30 and driver.ready==1.,"one advance per motor tick with raised hands")
	yard.command(KEY_F)
	yard.character.interpolate_motion = false
	yard.command(KEY_V)
	await physics_frame
	step(Vector3.ZERO,false,false,false)
	check(yard.body.local_view and not yard.presentation.independent,"first-person handoff")
	yard.command(KEY_V)
	await physics_frame
	step(Vector3.ZERO,false,false,false)
	check(yard.presentation.independent,"third-person handoff")

# Collect 60 Hz samples outside the timed replay. Measure change of
# joint velocity between ticks, including both legs at heel strike.
class StrideTrace:
	var previous := PackedVector3Array()
	var velocity := PackedVector3Array()
	var peak := Vector3.ZERO
	var bend_low := 180.
	var bend_delta := 0.
	var bends := Vector2.ZERO
	var ticks := 0

	func record(rig:Skeleton3D) -> void:
		var current := PackedVector3Array([rig.joint_position("Pelvis"),rig.joint_position("Shin_L"),
			rig.joint_position("Foot_L"),rig.joint_position("Shin_R"),rig.joint_position("Foot_R")])
		if not ticks: velocity.resize(current.size())
		for i in current.size():
			if not ticks:break
			var v := current[i]-previous[i]
			var group := 0 if i==0 else 1 if i%2 else 2
			if ticks>1:peak[group] = maxf(peak[group],v.distance_to(velocity[i])*1000.)
			velocity[i] = v
		for i in 2:
			var thigh:Vector3 = current[2*i+1]-rig.joint_position("Thigh_L" if not i else "Thigh_R")
			var angle := rad_to_deg(thigh.angle_to(current[2*i+2]-current[2*i+1]))
			bend_low = minf(bend_low,angle)
			if ticks:bend_delta = maxf(bend_delta,absf(angle-bends[i]))
			bends[i] = angle
		ticks += 1
		previous = current

	func report() -> void:
		print("STRIDE ticks=",ticks," peak change mm/tick (pelvis,knee,ankle)=",peak,
			" min knee bend=",bend_low," max deg/tick=",bend_delta)

var lens:Camera3D
var caption:Label
var media := {}
const TILE := Vector2i(440,592)

func inspection_camera() -> void:
	lens = Camera3D.new()
	caption = Label.new()
	stage.size = TILE
	stage.msaa_3d = Viewport.MSAA_4X
	stage.add_child(lens)
	lens.fov = 34.
	var layer := CanvasLayer.new()
	stage.add_child(layer)
	layer.add_child(caption)
	caption.position = Vector2(12,9)
	caption.add_theme_font_size_override("font_size",19)
	caption.add_theme_constant_override("outline_size",6)
	caption.add_theme_color_override("font_outline_color",Color("202e36"))

# Record the actual joint poses before editing. On replay, render the two
# poses at the very same motor tick. Only pelvis height and leg rotations
# may differ. The checksum covers the path, phase and all remaining bones.
const WALK_FRAMES := 480
const SNAPSHOT_BYTES := 4 + 4 + 8*16

func stride_comparison() -> void:
	var rig:Skeleton3D = yard.player_rig
	var ids := PackedInt32Array()
	for tag in ["_L","_R"]:
		for key in ["Thigh","Shin","Foot","Toe"]:ids.append(rig.find_bone(key+tag))
	var pelvis := rig.find_bone("Pelvis")
	var source := StreamPeerBuffer.new()
	var pairs:Array[PackedByteArray]
	var half := Vector2i(444,560)
	var pair_frame := Image.create_empty(2*half.x+4,half.y,false,Image.FORMAT_RGBA8)
	pair_frame.fill(Color("1d272e"))
	if not baseline.is_empty():
		check(baseline==baseline.get_file() and baseline.length()==22,"invalid stride receipt")
		if failures:return
		var folder := "res://.build/survivor-anatomy/".path_join(baseline)
		var path := folder.path_join("stride.bin")
		var manifest = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join("review.json")))
		check(manifest is Dictionary and FileAccess.file_exists(path) and manifest.images["stride.bin"]==FileAccess.get_sha256(path),"baseline data")
		if failures:return
		source.data_array = FileAccess.get_file_as_bytes(path)
		check(source.get_size()==SNAPSHOT_BYTES*WALK_FRAMES,"baseline length")
		if failures:return
		inspection_camera()
		lens.make_current()
		stage.size = half
	yard.player.reset_at(Vector3(9,0,13),0.)
	yard.character.look_pitch = 0.
	yard.character.reset_pose()
	var trace := StrideTrace.new()
	for i in range(-30,WALK_FRAMES):
		await physics_frame
		step(Vector3.FORWARD,false,false,false)
		if i<0:continue
		check(yard.presentation.independent and yard.rig_enabled,"stride driver "+str(i))
		trace.record(rig)
		var hip := rig.get_bone_pose_position(pelvis)
		var fixed := [yard.player.position,rig.locomotion.phase,hip.x,hip.z,rig.get_bone_pose_rotation(pelvis)]
		for id in rig.get_bone_count():
			if id!=pelvis and not ids.has(id):fixed.append(rig.get_bone_pose(id))
		if baseline.is_empty():
			source.put_u32(hash(fixed))
			source.put_float(hip.y)
			for id in ids:
				var q := rig.get_bone_pose_rotation(id)
				source.put_float(q.x)
				source.put_float(q.y)
				source.put_float(q.z)
				source.put_float(q.w)
			continue
		check(source.get_u32()==hash(fixed),"upper body or path changed at "+str(i))
		if failures:return
		var shot := floori(i/120.)
		var close := shot==2
		var angle:float = [32.,89.,103.,156.][shot]
		var centre:Vector3 = yard.presentation.global_position+Vector3.UP*(.54 if close else .94)
		lens.global_position = centre+Vector3(0.,.11,-2.16 if close else -3.50).rotated(Vector3.UP,deg_to_rad(-angle))
		lens.look_at(centre)
		for side in [1,0]:
			if not side:
				hip.y = source.get_float()
				rig.set_bone_pose_position(pelvis,hip)
				for id in ids:
					var q := Quaternion(source.get_float(),source.get_float(),source.get_float(),source.get_float())
					rig.set_bone_pose_rotation(id,q)
			caption.text = "After" if side else "Before"
			await RenderingServer.frame_post_draw
			var frame := stage.get_texture().get_image()
			frame.convert(pair_frame.get_format())
			pair_frame.blit_rect(frame,Rect2i(Vector2i.ZERO,half),Vector2i(side*(half.x+4),0))
		pairs.append(pair_frame.save_jpg_to_buffer(.96))
	trace.report()
	if baseline.is_empty():
		media["stride.bin"] = source.data_array
		write_media()
	else:encode_clip(pairs,true)

func comparison() -> void:
	# Record two complete passes, without a model switch during either
	# take. Both passes have identical input, scale, camera and timeline.
	inspection_camera()
	lens.make_current()
	var half := Vector2i(424,544)
	stage.size = half
	var frames:Array[PackedByteArray]
	var pairs:Array[PackedByteArray]
	var path := PackedVector3Array()
	var result := Image.create_empty(2*half.x+4,half.y,false,Image.FORMAT_RGBA8)
	result.fill(Color("1d272e"))
	for take in 2:
		yard.command(KEY_F2)
		yard.warp(2)
		yard.player.reset_at(Vector3(9,0,12),0.)
		yard.character.look_pitch = 0.
		yard.character.reset_pose()
		caption.text = "Original" if take==0 else "57 bones   /   Independent"
		for i in range(-12,540):
			await physics_frame
			step(Vector3.FORWARD if i>=120 and i<480 else Vector3.ZERO,false,false,false)
			if i<0 or i%2:continue
			if take==0:path.append(yard.player.position)
			else:
				check(yard.presentation.independent and yard.rig_enabled,"motion clip driver")
				check(yard.player.position.is_equal_approx(path[i>>1]),"motion clip path")
			var centre:Vector3 = yard.presentation.global_position+Vector3.UP*.94
			var angle := 32. if i<210 else 87. if i<360 else 159.
			lens.global_position = centre+Vector3(0.,.20,-3.55).rotated(Vector3.UP,deg_to_rad(-angle))
			lens.look_at(centre)
			await RenderingServer.frame_post_draw
			var frame := stage.get_texture().get_image()
			frame.convert(result.get_format())
			if take==0:frames.append(frame.save_webp_to_buffer(false))
			else:
				var left := Image.new()
				check(left.load_webp_from_buffer(frames[i>>1])==OK,"decode first pass")
				left.convert(result.get_format())
				result.blit_rect(left,Rect2i(Vector2i.ZERO,half),Vector2i.ZERO)
				result.blit_rect(frame,Rect2i(Vector2i.ZERO,half),Vector2i(half.x+4,0))
				pairs.append(result.save_jpg_to_buffer(.96))
				if i in [30,164,252,268,404,492]:media["frame_%03d.jpg"%(i>>1)] = pairs.back()
	check(pairs.size()==270 and absf(yard.player.position.z-3.6)<.01,"six seconds at 1.4 m/s")
	encode_clip(pairs,false)

func encode_clip(pairs:Array[PackedByteArray],stride:bool) -> void:
	if failures:return
	var options := PackedStringArray(["-3","-B",ProjectSettings.globalize_path("res://tools/encode_humanoid_motion.py")])
	if stride:options.append("--stride")
	if "--rig-arm-views" in args:
		check(pairs.size()==480,"arm review length")
		options.append("--arms")
	if "--rig-tour" in args:
		check(pairs.size()==803,"full movement tour")
		options.append("--tour")
	var encoder := OS.execute_with_pipe("py.exe",options)
	check(not encoder.is_empty(),"Python video encoder")
	if failures:return
	var io:FileAccess = encoder.stdio
	for pair in pairs:
		io.store_32(pair.size())
		if not io.store_buffer(pair):
			check(false,"encoder pipe write")
			return
	var n := io.get_32()
	check(n>0 and n<=(8 if "--rig-tour" in args else 4 if "--rig-arm-views" in args else 2)*1024*1024,"encoded clip size")
	if failures:return
	var video := PackedByteArray()
	while video.size()<n:
		var chunk := io.get_buffer(mini(n-video.size(),32768))
		if chunk.is_empty():break
		video.append_array(chunk)
	check(video.size()==n and video.slice(4,8).get_string_from_ascii()=="ftyp","complete clip")
	io.close()
	media["comparison.mp4"] = video
	write_media()

func views() -> void:
	inspection_camera()
	for i in 52:
		await physics_frame
		step(Vector3.ZERO,false,false,false)
	check(yard.presentation.independent,"idle preview")
	await pair("standing", ["Front", "Side", "Back"], [10.,92.,154.])
	var bones := sheet()
	lens.global_position = yard.presentation.global_position + Vector3(.3,1.08,-3.39)
	lens.look_at(yard.presentation.global_position+Vector3.UP*.92)
	await overlay(bones,0,"Stand")
	var stride := sheet()
	for i in 3:
		for tick in [15,16,15][i]:
			await physics_frame
			step(Vector3.FORWARD,false,false,false)
		check(yard.presentation.independent,"walk preview")
		await column(stride,i,["Contact","Passing","Contact"][i],[86.,84.,135.][i])
	media["walk.jpg"] = stride.save_jpg_to_buffer(.94)
	var motion := sheet()
	for i in 3:
		if i == 2:
			yard._select_sample(2)
			yard.character.hands = true
		for k in [32,38,34][i]:
			await physics_frame
			step(Vector3.FORWARD if i<2 else Vector3.ZERO,false,false,i==1)
		if i == 2:
			yard._motion.start(yard.character,false)
			for k in 27:
				await physics_frame
				step(Vector3.ZERO,false,false,false)
			check(yard._motion.active and yard.character.held_visual.is_visible_in_tree(),"hatchet action")
		await column(motion,i,["Walk","Crouch","Hatchet"][i],[58.,107.,45.][i])
		if i>0: await overlay(bones,i,["","Crouch","Hatchet"][i])
	media["movement.jpg"] = motion.save_jpg_to_buffer(.94)
	media["bones.jpg"] = bones.save_jpg_to_buffer(.94)
	lens.clear_current()
	yard.view.make_current()
	yard.command(KEY_V)
	stage.size = Vector2i(1280,720)
	for k in 45:
		await physics_frame
		step(Vector3.ZERO,false,false,false)
	check(yard.body.local_view and yard.character.held_visual.is_visible_in_tree(),"first person")
	caption.text = "57 bones   /   First person"
	await RenderingServer.frame_post_draw
	media["first-person.jpg"] = stage.get_texture().get_image().save_jpg_to_buffer(.94)
	write_media()

func sheet() -> Image:
	var result := Image.create_empty(TILE.x*3+8,TILE.y*2+4,false,Image.FORMAT_RGBA8)
	result.fill(Color("1d272e"))
	return result

func overlay(result:Image,index:int,pose:String) -> void:
	# Capture both plain and debug renders at the identical pose.
	for row in 2:
		if row==1: yard.command(KEY_F3)
		caption.text = ("Skin" if row==0 else "Bones")+"   /   "+pose
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var frame := stage.get_texture().get_image()
		frame.convert(result.get_format())
		result.blit_rect(frame,Rect2i(Vector2i.ZERO,TILE),Vector2i(index*(TILE.x+4),row*(TILE.y+4)))
	yard.command(KEY_F3)

func pair(label:String, poses:Array, angles:Array) -> void:
	var result := sheet()
	for i in 3: await column(result,i,poses[i],angles[i])
	media[label+".jpg"] = result.save_jpg_to_buffer(.94)

func column(result:Image,index:int,pose:String,degrees:float) -> void:
	var centre:Vector3 = yard.presentation.global_position + Vector3.UP*(.79 if pose=="Crouch" else .92)
	var offset := Vector3(0.,.18,-3.65 if pose=="Hatchet" else -3.39).rotated(Vector3.UP,deg_to_rad(-degrees))
	lens.global_position = centre + offset
	lens.look_at(centre)
	lens.make_current()
	var origin:Vector3 = yard.player.global_position
	var camera:Transform3D = yard.view.global_transform
	for row in 2:
		yard.command(KEY_F2)
		caption.text = ("Current" if row==0 else "57 bones")+"   /   "+pose
		check(yard.rig_enabled==(row==1) and yard.player.global_position==origin and yard.view.global_transform==camera,"same frame")
		check(yard.body.parts.Head.is_visible_in_tree()==(row==0),"one visible head")
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var frame := stage.get_texture().get_image()
		frame.convert(result.get_format())
		result.blit_rect(frame,Rect2i(Vector2i.ZERO,TILE),Vector2i(index*(TILE.x+4),row*(TILE.y+4)))

func write_media() -> void:
	var size := 0
	for model in media.values(): size += model.size()
	var kib := 128 if "--rig-before" in args else 1920 if not baseline.is_empty() else 3072
	if "--rig-tour" in args:kib = 8192
	if "--rig-arm-views" in args:kib = 4096
	check(size < kib*1024-4096,"view reservation")
	if failures:return
	var folder := "res://.build/survivor-anatomy/".path_join(receipt.replace("\\","/").get_file())
	check(not DirAccess.dir_exists_absolute(folder) and DirAccess.make_dir_recursive_absolute(folder)==OK,"unique folder")
	if failures:return
	var images := {}
	for label in media:
		var path := folder.path_join(label)
		var stream := FileAccess.open(path,FileAccess.WRITE)
		check(stream and stream.store_buffer(media[label]),"save "+label)
		stream.close()
		images[label] = FileAccess.get_sha256(path)
	var record := {"run":receipt,"images":images,"study":FileAccess.get_sha256(yard.body.survivor_library)}
	for src in ["humanoid_57","live_survivor","human","yard_study","survivor_locomotion"]:
		record[src] = FileAccess.get_sha256(LAB+"anatomy/"+src+".gd")
	for src in ["player_view","presentation"]:
		record[src] = FileAccess.get_sha256(LAB+src+".gd")
	if "--rig-motion" in args or "--rig-tour" in args or "--rig-arm-views" in args:record["frames_per_second"] = 30
	if not baseline.is_empty():
		record["baseline"] = baseline
		record["frames_per_second"] = 60
	var manifest := FileAccess.open(folder.path_join("review.json"),FileAccess.WRITE)
	manifest.store_string(JSON.stringify(record,"  "))
	manifest.close()
	print("RIG images=",folder," bytes=",size)

func verify_skin() -> void:
	var rig:Skeleton3D = yard.player_rig
	var standard = load(LAB+"anatomy/humanoid_57.gd").new()
	standard.build_profile()
	check(rig.get_bone_count()==57 and rig.body.skin.get_bind_count()==57,"full hierarchy")
	check(standard.validate_skin(rig,rig.body.skin).is_empty(),"named hierarchy, parent order, inverse rest")
	var broken:Skin = rig.body.skin.duplicate()
	broken.set_bind_pose(1,Transform3D.IDENTITY)
	check(not standard.validate_skin(rig,broken).is_empty(),"reject broken bind")
	standard.free()
	var verts := 0
	var weighted := {}
	var groups := 0
	var blends := 0
	for part in rig.get_children():
		if not part is MeshInstance3D or not part.skin: continue
		check(part.skin==rig.body.skin and part.get_node(part.skeleton)==rig,"single skin")
		for i in part.mesh.get_surface_count():
			groups += 1
			var data:Array = part.mesh.surface_get_arrays(i)
			var points:PackedVector3Array = data[Mesh.ARRAY_VERTEX]
			var bones:PackedInt32Array = data[Mesh.ARRAY_BONES]
			var weights:PackedFloat32Array = data[Mesh.ARRAY_WEIGHTS]
			check(bones.size()==points.size()*4 and weights.size()==bones.size(),"four influences")
			verts += points.size()
			for j in points.size():
				var total := 0.
				var count := 0
				for k in range(j*4,j*4+4):
					if weights[k]>0.:
						weighted[bones[k]] = true
						count += 1
					total += weights[k]
				if count>1: blends+=1
				check(absf(total-1.)<.0001 and points[j].is_finite(),"normalised finite vertex")
	check(groups==11 and blends>1500 and weighted.size()==56,"all skinned surfaces")
	for id in range(1,57):check(weighted.has(id), "weighted "+rig.get_bone_name(id))
	check(rig.has_node("Eyes/Cap"),"cap on head socket")
	print("RIG vertices=",verts," blended=",blends," groups=",groups," weighted=",weighted.size())

func verify_pose() -> void:
	var rig:Skeleton3D = yard.player_rig
	var p:Dictionary = yard.body.parts
	for i in rig.get_bone_count():
		var frame := rig.get_bone_global_pose(i)
		check(frame.is_finite() and absf(frame.basis.determinant()-1.)<.0005,"rigid joint "+rig.get_bone_name(i))
	if yard.presentation.independent:
		check(not yard.body.local_view,"third-person independent driver")
		for side in ["L","R"]:
			var attachment:MeshInstance3D = rig.get_node("Grip"+side).get_child(0)
			if attachment.visible:
				var at:Transform3D = rig.socket("Hand_"+side)
				check(at.origin.distance_to(p["Hand"+side].position)<.0001,"active wrist socket "+side)
				var error := fitted_arm_error(attachment,at,rig.socket("UpperArm_"+side).origin,rig.socket("Forearm_"+side).origin)
				check(maxf(error.x,error.y)<.001,"fitted forearm reaches sleeve "+side)
				check(attachment.mesh==p["Hand"+side].mesh and p["Hand"+side].layers==0,"single fitted grip "+side)
		return
	for side:String in ["L","R"]:
		var wrist:Transform3D = rig.socket("Hand_"+side)
		var target:Transform3D = p["Hand"+side].transform
		check(wrist.origin.distance_to(target.origin)<.0001 and wrist.basis.y.dot(target.basis.y)>.9999,"wrist "+side)
		check(rig.joint_position("Shin_"+side).distance_to(p["Shin"+side].position)<.0001,"knee "+side)
		var grip:MeshInstance3D = rig.get_node("Grip"+side).get_child(0)
		if grip.visible:
			var at:Transform3D = grip.global_transform
			check(at.origin.distance_to(p["Hand"+side].global_position)<.0001,"fitted socket "+side)
			check(grip.mesh == p["Hand"+side].mesh and p["Hand"+side].layers==0,"single fitted grip "+side)
	check(rig.joint_position("Pelvis").distance_to(p.Pelvis.position)<.0001,"pelvis")

func exercise() -> void:
	var rig:Skeleton3D = yard.player_rig
	yard.warp(2)
	yard.player.reset_at(Vector3(9,0,8),0.)
	yard.character.reset_pose()
	for frame in 112:
		if frame == 18: yard.request_straight()
		if frame == 62: yard.command(KEY_L)
		await physics_frame
		step(Vector3.ZERO,false,false,false)
		await RenderingServer.frame_post_draw
		if frame in [24,68]:check(yard._motion.active,"third-person punch or point")
		verify_pose()
	for slot in [2,1,3,4,5,6,7]:
		yard._select_sample(slot)
		await physics_frame
		step(Vector3.ZERO,false,false,false)
		await RenderingServer.frame_post_draw
		verify_pose()
		var prop:MeshInstance3D = yard.character.held_visual
		var previous:Transform3D = prop.global_transform
		yard.command(KEY_F2)
		check(not rig.visible and prop.is_visible_in_tree() and yard.body.parts.HandR.layers!=0,"control restored")
		yard.command(KEY_F2)
		check(rig.visible and prop.global_transform==previous and yard.player_rig==rig,"same actor and item")
	yard.command(KEY_P)
	check(not rig.visible and not yard.body.human,"H01")
	yard.command(KEY_P)
	check(rig.visible and yard.body.human,"return from H01")
	yard.mount_belt()
	yard.switch_rack()
	check(yard.supplies,"supplies rack")
	for slot in 8:
		yard.belt.select_belt_slot(slot)
		var use = yard.character.action_presenter()
		check(use.begin_use(slot+1,yard.character.held_item),"supply gesture "+str(slot))
		for i in 15:
			await physics_frame
			step(Vector3.ZERO,false,false,false)
		await RenderingServer.frame_post_draw
		verify_pose()
		use.cancel()
	yard.switch_rack()
	print("RIG equipped seven tools, exercised eight supplies")
	for station in [6,7,8]:
		yard.warp(station)
		var climbed := false
		var swam := false
		var stairs := false
		# Use the lab survivor's 1.4 metre/s approach to each fixture.
		# Four 25 cm treads slow the approach to 0.48 m/s on the flight.
		for i in (380 if station==6 else 246):
			await physics_frame
			step(Vector3.FORWARD if i>=6 else Vector3.ZERO,false,false,false)
			await RenderingServer.frame_post_draw
			verify_pose()
			climbed = climbed or yard.player.climbing
			swam = swam or yard.player.swimming
			stairs = stairs or yard.body.on_steps
			if station==6 and stairs and yard.player.position.y>=.99:break
			if station==7 and climbed and yard.player.position.y>1.1:break
			if station==8 and swam and yard.player.depth>.15:break
		print("RIG station=",station," stairs=",stairs," ladder=",climbed," swim=",swam," end=",yard.player.position)
		check([stairs and yard.player.position.y>=.99,climbed and yard.player.position.y>1.1,swam and yard.player.depth>.15][station-6],"traversal "+str(station))
	yard.warp(2)
	yard.command(KEY_V)
	yard.character.hands = true
	yard._select_sample(2)
	for pitch in [-1.25,0.,.95]:
		yard.character.look_pitch = pitch
		for i in 18:
			await physics_frame
			step(Vector3.ZERO,false,false,false)
		await RenderingServer.frame_post_draw
		verify_pose()
		check(yard.body.local_view and yard.body.parts.HandR.layers!=0 and not rig.get_node("Eyes").visible,"foreground")
	yard.command(KEY_F2)
	for part in yard.body.parts.values():check(part.visible,"original part restored "+part.name)
	yard.warp(0)
	yard.command(KEY_K)
	check(yard.anatomy and yard.anatomy.get_bone_count()==57 and yard.anatomy.geometry.get_surface_count()==11,"anatomy witness")
	yard.command(KEY_K)
	yard.command(KEY_K)
	check(yard.fitting==0 and not yard.anatomy.visible,"restore reference")
	print("RIG actions and switches done")
