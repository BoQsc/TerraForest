# SPDX-License-Identifier: 0BSD
extends "res://tests/network_document.gd"
## The launcher exits the first authority and starts a fresh process. Both clients
## stay alive. Only the native archive and test barriers use the owned filesystem.
const Replica=preload("res://addons/addon_network_peer/document_replica.gd")
const Wire=preload("res://addons/addon_network_peer/wire.gd")
var link:RefCounted
var document:RefCounted
var commits:=0
class LostReceipt:
	extends "res://addons/addon_network_peer/network_peer.gd"
	var lose:=false
	var lost:=0
	func _receive_client(peer:int,packet:Dictionary)->void:
		if lose and packet.kind==Wire.Kind.RECEIPT and packet.sequence==1:
			lose=false;lost+=1;return
		super._receive_client(peer,packet)
func create_adapter()->RefCounted:return LostReceipt.new()
func stamp()->Dictionary:return {"hash":Replica.digest(document.capture_state()),"revision":document.revision(),"pid":OS.get_process_id()}
func both(suffix:String)->bool:return not read("writer_"+suffix).is_empty() and not read("observer_"+suffix).is_empty()
func matches(value:Dictionary)->bool:return not value.is_empty() and link.ready and link.revision==int(value.revision) and Replica.digest(document.capture_state())==value.hash
func setup()->RefCounted:
	var context:=create_context("server")
	check(context!=null,"restart fixture owns the existing native document provider")
	if context!=null:document=context.packages.entries("editor.tool")[0].value
	return context
func bind_server(context:RefCounted)->bool:
	if not context.commands.register(document.edit,document.revision,&"building"):return false
	link=Replica.new()
	return link.configure(adapter,document,document.edit,&"building",true) and adapter.attach(context.commands) and adapter.start_server(root,port)
func cleanup(context:RefCounted)->void:
	if link!=null:link.close();link=null
	document=null
	if context!=null:context.close()
func run()->void:
	adapter=create_adapter();adapter.activate()
	adapter.receipt.connect(func(id:int,result:Dictionary):responses.append({"id":id,"result":result}))
	if role=="server":await first_authority()
	elif role=="server_restarted":await fresh_authority()
	elif role in ["writer","observer"]:await persistent_client()
	else:check(false,"owned restart role is recognized")
	if adapter!=null:check(adapter.stop(),"restart role releases its own transport");adapter.deactivate();adapter=null
	await process_frame;finish()
func first_authority()->void:
	var context:=setup()
	if context==null:return
	var asset:Resource=load("res://addons/structures/prefabs/brick_cottage.tres").duplicate(true)
	asset.set_meta("restart_unknown",{"value":71,"text":"retained native metadata"})
	check(document.open_asset(1,asset,{"id":"brick_cottage"}).ok,"first authority opens the existing native prefab")
	check(bind_server(context),"first authority starts with the reflected native edit operation")
	adapter.command_applied.connect(func(_peer:int,_request:Command,_result:Dictionary):commits+=1;write("first_commit",stamp()))
	var initial:=stamp();initial.writer=adapter.grant(1);initial.observer=adapter.grant(2);initial.epoch=adapter.epoch
	write("first_ready",initial)
	check(await wait_until(func()->bool:return both("offline"),20000),"both persistent clients disconnect after the lost-response commit")
	check(await wait_until(func()->bool:return adapter._peers.is_empty()),"first authority retires both remote sessions")
	check(commits==1,"the unresolved original request mutated exactly once")
	check(document.edit(1,Vector3(20,0,20),33).ok,"authority changes the same cell after clients disconnect")
	var saved:PackedByteArray=document.capture_state();var file:=FileAccess.open(output.path_join("authority.bin"),FileAccess.WRITE)
	check(file!=null,"native restart archive opens only in the admitted scratch directory")
	if file!=null:file.store_buffer(saved);file.close()
	check(FileAccess.get_file_as_bytes(output.path_join("authority.bin"))==saved,"actual native save is complete before process exit")
	write("persisted",stamp());check(adapter.stop(),"first authority closes its socket before exiting")
	write("first_result",{"checks":checks,"failures":failures,"pid":OS.get_process_id()})
	cleanup(context)
