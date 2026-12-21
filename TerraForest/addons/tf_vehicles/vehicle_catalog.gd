# SPDX-License-Identifier: 0BSD
extends RefCounted
## Consume a world's active providers. Package discovery and trust belong to its
## host; this catalogue does not install a default vehicle or load user settings.
const Host = preload("res://addons/tf_runtime/engine/package_host.gd")
const Adapter = preload("res://addons/tf_vehicles/vehicle_adapter.gd")
const DEFAULT := "terraforest.ranger.v1" # Stable legacy save identity, not a dependency.
# Set before prepare(). A scene host may still need presentation even
# when its package registry is authoritative.
var collision_only := false
var registry: RefCounted
var vehicles: Dictionary = {}
var scenes: Dictionary = {}
var requested: Dictionary = {}
var failed: Dictionary = {}
var errors: Array[String] = []
var preparation: Dictionary = {}
var _drivers: Dictionary = {}

func _init(package_host: RefCounted = null) -> void:
	registry = package_host if package_host != null else Host.new()

## Explicit preparation keeps its original drain/reload behavior. Live package
## notifications use refresh(), which preserves unchanged provider resources.
func prepare(package_host: RefCounted = null) -> bool:
	finish()
	vehicles.clear(); scenes.clear(); failed.clear(); preparation.clear(); _drivers.clear()
	return refresh(package_host)

func refresh(package_host: RefCounted = null) -> bool:
	if package_host != null: registry = package_host
	errors.clear()
	var accepted := {}; var next_preparation := {}; var next_drivers := {}
	var definitions: Array[Dictionary] = registry.entries("vehicle")
	definitions.sort_custom(func(first: Dictionary, second: Dictionary):
		if first.id == DEFAULT or second.id == DEFAULT: return first.id == DEFAULT
		if vehicles.has(first.id) != vehicles.has(second.id): return vehicles.has(first.id)
		return first.id < second.id)
	for entry: Dictionary in definitions:
		if accepted.size() >= 8:
			errors.append("Vehicle provider limit reached: " + entry.id); continue
		if not registry.is_trusted(entry.module):
			errors.append("Vehicle resources require explicit trust: " + entry.id); continue
		if not entry.get("scene", null) is String or not entry.get("adapter", null) is String or not entry.get("name", null) is String:
			errors.append("Invalid vehicle provider: " + entry.id); continue
		# Package-local resources work in source and writable installed folders.
		# Absolute dependency paths retain their existing trusted-package behavior.
		for field: String in ["scene", "adapter"]:
			if Host.Manifest.local_path(entry[field]): entry[field]=entry.manifest.get_base_dir().path_join(entry[field])
		if not ResourceLoader.exists(entry.scene, "PackedScene") or not ResourceLoader.exists(entry.adapter, "Script"):
			errors.append("Missing vehicle resources: " + entry.id); continue
		if vehicles.get(entry.id) == entry:
			accepted[entry.id]=vehicles[entry.id]; next_preparation[entry.id]=preparation[entry.id]; next_drivers[entry.id]=_drivers[entry.id]
			continue
		var driver: Script = load(entry.adapter)
		if driver == null or not driver.can_instantiate():
			errors.append("Vehicle adapter unavailable: " + entry.id); continue
		var descriptor: Dictionary = registry.manifest(entry.module)
		var sample: RefCounted
		if descriptor.source_api == 1:
			# This path is resolved only for an explicitly trusted API-1 provider.
			sample = load("res://addons/tf_vehicles/legacy_vehicle_adapter.gd").create(driver)
		else:
			var candidate: Variant = driver.new()
			if candidate is Adapter: sample = candidate
			elif candidate is Node: candidate.free()
		if sample == null:
			errors.append("Vehicle adapter does not implement its package API: " + entry.id); continue
		# Preparation belongs to this catalogue. Other worlds can use the
		# same provider with graphics, even in this process.
		if collision_only and sample.has_method(&"use_collision_only"):
			sample.use_collision_only()
		accepted[entry.id] = entry; next_preparation[entry.id] = sample; next_drivers[entry.id] = driver
	var kept_paths := {}
	for entry: Dictionary in accepted.values(): kept_paths[entry.scene]=true
	for kind: String in preparation:
		if preparation[kind] != next_preparation.get(kind): preparation[kind].finish_resources()
	for path: String in requested.keys():
		if not kept_paths.has(path): _consume(path)
	for path: String in scenes.keys():
		if not kept_paths.has(path): scenes.erase(path)
	for path: String in failed.keys():
		if not kept_paths.has(path): failed.erase(path)
	vehicles=accepted; preparation=next_preparation; _drivers=next_drivers
	# No installed providers is a valid dormant-content state.
	return true

func request(kind: String) -> bool:
	if not vehicles.has(kind): return false
	preparation[kind].prepare_resources()
	var path: String = vehicles[kind].scene
	if failed.has(path): return false
	if scenes.has(path) or requested.has(path): return true
	if ResourceLoader.load_threaded_request(path, "PackedScene") != OK: failed[path]=true; return false
	requested[path] = true
	return true

func ready(kind: String) -> bool:
	if not vehicles.has(kind): return false
	if not request(kind) or not preparation[kind].preparation_ready():return false
	var path: String = vehicles[kind].scene
	if scenes.has(path): return true
	if not request(kind): return false
	var status := ResourceLoader.load_threaded_get_status(path)
	if status == ResourceLoader.THREAD_LOAD_FAILED or status == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		_consume(path); return false
	if status != ResourceLoader.THREAD_LOAD_LOADED: return false
	return take(kind) != null

func take(kind: String) -> PackedScene:
	if not vehicles.has(kind): return null
	preparation[kind].prepare_resources();preparation[kind].finish_resources()
	var path: String = vehicles[kind].scene
	if not scenes.has(path):
		if not request(kind): return null
		_consume(path)
	return scenes.get(path)

func _consume(path: String) -> void:
	if not requested.has(path): return
	var scene := ResourceLoader.load_threaded_get(path) as PackedScene
	requested.erase(path)
	if scene != null: scenes[path] = scene
	else: failed[path] = true

func unavailable(kind: String) -> bool:
	return not vehicles.has(kind) or failed.has(vehicles[kind].scene)

func adapter(kind: String) -> RefCounted:
	if not vehicles.has(kind): return null
	return _drivers[kind].new()

func finish() -> void:
	for path: String in requested.keys(): _consume(path)
	for provider:RefCounted in preparation.values():provider.finish_resources()
