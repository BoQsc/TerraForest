# SPDX-License-Identifier: 0BSD
# One persistent sleeping worker. It owns the native world; scene nodes stay on the main thread.
extends RefCounted
const Codec = preload("res://addons/volumetric_terrain/mesh_codec.gd")
const EditCommands=preload("res://addons/volumetric_terrain/terrain_edit_commands.gd")

# The accepted write and the interested system's snapshot can arrive in
# either order. Only the second arrival dispatches work. Neither thread waits
# for the other or for a rendered frame; the consumer owns the task on detach.
class EditFieldHandoff:
	extends RefCounted
	var mutex:=Mutex.new()
	var surface:Dictionary={}
	var consumer:Callable
	var task:=-1
	var closed:=false

	func subscribe(callback:Callable)->void:
		mutex.lock()
		if not closed:
			consumer=callback
			_dispatch()
		mutex.unlock()

	func supply(value:Dictionary)->bool:
		mutex.lock()
		if not closed:
			surface=value
			_dispatch()
		var subscribed:=task>=0
		mutex.unlock()
		return subscribed

	func _dispatch()->void:
		if surface.is_empty() or not consumer.is_valid():return
		var sealed:=surface.duplicate()
		sealed.dispatch_us=Time.get_ticks_usec()
		task=WorkerThreadPool.add_group_task(consumer.bind(sealed),1,1,true,"Committed field dependants")
		closed=true
		surface={};consumer=Callable()

	func detach()->int:
		mutex.lock()
		closed=true
		surface={};consumer=Callable()
		var previous:=task
		task=-1
		mutex.unlock()
		return previous

var thread := Thread.new()
var mutex := Mutex.new()
var semaphore := Semaphore.new()
var jobs: Array[Dictionary] = []
signal edit_results_ready
var _edit_notice_pending:=false
var results: Array[Dictionary] = []
var _material_pending: int = 0 # One mutation reservation through result consumption.
var _density_pending: int = 0 # Accepted queries, including unconsumed results.
var _partition_pending: int = 0 # One bounded source/result, including unconsumed output.
var _lake_pending: int = 0 # One builder reservation through completion consumption.
var stopping: bool = false
var temporary: bool = false
var native: Object
var collision_recipes: RefCounted
var _collision_piece_triangles := 1024
var snapshot_terrain: bool = "--snapshot-terrain" in PackedStringArray(ProjectSettings.get_setting("terraforest/session_arguments",OS.get_cmdline_user_args()))
var triangle_page_terrain:bool = "--triangle-page-terrain" in PackedStringArray(ProjectSettings.get_setting("terraforest/session_arguments",OS.get_cmdline_user_args()))
var packed_terrain_upload:bool = "--packed-terrain-upload" in PackedStringArray(ProjectSettings.get_setting("terraforest/session_arguments",OS.get_cmdline_user_args()))
var qualify_surface_owners:bool = "--qualify-surface-owners" in PackedStringArray(ProjectSettings.get_setting("terraforest/session_arguments",OS.get_cmdline_user_args()))
var brick_terrain: bool = "--brick-terrain" in PackedStringArray(ProjectSettings.get_setting("terraforest/session_arguments",OS.get_cmdline_user_args()))
var region_terrain: bool = "--region-terrain" in PackedStringArray(ProjectSettings.get_setting("terraforest/session_arguments",OS.get_cmdline_user_args()))
var local_terrain: bool = not "--whole-patch-terrain" in PackedStringArray(ProjectSettings.get_setting("terraforest/session_arguments",OS.get_cmdline_user_args()))
var profile_regions: bool = "--profile-owned-regions" in PackedStringArray(ProjectSettings.get_setting("terraforest/session_arguments",OS.get_cmdline_user_args()))
var pipeline_coverage: bool = bool(ProjectSettings.get_setting("terraforest/pipeline_landscape",true)) or "--pipeline-landscape" in PackedStringArray(ProjectSettings.get_setting("terraforest/session_arguments",OS.get_cmdline_user_args()))
var gpu_coverage: bool = bool(ProjectSettings.get_setting("terraforest/gpu_landscape",false)) or "--gpu-landscape" in PackedStringArray(ProjectSettings.get_setting("terraforest/session_arguments",OS.get_cmdline_user_args()))
var _snapshot_token: int = 0
# New worlds use generated region packs; legacy saves retain their storage family.
var _water_pack_storage := true
const MeshHandoff=preload("res://addons/world_runtime/generation_mesh_handoff.gd")
var capture_generation_meshes:=false
var capture_replay:=false # Optional native committed-world product consumer.
var _generation_meshes:RefCounted
var _startup_meshes:RefCounted
var _prepared_arrival:=false
var handoff_hits:=0

func _handoff_signature(compatibility:String)->String:
	return compatibility+str([surface_style,local_terrain,brick_terrain,region_terrain,snapshot_terrain,_collision_piece_triangles])

func publish_generation_meshes()->bool:
	if thread.is_started() or not _last_save_success or not cache_valid or _generation_meshes==null:return false
	if not _generation_meshes.seal(snapshot_id,_handoff_signature(survey_compatibility),build_epoch):return false
	MeshHandoff.publish(_generation_meshes);_generation_meshes=null;return true


func configure_collision_piece_size(triangles: int) -> bool:
	# Configuration is immutable while the native-world worker is running.
	if thread.is_started() or triangles<256 or triangles>1024:
		return false
	_collision_piece_triangles=triangles
	return true
var world_seed: int = 1703
var world_generator: int = 1
var build_epoch: int = 0
var active_kind: String = "idle"
var diagnostic_active: Dictionary = {}
var diagnostic_enabled:=false

func enable_diagnostics() -> void:
	mutex.lock();diagnostic_enabled=true;mutex.unlock()

func diagnostic_queue_snapshot() -> Dictionary:
	# Opt-in observer: never copy mesh buffers or native world data.
	mutex.lock()
	var queued_jobs: Array=[]
	for job: Dictionary in jobs:
		queued_jobs.append({"kind":job.get("kind",""),"key":str(job.get("key","")),"submitted_us":job.get("submitted_us",0)})
	var snapshot: Dictionary={"active":diagnostic_active.duplicate(),"queued":queued_jobs}
	mutex.unlock()
	return snapshot
var write_allowed: bool = true
var save_path: String = "user://world.trw"
var surface_style: int = 0
const DiskCache = preload("res://addons/volumetric_terrain/derived_cache.gd")
var disk_cache = DiskCache.new()
var snapshot_id: String = ""
var survey_compatibility: String = ""
var cache_valid: bool = true
var readonly_snapshot: bool = false
## Explicit immutable game-session view. Legacy read-only leases stay exclusive.
var generation_view:bool=false
var generation_identity:=PackedByteArray()
## Explicit local immutable-base fork for owned regression/editor storage.
## Ordinary worlds keep their existing paths and ownership. No network path.
var storage_base_path := ""
var storage_base_identity := PackedByteArray()
var public_cache: RefCounted
var regional_water:=false
var public_arrival_focus:=Vector3.INF
const ARRIVAL_MESH_LIMIT:=32
const ARRIVAL_MESH_BYTES:=16*1024*1024
# Worker-owned, immutable content packets only. Startup never waits on the
# filesystem to publish a derived copy. No save or network bytes go here.
var _arrival_writes:Array[Dictionary]=[]
var _arrival_write_bytes:=0
var public_minimum := Vector3i.ZERO
var public_maximum := Vector3i.ZERO
var _public_mesh_store: RefCounted
var _public_terrain_checkpoint:=PackedByteArray()
var _public_manifest := PackedByteArray()
var _public_source_pending := 0
var _public_sources: Array[WeakRef]=[] # Worker-owned; drained before archive release.
const PublicSource=preload("res://addons/world_runtime/session_world_source.gd")

## Trusted setup only. The transfer owner keeps this verified cache open until
## the world worker has stopped. A peer can never supply an arbitrary path.
func configure_public_world(cache: RefCounted, minimum: Vector3i, maximum: Vector3i) -> bool:
	if thread.is_started() or native!=null or public_cache!=null or not storage_base_path.is_empty() or cache==null or not cache.is_class("NativeSessionWorld"): return false
	var state: Dictionary=cache.state()
	var path: String=cache.root_archive_path()
	if not state.get("critical_ready",false) or not path.is_absolute_path() or state.get("root_digest",PackedByteArray()).size()!=32 or state.get("identity",PackedByteArray()).size()!=32: return false
	public_cache=cache; public_minimum=minimum; public_maximum=maximum; _public_manifest=state.identity
	save_path=path; generation_identity=state.root_digest; generation_view=true; readonly_snapshot=true
	return true

var _storage_base_archive: RefCounted
var _storage_base_terrain: RefCounted
var _storage_base_water: RefCounted
var _initial_earthworks:Array=[] # New-world offline bake; configured before worker start.
var _initial_terrain_checkpoint:=PackedByteArray() # Private bake lineage before the first compound root.
var _generation_start:=Semaphore.new()
var _generation_requires_admission:=false
var _generation_admitted:=false
var _initial_plan_digest:=""
var initial_earthworks_result:Dictionary={}
var _initial_lake_bake:RefCounted # Detached native authoring, generation only.
var initial_lakes_result:Dictionary={}
var cache_path: String = "user://derived_046"
var latest_packets: Dictionary = {}
var latest_packet_bytes: int = 0
var active_input: bool = false
var snapshot_codec: RefCounted
var snapshot_capture: Callable
var snapshot_ready: Callable
var snapshot_prepare: Callable
var snapshot_release: Callable
signal snapshot_save_submitted
var _last_save_success := false
var _last_save_profile: Dictionary = {}
var publication_thread:=Thread.new()
var _save_reserved:=false # Main/terrain/publication threads: mutex protected.
var _publication_done:=false # Published under mutex before waking terrain owner.
var _publication_epoch:=-1 # Terrain-worker owned frozen source identity.
var _publication_revision:=-1
var _publication_apply_us:=0
var _publication_capture_us:=0
var _publication_components:Dictionary={}
var _durable_components:Dictionary={}
var _durable_epoch:=-1
var _durable_revision:=-1

func publication_pending() -> bool:
	mutex.lock();var value:=_save_reserved;mutex.unlock();return value

var _save_write_stages: Dictionary = {} # Worker-owned; copied into profile after save.

func save_profile() -> Dictionary:
	mutex.lock()
	var result:=_last_save_profile.duplicate()
	mutex.unlock()
	return result

var snapshot_validators: Dictionary = {}
var snapshot_validation:RefCounted
var snapshot_preparers:Dictionary={}
var _prepared_water:RefCounted
var _water_checkpoint:=PackedByteArray() # Last authenticated root, advanced only after publication.
var components: Dictionary = {} # Worker-owned; unknown addon sections survive round trips.
var component_epoch: int = 0
var component_generation: int = -1
var _component_capture_valid: bool = true # Worker-owned; invalid live captures do not poison disk state.
var _capture_generation: int = 0 # Main-thread only.
var _shutdown_snapshot: Dictionary = {}
var shutdown_profile: Dictionary = {} # Read after the close response or worker join.
var _snapshot_writes_blocked: bool = false
var _snapshot_block_reason: String = ""
var _startup_phase := "not_started"
var _startup_phase_us := 0
var _startup_started_us := 0
var _startup_timings: Dictionary = {}

func _startup_mark(phase: String) -> void:
	var now:=Time.get_ticks_usec()
	mutex.lock()
	if _startup_phase_us>0: _startup_timings[_startup_phase]=now-_startup_phase_us
	if _startup_started_us==0: _startup_started_us=now
	_startup_phase=phase;_startup_phase_us=now
	mutex.unlock()

func startup_diagnostics() -> Dictionary:
	var now:=Time.get_ticks_usec()
	mutex.lock()
	var result: Dictionary={"phase":_startup_phase,"phase_us":now-_startup_phase_us if _startup_phase_us>0 else 0,"elapsed_us":now-_startup_started_us if _startup_started_us>0 else 0,"completed_us":_startup_timings.duplicate(),"pending_results":results.size()}
	mutex.unlock()
	if is_instance_valid(native) and native.has_method("generation_bake_progress"):
		result["terrain_bake"]=native.generation_bake_progress()
	if _initial_lake_bake!=null:result["lake_bake"]=_initial_lake_bake.progress()
	return result

func disable_snapshot_writes(reason: String = "snapshot writes explicitly disabled") -> void:
	mutex.lock()
	# Preserve the first cause; teardown must not overwrite a prior failure.
	if not _snapshot_writes_blocked:
		_snapshot_block_reason = reason.strip_edges().left(240)
		if _snapshot_block_reason.is_empty(): _snapshot_block_reason = "snapshot writes explicitly disabled"
	_snapshot_writes_blocked = true
	mutex.unlock()

func _snapshot_writable() -> bool:
	mutex.lock()
	var allowed: bool = not _snapshot_writes_blocked
	mutex.unlock()
	return allowed

func _snapshot_write_block_reason() -> String:
	mutex.lock()
	var reason: String = _snapshot_block_reason
	mutex.unlock()
	return reason

func _capture_snapshot() -> Dictionary:
	# Disposable/read-only worlds cannot publish snapshots, including at shutdown.
	if temporary or not _snapshot_writable():
		return {}
	if snapshot_codec == null or not snapshot_capture.is_valid():
		return {}
	var state: Dictionary = snapshot_capture.call()
	if state.is_empty():return {}
	_capture_generation += 1
	state["generation"] = _capture_generation
	return state

func _regional_capture(key:String,value:Variant)->bool:
	return key=="volumetric_water" and value is RefCounted and value.is_class("NativeWaterSnapshot") and value.has_method("is_region_checkpoint") and value.is_region_checkpoint()

func _apply_components(state: Dictionary) -> void:
	if state.is_empty() or int(state.get("epoch", -1)) != component_epoch or int(state.get("generation", -1)) <= component_generation:
		return
	var selected: Dictionary = state.get("sections", {})
	component_generation = int(state["generation"])
	# Resolve immutable native payloads only on this existing ordered worker.
	for key: String in selected:
		var value:Variant=selected[key]
		# Keep the immutable water owner intact through terrain publication.
		# The region store validates the packets and dependencies before commit.
		if _regional_capture(key,value):continue
		if value is RefCounted and value.has_method("serialize_snapshot"):
			selected[key]=value.serialize_snapshot()
		if not selected[key] is PackedByteArray:
			print("ADDON_CAPTURE_REJECTED section=",key," reason=invalid_payload_type")
			_component_capture_valid=false
			return
	for key: String in selected:
		if _regional_capture(key,selected[key]):continue
		if snapshot_validators.has(key) and not snapshot_validators[key].validate_snapshot(selected[key]):
			print("ADDON_CAPTURE_REJECTED section=",key," bytes=",selected[key].size()," reason=validation_failed")
			_component_capture_valid = false
			return
	for key: String in selected:
		components[key] = selected[key]
	_component_capture_valid = true

func set_input_active(value: bool) -> void:
	mutex.lock()
	active_input = value
	mutex.unlock()

func _input_active() -> bool:
	mutex.lock()
	var value: bool = active_input
	mutex.unlock()
	return value

func _compatibility() -> String:
	var library: String = "res://addons/volumetric_terrain/bin/terrain_core.windows.x86_64.dll" if OS.get_name() == "Windows" else "res://addons/volumetric_terrain/bin/libterrain_core.linux.x86_64.so"
	if OS.get_name() == "Windows" and native != null and native.has_method("build_variant") and native.build_variant() == "template_release":
		library = "res://addons/volumetric_terrain/bin/terrain_core.windows.template_release.x86_64.dll"
	var codec_path: String = "res://addons/volumetric_terrain/mesh_codec.gd"
	# Exported scripts become bytecode. Hash the remapped payload rather than an
	# absent source file, otherwise every future exported codec shares an empty hash.
	if not FileAccess.file_exists(codec_path):
		var remap := ConfigFile.new()
		if remap.load(codec_path + ".remap") == OK:
			codec_path = str(remap.get_value("remap", "path", ""))
	var library_hash: String = FileAccess.get_sha256(library)
	var codec_hash: String = FileAccess.get_sha256(codec_path) if not codec_path.is_empty() else ""
	if library_hash.is_empty() or codec_hash.is_empty():
		disk_cache.enabled = false
		push_warning("Derived cache disabled: binary/codec fingerprint unavailable")
	return library_hash + ":" + codec_hash

func _set_cache_snapshot(id: String) -> void:
	snapshot_id = id
	disk_cache.set_snapshot(snapshot_id)
	cache_valid = true

func _remember_packet(key: Vector3i, data: PackedByteArray) -> void:
	# Only meshes produced from the CURRENT revision are retained. Old lighting
	# is never republished under the hash of a newer saved world.
	if latest_packet_bytes - int(latest_packets.get(key, PackedByteArray()).size()) + data.size() > 64 * 1024 * 1024:
		return
	latest_packet_bytes -= int(latest_packets.get(key, PackedByteArray()).size())
	latest_packets[key] = data
	latest_packet_bytes += data.size()

func _flush_current_packets() -> void:
	if not cache_valid or _input_active():
		return
	for key: Vector3i in latest_packets:
		disk_cache.store_packet(key, latest_packets[key])
	latest_packets.clear()
	latest_packet_bytes = 0


func configure_initial_earthworks(packets:Array,digest:String,hold_until_admitted:bool=false)->bool:
	if thread.is_started() or not _initial_earthworks.is_empty() or packets.is_empty() or packets.size()>16384 or digest.length()!=64:return false
	for letter:String in digest:
		if not letter in "0123456789abcdef":return false
	var total:=0
	for packet in packets:
		if not packet is PackedByteArray or packet.size()<44 or packet.size()>1080 or packet.decode_u32(0) not in [28,41]:return false
		total+=packet.size()
	if total>4*1024*1024:return false
	_initial_earthworks=packets.duplicate(true);_initial_plan_digest=digest
	_generation_requires_admission=hold_until_admitted
	return true

