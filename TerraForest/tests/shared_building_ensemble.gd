# SPDX-License-Identifier: 0BSD
extends "res://tests/network_document.gd"
## Independent processes, actual installed packages/native owners and the full
## existing workspace. Test barriers gate observations, never replace ENet data.
const WorldFixture=preload("res://tests/shared_building_world.gd")
const Furniture=preload("res://addons/structures/furniture_catalog.gd")
const Definition=preload("res://addons/tf_content/prefab_definition.gd")
var context:RefCounted
var rig:Node3D
var service:RefCounted
var replies:Array[Dictionary]=[]
var workspace:Control
var pack_source:=""
func install_pack()->bool:
	var archive:="";var digest:=""
	for argument:String in OS.get_cmdline_user_args():
		if argument.begins_with("--shared-pack="):archive=argument.trim_prefix("--shared-pack=")
		if argument.begins_with("--shared-pack-sha256="):digest=argument.trim_prefix("--shared-pack-sha256=")
	if archive.is_empty() or FileAccess.get_sha256(archive)!=digest:return false
	if not context.attach_installer(rig,output.path_join(role+"_addons"),output.path_join(role+"_staging")).ok:return false
	var request:Dictionary=context.downloads.install_zip(archive,digest,true)
	if not request.ok:return false
	var result:Dictionary=await context.downloads.finished
	if not result.ok or not result.get("active",false):return false
	var entries:Array[Dictionary]=context.packages.entries("prefab.source")
	if entries.size()!=3:return false
	for entry:Dictionary in entries:
		if entry.value.get_cell_count()>0 and entry.value.get_model_attachments().is_empty():
			pack_source="variant."+str(entry.value.get_meta("tf_variant_id"));break
	return not pack_source.is_empty()
func setup()->bool:
	rig=WorldFixture.AuthorityScene.new();root.add_child(rig)
	rig.prefab_library.directory=output.path_join(role+"_library")
	if not rig.structures.prepare():return false
	rig.model_tool.catalog=Furniture.register(rig.structures)
	var asset:Resource=load("res://addons/structures/prefabs/doorway_wall.tres")
	rig.sources.assign([{"id":"doorway","asset":asset,"package":"terraforest.content"}])
	context=Context.new("server");context.bind_scene(rig)
	for name:String in ["tf_runtime","tf_content","tf_authoring","addon_network_peer","addon_shared_building","addon_building_props"]:
		if not context.packages.stage("res://addons/"+name+"/module.json",true).ok:return false
	if not context.packages.activate("example.shared_building").ok or not context.packages.activate("example.building_props").ok:return false
	if not context.saves.begin_restore({},1) or not context.saves.advance_restore(0):return false
	for entry:Dictionary in context.packages.entries("editor.session"):
		if entry.id=="example.shared_building":service=entry.value
	if service==null:return false
	service.completed.connect(on_completed)
	return true
func on_completed(_operation:StringName,result:Dictionary)->void:replies.append(result)
func synchronized()->bool:return service.replication()!=null and service.replication().ready and service._intent.is_empty()
func invoke(handler:Callable,args:Array)->Dictionary:
	replies.clear()
	var result:Dictionary=service.request(handler,args)
	if not result.get("pending",false):return result
	if not await wait_until(func()->bool:return not replies.is_empty() and synchronized()):return {"ok":false}
	return replies[-1]
func stamp()->Dictionary:
	var document:RefCounted=service.projected_document() if service.mode==service.Mode.CLIENT else service.authoritative_document()
	return {"hash":document.capture_state().hex_encode().sha256_text(),"revision":service.replication().revision if service.mode==service.Mode.CLIENT else service.revision(),"pid":OS.get_process_id()}
func packet()->PackedByteArray:
	var state:Dictionary=context.saves.capture()
	if state.epoch<0:return PackedByteArray()
	var sections:Dictionary=state.sections
	sections["terrain"]=PackedByteArray();sections["structures"]=rig.structures.capture_snapshot();sections["inventory"]=rig.player_hud.inventory.capture_storage_snapshot()
	return ClassDB.instantiate("NativeWorldArchive").encode(sections)
