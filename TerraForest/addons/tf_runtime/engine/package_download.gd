# SPDX-License-Identifier: 0BSD
extends Node
## One lifecycle service for bundled and installed addons. File work runs in a
## worker; only verified publication and existing host transactions touch play.
const Archive = preload("package_archive.gd")
const Manifest = preload("package_manifest.gd")
signal finished(result: Dictionary)
signal status_changed(status: String)
var status := "idle"
var last_result := {}
var _host: WeakRef
var _root := ""
var _work := ""
var _installed := {}
var _disabled := {}
var _opted_in := {}
var _restart_pending := {}
# Reopening a world in this process is not an engine restart.
static var _process_pending := {}
var _lease: RefCounted
var _root_lease: RefCounted
var _http: HTTPRequest
var _worker: RefCounted
var _task := -1
var _closed := false
var _sequence := 0
var _operation := {}

func configure(host: RefCounted, root: String = "user://addons", work: String = "user://.tf_packages") -> Dictionary:
	if _host!=null or not is_inside_tree() or root==work or not Archive.ordinary(root) or not Archive.ordinary(work):return Archive.failure("Invalid installation owner or folders")
	_root=ProjectSettings.globalize_path(root).simplify_path(); _work=ProjectSettings.globalize_path(work).simplify_path()
	var root_key := _root.to_lower() if OS.get_name()=="Windows" else _root
	var work_key := _work.to_lower() if OS.get_name()=="Windows" else _work
	if not _root.is_absolute_path() or not _work.is_absolute_path() or root_key==work_key or root_key.begins_with(work_key+"/") or work_key.begins_with(root_key+"/"):return Archive.failure("Install and staging folders must be separate")
	if DirAccess.make_dir_recursive_absolute(_root)!=OK or DirAccess.make_dir_recursive_absolute(_work)!=OK:return Archive.failure("Installation storage unavailable")
	if not ClassDB.class_exists("NativeWorldArchive"):GDExtensionManager.load_extension("res://addons/tf_runtime/tf_runtime.gdextension")
	_lease=ClassDB.instantiate("NativeWorldArchive")
	if _lease==null or not _lease.acquire(_work.path_join("installation")):return Archive.failure("Installation storage is already in use")
	_root_lease=ClassDB.instantiate("NativeWorldArchive")
	if _root_lease==null or not _root_lease.acquire(_root.path_join(".tf_installation")):return Archive.failure("Installed addon root is already in use")
	var preferences := _work.path_join("preferences.json")
	if FileAccess.file_exists(preferences):
		var file := FileAccess.open(preferences,FileAccess.READ)
		if file==null or file.get_length()>65536:return Archive.failure("Package preferences unavailable")
		var value: Variant = JSON.parse_string(file.get_as_text()); file.close()
		if not value is Dictionary or value.get("schema")!=1 or not value.get("disabled") is Dictionary or value.disabled.size()>Manifest.MAX_PACKAGES:return Archive.failure("Invalid package preferences; retained unchanged")
		for identity: Variant in value.disabled:
			if not Manifest.valid_id(identity) or value.disabled[identity]!=true:return Archive.failure("Invalid package preference identity")
		_disabled=value.disabled.duplicate()
		var choices: Variant = value.get("opted_in", {})
		if not choices is Dictionary or choices.size() > Manifest.MAX_PACKAGES:
			return Archive.failure("Invalid package choices")
		for identity: Variant in choices:
			if not Manifest.valid_id(identity) or choices[identity] != true or _disabled.has(identity):
				return Archive.failure("Invalid package choice")
		_opted_in = choices.duplicate()
	_host=weakref(host)
	for name: String in DirAccess.get_directories_at(_root):
		if not name.begins_with("addon_") and not name.begins_with("tf_"):continue
		var path := _root.path_join(name); var receipt := Archive.read_receipt(path)
		if receipt.is_empty():continue # Unowned/edited folders are never executed or deleted.
		if receipt.get("folder")!=name or not Manifest.valid_id(receipt.get("id")) or _installed.has(receipt.id) or _installed.size()>=Manifest.MAX_PACKAGES:return Archive.failure("Duplicate or invalid installed identity")
		_installed[receipt.id]={"path":path,"receipt":receipt}
		if _process_pending.has(receipt.sha256):_restart_pending[receipt.id]=true
	return {"ok":true,"installed":_installed.size()}