func admit_initial_generation()->bool:
	mutex.lock()
	if not _generation_requires_admission or _generation_admitted or stopping or not thread.is_started():mutex.unlock();return false
	_generation_admitted=true;mutex.unlock();_generation_start.post();return true

func configure_initial_lake_bake()->bool:
	if thread.is_started() or _initial_lake_bake!=null:return false
	# Setup runs on the main thread, including fresh source ZIPs with no editor
	# extension cache. Do not depend on loading the gameplay scene first.
	if not ClassDB.class_exists("NativeGeneratedLakeBake"):GDExtensionManager.load_extension("res://addons/volumetric_water/volumetric_water.gdextension")
	if not ClassDB.class_exists("NativeGeneratedLakeBake"):return false
	_initial_lake_bake=ClassDB.instantiate("NativeGeneratedLakeBake")
	return _initial_lake_bake!=null

func start(use_temporary: bool) -> Error:
	_startup_meshes=MeshHandoff.consume()
	if capture_generation_meshes:_generation_meshes=MeshHandoff.new()
	_startup_mark("main_initialization")
	temporary = use_temporary
	if generation_view:readonly_snapshot=true;temporary=true
	for arg: String in PackedStringArray(ProjectSettings.get_setting("terraforest/session_arguments",OS.get_cmdline_user_args())):
		if arg == "--snapshot-readonly":
			readonly_snapshot = true
			temporary = true
		if arg == "--no-derived-cache":
			disk_cache.enabled = false
		if arg.begins_with("--derived-cache="):
			cache_path = arg.substr(16)
		if arg == "--smooth-surface":
			surface_style = 1
	if public_cache!=null:
		var state: Dictionary=public_cache.state()
		if snapshot_codec==null or not storage_base_path.is_empty() or not state.get("critical_ready",false) or state.identity!=_public_manifest or state.root_digest!=generation_identity or public_cache.root_archive_path()!=ProjectSettings.globalize_path(save_path): return ERR_INVALID_DATA
		if snapshot_codec.has_method("configure_public_cache") and not snapshot_codec.configure_public_cache(public_cache): return ERR_UNAVAILABLE
	if snapshot_codec != null and (not temporary or readonly_snapshot):
		var acquired:bool
		if not storage_base_path.is_empty():
			if temporary or readonly_snapshot or generation_view or storage_base_identity.size()!=32 or thread.is_started(): return ERR_INVALID_PARAMETER
			if not snapshot_codec.has_method("create_base_view"): return ERR_UNAVAILABLE
			_storage_base_archive=snapshot_codec.create_base_view(ClassDB.instantiate("NativeWorldArchive"),ProjectSettings.globalize_path(storage_base_path),storage_base_identity)
			if _storage_base_archive==null: return ERR_INVALID_DATA
			acquired=snapshot_codec.acquire_overlay(ProjectSettings.globalize_path(save_path),_storage_base_archive)
			if acquired:
				for entry: Array in [[".terrain","NativeTerrainRegionStore","res://addons/volumetric_terrain/terrain_core.gdextension"],[".water","NativeWaterRegionStore","res://addons/volumetric_water/volumetric_water.gdextension"]]:
					var source: String=ProjectSettings.globalize_path(storage_base_path)+entry[0]
					if not DirAccess.dir_exists_absolute(source): continue
					if not ClassDB.class_exists(entry[1]): GDExtensionManager.load_extension(entry[2])
					if not ClassDB.class_exists(entry[1]): acquired=false; break
					var store: RefCounted=ClassDB.instantiate(entry[1])
					var opened: bool=store.open_store(source,false) if entry[0]==".terrain" else store.open_view(source)
					if not opened or DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(save_path)+entry[0])!=OK:
						acquired=false; break
					if entry[0]==".terrain": _storage_base_terrain=store
					else: _storage_base_water=store
		else:
			acquired=snapshot_codec.acquire_view(ProjectSettings.globalize_path(save_path),generation_identity) if generation_view else snapshot_codec.acquire(ProjectSettings.globalize_path(save_path),readonly_snapshot)
		if not acquired:
			if _storage_base_archive!=null: snapshot_codec.release(); _release_storage_base()
			return ERR_ALREADY_IN_USE
	# Runtime loading works on a fresh ZIP: an editor-generated extension_list.cfg
	# is not required. Do this on the main thread before starting the worker.
	if not ClassDB.class_exists("TerrainCore"):
		var load_status: int = GDExtensionManager.load_extension("res://addons/volumetric_terrain/terrain_core.gdextension")
		if load_status != GDExtensionManager.LOAD_STATUS_OK and load_status != GDExtensionManager.LOAD_STATUS_ALREADY_LOADED:
			push_error("TerrainCore could not load (status %d). Check the DLL and launcher preflight log." % load_status)
			return ERR_CANT_OPEN
	if not ClassDB.class_exists("TerrainCore"):
		push_error("The extension loaded but did not register TerrainCore.")
		return ERR_UNAVAILABLE
	native = ClassDB.instantiate("TerrainCore")
	if not ClassDB.class_exists("NativeTerrainCollision"):
		return ERR_UNAVAILABLE
	collision_recipes = ClassDB.instantiate("NativeTerrainCollision")
	if native == null:
		return ERR_CANT_CREATE
	var epoch_reply: PackedByteArray = _call(Codec.command(13))
	if not Codec.reply_ok(epoch_reply) or epoch_reply.size() < 16:
		push_error("Wrong native DLL: v0.4.6 requires the v0.4.5 cancellation protocol 13.")
		return ERR_INVALID_DATA
	build_epoch = epoch_reply.decode_u32(12)
	# One sleeping worker; normal priority prevents foreground edits being starved.
	_startup_mark("worker_launch")
	return thread.start(_run, Thread.PRIORITY_NORMAL)

var _site_pending:=0
func submit(job: Dictionary, priority: bool = false) -> bool:
	if job.get("kind","")=="public_source":
		if not thread.is_started() or public_cache!=null or snapshot_codec==null or not snapshot_codec.has_method("create_source_view"): return false
		if not job.get("projection") is RefCounted or not job.projection.has_method("select") or not job.get("world") is PackedByteArray or job.world.size()!=32: return false
		for field in ["token","epoch","watermark"]:
			if not job.get(field) is int or job[field]<(1 if field=="epoch" else 0): return false
		for field in ["minimum","maximum"]:
			if not job.get(field) is Vector3i: return false
		for axis in 3:
			if job.minimum[axis]<0 or job.maximum[axis]>(4 if axis==1 else 31) or job.minimum[axis]>job.maximum[axis]: return false
		var journal:Variant=job.get("journal")
		var checkpoint:bool=journal!=null
		if checkpoint:
			if not journal is RefCounted or journal.get_script()!=null or journal.get_class()!="NativeSessionJournal" or publication_pending() or not _snapshot_writable():return false
			var cursor:Dictionary=journal.state()
			if not cursor.configured or cursor.world!=job.world or cursor.epoch!=job.epoch or (snapshot_ready.is_valid() and not snapshot_ready.call("checkpoint")):return false
		job={"kind":"public_source","projection":job.projection,"world":job.world,"token":job.token,"epoch":job.epoch,"watermark":job.watermark,"minimum":job.minimum,"maximum":job.maximum,"checkpoint":checkpoint}
		if checkpoint:
			# Owner capture and its cursor share one synchronous main-thread
			# boundary. Only immutable captured owners enter the worker queue.
			job.component_snapshot=_capture_snapshot()
			job.watermark=journal.state().sequence
			if job.component_snapshot.is_empty():return false
		priority=false # The source may not overtake accepted saves/mutations.
	if job.get("kind","")=="save" and publication_pending():return false
	if job.get("kind","")=="save" and snapshot_ready.is_valid() and not snapshot_ready.call("save"):
		return false
	if job.get("kind","")=="material_edit":
		if not is_instance_valid(job.get("field")) or job.field.get_class()!="TerrainCore":return false
		if typeof(job.get("minimum"))!=TYPE_VECTOR3 or typeof(job.get("maximum"))!=TYPE_VECTOR3 or typeof(job.get("add"))!=TYPE_BOOL:return false
		var minimum:Vector3=job.minimum;var maximum:Vector3=job.maximum
		if not minimum.is_finite() or not maximum.is_finite():return false
		for axis in 3:
			if maximum[axis]<=minimum[axis] or maximum[axis]-minimum[axis]>32.0:return false
		for name in ["token","epoch","revision","field_revision"]:
			if typeof(job.get(name))!=TYPE_INT or job[name]<0:return false
		job={"kind":"material_edit","field":job.field,"minimum":minimum,"maximum":maximum,"add":job.add,"token":job.token,"epoch":job.epoch,"revision":job.revision,"field_revision":job.field_revision}
		priority=false # Never overtake accepted terrain mutations or saves.
	if job.get("kind","")=="density_batch":
		var paged: Variant=job.get("paged",false)
		if typeof(paged)!=TYPE_BOOL: return false
		if typeof(job.get("points"))!=TYPE_PACKED_VECTOR3_ARRAY or job.points.is_empty() or job.points.size()>(4096 if paged else 512): return false
		for field in ["token","epoch","revision"]:
			if typeof(job.get(field))!=TYPE_INT or job[field]<0: return false
		var depth: Variant=job.get("support_depth",0)
		if typeof(depth)!=TYPE_INT or depth<0 or depth>8: return false
		var interpolated: Variant=job.get("interpolated",false)
		if typeof(interpolated)!=TYPE_BOOL or (interpolated and depth!=0):return false
		job={"kind":"density_batch","points":job.points.duplicate(),"token":job.token,"epoch":job.epoch,"revision":job.revision,"support_depth":depth,"interpolated":interpolated}
		priority=false
	if job.get("kind","")=="lake_slice":
		if not is_instance_valid(job.get("builder")) or job.builder.get_class() not in ["NativeWaterTerrainPatch", "NativeWaterTerrainBatch"]: return false
		# RefCounted instance IDs may use the signed integer's high bit.
		if typeof(job.get("token"))!=TYPE_INT: return false
		for field in ["epoch","revision","density_revision"]:
			if typeof(job.get(field))!=TYPE_INT or int(job[field])<0: return false
		job={"kind":"lake_slice","builder":job.builder,"token":job.token,"epoch":job.epoch,"revision":job.revision,"density_revision":job.density_revision}
		priority=false
	if job.get("interaction_mesh",false):
		if job.get("kind","")!="mesh" or typeof(job.get("key"))!=TYPE_VECTOR3I or job.key.z!=16: return false
		priority=false # Only the cooperative reader may bypass read-only work.
	if job.get("kind","")=="partition":
		if typeof(job.get("packet"))!=TYPE_PACKED_BYTE_ARRAY or job.packet.size()<36 or job.packet.size()>64*1024*1024: return false
		for field in ["token","epoch","stamp"]:
			if typeof(job.get(field))!=TYPE_INT or int(job[field])<0: return false
		job={"kind":"partition","packet":job.packet,"token":job.token,"epoch":job.epoch,"stamp":job.stamp}
		priority=false
	if job.get("kind","")=="placement_target":
		if typeof(job.get("point"))!=TYPE_VECTOR3 or typeof(job.get("normal"))!=TYPE_VECTOR3:return false
		var point:Vector3=job.point;var normal:Vector3=job.normal
		if not point.is_finite() or not normal.is_finite() or normal.length_squared()<.5:return false
		for field in ["token","epoch","revision"]:
			if typeof(job.get(field))!=TYPE_INT or job[field]<0:return false
		var region:Variant=job.get("region",false)
		if typeof(region)!=TYPE_BOOL:return false
		job={"kind":"placement_target","region":region,"point":point,"normal":normal,"token":job.token,"epoch":job.epoch,"revision":job.revision}
		priority=false
	if job.get("kind","")=="density_ray":
		if typeof(job.get("from"))!=TYPE_VECTOR3 or typeof(job.get("to"))!=TYPE_VECTOR3:
			return false
		var from: Vector3=job["from"]
		var to: Vector3=job["to"]
		if not from.is_finite() or not to.is_finite() or from==to:
			return false
		for field in ["token","epoch","revision","budget"]:
			if typeof(job.get(field))!=TYPE_INT or int(job[field])<0: return false
		if job.budget<1 or job.budget>8192:
			return false
		for axis in range(3):
			if abs(from[axis])>10000 or abs(to[axis])>10000: return false
		# Snapshot only the bounded request fields, not a caller-owned dictionary.
		if typeof(job.get("with_material",false))!=TYPE_BOOL:return false
		job={"kind":"density_ray","from":from,"to":to,"token":job.token,"epoch":job.epoch,"revision":job.revision,"budget":job.budget,"with_material":job.get("with_material",false)}
		priority=false # Queries cannot jump ahead of already queued mutations.
	job["submitted_us"] = Time.get_ticks_usec()
	if job.get("kind","")=="save":
		job["component_snapshot"] = _capture_snapshot()
		if snapshot_codec!=null and snapshot_capture.is_valid() and job.component_snapshot.is_empty():return false
	mutex.lock()
	if job.get("kind","")=="public_source" and _public_source_pending>=2:
		mutex.unlock();return false
	if job.get("kind","")=="material_edit" and _material_pending>=1:
		mutex.unlock();return false
	if job.get("kind","")=="lake_slice" and _lake_pending>=1:
		mutex.unlock();return false
	if job.get("kind","")=="density_batch" and _site_pending>=1:
		mutex.unlock();return false
	if job.get("interaction_mesh",false):
		var waiting:=0
		for queued_job: Dictionary in jobs:
			if queued_job.get("interaction_mesh",false): waiting+=1
		if waiting>=2:
			mutex.unlock();return false
	if job.get("kind","")=="partition" and _partition_pending>=1:
		mutex.unlock()
		return false
	if job.get("kind","") in ["density_ray","placement_target"] and _density_pending>=8:
		mutex.unlock()
		return false
	if stopping or jobs.size() >= 96 or jobs.size() + results.size() >= 128:
		mutex.unlock()
		return false
	if priority and str(job.get("kind", "")) in ["edit", "republish", "reset", "load"]:
		for index in range(jobs.size() - 1, -1, -1):
			if str(job.get("kind", "")) in ["edit","republish"] and str(jobs[index].get("kind", "")) == "mesh":
				var queued: Dictionary = jobs[index]
				var key: Vector3i = queued["key"]
				var low: Vector3 = job.get("geometry_lo", Vector3(-INF,-INF,-INF))
				var high: Vector3 = job.get("geometry_hi", Vector3.INF)
				if key.x <= high.x and key.x + key.z >= low.x and key.y <= high.z and key.y + key.z >= low.z:
					results.push_back({"kind":"mesh", "cancelled":true, "key":key, "epoch":queued["epoch"], "stamp":queued["stamp"]})
					jobs.remove_at(index)
				else:
					# Geometry may remain valid while edited roofs change lighting.
					# Re-evaluate cached visibility against the current worker world.
					queued["relight_cache"] = true
				continue
			if str(jobs[index].get("kind", "")) == "relight":
				var old: Dictionary = jobs[index]
				results.push_back({"kind": "relight", "cancelled": true, "key": old["key"], "epoch": old["epoch"], "stamp": old["stamp"], "light_ticket": old["light_ticket"]})
				jobs.remove_at(index)
		# The native command touches only an atomic token. Running mesh work checks
		# it cooperatively and releases its own data; never terminate a thread.
		var cancellation: PackedByteArray = _call(Codec.command(12))
		if Codec.reply_ok(cancellation) and cancellation.size() >= 16:
			build_epoch = cancellation.decode_u32(12)
	if job.get("kind","")=="save" or (job.get("kind","")=="public_source" and job.get("checkpoint",false)):_save_reserved=true
	job["build_epoch"] = build_epoch
	if job.get("kind","")=="material_edit": _material_pending+=1
	if job.get("kind","") in ["density_ray","placement_target"]: _density_pending+=1
	if job.get("kind","")=="partition": _partition_pending+=1
	if job.get("kind","")=="public_source": _public_source_pending+=1
	if job.get("kind","")=="lake_slice": _lake_pending+=1
	if job.get("kind","")=="density_batch": _site_pending+=1
	if priority:
		var insertion:=0
		if str(job.get("kind","")) in ["edit","republish","load","reset"]:
			# Captured addon snapshots belong to their accepted world order.
			# Prioritize over background work, never over a save or mutation.
			for index in range(jobs.size()):
				if str(jobs[index].get("kind","")) in ["save","edit","republish","load","reset","material_edit","public_source"]:
					insertion=index+1
		jobs.insert(insertion,job)
	elif job.kind=="placement_target":
		# A player target may pass background reads, but never an accepted
		# mutation, save, or an unfamiliar job with ordering requirements.
		var insertion:=jobs.size()
		while insertion>0:
			var previous:Dictionary=jobs[insertion-1]
			var prefetch:bool=previous.kind=="placement_target" and previous.get("region",false) and not job.get("region",false)
			if not prefetch and previous.kind not in ["mesh","relight","height","surface_batch","density_ray","density_batch","lake_slice"]:break
			insertion-=1
		jobs.insert(insertion,job)
	else:
		jobs.push_back(job)
	mutex.unlock()
	semaphore.post()
	if job.get("kind","")=="save" or (job.get("kind","")=="public_source" and job.get("checkpoint",false)): snapshot_save_submitted.emit()
	return true

func cancel_stale_meshes(wanted: Dictionary, current_epoch: int, versions: Dictionary) -> Array[Dictionary]:
	var cancelled: Array[Dictionary] = []
	mutex.lock()
	for index in range(jobs.size() - 1, -1, -1):
		var job: Dictionary = jobs[index]
		if str(job.get("kind", "")) != "mesh":
			continue
		var key: Vector3i = job["key"]
		if int(job["epoch"]) != current_epoch or not wanted.has(key) or int(job["stamp"]) != int(versions.get(key, 0)):
			cancelled.push_back(job)
			jobs.remove_at(index)
	mutex.unlock()
	return cancelled