func run()->void:
	check(setup(),"independent role discovers installed composition and real native world/model owners")
	if service==null:finish();return
	check(await install_pack(),"normal verified installer activates the same exported building addon in this process")
	if pack_source.is_empty():context.close();rig.free();finish();return
	if role=="server":await authority(false)
	elif role=="server_restarted":await authority(true)
	else:await participant()
	if role in ["writer","observer"] and DisplayServer.get_name()!="headless":
		if workspace!=null:workspace.free()
		var scroll:=ScrollContainer.new();root.add_child(scroll);scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		workspace=service.create_workspace();workspace.size_flags_horizontal=Control.SIZE_EXPAND_FILL;scroll.add_child(workspace)
		await create_timer(.2).timeout;await RenderingServer.frame_post_draw
		var image:Image=root.get_texture().get_image();image.resize(640,360)
		var jpg:=image.save_jpg_to_buffer(0.7)
		check(jpg.size()>4000 and jpg.size()<=128*1024,"rendered ordinary shared-workspace evidence is nonblank and fits the approved bound")
		var file:=FileAccess.open(output.path_join(role+".jpg"),FileAccess.WRITE);file.store_buffer(jpg);file.close()
	if workspace!=null:workspace.free();workspace=null
	check(service.leave(),"independent role leaves its owned connection cleanly")
	context.close();context=null;service=null;rig.free();rig=null
	await process_frame;finish()
func authority(restarted:bool)->void:
	if restarted:
		var bytes:=FileAccess.get_file_as_bytes(output.path_join("authority.bin"))
		var decoded:Dictionary=ClassDB.instantiate("NativeWorldArchive").decode(bytes)
		check(decoded.get("ok",false) and rig.structures.restore_snapshot(decoded.sections.structures) and rig.player_hud.inventory.restore_storage_snapshot(decoded.sections.inventory),"fresh process restores actual native world IDs and the exact charged inventory")
		check(context.saves.begin_restore(decoded.sections,1) and context.saves.advance_restore(0),"fresh process restores coherent aggregate provider checkpoint")
		check(packet()==bytes,"all native and package members roundtrip exactly before restart admission")
	check(service.host(root,port).ok,"independent headless authority starts through its discovered provider")
	if restarted:
		check(service._placement.configured(),"restored site rebinds actual native owners without overwriting live records")
		check(service._adapter().epoch!=int(read("first_ready").epoch),"fresh authority epoch differs from the original captured intents")
	var initial:=stamp();initial.writer=service.grant_builder(2 if restarted else 0).token;initial.observer=service.grant_builder(3 if restarted else 0).token;initial.epoch=service._adapter().epoch
	write("restarted_ready" if restarted else "first_ready",initial)
	if restarted:
		check(await wait_until(func()->bool:return not read("writer_done").is_empty() and not read("observer_done").is_empty(),20000),"both persistent clients recover against the new authority")
		check(service._placement._outcomes.size()==1 and service._placement._outcomes.values()[0].status=="placed","restart and reconnect retain one paid outcome without replay")
		return
	check(await wait_until(func()->bool:return not read("writer_initial").is_empty() and not read("observer_initial").is_empty()),"both clients acknowledge initial native state before writer admission")
	check(service.transfer_writer(2).ok,"host explicitly grants one remote writer")
	write("writer_granted",stamp())
	check(await wait_until(func()->bool:return service._variants.size()==1),"remote full workspace publishes its variant on the host only")
	var asset:Resource=service._variants[0]
	var inventory:RefCounted=rig.player_hud.inventory
	var recipe:Dictionary=ClassDB.instantiate("NativePrefabPlacement").compile_costs(asset,Furniture.recipes())
	var supplies:PackedInt64Array=recipe.costs.duplicate()
	for i:int in range(1,supplies.size(),2):supplies[i]*=4
	check(inventory.grant_items(supplies,inventory.snapshot().revision).ok,"authority grants explicit native materials for the real recipe")
	check(service.configure_site(rig.structures.blocks,{"furniture/table/v1":rig.structures.model("furniture/table/v1")},inventory,Vector3i(-12,-2,-12),Vector3i(32,16,32),Furniture.recipes(),rig.construction_protections,rig.construction_site_ready).ok,"authority grants the bounded native site independently of client focus")
	write("site_ready",{"revision":service.revision(),"balance_revision":inventory.snapshot().revision})
	check(await wait_until(func()->bool:return not read("lost_receipt").is_empty()),"writer disconnects after the real paid commit without consuming its receipt")
	check(await wait_until(func()->bool:return not service._adapter()._peers.values().has(2)),"authority retires the disconnected writer stream")
	write("resume",{"token":service.grant_builder(2).token})
	check(await wait_until(func()->bool:return not read("recovered").is_empty()),"same-epoch reconnect resolves the exact retained request")
	check(service._placement._outcomes.size()==1 and inventory.snapshot().revision==int(read("site_ready").balance_revision)+1,"receipt loss/retry charges exactly once")
	check(await wait_until(func()->bool:return not read("writer_offline").is_empty() and not read("observer_offline").is_empty()),"both clients release the old authority before its checkpoint")
	check(service.leave(),"first authority stops before checkpoint publication")
	var bytes:=packet();var archive:RefCounted=ClassDB.instantiate("NativeWorldArchive")
	var path:=output.path_join("authority.bin")
	check(not bytes.is_empty() and bytes.size()<=2*1024*1024 and archive.acquire(path) and archive.publish(path,bytes)==OK,"one coherent native checkpoint publishes under exclusive ownership")
	archive.release();check(FileAccess.get_file_as_bytes(path)==bytes,"exact checkpoint is on disk before process exit")
	write("persisted",stamp())
	write("authority_cost",{"transport":service._adapter().stats() if service._adapter()!=null else {},"checkpoint_bytes":bytes.size(),"scope":"Complete native and provider checkpoint, bounded site, two peers; no frame/capacity claim"})
	write("kill_ready",{"pid":OS.get_process_id(),"checkpoint_sha256":FileAccess.get_sha256(path)})
	# Launcher kills only this owned authority after verified checkpoint publication.
	# Both original client processes stay alive through the abrupt process exit.
	await create_timer(90).timeout
