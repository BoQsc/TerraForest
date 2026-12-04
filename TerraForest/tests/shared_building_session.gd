# SPDX-License-Identifier: 0BSD
extends SceneTree
## In-memory ownership and actual localhost ENet; no saved world or captures.
const Context=preload("res://addons/tf_runtime/engine/world_context.gd")
const Scope=preload("res://addons/tf_runtime/api/package_context.gd")
const Author=preload("res://addons/tf_authoring/authoring_session.gd")
const Adapter=preload("res://addons/addon_network_peer/network_peer.gd")
const Replica=preload("res://addons/addon_network_peer/document_replica.gd")
const Shared=preload("res://addons/addon_shared_building/shared_session.gd")
const Command=preload("res://addons/tf_runtime/api/command.gd")
const Dispatch=preload("res://addons/tf_runtime/engine/command_dispatch.gd")
const AuthoringPanel=preload("res://addons/player_runtime/authoring_panel.gd")
var checks:=0
var failures:=0
var _foreign_called:=false
class TransferProbe:
	extends "res://addons/addon_network_peer/network_peer.gd"
	func send_document(_peer:int,_kind:int,_sequence:int,_body:PackedByteArray)->bool:return true
class ProviderHost:
	extends RefCounted
	signal changed(revision:int)
	var capabilities:Dictionary={}
	func entries(capability:String)->Array[Dictionary]:
		var result:Array[Dictionary]=[];result.assign(capabilities.get(capability,[]));return result
class EmptyModels:
	extends RefCounted
	var catalog:Array=[]
class StructuralOwners:
	extends RefCounted
	var blocks:Node3D
	func _init()->void:blocks=ClassDB.instantiate("NativeBlockWorld")
	func model_collections()->Dictionary:return {}
	func all_model_collections()->Dictionary:return {}
	func model(_key:String)->Node3D:return null
	func _notification(what:int)->void:
		if what==NOTIFICATION_PREDELETE and is_instance_valid(blocks):blocks.free()
class SharedMaterials:
	extends RefCounted
	var inventory:RefCounted
	func _init()->void:
		GDExtensionManager.load_extension("res://addons/player_runtime/player_runtime.gdextension")
		inventory=ClassDB.instantiate("NativePlayerInventory")
		inventory.register_item(101,1000);inventory.register_item(102,1000)
class LibraryWorld:
	extends Node
	var prefab_library=preload("res://addons/structures/prefab_library.gd").new()
	var model_tool:=EmptyModels.new()
	var structures:=StructuralOwners.new()
	var player_hud:=SharedMaterials.new()
	var published:Array[Resource]=[]
	var shutdown_requested:=false
	var previewed:Resource
	func publish_authoring_variant(asset:Resource)->void:published.append(asset)
	func authoring_sources()->Array[Dictionary]:return []
	func place_authoring_variant(asset:Resource)->Dictionary:previewed=asset;return {"ok":true}
	func construction_selection()->Dictionary:
		if not prefab_library.has_a or not prefab_library.has_b:return {"ok":false,"reason":"Mark both corners"}
		return {"ok":true,"origin":prefab_library.corner_a.min(prefab_library.corner_b),"size":(prefab_library.corner_b-prefab_library.corner_a).abs()+Vector3i.ONE}
	func construction_recipes()->Dictionary:return {}
	func construction_protections()->Array:return []
	func construction_site_ready(_bounds:AABB)->bool:return true
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures+=1
	print("PASS " if ok else "FAIL ",label)
