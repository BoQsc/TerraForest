# SPDX-License-Identifier: 0BSD
extends SceneTree
## Native input owner, actual physics bodies and generic opaque source routing.
var failures:=0
var geometry_ready:=true
func _initialize()->void:run.call_deferred()
func check(ok:bool,label:String)->void:
	print("PASS " if ok else "FAIL ",label)
	if not ok:failures+=1
func ready(_bounds:AABB)->bool:return geometry_ready
func water(_point:Vector3)->float:return 0.0
func body()->CharacterBody3D:
	var value:=CharacterBody3D.new();var motor:RefCounted=ClassDB.instantiate("NativePlayerMovement");motor.configure_body(value);root.add_child(value);value.position.y=.02;return value
func owner()->RefCounted:
	var value:RefCounted=ClassDB.instantiate("NativePlayerReplica");value.configure(ready,water);return value
func run()->void:
	for name in ["tf_runtime/tf_runtime","player_runtime/player_runtime"]:GDExtensionManager.load_extension("res://addons/"+name+".gdextension")
	var floor:=StaticBody3D.new();floor.collision_layer=1;floor.position.y=-.5;var collision:=CollisionShape3D.new();var box:=BoxShape3D.new();box.size=Vector3(80,1,80);collision.shape=box;floor.add_child(collision);root.add_child(floor)
	var authority:=body();var predicted:=body();var host:=owner();var client:=owner()
	var constants:Dictionary={}
	for name:String in ClassDB.class_get_integer_constant_list("NativePlayerReplica"):constants[name]=ClassDB.class_get_integer_constant("NativePlayerReplica",name)
	await motor_handoff(constants)
	await driver_motion(constants)
	await authority_pose(constants)
	await delayed_input(constants)
	await jittered_input(constants)
	await view_fences(constants,floor)
	await edit_presentation(constants)
	await delayed_collision_view(constants)
	check(host.attach(42,1,authority,constants.AUTHORITY) and client.attach(42,1,predicted,constants.PREDICTED),"one native family binds distinct authoritative and predicted bodies")
	check(not host.attach(43,1,authority,constants.AUTHORITY) and not host.attach(42,1,authority,constants.AUTHORITY),"same family cannot integrate one physical body twice")
	var competitor:=owner()
	check(not competitor.attach(99,1,authority,constants.AUTHORITY),"different native replication owners cannot integrate the same body")
	check(authority.collision_layer==constants.BODY_LAYER and authority.collision_mask==constants.WORLD_MASK and (authority.collision_layer&predicted.collision_mask)==0 and (authority.collision_mask&7)==7,"network pawns preserve world-solid masks without physically pushing peers")
	var sending:RefCounted=ClassDB.instantiate("NativeReplicationRegistry");var receiving:RefCounted=ClassDB.instantiate("NativeReplicationRegistry")
	check(sending.register_source(7,host) and receiving.register_source(7,client) and sending.set_interest(42,Vector3.ZERO,128),"player owner uses the generic source registry without router-specific record fields")
	for i in 4:await physics_frame
	predicted.position+=Vector3(1,0,0)
	check(sending.refresh_sources() and receiving.receive(7,sending.collect(42,7),0) and predicted.position.distance_to(authority.position)<=.005,"first authoritative baseline initializes prediction through the canonical native state before input history exists")
	var completed:=true;var largest:=0.0;var velocity_error:=0.0;var packets:=0
	for tick in range(1,121):
		await physics_frame
		var flags:int=(constants.JUMP if tick>=25 and tick<35 else 0)|(constants.CROUCH if tick>=60 and tick<75 else 0)|(constants.SPRINT if tick>90 else 0)
		var input:PackedByteArray=client.make_input(tick,Vector3.RIGHT if tick<100 else Vector3.LEFT,0.0,0.0,flags)
		completed=client.predict(42,input,123) and completed
		completed=host.submit_input(42,1,client.input_packet(42)) and host.authority_tick(tick,123) and completed
		largest=maxf(largest,authority.position.distance_to(predicted.position));velocity_error=maxf(velocity_error,authority.velocity.distance_to(predicted.velocity))
		if tick%3==0:
			completed=sending.refresh_sources() and completed;var bytes:PackedByteArray=sending.collect(42,7)
			completed=receiving.receive(7,bytes,tick) and sending.acknowledge(42,7,receiving.receipt(7,bytes)) and completed;packets+=1
	check(completed and packets==40,"60Hz local prediction and authoritative stepping publish20Hz native state through one family binding")
	check(largest<=.005 and velocity_error<=.02,"authoritative and predicted native motion meet frozen trajectory tolerances")
	print("PLAYER_REPLICATION position_error=",largest," velocity_error=",velocity_error)
	check(host.actor_state(42).ack==120 and client.actor_state(42).ack==120,"motion acknowledges consumed input independently of command receipts")
	check(client.input_packet(42).size()==3*constants.INPUT_BYTES,"recent input redundancy is bounded to three native frames")
	check(not host.authority_tick(120,123),"duplicate authoritative tick cannot integrate bodies again")
	var location:=authority.position
	var input:PackedByteArray=client.make_input(121,Vector3.ZERO,0,0,0)
	check(not host.submit_input(99,1,input) and not host.submit_input(42,2,input),"unowned entity and retired generation inputs refuse before mutation")
	var invalid:=input.duplicate();invalid[4]=255
	check(not host.submit_input(42,1,invalid) and not host.submit_input(42,1,input.slice(0,input.size()-1)) and authority.position==location,"malformed or unsupported intent cannot mutate authority")
	check(client.make_input(122,Vector3(NAN,0,0),0,0,0).is_empty() and client.make_input(122,Vector3.ZERO,0,2,0).is_empty(),"native input codec refuses nonfinite direction and invalid look pitch")
	for seq in range(121,201):host.submit_input(42,1,client.make_input(seq,Vector3.RIGHT,0,0,0))
	check(host.actor_state(42).pending<=constants.PENDING and host.stats().peak_pending<=constants.PENDING,"malicious future input cannot exceed the64-frame native authority window")
	geometry_ready=false;var before:=predicted.position
	check(not client.predict(42,input,123) and predicted.position==before,"unavailable collision view blocks prediction without moving through it")
	geometry_ready=true
	check(host.detach(42,1) and not host.actor_state(42).ok,"disconnect retires its authoritative native body binding")
	check(host.stats().steps==120,"one admitted player consumes exactly one authoritative integration per fixed tick")
	authority.free();predicted.free()
	await delayed_correction(constants)
	await wrapped_input(constants)
	await remote_lifecycle(constants)
	await resumed_input(constants)
	floor.free();await process_frame;quit(1 if failures else 0)
