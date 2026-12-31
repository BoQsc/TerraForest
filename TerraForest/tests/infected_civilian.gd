# SPDX-License-Identifier: 0BSD
# Standalone actor, fixed lighting and inputs. No world, player, settings or input.
extends SceneTree

const LAB := "res://addons/addon_character_calibration/"
const Civilian = preload(LAB+"infected/civilian.gd")
const Walk = preload(LAB+"anatomy/survivor_locomotion.gd")
const Infected = preload(LAB+"infected/infected_a.gd")
const Shamble = preload(LAB+"infected/shamble.gd")
const Encounter = preload(LAB+"infected/encounter.gd")
const Impact = preload(LAB+"infected/impact_score.gd")
const DT := 1.0 / 60.0
const WARM := 24
const TICKS := 180
var failures := 0
var stage := SubViewport.new()
var camera:Camera3D
var args := OS.get_cmdline_user_args()
var receipt := ""
var pick_views := ""

func _initialize() -> void:
	run.call_deferred()

func check(ok:bool, message:String) -> void:
	if not ok:
		if failures < 5: push_error(message)
		failures += 1

func studio() -> void:
	stage.size = Vector2i(640, 800)
	stage.own_world_3d = true
	stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(stage)

func run() -> void:
	for arg in args:
		if arg.begins_with("--civilian-surfaces-axe") or arg.begins_with("--civilian-surfaces-body") or arg.begins_with("--civilian-surfaces-hands"):pick_views = arg
		if arg.begins_with("--check-evidence-dir="): receipt = arg.get_slice("=", 1)
	if receipt.is_empty() or "--temporary" not in args or "--isolated-render" not in args:
		quit(2)
		return
	studio()
	if "--civilian-poses" in args:
		for script in ["impact_score","collapse","struggle","reactions"]:
			var source:String = LAB+"infected/"+script+".gd"
			var script_file := load(source) as Script
			if not script_file or not script_file.can_instantiate():
				quit(2)
				return
	if not pick_views.is_empty():
		await yard_run(false,false,false,false,true,true,true)
	elif "--civilian-surfaces-crouch" in args or "--civilian-surfaces-crouch-sheet" in args or "--civilian-surfaces-crouch-view" in args or \
			"--civilian-surfaces-crouch-poses-base" in args or "--civilian-surfaces-crouch-poses" in args or \
			"--civilian-surfaces-crouch-poses-pick" in args or "--civilian-surfaces-crouch-poses-axe" in args or "--civilian-surfaces-crouch-poses-film" in args:
		await yard_run(false,false,false,false,true,true,true)
	elif "--civilian-surfaces-repeat" in args or "--civilian-surfaces-repeat-sheet" in args:
		await yard_run(false,false,false,false,true,true,true)
	elif "--civilian-surfaces" in args or "--civilian-surfaces-before" in args or "--civilian-surfaces-sheet" in args or "--civilian-surfaces-drive" in args:
		await yard_run(false,false,false,false,true,true,true)
	elif "--civilian-drive" in args or "--civilian-drive-before" in args or "--civilian-drive-sheet" in args:
		await yard_run(false,false,false,false,true,true,true)
	elif "--civilian-flow" in args or "--civilian-flow-before" in args or "--civilian-flow-film" in args or "--civilian-flow-sheet" in args:
		await yard_run(false,false,false,false,true,true,true)
	elif "--civilian-haft" in args or "--civilian-haft-before" in args or "--civilian-haft-film" in args \
			or "--civilian-haft-sheet" in args or "--civilian-haft-grip" in args:
		await yard_run(false,false,false,false,true,true,true)
	elif "--civilian-arc" in args or "--civilian-arc-before" in args or "--civilian-arc-film" in args \
			or "--civilian-arc-tools" in args or "--civilian-arc-sheet" in args or "--civilian-arc-grip" in args:
		await yard_run(false,false,false,false,true,true,true)
	elif "--civilian-pick" in args or "--civilian-pick-before" in args or "--civilian-pick-film" in args \
			or "--civilian-pick-grip" in args or "--civilian-pick-sheet" in args:
		await yard_run(false,false,false,false,true,true,true)
	elif "--civilian-voice-before" in args or "--civilian-voice" in args or "--civilian-voice-film" in args \
			or "--civilian-hatchet" in args or "--civilian-hatchet-before" in args or "--civilian-hatchet-film" in args \
			or "--civilian-hatchet-sheet" in args or "--civilian-hatchet-grip" in args \
			or "--civilian-hatchet-contact" in args or "--civilian-hatchet-detail" in args:
		await yard_run(false,false,false,false,true,true,true)
	elif "--civilian-melee-before" in args or "--civilian-melee" in args or "--civilian-melee-sheet" in args \
			or "--civilian-reach-before" in args or "--civilian-reach" in args \
			or "--civilian-handling-before" in args or "--civilian-handling" in args or "--civilian-handling-film" in args \
			or "--civilian-handling-sheet" in args or "--civilian-handling-hands" in args or "--civilian-handling-contact" in args:
		await yard_run(false,false,false,false,true,true)
	elif "--civilian-weight" in args or "--civilian-weight-before" in args or "--civilian-weight-film" in args \
			or "--civilian-weight-posture-before" in args or "--civilian-weight-posture" in args \
			or "--civilian-weight-posture-sheet" in args or "--civilian-weight-posture-pair" in args:
		await yard_run(false,false,false,false,true)
	elif "--civilian-force" in args or "--civilian-force-before" in args or "--civilian-force-film" in args or "--civilian-force-sheet" in args:
		await yard_run(false,false,true)
	elif "--civilian-force-lab" in args:
		await yard_run()
		# Run the live injury and crawl regression in a fresh lab, too.
		for child in stage.get_children(): child.free()
		await physics_frame
		await yard_run(false,true)
	elif "--civilian-limb-before" in args or "--civilian-limbs" in args or "--civilian-limb-film" in args or "--civilian-limb-sheet" in args:
		await yard_run(false,true)
	elif "--civilian-limb-lab" in args:
		await yard_run()
	elif "--civilian-turn-before" in args or "--civilian-turns" in args or "--civilian-turn-film" in args:
		await yard_run(true)
	elif "--civilian-lab-control" in args or "--civilian-lab" in args or "--civilian-lab-film" in args:
		await yard_run()
	elif "--civilian-impact-control" in args or "--civilian-impact" in args:
		await reaction_cost()
	elif "--civilian-before" in args or "--civilian-actions" in args:
		await action_cost()
	elif "--civilian-poses" in args or "--civilian-drag-hits" in args or "--civilian-limp-hits" in args:
		await film(true)
	elif "--civilian-motion" in args or "--civilian-encounter" in args or "--civilian-chase" in args:
		await film()
	elif "--civilian-preview" in args:
		await preview()
	else:
		await measure()
	stage.queue_free()
	await process_frame
	print("CIVILIAN failures=", failures)
	quit(int(failures != 0))

# Reference the existing drivers at the same travelled distances. The old
# pursuit section only has one full repeat between launch and braking.
func reference(actor:Skeleton3D,walk:Shamble,run:Shamble,t:float,d:float,fast:bool) -> void:
	if fast and t >= 1.65:
		var beat := 4.36+fposmod((d-1.155)/Encounter.SPRINT,.72)
		actor.transform = Encounter.path(beat)
		run.time = beat
		run.sample(1.)
	else:
		walk.phase = .25+d/Shamble.STRIDE
		walk.time = t
		walk.sample(1.)
	actor.transform = Transform3D(Basis.IDENTITY,Vector3.FORWARD*d)

class Review:
	var last := [Vector3.ZERO,Vector3.ZERO]
	var planted := [false,false]
	var contacts := Vector2i.ZERO
	var slip := 0.
	var clearance := Vector2.ZERO
	var floor_min := 1.
	var head_step := 0.
	var hip_step := 0.
	var hand_step := 0.
	var last_head := Vector3.ZERO
	var last_root := Vector3.ZERO
	var last_hand := Vector3.ZERO
	var low := 2.
	var still := 0.
	var samples := 0
	var final := Vector2.ZERO
	var peak_t := 0.
	var hand_t := 0.
	var floor_t := 0.
	var slip_t := 0.
	var roll := 0.
	var max_bone := 0.
	var bone_t := 0.
	var worst := ""
	var last_pose := PackedVector3Array()

	func observe(t:float,fast:bool,driver:RefCounted) -> void:
		var actor:Skeleton3D = driver.rig
		var j:Dictionary = driver.joints
		var head := actor.get_bone_global_pose(j.Head)
		var hip := actor.get_bone_global_pose(j.Pelvis).origin
		var hand := actor.get_bone_global_pose(j.Hand_R).origin
		var age := t-Impact.fatal(fast)
		if samples == 0: last_pose.resize(57)
		for i in 57:
			var pos := actor.get_bone_global_pose(i).origin
			var jump := last_pose[i].distance_to(pos)
			if samples and jump > max_bone:
				worst = actor.get_bone_name(i)
				max_bone = jump
				bone_t = t
			last_pose[i] = pos
		if samples > 0:
			head_step = maxf(head_step,last_head.distance_to(head.origin))
			if hip.distance_to(last_root) > hip_step:
				hip_step = hip.distance_to(last_root)
				peak_t = t
			if hand_step < last_hand.distance_to(hand):
				hand_t = t
				hand_step = last_hand.distance_to(hand)
		if age > 2.:
			still = maxf(still,head.origin.distance_to(last_head)+last_root.distance_to(hip)+last_hand.distance_to(hand))
			final = Vector2(hip.y,head.origin.y)
		last_head = head.origin
		last_root = hip
		last_hand = hand
		samples += 1
		var height:float = driver.Collapse.support(driver,true,fast)
		if height < floor_min:
			floor_min = height
			floor_t = t
		if age >= 0.: return
		if t > Impact.second(fast) and t < Impact.second(fast)+1.2:
			low = minf(low,hip.y)
		if t > Impact.first(fast) and t < Impact.first(fast)+.32:
			roll = maxf(roll,absf(head.basis.z.x))
		for k in 2:
			var boot := actor.transform*actor.get_bone_global_pose(driver.legs[k].ankle)
			var toe := boot*Vector3(0.,-Walk.ANKLE,Walk.TOE_PIVOT)
			var heel := boot*Vector3(0.,-Walk.ANKLE,Walk.HEEL_PIVOT)
			var flat := maxf(toe.y,heel.y) < .0001
			if t >= 2.4 and t < 4.1:
				clearance[k] = maxf(clearance[k],minf(toe.y,heel.y))
			if flat and planted[k]:
				if slip < last[k].distance_to(boot.origin):
					slip = last[k].distance_to(boot.origin)
					slip_t = t
				contacts[k] += 1
			planted[k] = flat
			last[k] = boot.origin

	func report(suite:SceneTree,fast:bool) -> void:
		print("IMPACT floor, hand and slip times=",Vector3(floor_t,hand_t,slip_t)," peak=",worst," ",max_bone," t=",bone_t)
		print("IMPACT feet=",contacts," slip_mm=",slip*1000," below_mm=",floor_min*1000," lift=",clearance*1000)
		print("IMPACT peaks_mm=",Vector3(head_step,hip_step,hand_step)*1000," t=",peak_t,
			" hit=",roll," stagger=",low," final=",final," drift=",still)
		suite.check(samples==720 and contacts.x>75 and contacts.y>120 and slip<.0005,"foot plants")
		suite.check(floor_min>-.0002 and clearance.x<.02 and clearance.y>(.1 if fast else .06),"boot clearance")
		suite.check(roll>.16 and low<.68,"impact deflection and stagger depth")
		suite.check(head_step<.105 and hip_step<.06 and max_bone<.18,"impact continuity")
		suite.check(final.x<.16 and final.y<.16 and still<.00001,"grounded rest")

func reaction_cost() -> void:
	var study := preload(LAB+"infected/study.tscn").instantiate()
	stage.add_child(study)
	study.set_physics_process(false)
	var actor:Skeleton3D = study.actor
	var trial := "--civilian-impact" in args
	var driver = load(LAB+"infected/struggle.gd").new(actor) if trial else load(LAB+"infected/actions.gd").new(actor)
	var cost = load("res://tests/study_tool_actions.gd").new()
	cost.suite = self
	cost.viewport = stage.get_viewport_rid()
	cost.measure = true
	cost.meter = ClassDB.instantiate("NativeResourceUsage")
	RenderingServer.viewport_set_measure_render_time(cost.viewport,true)
	for warm in 12: await RenderingServer.frame_post_draw
	for fast in [false,true]:
		var total := 0.
		var review := Review.new()
		var poses := HashingContext.new()
		poses.start(HashingContext.HASH_SHA256)
		cost.start_cost()
		for i in 720:
			var t := (i+1)*DT
			cost.begin_tick()
			var d := Impact.distance(t,fast)
			if trial: driver.perform(t,fast,d)
			else: reference(actor,study.motion,driver,t,d,fast)
			cost.end_tick()
			total += -actor.position.z
			if trial: review.observe(t,fast,driver)
			for j in 57:
				var bone := actor.get_bone_global_pose(j)
				check(bone.is_finite(),"nonfinite joint")
				poses.update(var_to_bytes(bone))
			if i%2 == 1:
				Impact.lens(t,fast,study.camera,actor)
				await RenderingServer.frame_post_draw
				cost.sample_draw()
		cost.log_cost("IMPACT 720 fast=%s path=%.3f" % [fast,total])
		print("IMPACT poses=",poses.finish().hex_encode())
		if trial: review.report(self,fast)