func _initialize()->void:run.call_deferred()
func run()->void:
	var nodes:=root.get_child_count()
	var context:=Context.new("server")
	var detached_scope:=Scope.new(context.packages,"example.shared_building",1)
	var document:=Author.new()
	check(document.prepare_detached(detached_scope),"complete authoring backend can be prepared without publishing an editor")
	check(detached_scope._providers.is_empty() and detached_scope._states.is_empty() and detached_scope._subscriptions.is_empty(),"detached preparation adds no competing provider, save owner or callback registration")
	check(root.get_child_count()==nodes,"detached preparation adds no scene-tree work")
	check(not document.prepare_detached(detached_scope),"one backend cannot be prepared twice")
	check(document.new_scene(1).ok and document.complete_document(),"detached backend uses the complete native document")
	check(document.edit(1,Vector3.ZERO,33).ok,"detached backend uses the original native edit operation")
	var original:=document.capture_state()
	var local_scope:=Scope.new(context.packages,"example.local_workshop",2)
	var local:=Author.new()
	check(local.prepare(local_scope),"ordinary authoring preparation remains available")
	check(local_scope._providers.size()==1 and local_scope._states.size()==1,"ordinary preparation still publishes exactly one editor and state owner")
	var network_scope:=Scope.new(context.packages,"example.network_peer",3)
	var adapter:=Adapter.new()
	check(adapter.prepare(network_scope) and adapter.activate(),"actual optional transport activates")
	check(adapter._socket==null and adapter._pump==null and root.get_child_count()==nodes,"activation remains idle without sockets, nodes or recurring polling")
	var first_owner:=RefCounted.new()
	var competitor:=RefCounted.new()
	var unopened:=Adapter.new()
	check(unopened.acquire_document(first_owner) and not unopened.acquire_document(competitor),"receiver composition owns its lease before socket activation")
	check(unopened.release_document(first_owner),"a pre-activation lease releases without opening a socket")
	check(adapter.acquire_document(first_owner) and adapter.acquire_document(first_owner),"a replication owner acquires its transport idempotently")
	check(not adapter.acquire_document(competitor),"a competing replication owner is refused")
	check(not adapter.release_document(competitor),"a foreign owner cannot release the lease")
	check(adapter.stop() and not adapter.acquire_document(competitor),"stopping the connection cannot admit a second still-connected receiver")
	check(adapter.release_document(first_owner),"the actual receiver releases its lease")
	check(adapter.acquire_document(first_owner),"the released transport can be acquired again")
	first_owner=null
	check(adapter.acquire_document(competitor),"a destroyed owner cannot strand its weak lease")
	check(adapter.release_document(competitor),"replacement receiver releases normally")
	var first:=Replica.new()
	var second:=Replica.new()
	check(first.configure(adapter,document,document.edit,&"shared_building_test",true),"the original M04 replica uses the actual transport lease")
	check(not second.configure(adapter,document,document.edit,&"shared_building_test",true),"two original replica receivers cannot share one transport")
	first.close()
	check(second.configure(adapter,document,document.edit,&"shared_building_test",true),"closing the original replica releases ownership for its replacement")
	second.close()
	var probe:=TransferProbe.new();probe.epoch=7
	var queued:=Replica.new()
	check(queued.configure(probe,document,document.edit,&"shared_building_test",true),"bounded transfer queue fixture uses the actual replica")
	queued._start(11);queued._start(12)
	queued._outgoing[11].queue.append({"test":true})
	check(queued._outgoing[12].queue.is_empty(),"each peer owns an independent pending transfer queue")
	queued._outgoing[11].queue.clear();queued.close()
	check(document.capture_state()==original,"transport ownership changes do not mutate authored data")
	adapter.deactivate()
	local.deactivate();document.deactivate()
	network_scope._revoke();local_scope._revoke();detached_scope._revoke()
	context.close()
	await process_frame
	check(root.get_child_count()==nodes,"ownership cleanup leaves no recurring scene-tree work")
	await sessions()
	await provider_ui()
	print("SHARED_BUILDING_SESSION checks=",checks," failures=",failures)
	quit(int(failures>0))

func unrelated_world_command(_actor:int)->Dictionary:
	_foreign_called=true;return {"ok":true,"changed":false}

func session_fixture()->Dictionary:
	var context:=Context.new("server")
	for path:String in ["tf_runtime","addon_network_peer"]:
		check(context.packages.stage("res://addons/"+path+"/module.json",true).ok,"real package stages for shared session: "+path)
	if not context.packages.activate("example.network_peer").ok:
		check(false,"real transport dependency activates");context.close();return {}
	var scope:=Scope.new(context.packages,"example.shared_building",9)
	var session:=Shared.new()
	if not session.prepare(scope) or not session.activate():
		check(false,"shared session prepares and activates");scope._revoke();context.close();return {}
	return {"context":context,"scope":scope,"session":session,"adapter":context.packages.entries("transport.adapter")[0].value}