func authority_pose(constants:Dictionary)->void:
	var pawn:=body();var pose:=Node3D.new();pawn.add_child(pose);var view:=Node3D.new();pose.add_child(view)
	pawn.set_meta("_tf_player_visual",pose.get_instance_id());pawn.set_meta("_tf_player_view",view.get_instance_id())
	var host:=owner();check(host.attach(89,1,pawn,constants.AUTHORITY),"listen-host avatar caches presentation descendants beside its actual physical motor")
	for tick in range(1,5):
		await physics_frame
		host.submit_input(89,1,host.make_input(tick,Vector3.ZERO,0,.4,constants.CROUCH));host.authority_tick(tick,1)
	check(is_equal_approx(view.rotation.x,.4) and is_equal_approx(pose.scale.y,1.1/1.8),"listen-host remote look and crouch present from the actual native motor")
	host.detach(89,1);pawn.free()

func delayed_correction(constants:Dictionary)->void:
	var authority:=body();var predicted:=body();var host:=owner();var client:=owner()
	host.attach(42,1,authority,constants.AUTHORITY);client.attach(42,1,predicted,constants.PREDICTED)
	var sending:RefCounted=ClassDB.instantiate("NativeReplicationRegistry");var receiving:RefCounted=ClassDB.instantiate("NativeReplicationRegistry")
	sending.register_source(7,host);receiving.register_source(7,client);sending.set_interest(42,Vector3.ZERO,128)
	var queue:Array[Dictionary]=[];var completed:=true;var peak_replay:=0;var replayed:=0;var corrected:=false
	for tick in range(1,181):
		await physics_frame
		var input:PackedByteArray=client.make_input(tick,Vector3.RIGHT if tick<120 else Vector3.ZERO,0,0,constants.JUMP if tick>=50 and tick<55 else 0)
		var previous_replays:int=client.stats().replays
		completed=client.predict(42,input,123) and completed;peak_replay=maxi(peak_replay,client.stats().replays-previous_replays)
		completed=host.submit_input(42,1,client.input_packet(42)) and host.authority_tick(tick,123) and completed
		if tick==30:authority.position.x+=.2 # Deliberate authority-only correction.
		if tick%3==0:
			completed=sending.refresh_sources() and completed;var bytes:PackedByteArray=sending.collect(42,7)
			if tick!=90:queue.append({"due":tick+13,"sequence":tick,"bytes":bytes}) # One dropped complete snapshot.
		for pending:Dictionary in queue.duplicate():
			if pending.due>tick:continue
			completed=receiving.receive(7,pending.bytes,pending.sequence) and completed
			sending.acknowledge(42,7,receiving.receipt(7,pending.bytes));queue.erase(pending)
		if tick>60 and authority.position.distance_to(predicted.position)<=.005:corrected=true
		replayed=client.stats().replays
	check(completed,"delayed full native snapshots and a dropped update preserve independent input progress")
	check(replayed>8 and peak_replay<=constants.REPLAY_STEPS,"correction beyond eight inputs slices native replay to eight extra integrations per tick")
	check(corrected and authority.position.distance_to(predicted.position)<=.005 and authority.velocity.distance_to(predicted.velocity)<=.02,"delayed authority correction converges with exact stopped motion after packet loss")
	check(not client.actor_state(42).replaying and client.actor_state(42).ack>=160,"reconciliation catches current history without an unbounded replay backlog")
	print("DELAYED_REPLAY peak_steps=",peak_replay," total=",replayed," error=",authority.position.distance_to(predicted.position))
	authority.free();predicted.free()

