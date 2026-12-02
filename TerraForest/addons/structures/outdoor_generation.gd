# SPDX-License-Identifier: 0BSD
extends RefCounted
## Scene bridge only. NativeOutdoorGeneration owns all generation loops and state.
const Packs=preload("res://addons/structures/pack_registry.gd")
const Tokens=preload("res://addons/volumetric_terrain/surface_tokens.gd")
const ATTEMPTS:=48
const ITEMS:=[828,827,822,823,824,825,821,826,829,798,799,736,735]

static func candidates(lot:Dictionary,world_seed:int,roads:Array=[])->Array:
	var job:RefCounted=ClassDB.instantiate("NativeOutdoorGeneration")
	return job.propose(lot,world_seed,roads,Packs.by_item)

static func support_probes(bounds:AABB)->PackedVector3Array:
	var job:RefCounted=ClassDB.instantiate("NativeOutdoorGeneration")
	return job.support_probes(bounds)

static func _support(terrain:Node,bounds:Array[AABB])->Dictionary:
	var job:RefCounted=ClassDB.instantiate("NativeOutdoorGeneration")
	if not job.start_support(terrain,bounds,Tokens.allocate()):return {"ok":false}
	while not job.advance():await terrain.get_tree().process_frame
	return job.get_result()

static func publish(game:Node,lots:Array,roads:Array,world_seed:int)->Dictionary:
	var ordinary:Dictionary=await _publish_legacy(game,lots,roads,world_seed)
	if not ordinary.get("ok",false):return ordinary
	var context:RefCounted=game.get("package_context")
	if context==null:return ordinary
	# Once during new-world generation; never on ordinary save loading.
	for entry:Dictionary in context.packages.entries("world.beach"):
		var coast:Dictionary=await entry.value.publish_beach(game,roads,world_seed)
		if not coast.get("ok",false):return coast
		ordinary[entry.id]=coast
	var recipe_owner:RefCounted=context.component("world_recipe")
	if recipe_owner==null:return ordinary
	var recipe:Dictionary=recipe_owner.store.decode(recipe_owner.store.capture_snapshot())
	var biome_id:String=recipe.get("biome_id","")
	if biome_id.is_empty():return ordinary
	var models:Dictionary={}
	for entry:Dictionary in context.packages.entries("world.model"):
		if entry.value.biome_id==biome_id:models[entry.id]=entry.value.mesh
	if models.is_empty():return ordinary
	var job:RefCounted=ClassDB.instantiate("NativeOutdoorGeneration")
	if not job.start_models(game,lots,roads,world_seed,models,Tokens.allocate()):return {"ok":false,"reason":"Package outdoor generation admission failed"}
	while not job.advance():await game.get_tree().process_frame
	var result:Dictionary=job.get_result()
	if not result.get("ok",false):return result
	ordinary["package_models"]=result;return ordinary

static func _publish_legacy(game:Node,lots:Array,roads:Array,world_seed:int)->Dictionary:
	var job:RefCounted=ClassDB.instantiate("NativeOutdoorGeneration")
	if not job.start(game,lots,roads,world_seed,Packs.by_item,Tokens.allocate()):return {"ok":false,"reason":"Native outdoor generation admission failed"}
	while not job.advance():await game.get_tree().process_frame
	return job.get_result()
