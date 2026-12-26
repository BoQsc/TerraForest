# SPDX-License-Identifier: 0BSD
extends RefCounted
var retained:Array[Resource]=[]
var cancelled:=false
var slowest:Dictionary={}
const PREFETCH_LIMIT:=4
var peak_pending:=0
var _headless:=DisplayServer.get_name()=="headless"
var parallel_decode:bool=not _headless and ProjectSettings.get_setting("terraforest/parallel_startup",false)
var independent_queue:Array[String]=[]
var independent_pending:Dictionary={}
var independent_cursor:=0
var independent_started:=0
var independent_completed:=0
var independent_ok:=true
var independent_limit:=PREFETCH_LIMIT
var independent_completed_during_authoring:=0
var authoring_prepared:=false
var authoring_count:=0
var render_sources:Array=[]
var render_cursor:=0
var render_configured:=false
var render_prepare_us:=0

func begin_render_preparation()->void:
	# Authoring inputs are already strongly retained and remain read-only while
	# the planner uses them. Only the main thread owns the render cache and RIDs.
	render_sources.clear();render_cursor=0;render_configured=false
	for row:Dictionary in preload("res://addons/structures/pack_registry.gd").objects.values():
		render_sources.append(load(row.directory+"/models/"+row.id+".tres"))

func advance_render_preparation()->void:
	if cancelled or render_cursor>=render_sources.size():return
	var began:=Time.get_ticks_usec()
	var render=preload("res://addons/structures/pack_render_mesh.gd")
	if not render_configured:render.configure(render_sources);render_configured=true
	while render_cursor<render_sources.size():
		render.prepare(render_sources[render_cursor]);render_cursor+=1
		if Time.get_ticks_usec()-began>=8000:break
	render_prepare_us+=Time.get_ticks_usec()-began


func prepare_authoring(owner:Node,report:Callable=Callable())->bool:
	if authoring_prepared:return not cancelled
	# These meshes are inputs to multiple prefab factories and render preparation.
	# ResourceLoader's cache is weak: retain them for this preparation's lifetime,
	# then release them with the job. Finish before starting a planning worker.
	var packs=preload("res://addons/structures/pack_registry.gd")
	if cancelled or not packs.discover():return false
	var paths:Array[String]=[]
	for row:Dictionary in packs.objects.values():paths.append(row.directory+"/models/"+row.id+".tres")
	for name:String in ["table","chair","shelf","storage_chest"]:
		paths.append("res://addons/structures/prefabs/"+name+"_model.tres")
	authoring_prepared=await _prepare_ordered(owner,paths,report)
	if authoring_prepared:authoring_count=paths.size()
	return authoring_prepared

func prepare_generation_inputs(owner:Node,report:Callable=Callable())->bool:
	# Presentation assets share no mutable inputs with prefab construction. Start
	# them during authoring I/O, reserving half the existing four-request window
	# for authoring inputs. The combined window never grows to eight requests.
	if not begin_independent("res://demo/world.gd",PREFETCH_LIMIT/2):
		await finish_independent(owner);return false
	var ready:bool=await prepare_authoring(owner,report)
	independent_completed_during_authoring=independent_completed
	independent_limit=PREFETCH_LIMIT
	if not ready or cancelled or not independent_ok:
		await finish_independent(owner);return false
	return true

static func independent_asset(path:String)->bool:
	# Authored presentation assets only. Planner prefab factories and their
	# dynamic structure/exploration loads keep sole ownership of their resources.
	var extension:=path.get_extension().to_lower()
	if path.begins_with("res://addons/player_runtime/art/"):
		return extension in ["res","png","svg","trtex"]
	if path.begins_with("res://addons/characters/runtime/assets/"):
		return extension in ["res","png"]
	if path.begins_with("res://addons/audio_runtime/packs/"):
		return extension in ["wav","ogg","mp3"]
	return path=="res://addons/volumetric_water/textures/water_ripples_normal.png" or path=="res://addons/world_ecosystem/art/boulder_granite_v1.png"

