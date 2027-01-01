# SPDX-License-Identifier: 0BSD
extends SceneTree
const Art = preload("res://addons/structures/props/world_art.gd")
const MOTION := Art.MOTION
var checks:=0
var failures:=0
var obstacle_regions:Array[AABB]=[]
var exclusion_regions:Array[AABB]=[]
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures+=1
	print("PASS " if ok else "FAIL ",label)
func _initialize()->void:run.call_deferred()
func settle()->void:
	for frame in 3:await physics_frame;await process_frame
func state()->RefCounted:
	var hinges:RefCounted=ClassDB.instantiate("NativeHingedDoors")
	check(hinges.configure_animation(MOTION.get_meta("open_curve"),MOTION.get_meta("close_curve")),"authored GLB hinge curves configure")
	return hinges
func run()->void:
	var world=preload("res://addons/structures/structures_world.gd").new();root.add_child(world);world.prepare()
	var entry:Dictionary=preload("res://addons/structures/door_catalog.gd").register(world)
	var batch:Node3D=entry.collection;var hinges:=state()
	var closed:=PackedFloat32Array([1,0,0,0,0,1,0,0,0,0,1,0])
	var neighbor:=closed.duplicate();neighbor[3]=8
	batch.upsert_instances(PackedInt64Array([7,8]),closed+neighbor);batch.set_collision_focus(Vector3.ZERO);batch.set_render_focus(Vector3.ZERO)
	for frame in 15:await physics_frame;await process_frame
	var body:RID=batch.collision_body_for(7);var builds:int=batch.collision_stats().body_builds
	var closed_bounds:AABB=batch.instance_obstacle_bounds(7)
	batch.obstacles_changed.connect(func(bounds:AABB):obstacle_regions.append(bounds))
	batch.exclusion_region_changed.connect(func(bounds:AABB):exclusion_regions.append(bounds))
	check(body.is_valid(),"ordinary native door collision is resident")
	var neighbor_body:RID=batch.collision_body_for(8)
	var shared_shape:RID=PhysicsServer3D.body_get_shape(neighbor_body,0)
	var shared_points:Variant=PhysicsServer3D.shape_get_data(shared_shape)
	check(shared_shape==PhysicsServer3D.body_get_shape(body,0),"closed repeated doors initially share immutable collision geometry")
	var rig:Node3D=MOTION.instantiate();root.add_child(rig);var player:AnimationPlayer=rig.get_node("AnimationPlayer")
	check(player.has_animation("Open") and player.has_animation("Close"),"runtime retains authored Open and Close")
	var pivots := ["BothLevers","Latch"]
	for clip: String in ["Open","Close"]:
		check(player.get_animation(clip).get_track_count()==pivots.size(),"lever and latch tracks in "+clip)
		player.assigned_animation=clip
		player.seek(0,true)
		var start := {}
		for key in pivots:start[key]=rig.get_node(key).transform
		var changed := {}
		for sample in 60:
			player.seek((sample+1)*player.get_animation(clip).length/60,true)
			for key in pivots:
				if not rig.get_node(key).transform.is_equal_approx(start[key]):changed[key]=true
		check(changed.size()==pivots.size(),"all hardware moves in "+clip)
		for key in pivots:check(rig.get_node(key).transform.is_equal_approx(start[key]),"hardware returns to rest "+key)
	check(hinges.animate_toggle(batch,7,AABB()).ok and hinges.is_open(7) and hinges.is_moving(7),"ordinary animation starts without snapping")
	check(batch.get_instance(7)==closed,"leaf initially retains authored closed hold")
	hinges.advance(batch,.1)
	check(batch.get_instance(7)==closed,"authored handle-first timing precedes leaf swing")
	check(not hinges.animate_toggle(batch,7,AABB()).ok,"repeated use cannot restart an active clip")
	for frame in 4:hinges.advance(batch,.1);await settle()
	var middle:PackedFloat32Array=batch.get_instance(7)
	check(middle!=closed and hinges.motion_state(7).fraction>0 and hinges.motion_state(7).fraction<1,"leaf reaches an intermediate authored pose")
	check(batch.collision_body_for(7)==body and batch.collision_stats().body_builds==builds,"motion retains its collision body without proxy rebuilds")
	check(PhysicsServer3D.body_get_shape(body,0)!=shared_shape and PhysicsServer3D.body_get_shape(neighbor_body,0)==shared_shape and PhysicsServer3D.shape_get_data(shared_shape)==shared_points,"hinge motion detaches shared geometry without deforming the neighboring closed door")
	check(not obstacle_regions.is_empty() and obstacle_regions.back().size!=Vector3.ZERO and obstacle_regions.back().encloses(batch.instance_obstacle_bounds(7)),"animated collision publishes bounded current and previous leaf geometry")
	check(exclusion_regions.is_empty(),"vegetation exclusion waits for the settled leaf")
	var pose:=Transform3D(Basis(Vector3(middle[0],middle[4],middle[8]),Vector3(middle[1],middle[5],middle[9]),Vector3(middle[2],middle[6],middle[10])),Vector3(middle[3],middle[7],middle[11]))
	var centre:Vector3=pose*Vector3(.5,1,0)
	var ray=root.world_3d.direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(centre+pose.basis.z,centre-pose.basis.z,2))
	check(ray.get("rid",RID())==body,"collision follows the actual intermediate leaf")
	var models:PackedByteArray=batch.capture_snapshot();var saved:PackedByteArray=hinges.capture_storage_snapshot()
	check(saved.decode_u32(0)==0x33524454 and hinges.validate_snapshot(saved),"mid-animation packet validates its authored curve identity")
	check(batch.set_instance_visual_hidden(7,true) and batch.is_instance_visual_hidden(7) and batch.capture_snapshot()==models and batch.collision_body_for(7)==body,"active rig can replace only the batched visual without touching storage or collision")
	batch.set_instance_visual_hidden(7,false)
	var blocker:=StaticBody3D.new();blocker.collision_layer=1<<16;blocker.collision_mask=0
	var shape:=CollisionShape3D.new();var box:=BoxShape3D.new();box.size=Vector3(.3,1,.3);shape.shape=box;blocker.add_child(shape);root.add_child(blocker);blocker.position=Vector3(.5,1,-.5);await settle()
	var before_blocked:Dictionary=hinges.door_patch_state()
	check(hinges.advance(batch,.1)==0 and hinges.is_blocked(7) and batch.capture_snapshot()==models,"an actor entering the swing pauses motion without penetration")
	var blocked_token:Dictionary=hinges.door_patch_state()
	check(blocked_token.revision>before_blocked.revision,"blocked-state transition invalidates door reset token")
	var blocked_patch:PackedByteArray=hinges.capture_door_patch(PackedInt64Array([7]),blocked_token.revision,blocked_token.owner)
	hinges.forget(7);blocked_token=hinges.door_patch_state()
	check(hinges.restore_door_patch(blocked_patch,blocked_token.revision,blocked_token.owner).ok and hinges.is_moving(7) and hinges.is_blocked(7),"scoped restoration retains actual blocked mid-swing state")
	check(hinges.advance(batch,.1)==0 and batch.capture_snapshot()==models,"restored blocked motion cannot advance through actor")
	blocker.free();await settle()
	var restored:=state()
	check(restored.restore_storage_snapshot(saved) and batch.restore_snapshot(models),"mid-swing hinge and model state restore together")
	check(restored.motion_state(7).time==hinges.motion_state(7).time,"restore retains authored playback time")
	for frame in 14:restored.advance(batch,.1)
	check(not restored.is_moving(7) and restored.is_open(7),"restored clip completes at the open endpoint")
	check(not exclusion_regions.is_empty() and exclusion_regions.back().size!=Vector3.ZERO and exclusion_regions.back().grow(.001).encloses(closed_bounds) and exclusion_regions.back().grow(.001).encloses(batch.instance_obstacle_bounds(7)),"settled vegetation publication covers the complete closed and open sweep")
	check(restored.capture_storage_snapshot().decode_u32(0)==0x31524454,"finished motion retains the legacy settled-state packet")
	check(restored.animate_toggle(batch,7,AABB()).ok,"authored Close starts")
	for frame in 14:restored.advance(batch,.1)
	check(not restored.is_open(7) and not restored.is_moving(7) and batch.get_instance(7)==closed,"authored Close returns to byte-exact original placement")
	check(restored.animate_toggle(batch,7,AABB()).ok,"open before editor interruption")
	restored.advance(batch,.1);var moved:PackedFloat32Array=batch.get_instance(7);moved[3]+=5;batch.upsert_instances(PackedInt64Array([7]),moved)
	restored.advance(batch,.1)
	check(not restored.is_moving(7) and batch.get_instance(7)==moved,"editor relocation cancels stale motion without teleporting")
	var bad:=saved.duplicate();bad[56]^=1
	check(not restored.restore_storage_snapshot(bad),"incompatible authored curve packet fails safely")
	await actor_contact(batch,closed)
	rig.free();world.free();await process_frame
	DirAccess.make_dir_recursive_absolute("res://reports")
	FileAccess.open("res://reports/door_animation.json",FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failures":failures}))
	print("DOOR_ANIMATION checks=",checks," failures=",failures);quit(1 if failures else 0)

func actor_contact(batch:Node3D,closed:PackedFloat32Array)->void:
	var hinges:=state()
	var store:RefCounted=ClassDB.instantiate("NativeEntityStore")
	store.configure(1)
	var actor:CharacterBody3D=ClassDB.instantiate("NativeEntityActor")
	var capsule:=CapsuleShape3D.new()
	capsule.radius=.35;capsule.height=1.8
	var collider:=CollisionShape3D.new();collider.shape=capsule;actor.add_child(collider)
	actor.collision_layer=8;actor.collision_mask=15
	var ground:=StaticBody3D.new()
	var floor_shape:=CollisionShape3D.new();var box:=BoxShape3D.new()
	box.size=Vector3(10,.2,10);floor_shape.shape=box
	ground.position.y=-.1;ground.add_child(floor_shape);root.add_child(ground)
	root.add_child(actor)
	var start:=Vector3(.66,.91,-.6)
	var handle:int=store.spawn(start,Vector3.ZERO)
	check(actor.bind_entity(store,handle) and batch.upsert_instances(PackedInt64Array([7]),closed),"settlement actor occupies swing")
	await settle()
	var peer:=AABB(Vector3(.15,0,-.8),Vector3(.7,1.8,.7))
	check(not hinges.animate_toggle(batch,7,peer).ok and not hinges.is_moving(7),"a protected peer still vetoes opening")
	check(not hinges.toggle(batch,7,AABB()).ok,"instant authoring never pushes a body")
	var started:Dictionary=hinges.animate_toggle(batch,7,AABB())
	check(started.ok,"animated hinge admits a movable actor")
	if started.ok:
		for tick in 50:
			await physics_frame
			hinges.advance(batch,1./60.,false)
			actor.tick(actor.global_position,1./60.,true)
			if tick==6:check(actor.global_position.distance_to(start)<.03,"lever hold cannot push a distant actor")
		check(hinges.is_blocked(7) and actor.global_position.distance_to(start)<.03,"replica collision waits without pushing the actor")
		for tick in 160:
			await physics_frame
			hinges.advance(batch,1./60.)
			actor.tick(actor.global_position,1./60.,true)
			if not hinges.is_moving(7):break
		check(hinges.is_open(7) and not hinges.is_moving(7) and actor.global_position.distance_to(start)>.05 and actor.global_position==store.get_position(handle),"the actor controller publishes the pushed position")
		var closing_start:=Vector3(.6,.91,-.66)
		store.set_position(handle,closing_start)
		await physics_frame
		actor.tick(closing_start,1./60.,true)
		await settle()
		check(hinges.animate_toggle(batch,7,AABB()).ok,"closing admits a movable actor")
		for tick in 160:
			await physics_frame
			hinges.advance(batch,1./60.)
			actor.tick(actor.global_position,1./60.,true)
			if not hinges.is_moving(7):break
		check(not hinges.is_moving(7) and batch.get_instance(7)==closed and actor.global_position.z>closing_start.z+.1 and actor.global_position==store.get_position(handle),"closing pushes in the reverse direction and restores the original leaf")
	actor.free();ground.free()
