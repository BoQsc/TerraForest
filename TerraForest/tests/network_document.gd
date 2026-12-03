# SPDX-License-Identifier: 0BSD
extends SceneTree
## Three real processes; filesystem barriers coordinate the test only.
## All actor admission, commands and receipts travel over localhost ENet.
const Context=preload("res://addons/tf_runtime/engine/world_context.gd")
const Adapter=preload("res://addons/addon_network_peer/network_peer.gd")
const Command=preload("res://addons/tf_runtime/api/command.gd")
var checks:=0
var failures:=0
var role:=""
var output:=""
var port:=0
var adapter:RefCounted
var responses:Array[Dictionary]=[]
var admission:Array=[]

func check(value:bool,message:String)->void:
	checks+=1
	if not value:failures+=1
	print("PASS " if value else "FAIL ",message)
func _initialize()->void:
	for argument:String in OS.get_cmdline_user_args():
		if argument.begins_with("--network-role="):role=argument.trim_prefix("--network-role=")
		if argument.begins_with("--network-output="):output=argument.trim_prefix("--network-output=")
		if argument.begins_with("--network-port="):port=int(argument.trim_prefix("--network-port="))
	run.call_deferred()
func write(name:String,value:Dictionary)->void:
	var path:=output.path_join(name+".json")
	var temporary:=path+".pending"
	var file:=FileAccess.open(temporary,FileAccess.WRITE)
	if file==null:check(false,"owned fixture output opens");return
	file.store_string(JSON.stringify(value));file.close()
	if DirAccess.rename_absolute(temporary,path)!=OK:check(false,"owned fixture publication completes")
func read(name:String)->Dictionary:
	var path:=output.path_join(name+".json")
	if not FileAccess.file_exists(path):return {}
	# A just-published Windows barrier can briefly be unavailable for reading.
	# Empty/unopened test barriers are not ready; malformed nonempty data still
	# reaches the parser and fails strict diagnostics as before.
	var text:=FileAccess.get_file_as_string(path)
	if text.is_empty():return {}
	var value:Variant=JSON.parse_string(text)
	return value if value is Dictionary else {}
func wait_until(condition:Callable,timeout:int=10000)->bool:
	var deadline:=Time.get_ticks_msec()+timeout
	while not condition.call() and Time.get_ticks_msec()<deadline:await create_timer(.01).timeout
	return condition.call()
func send(request:Command)->Dictionary:
	responses.clear()
	if not adapter.submit(request,adapter.epoch):check(false,"client submits bounded request");return {}
	if not await wait_until(func()->bool:return not responses.is_empty()):check(false,"command receipt arrives before deadline");return {}
	return responses[0].result
func run()->void:
	if role not in ["server","writer","observer"] or output.is_empty() or port<=1023:
		check(false,"launcher supplies bounded owned fixture parameters");finish();return
	adapter=create_adapter();adapter.activate()
	adapter.admitted.connect(func(peer:int,actor:int,last:int):admission.append([peer,actor,last]))
	adapter.receipt.connect(func(id:int,result:Dictionary):responses.append({"id":id,"result":result}))
	if role=="server":await run_server()
	else:await run_client()
	if adapter!=null:check(adapter.stop(),"adapter releases its own socket and pump while idle");adapter.deactivate();adapter=null
	await process_frame
	finish()
func create_adapter()->RefCounted:return Adapter.new()
func create_context(mode:String)->RefCounted:
	var context:=Context.new(mode)
	for path:String in ["res://addons/tf_runtime/module.json","res://addons/tf_authoring/module.json","res://addons/addon_scene_workshop/module.json"]:context.packages.stage(path,true)
	if not context.packages.activate("example.scene_workshop").ok:context.close();return null
	return context
