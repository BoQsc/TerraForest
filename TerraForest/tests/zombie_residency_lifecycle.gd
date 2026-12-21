# SPDX-License-Identifier: 0BSD
extends SceneTree
const Zombie=preload("res://addons/characters/runtime/zombie.gd")
class Coverage extends Node:
	var available:=true
	func _actor_collision_ready(_bounds:AABB)->bool:return available
class AdmissionStore extends RefCounted:
	var received:=[]
	func encounter(_id:int)->Dictionary:return {"profile":"shambler"}
	func resident(_id:int)->Dictionary:return {"state":1}
	func update_resident(id:int,_point:Vector3,_yaw:float,vitals:PackedByteArray,_sleep:PackedByteArray)->bool:
		received.append([id,vitals])
		return true
	func initialize(_seed:int,_spawn:Vector3)->bool:return true
class PendingActor extends CharacterBody3D:
	var initialized:=false
	var configuration_failed:=false
	var slices:=0
	func prepare_configuration_step(_budget:int)->bool:
		slices+=1;return false
class AdmissionGame extends Node:
	var terrain:Dictionary={"backend":{"world_seed":1703},"changed_since_save":false}
	var _initial_generation_spawn:=Vector3.ZERO
class AdmissionHost extends Node3D:
	var enabled:=true
	var population_enabled:=true
	var profiling_enabled:=false
	var residents:Array=[]
	var residency_limit:=6
	var full_ready:=false
	var attempts:=0
	var navigation_interest:Callable
	var readiness:Callable=func(bounds:AABB)->bool:return bounds.size.x<5 or full_ready
	func admission_bounds(point:Vector3,sleeping:bool,authored:bool)->AABB:
		return preload("res://addons/characters/runtime/zombie_world.gd").admission_bounds(point,sleeping,authored)
	func spawn_at(_point:Vector3,_sleeping:bool,_authored:bool,_id:int,_seed:int,_deferred:bool=false)->CharacterBody3D:
		attempts+=1;return null # Fully ready but unsuitable geometry remains a rejection.
var failures:=0
var checks:=0
var stage:Node3D
func _initialize()->void:run.call_deferred()
func check(value:bool,label:String)->void:
	checks+=1
	if not value:failures+=1
	print("PASS " if value else "FAIL ",label)
func fresh(point:Vector3=Vector3.ZERO,saved_pose:bool=false,missing_mask:int=0)->Node3D:
	var actor:=Zombie.new(saved_pose,missing_mask);actor.position=point;stage.add_child(actor)
	actor.set_behavior(false);actor.animation_player.play(actor._animation_key("Zombie_Attack_Left"))
	actor.animation_player.seek(0.65,true);actor.animation_player.pause()
	return actor
func constraints(actor:Node3D)->Dictionary:
	var result:Dictionary={}
	for bone:String in actor.physical_bones:
		var body:PhysicalBone3D=actor.physical_bones[bone];var values:Dictionary={"type":body.joint_type}
		for property:Dictionary in body.get_property_list():
			if String(property.name).begins_with("joint_constraints/"):values[property.name]=body.get(property.name)
		result[bone]=values
	return result
func admission_coverage()->void:
	var game:=AdmissionGame.new();var host:=AdmissionHost.new()
	var population:=preload("res://addons/characters/runtime/zombie_population.gd").new()
	population.game=game;population.host=host;population.store=AdmissionStore.new()
	population.last_focus=Vector3.ZERO;population.sampled=true;population.began=Time.get_ticks_msec()
	population.queue=[{"id":1,"state":1,"position":Vector3(60,0,0),"anchor":1,"sleep":PackedByteArray()}]
	population.advance(Vector3.ZERO,true)
	check(population.cursor==0 and population.examined==0 and host.attempts==0,"admission waits for the full support footprint instead of skipping a pending resident")
	host.full_ready=true;population.advance(Vector3.ZERO,true)
	check(population.cursor==1 and population.examined==1 and host.attempts==1,"ready but unsuitable geometry still consumes exactly one candidate")
	host.full_ready=false
	var waiting:Dictionary=population.queue[0].duplicate(true)
	population.queue.append(waiting.duplicate(true))
	population.admission_at_capacity=func(point:Vector3,bounds:AABB)->bool:return point==waiting.position and bounds.has_point(point)
	population.advance(Vector3.ZERO,true)
	check(population.capacity_deferred==1 and population.examined==2 and population.cursor==2 and host.attempts==1,"full player coverage budget defers an unready resident without spawning it")
	check(population.queue[1]==waiting and population.failure.is_empty() and population.advance(Vector3.ZERO,true),"deferral preserves the dormant record and allows the scan to finish")
	check(population.load_inputs==null,"completing a scan releases its model inputs")
	population.load_inputs=Zombie.LoadInputs.new()
	population.reset_stream()
	check(population.load_inputs==null,"reset releases any unfinished batch")
	check(population.capacity_deferred==0 and not population.initial_complete,"a new stream starts with no prior capacity decisions")
	game.free();host.free()

