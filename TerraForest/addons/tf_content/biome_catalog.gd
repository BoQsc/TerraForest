# SPDX-License-Identifier: 0BSD
extends RefCounted
## Definition preparation at world creation, never during cell/instance work.
const Manifest=preload("res://addons/tf_runtime/engine/package_manifest.gd")
const Extension=preload("res://addons/world_runtime/world_runtime.gdextension")
static func choices(host:RefCounted)->Array[Dictionary]:
	var result:Array[Dictionary]=[]
	var codec:RefCounted=ClassDB.instantiate("NativeWorldRecipe")
	for module:Dictionary in host.manifests():
		if not host.is_trusted(module.id):continue
		for definition:Dictionary in module.providers.values():
			if definition.capability!="world.biome" or result.size()>=64:continue
			if not definition.id.begins_with(module.id+".") or not definition.get("name") is String or definition.name.is_empty() or definition.name.length()>96:continue
			var values:Variant=definition.get("parameters")
			if not values is Array or values.size()!=4:continue
			var numbers:=PackedFloat64Array();var valid:=true
			for value:Variant in values:
				if (not value is int and not value is float) or not is_finite(float(value)):valid=false;break
				numbers.append(float(value))
			if not valid:continue
			var field:PackedByteArray=codec.compile_biome_field(numbers)
			if not field.is_empty():result.append({"id":definition.id,"name":definition.name,"field":field})
	result.sort_custom(func(a:Dictionary,b:Dictionary):return a.id<b.id)
	return result