func action_cost() -> void:
	var study := preload(LAB+"infected/study.tscn").instantiate()
	stage.add_child(study)
	study.set_physics_process(false)
	var actor:Skeleton3D = study.actor
	var trial := "--civilian-actions" in args
	var motion = load(LAB+"infected/actions.gd").new(actor) if trial else Shamble.new(actor)
	var cost = load("res://tests/study_tool_actions.gd").new()
	cost.suite = self
	cost.viewport = stage.get_viewport_rid()
	cost.measure = true
	cost.meter = ClassDB.instantiate("NativeResourceUsage")
	RenderingServer.viewport_set_measure_render_time(cost.viewport,true)
	for warm in 12: await RenderingServer.frame_post_draw
	var sum := Vector3.ZERO
	var wrist := actor.find_bone("Hand_R")
	var pelvis := actor.find_bone("Pelvis")
	var previous := Vector3.ZERO
	var previous_hip := Vector3.ZERO
	var peaks := Vector2.ZERO
	var floor_min := 1.
	var max_reach := 0.
	var grab := 0.
	var head_lead := 0.
	var stride := 0.
	var second := actor.find_bone("Hand_L")
	var head := actor.find_bone("Head")
	var feet := [actor.find_bone("Foot_R"),actor.find_bone("Foot_L")]
	var last := [Vector3.ZERO,Vector3.ZERO]
	var planted := [false,false]
	var slip := 0.
	var contacts := 0
	var head_range := Vector2(10.,-10.)
	var head_roll := 0.
	var hand_height := -10.
	var hand_width := 0.
	var foot_width := 0.
	var head_forward := 0.
	var chase_ticks := 0
	var outside := HashingContext.new()
	outside.start(HashingContext.HASH_SHA256)
	cost.start_cost()
	for i in 720:
		var t := (i+1)*DT
		cost.begin_tick()
		Encounter.frame(t,actor,motion,DT)
		cost.end_tick()
		sum += actor.position
		var hand := actor.get_bone_global_pose(wrist).origin
		var hip := actor.get_bone_global_pose(pelvis).origin
		if i:
			peaks.x = maxf(peaks.x,hand.distance_to(previous))
			peaks.y = maxf(peaks.y,hip.distance_to(previous_hip))
		previous = hand
		previous_hip = hip
		if t >= 6.3 and t < 7.: max_reach = maxf(max_reach,-hand.z)
		if t >= 9.3 and t <= 9.7:
			grab = maxf(grab,minf(-hand.z,-actor.get_bone_global_pose(second).origin.z))
		if t >= 1.7 and t < 2.:
			head_lead = maxf(head_lead,actor.get_bone_global_pose(head).basis.z.x)
		if t >= 4.3 and t < 5.7:
			chase_ticks += 1
			stride = maxf(stride,absf(actor.get_bone_global_pose(feet[0]).origin.z-actor.get_bone_global_pose(feet[1]).origin.z))
			var skull := actor.get_bone_global_pose(head)
			var left := actor.get_bone_global_pose(second).origin
			head_range.x = minf(head_range.x,skull.origin.y)
			head_range.y = maxf(head_range.y,skull.origin.y)
			head_roll = maxf(head_roll,absf(skull.basis.y.x))
			hand_height = maxf(hand_height,maxf(hand.y,left.y)-skull.origin.y)
			hand_width = maxf(hand_width,absf(hand.x-left.x))
			foot_width = maxf(foot_width,absf(actor.get_bone_global_pose(feet[0]).origin.x-actor.get_bone_global_pose(feet[1]).origin.x))
			head_forward += hip.z-skull.origin.z
		for side in 2:
			var boot := actor.transform*actor.get_bone_global_pose(feet[side])
			var toe := boot*Vector3(0,-Walk.ANKLE,Walk.TOE_PIVOT)
			var heel := boot*Vector3(0,-Walk.ANKLE,Walk.HEEL_PIVOT)
			floor_min = minf(floor_min,minf(toe.y,heel.y))
			var flat := maxf(toe.y,heel.y) < .0001
			if flat and planted[side]:
				slip = maxf(slip,boot.origin.distance_to(last[side]))
				contacts += 1
			planted[side] = flat
			last[side] = boot.origin
		for b in 57:
			var joint := actor.get_bone_global_pose(b)
			check(joint.is_finite(),"nonfinite joint")
			if i < 180 or i >= 384: outside.update(var_to_bytes(joint))
		if i%2 == 1:
			Encounter.lens(t,study.camera,actor)
			await RenderingServer.frame_post_draw
			cost.sample_draw()
	cost.log_cost("ACTIONS 720 path=%s" % sum)
	print("ACTIONS peaks_mm=",peaks*1000," min_mm=",floor_min*1000," reach=",max_reach,
		" contacts=",contacts," slip_mm=",slip*1000)
	print("ACTIONS lead=",head_lead," chase=",stride," grab=",grab)
	print("ACTIONS chase head travel=",head_range.y-head_range.x," roll=",head_roll,
		" wrist relative=",hand_height," wrist spread=",hand_width," boot spread=",foot_width,
		" head lead=",head_forward/chase_ticks," outside=",outside.finish().hex_encode())
	if trial:
		check(head_range.y-head_range.x < .055 and head_roll < .16, "stable chase gaze")
		check(head_forward/chase_ticks > .31 and foot_width < .20, "forward drive and narrow steps")
		check(hand_height < -.19 and hand_width < .48, "compact arm sweep")
		check(head_lead > .55 and stride > .55,"anticipation and chase stride")
		check(max_reach > .84 and grab > .80,"strike extensions")
		check(peaks.x < .15 and peaks.y < .03, "transition continuity")
		check(floor_min > -.0001 and contacts > 550 and slip < .001,"planted support")

func measure() -> void:
	camera = Camera3D.new()
	preload(LAB+"infected/study.gd").light_stage(stage, camera)
	var control := "--civilian-control" in args
	var meter = ClassDB.instantiate("NativeResourceUsage")
	var bytes := OS.get_static_memory_usage()
	var objects := Performance.get_monitor(Performance.OBJECT_COUNT)
	var before:PackedInt64Array = meter.thread_work()
	var start := Time.get_ticks_usec()
	var source := Civilian.new() if control else Infected.new()
	if not source.build():
		source.free()
		check(false, "Missing dressed civilian")
		return
	var actor := source.instantiate_actor()
	var elapsed := Time.get_ticks_usec() - start
	var after:PackedInt64Array = meter.thread_work()
	print("BIND control=",control," cycles=",after[0]-before[0]," cpu_us=",after[1]-before[1],
		" elapsed_us=",elapsed," bytes=",OS.get_static_memory_usage()-bytes,
		" objects=",Performance.get_monitor(Performance.OBJECT_COUNT)-objects)
	if actor == null:
		source.free()
		check(false, "Missing actor")
		return
	check(actor.get_bone_count()==57 and source.validate_skin(actor, source.body.skin).is_empty(), "Humanoid57 skin")
	print("CIVILIAN model=",FileAccess.get_sha256(source.LIBRARY)," vertices=",source.vertex_count)
	stage.add_child(actor)
	check(actor.get_node("Eyes").bone_idx == actor.find_bone("Head") and actor.has_node("Eyes/Cap"), "head attachments")
	var motion := Walk.new(actor) if control else Shamble.new(actor)
	await benchmark(actor, motion)
	if not control: verify_actor(source, actor)
	source.free()

func verify_actor(source:Civilian, actor:Skeleton3D) -> void:
	var second := source.instantiate_actor()
	var skin := actor.get_node("Skin") as MeshInstance3D
	check(second != actor and second.get_node("Skin").mesh == skin.mesh, "shared dressed mesh")
	check(second.get_node("Eyes/EyeL") != actor.get_node("Eyes/EyeL"), "independent eye attachments")
	var rest := second.get_bone_pose(second.find_bone("Head"))
	check(not rest.is_equal_approx(actor.get_bone_pose(actor.find_bone("Head"))), "independent motion")
	var overrides := 0
	for i in skin.mesh.get_surface_count():
		if skin.get_surface_override_material(i) != null:
			overrides += 1
			check(skin.get_surface_override_material(i) != skin.mesh.surface_get_material(i), "source material mutation")
	check(overrides == 6 and actor.get_node("Eyes/EyeR").material_override != null, "A materials")
	for i in source.geometry.get_surface_count():
		check(source.body.get_surface_override_material(i) == null, "source override")
	second.free()
	# Skin arrays can be malformed even if all inverse binds passed.
	var coverage := {}
	for surface in skin.mesh.get_surface_count():
		var arrays := skin.mesh.surface_get_arrays(surface)
		var ids:PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights:PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var count:int = arrays[Mesh.ARRAY_VERTEX].size()
		check(ids.size() == count * 4 and weights.size() == count * 4, "influence count")
		for v in count:
			var total := 0.
			for j in 4:
				var k := v*4+j
				total += weights[k]
				if weights[k] > 0.: coverage[ids[k]] = true
			check(absf(total - 1.) < .0001, "skin weight sum")
	check(not coverage.has(0) and coverage.size() == 56, "root-free anatomical coverage")
	print("CIVILIAN skin bones=",coverage.size()," overrides=",overrides)

func preview() -> void:
	stage.msaa_3d = Viewport.MSAA_4X
	var study := preload(LAB+"infected/study.tscn").instantiate()
	stage.add_child(study)
	study.set_physics_process(false)
	var actor:Skeleton3D = study.actor
	check(actor != null and actor.get_bone_count() == 57, "study spawn")
	if not actor: return
	camera = study.camera
	# Exercise a full idle, walk and return before freezing the next stride.
	for tick in 766:
		study._physics_process(DT)
		if tick in [60, 660]: check(study.motion.amount == 0., "idle transition")
		if tick == 300: check(study.motion.amount > .5, "walk transition")
	camera.position = Vector3(.65, 1.09, -3.86)
	camera.look_at(Vector3(0, .90, 0))
	var sheet := Image.create_empty(1280,800,false,Image.FORMAT_RGB8)
	for view in 2:
		if view:
			var focus := actor.get_bone_global_pose(actor.find_bone("Head")).origin
			camera.position = focus + Vector3(-.44, .03, -1.02)
			camera.look_at(focus - Vector3.UP*.04)
		for i in 5: await RenderingServer.frame_post_draw
		var image := stage.get_texture().get_image()
		image.convert(Image.FORMAT_RGB8)
		sheet.blit_rect(image,Rect2i(Vector2i.ZERO,stage.size),Vector2i(view*640,0))
	var data := sheet.save_jpg_to_buffer(.94)
	if data.size() > 352*1024 or data.is_empty():
		check(false, "JPEG size")
		return
	var file := FileAccess.open(receipt.path_join("civilian.jpg"), FileAccess.WRITE)
	check(file != null and file.store_buffer(data), "preview write")

func benchmark(actor:Skeleton3D, motion:RefCounted) -> void:
	var cost = load("res://tests/study_tool_actions.gd").new()
	cost.suite = self
	cost.viewport = stage.get_viewport_rid()
	cost.measure = true
	cost.meter = ClassDB.instantiate("NativeResourceUsage")
	RenderingServer.viewport_set_measure_render_time(cost.viewport, true)
	var integral := Vector3.ZERO
	var reach := 0.
	var tilt := 0.
	var ankle := Vector3.ZERO
	for i in WARM + TICKS:
		await physics_frame
		var velocity := Vector3.ZERO if i < WARM + 60 else Vector3.FORWARD * .70
		if i == WARM: cost.start_cost()
		if i >= WARM: cost.begin_tick()
		motion.advance(DT, velocity, 0., false, 0)
		motion.sample(1.)
		if i >= WARM:
			cost.end_tick()
			integral += actor.get_bone_global_pose(actor.find_bone("Pelvis")).origin
			var wrist := actor.get_bone_global_pose(actor.find_bone("Hand_R"))
			var neck := actor.get_bone_global_pose(actor.find_bone("Head"))
			reach += neck.origin.z - wrist.origin.z
			tilt += neck.basis.y.x
			ankle += actor.get_bone_global_pose(actor.find_bone("Foot_R")).origin
			for b in actor.get_bone_count():
				check(actor.get_bone_global_pose(b).is_finite(), "nonfinite joint")
		await RenderingServer.frame_post_draw
		if i >= WARM: cost.sample_draw()
	cost.log_cost("CIVILIAN ticks=%d pelvis=%s" % [TICKS,integral])
	print("CIVILIAN ankle=",ankle," mean reach=",reach/TICKS," mean lean=",tilt/TICKS)
	if motion is Shamble:
		check(reach/TICKS > .32 and tilt/TICKS > .22, "right hand reach and head roll")
		gait_check(actor, motion)

