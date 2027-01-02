# SPDX-License-Identifier: 0BSD
extends RefCounted
## Source/resource coordination only. Native documents own complete import,
## geometry, transforms, validation and compound history. World ownership is weak.
var _scope:WeakRef
var _models:Dictionary={}
var _model_revision:=-1
var _model_count:=-1
var include_carried:=false
var _definition_stamp:=0
func invalidate_catalog()->void:_models.clear();_model_revision=-1;_model_count=-1
func _init(context:RefCounted)->void:_scope=weakref(context)
func world()->Node:
	var context:RefCounted=_scope.get_ref() if _scope!=null else null
	return context.world.scene if context!=null and not context.cancelled and context.world!=null else null
func sources()->Array[Dictionary]:
	var result:Array[Dictionary]=[];var scene:=world();var context:RefCounted=_scope.get_ref() if _scope!=null else null
	if scene!=null and scene.has_method("authoring_sources"):result.assign(scene.authoring_sources())
	if context!=null and not context.cancelled:
		for entry:Dictionary in context.entries("prefab.source"):
			if entry.value is Resource:result.append({"id":entry.id,"package":entry.module,"asset":entry.value,"kind":"addon"})
		for entry:Dictionary in context.entries("prefab.catalog"):
			for choice:Dictionary in entry.value.choices():
				result.append({"package":choice.package,"asset":choice.asset,"kind":"addon"})
	var seen:Dictionary={};var normalized:Array[Dictionary]=[]
	for entry:Dictionary in result:
		if not entry.get("asset") is Resource or not entry.asset.is_class("NativeBlockPrefab"):continue
		var identity:String=entry.get("id","")
		if entry.asset.has_meta("tf_variant_id"):identity="variant."+str(entry.asset.get_meta("tf_variant_id"))
		if identity.is_empty():identity="prefab."+str(entry.asset.get_meta("tf_variant_id",entry.asset.resource_path if not entry.asset.resource_path.is_empty() else entry.asset.resource_name)).sha256_text().substr(0,32)
		if seen.has(identity):continue
		seen[identity]=true
		var value:=entry.duplicate();value.id=identity;value.title=entry.asset.resource_name if not entry.asset.resource_name.is_empty() else identity;normalized.append(value)
	return normalized
func model_catalog()->Dictionary:
	var scene:=world();var result:Dictionary={}
	if scene==null:return result
	var context:RefCounted=_scope.get_ref();var revision:int=context.world.packages.revision
	var choices:Array=scene.model_entries() if scene.has_method("model_entries") else scene.model_tool.catalog
	var carried:Dictionary={}
	if include_carried and scene.get("object_placement")!=null:carried=scene.object_placement.entries
	# Live swaps can replace an item while leaving the number of choices alone.
	var stamp:=hash([choices,carried]) if include_carried else 0
	if revision==_model_revision and choices.size()==_model_count and stamp==_definition_stamp:return _models
	_definition_stamp=stamp
	# Resolve actual already-admitted meshes through the ordinary construction
	# catalog. The loop is over distinct definitions, never world instances/cells.
	var presets:Dictionary={}
	for entry:Dictionary in choices:
		if not entry.get("mesh") is Mesh or not is_instance_valid(entry.get("collection")):continue
		var identity:String=entry.collection.stats().asset_id
		if include_carried:
			# One model can back several construction shapes. Keep their authored
			# dimensions separate while retaining a single mesh and save key.
			if not presets.has(identity):presets[identity]=[]
			presets[identity].append({"title":entry.get("title",identity),"scale":entry.get("scale",Vector3.ONE)})
		result[identity]={"mesh":entry.mesh,"bounds":entry.collection.survey_prototype_bounds(),"title":entry.get("title",identity)}
		if include_carried:result[identity].mount=entry.get("mount","floor")
	for entry:Dictionary in context.entries("world.model"):
		var model:RefCounted=entry.value
		if is_instance_valid(model.collection):result[entry.id]={"mesh":model.mesh,"bounds":model.collection.survey_prototype_bounds(),"title":entry.id,"package":entry.module,"recipe":model.recipe}
	# Held placeables can have a world model without a construction recipe.
	# Keep them editable in the detached draft, never grant free placement.
	for entry:Dictionary in carried.values():
		if not entry.get("mesh") is Mesh or not is_instance_valid(entry.get("collection")):continue
		var key:String=entry.collection.stats().asset_id
		if result.has(key):continue
		var label:=key.get_base_dir().get_file().capitalize() if key.contains("/") else key.capitalize()
		result[key]={"mesh":entry.mesh,"bounds":entry.collection.survey_prototype_bounds(),"title":entry.get("title",label),"draft_only":true,"mount":entry.get("mount","floor")}
		presets[key]=[{"title":result[key].title,"scale":entry.get("scale",Vector3.ONE)}]
	for key:String in presets:result[key].presets=presets[key]
	_models=result;_model_revision=revision;_model_count=choices.size();return _models
