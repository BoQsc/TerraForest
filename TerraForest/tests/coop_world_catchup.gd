# SPDX-License-Identifier: 0BSD
extends SceneTree
## Admission-order controls for the real service. This does not substitute for
## rendered owner publication, transport or two-computer catch-up qualification.
var failures:=0
var assertions:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	assertions+=1
	if not ok:failures+=1
	print("PASS " if ok else "FAIL ",label)
class Service extends "res://addons/addon_game_session/session_service.gd":
	var sent:Array=[]
	var admitted:=0
	var refused:=""
	func _control(peer:int,fields:Array)->bool:sent.append([peer,fields.duplicate(true)]);return true
	func _admit_sources(_identity:int,_handle:int,_spawn:int,_local:bool,_resume:bool)->bool:admitted+=1;return true
	func _refuse(_peer:int,reason:String)->void:refused=reason
	func _abort(reason:String)->void:refused=reason
class Geometry extends RefCounted:
	var digest:="old".sha256_text()
	func collision_view()->Dictionary:return {"digest":digest}
class ReplayFence extends RefCounted:
	var applied:=1
	func quiesce()->bool:return true
	func cursor()->int:return applied
class HistoryFence extends RefCounted:
	var applied:=0
	func status()->Dictionary:return {"cursor":applied}
class Checkpoint extends RefCounted:
	var digest:="public root".sha256_buffer()
	func offer()->Dictionary:return {"root_digest":digest}
class DrainStub extends Node3D:
	var drained:=false
	var available:=false
	func is_collision_region_ready(_bounds:AABB)->bool:return available
	func drain_model_paging()->bool:return drained
func checkpoint_ownership()->void:
	# Contract controls only; the rendered protected-island driver qualifies
	# actual cancellation/paging/persistence. No world or save is created here.
	var paging:=preload("res://addons/structures/model_paging_coordinator.gd").new()
	var models:=DrainStub.new();paging.structures=models
	check(paging.has_method("_arrival_radius"),"regional model admission can prioritize departure collision")
	if paging.has_method("_arrival_radius"):
		check(paging.call("_arrival_radius",Vector3.ZERO)==64.0,"collision misses start with the local area")
		models.available=true
		check(paging.call("_arrival_radius",Vector3.ZERO)==384.0,"a ready departure immediately resumes ordinary model admission")
		models.available=false
		check(paging.call("_arrival_radius",Vector3.ZERO)==384.0,"a later streamed edit cannot restart initial prioritization")
		paging._restored({},1)
		check(paging.call("_arrival_radius",Vector3.ZERO)==64.0,"a new checkpoint can prioritize a different departure")
		for i in 120:paging.call("_arrival_radius",Vector3.ZERO)
		check(paging.call("_arrival_radius",Vector3.ZERO)==384.0,"missing local data cannot indefinitely block ordinary model requests")
	var first:=RefCounted.new();var second:=RefCounted.new();var foreign:=RefCounted.new()
	check(not paging.prepare_snapshot(first) and paging.operation=="save","pending checkpoint has its own preparation reservation")
	check(not paging.prepare_snapshot(second) and paging._snapshot_requests.size()==2,"two pending checkpoint owners remain independent")
	check(not paging.prepare_snapshot(foreign) and paging._snapshot_requests.size()==2,"checkpoint preparation has a bounded owner queue")
	check(not paging.release_snapshot(foreign) and paging.operation=="save","a non-owner cannot release checkpoint preparation")
	check(paging.release_snapshot(first) and paging.operation=="save" and paging._snapshot_requests.size()==1,"cancelling one pending join retains the other owner's preparation")
	check(paging.release_snapshot(second) and paging.operation=="resume","cancelling the last unsubmitted owner resumes ordinary paging")
	paging.operation="location"
	check(not paging.prepare_snapshot(first) and not paging.release_snapshot(first) and paging.operation=="location","join cancellation cannot release an independent location owner")
	paging.operation="shutdown"
	check(not paging.prepare_snapshot(first) and paging.operation=="shutdown","join preparation cannot steal shutdown ownership")
	paging.operation=""
	check(not paging.ready_for("save") and not paging.prepare_snapshot(first),"ordinary manual-save preparation retains its existing wait")
	check(paging.release_snapshot(first) and paging.operation=="save","cancelling a join cannot release an ordinary manual save")
	paging._save_submitted();paging._save_completed(false)
	check(paging.operation=="resume" and not paging.waiting_save and paging.successful_saves==0,"failed ordinary save still releases preparation without claiming success")
	paging.operation="";models.drained=true
	check(paging.prepare_snapshot(first) and paging.ready_for("checkpoint"),"ready scoped capture passes its snapshot validator without claiming a manual save")
	paging._save_submitted();paging.release_snapshot(first)
	check(paging.operation=="save" and paging.waiting_save,"accepted checkpoint publication remains reserved after its requester releases preparation")
	paging._save_completed(true)
	check(paging.operation=="resume" and paging.successful_saves==1,"accepted checkpoint resumes only after actual save completion")
	paging.operation="";models.drained=false
	paging.prepare_snapshot(first);paging.ready_for("save");paging.release_snapshot(first)
	check(paging.operation=="save","manual save requested after a pending join retains its own preparation when that join cancels")
	paging._save_completed(false)
	paging.operation="";models.drained=false
	var abandoned:RefCounted=RefCounted.new();paging.prepare_snapshot(abandoned);abandoned=null;paging._prune_snapshot_requests()
	check(paging._snapshot_requests.is_empty() and paging.operation=="resume","abandoned weak owner cannot strand model paging")
	paging.free();models.free()