func gait_check(actor:Skeleton3D, motion:RefCounted) -> void:
	# Check the actual foot transforms separately from the timed loop.
	# Use the rig's toe and heel pivots to distinguish a scrape from a raised heel.
	var peak := Vector2.ZERO
	var floor_min := 1.
	var last := [Vector3.ZERO,Vector3.ZERO]
	var planted := [false,false]
	var contacts := Vector2i.ZERO
	var slip := 0.
	var index_min := 1.
	var index_max := 0.
	var last_wrist := Vector3.ZERO
	var wrist_step := 0.
	var tip := actor.find_bone("Index3_R")
	var palm := actor.find_bone("Hand_R")
	for i in 300:
		motion.advance(DT,Vector3.FORWARD*.70,0.,false,1)
		motion.sample(1.)
		var wrist := actor.get_bone_global_pose(palm).origin
		var extension := wrist.distance_to(actor.get_bone_global_pose(tip).origin)
		index_min = minf(index_min,extension)
		index_max = maxf(index_max,extension)
		if i: wrist_step = maxf(wrist_step,wrist.distance_to(last_wrist))
		last_wrist = wrist
		for side in 2:
			var boot := actor.get_bone_global_pose(actor.find_bone("Foot_R" if side else "Foot_L"))
			var toe := boot * Vector3(0,-Walk.ANKLE,Walk.TOE_PIVOT)
			var heel := boot * Vector3(0,-Walk.ANKLE,Walk.HEEL_PIVOT)
			var h := minf(toe.y,heel.y)
			floor_min = minf(h,floor_min)
			peak[side] = maxf(h,peak[side])
			var flat := maxf(toe.y,heel.y) < .0001
			if flat and planted[side]:
				contacts[side] += 1
				slip = maxf(slip,boot.origin.distance_to(last[side]+Vector3.BACK*.70*DT))
			last[side] = boot.origin
			planted[side] = flat
	print("GAIT mm clearance LR=",peak*1000," min=",floor_min*1000," flat=",contacts,
		" slip=",slip*1000," index excursion=",(index_max-index_min)*1000," wrist_step=",wrist_step*1000)
	check(peak.x > .002 and peak.x < .006 and peak.y > .060, "toe drag and opposite step")
	check(floor_min > -.0001 and contacts.x > 90 and contacts.y > 90 and slip < .0005, "flat support")
	check(index_max-index_min > .008 and wrist_step < .016, "grasp and continuous wrist travel")

# Track a real translation across stationary half-metre floor marks.
# The same pose instance runs across all three camera cuts.
func film(impact:=false) -> void:
	stage.size = Vector2i(1152,768)
	stage.msaa_3d = Viewport.MSAA_4X
	var encounter := "--civilian-encounter" in args or "--civilian-chase" in args
	var scene := preload(LAB+"infected/encounter.tscn") if encounter else preload(LAB+"infected/study.tscn")
	if impact: scene = load(LAB+"infected/reactions.tscn")
	var study = scene.instantiate()
	if impact: study.pursuit = "--civilian-limp-hits" in args
	stage.add_child(study)
	study.set_physics_process(false)
	var actor:Skeleton3D = study.actor
	check(actor != null and actor.get_bone_count()==57, "motion actor")
	if not actor: return
	camera = study.camera
	for light in study.get_children():
		if light is DirectionalLight3D and light.rotation_degrees.y > 0.:
			light.shadow_enabled = true
			light.directional_shadow_max_distance = 12.
			light.shadow_bias = .065
			light.shadow_normal_bias = 1.5
			light.light_angular_distance = 0.
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(48.,48.)
	floor_mesh.mesh = plane
	var ground := ShaderMaterial.new()
	ground.shader = Shader.new()
	ground.shader.code = """shader_type spatial;
	varying vec2 world;
	void vertex(){ world = VERTEX.xz; }
	void fragment(){
		vec2 lines = abs(fract(world * 2. + .5)-.5);
		vec2 width = max(fwidth(world * 2.),vec2(.0001));
		vec2 grid = vec2(1.) - smoothstep(vec2(.0),width*1.6,lines);
		float edge = max(grid.x,grid.y);
		float band = 1.-smoothstep(.006,.011,abs(abs(world.x)-.87));
		float ticks = (1.-smoothstep(.005,.012,lines.y))*(1.-smoothstep(.04,.053,abs(abs(world.x)-.925)));
		float fade = 1.-smoothstep(4.5,9.,length(VERTEX));
		vec3 concrete = vec3(.108,.14,.164)*(1.-.25*edge);
		ALBEDO = mix(concrete,vec3(.39,.256,.11),.7*max(band,ticks))*fade;
		EMISSION = vec3(.08866,.12744,.18116)*(1.-fade);
		SPECULAR = 0.;
		ROUGHNESS = .92;
	}"""
	floor_mesh.material_override = ground
	stage.add_child(floor_mesh)
	if "--civilian-poses" in args:
		await reaction_sheet(study)
		return
	if "--civilian-chase" in args:
		var sheet := Image.create_empty(1440,864,false,Image.FORMAT_RGB8)
		var ticks := [196,207,218,229,240,251,260,265,270,275,280,285,290,295,300,305,314,325,338,350]
		for i in 351:
			study._physics_process(DT)
			var j := ticks.find(i+1)
			if j < 0: continue
			for warm in 2: await RenderingServer.frame_post_draw
			var view := stage.get_texture().get_image()
			view.convert(Image.FORMAT_RGB8)
			view.resize(324,216,Image.INTERPOLATE_LANCZOS)
			sheet.blit_rect(view,Rect2i(18,0,288,216),Vector2i(j%5*288,j/5*216))
		var data := sheet.save_jpg_to_buffer(.9)
		check(data.size()>0 and data.size()<=224*1024,"stride sheet size")
		if not failures:
			var out := FileAccess.open(receipt.path_join("chase.jpg"),FileAccess.WRITE)
			check(out != null and out.store_buffer(data),"write stride sheet")
		return
	var frames:Array[PackedByteArray]
	if encounter or impact:
		for frame in 360:
			for tick in 2: study._physics_process(DT)
			if frame == 0:
				for warm in 6: await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			frames.append(stage.get_texture().get_image().save_jpg_to_buffer(.94))
		check(absf(study.clock-12.) < .001,"uninterrupted performance")
		encode(frames,true)
		return
	var centre := Vector3.ZERO
	for frame in 270:
		var t := frame / 30.
		# First a full-body tracking shot on the dragging side, then
		# a wrist study and a final approach toward the lens.
		var speed := .70 * smoothstep(.20,.52,t)
		for step in 2:
			study.motion.advance(DT,Vector3.FORWARD*speed,0.,false,0)
			study.motion.sample(1.)
			centre.z -= speed*DT
		actor.position = centre
		var aim := Vector3(0.,.865,-.105)
		var offset:Vector3
		if frame < 135:
			var yaw := lerpf(.53,1.58,smoothstep(.35,3.8,t))
			offset = Vector3(0,.27,-3.95).rotated(Vector3.UP,yaw)
		elif frame < 207:
			var yaw := lerpf(-1.06,-.41,smoothstep(4.5,6.9,t))
			aim = Vector3(.105,1.354,-.41)
			offset = Vector3(0,.075,-1.89).rotated(Vector3.UP,yaw)
		else:
			var yaw := lerpf(-.48,-.04,smoothstep(6.9,9.,t))
			offset = Vector3(0,.14,-4.19+.23*(t-6.9)).rotated(Vector3.UP,yaw)
		camera.position = centre + aim + offset
		camera.look_at(centre+aim)
		if frame == 0:
			for warm in 6: await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		frames.append(stage.get_texture().get_image().save_jpg_to_buffer(.94))
	encode(frames)

func encode(frames:Array[PackedByteArray], encounter:=false, pcm:=PackedByteArray()) -> void:
	if failures: return
	var script := ProjectSettings.globalize_path("res://tools/encode_humanoid_motion.py")
	var mode := "--encounter" if encounter else "--drag"
	var stances := "--civilian-surfaces-crouch-poses-film" in args
	if stances:mode = "--stances"
	var handling := "--civilian-handling-film" in args
	if handling:mode = "--handling"
	var contact := "--civilian-handling-contact" in args
	if contact:mode = "--contact"
	var short_chop := "--civilian-hatchet-contact" in args
	var detail := "--civilian-hatchet-detail" in args
	var vocal := "--civilian-voice-film" in args
	var hatchet := "--civilian-hatchet-film" in args or short_chop or detail or vocal or "--civilian-pick-film" in args
	if hatchet:mode = "--hatchet-contact" if short_chop else "--hatchet"
	if "--civilian-haft-film" in args or "--civilian-flow-film" in args:
		hatchet = true
		mode = "--flow" if "--civilian-flow-film" in args else "--haft"
	if detail:mode = "--hatchet-detail"
	if "--civilian-surfaces-body-film" in args:
		hatchet = true
		mode = "--body"
	if "--civilian-surfaces-axe-film" in args:
		hatchet = true
		mode = "--axe"
	if "--civilian-surfaces-axe-spade-film" in args:
		hatchet = true
		mode = "--shovel"
	if "--civilian-surfaces-axe-wrist-film" in args:
		hatchet = true
		mode = "--wrist"
	if "--civilian-surfaces-axe-wrist-diagonal-film" in args:
		hatchet = true
		mode = "--diagonal"
	if "--civilian-surfaces-axe-wrist-diagonal-load-film" in args:
		hatchet = true
		mode = "--pick-grip"
	if "--civilian-surfaces-axe-wrist-diagonal-load-angle" in args:
		hatchet = true
		mode = "--pick-angle"
	var arcs := "--civilian-arc-film" in args
	var rack := "--civilian-arc-tools" in args
	if arcs or rack:
		hatchet = true
		mode = "--arcs" if arcs else "--rack"
	var expected := 180 if contact or short_chop else (540 if handling else (360 if encounter else 270))
	if mode in ["--axe","--shovel","--diagonal"]:expected = 420
	if mode=="--pick-angle":expected = 150
	if mode=="--pick-grip":expected = 960
	if mode=="--wrist":expected = 720
	if detail:expected = 72
	if arcs or stances:expected = 540
	check(frames.size()==expected and (not (contact or hatchet) or pcm.size()==expected*(800 if mode in ["--pick-angle","--pick-grip"] else 1600)),"motion frame count")
	if failures:return
	var encoder := OS.execute_with_pipe("py.exe",PackedStringArray(["-3","-B",script,mode]))
	check(not encoder.is_empty(),"motion encoder")
	if failures: return
	var io:FileAccess = encoder.stdio
	if (contact or hatchet) and not io.store_buffer(pcm):
		check(false,"audio pipe write")
		io.close()
		return
	for frame in frames:
		io.store_32(frame.size())
		if not io.store_buffer(frame):
			check(false,"encoder pipe write")
			io.close()
			return
	var size := io.get_32()
	var cap := 2304 if "--civilian-lab-film" in args or "--civilian-turn-film" in args or "--civilian-limb-film" in args or "--civilian-force-film" in args else (2560 if encounter else 1408)
	if "--civilian-weight-film" in args: cap = 2304
	if handling:cap = 8192
	if contact:cap = 1536
	if hatchet:cap = 1152 if short_chop else 3456
	if mode=="--haft":cap = 2400
	if mode=="--flow":cap = 768
	if mode=="--body":cap = 3008
	if mode=="--axe":cap = 3520
	if mode=="--shovel":cap = 2420
	if mode=="--pick-angle":cap = 1050
	if mode=="--pick-grip":cap = 6000
	if mode=="--diagonal":cap = 3100
	if mode=="--wrist":cap = 5184
	if detail:cap = 152
	if arcs or rack:cap = 4224 if arcs else 3328
	if stances:cap = 2160
	check(size > 0 and size <= cap*1024, "encoded size")
	var video := PackedByteArray()
	while not failures and video.size() < size:
		var chunk := io.get_buffer(mini(32768,size-video.size()))
		if chunk.is_empty(): break
		video.append_array(chunk)
	io.close()
	check(video.size()==size and video.slice(4,8).get_string_from_ascii()=="ftyp","complete MP4")
	if failures: return
	var name := "encounter.mp4" if encounter else "drag.mp4"
	if "--civilian-drag-hits" in args: name = "drag-hits.mp4"
	if "--civilian-limp-hits" in args: name = "limp-hits.mp4"
	if "--civilian-lab-film" in args: name = "lab.mp4"
	if "--civilian-turn-film" in args: name = "turns.mp4"
	if "--civilian-limb-film" in args: name = "crawl.mp4"
	if "--civilian-force-film" in args: name = "impacts.mp4"
	if "--civilian-weight-film" in args: name = "weight.mp4"
	if handling:name = "handling.mp4"
	if contact:name = "contact.mp4"
	if hatchet:name = "hatchet-contact.mp4" if short_chop else "hatchet.mp4"
	if detail:name = "hatchet-detail.mp4"
	if vocal:name = "zombie-a.mp4"
	if "--civilian-pick-film" in args:name = "pickaxe.mp4"
	if "--civilian-haft-film" in args:name = "haft.mp4"
	if "--civilian-flow-film" in args:name = "handling-flow.mp4"
	if arcs or rack:name = "swings.mp4" if arcs else "rack.mp4"
	if stances:name = "crouch-poses.mp4"
	if mode=="--body":name = "pick-views.mp4"
	if mode=="--axe":name = "axe-views.mp4"
	if mode=="--shovel":name = "shovel.mp4"
	if mode=="--pick-angle":name = "pickaxe-follow-through.mp4"
	if mode=="--pick-grip":name = "pickaxe-wide-grip.mp4"
	if mode=="--diagonal":name = "pickaxe-diagonal.mp4"
	if mode=="--wrist":name = "two-handed-grips.mp4"
	var out := FileAccess.open(receipt.path_join(name),FileAccess.WRITE)
	check(out != null and out.store_buffer(video),"write video")
	print("MOTION frames=",frames.size()," bytes=",size)

