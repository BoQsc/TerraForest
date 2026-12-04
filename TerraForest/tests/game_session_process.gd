# SPDX-License-Identifier: 0BSD
extends "res://tests/network_document.gd"
## The filesystem coordinates the harness only. All admission, intent, state
## and receipts use the production session/ENet/native component owners.
var world:Node3D
var session:RefCounted
var source:RefCounted
func run()->void:
	Engine.max_fps=60
	var slot:=""
	for argument:String in OS.get_cmdline_user_args():
		if argument.begins_with("--world-slot="):slot=argument.trim_prefix("--world-slot=")
	if slot.is_empty() or output.is_empty():check(false,"runner supplies protected checkpoint and bounded output");finish();return
	check(await open_world(slot),role+" opens the existing pinned generation read-only")
	check(await wait_until(func()->bool:return world.startup_complete or not world.error.is_empty(),90000) and world.startup_complete,role+" prepares actual island collision through the production world host")
	if world.startup_complete:
		for provider:Dictionary in world.package_context.packages.entries("game.session"):session=provider.value
		for provider:Dictionary in world.package_context.packages.entries("replication.source"):
			if provider.value.required:source=provider.value
		check(session!=null and source!=null,"installed addon discovery supplies session and native player source")
		if session!=null and source!=null:
			write(role+"_prepared",{"ok":true})
			if role=="server":await game_server()
			else:await game_client()
			check(session.stop(),role+" releases its one socket, native source and clock subscription")
	await close_world();session=null;source=null;await process_frame;finish()
func open_world(slot:String)->bool:
	world=load("res://addons/world_runtime/game_authority.gd").new();root.add_child(world)
	world.prefab_library.directory=output.path_join(role+"_variants")
	return await world.open(slot,PackedByteArray(),true,output.path_join(role+"_cache"))
func close_world()->void:world.close();world.free()
func player_count()->int:return 2
func scene_focus()->Vector3:return world.focus
func scene_diagnostics()->Dictionary:return world.diagnostics()
func client_input(tick:int)->bool:
	var flags:int=ClassDB.class_get_integer_constant("NativePlayerReplica","JUMP") if tick in range(30,34) else ClassDB.class_get_integer_constant("NativePlayerReplica","CROUCH") if tick in range(75,90) else 0
	var current:Dictionary=source.native_owner.actor_state(session.entity)
	var next:int=((int(current.head)+1)&0xffffffff) if current.get("has_input",false) else 1
	return session.submit_intent(source.identity,source.native_owner.make_input(next,Vector3.RIGHT if role=="writer" else Vector3.FORWARD,.1,.05,flags,0.0,session.view))
func game_server()->void:
	check(await wait_until(func()->bool:return not read("observer_prepared").is_empty() and not read("writer_prepared").is_empty(),90000),"both existing world readers prepare before admission")
	check(session.host(root,port,player_count()).ok,"authority starts one bounded session with the expected local-player profile")
	var writer:Dictionary=session.grant_player();var observer:Dictionary=session.grant_player()
	check(writer.get("expires_in_ms",0)>=180000 and source.native_owner.physical_positions().size()==player_count()-2,"new invitations allow bounded scene preparation without creating reserved player bodies")
	check(writer.ok and observer.ok and writer.entity!=observer.entity and writer.principal!=writer.entity and not session.grant_player().ok,"host owns bounded distinct principals, spawn handles and capacity")
	write("invitations",{"writer":writer,"observer":observer})
	check(await wait_until(func()->bool:return active_count()==player_count(),15000),"two real clients finish descriptor, source and baseline admission")
	check(source.native_owner.physical_positions().size()==player_count(),"authority contains exactly the declared number of actual player bodies")
	await admitted_server(writer,observer)
	check(await wait_until(func()->bool:return not read("writer_moved").is_empty() and not read("observer_moved").is_empty(),15000),"both players consume real native input over independent ENet streams")
	check(await wait_until(func()->bool:return retained(writer.principal),10000),"disconnect retains one authoritative body lease without duplicating the player")
	var resumed:Dictionary=session.grant_player(writer.principal)
	check(resumed.get("expires_in_ms",0)==10000,"retained reconnect keeps its original short body lease")
	check(resumed.ok and resumed.entity==writer.entity and resumed.generation==writer.generation,"explicit reconnect retains principal, entity and spawn generation")
	write("resume",resumed)
	check(await wait_until(func()->bool:return not read("writer_resumed").is_empty(),15000),"retained client obtains a fresh native baseline and resumes input")
	check(await wait_until(func()->bool:return not read("observer_done").is_empty() and not read("writer_done").is_empty(),10000),"both clients finish the live session proof")
	check(await wait_until(func()->bool:return session.roster().size()==player_count()-2,15000),"expired disconnected leases retire authoritative bodies and their records")
	var replacement:Dictionary=session.grant_player()
	check(replacement.ok and replacement.generation>1,"reused bounded entity slot advances spawn generation")
	write("server_done",{"ok":true,"stats":session.stats()})
