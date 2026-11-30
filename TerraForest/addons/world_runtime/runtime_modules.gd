extends RefCounted
## Published API-1 facade. Normalize once into the session host; new code uses
## tf_runtime directly. Loading this adapter is never required by the new host.
const API_VERSION := 1
const MAX_MODULES := 32
const Host = preload("res://addons/tf_runtime/engine/package_host.gd")
const Manifest = preload("res://addons/tf_runtime/engine/package_manifest.gd")
var host: RefCounted
var diagnostics: Array[Dictionary] = []
var _configs: Dictionary = {}
var _loaded: Dictionary = {}
var modules: Dictionary:
	get:
		var result := {}
		for value: Dictionary in host.manifests():
			if value.source_api == 1 and host.is_active(value.id): result[value.id] = value.source
		return result
var providers: Dictionary:
	get:
		var result := {}
		for provider: Dictionary in host.registered_providers():
			result[provider.capability + ":" + provider.id] = provider.value
		return result

func _init(package_host: RefCounted = null) -> void:
	host = package_host if package_host != null else Host.new()

func register_manifest(path: String, trusted: bool = false) -> Dictionary:
	if not trusted: return _failure(path, "Executable modules must be explicitly trusted")
	if modules.size() >= MAX_MODULES: return _failure(path, "Module limit reached")
	var parsed := Manifest.read_manifest(path)
	if not parsed.ok: return _failure(path, parsed.reason)
	var data: Dictionary = parsed.manifest
	if data.source_api != API_VERSION or host.contains(data.id): return _failure(path, "Duplicate identity or unsupported module API")
	for key: String in data.providers:
		if providers.has(key): return _failure(path, "Invalid or duplicate provider identity")
	var staged: Dictionary = host.stage_manifest(parsed, true)
	if not staged.ok: return _failure(path, staged.reason)
	var activated: Dictionary = host.activate(data.id)
	if not activated.ok:
		host.forget(data.id)
		return _failure(path, activated.reason)
	return {"ok": true, "module": data.id, "providers": data.providers.size()}

func ensure_manifest(path: String, trusted: bool = false) -> Dictionary:
	for value: Dictionary in host.manifests():
		if value.path == path and host.is_active(value.id): return {"ok": true, "module": value.id}
	return register_manifest(path, trusted)

func config(path: String = "user://mods/enabled.cfg") -> ConfigFile:
	if not _configs.has(path):
		var value := ConfigFile.new(); value.load(path); _configs[path] = value
	return _configs[path]

func load_enabled(path: String = "user://mods/enabled.cfg") -> void:
	if _loaded.has(path): return
	_loaded[path] = true
	var settings := config(path)
	var archives: Variant = settings.get_value("modules", "trusted_packs", PackedStringArray())
	if not archives is PackedStringArray or archives.size() > MAX_MODULES:
		_failure(path, "trusted_packs must be a bounded PackedStringArray"); return
	for archive: String in archives:
		if not archive.begins_with("user://mods/") or archive.contains("..") or archive.get_extension().to_lower() != "pck":
			_failure(archive, "Expected a trusted PCK inside user://mods"); continue
		if not ProjectSettings.load_resource_pack(archive, false): _failure(archive, "Resource pack could not be mounted")
	var manifests: Variant = settings.get_value("modules", "trusted_manifests", PackedStringArray())
	if not manifests is PackedStringArray or manifests.size() > MAX_MODULES:
		_failure(path, "trusted_manifests must be a bounded PackedStringArray"); return
	for path_value: String in manifests:
		if path_value.contains("..") or (not path_value.begins_with("res://") and not path_value.begins_with("user://mods/")):
			_failure(path_value, "Module manifest must be bundled or inside user://mods"); continue
		ensure_manifest(path_value, true)

func entries(capability: String) -> Array[Dictionary]:
	# Legacy consumers can instantiate scenes/adapters from descriptors. Preserve
	# their explicit trust requirement even when a schema-2 data pack is present.
	var result: Array[Dictionary] = []
	for entry: Dictionary in host.entries(capability):
		if host.is_trusted(entry.module): result.append(entry)
	return result

static func valid_id(identity: String) -> bool:
	return Manifest.valid_id(identity)

func _failure(path: String, reason: String) -> Dictionary:
	var result := {"ok": false, "path": path, "reason": reason}
	diagnostics.append(result)
	return result