func preparation_frame_budget()->void:
	var coverage:=Coverage.new();root.add_child(coverage)
	var corpses:=preload("res://addons/player_runtime/corpse_loot.gd").new();corpses.game=coverage;root.add_child(corpses)
	var corpse:=PendingActor.new();root.add_child(corpse)
	corpses.pending={"zombie":corpse,"point":Vector3.ZERO}
	var host:=AdmissionHost.new();host.full_ready=true;root.add_child(host)
	var population:=preload("res://addons/characters/runtime/zombie_population.gd").new();population.host=host
	var live:=PendingActor.new();root.add_child(live)
	population.pending={"zombie":live,"point":Vector3.ZERO,"record":{"anchor":0,"sleep":PackedByteArray()}}
	for tick in 8:
		corpses._advance_pending(Vector3.ZERO);population._advance_pending(Vector3.ZERO,false)
	check(corpse.slices==1 and live.slices==1,"eight catch-up ticks consume one preparation slice per host")
	await process_frame;await process_frame
	corpses._advance_pending(Vector3.ZERO);population._advance_pending(Vector3.ZERO,false)
	check(corpse.slices==2 and live.slices==2,"both pending preparations resume on a later frame")
	coverage.available=false;host.readiness=func(_bounds:AABB)->bool:return false
	corpses._advance_pending(Vector3.ZERO);population._advance_pending(Vector3.ZERO,false)
	check(corpses.pending.is_empty() and population.pending.is_empty() and corpse.is_queued_for_deletion() and live.is_queued_for_deletion(),"coverage loss cancels both jobs even after their frame slice")
	corpses.free();coverage.free();host.free();await process_frame
func clouds(actor:Node3D)->Dictionary:
	var result:Dictionary={}
	for bone:String in actor.physical_bones:
		var points:Array=[]
		for child in actor.physical_bones[bone].get_children():
			if child is CollisionShape3D:points.append(child.shape.points)
		result[bone]=points
	return result
func check_loading_batch(world:Node3D)->void:
	var roster:=preload("res://addons/characters/runtime/zombie_population.gd").new()
	var repository:=AdmissionStore.new()
	var game:=AdmissionGame.new()
	roster.game=game;roster.host=world;roster.store=repository
	world.population=roster
	roster.last_focus=Vector3.ZERO;roster.sampled=true
	for i in 3:
		roster.queue.append({"id":i+1,"anchor":0,"state":1,"position":Vector3(5*i+5,0,4),"yaw":0.0,"sleep":PackedByteArray(),"vitals":PackedByteArray()})
	roster.advance(Vector3.ZERO,true)
	var batch:WeakRef=weakref(roster.load_inputs)
	roster.advance(Vector3.ZERO,true)
	roster.advance(Vector3.ZERO,true)
	check(roster.admitted==3 and repository.received.size()==3,"all loading records reach the live world and persistence")
	if roster.admitted==3:
		var first:CharacterBody3D=world.residents[-3]
		var second:CharacterBody3D=world.residents[-2]
		var third:CharacterBody3D=world.residents[-1]
		check(not roster.load_inputs.displays.is_empty() and not roster.load_inputs.actions.is_empty(),"the load owns the prepared model data")
		var joint:Dictionary=first._joint_spec("forearm_l",false)
		check(joint.is_read_only() and is_same(joint,third._joint_spec("forearm_l",false)) and constraints(first)==constraints(third),"the same authored limits reach every independent rig")
		var standalone:=fresh(Vector3(-12,0,4))
		check(is_same(standalone._joint_spec("forearm_l",false),joint) and constraints(standalone)==constraints(first),"runtime admissions reuse the load definitions and keep every joint setting")
		standalone.free()
		check(first.physical_bones.Hips!=second.physical_bones.Hips and first.anatomy!=second.anatomy and first.animation_player!=second.animation_player,"independent physics, damage and playback")
		second.behavior_contract.actions.clear()
		check(not first.behavior_contract.actions.is_empty() and third.behavior_contract==first.behavior_contract,"a live behavior edit stays private")
	check(roster.advance(Vector3.ZERO,true) and batch.get_ref()==null,"the last record releases the batch while residents stay alive")
	world.population=null
	game.free()

