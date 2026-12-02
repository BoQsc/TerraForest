# SPDX-License-Identifier: 0BSD
extends RefCounted
## Generated packs inherit this loader; they contain definitions, never instances.
const Definition=preload("prefab_definition.gd")
const Manifest=preload("res://addons/tf_runtime/engine/package_manifest.gd")
var _scope:WeakRef
var _assets:Array[Resource]=[]
func prepare(context:RefCounted)->bool:
	_scope=weakref(context)
	var directory:String=get_script().resource_path.get_base_dir()
	var file:=FileAccess.open(directory.path_join("buildings.json"),FileAccess.READ)
	if file==null or file.get_length()>65536:return false
	var index:Variant=JSON.parse_string(file.get_as_text());file.close()
	if not index is Array or index.is_empty() or index.size()>32:return false
	file=FileAccess.open(directory.path_join("CONTENT_ORIGINS.json"),FileAccess.READ)
	if file==null or file.get_length()>65536:return false
	var origins:Variant=JSON.parse_string(file.get_as_text());file.close()
	if not origins is Dictionary or origins.get("schema")!=1 or origins.get("license")!="CC0-1.0" or origins.get("definitions")!=index:return false
	var available:Dictionary=Definition.models(context);var seen:Dictionary={}
	var incoming:Array[Dictionary]=[]
	for row:Variant in index:
		if not row is Dictionary or not row.get("path") is String or not Manifest.local_path(row.path) or not row.path.begins_with("buildings/") or not row.path.ends_with(".res"):return false
		var path:String=directory.path_join(row.path)
		file=FileAccess.open(path,FileAccess.READ)
		if file==null or file.get_length()>8*1024*1024:return false
		file.close()
		var asset:Resource=ResourceLoader.load(path,"",ResourceLoader.CACHE_MODE_IGNORE)
		var result:Dictionary=Definition.inspect(asset,available)
		if not result.ok or result.id!=row.get("id") or result.fingerprint!=row.get("fingerprint") or seen.has(result.id):return false
		if not Definition.compatible(result,context.entries("prefab.source"),available):return false
		var scene:Node=context.world.scene if context.world!=null else null
		if scene!=null and scene.get("prefab_library")!=null:
			var personal:Array[Dictionary]=[]
			for variant:Resource in scene.prefab_library.assets:personal.append({"value":variant})
			if not Definition.compatible(result,personal,available):return false
		for owner:String in result.requires:
			if context.world==null or not context.world.packages.manifest(context.package_id).requires.has(owner):return false
		seen[result.id]=true;incoming.append(result)
	# No registration until every resource has passed the same admission.
	for result:Dictionary in incoming:
		_assets.append(result.asset)
		if not context.provide("prefab.source",context.package_id+"."+result.id,result.asset):return false
	return true
func activate()->bool:return true
func quiesce()->bool:return true
func deactivate()->void:_assets.clear();_scope=null
