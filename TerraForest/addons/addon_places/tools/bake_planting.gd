# SPDX-License-Identifier: 0BSD
extends RefCounted
## Offline only. Share one compiler for local, deterministic Place planting.
static func compile_sheet(home:String,preview:String="")->bool:
	var script:Script=load(home+"planting.gd")
	if script==null or not script.can_instantiate():return false
	var design:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(home+"landscaping.json"))
	var b:Array=design.bounds
	var plot:=AABB(Vector3(b[0],b[1],b[2]),Vector3(b[3],b[4],b[5]))
	var author:RefCounted=script.new()
	var sheet:Resource=author.bake(design.trail)
	var repeat:Resource=author.bake(design.trail)
	for key:StringName in sheet.get_meta_list():
		if not repeat.has_meta(key) or sheet.get_meta(key)!=repeat.get_meta(key):return false
	var audit:RefCounted=ClassDB.instantiate("NativePlaceGrounds")
	var roots:PackedVector3Array=audit.configure(Transform3D.IDENTITY,sheet)
	if roots.is_empty() or roots.size()!=author.places.size():return false
	for i in roots.size():
		var extent:Vector3=Vector3.UP*author.banks[i]
		if not plot.has_point(roots[i]-extent) or not plot.has_point(roots[i]+extent):return false
	var path:=home+"planting.res"
	if not preview.is_empty():
		# A private studio receipt can carry an alternative sheet without
		# changing the file covered by the live site's admission.
		path=ProjectSettings.localize_path(preview).path_join("planting.res")
		if not path.begins_with("res://reports/places_studio/") or FileAccess.file_exists(path):return false
		print("PLANTING SOURCE ",home," ",FileAccess.get_sha256(home+"planting.gd")," ",FileAccess.get_sha256(home+"landscaping.json"))
	var stored:Resource
	if FileAccess.file_exists(path):
		stored=ResourceLoader.load(path,"",ResourceLoader.CACHE_MODE_IGNORE)
		if stored==null:return false
		for key:StringName in sheet.get_meta_list():
			if stored.get_meta(key,null)!=sheet.get_meta(key):
				stored=null
				break
	if stored==null:
		if ResourceSaver.save(sheet,path,ResourceSaver.FLAG_COMPRESS)!=OK:return false
		stored=ResourceLoader.load(path,"",ResourceLoader.CACHE_MODE_IGNORE)
	if stored==null:return false
	for key:StringName in sheet.get_meta_list():
		if stored.get_meta(key,null)!=sheet.get_meta(key):return false
	print("PLANTING ",roots.size()," roots ",FileAccess.get_sha256(path))
	return true
