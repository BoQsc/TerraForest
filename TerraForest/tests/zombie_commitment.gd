# SPDX-License-Identifier: 0BSD
extends SceneTree
const WorldCheck=preload("res://tests/zombie_a_world.gd")

class Guest extends RefCounted:
	var mode:="hosting"
	var social:
		get:return self
	func is_admin(_id:int)->bool:return false

var checks:=0
var failures:=0
var folder:="res://reports/zombie_commitment"
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures+=1
	print(("PASS " if ok else "FAIL ")+label)
func _initialize()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--check-evidence-dir="):folder=arg.trim_prefix("--check-evidence-dir=")
		if arg.begins_with("--pressure-output="):folder=arg.trim_prefix("--pressure-output=")
	run.call_deferred()
func run()->void:
	var brain=ClassDB.instantiate("NativeZombieAwareness");brain.configure(1,12);brain.add_agent(1,Vector3.ZERO)
	brain.set_profile(1,{"forget_seconds":20.,"pursuit_seconds":36.,"notice_seconds":.2,"near_sense_range":6.})
	brain.provoke(1,Vector3(0,0,8))
	for frame in 120:brain.advance(1,Vector3.ZERO,1./60.,true,"planning")
	check(brain.status(1).state=="reposition" and brain.status(1).provoked,"stalled pursuit chooses tactical recovery without discarding retaliation")
	var goal:Vector3=brain.status(1).goal
	brain.observe(1,Vector3(0,0,8),true,8)
	check(brain.status(1).state=="reposition" and brain.status(1).goal==goal,"fresh sight updates evidence without cancelling the recovery action")
	check(not brain.accept_roam(1,Vector3.INF) and brain.status(1).provoked and brain.status(1).urgent,"unsupported recovery endpoint cannot erase engagement")
	brain.observe(1,Vector3(50,0,50),false,70)
	for frame in 60*8:brain.advance(1,Vector3.ZERO,1./60.,true,"blocked")
	check(brain.status(1).urgent and brain.status(1).provoked,"blocked navigation retains active pursuit/search rather than causing disinterest")
	check(brain.hear(1,Vector3.ZERO,Vector3(0,0,4),8),"fresh nearby audible evidence renews a blocked encounter")
	for frame in 60*15:brain.advance(1,Vector3.ZERO,1./60.,true,"blocked")
	check(brain.status(1).urgent,"renewed evidence extends the encounter even while paths fail")
	for frame in 60*22:brain.advance(1,Vector3.ZERO,1./60.,true,"blocked")
	check(not brain.status(1).urgent,"escaping without fresh evidence still permits eventual disengagement")
	var stage:=WorldCheck.Sandbox.new();root.add_child(stage)
	stage.terrain=stage
	stage.corpse_loot=stage
	var floor:=StaticBody3D.new();stage.add_child(floor);floor.position.y=-.5
	var collision:=CollisionShape3D.new();var box:=BoxShape3D.new();box.size=Vector3(40,1,40);collision.shape=box;floor.add_child(collision)
	var player:=stage.player;stage.add_child(player);player.position=Vector3(0,0,.85)
	var target=preload("res://addons/characters/runtime/zombie_target.gd").new();player.add_child(target)
	var host=stage.zombies;stage.add_child(host);host.enabled=true;host.population_enabled=false;host.target=target;host.readiness=func(_bounds:AABB):return true
	await physics_frame;await physics_frame
	var actor:CharacterBody3D=host.spawn_at(Vector3.ZERO);check(actor!=null,"retaliation fixture admits a real standing body")
	if actor==null:stage.free();quit(1);return
	host.configure_encounter(actor,{"profile":"shambler"})
	player.position=Vector3(0,3,8)
	var recovered:=false
	var recovery_travel:=0.;var previous:Vector3=actor.position;var recovery_extent:=0.
	for frame in 60*6:
		host.update(1./60.,player.position,true);await physics_frame
		var step:Vector3=actor.position-previous;step.y=0;recovery_travel+=step.length();previous=actor.position
		recovery_extent=maxf(recovery_extent,Vector2(actor.position.x,actor.position.z).length())
		if actor.awareness_state=="reposition":recovered=true
	check(recovered and recovery_travel>.8 and recovery_extent>.35 and host.awareness.status(actor.get_instance_id()).urgent,"unreachable elevated recipient produces actual validated recovery movement instead of endless standing")
	check(target.damage_received==0,"tactical recovery cannot authorize attacks on an unreachable elevated player")
	host.clear();await physics_frame;await physics_frame
	player.position=Vector3(0,0,.85);actor=host.spawn_at(Vector3.ZERO)
	check(actor!=null,"repeated-hit fixture admits a fresh healthy body")
	if actor==null:stage.free();quit(1);return
	host.configure_encounter(actor,{"profile":"shambler"})
	for frame in 60*6:
		if frame%12==0:actor.receive_hit("torso",1.,actor.position+Vector3.UP)
		host.update(1./60.,player.position,true);await physics_frame
	check(actor.alive and actor.health<180,"repeated blows continue to damage the real anatomy")
	check(target.damage_received>0,"light repeated hits cannot permanently cancel zombie retaliation")
	var retaliation:float=target.damage_received
	var health:float=actor.health
	host.clear()
	await physics_frame
	await physics_frame
	player.position=Vector3(0,0,.78)
	actor=host.spawn_at(Vector3.ZERO)
	if actor==null:stage.free();quit(1);return
	actor.set_physics_process(false)
	_test_directions(actor)
	_test_moving_contact(host,actor,target)
	host.clear()
	await physics_frame
	await physics_frame
	# A small retreat and a real escape start from the same wind-up.
	for retreat:float in [.36,.55]:
		player.position=Vector3(0,0,1.14)
		target.damage_received=0.
		actor=host.spawn_at(Vector3.ZERO)
		if actor==null:stage.free();quit(1);return
		host.configure_encounter(actor,{"profile":"shambler"})
		var start:=-1
		var distance:=0.
		for frame in 135:
			if start>=0 and frame==start+16:player.position.z+=retreat
			host.update(1./60.,player.position,true)
			await physics_frame
			if start<0 and actor.state=="attack":
				start=frame
				distance=actor._target_distance()
			if actor._attack_sent:break
		check(start>=0 and distance>1.08 and distance<=1.15,"hook starts beyond the stationary hand range")
		check(actor.position.z>.43 and actor.position.z<=.54,"one guarded committed step advances the body")
		if retreat<.5:
			check(target.damage_received==22.,"a small retreat still permits one real hand contact")
		else:
			check(actor._attack_sent and target.damage_received==0.,"a deliberate retreat escapes the committed step")
		if retreat<.5:
			host.clear()
			await physics_frame
			await physics_frame
	# Take two blows during the release. They should blend with each other
	# without restarting the action, its hit marker or the locomotion clock.
	var action:String=actor._active_action
	var cursor:float=actor._action_time
	var contact:Vector3=actor.global_position+Vector3.UP*1.38
	actor.receive_hit("torso",2.,contact,Vector3.RIGHT*2.)
	for tick in 5:
		host.update(1./60.,player.position,true)
		await physics_frame
	var turn:Vector3=actor.reaction._pose_turn
	actor.receive_hit("torso",2.,contact,Vector3.LEFT*2.)
	host.update(1./60.,player.position,true)
	await physics_frame
	check(turn.length()>.02 and actor.reaction._pose_turn.dot(turn)>0.,"successive opposing hits blend from the current recoil")
	check(not action.is_empty() and actor._active_action==action and actor._action_time>cursor and target.damage_received==0.,"light reactions preserve the running strike and never repeat damage")
	var old_hits:int=actor.reaction.count
	actor.receive_hit("torso",2.,contact,Vector3.UP,false,"melee",false,false)
	check(actor.reaction.count==old_hits,"suppressed impact does not add a recoil")
	actor.receive_hit("torso",2.,contact,Vector3.RIGHT,false,"heavy")
	check(actor._active_action.is_empty() and actor._current_clip=="Zombie_Hit" and actor._hit_timer>0.,"heavy stagger still interrupts a strike")
	var pop:=preload("res://addons/characters/runtime/zombie_population.gd").new()
	host.population=pop
	var persist:=preload("res://addons/world_runtime/world_persistence.gd").new()
	check(pop.prepare(stage,host,persist),"population prepared for developer requests")
	var spawn:=preload("res://addons/player_runtime/developer_spawn.gd").new()
	spawn.game=stage
	stage.session_menu={"spawner":spawn}
	var before:int=pop.store.statistics().slots
	var denied:=spawn.authority_spawn({"principal":22},"zombie",Guest.new())
	check(not denied.ok and host.residents.size()==1 and pop.store.statistics().slots==before,"guest cannot create a resident or reserve a population slot")
	player.position=Vector3(8.,0.,8.)
	spawn._place_zombie(player,Vector3.RIGHT)
	var placed:=spawn.last_spawn
	if is_instance_valid(placed):
		check(placed.get_meta("encounter_profile","")=="shambler" and placed.global_basis.z.dot(Vector3.LEFT)>.99,"default developer placement faces its nearest recipient with the standard encounter profile")
	spawn._place_zombie(player,Vector3.LEFT,"zombie_r4")
	check(is_instance_valid(placed) and placed.get_script()==actor.get_script() and placed.revision_id=="infected_a" and is_instance_valid(spawn.last_spawn) and spawn.last_spawn.revision_id=="r4","developer and ordinary residents share Zombie A and preserve explicit R4")
	if is_instance_valid(placed):
		var net:=preload("res://addons/addon_game_session/session_creatures.gd").new()
		var session:=WorldCheck.Session.new()
		net.game=stage
		net._session=weakref(session)
		placed._play_animation("Zombie_Alert_Walk")
		placed.animation_player.advance(.22)
		var packet:=net.snapshot()
		net.receive(packet)
		net.present(.016)
		var replica:Node=spawn._replicas.get("z%d"%placed.get_meta("world_zombie_id"))
		check(is_instance_valid(replica) and not replica.has_method("request_attack") and replica.get_meta("session_animation").current_animation==placed._current_clip and host.residents.size()==3,"replicated Zombie A follows host playback without a second combat actor")
		spawn.clear_shared()
	await _stumble_trials(stage,host,player)
	# Keep the synchronized, fixed-cursor path under its existing checks.
	host.session_targets.append(target)
	await _knockdown_trials(stage,host,player)
	host.session_targets.clear()
	await _physical_trials(stage,host,player)
	DirAccess.make_dir_recursive_absolute(folder)
	FileAccess.open(folder.path_join("result.json"),FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failures":failures,"recovery_travel":recovery_travel,"recovery_extent":recovery_extent,"retaliation_damage":retaliation,"zombie_health":health},"  "))
	host.clear();stage.free();await process_frame
	print("ZOMBIE_COMMITMENT checks=",checks," failures=",failures);quit(1 if failures else 0)

# Evaluate the same frame of the real walking clip for each direction.
# These measure the resulting skeleton, including a turned resident.
func _sample_hit(actor:CharacterBody3D,bone:int,offset:Vector3,push:Vector3)->void:
	var rig:Skeleton3D=actor.skeleton
	actor.animation_player.seek(.37,true)
	actor.reaction.reset()
	var hit:=rig.get_bone_global_pose(bone).origin+offset
	actor.reaction.begin(actor,bone,rig.global_transform*hit,rig.global_basis*push*14.)
	actor.reaction.apply(actor.gait,.1)

func _stumble_trials(stage:Node3D,host:Node3D,player:Node3D)->void:
	host.force_pursuit=true
	for trial in ["center","edge","left","right","low","vertical","suppressed","wall","ledge"]:
		host.clear()
		await physics_frame
		await physics_frame
		var x:=19.75 if trial=="ledge" else 0.
		var wall:StaticBody3D
		if trial=="wall":
			wall=StaticBody3D.new()
			var shape:=BoxShape3D.new()
			shape.size=Vector3(.1,2.,5.)
			var collider:=CollisionShape3D.new()
			collider.shape=shape
			wall.add_child(collider)
			wall.position=Vector3(.39,1.,0.)
			stage.add_child(wall)
			await physics_frame
		player.position=Vector3(x,0.,7.)
		host._spawn_serial=0
		var actor:CharacterBody3D=host.spawn_at(Vector3(x,0.,0.))
		if actor==null:
			check(false,"standing stumble fixture admitted for "+trial)
			return
		host.configure_encounter(actor,{"profile":"shambler"})
		for tick in 36:
			host.update(1./60.,player.position,true)
			await physics_frame
		var start:=actor.global_position
		var rig:Skeleton3D=actor.skeleton
		var point:Vector3=rig.global_transform*rig.get_bone_global_pose(actor.gait.joints.Chest).origin
		if trial=="edge":point.x+=.22
		if trial=="low":point=rig.global_transform*rig.get_bone_global_pose(actor.gait.legs[0].knee).origin
		var push:=Vector3.FORWARD
		if trial=="left":push=Vector3.LEFT
		if trial in ["right","wall","ledge"]:push=Vector3.RIGHT
		if trial=="vertical":push=Vector3.DOWN
		var hit:={"zombie":actor,"part":"shin_l" if trial=="low" else "torso","position":point}
		var accepted:bool=host.apply_hit(hit,5.,push,"cutting" if trial=="low" else "firearm",{"reaction":trial!="suppressed"})
		var count:int=actor._stumble_steps
		var reach:=Vector3.ZERO
		var peak:=[0.,0.]
		var peak_tick:=[0,0]
		var farthest:=0.
		var highest_jump:=0.
		var last:Vector3=rig.get_bone_global_pose(actor.gait.joints.Pelvis).origin
		for tick in 96:
			if trial=="center" and tick in [8,17,51]:
				var hp:float=actor.health
				var left:float=actor._hit_timer
				actor.receive_hit("torso",2.,point,Vector3.BACK*2.,false,"melee" if tick==8 else "heavy",tick!=17)
				check(actor.health<hp and actor._hit_timer==left and actor._down_time<0.,"light, suppressed and post-stumble hits still hurt without restarting steps at tick %d"%tick)
			host.update(1./60.,player.position,true)
			await physics_frame
			var hip:Vector3=rig.get_bone_global_pose(actor.gait.joints.Pelvis).origin
			highest_jump=maxf(highest_jump,hip.distance_to(last))
			last=hip
			if actor.state!="stagger":continue
			reach=actor.global_position-start
			farthest=maxf(farthest,reach.x)
			for i in 2:
				var y:=rig.get_bone_global_pose(actor.gait.legs[i].ankle).origin.y
				if y>peak[i]:peak[i]=y;peak_tick[i]=tick
		match trial:
			"center":
				check(accepted and count==2 and reach.z<-.38 and reach.z>-.46 and absf(reach.x)<.04,"a direct chest hit reverses an advancing zombie for two bounded steps")
				check(minf(peak[0],peak[1])>.16 and absi(peak_tick[0]-peak_tick[1])>9,"the two boots lift on separate beats")
				check(actor.state=="shamble" and actor._stumble_steps==0 and actor.position.z>start.z+reach.z+.16 and highest_jump<.08,"weight settles back into the moving gait without a hip snap")
			"edge":
				check(accepted and count==1 and reach.z<-.18 and reach.z>-.26 and reach.x>.035,"a glancing rib hit makes a single shorter diagonal catch")
			"left","right":
				check(accepted and count==2 and reach.dot(push)>.38 and peak_tick[int(push.x>0.)]>peak_tick[int(push.x<0.)],"a "+trial+" shove lifts the outward foot first")
			"low":
				check(accepted and count==1 and reach.z<-.18 and actor._current_clip=="Zombie_Limp_L","a low cutting hit takes one step and returns to the injured gait")
			"vertical","suppressed":
				check(accepted and count==0,trial+" hit creates no horizontal step")
			"wall","ledge":
				check(accepted and count>0 and farthest<(.12 if wall else .26) and actor.is_on_floor(),"native guard stops the stumble at a "+trial)
		if wall:wall.queue_free()

func _knockdown_trials(stage:Node3D,host:Node3D,player:Node3D)->void:
	var net:=preload("res://addons/addon_game_session/session_creatures.gd").new()
	var session:=WorldCheck.Session.new()
	net.game=stage
	net._session=weakref(session)
	var angles:={"recover":Vector3.RIGHT,"blocked":Vector3.LEFT,"buckle":Vector3.FORWARD,
		"lethal":Vector3.BACK,"back":Vector3.BACK,"front":Vector3.FORWARD,"glance":Vector3.BACK,
		"oblique":Vector3(.5,0.,-.866)}
	for trial:String in angles:
		host.clear()
		await physics_frame
		await physics_frame
		player.position=Vector3(0.,0.,7.)
		host._spawn_serial=0
		var actor:CharacterBody3D=host.spawn_at(Vector3.ZERO)
		if actor==null:
			check(false,"standing follow-up fixture admitted for "+trial)
			return
		host.configure_encounter(actor,{"profile":"shambler"})
		for tick in 36:
			host.update(1./60.,player.position,true)
			await physics_frame
		var rig:Skeleton3D=actor.skeleton
		var injured:bool=trial in ["blocked","buckle"]
		var point:Vector3=actor.position+Vector3.UP*1.35
		var hit:={"zombie":actor,"part":"torso","position":point}
		var first:=hit.duplicate()
		if injured:
			first.part="shin_l"
			first.position=rig.global_transform*rig.get_bone_global_pose(actor.gait.legs[0].knee).origin
		host.apply_hit(first,28. if trial=="recover" else 5.,Vector3.FORWARD,"cutting" if injured else "firearm")
		if trial=="recover":
			host.apply_hit(hit,2.,Vector3.FORWARD,"firearm")
			check(actor._stumble_steps==2 and actor._down_time<0.,"two pellets before the first step make one stumble")
		var delay:=14 if trial=="recover" else (28 if injured else 8)
		for tick in delay:
			host.update(1./60.,player.position,true)
			await physics_frame
		var start:=actor.position
		var tall:Shape3D=actor.capsule.shape
		var hp:float=actor.health
		var axis:Vector3=angles[trial]
		if trial=="oblique":actor.rotation.y+=.67
		var point_on_chest:=rig.get_bone_global_pose(actor.gait.joints.Chest).origin
		if trial=="glance":point_on_chest.x+=.22
		hit.position=rig.global_transform*point_on_chest
		var facing:=actor.global_basis
		var accepted:bool=host.apply_hit(hit,28. if trial=="recover" else 5.,rig.global_basis*axis,"firearm" if trial=="recover" else "heavy")
		check(accepted and actor.health<hp and actor.state=="falling" and actor._stumble_steps==0 and not actor.request_attack("bite") and actor._last_rejection=="Another action is recovering","a heavy follow-up takes over the stumble and locks attacks for "+trial)
		check(not host.session_targets.is_empty() and actor._fall==null,
				"shared knockdown keeps one replicated fall cursor without local joint simulation for "+trial)
		var ceiling:StaticBody3D
		var stayed:=true
		var last_y:=0.
		var jump:=0.
		var stood_at:=-1
		var landed:=Vector3.ZERO
		var knee_floor:=INF
		var hand_error:=0.
		var arm_samples:=0
		for tick in 224:
			if tick==62:
				var hip:=rig.get_bone_global_pose(actor.gait.joints.Pelvis).origin
				var head:=rig.get_bone_global_pose(actor.gait.joints.Head).origin
				check(actor.state=="down" and hip.y<.24 and head.y<.33 and actor.capsule.shape!=tall and actor.injury_bits()>>6==(1 if injured else 0),"grounded pose keeps the original leg condition for "+trial)
				landed=head
				var direction:=(head-hip).slide(Vector3.UP).normalized()
				var chest:=-rig.get_bone_global_pose(actor.gait.joints.Chest).basis.z
				var line:Vector3=actor.capsule.global_basis.y
				check(direction.dot(axis)>(.66 if trial=="glance" else .93) and absf(line.dot(rig.global_basis*direction))>.95 and actor.global_basis.is_equal_approx(facing),"body and collision follow the incoming blow in rig space for "+trial)
				if trial=="glance":
					check(direction.x>.45,"a glancing hit on the right ribs skews an otherwise straight fall")
				elif trial in ["recover","blocked"]:
					check(absf(chest.y)<.35 and absf(direction.x)>.90,"the sideways landing rests on the downhill shoulder for "+trial)
				elif trial=="front" or trial=="back":
					check(chest.y*axis.z>.85,"the chest faces the correct way for "+trial)
				if trial=="blocked":
					ceiling=StaticBody3D.new()
					var shape:=BoxShape3D.new()
					shape.size=Vector3(2.,.18,2.)
					var collider:=CollisionShape3D.new()
					collider.shape=shape
					ceiling.add_child(collider)
					ceiling.position=start+Vector3.UP*1.18
					stage.add_child(ceiling)
				elif trial=="buckle":
					host.apply_hit(first,5.,Vector3.RIGHT,"heavy")
				elif trial=="lethal":
					host.apply_hit(hit,500.,Vector3.RIGHT,"heavy")
					check(not actor.alive,"lethal damage while down goes to the existing death path")
					break
			if actor.state=="getting_up":
				for leg in actor.gait.legs:knee_floor=minf(knee_floor,rig.get_bone_global_pose(leg.knee).origin.y)
			if actor.state=="getting_up" and landed!=Vector3.ZERO:
				var lifting:=rig.get_bone_global_pose(actor.gait.joints.Head).origin
				check(lifting.distance_to(landed)<.06,"rise begins from the actual landing for "+trial)
				landed=Vector3.ZERO
			if trial=="recover" and tick==70:
				var suspended:float=actor._down_time
				host.update(1./60.,player.position,false)
				await physics_frame
				check(actor._down_time==suspended and not host.apply_hit(hit,5.,Vector3.RIGHT,"heavy"),"a suspended resident waits without taking damage or losing the recovery pose")
			if trial in ["recover","back","front","glance"] and tick in [66,111]:
				var before:float=actor._down_time
				hp=actor.health
				host.apply_hit(hit,3.,Vector3.FORWARD,"heavy")
				check(actor.health<hp and actor._down_time==before and actor._active_action.is_empty(),"hits during "+actor.state+" damage without extending recovery")
				net.receive(net.snapshot())
				net.present(.016)
				var replica:Node=stage.session_menu.spawner._replicas.get("z%d"%actor.get_meta("world_zombie_id",actor.get_instance_id()))
				var playback:AnimationPlayer=replica.get_meta("session_animation") if is_instance_valid(replica) else null
				check(playback!=null and playback.current_animation=="Zombie_To_Crawl" and absf(playback.current_animation_position-actor.animation_player.current_animation_position)<.002,"guest matches the host pose cursor during "+actor.state)
				if is_instance_valid(replica):
					var guest:Skeleton3D=replica.get_node("Rig")
					var guest_head:=guest.get_bone_global_pose(actor.gait.joints.Head).origin
					check(guest_head.distance_to(rig.get_bone_global_pose(actor.gait.joints.Head).origin)<.025,"the guest follows the "+trial+" body during "+actor.state)
			if trial in ["front","oblique"]:
				if tick%4==0:net.receive(net.snapshot())
				net.present(1./60.)
				if tick%4==0 and actor.state=="getting_up":
					var view:Node=stage.session_menu.spawner._replicas.get("z%d"%actor.get_meta("world_zombie_id",actor.get_instance_id()))
					if is_instance_valid(view):
						var body:Skeleton3D=view.get_node("Rig")
						for leg in actor.gait.legs:
							var wrist:=rig.get_bone_global_pose(leg.hand).origin
							hand_error=maxf(hand_error,wrist.distance_to(body.get_bone_global_pose(leg.hand).origin))
						arm_samples+=1
			if trial=="blocked" and tick==105:
				check(actor.state=="rise_blocked" and actor.capsule.shape!=tall and not actor.request_attack("bite"),"a low ceiling keeps the resident prone")
				ceiling.queue_free()
			if actor._down_time>=0.:
				stayed=stayed and actor._active_action.is_empty() and actor._hit_timer>0. and actor.position.distance_to(start)<.03
			elif stood_at<0:stood_at=tick
			host.update(1./60.,player.position,true)
			await physics_frame
			if trial=="buckle" and actor._crawling:break
			var y:=rig.get_bone_global_pose(actor.gait.joints.Pelvis).origin.y
			if tick>=88:jump=maxf(jump,absf(y-last_y))
			last_y=y
		if trial=="buckle":
			check(actor._down_time<0. and actor._crawling and actor.injury_bits()>>6==3,"another bad leg hit while prone switches to permanent crawl")
		elif trial!="lethal":
			if trial in ["recover","blocked"]:
				check(knee_floor>.07 and is_finite(knee_floor),"both knees clear the floor during the "+trial+" side rise")
			if trial in ["front","oblique"]:
				check(arm_samples>=18 and hand_error<.025,"the guest follows both hands throughout the "+trial+" rise")
			check(stayed and stood_at>155 and stood_at<(201 if injured else 166) and actor.capsule.shape==tall,"one bounded recovery restores the standing body for "+trial)
			check(actor.state=="shamble" and actor.position.z>start.z+.14 and jump<.09 and actor._current_clip==("Zombie_Limp_L" if injured else "Zombie_Alert_Walk"),"rise blends into pursuit on the original gait for "+trial)
		stage.session_menu.spawner.clear_shared()

func _test_directions(actor:CharacterBody3D)->void:
	var rig:Skeleton3D=actor.skeleton
	var j:Dictionary=actor.gait.joints
	actor.rotation.y=1.13
	actor._play_animation("Zombie_Alert_Walk",true)
	actor.animation_player.seek(.37,true)
	var chest:=rig.get_bone_global_pose(j.Chest)
	var head:=rig.get_bone_global_pose(j.Head)
	var left:=rig.get_bone_pose_rotation(j.Forearm_L)
	var right:=rig.get_bone_pose_rotation(j.Forearm_R)
	var knee:=rig.get_bone_global_pose(j.Shin_L)
	var boot:=rig.get_bone_global_pose(j.Foot_L)
	var other:=rig.get_bone_global_pose(j.Shin_R)
	_sample_hit(actor,j.Chest,Vector3.LEFT*.15,Vector3.BACK)
	var first:Basis=rig.get_bone_global_pose(j.Chest).basis*chest.basis.transposed()
	_sample_hit(actor,j.Chest,Vector3.RIGHT*.15,Vector3.BACK)
	var second:Basis=rig.get_bone_global_pose(j.Chest).basis*chest.basis.transposed()
	check(first.get_euler().y>.07 and second.get_euler().y<-.07,"opposite ribs twist the walking chest in opposite directions")
	_sample_hit(actor,j.Chest,Vector3.RIGHT*.15,Vector3.FORWARD)
	var reverse:Basis=rig.get_bone_global_pose(j.Chest).basis*chest.basis.transposed()
	check(second.get_euler().x>.09 and reverse.get_euler().x<-.09,"reversing the incoming angle reverses recoil on a rotated resident")
	_sample_hit(actor,j.Head,Vector3.ZERO,Vector3.RIGHT)
	var jaw:Basis=rig.get_bone_global_pose(j.Head).basis*head.basis.transposed()
	var ribs:Basis=rig.get_bone_global_pose(j.Chest).basis*chest.basis.transposed()
	check(jaw.get_euler().z<-.20 and absf(ribs.get_euler().z)<.12,"a side hit to the head whips the neck more than the ribs")
	_sample_hit(actor,j.Forearm_L,Vector3.ZERO,Vector3.BACK)
	check(left.angle_to(rig.get_bone_pose_rotation(j.Forearm_L))>.025 and right.angle_to(rig.get_bone_pose_rotation(j.Forearm_R))<.001,"a direct elbow hit deflects the struck arm independently")
	_sample_hit(actor,j.Shin_L,Vector3.ZERO,Vector3.RIGHT)
	check(rig.get_bone_global_pose(j.Shin_L).origin.distance_to(knee.origin)>.012 and rig.get_bone_global_pose(j.Foot_L).is_equal_approx(boot) and rig.get_bone_global_pose(j.Shin_R).is_equal_approx(other),"a struck knee gives without sliding the boot or moving the opposite leg")
	for frame in 30:
		actor.animation_player.seek(.37,true)
		actor.reaction.apply(actor.gait,1./60.)
	check(rig.get_bone_global_pose(j.Shin_L).is_equal_approx(knee) and rig.get_bone_global_pose(j.Head).is_equal_approx(head),"recovery returns to the sampled gait without joint drift")
	actor.rotation.y=0.

func _test_moving_contact(host:Node3D,actor:CharacterBody3D,target:Node3D)->void:
	actor.target=target
	actor.navigation_attack_clear=true
	actor.behavior_enabled=false
	target.damage_received=0.
	if not actor.request_attack("right"):
		check(false,"right hook setup")
		return
	for tick in 43:actor._physics_tick(1./60.)
	var point:Vector3=actor.anatomy.sample_bounds("forearm_r",actor.global_transform).get_center()
	var accepted:bool=host.apply_hit({"zombie":actor,"part":"forearm_r","position":point},1.,Vector3.LEFT,"unarmed")
	for tick in 6:actor._physics_tick(1./60.)
	# The hit is six frames old, just before the contact mark. Compare
	# the applied angles to this same hit's unattenuated response.
	var elbow:int=actor.gait.joints.Forearm_R
	var arm:Vector3=actor.reaction._arms.get(elbow,Vector3.ZERO)
	var full:Vector3=actor.reaction._arm_turns.get(elbow,Vector3.ZERO)
	check(actor.reaction._pose_turn.length()>.58*actor.reaction._turn.length() and arm.length()>.51*full.length(),"a committed hook retains visible torso and forearm recoil")
	check(accepted and actor._active_action=="right" and is_equal_approx(actor.reaction.elapsed,.1) and not actor._attack_sent,"a forearm hit blends exactly once per tick through the windup")
	actor._physics_tick(1./60.)
	check(actor._attack_sent and target.damage_received>0. and actor._current_clip=="Zombie_Attack_Right","a light hit preserves the hook marker on the blended hand")
	var landed:float=target.damage_received
	for tick in 70:actor._physics_tick(1./60.)
	check(target.damage_received==landed and actor._active_action.is_empty(),"the blended follow-through cannot repeat contact")

func _physical_trials(stage:Node3D,host:Node3D,player:Node3D)->void:
	host.force_pursuit=true
	for trial:String in ["follow_up","wall","blast","fringe","lethal","ceiling"]:
		host.clear()
		await physics_frame
		await physics_frame
		host._spawn_serial=0
		player.position=Vector3(0.,0.,8.)
		var actor:CharacterBody3D=host.spawn_at(Vector3.ZERO)
		check(actor!=null,"standing physical fixture admitted for "+trial)
		if actor==null:return
		host.configure_encounter(actor,{"profile":"shambler"})
		var box:=StaticBody3D.new()
		var shape:=BoxShape3D.new()
		var obstacle:=CollisionShape3D.new()
		shape.size=Vector3(5.,2.,.18)
		obstacle.shape=shape
		box.add_child(obstacle)
		stage.add_child(box)
		box.position=Vector3(0.,1.,-1.) if trial=="wall" else Vector3(0.,1.,-14.)
		for tick in 36:
			host.update(1./60.,player.position,true)
			await physics_frame
		var second:=trial in ["follow_up","ceiling"]
		var hit:={"zombie":actor,"part":"torso","position":actor.global_position+Vector3.UP*.9}
		if second:
			host.apply_hit(hit,5.,Vector3.FORWARD,"heavy")
			for tick in 12:
				host.update(1./60.,player.position,true)
				await physics_frame
			hit.position=actor.global_position+Vector3.UP*1.35
		var start:=actor.global_position
		var tall:Shape3D=actor.capsule.shape
		var damage:=5. if second else (13. if trial=="fringe" else 115.)
		var hp:float=actor.health
		var accepted:bool=host.apply_hit(hit,damage,Vector3.FORWARD,"heavy" if second else "blast")
		check(accepted and absf(hp-actor.health-damage)<.01,"one accepted damage event for "+trial)
		if trial=="fringe":
			check(actor._stumble_steps>0 and actor._down_time<0. and not actor.simulator.is_simulating_physics(),"a weak blast leaves a standing recovery step")
			box.queue_free()
			continue
		var hips:PhysicalBone3D=actor.physical_bones.Hips
		check(hips.is_simulating_physics() and actor.alive and actor.capsule.disabled and not actor.request_attack("bite"),"live joints own movement and lock attacks for "+trial)
		var resumed:=false
		var prior:=hips.global_position
		var furthest:=prior.z
		var at_rise:=Vector3.ZERO
		for tick in 280:
			if tick==16 and trial=="follow_up":
				var paused:=hips.global_position
				host.update(1./60.,player.position,false)
				for k in 5:await physics_frame
				check(hips.global_position.distance_to(paused)<.01 and not host.apply_hit(hit,5.,Vector3.RIGHT,"heavy"),"paused live joints stay fixed and cannot take hits")
				host.update(1./60.,player.position,true)
			if tick==20 and trial=="lethal":
				host.apply_hit(hit,500.,Vector3.LEFT,"heavy")
				await physics_frame
				await physics_frame
				check(not actor.alive and actor._ragdoll_started and actor._fall==null,"a fatal follow-up hands the physical pose to corpse ownership")
				break
			if tick==53 and trial=="ceiling":
				shape.size=Vector3(8.,.1,8.)
				box.position=Vector3(0.,1.22,0.)
			if tick==126 and trial=="ceiling":
				check(actor.state=="rise_blocked" and hips.is_simulating_physics() and not actor.request_attack("bite"),"insufficient headroom holds the landed body")
				box.position.y=8.
			if hips.is_simulating_physics():
				prior=hips.global_position
				furthest=minf(furthest,prior.z)
			elif not resumed and actor.state=="getting_up":
				var rig:Skeleton3D=actor.skeleton
				var hip:=rig.global_transform*rig.get_bone_global_pose(actor.gait.joints.Pelvis).origin
				check(hip.distance_to(prior)<.11 and not actor.capsule.disabled and actor.capsule.shape==tall,"rise starts from the measured pelvis for "+trial)
				resumed=true
				at_rise=actor.global_position
			host.update(1./60.,player.position,true)
			await physics_frame
		if trial!="lethal":
			if trial=="blast":check(furthest<start.z-1.,"a nearby explosion displaces the body away from its source")
			if trial=="wall":check(furthest>-.99,"a solid wall stops the blast before the pelvis crosses it")
			check(resumed and actor.alive and actor._down_time<0. and not hips.is_simulating_physics() and actor.state=="shamble" and actor.global_position.z>at_rise.z+.1,"physical rise returns to a moving pursuit for "+trial)
		box.queue_free()