func _exclusive_model(path:String)->bool:
	# Concurrent mesh/material creation corrupts the dummy renderer's RID
	# storage. Keep models on one loading job there. Textures and audio can
	# still overlap, and rendered clients keep the full prefetch window.
	return _headless and path.get_extension().to_lower() in ["res","tres","glb","gltf","scn","tscn","obj","mesh"]

func begin_independent(path:String,window:int=PREFETCH_LIMIT)->bool:
	var decoded=JSON.parse_string(FileAccess.get_file_as_string("res://addons/world_runtime/startup_index.json"))
	if not decoded is Dictionary or not independent_pending.is_empty():return false
	var ordered:Array[String]=[];var visited:Dictionary={}
	_collect(path,decoded,visited,ordered)
	independent_queue.clear();independent_cursor=0;independent_started=0;independent_completed=0;independent_ok=true
	independent_limit=clampi(window,1,PREFETCH_LIMIT)
	for target:String in ordered:
		if independent_asset(target) and not _exclusive_model(target):independent_queue.append(target)
	return advance_independent()

func advance_independent(occupied:int=0)->bool:
	if cancelled or not independent_ok:return false
	for target:String in independent_pending.keys():
		var status:=ResourceLoader.load_threaded_get_status(target)
		if status==ResourceLoader.THREAD_LOAD_IN_PROGRESS:continue
		if status!=ResourceLoader.THREAD_LOAD_LOADED:independent_ok=false;return false
		var resource:Resource=ResourceLoader.load_threaded_get(target)
		independent_pending.erase(target)
		if resource==null:independent_ok=false;return false
		retained.append(resource);independent_completed+=1
	while independent_cursor<independent_queue.size() and independent_pending.size()<mini(independent_limit,PREFETCH_LIMIT-occupied):
		var target:=independent_queue[independent_cursor];independent_cursor+=1
		if ResourceLoader.has_cached(target):continue
		if ResourceLoader.load_threaded_request(target,"",parallel_decode and target.get_extension().to_lower() in ["glb","res"])!=OK:independent_ok=false;return false
		independent_pending[target]=Time.get_ticks_usec();independent_started+=1
	peak_pending=maxi(peak_pending,independent_pending.size()+occupied)
	return true

func finish_independent(owner:Node)->bool:
	# Unsubmitted assets are left for ordinary ordered prepare(). Every submitted
	# handle must be consumed, including when planning fails or is cancelled.
	var count:=independent_pending.size()
	var drained:bool=await _drain(owner,independent_pending)
	independent_completed+=count
	independent_queue.clear()
	return drained and independent_ok and not cancelled

func prepare(owner:Node,path:String,report:Callable=Callable(),assets_only:bool=false)->bool:
	# Ordinary world loading already owns pack inputs through render preparation.
	# Retain early only for planning, before those render resources exist.
	if path=="res://addons/world_runtime/world_generation_plan.gd":
		if not await prepare_authoring(owner,report):return false
	var decoded=JSON.parse_string(FileAccess.get_file_as_string("res://addons/world_runtime/startup_index.json"))
	if not decoded is Dictionary:return false
	var graph:Dictionary=decoded
	var ordered:Array[String]=[]
	var visited:Dictionary={}
	_collect(path,graph,visited,ordered)
	# A join may warm the local non-script dependencies while the host sends
	# world data. The ordinary pass skips these retained assets via has_cached.
	if assets_only:return await _prepare_ordered(owner,ordered,report)
	for dependency:String in graph.get(path,[]):
		if dependency.ends_with(".gd") and not ResourceLoader.has_cached(dependency):ordered.append(dependency)
	ordered.append(path)
	return await _prepare_ordered(owner,ordered,report)

