# SPDX-License-Identifier: 0BSD
extends "res://tests/network_document.gd"
## The launcher measures process CPU/private commit at explicit phase boundaries.
## Physics work uses the actual native motor on an actual CharacterBody/floor.
var pawn:CharacterBody3D
var motor:RefCounted
var initial:PackedByteArray
func work(shared:bool,count:int)->Dictionary:
	motor.set_simulation_tick(0)
	if not motor.restore_motion(pawn,initial):return {"ok":false}
	var valid:=true
	for index in count:
		var tick:=index+1;var phase:=index%240
		motor.set_simulation_tick(tick)
		var crouched:bool=motor.update_crouch(pawn,false)
		var direction:Vector3=Vector3.RIGHT if phase<120 else Vector3.LEFT
		if shared:
			valid=motor.prepare_movement(pawn,direction,1.0/60.0,false,false,0.0,0.0) and motor.integrate_prepared(pawn,1.0/60.0) and valid
		else:
			pawn.velocity=motor.walking_velocity(direction,pawn.velocity,1.0/60.0,false,pawn.is_on_floor(),false,crouched)
			# The legacy result reports stair stepping, not operation success.
			motor.move_grounded(pawn,1.0/60.0)
	return {"ok":valid,"endpoint":motor.capture_motion(pawn).hex_encode()}
func context_for(active:bool)->RefCounted:
	var context:=Context.new("server")
	for path:String in ["res://addons/tf_runtime/module.json","res://addons/addon_network_peer/module.json","res://addons/addon_game_session/module.json"]:
		if not context.packages.stage(path,true).ok:context.close();return null
	if not context.packages.activate("example.game_session" if active else "terraforest.runtime").ok:context.close();return null
	return context
func measured(phase:int,kind:String,pair:int,candidate:bool,count:int)->Dictionary:
	var context:RefCounted=context_for(kind=="idle" and candidate)
	check(context!=null,"cost phase prepares its actual absent/idle package context")
	if context==null:return {"ok":false}
	var nodes:=root.get_child_count()
	work(kind=="motor" and candidate,512)
	write("phase_ready_"+str(phase),{"phase":phase,"kind":kind,"pair":pair,"candidate":candidate,"iterations":count})
	check(await wait_until(func()->bool:return not read("phase_go_"+str(phase)).is_empty(),30000),"CPU controller starts the complete native work phase")
	# CharacterBody's integration timestep belongs to the physical callback.
	# A long synchronous benchmark must not inherit a variable process-frame dt.
	await physics_frame
	var result:Dictionary=work(kind=="motor" and candidate,count)
	result.physical_callback=Engine.is_in_physics_frame()
	result.nodes_unchanged=root.get_child_count()==nodes
	write("phase_done_"+str(phase),result)
	check(await wait_until(func()->bool:return not read("phase_next_"+str(phase)).is_empty(),30000),"CPU controller records the complete work before retirement")
	context.close();await process_frame;return result
func run()->void:
	Engine.max_fps=60;Engine.physics_ticks_per_second=60
	for extension in ["tf_runtime/tf_runtime","player_runtime/player_runtime"]:GDExtensionManager.load_extension("res://addons/"+extension+".gdextension")
	var floor:=StaticBody3D.new();floor.collision_layer=1;floor.position.y=-.5
	var shape:=CollisionShape3D.new();var box:=BoxShape3D.new();box.size=Vector3(128,1,128);shape.shape=box;floor.add_child(shape);root.add_child(floor)
	pawn=CharacterBody3D.new();motor=ClassDB.instantiate("NativePlayerMovement");motor.configure_body(pawn);root.add_child(pawn);pawn.position.y=.02
	for index in 6:
		await physics_frame;motor.set_simulation_tick(index+1)
		pawn.velocity=motor.walking_velocity(Vector3.ZERO,pawn.velocity,1.0/60.0,false,pawn.is_on_floor(),false,false)
		motor.move_grounded(pawn,1.0/60.0)
	initial=motor.capture_motion(pawn)
	var primed:RefCounted=context_for(true)
	check(primed!=null,"complete optional addon path is primed before paired CPU/memory phases")
	if primed==null:finish();return
	primed.close();primed=null;await process_frame
	var phase:=0;var count:=4096
	while true:
		phase+=1;await measured(phase,"calibration",-1,false,count)
		var next:Dictionary=read("phase_next_"+str(phase))
		if next.get("calibrated",false):break
		count=int(next.iterations)
		if count>4194304:check(false,"calibration remains bounded");finish();return
	for kind:String in ["noise","idle","motor"]:
		for pair in 5:
			var expected:=""
			var order:Array=[false,true] if pair%2==0 else [true,false]
			for candidate:bool in order:
				phase+=1;var result:Dictionary=await measured(phase,kind,pair,candidate,count)
				if expected.is_empty():expected=result.get("endpoint","")
				check(result.get("ok",false) and result.get("nodes_unchanged",false) and result.get("endpoint","")==expected,"paired modes preserve exact native motion and idle node counts")
	pawn.free();floor.free();motor=null;await process_frame;finish()