func reaction_sheet(study:Node) -> void:
	var sheet := Image.create_empty(1728,1080,false,Image.FORMAT_RGB8)
	for fast in [false,true]:
		study.pursuit = fast
		var a := Impact.first(fast)
		var b := Impact.second(fast)
		var c := Impact.fatal(fast)
		var ticks := [1.71,2.4,2.53,2.65,2.79,2.93,3.04,3.16,a+.14,a+.33,b+.14,b+.53,
			c,c+.117,c+.27,c+.39,c+.49,c+.61,c+.73,c+.83,c+.95,c+1.16,c+1.39,c+2.]
		if not fast: ticks.sort()
		var index := 0
		var review := Review.new()
		for i in 720:
			var t := (i+1)*DT
			study.play_at(t)
			review.observe(t,fast,study.motion)
			if index >= ticks.size() or t < ticks[index]: continue
			for warm in 2: await RenderingServer.frame_post_draw
			var view := stage.get_texture().get_image()
			view.convert(Image.FORMAT_RGB8)
			view.resize(270,180,Image.INTERPOLATE_LANCZOS)
			sheet.blit_rect(view,Rect2i(27,0,216,180),Vector2i(index%8*216,(index/8+int(fast)*3)*180))
			index += 1
		check(index==ticks.size(),"pose coverage")
		review.report(self,fast)
		rest_contact(study.actor)
	var data := sheet.save_jpg_to_buffer(.9)
	check(data.size()>0 and data.size()<=416*1024,"reaction sheet size")
	if not failures:
		var out := FileAccess.open(receipt.path_join("poses.jpg"),FileAccess.WRITE)
		check(out != null and out.store_buffer(data),"write reaction sheet")

# Read back the skinned mesh once at rest, outside timing. Bone
# proxies alone can miss a hovering coat or a buried cap.
func mesh_minimum(actor:Skeleton3D) -> Dictionary:
	var model := actor.get_node("Skin") as MeshInstance3D
	var skin := model.skin
	var bones:Array[Transform3D]
	for i in skin.get_bind_count():
		bones.append(actor.get_bone_global_pose(skin.get_bind_bone(i))*skin.get_bind_pose(i))
	var result := {}
	for s in model.mesh.get_surface_count():
		var a := model.mesh.surface_get_arrays(s)
		var points:PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var ids:PackedInt32Array = a[Mesh.ARRAY_BONES]
		var weights:PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
		var h := 2.
		var lowest := -1
		for i in points.size():
			var y := 0.
			for k in 4:
				if weights[i*4+k] > 0.:
					y += weights[i*4+k]*(bones[ids[i*4+k]]*points[i]).y
			if y<h:
				lowest = i
				h = y
		var label:String = model.mesh.surface_get_name(s).get_slice("_",0)
		if label.begins_with("Boot") and h<-.009 and lowest>=0:
			var boot := actor.get_bone_global_pose(actor.find_bone("Foot_"+label.right(1)))
			var vertex := Vector3.ZERO
			for k in 4:
				if weights[lowest*4+k]>0.:
					vertex += (bones[ids[lowest*4+k]]*points[lowest])*weights[lowest*4+k]
			print("SOLE ",label," ground=",h," joint=",boot.origin.y," basis y=",boot.basis.transposed().y," local=",boot.affine_inverse()*vertex)
		result[label] = mini(result.get(label,2000),roundi(h*1000))
	var cap := actor.get_node("Eyes/Cap") as MeshInstance3D
	var hat := actor.get_bone_global_pose(actor.find_bone("Head"))*cap.transform
	var vertices:PackedVector3Array = cap.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	for point in vertices: result.Cap = mini(result.get("Cap",2000),roundi((hat*point).y*1000))
	return result

func rest_contact(actor:Skeleton3D) -> void:
	var result := mesh_minimum(actor)
	print("IMPACT resting mesh mm=",result)
	check(result.values().min()>=-4 and result.Torso<=5,"resting floor contact")
	check(mini(result.Head,result.Cap)<=7,"head supported")

func yard_run(turns:=false,limbs:=false,forces:=false,closeup:=false,weight:=false,handling:=false,hatchet:=false) -> void:
	var film_mode := "--civilian-lab-film" in args or "--civilian-turn-film" in args or "--civilian-limb-film" in args or "--civilian-force-film" in args
	if weight: film_mode = "--civilian-weight-film" in args
	var control := "--civilian-lab-control" in args
	var seen := PackedInt32Array()
	var previous := -1
	if not control:
		for file in ["infected/pressure","infected/lab_actor","infected/actions","infected/struggle","anatomy/pickaxe","anatomy/pick_stone","anatomy/yard_study"]:
			var source:String = LAB+file+".gd"
			var script := load(source) as Script
			if not script or not script.can_instantiate():
				check(false,"yard script "+source)
				return
	stage.size = Vector2i(1056,704) if film_mode else Vector2i(640,480)
	if handling: stage.size = Vector2i(1080,720) if "--civilian-handling-film" in args else Vector2i(720,480)
	if "--civilian-surfaces-crouch-view" in args:stage.size = Vector2i(1920,1080)
	if "--civilian-handling-contact" in args or "--civilian-hatchet-contact" in args:stage.size = Vector2i(960,640)
	if "--civilian-hatchet-film" in args or "--civilian-voice-film" in args or "--civilian-pick-film" in args:stage.size = Vector2i(1056,704)
	if "--civilian-arc-film" in args:stage.size = Vector2i(960,640)
	if "--civilian-haft-film" in args:stage.size = Vector2i(960,640)
	if "--civilian-flow-film" in args:stage.size = Vector2i(720,480)
	if "--civilian-arc-tools" in args:stage.size = Vector2i(528,352)
	var yard = load(LAB+"yard.tscn").instantiate()
	if not pick_views.is_empty():
		var axe_trial := pick_views.begins_with("--civilian-surfaces-axe")
		yard.shovel_study = pick_views.begins_with("--civilian-surfaces-axe-spade") and not pick_views.ends_with("-ref")
		yard.wrist_study = yard.shovel_study or pick_views.begins_with("--civilian-surfaces-axe-wrist") and (not pick_views.ends_with("-ref") or pick_views.ends_with("-load-ref"))
		yard.axe_study = axe_trial and not pick_views.ends_with("-base")
		var hands_trial := pick_views.begins_with("--civilian-surfaces-hands")
		yard.steady_hands = axe_trial or (hands_trial and not pick_views.ends_with("-base"))
		yard.single_pass_arms = axe_trial or hands_trial or "-depth" in pick_views
		yard.body_study = axe_trial or hands_trial or not pick_views.ends_with("-base")
	# Keep previous studies on their respective reference performances.
	for arg in args:
		if arg.begins_with("--civilian-surfaces") and not arg.ends_with("-before"):yard.material_contacts = true
		if arg.begins_with("--civilian-flow"):yard.prior_drive = true
		if arg.begins_with("--civilian-arc") or arg.begins_with("--civilian-haft"):
			yard.archive_swings = true
	yard.resistant_zombie = weight and "--civilian-weight-before" not in args
	yard.upright_zombie = handling or "--civilian-weight-posture" in args or "--civilian-weight-posture-sheet" in args
	yard.study_gait = true
	yard.survivor_study = true
	stage.add_child(yard)
	yard.set_physics_process(false)
	yard.set_process(false)
	yard.command(KEY_P)
	yard.character.interpolate_motion = false
	yard.character.hands = false
	yard.warp(0)
	yard.character.look_yaw = PI
	yard.character.look_pitch = -.13
	yard.player.reset_at(Vector3(-2.6,0.,6.),PI)
	yard.character.reset_pose()
	yard.hud.get_parent().visible = film_mode and not (turns or limbs or forces or weight)
	if handling:
		yard.character.third = false
		yard.character.hands = true
	elif turns or limbs or forces or weight: yard.character.third = true
	check(not yard.interactive and yard.character.settings_path.is_empty(),"isolated lab settings")
	var cost = load("res://tests/study_tool_actions.gd").new()
	cost.suite = self
	cost.viewport = stage.get_viewport_rid()
	cost.measure = true
	cost.meter = ClassDB.instantiate("NativeResourceUsage")
	RenderingServer.viewport_set_measure_render_time(cost.viewport,true)
	for warm in 12:
		await physics_frame
		yard._physics_process(DT)
		yard.character.present(1.,DT)
		await RenderingServer.frame_post_draw
	var frames:Array[PackedByteArray]
	var sum := Vector3.ZERO
	var chase_peak := 0.
	var chase_low := 10.
	if not control:
		var before := OS.get_static_memory_usage()
		var start := Time.get_ticks_usec()
		yard.command(KEY_F1)
		print("YARD bind us=",Time.get_ticks_usec()-start," retained=",OS.get_static_memory_usage()-before)
		if not yard.get("infected"):
			check(false,"F1 encounter")
			return
	if handling:
		var pick := false
		for arg in args:
			if arg.begins_with("--civilian-pick"):pick = true
		var path := "res://tests/hatchet_study.gd" if hatchet else "res://tests/handling_study.gd"
		for arg in args:
			if arg.begins_with("--civilian-arc"):path = "res://tests/swing_study.gd"
			if arg.begins_with("--civilian-haft"):path = "res://tests/haft_study.gd"
			if arg.begins_with("--civilian-flow"):path = "res://tests/flow_study.gd"
			if arg.begins_with("--civilian-drive") or arg.begins_with("--civilian-surfaces"):path = "res://tests/pick_drive.gd"
		var script := load("res://tests/pickaxe_study.gd" if pick else path) as GDScript
		check(script!=null and script.can_instantiate(),"handling check available")
		if not failures: await script.new().run(self,yard,cost)
		return
	if weight:
		if "--civilian-weight-posture-pair" in args: await posture_pair(yard)
		else: await weight_route(yard,cost,film_mode)
		return
	if forces:
		await force_route(yard,cost,film_mode,film_mode or closeup)
		if closeup:
			await impact_interactions(yard)
		elif "--civilian-force" in args and not failures:
			# Match the film's fresh actor and player, including the
			# warmup and the same ordinary third-person starting pose.
			yard.free()
			await physics_frame
			await yard_run(false,false,true,true)
		return
	if limbs:
		await injury_route(yard,cost,film_mode)
		return
	if turns:
		await turning_route(yard,cost,film_mode)
		return
	cost.start_cost()
	for i in 720:
		await physics_frame
		if film_mode:
			# Remain within reach after the hook to show the follow-up.
			yard.character.look_pitch = -.13-.215*smoothstep(260.,353.,i)-.11*smoothstep(520.,600.,i)
			if i==115: yard.command(KEY_U)
			if i==588:
				yard.command(KEY_O)
				yard.keys[KEY_S] = true
			if i==657: yard.keys.erase(KEY_S)
		else:
			if i == 115: yard.command(KEY_U)
			if i == 264: yard.command(KEY_O)
			# Cut the follow-up short at the actual grip, before bite damage.
			if not control and yard.infected.pressure.caught: yard.command(KEY_BACKSPACE)
		cost.begin_tick()
		yard._physics_process(DT)
		yard.character.present(1.,DT)
		cost.end_tick()
		sum += yard.player.position
		if not control:
			var foe = yard.infected
			if not foe or not foe.actor:
				check(false,"encounter lost")
				return
			if previous != foe.state:
				seen.append(foe.state)
				previous = foe.state
				print("STEP ",i," ",foe.STATES[foe.state]," d=",snappedf(foe.distance,.01)," nav=",foe.route_state," hp=",foe.player_hp)
			if foe.state==foe.CHASE and foe.travelled>1.91 and foe.distance>1.7:
				chase_peak = maxf(chase_peak,foe.speed)
				chase_low = minf(chase_low,foe.speed)
			if i==60 and foe.age < .95:
				check(false,"encounter clock")
				return
		if i%2 == 1:
			await RenderingServer.frame_post_draw
			cost.sample_draw()
			if film_mode: frames.append(stage.get_texture().get_image().save_jpg_to_buffer(.93))
	cost.log_cost("YARD 720 control=%s path=%s" % [control,sum])
	if not control:
		var foe = yard.infected
		print("YARD seen=",seen," travel=",foe.travelled," work=",foe.work," max=",foe.max_work,
			" rays=",foe.probes," guards=",foe.guards," swings=",foe.attempts," contacts=",foe.contacts)
		for phase in [foe.ALERT,foe.TURN,foe.DRAG,foe.CHASE,foe.HIT,foe.STAGGER,foe.ATTACK]:
			check(phase in seen,"missing "+foe.STATES[phase])
		check(foe.guards>0 and foe.max_work<=48 and foe.travelled>6.,"supported approach")
		print("YARD footwork=",foe.pressure.planted_ticks," drift=",foe.pressure.turn_slip," swipes=",foe.pressure.swipes," clutches=",foe.pressure.clutches)
		check(foe.pressure.planted_ticks>=32 and foe.pressure.turn_slip<.001,"turn support foot")
		print("YARD speed=",Vector2(chase_low,chase_peak)," bites=",foe.pressure.bites," hp=",foe.player_hp)
		check(foe.contacts==1 and foe.attempts==1,"one swipe")
		if film_mode:
			check(foe.pressure.bites==1 and foe.player_hp==72,"follow-up bite")
		else:
			check(foe.pressure.clutches==1 and foe.pressure.bites==0 and foe.player_hp==90 \
				and foe.FALL in seen and foe.DEAD in seen,"interrupted follow-up")
			check(foe.hp==0 and foe.collision_layer==0,"death release")
			await lab_interactions(yard)
	if film_mode: encode(frames,true)