func spawn_ownership()->void:
	var floor:=StaticBody3D.new();var collision:=CollisionShape3D.new();var box:=BoxShape3D.new();box.size=Vector3(32,1,32);collision.shape=box;floor.add_child(collision);floor.position.y=-.5;root.add_child(floor)
	var owner:RefCounted=ClassDB.instantiate("NativePlayerReplica");var ready:={"value":true}
	owner.configure(func(_bounds:AABB)->bool:return ready.value,func(_point:Vector3)->float:return 0.0)
	var motor:RefCounted=ClassDB.instantiate("NativePlayerMovement");var host:=CharacterBody3D.new();var guest:=CharacterBody3D.new()
	motor.configure_body(host);motor.configure_body(guest);root.add_child(host);root.add_child(guest);host.position=Vector3(0,.02,0);guest.position=Vector3(100,5,100)
	await physics_frame;await physics_frame
	check(owner.attach(1,1,host,0),"entry fixture binds its real native authority body")
	var placed:Dictionary=owner.prepare_spawn(guest,host.position)
	check(placed.ok and guest.position.distance_to(host.position)>.8 and absf(guest.position.y-.02)<.01,"native spawn selects supported clear ground outside the existing player's capsule")
	var before:Vector3=guest.position;ready.value=false
	check(not owner.prepare_spawn(guest,Vector3.ZERO).ok and guest.position==before,"unavailable collision leaves the candidate body unchanged")
	ready.value=true
	check(not owner.prepare_spawn(guest,Vector3(NAN,0,0)).ok and guest.position==before,"invalid spawn origin cannot mutate a body")
	check(not owner.prepare_spawn(host,Vector3(5,0,0)).ok and host.position==Vector3(0,.02,0),"spawn preparation cannot reposition an already integrated player")
	check(not owner.prepare_spawn(guest,Vector3(100,0,100)).ok and guest.position==before,"unsupported spawn refuses without falling back into empty space")
	floor.rotation.z=deg_to_rad(20);await physics_frame;await physics_frame
	check(owner.prepare_spawn(guest,Vector3.ZERO).ok,"native capsule clearance also admits supported inclined ground")
	owner.detach(1,1);host.free();guest.free();floor.free()