func wrapped_input(constants:Dictionary)->void:
	var authority:=body();var predicted:=body();var host:=owner();var client:=owner()
	host.attach(42,1,authority,constants.AUTHORITY);client.attach(42,1,predicted,constants.PREDICTED)
	var ok:=true
	for tick in 6:
		await physics_frame
		var sequence:int=(0xfffffffe+tick)&0xffffffff
		var input:PackedByteArray=client.make_input(sequence,Vector3.RIGHT,0,0,0)
		ok=client.predict(42,input,123) and host.submit_input(42,1,client.input_packet(42)) and host.authority_tick(tick,123) and ok
	check(ok and host.actor_state(42).ack==3 and authority.position.distance_to(predicted.position)<=.005,"native input/history and redundant frames preserve sequence wrap through zero")
	var bad:PackedByteArray=client.make_input(2,Vector3.LEFT,0,0,0)
	host.submit_input(42,1,bad)
	check(host.actor_state(42).pending==0,"stale input after wrap cannot enter the future authority window")
	authority.free();predicted.free()

func remote_lifecycle(constants:Dictionary)->void:
	var authority:=body();var host:=owner();var client:=owner()
	var views:Dictionary={};var counts:={"spawn":0,"retire":0}
	var spawn:=func(id:int,_generation:int)->Node3D:
		var node:=Node3D.new();var pivot:=Node3D.new();pivot.name="ViewPivot";node.add_child(pivot)
		node.set_meta("_tf_player_view",pivot.get_instance_id());root.add_child(node);views[id]=node;counts.spawn+=1;return node
	var retire:=func(id:int,_generation:int,_hidden:bool)->void:
		if views.has(id):views[id].free();views.erase(id);counts.retire+=1
	check(client.configure_presentation(spawn,retire) and host.attach(71,1,authority,constants.AUTHORITY),"native remote presentation binds a lifecycle factory without a second physical motor")
	var initial:PackedByteArray=host.drain_records()
	check(client.apply_records(initial) and counts.spawn==1 and not views[71] is CharacterBody3D,"independent authoritative baseline creates one presentation-only remote avatar")
	var first:=Vector3.ZERO;var last:=Vector3.ZERO;var delivered:=true
	for tick in range(1,10):
		await physics_frame
		delivered=host.submit_input(71,1,host.make_input(tick,Vector3.RIGHT,0,tick/30.0,0)) and host.authority_tick(tick,123) and delivered
		if tick==6:first=authority.position
		if tick in [6,9]:delivered=client.apply_records(host.drain_records()) and delivered
		if tick==9:last=authority.position
	client.present(7.5)
	check(delivered and views[71].position.distance_to(first.lerp(last,.5))<=.005,"remote interpolation uses bounded native committed samples at the requested server time")
	check(absf(views[71].get_node("ViewPivot").rotation.x-.25)<.00001,"native remote presentation interpolates look pitch on its owned view pivot")
	check(host.physical_positions().size()==1 and host.physical_positions()[0]==authority.position and client.physical_positions().is_empty(),"world-interest batches read actual physical bodies and exclude presentation-only avatars")
	client.present(15);var bounded:Vector3=views[71].position
	client.present(19)
	check(views[71].position.distance_to(bounded)<=.005 and views[71].visible,"remote extrapolation stops after three ticks while its short stale grace remains visible")
	client.present(22)
	check(not views[71].visible,"remote motion becomes explicitly stale after twelve missing server ticks")
	check(host.detach(71,1) and client.apply_records(host.drain_records()) and counts.retire==1 and not client.actor_state(71).ok,"retirement removes the view and cannot leave a ghost avatar")
	check(client.apply_records(initial) and counts.spawn==1 and not client.actor_state(71).ok,"late old-generation baseline cannot respawn a retired avatar")
	var replacement:=body()
	check(host.attach(71,2,replacement,constants.AUTHORITY) and client.apply_records(host.drain_records()) and counts.spawn==2 and client.actor_state(71).generation==2,"new spawn generation creates exactly one fresh view")
	host.detach(71,2);client.apply_records(host.drain_records());authority.free();replacement.free()