func lab_interactions(yard:Node) -> void:
	yard.command(KEY_T)
	await physics_frame
	yard._physics_process(DT)
	var foe = yard.infected
	check(foe.hp==100 and foe.player_hp==100 and foe.collision_layer!=0 and foe.get_collision_mask_value(1),"restart")
	yard.pause_lab(true)
	var paused_at:float = foe.age
	yard.command(KEY_BACKSPACE)
	yard._physics_process(DT)
	check(foe.age==paused_at and foe.hp==100,"paused")
	yard.pause_lab(false)
	# A solid screen between the two must prevent acquisition.
	var screen := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(3.,2.4,.15)
	shape.shape = box
	screen.add_child(shape)
	yard.add_child(screen)
	screen.position = Vector3(-2.6,1.2,9.)
	await physics_frame
	yard.command(KEY_T)
	await practice(yard,12)
	check(foe.state==foe.LOST and foe.travelled==0.,"screen blocks detection")
	screen.free()
	await physics_frame
	# Step out during a committed swing. The live contact must miss.
	yard.player.reset_at(Vector3(-2.6,0.,12.63),PI)
	yard.character.reset_pose()
	for i in 110:
		if foe.attack>.25: break
		await practice(yard,1)
	check(foe.state==foe.ATTACK and foe.attempts==0,"windup before contact")
	check(foe.travelled>.15 and foe.guards>0,"step around at close range")
	var locked:float = foe.rotation.y
	yard.player.reset_at(Vector3(-2.6,0.,9.),PI)
	yard.character.reset_pose()
	await practice(yard,60)
	check(is_equal_approx(foe.rotation.y,locked) and foe.attempts==1 and foe.contacts==0 and foe.player_hp==100,"dodged swipe")
	# Exercise the real right straight, then change aim and use the rack.
	yard.command(KEY_T)
	await practice(yard,1)
	yard.player.reset_at(Vector3(-2.6,0.,12.68),PI)
	yard.character.look_pitch = -.28
	yard.character.hands = true
	yard.character.reset_pose()
	await practice(yard,35)
	# Follow the sidestep rather than aiming at the original spawn point.
	var line:Vector3 = foe.position-yard.player.position
	yard.character.look_yaw = atan2(-line.x,-line.z)
	yard.request_straight()
	check(yard._punch.active,"right straight started")
	await practice(yard,31)
	print("YARD punch hp=",foe.hp," arms=",foe.injury.arms," legs=",foe.injury.leg_hits)
	check(foe.hp==88 and foe.injury.arms!=0 and foe.injury.leg_hits==0,"punch intercepted by arm")
	yard.character.look_yaw = 0.
	yard.request_straight()
	await practice(yard,32)
	check(foe.hp==88,"off-target punch")
	line = foe.position-yard.player.position
	yard.character.look_yaw = atan2(-line.x,-line.z)
	yard._select_sample(2)
	await practice(yard,40)
	check(yard._can_use() and yard.body.gripping,"hatchet ready")
	yard._motion.start(yard.character,false)
	await practice(yard,51)
	print("YARD melee hp=",foe.hp," contact=",foe.contacts," state=",foe.STATES[foe.state])
	check(foe.hp==38 and foe.state==foe.STAGGER,"one heavy torso contact from hatchet")
	yard.character.look_yaw = 0.
	await practice(yard,21)
	yard._motion.start(yard.character,false)
	await practice(yard,42)
	check(foe.hp==38,"off-target hatchet")
	yard.command(KEY_T)
	await practice(yard,237)
	print("YARD restarted ",foe.STATES[foe.state]," p=",foe.position," nav=",foe.route_state," pace=",foe.speed)
	check(foe.state==foe.CHASE,"uninterrupted pursuit")
	yard.command(KEY_BACKSPACE)
	await practice(yard,116)
	check(foe.state==foe.DEAD and foe.forward_fall,"chase death")
	for reaction in ["hold","retreat","interrupt"]:
		yard.command(KEY_T)
		await practice(yard,1)
		yard.player.reset_at(Vector3(-2.6,0.,12.725),PI)
		yard.character.reset_pose()
		for i in 146:
			if foe.pressure.clutches>0: break
			await practice(yard,1)
		check(foe.pressure.caught and foe.player_hp==100,"two hands before bite")
		if reaction=="retreat": yard.keys[KEY_S]=true
		if reaction=="interrupt": yard.command(KEY_U)
		await practice(yard,38)
		yard.keys.erase(KEY_S)
		print("YARD ",reaction," HP=",foe.player_hp," bites=",foe.pressure.bites," escapes=",foe.pressure.dodges)
		check(foe.player_hp==(82 if reaction=="hold" else 100),"bite "+reaction)
	yard.command(KEY_F1)
	check(not yard.infected and not yard.player.get_collision_mask_value(17),"leave")

func practice(yard:Node,ticks:int) -> void:
	for i in ticks:
		await physics_frame
		yard._physics_process(DT)
		yard.character.present(1.,DT)
		yard.animate_hands(DT)

func turning_route(yard:Node,cost:RefCounted,film_mode:bool) -> void:
	var foe = yard.infected
	var before := "--civilian-turn-before" in args
	foe.pressure.moving_turns = not before
	var frames:Array[PackedByteArray]
	var previous:Vector3 = foe.position
	var last_yaw:float = foe.rotation.y
	var frozen_yaw := 0.
	var first_angle := 0.
	var low_hip := INF
	var first := -1
	var moving := 0
	var stopped := 0
	var closed := 0.
	var opening := 0.
	var behind := false
	var crossing := 0.
	var trace := Vector3.ZERO
	var initial:Vector3 = foe.position
	var view := Camera3D.new()
	stage.add_child(view)
	view.current = true
	view.fov = 40.
	cost.start_cost()
	for i in 720:
		await physics_frame
		# Sidestep, sprint past A, then cut back across his path.
		match i:
			146:
				yard.keys[KEY_A] = true
				yard.keys[KEY_SHIFT] = true
			163: yard.keys.erase(KEY_A)
			190: yard.keys[KEY_W] = true
			245: yard.keys.erase(KEY_W)
			266: yard.keys[KEY_D] = true
			284: yard.keys.clear()
			300: yard.character.look_yaw = 0.
		cost.begin_tick()
		yard._physics_process(DT)
		yard.character.present(1.,DT)
		cost.end_tick()
		trace += yard.player.position
		var step:Vector3 = foe.position-previous
		step.y = 0.
		var to_player:Vector3 = yard.player.position-foe.position
		to_player.y = 0.
		var angle:float = (-foe.basis.z).angle_to(to_player)
		if angle>1.8 and i>190: behind = true
		if step.length()>.0005 and first<0:
			first = i
			first_angle = angle
		if step.length()<=.0005: frozen_yaw += absf(angle_difference(last_yaw,foe.rotation.y))
		last_yaw = foe.rotation.y
		if i<65: opening += step.length()
		if i==60: closed = initial.z-foe.position.z
		if i>190 and angle>.42 and foe.attack<0.:
			crossing += step.length()
		if foe.state==foe.TURN:
			low_hip = minf(low_hip,foe.actor.get_bone_pose_position(foe.gait.joints.Pelvis).y)
			if step.length()>.0005: moving += 1
			else: stopped += 1
		if i%60==0: print("TURN ",i," ",foe.STATES[foe.state]," at=",foe.position," player=",yard.player.position," angle=",angle)
		previous = foe.position
		if i%2 == 1:
			var follow := smoothstep(410.,565.,float(i))
			var focus:Vector3 = foe.position+Vector3.UP*.90+to_player.limit_length(1.)*(.25+.28*follow)
			var yaw := lerpf(-.81,-1.69,smoothstep(0.,260.,float(i)))+.74*follow
			var span := 3.75+2.42*_crossing_view(i)
			view.position = focus+Vector3(0.,.70+1.68*_crossing_view(i),-span).rotated(Vector3.UP,yaw)
			view.look_at(focus)
			await RenderingServer.frame_post_draw
			cost.sample_draw()
			if film_mode: frames.append(stage.get_texture().get_image().save_jpg_to_buffer(.93))
	cost.log_cost("YARD turn path=%s" % trace)
	print("YARD first=",first," opening=",opening," closing=",closed," moving=",moving," stopped=",stopped," behind=",behind," crossing=",crossing)
	print("YARD first_angle=",rad_to_deg(first_angle)," stationary_degrees=",rad_to_deg(frozen_yaw)," low_hip=",low_hip)
	print("YARD work=",foe.work," guards=",foe.guards," rays=",foe.probes," hits=",foe.contacts," bites=",foe.pressure.bites)
	print("YARD planted=",foe.pressure.planted_ticks," drift=",foe.pressure.turn_slip)
	check(behind and foe.max_work<=48 and foe.contacts==1 and foe.pressure.bites==1,"crossing and renewed pursuit")
	if before:
		check(first>70 and stopped>80 and opening==0. and frozen_yaw>PI,"reproduce stationary pivot")
	else:
		check(first>=0 and first<15 and first_angle>PI*.5 and closed>.3,"close distance in first second")
		check(moving>=50 and stopped==0 and crossing>.45 and frozen_yaw<.001,"continuous moving turn")
		check(foe.pressure.planted_ticks==moving and foe.pressure.turn_slip<.001,"moving turn support foot")
	if film_mode: encode(frames,true)

static func _crossing_view(i:int) -> float:
	return smoothstep(111.,201.,float(i))*(1.-smoothstep(315.,449.,float(i)))