func queued() -> int:
	mutex.lock()
	var n: int = jobs.size()
	mutex.unlock()
	return n

func status() -> String:
	mutex.lock()
	var value: String = active_kind
	mutex.unlock()
	return value

func poll() -> Array[Dictionary]:
	mutex.lock()
	var ready: Array[Dictionary] = results
	_edit_notice_pending=false
	for result: Dictionary in ready:
		if result.get("kind","")=="material_edit": _material_pending-=1
		if result.get("kind","")=="density_batch": _site_pending-=1
		if result.get("kind","") in ["density_ray","placement_target"]: _density_pending-=1
		if result.get("kind","")=="partition": _partition_pending-=1
		if result.get("kind","")=="public_source": _public_source_pending-=1
		if result.get("kind","")=="lake_slice": _lake_pending-=1
	results = []
	mutex.unlock()
	return ready

# During a draw handoff the scene can use geometry already produced for
# the current ticket. Leave lifecycle messages and other tickets in order
# for the ordinary pump. Never wait for a worker to finish another tile.
func poll_resident_results(ticket:int,faces_only:bool)->Array[Dictionary]:
	var ready:Array[Dictionary]=[]
	if not mutex.try_lock():return ready
	var keep:=0
	for index in results.size():
		var packet:Dictionary=results[index]
		var take:bool=packet.kind=="edit_collision" or (not faces_only and packet.kind=="edit_chunk" and packet.has("arrays") and not packet.has("contact_count"))
		if take and packet.ticket==ticket:
			ready.append(packet)
		else:
			if keep!=index:results[keep]=packet
			keep+=1
	results.resize(keep)
	mutex.unlock()
	return ready

var _close_verified:=false

# The scene is quiescent and its input is suspended. Wait for this exact
# capture on the ordered worker, with the live world and leases still intact.
# An older asynchronous save completion cannot acknowledge this request.
func verify_close_save() -> bool:
	if temporary or readonly_snapshot:return true
	if not thread.is_alive() or not _snapshot_writable():return false
	var began:=Time.get_ticks_msec()
	var state:=_capture_snapshot()
	if snapshot_codec!=null and state.is_empty():return false
	var response:={"done":Semaphore.new(),"ok":false}
	var captured:=Time.get_ticks_msec()
	mutex.lock()
	if stopping or _close_verified:
		mutex.unlock();return false
	jobs.push_back({"kind":"close_save","component_snapshot":state,"response":response})
	mutex.unlock()
	semaphore.post()
	response.done.wait()
	shutdown_profile.capture_ms=captured-began
	shutdown_profile.worker_ms=Time.get_ticks_msec()-captured
	_close_verified=response.ok
	return _close_verified

func stop() -> void:
	if _initial_lake_bake!=null:_initial_lake_bake.cancel()
	var capture_start:=Time.get_ticks_msec()
	_shutdown_snapshot = {} if _close_verified else _capture_snapshot()
	var join_start:=Time.get_ticks_msec()
	mutex.lock()
	stopping = true
	if _generation_requires_admission and not _generation_admitted:
		_generation_admitted=true;_generation_start.post()
	if active_kind=="partition": _call(Codec.command(12))
	elif not _initial_earthworks.is_empty() and native!=null: _call(Codec.command(12))
	mutex.unlock()
	semaphore.post()
	if thread.is_started():
		thread.wait_to_finish()
	if not _close_verified:
		shutdown_profile.capture_ms=join_start-capture_start
		shutdown_profile.worker_ms=Time.get_ticks_msec()-join_start
	for handle: WeakRef in _public_sources:
		var source: RefCounted=handle.get_ref()
		if source!=null: source.close()
	_public_sources.clear()
	native = null
	if snapshot_codec != null:
		snapshot_codec.release()
	_release_storage_base()

func _release_storage_base() -> void:
	if _storage_base_terrain!=null: _storage_base_terrain.close()
	if _storage_base_water!=null: _storage_base_water.close()
	if _storage_base_archive!=null: _storage_base_archive.release()
	_storage_base_terrain=null; _storage_base_water=null; _storage_base_archive=null

func _snapshot_exists(path: String) -> bool:
	return snapshot_codec.has_snapshot(path) if snapshot_codec!=null and snapshot_codec.has_method("has_snapshot") else FileAccess.file_exists(path)

func _push(result: Dictionary) -> void:
	if result.get("kind","")=="edit_chunk" and result.has("arrays") and not result.has("bricks"):
		if packed_terrain_upload:
			var packed:Dictionary=collision_recipes.pack_terrain_surface(result.arrays)
			if not packed.is_empty():result.render_surface=packed
		elif DisplayServer.get_name()!="headless" and result.key.z in [16,32] and not result.arrays[Mesh.ARRAY_INDEX].is_empty():
			# This worker exclusively owns the resource until its ticket is queued.
			# Material and node installation stay on the scene thread alongside physics.
			var surface:=ArrayMesh.new()
			surface.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,result.arrays,[],{},Mesh.ARRAY_FLAG_USE_DYNAMIC_UPDATE)
			if surface.get_surface_count()==1:result.prepared_mesh=surface
	mutex.lock()
	results.push_back(result)
	var notify:bool=not _edit_notice_pending and result.get("kind","") in ["edit_begin","edit_collision","edit_chunk","edit_done","placement_target"]
	if notify:_edit_notice_pending=true
	mutex.unlock()
	if notify:edit_results_ready.emit()

func _call(data: PackedByteArray) -> PackedByteArray:
	return native.call("execute", data)

func _prepare_contact(source:Object,job:Dictionary,command:PackedByteArray,revision:int)->void:
	var domain:Dictionary=job.get("contact_domain",{})
	if domain.is_empty():return
	var bounds:Rect2i=domain.bounds
	for key:Vector3i in domain["keys"]:
		var packet:=PackedByteArray()
		packet.resize(60)
		packet.encode_u32(0,42)
		packet.encode_u32(4,key.x);packet.encode_u32(8,key.y);packet.encode_u32(12,key.z)
		for i in 3:packet.encode_float(16+i*4,command.decode_float(4+i*4))
		packet.encode_float(28,command.decode_float(28));packet.encode_u32(32,command.decode_u32(32))
		packet.encode_u32(36,bounds.position.x);packet.encode_u32(40,bounds.position.y)
		packet.encode_u32(44,bounds.end.x);packet.encode_u32(48,bounds.end.y)
		packet.encode_u32(52,revision);packet.encode_u32(56,job.build_epoch)
		var result:PackedByteArray=source.execute(packet)
		if not Codec.reply_ok(result):return
		var part:=Codec.decode_mesh(result.slice(16))
		if part.has("error"):return
		var recipes:Dictionary=collision_recipes.prepare(part.faces,_collision_piece_triangles)
		if not recipes.ok:return
		part.merge({"key":key,"collision_pieces":recipes.pieces,"contact_count":domain["keys"].size(),"contact_bounds":bounds,"worker_ms":0.0})
		part.faces=PackedVector3Array()
		# Start hidden mesh and collider preparation while the next owner is built.
		for item:Dictionary in job.tiles:
			if item.key==key:
				part.merge({"stamp":item.stamp,"kind":"edit_chunk","epoch":job.epoch,"ticket":job.ticket})
				_push(part)
				break

# Each worker holds a private snapshot of one 64 m group at the accepted
# revision. Only complete ordinary terrain packets are eligible for early
# installation. Missing resident data or an uncaptured shadow uses _build.
func _prepare_triangle_pages(chunk:Dictionary,key:Vector3i,previous:Dictionary={})->bool:
	var pages:Array=collision_recipes.triangle_pages(key,chunk.arrays)
	if pages.is_empty():return false
	var changed:Array=[]
	for page:Dictionary in pages:
		if previous.get(page.brick_bottom,[])==page.arrays:continue
		changed.append(page)
		var faces:PackedVector3Array=collision_recipes.merge_planar_faces(page.faces)
		var recipes:Dictionary=collision_recipes.prepare(faces,_collision_piece_triangles)
		if not recipes.ok:return false
		page.collision_pieces=recipes.pieces
		page.erase("faces")
	chunk.bricks=changed
	chunk.triangle_pages=true
	chunk.erase("faces")
	return true

func _select_triangle_pages(item:Dictionary,journals:Array,counts:Dictionary)->void:
	var key:Vector3i=item.key
	var previous:Dictionary=item.get("previous_pages",{})
	var side:=key.z/8
	if key.z not in [16,32] or previous.size()!=side*side:return
	var mask:=0
	for id in side*side:
		var reason:="journal_missing" if journals.is_empty() else ""
		var bit:=(key.y/8+id/side)*256+key.x/8+id%side
		for journal:PackedByteArray in journals:
			if journal.size()!=8192:
				reason="journal_missing"
				break
			if journal[bit>>3] & (1<<(bit&7)):
				reason="write_or_halo"
				break
		if reason.is_empty() and not item.get("clean_pages",false):reason="prior_dirty"
		if reason.is_empty():
			for light:Vector2 in previous[id][Mesh.ARRAY_TEX_UV]:
				if light.x<1.0 or light.y<1.0:
					reason="baked_light"
					break
		if not reason.is_empty():mask|=1<<id
		else:reason="retained"
		counts[reason]=int(counts.get(reason,0))+1
	item["page_mask"]=mask

func _direct_triangle_pages(source:Object,item:Dictionary,job:Dictionary)->Dictionary:
	if not item.has("page_mask"):return {}
	var key:Vector3i=item.key
	var side:=key.z/8
	var mask:int=item.page_mask
	var previous:Dictionary=item.previous_pages
	var start:=Time.get_ticks_usec()
	if not mask:return {"retain_geometry":true,"worker_ms":(Time.get_ticks_usec()-start)/1000.0}
	# A dense cut covers the whole parent. The ordinary indexed mesh shares
	# vertices between its pages and only shades each representative once.
	if mask==(1<<(side*side))-1:return {}
	var packet:PackedByteArray=source.execute(Codec.command(47,[key.x,key.y,key.z,mask,job.triangle_revision,job.build_epoch]))
	var pages:=Codec.decode_triangle_pages(packet,key,mask,job.triangle_revision)
	if pages.is_empty():return {}
	var changed:Array=[]
	var rims:=0
	for page:Dictionary in pages:
		if previous[page.brick_bottom]==page.arrays:continue
		var old:Array=previous[page.brick_bottom]
		rims|=collision_recipes.changed_rims(key,old[Mesh.ARRAY_VERTEX],old[Mesh.ARRAY_INDEX],page.arrays[Mesh.ARRAY_VERTEX],page.arrays[Mesh.ARRAY_INDEX])
		var faces:PackedVector3Array=collision_recipes.merge_planar_faces(page.faces)
		var recipes:Dictionary=collision_recipes.prepare(faces,_collision_piece_triangles)
		if not recipes.ok:return {}
		page.collision_pieces=recipes.pieces
		page.erase("faces")
		changed.append(page)
	return {"triangle_pages":true,"bricks":changed,"step":1,"bytes":0,"triangles":0,"rims":rims,"direct_pages":pages.size(),"worker_ms":(Time.get_ticks_usec()-start)/1000.0}

func _queue_resident_collision(faces:PackedVector3Array,key:Vector3i,stamp:int,ticket:int,expected_epoch:int)->Array:
	var recipes:Dictionary=collision_recipes.prepare(collision_recipes.merge_planar_faces(faces),_collision_piece_triangles)
	if not recipes.ok or recipes.pieces.is_empty():return []
	_push({"kind":"edit_collision","pieces":recipes.pieces,"key":key,"stamp":stamp,"ticket":ticket,"epoch":expected_epoch})
	return recipes.pieces

func _build_resident_group(source:Object,items:Array,job:Dictionary,completed:Dictionary,revision:int)->void:
	for item:Dictionary in items:
		var key:Vector3i=item.key
		var start:=Time.get_ticks_usec()
		if triangle_page_terrain and job.has("triangle_revision"):
			var direct:=_direct_triangle_pages(source,item,job)
			if not direct.is_empty():
				direct.merge({"stamp":item.stamp,"key":key,"epoch":job.epoch,"ticket":job.ticket,"kind":"edit_chunk"})
				completed[key]={"worker_ms":direct.worker_ms}
				_push(direct)
				continue
		var on_faces:=Callable()
		if job.get("early_collision",false) and not triangle_page_terrain:
			on_faces=_queue_resident_collision.bind(key,item.stamp,job.ticket,job.epoch)
		var chunk:Dictionary=source.resident_tile(key,revision,job.build_epoch,disk_cache.enabled,on_faces,job.get("mesh_only",false))
		if chunk.is_empty():continue
		var packet:PackedByteArray=chunk.get("cache_packet",PackedByteArray())
		chunk.erase("cache_packet")
		if triangle_page_terrain:
			if not _prepare_triangle_pages(chunk,key,item.get("previous_pages",{})):continue
		else:
			if item.has("previous_rim"):
				chunk.rims=collision_recipes.changed_rims(key,item.previous_rim[0],item.previous_rim[1],chunk.arrays[Mesh.ARRAY_VERTEX],chunk.arrays[Mesh.ARRAY_INDEX])
				chunk.compared_stamp=item.previous_stamp
			if not chunk.has("collision_pieces"):
				var faces:PackedVector3Array=collision_recipes.merge_planar_faces(chunk.faces)
				var recipes:Dictionary=collision_recipes.prepare(faces,_collision_piece_triangles)
				if not recipes.ok:continue
				chunk.collision_pieces=recipes.pieces
				chunk.collision_prepare_ms=recipes.prepare_ms
		chunk.merge({
			"stamp":item.stamp,"key":key,"epoch":job.epoch,"ticket":job.ticket,"kind":"edit_chunk",
			"worker_ms":(Time.get_ticks_usec()-start)/1000.0})
		chunk.faces=PackedVector3Array()
		completed[key]={"worker_ms":chunk.worker_ms}
		if not packet.is_empty():completed[key].packet=packet
		_push(chunk)

# Small edits share one immutable native field and its canonical cell vertices
# between terrain render/collision and adjacent water-contact reconstruction.
func _resident_edit_surface(job:Dictionary,revision:int)->Dictionary:
	if region_terrain or brick_terrain or snapshot_terrain or job.tiles.is_empty():return {}
	var bounds:=Rect2i()
	var compact:=true
	var regions:Dictionary={}
	for item:Dictionary in job.tiles:
		var key:Vector3i=item.key
		if key.z not in [16,32] or item.has("brick_bottoms"):
			compact=false
			continue
		var tile:=Rect2i(key.x,key.y,key.z,key.z)
		bounds=tile if not bounds.has_area() else bounds.merge(tile)
		var region:=Vector2i(key.x/64,key.y/64)*64
		regions[region]=Rect2i(regions[region]).merge(tile) if regions.has(region) else tile
	var surface:={"ticket":job.ticket,"epoch":job.epoch,"revision":revision,"groups":[]}
	if compact and bounds.size.x<=64 and bounds.size.y<=64:
		var source:Object=native.capture_edit_field(bounds,revision,job.build_epoch)
		if source!=null:
			surface.core=source
			surface.bounds=bounds
			surface.groups.append({"core":source,"bounds":bounds})
			return surface
	elif compact and regions.size()>1 and bounds.size.x<=128 and bounds.size.y<=128:
		var groups:Array=native.capture_edit_domains(regions.values(),revision,job.build_epoch)
		if not groups.is_empty():
			surface.groups=groups
			return surface
	# Cover the actual owners, including a cut straddling four region corners.
	# Bound both copied area and reader count for much larger authoring commands.
	var remaining_area:=3*128*128
	var remaining_readers:=9
	for region:Vector2i in regions:
		var domain:Rect2i=regions[region]
		if remaining_readers==0:break
		var capture_area:=domain.grow(32).get_area()
		if capture_area>remaining_area:continue
		var source:Object=native.capture_edit_field(domain,revision,job.build_epoch)
		if source==null:continue
		surface.groups.append({"core":source,"bounds":domain})
		remaining_area-=capture_area
		remaining_readers-=1
	return {} if surface.groups.is_empty() else surface

static func _surface_unchanged(item:Dictionary,masks:Array)->bool:
	if not item.get("retain_if_untouched",false) or item.has("brick_bottoms") or masks.is_empty():return false
	var key:Vector3i=item.key
	for mask:PackedByteArray in masks:
		if mask.size()!=2048:return false
		for z in range(key.y/16,(key.y+key.z)/16):
			for x in range(key.x/16,(key.x+key.z)/16):
				var bit:=z*128+x
				if (mask[bit>>3] & (1<<(bit&7)))!=0:return false
	return true

func _dispatch_resident_groups(job:Dictionary,scheduled:Dictionary,surface:Dictionary,items_to_build:Array)->Array:
	var tasks:Array=[]
	var fields:Array=surface.get("groups",[])
	# Each reader has mutable extraction caches behind a lock. Give render
	# lanes private caches so a whole tile cannot block the water contact read.
	var lanes_per_field:=clampi(OS.get_processor_count()/2/maxi(1,fields.size()),1,4)
	var workers:=clampi(OS.get_processor_count()/2,1,8)
	var bulk:=items_to_build.size()>8 and workers>1
	var batch_size:=maxi(1,ceili(float(items_to_build.size())/(2*workers)))
	for group:Dictionary in fields:
		var items:Array=[]
		for item:Dictionary in items_to_build:
			var key:Vector3i=item.key
			if key.z in [16,32] and not item.has("brick_bottoms") and Rect2i(group.bounds).encloses(Rect2i(key.x,key.y,key.z,key.z)):
				items.append(item)
		if items.is_empty():continue
		var count:=mini(lanes_per_field,items.size())
		if bulk:count=ceili(float(items.size())/batch_size)
		# Adjacent owners share their source pages and the lighting halo.
		items.sort_custom(func(a:Dictionary,b:Dictionary)->bool:return a.key<b.key)
		for lane in count:
			var slice:=items.slice(lane*items.size()/count,(lane+1)*items.size()/count)
			var completed:Dictionary={}
			if bulk:
				tasks.append({"field":group.core,"completed":completed,"items":slice})
				continue
			var task:=WorkerThreadPool.add_task(_build_resident_lane.bind(group.core,surface.revision,slice,job,completed),true,"Resident terrain triangles and collision")
			if task<0:continue
			tasks.append({"task":task,"completed":completed,"items":slice})
			for item:Dictionary in slice:scheduled[item.key]=true
	if bulk and not tasks.is_empty():
		# A cut crossing a regional corner can have sixteen owners in one
		# field and only one in another. Let free workers claim the next
		# compact slice regardless of which field they just finished.
		var task:=WorkerThreadPool.add_group_task(_build_resident_slice.bind(tasks,surface.revision,job),tasks.size(),mini(workers,tasks.size()),true,"Resident terrain triangles and collision")
		if task<0:return []
		var pending:Array=[]
		for batch:Dictionary in tasks:
			for item:Dictionary in batch["items"]:scheduled[item.key]=true
			pending.append({"completed":batch.completed,"items":batch["items"]})
		# Join once before consuming any slice's worker-owned output.
		pending[0].group_task=task
		return pending
	return tasks

