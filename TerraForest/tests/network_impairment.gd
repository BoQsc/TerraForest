# SPDX-License-Identifier: 0BSD
extends "res://tests/network_document.gd"
## Faults surround real ENet delivery; production wire, dispatcher, replica and
## native document stay unchanged. The only test queue is bounded and drained.
const Replica=preload("res://addons/addon_network_peer/document_replica.gd")
const Wire=preload("res://addons/addon_network_peer/wire.gd")
var link:RefCounted
var document:RefCounted
var commits:=0
class Impaired:
	extends "res://addons/addon_network_peer/network_peer.gd"
	var dropped_commands:=0
	var dropped_receipts:=0
	var delayed:=0
	var duplicated:=0
	var queue_peak:=0
	var queued_bytes:=0
	var bytes_peak:=0
	var oldest_msec:=0
	var waiting:Array=[]
	var order:Array[String]=[]
	func _send(peer:int,bytes:PackedByteArray)->bool:
		var packet:=Wire.unframe(bytes)
		if not packet.ok:return super._send(peer,bytes)
		if not _server and packet.kind==Wire.Kind.COMMAND and packet.sequence==1 and dropped_commands==0:
			dropped_commands=1;return true
		if _server and packet.kind==Wire.Kind.RECEIPT and packet.sequence==2 and dropped_receipts==0:
			dropped_receipts=1;return true
		if _server and packet.kind==Wire.Kind.CHANGE:
			if waiting.size()>=32 or queued_bytes+bytes.size()>128*1024:return false
			waiting.append({"peer":peer,"bytes":bytes.duplicate(),"created":Time.get_ticks_msec()})
			queued_bytes+=bytes.size();delayed+=1;queue_peak=maxi(queue_peak,waiting.size());bytes_peak=maxi(bytes_peak,queued_bytes);return true
		return super._send(peer,bytes)
	func poll()->void:
		super.poll()
		while not waiting.is_empty() and Time.get_ticks_msec()-int(waiting[0].created)>=80:
			var item:Dictionary=waiting.pop_front();queued_bytes-=item.bytes.size()
			oldest_msec=maxi(oldest_msec,Time.get_ticks_msec()-int(item.created))
			super._send(item.peer,item.bytes);super._send(item.peer,item.bytes);duplicated+=1
	func _receive_client(peer:int,packet:Dictionary)->void:
		if packet.kind==Wire.Kind.RECEIPT:order.append("receipt:"+str(packet.sequence))
		elif packet.kind==Wire.Kind.CHANGE:
			var value:=Wire.decode_value(packet.body)
			if value.ok:order.append("change:"+str(value.value[1]))
		super._receive_client(peer,packet)
	func faults()->Dictionary:return {"dropped_commands":dropped_commands,"dropped_receipts":dropped_receipts,"delayed":delayed,"duplicated":duplicated,"queue_peak":queue_peak,"bytes_peak":bytes_peak,"oldest_msec":oldest_msec,"remaining":waiting.size()}
func create_adapter()->RefCounted:return Impaired.new()
func stamp()->Dictionary:return {"hash":Replica.digest(document.capture_state()),"revision":document.revision()}
func both(suffix:String)->bool:return not read("writer_"+suffix).is_empty() and not read("observer_"+suffix).is_empty()
func matches(value:Dictionary)->bool:return not value.is_empty() and link.ready and link.revision==int(value.revision) and Replica.digest(document.capture_state())==value.hash
func run_server()->void:
	var context:=create_context("server")
	check(context!=null,"impaired transport uses the unchanged native authoring owner")
	if context==null:return
	document=context.packages.entries("editor.tool")[0].value
	check(document.open_asset(1,load("res://addons/structures/prefabs/brick_cottage.tres"),{"id":"brick_cottage"}).ok,"existing native prefab supplies the impairment fixture")
	var before:PackedByteArray=document.capture_state()
	check(context.commands.register(document.edit,document.revision,&"building"),"impaired delivery still resolves the actual reflected native callable")
	link=Replica.new();check(link.configure(adapter,document,document.edit,&"building",true) and adapter.attach(context.commands) and adapter.start_server(root,port),"bounded authority and replica start on actual ENet")
	adapter.command_applied.connect(func(_peer:int,request:Command,_result:Dictionary):commits+=1;write("host"+str(request.request_id),stamp()))
	var initial:=stamp();initial.writer=adapter.grant(1);initial.observer=adapter.grant(2);write("ready",initial)
	check(await wait_until(func()->bool:return both("done"),30000),"both real clients finish under controlled loss/delay/duplication/reordering")
	check(commits==3 and link.stats().changes_sent==6,"lost and duplicated deliveries cause only three intended native mutations")
	check(adapter.dropped_receipts==1 and adapter.delayed==6 and adapter.duplicated==6,"one actual receipt is lost and all six real changes are delayed and duplicated")
	check(adapter.queue_peak<=2 and adapter.bytes_peak<=8192 and adapter.oldest_msec<Adapter.TIMEOUT_MSEC and adapter.waiting.is_empty(),"declared fault queue remains bounded, timely and fully drained")
	for x in [20,21,22]:check(document.edit(1,Vector3(x,0,20),0).ok,"authority can erase committed test cell "+str(x))
	check(document.capture_state()==before,"exact original native state survives the complete impaired command sequence")
	write("server_metrics",{"transport":adapter.stats(),"replica":link.stats(),"faults":adapter.faults()})
	link.close();link=null;document=null;context.close()