func resumed_input(constants:Dictionary)->void:
	var authority:=body();var predicted:=body();var host:=owner();var client:=owner()
	host.attach(82,1,authority,constants.AUTHORITY);client.attach(82,1,predicted,constants.PREDICTED)
	for tick in range(1,7):
		await physics_frame
		host.submit_input(82,1,host.make_input(tick,Vector3.RIGHT,0,0,0));host.authority_tick(tick,11)
	var at:=authority.position
	check(host.resume_input(82,1) and authority.position==at and host.actor_state(82).pending==0 and not host.actor_state(82).has_input,"retained reconnect clears only stale input admission while preserving the authoritative body and pose")
	check(not host.resume_input(82,2) and not host.reset_prediction(82,1),"resume/reset operations enforce the actual generation and simulation role")
	predicted.position+=Vector3(1,0,0)
	check(client.reset_prediction(82,1) and client.apply_records(host.drain_records()) and client.actor_state(82).baseline and predicted.position.distance_to(authority.position)<=.005,"prediction reset waits for and installs a fresh native baseline without replaying an old view")
	var input:PackedByteArray=client.make_input(9000,Vector3.RIGHT,0,0,0)
	check(client.predict(82,input,11) and host.submit_input(82,1,client.input_packet(82)) and host.authority_tick(7,11) and host.actor_state(82).ack==9000,"fresh input stream can resume after an arbitrary pause without chasing an advancing stale sequence")
	host.detach(82,1);authority.free();predicted.free()

func driver_motion(constants:Dictionary)->void:
	var server:=owner();var client:=owner()
	var actor:=body();var local:=body()
	var car:=Node3D.new();root.add_child(car)
	var view:=Node3D.new();root.add_child(view)
	var ok:bool=server.attach(57,1,actor,constants.AUTHORITY) and client.attach(57,1,local,constants.PREDICTED)
	actor.set_meta("_tf_session_carrier",car.get_instance_id());local.set_meta("_tf_session_carrier",view.get_instance_id())
	ok=ok and client.apply_records(server.drain_records())
	for tick in range(1,13):
		await physics_frame
		car.position=Vector3(tick*.2,.2,0);view.position=car.position+Vector3.BACK*.05
		var packet:PackedByteArray=client.make_input(tick,Vector3.FORWARD,0,0,constants.SPRINT)
		ok=ok and client.predict(57,packet,1) and server.submit_input(57,1,client.input_packet(57)) and server.authority_tick(tick,1)
		ok=ok and actor.position.is_equal_approx(car.position) and local.position.is_equal_approx(view.position)
		if tick%3==0:ok=ok and client.apply_records(server.drain_records())
	check(ok and client.actor_state(57).ack==12 and server.actor_state(57).control_direction==Vector3.FORWARD,"seated prediction and authority follow their own carrier while acknowledging driver input")
	for tick in range(13,21):server.authority_tick(tick,1)
	check(server.actor_state(57).control_direction.is_zero_approx() and server.actor_state(57).control_flags==0,"missing driver input coasts without retaining controls")
	actor.remove_meta("_tf_session_carrier");local.remove_meta("_tf_session_carrier")
	server.detach(57,1);client.detach(57,1)
	actor.free();local.free();car.free();view.free()

