# SPDX-License-Identifier: 0BSD
extends SceneTree
const Zombie=preload("res://addons/characters/runtime/zombie.gd")
const World=preload("res://addons/characters/runtime/zombie_world.gd")
var args:=OS.get_cmdline_user_args()
var out:=""
func _initialize()->void:
	for item in args:
		if item.begins_with("--check-evidence-dir="):out=item.trim_prefix("--check-evidence-dir=")
	if out.is_empty() or not "--temporary" in args:
		quit(2)
		return
	run.call_deferred()

func run()->void:
	var fingerprint:=""
	for arg in args:
		if arg.begins_with("--zombie-a-input="):fingerprint=arg.trim_prefix("--zombie-a-input=")
	var library:=World.Styles.Current.CIVILIAN
	if fingerprint.length()!=64 or library.get_meta("inputs_sha256","")!=fingerprint:
		print("FAIL Zombie A package stale. Run py -3 -B tools/check_zombie_a.py sync")
		quit(1)
		return
	if "--inspect" in args:
		var zombie:=Zombie.new()
		zombie.set_simulation_available(false)
		root.add_child(zombie)
		var rig:Skeleton3D=zombie.skeleton
		print("R4 transform ",rig.global_transform)
		for i in rig.get_bone_count():print(i," ",rig.get_bone_name(i)," ",rig.get_bone_global_rest(i).origin)
		var node:MeshInstance3D=zombie.part_meshes.head
		print("R4 head ",node.mesh.get_aabb()," ",node.transform," ",node.skin.get_bind_count()," ",node.skin.get_bind_pose(0)," ",node.skin.get_bind_name(0))
		for key:String in zombie.part_meshes:
			var part:MeshInstance3D=zombie.part_meshes[key]
			print(key," ",part.mesh.get_aabb()," morph=",part.mesh.get_blend_shape_count()," verts=",part.mesh.surface_get_array_len(0)," same=",node.skin==part.skin)
		var proto:Node=load("res://addons/addon_character_calibration/infected/infected_a.gd").new()
		if not proto.build():
			quit(1)
			return
		var actor:Skeleton3D=proto.instantiate_actor()
		var skin:MeshInstance3D=actor.get_node("Skin")
		print("A ",skin.mesh.get_aabb())
		for j in skin.mesh.get_surface_count():
			var a:Array=skin.mesh.surface_get_arrays(j)
			print(skin.mesh.surface_get_name(j)," ",a[0].size()," v ",a[12].size() if a[12]!=null else 0," i ",skin.get_active_material(j).get_class()," ",skin.mesh.surface_get_format(j))
		for kid in actor.get_node("Eyes").get_children():print(kid.name," ",kid.mesh.get_aabb()," ",kid.mesh.surface_get_array_len(0)," ",kid.get_active_material(0))
		zombie.free()
		actor.free()
		proto.free()
	elif "--rules" in args:
		if not measure_rules():
			quit(1)
			return
	elif "--verify" in args:
		if not await verify():
			quit(1)
			return
	elif not await bench():
		quit(1)
		return
	print("ZOMBIE_A PASS")
	quit()

class Sandbox extends Node3D:
	signal surface_batch_ready(token:int,points:PackedVector3Array,normals:PackedVector3Array,epoch:int,revision:int)
	var zombies:=World.new()
	var player:=CharacterBody3D.new()
	var terrain:Node
	var backend:={"world_seed":417}
	var _initial_generation_spawn:=Vector3.ZERO
	var shutdown_requested:=false
	var loading_active:=false
	var pending_edit:=false
	var changed_since_save:=false
	var world_vehicle:={"driving":false}
	var session_menu:Dictionary
	var corpse_loot:Node
	var remote_bodies:Dictionary={}
	var remote_view:=true

class Session extends RefCounted:
	var _spawn_poses:Dictionary={}

var checks:=0
var issues:=0

func check(ok:bool,label:String)->bool:
	checks+=1
	if not ok:
		issues+=1
		print("FAIL ",label)
	return ok