func sessions()->void:
	var nodes:=root.get_child_count()
	var server:=session_fixture();var client:=session_fixture();var observer:=session_fixture()
	if server.is_empty() or client.is_empty() or observer.is_empty():return
	check(root.get_child_count()==nodes,"three active composition providers remain idle until explicit start")
	check(server.scope._states.size()==1 and server.scope._providers.size()==4 and server.scope._states[0]==server.session and server.scope._providers["session.domain:example.shared_building"].value==server.session,"composition registers one aggregate save owner, session, prefab catalog, construction authority and discoverable logical domain")
	var authority:RefCounted=server.session.authoritative_document()
	check(authority.new_scene(1).ok and authority.edit(1,Vector3.ZERO,33).ok,"host session retains a real detached authored document")
	var authored:PackedByteArray=authority.capture_state()
	var client_owned:PackedByteArray=client.session.capture_state()
	var previous:RefCounted=server.adapter.current_dispatcher()
	check(previous.register(unrelated_world_command,func()->int:return 0,&"world_test"),"fixture exposes a real unrelated world callable before transport composition")
	var socket:=PacketPeerUDP.new()
	check(socket.bind(0,"127.0.0.1")==OK,"session fixture selects an unused local port")
	var port:int=socket.get_local_port();socket.close()
	check(server.session.host(root,port).ok,"composition starts the actual ENet authority explicitly")
	check(server.adapter.current_dispatcher()!=previous,"shared authority uses its own dispatcher instead of exposing unrelated world commands")
	var builder:Dictionary=server.session.grant_builder()
	var viewer:Dictionary=server.session.grant_builder()
	check(builder.ok and viewer.ok and builder.actor!=viewer.actor,"host assigns two distinct one-use builder identities")
	check(not server.session.grant_builder().ok,"a third remote admission is bounded out")
	check(client.session.join(root,port,builder.token).ok and observer.session.join(root,port,viewer.token).ok,"two composition clients join through actual localhost ENet")
	var deadline:=Time.get_ticks_msec()+5000
	while (client.adapter.actor==0 or observer.adapter.actor==0) and Time.get_ticks_msec()<deadline:await process_frame
	check(client.adapter.actor==builder.actor and observer.adapter.actor==viewer.actor,"only the authority assigns the connected actor identities")
	deadline=Time.get_ticks_msec()+5000
	while (not client.session.replication().ready or not observer.session.replication().ready) and Time.get_ticks_msec()<deadline:await process_frame
	check(client.session.replication().ready and observer.session.replication().ready and client.session.projected_document().capture_state()==authored and observer.session.projected_document().capture_state()==authored,"two actual sockets receive the same complete native snapshot before authoring becomes available")
	var compound:=PackedInt32Array();compound.resize(1000*4)
	for i:int in 1000:compound[i*4]=i;compound[i*4+1]=20;compound[i*4+2]=0;compound[i*4+3]=1
	check(authority.apply_compound(1,compound,[]).ok,"host commits one native compound edit larger than a command packet")
	var committed:PackedByteArray=authority.capture_state()
	deadline=Time.get_ticks_msec()+5000
	while (client.session.projected_document().capture_state()!=committed or observer.session.projected_document().capture_state()!=committed) and Time.get_ticks_msec()<deadline:await process_frame
	check(client.session.projected_document().capture_state()==committed and observer.session.projected_document().capture_state()==committed and server.session.replication().stats().changes_sent>=2 and server.session.replication().stats().snapshots_sent==2,"chunked native changes converge on both peers without replay or a replacement full snapshot")
	check(authority.undo(1).ok,"host reverses the compound edit through its original native journal")
	deadline=Time.get_ticks_msec()+5000
	while (client.session.projected_document().capture_state()!=authored or observer.session.projected_document().capture_state()!=authored) and Time.get_ticks_msec()<deadline:await process_frame
	check(client.session.projected_document().capture_state()==authored and observer.session.projected_document().capture_state()==authored and client.session.projected_document().history_stats().redo_steps==authority.history_stats().redo_steps,"committed undo converges with authority history availability")
	var receipts:Array=[]
	client.adapter.receipt.connect(func(_id:int,result:Dictionary):receipts.append(result))
	check(client.adapter.submit(Command.new(1,Dispatch.operation_for(unrelated_world_command,&"world_test"),[],0),client.adapter.epoch),"admitted peer can send an actual reflected command envelope")
	deadline=Time.get_ticks_msec()+5000
	while receipts.is_empty() and Time.get_ticks_msec()<deadline:await process_frame
	check(not receipts.is_empty() and not receipts[0].ok and not _foreign_called,"shared transport cannot invoke unrelated registered world methods")
	var old_generation:int=server.session.writer_generation
	var grant:Dictionary=server.session.transfer_writer(builder.actor)
	check(grant.ok and server.session.can_write(builder.actor,grant.generation),"host explicitly transfers the single writer grant")
	check(not server.session.can_write(1,grant.generation) and not server.session.can_write(viewer.actor,grant.generation),"host and observer cannot compete for a granted writer")
	check(not server.session.can_write(builder.actor,old_generation),"an earlier writer generation cannot authorize a new operation")
	check(not client.session.grant_builder().ok and not client.session.transfer_writer(1).ok,"a client cannot grant peers or transfer authority")
	deadline=Time.get_ticks_msec()+5000
	while (not client.session.replication().ready or client.session.writer_actor!=builder.actor) and Time.get_ticks_msec()<deadline:await process_frame
	var completed:Array=[]
	client.session.completed.connect(func(operation:StringName,result:Dictionary):completed.append({"operation":operation,"result":result}))
	var expected:int=client.session.projected_document().revision()
	var stamp:Array=[client.adapter.epoch,client.session.writer_generation,client.session._remote_content_generation]
	var retry:=Command.new(client.adapter.last_request+1,Dispatch.operation_for(client.session.edit,&"example.shared_building"),[Vector3(10,0,0),97,stamp],expected)
	var accepted:Dictionary=client.session.request(client.session.edit,[Vector3(10,0,0),97])
	check(accepted.ok and accepted.get("pending",false) and authority.capture_state()==authored,"remote writer submits a reflected intent without optimistic local or authority mutation")
	deadline=Time.get_ticks_msec()+5000
	while completed.is_empty() and Time.get_ticks_msec()<deadline:await process_frame
	check(not completed.is_empty() and completed[0].result.ok and authority.document.get_cell(Vector3i(10,0,0))==97 and client.session.projected_document().capture_state()==authority.capture_state(),"remote edit completes only after the native committed projection catches up with its receipt")
	var after_remote:PackedByteArray=authority.capture_state();var after_revision:int=authority.revision()
	var before_receipts:=receipts.size()
	check(client.adapter.submit(retry,client.adapter.epoch),"an exact retained remote intent can be retried through the actual wire")
	deadline=Time.get_ticks_msec()+5000
	while receipts.size()==before_receipts and Time.get_ticks_msec()<deadline:await process_frame
	check(receipts.size()>before_receipts and receipts[-1].ok and authority.revision()==after_revision and authority.capture_state()==after_remote,"duplicate remote intent returns its receipt without another native edit or history step")
	check(not server.session.request(server.session.edit,[Vector3(11,0,0),1]).ok and authority.capture_state()==after_remote,"local host UI cannot impersonate the granted remote writer")
	completed.clear();accepted=client.session.request(client.session.undo,[])
	deadline=Time.get_ticks_msec()+5000
	while completed.is_empty() and Time.get_ticks_msec()<deadline:await process_frame
	check(accepted.ok and not completed.is_empty() and completed[0].result.ok and authority.capture_state()==authored and client.session.projected_document().capture_state()==authored,"remote undo is authorized on the host and replicated as committed native data")
	await workspace_controls(server,client,authored)
	await publication_controls(server,client,observer,authored)
	var projection:RefCounted=client.session.projected_document()
	check(projection!=null and projection!=client.session.authoritative_document(),"client projection has a separate native backend")
	check(not projection.new_scene(1).ok and not projection.edit(1,Vector3(2,0,0),33).ok and projection.capture_state()==authored,"received projection refuses local mutation while retaining committed native state")
	check(client.scope._states.size()==1 and client.scope._states[0].capture_state()==client_owned,"projected data never replaces the client's registered authoring state")
	check(client.session.leave(),"client releases its own connection and projection")
	deadline=Time.get_ticks_msec()+5000
	while server.session.writer_actor!=1 and Time.get_ticks_msec()<deadline:await process_frame
	check(server.session.writer_actor==1,"disconnection returns the writer grant to the host")
	check(observer.session.leave() and server.session.leave(),"all session roles leave through the same owned cleanup")
	check(server.adapter.current_dispatcher()==previous,"leaving restores the transport's original world dispatcher")
	check(authority.capture_state()==authored,"admission and leaving preserve the exact authored document")
	for fixture:Dictionary in [server,client,observer]:
		fixture.session.deactivate();fixture.scope._revoke();fixture.context.close()
		if fixture.has("site_node") and is_instance_valid(fixture.site_node):fixture.site_node.free()
	await process_frame
	check(root.get_child_count()==nodes,"session cleanup removes every owned polling node")