func motor_handoff(constants:Dictionary)->void:
	var pawn:=body();var second:=body();var motor:RefCounted=ClassDB.instantiate("NativePlayerMovement")
	motor.configure_ladders(null);motor.set_simulation_tick(-1)
	for i in 3:await physics_frame
	var state:PackedByteArray=motor.capture_motion(pawn);var at:=pawn.position
	var session:=owner();var competitor:=owner()
	check(session.attach(90,1,pawn,constants.AUTHORITY,motor) and pawn.position==at and motor.capture_motion(pawn).size()==state.size(),"session hands the existing canonical controller motor to one native body owner without resetting its pose")
	check(not competitor.attach(91,1,second,constants.AUTHORITY,motor),"one canonical motor cannot be reused concurrently by another body or session")
	check(session.detach(90,1) and competitor.attach(91,1,second,constants.AUTHORITY,motor),"detaching releases the canonical motor lease for a later explicit body binding")
	competitor.detach(91,1);motor.set_simulation_tick(-1);pawn.free();second.free()

func delayed_input(constants:Dictionary)->void:
	var pawn:=body();var session:=owner();session.attach(93,1,pawn,constants.AUTHORITY)
	session.submit_input(93,1,session.make_input(1,Vector3.RIGHT,0,0,0))
	for tick in range(1,16):
		await physics_frame
		session.authority_tick(tick,1)
	check(session.actor_state(93).ack==1 and pawn.velocity.length()<.1,"missing packets neutralize held motion without acknowledging client samples that never existed")
	await physics_frame
	check(session.submit_input(93,1,session.make_input(2,Vector3.RIGHT,0,0,0)) and session.authority_tick(16,1) and session.actor_state(93).ack==2,"a late client sample remains consumable after independently advancing authority ticks")
	await physics_frame
	check(session.submit_input(93,1,session.make_input(6,Vector3.ZERO,0,0,0)) and session.authority_tick(17,1) and session.actor_state(93).ack==6,"lost input gaps skip to the nearest bounded sample without creating a permanent stale stream")
	session.detach(93,1);pawn.free()

func jittered_input(constants:Dictionary)->void:
	# Deliver the same walk and release with two late samples. The authority
	# already advanced the held direction twice while those samples were late.
	var timely:=body();var late:=body();var host:=owner()
	host.attach(91,1,timely,constants.AUTHORITY);host.attach(92,1,late,constants.AUTHORITY)
	var delayed:=PackedByteArray()
	var valid:=true
	for tick in range(1,5):
		await physics_frame
		var input:PackedByteArray=host.make_input(tick,Vector3.RIGHT if tick<4 else Vector3.ZERO,0,0,0)
		valid=host.submit_input(91,1,input) and valid
		if tick==1:valid=host.submit_input(92,1,input) and valid
		else:
			delayed=input+delayed
			if tick==4:valid=host.submit_input(92,1,delayed) and valid
		valid=host.authority_tick(tick,1) and valid
		if tick in [2,3]:valid=valid and host.actor_state(92).ack==1
	check(valid and host.stats().steps==8,"jitter advances each body once per tick and never acknowledges an absent sample")
	var actual:Dictionary=host.actor_state(92)
	check(actual.ack==4 and actual.pending==0 and late.position.distance_to(timely.position)<=.005 and late.velocity.distance_to(timely.velocity)<=.02,"delayed copies of held movement never queue a second walk ahead of the actual release")
	# A different direction is an edge, even if a newer sample has arrived.
	await physics_frame
	host.authority_tick(5,1)
	var changed:PackedByteArray=host.make_input(5,Vector3.LEFT,0,0,0)
	var following:PackedByteArray=host.make_input(6,Vector3.ZERO,0,0,0)
	await physics_frame
	check(host.submit_input(92,1,following+changed) and host.authority_tick(6,1) and host.actor_state(92).ack==5 and host.actor_state(92).pending==1,"a late direction change still runs before its queued release")
	host.detach(91,1);host.detach(92,1);timely.free();late.free()