# Same solver and combat workload on both sides of the consolidation.
func measure_rules()->bool:
	var player:=CharacterBody3D.new()
	root.add_child(player)
	var yard:=preload("res://addons/addon_character_calibration/infected/lab_actor.gd").new()
	root.add_child(yard)
	if not yard.setup(player,417):return false
	var host:=World.new()
	var a:=host.make_resident(0)
	root.add_child(a)
	a.set_physics_process(false)
	var target:=preload("res://addons/characters/runtime/zombie_target.gd").new()
	root.add_child(target)
	a.target=target
	target.position.z=.85
	var dt:=1./60.
	var checksum:=0.
	var before:=OS.get_static_memory_usage()
	var objects:=Performance.get_monitor(Performance.OBJECT_COUNT)
	var cpu:=Time.get_ticks_usec()
	for i in 1200:
		var t:=i*dt
		yard.gait.upright(t,true,t*1.1,10.,10.)
		checksum+=yard.actor.get_bone_pose_position(yard.gait.joints.Pelvis).y
		if i%120==0:
			yard.distance=1.1
			yard.pressure.commit(yard)
			a._finish_action()
			a._action_cooldown=0.
			if not a.request_attack("right"):return false
		yard.attack=(i%120)*dt
		yard.pressure.attack_pose(yard,0.)
		a.animation_player.advance(dt)
		if a._active_action=="right":a._tick_attack(dt)
		checksum+=yard.actor.get_bone_pose_position(yard.gait.joints.Pelvis).y
	var elapsed:=Time.get_ticks_usec()-cpu
	print("METRICS ",JSON.stringify({"samples":1200,"attacks":10,"cpu_us":elapsed,"checksum":checksum,"damage":target.damage_received,"objects":Performance.get_monitor(Performance.OBJECT_COUNT)-objects,"bytes":OS.get_static_memory_usage()-before,"peak":OS.get_static_memory_peak_usage()}))
	a.free()
	host.free()
	yard.free()
	player.free()
	var ok:=target.damage_received==220.
	target.free()
	return ok

func pose_error(a:Node,profile:Skeleton3D,clip:String,tick:int)->float:
	profile.force_update_all_bone_transforms()
	a.skeleton.force_update_all_bone_transforms()
	var expected:Array[Transform3D]=[]
	var replay:Array[Transform3D]=[]
	var record:=0.
	var worst:=-1
	for id in profile.get_bone_count():
		var parent:=profile.get_bone_parent(id)
		expected.append((Transform3D.IDENTITY if parent<0 else expected[parent])*profile.get_bone_pose(id))
		replay.append((Transform3D.IDENTITY if parent<0 else replay[parent])*a.skeleton.get_bone_pose(id))
		var error:=expected[id].origin.distance_to(replay[id].origin)
		if error>record:
			record=error
			worst=id
	if record>.002:print("MOTION ",clip," ",tick," error=",record," joint ",profile.get_bone_name(worst)," src=",expected[worst].origin," dst=",replay[worst].origin," time=",a.animation_player.current_animation_position)
	return record

