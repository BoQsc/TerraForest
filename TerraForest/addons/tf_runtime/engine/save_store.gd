# SPDX-License-Identifier: 0BSD
extends RefCounted
## Generic ownership and immutable capture boundary. NativeWorldArchive still
## packs/checksums/publishes bytes; the terrain adapter owns its existing worker.
const State = preload("../api/state_provider.gd")
signal state_changed(identity:String)
var _notifications:Dictionary={}
var providers: Dictionary = {}
var last_capture: Dictionary = {}
var restored_epoch := -1
var restoring := false
var restore_ok := true
var _retained: Dictionary = {}
var _states: Dictionary = {}
var _restore_names: Array = []
var _restore_sections: Dictionary = {}
var _restore_cursor := 0
var _restore_epoch := -1
var _revision := 0
var _busy := false

## Legacy setup transaction, preserving names, validators and empty snapshots.
func register_components(components: Array[Dictionary]) -> bool:
	if _busy or restoring or components.is_empty() or providers.size() + components.size() > 127: return false
	var staged: Dictionary = {}
	for entry: Dictionary in components:
		for key: String in ["name", "capture", "restore", "validator", "empty"]:
			if not entry.has(key): return false
		if not entry.name is String: return false
		var name: String = entry.name
		if providers.has(name) or _states.has(name) or staged.has(name) or name == "terrain" or name.length() > 48 or name.to_lower() != name or name.to_utf8_buffer().size() != name.length() or not name.is_valid_identifier(): return false
		if not entry.capture is Callable or not entry.restore is Callable or not entry.validator is RefCounted or not entry.empty is PackedByteArray: return false
		if not entry.capture.is_valid() or not entry.restore.is_valid() or not entry.validator.has_method("validate_snapshot") or not entry.validator.validate_snapshot(entry.empty): return false
		staged[name] = {"capture": entry.capture, "restore": entry.restore, "validator": entry.validator, "empty": entry.empty}
	if _section_count(staged, _retained) > _section_limit(): return false
	providers.merge(staged); _revision += 1
	return true

## Read the actual native bound; no second manually maintained archive schema.
static func _section_limit() -> int:
	if not ClassDB.class_exists("NativeWorldArchive"):
		GDExtensionManager.load_extension("res://addons/tf_runtime/tf_runtime.gdextension")
	if not ClassDB.class_exists("NativeWorldArchive") or not ClassDB.class_get_integer_constant_list("NativeWorldArchive").has("MAX_SECTIONS"): return 0
	return ClassDB.class_get_integer_constant("NativeWorldArchive","MAX_SECTIONS")-1 # Terrain owns one section.

func _section_count(additions: Dictionary, retained: Dictionary) -> int:
	var names := {}
	for group: Dictionary in [retained, providers, _states, additions]:
		for name: String in group: names[name] = true
	return names.size()

func capture() -> Dictionary:
	if restoring or not restore_ok or _busy: return {"epoch": -1, "sections": {}}
	var sections := _retained.duplicate()
	var measurements: Dictionary = {}; var began := Time.get_ticks_usec()
	for name: String in providers:
		if providers[name].capture.is_valid():
			var started := Time.get_ticks_usec(); sections[name] = providers[name].capture.call()
			measurements[name] = {"us": Time.get_ticks_usec() - started, "bytes": sections[name].size() if sections[name] is PackedByteArray else -1}
			if sections[name] is RefCounted:
				measurements[name].object_id = str(sections[name].get_instance_id())
				measurements[name].object_class = sections[name].get_class()
	for name: String in _states:
		var record := _capture_state(_states[name].provider, name)
		if not record.ok: return {"epoch": -1, "sections": {}}
		sections[name] = record.bytes
	last_capture = {"total_us": Time.get_ticks_usec() - began, "sections": measurements}
	return {"epoch": restored_epoch, "sections": sections}

## Validate owned envelopes before touching any provider. Unknown optional bytes
## and their references stay exact, including schema versions we cannot restore.
func begin_restore(sections: Dictionary, epoch: int) -> bool:
	if _busy or restoring: return false
	var candidate := sections.duplicate(); candidate.erase("terrain")
	if _section_count({}, candidate) > _section_limit(): return _reject_restore()
	for name: String in candidate:
		if name.begins_with("package_") and name.length() == 48:
			if not candidate[name] is PackedByteArray: return _reject_restore()
			# A legacy opaque section can have any valid archive name. Claim only
			# our marked envelope, or a section already owned by a live provider.
			var bytes: PackedByteArray = candidate[name]
			if not _states.has(name) and (bytes.size() < 4 or bytes.decode_u32(0) != 0x53504654): continue
			var record := State.decode_record(candidate[name], _states.has(name))
			if not record.ok or State.section_name(record.identity) != name: return _reject_restore()
			if not _states.has(name):
				if record.required: return _reject_restore()
			elif record.identity != _states[name].provider.identity or not _states[name].provider.validate_state(record.payload, record.schema): return _reject_restore()
	_retained = candidate; _restore_sections = candidate
	_restore_names = providers.keys(); _restore_cursor = 0; _restore_epoch = epoch
	restoring = true; restore_ok = true
	for name: String in _states:
		if candidate.has(name):
			var record := State.decode_record(candidate[name])
			if not _restore_state(_states[name].provider, record): restore_ok = false
	_revision += 1
	return restore_ok

func _reject_restore() -> bool:
	restore_ok = false
	return false