func fresh_authority()->void:
	var context:=setup()
	if context==null:return
	var saved:=FileAccess.get_file_as_bytes(output.path_join("authority.bin"))
	check(document.restore_state(saved,2) and document.capture_state()==saved,"fresh authority process restores exact native save and unknown data")
	check(document.revision()==int(read("first_ready").revision),"fresh native revision intentionally collides with the unresolved request precondition")
	check(bind_server(context),"fresh process creates a new native dispatcher and transport")
	check(adapter.epoch!=int(read("first_ready").epoch),"fresh authority generates a distinct session epoch")
	adapter.command_applied.connect(func(_peer:int,_request:Command,_result:Dictionary):commits+=1;write("fresh_commit",stamp()))
	var ready:=stamp();ready.writer=adapter.grant(1);ready.observer=adapter.grant(2);ready.epoch=adapter.epoch
	write("restarted_ready",ready)
	check(await wait_until(func()->bool:return both("done"),20000),"both original client processes finish against the fresh authority")
	check(commits==1,"only the fresh-session intent commits after restart")
	check(document.edit(1,Vector3(21,0,20),0).ok and document.capture_state()==saved,"erasing the one fresh edit restores the exact offline archive; stale retry never overwrote its cell")
	check(document.capture_asset().get_meta("restart_unknown").value==71,"unknown native metadata survives process restart and subsequent edits")
	write("restarted_result",{"checks":checks,"failures":failures,"pid":OS.get_process_id(),"transport":adapter.stats()})
	cleanup(context)
func persistent_client()->void:
	check(await wait_until(func()->bool:return not read("first_ready").is_empty()),"persistent client observes first authority readiness")
	var initial:=read("first_ready");var context:=setup()
	if context==null or initial.is_empty():return
	check(document.new_scene(1).ok,"client owns an independent local native document")
	link=Replica.new();check(link.configure(adapter,document,document.edit,&"building",false),"client binds the ordinary native projection")
	check(adapter.start_client(root,port,initial[role]) and await wait_until(func()->bool:return matches(initial)),"first native snapshot converges over actual ENet")
	var old_epoch:int=link.authority_epoch()
	var unresolved:=Command.new(1,&"building.edit",[Vector3(20,0,20),65],link.revision)
	if role=="writer":
		adapter.lose=true
		check(link.submit(unresolved,old_epoch),"writer submits an intent with its captured authority epoch")
		check(await wait_until(func()->bool:return adapter.lost==1 and matches(read("first_commit"))),"native commit arrives while its actual receipt is deliberately lost")
		check(responses.is_empty() and not adapter._pending.is_empty(),"caller retains an unresolved original command across disconnect")
	else:check(await wait_until(func()->bool:return matches(read("first_commit"))),"observer projects the first authority's exact committed state")
	var offline:PackedByteArray=document.capture_state()
	check(adapter.stop() and document.capture_state()==offline and not link.ready,"disconnect preserves local native data and clears ready state")
	write(role+"_offline",{"pid":OS.get_process_id()})
	check(await wait_until(func()->bool:return not read("restarted_ready").is_empty(),20000),"same client process waits for a new authority process")
	var fresh:=read("restarted_ready")
	check(int(fresh.pid)!=int(initial.pid) and int(fresh.epoch)!=old_epoch,"authority process identity and epoch both change")
	check(adapter.start_client(root,port,fresh[role]) and await wait_until(func()->bool:return matches(fresh)),"fresh admission and snapshot restore exact current authoritative bytes")
	check(adapter.last_request==0 and link.revision==unresolved.expected_revision,"fresh actor stream and colliding native revision cannot identify an old intent")
	var before:PackedByteArray=document.capture_state();var sent:int=adapter.stats().sent_bytes
	check(not link.submit(unresolved,old_epoch) and not adapter.submit(unresolved,old_epoch),"both public submission boundaries refuse an intent from the earlier authority")
	check(document.capture_state()==before and adapter.stats().sent_bytes==sent,"refused stale intent never enters ENet or changes the valid native document")
	write(role+"_stale_refused",{"pid":OS.get_process_id()})
	if role=="writer":
		check(await wait_until(func()->bool:return both("stale_refused")),"both persistent clients reject their earlier-session intents")
		responses.clear();var current_epoch:int=link.authority_epoch()
		check(link.submit(Command.new(1,&"building.edit",[Vector3(21,0,20),1],link.revision),current_epoch),"new intent captures the new authority epoch")
		check(await wait_until(func()->bool:return not responses.is_empty()) and responses[0].result.ok,"fresh ordered command receives its real native receipt")
	check(await wait_until(func()->bool:return matches(read("fresh_commit"))),"both native replicas converge after a fresh-session edit")
	write(role+"_done",{"checks":checks,"failures":failures,"pid":OS.get_process_id(),"transport":adapter.stats(),"replica":link.stats()})
	cleanup(context)