func verify()->bool:
	for path in ["res://addons/player_runtime/session_menu.gd","res://addons/player_runtime/corpse_loot.gd"]:
		var source:Script=load(path)
		check(source!=null and source.can_instantiate(),path)
	var game:=Sandbox.new()
	game.terrain=game
	game.corpse_loot=game
	root.add_child(game)
	game.add_child(game.player)
	game.player.position=Vector3(9,0,9)
	var host:=game.zombies
	game.add_child(host)
	host.enabled=true
	host.readiness=func(_bounds):return true
	var target:=preload("res://addons/characters/runtime/zombie_target.gd").new()
	game.add_child(target)
	host.target=target
	var floor_node:=StaticBody3D.new()
	var collider:=CollisionShape3D.new()
	var box:=BoxShape3D.new()
	box.size=Vector3(40,1,40)
	collider.shape=box
	floor_node.add_child(collider)
	game.add_child(floor_node)
	floor_node.position.y=-.5
	var persist:=preload("res://addons/world_runtime/world_persistence.gd").new()
	var pop:=preload("res://addons/characters/runtime/zombie_population.gd").new()
	host.population=pop
	if not check(pop.prepare(game,host,persist),"register population and style"):return false
	var spawn:=preload("res://addons/player_runtime/developer_spawn.gd").new()
	spawn.game=game
	game.session_menu={"spawner":spawn}
	await physics_frame
	await physics_frame
	var a:=host.spawn_at(Vector3(0,0,-2.8))
	if not check(a!=null and a.initialized and a.revision_id=="infected_a","world defaults to A"):return false
	check(a.skeleton.get_bone_count()==57 and a.part_meshes.size()==14 and a.physical_bones.size()==15,"full rig")
	check(a.actions_enabled and not a.get_behavior_snapshot().r4_actions_enabled and a.attack_specs==a.ATTACKS,"independent A actions")
	var yard:=preload("res://addons/addon_character_calibration/infected/lab_actor.gd").new()
	game.add_child(yard)
	if not check(yard.setup(game.player,417),"yard model"):return false
	var profile:Skeleton3D=yard.actor
	# Each clip starts from the yard's own ready pose. A preceding clutch
	# can leave the left fingers flexed across otherwise unrelated actions.
	var ready_pose:Array[Transform3D]=[]
	for id in profile.get_bone_count():
		ready_pose.append(profile.get_bone_pose(id))
		check(profile.get_bone_parent(id)==a.skeleton.get_bone_parent(id) and profile.get_bone_rest(id)==a.skeleton.get_bone_rest(id),"original bind "+str(id))
	# Compare the world playback against the actual yard solver at its
	# sampled instants, including both injured legs and the chase gait.
	var peak:=0.
	for clip:String in ["Zombie_Walk","Zombie_Alert_Walk","Zombie_Limp_L","Zombie_Limp_R"]:
		var fast:=clip=="Zombie_Alert_Walk"
		yard.gait.bad_leg=-1. if clip.ends_with("_L") else (1. if clip.ends_with("_R") else 0.)
		a._play_animation(clip,true)
		a.animation_player.advance(0.)
		var anim:Animation=a.animation_player.get_animation(clip)
		var clip_length:=anim.length
		var leg:=anim.find_track("Rig:LeftUpLeg",Animation.TYPE_ROTATION_3D)
		check(leg>=0 and anim.track_get_key_count(leg)>=30,clip+" gait keys")
		var steps:=anim.track_get_key_count(leg)-1
		for tick:int in [5,17,30,51]:
			var u:=float(tick)/steps
			a.animation_player.seek(clip_length*u,true)
			a.animation_player.advance(0.)
			yard.gait.upright(clip_length*u,fast,yard.Gait.FIRST_CATCH+yard.Gait.HEAVY_STEP*(1.+u) if fast else u*yard.Gait.STRIDE,10.,10.)
			peak=maxf(peak,pose_error(a,profile,clip,tick))
	yard.gait.bad_leg=0.
	for spec:Dictionary in a.attack_specs.values():
		var action:String=spec.clip
		var anim:Animation=a.animation_player.get_animation(action)
		if spec.has("alias"):
			check(anim==a.animation_player.get_animation(a.attack_specs[spec.alias].clip),"shared strike curve "+action)
		check(is_equal_approx(anim.length,spec.duration_seconds) and is_equal_approx(a.behavior_contract.actions[action].contact_time_seconds,spec.contact_time_seconds),action+" authoring clock")
	# Replay the real lab rig at independent keys, outside any player or host blend.
	for clip:String in ["Zombie_Attack_Right","Zombie_Attack_Both","Zombie_To_Crawl","Zombie_Crawl_Bite"]:
		a._play_animation(clip,true)
		var anim:Animation=a.animation_player.get_animation(clip)
		var steps:=0
		for track in anim.get_track_count():steps=maxi(steps,anim.track_get_key_count(track)-1)
		if not check(steps>0,clip+" moving track"):continue
		for id in ready_pose.size():profile.set_bone_pose(id,ready_pose[id])
		yard.gait.upright(0.,false,0.,10.,10.)
		profile.force_update_all_bone_transforms()
		yard.pressure.reset()
		if clip=="Zombie_To_Crawl":yard.gait.fall.begin(yard.gait)
		elif clip.begins_with("Zombie_Attack"):
			var grab:=clip=="Zombie_Attack_Both"
			yard.pressure.kind=yard.Pressure.CLUTCH if grab else yard.Pressure.SWIPE
			yard.pressure.windup=yard.Pressure.CLUTCH_MARK if grab else yard.Pressure.SWIPE_MARK
			yard.pressure.caught=grab
			yard.pressure.brace(yard.gait)
		for fraction:float in [.18,.43,.58,.67]:
			var tick:=roundi(fraction*steps)
			var time:=anim.length*tick/steps
			a.animation_player.seek(time,true)
			a.animation_player.advance(0.)
			match clip:
				"Zombie_To_Crawl":yard.injury.fall_pose(yard.gait,time)
				"Zombie_Crawl_Bite":yard.injury.crawl_pose(yard.gait,time,time)
				_:yard.pressure.sample_attack(yard.gait,yard.strike,yard.injury,time,time)
			peak=maxf(peak,pose_error(a,profile,clip,tick))

	print("MOTION peak drift mm ",peak*1000.)
	check(peak<.002,"57 joint positions follow yard motion within 2 mm at sample times")
	yard.free()
	for clip:String in a.behavior_contract.actions:
		check(a.animation_player.has_animation(clip),clip)
	var msg:=spawn._place_zombie(game.player,Vector3.RIGHT,"zombie_r4")
	var r4:=spawn.last_spawn
	if not check(is_instance_valid(r4) and r4.revision_id=="r4","legacy tile "+msg):return false
	msg=spawn._place_zombie(game.player,Vector3.LEFT)
	var second:=spawn.last_spawn
	if not check(is_instance_valid(second) and second.revision_id=="infected_a","default tile "+msg):return false
	var old_id:int=r4.get_meta("world_zombie_id")
	var new_id:int=second.get_meta("world_zombie_id")
	check(pop.styles.legacy(old_id) and not pop.styles.legacy(new_id),"independent IDs")
	var styles:=pop.styles.capture()
	check(styles.size()==32 and not pop.styles.restore(PackedByteArray([1])),"invalid style rejected")
	check(pop.styles.restore(PackedByteArray()) and not pop.styles.legacy(old_id),"old unmarked save inherits default")
	check(pop.styles.restore(styles) and pop.styles.legacy(old_id),"legacy bit restores")
	var net:=preload("res://addons/addon_game_session/session_creatures.gd").new()
	var session:=Session.new()
	net.game=game
	net._session=weakref(session)
	a._play_animation("Zombie_Alert_Walk")
	a.animation_player.advance(.22)
	var packet:=net.snapshot()
	net.receive(packet)
	net.present(.016)
	for actor:CharacterBody3D in host.residents:
		var key:="z%d"%actor.get_meta("world_zombie_id",actor.get_instance_id())
		var replica:Node=spawn._replicas.get(key)
		if check(is_instance_valid(replica),"network "+key):
			check((replica.get_meta("zombie_kind")=="zombie")== (actor.revision_id=="infected_a"),"network type "+key)
			check(replica.get_meta("session_animation").current_animation.get_file()==actor._current_clip.get_file(),"network clip "+key)
	spawn.clear_shared()
	a.navigator=null
	a.target=target
	a.navigation_attack_clear=true
	a.awareness_state="chase"
	a.set_physics_process(false)
	for i in 92:a._physics_tick(1./60.)
	print("NAV ",a.position," ",a.state," ",a._current_clip," travel=",a.travelled)
	check(a.travelled>.6 and a.position.z> -2.2,"A approach")
	for attack:String in ["right","left","both","bite"]:
		a.position=Vector3(0,.01,0)
		a.rotation=Vector3.ZERO
		a._finish_action()
		a._action_cooldown=0.
		a.behavior_enabled=false
		target.position=Vector3(0,0,.60 if attack in ["bite","both"] else .85)
		var prev:=target.damage_received
		if check(a.request_attack(attack),"request "+attack):
			for i in 150:a._physics_tick(1./60.)
			print("ATTACK ",attack," ",a._last_contact)
			check(target.damage_received>prev,"contact "+attack)
	a._action_cooldown=0.
	target.position.z=.77
	var prev_damage:=target.damage_received
	check(a.request_attack("both"),"request clutch")
	for i in 60:a._physics_tick(1./60.)
	check(a.held and target.damage_received==prev_damage,"clutch before bite")
	target.position.z=1.7
	for i in 8:a._physics_tick(1./60.)
	target.position.z=.77
	for i in 82:a._physics_tick(1./60.)
	check(target.damage_received==prev_damage and not a.held,"escaping then returning cannot restore the broken hold")
	a._action_cooldown=0.
	a.pressure.reset()
	target.position.z=.85
	var damage_before:=target.damage_received
	if check(a.request_attack(),"automatic attack selection"):
		check(a._active_action=="both" and is_equal_approx(a.animation_player.speed_scale*a.pressure.windup,a.Pressure.CLUTCH_MARK),"yard windup drives playback")
		var at:=-1.
		for frame in 180:
			a._physics_tick(1./60.)
			if at<0. and target.damage_received>damage_before:at=(frame+1)/60.
		check(absf(at-a.pressure.windup-a.Pressure.BITE_DELAY)<.04 and is_equal_approx(a.animation_player.speed_scale,1.),"one attack clock through bite and recovery")
		check(is_equal_approx(target.damage_received-damage_before,a.Pressure.BITE_DAMAGE),"automatic clutch damage once")
	a.receive_hit("torso",7.,a.global_position+Vector3.UP*1.35,Vector3(4.,1.,-5.),false,"firearm")
	for i in 6:a._physics_tick(1./60.)
	check(a.reaction.count==1 and a.reaction.elapsed>0. and a.health<180.,"A directional impact")
	a.receive_hit("upper_arm_l",33.,Vector3.ZERO,Vector3(1.,0.,0.),false,"heavy")
	a.receive_hit("shin_r",18.,Vector3.ZERO,Vector3(2.,0.,0.),false,"heavy")
	check(a.gait.bad_leg==1. and a.injury.arms!=0,"limp and injured arm")
	var damaged:PackedByteArray=a.anatomy.capture_vitals()
	check(second.restore_population_vitals(damaged) and second.gait.bad_leg==1. and second.injury.arms==a.injury.arms,"A injuries restored")
	for mode in [1,2]:
		var z:=host.make_resident(0)
		game.add_child(z)
		z.position.x=8.+mode*2
		if check(z.begin_sleep(mode),"sleep "+str(mode)):
			check(z.sleeper.clips==z.CIVILIAN.get_meta("sleepers"),"A sleeper library")
			var sleep:PackedByteArray=z.sleeper.capture()
			check(not sleep.is_empty(),"sleep capture")
			z.sleeper.wake()
			z.sleeper.tick(.03)
			check(z._current_clip.contains("Wake"),"A wake")
		z.free()
	a.receive_hit("shin_l",80.,Vector3.ZERO,Vector3.ZERO,true)
	for i in 100:a._physics_tick(1./60.)
	check(a._crawling and a.missing.shin_l,"leg loss to crawl")
	a.die()
	await process_frame
	await physics_frame
	check(not a.alive and a._ragdoll_started,"ragdoll")
	for actor:CharacterBody3D in [a,r4]:
		var id:=actor.get_instance_id()
		var pose:=net.body_pose(actor,actor.global_position)
		net.receive_body(["body",id,pose])
		var replica:Node=game.remote_bodies.get(id)
		check(is_instance_valid(replica) and replica.get_meta("rig").get_bone_count()==actor.skeleton.get_bone_count(),"corpse rig")
	second.receive_hit("forearm_r",2.,Vector3.ZERO,Vector3.LEFT,false,"unarmed")
	check(second.injury.bruises==2 and second.injury.arms==1,"first punch bruises the arm")
	second.receive_hit("forearm_r",2.,Vector3.ZERO,Vector3.LEFT,false,"unarmed")
	check(second.injury.bruises==0 and second.injury.arms==3,"second punch disables it")
	second.receive_hit("thigh_l",8.,Vector3.ZERO,Vector3.LEFT,false,"heavy")
	check(second._crawl_transition and not second.missing.thigh_l,"two disabled legs initiate crawl without severing")
	var saved:=pop.capture()
	styles=pop.styles.capture()
	check(styles.size()==35 and not pop.styles.validate_snapshot(styles.slice(0,34)),"sparse injury validation")
	check(pop.store.validate_snapshot(saved),"population snapshot")
	if check(pop.restore(saved) and pop.styles.restore(styles),"population reload"):
		await process_frame
		await physics_frame
		for identity:int in [old_id,new_id]:
			var restored:=host.make_resident(identity)
			check((restored.revision_id=="r4")== (identity==old_id),"reload type")
			restored.free()
			var corpse:=host.make_resident(identity,false,true,0)
			check((corpse.revision_id=="r4")== (identity==old_id),"corpse type")
			corpse.free()
			var record:Dictionary=pop.store.resident(identity)
			var loaded:=host.spawn_at(record.position,false,true,identity,417,true)
			if not check(loaded!=null,"streamed spawn"):continue
			for i in 200:
				if loaded.prepare_configuration_step(750) or loaded.configuration_failed:break
			if not check(host.finish_spawn(loaded,identity,417),"publish staged actor"):continue
			pop._finish_admission(loaded,record,true)
			check(pop.failure.is_empty() and loaded.get_meta("world_zombie_id",0)==identity,"restored persistent resident")
			if identity==new_id:
				check(loaded._crawling and loaded.injury.arms==3 and loaded.revision_id=="infected_a","non-sever injuries survive reload")
			else:check(loaded._r4_enabled and loaded.revision_id=="r4","legacy model and motions survive reload")
	game.free()
	await process_frame
	print("ZOMBIE_A checks=",checks," failed=",issues)
	return issues==0