func _build_resident_slice(index:int,batches:Array,revision:int,job:Dictionary)->void:
	var batch:Dictionary=batches[index]
	_build_resident_lane(batch.field,revision,batch["items"],job,batch.completed)

func _build_resident_lane(field:Object,revision:int,items:Array,job:Dictionary,completed:Dictionary)->void:
	var bounds:=Rect2i()
	for item:Dictionary in items:
		var key:Vector3i=item.key
		var tile:=Rect2i(key.x,key.y,key.z,key.z)
		bounds=bounds.merge(tile) if bounds.has_area() else tile
	var reader:Object=field.capture_contact_core(bounds,revision,job.build_epoch)
	_build_resident_group(reader if reader!=null else field,items,job,completed,revision)

func _execute_edit_commands(commands:Array,revision_before:int)->Dictionary:
	return EditCommands.execute(native,commands,revision_before,qualify_surface_owners or triangle_page_terrain)

func _recoverable_edit_rejection(commands:Array,reply:PackedByteArray,before:PackedByteArray,after:PackedByteArray)->bool:
	if reply.size()<12 or reply.decode_u32(0)!=Codec.REPLY_MAGIC or reply.decode_u32(4) not in [2,3,28,38,41] or reply.decode_u32(8) not in [1,2,3]:return false
	if not Codec.reply_ok(before) or not Codec.reply_ok(after) or before.size()<16 or after.size()<16 or before.decode_u32(12)!=after.decode_u32(12):return false
	for command:PackedByteArray in commands:
		if command.size()<4 or command.decode_u32(0) not in [2,3,28,38,41]:return false
	var residency:Dictionary=native.residency_stats()
	return not residency.get("active",false) or residency.get("storage_failures",1)==0

# The ordered writer stays on this revision until it joins the task. Sampling
# uses bounded native queries and the worker only writes its private result.
func _prepare_edit_support(job:Dictionary,support_points:Array,support_before:Array,revision:int,output:Dictionary)->void:
	var started:=Time.get_ticks_usec()
	var support_after:=_edit_support_samples(support_points,revision)
	var support:Array=[]
	if support_before.size()==support_points.size() and support_after.size()==support_points.size():
		for index in support_points.size():support.append({"before":support_before[index],"after":support_after[index]})
	var support_snapshots:Array=job.get("support_snapshots",[])
	if support.size()==support_snapshots.size() and not support.is_empty() and ClassDB.class_exists("NativeVegetationSupport"):
		var helper:RefCounted=ClassDB.instantiate("NativeVegetationSupport")
		for index in support.size():
			var snapshot:Dictionary=support_snapshots[index]
			if not snapshot.has("offsets"):continue
			var prepared:Dictionary=helper.lost_roots(snapshot,support_before[index],support_after[index])
			support[index]["verdict"]=prepared
			if prepared.ok and not prepared.ids.is_empty() and snapshot.has("rows"):
				support[index]["survivors"]=helper.filter_ground(snapshot.rows,prepared.ids)
				support[index]["retired"]=helper.filter_ground(snapshot.rows,prepared.ids,true)
	output["support"]=support
	output["ms"]=(Time.get_ticks_usec()-started)/1000.0

func _start_support_before(groups:Array,revision:int,epoch:int)->Dictionary:
	var samples:={"values_before":[]}
	var prior:={"task":-1,"samples":samples}
	var count:=0
	for points:PackedVector3Array in groups:count+=points.size()
	if count>=512 and native.has_method("capture_edit_field"):
		var minimum:=Vector2i(2000,2000)
		var maximum:=Vector2i.ZERO
		for points:PackedVector3Array in groups:
			for point:Vector3 in points:
				var column:=Vector2i(floori(point.x),floori(point.z))
				minimum=minimum.min(column);maximum=maximum.max(column)
		# The field pins 32 m beyond its owner. Every probe reads its eight
		# lattice corners and the explicit block at the point.
		var size:Vector2i=(maximum-minimum+Vector2i.ONE).clamp(Vector2i.ONE,Vector2i(64,64))
		var origin:Vector2i=((minimum+maximum+Vector2i.ONE-size)/2).clamp(Vector2i.ZERO,Vector2i(2000,2000)-size)
		if minimum.x>=0 and minimum.y>=0 and maximum.x<2000 and maximum.y<2000 and Rect2i(origin,size).grow(32).encloses(Rect2i(minimum,maximum-minimum+Vector2i.ONE)):
			var field:Object=native.capture_edit_field(Rect2i(origin,size),revision,epoch)
			if field!=null:
				var sample:=func()->void:samples.values_before=_edit_support_samples(groups,revision,field)
				prior.task=WorkerThreadPool.add_task(sample,true,"Terrain support before edit")
				if prior.task>=0:return prior
	samples.values_before=_edit_support_samples(groups,revision)
	return prior

func _edit_support_samples(groups:Array,revision:int,field:Object=null)->Array:
	var output:Array=[]
	for points:PackedVector3Array in groups:
		var values:=PackedFloat32Array();var paved:=PackedFloat32Array()
		for offset in range(0,points.size(),512):
			var page:=points.slice(offset,mini(offset+512,points.size()))
			var packet:=Codec.command(40,[revision,page.size()]);packet.append_array(page.to_byte_array())
			var reply:PackedByteArray=field.execute(packet) if field!=null else _call(packet)
			if not Codec.reply_ok(reply) or reply.size()!=20+page.size()*8:return []
			values.append_array(reply.slice(20,20+page.size()*4).to_float32_array())
			paved.append_array(reply.slice(20+page.size()*4).to_float32_array())
		output.append({"density":values,"paved":paved})
	return output

# Called only by the ordered load/save worker or frozen publication worker.
# The outer archive selects the checkpoint atomically with all other components.
func _terrain_storage_sections(sections:Dictionary,path:String,writing:bool,profile:Dictionary={})->Dictionary:
	if not sections.has("terrain"):return {}
	var capture:RefCounted=sections.terrain if sections.terrain is RefCounted else null
	var bytes:PackedByteArray=sections.terrain if capture==null else PackedByteArray()
	if capture!=null and (not writing or not capture.is_class("NativeTerrainCapture")):return {}
	var checkpoint:bool=bytes.size()>=4 and bytes.slice(0,4).get_string_from_ascii()=="TFTR"
	if not writing and not checkpoint:return sections
	if not ClassDB.class_exists("NativeTerrainRegionStore"):return {}
	var inherited:=PackedByteArray()
	if writing and not _snapshot_exists(path):inherited=_initial_terrain_checkpoint
	if writing and _snapshot_exists(path):
		var reader:RefCounted=snapshot_codec if _storage_base_archive!=null and path==ProjectSettings.globalize_path(save_path) else ClassDB.instantiate("NativeWorldArchive")
		var old:Dictionary=reader.decode(reader.read(path))
		if old.get("ok",false):
			var previous:PackedByteArray=old.sections.terrain
			if previous.size()>=4 and previous.slice(0,4).get_string_from_ascii()=="TFTR":inherited=previous
	var store:RefCounted=ClassDB.instantiate("NativeTerrainRegionStore")
	var opened: bool=store.open_overlay(path+".terrain",_storage_base_terrain,writing) if _storage_base_terrain!=null else store.open_store(path+".terrain",writing)
	if not opened:return {}
	var converted:PackedByteArray
	if capture!=null:converted=store.publish_capture(capture,inherited)
	else:converted=store.publish_snapshot(bytes,inherited) if writing else store.expand_snapshot(bytes)
	if capture!=null:profile.capture=capture.stats()
	profile.merge(store.stats());store.close()
	if converted.is_empty():return {}
	var result:Dictionary=sections.duplicate();result.terrain=converted;return result

func _water_storage_sections(sections:Dictionary,path:String,writing:bool)->Dictionary:
	if not sections.has("volumetric_water"):return sections
	var frozen:bool=writing and _regional_capture("volumetric_water",sections.volumetric_water)
	var bytes:PackedByteArray=PackedByteArray() if frozen else sections.volumetric_water
	var magic:String=bytes.slice(0,4).get_string_from_ascii() if bytes.size()>=4 else ""
	var checkpoint:bool=magic in ["TFWS","TFWG"]
	if not writing:_water_pack_storage=magic=="TFWG"
	if not writing and not checkpoint:return sections
	if not ClassDB.class_exists("NativeWaterRegionStore"):return {}
	if public_cache!=null and writing:return {}
	if not writing and public_cache==null and not DirAccess.dir_exists_absolute(path+".water"):return {}
	var store:RefCounted=ClassDB.instantiate("NativeWaterRegionStore")
	var opened:bool
	if public_cache!=null: opened=store.open_public_view(public_cache)
	elif _storage_base_water!=null: opened=store.open_overlay(path+".water",_storage_base_water,writing)
	else: opened=store.open_view(path+".water") if generation_view and not writing else store.open_store(path+".water")
	if not opened:return {}
	var converted:PackedByteArray
	if not writing and public_cache!=null and magic=="TFWG" and (regional_water or ProjectSettings.get_setting("terraforest/test_public_water_regions",false)):
		var prepared:Dictionary=store.prepare_public_root(bytes)
		if not prepared.get("ok",false):store.close();return {}
		_prepared_water=prepared.prepared
		var projected:Dictionary=sections.duplicate();projected.volumetric_water=_prepared_water.get_bytes()
		return projected # The prepared native identity pins the read-only reader.
	if not writing and magic=="TFWG" and snapshot_preparers.has("volumetric_water") and store.has_method("prepare_saved_regions"):
		_prepared_water=store.prepare_saved_regions(bytes)
		store.close()
		if _prepared_water==null:return {}
		_water_checkpoint=bytes
		return sections # Retain the authenticated reference, never an empty replacement.
	if frozen:
		converted=store.publish_frozen_regions(sections.volumetric_water,_water_checkpoint)
	elif writing:
		# Streaming edited-ocean captures retain their existing receipt protocol.
		converted=store.pack_generated_snapshot(bytes) if _water_pack_storage and magic!="TFWT" else store.publish_water_snapshot(bytes)
	else:
		converted=store.unpack_generated_snapshot(bytes) if magic=="TFWG" else store.expand_water_snapshot(bytes)
	store.close()
	if converted.is_empty():return {}
	var result:Dictionary=sections.duplicate();result.volumetric_water=converted;return result

func _water_reference(sections:Dictionary)->PackedByteArray:
	var data:PackedByteArray=sections.get("volumetric_water",PackedByteArray())
	return data if data.size()>=80 and data.slice(0,4).get_string_from_ascii()=="TFWG" else PackedByteArray()

func _publish_frozen(sections:Dictionary,_payload:Variant,path:String,codec:RefCounted) -> Dictionary:
	var stages:Dictionary={};var start:=Time.get_ticks_usec();var phase:=start
	var capture:RefCounted=sections.get("terrain") if sections.get("terrain") is RefCounted else null
	var error:int
	stages.terrain_regions={}
	sections=_terrain_storage_sections(sections,path,true,stages.terrain_regions)
	stages.terrain_publish_us=Time.get_ticks_usec()-phase;phase=Time.get_ticks_usec()
	if not sections.is_empty():sections=_water_storage_sections(sections,path,true)
	stages.water_publish_us=Time.get_ticks_usec()-phase;phase=Time.get_ticks_usec()
	if sections.is_empty():error=ERR_INVALID_DATA
	elif codec.has_method("publish_sections"):
		stages.archive_encode_us=0
		error=codec.publish_sections(path,sections)
	else:
		var packed:PackedByteArray=codec.encode(sections)
		stages.archive_encode_us=Time.get_ticks_usec()-phase;phase=Time.get_ticks_usec()
		error=ERR_INVALID_DATA if packed.is_empty() else codec.publish(path,packed)
	stages.archive_publish_us=Time.get_ticks_usec()-phase
	if codec.has_method("publication_profile"):stages.regional=codec.publication_profile()
	var id:=DiskCache.digest(sections.terrain).hex_encode() if error==OK else ""
	var result:Dictionary={"success":error==OK,"snapshot_id":id,"write_us":Time.get_ticks_usec()-start,"stages":stages,"message":"World saved and verified; terrain and addon state published together" if error==OK else "ERROR: compound save failed; previous canonical snapshot retained"}
	if error==OK:result.water_checkpoint=_water_reference(sections)
	if error==OK and capture!=null:
		result.terrain_capture=capture;result.terrain_reference=sections.terrain
	mutex.lock();_publication_done=true;mutex.unlock()
	semaphore.post()
	return result

func _finish_publication(wait:bool=false) -> void:
	if not publication_thread.is_started():return
	mutex.lock();var done:=_publication_done;mutex.unlock()
	if not wait and not done:return
	var result:Dictionary=publication_thread.wait_to_finish()
	result.stages.terrain_capture_us=_publication_capture_us
	if result.success and result.has("terrain_capture"):
		if not native.commit_storage_snapshot(result.terrain_capture,result.terrain_reference):
			# The root is durable, but an unexpected reset invalidated this baseline.
			# Do not permit a later incremental save against the wrong checkpoint.
			write_allowed=false;result.success=false;result.message="ERROR: world saved but terrain baseline changed; reopen required before further saves"
	_last_save_success=result.success
	if result.success:
		_water_checkpoint=result.water_checkpoint
		_durable_components=_publication_components
		_durable_epoch=_publication_epoch;_durable_revision=_publication_revision
	_publication_components={}
	# Terrain edits may have progressed since capture. Never certify those newer
	# derived packets under the identity of this older, now-durable save.
	var stats:PackedByteArray=_call(Codec.command(0))
	if result.success and component_epoch==_publication_epoch and Codec.reply_ok(stats) and stats.decode_u32(12)==_publication_revision:
		_set_cache_snapshot(result.snapshot_id)
	mutex.lock()
	_last_save_profile={"apply_us":_publication_apply_us,"write_us":result.write_us,"success":result.success,"stages":result.stages,"async":true}
	_save_reserved=false;_publication_done=false
	mutex.unlock()
	_push({"kind":"message","message":result.message,"operation":"save","success":result.success})

func _begin_publication(apply_us:int) -> bool:
	# Legacy standalone saves keep their original path. Compound world saves use
	# native publication on a single bounded job, retaining their existing lease.
	if snapshot_codec==null or temporary or not _snapshot_writable() or not write_allowed or not _component_capture_valid:return false
	var captured_at:=Time.get_ticks_usec()
	var capture:RefCounted=native.capture_storage_snapshot()
	if capture==null:return false
	var sections:Dictionary=components.duplicate();sections["terrain"]=capture
	_publication_components=components.duplicate()
	_publication_epoch=component_epoch;_publication_revision=capture.stats().revision;_publication_apply_us=apply_us
	_publication_capture_us=Time.get_ticks_usec()-captured_at
	mutex.lock();_publication_done=false;mutex.unlock()
	return publication_thread.start(_publish_frozen.bind(sections,null,ProjectSettings.globalize_path(save_path),snapshot_codec),Thread.PRIORITY_NORMAL)==OK

func _shutdown_save() -> String:
	# The worker has joined publication and drained accepted mutations. Godot's
	# native packed-array equality compares every captured byte, including opaque
	# addon state; revision/epoch additionally cover terrain edits and resets.
	# Ordinary dirty exits still publish through the same durable save path.
	if _last_save_success and snapshot_codec!=null and not temporary and _snapshot_writable() and write_allowed and _component_capture_valid and component_epoch==_durable_epoch and components==_durable_components:
		var stats:PackedByteArray=_call(Codec.command(0))
		if Codec.reply_ok(stats) and stats.decode_u32(12)==_durable_revision and FileAccess.file_exists(save_path):
			# An unchanged capture can still have lost a pack since the last save.
			if _regional_capture("volumetric_water",components.get("volumetric_water")):
				var verified:=_water_storage_sections({"volumetric_water":components.volumetric_water},ProjectSettings.globalize_path(save_path),true)
				if verified.is_empty() or verified.volumetric_water!=_water_checkpoint:
					_last_save_success=false
					return "ERROR: saved water dependencies unavailable; world kept open"
			shutdown_profile.reused=true
			return "World already saved and verified; unchanged shutdown capture"
	return _save()

