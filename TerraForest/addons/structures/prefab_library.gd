# SPDX-License-Identifier: 0BSD
extends RefCounted
signal changed
var errors:Array[String]=[]
## Infrequent authoring I/O; cell traversal/validation stays in NativeBlockWorld.
const MAX_ASSETS:=32
const MAX_FILE_BYTES:=8*1024*1024
var directory: String="user://building_prefabs"
var assets: Array[Resource]=[]
var _paths: Dictionary={}
var corner_a: Vector3i
var corner_b: Vector3i
var has_a:=false
var has_b:=false
var _frontage_thread:=Thread.new()

func begin_frontage(source: Resource,lots: int,width: int,gap: int,seed: int,title: String) -> Dictionary:
	return begin_frontage_sources([source],lots,width,gap,seed,title)

func begin_frontage_sources(sources: Array,lots: int,width: int,gap: int,seed: int,title: String,streets: int=1) -> Dictionary:
	if _frontage_thread.is_started(): return {"ok":false,"reason":"A frontage is already being generated"}
	title=title.strip_edges()
	if title.is_empty() or title.length()>48: return {"ok":false,"reason":"Use a name of 1–48 characters"}
	if assets.size()>=MAX_ASSETS: return {"ok":false,"reason":"Library is full (32 prefabs)"}
	if sources.is_empty() or sources.size()>32: return {"ok":false,"reason":"Select 1–32 building prefabs"}
	var total:=0
	for source: Variant in sources:
		if not source is Resource or not source.is_class("NativeBlockPrefab") or source.get_cell_count()==0: return {"ok":false,"reason":"Select valid building prefabs"}
		total+=source.get_cell_count()
		if total>262144: return {"ok":false,"reason":"Source mix exceeds 262144 blocks; choose fewer buildings"}
	# Count chosen source metadata before copying records or starting a worker.
	var counter: Resource=ClassDB.instantiate("NativeBlockPrefab")
	var counts: Dictionary=counter.layout_counts(sources,lots,seed,streets)
	if not counts.ok:return counts
	# Copy-on-write packed records cross the boundary; the worker never reads a
	# live authoring resource and publishes its private result only after join.
	var records: Array[PackedInt32Array]=[]
	var attachments: Array[Array]=[]
	var envelopes: Array[AABB]=[]
	for source: Resource in sources:
		records.append(source.get_records())
		attachments.append(source.get_model_attachments())
		envelopes.append(source.get_attachment_envelope())
	var path:=directory.path_join("prefab_%d_%d.res" % [Time.get_unix_time_from_system()*1000000,Time.get_ticks_usec()])
	var error:=_frontage_thread.start(_build_frontage.bind(records,lots,width,gap,seed,title,path,streets,attachments,envelopes),Thread.PRIORITY_LOW)
	if error!=OK: return {"ok":false,"reason":"Could not start frontage worker"}
	return {"ok":true}

static func _build_frontage(records: Array[PackedInt32Array],lots: int,width: int,gap: int,seed: int,title: String,path: String,streets: int=1,attachments: Array[Array]=[],envelopes: Array[AABB]=[]) -> Dictionary:
	if not attachments.is_empty() and attachments.size()!=records.size(): return {"ok":false,"reason":"Attachment/source count mismatch"}
	if not envelopes.is_empty() and envelopes.size()!=records.size():return {"ok":false,"reason":"Envelope/source count mismatch"}
	var sources: Array[Resource]=[]
	for snapshot: PackedInt32Array in records:
		var source: Resource=ClassDB.instantiate("NativeBlockPrefab")
		if not source.configure(snapshot): return {"ok":false,"reason":"Invalid source prefab"}
		if not attachments.is_empty() and not source.configure_model_attachments(attachments[sources.size()]): return {"ok":false,"reason":"Invalid model attachments"}
		if not envelopes.is_empty() and not source.configure_attachment_envelope(envelopes[sources.size()]):return {"ok":false,"reason":"Invalid attachment envelope"}
		sources.append(source)
	var asset: Resource=ClassDB.instantiate("NativeBlockPrefab")
	var ok: bool=asset.compose_frontage(sources,lots,width,gap,seed) if streets==1 else asset.compose_settlement(sources,lots,width,gap,seed,streets)
	if not ok: return {"ok":false,"reason":"Invalid layout or prefab cell/coordinate limit exceeded"}
	asset.set_meta("frontage_version",1 if streets==1 else 2);asset.set_meta("street_width",width);asset.set_meta("frontage_gap",gap)
	asset.set_meta("frontage_seed",seed);asset.set_meta("frontage_source_count",sources.size())
	asset.resource_name=title
	if DirAccess.make_dir_recursive_absolute(path.get_base_dir())!=OK or FileAccess.file_exists(path): return {"ok":false,"reason":"Cannot create prefab file"}
	var saved: Dictionary=_write_verified_asset(asset,path)
	if not saved.ok:return saved
	return {"ok":true,"asset":asset,"path":path}