func edit_presentation(constants:Dictionary)->void:
	var pawn:=body();var avatar:=Node3D.new();root.add_child(avatar)
	var host:=owner();var client:=owner()
	var sender:=preload("res://addons/addon_game_session/player_bridge.gd").new()
	var observer:=preload("res://addons/addon_game_session/player_bridge.gd").new()
	var session:=preload("res://addons/addon_game_session/session_service.gd").new()
	session._server=true;session._public_host=true;session._sources[1]={"source":sender}
	check(sender.bind_owner(host) and observer.bind_owner(client) and sender.establish_view(1) and observer.establish_view(1),"edit fixture binds the native motion owners to the session")
	check(host.attach(95,1,pawn,constants.AUTHORITY) and client.attach(95,1,avatar,constants.REMOTE),"host pawn and remote avatar share one identity across edits")
	await physics_frame
	var input:PackedByteArray=host.make_input(1,Vector3.ZERO,1.2,-.4,0,0,1)
	check(host.submit_input(95,1,input) and host.authority_tick(100,1) and client.apply_records(host.drain_records()),"both players see a non-default facing before the edit")
	observer._observe_clock(100,1000000)
	client.present(100)
	var pose:Vector3=host.action_pose(95,1).direction
	var shown:=avatar.global_transform
	# Ground capture and journal publication can advance the view back to back.
	session._world_source_changed();session._world_source_changed()
	check(session.view==3 and observer.establish_view(session.view) and not host.submit_input(95,1,input),"successive edit notifications still fence old player input")
	check(avatar.visible and client.actor_state(95).samples==0 and not client.actor_state(95).baseline,"a new view clears interpolation without hiding a visible avatar")
	await physics_frame
	check(host.authority_tick(101,3) and not host.actor_state(95).input_ready and host.action_pose(95,1).direction.is_equal_approx(pose),"waiting for fresh input preserves yaw and pitch without granting actions")
	var stable:=true
	for frame in range(1,46):
		client.present(observer.presentation_tick(1000000+frame*16667))
		stable=stable and avatar.visible and avatar.global_transform.is_equal_approx(shown)
	check(stable,"an edit taking 750 ms keeps the last drawn avatar visible on every frame without extrapolation")
	check(client.apply_records(host.drain_records()),"new baseline reaches the same avatar")
	observer._observe_clock(101,1760000)
	client.present(observer.presentation_tick(1760000))
	check(avatar.visible and is_equal_approx(avatar.rotation.y,1.2),"a delayed replacement baseline is drawn immediately even if the host clock paused")
	await physics_frame
	check(host.submit_input(95,1,host.make_input(1,Vector3.ZERO,-.7,.1,0,0,3)) and host.authority_tick(102,3) and client.apply_records(host.drain_records()),"post-edit input can turn normally")
	client.present(102)
	check(is_equal_approx(avatar.rotation.y,-.7) and host.actor_state(95).input_ready,"the new look replaces the retained pose")
	observer._observe_clock(102,1780000)
	check(observer.establish_view(4),"second terrain edit begins with a live avatar")
	client.present(observer.presentation_tick(2250000))
	check(avatar.visible,"another terrain edit can hold a fresh pose")
	for next_view in range(5,14):
		observer.establish_view(next_view)
		client.present(observer.presentation_tick(2250000+(next_view-4)*250000))
	check(avatar.visible,"edit notices alone cannot age a player when the whole motion stream is paused")
	observer._observe_clock(130,4600000)
	client.present(observer.presentation_tick(4600000))
	check(not avatar.visible,"an advancing server clock still expires a missing actor across repeated terrain edits")
	client.detach(95,1)
	check(not client.actor_state(95).ok,"retirement clears the held avatar")
	host.detach(95,1);avatar.free();pawn.free()

