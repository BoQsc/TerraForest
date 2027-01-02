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
	var blocked:=""
	var admitted:=0
	var refused:=""
	func _control(peer:int,fields:Array)->bool:
		if fields[0]==blocked:return false
		sent.append([peer,fields.duplicate(true)]);return true
	func _admit_sources(_identity:int,_handle:int,_spawn:int,_local:bool,_resume:bool)->bool:admitted+=1;return true
	func _refuse(_peer:int,reason:String)->void:refused=reason
	func _abort(reason:String)->void:refused=reason
class Geometry extends RefCounted:
	var digest:="old".sha256_text()
	func collision_view()->Dictionary:return {"digest":digest}
class ReplayFence extends RefCounted:
	var applied:=1
	var waiting:=""
	func status()->Dictionary:return {"cursor":applied,"waiting":waiting}
	func quiesce()->bool:return true
	func cursor()->int:return applied
class HistoryFence extends RefCounted:
	var applied:=0
	var wakes:=0
	func status()->Dictionary:return {"cursor":applied}
	func wake_source()->void:wakes+=1

func terrain_control_pressure()->void:
	for part:String in ["view_begin","view_world","view_domain","view_end","view_ready"]:
		var host:=Service.new();host.mode="hosting";host._server=true
		var guest:=Service.new();guest.mode="joined";guest._public_metadata={"offer":{}}
		var history:=HistoryFence.new();var replay:=ReplayFence.new();var geometry:=Geometry.new()
		guest._world_source=replay;guest._world_joins[1]={"history":history}
		guest._domains[3]={"provider":geometry}
		host._world_source=ReplayFence.new();host._world_journal=ClassDB.instantiate("NativeSessionJournal")
		var key:="terrain session".sha256_buffer()
		host._world_journal.configure(key,1)
		host._world_journal.publish([{"key":"terrain","codec":"terrain","version":1,"expected":0,"revision":1,"removed":false,"payload":key}])
		host._peers[2]={"state":"active","principal":1001}
		host._domains[3]={"stamp":geometry.digest,"roles":{2:1}}
		host.blocked=part;guest.blocked=part
		host._advance_view()
		for packet:Array in host.sent:guest._client_control(packet[1])
		host.sent.clear()
		if part=="view_end":
			host._peers[2].view_report=0;host._expire()
			guest._view_report_at=0;guest._expire()
			check(host._peers[2].view_report>0 and guest._view_report_at>0 and not guest._view_ready,"a long wait records both ends without bypassing the collision update")
		if not guest._view_ready and guest._view_count<0:guest._check_view()
		check(guest.refused.is_empty() and guest.sent.is_empty(),"a full queue at "+part+" cannot abort the guest or acknowledge a partial edit")
		history.applied=1
		if not guest._view_ready and guest._view_count<0:guest._check_view()
		check(guest.sent.is_empty() and (part!="view_ready" or not guest._view_ready),"a refused "+part+" is never marked delivered")
		host.blocked="";guest.blocked=""
		host._flush_views()
		for packet:Array in host.sent:guest._client_control(packet[1])
		if not guest._view_ready and guest._view_count<0:guest._check_view()
		for packet:Array in guest.sent:host._server_control(2,packet[1])
		check(guest.refused.is_empty() and guest._view_ready and guest.view==host.view and guest.sent==[[1,["view_ready",2]]] and host._peers[2].get("await_view",-1)==0,"terrain controls recover on the same connection after "+part+" queue pressure")
		host.sent.clear();host._flush_views()
		check(host.sent.is_empty(),"no duplicate world messages after recovery at "+part)

func rapid_edits()->void:
	var host:=Service.new();host.mode="hosting";host._server=true;host._public_host=true
	var history:=HistoryFence.new();var geometry:=Geometry.new()
	host._world_joins[2]={"history":history}
	host._world_source=ReplayFence.new();host._world_journal=ClassDB.instantiate("NativeSessionJournal")
	host._world_journal.configure("edits".sha256_buffer(),1)
	host._peers[2]={"state":"active","principal":1001}
	host._domains[3]={"identity":"fixture","provider":geometry,"roles":{2:1}}
	host.blocked="view_end"
	host._domain_view_changed(3)
	check(history.wakes==1 and host._world_journal.state().sequence==1,"a new collision journal entry wakes a sleeping sender without another terrain hit")
	geometry.digest="another edit".sha256_text()
	host._domain_view_changed(3)
	host.blocked="";host._flush_views()
	var ends:=host.sent.filter(func(p:Array)->bool:return p[1][0]=="view_end")
	check(ends==[[2,["view_end",3]]] and host._peers[2].await_view==3,"a newer terrain update supersedes an unfinished older confirmation")
	host._server_control(2,["view_ready",2])
	check(host._peers[2].await_view==3,"an obsolete receipt leaves the current confirmation pending")
	host.blocked="view_world";host._advance_view();host._peers.erase(2)
	host.blocked="";host.sent.clear();host._flush_views()
	check(host.sent.is_empty(),"disconnect discards a partially queued terrain update")