func poll_frontage() -> Dictionary:
	if not _frontage_thread.is_started() or _frontage_thread.is_alive(): return {}
	var result: Dictionary=_frontage_thread.wait_to_finish()
	if not result.ok: return result
	if assets.size()>=MAX_ASSETS:
		DirAccess.remove_absolute(result.path)
		return {"ok":false,"reason":"Library filled while generating frontage"}
	assets.append(result.asset);_paths[result.asset.get_instance_id()]=result.path
	return result

func shutdown_frontage() -> void:
	# Drain and remove any unconsumed output rather than leaving a ghost library asset.
	if _frontage_thread.is_started():
		var result: Dictionary=_frontage_thread.wait_to_finish()
		if result.get("ok",false): DirAccess.remove_absolute(result.path)

func load_library() -> void:
	assets.clear()
	_paths.clear()
	errors.clear()
	if not DirAccess.dir_exists_absolute(directory): return
	var names:=DirAccess.get_files_at(directory)
	names.sort()
	var identities:Dictionary={}
	for file: String in names:
		if assets.size()>=MAX_ASSETS: break
		if not file.ends_with(".res"): continue
		var path:=directory.path_join(file)
		var asset:=_read_asset(path)
		if asset!=null:
			var identity:String=asset.get_meta("tf_variant_id","")
			if not identity.is_empty():
				if identities.has(identity):
					var previous:Resource=identities[identity]
					if previous!=null:assets.erase(previous);_paths.erase(previous.get_instance_id())
					identities[identity]=null;errors.append("Duplicate variant identity retained on disk: "+identity);continue
				identities[identity]=asset
			assets.append(asset)
			_paths[asset.get_instance_id()]=path

static func _read_asset(path: String) -> Resource:
	var stream:=FileAccess.open(path,FileAccess.READ)
	if stream==null: return null
	var length:=stream.get_length();var magic:=stream.get_buffer(4);stream.close()
	if length<64 or length>MAX_FILE_BYTES or magic not in [PackedByteArray([82,83,82,67]),PackedByteArray([82,83,67,67])]: return null
	var asset:=ResourceLoader.load(path,"",ResourceLoader.CACHE_MODE_IGNORE)
	if asset==null or not asset.is_class("NativeBlockPrefab") or asset.get_script()!=null or (asset.get_cell_count()==0 and asset.get_model_attachments().is_empty()):return null
	if asset.has_meta("tf_variant_schema"):
		if typeof(asset.get_meta("tf_variant_schema"))!=TYPE_INT or asset.get_meta("tf_variant_schema")!=1 or not asset.get_meta("tf_variant_id",null) is String:return null
		var identity:String=asset.get_meta("tf_variant_id")
		if identity.length()!=32 or not identity.is_valid_hex_number(false) or identity!=identity.to_lower():return null
	return asset

