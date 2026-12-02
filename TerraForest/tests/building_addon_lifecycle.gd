# SPDX-License-Identifier: 0BSD
extends SceneTree
const Context=preload("res://addons/tf_runtime/engine/world_context.gd")
const Fixture=preload("res://tests/building_addon_export.gd")
const Construction=preload("res://addons/player_runtime/construction_inventory.gd")
const Definition=preload("res://addons/tf_content/prefab_definition.gd")
class MeasuredHost extends "res://addons/tf_runtime/engine/package_host.gd":
	var publication_us:Array[int]=[]
	func activate(identity:String)->Dictionary:
		var existed:=is_active(identity);var started:=Time.get_ticks_usec()
		var result:Dictionary=super.activate(identity)
		if identity=="example.shelters" and not existed and result.ok:publication_us.append(Time.get_ticks_usec()-started)
		return result
var checks:=0
var failures:=0
var artifact:=""
var fixture:=""
var mode:="cycles"
var source_url:=""
var install_us:Array[int]=[]
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures+=1
	print("PASS " if ok else "FAIL ",label)
func _initialize()->void:run.call_deferred()
func completed(manager:Node,request:Dictionary)->Dictionary:return await manager.finished if request.ok else request
func install(manager:Node)->Dictionary:
	var started:=Time.get_ticks_usec()
	var request:Dictionary=manager.download(source_url,FileAccess.get_sha256(artifact),true) if not source_url.is_empty() else manager.install_zip(artifact,FileAccess.get_sha256(artifact),true)
	var result:Dictionary=await completed(manager,request)
	install_us.append(Time.get_ticks_usec()-started)
	return result
func packet(context:RefCounted,rig:Node3D)->PackedByteArray:
	var capture:Dictionary=context.saves.capture()
	if int(capture.get("epoch",-1))<0:
		var states:Dictionary={}
		for key:String in context.saves._states:
			var state:RefCounted=context.saves._states[key].provider;var bytes:PackedByteArray=state.capture_state()
			states[key]={"bytes":bytes.size(),"valid":state.validate_state(bytes,state.schema_version)}
		print("BUILDING_CAPTURE_REFUSED ",JSON.stringify({"epoch":capture.epoch,"restoring":context.saves.restoring,"restore_ok":context.saves.restore_ok,"states":states}))
		return PackedByteArray()
	var sections:Dictionary=capture.sections
	sections["terrain"]=PackedByteArray([77,48,51]);sections["structures"]=rig.structures.capture_snapshot()
	var result:PackedByteArray=ClassDB.instantiate("NativeWorldArchive").encode(sections)
	if result.is_empty():
		var parts:Array=[]
		for key:Variant in sections:parts.append({"key":str(key),"key_type":typeof(key),"value_type":typeof(sections[key]),"bytes":sections[key].size()})
		print("BUILDING_ARCHIVE_REFUSED ",JSON.stringify(parts))
	return result
