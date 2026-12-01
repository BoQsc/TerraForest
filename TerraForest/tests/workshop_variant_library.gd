# SPDX-License-Identifier: 0BSD
extends SceneTree
const Library=preload("res://addons/structures/prefab_library.gd")
var failures:=0
var checks:=0
var directory:="user://workshop_variant_library"
var consumer:=false
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures+=1
	print("PASS " if ok else "FAIL ",label)
func _initialize()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--library-dir="):directory=arg.trim_prefix("--library-dir=")
		if arg=="--consume":consumer=true
	run.call_deferred()
func payload(asset:Resource)->Dictionary:
	var metadata:Dictionary={}
	for key:StringName in asset.get_meta_list():
		if not str(key).begins_with("tf_variant_"):metadata[key]=asset.get_meta(key)
	return {"records":asset.get_records(),"models":asset.get_model_attachments(),"envelope":asset.get_attachment_envelope(),"metadata":metadata,"local_to_scene":asset.resource_local_to_scene}
func source_info(asset:Resource)->Dictionary:
	var bounds:Dictionary={}
	for model:Dictionary in asset.get_model_attachments():bounds[model.model]=AABB(Vector3(-.5,-.5,-.5),Vector3.ONE)
	return {"package":"test.fixture","asset":"fixture.definition","revision":"original","document_to_source":Transform3D.IDENTITY,"model_bounds":bounds}
func assets()->Array[Resource]:
	var result:Array[Resource]=[load("res://addons/structures/prefabs/brick_cottage.tres"),preload("res://addons/structures/furniture_catalog.gd").furnished_cottage(true,true),preload("res://addons/structures/mine_catalog.gd").entrance()]
	var only:Resource=ClassDB.instantiate("NativeBlockPrefab");only.configure_model_attachments([{"model":"fixture/chest/v1","transform":Transform3D(Basis.IDENTITY,Vector3(-2,.5,4))}]);only.configure_attachment_envelope(AABB(Vector3(-3,0,3),Vector3(2,2,2)));only.resource_name="Model-only fixture";only.resource_local_to_scene=true;only.set_meta("unknown_metadata",{"future":[17,Vector3(3,2,1)]});result.append(only)
	return result
