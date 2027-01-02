extends Node3D
signal changed
signal vegetation_changed(bounds: AABB)
signal obstacles_changed(bounds: AABB)
var _block_change_bounds:=AABB()
var _block_content_revision:=0
## Scene/persistence integration only. Storage, validation and rendering are native.
var generation_only:=false
var collision_only:=false # Explicit authority role; ordinary/generation defaults stay intact.
var blocks: Node3D
var _models: Dictionary = {}
var object_definitions: Dictionary = {}
var resident_lights: Node3D
var _model_list: Array = []
var _external_models:Dictionary={}
var _external_model_list:Array=[]
var _all_model_list:Array=[]
var _empty_models: Dictionary = {}
var _optional_models := PackedStringArray()
var _empty_blocks := PackedByteArray()
var _codec: RefCounted
var _queries: RefCounted
var _sealed := false
var _dirty := true
var _cached_snapshot := PackedByteArray()
var _cached_storage := PackedByteArray()
var _cached_save:RefCounted
var _storage_checkpoint := PackedByteArray()
var _model_checkpoints: Dictionary = {}
var _pager: RefCounted
var _exclusion_archive: RefCounted
var _model_scheduler: RefCounted
var _model_paging_archive: RefCounted
var _model_paging_draining := false
var _model_paging_assets: Array[String] = []
var _model_paging_failures := 0
var _model_paging_last_failure: Dictionary = {}
var _model_horizon: Node

func enable_model_horizon(archive: RefCounted) -> bool:
	if _model_horizon != null:return true
	if not seal() or archive == null or not archive.region_read_stats().running:return false
	var checkpoints:Dictionary={}
	for id:String in _models:
		var checkpoint:PackedByteArray=_model_checkpoints.get(id,PackedByteArray())
		if checkpoint.is_empty():checkpoint=archive.published_model_index(id).get("checkpoint",PackedByteArray())
		checkpoints[id]=checkpoint
	var horizon:Node=ClassDB.instantiate("NativeModelHorizon")
	if not horizon.configure(archive,_model_list,checkpoints):
		horizon.free()
		return false
	_model_horizon=horizon
	horizon.name="WorldModelHorizon"
	add_child(horizon)
	if OS.get_cmdline_user_args().has("--model-shadow-batches"):set_model_shadow_batches(true)
	return true

func set_model_shadow_batches(enabled:bool)->bool:
	if _model_horizon==null:return false
	if not enabled:return _model_horizon.set_shadow_batching_enabled(false)
	var renderer=preload("res://addons/structures/pack_render_mesh.gd")
	return _model_horizon.set_shadow_batching_enabled(true,[renderer.common_shader(BaseMaterial3D.CULL_BACK),renderer.common_shader(BaseMaterial3D.CULL_DISABLED)])

func stop_model_horizon() -> void:
	if _model_horizon != null:
		_model_horizon.clear()
		_model_horizon.free()
		_model_horizon=null

func model_horizon_stats() -> Dictionary:
	return _model_horizon.statistics() if _model_horizon != null else {"active":false,"ready":false,"error":"","records":0,"rendered":0,"pages":0,"pending_regions":0,"pending_uploads":0,"charged_bytes":0,"byte_limit":128*1024*1024}

func enable_model_paging(archive: RefCounted, history: RefCounted) -> bool:
	if _model_scheduler != null:
		return not _model_paging_draining
	if not seal() or archive == null or history == null or not archive.region_read_stats().running:
		return false
	var scheduler: RefCounted = ClassDB.instantiate("NativeModelTransferScheduler")
	if not scheduler.configure(archive,history,8,64*1024*1024):
		return false
	var registered: Array[String] = []
	for id: String in _models:
		var checkpoint: PackedByteArray = _model_checkpoints.get(id,PackedByteArray())
		var committed: Dictionary = archive.published_model_index(id)
		if checkpoint.is_empty() and not committed.is_empty():
			checkpoint = committed.checkpoint
		if checkpoint.is_empty() and _models[id].region_stats().unloaded_regions == 0:
			continue # Unsaved/new assets become eligible after their first save.
		if not scheduler.register_collection(id,_models[id],checkpoint):
			for previous: String in registered:
				scheduler.unregister_collection(previous)
			return false
		registered.append(id)
	_model_scheduler = scheduler
	_model_paging_archive = archive
	_model_paging_assets = registered
	_model_paging_draining = false
	return true