func publication_controls(server:Dictionary,client:Dictionary,observer:Dictionary,authored:PackedByteArray)->void:
	var scenes:Array[Node]=[]
	for fixture:Dictionary in [server,client,observer]:
		var scene:=LibraryWorld.new();scene.prefab_library.directory="user://tests/shared_session_library_"+str(scene.get_instance_id())
		check(fixture.context.bind_scene(scene),"publication fixture binds the actual host library seam")
		root.add_child(scene.structures.blocks)
		scenes.append(scene)
	var workspace:Control=client.session.create_workspace();root.add_child(workspace)
	var authority:RefCounted=server.session.authoritative_document()
	var before:int=server.session.revision()
	workspace.variant_name.text="Shared shoreline workshop"
	check(not workspace.save_variant() and not workspace._pending_operation.is_empty(),"ordinary Save variant submits an immutable remote publication intent")
	var deadline:=Time.get_ticks_msec()+5000
	while (not workspace._pending_operation.is_empty() or observer.session.replication().revision<=before) and Time.get_ticks_msec()<deadline:await process_frame
	var asset:Resource=workspace.last_saved
	check(asset!=null and not workspace.place_button.disabled and asset.resource_name=="Shared shoreline workshop","Save variant resolves the committed stable identity through the received catalog before enabling Place")
	check(scenes[0].prefab_library.assets.size()==1 and scenes[0].published.size()==1,"only the authority writes and publishes one verified personal-library asset")
	check(scenes[1].prefab_library.assets.is_empty() and scenes[2].prefab_library.assets.is_empty() and not DirAccess.dir_exists_absolute(scenes[1].prefab_library.directory),"received variants never create or change a client personal library")
	if asset!=null:
		var identity:String=asset.get_meta("tf_variant_id")
		var fingerprint:String=Shared.Definitions.inspect(asset,{}).fingerprint
		check(server.session.resolve_variant(identity,fingerprint)!=null and observer.session.resolve_variant(identity,fingerprint)!=null,"host builder and observer resolve identical immutable native definitions")
		check(server.session.source_record("variant."+identity)==client.session.source_record("variant."+identity),"a received variant reopens through the same stable source fingerprint admission")
		var packet:PackedByteArray=server.session.capture_projection(authority,server.session._variants)
		check(not packet.is_empty() and packet.size()<=1048576 and client.session.prepare_projection(packet).variants.size()==1,"one bounded native archive contains the document and published definition")
		var invalid:PackedByteArray=packet.duplicate();invalid[invalid.size()-1]^=1
		check(client.session.prepare_projection(invalid).is_empty() and client.session.resolve_variant(identity,fingerprint)==asset,"corrupt aggregate refuses without replacing the prior received catalog")
	check(authority.capture_state()==authored and workspace.session.capture_state()==authored and server.session.revision()==before+1 and not workspace.session.dirty(),"publication has its own authority revision while preserving document geometry and native history")
	workspace.place_variant()
	check(client.context.scene.previewed==asset and server.context.scene.structures.blocks.stats().cells==0,"ordinary workspace Place opens local Construction preview without optimistic paid construction")
	if asset!=null:await remote_placement(server,client,observer,asset)
	var replies:Array=[];client.session.completed.connect(func(_operation:StringName,result:Dictionary):replies.append(result))
	client.session.request(client.session.edit,[Vector3(19,0,0),33]);deadline=Time.get_ticks_msec()+5000
	while replies.is_empty() and Time.get_ticks_msec()<deadline:await process_frame
	check(not replies.is_empty() and replies[-1].ok and authority.document.get_cell(Vector3i(19,0,0))==33,"authoritative editing continues after a non-document publication revision")
	replies.clear();client.session.request(client.session.undo,[]);deadline=Time.get_ticks_msec()+5000
	while replies.is_empty() and Time.get_ticks_msec()<deadline:await process_frame
	check(not replies.is_empty() and replies[-1].ok and authority.capture_state()==authored and workspace.session.capture_state()==authored,"native undo remains exact after the session and document revisions diverge")
	workspace.free()
	for scene:Node in scenes:scene.free()