func start_project() -> Dictionary:
	var host := _get_host()
	if host==null:return Archive.failure("Installation service unavailable")
	var result: Dictionary = host.start_project(PackedStringArray(_disabled.keys()), _opted_in)
	for identity: String in result.disabled:
		_disabled[identity] = true
	var installed := start_installed()
	result.activated.append_array(installed.activated); result.failures.append_array(installed.failures); result.ok=result.failures.is_empty()
	return result

## A minimal/server host can admit its own base packages without discovering the
## full game's source folder. Installed packages still use the same lifecycle.
func start_installed() -> Dictionary:
	var host := _get_host()
	var result := {"ok":true,"activated":[],"failures":[]}
	if host==null:return {"ok":false,"activated":[],"failures":[Archive.failure("Installation service unavailable")]}
	for identity: String in _installed:
		var entry: Dictionary = _installed[identity]
		if entry.receipt.native and not _restart_pending.has(identity):
			var extensions: Array = entry.receipt.files.keys().filter(func(path: String):return path.ends_with(".gdextension"))
			var loaded := not extensions.is_empty()
			for path: String in extensions:
				loaded=GDExtensionManager.load_extension(entry.path.path_join(path)) in [GDExtensionManager.LOAD_STATUS_OK,GDExtensionManager.LOAD_STATUS_ALREADY_LOADED] and loaded
			if not loaded:
				result.failures.append({"ok":false,"module":identity,"reason":"Native package startup preparation failed"}); continue
		var staged: Dictionary = host.stage(entry.path.path_join("module.json"),true)
		if not staged.ok:result.failures.append(staged)
	var enabled: Dictionary = host.activate_discovered(PackedStringArray(_disabled.keys()+_restart_pending.keys()))
	result.activated.append_array(enabled.activated); result.failures.append_array(enabled.failures); result.ok=result.failures.is_empty()
	return result

func packages() -> Array[Dictionary]:
	var host := _get_host(); var result: Array[Dictionary] = []
	if host==null:return result
	var seen := {}
	for manifest: Dictionary in host.manifests():
		seen[manifest.id]=true
		result.append({"id":manifest.id,"version":manifest.version,"path":manifest.path.get_base_dir(),"active":host.is_active(manifest.id),"owned":_installed.has(manifest.id),"enabled":not _disabled.has(manifest.id),"restart_required":_requires_restart(manifest.id)})
	for identity: String in _installed:
		if not seen.has(identity):result.append({"id":identity,"path":_installed[identity].path,"active":false,"owned":true,"enabled":not _disabled.has(identity),"restart_required":_restart_pending.has(identity)})
	result.sort_custom(func(a: Dictionary,b: Dictionary):return a.id<b.id)
	return result

func install_zip(path: String, expected_sha256: String, trusted: bool, activate: bool = true) -> Dictionary:
	var start := _begin("preparing")
	if not start.ok:return start
	if not trusted or not Archive.valid_hash(expected_sha256):return _reject("Explicit executable trust and expected SHA-256 required")
	_operation={"kind":"install","source":path,"sha256":expected_sha256,"activate":activate,"download":false,"stage":_temporary("stage")}
	_admit_work(); return {"ok":true,"pending":true}

func download(url: String, expected_sha256: String, trusted: bool, activate: bool = true) -> Dictionary:
	var start := _begin("downloading")
	if not start.ok:return start
	if not trusted or not Archive.valid_hash(expected_sha256) or (not url.begins_with("https://") and not url.begins_with("http://127.0.0.1:")):return _reject("Trusted HTTPS package and expected SHA-256 required")
	_operation={"kind":"install","source":_temporary("download")+".zip","sha256":expected_sha256,"activate":activate,"download":true,"stage":_temporary("stage"),"url":url}
	_admit_work(); return {"ok":true,"pending":true}