## Publish a new definition. The source/draft and every existing file retain
## their identity. A directory lease serializes independent library writers.
func save_variant(source:Resource,title:String,provenance:Dictionary,admission:Callable=Callable())->Dictionary:
	title=title.strip_edges()
	if title.is_empty() or title.length()>48:return {"ok":false,"reason":"Use a name of 1–48 characters"}
	if source==null or not source.is_class("NativeBlockPrefab") or source.get_script()!=null or (source.get_cell_count()==0 and source.get_model_attachments().is_empty()):return {"ok":false,"reason":"Save a nonempty native structural document"}
	var document:RefCounted=ClassDB.instantiate("NativeAuthoringDocument")
	var inspected:Dictionary=document.open_source(source,provenance)
	if not inspected.ok:return inspected
	var ancestor:=ProjectSettings.globalize_path(directory)
	while not DirAccess.dir_exists_absolute(ancestor):
		if FileAccess.file_exists(ancestor):return {"ok":false,"reason":"Cannot create prefab library: a parent is a file"}
		var parent:=ancestor.get_base_dir()
		if parent==ancestor or parent.is_empty():break
		ancestor=parent
	if DirAccess.make_dir_recursive_absolute(directory)!=OK:return {"ok":false,"reason":"Cannot create prefab library"}
	var lease:RefCounted=ClassDB.instantiate("NativeWorldArchive")
	if not lease.acquire(ProjectSettings.globalize_path(directory.path_join(".publication"))):return {"ok":false,"reason":"Another library publication is active"}
	var result:=_publish_variant_locked(document.capture_asset(),title,document.source_identity(),admission)
	lease.release()
	if result.ok:changed.emit()
	return result
func _publish_variant_locked(asset:Resource,title:String,source:Dictionary,publication_guard:Callable=Callable())->Dictionary:
	var count:=0
	for name:String in DirAccess.get_files_at(directory):
		if name.ends_with(".res"):count+=1
	if maxi(count,assets.size())>=MAX_ASSETS:return {"ok":false,"reason":"Library is full (32 prefabs)"}
	var identity:="";var path:=""
	for attempt in 4:
		identity=Crypto.new().generate_random_bytes(16).hex_encode();path=directory.path_join("variant_"+identity+".res")
		var duplicate:=false
		for existing:Resource in assets:
			if existing.get_meta("tf_variant_id","")==identity:duplicate=true
		if not duplicate and not FileAccess.file_exists(path) and not FileAccess.file_exists(directory.path_join(".pending").path_join(path.get_file())):break
		identity=""
	if identity.is_empty():return {"ok":false,"reason":"Cannot allocate a unique variant identity"}
	asset.resource_name=title;asset.set_meta("tf_variant_schema",1);asset.set_meta("tf_variant_id",identity)
	var origin:Dictionary={}
	for key:String in ["package","asset","revision","kind","document_to_source"]:
		if source.has(key):origin[key]=source[key]
	asset.set_meta("tf_variant_source",origin)
	var admission:RefCounted=ClassDB.instantiate("NativeAuthoringDocument")
	var checked:Dictionary=admission.open_source(asset,source)
	if not checked.ok:return checked
	if publication_guard.is_valid() and not publication_guard.call(asset):return {"ok":false,"reason":"Variant exceeds the shared session bounds or content is unavailable"}
	var written:=_write_verified_asset(asset,path)
	if not written.ok:return written
	# Publish a fresh loaded resource, exactly what the next process will see.
	var verified:=_read_asset(path)
	if verified==null:return {"ok":false,"reason":"Published variant cannot be reopened; file retained"}
	assets.append(verified);_paths[verified.get_instance_id()]=path
	return {"ok":true,"asset":verified,"path":path,"id":identity}

static func _write_verified_asset(asset: Resource,path: String) -> Dictionary:
	# Keep incomplete resources out of load_library's .res scan. All writes here
	# are infrequent authoring operations, never per-frame world persistence.
	if FileAccess.file_exists(path):return {"ok":false,"reason":"Prefab filename already exists; retry"}
	# ResourceSaver requires a supported resource suffix; use a hidden staging
	# subdirectory which the nonrecursive library scan does not inspect.
	var staging:=path.get_base_dir().path_join(".pending")
	if DirAccess.make_dir_recursive_absolute(staging)!=OK:return {"ok":false,"reason":"Cannot prepare prefab staging directory"}
	var pending:=staging.path_join(path.get_file())
	if FileAccess.file_exists(pending):return {"ok":false,"reason":"Prefab staging filename already exists; retry"}
	var error:=ResourceSaver.save(asset,pending)
	var verified: Resource=_read_asset(pending) if error==OK else null
	var valid: bool=verified!=null and verified.get_records()==asset.get_records() and verified.get_model_attachments()==asset.get_model_attachments() and verified.resource_name==asset.resource_name and verified.get_attachment_envelope()==asset.get_attachment_envelope()
	if valid:
		for property:Dictionary in asset.get_property_list():
			var key:String=property.name
			if property.usage&PROPERTY_USAGE_STORAGE and key not in ["script","resource_path"] and asset.get(key)!=verified.get(key):valid=false;break
		for key in asset.get_meta_list():
			if not verified.has_meta(key) or verified.get_meta(key)!=asset.get_meta(key):valid=false;break
	if not valid:
		DirAccess.remove_absolute(pending);DirAccess.remove_absolute(staging)
		return {"ok":false,"reason":"Prefab could not be verified within the 8 MiB library limit; reduce its size"}
	if FileAccess.file_exists(path) or DirAccess.rename_absolute(pending,path)!=OK:
		DirAccess.remove_absolute(pending);DirAccess.remove_absolute(staging)
		return {"ok":false,"reason":"Could not publish verified prefab"}
	DirAccess.remove_absolute(staging)
	return {"ok":true}

