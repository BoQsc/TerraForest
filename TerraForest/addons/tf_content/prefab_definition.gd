# SPDX-License-Identifier: 0BSD
extends RefCounted
const NativeExtension=preload("res://addons/structures/structures.gdextension")
## Shared admission for portable building definitions. The native authoring codec
## remains the only serializer and the only source of content fingerprints.
static func models(context:RefCounted)->Dictionary:
	var result:Dictionary={}
	var registered:Dictionary={}
	if context==null or context.cancelled:return result
	var scene:Node=context.world.scene if context.world!=null else null
	var structures:Object=context.world.component("structures") if context.world!=null else null
	if structures!=null:
		for key:String in structures.model_collections():
			var collection:Node3D=structures.model(key)
			result[key]={"bounds":collection.survey_prototype_bounds(),"package":"terraforest.content","version":"2.1.0"}
			registered[collection]=key
	if scene!=null and (scene.has_method("model_entries") or scene.get("model_tool")!=null):
		var choices:Array=scene.model_entries() if scene.has_method("model_entries") else scene.model_tool.catalog
		for item:Dictionary in choices:
			if item.get("mesh") is Mesh and is_instance_valid(item.get("collection")):
				var key:String=registered.get(item.collection,"")
				if key.is_empty():
					key=item.collection.stats().asset_id
					result[key]={"bounds":item.collection.survey_prototype_bounds(),"package":"terraforest.content","version":"2.1.0"}
				result[key].mesh=item.mesh
	for entry:Dictionary in context.entries("world.model"):
		var model:RefCounted=entry.value
		if is_instance_valid(model.collection):
			var version:String=""
			if context.world!=null:version=context.world.packages.manifest(entry.module).get("version","")
			result[entry.id]={"mesh":model.mesh,"bounds":model.collection.survey_prototype_bounds(),"package":entry.module,"version":version,"recipe":model.recipe}
	return result

static func identity(asset:Resource)->Dictionary:
	if asset==null or not asset.is_class("NativeBlockPrefab") or asset.get_script()!=null:return {"ok":false,"reason":"Expected a script-free native building"}
	var identity:Variant=asset.get_meta("tf_variant_id","")
	if not identity is String or identity.length()!=32 or identity.to_lower()!=identity or not identity.is_valid_hex_number(false) or asset.get_meta("tf_variant_schema",0)!=1:return {"ok":false,"reason":"Building needs a saved variant identity"}
	if asset.get_cell_count()==0 and asset.get_model_attachments().is_empty():return {"ok":false,"reason":"Building is empty"}
	return {"ok":true,"id":identity}

static func inspect(asset:Resource,available:Dictionary)->Dictionary:
	var identified:=identity(asset)
	if not identified.ok:return identified
	var bounds:Dictionary={};var owners:Dictionary={}
	for item:Dictionary in asset.get_model_attachments():
		if not available.has(item.model):return {"ok":false,"reason":"Missing model: "+item.model}
		var definition:Dictionary=available[item.model]
		if not definition.get("bounds") is AABB or not definition.get("package") is String or definition.package.is_empty() or not definition.get("version") is String or definition.version.is_empty():return {"ok":false,"reason":"Model ownership is unavailable"}
		bounds[item.model]=definition.bounds;owners[definition.package]={"min":definition.version,"before":str(int(definition.version.get_slice(".",0))+1)+".0.0"}
	var document:RefCounted=ClassDB.instantiate("NativeAuthoringDocument")
	var opened:Dictionary=document.open_source(asset,{"model_bounds":bounds})
	if not opened.ok:return opened
	return {"ok":true,"id":identified.id,"fingerprint":document.source_identity().revision,"asset":document.capture_asset(),"requires":owners}

static func compatible(candidate:Dictionary,entries:Array[Dictionary],available:Dictionary)->bool:
	for entry:Dictionary in entries:
		if not entry.get("value") is Resource:continue
		if entry.value.get_meta("tf_variant_id","")!=candidate.id:continue
		var existing:Dictionary=inspect(entry.value,available)
		if not existing.ok or existing.fingerprint!=candidate.fingerprint:return false
	return true