func injury_route(yard:Node,cost:RefCounted,film_mode:bool) -> void:
	var foe = yard.infected
	var before := "--civilian-limb-before" in args
	# Keep the historical injury comparison on its authored final pose.
	# The force-lab route repeats these same inputs with Jolt enabled.
	if "--civilian-force-lab" not in args: foe.impact = null
	if before: foe.injury = null
	var review := "--civilian-limb-sheet" in args
	var tiles := [71,107,145,167,193,213,237,259,281,295,307,323,337,353,377,405,437,467,501,537,581,617,637,669]
	var sheet := Image.create_empty(1728,864,false,Image.FORMAT_RGB8) if review else null
	var ground := INF
	var low_tick := 0
	var limping := 0
	var max_limp := 0.
	var fell := false
	var crawl := false
	var frames:Array[PackedByteArray]
	var view := Camera3D.new()
	stage.add_child(view)
	view.current = true
	view.fov = 39.
	var trace := Vector3.ZERO
	var last := -1
	cost.start_cost()
	for i in 720:
		await physics_frame
		if i==1:
			yard.player.reset_at(Vector3(-2.6,.004,7.7),PI)
			yard.character.reset_pose()
		if i==373: yard.keys[KEY_A]=true
		if i==384: yard.keys.erase(KEY_A)
		cost.begin_tick()
		if i==82 or i==169 or i==271:
			if before: foe.receive(10,false,-1. if i==169 else 1.)
			else: yard.command(KEY_PERIOD if i==82 else (KEY_BRACKETLEFT if i==169 else KEY_BRACKETRIGHT))
		yard._physics_process(DT)
		yard.character.present(1.,DT)
		cost.end_tick()
		trace += yard.player.position
		if not before:
			if foe.state==foe.LIMP:
				limping += 1
				max_limp = maxf(max_limp,foe.speed)
			if foe.state==foe.BUCKLE: fell = true
			if foe.state==foe.CRAWL: crawl = true
			if foe.injury.down>=foe.Injury.RISE:
				var low:float = foe.gait.fall.support(foe.gait,true,true)
				if low<ground:
					ground = low
					low_tick = i
		if last!=foe.state or i%120==0:
			last = foe.state
			print("INJ ",i," ",foe.STATES[last]," d=",snappedf(foe.distance,.01)," sp=",snappedf(foe.speed,.01)," hp=",foe.hp," player=",foe.player_hp)
		if i%2==1:
			var down := smoothstep(269.,340.,float(i))
			var end := smoothstep(485.,654.,float(i))
			# Cut across the lane before the fall so the player never
			# crosses the lens and the supporting arm stays visible.
			var yaw := lerpf(-.88,-1.35,smoothstep(0.,245.,float(i)))
			if i>=263: yaw = lerpf(.93,1.36,smoothstep(263.,458.,float(i)))+.41*end
			var focus:Vector3 = foe.position+Vector3.UP*(.88-.56*down)+Vector3.FORWARD*(.15+.31*end)
			view.position = focus+Vector3(0.,.49+.46*down,-3.67+.75*down-.15*end).rotated(Vector3.UP,yaw)
			view.look_at(focus)
			await RenderingServer.frame_post_draw
			cost.sample_draw()
			if film_mode: frames.append(stage.get_texture().get_image().save_jpg_to_buffer(.93))
			if review and i in tiles:
				var capture := stage.get_texture().get_image()
				capture.convert(Image.FORMAT_RGB8)
				capture.resize(288,216,Image.INTERPOLATE_LANCZOS)
				var tile := tiles.find(i)
				sheet.blit_rect(capture,Rect2i(0,0,288,216),Vector2i((tile%6)*288,(tile/6)*216))
				if i in [353,405,467,537,637]:
					var floor_mm := mesh_minimum(foe.actor)
					print("MESH ",i," ",floor_mm)
					check(floor_mm.values().min()>=-4 and floor_mm.BootL<=6 and floor_mm.HandR<=6,"prone mesh support")
	cost.log_cost("YARD injury path=%s" % trace)
	print("YARD work=",foe.work," guards=",foe.guards," rays=",foe.probes," hits=",foe.contacts," hp=",foe.hp," player=",foe.player_hp)
	check(foe.hp==70 and foe.max_work<=48,"injury inputs and navigation budget")
	if not before:
		print("YARD limp_ticks=",limping," max=",max_limp," pulled=",foe.injury.pulled," attempts=",foe.injury.attempts," bites=",foe.injury.bites," ground=",ground," tick=",low_tick)
		check(foe.injury.arms==2 and foe.gait.bad_leg<0. and foe.injury.leg_hits==2,"localized damage")
		check(ground>=-.004 and ground<=.01,"prone joint support")
		check(limping>=50 and max_limp<=1.06 and fell and crawl and foe.injury.pulled>1.3,"limp, fall and pursuit")
		check(foe.injury.bites>=1 and foe.player_hp==100-12*foe.injury.bites,"ankle bite damage")
		check(is_equal_approx(foe.collider.rotation.x,PI*.5) and is_equal_approx(foe.collider.shape.height,1.2),"horizontal body")
	if review:
		var data := sheet.save_jpg_to_buffer(.91)
		check(data.size()>0 and data.size()<=448*1024,"injury sheet size")
		if data.size()<=448*1024:
			var out := FileAccess.open(receipt.path_join("crawl.jpg"),FileAccess.WRITE)
			check(out!=null and out.store_buffer(data),"save injury sheet")
	if film_mode: encode(frames,true)
	if "--civilian-limbs" in args or "--civilian-force-lab" in args: await injury_interactions(yard)

func injury_interactions(yard:Node) -> void:
	var foe = yard.infected
	var wounds = foe.injury
	var hp:int = foe.player_hp
	for tick in 118:
		if foe.attack>=.18 and foe.attack<.43: break
		await practice(yard,1)
	check(foe.state==foe.LOW_BITE,"second ankle windup")
	var strikes:int = wounds.attempts
	var yaw:float = foe.rotation.y
	yard.keys[KEY_S] = true
	await practice(yard,26)
	yard.keys.clear()
	check(foe.player_hp==hp and wounds.attempts==strikes+1 and is_equal_approx(foe.rotation.y,yaw),"dodge locked ankle bite")
	yard.command(KEY_BACKSPACE)
	await practice(yard,118)
	check(foe.state==foe.DEAD and foe.collision_layer==0 and foe.actor.get_bone_global_pose(foe.gait.joints.Head).origin.y<.34,"prone death")
	print("YARD prone death=",foe.state," hp after dodge=",foe.player_hp," head=",foe.actor.get_bone_global_pose(foe.gait.joints.Head).origin.y)
	var final_pose := mesh_minimum(foe.actor)
	print("MESH death ",final_pose)
	if "--civilian-force-lab" in args:
		# A jointed body can roll onto the back or rest on an arm.
		var bottom:int = final_pose.values().min()+roundi(foe.actor.global_position.y*1000.)
		check(foe.ragdoll!=null and foe.ragdoll.links.size()==15 and bottom>=-25 and bottom<=10,"prone physical support")
	else:
		check(final_pose.values().min()>=-4 and final_pose.Torso<=6 and final_pose.Cap<=12,"prone death support")
	yard.command(KEY_T)
	await practice(yard,1)
	check(wounds.arms==0 and wounds.leg_hits==0 and wounds.down<0. and foe.gait.bad_leg==0. \
		and is_equal_approx(foe.collider.shape.height,1.74) and foe.collider.rotation.x==0.,"reset anatomy")
	await practice(yard,78)
	# Aim a short strike straight at the right knee and the left elbow.
	for arm in [false,true]:
		var id:int = foe.gait.joints.Forearm_L if arm else foe.gait.joints.Shin_R
		var center:Vector3 = foe.actor.global_transform*foe.actor.get_bone_global_pose(id).origin
		var origin := center+Vector3.FORWARD*.82
		check(wounds.aimed_hit(foe,origin,Vector3.BACK,1.1,false),"joint target")
	check(foe.hp==76 and wounds.arms==1 and foe.gait.bad_leg==1.,"joint localization")
	yard.command(KEY_BRACKETRIGHT)
	await practice(yard,96)
	var here:Vector3 = foe.position
	yard.player.reset_at(here-foe.basis.z*1.013,PI)
	yard.character.reset_pose()
	for tick in 60:
		if foe.attack>.19: break
		await practice(yard,1)
	check(foe.state==foe.LOW_BITE,"close bite start")
	yard.command(KEY_U)
	await practice(yard,27)
	check(foe.player_hp==100 and wounds.attempts==0 and foe.state==foe.HIT,"interrupt ankle bite")
	yard.command(KEY_PERIOD)
	yard.player.reset_at(here-foe.basis.z*2.7,PI)
	yard.character.reset_pose()
	await practice(yard,54)
	check(wounds.arms==3 and foe.position.distance_to(here)<.005,"no arms, no pull")
	# An uninjured arm can still swipe. Losing either arm rules out a grab.
	for key in [KEY_PERIOD,KEY_COMMA]:
		yard.command(KEY_T)
		await practice(yard,72)
		yard.command(key)
		yard.player.reset_at(foe.position-foe.basis.z*.89,PI)
		yard.character.reset_pose()
		await practice(yard,106)
		print("YARD arms=",wounds.arms," swipes=",foe.pressure.swipes," contacts=",foe.contacts," grabs=",foe.pressure.clutches)
		check(foe.pressure.clutches==0 and foe.contacts==1,"one-arm swipe")
	yard.command(KEY_T)
	await practice(yard,74)
	yard.command(KEY_COMMA)
	yard.command(KEY_PERIOD)
	yard.player.reset_at(foe.position-foe.basis.z*.74,PI)
	yard.character.reset_pose()
	await practice(yard,106)
	print("YARD standing bite attempts=",foe.attempts," contacts=",foe.contacts)
	check(foe.contacts==1 and foe.pressure.clutches==0,"standing bite without usable hands")
	yard.command(KEY_T)
	await practice(yard,76)
	yard.command(KEY_BRACKETLEFT)
	yard.command(KEY_BRACKETRIGHT)
	await practice(yard,98)
	check(wounds.pulled>.02 and wounds.arms==0,"two-arm crawl")
	var block := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	var wall := BoxShape3D.new()
	wall.size = Vector3(3.,2.2,.15)
	collider.shape = wall
	block.add_child(collider)
	yard.add_child(block)
	block.position = foe.position+Vector3(0.,1.1,-1.35)
	await practice(yard,2)
	here = foe.position
	await practice(yard,12)
	check(foe.state==foe.LOST and foe.position.distance_to(here)<.001 and wounds.bites==0,"screen stops crawler")
	block.free()
	await practice(yard,35)
	check(foe.position.distance_to(here)>.05,"recover visible target")
	yard.command(KEY_T)
	await practice(yard,1)
	yard.command(KEY_BRACKETRIGHT)
	yard.command(KEY_BRACKETLEFT)
	await practice(yard,12)
	yard.command(KEY_BACKSPACE)
	await practice(yard,117)
	check(foe.state==foe.DEAD and foe.actor.get_bone_global_pose(foe.gait.joints.Head).origin.y<.34,"fatal during fall")
	yard.command(KEY_F1)
	check(not yard.infected and not yard.player.get_collision_mask_value(17),"leave after crawl")