func owns(asset: Resource) -> bool:
	return asset!=null and assets.has(asset) and _paths.has(asset.get_instance_id())

func archive(asset: Resource) -> Dictionary:
	if not owns(asset): return {"ok":false,"reason":"Only saved personal prefabs can be archived"}
	var source: String=_paths[asset.get_instance_id()]
	if source.get_base_dir()!=directory: return {"ok":false,"reason":"Prefab does not belong to this library"}
	var folder:=directory.path_join("archive")
	if DirAccess.make_dir_recursive_absolute(folder)!=OK: return {"ok":false,"reason":"Cannot create prefab archive"}
	var target:=folder.path_join("prefab_%020d_%d.res" % [Time.get_unix_time_from_system()*1000000,Time.get_ticks_usec()])
	if FileAccess.file_exists(target): return {"ok":false,"reason":"Archive filename already exists; retry"}
	var error:=DirAccess.rename_absolute(source,target)
	if error!=OK: return {"ok":false,"reason":"Could not archive prefab (%d)" % error}
	assets.erase(asset);_paths.erase(asset.get_instance_id())
	return {"ok":true,"path":target}

func restore_latest() -> Dictionary:
	if assets.size()>=MAX_ASSETS: return {"ok":false,"reason":"Library is full (32 prefabs)"}
	var folder:=directory.path_join("archive")
	if not DirAccess.dir_exists_absolute(folder): return {"ok":false,"reason":"No archived prefabs"}
	var names:=DirAccess.get_files_at(folder);names.sort();names.reverse()
	for file: String in names:
		if not file.ends_with(".res"): continue
		var source:=folder.path_join(file)
		var asset:=_read_asset(source)
		if asset==null: return {"ok":false,"reason":"Archived prefab could not be read; file retained"}
		var target:=directory.path_join(file)
		if FileAccess.file_exists(target): return {"ok":false,"reason":"Restore filename is occupied; files retained"}
		var error:=DirAccess.rename_absolute(source,target)
		if error!=OK: return {"ok":false,"reason":"Could not restore prefab (%d)" % error}
		assets.append(asset);_paths[asset.get_instance_id()]=target
		return {"ok":true,"asset":asset,"path":target}
	return {"ok":false,"reason":"No archived prefabs"}

func select_corner(first: bool,cell: Vector3i) -> void:
	if first: corner_a=cell;has_a=true
	else: corner_b=cell;has_b=true

func selection_text() -> String:
	if not has_a or not has_b: return "A: %s   B: %s" % [str(corner_a) if has_a else "unset",str(corner_b) if has_b else "unset"]
	return "Selection: %s cells%s" % [str((corner_b-corner_a).abs()+Vector3i.ONE),"" if selection_within_limit() else " · exceeds capture limit"]

func clear_selection() -> void:
	has_a=false;has_b=false

func selection_within_limit() -> bool:
	if not has_a or not has_b: return false
	var size: Vector3i=(corner_b-corner_a).abs()+Vector3i.ONE
	return size.x<=256 and size.y<=256 and size.z<=256 and size.x*size.y*size.z<=262144