func run()->void:
	var library:=Library.new();library.directory=directory;library.load_library();var sources:=assets()
	if consumer:
		check(library.assets.size()==6,"fresh process discovers every published variant and ignores pending data")
		var ids:Dictionary={}
		for asset:Resource in library.assets:
			var id:String=asset.get_meta("tf_variant_id","");check(id.length()==32 and not ids.has(id),"fresh load preserves unique stable identity");ids[id]=true
		for index in 4:
			var found:Resource
			for asset:Resource in library.assets:
				if asset.resource_name=="Variant "+str(index):found=asset;break
			check(found!=null and payload(found)==payload(sources[index]),"fresh resource load retains complete source payload "+str(index))
		print("WORKSHOP_VARIANT_LIBRARY checks=",checks," failures=",failures);quit(int(failures>0));return
	check(library.assets.is_empty(),"owned variant fixture begins with an empty library")
	var notices:Array=[];library.changed.connect(func():notices.append(true))
	var costs:Array[int]=[];var originals:Array=[]
	for index in sources.size():
		var asset:Resource=sources[index];var before:=payload(asset);originals.append(before);var start:=Time.get_ticks_usec()
		var result:Dictionary=library.save_variant(asset,"Variant "+str(index),source_info(asset));costs.append(Time.get_ticks_usec()-start)
		check(result.get("ok",false) and library.owns(result.asset),"public variant publication enters actual personal library: "+str(index))
		if not result.get("ok",false):print(result);continue
		check(payload(result.asset)==before and payload(asset)==before,"verified variant preserves all parts and original definition: "+str(index))
		check(result.asset.resource_name=="Variant "+str(index) and result.asset.get_meta("tf_variant_source").asset=="fixture.definition" and result.asset.get_meta("tf_variant_schema")==1,"new title/identity/source relationship are explicit")
		check(payload(ResourceLoader.load(result.path,"",ResourceLoader.CACHE_MODE_IGNORE))==before,"cache-ignored reopen matches every supported part")
	check(notices.size()==4,"one catalog event per successful publication")
	var first:Dictionary=library.save_variant(sources[0],"Repeated title",source_info(sources[0]));var second:Dictionary=library.save_variant(sources[0],"Repeated title",source_info(sources[0]))
	check(first.ok and second.ok and first.id!=second.id and first.path!=second.path,"duplicate display titles use separate stable IDs and never overwrite")
	var count:=library.assets.size();var files:=DirAccess.get_files_at(directory)
	check(not library.save_variant(sources[0],"   ",source_info(sources[0])).ok and library.assets.size()==count and DirAccess.get_files_at(directory)==files,"invalid title leaves prior files/catalog intact")
	var staged:=directory.path_join(".pending");DirAccess.make_dir_recursive_absolute(staged)
	check(ResourceSaver.save(sources[0],staged.path_join("interrupted.res"))==OK,"interrupted-publication fixture contains actual staged resource bytes")
	var reopened:=Library.new();reopened.directory=directory;reopened.load_library()
	check(reopened.assets.size()==6,"ordinary library scan never publishes incomplete staging data")
	var occupied:=directory.path_join("occupied.res");FileAccess.open(occupied,FileAccess.WRITE).store_buffer(PackedByteArray([1,2,3]))
	check(not Library._write_verified_asset(sources[0],occupied).ok and FileAccess.get_file_as_bytes(occupied)==PackedByteArray([1,2,3]),"occupied destination is never replaced")
	check(Library._read_asset(occupied)==null,"bad file signature refuses before resource decoding")
	DirAccess.remove_absolute(occupied)
	var future:Resource=first.asset.duplicate(true);future.set_meta("tf_variant_schema",99);var future_path:=directory.path_join("future.res");ResourceSaver.save(future,future_path)
	check(Library._read_asset(future_path)==null,"unsupported variant schema is retained and refused")
	DirAccess.remove_absolute(future_path)
	var duplicates:=directory.path_join("duplicates");DirAccess.make_dir_recursive_absolute(duplicates)
	ResourceSaver.save(first.asset,duplicates.path_join("a.res"));ResourceSaver.save(first.asset,duplicates.path_join("b.res"))
	var ambiguous:=Library.new();ambiguous.directory=duplicates;ambiguous.load_library()
	check(ambiguous.assets.is_empty() and not ambiguous.errors.is_empty() and DirAccess.get_files_at(duplicates).size()==2,"conflicting stable identities are refused without removing either file")
	var full:=Library.new();full.directory=directory.path_join("full")
	for index in 32:full.assets.append(sources[0])
	check(not full.save_variant(sources[0],"Too many",source_info(sources[0])).ok and full.assets.size()==32,"full library refuses without replacing an earlier asset")
	var locked:RefCounted=ClassDB.instantiate("NativeWorldArchive");locked.acquire(ProjectSettings.globalize_path(directory.path_join(".publication")))
	check(not library.save_variant(sources[0],"Competing writer",source_info(sources[0])).ok and library.assets.size()==count,"independent publisher lease rejects conflicting publication")
	locked.release()
	var blocker:=directory.path_join("file_not_directory");FileAccess.open(blocker,FileAccess.WRITE).store_buffer(PackedByteArray([7,8,9]));var unwritable:=Library.new();unwritable.directory=blocker.path_join("child")
	check(not unwritable.save_variant(sources[0],"Cannot publish",source_info(sources[0])).ok and FileAccess.get_file_as_bytes(blocker)==PackedByteArray([7,8,9]),"unwritable fixture preserves prior bytes and catalog")
	for index in sources.size():check(payload(sources[index])==originals[index],"all failure paths preserve original source "+str(index))
	print("VARIANT_PUBLICATION_US ",JSON.stringify(costs))
	print("WORKSHOP_VARIANT_LIBRARY checks=",checks," failures=",failures);quit(int(failures>0))
