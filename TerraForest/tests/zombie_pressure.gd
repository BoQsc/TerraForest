# SPDX-License-Identifier: 0BSD
extends SceneTree
var checks:=0
var failures:=0
var stage:Node3D
var host:Node3D
var player:CharacterBody3D
var target:Node3D
var active:=false
var clock:=0.
var moving:=false
var trace:Array=[]
var folder:="res://reports/zombie_pressure"
var budget_ok:=true
var groups:Array[Node3D]=[]
var measuring:=false
var sampled_ticks:=0
var update_us:=0
var min_active:=1000
var min_chasing:=1000
var route_work:=0
var draw_skip:=0
var profile_crowd:=false
var timeline:=false
var physics_start_us:=0
var physics_sum_us:=0
var physics_frames:=0
var process_start_us:=0
var process_sum_us:=0
var draw_start_us:=0
var draw_sum_us:=0
var draws_by_steps:=PackedInt32Array()
var last_draw_tick:=0
var totals:Dictionary={}
var last_profile_frame:=-1
var pacing_ok:=true
var crowd_cap:=0
var trace_crowd:=false
var motion_tick:=0
var expected_step_trace:=""
var motion_digest:=HashingContext.new()
const MOTION_TICKS:=600
var crowd_sync:=DisplayServer.VSYNC_DISABLED
var island:=false
var world_count:=0
var crowd_origin:=Vector3.ZERO
var crowd_heading:=Basis.IDENTITY
var crowd_count:=-1
const SAMPLE_US:=12000000
const MAX_INTERVALS:=18000
func check(ok:bool,label:String)->bool:
	checks+=1
	if not ok:failures+=1
	print(("PASS " if ok else "FAIL ")+label)
	return ok
func _initialize()->void:
	island="--crowd-island" in OS.get_cmdline_user_args()
	if not island:ProjectSettings.set_setting("terraforest/offscreen_session",true)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--check-evidence-dir="):folder=arg.trim_prefix("--check-evidence-dir=")
		if arg.begins_with("--pressure-output="):folder=arg.trim_prefix("--pressure-output=")
	run.call_deferred()
func tick()->void:
	if not active:return
	if measuring and profile_crowd and physics_start_us==0:physics_start_us=Time.get_ticks_usec()
	var delta:=1./Engine.physics_ticks_per_second;clock+=delta
	if not groups.is_empty() or island:
		if not island:player.position=Vector3(sin(clock*.7)*4,0,6+cos(clock*.7)*1.5)
		var before:=Time.get_ticks_usec()
		for group:Node3D in groups:
			group.update(delta,player.position,true)
		if measuring:
			update_us+=Time.get_ticks_usec()-before
			sampled_ticks+=1
			var total:=0
			var chasing:=0
			for group:Node3D in groups:
				if profile_crowd:
					for label:String in group.update_phase_us:
						totals[label]=int(totals.get(label,0))+int(group.update_phase_us[label])
				route_work+=int(group.navigation_status.route_work)
				budget_ok=budget_ok and group.navigation_status.route_work<=group.navigation_status.route_work_limit and group.navigation_status.perception_probes<=2
				for body:CharacterBody3D in group.residents:
					if body.alive and body.behavior_enabled and body.can_process() and body.is_physics_processing() and not body.sleeper_active():
						total+=1
						if body.awareness_state=="chase":chasing+=1
			min_active=mini(min_active,total);min_chasing=mini(min_chasing,chasing)
		if trace_crowd and motion_tick<MOTION_TICKS:sample_crowd_motion()
		return
	if moving:player.position=Vector3(sin(clock*.8)*1.5,0,5+cos(clock*.8)*.75)
	host.update(delta,player.position,true)
	budget_ok=budget_ok and host.navigation_status.perception_probes<=2 and host.navigation_status.route_work<=host.navigation_status.route_work_limit and host.navigation_status.route_work_limit<=48

# Sample immediately before the actor physics callbacks. The first row
# contains spawn poses. Later rows include the previous tick's contacts.
func sample_crowd_motion()->void:
	var row:=PackedFloat32Array([target.damage_received,player.position.x,player.position.y,player.position.z])
	var states:=PackedStringArray()
	for group:Node3D in groups:
		for actor:CharacterBody3D in group.residents:
			for vector:Vector3 in [actor.position,actor.velocity,actor.rotation]:
				row.append(vector.x);row.append(vector.y);row.append(vector.z)
			row.append(float(actor.is_on_floor()))
			row.append(actor.get_slide_collision_count())
			row.append(actor.animation_player.current_animation_position)
			states.append(actor.state)
			states.append(actor.awareness_state)
			states.append(actor._current_clip)
	if motion_tick==0:print("CROWD_START ",digest_bytes(row.to_byte_array()))
	# The native navigator can exhaust its time budget before its work
	# limit. Separate inputs, steering decisions and completed route work.
	if motion_tick<60:
		var work:=PackedInt32Array()
		var micros:=PackedInt32Array()
		var goals:=PackedFloat32Array()
		for group:Node3D in groups:
			work.append(group.navigation_status.route_work)
			micros.append(group.navigation_status.planning_us)
			for actor:CharacterBody3D in group.residents:
				for v:Vector3 in [actor.behavior_goal,actor.navigation_target,actor.crowd_steering]:
					goals.append(v.x);goals.append(v.y);goals.append(v.z)
		print("CROWD_PLAN ",motion_tick," work=",work," us=",micros," input=",digest_bytes(row.to_byte_array())," steering=",digest_bytes(goals.to_byte_array()))
	motion_tick+=1
	motion_digest.update(row.to_byte_array())
	motion_digest.update("\n".join(states).to_utf8_buffer())
	if motion_tick%60==0:
		print("CROWD_MOTION ",motion_tick," sha256=",motion_digest.finish().hex_encode()," damage=",target.damage_received)
		if motion_tick<MOTION_TICKS:motion_digest.start(HashingContext.HASH_SHA256)

func frames(count:int)->void:
	for frame in count:await physics_frame

func finish_physics_batch()->void:
	if not measuring:return
	process_start_us=Time.get_ticks_usec()
	if physics_start_us==0:return
	physics_sum_us+=process_start_us-physics_start_us
	physics_start_us=0
	physics_frames+=1

