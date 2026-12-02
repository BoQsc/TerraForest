# SPDX-License-Identifier: 0BSD
extends "res://addons/tf_content/model_provider.gd"
const Tokens=preload("res://addons/volumetric_terrain/surface_tokens.gd")
func prepare(context:RefCounted)->bool:
	return super.prepare(context) and context.provide("world.beach",context.package_id+".beach",self)
func publish_beach(game:Node,roads:Array,seed:int)->Dictionary:
	if not game.terrain.backend.world_generator in [19,21,23,25,27,29,31,33,35,36,37,38]:return {"ok":true,"placements":[],"scope":"Recipe has no surrounding ocean"}
	if not ClassDB.class_exists("NativeOutdoorGeneration"):return {"ok":false,"reason":"Native coastal generation unavailable"}
	var catalog:Dictionary={}
	for model:RefCounted in models:catalog[model.identity]=model.mesh
	var job:RefCounted=ClassDB.instantiate("NativeOutdoorGeneration")
	if not job.has_method("start_beach") or not job.start_beach(game,roads,seed,catalog,Tokens.allocate()):return {"ok":false,"reason":"Coastal generation admission failed"}
	while not job.advance():await game.get_tree().process_frame
	return job.get_result()
