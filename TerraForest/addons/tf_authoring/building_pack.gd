# SPDX-License-Identifier: 0BSD
extends RefCounted
## One bounded job per workshop. Detached native snapshots cross the worker
## boundary; only poll may publish a complete, verified destination directory.
const Manifest=preload("res://addons/tf_runtime/engine/package_manifest.gd")
const Archive=preload("res://addons/tf_runtime/engine/package_archive.gd")
var _definition:Script
var _thread:Thread
var _mutex:=Mutex.new()
var _cancelled:=false
var _scope:WeakRef
var _catalog:RefCounted
var _lease:=0
var _destination:=""
var _pending:=""
var _files:PackedStringArray=[]
var _generation:=-1
var _publication:RefCounted
var _retiring:=false

func busy()->bool:return _thread!=null
func begin(context:RefCounted,assets:Array[Resource],identity:String,version:String,destination:String,original_rights:bool)->Dictionary:
	if busy():return {"ok":false,"reason":"An export is already running"}
	if context==null or context.cancelled or context.entries("prefab.catalog").size()!=1 or not ResourceLoader.exists("res://addons/tf_content/prefab_definition.gd"):return {"ok":false,"reason":"Building export needs the shared content catalog"}
	_definition=load("res://addons/tf_content/prefab_definition.gd")
	if context==null or context.cancelled or not Manifest.valid_id(identity) or identity.length()>63 or Manifest.version_parts(version).is_empty() or assets.is_empty() or assets.size()>32:return {"ok":false,"reason":"Choose 1–32 saved variants, a package ID up to 63 characters and a valid version"}
	if not original_rights:return {"ok":false,"reason":"Confirm rights to the original building design before exporting"}
	var target:=ProjectSettings.globalize_path(destination).simplify_path()
	if not target.is_absolute_path() or target.get_file().is_empty() or not DirAccess.dir_exists_absolute(target.get_base_dir()) or FileAccess.file_exists(target) or DirAccess.dir_exists_absolute(target):return {"ok":false,"reason":"Choose a new export folder under an existing directory"}
	var available:Dictionary=_definition.models(context);var snapshots:Array[Dictionary]=[];var seen:Dictionary={}
	var requires:Dictionary={"terraforest.content":{"min":"2.1.0","before":"3.0.0"}}
	for asset:Resource in assets:
		var source:Variant=asset.get_meta("tf_variant_source",{})
		if not source is Dictionary or source.get("kind")!="blank":return {"ok":false,"reason":"This export supports original New scene designs; inherited design rights need explicit provenance"}
		var inspected:Dictionary=_definition.inspect(asset,available)
		if not inspected.ok:return inspected
		if seen.has(inspected.id):return {"ok":false,"reason":"Select each variant once"}
		var frozen:Dictionary={}
		for attachment:Dictionary in asset.get_model_attachments():
			var model:Dictionary=available[attachment.model]
			frozen[attachment.model]={"bounds":model.bounds,"package":model.package,"version":model.version}
		inspected.models=frozen
		seen[inspected.id]=true;requires.merge(inspected.requires,true);snapshots.append(inspected)
	# Base capability can never be weakened by a model definition's owner range.
	requires["terraforest.content"]={"min":"2.1.0","before":"3.0.0"}
	if requires.has(identity):return {"ok":false,"reason":"A pack cannot depend on itself"}
	_publication=ClassDB.instantiate("NativeWorldArchive")
	if not _publication.acquire(target+".publication"):_publication=null;return {"ok":false,"reason":"Another export owns this destination"}
	_scope=weakref(context);_generation=context.generation;_destination=target
	var catalogs:Array[Dictionary]=context.entries("prefab.catalog")
	if catalogs.size()==1:_catalog=catalogs[0].value;_lease=_catalog.acquire(snapshots)
	_pending=target+".pending";_cancelled=false
	_thread=Thread.new()
	_retiring=false
	var error:=_thread.start(_work.bind(snapshots,identity,version,requires,_pending),Thread.PRIORITY_LOW)
	if error!=OK:_thread=null;_release();return {"ok":false,"reason":"Cannot start export worker"}
	return {"ok":true,"status":"exporting"}
func cancel()->void:
	_mutex.lock();_cancelled=true;_mutex.unlock()
func _cancel_requested()->bool:
	_mutex.lock();var result:=_cancelled;_mutex.unlock();return result
