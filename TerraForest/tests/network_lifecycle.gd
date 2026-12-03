# SPDX-License-Identifier: 0BSD
extends "res://tests/network_document.gd"
## The actual prepared ZIP and ordinary installer own all file mutations.
const Replica=preload("res://addons/addon_network_peer/document_replica.gd")
const ID:="example.network_peer"
func completed(manager:Node,request:Dictionary)->Dictionary:return await manager.finished if request.ok else request
func archive(context:RefCounted)->PackedByteArray:
	var sections:Dictionary=context.saves.capture().sections;sections["terrain"]=PackedByteArray([77,48,52])
	return ClassDB.instantiate("NativeWorldArchive").encode(sections)
func build_zip(path:String)->bool:
	var zip:=ZIPPacker.new()
	if zip.open(path)!=OK:return false
	var names:=DirAccess.get_files_at("res://addons/addon_network_peer")
	if names.size()>64:return false
	for name:String in names:
		if zip.start_file("addon_network_peer/"+name)!=OK:return false
		zip.write_file(FileAccess.get_file_as_bytes("res://addons/addon_network_peer/"+name));zip.close_file()
	return zip.close()==OK
func run()->void:
	role="lifecycle"
	var allowed:=ProjectSettings.globalize_path("res://.build/network_document/").replace("\\","/")
	output=output.replace("\\","/")
	if not output.begins_with(allowed) or output.contains("..") or port<=1023:check(false,"admitted owned lifecycle roots supplied");finish();return
	var context:=create_context("server")
	check(context!=null,"native authoring provider starts independently of the transport package")
	if context==null:finish();return
	var document:RefCounted=context.packages.entries("editor.tool")[0].value
	check(context.saves.begin_restore({},1) and context.saves.advance_restore(0),"ordinary native save boundary starts before installation")
	check(document.open_asset(1,load("res://addons/structures/prefabs/brick_cottage.tres"),{"id":"brick_cottage"}).ok and document.edit(1,Vector3(20,0,20),33).ok,"existing prefab and authored draft precede the optional transport")
	var saved:=archive(context);var native:PackedByteArray=document.capture_state()
	var owner:=Node.new();root.add_child(owner)
	check(context.attach_installer(owner,output.path_join("addons"),output.path_join("staging")).ok,"ordinary installer binds explicit receipt-owned roots")
	var artifact:=output.path_join("network.zip")
	check(build_zip(artifact),"actual addon sources produce a bounded ordinary prepared ZIP")
	var original_children:=owner.get_child_count();var subscriptions:int=context.packages.changed.get_connections().size()
	for cycle in 2:
		var result:=await completed(context.downloads,context.downloads.install_zip(artifact,FileAccess.get_sha256(artifact),true))
		check(result.ok and result.get("active",false),"prepared addon installs and activates live: cycle "+str(cycle))
		var entries:Array=context.packages.entries("transport.adapter")
		check(entries.size()==1 and archive(context)==saved,"installation publishes one transport while preserving exact native save bytes")
		if entries.size()!=1:break
		var active:RefCounted=entries[0].value
		check(active._socket==null and active._pump==null and owner.get_child_count()==original_children,"activation alone opens no socket, pump or recurring callback")
		check(FileAccess.get_sha256(result.path.path_join("network_peer.gd"))==FileAccess.get_sha256("res://addons/addon_network_peer/network_peer.gd"),"installed runtime is the exact current addon source")
		check(context.commands.register(document.edit,document.revision,&"building"),"existing reflected native edit binds without a parallel command schema")
		var replica:=Replica.new();check(replica.configure(active,document,document.edit,&"building",true),"installed provider attaches the ordinary native replica")
		check(active.start_server(owner,port) and active.connected() and active._pump!=null,"installed live provider owns a real localhost socket and pump")
		result=await completed(context.downloads,context.downloads.disable(ID))
		check(result.ok and context.packages.entries("transport.adapter").is_empty() and not active.connected() and active._pump==null,"disable closes only the installed socket and owned polling node")
		check(document.capture_state()==native and archive(context)==saved,"disable preserves exact authored native document and save sections")
		replica.close();replica=null;active=null
		check(context.commands.unregister(&"building.edit"),"consumer releases its reflected command binding")
		await process_frame
		check(owner.get_child_count()==original_children,"disabled transport leaves no polling node")
		result=await completed(context.downloads,context.downloads.remove(ID))
		check(result.ok and result.get("retained_folder","").is_empty() and not context.packages.contains(ID),"managed removal retires its exact owned package files")
		check(context.packages.entries("transport.adapter").is_empty() and document.capture_state()==native and archive(context)==saved,"physical absence retains native data with no source-folder fallback")
		check(document.edit(1,Vector3(21,0,20),1).ok and document.edit(1,Vector3(21,0,20),0).ok and document.capture_state()==native,"ordinary local authoring remains usable while transport is absent")
		check(context.packages.changed.get_connections().size()==subscriptions,"install/remove cycles do not accumulate catalog subscriptions")
	var decoded:Dictionary=ClassDB.instantiate("NativeWorldArchive").decode(saved)
	check(decoded.get("ok",false),"save retained during physical absence is a valid native archive")
	await process_frame;context.close();owner.free();await process_frame
	context=create_context("server")
	check(context.saves.begin_restore(decoded.sections,1) and context.saves.advance_restore(0) and archive(context)==saved,"new host restores exact native save while transport is absent")
	document=context.packages.entries("editor.tool")[0].value
	check(document.capture_state()==native,"restored workshop draft needs no transport package to remain intact")
	owner=Node.new();root.add_child(owner)
	check(context.attach_installer(owner,output.path_join("addons"),output.path_join("staging")).ok,"new host resumes the same managed installation roots")
	var reinstalled:=await completed(context.downloads,context.downloads.install_zip(artifact,FileAccess.get_sha256(artifact),true))
	check(reinstalled.ok and context.packages.entries("transport.adapter").size()==1 and archive(context)==saved,"same archive reinstalls in the new host without native data changes")
	await process_frame;context.close();owner.free();await process_frame;finish()