func spacing(world:Node3D)->void:
	var feet:=PackedVector3Array([Vector3.ZERO,Vector3(0,0,.5)])
	var goals:=PackedVector3Array([Vector3(0,0,10),Vector3.INF])
	var alive:=PackedByteArray([1,1])
	var even:PackedVector3Array=world.navigator.crowd_steering(feet,goals,alive)
	check(even.size()==2 and even[0].is_equal_approx(Vector3(-1.08,0,-.42)) and even[1]==Vector3.ZERO,"a stationary peer is solid and a centred approach passes to the left on even slots")
	feet.insert(0,Vector3(0,0,.1))
	goals.insert(0,Vector3.ZERO)
	alive.insert(0,0)
	var odd:PackedVector3Array=world.navigator.crowd_steering(feet,goals,alive)
	check(odd.size()==3 and odd[0]==Vector3.ZERO and odd[1].is_equal_approx(Vector3(1.08,0,-.42)),"dead slots exert no force and preserve passing order")
	feet[2].y=1.5
	check(world.navigator.crowd_steering(feet,goals,alive)==odd,"the vertical boundary includes peers at exactly 1.5 metres")
	feet[2].y=1.51
	check(world.navigator.crowd_steering(feet,goals,alive)[1]==Vector3.ZERO,"separate floors do not steer each other")
	feet[2]=Vector3(0,0,1.25)
	check(world.navigator.crowd_steering(feet,goals,alive)[1]==Vector3.ZERO,"spacing excludes a peer at the horizontal limit")
	alive.resize(2)
	check(world.navigator.crowd_steering(feet,goals,alive).is_empty(),"incomplete steering snapshots never return partial results")

func staged_live_admission()->void:
	var cancelled:=Zombie.new();cancelled.defer_configuration=true;cancelled.hide();cancelled.set_simulation_available(false);stage.add_child(cancelled)
	cancelled.prepare_configuration_step(1)
	var unattached:Node=cancelled.model
	check(unattached!=null and unattached.get_parent()==null,"scene instantiation can yield before tree attachment")
	cancelled.queue_free();await process_frame;await process_frame
	check(not is_instance_valid(unattached),"cancelling before attachment frees the unparented model")
	var floor_body:=StaticBody3D.new();floor_body.position.y=-.5
	var shape:=BoxShape3D.new();shape.size=Vector3(100,1,100)
	var collision:=CollisionShape3D.new();collision.shape=shape;floor_body.add_child(collision);stage.add_child(floor_body)
	var world:=preload("res://addons/characters/runtime/zombie_world.gd").new();stage.add_child(world)
	var target:=Node3D.new();stage.add_child(target);target.position=Vector3(40,0,0)
	world.target=target;world.enabled=true;world.readiness=func(_box:AABB)->bool:return true
	await physics_frame
	var actor:CharacterBody3D=world.spawn_at(Vector3.ZERO,false,false,0,1703,true)
	check(actor!=null and world.residents.is_empty() and not actor.initialized and not actor.visible,"live admission begins hidden without entering the resident pool")
	if actor!=null:
		var slices:=0
		while not actor.initialized and not actor.configuration_failed and slices<64:
			actor.prepare_configuration_step(750);slices+=1;await process_frame
		check(actor.initialized and slices>1 and world.residents.is_empty() and not actor.visible and actor.process_mode==Node.PROCESS_MODE_DISABLED,"live configuration spans frames without movement, contacts or early visibility")
		check(world.finish_spawn(actor,0,1703) and world.residents.has(actor),"fully prepared live actor joins ordinary awareness and residency")
		check(not world.finish_spawn(actor,0,1703),"publication cannot register the same actor twice")
	spacing(world)
	check_loading_batch(world)
	check(world._encounter_inputs==null,"loading and staged configuration stay independent of encounter inputs")
	var first:CharacterBody3D=world.spawn_at(Vector3(-3,0,-1))
	var second:CharacterBody3D=world.spawn_at(Vector3(-6,0,-1))
	check(first!=null and second!=null,"two immediate arrivals reach the existing world")
	if first!=null and second!=null:
		var prepared:WeakRef=weakref(world._encounter_inputs)
		check(first.load_inputs==null and second.load_inputs==null and not world._encounter_inputs.displays.is_empty(),"only the world retains the immediate admission data")
		check(first.physical_bones.Hips!=second.physical_bones.Hips and constraints(first)==constraints(second),"independent physical bodies keep identical constraints")
		first.behavior_contract.actions.clear()
		check(not second.behavior_contract.actions.is_empty() and not world._encounter_inputs.actions.actions.is_empty(),"an action edit stays with its actor")
		world.clear()
		check(prepared.get_ref()==null,"clearing the roster releases prepared encounter inputs")
	world.clear();world.queue_free();target.queue_free();floor_body.queue_free();await process_frame;await process_frame