func poll()->Dictionary:
	if _thread==null or _thread.is_alive():return {}
	var result:Dictionary=_thread.wait_to_finish();_thread=null
	if _retiring:_retiring=false;_release();return result
	var context:RefCounted=_scope.get_ref() if _scope!=null else null
	if _cancel_requested() or context==null or context.cancelled or context.generation!=_generation:result={"ok":false,"reason":"Export cancelled or workshop retired","cleaned":result.get("cleaned",false)}
	_files=result.get("files",PackedStringArray())
	if result.ok:
		if FileAccess.file_exists(_destination) or DirAccess.dir_exists_absolute(_destination) or DirAccess.rename_absolute(_pending,_destination)!=OK:result={"ok":false,"reason":"Export destination became unavailable"}
		else:
			result.path=_destination;result.archive=_destination.path_join("addon_building_pack.zip")
	if not result.ok and not result.get("cleaned",false):
		_retiring=true;_thread=Thread.new()
		if _thread.start(_retire.bind(result),Thread.PRIORITY_LOW)==OK:return {}
		_thread=null;_retiring=false;result.retained_folder=_pending
	_release();return result
func close()->void:
	cancel()
	if _thread!=null:
		var result:Dictionary=_thread.wait_to_finish();_thread=null
		if not result.get("cleaned",false):
			var cleanup:=Thread.new()
			if cleanup.start(_retire.bind({"ok":false,"reason":"Export closed"}),Thread.PRIORITY_LOW)==OK:cleanup.wait_to_finish()
	_release()
func _release()->void:
	if _catalog!=null:_catalog.release(_lease)
	if _publication!=null:_publication.release()
	_publication=null
	_catalog=null;_lease=0;_scope=null
func _clean_owned()->bool:
	if not DirAccess.dir_exists_absolute(_pending):return true
	var receipt:Dictionary=Archive.read_receipt(_pending)
	return not receipt.is_empty() and Archive.remove_owned(_pending,receipt)
func _retire(result:Dictionary)->Dictionary:
	if not _clean_owned():result.retained_folder=_pending
	result.cleaned=true;return result
func _work(snapshots:Array[Dictionary],identity:String,version:String,requires:Dictionary,pending:String)->Dictionary:
	var ownership:Dictionary={}
	var result:Dictionary=_write(snapshots,identity,version,requires,pending,ownership)
	if _cancel_requested():result={"ok":false,"reason":"Export cancelled"}
	# Preserve the known completed-file hashes before canonical retirement.
	# A torn/unrecorded file still prevents removal and is retained for inspection.
	if not result.ok and not ownership.is_empty():Archive.store_receipt(pending,ownership)
	return result if result.ok else _retire(result)
static func _record(path:String,name:String,receipt:Dictionary,data:PackedByteArray,durable:bool=true)->bool:
	receipt.files[name]={"bytes":data.size(),"sha256":Archive.sha(data)}
	return not durable or Archive.store_receipt(path,receipt)