func remote_placement(server:Dictionary,client:Dictionary,observer:Dictionary,asset:Resource)->void:
	GDExtensionManager.load_extension("res://addons/player_runtime/player_runtime.gdextension")
	var node:Node3D=server.context.scene.structures.blocks
	var inventory:RefCounted=server.context.scene.player_hud.inventory
	inventory.grant(101,20,0);inventory.grant(102,20,1)
	var panel:Control=server.session.create_panel();root.add_child(panel)
	var grant:Button=panel.find_child("GrantSite",true,false);grant.pressed.emit()
	check(not server.session._placement.configured(),"ordinary grant control requires an explicit Construction selection")
	server.context.scene.prefab_library.corner_a=Vector3i.ZERO;server.context.scene.prefab_library.corner_b=Vector3i.ONE*15
	server.context.scene.prefab_library.has_a=true;server.context.scene.prefab_library.has_b=true;grant.pressed.emit()
	check(server.session._placement.configured() and server.session._placement._inventory==inventory,"ordinary grant control binds the selected resident site and actual host materials")
	var save_plan:Dictionary=server.context.saves.prepare_activation([server.scope])
	check(save_plan.ok and server.context.saves.commit_activation(save_plan),"existing SaveStore admits the actual aggregate shared-state provider")
	var saves:Array=[];node.changed.connect(func():saves.append(server.context.saves.capture()))
	var observations:Array=[]
	for fixture:Dictionary in [client,observer]:
		var peer:RefCounted=fixture.session
		var local_inventory:RefCounted=fixture.context.scene.player_hud.inventory
		var personal:PackedByteArray=local_inventory.capture_storage_snapshot()
		fixture.context.scene.structures.blocks.changed.connect(func():observations.append(peer.projected_document().capture_state()==server.session.authoritative_document().capture_state() and peer.projected_document().revision()==server.session.revision() and local_inventory.capture_storage_snapshot()==personal))
	var identity:String=asset.get_meta("tf_variant_id");var fingerprint:String=Shared.Definitions.inspect(asset,{}).fingerprint
	var replies:Array=[];client.session.completed.connect(func(_operation:StringName,result:Dictionary):replies.append(result))
	var deadline:=Time.get_ticks_msec()+5000
	while (not client.session.replication().ready or client.session.replication().revision!=server.session.revision()) and Time.get_ticks_msec()<deadline:await process_frame
	check(client.session.resolve_variant(identity,fingerprint)==asset,"metadata/site snapshots retain unchanged variant Resource identity for existing workspace and Construction references")
	var request:Dictionary=client.session.request(client.session.place,[identity,fingerprint,Vector3i.ONE,0,"9".repeat(32)])
	check(request.get("pending",false) and node.stats().cells==0,"remote placement goes through the actual reflected transport without an optimistic local placement")
	deadline=Time.get_ticks_msec()+5000
	while (replies.is_empty() or server.session._placement.busy() or observer.session.replication().revision!=server.session.revision() or client.session.replication().revision!=server.session.revision()) and Time.get_ticks_msec()<deadline:await process_frame
	var outcome:Dictionary=replies[-1] if not replies.is_empty() else {}
	check(outcome.get("ok",false) and outcome.get("ticket") is String and node.stats().cells==asset.get_cell_count() and inventory.snapshot().slots[1].count==19,"host alone advances the real remote ticket and pays its native recipe exactly once")
	check(saves.size()==1 and saves[0].sections.is_empty() and not server.context.saves.capture().sections.is_empty(),"reentrant whole SaveStore capture refuses during publication and succeeds with the complete terminal checkpoint afterwards")
	if outcome.get("ticket") is String:
		var ticket:String=outcome.ticket
		check(client.session._remote_placement.outcomes.get(ticket,{}).get("status")=="placed" and observer.session._remote_placement.outcomes.get(ticket,{}).get("status")=="placed","builder and observer receive the same committed terminal outcome and native site bytes")
		check(client.context.scene.structures.blocks.get_cell(Vector3i.ONE)==33 and observer.context.scene.structures.blocks.get_cell(Vector3i.ONE)==33 and observations==[true,true],"actual client native sites install authoritative cells and expose coherent document revisions while preserving personal inventory")
		check(client.session.materials_view().capture_storage_snapshot()==inventory.capture_storage_snapshot() and client.context.scene.player_hud.inventory.snapshot().slots[0].item==0,"received native material balance matches the host without entering personal inventory")
		var balance:Dictionary=inventory.snapshot();var placed:PackedByteArray=node.capture_snapshot()
		replies.clear();client.session.request(client.session.place,[identity,fingerprint,Vector3i.ONE,0,"9".repeat(32)])
		deadline=Time.get_ticks_msec()+5000
		while replies.is_empty() and Time.get_ticks_msec()<deadline:await process_frame
		check(not replies.is_empty() and replies[-1].ok and replies[-1].ticket==ticket and replies[-1].status=="placed" and inventory.snapshot()==balance and node.capture_snapshot()==placed,"a new wire request with the same immutable intent retrieves its terminal ticket without replaying paid construction")
		var saved:PackedByteArray=server.session.capture_state()
		var restored:=session_fixture()
		check(restored.session.restore_state(saved,1) and restored.session._placement.outcome(2,ticket).status=="placed" and restored.session._variants.size()==1,"aggregate native state restores authored document, variant, native site, inventory bytes and completed ticket into a fresh owner")
		check(restored.session.authoritative_document().capture_state()==server.session.authoritative_document().capture_state(),"restored authority keeps the exact native document bytes while opening a fresh local history")
		restored.session.deactivate();restored.scope._revoke();restored.context.close()
	server["site_node"]=node
	panel.free()