func guest_wait_report()->void:
	var guest:=Service.new();guest.mode="joined";guest._public_metadata={"offer":{}}
	var replay:=ReplayFence.new();replay.applied=0;replay.waiting="terrain_collision"
	guest._world_source=replay;guest._world_joins[1]={"history":HistoryFence.new()}
	guest._client_control(["view_begin",3,0]);guest._client_control(["view_world",3,1]);guest._client_control(["view_end",3])
	guest._trace_guest_view()
	check(guest.sent.is_empty(),"a guest does not send wait reports to an older host")
	guest._world_joins[1].wait_reports=true;guest._trace_guest_view()
	check(guest.sent==[[1,["view_wait",3,"terrain_collision",0,0]]] and not guest._view_ready,"a stalled guest reports the exact owner without confirming the edit")
	var host:=Service.new();host.mode="hosting";host._server=true;host.view=3
	var row:={"state":"active","principal":1001,"await_view":3}
	host._peers[2]=row
	host._server_control(2,["view_wait",3,"unknown",0,0]);host._server_control(2,["view_wait",2,"terrain_pages",0,0])
	check(not row.has("next_wait_report"),"ignore stale and unknown guest waits")
	host._server_control(2,["view_wait",3,"terrain_collision",0,0])
	check(row.get("next_wait_report",0)>Time.get_ticks_msec() and row.await_view==3 and host.refused.is_empty(),"host logs a bounded report without releasing the collision gate")

func baseline_retry()->void:
	var guest:=Service.new();guest.mode="joined";guest.view=3
	guest._resync_pending=true;guest._view_ready=false;guest._view_received=false
	guest.blocked="resync";guest._check_view()
	check(guest._resync_pending and not guest._view_ready and guest.sent.is_empty(),"a full queue cannot discard a pending baseline request")
	guest.blocked="";guest._check_view();guest._check_view()
	check(guest.sent==[[1,["resync",3]]] and not guest._view_ready,"request a fresh baseline once without reopening the old view")
	guest._client_control(["view_begin",4,0]);guest._client_control(["view_end",4]);guest._check_view()
	check(guest._view_ready and guest.sent[-1]==[1,["view_ready",4]],"only the fresh collision view restores input after baseline loss")

func reader_retry()->void:
	var host:=Service.new();host.mode="hosting";host._server=true
	var geometry:=Geometry.new()
	host._peers[2]={"state":"active","principal":1001}
	host._leases[1001]={"state":"active","peer":2}
	host._domain_providers["fixture"]=geometry
	host._domains[3]={"identity":"fixture","provider":geometry,"stamp":geometry.digest,"roles":{}}
	host.blocked="domain_open";host._advance_view()
	check(host.sent.is_empty() and host._domain_pending[2].is_empty(),"a refused collision reader leaves no phantom grant or unusable view")
	host.blocked="";host._flush_views();host._flush_views()
	check(host.sent.map(func(row:Array)->String:return row[1][0])==["domain_open","view_begin","view_domain","view_end"] and host.sent[0][1][-1]==-1,"retry queues the read-only collision grant exactly once before its view")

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
class StartScene extends Node3D:
	var focus:Vector3
	var startup_complete:=true
	var loading_active:=false
	var world_catalog:={}
	func collision_ready(_bounds:AABB)->bool:return true

func place_admission()->void:
	# Use the actual rotated start and player bridge. A small support plane
	# isolates admission from the separate furnished-house clearance review.
	var house=preload("res://addons/addon_places/next/bracken_house/site.gd")
	var scene:=StartScene.new()
	var lot:={"origin":Vector3i(100,20,100),"rotation":1}
	scene.focus=preload("res://addons/world_runtime/introduction_spawn.gd").from_marker(lot,house.DATA.start).position
	root.add_child(scene)
	var floor_body:=StaticBody3D.new()
	var collision:=CollisionShape3D.new()
	var box:=BoxShape3D.new()
	box.size=Vector3(16,1,16)
	collision.shape=box
	floor_body.add_child(collision)
	floor_body.position=scene.focus-Vector3.UP*.52
	scene.add_child(floor_body)
	await physics_frame
	await physics_frame
	var bridge=preload("res://addons/addon_game_session/player_bridge.gd").new()
	var peer=preload("res://addons/addon_game_session/player_bridge.gd").new()
	check(peer.begin(scene,false) and not peer.admit_actor(42,2,1,false) and peer.authoritative_body(42)==null,
			"guest cannot assign another player a starting body")
	var ready:bool=bridge.begin(scene,true) and bridge.admit_actor(1,1,1,true)
	check(ready,"host starts on the rotated Place support")
	if ready:
		var host:CharacterBody3D=bridge.authoritative_body(1)
		var initial:=host.global_position
		var admitted:bool=bridge.admit_actor(42,2,1,false)
		var guest:CharacterBody3D=bridge.authoritative_body(42)
		check(admitted and initial.distance_to(scene.focus)<.01 and host.global_position==initial
				and guest.global_position.distance_to(initial)>.8,"Bracken House admits a separate guest without moving the host")
		if admitted:
			guest.global_position=initial+Vector3.RIGHT*5
			var last:=guest.global_position
			bridge.suspend_actor(42)
			check(not bridge.admit_actor(42,3,1,false) and bridge.resume_actor(42)
					and bridge.authoritative_body(42)==guest and guest.global_position==last
					and host.global_position==initial,"returning guest keeps the same body away from the initial start")
	peer.stop()
	bridge.stop()
	scene.free()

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
	terrain_control_pressure()
	guest_wait_report()
	rapid_edits()
	baseline_retry()
	reader_retry()
	await spawn_ownership()
	await place_admission()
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