func active_count()->int:
	var count:=0
	for row:Dictionary in session.roster():
		if row.state=="active":count+=1
	return count
func retained(identity:int)->bool:
	for row:Dictionary in session.roster():
		if row.principal==identity:return row.state=="retained"
	return false
func game_client()->void:
	if not await wait_until(func()->bool:return not read("invitations").is_empty(),100000):check(false,"session invitation arrives");return
	var invitation:Dictionary=read("invitations")[role]
	if role=="observer":await create_timer(.25).timeout
	check(session.join(root,port,invitation.token).ok,"client starts the sole transport against a verified read-only world")
	check(await wait_until(func()->bool:return session.mode=="joined" or not session.last_error.is_empty(),15000) and session.mode=="joined","production identity and source negotiation admits the prepared checkpoint: "+session.last_error)
	if session.mode!="joined":return
	check(await wait_until(func()->bool:return source.native_owner.actor_state(session.entity).get("baseline",false),5000),"prediction waits for the actual authoritative native baseline")
	await baseline_client()
	var start:Vector3=source.interest_position(session.principal);var completed:=true
	for tick in range(1,121):
		await physics_frame
		completed=client_input(tick) and completed
	var state:Dictionary=source.native_owner.actor_state(session.entity)
	print("GAME_CLIENT ",JSON.stringify({"session":session.stats(),"native":source.native_owner.stats(),"actor":state,"focus":scene_focus(),"diagnostics":scene_diagnostics()}))
	check(completed and state.ack>30 and source.interest_position(session.principal).distance_to(start)>.2,"native local prediction responds while authoritative input acknowledgements advance")
	check(await wait_until(func()->bool:return source.native_owner.stats().actors==player_count(),5000),"independent source creates the other players' presentation-only remote avatars")
	await after_motion_client()
	write(role+"_moved",{"ok":true,"ack":state.ack})
	if role=="writer":
		check(session.stop(),"client disconnect releases its projected component owners")
		if await wait_until(func()->bool:return not read("resume").is_empty(),10000):
			var resume:Dictionary=read("resume")
			check(session.join(root,port,resume.token).ok and await wait_until(func()->bool:return session.mode=="joined",10000),"same epoch reconnect uses a fresh one-use host grant")
			check(await wait_until(func()->bool:return source.native_owner.actor_state(session.entity).get("baseline",false),5000),"reconnect installs a fresh prediction baseline")
			write("writer_resumed",{"ok":true})
		else:check(false,"retained invitation arrives")
	else:
		check(await wait_until(func()->bool:return not read("writer_resumed").is_empty(),15000),"unrelated client continues receiving while another reconnects")
	check(session.stop(),"client leaves without publishing received state to a personal save")
	write(role+"_done",{"ok":true})
	check(await wait_until(func()->bool:return not read("server_done").is_empty(),20000),"authority expiry and generation proof completes")
func admitted_server(_writer:Dictionary,_observer:Dictionary)->void:pass
func baseline_client()->void:pass
func after_motion_client()->void:pass
