# SPDX-License-Identifier: 0BSD
extends "res://tests/network_document.gd"
## Native state and changes use real ENet; files contain barriers and hashes only.
const Replica=preload("res://addons/addon_network_peer/document_replica.gd")
const Wire=preload("res://addons/addon_network_peer/wire.gd")
var link:RefCounted
var document:RefCounted
var commits:Array=[]

class FaultAdapter:
	extends "res://addons/addon_network_peer/network_peer.gd"
	var lose_receipt:=false
	var lost_receipts:=0
	var corrupt_initial:=false
	var corrupted:Dictionary={}
	func _receive_client(peer:int,packet:Dictionary)->void:
		if lose_receipt and packet.kind==Wire.Kind.RECEIPT and packet.sequence==2:
			lose_receipt=false;lost_receipts+=1;return
		super._receive_client(peer,packet)
	func _send(peer:int,bytes:PackedByteArray)->bool:
		var packet:=Wire.unframe(bytes)
		if corrupt_initial and packet.ok and packet.kind==Wire.Kind.SNAPSHOT_CHUNK and not corrupted.has(peer):
			var body:PackedByteArray=packet.body.duplicate();body[body.size()-1]^=1
			corrupted[peer]=true
			return super._send(peer,Wire.frame(packet.kind,packet.epoch,packet.sequence,body))
		return super._send(peer,bytes)

func create_adapter()->RefCounted:return FaultAdapter.new()
func state_hash()->String:return Replica.digest(document.capture_state())
func stamp()->Dictionary:return {"hash":state_hash(),"revision":document.revision()}
func has_both(suffix:String)->bool:return not read("writer_"+suffix).is_empty() and not read("observer_"+suffix).is_empty()
func matches(value:Dictionary)->bool:return not value.is_empty() and link.ready and link.revision==int(value.revision) and state_hash()==value.hash
func run_server()->void:
	var context:=create_context("server")
	check(context!=null,"headless authority owns the existing native document provider")
	if context==null:return
	document=context.packages.entries("editor.tool")[0].value
	var asset:Resource=load("res://addons/structures/prefabs/brick_cottage.tres").duplicate(true)
	asset.set_meta("network_unknown",{"revision":71,"bytes":"preserved metadata ".repeat(1800)})
	check(document.open_asset(1,asset,{"id":"brick_cottage","title":"Original cottage"}).ok,"existing prefab and bounded unknown metadata open in the native owner")
	check(document.capture_state().size()>Wire.MAX_CHUNK_BYTES,"complete native fixture requires multiple real network chunks")
	check(context.commands.register(document.edit,document.revision,&"building"),"replication uses the actual reflected edit callable")
	link=Replica.new();check(link.configure(adapter,document,document.edit,&"building",true),"authority binds one document without duplicate edit definitions")
	check(adapter.attach(context.commands) and adapter.start_server(root,port),"authority opens its bounded localhost transport")
	adapter.corrupt_initial=true
	adapter.command_applied.connect(func(_peer:int,request:Command,result:Dictionary):
		commits.append(result.duplicate());write("host"+str(request.request_id),stamp()))
	var initial:=stamp();initial.writer=adapter.grant(1);initial.observer=adapter.grant(2);initial.operation="building.edit"
	write("ready",initial)
	check(await wait_until(func()->bool:return has_both("offline"),20000),"both clients disconnect after a committed edit with its response deliberately lost")
	check(await wait_until(func()->bool:return adapter._peers.is_empty()),"authority releases both departed identities")
	check(commits.size()==2,"lost response causes exactly two intended mutations before reconnect")
	adapter.corrupt_initial=false
	check(document.edit(1,Vector3(22,0,20),65).ok,"authority can continue editing while both clients are offline")
	var recovered:=stamp();recovered.writer=adapter.grant(1,true);recovered.observer=adapter.grant(2,true)
	write("reconnect",recovered)
	check(await wait_until(func()->bool:return has_both("done"),20000),"both clients recover and finish their ordered stream")
	check(commits.size()==3 and document.revision()==int(initial.revision)+4,"retained retry has no duplicate effect and the next request commits once")
	check(link.stats().changes_sent==6,"three ordinary edits send six small changes rather than full documents")
	check(link.stats().snapshots_sent==6 and link.stats().queue_peak<=1,"two corrupt initial transfers recover once each and reconnect sends two fresh snapshots")
	check(document.capture_asset().get_meta("network_unknown")==asset.get_meta("network_unknown"),"all network and offline edits preserve unknown native metadata")
	var saved:PackedByteArray=document.capture_state()
	check(adapter.stop() and document.capture_state()==saved,"stopping transport preserves the authority's exact native save bytes")
	check(document.edit(1,Vector3(23,0,20),1).ok and document.edit(1,Vector3(23,0,20),0).ok and document.capture_state()==saved,"local authoring works after transport removal with exact restoration")
	write("server_result",{"checks":checks,"failures":failures,"transport":adapter.stats(),"replica":link.stats()})
	link.close();link=null;document=null;context.close()