func delayed_collision_view(constants:Dictionary)->void:
	var host:=owner();var client:=owner()
	var sender:=body();var guest:=body();var local:=body()
	var remote:=Node3D.new();root.add_child(remote)
	var bridge:=preload("res://addons/addon_game_session/player_bridge.gd").new()
	var registry:RefCounted=ClassDB.instantiate("NativeReplicationRegistry")
	check(bridge.bind_owner(client) and registry.register_source(1,client) and host.set_view(1) and bridge.establish_view(1),"mixed motion fixture binds a physical guest and visible host")
	check(host.attach(1,1,sender,constants.AUTHORITY) and host.attach(2,1,guest,constants.AUTHORITY) and client.attach(1,1,remote,constants.REMOTE) and client.attach(2,1,local,constants.PREDICTED),"mixed motion uses distinct native roles")
	await physics_frame
	host.authority_tick(1,1)
	var first:PackedByteArray=host.drain_records()
	check(registry.receive(1,client.view_records(first,true),1),"both roles receive the first baseline")
	bridge._observe_clock(client.presentation_sample(),1000000)
	client.present(1)
	var old:=local.position
	guest.position.x+=2
	host.set_view(2)
	var continuous:=true
	var latest:PackedByteArray
	var previous:PackedByteArray
	for tick in range(2,243):
		# The unreliable pose can arrive before view_begin. Then the reliable
		# fence has arrived, but installation has yet to complete.
		if tick==62:bridge.establish_view(2)
		if tick==122:host.set_view(3)
		if tick==152:bridge.establish_view(3)
		var view:=2 if tick<122 else 3
		var input:PackedByteArray=host.make_input(tick,Vector3.ZERO,tick*.005,0,0,0,view)
		continuous=continuous and host.submit_input(1,1,input) and host.authority_tick(tick,view)
		var now:=1000000+tick*16667
		if tick%3==0:
			latest=host.drain_records()
			var poses:PackedByteArray=client.view_records(latest,tick<62)
			continuous=continuous and poses.size()==constants.RECORD_BYTES and registry.receive(1,poses,tick) and registry.receipt(1,poses).size()==20
			bridge._observe_clock(client.presentation_sample(),now)
			if tick==60:previous=latest
		client.present(bridge.presentation_tick(now))
		continuous=continuous and remote.visible and local.position.is_equal_approx(old) and (tick<62 or not client.actor_state(2).baseline)
	check(continuous and remote.rotation.y>1.1 and client.presentation_sample()==240,"host turns throughout two delayed edits without moving, acknowledging or predicting the waiting guest")
	check(client.view_records(previous,false).is_empty() and not registry.receive(1,client.view_records(latest,false),239),"old collision views and reordered motion cannot rewind remote presentation")
	var bad:=latest.duplicate();bad.encode_float(constants.RECORD_BYTES+48,NAN)
	check(client.view_records(bad,false).is_empty(),"malformed physical row cannot smuggle an otherwise usable pose through the fence")
	check(registry.receive(1,client.view_records(host.drain_records(),true),242) and client.actor_state(2).baseline and local.position.distance_to(guest.position)<.01,"fresh local baseline resumes only with ready collision")
	bridge._observe_clock(client.presentation_sample(),5100000)
	var held:=true
	for millis in [280,346,594,3755,27508]:
		var display:float=bridge.presentation_tick(5100000+millis*1000)
		client.present(display)
		held=held and remote.visible and display<=245.0
	check(held,"a whole-stream pause before a terrain notice cannot hide the host or extrapolate past three ticks")
	for tick in range(243,263):host.authority_tick(tick,3)
	var local_only:PackedByteArray=host.drain_records().slice(constants.RECORD_BYTES)
	check(registry.receive(1,local_only,262),"an individual remote can go missing while its observer keeps receiving server ticks")
	bridge._observe_clock(client.presentation_sample(),32700000)
	client.present(bridge.presentation_tick(32700000))
	check(not remote.visible,"twelve missing server ticks still expire a single omitted actor after a stream pause")
	host.set_view(4);host.detach(1,1)
	check(registry.receive(1,client.view_records(host.drain_records(),false),263) and not client.actor_state(1).ok,"retirement reaches an admitted remote even while another terrain commit is pending")
	host.detach(2,1);client.detach(2,1);sender.free();guest.free();local.free();remote.free()