func _prepare_ordered(owner:Node,ordered:Array[String],report:Callable)->bool:
	# Keep submission separate from ordered delivery. A cached model is a
	# weak reference in ResourceLoader. Hold it until its turn, including
	# across a UI yield, then transfer ownership to retained.
	var pending := {}
	var cached := {}
	var cursor := 0
	var deadline:=Time.get_ticks_usec()+8000
	for index in ordered.size():
		if cancelled or not advance_independent(pending.size()):
			await _drain(owner,pending);return false
		if cursor < ordered.size():
			cursor = _prefetch(ordered, maxi(index, cursor), pending, cached)
			if cursor < 0:
				await _drain(owner,pending);return false
		var started:=Time.get_ticks_usec()
		var resource:Resource
		var target:=ordered[index]
		if pending.has(target):
			started=pending[target]
			while ResourceLoader.load_threaded_get_status(target)==ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				await owner.get_tree().process_frame
				if cancelled or not advance_independent(pending.size()):await _drain(owner,pending);return false
			if ResourceLoader.load_threaded_get_status(target)!=ResourceLoader.THREAD_LOAD_LOADED:
				await _drain(owner,pending);return false
			resource=ResourceLoader.load_threaded_get(target)
			pending.erase(target)
		elif cached.has(index):
			resource = cached[index]
			cached.erase(index)
		else:resource=load(target)
		if resource==null:await _drain(owner,pending);return false
		var elapsed:=(Time.get_ticks_usec()-started)/1000.0
		if elapsed>float(slowest.get("ms",0)):slowest={"path":target,"ms":elapsed}
		retained.append(resource)
		if Time.get_ticks_usec()>=deadline:
			if report.is_valid():report.call(index+1,ordered.size())
			await owner.get_tree().process_frame
			deadline=Time.get_ticks_usec()+8000
	# Cancellation can arrive on the final frame yield or synchronously
	# from the last progress callback. Neither authorizes a scene handoff.
	if cancelled:return false
	if report.is_valid():report.call(ordered.size(),ordered.size())
	return not cancelled

## Return the first unexamined entry, or -1 on submission failure. The
## cursor stops at a dependency barrier or a full worker window. Cached
## entries and shader sources never make us rescan the tail of the catalog.
func _prefetch(ordered: Array[String], cursor: int, pending: Dictionary, cached: Dictionary) -> int:
	while cursor < ordered.size() and pending.size() + independent_pending.size() < PREFETCH_LIMIT:
		var target := ordered[cursor]
		# Script compilation follows its indexed dependencies on the main thread.
		if target.ends_with(".gd"):
			break
		# Resolving cold shader includes on a Godot 4.7.2 worker leaks a
		# RefCounted. Keep these on the main thread, with later assets in flight.
		if target.ends_with(".gdshader") or target.ends_with(".gdshaderinc"):
			cursor += 1
			continue
		if _exclusive_model(target) and not pending.is_empty():
			break
		if not pending.has(target):
			var resource := ResourceLoader.get_cached_ref(target)
			if resource != null:
				cached[cursor] = resource
			else:
				var threaded := parallel_decode and target.get_extension().to_lower() in ["glb", "res"]
				if ResourceLoader.load_threaded_request(target, "", threaded) != OK:
					return -1
				pending[target] = Time.get_ticks_usec()
		cursor += 1
	peak_pending = maxi(peak_pending, pending.size() + independent_pending.size())
	return cursor

func _drain(owner:Node,pending:Dictionary)->bool:
	# Godot requests have no cancel operation. Consume every submitted handle
	# before dropping the preparation job, including cancellation/failure paths.
	var valid:=true
	for target:String in pending:
		while ResourceLoader.load_threaded_get_status(target)==ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			await owner.get_tree().process_frame
		var resource:Resource=ResourceLoader.load_threaded_get(target)
		if resource!=null:retained.append(resource)
		else:valid=false
	pending.clear()
	return valid

func _collect(path:String,graph:Dictionary,visited:Dictionary,ordered:Array[String])->void:
	if visited.has(path) or ResourceLoader.has_cached(path):return
	visited[path]=true
	for dependency:String in graph.get(path,[]):_collect(dependency,graph,visited,ordered)
	if not path.ends_with(".gd"):ordered.append(path)