func capture(blocks: Object,title: String,models: Array=[]) -> Dictionary:
	if not has_a or not has_b: return {"ok":false,"reason":"Choose both corners first"}
	title=title.strip_edges()
	if title.is_empty() or title.length()>48: return {"ok":false,"reason":"Use a name of 1–48 characters"}
	if assets.size()>=MAX_ASSETS: return {"ok":false,"reason":"Library is full (32 prefabs)"}
	var origin:=corner_a.min(corner_b)
	var size: Vector3i=(corner_b-corner_a).abs()+Vector3i.ONE
	var asset: Resource=blocks.capture_prefab(origin,size)
	if asset==null or asset.get_cell_count()==0: return {"ok":false,"reason":"Selection is empty, too large, or not fully loaded"}
	if not models.is_empty():
		var queries: RefCounted=ClassDB.instantiate("NativeStructureQueries")
		var captured: Dictionary=queries.capture_models(blocks,models,origin,size)
		if not captured.ok:return captured
		if not asset.configure_model_attachments(captured.attachments):return {"ok":false,"reason":"Captured object transforms are invalid"}
		if not captured.attachments.is_empty() and not asset.configure_attachment_envelope(AABB(Vector3.ZERO,Vector3(size))):return {"ok":false,"reason":"Captured attachment bounds are invalid"}
	return _save_asset(asset,title)

func stack(source: Resource,count: int,title: String) -> Dictionary:
	title=title.strip_edges()
	if title.is_empty() or title.length()>48: return {"ok":false,"reason":"Use a name of 1–48 characters"}
	if assets.size()>=MAX_ASSETS: return {"ok":false,"reason":"Library is full (32 prefabs)"}
	if source==null or not source.is_class("NativeBlockPrefab") or source.get_cell_count()==0 or count<2 or count>32:
		return {"ok":false,"reason":"Select a nonempty prefab and 2–32 repeats"}
	var placements:=PackedInt32Array()
	var height: int=ceili(source.get_bounds().size.y)
	if source.has_meta("stack_height"):
		var spacing: Variant=source.get_meta("stack_height")
		if typeof(spacing)!=TYPE_INT or spacing<1 or spacing>4095:
			return {"ok":false,"reason":"Prefab has invalid stack spacing"}
		height=spacing
	for level in count: placements.append_array(PackedInt32Array([0,0,level*height,0,0]))
	var asset: Resource=ClassDB.instantiate("NativeBlockPrefab")
	if not asset.compose([source],placements): return {"ok":false,"reason":"Assembly exceeds prefab cell or coordinate limits"}
	if source.has_meta("stack_height"): asset.set_meta("stack_height",height*count)
	return _save_asset(asset,title)

func _save_asset(asset: Resource,title: String) -> Dictionary:
	asset.resource_name=title
	var error:=DirAccess.make_dir_recursive_absolute(directory)
	if error!=OK: return {"ok":false,"reason":"Cannot create prefab library"}
	# A new filename per capture avoids overwriting another authored asset.
	var path:=directory.path_join("prefab_%d_%d.res" % [Time.get_unix_time_from_system()*1000000,Time.get_ticks_usec()])
	if FileAccess.file_exists(path): return {"ok":false,"reason":"Prefab filename already exists; retry"}
	var saved: Dictionary=_write_verified_asset(asset,path)
	if not saved.ok:return saved
	assets.append(asset)
	_paths[asset.get_instance_id()]=path
	return {"ok":true,"asset":asset,"path":path}

func frontage(source: Resource,lots: int,width: int,gap: int,seed: int,title: String) -> Dictionary:
	title=title.strip_edges()
	if title.is_empty() or title.length()>48: return {"ok":false,"reason":"Use a name of 1–48 characters"}
	if assets.size()>=MAX_ASSETS: return {"ok":false,"reason":"Library is full (32 prefabs)"}
	if source==null or not source.is_class("NativeBlockPrefab"): return {"ok":false,"reason":"Select a building prefab"}
	var asset: Resource=ClassDB.instantiate("NativeBlockPrefab")
	if not asset.compose_frontage([source],lots,width,gap,seed): return {"ok":false,"reason":"Invalid layout or prefab cell/coordinate limit exceeded"}
	asset.set_meta("frontage_version",1)
	asset.set_meta("street_width",width)
	asset.set_meta("frontage_gap",gap)
	return _save_asset(asset,title)