func _save() -> String:
	_save_write_stages={}
	var phase_begin:=Time.get_ticks_usec()
	_last_save_success = false
	if temporary:
		return "Temporary test world: save skipped"
	if not _snapshot_writable():
		return "ERROR: save blocked: %s; previous canonical snapshot retained" % _snapshot_write_block_reason()
	if not write_allowed:
		return "ERROR: save blocked by world initialization or snapshot validation failure; previous canonical snapshot retained"
	if not _component_capture_valid:
		return "ERROR: invalid addon capture; previous canonical snapshot retained"
	var capture:RefCounted
	var payload:=PackedByteArray()
	if snapshot_codec!=null:
		capture=native.capture_storage_snapshot()
		if capture==null:return "ERROR: native capture failed; previous save retained"
	else:
		var response:PackedByteArray=_call(Codec.command(4,[3]))
		if not Codec.reply_ok(response):return "ERROR: native save failed; previous save retained"
		payload=response.slice(12)
	_save_write_stages["terrain_capture_us"]=Time.get_ticks_usec()-phase_begin
	phase_begin=Time.get_ticks_usec()
	if snapshot_codec != null:
		var sections: Dictionary = components.duplicate()
		sections["terrain"] = capture
		_save_write_stages.terrain_regions={}
		sections=_terrain_storage_sections(sections,ProjectSettings.globalize_path(save_path),true,_save_write_stages.terrain_regions)
		_save_write_stages.terrain_publish_us=Time.get_ticks_usec()-phase_begin;phase_begin=Time.get_ticks_usec()
		if sections.is_empty():return "ERROR: terrain checkpoint save failed; previous canonical snapshot retained"
		sections=_water_storage_sections(sections,ProjectSettings.globalize_path(save_path),true)
		_save_write_stages.water_publish_us=Time.get_ticks_usec()-phase_begin;phase_begin=Time.get_ticks_usec()
		if sections.is_empty():return "ERROR: water checkpoint save failed; previous canonical snapshot retained"
		var publish_error:int
		if snapshot_codec.has_method("publish_sections"):
			_save_write_stages["archive_encode_us"]=0
			publish_error=snapshot_codec.publish_sections(ProjectSettings.globalize_path(save_path),sections)
		else:
			var packed: PackedByteArray = snapshot_codec.encode(sections)
			_save_write_stages["archive_encode_us"]=Time.get_ticks_usec()-phase_begin
			phase_begin=Time.get_ticks_usec()
			publish_error=ERR_INVALID_DATA if packed.is_empty() else snapshot_codec.publish(ProjectSettings.globalize_path(save_path),packed)
		if publish_error!=OK:
			return "ERROR: compound save failed; previous canonical snapshot retained"
		if not native.commit_storage_snapshot(capture,sections.terrain):
			write_allowed=false
			return "ERROR: world saved but terrain baseline changed; reopen required before further saves"
		_save_write_stages["archive_publish_us"]=Time.get_ticks_usec()-phase_begin
		if snapshot_codec.has_method("publication_profile"):_save_write_stages["regional"]=snapshot_codec.publication_profile()
		phase_begin=Time.get_ticks_usec()
		_set_cache_snapshot(DiskCache.digest(sections.terrain).hex_encode())
		_flush_current_packets()
		_save_write_stages["cache_us"]=Time.get_ticks_usec()-phase_begin
		_last_save_success = true
		_water_checkpoint=_water_reference(sections)
		_durable_components=components.duplicate();_durable_epoch=component_epoch;_durable_revision=capture.stats().revision
		return "World saved and verified; terrain and addon state published together"
	var tmp: String = save_path + ".tmp.%d" % OS.get_process_id()
	var file: FileAccess = FileAccess.open(tmp, FileAccess.WRITE)
	if file == null or not file.is_open():
		return "ERROR: cannot open save temporary (%d); previous save retained" % FileAccess.get_open_error()
	file.store_buffer(payload)
	file.flush()
	var write_error: Error = file.get_error()
	var written: int = file.get_length()
	file.close()
	file = null
	if write_error != OK or written != payload.size():
		return "ERROR: save write/flush failed (%d, %d/%d bytes); original retained" % [write_error, written, payload.size()]
	# Read-back checks happen on the worker BEFORE rotating the old save.
	var verify: PackedByteArray = FileAccess.get_file_as_bytes(tmp)
	if verify != payload:
		return "ERROR: save read-back mismatch; original retained"
	var path: String = ProjectSettings.globalize_path(save_path)
	var temp_path: String = ProjectSettings.globalize_path(tmp)
	var had_original: bool = FileAccess.file_exists(save_path)
	if had_original:
		if FileAccess.file_exists(save_path + ".bak"):
			var remove_error: Error = DirAccess.remove_absolute(path + ".bak")
			if remove_error != OK:
				return "ERROR: cannot rotate backup (%d); original retained" % remove_error
		var backup_error: Error = DirAccess.rename_absolute(path, path + ".bak")
		if backup_error != OK:
			return "ERROR: cannot rotate save backup (%d); original retained" % backup_error
	var publish_error: Error = DirAccess.rename_absolute(temp_path, path)
	if publish_error != OK:
		if had_original:
			var restore_error: Error = DirAccess.rename_absolute(path + ".bak", path)
			if restore_error != OK:
				return "ERROR: save publish %d / restore %d; recover retained .bak" % [publish_error, restore_error]
		return "ERROR: cannot publish save (%d); original restored" % publish_error
	_set_cache_snapshot(DiskCache.digest(payload).hex_encode())
	_flush_current_packets()
	_last_save_success = true
	return "World saved and verified; previous snapshot retained as .bak"

func _prepare_component_restores()->Dictionary:
	var prepared:Dictionary={}
	if _prepared_water!=null:
		if write_allowed:prepared.volumetric_water=_prepared_water
		_prepared_water=null
	for name:String in snapshot_preparers:
		if components.has(name) and not prepared.has(name):
			var value=snapshot_preparers[name].prepare(components[name])
			if value!=null:prepared[name]=value
	return prepared

func _initialize_generated_components() -> bool:
	_prepared_water=null;_water_checkpoint=PackedByteArray()
	components = {}
	if world_generator in [4,6,7,8,9,10,11,12,13,14,15,16,17,19,20,21,22,23,24,25,26,27,28,29,30,31,32,33,34,35,36,37,38] and snapshot_validators.has("volumetric_water"):
		var fitted:Dictionary=preload("res://addons/volumetric_terrain/generated_lakes.gd").describe(native,world_generator)
		if not fitted.get("ok",false):write_allowed=false;return false
		var records:Array=fitted.records
		if world_generator in [19,21,23,25,27,29,31,33,35,36,37,38]:print("GENERATED_LAKE_ADMISSION accepted=",records.size()," rejected=",fitted.rejected," samples=",fitted.height_samples)
		# New worlds start from definitions, which the regional validator accepts.
		# Encoding an empty regional snapshot here would mark unfilled lakes cached.
		var catalog: RefCounted=ClassDB.instantiate("NativeLakeCatalog")
		var encoded: PackedByteArray=catalog.encode(records)
		if encoded.is_empty() or not snapshot_validators["volumetric_water"].validate_snapshot(encoded):
			write_allowed=false
			return false
		components["volumetric_water"]=encoded
		if _initial_lake_bake!=null:
			var revision:=_call(Codec.command(0));var epoch:=_call(Codec.command(13))
			if not Codec.reply_ok(revision) or not Codec.reply_ok(epoch):write_allowed=false;return false
			var baked:Dictionary=_initial_lake_bake.run(native,encoded,revision.decode_u32(12),epoch.decode_u32(12),30000,world_generator in [37,38])
			initial_lakes_result=baked.duplicate();initial_lakes_result.erase("snapshot")
			print("OFFLINE_GENERATED_LAKES ",JSON.stringify(initial_lakes_result))
			if not baked.get("ok",false):write_allowed=false;return false
			components["volumetric_water"]=baked.snapshot
	return true

func _load() -> String:
	_prepared_water=null;_water_checkpoint=PackedByteArray()
	if public_cache!=null:
		var state: Dictionary=public_cache.state()
		if not state.get("critical_ready",false) or state.identity!=_public_manifest or not _snapshot_exists(ProjectSettings.globalize_path(save_path)):
			write_allowed=false; return "ERROR: public world view unavailable; no replacement world generated"
	if (not _initial_earthworks.is_empty() or _initial_lake_bake!=null) and (readonly_snapshot or FileAccess.file_exists(save_path)):
		write_allowed=false;return "ERROR: offline generation never replaces existing world data"
	if (temporary and not readonly_snapshot) or not _snapshot_exists(ProjectSettings.globalize_path(save_path)):
		if not Codec.reply_ok(_call(Codec.command(6,[world_seed,world_generator]))):
			write_allowed=false
			return "ERROR: unsupported world generator"
		if not _initial_earthworks.is_empty():
			if temporary:initial_earthworks_result=native.bake_generated_earthworks(_initial_earthworks)
			else:
				var page_limit:int=native.residency_stats().resident_limit
				initial_earthworks_result=native.bake_generated_earthworks_staged(_initial_earthworks,ProjectSettings.globalize_path(save_path)+".terrain",page_limit,2048,build_epoch)
			if not initial_earthworks_result.get("ok",false):write_allowed=false;return "ERROR: offline earthworks rejected: "+str(initial_earthworks_result.get("reason","native bake failed"))
			_initial_terrain_checkpoint=initial_earthworks_result.get("checkpoint",PackedByteArray())
			initial_earthworks_result.erase("checkpoint")
			print("OFFLINE_EARTHWORKS ",JSON.stringify(initial_earthworks_result))
		if not _initialize_generated_components():
			return "ERROR: generated lake definitions unavailable"
		snapshot_id = "new_generator_%d_seed_%d"%[world_generator,world_seed]+("_plan_"+_initial_plan_digest if not _initial_earthworks.is_empty() else "")
		return "New world"
	var payload: PackedByteArray = snapshot_codec.read(ProjectSettings.globalize_path(save_path)) if snapshot_codec != null else FileAccess.get_file_as_bytes(save_path)
	var restored: Dictionary = {}
	var stored_snapshot_id:=""
	var stored_checkpoint:=PackedByteArray()
	if snapshot_codec != null and (payload.size() < 4 or payload.decode_u32(0) != 0x32575254):
		var decoded: Dictionary = snapshot_codec.decode(payload)
		if not decoded.get("ok", false):
			write_allowed = false
			return "ERROR: invalid compound snapshot; original file protected"
		var stored_terrain:PackedByteArray=decoded.sections.terrain
		if stored_terrain.size()==40 and stored_terrain.slice(0,4).get_string_from_ascii()=="TFTR":
			stored_snapshot_id=DiskCache.digest(stored_terrain).hex_encode();stored_checkpoint=stored_terrain
		restored = _water_storage_sections(decoded["sections"],ProjectSettings.globalize_path(save_path),false)
		if restored.is_empty():
			write_allowed=false
			return "ERROR: water checkpoint unavailable or invalid; original file protected"
		# Regional checkpoints remain regional in memory. Native worker-owned page
		# faults read verified products; no expanded world-sized byte array is built.
		if stored_checkpoint.is_empty():
			restored=_terrain_storage_sections(restored,ProjectSettings.globalize_path(save_path),false)
			if restored.is_empty():
				write_allowed=false;return "ERROR: terrain checkpoint unavailable or invalid; original file protected"
		var validators:Dictionary=snapshot_validators
		if snapshot_validation!=null:
			var prepared:Dictionary=snapshot_validation.prepare(restored)
			if not prepared.get("ok",false):
				print("ADDON_RESTORE_REJECTED reason=",prepared.get("reason","Schema preparation failed"))
				write_allowed=false;return "ERROR: invalid addon snapshot; original file protected"
			validators=prepared.validators
		for key: String in validators:
			# prepare_saved_regions already verified every packet AND the canonical digest.
			if key=="volumetric_water" and _prepared_water!=null and not _water_checkpoint.is_empty():continue
			if restored.has(key) and not validators[key].validate_snapshot(restored[key]):
				print("ADDON_RESTORE_REJECTED section=",key," bytes=",restored[key].size())
				write_allowed = false
				return "ERROR: invalid addon snapshot; original file protected"
		payload = restored["terrain"]
		restored.erase("terrain")
	snapshot_id = stored_snapshot_id if not stored_snapshot_id.is_empty() else DiskCache.digest(payload).hex_encode()
	if not stored_checkpoint.is_empty():
		var mounted: bool
		if public_cache!=null:
			mounted=native.mount_public_checkpoint(public_cache,stored_checkpoint,public_minimum,public_maximum)
			if mounted:
				_public_mesh_store=ClassDB.instantiate("NativeTerrainRegionStore")
				mounted=_public_mesh_store.open_public_view(public_cache,stored_checkpoint)
				_public_terrain_checkpoint=stored_checkpoint
		elif _storage_base_terrain!=null: mounted=native.mount_overlay_checkpoint(ProjectSettings.globalize_path(save_path)+".terrain",_storage_base_terrain,stored_checkpoint)
		else: mounted=native.mount_storage_checkpoint(ProjectSettings.globalize_path(save_path)+".terrain",stored_checkpoint)
		if not mounted:
			write_allowed=false
			return "ERROR: terrain checkpoint unavailable or invalid; original file protected"
	else:
		var data := Codec.command(5)
		data.append_array(payload)
		var reply: PackedByteArray = _call(data)
		if not Codec.reply_ok(reply):
			write_allowed = false
			return "ERROR: invalid world snapshot; original file left untouched"
	var info: PackedByteArray = _call(Codec.command(0))
	if info.size() >= 36:
		world_seed = info.decode_u32(32)
	world_generator=int(native.residency_stats().generator) if not stored_checkpoint.is_empty() else payload.decode_u32(28) if payload.decode_u32(4) in [2,3] else 1
	components = restored
	write_allowed = true
	return "World loaded"

func _build_bricks(key: Vector3i, expected_build_epoch: int, selected: Array) -> Dictionary:
	var begin := Time.get_ticks_usec()
	var bottoms: Array=selected if not selected.is_empty() else [0,32,64,96,128,160,192,224]
	var parts: Array[Dictionary]=[]
	var bytes:=0
	var triangles:=0
	var revision: int=_call(Codec.command(0)).decode_u32(12)
	for bottom: int in bottoms:
		if _call(Codec.command(13)).decode_u32(12)!=expected_build_epoch: return {"cancelled":true}
		_snapshot_token+=1
		if not native.experimental_snapshot_submit_brick(key.x,key.y,key.z,_snapshot_token,revision,bottom,bottom+32): return {"error":"Brick admission failed"}
		var rows: Array=[]
		while rows.is_empty():
			rows=native.experimental_snapshot_poll()
			if rows.is_empty(): OS.delay_usec(1000)
		if bool(rows[0].get("stale",true)): return {"cancelled":true}
		var envelope: Dictionary=native.experimental_snapshot_encode_brick(rows[0],key.x,key.y,key.z)
		if envelope.is_empty():
			if _call(Codec.command(13)).decode_u32(12)!=expected_build_epoch: return {"cancelled":true}
			return {"error":"Brick conversion failed"}
		var part: Dictionary=Codec.decode_mesh(envelope.packet)
		if part.has("error"): return part
		var recipes: Dictionary=collision_recipes.prepare(part.faces,_collision_piece_triangles)
		if not recipes.ok: return {"error":recipes.error}
		part["collision_pieces"]=recipes.pieces
		part["faces"]=PackedVector3Array()
		part["brick_bottom"]=bottom
		parts.append(part)
		bytes+=int(part.bytes)
		triangles+=int(part.triangles)
	if _call(Codec.command(13)).decode_u32(12)!=expected_build_epoch: return {"cancelled":true}
	return {"key":key,"step":1,"bricks":parts,"brick_partial":not selected.is_empty(),"bytes":bytes,"triangles":triangles,"worker_ms":(Time.get_ticks_usec()-begin)/1000.0}

func try_placement_target(point:Vector3,normal:Vector3,revision:int)->Dictionary:
	if native==null or not native.has_method("try_placement_target") or not mutex.try_lock():return {}
	var barriers:=["edit","save","material_edit","reset","load","republish"]
	var available:bool=not stopping and active_kind not in barriers
	if available:
		for job:Dictionary in jobs:
			if job.kind in barriers:
				available=false
				break
	var reply:=PackedByteArray()
	if available:
		reply=native.try_placement_target(Codec.terrain_target_command(point,normal,revision,build_epoch))
	mutex.unlock()
	return {} if reply.is_empty() else Codec.decode_terrain_target(reply)

func _execute_density_query(job: Dictionary) -> void:
	var query_started:=Time.get_ticks_usec()
	var queue_ms: float=(query_started-int(job.get("submitted_us",query_started)))/1000.0
	if job.kind=="placement_target":
		if job.get("region",false):
			var origin:=Vector3i(job.point)
			var packet:=Codec.command(46,[job.revision,job.build_epoch,origin.x,origin.y,origin.z])
			var reply:=_call(packet)
			var ok:bool=Codec.reply_ok(reply) and reply.size()==528 and reply.decode_u32(12)==job.revision
			_push({"kind":"placement_target","status":"region" if ok else "stale","token":job.token,
				"epoch":job.epoch,"requested_revision":job.revision,"revision":job.revision,"origin":origin,
				"empty":reply.slice(16) if ok else PackedByteArray()})
			return
		var target:Dictionary=Codec.decode_terrain_target(_call(Codec.terrain_target_command(job.point,job.normal,job.revision,job.build_epoch)))
		target.merge({"kind":"placement_target","token":job.token,"epoch":job.epoch,"requested_revision":job.revision,"query_ms":(Time.get_ticks_usec()-query_started)/1000.0,"queue_ms":queue_ms})
		_push(target);return
	var reply: PackedByteArray=_call(Codec.density_ray_command(job["from"],job["to"],job["budget"],job["build_epoch"],true))
	var result: Dictionary=Codec.decode_density_ray(reply)
	if result.get("cells",0)>job["budget"]:
		result={"status":"error","error":"Density query exceeded requested budget"}
	if result.has("revision") and result.revision!=job["revision"]:
		result.erase("position");result.erase("fraction");result["status"]="stale"
	if result.get("status")=="hit" and job.get("with_material",false):
		# Two optional native point samples on the existing worker, never a
		# synchronous main-thread query or a new owner of terrain state.
		var probe:=Codec.point_command(result.position-result.normal*.10);probe.encode_u32(0,26)
		var material_reply:=_call(probe)
		if Codec.reply_ok(material_reply) and material_reply.size()>=24:result["surface_material"]=material_reply.decode_u32(12)
		var height_reply:=_call(Codec.point_command(result.position))
		if Codec.reply_ok(height_reply) and height_reply.size()>=20:result["surface_depth"]=maxf(0.0,height_reply.decode_float(12)-result.position.y)
	result.merge({"kind":"density_ray","token":job["token"],"epoch":job["epoch"],"requested_revision":job["revision"],"build_epoch":job["build_epoch"],"queue_ms":queue_ms,"query_ms":(Time.get_ticks_usec()-query_started)/1000.0,"worker_finished_us":Time.get_ticks_usec()})
	_push(result)

