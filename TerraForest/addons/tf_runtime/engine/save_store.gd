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
var _validation_sections:Dictionary={}

## Read-only envelope for this exact registered owner while a compound restore
## validates or installs. Schema owners can prepare native views without
## changing the live catalog or relying on another provider's restore order.
func restore_record(provider:RefCounted)->Dictionary:
	if not provider is State:return {"ok":false}
	var name:=State.section_name(provider.identity)
	if not _states.has(name) or _states[name].provider!=provider:return {"ok":false}
	var sections:Dictionary=_validation_sections if not _validation_sections.is_empty() else _restore_sections if restoring else {}
	if not sections.has(name):return {"ok":false}
	var record:=State.decode_record(sections[name])
	return record if record.ok and record.identity==provider.identity else {"ok":false}

## Freeze registered schema suppliers and native validator blueprints before
## the load worker starts. Saved envelopes prepare isolated validation views;
## live owners are restored only after the entire snapshot has been admitted.
func snapshot_validation(validators:Dictionary)->RefCounted:
	var sources:Array=[]
	for name:String in _states:
		var provider:RefCounted=_states[name].provider
		if provider.has_method("snapshot_schema"):sources.append({"section":name,"identity":provider.identity,"factory":provider.snapshot_schema()})
	return SnapshotValidation.new(validators,sources)

class SnapshotValidation extends RefCounted:
	var _sources:Array
	var _validators:Dictionary={}
	var _valid:=true
	func _init(validators:Dictionary,sources:Array)->void:
		_sources=sources
		for name:String in validators:
			var owner:RefCounted=validators[name];var accepted:=""
			for method:Dictionary in owner.get_method_list():
				if method.name=="schema_view" and method.args.size()==1 and method.default_args.size()==1:
					accepted=String(method.args[0].get("class_name",""));break
			var view:RefCounted=owner.schema_view() if not accepted.is_empty() else owner
			if view==null:_valid=false
			_validators[name]={"owner":view,"schema_type":accepted}
	func prepare(sections:Dictionary)->Dictionary:
		if not _valid:return {"ok":false,"reason":"Native validation blueprint unavailable"}
		var schemas:Array=[]
		for source:Dictionary in _sources:
			if source.factory==null:return {"ok":false,"reason":"Schema supplier unavailable"}
			var record:Dictionary={"ok":false}
			if sections.has(source.section):
				record=State.decode_record(sections[source.section],true)
				if not record.ok or record.identity!=source.identity:return {"ok":false,"reason":"Saved schema envelope rejected"}
			var schema:RefCounted=source.factory.prepare(record)
			if schema==null:return {"ok":false,"reason":"Saved schema contract rejected"}
			schemas.append(schema)
		var result:Dictionary={}
		for name:String in _validators:
			var binding:Dictionary=_validators[name];var view:RefCounted=binding.owner
			for schema:RefCounted in schemas:
				if not binding.schema_type.is_empty() and schema.is_class(binding.schema_type):
					view=view.schema_view(schema)
					if view==null:return {"ok":false,"reason":"Native schema contract conflict: "+name}
			result[name]=view
		return {"ok":true,"validators":result}

## Explicit public-owner policy, resolved through the actual save registrations.
## This selects a pinned snapshot, never recaptures a changing live owner. The
## owner declares disclosure once; unknown/dormant sections stay private.
## Terrain has its separate native storage owner and is not registered here.
func public_sections(snapshot: Dictionary) -> Dictionary:
	var projection: RefCounted=public_projection()
	return projection.select(snapshot) if projection!=null else {"ok":false}

## Freeze only declared section identities on the main thread. A source worker
## can then select its pinned archive without reading a live registration graph.
## This policy is generated from the real registrations, never a second list.
func public_projection() -> RefCounted:
	if _busy or restoring or not restore_ok: return null
	var fields: Dictionary={}
	for name: String in providers:
		var capture: Callable = providers[name].capture
		var owner: Object = capture.get_object()
		if owner == null or not capture.is_valid() or not providers[name].public_state: continue
		fields[name]=""
	for name: String in _states:
		var provider: RefCounted = _states[name].provider
		if not provider is State or not provider.public_state: continue
		fields[name]=provider.identity
	return PublicProjection.new(fields)

class PublicProjection extends RefCounted:
	var _fields: Dictionary
	func _init(fields: Dictionary) -> void: _fields=fields.duplicate()
	func select(snapshot: Dictionary) -> Dictionary:
		var selected: Dictionary={}
		for name: String in _fields:
			if not snapshot.get(name) is PackedByteArray: return {"ok":false}
			if not _fields[name].is_empty():
				var record: Dictionary=State.decode_record(snapshot[name],false)
				if not record.ok or record.identity!=_fields[name]: return {"ok":false}
			selected[name]=snapshot[name]
		return {"ok":true,"sections":selected}

## Legacy setup transaction, preserving names, validators and empty snapshots.
func register_components(components: Array[Dictionary]) -> bool:
	if providers.size() + components.size() > 127: return false
	return register_world_components(components)

## The regional world owns model and door sections independently of legacy
## setup. Live owners and additions must be disjoint. Only dormant names
## can overlap, so build a union only when some were actually restored.
func register_world_components(components: Array[Dictionary]) -> bool:
	if _busy or restoring or components.is_empty(): return false
	var limit:=_section_limit()
	if providers.size()+_states.size()+components.size()>limit:return false
	var staged: Dictionary = {}
	for entry: Dictionary in components:
		for key: String in ["name", "capture", "restore", "validator", "empty"]:
			if not entry.has(key): return false
		if not entry.name is String: return false
		var name: String = entry.name
		if providers.has(name) or _states.has(name) or staged.has(name) or name == "terrain" or name.length() > 48 or name.to_lower() != name or name.to_utf8_buffer().size() != name.length() or not name.is_valid_identifier(): return false
		if not entry.capture is Callable or not entry.restore is Callable or not entry.validator is RefCounted or not entry.empty is PackedByteArray: return false
		if not entry.capture.is_valid() or not entry.restore.is_valid() or not entry.validator.has_method("validate_snapshot") or not entry.validator.validate_snapshot(entry.empty): return false
		if not entry.get("public_state",false) is bool: return false
		staged[name] = {"capture": entry.capture, "restore": entry.restore, "validator": entry.validator, "empty": entry.empty, "public_state":entry.get("public_state",false)}
	if not _retained.is_empty() and _section_count(staged, _retained)>limit:return false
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
	# Preflight every live state owner before capturing any section. An empty
	# result defers the existing caller; invalid state retains its error epoch.
	for entry: Dictionary in _states.values():
		var owner: RefCounted=entry.provider
		if owner.has_method("quiesce") and owner.quiesce()!=true: return {}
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
	_validation_sections=candidate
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
	_validation_sections={}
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
	_validation_sections={}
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
			if not restored:
				restore_ok = false
				push_error("Save component restore rejected: " + name)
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
	_validation_sections={}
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