func workspace_controls(server:Dictionary,client:Dictionary,authored:PackedByteArray)->void:
	var authority:RefCounted=server.session.authoritative_document()
	var workspace:Control=client.session.create_workspace();var host_view:Control=server.session.create_workspace()
	root.add_child(workspace);root.add_child(host_view)
	check(workspace.get_script()==Author.Workspace and host_view.get_script()==Author.Workspace,"host and client use the full original workspace script rather than a second editor")
	host_view.coordinates[0].value=99;host_view.apply()
	check(authority.document.get_cell(Vector3i(99,0,0))==0 and host_view.feedback.text!="Done","ordinary host workspace cannot impersonate the remote writer")
	workspace.coordinates[0].value=12;workspace.coordinates[1].value=0;workspace.coordinates[2].value=0
	workspace.shape.select(0);workspace.material_picker.select(0);workspace.apply()
	var closed:Array=[]
	check(not workspace._pending_operation.is_empty() and workspace.feedback.text=="Waiting for host" and authority.document.get_cell(Vector3i(12,0,0))==0,"ordinary client Apply shows pending and preserves the prior native view")
	check(not workspace.request_close(func():closed.append(true)) and closed.is_empty(),"workspace cannot close or claim completion while its host intent is pending")
	var deadline:=Time.get_ticks_msec()+5000
	while not workspace._pending_operation.is_empty() and Time.get_ticks_msec()<deadline:await process_frame
	check(authority.document.get_cell(Vector3i(12,0,0))==1 and workspace.preview.capture_snapshot()==workspace.session.capture_preview(),"client Apply completes with the host's exact native preview")
	check(workspace.session.dirty()==authority.dirty() and workspace.session.dirty(),"received workspace exposes the actual authority draft status")
	for field:SpinBox in workspace.size_fields:field.value=1
	var sent:int=client.adapter.stats().sent_bytes;workspace.select_range()
	check(workspace.session.selected_parts().cells==AABB(Vector3(12,0,0),Vector3.ONE) and client.adapter.stats().sent_bytes==sent,"selection remains local without sending a mutation or assuming a writer identity")
	workspace.offset_fields[0].value=1;workspace.offset_fields[1].value=0;workspace.offset_fields[2].value=0;workspace.turns.value=0
	workspace.transform_parts(false,false)
	deadline=Time.get_ticks_msec()+5000
	while not workspace._pending_operation.is_empty() and Time.get_ticks_msec()<deadline:await process_frame
	check(authority.document.get_cell(Vector3i(12,0,0))==0 and authority.document.get_cell(Vector3i(13,0,0))==1 and workspace.preview.capture_snapshot()==workspace.session.capture_preview(),"ordinary transform binds the explicit selected cells and converges through committed native history")
	var undo:Button=workspace.find_child("Undo",true,false)
	for step:int in 2:
		undo.pressed.emit();deadline=Time.get_ticks_msec()+5000
		while not workspace._pending_operation.is_empty() and Time.get_ticks_msec()<deadline:await process_frame
	check(authority.capture_state()==authored and workspace.session.capture_state()==authored,"actual workspace Undo buttons restore both compound steps exactly")
	check(not workspace.request_close(func():closed.append(true)) and workspace._choice!=null,"shared dirty-close uses the original Save Keep Discard Cancel dialog")
	workspace._choice.get_cancel_button().pressed.emit()
	check(closed.is_empty() and authority.capture_state()==authored and workspace.session.dirty(),"Cancel leaves the shared draft and local view unchanged")
	workspace.request_close(func():closed.append(true));workspace._choice.custom_action.emit(&"keep")
	check(closed.is_empty() and not workspace._pending_operation.is_empty(),"Keep draft waits for host acknowledgement and the received draft status")
	deadline=Time.get_ticks_msec()+5000
	while closed.is_empty() and Time.get_ticks_msec()<deadline:await process_frame
	if closed!=[true] or authority.dirty() or workspace.session.dirty():
		print("WORKSPACE_KEEP_DIAGNOSTIC ",{"closed":closed,"host_dirty":authority.dirty(),"view_dirty":workspace.session.dirty(),"pending":workspace._pending_operation,"feedback":workspace.feedback.text,"ready":client.session.replication().ready,"intent":client.session._intent.get("response",{}),"epoch":client.adapter.epoch})
	check(closed==[true] and not authority.dirty() and not workspace.session.dirty() and authority.capture_state()==authored,"Keep closes only after the actual host draft is retained and both views agree")
	closed.clear();workspace.coordinates[0].value=14;workspace.apply();deadline=Time.get_ticks_msec()+5000
	while not workspace._pending_operation.is_empty() and Time.get_ticks_msec()<deadline:await process_frame
	check(authority.document.get_cell(Vector3i(14,0,0))==1 and workspace.session.dirty(),"next workspace edit creates a new shared dirty draft")
	workspace.request_close(func():closed.append(true));workspace._choice.custom_action.emit(&"discard")
	deadline=Time.get_ticks_msec()+5000
	while closed.is_empty() and Time.get_ticks_msec()<deadline:await process_frame
	check(closed==[true] and authority.capture_state()==authored and workspace.session.capture_state()==authored and not workspace.session.dirty(),"Discard waits for the host's retained draft snapshot before closing")
	workspace.free();host_view.free();await process_frame