func prepare(identity:String)->Dictionary:
	for entry:Dictionary in sources():
		if entry.id==identity:return prepare_asset(entry.asset,entry)
	return {"ok":false,"reason":"Source is no longer available"}
func prepare_asset(asset:Resource,descriptor:Dictionary)->Dictionary:
	if asset==null or not asset.is_class("NativeBlockPrefab") or asset.get_script()!=null:return {"ok":false,"reason":"Unsupported structural resource"}
	var models:=model_catalog();var bounds:Dictionary={};var missing:PackedStringArray=[]
	for key:String in models:bounds[key]=models[key].bounds
	for item:Dictionary in asset.get_model_attachments():
		if not models.has(item.model):
			if not missing.has(item.model):missing.append(item.model)
	if not missing.is_empty():return {"ok":false,"reason":"Missing content: "+", ".join(missing),"missing":missing}
	var provenance:={"package":descriptor.get("package","terraforest.runtime"),"asset":descriptor.get("id","selection"),"revision":descriptor.get("revision",""),"document_to_source":descriptor.get("document_to_source",Transform3D.IDENTITY),"model_bounds":bounds,"kind":descriptor.get("kind","prefab"),"excluded_aspects":["terrain/cave/road generation","actors","live container contents"]}
	return {"ok":true,"asset":asset,"source":provenance}
func dependencies_available(asset:Resource)->bool:
	if asset==null:return false
	var catalog:=model_catalog()
	if include_carried:
		for key:String in ClassDB.instantiate("NativePrefabPlacement").model_counts(asset):
			if not catalog.has(key):return false
	else:
		for item:Dictionary in asset.get_model_attachments():
			if not catalog.has(item.model):return false
	return true
func capture_selection()->Dictionary:
	var scene:=world()
	if scene==null or scene.loading_active or scene.shutdown_requested:return {"ok":false,"reason":"World is unavailable"}
	var library:RefCounted=scene.prefab_library
	if not library.selection_within_limit():return {"ok":false,"reason":"Mark a fully loaded selection in Construction first (up to 256 per axis / 262144 cells)"}
	var origin:Vector3i=library.corner_a.min(library.corner_b);var size:Vector3i=(library.corner_b-library.corner_a).abs()+Vector3i.ONE
	var before:Dictionary=scene.structures.blocks.cell_patch_state()
	var asset:Resource=scene.structures.blocks.capture_prefab(origin,size)
	if asset==null:return {"ok":false,"reason":"Selection is not fully resident"}
	var query:RefCounted=ClassDB.instantiate("NativeStructureQueries")
	var models:Dictionary=query.capture_models(scene.structures.blocks,scene.structures.all_model_collections().values(),origin,size)
	if not models.get("ok",false):return models
	if before!=scene.structures.blocks.cell_patch_state():return {"ok":false,"reason":"Selection changed during capture"}
	if not asset.configure_model_attachments(models.attachments) or not asset.configure_attachment_envelope(AABB(Vector3.ZERO,Vector3(size))):return {"ok":false,"reason":"Selection cannot be represented losslessly"}
	if asset.get_cell_count()==0 and models.attachments.is_empty():return {"ok":false,"reason":"Selection is empty"}
	asset.resource_name="World selection"
	return prepare_asset(asset,{"id":"world.selection","kind":"selection","revision":var_to_str(before),"document_to_source":Transform3D(Basis.IDENTITY,Vector3(origin))})
func library()->RefCounted:
	var scene:=world();return scene.prefab_library if scene!=null else null
func publish(asset:Resource,title:String,source:Dictionary,admission:Callable=Callable())->Dictionary:
	var scene:=world()
	if scene==null:return {"ok":false,"reason":"World is unavailable"}
	if asset!=null:
		var catalog:=model_catalog()
		for key:String in ClassDB.instantiate("NativePrefabPlacement").model_counts(asset):
			if not catalog.has(key) or catalog[key].get("draft_only",false):
				return {"ok":false,"reason":"Keep this draft. World placement is unavailable for "+key}
	var result:Dictionary=scene.prefab_library.save_variant(asset,title,source,admission)
	if result.get("ok",false):scene.publish_authoring_variant(result.asset)
	return result
func place(asset:Resource)->Dictionary:
	var scene:=world()
	return scene.place_authoring_variant(asset) if scene!=null else {"ok":false,"reason":"World is unavailable"}
func offer_export(archive:String)->Dictionary:
	var scene:=world()
	return scene.offer_building_addon(archive) if scene!=null and scene.has_method("offer_building_addon") else {"ok":false,"reason":"Open Addons and choose the exported ZIP"}
