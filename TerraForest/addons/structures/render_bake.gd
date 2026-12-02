# SPDX-License-Identifier: 0BSD
@tool
extends RefCounted
const ROOT="res://addons/structures/derived_render"
const RECEIPT=ROOT+"/current.json"
const MAX_BYTES=32*1024*1024
const SCHEMA=1
const RECIPE=["res://addons/structures/pack_render_mesh.gd","res://addons/structures/render_bake.gd","res://tools/compile_render_bake.gd","res://addons/structures/pack_registry.gd"]
const LIBRARIES=["res://addons/structures/bin/structures.windows.template_debug.x86_64.dll","res://addons/structures/bin/structures.windows.template_release.x86_64.dll"]
static var hits:=0
static var misses:=0
static var retained:Resource
static var retained_digest:=""

static func import_outputs(path:String,files:Dictionary)->void:
	var config:=ConfigFile.new()
	if config.load(path)!=OK:return
	var targets:PackedStringArray=config.get_value("deps","dest_files",PackedStringArray())
	if config.has_section("remap"):
		for key:String in config.get_section_keys("remap"):
			if key=="path" or key.begins_with("path."):
				var target:String=config.get_value("remap",key,"")
				if not target.is_empty() and not targets.has(target):targets.append(target)
	for target:String in targets:
		# Only importer-declared payloads enter this closure, never a scan of all
		# .godot data. Absent platform variants are tracked without requiring them.
		if target.begins_with("res://.godot/imported/"):
			files[target]=FileAccess.get_sha256(target) if FileAccess.file_exists(target) else "not-imported"

static func collect(path:String,files:Dictionary)->void:
	if files.has(path) or not path.begins_with("res://") or path.begins_with(ROOT+"/") or path.begins_with("res://.godot/"):return
	files[path]=FileAccess.get_sha256(path) if FileAccess.file_exists(path) else "missing"
	if files[path]=="missing":return
	if FileAccess.file_exists(path+".import"):collect(path+".import",files)
	if path.ends_with(".import"):import_outputs(path,files)
	if path.get_extension() in ["tres","res","tscn","glb","gltf","gdshader"]:
		for dependency:String in ResourceLoader.get_dependencies(path):
			collect(dependency.get_slice("::",2) if dependency.contains("::") else dependency,files)

static func paths_for(sources:Array)->PackedStringArray:
	var paths:PackedStringArray=[]
	for source:Mesh in sources:
		if source==null or source.resource_path.is_empty():return []
		paths.append(source.resource_path)
	return paths

static func snapshot(paths:PackedStringArray)->Dictionary:
	var inputs:Dictionary={}
	for path:String in RECIPE+LIBRARIES:collect(path,inputs)
	for folder:String in DirAccess.get_directories_at("res://addons/structures/packs"):
		var path:="res://addons/structures/packs/"+folder+"/pack.json"
		if FileAccess.file_exists(path):collect(path,inputs)
	for path:String in paths:collect(path,inputs)
	return {"schema":SCHEMA,"engine":Engine.get_version_info().string,"paths":paths,"inputs":inputs}

static func key_for(state:Dictionary)->String:
	# JSON's sorted keys make identity independent of directory iteration order.
	return JSON.stringify(state,"",true).sha256_text()

static func receipt(path:String=RECEIPT)->Dictionary:
	if not FileAccess.file_exists(path):return {}
	var value=JSON.parse_string(FileAccess.get_file_as_string(path))
	return value if value is Dictionary else {}

static func artifact_valid(row:Dictionary)->bool:
	var path:String=row.get("artifact","")
	if not path.begins_with(ROOT+"/objects_") or path.get_base_dir()!=ROOT or not path.ends_with(".res"):return false
	var file:=FileAccess.open(path,FileAccess.READ)
	return file!=null and file.get_length()>0 and file.get_length()<=MAX_BYTES and FileAccess.get_sha256(path)==row.get("sha256","")

static func current(state:Dictionary,row:Dictionary)->bool:
	return row.get("schema")==SCHEMA and row.get("key")==key_for(state) and artifact_valid(row)

static func restore_textures(data:Dictionary)->bool:
	if data.image_sets.size()>256 or data.bindings.size()>512:return false
	var textures:Array[Texture2DArray]=[]
	for values:Array in data.image_sets:
		var images:Array[Image]=[]
		if values.is_empty() or values.size()>256:return false
		for value in values:
			if not value is Image or value.is_empty():return false
			images.append(value)
		var texture:=Texture2DArray.new()
		if texture.create_from_images(images)!=OK:return false
		textures.append(texture)
	for binding:Dictionary in data.bindings:
		var index:int=binding.get("images",-1)
		if not binding.get("material") is ShaderMaterial or index<0 or index>=textures.size():return false
		binding.material.set_shader_parameter("surfaces",textures[index])
	data.image_sets.clear();data.bindings.clear()
	return true

static func load_catalog(sources:Array)->Dictionary:
	return load_paths(paths_for(sources))

static func load_paths(paths:PackedStringArray)->Dictionary:
	if not ProjectSettings.get_setting("terraforest/render_bake_enabled",true):return {}
	var row:=receipt()
	if paths.is_empty() or row.get("schema")!=SCHEMA or row.get("engine")!=Engine.get_version_info().string or PackedStringArray(row.get("paths",[]))!=paths:misses+=1;return {}
	# Source projects validate the complete transitive authoring fingerprint.
	# Exported builds have no C++ authoring sources; the pre-export gate certifies
	# that closure. There we still verify the payload and linked compiler binaries.
	if FileAccess.file_exists("res://addons/structures/native/pack_mesh.hpp"):
		if not current(snapshot(paths),row):misses+=1;return {}
	else:
		for path:String in LIBRARIES:
			if FileAccess.file_exists(path) and FileAccess.get_sha256(path)!=row.get("libraries",{}).get(path):misses+=1;return {}
		if not artifact_valid(row):misses+=1;return {}
	var resource:Resource=retained if retained!=null and retained_digest==row.sha256 else ResourceLoader.load(row.artifact,"",ResourceLoader.CACHE_MODE_IGNORE)
	var data:Dictionary=resource.get_meta("render_bake",{}) if resource!=null else {}
	if data.get("schema")!=SCHEMA or data.get("input_key")!=row.key or data.get("paths")!=paths or data.get("meshes",[]).size()!=paths.size():misses+=1;return {}
	if resource!=retained and not restore_textures(data):misses+=1;return {}
	var result:Dictionary={}
	for index in paths.size():
		if data.meshes[index]==null:return {}
		result[paths[index]]=data.meshes[index]
	retained=resource;retained_digest=row.sha256;hits+=paths.size();return result
