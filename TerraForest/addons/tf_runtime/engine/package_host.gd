# SPDX-License-Identifier: 0BSD
extends RefCounted
## Session-local package publication. Native simulation continues to call compiled
## domain APIs directly; this host runs only at discovery/lifecycle boundaries.
const Manifest = preload("package_manifest.gd")
const Context = preload("../api/package_context.gd")
signal changed(revision: int)
var role := "client"
var saves: RefCounted
var _world: WeakRef
var revision := 0
var diagnostics: Array[Dictionary] = []
var _packages: Dictionary = {}
var _active: Dictionary = {}
var _providers: Dictionary = {}
var _epoch := 0
var _busy := false
var _pending: Dictionary = {}
var _removal_guards: Array[Callable] = []

## Folder names are presentation only; identity always comes from module.json.
## Discovery admits data, and never implies trust in executable entries.
func discover(root: String, trusted_manifests: PackedStringArray = PackedStringArray()) -> Array[Dictionary]:
	return _discover(root, trusted_manifests, false)

## res://addons is authored/bundled project source, with the same trust as its
## other scripts. Downloads use discover() and explicit executable admission.
## This runs at startup or an explicit management action, never per frame.
func discover_project()->Array[Dictionary]:
	return _discover("res://addons",PackedStringArray(),true)

func start_project(disabled: PackedStringArray = PackedStringArray(), opted_in: Dictionary = {}) -> Dictionary:
	var discovered := discover_project()
	var excluded := disabled.duplicate()
	for data: Dictionary in _packages.values():
		if not data.source.get("enabled_by_default", true) and not opted_in.has(data.id) and not data.id in excluded:
			excluded.append(data.id)
	var result := activate_discovered(excluded)
	result["disabled"] = excluded
	result["discovered"] = discovered
	for item: Dictionary in discovered:
		if not item.ok: result.failures.append(item)
	result.ok = result.failures.is_empty()
	return result

func _discover(root: String, trusted_manifests: PackedStringArray, project_source: bool) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if _busy: return [_failure("Lifecycle transaction in progress")]
	var folders := DirAccess.get_directories_at(root); folders.sort()
	for folder: String in folders:
		var path := root.path_join(folder).path_join("module.json")
		if not FileAccess.file_exists(path): continue
		var parsed := Manifest.read_manifest(path)
		var trusted := project_source or path in trusted_manifests
		var item: Dictionary
		if parsed.ok and _packages.has(parsed.manifest.id) and _packages[parsed.manifest.id].path == path:
			var previous: Dictionary = _packages[parsed.manifest.id]
			if previous.source == parsed.manifest.source and previous.trusted == trusted:
				item = {"ok": true, "module": previous.id, "known": true}
			else:
				item = _failure("Package content or trust changed; disable and forget before replacing: " + previous.id)
		else:
			item = stage_manifest(parsed, trusted)
		item["path"] = path
		result.append(item)
	return result

## Activate staged packages independently, each with its atomic dependency
## closure. A disabled dependency blocks consumers even if their folder sorts
## first. This does not disable already running packages; use disable() for that.
func activate_discovered(disabled: PackedStringArray = PackedStringArray()) -> Dictionary:
	var result := {"ok": true, "activated": [], "skipped": [], "failures": []}
	if _busy:
		result.ok = false; result.failures.append(_failure("Lifecycle transaction in progress")); return result
	var identities: Array = _packages.keys(); identities.sort()
	for identity: String in identities:
		var data: Dictionary = _packages[identity]
		if identity in disabled or (data.role != "shared" and data.role != role):
			result.skipped.append(identity); continue
		var graph := validate_dependencies(identity)
		if graph.ok:
			var excluded := false
			for dependency: String in graph.order:
				if dependency in disabled: excluded = true; break
			if excluded: result.skipped.append(identity); continue
			graph = activate(identity)
		if graph.ok:
			result.activated.append_array(graph.activated)
		else:
			result.failures.append({"module": identity, "reason": graph.reason, "ok": false})
	result.ok = result.failures.is_empty()
	return result

func stage(path: String, trusted: bool = false) -> Dictionary:
	return stage_manifest(Manifest.read_manifest(path), trusted)

func stage_manifest(parsed: Dictionary, trusted: bool = false) -> Dictionary:
	if _busy: return _failure("Lifecycle transaction in progress")
	if not parsed.get("ok", false): return _failure(parsed.get("reason", "Invalid manifest"))
	var manifest: Dictionary = parsed.manifest
	if _packages.has(manifest.id) or _packages.size() >= Manifest.MAX_PACKAGES: return _failure("Duplicate identity or package limit")
	if (manifest.source_api == 1 or not manifest.entry.is_empty()) and not trusted: return _failure("Executable modules must be explicitly trusted")
	_packages[manifest.id] = manifest.duplicate(true)
	_packages[manifest.id]["trusted"] = trusted
	return {"ok": true, "module": manifest.id}

