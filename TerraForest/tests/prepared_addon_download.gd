# SPDX-License-Identifier: 0BSD
extends SceneTree
const Context=preload("res://addons/tf_runtime/engine/world_context.gd")
var checks:=0
var failures:=0
var evidence:=""
var palette_zip:=""
var model_zip:=""
const PALETTE:="example.clay_surfaces.palette.v1"
func check(value:bool,label:String)->void:
	checks+=1
	if not value:failures+=1
	print("PASS " if value else "FAIL ",label)
func _initialize()->void:run.call_deferred()
func snapshot(context:RefCounted)->PackedByteArray:
	var sections:Dictionary=context.saves.capture().sections;sections["terrain"]=PackedByteArray([80,82,69,80]);return ClassDB.instantiate("NativeWorldArchive").encode(sections)
func setup()->Dictionary:
	var owner:=Node3D.new();root.add_child(owner)
	var blocks:Node3D=ClassDB.instantiate("NativeBlockWorld");owner.add_child(blocks)
	blocks.set_cells(PackedInt32Array([0,0,0,1]));blocks.flush_bakes()
	var context:=Context.new()
	for path:String in ["res://addons/tf_runtime/module.json","res://addons/tf_materials/module.json","res://addons/tf_content/module.json"]:context.packages.stage(path,true)
	var ok:bool=context.packages.activate("terraforest.materials").ok and context.packages.activate("terraforest.content").ok
	var catalog:RefCounted=context.packages.entries("material.catalog")[0].value
	ok=catalog.bind(context.packages,blocks) and context.attach_installer(owner,evidence.path_join("addons"),evidence.path_join("work")).ok and ok
	return {"owner":owner,"blocks":blocks,"context":context,"catalog":catalog,"manager":context.downloads,"ok":ok}
func close_host(host:Dictionary)->void:host.context.close();host.owner.queue_free()
func completed(manager:Node,request:Dictionary)->Dictionary:
	return await manager.finished if request.ok else request
func install(manager:Node,path:String)->Dictionary:
	return await completed(manager,manager.install_zip(path,FileAccess.get_sha256(path),true))
func location(manager:Node,identity:String)->String:
	for row:Dictionary in manager.packages():
		if row.id==identity:return row.path
	return ""
func run()->void:
	for argument:String in OS.get_cmdline_user_args():
		if argument.begins_with("--check-evidence-dir="):evidence=argument.trim_prefix("--check-evidence-dir=").replace("\\","/")
		if argument.begins_with("--palette-zip="):palette_zip=argument.trim_prefix("--palette-zip=").replace("\\","/")
		if argument.begins_with("--model-zip="):model_zip=argument.trim_prefix("--model-zip=").replace("\\","/")
	if evidence.is_empty() or not FileAccess.file_exists(palette_zip) or not FileAccess.file_exists(model_zip):push_error("Admitted prepared packages and evidence root required");quit(1);return
	var first:=setup();check(first.ok,"actual shared owners and bounded installation service admit prepared content")
	check(first.context.saves.begin_restore({},1) and first.context.saves.advance_restore(0),"normal save boundary starts before live asset installation")
	var original:PackedByteArray=first.blocks.capture_snapshot()
	var response:=await install(first.manager,palette_zip)
	check(response.ok and response.active,"prepared imported texture pack installs and activates through the ordinary ZIP service")
	var folder:=location(first.manager,"example.clay_surfaces")
	var paths:Array=first.catalog.definitions.get(PALETTE,{}).get("layers",[])
	check(paths.size()==4 and paths.all(func(path:String):return path.begins_with(folder+"/prepared/") and path.ends_with(".ctex")),"all texture references resolve inside the installed prepared folder")
	check(first.catalog.select(PALETTE) and first.blocks.get_texture_set()==PALETTE,"installed imported texture payloads feed the actual native shared block material")
	var equal:=paths.size()==4
	for index in paths.size():
		var prepared:Texture2D=load(paths[index]);var authored:Texture2D=load("res://addons/addon_clay_surfaces/"+["tiles/clay.svg","tiles/timber.svg","tiles/plaster.svg","tiles/iron.svg"][index])
		equal=prepared!=null and ProjectSettings.globalize_path(prepared.resource_path).begins_with(folder+"/") and prepared.get_image().get_data()==authored.get_image().get_data() and equal
	check(equal,"installed texture images equal their imported source bytes without a source-project path fallback")
	response=await install(first.manager,model_zip)
	check(response.ok and response.active,"nested prepared model pack installs through the same service")
	var model:RefCounted=first.context.packages.entries("world.model")[0].value
	var model_folder:=location(first.manager,"example.sparse_content")
	check(ProjectSettings.globalize_path(model.mesh.resource_path)==model_folder.path_join("models/stone.tres") and model.get_script().resource_path=="res://addons/tf_content/model_state.gd","installed nested mesh uses its actual folder and the existing shared native provider")
	var placed:Dictionary=model.place(1,Transform3D(Basis.IDENTITY,Vector3(7,2,4)))
	check(placed.ok and model.collection.stats().instances==1,"installed content creates an actual native persistent model identity")
	var model_state:PackedByteArray=model.capture_state();var saved:=snapshot(first.context);var weak:WeakRef=weakref(model.collection)
	response=await completed(first.manager,first.manager.disable("example.sparse_content"))
	check(response.ok and weak.get_ref()==null and snapshot(first.context)==saved,"live model disable releases native ownership and retains exact saved bytes")
	response=await completed(first.manager,first.manager.disable("example.clay_surfaces"))
	check(response.ok and first.blocks.get_texture_set()!=PALETTE and snapshot(first.context)==saved,"live texture disable restores built-in appearance while retaining the requested saved palette")
	for identity:String in ["example.sparse_content","example.clay_surfaces"]:
		var removed:=location(first.manager,identity)
		response=await completed(first.manager,first.manager.remove(identity))
		check(response.ok and not DirAccess.dir_exists_absolute(removed) and snapshot(first.context)==saved,"managed folder removal preserves exact state: "+identity)
	check(first.blocks.capture_snapshot()==original,"texture/model installation never rewrites legacy block cells")
	close_host(first);await process_frame
	var next:=setup();var decoded:Dictionary=ClassDB.instantiate("NativeWorldArchive").decode(saved)
	check(next.ok and next.manager.start_installed().ok and decoded.ok and next.context.saves.begin_restore(decoded.sections,2) and next.context.saves.advance_restore(0) and snapshot(next.context)==saved,"fresh host without either folder roundtrips all unavailable optional state byte-exactly")
	response=await install(next.manager,palette_zip)
	check(response.ok and next.catalog.selected==PALETTE and next.blocks.get_texture_set()==PALETTE,"reinstalled prepared texture pack automatically restores the saved material selection")
	response=await install(next.manager,model_zip)
	var restored:RefCounted=next.context.packages.entries("world.model")[0].value
	check(response.ok and restored.capture_state()==model_state and not restored.collection.get_instance(placed.identity).is_empty() and snapshot(next.context)==saved,"reinstalled nested model restores the same native identity pose and complete optional archive")
	close_host(next);await process_frame;await process_frame
	print("PREPARED_ADDON_DOWNLOAD checks=",checks," failures=",failures);quit(int(failures>0))
