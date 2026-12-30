extends RefCounted
## Main-thread registration/capture only. Packing, checksums, validation and disk
## publication run in native code on the terrain-owned worker.
var compact_initial:=false # Complete native record batch for the first generated root.
const SaveStore = preload("res://addons/tf_runtime/engine/save_store.gd")
var store: RefCounted
var last_capture: Dictionary:
	get: return store.last_capture
var _restoring: bool:
	get: return store.restoring
var _providers: Dictionary:
	get: return store.providers
var _terrain: Node
var _region_structures := false
var _metadata_first := false
var _model_metadata_first := false
var location_baselines:RefCounted
var _baselines_bound:=false

func _init(shared_store: RefCounted = null) -> void:
	store = shared_store if shared_store != null else SaveStore.new()

func _bind_location_baselines()->bool:
	if _baselines_bound:return true
	if _terrain==null:return false
	_baselines_bound=location_baselines.configure_world(ProjectSettings.globalize_path(_terrain.backend.save_path),_terrain.backend.readonly_snapshot or _terrain.backend.temporary)
	return _baselines_bound

func initialize_location_baselines()->bool:
	if not _bind_location_baselines() or not _terrain.world_ready or not _terrain.snapshot_restore_ok or _restoring:return false
	if FileAccess.file_exists(_terrain.backend.save_path):return false
	return location_baselines.initialize_world(Crypto.new().generate_random_bytes(32))

## Explicit writable-host preparation for older saves. Loading/joining never
## calls this. Reuse the native identity manifest without fabricating originals.
func ensure_session_identity()->bool:
	if _terrain==null or not _terrain.world_ready or not _terrain.snapshot_restore_ok or _restoring or _terrain.backend.public_cache!=null:return false
	if not _bind_location_baselines():return false
	if location_baselines.world_identity().size()==32:return true
	if _terrain.backend.readonly_snapshot or _terrain.backend.temporary:return false
	if not location_baselines.initialize_world(Crypto.new().generate_random_bytes(32)):return false
	_terrain.changed_since_save=true
	return true

func _restore_location_baselines(data:PackedByteArray)->bool:
	# Public session snapshots deliberately omit the host's private reset archives.
	# Keep this owner unconfigured: the client receives no filesystem capability
	# and cannot infer a personal-world path from a content-addressed cache file.
	if _terrain!=null and _terrain.backend.public_cache!=null:return data.is_empty()
	return _bind_location_baselines() and location_baselines.restore_storage_snapshot(data)

func enable_region_structures(metadata_first: bool = false, model_metadata_first: bool = false) -> bool:
	if _terrain != null or not _providers.has("structures") or not ClassDB.class_exists("NativeRegionWorldArchive"):
		return false
	if model_metadata_first and not metadata_first:
		return false
	_model_metadata_first = model_metadata_first
	_region_structures = true
	_metadata_first = metadata_first
	return true

func register_component(name: String, capture: Callable, restore: Callable, validator: RefCounted, empty: PackedByteArray, public_state: bool = false) -> bool:
	return register_components([{"name":name,"capture":capture,"restore":restore,"validator":validator,"empty":empty,"public_state":public_state}])

# Setup-only transaction: validate all entries before publishing any provider.
func register_components(components: Array[Dictionary]) -> bool:
	return _terrain == null and store.register_world_components(components)

func attach(terrain: Node) -> Error:
	if _terrain != null or terrain.world_ready or terrain._started:
		return ERR_ALREADY_IN_USE
	if not ClassDB.class_exists("NativeWorldArchive"):
		GDExtensionManager.load_extension("res://addons/tf_runtime/tf_runtime.gdextension")
	if not ClassDB.class_exists("NativeWorldArchive"):
		return ERR_CANT_OPEN
	if not ClassDB.class_exists("NativeLocationBaselineStore"):
		GDExtensionManager.load_extension("res://addons/world_runtime/world_runtime.gdextension")
	if not ClassDB.class_exists("NativeLocationBaselineStore"):
		return ERR_CANT_OPEN
	location_baselines=ClassDB.instantiate("NativeLocationBaselineStore")
	if location_baselines==null or not register_component("location_baselines_v1",location_baselines.capture_storage_snapshot,_restore_location_baselines,location_baselines,PackedByteArray()):return ERR_CANT_CREATE
	var archive: RefCounted = ClassDB.instantiate("NativeWorldArchive")
	if _region_structures:
		var adapter: RefCounted = ClassDB.instantiate("NativeRegionWorldArchive")
		if not adapter.configure(archive,_providers["structures"]["validator"],_metadata_first,_model_metadata_first,compact_initial):
			return ERR_INVALID_PARAMETER
		archive = adapter
	_terrain = terrain
	terrain.backend.snapshot_codec = archive
	terrain.backend.snapshot_capture = _capture
	for name: String in _providers:
		var owner=_providers[name]["restore"].get_object()
		if owner!=null and owner.has_method("snapshot_preparer") and owner.has_method("restore_prepared_snapshot"):
			var preparer:RefCounted=owner.snapshot_preparer()
			if preparer!=null:terrain.backend.snapshot_preparers[name]=preparer
		terrain.backend.snapshot_validators[name] = archive if _region_structures and name == "structures" else _providers[name]["validator"]
	terrain.backend.snapshot_validation=store.snapshot_validation(terrain.backend.snapshot_validators)
	if terrain.has_method("configure_snapshot_restore"):
		terrain.configure_snapshot_restore(_begin_restore,_advance_restore)
	else:terrain.snapshot_restored.connect(_restore)
	return OK

func _capture() -> Dictionary:
	if _terrain != null and not _terrain.snapshot_restore_ok: return {"epoch": -1, "sections": {}}
	return store.capture()

func _begin_restore(sections: Dictionary, epoch_id: int) -> void:
	if not store.begin_restore(sections, epoch_id): _terrain.snapshot_restore_ok = false

func _advance_restore(budget_us: int) -> bool:
	var on_stage := Callable(_terrain, "_record_stage") if _terrain.has_method("_record_stage") else Callable()
	var complete: bool = store.advance_restore(budget_us, _terrain.prepared_snapshot_components, on_stage)
	if not store.restore_ok: _terrain.snapshot_restore_ok = false
	return complete

func _restore(sections: Dictionary, epoch_id: int) -> void:
	_begin_restore(sections, epoch_id)
	_advance_restore(0)
