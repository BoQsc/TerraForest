# SPDX-License-Identifier: 0BSD
extends SceneTree
## Frozen actual-motor input trace, before any networking/motor extraction.
var failures:=0
func check(ok:bool,label:String)->void:
	print("PASS " if ok else "FAIL ",label)
	if not ok:failures+=1
func _initialize()->void:run.call_deferred()
func box(at:Vector3,size:Vector3)->void:
	var body:=StaticBody3D.new();body.position=at;body.collision_layer=1
	var collision:=CollisionShape3D.new();var shape:=BoxShape3D.new();shape.size=size;collision.shape=shape;body.add_child(collision);root.add_child(body)
func run()->void:
	GDExtensionManager.load_extension("res://addons/player_runtime/player_runtime.gdextension")
	box(Vector3(0,-.5,0),Vector3(40,1,20));box(Vector3(9,1,0),Vector3(1,2,20))
	for i in 4:box(Vector3(3+i*.6,.1+i*.1,0),Vector3(.6,.2+i*.2,3))
	var player:=CharacterBody3D.new();player.collision_layer=2;player.collision_mask=1;player.safe_margin=.004;player.max_slides=8;player.wall_min_slide_angle=0;player.floor_snap_length=.35;player.floor_max_angle=deg_to_rad(48);player.floor_constant_speed=true
	var collider:=CollisionShape3D.new();var capsule:=CapsuleShape3D.new();capsule.height=1.8;capsule.radius=.34;collider.shape=capsule;collider.position.y=.9;player.add_child(collider);root.add_child(player);player.position=Vector3(0,.02,0)
	var motor:RefCounted=ClassDB.instantiate("NativePlayerMovement");var samples:Array=[]
	for i in 4:await physics_frame
	for tick in 240:
		await physics_frame
		var direction:=Vector3.RIGHT if tick<180 else Vector3.LEFT
		var crouched:bool=motor.update_crouch(player,tick>=110 and tick<140)
		player.velocity=motor.walking_velocity(direction,player.velocity,1.0/60.0,tick>=150 and tick<180,player.is_on_floor(),tick>=45 and tick<55,crouched)
		motor.move_grounded(player,1.0/60.0)
		samples.append([tick,player.position.x,player.position.y,player.position.z,player.velocity.x,player.velocity.y,player.velocity.z,player.is_on_floor(),crouched])
	check(samples.size()==240,"complete native240-tick trace captured")
	check(player.position.is_finite() and player.position.y>-.02,"motor trace retains finite floor collision")
	check(float(samples[60][2])>.5,"held jump trace includes airborne motion")
	check(bool(samples[120][8]) and not bool(samples[150][8]),"trace covers entering and leaving crouch")
	check(float(samples[179][1])<8.5,"native wall collision bounds sprint travel")
	var file:=FileAccess.open("user://motor_trace.json",FileAccess.WRITE)
	check(file!=null,"owned native trace output available")
	if file!=null:file.store_string(JSON.stringify({"physics_hz":60,"ticks":samples,"profile":"capsule.34x1.8;margin.004;snap.35;angle48;held_jump;static_world"}));file.close()
	quit(1 if failures else 0)
