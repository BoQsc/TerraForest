# SPDX-License-Identifier: 0BSD
extends "res://tests/game_session_process.gd"
var restarted:=false
func _initialize()->void:
	restarted="--game-restarted" in OS.get_cmdline_user_args();super._initialize()
func game_server()->void:
	check(await wait_until(func()->bool:return not read("observer_prepared").is_empty() and not read("writer_prepared").is_empty(),90000),"restart readers prepare the same protected checkpoint")
	check(session.host(root,port,2).ok,"actual session authority opens the owned runtime socket")
	var epoch:String=str(session._adapter().epoch)
	var checkpoint:String=world.terrain.backend.snapshot_codec.checkpoint_identity().hex_encode()
	var suffix:="second" if restarted else "first"
	if restarted:
		check(epoch!=read("server_restart_ready").epoch and checkpoint==read("server_restart_ready").checkpoint,"restarted authority has a new epoch over the exact same immutable world")
	write("invitations_"+suffix,{"writer":session.grant_player(),"observer":session.grant_player(),"epoch":epoch})
	check(await wait_until(func()->bool:return read("writer_"+suffix).get("ok",false) and read("observer_"+suffix).get("ok",false),30000),"both real clients complete the "+suffix+" authority phase")
	check(source.native_owner.physical_positions().size()==2 and active_count()==2,"restart admission contains exactly two actual player bodies")
	if restarted:write("server_done",{"ok":true})
	else:write("server_restart_ready",{"epoch":epoch,"checkpoint":checkpoint})
func connect_phase(token:String)->bool:
	if not session.join(root,port,token).ok:return false
	return await wait_until(func()->bool:return session.mode=="joined",15000) and await wait_until(func()->bool:return source.native_owner!=null and source.native_owner.actor_state(session.entity).get("baseline",false),5000)
func motion_phase()->bool:
	var start:Vector3=source.interest_position(session.principal);var submitted:=true
	for tick in range(1,46):await physics_frame;submitted=client_input(tick) and submitted
	return submitted and source.interest_position(session.principal).distance_to(start)>.1
func game_client()->void:
	check(await wait_until(func()->bool:return not read("invitations_first").is_empty(),100000),"first authority invitation arrives")
	var first:Dictionary=read("invitations_first")
	check(await connect_phase(first[role].token),"first epoch supplies a real native player baseline")
	if session.mode!="joined":return
	var epoch:int=session._adapter().epoch
	check(await motion_phase(),"first epoch consumes actual native player input")
	write(role+"_first",{"ok":true})
	check(await wait_until(func()->bool:return session.mode=="idle",15000) and source.native_owner==null,"authority exit releases old stream, prediction and presentation ownership")
	check(await wait_until(func()->bool:return not read("invitations_second").is_empty(),90000),"new authority finishes preparing the same saved world")
	check(session.join(root,port,first[role].token).ok and await wait_until(func()->bool:return session.mode=="idle",10000),"consumed old-epoch invitation cannot admit a player after server restart")
	var second:Dictionary=read("invitations_second")
	check(await connect_phase(second[role].token) and session._adapter().epoch!=epoch,"explicit fresh admission binds the new epoch and a fresh native baseline")
	if session.mode!="joined":return
	check(await motion_phase(),"fresh-epoch native input progresses without replaying the old prediction history")
	write(role+"_second",{"ok":true})
	check(await wait_until(func()->bool:return read("server_done").get("ok",false),15000),"new authority verifies both independent fresh player bodies")