func _execute_material_edit(job: Dictionary) -> void:
	var started:=Time.get_ticks_usec()
	var result:Dictionary={"accepted":false,"changes":0,"status":"stale"}
	var cancel:=_call(Codec.command(13))
	var info:PackedByteArray=job.field.execute(Codec.command(0))
	if Codec.reply_ok(cancel) and cancel.decode_u32(12)==job.build_epoch and Codec.reply_ok(info) and info.decode_u32(12)==job.field_revision:
		result=job.field.material_box(native,job.minimum,job.maximum,job.add,job.revision,job.field_revision)
		result["status"]="ok" if result.get("accepted",false) else "rejected"
	result.merge({"kind":"material_edit","token":job.token,"epoch":job.epoch,"requested_revision":job.revision,"queue_ms":(started-job.submitted_us)/1000.0,"worker_ms":(Time.get_ticks_usec()-started)/1000.0})
	_push(result)

func _survey_visibility(points:PackedVector3Array,warming:bool)->Dictionary:
	# Native scans stop after 16 expensive columns. Reuse this worker turn
	# for a bounded continuation of the same (at most 256 point) request.
	var started:=Time.get_ticks_usec()
	var result:Dictionary=native.survey_water_visibility(points)
	if not warming or not result.get("ok",false):return result
	var mask:PackedByteArray=result.visible
	while not mask.is_empty() and mask.size()<points.size() and Time.get_ticks_usec()-started<1000:
		var part:Dictionary=native.survey_water_visibility(points.slice(mask.size()))
		if not part.get("ok",false) or part.revision!=result.revision or part.visible.is_empty():return {"ok":false}
		mask.append_array(part.visible)
	result.visible=mask
	result.generation_ms=(Time.get_ticks_usec()-started)/1000.0
	return result

func _execute_lake_slice(job: Dictionary) -> void:
	var started:=Time.get_ticks_usec()
	var status: int=-4
	var cache_event:="disabled"
	var info:=_call(Codec.command(0));var cancel:=_call(Codec.command(13))
	if Codec.reply_ok(info) and Codec.reply_ok(cancel) and info.decode_u32(12)==job.density_revision and cancel.decode_u32(12)==job.build_epoch:
		status=job.builder.sample_terrain(native,2048,job.density_revision,job.build_epoch)
		cancel=_call(Codec.command(13))
		if not Codec.reply_ok(cancel) or cancel.decode_u32(12)!=job.build_epoch:status=-4
	var finished:=Time.get_ticks_usec()
	var worker_ms:=float(job.get("accumulated_worker_ms",0.0))+(finished-started)/1000.0
	var queue_ms:=float(job.get("accumulated_queue_ms",0.0))+(started-int(job.get("submitted_us",started)))/1000.0
	# Continue bounded preparation on the worker queue instead of waiting for a
	# main-thread result and another rendered frame after every native slice.
	# Keep the original revision/epoch and pending reservation. Mutations ahead
	# of this continuation still run first and invalidate its next native call.
	if status==0:
		mutex.lock()
		var requeued:bool=not stopping and jobs.size()<96 and jobs.size()+results.size()<128
		if requeued:
			job["accumulated_worker_ms"]=worker_ms;job["accumulated_queue_ms"]=queue_ms
			job["submitted_us"]=finished
			jobs.push_back(job)
		mutex.unlock()
		if requeued:
			semaphore.post()
			return
	_push({"kind":"lake_slice","status":status,"token":job.token,"epoch":job.epoch,"revision":job.revision,
		"lake_cache":cache_event,"lake_identity":"",
		"queue_ms":queue_ms,"worker_ms":worker_ms})

func _service_lake_slice(soft_budget_us:int=0) -> void:
	# At most sixteen short native slices per service point. The normal worker loop
	# permits a short interaction quantum before another large background mesh;
	# region servicing uses the same bounded quantum to avoid multiplying
	# water queue latency by each background terrain-region build.
	var began:=Time.get_ticks_usec()
	for attempt in 16:
		var selected: Dictionary={}
		mutex.lock()
		if not stopping:
			for index in range(jobs.size()):
				var kind: String=jobs[index].get("kind","")
				if kind=="lake_slice":
					selected=jobs[index];jobs.remove_at(index);break
				if kind not in ["mesh","relight","height","surface_batch","density_ray"]: break
		mutex.unlock()
		if selected.is_empty():return
		_execute_lake_slice(selected)
		if Time.get_ticks_usec()-began>=soft_budget_us:return

func _execute_density_batch(job: Dictionary) -> void:
	var started:=Time.get_ticks_usec()
	var values:=PackedFloat32Array()
	var status: String="ok"
	# At most eight native pages per reservation. No mutation executes between
	# pages; every reply must still match the captured revision. Never publish
	# partial values if a later page is malformed or stale.
	for offset in range(0,job.points.size(),512):
		var page: PackedVector3Array=job.points.slice(offset,mini(offset+512,job.points.size()))
		var packet:=Codec.command(31 if job.get("interpolated",false) else 29,[job.revision,page.size()])
		if job.support_depth>0: packet=Codec.command(30,[job.revision,page.size(),job.support_depth])
		packet.append_array(page.to_byte_array())
		var reply: PackedByteArray=_call(packet)
		if Codec.reply_ok(reply) and reply.size()==20+page.size()*4 and reply.decode_u32(12)==job.revision and reply.decode_u32(16)==page.size():
			values.append_array(reply.slice(20).to_float32_array())
		else:
			status="stale" if reply.size()>=12 and reply.decode_u32(8)==4 else "error"
			values.clear();break
	_push({"kind":"density_batch","token":job.token,"epoch":job.epoch,"revision":job.revision,"status":status,"values":values,"worker_us":Time.get_ticks_usec()-started})

func _execute_surface_batch(job:Dictionary)->void:
	var points:PackedVector3Array=job.points
	var normals:=PackedVector3Array();normals.resize(points.size())
	var packet:PackedByteArray=Codec.command(17,[points.size()])
	packet.append_array(points.to_byte_array())
	var content:=""
	var cache_key:=Vector3i.ZERO
	if job.has("cache_owner") and disk_cache.enabled and not _input_active():
		var owner:Vector2i=job.cache_owner
		cache_key=Vector3i(owner.x*64,owner.y*64,64)
		var dependency:String=str(native.geometry_cache_key(cache_key.x,cache_key.y,64,1).get("key",""))
		if not dependency.is_empty():content=("surface-page-v1|"+dependency+"|"+DiskCache.digest(packet).hex_encode()).sha256_text()
	var reply:PackedByteArray=disk_cache.load_surface(cache_key,content) if not content.is_empty() else PackedByteArray()
	var cached:=not reply.is_empty()
	if not cached:reply=_call(packet)
	if Codec.reply_ok(reply) and reply.size()==16+points.size()*24 and reply.decode_u32(12)==points.size():
		if not cached and not content.is_empty():disk_cache.store_packet(cache_key,reply,content)
		var count:int=points.size()
		points=Codec._packed_channel(reply,16,count,12,TYPE_PACKED_VECTOR3_ARRAY)
		normals=Codec._packed_channel(reply,16+count*12,count,12,TYPE_PACKED_VECTOR3_ARRAY)
	else:
		points=PackedVector3Array();normals=PackedVector3Array()
	_push({"kind":"surface_batch","points":points,"normals":normals,"token":job.token,"epoch":job.epoch,"revision":job.revision})

func _service_surface_batches(soft_budget_us:int=1500)->void:
	var began:=Time.get_ticks_usec()
	for attempt in 4:
		var selected:Dictionary={}
		mutex.lock()
		if not stopping:
			for index in jobs.size():
				var candidate:Dictionary=jobs[index]
				var kind:String=candidate.get("kind","")
				if kind=="surface_batch":
					selected=candidate;jobs.remove_at(index);break
				if kind not in ["mesh","relight","height"] or candidate.get("interaction_mesh",false):break
		mutex.unlock()
		if selected.is_empty():return
		_execute_surface_batch(selected)
		if Time.get_ticks_usec()-began>=soft_budget_us:return

func _service_density_query() -> void:
	# Worker-only cooperative read point. Keep the current mesh's completed
	# regions; never cancel/restart its work merely to answer a target query.
	var query: Dictionary={}
	mutex.lock()
	if not stopping:
		for index in range(jobs.size()):
			var kind: String=jobs[index].get("kind","")
			if kind in ["density_ray","density_batch","placement_target"]:
				query=jobs[index];jobs.remove_at(index);break
			# Never cross mutations, saves, or unknown future job types.
			if kind not in ["mesh","relight","height","surface_batch"]: break
	mutex.unlock()
	if not query.is_empty():
		if query.kind=="density_batch": _execute_density_batch(query)
		else: _execute_density_query(query)

# The worker has restored the verified checkpoint, but scene initialization
# can take seconds before the first poll. Prepare the native planner's first
# choices here. Actual demand still owns stamps, publication and collision.
func _prepare_arrival_meshes(point:Vector3)->void:
	if not point.is_finite() or _startup_meshes!=null or not cache_valid or snapshot_id.length()!=64:return
	var planner:RefCounted=ClassDB.instantiate("NativeTerrainPlanner")
	var plan:Dictionary=planner.requests(point,true,{}, {},[])
	if not plan.get("ok",false):return
	var cache:=MeshHandoff.new()
	mutex.lock()
	var ticket:=build_epoch
	mutex.unlock()
	for key:Vector3i in plan.requests:
		if cache.rows.size()>=ARRIVAL_MESH_LIMIT:break
		mutex.lock()
		var done:=stopping or build_epoch!=ticket or not jobs.is_empty() or results.is_empty()
		mutex.unlock()
		if done:break
		# Use the mounted checkpoint, including all edits and the normal public
		# halo check. Do not rely on an unmodified base or guess missing cells.
		var packet:=_build(key,false,ticket,false,[],false,true)
		if packet.has("error") or packet.get("cancelled",false):break
		var size:=int(packet.get("bytes",-1))
		if size<0 or size>ARRIVAL_MESH_BYTES-cache.bytes:break
		cache.remember(key,packet,ticket)
	if cache.seal(snapshot_id,_handoff_signature(survey_compatibility),ticket):
		_startup_meshes=cache
		_prepared_arrival=true

func _execute_mesh(job: Dictionary, interactive: bool=false) -> void:
	var result:Dictionary={}
	if _startup_meshes!=null:
		var current:bool=cache_valid and _startup_meshes.identity==snapshot_id
		if _prepared_arrival:
			current=current and job.get("startup",false) and _startup_meshes.epoch==job.build_epoch
		if current:result=_startup_meshes.take(job.key)
		if not current or _startup_meshes.rows.is_empty():
			_startup_meshes=null
			_prepared_arrival=false
	if result.is_empty():result=_build(job.key,bool(job.get("base",false)),int(job.build_epoch),bool(job.get("relight_cache",false)),[],interactive,bool(job.get("startup",false)))
	else:
		handoff_hits+=1
		result["cache_stats"]=disk_cache.counters()
		if _call(Codec.command(13)).decode_u32(12)!=job.build_epoch:result={"cancelled":true}
	if _generation_meshes!=null:_generation_meshes.remember(job.key,result,int(job.build_epoch))
	result["kind"]="mesh"
	result["key"]=job.key
	result["stamp"]=job.stamp
	result["epoch"]=job.epoch
	_push(result)

func _service_interaction_mesh() -> void:
	# One bounded 16m read-only build between background owners. The nested
	# build disables cooperative servicing, so this cannot recurse or starve
	# a queued mutation. Retain the interrupted container's completed owners.
	var selected: Dictionary={}
	var prior_diagnostic: Dictionary={}
	mutex.lock()
	if not stopping:
		for index in range(jobs.size()):
			var job: Dictionary=jobs[index]
			var kind: String=job.get("kind","")
			if kind=="mesh" and job.get("interaction_mesh",false):
				selected=job;selected["build_epoch"]=build_epoch
				jobs.remove_at(index)
				if diagnostic_enabled:
					prior_diagnostic=diagnostic_active
					diagnostic_active={"kind":"interactive_mesh","key":str(job.key),"started_us":Time.get_ticks_usec(),"submitted_us":job.get("submitted_us",0)}
				break
			if kind not in ["mesh","relight","height","surface_batch","density_ray"]: break
	mutex.unlock()
	if not selected.is_empty():
		_execute_mesh(selected,true)
		mutex.lock()
		if diagnostic_enabled: diagnostic_active=prior_diagnostic
		mutex.unlock()

func _owner_size(key:Vector3i,columns:bool)->int:
	return mini(64 if columns else 32,key.z)

func _store_geometry(key:Vector3i,packet:PackedByteArray,content:String,startup:bool)->void:
	if not startup or not regional_water or public_cache==null:
		disk_cache.store_packet(key,packet,content)
		return
	# All parts use a digest of their actual dependencies. Old geometry
	# cannot be promoted under a later snapshot after a replayed edit.
	if content.is_empty() or _arrival_writes.size()>=256:return
	if packet.size()>mini(disk_cache.byte_limit,8*1024*1024)-_arrival_write_bytes:return
	_arrival_writes.append({"key":key,"packet":packet,"content":content})
	_arrival_write_bytes+=packet.size()

func _build_regions(key: Vector3i, expected_build_epoch: int, selected: Array, foreground: bool=false, columns: bool=false, startup: bool=false) -> Dictionary:
	var begin:=Time.get_ticks_usec()
	var size:=_owner_size(key,columns)
	var step:=maxi(1,key.z/32)
	var height:=256 if columns else 32
	var parts: Array[Dictionary]=[]
	var bytes:=0
	var triangles:=0
	var hits:=0
	var stages: Dictionary={"parallel_columns":0,"parallel_batches":0,"native_ms_serial_only":true,"key_us":0,"read_us":0,"build_us":0,"decode_us":0,"light_us":0,"write_us":0,"recipes_us":0,"native_ms":[0.0,0.0,0.0,0.0]}
	var prefetched:Dictionary={}
	var built_columns:Dictionary={}
	if startup and columns and selected.is_empty() and not foreground and key.z>=128:
		for pz in range(key.y,key.y+key.z,size):
			for px in range(key.x,key.x+key.z,size):
				var mark:=Time.get_ticks_usec()
				var dependency:=str(native.geometry_cache_key(px,pz,size,step).get("key","")) if disk_cache.enabled else ""
				var content:=("%s:%s:0"%["owned-column-gpu-v1" if gpu_coverage else "owned-column-v2",dependency]).sha256_text() if not dependency.is_empty() else ""
				stages.key_us+=Time.get_ticks_usec()-mark;mark=Time.get_ticks_usec()
				var packet:PackedByteArray=disk_cache.load_packet(Vector3i(px,pz,size),content) if not content.is_empty() else PackedByteArray()
				stages.read_us+=Time.get_ticks_usec()-mark
				prefetched[Vector2i(px,pz)]={"content":content,"packet":packet}
		# Preserve the lighting order when cached and fresh owners are mixed.
		# A fully cold root can share one immutable snapshot and overlap native
		# geometry with authority lighting, without extending the outer queue.
		if pipeline_coverage and native.has_method("pipeline_owned_columns"):
			var origins:=PackedVector2Array()
			var all_cold:=true
			for origin:Vector2i in prefetched:
				if not prefetched[origin].packet.is_empty():all_cold=false;break
				origins.append(Vector2(origin))
			if all_cold and origins.size()>1:
				var mark:=Time.get_ticks_usec()
				var pipeline:Dictionary=native.pipeline_owned_columns(origins,step,expected_build_epoch,gpu_coverage)
				stages.build_us+=Time.get_ticks_usec()-mark
				var packets:Array=pipeline.get("packets",[])
				if packets.size()==origins.size():
					stages["pipeline"]=pipeline.profile
					stages.parallel_columns+=packets.size();stages.parallel_batches+=1
					for index in packets.size():built_columns[Vector2i(origins[index])]=packets[index]
	for z in range(key.y,key.y+key.z,size):
		for x in range(key.x,key.x+key.z,size):
			var dependency: String=""
			for bottom in range(0,256,height):
				var id: int=bottom+256*((x-key.x)/size+8*((z-key.y)/size))
				if not selected.is_empty() and not selected.has(id): continue
				if not foreground:
					_service_density_query()
					_service_interaction_mesh()
					_service_surface_batches()
				# Water reads the same stable density between native region calls,
				# including foreground meshes; it never services another mesh here.
				_service_lake_slice(8000)
				if _call(Codec.command(13)).decode_u32(12)!=expected_build_epoch: return {"cancelled":true}
				if dependency.is_empty() and disk_cache.enabled and prefetched.is_empty():
					var mark:=Time.get_ticks_usec()
					dependency=str(native.geometry_cache_key(x,z,size,step).get("key",""))
					stages.key_us+=Time.get_ticks_usec()-mark
				var representation: String="owned-column-v2" if columns else "owned-region-v1"
				var content: String=("%s:%s:%d" % [representation,dependency,bottom]).sha256_text() if not dependency.is_empty() else ""
				var owner:=Vector3i(x,z,size)
				var packet:=PackedByteArray()
				var mark:=Time.get_ticks_usec()
				if prefetched.has(Vector2i(x,z)):
					content=prefetched[Vector2i(x,z)].content;packet=prefetched[Vector2i(x,z)].packet
				elif not content.is_empty(): packet=disk_cache.load_packet(owner,content)
				stages.read_us+=Time.get_ticks_usec()-mark
				var cached:=not packet.is_empty()
				mark=Time.get_ticks_usec()
				if not cached and not prefetched.is_empty() and not built_columns.has(Vector2i(x,z)):
					var origins:=PackedVector2Array()
					for nx in range(x,mini(x+4*size,key.x+key.z),size):
						if not prefetched[Vector2i(nx,z)].packet.is_empty():break
						origins.append(Vector2(nx,z))
					if origins.size()>1:
						var packets:Array=native.build_owned_columns(origins,step,expected_build_epoch)
						stages.parallel_columns+=packets.size();stages.parallel_batches+=int(not packets.is_empty())
						for index in packets.size():built_columns[Vector2i(origins[index])]=packets[index]
				var batched:=built_columns.has(Vector2i(x,z))
				if batched:packet=built_columns[Vector2i(x,z)];built_columns.erase(Vector2i(x,z))
				if not cached and packet.is_empty(): packet=native.build_owned_column(x,z,size,step,expected_build_epoch) if columns else native.build_owned_region(x,z,size,step,bottom,bottom+height,expected_build_epoch)
				stages.build_us+=Time.get_ticks_usec()-mark
				if profile_regions and not cached and not batched:
					var native_stages: PackedByteArray=_call(Codec.command(19))
					for index in range(4): stages.native_ms[index]+=native_stages.decode_float(12+index*4)
				if packet.is_empty():
					if _call(Codec.command(13)).decode_u32(12)!=expected_build_epoch: return {"cancelled":true}
					return {"error":"Owned terrain reconstruction failed"}
				mark=Time.get_ticks_usec()
				var part: Dictionary=Codec.decode_mesh(packet)
				stages.decode_us+=Time.get_ticks_usec()-mark
				if part.has("error"): return part
				if cached:
					mark=Time.get_ticks_usec()
					var refreshed: Dictionary=_refresh_visibility(part.arrays,expected_build_epoch)
					if refreshed.has("error") or refreshed.get("cancelled",false): return refreshed
					part.arrays=refreshed.arrays
					part.cavity_visibility=refreshed.cavity_visibility
					hits+=1
					stages.light_us+=Time.get_ticks_usec()-mark
				elif not foreground and not content.is_empty() and not _input_active():
					mark=Time.get_ticks_usec()
					_store_geometry(owner,packet,content,startup)
					stages.write_us+=Time.get_ticks_usec()-mark
				mark=Time.get_ticks_usec()
				var collision_faces:PackedVector3Array=part.faces
				if foreground:collision_faces=collision_recipes.merge_planar_faces(collision_faces)
				var recipes: Dictionary=collision_recipes.prepare(collision_faces,_collision_piece_triangles)
				stages.recipes_us+=Time.get_ticks_usec()-mark
				if not recipes.ok: return {"error":recipes.error}
				part["collision_pieces"]=recipes.pieces
				part["faces"]=PackedVector3Array()
				part["key"]=key
				part["brick_bottom"]=id
				part["region_bounds"]=AABB(Vector3(x,bottom,z),Vector3(size,height,size))
				parts.append(part)
				bytes+=int(part.bytes)
				triangles+=int(part.triangles)
	if _call(Codec.command(13)).decode_u32(12)!=expected_build_epoch: return {"cancelled":true}
	return {"key":key,"step":step,"bricks":parts,"brick_partial":not selected.is_empty(),"bytes":bytes,"triangles":triangles,"worker_ms":(Time.get_ticks_usec()-begin)/1000.0,"region_parts":parts.size(),"geometry_cache_hits":hits,"region_stages":stages}