func contains(identity: String) -> bool: return _packages.has(identity)
func is_active(identity: String) -> bool: return _active.has(identity)
func is_trusted(identity: String) -> bool: return _packages.has(identity) and _packages[identity].trusted

func manifest(identity: String) -> Dictionary:
	return _packages[identity].duplicate(true) if _packages.has(identity) else {}

func manifests() -> Array:
	return _packages.values().duplicate(true)

func forget(identity: String) -> bool:
	if _busy or _active.has(identity): return false
	return _packages.erase(identity)

func validate_dependencies(identity: String) -> Dictionary:
	var order: Array[String] = []
	var result := _visit(identity, {}, {}, order)
	if result.ok:
		var available: Array = _active.keys()
		for current: String in order:
			if current not in available: available.append(current)
		for current: String in available:
			for dependency: String in _packages[current].optional:
				if dependency in available and not Manifest.accepts(_packages[dependency].version, _packages[current].optional[dependency]):
					return _failure("Incompatible optional dependency: " + dependency)
		result["order"] = order
	return result

## Entries with executable code implement prepare(context), activate(),
## quiesce() and deactivate(). Quiesce is a side-effect-free readiness probe;
## prepare/activate return bool, deactivate always undoes their owned work.
func activate(identity: String) -> Dictionary:
	if _busy: return _failure("Lifecycle transaction in progress")
	var graph := validate_dependencies(identity)
	if not graph.ok: return graph
	var order: Array[String] = []; order.assign(graph.order)
	_busy = true
	var staged := {}; var keys := _providers.duplicate()
	for current: String in order:
		if _active.has(current): continue
		var data: Dictionary = _packages[current]
		_epoch += 1
		var context := Context.new(self, current, _epoch)
		var instance: Variant = null
		staged[current] = {"context": context, "instance": instance}
		for key: String in data.providers:
			var descriptor: Dictionary = data.providers[key]
			context.provide(descriptor.capability, descriptor.id, descriptor.duplicate(true))
		if not data.entry.is_empty():
			var script: Script = load(data.path.get_base_dir().path_join(data.entry))
			if script == null or not script.can_instantiate() or script.get_instance_base_type() != "RefCounted":
				return _rollback(staged, "Entry must be an instantiable RefCounted script")
			instance = script.new(); staged[current].instance = instance
			for method: String in ["prepare", "activate", "quiesce", "deactivate"]:
				if not instance.has_method(method): return _rollback(staged, "Incomplete entry lifecycle: " + method)
			if instance.prepare(context) != true: return _rollback(staged, "Entry preparation refused: " + current)
		for key: String in context._providers:
			if keys.has(key): return _rollback(staged, "Duplicate provider: " + key)
			keys[key] = context._providers[key]
		_pending = keys
		context._seal()
	var state_plan: Dictionary = {}
	if saves != null and not staged.is_empty():
		var scopes: Array = []
		for current: String in staged: scopes.append(staged[current].context)
		state_plan = saves.prepare_activation(scopes)
		if not state_plan.ok: return _rollback(staged, state_plan.reason)
	# All newly prepared owners see restored state before any begins its work.
	# Retained bytes stay untouched until every activation accepts the transaction.
	for current: String in staged:
		var instance: Variant = staged[current].instance
		if instance != null and instance.activate() != true: return _rollback(staged, "Entry activation refused: " + current)
	if not state_plan.is_empty() and not saves.commit_activation(state_plan): return _rollback(staged, "Save activation changed before publication")
	for current: String in staged:
		_active[current] = staged[current]
	_providers = keys
	for current: String in staged: staged[current].context._commit()
	_pending = {}; _busy = false
	if not staged.is_empty(): revision += 1; changed.emit(revision)
	return {"ok": true, "activated": staged.keys(), "revision": revision}

func _visit(identity: String, visiting: Dictionary, visited: Dictionary, order: Array[String]) -> Dictionary:
	if visited.has(identity): return {"ok": true}
	if visiting.has(identity): return _failure("Cyclic dependency: " + identity)
	if not _packages.has(identity): return _failure("Missing dependency: " + identity)
	var data: Dictionary = _packages[identity]
	if data.role != "shared" and data.role != role: return _failure("Package role unavailable: " + identity)
	visiting[identity] = true
	var required: Array = data.requires.keys(); required.sort()
	for dependency: String in required:
		if not _packages.has(dependency) or not Manifest.accepts(_packages[dependency].version, data.requires[dependency]): return _failure("Missing or incompatible dependency: " + dependency)
		var result := _visit(dependency, visiting, visited, order)
		if not result.ok: return result
	visiting.erase(identity); visited[identity] = true; order.append(identity)
	return {"ok": true}