func step_model_paging(world_focus: Vector3, load_radius: float = 384, unload_radius: float = 512) -> Dictionary:
	if _model_scheduler == null:
		return {"active":false,"drained":true,"failed_transfers":_model_paging_failures}
	if not _model_paging_draining:
		_model_scheduler.select_focus(world_focus,load_radius,unload_radius)
	# Small regions can exhaust the operation guard before the CPU-time budget.
	# Keep time, record and byte budgets; allow more cheap state transitions.
	_model_scheduler.tick(256,65536,500,16)
	for result: Dictionary in _model_scheduler.poll(8):
		if result.result == "failed":
			_model_paging_failures += 1
			_model_paging_last_failure = result.duplicate(true)
	var state: Dictionary = _model_scheduler.stats()
	state["active"] = true
	state["drained"] = _model_paging_draining and state.jobs == 0
	state["failed_transfers"] = _model_paging_failures
	state["last_failure"] = _model_paging_last_failure
	return state

func drain_model_paging() -> bool:
	if _model_scheduler == null:
		return true
	if not _model_paging_draining:
		if not _model_scheduler.set_epoch(_model_scheduler.stats().epoch+1):
			return false
		_model_paging_draining = true
	return _model_scheduler.stats().jobs == 0

func resume_model_paging() -> bool:
	if _model_scheduler == null or not _model_paging_draining or _model_scheduler.stats().jobs != 0:
		return false
	# Called once at a save boundary, not per frame. No hot-path selection in script.
	for id: String in _models:
		var committed: Dictionary = _model_paging_archive.published_model_index(id)
		if committed.is_empty():
			continue
		if not id in _model_paging_assets:
			if not _model_scheduler.register_collection(id,_models[id],committed.checkpoint):
				return false
			_model_paging_assets.append(id)
		if not _model_scheduler.refresh_checkpoint(id):
			return false
		_model_checkpoints[id] = _model_scheduler.get_checkpoint(id)
	_model_paging_draining = false
	return true

func finish_model_paging() -> bool:
	if _model_scheduler == null:
		return true
	if not _model_paging_draining or _model_scheduler.stats().jobs != 0:
		return false
	for id: String in _model_paging_assets:
		_model_checkpoints[id] = _model_scheduler.get_checkpoint(id)
		if not _model_scheduler.unregister_collection(id):
			return false
	_model_scheduler = null
	_model_paging_archive = null
	_model_paging_assets.clear()
	return true

func enable_region_paging(archive: RefCounted, load_radius: float = 384, unload_radius: float = 512, chunk_limit: int = 1536) -> bool:
	if _pager != null:
		return true
	if not seal():
		return false
	var pager: RefCounted = ClassDB.instantiate("NativeBlockPager")
	if not pager.configure(blocks,archive,load_radius,unload_radius,chunk_limit):
		return false
	_pager = pager
	_exclusion_archive = archive
	return true

func step_region_paging(world_focus: Vector3) -> bool:
	if _pager == null:
		return false
	var ok: bool = _pager.step(world_focus,_storage_checkpoint)
	if not ok:
		return false
	var checkpoint: PackedByteArray = _pager.get_checkpoint()
	if checkpoint != _storage_checkpoint:
		_storage_checkpoint = checkpoint
		_cached_storage = PackedByteArray()
		_cached_save=null
	return ok

func region_paging_stats() -> Dictionary:
	return _pager.stats() if _pager != null else {"active":false}

func stop_region_paging() -> void:
	if _queries != null:
		_queries.clear_exclusion_cache()
		_queries.configure_archive(null,PackedByteArray())
	_exclusion_archive = null
	if _pager != null:
		_pager.stop()
		_pager = null

func _exit_tree() -> void:
	stop_model_horizon()
	stop_region_paging()
	# Exceptional teardown only. Normal save/reload callers drain in frame slices.
	_model_scheduler = null