func run()->void:
	admission_coverage()
	await preparation_frame_budget()
	ProjectSettings.set_setting("physics/3d/default_gravity",0.0)
	stage=Node3D.new();root.add_child(stage)
	var ordinary:=fresh();var original_constraints:=constraints(ordinary)
	ordinary.die();await process_frame;await process_frame
	check(constraints(ordinary)==original_constraints,"death rebinding preserves every authored joint parameter")
	print("IMMEDIATE_RAGDOLL ",JSON.stringify(ordinary.ragdoll_profile))
	var reference:=clouds(ordinary)
	var mask:=0;var index:=0
	for part:String in Zombie.PARTS:
		if part in ["upper_arm_l","forearm_l","hand_l","foot_r"]:mask|=1<<index
		index+=1
	var staged:=fresh(Vector3(10,0,0),true,mask)
	check(staged.physical_bones.size()==11,"saved missing bodies are never constructed")
	var empty_physics:=true
	for body:PhysicalBone3D in staged.physical_bones.values():
		empty_physics=empty_physics and body.joint_type==PhysicalBone3D.JOINT_TYPE_NONE
		for child in body.get_children():
			if child is CollisionShape3D:empty_physics=empty_physics and child.shape==null
	check(empty_physics,"saved-pose admission creates no disposable rest-pose shapes or joints")
	staged.begin_corpse_restore(mask);await process_frame
	check(not staged.visible and not staged.alive and staged.detached_parts.is_empty(),"pending corpse is hidden, dead and creates no disposable debris")
	check(staged.physical_bones.size()==11 and not staged.physical_bones.has("LeftArm"),"known missing anatomy is removed before hull preparation")
	var steps:=0;var partial_safe:=true
	while not staged._ragdoll_started and steps<256:
		for body:PhysicalBone3D in staged.physical_bones.values():partial_safe=partial_safe and body.collision_layer==0
		staged.prepare_corpse_step(1);steps+=1
		if staged._pending_pose_bodies.is_empty():staged.prepare_corpse_step(1500)
		await process_frame
	check(partial_safe and steps>11 and steps<256 and staged._ragdoll_started,"tiny-budget preparation makes progress through worker hulls and individual fingers without publishing partial collision")
	var matched:=true;var actual:=clouds(staged)
	for bone:String in actual:
		if actual[bone].size()!=reference[bone].size():matched=false;continue
		for shape in actual[bone].size():
			if bone=="Head":
				# The engine cleaner returns hull vertices, not the render cloud.
				# Compare independent directional supports; detailed engine contact
				# rays for rest/attack/morph are in zombie_collision_cloud.gd.
				for sample in 128:
					var y:=1.0-2.0*(sample+.5)/128.0;var radius:=sqrt(1-y*y);var angle:=sample*2.399963229728653
					var direction:=Vector3(radius*cos(angle),y,radius*sin(angle))
					var a:=-INF;var b:=-INF
					for point:Vector3 in actual[bone][shape]:a=maxf(a,point.dot(direction))
					for point:Vector3 in reference[bone][shape]:b=maxf(b,point.dot(direction))
					matched=matched and absf(a-b)<.0005
				continue
			if actual[bone][shape].size()!=reference[bone][shape].size():matched=false;continue
			for vertex in actual[bone][shape].size():matched=matched and actual[bone][shape][vertex].distance_to(reference[bone][shape][vertex])<0.0001
	check(matched,"staged collision preserves finger compounds and small clouds exactly; cleaned head support matches within 0.5 mm")
	var same_joints:=true;var restored:=constraints(staged)
	for bone:String in restored:same_joints=same_joints and restored[bone]==original_constraints[bone]
	check(same_joints,"saved anatomy retains the same joints on remaining bodies")
	check(staged.get_meta("corpse_frozen",false),"prepared corpse remains suspended until publication")
	staged.set_simulation_available(true);staged.show()
	var spaces:Dictionary={};var motion:Dictionary={}
	for bone:String in staged.physical_bones:
		var body:PhysicalBone3D=staged.physical_bones[bone]
		body.linear_velocity=Vector3(.2,.3,.4);body.angular_velocity=Vector3(.1,.2,.3)
		spaces[bone]=PhysicsServer3D.body_get_space(body.get_rid())
		motion[bone]=[PhysicsServer3D.body_get_state(body.get_rid(),PhysicsServer3D.BODY_STATE_LINEAR_VELOCITY),PhysicsServer3D.body_get_state(body.get_rid(),PhysicsServer3D.BODY_STATE_ANGULAR_VELOCITY)]
	staged.set_simulation_available(false)
	for repeat in 100:staged.set_simulation_available(false)
	var suspended:=true
	for bone:String in staged.physical_bones:
		var body:PhysicalBone3D=staged.physical_bones[bone]
		suspended=suspended and PhysicsServer3D.body_get_space(body.get_rid())==spaces[bone] and PhysicsServer3D.body_get_mode(body.get_rid())==PhysicsServer3D.BODY_MODE_STATIC
	check(suspended,"idempotent suspension keeps bodies and joints in their physics space")
	staged.sever_limb("hand_r",Vector3.ZERO,false)
	staged.anatomy.wake_ragdolls(AABB(Vector3(-100,-100,-100),Vector3(200,200,200)))
	staged.anatomy.pick(Vector3(10,1.5,2),Vector3(10,1.5,-2))
	staged.anatomy.sample_vertices("head",Transform3D.IDENTITY)
	check(staged.anatomy.ragdoll_stats().bodies==staged.physical_bones.size(),"queries exclude removed nodes before deferred destruction")
	staged.set_simulation_available(true)
	var resumed:=true
	for bone:String in staged.physical_bones:
		var body:PhysicalBone3D=staged.physical_bones[bone]
		resumed=resumed and body.linear_velocity==motion[bone][0] and body.angular_velocity==motion[bone][1] and body.collision_layer==Zombie.RAGDOLL_LAYER
	check(resumed,"resume restores motion even when a suspended limb was removed")
	stage.remove_child(staged)
	check(staged.anatomy.pick(Vector3.ZERO,Vector3.FORWARD).is_empty() and staged.anatomy.sample_vertices("head",Transform3D.IDENTITY).is_empty(),"out-of-tree rigs are unavailable to spatial queries")
	staged.free();ordinary.free();await process_frame
	var living:=fresh()
	living.sever_limb("upper_arm_l",Vector3(1,0,0));living.set_simulation_available(false)
	living.sever_limb("hand_r",Vector3(1,0,0))
	var detached_safe:=true
	for group:RigidBody3D in living.detached_parts:
		for body:RigidBody3D in group.get_meta("segment_bodies"):detached_safe=detached_safe and body.freeze
	check(detached_safe and living.detached_parts.size()==2,"existing and newly detached sibling groups obey suspension")
	living.set_simulation_available(true)
	for group:RigidBody3D in living.detached_parts:
		for body:RigidBody3D in group.get_meta("segment_bodies"):detached_safe=detached_safe and not body.freeze
	check(detached_safe,"all owned detached segments resume together")
	living.free();await process_frame
	var cancelled:=fresh();cancelled.begin_corpse_restore(0);await process_frame
	for attempt in 16:
		cancelled.prepare_corpse_step(1)
		if not cancelled._pending_pose_hull.is_empty():break
	check(not cancelled._pending_pose_hull.is_empty(),"cancellation fixture owns a worker hull task")
	cancelled.queue_free();await process_frame;await process_frame
	check(not is_instance_valid(cancelled),"partial admission retires without deferred activation or leaked nodes")
	var host:=preload("res://addons/player_runtime/corpse_loot.gd").new();stage.add_child(host)
	var coverage:=Coverage.new();stage.add_child(coverage);host.game=coverage
	var unavailable:=fresh();unavailable.begin_corpse_restore(0);await process_frame
	host.pending={"zombie":unavailable,"point":Vector3.ZERO};coverage.available=false
	host._advance_pending(Vector3.ZERO)
	check(host.pending.is_empty() and host.active.is_empty() and unavailable.is_queued_for_deletion(),"lost collision coverage cancels a pending corpse without publishing it")
	await process_frame
	var distant:=fresh();distant.begin_corpse_restore(0);await process_frame
	host.pending={"zombie":distant,"point":Vector3.ZERO};coverage.available=true
	host._advance_pending(Vector3(200,0,0))
	check(host.pending.is_empty() and host.active.is_empty() and distant.is_queued_for_deletion(),"leaving residency cancels pending work without adding an active corpse")
	await process_frame
	await staged_live_admission()
	stage.free();await process_frame
	print("ZOMBIE_RESIDENCY_LIFECYCLE checks=",checks," failures=",failures);quit(failures)
