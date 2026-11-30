# SPDX-License-Identifier: 0BSD
extends RefCounted
## Derived descriptions of actual Godot definitions. Reflection includes internal
## members with an explicit stability label; it grants no network authority.

static func describe_script(script: Script) -> Dictionary:
	var base := script.get_base_script()
	return {"kind": "script", "path": script.resource_path,
		"source_sha256": script.source_code.sha256_text(), "base": script.get_instance_base_type(),
		"base_script": {"path": base.resource_path, "source_sha256": base.source_code.sha256_text()} if base != null else {},
		"methods": members(script.get_script_method_list()),
		"properties": members(script.get_script_property_list()),
		"signals": members(script.get_script_signal_list()),
		"constants": plain(script.get_script_constant_map()), "comments": comments(script.source_code)}

static func describe_class(identity: StringName) -> Dictionary:
	var constants := {}
	var names := ClassDB.class_get_integer_constant_list(identity, true); names.sort()
	for name: String in names: constants[name]=ClassDB.class_get_integer_constant(identity,name)
	return {"kind": "native", "name": identity, "base": ClassDB.get_parent_class(identity),
		"methods": members(ClassDB.class_get_method_list(identity, true)),
		"properties": members(ClassDB.class_get_property_list(identity, true)),
		"signals": members(ClassDB.class_get_signal_list(identity, true)), "constants": constants}

static func describe_providers(providers: Array) -> Dictionary:
	var result: Array = []
	for provider: Dictionary in providers:
		var value: Variant = provider.value
		var description: Dictionary
		if value is Object:
			var script: Script = value.get_script()
			description = describe_script(script) if script != null else describe_class(value.get_class())
		else: description = {"kind": "data", "definition": plain(value)}
		result.append({"package": provider.module, "capability": provider.capability, "id": provider.id, "description": description})
	result.sort_custom(func(a: Dictionary, b: Dictionary): return a.capability + ":" + a.id < b.capability + ":" + b.id)
	return {"schema": 1, "providers": result}

static func members(values: Array) -> Array:
	var result: Array = []
	for value: Dictionary in values:
		var row: Dictionary = plain(value)
		row.erase("id") # Engine-internal MethodBind identity varies between runs.
		row["stability"] = "internal" if str(row.get("name", "")).begins_with("_") else "public"
		result.append(row)
	result.sort_custom(func(a: Dictionary, b: Dictionary): return str(a.get("name", "")) < str(b.get("name", "")))
	return result

static func plain(value: Variant) -> Variant:
	if value is Dictionary:
		var result := {}
		for key: Variant in value: result[str(key)] = plain(value[key])
		return result
	if value is Array:
		var result: Array = []
		for item: Variant in value: result.append(plain(item))
		return result
	if value is Object:
		return {"type": value.get_class(), "path": value.resource_path if value is Resource else ""}
	if value is StringName: return str(value)
	if typeof(value) in [TYPE_NIL, TYPE_BOOL, TYPE_INT, TYPE_STRING]: return value
	if value is float and is_finite(value): return value
	return {"type": type_string(typeof(value)), "value": str(value)}

## Keep authored explanations beside code. Lines are retained as source anchors;
## signatures always come from reflection, never from this comment extractor.
static func comments(source: String) -> Array:
	var result: Array = []; var lines := source.split("\n")
	for index: int in range(lines.size()):
		var line := lines[index].strip_edges()
		if line.begins_with("##"): result.append({"line": index + 1, "text": line.trim_prefix("##").strip_edges()})
	return result