func _mark_dirty() -> void:
	_snapshot_changed()
	var bounds:=_block_change_bounds;_block_change_bounds=AABB()
	var revision:int=blocks.survey_content_revision_id()
	if revision==_block_content_revision:return
	_block_content_revision=revision
	vegetation_changed.emit(bounds)
	obstacles_changed.emit(bounds)
	changed.emit()

func _block_cells_changed(bounds: AABB) -> void:
	_block_change_bounds=blocks.global_transform*bounds

func _snapshot_changed() -> void:
	_dirty = true
	_cached_storage = PackedByteArray()
	_cached_save=null

func _exclusion_changed(bounds:AABB=AABB()) -> void:
	_snapshot_changed()
	vegetation_changed.emit(bounds)
	changed.emit()

func overlap_mask(transforms: Array[Transform3D], bounds: AABB) -> PackedByteArray:
	if not prepare():
		return PackedByteArray()
	_queries.configure_archive(_exclusion_archive,_storage_checkpoint)
	return _queries.overlap_mask(blocks,_all_model_list,transforms,bounds)

func exclusion_stats() -> Dictionary:
	return _queries.exclusion_stats() if _queries != null else {"state":"unavailable","pending":0,"pages":0,"bytes":0}

func prepare() -> bool:
	if blocks != null:
		return true
	if not ClassDB.class_exists("NativeStructuresSnapshot"):
		if GDExtensionManager.load_extension("res://addons/structures/structures.gdextension") != OK:
			return false
	blocks = ClassDB.instantiate("NativeBlockWorld")
	if collision_only:
		if not blocks.configure_collision_only():blocks.free();blocks=null;return false
	else:preload("res://addons/structures/building_lod.gd").apply(blocks)
	if not collision_only and not preload("res://addons/structures/material_startup.gd").prepare(blocks):
		blocks.free();blocks=null;return false
	blocks.name = "Blocks"
	add_child(blocks)
	blocks.changed.connect(_mark_dirty)
	blocks.cells_changed.connect(_block_cells_changed)
	_empty_blocks = blocks.capture_snapshot()
	_codec = ClassDB.instantiate("NativeStructuresSnapshot")
	_queries = ClassDB.instantiate("NativeStructureQueries")
	return true

func set_model_focus(world_position: Vector3) -> void:
	if resident_lights != null: resident_lights.set_focus(world_position)
	for collection: Node3D in _all_model_list:
		collection.set_collision_focus(world_position)
		collection.set_render_focus(world_position)

func register_model(asset_id: String, mesh: Mesh, optional: bool = false) -> Node3D:
	if mesh==null or _sealed or _models.has(asset_id) or _models.size() >= 256 or not prepare():
		return null
	# Small ordinary props (doors, windows, furniture) share bounded visual pages.
	# Explicit asset policy wins; large models retain finer spatial culling.
	var size:=mesh.get_aabb().size
	if not mesh.has_meta("world_render_region_span") and maxf(size.x,maxf(size.y,size.z))<=4.0:
		mesh.set_meta("world_render_region_span",2)
	var collection: Node3D = ClassDB.instantiate("NativeStaticBatch")
	if generation_only or collision_only:collection.configure_collision_only()
	if not collection.configure_asset(asset_id,mesh):
		collection.free()
		return null
	collection.lock_asset_identity()
	collection.configure_render_streaming(true,384,128,4*1024*1024,2,256*1024)
	_models[asset_id] = collection
	_model_list.append(collection)
	_all_model_list.append(collection)
	_empty_models[asset_id] = collection.capture_snapshot()
	if optional:_optional_models.append(asset_id)
	add_child(collection)
	collection.changed.connect(_snapshot_changed)
	collection.exclusion_region_changed.connect(_exclusion_changed)
	collection.obstacles_changed.connect(func(bounds:AABB):obstacles_changed.emit(bounds))
	return collection

func model(asset_id: String) -> Node3D:
	return _models.get(asset_id,_external_models.get(asset_id))

func arrival_visual_bounds(point:Vector3)->AABB:
	return AABB(point-Vector3(128,128,128),Vector3(256,256,256))

func is_model_render_region_ready(bounds: AABB) -> bool:
	for collection:Node3D in _external_model_list:
		if not collection.is_render_region_ready(bounds):return false
	if _model_horizon != null:return _model_horizon.is_region_ready(bounds)
	for collection in _model_list:
		if not collection.is_render_region_ready(bounds):return false
	return true