class GatherProbe extends RefCounted:
	var pending:Dictionary={}
	var next_attack:=0
	var swings:=0
	func attack(repair:bool)->bool:
		if repair:return false
		swings+=1;pending.identity=swings;return true
class ToolWorld extends Node:
	var equipped_tool:=1 # The held dig uses the terrain tool's recovery checks.
	var terrain:={"pending_edit":false}
	var world_attack:=GatherProbe.new()

func view_fences(constants:Dictionary,floor:StaticBody3D)->void:
	var authority:=body();var predicted:=body();var host:=owner();var client:=owner()
	check(host.set_view(11) and client.set_view(11) and host.attach(94,1,authority,constants.AUTHORITY) and client.attach(94,1,predicted,constants.PREDICTED),"physical sources establish one explicit collision view before binding a player")
	var input:PackedByteArray=client.make_input(1,Vector3.RIGHT,0,0,0,0,11)
	check(not client.predict(94,input,11) and client.apply_records(host.drain_records()),"a physical source cannot predict before a matching authoritative baseline")
	await physics_frame
	check(client.predict(94,input,11) and host.submit_input(94,1,client.input_packet(94)) and host.authority_tick(1,11),"matching-view native inputs predict and integrate on the ordinary motor")
	var old:PackedByteArray=host.drain_records();var old_input:PackedByteArray=client.input_packet(94)
	check(host.set_view(12) and client.set_view(12) and not host.submit_input(94,1,old_input) and not client.apply_records(old),"geometry view changes reject old native inputs and old authoritative records before mutation")
	input=client.make_input(1,Vector3.ZERO,0,0,0,0,12)
	check(not client.predict(94,input,12) and not client.actor_state(94).baseline and not client.actor_state(94).replaying,"a new geometry view discards prediction history and waits for a new baseline")
	var game:=ToolWorld.new()
	var driver:=preload("res://addons/player_runtime/player_driver.gd").new()
	driver._owner=weakref(client);driver._entity=94;driver._held_button=MOUSE_BUTTON_LEFT
	driver._repeat_tool(game)
	check(driver._held_button==MOUSE_BUTTON_LEFT and game.world_attack.swings==0,"a held dig waits for the guest baseline without losing the button")
	check(client.apply_records(host.drain_records()) and client.actor_state(94).view==12 and not client.set_view(11),"fresh view baseline resumes the same body while rollback to a stale view is refused")
	driver._repeat_tool(game)
	check(driver._held_button==MOUSE_BUTTON_LEFT and game.world_attack.swings==0,"a baseline without acknowledged movement cannot trigger the tool")
	await physics_frame
	check(client.predict(94,input,12) and host.submit_input(94,1,client.input_packet(94)) and host.authority_tick(2,12) and client.apply_records(host.drain_records()),"the guest sends fresh movement and receives a matching terrain revision")
	game.terrain.pending_edit=true;driver._repeat_tool(game)
	check(game.world_attack.swings==0,"a new terrain publication still holds the swing")
	game.terrain.pending_edit=false;driver._repeat_tool(game);driver._repeat_tool(game)
	check(game.world_attack.swings==1 and driver._held_button==MOUSE_BUTTON_LEFT,"the same held press resumes one swing without duplicating a pending hit")
	var release:=InputEventMouseButton.new();release.button_index=MOUSE_BUTTON_LEFT;release.pressed=false
	driver.world_input(release)
	check(driver._held_button==0,"a released button never restarts after world recovery")
	game.free()
	for tick in range(3,15):
		await physics_frame
		host.authority_tick(tick,12)
	floor.collision_layer=0;await physics_frame
	var at:=authority.position
	check(host.set_view(13) and host.submit_input(94,1,host.make_input(1,Vector3.ZERO,0,0,constants.JUMP,0,13)) and host.authority_tick(15,13) and authority.velocity.y<=0 and authority.position.y<=at.y,"geometry change re-queries native support; removed floors cannot supply stale jump or stair contacts")
	floor.collision_layer=1;host.detach(94,1);authority.free();predicted.free()