func run()->void:
	for argument:String in OS.get_cmdline_user_args():
		if argument.begins_with("--building-artifact="):artifact=argument.trim_prefix("--building-artifact=")
		if argument.begins_with("--building-fixture="):fixture=argument.trim_prefix("--building-fixture=")
		if argument.begins_with("--building-phase="):mode=argument.trim_prefix("--building-phase=")
		if argument.begins_with("--building-url="):source_url=argument.trim_prefix("--building-url=")
	var allowed:=ProjectSettings.globalize_path("res://.build/building_addon/").replace("\\","/")
	artifact=artifact.replace("\\","/");fixture=fixture.replace("\\","/")
	if not fixture.begins_with(allowed) or not artifact.begins_with(allowed) or fixture.contains("..") or artifact.contains("..") or not FileAccess.file_exists(artifact):push_error("Receipt-owned M03 fixture and generated artifact required");quit(1);return
	DirAccess.make_dir_recursive_absolute(fixture)
	var context:=Context.new();var measured_host:=MeasuredHost.new()
	measured_host.role=context.packages.role;measured_host.saves=context.saves;measured_host._world=weakref(context);context.packages=measured_host
	var rig:=Fixture.Rig.new();rig.prefab_library.directory=fixture.path_join("library");root.add_child(rig);rig.add_child(rig.structures);context.bind_scene(rig)
	check(rig.structures.prepare(),"native ordinary world stores prepare before installation")
	rig.model_tool.catalog=preload("res://addons/structures/furniture_catalog.gd").register(rig.structures)
	check(not rig.model_tool.catalog.is_empty() and rig.structures.seal(),"ordinary builtin model definitions are admitted before installation")
	for path:String in ["tf_runtime","tf_content","tf_authoring","addon_scene_workshop","addon_building_props"]:check(context.packages.stage("res://addons/"+path+"/module.json",true).ok,"stage "+path)
	check(context.packages.activate("example.building_props").ok and context.packages.activate("example.scene_workshop").ok,"model dependency and retained workshop activate")
	check(context.attach_installer(rig,fixture.path_join("addons"),fixture.path_join("staging")).ok,"existing installer binds explicit owned roots")
	var session:RefCounted=context.packages.entries("editor.tool")[0].value
	var expected_path:=fixture.path_join("absent.trw")
	if mode in ["absent","reinstall"]:
		var bytes:=FileAccess.get_file_as_bytes(expected_path);var decoded:Dictionary=ClassDB.instantiate("NativeWorldArchive").decode(bytes)
		check(decoded.get("ok",false),"fresh process reads the exact native archive while definition pack is absent")
		if not decoded.get("ok",false):context.close();rig.free();quit(1);return
		check(context.saves.begin_restore(decoded.sections,1) and context.saves.advance_restore(0) and rig.structures.restore_snapshot(decoded.sections.structures),"fresh process restores opaque model/document state and complete native blocks/builtin models")
		check(context.packages.entries("prefab.source").is_empty() and packet(context,rig)==bytes,"absent fresh consumer roundtrips exact state without hidden source-pack fallback")
		if mode=="reinstall":
			var reply:=await install(context.downloads)
			check(reply.ok and reply.get("active",false) and context.packages.entries("prefab.source").size()==3,"same generated archive restores all definitions in a fresh process")
			check(packet(context,rig)==bytes,"fresh reinstall preserves exact native stable IDs, transforms, blocks and draft")
			check(session.edit(1,Vector3(10,4,10),33).ok and session.undo(1).ok,"restored draft remains editable with ordinary history")
	else:
		check(context.saves.begin_restore({},1) and context.saves.advance_restore(0),"ordinary save boundary starts before live installation")
		check(session.new_scene(1).ok and session.edit(1,Vector3(2,2,2),33).ok,"independent in-progress workshop draft exists before pack activation")
		var started:=Time.get_ticks_usec();var reply:=await install(context.downloads)
		print("BUILDING_INSTALL_COST ",JSON.stringify({"ready_us":Time.get_ticks_usec()-started}))
		check(reply.ok and reply.get("active",false),"actual generated ZIP installs and activates through the existing Addons service")
		var entries:Array[Dictionary]=context.packages.entries("prefab.source")
		check(entries.size()==3 and context.packages.entries("prefab.catalog")[0].value.choices().size()==3,"all installed definitions publish into the shared ordinary catalog")
		var inventory:RefCounted=ClassDB.instantiate("NativePlayerInventory")
		for item in range(101,105):check(inventory.register_item(item,100000),"ordinary inventory registers material "+str(item)+" before its first mutation")
		for item in range(101,105):check(inventory.grant(item,10000,inventory.snapshot().revision).ok,"owned fixture funds registered material "+str(item))
		var coordinator:=Construction.new();coordinator.gameplay=true
		var recipes:Dictionary=preload("res://addons/structures/construction_catalog.gd").recipes()
		recipes["example.building_props.wooden_post"]=PackedInt64Array([102,2])
		var index:=0
		for entry:Dictionary in entries:
			for turn in 4:
				var before:Dictionary=inventory.snapshot();var cost:Dictionary=ClassDB.instantiate("NativePrefabPlacement").compile_costs(entry.value,recipes)
				var target:=Vector3i(index*20,0,40);index+=1
				check(coordinator.place_prefab(rig.structures.blocks,inventory,entry.value,target,turn,rig.structures.all_model_collections(),recipes),"paid native placement for variant "+entry.id+" rotation "+str(turn))
				var paid:Dictionary=inventory.snapshot();var wanted:Dictionary={}
				for i in range(0,cost.costs.size(),2):wanted[cost.costs[i]]=cost.costs[i+1]
				var balances:Dictionary={}
				for row:Dictionary in before.slots:balances[row.item]=int(balances.get(row.item,0))+row.count
				for row:Dictionary in paid.slots:balances[row.item]=int(balances.get(row.item,0))-row.count
				balances.erase(0)
				for item:Variant in balances.keys():
					if balances[item]==0:balances.erase(item)
				check(balances==wanted,"ordinary inventory debits exact aggregated materials once")
		var baseline:=packet(context,rig);var document:PackedByteArray=session.capture_state()
		check(not baseline.is_empty() and ClassDB.instantiate("NativeWorldArchive").decode(baseline).get("ok",false),"placed-world preservation oracle is a valid nonempty native archive")
		var guards:int=context.packages._removal_guards.size()
		var subscriptions:int=context.packages.changed.get_connections().size()
		for cycle in 3:
			reply=await completed(context.downloads,context.downloads.disable("example.shelters"))
			check(reply.ok and context.packages.entries("prefab.source").is_empty() and context.packages.is_active("example.building_props") and packet(context,rig)==baseline,"disable removes source choices while preserving exact native world and dependency: cycle "+str(cycle))
			reply=await completed(context.downloads,context.downloads.remove("example.shelters"))
			check(reply.ok and packet(context,rig)==baseline and session.capture_state()==document,"managed removal preserves exact world and draft: cycle "+str(cycle))
			check(context.packages._removal_guards.size()==guards and context.packages.changed.get_connections().size()==subscriptions,"building-pack removal retains constant catalog probe/subscription counts: cycle "+str(cycle))
			if cycle<2:
				reply=await install(context.downloads);check(reply.ok and reply.get("active",false) and packet(context,rig)==baseline,"same archive reinstalls without respawn or duplicate debit: cycle "+str(cycle))
		var file:=FileAccess.open(expected_path,FileAccess.WRITE);file.store_buffer(baseline);file.close()
		check(packet(context,rig)==FileAccess.get_file_as_bytes(expected_path),"save while absent stores exact existing native bytes for a fresh consumer")
		install_us.sort();measured_host.publication_us.sort()
		print("BUILDING_LIFECYCLE_COST ",JSON.stringify({"install_ready_us":install_us,"activation_catalog_us":measured_host.publication_us,"scope":"Complete local/loopback install requests and synchronous actual host activation including provider/catalog notifications; existing worker preparation and all deferred work included in readiness."}))
		check(install_us.size()==3 and measured_host.publication_us.size()==3,"all three real install/activation publications are measured")
		check(install_us.size()==3 and install_us[2]<=5000000,"local or loopback install readiness meets frozen 5 s p95 ceiling")
		check(measured_host.publication_us.size()==3 and measured_host.publication_us[2]<=50000,"main-thread activation and catalog publication meet frozen 50 ms p95 ceiling")
	# Installer completion resumes inside its signal; leave that stack before
	# closing the service that emitted it.
	await process_frame
	context.close();rig.free();await process_frame
	print("BUILDING_ADDON_LIFECYCLE phase=",mode," checks=",checks," failures=",failures);quit(int(failures>0))