## Disable hard dependents child-first. No saved bytes are deleted here. Domain
## providers refuse quiescence when occupants/jobs cannot safely be detached.
func disable(identity: String) -> Dictionary:
	if _busy: return _failure("Lifecycle transaction in progress")
	if not _active.has(identity): return {"ok": true, "disabled": []}
	var order: Array[String] = []; _dependents(identity, order)
	_busy = true
	for guard: Callable in _removal_guards:
		if guard.is_valid() and guard.call(order.duplicate()) != true:
			_busy = false; return _failure("Disable deferred by a live domain consumer")
	for current: String in order:
		if _packages[current].activation != "live": _busy = false; return _failure("Restart required: " + current)
		var instance: Variant = _active[current].instance
		if instance != null and instance.quiesce() != true: _busy = false; return _failure("Disable deferred: " + current)
	if saves != null:
		var state_plan: Dictionary = saves.prepare_removal(order)
		if not state_plan.ok: _busy = false; return _failure(state_plan.reason)
		if not saves.commit_removal(state_plan): _busy = false; return _failure("Save removal changed before publication")
	for current: String in order: _active[current].context._revoke()
	for current: String in order:
		var instance: Variant = _active[current].instance
		if instance != null: instance.deactivate()
		_active.erase(current)
	for key: String in _providers.keys():
		if _providers[key].module in order: _providers.erase(key)
	_busy = false; revision += 1; changed.emit(revision)
	return {"ok": true, "disabled": order, "revision": revision}

func _dependents(identity: String, order: Array[String]) -> void:
	if identity in order: return
	var children: Array = _active.keys(); children.sort()
	for child: String in children:
		if _packages[child].requires.has(identity): _dependents(child, order)
	if identity not in order: order.append(identity)

func close() -> void:
	if _busy: return
	# Session teardown also closes restart-only API-1 metadata scopes.
	for item: Dictionary in _active.values(): item.context._revoke()
	var ids: Array = _active.keys(); ids.reverse()
	for identity: String in ids:
		var instance: Variant = _active[identity].instance
		if instance != null and instance.has_method("deactivate"): instance.deactivate()
	if saves != null: saves.release_owners(ids)
	_active.clear(); _providers.clear(); _removal_guards.clear(); revision += 1; changed.emit(revision)

func entries(capability: String) -> Array[Dictionary]:
	return _entries_from(_providers, capability)

func _context_entries(capability: String) -> Array[Dictionary]:
	return _entries_from(_pending if _busy and not _pending.is_empty() else _providers, capability)

func _entries_from(providers: Dictionary, capability: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for provider: Dictionary in providers.values():
		if provider.capability != capability: continue
		var entry: Dictionary = provider.value.duplicate(true) if provider.value is Dictionary else provider.duplicate()
		entry.merge({"id": provider.id, "capability": provider.capability, "module": provider.module}, true)
		result.append(entry)
	result.sort_custom(func(a: Dictionary, b: Dictionary): return a.id < b.id)
	return result

func registered_providers() -> Array:
	return _providers.values().duplicate(true)

## Explicit developer inspection reflects current active definitions, including
## script recompilation. Simulation code continues to call its direct providers.
func describe_api() -> Dictionary:
	return preload("api_description.gd").describe_providers(registered_providers())

static func valid_provider(capability: String, identity: String, value: Variant) -> bool:
	return Manifest.valid_id(capability) and Manifest.valid_id(identity) and (value is Dictionary or value is Object) and value != null

func _rollback(staged: Dictionary, reason: String) -> Dictionary:
	var ids: Array = staged.keys(); ids.reverse()
	for identity: String in ids:
		staged[identity].context._revoke()
		var instance: Variant = staged[identity].instance
		if instance != null and instance.has_method("deactivate"): instance.deactivate()
	_pending = {}; _busy = false
	return _failure(reason)

func _failure(reason: String) -> Dictionary:
	var result := Manifest.failure(reason); diagnostics.append(result); return result

## A domain consumer can defer removing packages while it owns live resources.
## Guards must be synchronous, side-effect-free readiness probes. They receive
## the entire dependency closure before any state owner or provider is revoked.
func guard_removal(callback: Callable) -> bool:
	if _busy or not callback.is_valid(): return false
	if callback in _removal_guards: return true
	_removal_guards = _removal_guards.filter(func(guard: Callable): return guard.is_valid())
	if _removal_guards.size() >= 128: return false
	_removal_guards.append(callback); return true

func unguard_removal(callback: Callable) -> void:
	if not _busy: _removal_guards.erase(callback)