func run_client()->void:
	check(await wait_until(func()->bool:return not read("ready").is_empty()),"impaired client observes authority readiness")
	var initial:=read("ready");var context:=create_context("server")
	if context==null or initial.is_empty():check(false,"native impaired client is available");return
	document=context.packages.entries("editor.tool")[0].value;check(document.new_scene(1).ok,"impaired client owns separate native state")
	link=Replica.new();check(link.configure(adapter,document,document.edit,&"building",false) and adapter.start_client(root,port,initial[role]),"client connects through the production ENet and replica paths")
	check(await wait_until(func()->bool:return matches(initial)),"complete native initial snapshot converges before controlled command faults")
	var epoch:int=link.authority_epoch();var latency:Array[int]=[]
	write(role+"_initial",{"ok":true})
	if role=="writer":
		check(await wait_until(func()->bool:return both("initial")),"both independent replicas are ready before impairment")
		var first:=Command.new(1,&"building.edit",[Vector3(20,0,20),1],link.revision);var started:=Time.get_ticks_usec()
		check(link.submit(first,epoch) and adapter.dropped_commands==1 and not adapter._pending.is_empty(),"first real command is lost while the original intent remains pending")
		await create_timer((Adapter.RETRY_MSEC+30)/1000.0).timeout
		var response:=await send(first);latency.append(Time.get_ticks_usec()-started)
		check(response.get("ok",false) and await wait_until(func()->bool:return matches(read("host1"))),"bounded retry delivers the lost command once and both changes can converge")
		responses.clear();var second:=Command.new(2,&"building.edit",[Vector3(21,0,20),33],link.revision);started=Time.get_ticks_usec()
		check(link.submit(second,epoch) and await wait_until(func()->bool:return matches(read("host2"))),"second command commits despite its lost response and delayed duplicated changes")
		check(responses.is_empty() and not adapter._pending.is_empty(),"lost receipt leaves the caller's exact original intent unresolved")
		await create_timer((Adapter.RETRY_MSEC+30)/1000.0).timeout
		response=await send(second);latency.append(Time.get_ticks_usec()-started)
		check(response.get("ok",false) and response.revision==link.revision,"receipt retry returns the original commit without a second mutation")
		started=Time.get_ticks_usec();response=await send(Command.new(3,&"building.edit",[Vector3(22,0,20),65],link.revision));latency.append(Time.get_ticks_usec()-started)
		check(response.get("ok",false),"next ordered edit succeeds after the impaired retries")
	check(await wait_until(func()->bool:return matches(read("host3"))),"all real delayed/duplicated changes converge to exact current authority state")
	check(link.stats().changes_applied==3 and link.stats().snapshots_applied==1,"duplicates do not mutate native state or force unnecessary full snapshots")
	if role=="writer":check(adapter.order.find("receipt:3")>=0 and adapter.order.find("receipt:3")<adapter.order.find("change:"+str(int(initial.revision)+3)),"real wire receipt arrives before its deliberately reordered committed change")
	write(role+"_done",{"checks":checks,"failures":failures,"transport":adapter.stats(),"replica":link.stats(),"faults":adapter.faults(),"receipt_latency_usec":latency})
	link.close();link=null;document=null;context.close()