func is_collision_region_ready(bounds: AABB) -> bool:
	return blocks != null and _queries.is_collision_region_ready(blocks,_all_model_list,bounds)

func seal() -> bool:
	if _sealed:
		return true
	if not prepare():return false
	var ids:=PackedStringArray(_models.keys())
	if _optional_models.is_empty():
		if not _codec.configure_assets(ids):return false
	elif not _codec.has_method("configure_with_optional_assets") or not _codec.configure_with_optional_assets(ids,_optional_models):
		return false
	_sealed = true
	_all_model_list.make_read_only()
	return true

func snapshot_validator() -> RefCounted:
	return _codec if seal() else null

func empty_snapshot() -> PackedByteArray:
	return _codec.encode(_empty_blocks,_empty_models) if seal() else PackedByteArray()

func capture_snapshot() -> PackedByteArray:
	if not seal():
		return PackedByteArray()
	if not _dirty:
		return _cached_snapshot.duplicate()
	var block_bytes: PackedByteArray = blocks.capture_snapshot()
	var byte_count := 48+block_bytes.size()
	var models: Dictionary = {}
	for id: String in _models:
		var bytes: PackedByteArray = _models[id].capture_snapshot()
		byte_count += 4+bytes.size()
		if bytes.is_empty() or byte_count > 64*1024*1024:
			return PackedByteArray()
		models[id] = bytes
	_cached_snapshot = _codec.encode(block_bytes,models)
	_dirty = _cached_snapshot.is_empty()
	return _cached_snapshot.duplicate()

func capture_save_snapshot() -> Variant:
	if not seal():return PackedByteArray()
	# Existing immutable byte caches remain cheap. Changed worlds copy canonical
	# native values; the terrain save worker resolves the opaque payload later.
	if not _dirty:return _cached_snapshot.duplicate()
	if not _cached_storage.is_empty():return _cached_storage.duplicate()
	if _cached_save==null:_cached_save=_codec.capture_save_snapshot(blocks,_models,_storage_checkpoint)
	return _cached_save

func capture_storage_snapshot() -> PackedByteArray:
	if not seal():
		return PackedByteArray()
	# Retain the ordinary bundle for fully resident worlds and legacy consumers.
	var fully_resident: bool=blocks.region_stats().whole_snapshot_available
	for collection: Node3D in _models.values():
		fully_resident=fully_resident and collection.region_stats().unloaded_regions==0
	if fully_resident:
		return capture_snapshot()
	if not _cached_storage.is_empty():
		return _cached_storage.duplicate()
	var state: Dictionary = blocks.capture_storage_state()
	var models: Dictionary = {}
	var byte_count: int = 56+_storage_checkpoint.size()+state.resident.size()+state.unavailable_keys.size()/3*44
	for id: String in _models:
		var bytes: PackedByteArray = _models[id].capture_snapshot()
		if _models[id].region_stats().unloaded_regions>0:
			var model_state: Dictionary=_models[id].capture_storage_state()
			bytes=_codec.encode_model_storage(model_state.resident,model_state.unavailable_keys,model_state.unavailable_checksums)
		byte_count += 4+bytes.size()
		if bytes.is_empty() or byte_count > 64*1024*1024:
			return PackedByteArray()
		models[id] = bytes
	_cached_storage = _codec.encode_storage(state.resident,state.unavailable_keys,state.unavailable_checksums,models,_storage_checkpoint)
	return _cached_storage.duplicate()