func begin_crowd_draw()->void:
	if not measuring:return
	draw_start_us=Time.get_ticks_usec()
	if process_start_us!=0:process_sum_us+=draw_start_us-process_start_us
	process_start_us=0
func box(point:Vector3,size:Vector3)->void:
	var body:=StaticBody3D.new();stage.add_child(body);body.position=point
	var shape:=BoxShape3D.new();shape.size=size;var collision:=CollisionShape3D.new();collision.shape=shape;body.add_child(collision)
	var view:=MeshInstance3D.new();var mesh:=BoxMesh.new();mesh.size=size;view.mesh=mesh
	var material:=StandardMaterial3D.new();material.albedo_color=Color("4d6151") if size.y<2 else Color("8c7160");view.material_override=material;body.add_child(view)
func run()->void:
	var crowd:bool="--crowd-fps" in OS.get_cmdline_user_args()
	var steps:bool="--crowd-steps" in OS.get_cmdline_user_args()
	var compression:bool="--crowd-compression" in OS.get_cmdline_user_args()
	if compression and (not steps or "--crowd-animated" in OS.get_cmdline_user_args()):
		push_error("Use --crowd-compression with --crowd-steps and without --crowd-animated");quit(1);return
	if "--crowd-animated" in OS.get_cmdline_user_args() and not steps:
		push_error("Animated replay requires --crowd-steps");quit(1);return
	for arg:String in OS.get_cmdline_user_args():
		if arg.begins_with("--expect-step-trace="):
			expected_step_trace=arg.trim_prefix("--expect-step-trace=").to_lower()
			if not steps or expected_step_trace.length()!=64 or not expected_step_trace.is_valid_hex_number(false):
				push_error("Expected a SHA-256 reference for --crowd-steps");quit(1);return
	if steps and (crowd or island or DisplayServer.get_name()!="headless" or Engine.physics_ticks_per_second!=60):
		push_error("Crowd step replay requires a separate headless 60 Hz check");quit(1);return
	trace_crowd="--crowd-motion" in OS.get_cmdline_user_args()
	timeline="--crowd-timeline" in OS.get_cmdline_user_args()
	if timeline and (not crowd or "--require-stable-crowd" in OS.get_cmdline_user_args()):
		push_error("Frame timelines require a separate rendered crowd diagnostic");quit(1);return
	if trace_crowd and (not crowd or "--require-stable-crowd" in OS.get_cmdline_user_args()):
		push_error("Motion traces require a separate rendered crowd diagnostic");quit(1);return
	if "--crowd-poses" in OS.get_cmdline_user_args() and (not crowd or island):
		push_error("Crowd poses require the rendered crowd arena");quit(1);return
	if crowd:
		for arg:String in OS.get_cmdline_user_args():
			if arg.begins_with("--crowd-count="):
				var value:=arg.trim_prefix("--crowd-count=")
				if not check(value.is_valid_int() and int(value)>=0 and int(value)<=100,"bounded local density"):
					quit(1);return
				crowd_count=int(value)
		if timeline and crowd_count<0 and not island:
			push_error("Frame timelines require a single density via --crowd-count");quit(1);return
		if DisplayServer.get_name()=="headless":push_error("Crowd timings require a rendered viewport");quit(1);return
		if "--isolated-render" in OS.get_cmdline_user_args() and DisplayServer.screen_get_size()==Vector2i(1920,1080):
			preload("res://addons/presentation/fullscreen_policy.gd").set_fullscreen(root,true,false)
		profile_crowd="--crowd-profile" in OS.get_cmdline_user_args()
		if "--crowd-capped" in OS.get_cmdline_user_args():
			crowd_cap=60;crowd_sync=DisplayServer.VSYNC_ENABLED
		RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
		if island:
			await island_crowd()
			return
	stage=Node3D.new();root.add_child(stage);box(Vector3(0,-.5,0),Vector3(50,1,50))
	if not crowd:DirAccess.make_dir_recursive_absolute(folder)
	var light:=DirectionalLight3D.new();light.rotation_degrees=Vector3(-55,-30,0);stage.add_child(light)
	var environment:=WorldEnvironment.new();environment.environment=Environment.new();environment.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;environment.environment.ambient_light_color=Color.WHITE;environment.environment.ambient_light_energy=.65;stage.add_child(environment)
	var camera:=Camera3D.new();stage.add_child(camera);camera.position=Vector3(10,9,-11);camera.look_at(Vector3(0,.5,0));camera.current=true
	player=CharacterBody3D.new();player.collision_layer=2;stage.add_child(player);player.position=Vector3(0,0,5)
	var capsule:=CapsuleShape3D.new();capsule.radius=.34;capsule.height=1.8;var collision:=CollisionShape3D.new();collision.shape=capsule;collision.position.y=.9;player.add_child(collision)
	var player_view:=MeshInstance3D.new();var mesh:=CapsuleMesh.new();mesh.radius=.34;mesh.height=1.8;player_view.mesh=mesh;player_view.position.y=.9;player.add_child(player_view)
	target=preload("res://addons/characters/runtime/zombie_target.gd").new();player.add_child(target)
	if crowd:
		light.shadow_enabled=true
		camera.position=Vector3(0,5,14);camera.look_at(Vector3(0,1,-1))
		physics_frame.connect(tick);await frames(3)
		set_crowd_pacing()
		for count:int in ([16,50,100] if crowd_count<0 else [crowd_count]):
			if check(count>0,"positive arena density"):await measure_crowd(count)
		physics_frame.disconnect(tick)
		if "--crowd-poses" in OS.get_cmdline_user_args():await compare_crowd_poses(camera)
		stage.free();await process_frame
		print("CROWD_DIAGNOSTIC checks=",checks," failures=",failures)
		quit(1 if failures else 0);return
	host=preload("res://addons/characters/runtime/zombie_world.gd").new();stage.add_child(host);host.enabled=true;host.population_enabled=false;host.target=target;host.residency_limit=16
	host.readiness=func(_bounds:AABB):return true
	if steps:
		if compression:await replay_compression()
		else:await check_crowd_steps()
		stage.free();await process_frame
		print("CROWD_STEPS checks=",checks," failures=",failures)
		quit(1 if failures else 0);return
	physics_frame.connect(tick);await frames(3)
	var brain=ClassDB.instantiate("NativeZombieAwareness");brain.configure(1,5);brain.add_agent(1,Vector3.ZERO);brain.set_profile(1,host.encounter_profiles.shambler)
	brain.observe(1,Vector3(0,0,10),true,10)
	for frame in 30:brain.advance(1,Vector3.ZERO,1./60.,true,"following")
	check(brain.status(1).combat,"ordinary sustained sight commits within half a second")
	for frame in 60*45:brain.observe(1,Vector3(0,0,10),true,10);brain.advance(1,Vector3.ZERO,1./60.,true,"following")
	check(brain.status(1).urgent and brain.status(1).interest_seconds>30,"visible player cannot exhaust engagement during recovery or pursuit")
	brain.remove_agent(1);brain.add_agent(1,Vector3.ZERO);brain.set_profile(1,host.encounter_profiles.shambler)
	brain.observe(1,Vector3(0,0,10),true,10)
	for frame in 30:brain.advance(1,Vector3.ZERO,1./60.,true,"following")
	brain.observe(1,Vector3(9,0,9),false,12)
	for frame in 12:brain.advance(1,Vector3.ZERO,1./60.,true,"following")
	check(brain.status(1).state=="chase" and not brain.status(1).visible and brain.status(1).goal==Vector3(0,0,10),"brief lost sight keeps pressure on last seen point without hidden homing")
	for frame in 48:brain.advance(1,Vector3.ZERO,1./60.,true,"following")
	check(brain.status(1).state=="investigate" and brain.status(1).urgent,"longer lost sight becomes urgent clue pursuit")
	check(brain.hear(1,Vector3.ZERO,Vector3(0,0,7),8) and brain.status(1).goal==Vector3(0,0,7),"fresh audible footsteps update an active investigation")
	check(not brain.hear(1,Vector3.ZERO,Vector3(1,0,7),8),"sound clue updates retain a bounded cooldown")
	brain.remove_agent(1);brain.add_agent(1,Vector3.ZERO);brain.set_profile(1,host.encounter_profiles.shambler);brain.set_sleeping(1,1)
	check(brain.wants_sight(1,Vector3.ZERO,Vector3.BACK,Vector3(0,0,4)) and not brain.wants_sight(1,Vector3.ZERO,Vector3.BACK,Vector3(0,0,-4)),"sleeper caution reaches forward but is not a spherical four-metre alarm")
	check(brain.wants_sight(1,Vector3.ZERO,Vector3.BACK,Vector3(0,0,-1)),"intimate behind approach is still eligible for an occlusion check")
	# Explicit already-acquired target isolates moving-goal route progress. Normal
	# perception/memory are tested above and in actual furnished/mine journeys.
	host.force_pursuit=true;box(Vector3(0,1.5,0),Vector3(6,3,.4))
	var starts:Array[Vector3]=[]
	for index in 10:
		var point:=Vector3((index%5-2)*.9,0,-4.5-float(index/5)*1.2)
		var zombie:CharacterBody3D=host.spawn_at(point)
		check(zombie!=null,"moving-goal crowd fixture admits "+str(index))
		if zombie!=null:host.configure_encounter(zombie,{"profile":"roamer","ambusher":true});starts.append(zombie.position)
	active=true;moving=true
	var moved:=0
	for frame in 60*12:
		await frames(1)
		if frame%60==0:
			var actors:Array=[]
			for zombie:CharacterBody3D in host.residents:actors.append({"position":zombie.position,"route":host.navigator.status(zombie.get_instance_id())})
			trace.append({"frame":frame,"player":player.position,"actors":actors})
		if DisplayServer.get_name()!="headless" and frame in [180,600]:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(folder.path_join("moving_pursuit_%d.png"%frame))
	for index in host.residents.size():
		if host.residents[index].position.distance_to(starts[index])>1:moved+=1
	print("MOVING_TARGET_PROGRESS ",moved,"/",host.residents.size()," damage=",target.damage_received)
	check(moved>=8,"moving player does not repeatedly erase crowd route progress")
	active=false;moving=false;host.clear();await frames(3)
	player.position=Vector3(0,0,8);host.force_pursuit=false
	for index in 16:
		var angle:=TAU*index/16.;var zombie:CharacterBody3D=host.spawn_at(player.position+Vector3(cos(angle)*3,0,sin(angle)*3))
		if zombie!=null:host.configure_encounter(zombie,{"profile":"shambler"})
	check(host.residents.size()==16,"fairness fixture fills bounded station capacity")
	Engine.physics_ticks_per_second=20;active=true;await frames(40)
	var engaged:int=host.residents.filter(func(zombie:CharacterBody3D):return zombie.awareness_state=="chase").size()
	check(engaged==16,"all sixteen residents receive perception service at a low update rate")
	check(budget_ok,"pressure, crowd and perception retain their existing frame work limits")
	Engine.physics_ticks_per_second=60
	active=false;host.clear();await frames(3);stage.free();await process_frame
	DirAccess.make_dir_recursive_absolute(folder)
	FileAccess.open(folder.path_join("result.json"),FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failures":failures,"moved":moved,"engaged_at_20hz":engaged,"trace":trace},"  "))
	print("ZOMBIE_PRESSURE checks=",checks," failures=",failures);quit(1 if failures else 0)

# Feed the same velocities to real standing capsules in each process.
# Hash live motion, floor state and ordered contacts without storing a trace.
func check_crowd_steps()->void:
	var lanes:=[-14.,-10.,-6.,6.,10.,14.]
	var actors:Array[CharacterBody3D]=[]
	for z:float in lanes:
		for i in 4:
			box(Vector3(-1.75+i*.5,(i+1)*.125,z),Vector3(.5,(i+1)*.25,3))
		box(Vector3(2,.5,z),Vector3(4.,1.,3.))
	# Include the approach so the leading capsule cannot rise outside
	# the edge of the roof at the higher animated walking speed.
	var width:=2.5 if "--crowd-animated" in OS.get_cmdline_user_args() else 2.
	box(Vector3(-width*.5,2.,lanes[0]),Vector3(width,.2,3.))
	await frames(3)
	for z:float in lanes:
		for x:float in [-3.,-4.]:
			var actor:CharacterBody3D=host.spawn_at(Vector3(x,0,z))
			if not check(is_instance_valid(actor),"standing capsule admitted"):return
			actor.set_physics_process(false)
			actors.append(actor)
	if "--crowd-animated" in OS.get_cmdline_user_args():
		await replay_animated_walkers(actors)
		host.clear()
		return
	var digest:=HashingContext.new()
	digest.start(HashingContext.HASH_SHA256)
	var peer_contacts:=0
	var stepped:=0
	var highest:=PackedFloat32Array()
	highest.resize(actors.size())
	for frame in 420:
		await physics_frame
		var row:=PackedFloat32Array()
		for idx in actors.size():
			var actor:=actors[idx]
			var forward:=frame<250
			var target_x:=2.8 if forward else -3.2
			var speed:=1.9+(idx>>1)*.14
			if idx%2:speed+=.3
			var vx:=clampf(60.*(target_x-actor.position.x),-speed,speed)
			if frame<48 and idx%2==0:vx=0.
			actor.velocity=Vector3(vx,-.1 if actor.is_on_floor() else actor.velocity.y-actor.gravity/60.,0.)
			var rose:bool=actor.navigation_motor.move_grounded(actor,1./60.)
			if rose:stepped+=1
			highest[idx]=maxf(highest[idx],actor.position.y)
			for vector:Vector3 in [actor.position,actor.velocity,actor.get_floor_normal()]:
				row.append(vector.x);row.append(vector.y);row.append(vector.z)
			row.append(float(rose));row.append(float(actor.is_on_floor()))
			row.append(actor.get_slide_collision_count())
			for c in actor.get_slide_collision_count():
				var hit:=actor.get_slide_collision(c)
				row.append(hit.get_collision_count())
				for k in hit.get_collision_count():
					var collider:=hit.get_collider(k)
					var other:=actors.find(collider) if collider is CharacterBody3D else -1
					if other>=0:peer_contacts+=1
					var normal:=hit.get_normal(k)
					row.append(other);row.append(normal.x);row.append(normal.y);row.append(normal.z)
		digest.update(row.to_byte_array())
	var actual:=digest.finish().hex_encode()
	print("CROWD_STEP_TRACE digest=",actual," peers=",peer_contacts," steps=",stepped," heights=",highest)
	if not expected_step_trace.is_empty():check(actual==expected_step_trace,"motion and ordered contacts match reference")
	check(peer_contacts>0,"walkers contact one another")
	check(highest[0]<.25 and highest[1]<.25,"low ceiling denies the first rise")
	check(stepped>0,"walkers use physical stair steps")
	for lane in range(1,lanes.size()):
		check(highest[2*lane]>.9 and highest[2*lane+1]>.9,"both walkers climb lane "+str(lane))
	host.clear()

# Exercise the normal actor physics and clip callbacks in fixed order.
# Only the movement inputs and animation requests are scripted here.
func replay_animated_walkers(actors:Array[CharacterBody3D])->void:
	var motion:=HashingContext.new()
	var bones:=HashingContext.new()
	motion.start(HashingContext.HASH_SHA256)
	bones.start(HashingContext.HASH_SHA256)
	var peak:=PackedFloat32Array()
	peak.resize(actors.size())
	var contacts:=0
	var playing:=0
	var clips:=["Zombie_Alert_Walk","Zombie_Attack_Left","Zombie_Hit","Zombie_Walk_Drag_Right"]
	await physics_frame
	for actor:CharacterBody3D in actors:
		actor.set_physics_process(true)
	for frame in 420:
		for i in actors.size():
			var actor:=actors[i]
			if frame==0:actor.play_clip(clips[0])
			if frame==198+i:actor.play_clip(clips[1])
			if frame==235+i:actor.play_clip(clips[2])
			if frame==270+i:actor.play_clip(clips[3])
			var drive:=0.
			if frame<198 and (frame>=48 or i%2!=0):drive=2.1+i*.047
			if frame>=270+i:drive=-2.6-i*.043
			if (frame<198 or frame>=270+i):actor.animation_player.speed_scale=absf(drive)*.5
			actor.velocity.x=drive
			actor.velocity.z=0.
		await physics_frame
		var row:=PackedFloat32Array()
		var pose:=PackedFloat32Array()
		for i in actors.size():
			var actor:=actors[i]
			if not is_instance_valid(actor) or not actor.is_physics_processing() or not actor.alive:
				check(false,"actor survived the animated step replay")
				return
			peak[i]=maxf(peak[i],actor.position.y)
			if actor.animation_player.is_playing():playing+=1
			for v:Vector3 in [actor.position,actor.velocity,actor.get_floor_normal()]:
				row.append(v.x);row.append(v.y);row.append(v.z)
			row.append(float(actor.is_on_floor()))
			row.append(actor.get_slide_collision_count())
			for c in actor.get_slide_collision_count():
				var hit:=actor.get_slide_collision(c)
				for k in hit.get_collision_count():
					var node:=hit.get_collider(k)
					var other:=actors.find(node) if node is CharacterBody3D else -1
					row.append(other)
					if other>=0:contacts+=1
			pose.append(actor.animation_player.current_animation_position)
			for index in actor.skeleton.get_bone_count():
				var transform:Transform3D=actor.skeleton.get_bone_global_pose(index)
				for v:Vector3 in [transform.basis.x,transform.basis.y,transform.basis.z,transform.origin]:
					pose.append(v.x);pose.append(v.y);pose.append(v.z)
		motion.update(row.to_byte_array())
		bones.update(pose.to_byte_array())
	var body_hash:=motion.finish().hex_encode()
	var pose_hash:=bones.finish().hex_encode()
	var both:=digest_bytes((body_hash+pose_hash).to_utf8_buffer())
	print("CROWD_ANIMATED motion=",body_hash," pose=",pose_hash," digest=",both," contacts=",contacts," playing=",playing)
	if not expected_step_trace.is_empty():check(both==expected_step_trace,"animated motion and bone transforms match reference")
	check(contacts>0 and playing>4000,"animated actors advance and make peer contact")
	check(peak[0]<.25 and peak[1]<.25,"ceiling blocks animated actors")
	for i in range(2,actors.size()):
		check(peak[i]>.9,"animated actor climbs the stairs "+str(i))

# Ten columns of five actors press against a wall, hold their gait under
# contact, change clips and separate. Script the inputs only. Each actor
# still owns gravity, animation, the stair motor and its physical slide.
func replay_compression() -> void:
	const COUNT := 50
	const TICKS := 320
	var actors: Array[CharacterBody3D] = []
	var owner: Node3D = host
	var owners: Array[Node3D] = [host]
	box(Vector3(0, 1.5, .5), Vector3(20, 3, 1))
	await frames(3)
	for i in COUNT:
		if owner.residents.size() >= owner.ENCOUNTER_LIMIT:
			owner = preload("res://addons/characters/runtime/zombie_world.gd").new()
			owner.enabled = true
			owner.population_enabled = false
			owner.target = target
			owner.residency_limit = owner.ENCOUNTER_LIMIT
			owner.readiness = host.readiness
			stage.add_child(owner)
			owners.append(owner)
		var point := Vector3((i % 10 - 4.5) * 1.25, 0, -1. - floorf(i / 10.) * .8)
		var actor: CharacterBody3D = owner.spawn_at(point, false, false, i + 1, 1703)
		if not is_instance_valid(actor):
			check(false, "failed to admit actor %d for compression replay" % i)
			return
		actor.set_physics_process(false)
		actors.append(actor)

	var body := HashingContext.new()
	var bones := HashingContext.new()
	body.start(HashingContext.HASH_SHA256)
	bones.start(HashingContext.HASH_SHA256)
	var wall := 0
	var peers := 0
	var held := PackedInt32Array()
	var resumed := PackedInt32Array()
	held.resize(COUNT)
	resumed.resize(COUNT)
	var previous := PackedVector3Array()
	var farthest := -INF
	await physics_frame
	for actor: CharacterBody3D in actors:
		actor.set_physics_process(true)
		actor.play_clip("Zombie_Alert_Walk")
		previous.append(actor.position)
	for frame in TICKS:
		for i in COUNT:
			var actor := actors[i]
			var cue := frame - i % 10
			if cue == 176:
				actor.play_clip("Zombie_Attack_Left" if i % 2 else "Zombie_Hit")
			if cue == 222:
				actor.play_clip("Zombie_Walk_Drag_Right")
			var drive := 2.25 if cue < 176 else (0. if cue < 222 else -2.35)
			if drive != 0.:
				# Use actual travel so a blocked walker keeps pushing with
				# a stationary gait and can resume on the first free step.
				var advanced := absf(actor.position.z - previous[i].z)
				actor.animation_player.speed_scale = clampf(advanced * 30., 0., 1.5)
				if cue >= 110 and cue < 176 and advanced == 0.:
					held[i] += 1
				if cue > 240 and advanced > .01:
					resumed[i] += 1
			previous[i] = actor.position
			actor.velocity.x = 0.
			actor.velocity.z = drive
		await physics_frame
		var row := PackedFloat32Array()
		var pose := PackedFloat32Array()
		for actor: CharacterBody3D in actors:
			if not is_instance_valid(actor) or not actor.alive or not actor.is_physics_processing():
				check(false, "actor remained active under compression")
				return
			farthest = maxf(farthest, actor.position.z)
			for v: Vector3 in [actor.position, actor.velocity, actor.get_floor_normal()]:
				row.append(v.x);row.append(v.y);row.append(v.z)
			row.append(float(actor.is_on_floor()))
			row.append(actor.get_slide_collision_count())
			for c in actor.get_slide_collision_count():
				var collision := actor.get_slide_collision(c)
				row.append(collision.get_collision_count())
				for k in collision.get_collision_count():
					var node := collision.get_collider(k)
					var other := actors.find(node) if node is CharacterBody3D else -1
					var normal := collision.get_normal(k)
					if other >= 0:
						peers += 1
					elif normal.z < -.9:
						wall += 1
					row.append(other)
					row.append(normal.x);row.append(normal.y);row.append(normal.z)
			pose.append(actor.animation_player.current_animation_position)
			for index in actor.skeleton.get_bone_count():
				var transform: Transform3D = actor.skeleton.get_bone_global_pose(index)
				for v: Vector3 in [transform.basis.x, transform.basis.y, transform.basis.z, transform.origin]:
					pose.append(v.x);pose.append(v.y);pose.append(v.z)
			for part: MeshInstance3D in actor.part_meshes.values():
				for index in part.get_blend_shape_count():
					pose.append(part.get_blend_shape_value(index))
		body.update(row.to_byte_array())
		bones.update(pose.to_byte_array())
	var motion := body.finish().hex_encode()
	var poses := bones.finish().hex_encode()
	var released := await replay_released_contacts(actors)
	var combined := digest_bytes((motion + poses + released).to_utf8_buffer())
	held.sort()
	resumed.sort()
	print("CROWD_COMPRESSION motion=", motion, " pose=", poses, " digest=", combined,
		" wall=", wall, " peers=", peers, " min_held=", held[0], " min_resumed=", resumed[0])
	if not expected_step_trace.is_empty():
		check(combined == expected_step_trace, "motion, poses, shape weights, contacts and damage match reference")
	check(farthest <= -.22 and wall >= 100, "wall blocks forward travel")
	check(peers >= 1000, "dense ordered peer contacts exercised")
	check(held[0] >= 20, "every blocked actor holds its gait")
	check(resumed[0] >= 40, "every actor resumes walking after release")
	for group: Node3D in owners:
		group.clear()

func replay_released_contacts(actors: Array[CharacterBody3D]) -> String:
	# Separate recipients isolate contact from live planning. Half move
	# out of reach after the tell starts. No recipient has a physics body.
	var targets: Array[Node3D] = []
	for i in actors.size():
		var actor := actors[i]
		var recipient := preload("res://addons/characters/runtime/zombie_target.gd").new()
		stage.add_child(recipient)
		recipient.global_position = actor.global_position + Vector3(0, 0, .74)
		targets.append(recipient)
		actor.set_behavior_target(recipient)
		if not actor.request_attack("left"):
			check(false, "attack available after release for actor %d" % i)
			return ""
	var contacts := HashingContext.new()
	contacts.start(HashingContext.HASH_SHA256)
	var landed := 0
	var missed := 0
	var damage := 0.
	for frame in 90:
		if frame == 5:
			for i in range(1, targets.size(), 2):
				targets[i].position.z += 3.
		await physics_frame
		var row := PackedFloat32Array()
		for i in actors.size():
			var actor := actors[i]
			if not is_instance_valid(actor) or not actor.alive or not actor.is_physics_processing():
				check(false, "actor remained active after release")
				return ""
			row.append(actor._contact_count)
			row.append(actor._miss_count)
			row.append(targets[i].damage_received)
		contacts.update(row.to_byte_array())
	for i in actors.size():
		var actor := actors[i]
		var total: float = targets[i].damage_received
		damage += total
		if i % 2 == 0:
			if actor._contact_count == 1 and actor._miss_count == 0 and total > 0. \
					and is_equal_approx(total, float(actor._last_contact.get("damage", 0.))):
				landed += 1
		elif actor._contact_count == 0 and actor._miss_count == 1 and total == 0. \
				and actor._last_contact.get("reason", "") == "target moved out of range":
			missed += 1
	var digest := contacts.finish().hex_encode()
	print("CROWD_RELEASE hits=", landed, " misses=", missed, " damage=", damage, " digest=", digest)
	check(landed * 2 == actors.size(), "stationary recipients receive one hit each")
	check(missed * 2 == actors.size(), "evading recipients take no damage")
	return digest

func digest_bytes(bytes:PackedByteArray)->String:
	var digest:=HashingContext.new()
	digest.start(HashingContext.HASH_SHA256)
	digest.update(bytes)
	return digest.finish().hex_encode()

# Separate from the FPS sample. Use identical clips, cursors and camera for
# comparison between runs. Keep image readbacks in memory only.
func compare_crowd_poses(camera:Camera3D)->void:
	player.hide()
	camera.position=Vector3(0,1.35,3.8)
	camera.look_at(Vector3(0,.95,0))
	var actors:Array[CharacterBody3D]=[]
	for i in 5:
		var actor:=preload("res://addons/characters/runtime/zombie.gd").new()
		actor.position=Vector3((i-2)*1.3,0,-absf(i-2)*.24)
		actor.rotation.y=(2-i)*.37
		stage.add_child(actor)
		actor.set_physics_process(false)
		actors.append(actor)
	var seen:Dictionary={}
	for clip:String in ["Zombie_Alert_Walk","Zombie_Attack_Left","Zombie_Hit"]:
		for cursor:float in [.15,.45,.75]:
			var poses:=PackedFloat32Array()
			for i in actors.size():
				var actor:CharacterBody3D=actors[i]
				if clip=="Zombie_Hit" and i==2 and not actor.missing.hand_l:
					actor.sever_limb("hand_l",Vector3.ZERO,false)
					check(actor.caps.hand_l.body.is_visible_in_tree() and not actor.part_meshes.hand_l.visible,"changed limb exposes its matching surface")
				var key:String=actor._animation_key(clip)
				if key.is_empty() or not actor.animation_player.has_animation(key):
					check(false,"crowd pose animation available "+clip)
					return
				var animation:Animation=actor.animation_player.get_animation(key)
				actor._play_animation(clip,true)
				actor.animation_player.seek(fposmod(cursor+i*.08,1.)*animation.length,true)
				actor.animation_player.pause()
				for bone in actor.skeleton.get_bone_count():
					var pose:Transform3D=actor.skeleton.get_bone_global_pose(bone)
					for axis:Vector3 in [pose.basis.x,pose.basis.y,pose.basis.z,pose.origin]:
						poses.append(axis.x);poses.append(axis.y);poses.append(axis.z)
			for frame in 3:await RenderingServer.frame_post_draw
			var image:=root.get_texture().get_image()
			if not check(image!=null and not image.is_empty() and image.get_size()==Vector2i(1920,1080),"pose frame at native resolution"):return
			var pixels:=digest_bytes(image.get_data())
			seen[pixels]=true
			print("CROWD_POSE ",clip," ",cursor," bones=",digest_bytes(poses.to_byte_array())," pixels=",pixels)
	check(seen.size()==9,"all nine sampled poses produce distinct images")

func set_crowd_pacing()->void:
	var restore:Callable=root.get_node("WorldSession")._restore_presentation.call_deferred
	if root.focus_entered.is_connected(restore):root.focus_entered.disconnect(restore)
	Engine.max_fps=crowd_cap;DisplayServer.window_set_vsync_mode(crowd_sync)
	check(root.size==Vector2i(1920,1080) and root.scaling_3d_scale==1.0,"native 1080p crowd viewport")

func island_crowd()->void:
	var count:=50 if crowd_count<0 else crowd_count
	var args:=OS.get_cmdline_user_args()
	if not check("--snapshot-readonly" in args and "--temporary" in args,"read-only island crowd admission"):
		quit(1);return
	args.append_array(PackedStringArray(["--no-derived-cache","--ground-cover","--gameplay-construction","--actors","--vehicle-fleet"]))
	preload("res://addons/world_runtime/session_options.gd").set_arguments(args)
	ProjectSettings.set_setting("terraforest/impact_effects_settings_path","")
	stage=load("res://demo/world.tscn").instantiate();stage.temporary_world=true;root.add_child(stage)
	current_scene=stage
	root.get_node("WorldSession")._attach_optional_audio()
	var deadline:=Time.get_ticks_msec()+90000
	while (stage.loading_active or stage.needs_floor_spawn) and Time.get_ticks_msec()<deadline:await process_frame
	if check(not stage.loading_active and not stage.needs_floor_spawn,"island reaches gameplay"):
		stage.player_view.entry.finish();stage.session_menu.set_open(false)
		stage.app_focused=true;Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
		stage.max_fps=crowd_cap;stage.background_fps=crowd_cap
		set_crowd_pacing()
		check(stage.ground_enabled and stage.construction_inventory.gameplay and stage.zombies.enabled and not stage.session_menu.developer,"gameplay systems running")
		check(not root.use_occlusion_culling and not stage.structures.blocks.occlusion_stats().get("enabled",false),"streamed occlusion disabled")
		player=stage.player;target=stage.zombie_target
		# Count contacts normally without respawning the stationary target mid-sample.
		target.attacked.disconnect(stage.player_life.damage)
		stage.fly=false;stage.pitch=-.12;stage.camera.rotation.x=stage.pitch
		await frames(120)
		crowd_origin=player.global_position
		crowd_heading=Basis(Vector3.UP,stage.yaw)
		world_count=stage.zombies.residents.size()
		print("CROWD_ISLAND origin=",crowd_origin," heading=",stage.yaw," ambient=",world_count," physics=",Engine.physics_ticks_per_second," developer=",stage.session_menu.developer," damage_to_health=false")
		physics_frame.connect(tick)
		await measure_crowd(count)
		physics_frame.disconnect(tick)
		check(not stage.player_life.dead and not stage.loading_active,"the player remained in live gameplay")
	stage.shutdown_requested=true;await stage.terrain.shutdown_after_edits();stage.free();await process_frame
	print("CROWD_DIAGNOSTIC checks=",checks," failures=",failures)
	quit(1 if failures else 0)

# Rendered load diagnostic only. The actors share one physical space and
# chase one target. Awareness, local separation and navigation are
# independent per group. No production cap or default is overridden.
func measure_crowd(count:int)->void:
	seed(1703)
	clock=0.;target.damage_received=0;budget_ok=true
	if not island:player.position=Vector3(0,0,7.5)
	var actors:Array[CharacterBody3D]=[]
	var starts:=PackedVector3Array()
	var begin:=Time.get_ticks_usec()
	for candidate in (400 if island else count):
		var i:=actors.size()
		if i>=count:break
		if groups.is_empty() or groups.back().residents.size()==groups.back().ENCOUNTER_LIMIT:
			var group:=preload("res://addons/characters/runtime/zombie_world.gd").new()
			group.enabled=true;group.population_enabled=false;group.target=target;group.residency_limit=group.ENCOUNTER_LIMIT
			group.readiness=func(_bounds:AABB):return true
			if island:
				group.readiness=stage._actor_collision_ready
				group.water_depth=stage.zombies.water_depth;group.water_footprint=stage.zombies.water_footprint
				group.obstacle_provider=stage.zombies.obstacle_provider
				group.world_geometry=stage.zombies.world_geometry
			group.profiling_enabled=profile_crowd
			stage.add_child(group);groups.append(group)
		var owner:Node3D=groups.back()
		var point:=Vector3((i%10-4.5)*1.4,0,-floorf(i/10.0)*1.4)
		if island:
			# Search the near frontage first, skipping unsupported points.
			# Alternate around the sight line so smaller groups stay centred.
			var column:=(floorf((candidate%20)/2.)+.5)*(1. if candidate%2 else -1.)
			point=crowd_origin+crowd_heading*Vector3(column,0,-5.-floorf(candidate/20.))
		var zombie:CharacterBody3D=owner.spawn_at(point,false,false,i+1,1703)
		if not is_instance_valid(zombie):continue
		if not owner.configure_encounter(zombie,{"profile":"roamer"}):break
		zombie.set_physics_process(false)
		zombie.physics_profiling_enabled=profile_crowd
		actors.append(zombie);starts.append(zombie.position)
		if (i+1)%5==0:await process_frame
	var admission_ms:=(Time.get_ticks_usec()-begin)*.001
	if check(actors.size()==count,"admitted %d/%d live bodies"%[actors.size(),count]):
		for group:Node3D in groups:
			for actor:CharacterBody3D in group.residents:
				actor.set_physics_process(true)
				group.awareness.provoke(actor.get_instance_id(),player.position)
		if trace_crowd:
			motion_tick=0
			motion_digest.start(HashingContext.HASH_SHA256)
		active=true
		await frames(120)
		totals.clear();last_profile_frame=-1;pacing_ok=true
		if profile_crowd:
			for group:Node3D in groups:group.navigator.take_motion_profile()
			physics_start_us=0;physics_sum_us=0;physics_frames=0
			process_frame.connect(finish_physics_batch)
			process_start_us=0;process_sum_us=0;draw_start_us=0;draw_sum_us=0
			RenderingServer.frame_pre_draw.connect(begin_crowd_draw)
		draws_by_steps.resize(Engine.max_physics_steps_per_frame+1)
		draws_by_steps.fill(0);last_draw_tick=0
		sampled_ticks=0;update_us=0;min_active=count;min_chasing=count;route_work=0;draw_skip=0
		var viewport:=root.get_viewport_rid()
		var samples:=PackedInt32Array()
		var steps_per_draw:=PackedByteArray()
		var gpu:=PackedFloat64Array()
		var physics:=PackedFloat64Array()
		var slowest:=0;var rolling:=0
		var late_58:=0;var late_60:=0;var late_61:=0;var late_reserve:=0
		await RenderingServer.frame_post_draw
		if profile_crowd and count>0 and is_instance_valid(actors[0]):last_profile_frame=actors[0]._physics_profile_frame
		var t0:=Time.get_ticks_usec();var previous:=t0
		var start_unix:=Time.get_unix_time_from_system() if timeline else 0.
		var drawn:=Engine.get_frames_drawn()
		measuring=true
		while (previous-t0<SAMPLE_US or samples.size()<60) and previous-t0<30000000 and samples.size()<MAX_INTERVALS:
			await RenderingServer.frame_post_draw
			var now:=Time.get_ticks_usec()
			if profile_crowd and draw_start_us!=0:
				draw_sum_us+=now-draw_start_us
				draw_start_us=0
			var steps:=sampled_ticks-last_draw_tick
			if steps<draws_by_steps.size():draws_by_steps[steps]+=1
			if timeline:steps_per_draw.append(steps)
			last_draw_tick=sampled_ticks
			var elapsed:=now-previous;previous=now
			draw_skip+=absi(Engine.get_frames_drawn()-drawn-1);drawn=Engine.get_frames_drawn()
			pacing_ok=pacing_ok and Engine.max_fps==crowd_cap and DisplayServer.window_get_vsync_mode()==crowd_sync and root.size==Vector2i(1920,1080) and root.scaling_3d_scale==1. and Engine.physics_ticks_per_second==60 and Engine.time_scale==1.
			pacing_ok=pacing_ok and not root.use_occlusion_culling and root.msaa_3d==Viewport.MSAA_2X
			if island:
				pacing_ok=pacing_ok and stage.terrain.world_ready and stage.app_focused and not stage.session_menu.pauses_world() and not stage.player_life.dead
			if profile_crowd and count>0:
				for actor:CharacterBody3D in actors:
					if not is_instance_valid(actor):continue
					if actor._physics_profile_frame<=last_profile_frame:continue
					for label:String in actor.physics_work_us:
						var key:="body_"+label
						totals[key]=int(totals.get(key,0))+int(actor.physics_work_us[label])
				if is_instance_valid(actors[0]):last_profile_frame=actors[0]._physics_profile_frame
			samples.append(elapsed)
			gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(viewport))
			physics.append(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)*1000.)
			if elapsed>1000000.0/58:late_58+=1
			if elapsed>1000000.0/60:late_60+=1
			if elapsed>1000000.0/61:late_61+=1
			if elapsed>800000.0/61:late_reserve+=1
			rolling+=elapsed
			if samples.size()>60:rolling-=samples[samples.size()-61]
			if samples.size()>=60:slowest=maxi(slowest,rolling)
		measuring=false;active=false
		if timeline:
			print("CROWD_TIME ",count," ",String.num(start_unix,6)," ",t0," ",OS.get_processor_count())
			for i in range(0,samples.size(),240):
				var last:=mini(i+240,samples.size())
				var render_us:=PackedInt32Array()
				for k in range(i,last):render_us.append(roundi(gpu[k]*1000.))
				print("CROWD_FRAME ",count," ",i," ",JSON.stringify([Array(steps_per_draw.slice(i,last)),Array(render_us)]))
		if profile_crowd:
			process_frame.disconnect(finish_physics_batch)
			RenderingServer.frame_pre_draw.disconnect(begin_crowd_draw)
		var moved:=0
		for i in actors.size():
			if not is_instance_valid(actors[i]):
				check(false,"actor %d from %s retained for the whole sample"%[i+1,starts[i]])
				for group:Node3D in groups:
					group.clear();group.queue_free()
				groups.clear();await frames(3)
				return
		if trace_crowd:check(motion_tick==MOTION_TICKS,"captured the first 600 crowd ticks")
		for i in actors.size():
			if actors[i].global_position.distance_to(starts[i])>1.:moved+=1
			else:print("CROWD_SHORT_MOVE id=",i+1," from=",starts[i]," to=",actors[i].global_position," state=",actors[i].awareness_state," route=",actors[i].navigator.state(actors[i].get_instance_id()))
		var n:=samples.size()
		var ordered:=samples.duplicate();ordered.sort();gpu.sort();physics.sort()
		var p95:=ceili(n*.95)-1
		var stats:={
			"count":count,"groups":groups.size(),"min_active":min_active,"min_chasing":min_chasing,
			"moved_1m":moved,"damage":target.damage_received,"admission_ms":admission_ms,
			"cap":Engine.max_fps,"vsync":DisplayServer.window_get_vsync_mode(),
			"frames":n,"elapsed_ms":(previous-t0)*.001,"missed_draws":draw_skip,
			"ticks":sampled_ticks,"simulation_hz":1e6*sampled_ticks/(previous-t0),
			"host_ms_per_tick":update_us*.001/maxi(1,sampled_ticks),"route_work":route_work,
			"gpu_p95_ms":gpu[p95],"physics_monitor_p95_ms":physics[p95],
			"avg_fps":1e6*n/(previous-t0),"slowest_60_fps":60e6/slowest if slowest else null,
			"p50_ms":ordered[ceili(n*.5)-1]*.001,"p95_ms":ordered[p95]*.001,
			"p99_ms":ordered[ceili(n*.99)-1]*.001,"max_ms":ordered[n-1]*.001,
			"over_58":late_58,"over_60":late_60,"over_61":late_61,"over_reserve":late_reserve,
			"draw_calls":Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			"primitives":Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
		}
		if profile_crowd:
			for group:Node3D in groups:
				var work:Dictionary=group.navigator.take_motion_profile()
				for label:String in work:
					if work[label] is int or work[label] is float:
						totals["motion_"+label]=float(totals.get("motion_"+label,0))+float(work[label])
			for label:String in totals:totals[label]=snappedf(float(totals[label])/maxi(1,sampled_ticks),.01)
			print("CROWD_COST_PER_TICK ",count," ",JSON.stringify(totals))
		stats["profiling"]=profile_crowd
		stats["draws_by_steps"]=Array(draws_by_steps)
		var counted_draws:=0
		var counted_ticks:=0
		for steps in draws_by_steps.size():
			counted_draws+=draws_by_steps[steps]
			counted_ticks+=steps*draws_by_steps[steps]
		check(counted_draws==n and counted_ticks==sampled_ticks,"all frames and simulation steps accounted for")
		if profile_crowd:
			check(physics_frames==n-draws_by_steps[0] and physics_sum_us>0 and process_sum_us>0 and draw_sum_us>0 and physics_sum_us+process_sum_us+draw_sum_us<=previous-t0,"non-overlapping frame phase timings")
			stats["physics_batches"]=physics_frames
			stats["process_to_draw_ms"]=process_sum_us*.001/n
			stats["draw_ms"]=draw_sum_us*.001/n
			stats["residual_ms"]=(previous-t0-physics_sum_us-process_sum_us-draw_sum_us)*.001/n
			stats["physics_batch_ms_per_tick"]=physics_sum_us*.001/maxi(sampled_ticks,1)
			stats["outside_batches_ms_per_frame"]=(previous-t0-physics_sum_us)*.001/n
		stats["island"]=island
		stats["tracing_motion"]=trace_crowd
		stats["tracing_frames"]=timeline
		if island:
			stats["ambient_at_entry"]=world_count
			stats["developer"]=stage.session_menu.developer
		var continuous:=draw_skip==0 and n>=60 and previous-t0>=SAMPLE_US
		var worked:=min_active==count and sampled_ticks>0 and moved==count and budget_ok
		var valid:=failures==0 and pacing_ok and continuous and worked and absf(float(stats.simulation_hz)-60.)<=.5 and not profile_crowd and not trace_crowd and not timeline
		stats["stable_58"]=valid and late_58==0
		stats["stable_61"]=valid and late_61==0
		stats["reserve_61"]=valid and late_reserve==0
		print("CROWD_METRICS ",JSON.stringify(stats))
		print("CROWD_GATE count=",count," stable_58=",stats.stable_58," stable_61=",stats.stable_61," reserve_61=",stats.reserve_61)
		check(pacing_ok,"requested cap and synchronization maintained at 1080p")
		for i in range(0,n,240):print("CROWD_INTERVALS_US ",count," ",i," ",samples.slice(i,mini(i+240,n)))
		check(worked,"active moving crowd with bounded group work")
		check(continuous,"continuous draw sample of at least twelve seconds and sixty frames")
		if "--require-stable-crowd" in OS.get_cmdline_user_args():
			check(stats.stable_58 if crowd_cap else stats.stable_61,"all frames and simulation sustained the requested rate")
	for group:Node3D in groups:
		group.clear();group.queue_free()
	groups.clear();await frames(3)