# Two bouts, first punch then axe, then a low chop and a finishing punch.
func force_route(yard:Node,cost:RefCounted,film:bool,turning:bool) -> void:
	var foe = yard.infected
	foe.pressure.rng.seed = 417
	var before := "--civilian-force-before" in args
	if before: foe.impact = null
	Engine.max_physics_steps_per_frame = 1
	var camera_rig := Camera3D.new()
	stage.add_child(camera_rig)
	camera_rig.current = true
	camera_rig.fov = 37.
	var frames:Array[PackedByteArray]
	var review := "--civilian-force-sheet" in args
	var sheet := Image.create_empty(1728,864,false,Image.FORMAT_RGB8) if review else null
	var tiles := [19,41,49,61,83,115,133,145,157,175,209,343]
	var trace := Vector3.ZERO
	var active := 0
	var pairs := 0
	var hits := 0
	var syncs := 0
	var error := 0.
	var worst := ""
	var bends := Vector2(4.,-4.)
	var previous := 0
	var first := 0
	var high := 0
	var last_frame := Engine.get_physics_frames()
	var skipped := 0
	cost.start_cost()
	var start:PackedInt64Array = cost.meter.thread_work()
	for i in 720:
		await physics_frame
		var t := i%360
		var second := i>=360
		skipped += maxi(0,Engine.get_physics_frames()-last_frame-1)
		last_frame = Engine.get_physics_frames()
		if t==0:
			yard.command(KEY_T)
			yard._select_sample(2 if second else 0)
		if t==1:
			foe.rotation.y = 0.
			foe.recovery = 4.
			foe.hp = 34 if second else 60
			yard.player.reset_at(Vector3(-2.6,.004,12.67),PI)
			yard.character.look_pitch = -.92 if second else -.12
			# The close-up take raises the fist to A's jaw. Leave the
			# fixed benchmark and its sheet on the original lower aim.
			if turning and not second: yard.character.look_pitch = -.025
			yard.character.reset_pose()
			previous = foe.hp
		if t==33 and not second: yard.request_straight()
		if t==9 and second: yard._motion.start(yard.character,false)
		if t==82:
			yard._select_sample(0 if second else 2)
			yard.character.look_pitch = -.32 if second else -.24
			if turning and second: yard.character.look_pitch = -.269
		if turning and second and t>=100:
			# Turn from the player's right through the finishing straight.
			yard.character.look_yaw = PI+.145*smoothstep(100.,122.,float(t))-.16*smoothstep(126.,136.,float(t))
		if t==99 and not second: yard._motion.start(yard.character,false)
		if t==122 and second: yard.request_straight()
		var began := Time.get_ticks_usec()
		cost.begin_tick()
		yard._physics_process(DT)
		yard.character.present(1.,DT)
		cost.end_tick()
		var took := Time.get_ticks_usec()-began
		high = maxi(high,took)
		trace += yard.player.position
		if t>1 and previous!=foe.hp:
			hits += 1
			check(i==[44,133,403,493][mini(hits-1,3)] and foe.hp==[35,0,10,0][mini(hits-1,3)],"contact mark and HP")
			if foe.impact:
				var id:int = foe.gait.joints.Thigh_L if i==403 else foe.gait.joints.Head
				check(foe.impact.bone==id and foe.impact.count==1+int(t>100),"localized contact once per swing")
				check((foe.impact.impulse.y < -20.)==(i==133 or i==403),"chop versus punch direction")
				print("FORCE bone=",foe.actor.get_bone_name(foe.impact.bone)," impulse=",foe.impact.impulse," lever=",foe.impact.lever)
			print("FORCE ",i," hp=",foe.hp," delta=",previous-foe.hp," arms=",foe.injury.arms," legs=",foe.injury.leg_hits," us=",took)
			previous = foe.hp
		if t==160: print("FORCE bout ",int(second)," hp=",foe.hp," third=",yard.third_ready()," msg=",foe.note)
		if t==359 and not second: first = foe.hp
		if foe.ragdoll and (review or turning):
			var parts = foe.ragdoll.links
			for link in parts:
				if link.parent_id<0: continue
				var parent = parts[link.parent_id]
				var separation:float = parent.to_global(link.joint_local).distance_to(link.to_global(-link.offset))
				if separation>error:
					error = separation
					worst = str(link.name,"@",i)
				if link.name in [&"Shin_L",&"Shin_R"]:
					var relative:Basis = parent.global_basis.transposed()*link.global_basis
					var angle := atan2(relative.z.y,relative.y.y)
					bends = Vector2(minf(bends.x,angle),maxf(bends.y,angle))
		if t==359 and foe.ragdoll:
			var doll = foe.ragdoll
			syncs += doll.updates
			check(doll.links.size()==15 and doll.get_child_count()==29 and doll.strikes==1,"15 parts, 14 joints, one impulse")
			check(doll.links[0].position.y<.34 and doll.links[2].position.y<.40,"hips and head grounded")
			if not turning: check(doll.stopped,"settled in the fixed comparison")
			print("FORCE body=",doll.links[0].position," head=",doll.links[2].position," us=",doll.build_us," updates=",doll.updates," asleep=",doll.stopped," struck=",doll.struck)
			if review or turning:
				print("BODY floor mm=",mesh_minimum(foe.actor)," joint drift mm=",error*1000.," at=",worst," bends=",bends)
				check(error<.05 and bends.x>-.16 and bends.y<2.58,"solver contact separation and knee flexion")
				error = 0.
				bends = Vector2(4.,-4.)
		active += int(Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS))
		pairs += int(Performance.get_monitor(Performance.PHYSICS_3D_COLLISION_PAIRS))
		if t%2==1:
			var drop := smoothstep(133.,232.,float(t))
			var orbit := smoothstep(144.,355.,float(t))
			var focus := Vector3(-2.6,.96,13.18)
			if t>=133:
				var hips:Vector3 = foe.actor.global_transform*foe.actor.get_bone_global_pose(foe.gait.joints.Pelvis).origin
				focus = focus.lerp(Vector3(hips.x,.24,hips.z),drop)
			var yaw := (1.24+1.48*orbit) if second else (-1.33+1.16*orbit)
			camera_rig.position = focus+Vector3(0.,.48+1.37*drop,-3.52+.84*drop).rotated(Vector3.UP,yaw)
			if not film and not review:
				# Identical input to culling and drawing for the paired runs.
				drop = smoothstep(131.,215.,float(t))
				focus = Vector3(-2.6,.96-.63*drop,13.18+.85*drop)
				yaw = (1.24+.24*drop) if second else (-1.33-.34*drop)
				camera_rig.position = focus+Vector3(0.,.48+.85*drop,-3.85-.47*drop).rotated(Vector3.UP,yaw)
			camera_rig.look_at(focus)
			await RenderingServer.frame_post_draw
			cost.sample_draw()
			if film: frames.append(stage.get_texture().get_image().save_jpg_to_buffer(.93))
			if review and t in tiles:
				var img := stage.get_texture().get_image()
				img.convert(Image.FORMAT_RGB8)
				img.resize(288,216,Image.INTERPOLATE_LANCZOS)
				var tile := tiles.find(t)+12*int(second)
				sheet.blit_rect(img,Rect2i(0,0,288,216),Vector2i((tile%6)*288,(tile/6)*216))
		if turning and t==359 and foe.ragdoll and not foe.ragdoll.stopped:
			# Keep the six-second cut fixed. On the additional angle
			# check the body for three more seconds off camera, with
			# gravity, collision and every unconstrained joint still live.
			var rest:Vector3 = foe.ragdoll.links[0].position
			var drift := 0.
			var extra := 0
			while not foe.ragdoll.stopped and extra<180:
				await practice(yard,1)
				extra += 1
				drift = maxf(drift,rest.distance_to(foe.ragdoll.links[0].position))
			last_frame = Engine.get_physics_frames()
			print("FORCE post-roll ticks=",extra," drift mm=",drift*1000.," asleep=",foe.ragdoll.stopped)
			check(drift<.04 and foe.ragdoll.stopped,"stable landing and natural sleep")
	var finish:PackedInt64Array = cost.meter.thread_work()
	cost.log_cost(("YARD sweep path=%s" if turning else "YARD force path=%s") % trace)
	print("FORCE all_cycles=",finish[0]-start[0]," thread_us=",finish[1]-start[1]," high_us=",high," active=",active," pairs=",pairs," skipped=",skipped," hits=",hits," hp=",first,"/",foe.hp)
	check(hits==4 and first==0 and foe.hp==0,"four actual contacts and two deaths")
	check(skipped==0 and (before or syncs>0),"all physics steps and both handoffs")
	print("FORCE rig updates=",syncs," transforms=",15*syncs)
	if review:
		var data := sheet.save_jpg_to_buffer(.89)
		check(data.size()>0 and data.size()<=448*1024,"force sheet bytes")
		if data.size()<=448*1024:
			var out := FileAccess.open(receipt.path_join("impacts.jpg"),FileAccess.WRITE)
			check(out!=null and out.store_buffer(data),"save impact sheet")
	if film: encode(frames,true)
	camera_rig.free()

# Follow-up tests run after the timed replay. They exercise real solver
# steps on the private lab viewport, with no keyboard or mouse input.
func impact_interactions(yard:Node) -> void:
	var foe = yard.infected
	var rig:Skeleton3D = foe.actor
	var j:Dictionary = foe.gait.joints
	var doll = foe.ragdoll
	check(doll!=null,"physical handoff")
	if not doll: return
	var old_mask:bool = foe._ragdoll_mask_before
	var hips:RigidBody3D = doll.links[0]
	check(doll.stopped and hips.is_resting(),"ragdoll comes to rest")
	var last:int = doll.updates
	await practice(yard,8)
	check(doll.updates==last,"no sleeping skin updates")
	# Hit the exposed arm. A ray aimed through the lower wrist can be
	# intercepted by the other limbs when he lands on his side.
	var arm = doll.part_for(j.Forearm_R)
	var other = doll.part_for(j.Forearm_L)
	if other.position.y>arm.position.y: arm = other
	var origin:Vector3 = arm.position+Vector3.UP*.43
	check(foe.injury.aimed_hit(foe,origin,Vector3.DOWN,.55,true,Vector3(12.,-19.,21.)),"follow-up hit")
	var contact:RigidBody3D = doll.get_node(doll.struck)
	var past := contact.position
	await practice(yard,6)
	print("FORCE wake ",doll.struck," moved mm=",past.distance_to(contact.position)*1000.)
	check(doll.strikes==2 and doll.updates>last and past.distance_to(contact.position)>.001 and foe.hp==0,"follow-up wakes the body without new damage")
	yard.command(KEY_T)
	await practice(yard,1)
	check(not is_instance_valid(hips) and not foe.ragdoll and yard.player.get_collision_mask_value(19)==old_mask,"restart frees bodies and restores masks")
	var force = foe.impact
	var normal := Vector3.BACK
	var left:Vector3 = force.strike(yard.player,normal,false)
	var axe:Vector3 = force.strike(yard.player,normal,true)
	check(axe.length()>left.length()*2. and axe.y<left.y-15.,"different swing load and angle")
	force.windup(yard.player,0.,true,DT)
	force.windup(yard.player,.055,true,DT)
	var swept:Vector3 = force.strike(yard.player,normal,false)
	force.windup(yard.player,0.,false,DT)
	check(swept.y>left.y+1. and left.is_equal_approx(force.strike(yard.player,normal,false)),"windup and release")
	# Same initial posture, same force. Only reverse the contact offset.
	var yaw := Vector2.ZERO
	for side in [-1.,1.]:
		foe.restart()
		var base:Transform3D = rig.get_bone_global_pose(j.Chest)
		var point:Vector3 = rig.global_transform*(rig.get_bone_global_pose(j.Pelvis).origin+Vector3(.17*side,.36,-.1))
		force.begin(foe,j.Chest,point,rig.global_basis*Vector3.BACK*29.)
		force.apply(foe.gait,.1)
		var changed:Basis = rig.get_bone_global_pose(j.Chest).basis*base.basis.transposed()
		yaw[int(side>0.)] = changed.get_euler().y
	check(yaw.x>.15 and yaw.y<-.15,"offset reverses torso twist")
	print("FORCE chest yaw radians=",yaw," swept=",swept)
	foe.restart()
	var head:Transform3D = rig.get_bone_global_pose(j.Head)
	yard.command(KEY_BACKSPACE)
	doll = foe.ragdoll
	doll.follow()
	check(rig.get_bone_global_pose(j.Head).is_equal_approx(head),"continuous head pose on handoff")
	await practice(yard,12)
	yard.pause_lab(true)
	var paused_at:Vector3 = doll.links[0].position
	await practice(yard,10)
	check(paused_at.is_equal_approx(doll.links[0].position) and doll.suspended,"freeze during fall")
	yard.pause_lab(false)
	await practice(yard,19)
	check(paused_at.distance_to(doll.links[0].position)>.05,"resume fall")
	for tick in [12,103]:
		yard.command(KEY_T)
		await practice(yard,1)
		yard.command(KEY_BRACKETLEFT)
		yard.command(KEY_BRACKETRIGHT)
		await practice(yard,tick)
		yard.command(KEY_BACKSPACE)
		await practice(yard,142)
		var y:float = rig.get_bone_global_pose(j.Head).origin.y
		var floor_mm := mesh_minimum(rig)
		print("FORCE low ",tick," skull=",y," floor=",floor_mm," resting=",foe.ragdoll.stopped)
		check(foe.hp==0 and foe.state==foe.DEAD and y<.40 and y>0. and foe.ragdoll.links.size()==15,"death during collapse and crawl")
	var skull:RigidBody3D = foe.ragdoll.links[2]
	yard.command(KEY_F1)
	check(not is_instance_valid(skull) and not yard.infected and yard.player.get_collision_mask_value(19)==old_mask,"leave lab cleanly")

# Seed 417, full yard approach followed by one fixed close exchange.
# Both studies get identical inputs, including the player gesture marks.
func posture_pair(yard:Node) -> void:
	var sheet := Image.create_empty(1280,960,false,Image.FORMAT_RGB8)
	var side := Camera3D.new()
	stage.add_child(side)
	side.fov = 36.
	var reference := Vector3.ZERO
	var camera := Transform3D.IDENTITY
	for column in 2:
		if column:
			yard.command(KEY_F1)
			await physics_frame
			yard.upright_zombie = true
			yard.command(KEY_F1)
		yard.character.third = false
		yard.character.hands = true
		yard.view.current = true
		await practice(yard,355)
		var foe = yard.infected
		check(foe.gait.upright_build==(column==1) and foe.state==foe.CHASE,"compare the two limping approaches")
		print("WEIGHT view column=",column," distance=",foe.distance," fov=",yard.view.fov," eye=",yard.view.global_position)
		if column==0:
			reference = foe.position
			camera = yard.view.global_transform
		else:
			check(foe.position.distance_to(reference)<.001 and camera.is_equal_approx(yard.view.global_transform),"same range, position and player camera")
		await RenderingServer.frame_post_draw
		var tile := stage.get_texture().get_image()
		tile.convert(Image.FORMAT_RGB8)
		sheet.blit_rect(tile,Rect2i(0,0,640,480),Vector2i(column*640,0))
		# Change only the presentation. Keep both actors at the same tick.
		yard.character.third = true
		yard.character.hands = false
		yard.character.reset_pose()
		yard.character.sample(DT)
		yard.character.present(1.,DT)
		side.current = true
		var focus:Vector3 = (foe.position+yard.player.position)*.5+Vector3.UP*.94
		side.position = focus+Vector3(3.55,.28,-.38)
		side.look_at(focus)
		await RenderingServer.frame_post_draw
		tile = stage.get_texture().get_image()
		tile.convert(Image.FORMAT_RGB8)
		sheet.blit_rect(tile,Rect2i(0,0,640,480),Vector2i(column*640,480))
	var data := sheet.save_jpg_to_buffer(.87)
	check(data.size()>0 and data.size()<=256*1024,"stance pair size")
	if not failures:
		var out := FileAccess.open(receipt.path_join("stance.jpg"),FileAccess.WRITE)
		check(out!=null and out.store_buffer(data),"save stance pair")
	side.free()