func _request_http() -> void:
	if not Archive.declare_download(_operation.source,_operation.sha256):_reject("Cannot declare temporary download ownership"); return
	_http=HTTPRequest.new(); _http.use_threads=true; _http.accept_gzip=false; _http.body_size_limit=Archive.MAX_ARCHIVE; _http.max_redirects=0; _http.timeout=60; _http.download_file=_operation.source
	add_child(_http); _http.request_completed.connect(_downloaded)
	if _http.request(_operation.url)!=OK:_reject("Download could not start")

func _downloaded(result: int, code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	if _closed or status!="downloading":return
	_http.queue_free(); _http=null
	if result!=HTTPRequest.RESULT_SUCCESS or code!=200:_finish(Archive.failure("Download failed or incomplete")); return
	_prepare()

func _prepare() -> void:
	_set_status("preparing"); _worker=Archive.new()
	var sequence := _sequence; var operation := _operation.duplicate(); var worker := _worker
	var reserved: Array = _get_host().manifests().map(func(manifest: Dictionary):return manifest.id)
	_task=WorkerThreadPool.add_task(func():
		var result: Dictionary = worker.prepare(operation.source,operation.sha256,operation.stage,reserved)
		call_deferred("_prepared",result,sequence))

func _prepared(result: Dictionary, sequence: int) -> void:
	if sequence!=_sequence or _closed:return
	_drain()
	if not result.ok:_finish(result); return
	if _worker.cancelled():_finish(Archive.failure("Cancelled; unpublished staging retained")); return
	var host := _get_host(); var receipt: Dictionary = result.receipt; var identity: String = receipt.id
	if host==null or host.contains(identity) or _installed.has(identity):_finish(Archive.failure("Package identity already installed or staged")); return
	var destination := _root.path_join(receipt.folder)
	if not Archive.ordinary(destination) or DirAccess.dir_exists_absolute(destination) or FileAccess.file_exists(destination):_finish(Archive.failure("Installation destination exists; preserved")); return
	var previous := _disabled.duplicate(); var guarded := previous.duplicate(); guarded[identity]=true
	if not _write_preferences(guarded):_finish(Archive.failure("Cannot commit package preferences")); return
	if DirAccess.rename_absolute(result.staging,destination)!=OK:
		_write_preferences(previous); _finish(Archive.failure("Package publication failed")); return
	var staged: Dictionary = host.stage(destination.path_join("module.json"),true)
	if not staged.ok:
		_rollback_install(destination,receipt,previous,staged); return
	_installed[identity]={"path":destination,"receipt":receipt}
	if receipt.native or result.manifest.activation=="restart":
		_restart_pending[identity]=true; _process_pending[receipt.sha256]=true
	if _operation.activate and _can_activate(identity):
		var prepared := await _prepare_resources(destination,result.manifest,receipt,sequence)
		if _closed:return
		if not prepared:
			host.forget(identity); _installed.erase(identity)
			_rollback_install(destination,receipt,previous,Archive.failure("Resource preparation cancelled or unavailable")); return
		var active: Dictionary = host.activate(identity)
		if not active.ok:
			host.forget(identity); _installed.erase(identity); _rollback_install(destination,receipt,previous,active); return
		var desired := previous.duplicate(); desired.erase(identity)
		if not _write_preferences(desired):
			if not host.disable(identity).ok:_finish(Archive.failure("Preferences failed; active addon could not quiesce, files retained")); return
			host.forget(identity); _installed.erase(identity); _rollback_install(destination,receipt,previous,Archive.failure("Preference publication failed; activation rolled back")); return
	elif _operation.activate:
		var desired := previous.duplicate(); desired.erase(identity)
		if not _write_preferences(desired):_finish(Archive.failure("Restart package installed disabled; preferences unavailable")); return
	_set_status("activating")
	var resumed: Dictionary = host.activate_discovered(PackedStringArray(_disabled.keys()+_restart_pending.keys()))
	_finish({"ok":true,"installed":identity,"path":destination,"active":host.is_active(identity),"restart_required":_requires_restart(identity),"dependency_failures":resumed.failures})

func enable(identity: String) -> Dictionary:
	return _change_enabled(identity,true)
func disable(identity: String) -> Dictionary:
	return _change_enabled(identity,false)
func _change_enabled(identity: String, enabled: bool) -> Dictionary:
	var start := _begin("activating" if enabled else "disabling")
	if not start.ok:return start
	var host := _get_host()
	if not host.contains(identity):return _reject("Package unavailable")
	_operation={"kind":"enable","id":identity,"enabled":enabled}
	if enabled and _installed.has(identity):
		_worker=Archive.new(); var entry: Dictionary = _installed[identity].duplicate(true); var sequence := _sequence
		_task=WorkerThreadPool.add_task(func():call_deferred("_enabled_checked",Archive.verify(entry.path,entry.receipt),sequence))
	else:_enabled_checked.call_deferred(true,_sequence)
	return {"ok":true,"pending":true}
func _enabled_checked(valid: bool, sequence: int) -> void:
	if _closed or sequence!=_sequence:return
	_drain()
	if not valid or (_worker!=null and _worker.cancelled()):_finish(Archive.failure("Enable cancelled or package files changed; preserved")); return
	var host := _get_host(); var identity: String = _operation.id; var enabled: bool = _operation.enabled
	if enabled and _can_activate(identity):
		var manifest: Dictionary = host.manifest(identity)
		var receipt: Dictionary = _installed[identity].receipt if _installed.has(identity) else {}
		var prepared := await _prepare_resources(manifest.path.get_base_dir(),manifest,receipt,sequence)
		if _closed:return
		if not prepared:_finish(Archive.failure("Resource preparation cancelled or unavailable")); return
	var next := _disabled.duplicate()
	if enabled:next.erase(identity)
	else:next[identity]=true
	# Prepare preference bytes before asking gameplay to change. Failed storage
	# admission never disturbs the existing active package.
	var choices := _opted_in.duplicate()
	if enabled and not _installed.has(identity) and not host.manifest(identity).source.get("enabled_by_default", true):
		choices[identity] = true
	else:
		choices.erase(identity)
	var pending := _prepare_preferences(next, choices)
	if pending.is_empty():_finish(Archive.failure("Cannot prepare package preferences")); return
	var prior: Array = _active_ids()
	var restart := _requires_restart(identity)
	var result: Dictionary = {"ok":true} if enabled and not _can_activate(identity) else (host.activate(identity) if enabled else host.disable(identity))
	if not result.ok:DirAccess.remove_absolute(pending); _finish(result); return
	if DirAccess.rename_absolute(pending,_work.path_join("preferences.json"))!=OK:
		_restore_active(prior); DirAccess.remove_absolute(pending); _finish(Archive.failure("Preference publication failed; active state restored")); return
	_disabled=next
	_opted_in=choices
	var resumed: Dictionary = host.activate_discovered(PackedStringArray(_disabled.keys()+_restart_pending.keys())) if enabled else {"failures":[]}
	_finish({"ok":true,"module":identity,"active":host.is_active(identity),"restart_required":restart,"dependency_failures":resumed.failures})

func remove(identity: String) -> Dictionary:
	var start := _begin("checking removal")
	if not start.ok:return start
	if not _installed.has(identity):return _reject("Unowned source package cannot be removed")
	if _installed[identity].receipt.native:return _reject("Native removal requires host restart preparation")
	_operation={"kind":"remove","id":identity}; _worker=Archive.new()
	var entry: Dictionary = _installed[identity].duplicate(true); var sequence := _sequence
	_task=WorkerThreadPool.add_task(func():call_deferred("_remove_checked",Archive.verify(entry.path,entry.receipt),sequence))
	return {"ok":true,"pending":true}
func _remove_checked(valid: bool, sequence: int) -> void:
	if _closed or sequence!=_sequence:return
	_drain()
	if not valid or _worker.cancelled():_finish(Archive.failure("Removal cancelled or package files changed; preserved")); return
	var host := _get_host(); var identity: String = _operation.id; var entry: Dictionary = _installed[identity]; var prior := _active_ids()
	var disabled: Dictionary = host.disable(identity)
	if not disabled.ok:_finish(disabled); return
	var retired := _temporary("removed")
	if DirAccess.rename_absolute(entry.path,retired)!=OK:_restore_active(prior); _finish(Archive.failure("Package removal deferred by filesystem")); return
	if host.contains(identity) and not host.forget(identity):
		DirAccess.rename_absolute(retired,entry.path); _restore_active(prior); _finish(Archive.failure("Package registry refused removal")); return
	_installed.erase(identity); _restart_pending.erase(identity); _set_status("retiring files")
	var receipt: Dictionary = entry.receipt
	_task=WorkerThreadPool.add_task(func():
		var removed := Archive.remove_owned(retired,receipt)
		call_deferred("_removed",identity,retired,removed,sequence))
func _removed(identity: String, retired: String, removed: bool, sequence: int) -> void:
	if _closed or sequence!=_sequence:return
	_drain(); _finish({"ok":true,"removed":identity,"retained_folder":"" if removed else retired})

func cancel() -> void:
	if status=="idle":return
	_operation["cancelled"]=true
	if _worker!=null:_worker.cancel()
	if _http!=null:
		_http.cancel_request(); _http.queue_free(); _http=null; _finish(Archive.failure("Download cancelled"))
func shutdown() -> void:
	if _closed:return
	_closed=true
	if _worker!=null:_worker.cancel()
	if _http!=null:_http.cancel_request(); _http.queue_free(); _http=null
	_drain(); _drain_resources(); _clean_download()
	if _root_lease!=null:_root_lease.release(); _root_lease=null
	if _lease!=null:_lease.release(); _lease=null
	_host=null; _set_status("closed")
func _exit_tree() -> void:shutdown()
func _drain() -> void:
	if _task>=0:WorkerThreadPool.wait_for_task_completion(_task); _task=-1
func _get_host() -> RefCounted:return _host.get_ref() if _host!=null and not _closed else null
func _begin(next: String) -> Dictionary:
	if _get_host()==null or status!="idle":return Archive.failure("Package operation unavailable or busy")
	_sequence+=1; _operation={}; _worker=null; _set_status(next); return {"ok":true}
func _temporary(prefix: String) -> String:
	return _work.path_join(prefix+"_%d_%d_%d"%[OS.get_process_id(),get_instance_id(),_sequence])
func _set_status(value: String) -> void:status=value; status_changed.emit(value)
func _reject(reason: String) -> Dictionary:
	if _http!=null:_http.cancel_request(); _http.queue_free(); _http=null
	var result := Archive.failure(reason); _finish(result); return result
func _finish(result: Dictionary) -> void:
	_resources.clear(); _clean_download(); last_result=result.duplicate(true); _operation={}; _worker=null; _set_status("idle"); finished.emit(result)
func _clean_download() -> void:
	if _operation.get("download",false):Archive.retire_download(_operation.source)
func _prepare_preferences(value: Dictionary, choices: Dictionary = _opted_in) -> String:
	if value.size()>Manifest.MAX_PACKAGES or choices.size()>Manifest.MAX_PACKAGES:return ""
	if DirAccess.dir_exists_absolute(_work.path_join("preferences.json")):return ""
	var path := _temporary("preferences")+".json"
	if not Archive.ordinary(path) or FileAccess.file_exists(path) or DirAccess.dir_exists_absolute(path):return ""
	var data := JSON.stringify({"schema":1,"disabled":value,"opted_in":choices},"",true).to_utf8_buffer()
	var file := FileAccess.open(path,FileAccess.WRITE)
	if file==null:return ""
	file.store_buffer(data); file.flush(); var error := file.get_error(); file.close()
	if error!=OK or FileAccess.get_sha256(path)!=Archive.sha(data):return ""
	return path
func _write_preferences(value: Dictionary) -> bool:
	var pending := _prepare_preferences(value)
	if pending.is_empty():return false
	if DirAccess.rename_absolute(pending,_work.path_join("preferences.json"))!=OK:DirAccess.remove_absolute(pending); return false
	_disabled=value.duplicate(); return true
func _active_ids() -> Array:
	var host := _get_host(); var result := []
	if host!=null:
		for manifest: Dictionary in host.manifests():
			if host.is_active(manifest.id):result.append(manifest.id)
	return result
func _restore_active(previous: Array) -> void:
	var host := _get_host()
	for identity: String in _active_ids():
		if identity not in previous:host.disable(identity)
	for identity: String in previous:host.activate(identity)

func _requires_restart(identity: String) -> bool:
	if _restart_pending.has(identity):return true
	var host := _get_host()
	if host==null:return false
	var graph: Dictionary = host.validate_dependencies(identity)
	for dependency: String in graph.get("order",[]):
		if _restart_pending.has(dependency):return true
	return false

func _can_activate(identity: String) -> bool:
	var host := _get_host()
	if host==null:return false
	var graph: Dictionary=host.validate_dependencies(identity)
	if not graph.ok:return false
	for dependency: String in graph.order:
		if _restart_pending.has(dependency) or (dependency!=identity and _disabled.has(dependency)):return false
	return true

func _admit_work() -> void:
	_worker=Archive.new(); var sequence := _sequence; var work := _work
	_task=WorkerThreadPool.add_task(func():call_deferred("_work_ready",Archive.recover_work(work),sequence))
func _work_ready(result: Dictionary, sequence: int) -> void:
	if _closed or sequence!=_sequence:return
	_drain()
	if not result.ok:_finish(result); return
	if _worker.cancelled():_finish(Archive.failure("Cancelled before allocating package files")); return
	_worker=null
	if _operation.download:_request_http()
	else:_prepare()

func _rollback_install(path: String, receipt: Dictionary, previous: Dictionary, result: Dictionary) -> void:
	# The persisted disabled guard stays in place until verified retirement
	# succeeds. Edited/locked files must never become executable on next startup.
	_set_status("retiring failed installation")
	var sequence := _sequence
	_task=WorkerThreadPool.add_task(func():call_deferred("_rolled_back",Archive.remove_owned(path,receipt),path,previous,result,sequence))
func _rolled_back(removed: bool, path: String, previous: Dictionary, result: Dictionary, sequence: int) -> void:
	if _closed or sequence!=_sequence:return
	_drain()
	if removed:
		if not _write_preferences(previous):result.reason+="; previous preferences could not be restored, disabled guard retained"
	else:result["retained_folder"]=path; result.reason+="; changed or unavailable files retained disabled"
	_finish(result)

# Resource preparation is an operation, never an idle-frame service. Only the
# actual engine formats and entry script are considered; no per-addon list.
const RESOURCE_PREPARE_FILES:=64
const RESOURCE_PREPARE_BYTES:=64*1024*1024
var _resource_path:=""
var _resource_task:=-1
var _resources:Array[Resource]=[]

static func _source_resource_files(directory:String,formats:PackedStringArray,scripts:PackedStringArray)->Dictionary:
	var result:Dictionary={};var pending:Array[String]=[""];var inspected:=0
	while not pending.is_empty() and result.size()<RESOURCE_PREPARE_FILES and inspected<Archive.MAX_FILES:
		var relative:String=pending.pop_back();var folder:=DirAccess.open(directory.path_join(relative))
		if folder==null:continue
		for name:String in folder.get_files():
			inspected+=1
			if inspected>Archive.MAX_FILES or result.size()>=RESOURCE_PREPARE_FILES:break
			if folder.is_link(name) or name.get_extension().to_lower() not in formats or name.get_extension().to_lower() in scripts:continue
			var path:=relative.path_join(name);var file:=FileAccess.open(directory.path_join(path),FileAccess.READ)
			if file!=null:result[path]={"bytes":file.get_length()};file.close()
		for name:String in folder.get_directories():
			if not name.begins_with(".") and not folder.is_link(name):pending.append(relative.path_join(name))
	return result

func _preparation_cancelled(sequence:int)->bool:
	return _closed or sequence!=_sequence or _operation.get("cancelled",false) or (_worker!=null and _worker.cancelled())

func _prepare_resources(directory:String,manifest:Dictionary,receipt:Dictionary,sequence:int)->bool:
	var formats:=ResourceLoader.get_recognized_extensions_for_type("")
	var scripts:=ResourceLoader.get_recognized_extensions_for_type("Script")
	# Generic serialized resources can contain scripts as well as meshes/scenes.
	# Exclude language-only formats, retaining shared engine resource formats.
	var serialized:=ResourceLoader.get_recognized_extensions_for_type("PackedScene")
	serialized.append_array(ResourceLoader.get_recognized_extensions_for_type("Mesh"))
	scripts=PackedStringArray(Array(scripts).filter(func(extension:String):return extension not in serialized))
	var files:Dictionary=receipt.get("files",{})
	_set_status("preparing resources")
	if receipt.is_empty():
		var output:Dictionary={}
		var scan:=WorkerThreadPool.add_task(func():output.files=_source_resource_files(directory,formats,scripts));_resource_task=scan
		while not WorkerThreadPool.is_task_completed(scan):
			await get_tree().process_frame
			if _closed:return false
		WorkerThreadPool.wait_for_task_completion(scan);_resource_task=-1;files=output.files
	var paths:Array[String]=[];var total:=0
	if not manifest.entry.is_empty():paths.append(directory.path_join(manifest.entry))
	var names:Array=files.keys();names.sort()
	for name:String in names:
		if name==manifest.entry or name.get_extension().to_lower() not in formats or name.get_extension().to_lower() in scripts:continue
		var size:int=int(files[name].bytes)
		if paths.size()>=RESOURCE_PREPARE_FILES or total+size>RESOURCE_PREPARE_BYTES:continue
		var path:=directory.path_join(name)
		if not ResourceLoader.exists(path):continue # Raw source images may use Image's own native loader.
		paths.append(path);total+=size
	for path:String in paths:
		if _preparation_cancelled(sequence):return false
		_resource_path=path
		if ResourceLoader.load_threaded_request(path)!=OK:_resource_path="";return false
		while ResourceLoader.load_threaded_get_status(path)==ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			await get_tree().process_frame
			if _closed:return false # shutdown already drained the owned request.
		var asset:Resource=ResourceLoader.load_threaded_get(path);_resource_path=""
		if asset==null or _preparation_cancelled(sequence):return false
		if asset is Mesh:
			# The unique resource has no active scene consumer yet. Resolve lazy native
			# primitive geometry on a worker before the atomic publication step.
			var task:=WorkerThreadPool.add_task(func():asset.get_aabb());_resource_task=task
			while not WorkerThreadPool.is_task_completed(task):
				await get_tree().process_frame
				if _closed:return false
			WorkerThreadPool.wait_for_task_completion(task);_resource_task=-1
		if _preparation_cancelled(sequence):return false
		_resources.append(asset)
	return not _preparation_cancelled(sequence)

func _drain_resources()->void:
	if not _resource_path.is_empty():
		ResourceLoader.load_threaded_get(_resource_path);_resource_path=""
	if _resource_task>=0:
		WorkerThreadPool.wait_for_task_completion(_resource_task);_resource_task=-1
	_resources.clear()
