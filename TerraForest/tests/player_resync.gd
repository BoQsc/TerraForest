# SPDX-License-Identifier: 0BSD
extends SceneTree
var failures:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,label:String)->void:
	print("PASS " if ok else "FAIL ",label)
	if not ok:failures+=1
func ready(_bounds:AABB)->bool:return true
func water(_point:Vector3)->float:return 0.0
func pawn()->CharacterBody3D:
	var body:=CharacterBody3D.new();var motor:RefCounted=ClassDB.instantiate("NativePlayerMovement")
	motor.configure_body(body);root.add_child(body);body.position.y=.02;return body
func owner()->RefCounted:
	var result:RefCounted=ClassDB.instantiate("NativePlayerReplica");result.configure(ready,water);result.set_view(1);return result
func run()->void:
	for extension in ["tf_runtime/tf_runtime","player_runtime/player_runtime"]:GDExtensionManager.load_extension("res://addons/"+extension+".gdextension")
	var floor:=StaticBody3D.new();floor.collision_layer=1;floor.position.y=-.5
	var collider:=CollisionShape3D.new();var box:=BoxShape3D.new();box.size=Vector3(32,1,32);collider.shape=box;floor.add_child(collider);root.add_child(floor)
	var server:=owner();var client:=owner();var authoritative:=pawn();var predicted:=pawn()
	check(server.attach(1,1,authoritative,0) and client.attach(1,1,predicted,1),"resync proof uses actual independent native bodies and one shared motor")
	for index in 4:await physics_frame
	check(client.apply_records(server.drain_records()),"initial native baseline starts the bounded history")
	check(not server.actor_state(1).input_ready and not client.actor_state(1).input_ready,"a baseline without acknowledged player input cannot advertise action readiness")
	var stepped:=true
	for tick in range(1,133):
		await physics_frame
		var input:PackedByteArray=client.make_input(tick,Vector3.ZERO,0,0,0,0,1)
		stepped=client.predict(1,input,1) and stepped
		if tick==1:stepped=server.submit_input(1,1,input) and stepped
		stepped=server.authority_tick(tick,1) and stepped
	check(stepped,"a real input outage exceeds the native 128-frame history without growing it")
	check(not client.apply_records(server.drain_records()) and client.stats().get("resync_required",false),"an aged-out acknowledgement requests explicit resynchronization")
	check(not client.predict(1,client.make_input(133,Vector3.ZERO,0,0,0,0,1),1),"prediction waits rather than extending an unrecoverable history")
	check(server.set_view(2) and client.set_view(2) and client.apply_records(server.drain_records()),"a new authority view installs a complete fresh native baseline")
	check(not server.actor_state(1).input_ready and not client.actor_state(1).input_ready,"world-view reset immediately withdraws both authority and client action readiness")
	var fresh:PackedByteArray=client.make_input(1,Vector3.ZERO,0,0,0,0,2)
	check(not server.submit_input(1,1,client.make_input(134,Vector3.ZERO,0,0,0,0,1)) and server.submit_input(1,1,fresh) and client.predict(1,fresh,2),"fresh input resumes while in-flight pre-reset input remains fenced")
	check(not client.actor_state(1).input_ready,"local prediction alone cannot claim the authority has resumed its player input")
	await physics_frame
	check(server.authority_tick(133,2) and client.apply_records(server.drain_records()) and server.actor_state(1).input_ready and client.actor_state(1).input_ready,"actual new-view input acknowledgement restores action readiness through the existing native record")
	authoritative.free();predicted.free();floor.free();await process_frame;quit(1 if failures else 0)