func _write(snapshots:Array[Dictionary],identity:String,version:String,requires:Dictionary,pending:String,receipt:Dictionary)->Dictionary:
	var files:=PackedStringArray();var folder:=pending.path_join("addon_building_pack")
	if DirAccess.dir_exists_absolute(pending):
		var previous:Dictionary=Archive.read_receipt(pending)
		if previous.is_empty() or not Archive.remove_owned(pending,previous):return {"ok":false,"reason":"Interrupted export retained for inspection: "+pending,"files":files}
	if DirAccess.make_dir_absolute(pending)!=OK:return {"ok":false,"reason":"Cannot reserve export staging","files":files}
	var key:String=JSON.stringify(snapshots.map(func(item:Dictionary):return [item.id,item.fingerprint])).sha256_text()
	receipt.merge({"schema":1,"id":identity,"sha256":key,"folder":"addon_building_export_"+key.substr(0,16),"files":{},"native":false,"trusted":true})
	if not Archive.store_receipt(pending,receipt):return {"ok":false,"reason":"Cannot record export ownership","files":files}
	var index:Array[Dictionary]=[];var total:=0;var payloads:Dictionary={}
	for item:Dictionary in snapshots:
		if _cancel_requested():return {"ok":false,"reason":"Cancelled","files":files}
		if DirAccess.make_dir_recursive_absolute(folder.path_join("buildings"))!=OK:return {"ok":false,"reason":"Cannot create export staging","files":files}
		var name:String="buildings/"+item.id+".res";files.append("addon_building_pack/"+name)
		if ResourceSaver.save(item.asset,folder.path_join(name))!=OK:return {"ok":false,"reason":"Cannot write building","files":files}
		var data:=FileAccess.get_file_as_bytes(folder.path_join(name));total+=data.size()
		if data.size()>8*1024*1024 or total>64*1024*1024:return {"ok":false,"reason":"Prepared resource budget exceeded","files":files}
		payloads["addon_building_pack/"+name]=data
		if not _record(pending,"addon_building_pack/"+name,receipt,data,false):return {"ok":false,"reason":"Cannot record exported building","files":files}
		var verified:Dictionary=_definition.inspect(ResourceLoader.load(folder.path_join(name),"",ResourceLoader.CACHE_MODE_IGNORE),item.models)
		if not verified.ok or verified.fingerprint!=item.fingerprint:return {"ok":false,"reason":"Exported building verification failed","files":files}
		index.append({"id":item.id,"path":name,"fingerprint":item.fingerprint})
	var text:Dictionary={
		"module.json":JSON.stringify({"schema":2,"api":2,"id":identity,"version":version,"role":"shared","activation":"live","requires":requires,"entry":"entry.gd","providers":[]}),
		"entry.gd":"# SPDX-License-Identifier: 0BSD\nextends \"res://addons/tf_content/prefab_provider.gd\"\n",
		"buildings.json":JSON.stringify(index),
		"CONTENT_ORIGINS.json":JSON.stringify({"schema":1,"license":"CC0-1.0","source":"Original New scene designs; author confirmed rights at export","definitions":index,"dependencies":requires,"code_license":"0BSD"}),
		"README.md":"# Building pack\nInstall the ZIP through Addons, or place this folder in addons/. Dependencies are required. Placed geometry remains in the world when this definition pack is disabled.\n",
		"CC0-1.0.txt":"SPDX-License-Identifier: CC0-1.0\nThe original building designs in this package are dedicated to the public domain under CC0 1.0 Universal.\nhttps://creativecommons.org/publicdomain/zero/1.0/legalcode\n",
		"LICENSE.txt":FileAccess.get_file_as_string("res://addons/tf_content/LICENSE.txt")}
	for name:String in text:
		files.append("addon_building_pack/"+name)
		var data:PackedByteArray=text[name].to_utf8_buffer();total+=data.size()
		if total>64*1024*1024:return {"ok":false,"reason":"Prepared resource budget exceeded","files":files}
		if not _text(folder.path_join(name),text[name]):return {"ok":false,"reason":"Cannot write package metadata","files":files}
		payloads["addon_building_pack/"+name]=data
		if not _record(pending,"addon_building_pack/"+name,receipt,data,false):return {"ok":false,"reason":"Cannot record package metadata","files":files}
	# Flush the prepared native resources and small metadata phase together.
	# Failure/cancellation flushes known files before verified retirement in _work.
	if not Archive.store_receipt(pending,receipt):return {"ok":false,"reason":"Cannot record package metadata phase","files":files}
	var zipper:=ZIPPacker.new();files.append("addon_building_pack.zip")
	if zipper.open(pending.path_join("addon_building_pack.zip"))!=OK:return {"ok":false,"reason":"Cannot create ZIP","files":files}
	var members:=files.duplicate();members.sort();var okay:=true
	for name:String in members:
		if name=="addon_building_pack.zip":continue
		if _cancel_requested() or zipper.start_file(name)!=OK:okay=false;break
		if zipper.write_file(payloads[name])!=OK:okay=false
		if zipper.close_file()!=OK:okay=false
	if zipper.close()!=OK:okay=false
	payloads.clear()
	var zip_file:=FileAccess.open(pending.path_join("addon_building_pack.zip"),FileAccess.READ)
	if zip_file==null:return {"ok":false,"reason":"Cannot verify ZIP","files":files}
	if zip_file.get_length()>Archive.MAX_ARCHIVE:zip_file.close();return {"ok":false,"reason":"Prepared ZIP budget exceeded","files":files}
	var zip_data:=zip_file.get_buffer(zip_file.get_length());zip_file.close()
	if not _record(pending,"addon_building_pack.zip",receipt,zip_data):okay=false
	if not okay:return {"ok":false,"reason":"ZIP write cancelled or failed","files":files}
	var digest:String=receipt.files["addon_building_pack.zip"].sha256
	zip_data=PackedByteArray()
	var checked:Dictionary=Archive.new().inspect(pending.path_join("addon_building_pack.zip"),digest)
	if not checked.ok:return {"ok":false,"reason":checked.reason,"files":files}
	files.append("addon_building_pack.sha256")
	var digest_text:=digest+"  addon_building_pack.zip\n"
	if not _text(pending.path_join("addon_building_pack.sha256"),digest_text) or not _record(pending,"addon_building_pack.sha256",receipt,digest_text.to_utf8_buffer()):return {"ok":false,"reason":"Cannot write digest","files":files}
	return {"ok":true,"files":files,"definitions":index,"sha256":digest}
static func _text(path:String,value:String)->bool:
	var file:=FileAccess.open(path,FileAccess.WRITE)
	if file==null:return false
	file.store_string(value);var result:=file.get_error();file.close();return result==OK