func create_actor(legacy:bool)->Node3D:
	if legacy:return Zombie.new()
	if "--world" in args:
		var host:=World.new()
		var actor:Node3D=host.call("make_resident",0)
		host.free()
		return actor
	return World.Styles.provider(false).new()

func bench()->bool:
	var review:="--review" in args
	var camera:=Camera3D.new()
	camera.fov=39.
	root.add_child(camera)
	camera.position=Vector3(0,1.26,3.8 if review else 5.2)
	camera.look_at(Vector3(0,.935,0))
	var env:=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("4e6066")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("dce7ff")
	env.ambient_light_energy=.55
	camera.environment=env
	var light:=DirectionalLight3D.new()
	light.rotation_degrees=Vector3(-42.,29.,0)
	light.light_energy=1.6
	light.shadow_enabled=true
	root.add_child(light)
	var actors:Array[Node3D]=[]
	var viewport:=root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport,true)
	var init:=Time.get_ticks_usec()
	var memory:=OS.get_static_memory_usage()
	var count:=Performance.get_monitor(Performance.OBJECT_COUNT)
	var inputs:=Zombie.LoadInputs.new()
	var geometry:RefCounted
	var reads:=0
	for i in (3 if review else 6):
		var z:=create_actor("--baseline" in args or (review and i==0))
		z.set_simulation_available(false)
		z.geometry_template=geometry
		z.load_inputs=inputs
		z.process_mode=Node.PROCESS_MODE_DISABLED
		root.add_child(z)
		if not z.initialized or z.part_meshes.size()!=14 or z.physical_bones.size()<14:return false
		z.position.x=(float(i)-1.)*1.12 if review else (float(i)-2.5)*.88
		if review and i==2:z.rotation.y=1.2
		actors.append(z)
		reads+=z.render_bake_surface_reads
		geometry=z.anatomy
		z._play_animation("Zombie_Idle")
	var init_us:=Time.get_ticks_usec()-init
	var allocated:=OS.get_static_memory_usage()-memory
	var objects:=Performance.get_monitor(Performance.OBJECT_COUNT)-count
	var cpu:=0
	var gpu:=0.
	var draw:=0.
	var prim:=0.
	var render_cpu:=0.
	var result:=0.
	var frames:=4 if review else 144
	for k in range(-24,frames):
		var before:=Time.get_ticks_usec()
		for i in actors.size():
			var z:=actors[i]
			if k==0 and not review:z._play_animation("Zombie_Walk")
			if k==72:z._play_animation("Zombie_Attack")
			z.animation_player.advance(1./60.)
			z.skeleton.force_update_all_bone_transforms()
			if k>=0:result+=z.skeleton.get_bone_global_pose(33).origin.y
		if k>=0:cpu+=Time.get_ticks_usec()-before
		await RenderingServer.frame_post_draw
		if k>=0:
			gpu+=RenderingServer.viewport_get_measured_render_time_gpu(viewport)
			render_cpu+=RenderingServer.viewport_get_measured_render_time_cpu(viewport)
			draw+=Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
			prim+=Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
	print("METRICS ",JSON.stringify({"actors":actors.size(),"ticks":frames*actors.size(),"pose_checksum":result,"spawn_us":init_us,"pose_us":cpu,"render_ms":render_cpu/frames,"gpu_ms":gpu/frames,"draws":draw/frames,"primitives":prim/frames,"objects":objects,"allocated":allocated,"readbacks":reads,"peak":OS.get_static_memory_peak_usage(),"gpu_bytes":Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)}))
	if review:
		if not capture("actors"):return false
		camera.position=Vector3(0,1.61,1.18)
		camera.look_at(Vector3(0,1.48,0))
		await RenderingServer.frame_post_draw
		if not capture("close"):return false
		camera.position=Vector3(.32,1.26,4.05)
		camera.look_at(Vector3(.32,.935,0))
		for i in actors.size():
			var actor:=actors[i]
			actor._play_animation(["Zombie_Walk_Drag_Right","Zombie_Alert_Walk","Zombie_Attack_Both"][i],true)
			actor.animation_player.advance([.49,.74,1.35][i])
		await RenderingServer.frame_post_draw
		if not capture("actions"):return false
	for z in actors:z.free()
	return result>0. and draw>0

func capture(label:String)->bool:
	var image:=root.get_texture().get_image()
	if image.get_width()>1350:image.resize(1280,720,Image.INTERPOLATE_LANCZOS)
	var jpg:=image.save_jpg_to_buffer(.92)
	if jpg.size()>218*1024:return false
	var file:=FileAccess.open(out.path_join(label+".jpg"),FileAccess.WRITE)
	return file!=null and file.store_buffer(jpg)