func advance_restore(budget_us: int, prepared: Dictionary = {}, on_stage: Callable = Callable()) -> bool:
	if not restoring: return true
	var began := Time.get_ticks_usec()
	while _restore_cursor < _restore_names.size():
		var name: String = _restore_names[_restore_cursor]; _restore_cursor += 1
		if providers[name].restore.is_valid():
			var started := Time.get_ticks_usec(); var owner: Object = providers[name].restore.get_object()
			var value: Variant = prepared.get(name)
			var restored: bool = owner.restore_prepared_snapshot(value) if value != null and owner.has_method("restore_prepared_snapshot") else providers[name].restore.call(_restore_sections.get(name, providers[name].empty))
			if not restored: restore_ok = false
			if on_stage.is_valid(): on_stage.call("restore " + name, (Time.get_ticks_usec() - started) / 1000.0)
		else: restore_ok = false
		if budget_us > 0 and Time.get_ticks_usec() - began >= budget_us: break
	if _restore_cursor < _restore_names.size(): return false
	# Active owners replace their snapshots. Retaining their old serialized data
	# here would keep an unnecessary second loaded-world snapshot alive forever.
	if restore_ok:
		for name: String in providers: _retained.erase(name)
		for name: String in _states: _retained.erase(name)
	restored_epoch = _restore_epoch; restoring = false; _restore_names = []; _restore_sections = {}
	return true

## Prepare only newly activated provider objects. No state registry is published
## until every package in the host's dependency transaction can activate.
func prepare_activation(scopes: Array) -> Dictionary:
	if _busy or restoring or not restore_ok: return {"ok": false, "reason": "Save store unavailable"}
	_busy = true
	var additions := {}
	for scope: RefCounted in scopes:
		for provider: RefCounted in scope._states:
			var name := State.section_name(provider.identity)
			if _states.has(name) or additions.has(name) or providers.has(name) or not provider.identity.begins_with(scope.package_id + "."):
				_busy = false; return {"ok": false, "reason": "Duplicate or foreign state identity"}
			if _retained.has(name):
				var record := State.decode_record(_retained[name])
				if not record.ok or record.identity != provider.identity or not provider.validate_state(record.payload, record.schema) or not _restore_state(provider, record):
					_busy = false; return {"ok": false, "reason": "Saved state rejected; original bytes retained"}
			elif not _capture_state(provider).ok:
				_busy = false; return {"ok": false, "reason": "Invalid initial state"}
			additions[name] = {"owner": scope.package_id, "provider": provider}
	if _section_count(additions, _retained) > _section_limit():
		_busy = false; return {"ok": false, "reason": "Archive section limit"}
	_busy = false
	return {"ok": true, "revision": _revision, "additions": additions}

func commit_activation(plan: Dictionary) -> bool:
	if not plan.get("ok", false) or plan.revision != _revision or _busy: return false
	_states.merge(plan.additions)
	for name: String in plan.additions: _retained.erase(name);_watch(name)
	_revision += 1
	return true

func prepare_removal(owners: Array) -> Dictionary:
	if _busy or restoring or not restore_ok: return {"ok": false, "reason": "Save store unavailable"}
	_busy = true
	var captured := {}
	for name: String in _states:
		if _states[name].owner not in owners: continue
		var record := _capture_state(_states[name].provider, name)
		if not record.ok:
			_busy = false; return {"ok": false, "reason": "State capture rejected; provider remains active"}
		captured[name] = record.bytes
	_busy = false
	return {"ok": true, "revision": _revision, "captured": captured}

func commit_removal(plan: Dictionary) -> bool:
	if not plan.get("ok", false) or plan.revision != _revision or _busy: return false
	for name: String in plan.captured:
		_unwatch(name);_retained[name] = plan.captured[name]; _states.erase(name)
	_revision += 1
	return true

func _capture_state(provider: RefCounted, expected_name: String = "") -> Dictionary:
	var payload: PackedByteArray = provider.capture_state()
	if not provider.validate_state(payload, provider.schema_version): return {"ok": false}
	var encoded := State.encode_record(provider, payload)
	return {"ok": not encoded.is_empty() and (expected_name.is_empty() or State.section_name(provider.identity) == expected_name), "bytes": encoded}

func _restore_state(provider: RefCounted, record: Dictionary) -> bool:
	provider.references = record.references.duplicate()
	provider.required = record.required
	return provider.restore_state(record.payload, record.schema)

## Session teardown only. Live removal must use prepare/commit_removal; the
## session owner drains its final save before closing the package host.
func release_owners(owners: Array) -> void:
	for name: String in _states.keys():
		if _states[name].owner in owners: _unwatch(name);_states.erase(name)
	_revision += 1

func close() -> void:
	for name:String in _states.keys():_unwatch(name)
	_states.clear(); providers.clear(); _retained.clear(); _restore_sections.clear(); _restore_names.clear()

func _watch(name:String)->void:
	var reference:=weakref(self)
	var callback:=func():
		var owner:RefCounted=reference.get_ref()
		if owner!=null:owner._provider_changed(name)
	_notifications[name]=callback;_states[name].provider.changed.connect(callback)
func _unwatch(name:String)->void:
	if not _notifications.has(name):return
	var provider:RefCounted=_states[name].provider;var callback:Callable=_notifications[name]
	if provider.changed.is_connected(callback):provider.changed.disconnect(callback)
	_notifications.erase(name)
func _provider_changed(name:String)->void:
	if restoring or _busy or not restore_ok or not _states.has(name):return
	var provider:RefCounted=_states[name].provider
	if State.section_name(provider.identity)==name:state_changed.emit(provider.identity)