func run_client()->void:
	check(await wait_until(func()->bool:return not read("ready").is_empty()),"client observes authority readiness")
	var initial:=read("ready");var context:=create_context("server")
	if initial.is_empty() or context==null:check(false,"native client context and authority are available");return
	document=context.packages.entries("editor.tool")[0].value
	check(document.new_scene(1).ok,"client starts with an independent empty native document")
	var before:PackedByteArray=document.capture_state();var rejected:Array=[]
	link=Replica.new();check(link.configure(adapter,document,document.edit,&"building",false),"client projects the actual native operation with a separate local revision")
	link.unavailable.connect(func(reason:String):
		if reason=="snapshot_integrity":rejected.append(document.capture_state()==before))
	check(adapter.start_client(root,port,initial[role]),"client starts its separate real socket")
	check(not link.submit(Command.new(1,&"building.edit",[Vector3(20,0,20),1],int(initial.revision)),adapter.epoch),"client cannot edit before a complete validated snapshot")
	check(await wait_until(func()->bool:return matches(initial)),"multi-chunk native state converges byte-for-byte over the wire")
	check(rejected==[true] and link.stats().snapshots_applied==1,"corrupt snapshot never publishes partial state and resynchronization recovers")
	check(document.source_identity().asset=="brick_cottage" and document.capture_asset().get_meta("network_unknown").revision==71,"initial snapshot retains source identity and unknown metadata")
	write(role+"_initial",{"ok":true})
	if role=="observer":
		var refused:=await send(Command.new(1,&"building.edit",[Vector3(20,0,20),1],link.revision))
		check(not refused.get("ok",true) and refused.get("reason")=="author_unavailable","observer cannot mutate the writer's native document")
		write("observer_refused",{"ok":true})
		check(await wait_until(func()->bool:return matches(read("host1"))),"observer applies the first committed change to its native document")
		write("observer_first",{"ok":true})
		check(await wait_until(func()->bool:return matches(read("host2"))),"observer receives the second edit despite the writer losing its receipt")
	else:
		check(await wait_until(func()->bool:return not read("observer_refused").is_empty()),"writer waits for the independent competing-owner refusal")
		var accepted:=await send(Command.new(1,&"building.edit",[Vector3(20,0,20),1],link.revision))
		check(accepted.get("ok",false) and await wait_until(func()->bool:return matches(read("host1"))),"writer sees its committed edit through the same replicated native path")
		check(await wait_until(func()->bool:return not read("observer_first").is_empty()),"observer independently verifies the intermediate authority state")
		adapter.lose_receipt=true;responses.clear()
		check(link.submit(Command.new(2,&"building.edit",[Vector3(21,0,20),33],link.revision),link.authority_epoch()),"writer submits the request whose response will be lost")
		check(await wait_until(func()->bool:return adapter.lost_receipts==1 and matches(read("host2"))),"actual authority commit arrives but its response is deliberately lost")
		check(responses.is_empty() and not adapter._pending.is_empty(),"lost response leaves the original request unresolved")
	var offline:PackedByteArray=document.capture_state();var old_epoch:int=adapter.epoch
	check(adapter.stop() and not link.ready and document.capture_state()==offline,"disconnect clears transport state without erasing the client document")
	write(role+"_offline",{"ok":true})
	check(await wait_until(func()->bool:return not read("reconnect").is_empty()),"authority prepares fresh grants after offline native editing")
	var recovered:=read("reconnect")
	check(document.capture_state()==offline and adapter.start_client(root,port,recovered[role]),"reconnect begins with intact existing native data")
	check(await wait_until(func()->bool:return matches(recovered)),"reconnect replaces the replica with exact current authority state and revision")
	check(adapter.epoch==old_epoch and adapter.last_request==(2 if role=="writer" else 0),"host admission restores the retained actor request cursor")
	write(role+"_recovered",{"ok":true})
	if role=="writer":
		var duplicate:=await send(Command.new(2,&"building.edit",[Vector3(21,0,20),33],int(initial.revision)+1))
		check(duplicate.get("ok",false) and duplicate.get("revision")==int(initial.revision)+2 and matches(recovered),"retry after lost response returns the original receipt without replaying its mutation")
		check(await wait_until(func()->bool:return has_both("recovered")),"both replicas catch up before the next ordered edit")
		var accepted:=await send(Command.new(3,&"building.edit",[Vector3(20,0,20),0],link.revision))
		check(accepted.get("ok",false),"next ordered edit succeeds after reconnect and retained retry")
	check(await wait_until(func()->bool:return matches(read("host3"))),"final native bytes match authority after recovery and the next edit")
	var saved:PackedByteArray=document.capture_state()
	check(document.validate_state(saved,document.schema_version) and document.restore_state(saved,document.schema_version) and document.capture_state()==saved,"replicated native document saves and restores exactly through its existing format")
	check(link.stats().snapshots_applied==2 and link.stats().changes_applied==3,"normal edits use changes; initial sync and reconnect alone publish snapshots")
	check(adapter.stop() and document.capture_state()==saved,"final transport disable preserves exact saved native data")
	write(role+"_done",{"checks":checks,"failures":failures,"transport":adapter.stats(),"replica":link.stats()})
	link.close();link=null;document=null;context.close()