func run_server()->void:
	var context:=Context.new("server")
	for path:String in ["res://addons/tf_runtime/module.json","res://addons/tf_authoring/module.json","res://addons/addon_scene_workshop/module.json"]:context.packages.stage(path,true)
	var activated:Dictionary=context.packages.activate("example.scene_workshop")
	check(activated.ok,"headless authority activates the existing native document provider")
	if not activated.ok:context.close();return
	var document:RefCounted=context.packages.entries("editor.tool")[0].value
	check(document.new_scene(1).ok,"authority creates a complete native building document")
	var before:PackedByteArray=document.capture_state();var revision:int=document.revision()
	var operation:StringName=context.commands.operation_for(document.edit,&"building")
	check(context.commands.register(document.edit,document.revision,&"building"),"actual edit callable supplies remote operation name and argument schema")
	check(adapter.attach(context.commands) and adapter.start_server(root,port),"authority binds localhost without a presentation scene")
	if not adapter.connected():context.close();return
	var writer:String=adapter.grant(1);var observer:String=adapter.grant(2)
	check(writer.length()==64 and observer.length()==64 and writer!=observer and adapter.grant(3).is_empty(),"host owns two distinct bounded single-use identity grants")
	var commits:Array=[]
	var during_commit:Array=[]
	adapter.command_applied.connect(func(_peer:int,event_request:Command,result:Dictionary):
		commits.append(result.duplicate());during_commit.append(adapter.stop())
		# A subscriber owns its copies, not the command receipt sent to the client.
		result.revision=999;event_request.request_id=999)
	write("ready",{"writer":writer,"observer":observer,"revision":revision,"operation":str(operation)})
	check(await wait_until(func()->bool:return not read("writer_done").is_empty() and not read("observer_done").is_empty(),20000),"both independent clients complete their real transport scenario")
	check(admission.size()==2,"exactly two remote sessions were admitted")
	check(commits.size()==2 and document.revision()==revision+2,"stale/competing/duplicate/conflicting requests produce exactly two native mutations")
	check(during_commit==[false,false],"in-flight transport publication refuses teardown until the callback completes")
	check(document.capture_state()==before,"remote add then erase restores exact original native document bytes")
	check(adapter.stop(),"transport can stop without deactivating the native provider")
	check(document.edit(1,Vector3(3,0,0),1).ok and document.edit(1,Vector3(3,0,0),0).ok and document.capture_state()==before,"local authoring remains usable with exact persistent data after transport removal")
	write("server_result",{"checks":checks,"failures":failures,"stats":adapter.stats()})
	context.close()
func run_client()->void:
	check(await wait_until(func()->bool:return not read("ready").is_empty()),"client observes authority readiness")
	var ready:=read("ready")
	if ready.is_empty():return
	check(adapter.start_client(root,port,ready[role]),"client starts its separate localhost socket")
	check(not adapter.submit(Command.new(1,StringName(ready.operation),[Vector3.ZERO,1],int(ready.revision)),adapter.epoch),"no command can be sent before host admission")
	check(await wait_until(func()->bool:return not admission.is_empty()),"client receives host identity and epoch through ENet")
	if admission.is_empty():return
	var expected_actor:=1 if role=="writer" else 2
	check(adapter.actor==expected_actor and adapter.epoch>0 and adapter.last_request==0,"identity comes from authority admission with a fresh ordered stream")
	var operation:=StringName(ready.operation);var revision:=int(ready.revision)
	if role=="observer":
		var result:=await send(Command.new(1,operation,[Vector3(1,0,0),1],revision))
		check(not result.get("ok",true) and result.get("reason")=="author_unavailable","observer cannot edit the writer's native document")
		write("observer_done",{"checks":checks,"failures":failures})
		await wait_until(func()->bool:return not read("writer_done").is_empty())
	else:
		check(await wait_until(func()->bool:return not read("observer_done").is_empty()),"writer begins after the independently observed competing-owner refusal")
		var stale:=await send(Command.new(1,operation,[Vector3(1,0,0),1],revision-1))
		check(not stale.get("ok",true) and stale.get("reason")=="stale_revision","stale command is refused by the existing authority dispatcher")
		var request:=Command.new(1,operation,[Vector3(1,0,0),1],revision)
		var accepted:=await send(request)
		check(accepted.get("ok",false) and accepted.get("revision")==revision+1,"writer edits the actual native document over the socket")
		check(await send(request)==accepted,"duplicate delivery returns its original receipt")
		var conflict:=await send(Command.new(1,operation,[Vector3(2,0,0),1],revision))
		check(not conflict.get("ok",true) and conflict.get("reason")=="conflicting_retry","changed payload cannot reuse an already committed identity")
		var erased:=await send(Command.new(2,operation,[Vector3(1,0,0),0],revision+1))
		check(erased.get("ok",false) and erased.get("revision")==revision+2,"next ordered request erases the cell through the same native operation")
		check(not adapter.submit(Command.new(3,operation,["x".repeat(4097)],revision+2),adapter.epoch),"oversized values never reach the native authority")
		write("writer_done",{"checks":checks,"failures":failures,"stats":adapter.stats()})
func finish()->void:
	print("NETWORK_DOCUMENT role=",role," checks=",checks," failures=",failures)
	quit(int(failures>0))
