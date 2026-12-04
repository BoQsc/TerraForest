# SPDX-License-Identifier: 0BSD
extends "res://tests/game_session_process.gd"
func admitted_server(_writer:Dictionary,_observer:Dictionary)->void:
	var profiles:Array[Dictionary]=[
		{"rtt_ms":0,"jitter_ms":0,"loss":0.0,"duplicate":0.0,"bursts":false},
		{"rtt_ms":50,"jitter_ms":20,"loss":.01,"duplicate":.02,"bursts":true},
		{"rtt_ms":100,"jitter_ms":20,"loss":.05,"duplicate":.02,"bursts":true}]
	for index in profiles.size():
		write("fault_profile_"+str(index),profiles[index])
		check(await wait_until(func()->bool:return read("writer_fault_"+str(index)).get("ok",false) and read("observer_fault_"+str(index)).get("ok",false),15000),"two actual ENet clients advance under raw UDP profile "+str(index))
	check(await wait_until(func()->bool:return read("writer_outage_done").get("ok",false) and read("observer_outage_done").get("ok",false),15000),"explicit native resynchronization recovers an input outage without another connection")
func baseline_client()->void:
	for index in 3:
		check(await wait_until(func()->bool:return not read("fault_profile_"+str(index)).is_empty(),15000),"raw UDP profile is admitted before its actual input phase")
		var start:Vector3=source.interest_position(session.principal);var submitted:=true
		for tick in range(1,121):
			await physics_frame;submitted=client_input(tick) and submitted
		check(submitted and source.interest_position(session.principal).distance_to(start)>.2,"local native prediction progresses independently of impaired round trips")
		write(role+"_fault_"+str(index),{"ok":submitted,"view":session.view,"ack":source.native_owner.actor_state(session.entity).ack})
	if role=="writer":
		var old_view:int=session.view
		var original:Vector3i=Vector3i(session.principal,session.entity,session.generation)
		write("fault_blackout",{"up_msec":2700})
		for tick in range(1,181):await physics_frame;client_input(tick)
		var recovered:bool=await wait_until(func()->bool:return session.view>old_view and session.stats().view_ready and source.native_owner.actor_state(session.entity).get("baseline",false),6000)
		check(recovered and session.stats().resyncs>0 and not source.native_owner.resynchronization_required() and Vector3i(session.principal,session.entity,session.generation)==original,"history exhaustion requests a fresh fenced baseline and resumes the same native player")
		write("writer_outage_done",{"ok":recovered})
	else:
		var recovered:bool=await wait_until(func()->bool:return read("writer_outage_done").get("ok",false) and session.stats().view_ready and source.native_owner.actor_state(session.entity).get("baseline",false),15000)
		check(recovered,"another client retains its player while the authority advances the shared recovery view")
		write("observer_outage_done",{"ok":recovered})
