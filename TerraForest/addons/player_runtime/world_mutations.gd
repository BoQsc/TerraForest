# SPDX-License-Identifier: 0BSD
extends RefCounted
## Canonical native mutations shared by presentation and data-only worlds.
class ModelJournal extends RefCounted:
	var history:RefCounted
	var placement_failure:=""

static func remove_model(world:Node,history:RefCounted,collection:Node3D,identity:int,inventory:RefCounted,construction:RefCounted)->Dictionary:
	var recipes: Dictionary=preload("res://addons/structures/construction_catalog.gd").salvage_recipes(world.structures.object_definitions)
	recipes.merge(preload("res://addons/world_runtime/material_deposits.gd").salvage_recipes())
	for key: String in recipes:
		if world.structures.model(key)==collection:
			var removed: bool=construction.salvage_model(history,collection,inventory,identity,recipes[key])
			if removed:world.doors.forget(collection,identity)
			return {"ok":removed,"reason":construction.reason}
	var removed: bool=history.erase(collection,identity)
	if removed:world.doors.forget(collection,identity)
	return {"ok":removed,"reason":"Object removed; no salvage recipe" if removed else "Object removal rejected"}


static func demolish(world:Node,cell:Vector3i,word:int)->bool:
	if word==0 or world.structures.blocks.get_cell(cell)!=word:return false
	if not world.structures.blocks.erase_cells(PackedInt32Array([cell.x,cell.y,cell.z,word]),world.structures.blocks.survey_revision_id()):return false
	world.world_attack.durability.forget(world.world_attack.block_key(cell))
	world.terrain.changed_since_save=true
	return true
