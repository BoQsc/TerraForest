# SPDX-License-Identifier: 0BSD
extends RefCounted
## The sole parser for runtime discovery and packaging tools. Descriptors are
## content contributions, not a duplicate list of callable API methods.
const API := 2
const MAX_PACKAGES := 64
const MAX_BYTES := 65536

static func read_manifest(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() > MAX_BYTES:
		return failure("Missing or oversized manifest")
	return normalize(JSON.parse_string(file.get_as_text()), path)

static func normalize(value: Variant, path: String = "") -> Dictionary:
	if not value is Dictionary: return failure("Manifest must be a JSON object")
	var api: Variant = value.get("api")
	if (not api is int and not api is float) or (api != 1 and api != API):
		return failure("Unsupported package API")
	if not valid_id(value.get("id")): return failure("Invalid package identity")
	var legacy: bool = api == 1
	if not legacy and value.get("schema") != 2: return failure("Expected manifest schema 2")
	var version: Variant = "1.0.0" if legacy else value.get("version", "")
	if version_parts(version).is_empty(): return failure("Expected numeric major.minor.patch version")
	var role: Variant = "client" if legacy else value.get("role", "shared")
	var activation: Variant = "restart" if legacy else value.get("activation", "restart")
	if role not in ["client", "server", "shared"] or activation not in ["live", "restart"]:
		return failure("Invalid role or activation policy")
	if not value.get("enabled_by_default", true) is bool:
		return failure("Expected boolean enabled_by_default")
	if not value.get("player_hud", false) is bool:
		return failure("Expected boolean player_hud")
	var entry: Variant = "" if legacy else value.get("entry", "")
	if not entry is String or (not entry.is_empty() and not local_path(entry)):
		return failure("Entry must be a package-relative path")
	var requires: Variant = value.get("requires", {}) if not legacy else {}
	var optional: Variant = value.get("optional", {}) if not legacy else {}
	for dependencies: Variant in [requires, optional]:
		if not dependencies is Dictionary or dependencies.size() > MAX_PACKAGES: return failure("Invalid dependencies")
		for identity: Variant in dependencies:
			var constraint: Variant = dependencies[identity]
			if not valid_id(identity) or identity == value.id or not constraint is Dictionary:
				return failure("Invalid dependency identity or range")
			if constraint.keys().any(func(key: Variant): return key not in ["min", "before"]): return failure("Unknown dependency bound")
			if version_parts(constraint.get("min")).is_empty(): return failure("Dependency needs a minimum version")
			if constraint.has("before") and (version_parts(constraint.before).is_empty() or compare_versions(constraint.min, constraint.before) >= 0):
				return failure("Invalid exclusive upper version")
	var definitions: Variant = value.get("providers", [])
	if not definitions is Array or definitions.size() > 32 or (legacy and definitions.is_empty()):
		return failure("Expected bounded provider definitions")
	var providers := {}
	for definition: Variant in definitions:
		if not definition is Dictionary or not valid_id(definition.get("capability")) or not valid_id(definition.get("id")):
			return failure("Invalid provider identity")
		var key: String = definition.capability + ":" + definition.id
		if providers.has(key): return failure("Duplicate provider identity")
		var descriptor: Dictionary = definition.duplicate(true)
		descriptor.merge({"module": value.id, "manifest": path}, true)
		providers[key] = descriptor
	return {"ok": true, "manifest": {"schema": 2, "api": API, "source_api": int(api),
		"id": value.id, "version": version, "role": role, "activation": activation,
		"entry": entry, "requires": requires.duplicate(true), "optional": optional.duplicate(true),
		"providers": providers, "path": path, "source": value.duplicate(true)}}

static func valid_id(value: Variant) -> bool:
	if not value is String or value.is_empty() or value.length() > 96: return false
	for character: String in value:
		if not character in "abcdefghijklmnopqrstuvwxyz0123456789._-": return false
	return true

static func local_path(value: String) -> bool:
	return not value.is_empty() and not value.begins_with("/") and not value.contains(":") and not value.contains("\\") and not value.split("/").has("..") and not value.split("/").has(".")

static func version_parts(value: Variant) -> Array[int]:
	var result: Array[int] = []
	if not value is String: return result
	var parts: PackedStringArray = value.split(".")
	if parts.size() != 3: return result
	for part: String in parts:
		if part.is_empty() or part.length() > 8: return []
		for character: String in part:
			if not character in "0123456789": return []
		result.append(part.to_int())
	return result

static func compare_versions(first: String, second: String) -> int:
	var a := version_parts(first); var b := version_parts(second)
	for index: int in range(3):
		if a[index] != b[index]: return -1 if a[index] < b[index] else 1
	return 0

static func accepts(version: String, bounds: Dictionary) -> bool:
	return compare_versions(version, bounds.min) >= 0 and (not bounds.has("before") or compare_versions(version, bounds.before) < 0)

static func failure(reason: String) -> Dictionary:
	return {"ok": false, "reason": reason}