func restore_storage_snapshot(bytes: PackedByteArray) -> bool:
	if not seal():
		return false
	# Content owners must hand off protection before replacing a whole world.
	# Reject before changing blocks, caches, or any other model collection.
	for collection: Node3D in _models.values():
		if collection.stats().removal_protected>0: return false
	if _codec.validate_snapshot(bytes):
		return restore_snapshot(bytes)
	var bootstrap: Dictionary = _codec.decode_bootstrap(bytes)
	if bootstrap.get("ok",false):
		var previous: Array=[_storage_checkpoint,_model_checkpoints,_cached_storage,_cached_snapshot,_dirty,_cached_save]
		_storage_checkpoint = bootstrap.checkpoint
		_model_checkpoints = {}
		for id: String in bootstrap.models:
			_model_checkpoints[id] = bootstrap.models[id].slice(16,48)
		_cached_storage = PackedByteArray()
		_cached_snapshot = PackedByteArray()
		_cached_save=null
		_dirty = true
		if not _codec.restore_bootstrap(bytes,blocks,_models):
			_storage_checkpoint=previous[0];_model_checkpoints=previous[1]
			_cached_storage=previous[2];_cached_snapshot=previous[3];_dirty=previous[4]
			_cached_save=previous[5]
			return false
		return true
	var decoded: Dictionary = _codec.decode_storage(bytes)
	if not decoded.get("ok",false):
		return false
	# Save envelopes with partial models must first resolve through the archive.
	# Reject before mutating blocks or any other model collection.
	for id: String in _models:
		if not _models[id].validate_snapshot(decoded.models.get(id,_empty_models[id])):
			return false
	# Native replacement validates both maps before changing either of them.
	if not blocks.restore_storage_state(decoded.resident,decoded.unavailable_keys,decoded.unavailable_checksums):
		return false
	for id: String in _models:
		if not _models[id].restore_snapshot(decoded.models.get(id,_empty_models[id])):
			return false
	_model_checkpoints.clear()
	_storage_checkpoint = decoded.checkpoint
	_cached_storage = bytes.duplicate()
	_cached_save=null
	_cached_snapshot = PackedByteArray()
	_dirty = true
	return true

func restore_snapshot(bytes: PackedByteArray) -> bool:
	if not seal():
		return false
	for collection: Node3D in _models.values():
		if collection.stats().removal_protected>0: return false
	var decoded: Dictionary = _codec.decode(bytes)
	if not decoded.get("ok",false):
		return false
	# Every byte payload and every asset binding was validated before any mutation.
	# Model identities are locked at registration; missing newly added assets restore empty.
	if not blocks.restore_snapshot(decoded.blocks):
		return false
	for id: String in _models:
		if not _models[id].restore_snapshot(decoded.models.get(id,_empty_models[id])):
			return false
	_cached_storage = PackedByteArray()
	_model_checkpoints.clear()
	_cached_save=null
	_storage_checkpoint = PackedByteArray()
	_cached_snapshot = bytes.duplicate()
	_dirty = false
	return true

func model_collections() -> Dictionary:
	return _models.duplicate()

## Optional batches own independent package state. Never append their identities
## to the sealed legacy codec or its archive checkpoints.
func register_external_model(identity:String,collection:Node3D)->bool:
	if identity.is_empty() or _models.has(identity) or _external_models.has(identity) or _external_models.size()>=64 or not is_instance_valid(collection) or collection.get_parent()!=null or collection.get_class()!="NativeStaticBatch" or collection.stats().asset_id!=identity or not prepare():return false
	_external_models[identity]=collection;_external_model_list.append(collection)
	collection.set_meta("dense_layout_collision",true)
	if _sealed:_all_model_list=_all_model_list.duplicate()
	_all_model_list.append(collection)
	if _sealed:_all_model_list.make_read_only()
	add_child(collection)
	collection.exclusion_region_changed.connect(_external_exclusion_changed)
	collection.obstacles_changed.connect(_external_obstacles_changed)
	return true
func unregister_external_model(identity:String,collection:Node3D)->bool:
	if _external_models.get(identity)!=collection:return false
	collection.exclusion_region_changed.disconnect(_external_exclusion_changed)
	collection.obstacles_changed.disconnect(_external_obstacles_changed)
	_external_models.erase(identity);_external_model_list.erase(collection)
	if _sealed:_all_model_list=_all_model_list.duplicate()
	_all_model_list.erase(collection)
	if _sealed:_all_model_list.make_read_only()
	remove_child(collection)
	vegetation_changed.emit(AABB());obstacles_changed.emit(AABB());return true
func _external_exclusion_changed(bounds:AABB)->void:vegetation_changed.emit(bounds)
func _external_obstacles_changed(bounds:AABB)->void:obstacles_changed.emit(bounds)
func all_model_collections()->Dictionary:
	var result:=_models.duplicate();result.merge(_external_models);return result