func _build(key: Vector3i, allow_base_cache: bool, expected_build_epoch: int, relight_cache: bool = false, brick_bottoms: Array = [], foreground: bool=false, startup: bool=false) -> Dictionary:
	if public_cache!=null:
		# Reconstruction reads its ordinary 32m support halo. Missing public
		# products are pending, never procedural defaults or fatal geometry.
		var lo:=Vector3i(clampi(floori((key.x-32)/64.0),0,31),0,clampi(floori((key.y-32)/64.0),0,31))
		var hi:=Vector3i(clampi(floori((key.x+key.z+32)/64.0),0,31),4,clampi(floori((key.y+key.z+32)/64.0),0,31))
		if _public_mesh_store==null or not _public_mesh_store.public_window_available(_public_terrain_checkpoint,lo,hi):return {"cancelled":true,"unavailable":true}
	if not foreground and not _input_active(): disk_cache.advance_accounting()
	if region_terrain: return _build_regions(key,expected_build_epoch,brick_bottoms,foreground)
	if local_terrain and key.z>32: return _build_regions(key,expected_build_epoch,brick_bottoms,foreground,true,startup)
	if brick_terrain and key.z<=32 and key.x+key.z<=2000 and key.y+key.z<=2000:
		return _build_bricks(key,expected_build_epoch,brick_bottoms)
	var begin: int = Time.get_ticks_usec()
	var step: int = maxi(1, key.z / 32)
	var path: String = "res://addons/volumetric_terrain/base_cache/%d_%d_%d.trm" % [key.x, key.y, key.z]
	var data := PackedByteArray()
	var derived: bool = false
	var geometry_cached: bool = false
	var content: String = ""
	var cached: bool = false
	var base_available: bool = allow_base_cache and world_generator == 1 and world_seed == 1703 and FileAccess.file_exists(path)
	var snapshot_build: bool = snapshot_terrain and key.z<=32 and key.x+key.z<=2000 and key.y+key.z<=2000
	# Geometry validity survives unrelated edits and save-snapshot changes. Its
	# visibility is deliberately not trusted: distant edits can change sky rays.
	if not snapshot_build and disk_cache.enabled and native.has_method("geometry_cache_key"):
		var dependency: Dictionary = native.geometry_cache_key(key.x,key.y,key.z,step)
		content = str(dependency.get("key", ""))
		if not content.is_empty():
			data = disk_cache.load_packet(key, content)
			geometry_cached = not data.is_empty()
			cached = geometry_cached
	if snapshot_build:
		var revision_reply: PackedByteArray = _call(Codec.command(0))
		_snapshot_token+=1
		if not native.experimental_snapshot_submit(key.x,key.y,key.z,_snapshot_token,revision_reply.decode_u32(12)):
			return {"error":"Snapshot terrain admission failed"}
		var rows: Array=[]
		while rows.is_empty():
			rows=native.experimental_snapshot_poll()
			if rows.is_empty(): OS.delay_usec(1000)
		var packet: Dictionary=rows[0]
		if bool(packet.get("stale",true)): return {"cancelled":true}
		data=native.experimental_snapshot_encode(packet,key.x,key.y,key.z)
		if data.is_empty():
			if _call(Codec.command(13)).decode_u32(12)!=expected_build_epoch: return {"cancelled":true}
			return {"error":"Snapshot terrain conversion failed"}
	elif not geometry_cached and cache_valid and (not base_available or relight_cache):
		data = disk_cache.load_packet(key)
		derived = not data.is_empty()
		cached = derived
	if not snapshot_build and not geometry_cached and not derived and base_available:
		data = FileAccess.get_file_as_bytes(path)
		cached = data.size() >= 36 and data.decode_u32(4) == 5
	if not snapshot_build and not cached:
		var reply: PackedByteArray = _call(Codec.command(44 if key.z<=32 else 1, [key.x, key.y, key.z, step, expected_build_epoch]))
		if not Codec.reply_ok(reply):
			if reply.size() >= 12 and reply.decode_u32(8) == 4:
				return {"cancelled": true}
			return {"error": "Native mesh build failed: %s" % key}
		data = reply.slice(16)
	var result: Dictionary = Codec.decode_mesh(data)
	if (geometry_cached or (cached and not derived and relight_cache)) and not result.has("error"):
		var updated: Dictionary = _refresh_visibility(result["arrays"], expected_build_epoch)
		if updated.has("error") or bool(updated.get("cancelled", false)):
			return updated
		result["arrays"] = updated["arrays"]
		result["cavity_visibility"] = updated["cavity_visibility"]
	if not snapshot_build and not geometry_cached and not result.has("error") and not derived and (not cached or relight_cache):
		# A relit base packet is not equal to its original encoded bytes.
		if cached and relight_cache:
			data = Codec.encode_decoded_mesh(result)
		# A joined checkpoint is immutable. Keep just the content entry below
		# instead of duplicating its packet for a local save that cannot occur.
		if not (startup and regional_water and public_cache!=null and not content.is_empty()):
			_remember_packet(key, data)
			if not foreground and cache_valid and not _input_active():
				disk_cache.store_packet(key, data)
	# Bundled base packets were not built against this dependency signature.
	# Only freshly reconstructed or exact-snapshot packets may seed this cache.
	if not foreground and not snapshot_build and not geometry_cached and (not cached or derived) and not content.is_empty() and not result.has("error") and not _input_active():
		_store_geometry(key,data,content,startup)
	if not result.has("error"):
		var epoch_reply: PackedByteArray = _call(Codec.command(13))
		if epoch_reply.decode_u32(12) != expected_build_epoch:
			return {"cancelled": true}
		if triangle_page_terrain and key.z in [16,32]:
			if not _prepare_triangle_pages(result,key):return {"error":"Terrain triangle partition failed"}
		else:
			var collision_faces:PackedVector3Array=result.faces
			if foreground:collision_faces=collision_recipes.merge_planar_faces(collision_faces)
			var recipes: Dictionary = collision_recipes.prepare(collision_faces, _collision_piece_triangles)
			if not recipes.ok:return {"error": recipes.error}
			result["collision_pieces"] = recipes.pieces
			result["collision_prepare_ms"] = recipes.prepare_ms
		epoch_reply = _call(Codec.command(13))
		if epoch_reply.decode_u32(12) != expected_build_epoch:
			return {"cancelled": true}
		# The pieces own the exact faces; release the now redundant full array.
		result["faces"] = PackedVector3Array()
	result["worker_ms"] = float(Time.get_ticks_usec() - begin) / 1000.0
	result["derived_cached"] = derived
	result["geometry_cached"] = geometry_cached
	result["cache_stats"] = disk_cache.counters()
	result["cached"] = cached
	result["light_stats"] = _call(Codec.command(15))
	return result

func _refresh_visibility(source_arrays: Array, expected_build_epoch: int) -> Dictionary:
	return native.refresh_mesh_visibility(source_arrays,expected_build_epoch)

func _relight(item: Dictionary, expected_build_epoch: int) -> Dictionary:
	# Reuse geometry and colliders. Pack GPU attributes natively on this worker.
	var begin: int = Time.get_ticks_usec()
	var result: Dictionary = _refresh_visibility(item["arrays"], expected_build_epoch)
	if result.has("error") or bool(result.get("cancelled", false)):
		return result
	var arrays: Array = result["arrays"]
	var positions: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var layout: Dictionary = item["attribute_layout"]
	if layout.is_empty():
		return {"cancelled": true}
	if bool(layout.get("compressed", true)) or int(layout["count"]) != positions.size():
		return {"error": "Unsupported mesh attribute layout; no GPU write performed"}
	var pack: PackedByteArray = Codec.command(16, [positions.size(), layout["stride"], layout["uv"], layout["uv2"], layout["color"]])
	var visibility: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var exact: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	pack.append_array(visibility.to_byte_array())
	pack.append_array(exact.to_byte_array())
	pack.append_array(colors.to_byte_array())
	var packed: PackedByteArray = _call(pack)
	if not Codec.reply_ok(packed) or packed.size() != 20 + positions.size() * int(layout["stride"]):
		return {"error": "Native attribute packing failed; no GPU write performed"}
	result["attribute_data"] = packed.slice(20)
	result["key"] = item["key"]
	if int(item.get("brick_bottom",-1))>=0: result["brick_bottom"]=item.brick_bottom
	result["faces"] = PackedVector3Array()
	result["triangles"] = item["triangles"]
	result["bytes"] = item["bytes"]
	result["lighting_only"] = true
	result["light_stats"] = _call(Codec.command(15))
	result["worker_ms"] = float(Time.get_ticks_usec() - begin) / 1000.0
	return result

func _execute_republish(job:Dictionary,queue_ms:float)->void:
	var current_stats:PackedByteArray=_call(Codec.command(0))
	if not Codec.reply_ok(current_stats) or current_stats.decode_u32(12)!=job.revision:
		_push({"kind":"edit_chunk","epoch":job.epoch,"ticket":job.ticket,"error":"Location terrain changed before publication"})
		return
	cache_valid=false;latest_packets.clear();latest_packet_bytes=0
	var removed_samples:=PackedInt64Array();removed_samples.resize(16);removed_samples.fill(0)
	_push({"kind":"edit_begin","epoch":job.epoch,"ticket":job.ticket,"count":job.tiles.size(),"edit_ms":0.0,"queue_ms":queue_ms,"stats":current_stats,"member_changed":[true],"removed_samples":removed_samples})
	var build_total:=0.0
	for item:Dictionary in job.tiles:
		var chunk:Dictionary=_build(item.key,false,int(job.build_epoch),false,[],true)
		if chunk.get("cancelled",false):chunk={"error":"Location terrain publication cancelled"}
		build_total+=float(chunk.get("worker_ms",0))
		chunk.merge({"stamp":item.stamp,"key":item.key,"kind":"edit_chunk","epoch":job.epoch,"ticket":job.ticket},true)
		_push(chunk)
	_push({"kind":"edit_done","epoch":job.epoch,"ticket":job.ticket,"stats":current_stats,"build_total_ms":build_total,"worker_finished_us":Time.get_ticks_usec()})