func run()->void:
	await spawn_ownership()
	checkpoint_ownership()
	var cancelled:=Service.new();cancelled._server=true
	cancelled._peers[2]={"principal":1004,"state":"world_bootstrap"}
	cancelled._leases[1004]={"entity":2,"generation":3,"peer":2,"state":"admitting","resume":false}
	cancelled._peer_left(2)
	check(cancelled._leases.is_empty() and cancelled._peers.is_empty(),"cancelled unadmitted invitation immediately releases its unused player slot")
	for resumed:bool in [false,true]:
		cancelled._peers[2]={"principal":1004,"state":"world_bootstrap" if resumed else "active"}
		cancelled._leases[1004]={"entity":2,"generation":3,"peer":2,"state":"admitting" if resumed else "active","resume":resumed}
		cancelled._peer_left(2)
		check(cancelled._leases[1004].state=="retained" and cancelled._leases[1004].peer==0 and cancelled._leases[1004].generation==3,"disconnect retains the admitted player or its interrupted reconnect: "+str(resumed))
	cancelled._leases.clear()
	var nonce:="1".repeat(32)
	var host:=Service.new();host._server=true;host.mode="hosting"
	host._leases[1001]={"peer":2,"entity":2,"generation":1,"state":"admitting","expires":123}
	host._peers[2]={"principal":1001,"state":"admitting","nonce":nonce,"families":[],"expires":123}
	host._world_joins[2]={"flow":null,"source":null}
	host._server_control(2,["ready",nonce,[]])
	check(host.admitted==0 and host._peers[2].state=="catching_up" and host._leases[1001].state=="admitting","public scene readiness creates no host actor before catch-up")
	check(host.sent[0][1]==["catchup_begin",nonce] and host.sent[1][1][0]=="view_begin" and host.sent[-1][1][0]=="view_end","catch-up admission fences precede all actor activation")
	check(host._peers[2].expires>Time.get_ticks_msec() and host._leases[1001].expires==host._peers[2].expires,"pending world catch-up owns its bounded admission lifetime")
	var old:int=host.view
	host._advance_view()
	check(host.view==old+1 and host._peers[2].await_view==host.view and host.admitted==0,"a committed geometry change refreshes a still-pending catch-up fence")
	host._server_control(2,["view_ready",old])
	check(host.admitted==0 and host._peers[2].state=="catching_up","acknowledging the earlier checkpoint cannot admit through later geometry")
	host._server_control(2,["view_ready",float(host.view)])
	check(host.admitted==0,"numerically equal but noninteger view acknowledgment cannot admit an actor")
	host._server_control(2,["view_ready",host.view])
	check(host.admitted==1 and host._peers[2].state=="active" and host._leases[1001].state=="active" and host._leases[1001].expires==0,"only the current completed collision view admits the host actor")
	host._server_control(2,["view_ready",host.view]);host._activate_peer(2)
	check(host.admitted==1,"duplicate catch-up acknowledgments cannot create another actor")
	var client:=Service.new();client.mode="preparing";client.principal=1001;client.entity=2;client.generation=1;client._nonce=nonce
	client._public_metadata={"offer":{}};client._catalog_expected=1;client._catalog={1:["fixture.optional","",false]}
	client._client_control(["catalog_end",nonce])
	check(client.mode=="ready" and client._local_actor_pending and client.admitted==0,"public source catalog readiness creates no local prediction actor")
	client._view_ready=false;client._check_view()
	check(client.sent.size()==1 and client.sent[0][1][0]=="ready","missing view fence cannot be mistaken for an empty ready world")
	client._client_control(["catchup_begin",nonce])
	check(client.mode=="catching_up" and client.admitted==0,"real service enters catch-up without a second transport or actor")
	client._client_control(["active",nonce])
	check(client.admitted==0 and client.refused=="World catch-up has not completed","premature activation cannot bypass the actual world view")
	client.refused=""
	var geometry:=Geometry.new();client._domains[3]={"provider":geometry}
	var replay:=ReplayFence.new();var history:=HistoryFence.new()
	client._world_source=replay;client._world_joins[1]={"history":history}
	var wanted:="new committed geometry".sha256_text()
	client._client_control(["view_begin",2,1]);client._client_control(["view_world",2,1]);client._client_control(["view_domain",2,3,wanted]);client._client_control(["view_end",2])
	client._check_view()
	check(not client._view_ready and client.admitted==0 and client.refused.is_empty(),"downloaded old geometry remains pending until its real domain projection catches up")
	geometry.digest=wanted;client._check_view()
	check(not client._view_ready and client.admitted==0,"scene geometry alone cannot bypass the stream's applied-world acknowledgment")
	history.applied=1;replay.applied=0;client._check_view()
	check(not client._view_ready and client.admitted==0,"stream delivery alone cannot bypass actual world publication")
	replay.applied=1;client._check_view()
	check(client._view_ready and client.sent[-1][1]==["view_ready",2] and client.admitted==0,"installed domain geometry acknowledges its exact view before actor admission")
	client._client_control(["active",nonce])
	check(client.mode=="joined" and client.admitted==1 and not client._local_actor_pending,"local actor is created once after authoritative catch-up activation")
	var prepared:=Service.new();prepared._server=true;prepared.mode="hosting"
	prepared._leases[1002]={"peer":2,"entity":2,"generation":1,"state":"admitting","expires":123}
	prepared._peers[2]={"principal":1002,"state":"admitting","nonce":nonce,"families":[],"expires":123}
	prepared._server_control(2,["ready",nonce,[]])
	check(prepared.admitted==1 and prepared._peers[2].state=="active" and prepared.sent[0][1][0]=="active","existing exact prepared-checkpoint mode retains its original admission path")
	var cache_host:=Service.new();cache_host._server=true;cache_host.mode="hosting"
	var checkpoint:=Checkpoint.new()
	cache_host._peers[2]={"principal":1003,"state":"world_bootstrap","nonce":nonce,"expires":123}
	cache_host._leases[1003]={"state":"admitting","expires":123}
	cache_host._world_joins[2]={"flow":checkpoint}
	cache_host._server_control(2,["world_cached","wrong",checkpoint.digest])
	check(cache_host._peers[2].state=="world_bootstrap" and cache_host._peers[2].expires==123,"foreign cache nonce cannot change a phase or its deadline")
	cache_host._server_control(2,["world_cached",nonce,"foreign root".sha256_buffer()])
	check(cache_host._peers[2].state=="world_bootstrap" and cache_host._peers[2].expires==123,"foreign cached generation cannot extend world admission")
	cache_host._server_control(2,["world_cached",nonce,checkpoint.digest])
	var scene_deadline:int=cache_host._peers[2].expires
	check(cache_host._peers[2].state=="world_preparing" and scene_deadline>Time.get_ticks_msec() and cache_host._leases[1003].expires==scene_deadline and cache_host.admitted==0,"one verified cache handoff begins bounded scene preparation without creating an actor")
	cache_host._server_control(2,["world_cached",nonce,checkpoint.digest])
	check(cache_host._peers[2].expires==scene_deadline and cache_host.admitted==0,"duplicate handoff cannot refresh the scene deadline or admit an actor")
	cache_host._peers[2].state="world_bootstrap"
	cache_host._server_control(2,["world_mounted",nonce,checkpoint.digest])
	check(cache_host.refused=="Invalid mounted world fence" and cache_host.admitted==0,"scene mount cannot skip the verified cache-handoff phase")
	cache_host._world_joins.clear();cache_host._peers.clear();cache_host._leases.clear()
	host._world_joins.clear();host._peers.clear();host._leases.clear();client._domains.clear();client._world_joins.clear();client._world_source=null;prepared._peers.clear();prepared._leases.clear()
	print("COOP_WORLD_CATCHUP assertions=",assertions," failures=",failures)
	quit(0 if failures==0 else 1)
