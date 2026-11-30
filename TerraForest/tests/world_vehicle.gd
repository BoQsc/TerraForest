# SPDX-License-Identifier: 0BSD
extends SceneTree
class ReadyProvider extends Node:
	var available:=true
	var focus:=Vector3.ZERO
	var travel_velocity:=Vector3.ZERO
	func is_collision_region_ready(_bounds: AABB) -> bool: return available
class Fixture extends Node3D:
	var terrain:=ReadyProvider.new()
	var structures:=ReadyProvider.new()
	var player:=CharacterBody3D.new()
	var camera:=Camera3D.new()
class Passenger extends Node:
	var abandoned:=false
	func abandon_for_respawn()->void:abandoned=true
var failures:=0
func check(ok: bool,label: String) -> void:
	print(("PASS " if ok else "FAIL ")+label)
	if not ok: failures+=1
func _initialize() -> void: call_deferred("run")
func run() -> void:
	check(load("res://demo/world.gd")!=null,"main-world script parses with vehicle integration")
	var world:=Fixture.new();root.add_child(world)
	world.add_child(world.terrain);world.add_child(world.structures);world.add_child(world.player);world.player.add_child(world.camera)
	world.player.position=Vector3(1000,0,1000)
	world.camera.position=Vector3(0,1.6,0);world.camera.look_at(Vector3(1000,0,994))
	var floor:=StaticBody3D.new();var collision:=CollisionShape3D.new();var box:=BoxShape3D.new();box.size=Vector3(40,.2,40)
	collision.shape=box;floor.position=Vector3(1000,-.1,1000);floor.add_child(collision);world.add_child(floor)
	var session=load("res://addons/tf_vehicles/vehicle_client.gd").new();world.add_child(session)
	var vehicle_packages=load("res://addons/world_runtime/runtime_modules.gd").new()
	for package: String in ["tf_runtime","tf_vehicles","tf_ranger"]:
		vehicle_packages.host.stage("res://addons/"+package+"/module.json",true)
	vehicle_packages.host.activate("terraforest.vehicles")
	vehicle_packages.load_enabled()
	var physics_host = load("res://addons/tf_runtime/engine/world_context.gd").new()
	physics_host.start_simulation(Engine.physics_ticks_per_second,30)
	world.tree_exiting.connect(physics_host.close)
	session.commands = physics_host.commands
	session.physics_schedule = physics_host.schedule_physics
	session.packs.registry=vehicle_packages.host
	session.world_queries=load("res://addons/world_runtime/vehicle_world_queries.gd").new(world.terrain,world.structures)
	session.world_queries.bind_physics(world.get_world_3d())
	var persistence=load("res://addons/world_runtime/world_persistence.gd").new()
	check(session.prepare(world,persistence),"vehicle component registers with world persistence")
	var resource_deadline:=Time.get_ticks_msec()+15000
	var loading_preserved:=true
	while not session.scene_ready() and Time.get_ticks_msec()<resource_deadline:
		# A request is preview-free until its resource is ready. Do not assume
		# two physics frames are enough to load the imported vehicle asset.
		loading_preserved=loading_preserved and session.car==null and session.capture_snapshot().is_empty()
		await process_frame
	check(session.scene_ready() and loading_preserved,"vehicle resource becomes ready without creating a live vehicle")
	if not session.scene_ready(): world.free();quit(1);return
	await physics_frame;await physics_frame
	world.terrain.available=false
	check(session.spawn(world)=="Vehicle area is still loading" and session.car==null,"spawn rejects unavailable ground")
	world.terrain.available=true
	session.interaction_available=func(): return false
	check(session.spawn(world)=="Vehicle interaction unavailable" and session.car==null,"live admission rejects vehicle creation")
	session.interaction_available=func(): return true
	world.player.rotation.y=PI/4
	var result: String=session.spawn(world)
	check(is_instance_valid(session.car) and result.begins_with("Vehicle placed"),"spawn on clear loaded ground")
	if not is_instance_valid(session.car): world.free();quit(1);return
	check(session.car.global_basis.z.dot(-world.player.global_basis.z)>0.999,"spawn converts player -Z view into vehicle +Z heading")
	check(not session.enter(world),"entry rejected outside interaction range")
	world.player.position=session.car.position+Vector3.RIGHT*2.8
	var original_camera: Transform3D=world.camera.transform
	var old_ticks:=Engine.physics_ticks_per_second
	session.interaction_available=func(): return false
	check(not session.enter(world) and not session.driving and world.player.collision_mask==1 and Engine.physics_ticks_per_second==old_ticks,"blocked entry preserves player collision and physics rate")
	session.interaction_available=func(): return true
	check(session.enter(world) and session.driving and world.player.collision_mask==0,"entry transfers control and disables occupant collision")
	session.interaction_available=func(): return false
	check(session.exit_vehicle(world)=="Vehicle interaction unavailable" and session.driving and world.player.collision_mask==0,"blocked exit preserves vehicle occupancy")
	session.interaction_available=func(): return true
	session.car.set_physics_process(false)
	session.car.linear_velocity=Vector3(0,0,10)
	check(session.exit_vehicle(world).begins_with("On foot") and not session.driving and not session.car.freeze,"moving exit is immediate and leaves unoccupied physics running")
	world.player.position=session.car.position+Vector3.RIGHT*2.8
	check(session.enter(world),"can reenter after moving exit")
	session.car.linear_velocity=Vector3.ZERO;world.structures.available=false
	check(session.exit_vehicle(world)=="No clear, loaded exit beside the vehicle" and session.driving,"exit rejects unloaded building collision")
	world.structures.available=true
	check(session.exit_vehicle(world).begins_with("On foot") and not session.driving,"clear loaded exit restores walking")
	check(world.camera.transform.is_equal_approx(original_camera) and Engine.physics_ticks_per_second==old_ticks and world.player.collision_mask==1,"camera physics rate and collision restored")
	world.player.position=session.car.position+Vector3.RIGHT*2.8
	check(session.enter(world),"reenter for fatal-driver occupancy test")
	session.car.linear_velocity=Vector3(0,0,10);world.structures.available=false;session.interaction_available=func():return false
	session.release_for_respawn(world)
	check(not session.driving and world.player.collision_mask==1 and world.camera.transform.is_equal_approx(original_camera) and world.player.velocity==Vector3.ZERO and Engine.physics_ticks_per_second==old_ticks,"respawn releases moving driver without requiring an exit target")
	check(session.coasting.has(session.car_identity),"released driver car retains coasting owner")
	world.structures.available=true;session.interaction_available=func():return true
	world.player.position=session.car.position+Vector3.RIGHT*2.8
	check(session.enter(world),"reenter for fatal-passenger occupancy test")
	var passenger:=Passenger.new();world.add_child(passenger);session.passenger=passenger
	session.release_for_respawn(world)
	check(passenger.abandoned and session.passenger==null and not session.driving and not session.coasting.has(session.car_identity),"respawn releases passenger once without a second vehicle simulation owner")
	session.car.position=Vector3(400,50,400);session.car.rotation=Vector3(.1,.3,.2)
	var saved: PackedByteArray=session.capture_snapshot()
	var pose: Transform3D=session.car.transform
	check(persistence._capture().sections.vehicles==saved,"world capture includes vehicle")
	var original_id: int=session.car.get_instance_id()
	session.car.linear_velocity=Vector3(25,2,3);session.car.streaming.discard_motion(session.car)
	session.car.damage_dent_count=3;session.car._pending_damage=true
	session.car.open_driver_door()
	var restore_start:=Time.get_ticks_usec()
	check(session.restore_snapshot(saved) and session.car.transform.is_equal_approx(pose) and session.car.freeze and not session.car.is_physics_processing(),"restore resets parked vehicle pose")
	print("VEHICLE_REUSE_RESTORE_US ",Time.get_ticks_usec()-restore_start)
	check(session.car.get_instance_id()==original_id,"reload reuses detailed vehicle model")
	check(not session.car.streaming.waiting and session.car.linear_velocity==Vector3.ZERO and session.car.angular_velocity==Vector3.ZERO,"reuse clears held momentum")
	check(session.car.damage_dent_count==0 and not session.car._pending_damage and not session.car.driver_door_open and session.car.driver_door_hinge.rotation.y==0,"reuse resets damage and door state")
	var id: int=session.car.get_instance_id()
	check(not session.restore_snapshot(PackedByteArray([0])) and session.car.get_instance_id()==id,"invalid restore leaves live vehicle untouched")
	session.car.position.x=-1
	check(not session.fleet.validate_snapshot(session.capture_snapshot()),"invalid live pose rejects save instead of removing vehicle")
	check(session.restore_snapshot(PackedByteArray()) and session.car==null,"absent section removes old vehicle")
	var ledge:=StaticBody3D.new();var ledge_shape:=CollisionShape3D.new();var ledge_box:=BoxShape3D.new();ledge_box.size=Vector3(.5,.5,.5);ledge_shape.shape=ledge_box;ledge.add_child(ledge_shape);world.add_child(ledge);ledge.position=Vector3(0,5,-6)
	world.camera.global_position=Vector3(0,8,-2);world.camera.look_at(Vector3(0,5.25,-6))
	await physics_frame;await physics_frame
	result=session.spawn(world)
	check(result.contains("support") and session.car==null and session.last_spawn_identity==0 and session.fleet.statistics().records==0,"aimed ledge rejects missing footprint support without creating a vehicle record")
	print("WORLD_VEHICLE failures=",failures)
	world.free();quit(0 if failures==0 else 1)