func provider_ui()->void:
	var nodes:=root.get_child_count();var server:=session_fixture();var client:=session_fixture()
	if server.is_empty() or client.is_empty():return
	var local_scope:=Scope.new(server.context.packages,"example.ui_local",10)
	var local:=Author.new();local.prepare_detached(local_scope);local.new_scene(1);local.edit(1,Vector3(-2,0,0),33)
	var local_bytes:PackedByteArray=local.capture_state()
	var providers:=ProviderHost.new();providers.capabilities={"editor.tool":[{"id":"local","value":local}],"editor.session":[{"id":"shared","value":server.session}]}
	var panel:=AuthoringPanel.new();panel.hide();panel.bind(providers);root.add_child(panel)
	check(panel.tools.is_empty(),"closed generic panel allocates no session controls or workspace")
	panel.show();await process_frame
	check(is_instance_valid(panel.tools.local.control) and panel.tools.shared.control==null,"generic discovery adds session tab lazily without constructing an unused second editor")
	var local_view:Control=panel.tools.local.control
	panel._tabs.current_tab=1;await process_frame
	var shared:Control=panel.tools.shared.control
	check(shared!=null and shared.workspace!=null and shared.workspace.get_script()==Author.Workspace and server.adapter._pump==null,"selecting a discovered session creates the full workspace while networking stays idle")
	check(local.capture_state()==local_bytes,"opening a separate session panel preserves the existing dirty local document")
	var socket:=PacketPeerUDP.new();socket.bind(0,"127.0.0.1");var port_number:int=socket.get_local_port();socket.close()
	shared.port.value=port_number;shared.find_child("HostSession",true,false).pressed.emit()
	check(server.session.mode==server.session.Mode.HOST and server.adapter._pump!=null,"ordinary discovered Host button opens the actual transport")
	shared.find_child("GrantBuilder",true,false).pressed.emit()
	check(not shared.invitation.text.is_empty() and server.session.builders().size()==2,"ordinary invitation control creates one authority-assigned builder grant")
	shared.writer.select(1);shared.find_child("GrantWriter",true,false).pressed.emit()
	check(server.session.writer_actor==2,"ordinary writer control transfers the single authority grant")
	var peer_panel:Control=client.session.create_panel();root.add_child(peer_panel)
	var owned_before:PackedByteArray=client.session.authoritative_document().capture_state()
	peer_panel.port.value=port_number;peer_panel.token.text=shared.invitation.text;peer_panel.find_child("JoinSession",true,false).pressed.emit()
	var deadline:=Time.get_ticks_msec()+5000
	while not client.session.replication().ready and Time.get_ticks_msec()<deadline:await process_frame
	check(client.session.replication().ready and peer_panel.workspace.session==client.session.projected_document() and peer_panel.status.text.contains("Builder 2"),"ordinary Join button binds the received workspace and assigned identity")
	peer_panel.workspace.coordinates[0].value=2;peer_panel.workspace.apply();deadline=Time.get_ticks_msec()+5000
	while not peer_panel.workspace._pending_operation.is_empty() and Time.get_ticks_msec()<deadline:await process_frame
	check(server.session.authoritative_document().document.get_cell(Vector3i(2,0,0))==1,"the discovered client panel edits through the same actual workspace controls")
	peer_panel.find_child("LeaveSession",true,false).pressed.emit();await process_frame
	check(client.session.mode==client.session.Mode.IDLE and peer_panel.workspace.session==client.session.authoritative_document() and client.session.authoritative_document().capture_state()==owned_before,"ordinary Leave restores the exact separately owned local draft")
	deadline=Time.get_ticks_msec()+5000
	while server.session.writer_actor!=1 and Time.get_ticks_msec()<deadline:await process_frame
	check(server.session.grant_builder().ok and server.session.builders().size()==3 and not shared.invite_button.disabled,"ordinary invite remains available for readmission when both builder identities are allocated")
	shared.writer.select(1);shared.find_child("GrantBuilder",true,false).pressed.emit()
	peer_panel.token.text=shared.invitation.text;peer_panel.find_child("JoinSession",true,false).pressed.emit()
	deadline=Time.get_ticks_msec()+5000
	while not client.session.replication().ready and Time.get_ticks_msec()<deadline:await process_frame
	check(client.session.replication().ready and client.session.local_actor()==2 and not server.session.grant_builder().ok,"ordinary invite/Join readmits the existing builder at capacity while a new identity remains refused")
	peer_panel.find_child("LeaveSession",true,false).pressed.emit();await process_frame
	providers.capabilities["editor.session"]=[];providers.changed.emit(1);await process_frame
	check(not panel.tools.has("shared") and panel.tools.local.control==local_view and local.capture_state()==local_bytes,"live session provider removal preserves the original workspace object and dirty draft")
	peer_panel.free();panel.free();local.deactivate();local_scope._revoke()
	for fixture:Dictionary in [server,client]:fixture.session.deactivate();fixture.scope._revoke();fixture.context.close()
	await process_frame
	check(root.get_child_count()==nodes,"discovered UI and session teardown release all views and polling nodes")