func participant()->void:
	check(await wait_until(func()->bool:return not read("first_ready").is_empty()),"client observes original authority readiness")
	var initial:=read("first_ready")
	var personal:PackedByteArray=rig.player_hud.inventory.capture_storage_snapshot()
	check(service.join(root,port,initial[role]).ok and await wait_until(synchronized),"independent client receives its admitted initial snapshot")
	check(stamp().hash==initial.hash,"initial document matches exact host bytes")
	write(role+"_initial",stamp())
	if role=="writer":
		check(await wait_until(func()->bool:return service.writer_actor==2),"writer waits for explicit authoritative grant")
		workspace=service.create_workspace();root.add_child(workspace)
		check(workspace!=null,"ordinary full workspace opens on the authority-backed native document")
		var authoring_started:=Time.get_ticks_usec()
		var record:Dictionary=service.source_record(pack_source)
		check((await invoke(service.open_source,[record,false])).get("ok",false),"installed addon prefab opens across actual processes")
		workspace.coordinates[0].value=5;workspace.apply()
		check(await wait_until(synchronized) and workspace.session.document.get_cell(Vector3i(5,0,0))!=0,"ordinary Apply reaches authority and the received native preview")
		workspace.find_child("Undo",true,false).pressed.emit();check(await wait_until(synchronized),"ordinary Undo converges")
		workspace.find_child("Redo",true,false).pressed.emit();check(await wait_until(synchronized),"ordinary Redo converges")
		for i:int in workspace.objects.item_count:
			if workspace.objects.get_item_metadata(i)=="furniture/table/v1":workspace.objects.select(i);break
		workspace.coordinates[0].value=10;workspace.coordinates[1].value=1;workspace.coordinates[2].value=8;workspace.add_object()
		check(await wait_until(synchronized) and workspace.session.capture_asset().get_model_attachments().size()==1,"ordinary model insertion replicates its native transform")
		workspace.variant_name.text="Independent shared building";workspace.save_variant()
		check(await wait_until(synchronized) and workspace.last_saved!=null,"ordinary Save variant resolves the verified host definition")
		var authoring_usec:=Time.get_ticks_usec()-authoring_started
		check(await wait_until(func()->bool:return not read("site_ready").is_empty() and service.replication().revision>=int(read("site_ready").revision)),"client receives the granted site and material balance")
		service._adapter().receipt.disconnect(service._receipt)
		var asset:Resource=workspace.last_saved
		var placement_started:=Time.get_ticks_usec()
		check(service.request_placement(asset,Vector3i.ZERO,1).get("pending",false),"real placement captures one immutable payment intent")
		check(await wait_until(func()->bool:return not service._remote_placement.get("outcomes",{}).is_empty() and service._remote_placement.outcomes.values()[0].status=="placed"),"committed native placement arrives despite the deliberately lost receipt")
		if DisplayServer.get_name()!="headless":await RenderingServer.frame_post_draw
		write("connected_cost",{"authoring_bundle_usec":authoring_usec,"placement_visible_usec":Time.get_ticks_usec()-placement_started,"transport":service._adapter().stats(),"scope":"Actual remote Open/Apply/Undo/Redo/model/Save bundle, then paid native placement through received view and rendered frame; deliberately lost receipt. Source command/transfer deadlines remain5s/30s; no WAN/frame/capacity claim."})
		check(not service._intent.is_empty() and service._intent.response.is_empty(),"unresolved original intent remains retained without a guessed success")
		# Restore the normal subscription before owned leave disconnects it.
		service._adapter().receipt.connect(service._receipt)
		check(service.leave(),"lost-response client leaves without replaying or discarding its immutable intent")
		write("lost_receipt",{})
		# Nonempty barriers carry only test coordination, never replicated geometry.
		write("lost_receipt",{"ready":true})
		check(await wait_until(func()->bool:return not read("resume").is_empty()),"host explicitly readmits the retained actor")
		check(service.join(root,port,read("resume").token).ok and await wait_until(synchronized),"same-epoch reconnect retrieves the original dispatcher receipt")
		check(replies[-1].get("ok",false) and service._remote_placement.outcomes.size()==1,"recovered receipt names the same single terminal outcome")
		write("recovered",stamp())
		write("finished_view",stamp())
	else:
		check(await wait_until(func()->bool:return not read("finished_view").is_empty() and service.replication().revision>=int(read("finished_view").revision) and stamp().hash==read("finished_view").hash),"observer converges on all authoritative edits and the published variant")
	check(rig.prefab_library.assets.is_empty() and rig.player_hud.inventory.capture_storage_snapshot()==personal,"remote view never writes a personal library or construction inventory")
	check(service._remote_placement.outcomes.size()==1 and service.materials_view()!=null,"both clients see one terminal placement and native host material view")
	var before:PackedByteArray=service.projected_document().capture_state()
	# Retain a deliberately unresolved old edit to prove new-epoch recovery cannot
	# silently replay it, even when a restored logical revision collides.
	if role=="writer":
		var command:=Command.new(service._adapter().last_request+1,service.Dispatch.operation_for(service.edit,&"example.shared_building"),[Vector3(18,0,0),33,[service._adapter().epoch,service.writer_generation,service._remote_content_generation]],service.replication().revision)
		service._intent={"command":command,"epoch":service._adapter().epoch,"actor":2,"operation":command.operation,"response":{},"reconnect":true,"token":""}
	check(service.leave(),"persistent client disconnects before host restart")
	write(role+"_offline",{"ready":true})
	check(await wait_until(func()->bool:return not read("restarted_ready").is_empty(),20000),"persistent client sees fresh authority readiness")
	check(service.join(root,port,read("restarted_ready")[role]).ok and await wait_until(synchronized),"persistent client receives a fresh admitted view after restart")
	check(service.projected_document().capture_state()==before and service.projected_document().document.get_cell(Vector3i(18,0,0))==0,"new epoch retains exact authored state and never replays the old edit")
	if role=="writer":check(not replies[-1].ok and replies[-1].reason=="authority_changed_review_current_view","new-epoch unresolved intent completes with an explicit review result")
	write(role+"_done",stamp())