func weight_route(yard:Node,cost:RefCounted,film:bool) -> void:
	Engine.max_physics_steps_per_frame = 1
	var foe = yard.infected
	var rig:Skeleton3D = foe.actor
	var j:Dictionary = foe.gait.joints
	var cam := Camera3D.new()
	stage.add_child(cam)
	cam.current = true
	cam.fov = 36.
	var frames:Array[PackedByteArray]
	var high := 0.
	var swipe := -1
	var commit := -1
	var hits := 0
	var lost := 0
	var last_frame := Engine.get_physics_frames()
	var trace := Vector3.ZERO
	var peak := 0
	var head := Transform3D.IDENTITY
	var recoil := 0.
	var nod := 0.
	var deepest := 0.
	var last_hp := 100
	var upper := 0.
	var lower := 2.
	var eyes := 0.
	var widths := 0.
	var samples := 0
	var eye_offset:Vector3 = rig.get_node("Eyes/EyeL").position
	var tall:bool = foe.gait.upright_build
	var after_swipe := 78 if tall else 90
	var review := "--civilian-weight-posture-sheet" in args
	var sheet:Image
	if review: sheet = Image.create_empty(1280,720,false,Image.FORMAT_RGB8)
	var poses := [73,203,269,339,371,407,421,473,499,579,599,685]
	var route := 0
	var guards := 0
	var probes := 0
	var start:PackedInt64Array = cost.meter.thread_work()
	cost.start_cost()
	for i in 720:
		await physics_frame
		lost += maxi(0,Engine.get_physics_frames()-last_frame-1)
		last_frame = Engine.get_physics_frames()
		if i==440:
			route = foe.work
			guards = foe.guards
			probes = foe.probes
			check(foe.pressure.planted_ticks>25 and foe.pressure.turn_slip<.002 and foe.contacts==1 and foe.player_hp==after_swipe,"moving turn and one committed swipe")
			print("WEIGHT lane commit=",commit," swipe=",swipe," speed=",high," hips=",upper-lower,
				" travel=",foe.travelled," turn=",foe.pressure.planted_ticks," slip=",foe.pressure.turn_slip," player=",foe.player_hp)
			print("WEIGHT posture eye=",eyes/samples," shoulder=",widths/samples," samples=",samples," survivor eye=",yard.eye_actual)
			yard.command(KEY_T)
			yard._select_sample(0)
		if i==441:
			foe.rotation.y = 0.
			foe.recovery = 1.2
			yard.player.reset_at(Vector3(-2.6,.004,12.67),PI)
			yard.character.look_pitch = -.025
			yard.character.reset_pose()
		if i==473: yard.request_straight()
		if i==520:
			yard._select_sample(2)
			yard.character.look_pitch = -.28
		if i==559: yard._motion.start(yard.character,false)
		var us := Time.get_ticks_usec()
		cost.begin_tick()
		yard._physics_process(DT)
		yard.character.present(1.,DT)
		cost.end_tick()
		peak = maxi(peak,Time.get_ticks_usec()-us)
		trace += yard.player.position
		var hips := rig.get_bone_global_pose(j.Pelvis).origin.y
		if i<440:
			high = maxf(high,foe.speed)
			if foe.travelled>2. and foe.distance>1.55:
				upper = maxf(upper,hips)
				lower = minf(lower,hips)
				eyes += (rig.get_bone_global_pose(j.Head)*eye_offset).y
				var left := rig.get_bone_global_pose(foe.gait.legs[0].upper).origin
				widths += left.distance_to(rig.get_bone_global_pose(foe.gait.legs[1].upper).origin)
				samples += 1
			if commit<0 and foe.attack>=0.: commit = i
			if swipe<0 and foe.contacts>0: swipe = i
		if i==483: head = rig.get_bone_global_pose(j.Head)
		if i>=484 and i<505:
			var current := rig.get_bone_global_pose(j.Head)
			nod = maxf(nod,rad_to_deg(head.basis.get_rotation_quaternion().angle_to(current.basis.get_rotation_quaternion())))
			recoil = maxf(recoil,current.origin.distance_to(head.origin))
		if i>=593 and i<646: deepest = maxf(deepest,.91-hips)
		if last_hp!=foe.hp:
			hits += 1
			check((i==484 or i==593) and foe.impact.bone==j.Head,"same head contacts on both gesture marks")
			print("WEIGHT contact ",i," bone=",rig.get_bone_name(foe.impact.bone)," hp=",foe.hp," player=",foe.player_hp," attack=",foe.attack)
			last_hp = foe.hp
		if i%2==1:
			var close := i>=440
			var focus:Vector3 = Vector3(-2.6,1.,13.14) if close else foe.position+Vector3(0.,.97,-.39)
			var angle := -1.32-.27*smoothstep(440.,719.,i) if close else -.41-1.10*smoothstep(0.,362.,i)
			var span := 3.35 if close else 3.91+.48*sin(PI*i/440.)
			cam.position = focus+Vector3(0.,.32,-span).rotated(Vector3.UP,angle)
			cam.look_at(focus)
			await RenderingServer.frame_post_draw
			cost.sample_draw()
			if film: frames.append(stage.get_texture().get_image().save_jpg_to_buffer(.93))
			if review and i in poses:
				var tile := stage.get_texture().get_image()
				tile.resize(320,240,Image.INTERPOLATE_LANCZOS)
				tile.convert(Image.FORMAT_RGB8)
				var index := poses.find(i)
				sheet.blit_rect(tile,Rect2i(0,0,320,240),Vector2i((index%4)*320,floori(index/4.)*240))
	var end:PackedInt64Array = cost.meter.thread_work()
	cost.log_cost("YARD weight path=%s" % trace)
	print("WEIGHT hit count=",hits," hp=",foe.hp," player=",foe.player_hp," head mm=",recoil*1000.," degrees=",nod," dip mm=",deepest*1000.)
	print("WEIGHT route=",route+foe.work," guards=",guards+foe.guards," rays=",probes+foe.probes," skipped=",lost," high_us=",peak,
		" main_cycles=",end[0]-start[0]," thread_us=",end[1]-start[1])
	check(lost==0 and commit>=0 and swipe>commit and hits==2 and foe.hp>0,"approach, swipe, punch and chop")
	if "--civilian-weight-before" in args:
		check(not foe.gait.resistant and high>2.4 and swipe<350 and foe.hp==25,"earlier pursuit and damage")
	else:
		check(foe.gait.resistant and high<1.78 and high>1.3 and swipe>385 and swipe-commit>=43,"deliberate pursuit and windup")
		check(upper-lower<.065 and recoil<.115 and nod<29. and deepest<.135,"restrained limp, head and knee response")
		check(foe.hp==(46 if tall else 34) and foe.player_hp==after_swipe,"survive the exchange and land one counter")
		if tall:
			check(samples>100 and eyes/samples>1.59 and eyes/samples<1.73 and widths/samples>.45,"eye-level pursuit and broad shoulders")
		elif "--civilian-weight-posture-before" in args:
			check(eyes/samples<1.42 and widths/samples<.42,"earlier deep crouch")
	if film: encode(frames,true)
	if review:
		var data := sheet.save_jpg_to_buffer(.93)
		check(data.size()>0 and data.size()<=256*1024,"posture sheet size")
		if not failures:
			var out := FileAccess.open(receipt.path_join("posture.jpg"),FileAccess.WRITE)
			check(out!=null and out.store_buffer(data),"save posture sheet")
	cam.free()
	if "--civilian-weight" in args or "--civilian-weight-posture" in args: await weight_interactions(yard)

func weight_strike(foe:CharacterBody3D,bone:int,axe:=false) -> void:
	var center:Vector3 = foe.actor.global_transform*foe.actor.get_bone_global_pose(bone).origin
	var impulse:Vector3 = foe.impact.strike(foe.player,Vector3.BACK,axe)
	foe.melee_hit(bone,center,impulse,1.,axe,false)

# Outside timing. Set contact directly to isolate attack priorities
# from reticle placement, which is checked in the two real swings above.
func weight_interactions(yard:Node) -> void:
	var foe = yard.infected
	var tall:bool = foe.gait.upright_build
	var punch := 7 if tall else 10
	var chop := 26 if tall else 34
	var swipe := 22 if tall else 10
	var bite := 36 if tall else 18
	var j:Dictionary = foe.gait.joints
	var wounds = foe.injury
	for move in ["punch","chop","dodge","break","hold"]:
		yard.command(KEY_T)
		await practice(yard,1)
		foe.rotation.y = 0.
		var grab:bool = move in ["break","hold"]
		yard.player.reset_at(Vector3(-2.6,.004,12.725 if grab else 12.63),PI)
		yard.character.reset_pose()
		for i in 115:
			await practice(yard,1)
			if (foe.pressure.caught if grab else foe.attack>.25): break
		check(foe.pressure.caught if grab else foe.attack>.25,"commit "+move)
		var strike_time:float = foe.attack
		if move=="dodge": yard.keys[KEY_S] = true
		elif move!="hold":
			weight_strike(foe,j.Chest,move=="chop")
			if move=="punch": check(foe.attack==strike_time and foe.hp==100-punch,"push through lone torso punch")
			if move=="chop": check(foe.attack<0. and foe.hp==100-chop,"axe breaks windup")
		await practice(yard,47)
		yard.keys.clear()
		print("WEIGHT ",move," hp=",foe.hp," player=",foe.player_hp," contacts=",foe.contacts," bites=",foe.pressure.bites)
		check(foe.player_hp==100-(swipe if move=="punch" else (bite if move=="hold" else 0)),"held attack or opening "+move)
	yard.command(KEY_T)
	await practice(yard,105)
	var here:Vector3 = foe.position
	var blows := 4 if tall else 3
	for n in blows:
		weight_strike(foe,j.Chest)
		await practice(yard,20)
		check((foe.state==foe.STAGGER)==(n==blows-1),"only the final quick punch staggers")
	var progress:float = foe.position.distance_to(here)
	check(progress>.5 and foe.hp==100-punch*blows,"advance under light blows")
	if tall:
		var since:float = foe.heavy_age
		weight_strike(foe,j.Chest,true)
		check(foe.heavy_age==since and foe.hp==46,"a follow-up hurts without restarting stagger")
	yard.command(KEY_T)
	await practice(yard,1)
	weight_strike(foe,j.Head)
	await practice(yard,62)
	weight_strike(foe,j.Head)
	check(foe.heavy_age>1.47,"restored balance after separated hits")
	await practice(yard,22)
	weight_strike(foe,j.Head)
	check(foe.heavy_age==0. and foe.hp==(64 if tall else 52),"two quick head shots stagger")
	yard.command(KEY_T)
	await practice(yard,1)
	var impulse:Vector3 = foe.impact.strike(yard.player,Vector3.BACK,false)
	wounds.hit(foe,true,true,12,false,-1,Vector3.ZERO,impulse)
	wounds.hit(foe,true,false,12,false,-1,Vector3.ZERO,impulse)
	check(wounds.arms==0 and foe.hp==(90 if tall else 88),"one punch each leaves both arms functional")
	wounds.hit(foe,true,true,12,false,-1,Vector3.ZERO,impulse)
	check(wounds.arms==2,"repeated contact disables the struck arm")
	wounds.hit(foe,false,true,12,false,-1,Vector3.ZERO,impulse)
	check(wounds.leg_hits==0 and foe.gait.bad_leg==0.,"first leg hit absorbed")
	wounds.hit(foe,false,true,12,false,-1,Vector3.ZERO,impulse)
	check(wounds.leg_hits==1 and foe.gait.bad_leg==1.,"second hit injures leg")
	await practice(yard,106)
	wounds.hit(foe,false,false,24,true,-1,Vector3.ZERO,foe.impact.strike(yard.player,Vector3.BACK,true))
	await practice(yard,148)
	print("WEIGHT bruises=",wounds.bruises," hp=",foe.hp," crawl=",wounds.pulled," progress=",progress)
	check(foe.hp==(54 if tall else 46) and foe.state==foe.CRAWL and wounds.pulled>.18,"axe incapacitates the other leg, then crawl")
	if tall:
		yard.player.reset_at(foe.position-foe.basis.z*1.013,PI)
		yard.character.reset_pose()
		await practice(yard,60)
		check(wounds.bites>0 and foe.player_hp==100-16*wounds.bites,"grounded bite damage")
		weight_strike(foe,j.Head)
	weight_strike(foe,j.Head,true)
	await practice(yard,195)
	check(foe.state==foe.DEAD and foe.ragdoll and foe.ragdoll.links.size()==15 and foe.collision_layer==0,"fatal impact from crawl")
	yard.command(KEY_T)
	await practice(yard,1)
	check(not foe.ragdoll and wounds.bruises==0 and wounds.arms==0 and wounds.leg_hits==0 and foe.hp==100 and foe._strain==0,"reset damage, stance and joint bodies")
	yard.command(KEY_F1)
	check(not yard.infected,"leave heavy encounter")
