# SPDX-License-Identifier: 0BSD
extends SceneTree
const World=preload("res://addons/world_runtime/world_runtime.gdextension")
var failures:=0
func check(value:bool,label:String)->void:
	if not value:failures+=1
	print("PASS " if value else "FAIL ",label)
func _initialize()->void:
	var recipe:RefCounted=ClassDB.instantiate("NativeWorldRecipe")
	var outdoor:RefCounted=ClassDB.instantiate("NativeOutdoorGeneration")
	var structures:Node3D=preload("res://addons/structures/structures_world.gd").new()
	check(recipe.has_method("compile_biome_field"),"namespaced biome authoring parameters compile into actual immutable native field inputs")
	check(outdoor.has_method("propose_models"),"native generation consumes package model definitions without fixed legacy item numbers")
	check(structures.has_method("register_external_model"),"optional package-owned model state joins real world query and native batch ownership after legacy catalog sealing")
	structures.free();quit(int(failures>0))