func _run() -> void:
	_startup_mark("world_load_or_generate")
	if _generation_requires_admission:
		_startup_mark("awaiting_generation_admission");_generation_start.wait()
	mutex.lock();var cancelled_before_load:bool=_generation_requires_admission and stopping;mutex.unlock()
	var load_message: String
	if cancelled_before_load:write_allowed=false;load_message="ERROR: generation cancelled before native admission"
	else:load_message=_load()
	_startup_mark("cache_fingerprint")
	var compatibility:=_compatibility()
	survey_compatibility=compatibility
	_startup_mark("cache_configuration")
	disk_cache.configure(compatibility, snapshot_id, surface_style, cache_path)
	if _startup_meshes!=null and (not write_allowed or load_message.begins_with("ERROR:") or not cache_valid or not _startup_meshes.accepts(snapshot_id,_handoff_signature(compatibility))):_startup_meshes=null
	_startup_mark("native_configuration")
	_call(Codec.command(14, [surface_style]))
	if profile_regions: _call(Codec.command(18,[1]))
	_startup_mark("startup_metadata")
	var modified:=_call(Codec.command(10))
	var stats:=_call(Codec.command(0))
	_push({"kind": "startup", "message": load_message,
		"components": components.duplicate(), "prepared_components":_prepare_component_restores(), "modified": modified, "stats": stats})
	_startup_mark("published")
	if regional_water and public_cache!=null and _public_mesh_store!=null and write_allowed and not load_message.begins_with("ERROR:"):
		_prepare_arrival_meshes(public_arrival_focus)
	while true:
		_finish_publication()
		_advance_cache_when_idle()
		semaphore.wait()
		_finish_publication()
		# All meshing modes serve bounded queries before taking another background
		# job. The selector cannot cross an already queued mutation or save.
		_service_density_query()
		_service_interaction_mesh()
		_service_surface_batches()
		# A bounded 8 ms worker quantum completes local water contacts promptly;
		# mutations/save barriers still take precedence between native slices.
		# Selection preserves mutation/save barriers; region builds retain
		# their finer cooperative points inside _build_regions.
		_service_lake_slice(8000)
		mutex.lock()
		var should_stop: bool = stopping
		var job: Dictionary = {}
		if not should_stop and not jobs.is_empty():
			job = jobs.pop_front()
			# Cancellation epochs belong to execution, not time spent queued.
			# Edits prune intersecting queued jobs; unaffected work may survive many
			# edits. Snapshot the token under the same lock used by submit so a new
			# priority mutation can still cancel this job after it starts.
			if str(job.get("kind", "")) == "mesh":
				job["build_epoch"] = build_epoch
		active_kind = str(job.get("kind", "idle"))
		if diagnostic_enabled:
			diagnostic_active={"kind":active_kind,"key":str(job.get("key","")),"started_us":Time.get_ticks_usec(),"submitted_us":job.get("submitted_us",0)}
		mutex.unlock()
		if should_stop:
			if _close_verified:return
			var drain_start:=Time.get_ticks_msec()
			_arrival_writes.clear()
			_arrival_write_bytes=0
			_finish_publication(true)
			# Preserve accepted mutations even if their render jobs have not run.
			# No new submissions are admitted after stopping was set under mutex.
			for remaining: Dictionary in jobs:
				var remaining_kind: String = str(remaining.get("kind", ""))
				if remaining_kind == "edit":
					latest_packets.clear()
					latest_packet_bytes = 0
					cache_valid = false
					for packet: PackedByteArray in remaining.get("commands", [remaining["command"]]):
						if not Codec.reply_ok(_call(packet)):
							write_allowed = false
				elif remaining_kind == "save":
					_apply_components(remaining.get("component_snapshot", {}))
				elif remaining_kind == "density_batch":
					_push({"kind":"density_batch","token":remaining.token,"epoch":remaining.epoch,"revision":remaining.revision,"status":"cancelled","values":PackedFloat32Array()})
				elif remaining_kind in ["density_ray","placement_target"]:
					_push({"kind":remaining_kind,"status":"cancelled","cancelled":true,"token":remaining["token"],"epoch":remaining["epoch"],"requested_revision":remaining["revision"],"build_epoch":remaining["build_epoch"]})
				elif remaining_kind == "partition":
					_push({"kind":"partition","packets":[],"cancelled":true,"token":remaining.token,"epoch":remaining.epoch,"stamp":remaining.stamp})
				elif remaining_kind == "public_source":
					_push({"kind":"public_source","token":remaining.token,"source":null,"success":false,"cancelled":true})
				elif remaining_kind in ["load", "reset"]:
					latest_packets.clear()
					latest_packet_bytes = 0
					cache_valid = false
					component_epoch = int(remaining["epoch"])
					component_generation = -1
					_component_capture_valid = true
					if remaining_kind == "load":
						_load()
					else:
						_call(Codec.command(6, [world_seed,world_generator]))
						write_allowed = _initialize_generated_components()
			jobs.clear()
			_apply_components(_shutdown_snapshot)
			set_input_active(false)
			var flush_start:=Time.get_ticks_msec()
			_flush_current_packets()
			var save_start:=Time.get_ticks_msec()
			shutdown_profile={"drain_ms":flush_start-drain_start,"cache_ms":save_start-flush_start,"reused":false}
			var final_message:=_shutdown_save()
			shutdown_profile.save_ms=Time.get_ticks_msec()-save_start
			print("[TerrainRewrite] ", final_message)
			return
		if job.is_empty():
			continue
		var kind: String = str(job.get("kind", ""))
		var queue_ms: float = float(Time.get_ticks_usec() - int(job.get("submitted_us", Time.get_ticks_usec()))) / 1000.0
		if kind == "public_source":
			_finish_publication(true)
			var live: Array[WeakRef]=[]
			for handle: WeakRef in _public_sources:
				var previous: RefCounted=handle.get_ref()
				if previous!=null and previous.native!=null: live.append(handle)
			_public_sources=live
			var source: RefCounted
			var reason: String="Public source budget reached or world is not writable"
			var checkpoint_ok:=true
			if job.get("checkpoint",false):
				# A single ordered job owns publication and the subsequent pin.
				# Later saves/priority edits cannot change the cursor's baseline.
				var started:=Time.get_ticks_usec()
				_apply_components(job.component_snapshot)
				if _begin_publication(Time.get_ticks_usec()-started):_finish_publication(true)
				else:
					_save()
					mutex.lock();_save_reserved=false;mutex.unlock()
				checkpoint_ok=_last_save_success
				if not checkpoint_ok:reason="Host checkpoint did not complete"
			if checkpoint_ok and _public_sources.size()<2 and not readonly_snapshot and write_allowed:
				var candidate:=PublicSource.new()
				if candidate.prepare(snapshot_codec,ProjectSettings.globalize_path(save_path),job.projection,job.world,job.epoch,job.watermark,job.minimum,job.maximum,_storage_base_terrain,_storage_base_water):
					source=candidate;_public_sources.append(weakref(source))
				else: reason=candidate.error
			_push({"kind":"public_source","token":job.token,"source":source,"success":source!=null,"reason":"" if source!=null else reason})
		elif kind == "partition":
			var partition: Dictionary=native.experimental_partition_mesh_budgeted(job.packet,128*1024*1024,128*1024*1024,job.build_epoch)
			var chunks: Array[Dictionary]=[]
			for packet: PackedByteArray in partition.packets:
				var decoded: Dictionary=Codec.decode_mesh(packet)
				if decoded.has("error"): chunks.clear();break
				var prepared: Dictionary=collision_recipes.prepare(decoded.faces,_collision_piece_triangles)
				if not prepared.ok: chunks.clear();break
				decoded["collision_pieces"]=prepared.pieces
				decoded["faces"]=PackedVector3Array()
				decoded["worker_ms"]=0.0
				chunks.append(decoded)
			partition["chunks"]=chunks
			partition["kind"]="partition"
			partition["token"]=job.token
			partition["epoch"]=job.epoch
			partition["stamp"]=job.stamp
			partition["queue_ms"]=queue_ms
			_push(partition)
		elif kind == "mesh":
			_execute_mesh(job,bool(job.get("interaction_mesh",false)))
		elif kind == "republish":
			_execute_republish(job,queue_ms)
		elif kind == "edit":
			var before_stats: PackedByteArray = _call(Codec.command(0))
			var begin: int = Time.get_ticks_usec()
			var commands: Array = job.get("commands", [job["command"]])
			var contact_task:=-1
			var domain:Dictionary=job.get("contact_domain",{})
			if not domain.is_empty():
				var revision:=before_stats.decode_u32(12)
				var snapshot:Object=native.capture_contact_core(domain.bounds,revision,job.build_epoch)
				if snapshot!=null:
					contact_task=WorkerThreadPool.add_task(_prepare_contact.bind(snapshot,job,commands[0],revision),true,"Resident terrain cut")
				if contact_task<0:_prepare_contact(native,job,commands[0],revision)
			var contact_ms:=float(Time.get_ticks_usec()-begin)/1000.0
			var support_started:=Time.get_ticks_usec()
			var support_points:Array=job.get("support_points",[])
			var support_before:=_start_support_before(support_points,before_stats.decode_u32(12),job.build_epoch)
			var support_ms:float=(Time.get_ticks_usec()-support_started)/1000.0
			begin=Time.get_ticks_usec()
			var execution:=_execute_edit_commands(commands,before_stats.decode_u32(12))
			var reply:PackedByteArray=execution.reply
			var member_changed:Array[bool]=execution.changed
			var removed_samples:PackedInt64Array=execution.removed
			var edit_ms: float = float(Time.get_ticks_usec() - begin) / 1000.0
			var after_stats: PackedByteArray = _call(Codec.command(0))
			var recoverable:=false
			if not Codec.reply_ok(reply):
				recoverable=_recoverable_edit_rejection(commands,reply,before_stats,after_stats)
				if not recoverable:
					write_allowed=false
					cache_valid=false
			var no_change: bool = Codec.reply_ok(reply) and before_stats.decode_u32(12) == after_stats.decode_u32(12)
			if not Codec.reply_ok(reply) or no_change:
				if support_before.task>=0:WorkerThreadPool.wait_for_task_completion(support_before.task)
				if contact_task>=0:WorkerThreadPool.wait_for_task_completion(contact_task)
				_push({"kind": "edit", "chunks": [], "reply": reply, "epoch": job["epoch"],
					"ticket": job["ticket"], "edit_ms": edit_ms, "stats": after_stats,
					"queue_ms": queue_ms, "no_change": no_change, "recoverable":recoverable, "member_changed": member_changed, "removed_samples":removed_samples, "worker_finished_us": Time.get_ticks_usec()})
			else:
				cache_valid = false
				latest_packets.clear()
				latest_packet_bytes = 0
				var replay_delta:=PackedByteArray()
				if capture_replay:
					var low:Vector3=job.get("geometry_lo",Vector3.ZERO)
					var high:Vector3=job.get("geometry_hi",Vector3.ZERO)
					var origin:=Vector3i(maxi(1,floori(low.x)),maxi(4,floori(low.y)),maxi(1,floori(low.z)))
					var end:=Vector3i(mini(1999,ceili(high.x)),mini(254,ceili(high.y)),mini(1999,ceili(high.z)))
					replay_delta=native.capture_replay_delta(origin,end-origin+Vector3i.ONE,before_stats.decode_u32(12),after_stats.decode_u32(12),native.field_patch_state().epoch)
				var page_selection:Dictionary={}
				if triangle_page_terrain:
					job.triangle_revision=after_stats.decode_u32(12)
					for item:Dictionary in job.tiles:_select_triangle_pages(item,execution.triangle_owners,page_selection)
				var surface:=_resident_edit_surface(job,after_stats.decode_u32(12))
				if job.has("field_handoff") and not surface.is_empty():
					var dependency:=surface.duplicate()
					dependency.writes=execution.writes
					dependency.prior_field=before_stats.decode_u32(12)
					var has_contact_consumer:bool=job.field_handoff.supply(dependency)
					job.mesh_only=job.get("early_collision",false) and not has_contact_consumer
				_push({"kind": "edit_begin", "epoch": job["epoch"], "ticket": job["ticket"],"resident_surface":surface,"writes":execution.writes,"page_selection":page_selection,"replay_delta":replay_delta,
					"count": job["tiles"].size(), "contact_ms":contact_ms, "contact_parallel":contact_task>=0, "edit_ms": edit_ms, "queue_ms": queue_ms, "stats": after_stats, "member_changed": member_changed, "removed_samples":removed_samples})
				# Stream finished patches to main-thread staging immediately. Worker
				# builds and resource preparation OVERLAP instead of running in series.
				var build_total: float = 0.0
				var scheduled:Dictionary={}
				var items_to_build:Array=job.tiles
				if qualify_surface_owners:
					items_to_build=[]
					for item:Dictionary in job.tiles:
						if _surface_unchanged(item,execution.surface_owners):
							_push({"kind":"edit_chunk","epoch":job.epoch,"ticket":job.ticket,"key":item.key,"stamp":item.stamp,"retain_geometry":true,"untouched_surface":true})
						else:items_to_build.append(item)
				var groups:=_dispatch_resident_groups(job,scheduled,surface,items_to_build)
				var support_output:Dictionary={}
				var support_task:=-1
				if not support_points.is_empty():
					# Only the ordered terrain thread joins the older snapshot task.
					# A newer pool task can receive ERR_BUSY instead of waiting and
					# would then observe an empty, still-in-flight sample array.
					var before_samples:Array=[]
					if support_before.task<0 or WorkerThreadPool.wait_for_task_completion(support_before.task)==OK:
						before_samples=support_before.samples.values_before
					var prepare_support:=_prepare_edit_support.bind(job,support_points,before_samples,after_stats.decode_u32(12),support_output)
					support_task=WorkerThreadPool.add_task(prepare_support,true,"Terrain vegetation support")
					if support_task<0:prepare_support.call()
				for item: Dictionary in items_to_build:
					if scheduled.has(item.key):continue
					var selected: Array=item.get("brick_bottoms",[])
					var retain_geometry:bool=item.has("brick_bottoms") and selected.is_empty()
					# The 17m halo protects changes to the simplifier's page-presence
					# mask. Existing pages never disappear during an edit. If none were
					# allocated, only the actual field/normal support can change.
					if (region_terrain or local_terrain) and not selected.is_empty() and before_stats.decode_u32(20)==after_stats.decode_u32(20):
						var key: Vector3i=item.key
						var owner_height:=256 if local_terrain and not region_terrain and key.z>32 else 32
						var owner_size:=_owner_size(key,owner_height==256)
						var local: Array=[]
						var bounds:=AABB(job.geometry_lo,job.geometry_hi-job.geometry_lo)
						for id: int in selected:
							var column: int=id/256
							var owner:=AABB(Vector3(key.x+(column%8)*owner_size,id%256,key.y+(column/8)*owner_size),Vector3(owner_size,owner_height,owner_size))
							if owner.grow(1.0).intersects(bounds): local.append(id)
						selected=local
						retain_geometry=selected.is_empty()
					var chunk:Dictionary={}
					if triangle_page_terrain and not retain_geometry:chunk=_direct_triangle_pages(native,item,job)
					if chunk.is_empty():chunk={"retain_geometry":true,"worker_ms":0.0} if retain_geometry else _build(item["key"],false,int(job["build_epoch"]),false,selected,true)
					if bool(chunk.get("cancelled", false)):
						chunk = {"error": "Edit build cancelled; reload before further editing"}
					build_total += float(chunk.get("worker_ms", 0.0))
					chunk["stamp"] = item["stamp"]
					chunk["key"] = item["key"]
					chunk["kind"] = "edit_chunk"
					chunk["epoch"] = job["epoch"]
					chunk["ticket"] = job["ticket"]
					_push(chunk)
				for group:Dictionary in groups:
					if group.has("group_task"):WorkerThreadPool.wait_for_group_task_completion(group.group_task)
					elif group.has("task"):WorkerThreadPool.wait_for_task_completion(group.task)
					for item:Dictionary in group["items"]:
						if group.completed.has(item.key):
							var result:Dictionary=group.completed[item.key]
							if result.has("packet"):_remember_packet(item.key,result.packet)
							build_total+=float(result.worker_ms)
							continue
						var chunk:=_build(item.key,false,job.build_epoch,false,[],true)
						build_total+=float(chunk.get("worker_ms",0.0))
						if chunk.get("cancelled",false):chunk={"error":"Edit build cancelled; reload before further editing"}
						chunk.merge({"stamp":item.stamp,"key":item.key,"epoch":job.epoch,"ticket":job.ticket,"kind":"edit_chunk"})
						_push(chunk)
				if support_task>=0:WorkerThreadPool.wait_for_task_completion(support_task)
				var support:Array=support_output.get("support",[])
				support_ms+=float(support_output.get("ms",0.0))
				# The resident preview owns a private snapshot. Join only before closing
				# the ticket so exact owners can be built while it is in flight.
				if contact_task>=0:WorkerThreadPool.wait_for_task_completion(contact_task)
				_push({"kind": "edit_done", "epoch": job["epoch"], "ticket": job["ticket"],
					"stats": after_stats, "build_total_ms": build_total,"support":support,"support_ms":support_ms, "worker_finished_us": Time.get_ticks_usec()})
		elif kind == "relight":
			var update: Dictionary = _relight(job, int(job["build_epoch"]))
			update["key"] = job["key"]
			update["kind"] = "relight"
			update["epoch"] = job["epoch"]
			update["stamp"] = job["stamp"]
			update["light_ticket"] = job["light_ticket"]
			_push(update)
		elif kind=="close_save":
			var began:=Time.get_ticks_msec()
			_finish_publication(true)
			var state:Dictionary=job.component_snapshot
			var valid:bool=snapshot_codec==null or (state.get("epoch",-1)==component_epoch and state.get("generation",-1)>component_generation)
			if valid:_apply_components(state)
			var flush:=Time.get_ticks_msec()
			_flush_current_packets()
			var saving:=Time.get_ticks_msec()
			shutdown_profile={"drain_ms":flush-began,"cache_ms":saving-flush,"reused":false}
			var message:=_shutdown_save() if valid else "ERROR: stale world capture"
			shutdown_profile.save_ms=Time.get_ticks_msec()-saving
			print("[TerrainRewrite] ",message)
			job.response.ok=valid and _last_save_success
			job.response.done.post()
		elif kind == "save":
			var apply_begin:=Time.get_ticks_usec()
			_apply_components(job.get("component_snapshot", {}))
			var apply_us:=Time.get_ticks_usec()-apply_begin
			if not _begin_publication(apply_us):
				var write_begin:=Time.get_ticks_usec()
				var saved_message: String = _save()
				mutex.lock()
				_last_save_profile={"apply_us":apply_us,"write_us":Time.get_ticks_usec()-write_begin,"success":_last_save_success,"stages":_save_write_stages.duplicate(),"async":false}
				_save_reserved=false
				mutex.unlock()
				_push({"kind":"message","message":saved_message,"operation":"save","success":_last_save_success})
		elif kind == "load" or kind == "reset":
			_finish_publication(true)
			component_epoch = int(job["epoch"])
			component_generation = -1
			_component_capture_valid = true
			var message: String = "World reset (previous disk save retained until next save)"
			if kind == "reset":
				_call(Codec.command(6, [world_seed,world_generator]))
				write_allowed = _initialize_generated_components()
				if not write_allowed: message = "ERROR: generated lake definitions unavailable"
			else:
				message = _load()
			_call(Codec.command(14, [surface_style]))
			latest_packets.clear()
			latest_packet_bytes = 0
			if kind == "reset":
				snapshot_id = "new_generator_%d_seed_%d"%[world_generator,world_seed]
			_set_cache_snapshot(snapshot_id)
			_push({"kind": "reload", "epoch": job["epoch"], "message": message,
				"components": components.duplicate(), "prepared_components":_prepare_component_restores(), "modified": _call(Codec.command(10)), "stats": _call(Codec.command(0))})
		elif kind == "density_batch":
			_execute_density_batch(job)
		elif kind == "material_edit":
			_execute_material_edit(job)
		elif kind == "lake_slice":
			_execute_lake_slice(job)
		elif kind == "survey_water_visibility":
			var surveyed:Dictionary=_survey_visibility(job.points,job.get("warming",false))
			surveyed.merge({"kind":"survey_water_visibility","token":job.token,"epoch":job.epoch})
			_push(surveyed)
		elif kind == "survey_identity":
			var survey_stats:PackedByteArray=_call(Codec.command(0))
			_push({"kind":"survey_identity","token":job.token,"epoch":job.epoch,"revision":survey_stats.decode_u32(12) if Codec.reply_ok(survey_stats) else -1,"identity":snapshot_id+"|"+survey_compatibility if cache_valid and Codec.reply_ok(survey_stats) else ""})
		elif kind == "survey_patch":
			var rect:Rect2i=job.rect
			var surveyed:Dictionary=native.survey_patch(int(job.get("size",256)),rect.position.x,rect.position.y,rect.size.x,rect.size.y)
			surveyed.merge({"kind":"survey_patch","rect":rect,"token":job.token,"epoch":job.epoch})
			_push(surveyed)
		elif kind == "surface_batch":
			_execute_surface_batch(job)
		elif kind in ["density_ray","placement_target"]:
			_execute_density_query(job)
		elif kind == "height":
			var reply: PackedByteArray = _call(Codec.point_command(job["point"]))
			_push({"kind": "height", "reply": reply, "point": job["point"], "token": job["token"]})
		mutex.lock()
		active_kind = "idle"
		diagnostic_active={}
		mutex.unlock()

func _advance_cache_when_idle() -> void:
	var advanced:=false
	while disk_cache.accounting_pending() or not _arrival_writes.is_empty():
		mutex.lock()
		var allowed: bool=not stopping and not active_input and not _save_reserved and jobs.is_empty()
		if allowed: active_kind="cache_accounting"
		mutex.unlock()
		if not allowed: break
		if disk_cache.accounting_pending():
			disk_cache.advance_accounting()
		else:
			var pending:Dictionary=_arrival_writes.pop_front()
			_arrival_write_bytes-=pending.packet.size()
			disk_cache.store_packet(pending.key,pending.packet,pending.content)
		advanced=true
		# Observe submissions/cancellation between every bounded filesystem slice.
	if advanced:
		_push({"kind":"cache_accounting","cache_stats":disk_cache.counters()})
		mutex.lock();active_kind="idle";mutex.unlock()
