# SPDX-License-Identifier: 0BSD
extends SceneTree
var failures:=0
var checks:=0
var beats:=0
func check(value:bool,label:String)->void:
	checks+=1
	if not value:failures+=1
	print("PASS " if value else "FAIL ",label)
func _initialize()->void:run.call_deferred()
func authoring_probe(resources:RefCounted)->WeakRef:
	# Keep the iterator's strong Resource reference out of the lifetime check.
	for resource:Resource in resources.retained:
		if resource.resource_path=="res://addons/structures/packs/homestead_01/models/bed.tres":return weakref(resource)
	return null
func temporary_authoring(owner:Node)->WeakRef:
	var resources=preload("res://addons/world_runtime/startup_resources.gd").new()
	if not await resources.prepare_authoring(owner):return null
	return authoring_probe(resources)
func check_texture_ownership(owner:Node)->void:
	# The private Places "owner" experiment serializes dummy-renderer
	# textures. Installed startup serializes models only. Validate every
	# texture in both configurations, including the independent queue.
	var single_owner:=DisplayServer.get_name()=="headless" and "--expect-texture-owner" in OS.get_cmdline_user_args()
	for independent in [false,true]:
		# Use different assets for each queue. A loop-local reference from
		# ordered delivery can leave one of its textures in the weak cache.
		var paths:Array[String]=[]
		if independent:
			for id in ["coal","lockpick","mine_rail","coins"]:paths.append("res://addons/player_runtime/art/%s.svg"%id)
		else:
			for id in range(224,228):paths.append("res://addons/player_runtime/art/salvage/%d.svg"%id)
		var job=preload("res://addons/world_runtime/startup_resources.gd").new()
		var loaded:=true
		if independent:
			job.independent_queue.assign(paths)
			while loaded and (job.independent_cursor<paths.size() or not job.independent_pending.is_empty()):
				loaded=job.advance_independent()
				await process_frame
			loaded=await job.finish_independent(owner) and loaded and job.independent_completed==paths.size()
		else:loaded=await job._prepare_ordered(owner,paths,Callable())
		var found:={}
		for resource:Resource in job.retained:
			if resource is Texture2D and resource.get_rid().is_valid() and resource.get_width()>0 and resource.get_height()>0:
				found[resource.resource_path]=true
		check(loaded and found.size()==paths.size() and paths.all(func(path:String):return found.has(path)),
				"cold icon textures are valid on "+("independent" if independent else "ordered")+" delivery")
		var limit:int=(1 if independent else 0) if single_owner else job.PREFETCH_LIMIT
		check(job.peak_pending==limit,"cold texture window on %s delivery (expected %d, observed %d)" % [
				"independent" if independent else "ordered",limit,job.peak_pending])
		job.retained.clear()
		await process_frame

func run()->void:
	if "--generation-input-benchmark" in OS.get_cmdline_user_args():await generation_input_benchmark();return
	if "--generation-inputs-only" in OS.get_cmdline_user_args():await generation_inputs_probe();return
	if "--render-preparation-only" in OS.get_cmdline_user_args():await render_preparation_probe();return
	Engine.max_fps=60
	process_frame.connect(func():beats+=1)
	var owner:=Node.new();root.add_child(owner)
	# A cold shader with a shared include used to leave one ObjectDB entry
	# at process exit. Exercise it before loading the rest of the world.
	var shaders=preload("res://addons/world_runtime/startup_resources.gd").new()
	var shader_paths:Array[String]=["res://addons/world_ecosystem/filtered_grass.gdshader"]
	var shader_ok:bool=await shaders._prepare_ordered(owner,shader_paths,Callable())
	check(shader_ok and shaders.retained.size()==1 and shaders.retained[0] is Shader and shaders.peak_pending==0,"shader includes resolve without a nested background load")
	var last=preload("res://addons/world_runtime/startup_resources.gd").new()
	var accepted:bool=await last._prepare_ordered(owner,shader_paths,func(done:int,total:int):
		if done==total:last.cancelled=true)
	check(last.cancelled and not accepted,"a cancellation at the final resource callback cannot authorize scene handoff")
	last=null
	shaders=null
	# These cold meshes allocate shader materials. The dummy renderer can
	# corrupt its RID table when multiple workers create them together.
	var meshes=preload("res://addons/world_runtime/startup_resources.gd").new()
	var paths:Array[String]=[]
	for id in [206,207,208,209]:paths.append("res://addons/player_runtime/art/drops/%d.res"%id)
	var loaded:bool=await meshes._prepare_ordered(owner,paths,Callable())
	var expected:int=1 if DisplayServer.get_name()=="headless" else meshes.PREFETCH_LIMIT
	check(loaded and meshes.retained.size()==paths.size() and meshes.peak_pending==expected,"headless mesh allocation is serialized and rendered startup keeps the full window")
	meshes=null
	await check_texture_ownership(owner)
	var released_input:WeakRef=await temporary_authoring(owner)
	for frame in 3:await process_frame
	check(released_input!=null and released_input.get_ref()==null,"raw authoring mesh is released after its preparation scope returns")
	var cancelled_resources=preload("res://addons/world_runtime/startup_resources.gd").new()
	check(cancelled_resources.begin_independent("res://demo/world.gd") and not cancelled_resources.independent_pending.is_empty(),"independent presentation prefetch submits a bounded window")
	check(cancelled_resources.independent_queue.all(func(path:String):return not path.ends_with(".gd") and not path.begins_with("res://addons/structures/")),"independent loads exclude scripts and planning prefabs")
	cancelled_resources.cancelled=true
	var cancelled_ok:bool=await cancelled_resources.finish_independent(owner)
	check(not cancelled_ok and cancelled_resources.independent_pending.is_empty() and cancelled_resources.independent_queue.is_empty(),"cancel drains independent handles without submitting the remaining queue")
	check(cancelled_resources.independent_started<=cancelled_resources.PREFETCH_LIMIT,"cancelled prefetch remains within its admission window")
	cancelled_resources=null
	var cancelled_authoring=preload("res://addons/world_runtime/startup_resources.gd").new()
	process_frame.connect(func():cancelled_authoring.cancelled=true,CONNECT_ONE_SHOT)
	var authoring_ok:bool=await cancelled_authoring.prepare_authoring(owner)
	check(not authoring_ok and not cancelled_authoring.authoring_prepared,"cancel during authoring preparation prevents planning readiness")
	check(cancelled_authoring.retained.size()<=cancelled_authoring.PREFETCH_LIMIT,"authoring cancellation drains only the bounded submitted window")
	cancelled_authoring=null
	var resources=preload("res://addons/world_runtime/startup_resources.gd").new()
	var ok:bool=await resources.prepare(owner,"res://demo/world.gd")
	check(ok and not resources.retained.is_empty(),"startup retains successfully loaded resources")
	check(resources.authoring_count==0,"ordinary world loading avoids redundant authoring preparation")
	check(resources.peak_pending>1 and resources.peak_pending<=resources.PREFETCH_LIMIT,"cold resources use a bounded prefetch window")
	check(beats>5,"cold loading yields to the UI between real work")
	check(await resources.prepare(owner,"res://addons/world_runtime/world_generation_plan.gd"),"planning preparation retains authoring resources")
	check(resources.authoring_count==preload("res://addons/structures/pack_registry.gd").objects.size()+4,"planning retains all validated pack inputs and base furniture")
	var source_mesh:=authoring_probe(resources)
	check(source_mesh!=null,"raw authoring mesh remains owned during preparation")
	resources.retained.clear();resources=null;owner.free()
	var options=preload("res://addons/world_runtime/session_options.gd")
	options.set_arguments(PackedStringArray(["--startup-fixture"]),true)
	var job=preload("res://addons/world_runtime/scene_job.gd").new();root.add_child(job)
	job.start_path("res://addons/world_runtime/generation_coordinator.gd",PackedStringArray())
	job.cancel()
	var deadline:=Time.get_ticks_msec()+5000
	while not job.done and Time.get_ticks_msec()<deadline:await process_frame
	check(job.done and job.code==2,"cancel during startup prevents generation")
	check(options.arguments()==PackedStringArray(["--startup-fixture"]) and ProjectSettings.get_setting(options.OFFSCREEN,false),"cancel preserves owning session arguments")
	check(job.task==null and job.viewport==null,"cancel leaves no task or render viewport")
	job.free();options.reset()
	var planning=preload("res://addons/world_runtime/scene_job.gd").new();root.add_child(planning)
	var recipe=preload("res://addons/world_runtime/world_recipe.gd")
	planning.start_path("res://addons/world_runtime/generate_world_task.gd",PackedStringArray(["--world-seed=1703","--world-generator=29","--world-recipe="+Marshalls.raw_to_base64(recipe.encode(recipe.DEFAULTS))]),false)
	deadline=Time.get_ticks_msec()+15000
	while not planning.done and (planning.task==null or planning.task.planning_worker==null) and Time.get_ticks_msec()<deadline:await process_frame
	check(planning.task!=null and planning.task.planning_worker!=null,"production generation starts a real planning worker")
	planning.cancel();deadline=Time.get_ticks_msec()+45000
	while not planning.done and Time.get_ticks_msec()<deadline:await process_frame
	check(planning.done and planning.code==2,"cancelling during planning drains prefetch and joins the worker")
	check(planning.task==null and planning.viewport==null,"cancelled planning leaves no task or world behind")
	planning.free()
	for frame in 3:await process_frame
	print("STARTUP_RESOURCES checks=",checks," failures=",failures);quit(1 if failures else 0)

func generation_inputs_probe()->void:
	var owner:=Node.new();root.add_child(owner)
	var resources=preload("res://addons/world_runtime/startup_resources.gd").new()
	var started:=Time.get_ticks_usec()
	check(await resources.prepare_generation_inputs(owner),"production generation inputs prepare with presentation prefetch")
	var elapsed_ms:=(Time.get_ticks_usec()-started)/1000.0
	check(resources.authoring_prepared and resources.authoring_count>4,"authoring inputs remain strongly retained before planning")
	check(resources.independent_completed_during_authoring>0,"independent resources finish while authoring inputs are still being prepared")
	check(resources.peak_pending<=resources.PREFETCH_LIMIT and resources.peak_pending>1,"combined authoring/presentation requests stay within the original four-request window")
	check(resources.independent_queue.all(func(path:String):return resources.independent_asset(path) and not path.ends_with(".gd")),"parallel branch contains only independent authored presentation assets")
	check(await resources.finish_independent(owner) and resources.independent_pending.is_empty(),"all submitted requests are consumed before handoff")
	print("GENERATION_INPUTS ms=",elapsed_ms," overlap_completed=",resources.independent_completed_during_authoring," peak_pending=",resources.peak_pending)
	resources=null
	# Use the normal progress callback to cancel during preparation; completed
	# assets stay cached, but no submitted ResourceLoader handle may be abandoned.
	var interrupted=preload("res://addons/world_runtime/startup_resources.gd").new()
	var ready:bool=await interrupted.prepare_generation_inputs(owner,func(_done:int,_total:int):interrupted.cancelled=true)
	check(not ready and interrupted.independent_pending.is_empty() and interrupted.independent_queue.is_empty(),"authoring cancellation drains the overlapping branch")
	var bridge:Script=load("res://addons/world_runtime/generate_world_task.gd")
	check(bridge!=null and bridge.can_instantiate(),"production generation bridge compiles with default authoring priority and opt-in overlap")
	owner.free();print("STARTUP_RESOURCES checks=",checks," failures=",failures);quit(1 if failures else 0)

func generation_input_benchmark()->void:
	var owner:=Node.new();root.add_child(owner)
	var resources=preload("res://addons/world_runtime/startup_resources.gd").new()
	var reference:bool="--sequential-reference" in OS.get_cmdline_user_args()
	var started:=Time.get_ticks_usec()
	var ready:bool=await resources.prepare_authoring(owner) if reference else await resources.prepare_generation_inputs(owner)
	var authoring_ms:=(Time.get_ticks_usec()-started)/1000.0
	if reference:ready=resources.begin_independent("res://demo/world.gd") and ready
	while ready and (resources.independent_cursor<resources.independent_queue.size() or not resources.independent_pending.is_empty()):
		ready=resources.advance_independent()
		if resources.independent_cursor<resources.independent_queue.size() or not resources.independent_pending.is_empty():await process_frame
	var total_ms:=(Time.get_ticks_usec()-started)/1000.0
	ready=await resources.finish_independent(owner) and ready
	var paths:PackedStringArray=[]
	for resource:Resource in resources.retained:paths.append(resource.resource_path)
	paths.sort()
	check(ready and resources.authoring_prepared and resources.peak_pending<=resources.PREFETCH_LIMIT,"benchmark completes the same bounded input preparation")
	print("GENERATION_INPUT_BENCHMARK ",JSON.stringify({"reference":reference,"authoring_ms":authoring_ms,"all_inputs_ms":total_ms,"authoring_count":resources.authoring_count,"presentation_count":resources.independent_completed,"source_paths_sha256":"\n".join(paths).sha256_text(),"overlap_completed":resources.independent_completed_during_authoring,"peak_pending":resources.peak_pending}))
	owner.free();print("GENERATION_INPUT_BENCHMARK failures=",failures);quit(1 if failures else 0)

class CountedWindow extends "res://addons/world_runtime/startup_resources.gd":
	var model_visits := 0

	func _exclusive_model(path: String) -> bool:
		model_visits += 1
		return super._exclusive_model(path)

func check_model_window(owner: Node, sources: Array[Resource]) -> void:
	var paths: Array[String] = []
	for model in sources:
		paths.append(model.resource_path)
	# Exercise a real alias, retaining the requested position and identity.
	paths.append(paths[0])
	var warm := CountedWindow.new()
	var ok := await warm._prepare_ordered(owner, paths, Callable())
	check(ok and warm.retained == sources + [sources[0]], "a second owner receives the same models in order, aliases included")
	check(warm.model_visits == paths.size() and warm.peak_pending == 0, "one scan of the warm catalog without worker requests")

	# The shader stays on the main thread. The script is a hard barrier,
	# even with spare slots. Only earlier models may be held before it.
	var mixed: Array[String] = [paths[0], "res://addons/world_ecosystem/filtered_grass.gdshader",
			paths[1], "res://addons/world_ecosystem/ground_catalog.gd", paths[2]]
	var pending := {}
	var cached := {}
	var next := warm._prefetch(mixed, 0, pending, cached)
	check(next == 3 and pending.is_empty() and cached == {0:sources[0], 2:sources[1]}, "prefetch skips shaders but cannot cross a script")
	await warm._drain(owner, pending)

	# The submitting scope is gone. Keep its weakly cached model until the
	# next UI frame, then abandon the window without a file or a live lease.
	cached.clear()
	var lease: WeakRef = borrow_model(warm, pending, cached)
	await process_frame
	check(model_alive(lease), "a cached model survives the gap before ordered delivery")
	await warm._drain(owner, pending)
	cached.clear()
	check(not model_alive(lease), "abandoning the window releases its lease")

# Do not keep a temporary strong reference across the release check.
func model_alive(lease: WeakRef) -> bool:
	return lease.get_ref() != null

func borrow_model(window: CountedWindow, pending: Dictionary, cached: Dictionary) -> WeakRef:
	var model := Resource.new()
	var path := "user://window_lease_%d.tres" % model.get_instance_id()
	model.take_over_path(path)
	var paths: Array[String] = [path]
	var next := window._prefetch(paths, 0, pending, cached)
	check(next == 1 and pending.is_empty() and not FileAccess.file_exists(path), "borrow a cached input without creating a file or a job")
	return weakref(model)

func render_preparation_probe()->void:
	var owner:=Node.new();root.add_child(owner)
	var resources=preload("res://addons/world_runtime/startup_resources.gd").new()
	check(await resources.prepare_authoring(owner),"render preparation retains source inputs before planning")
	if resources.retained.size() >= 3:
		await check_model_window(owner, resources.retained)
	else:
		check(false, "expected at least three registered model sources")
	resources.begin_render_preparation()
	var originals:Array=[]
	for mesh:Mesh in resources.render_sources:
		var metadata:Dictionary={}
		for key:StringName in mesh.get_meta_list():metadata[key]=mesh.get_meta(key)
		originals.append(var_to_bytes(metadata))
	resources.cancelled=true;resources.advance_render_preparation()
	check(resources.render_cursor==0 and not resources.render_configured,"cancel prevents unscheduled mesh work")
	resources.cancelled=false
	while resources.render_cursor<resources.render_sources.size():resources.advance_render_preparation();await process_frame
	check(resources.render_cursor==preload("res://addons/structures/pack_registry.gd").objects.size(),"all render meshes prepared during cooperative window")
	var renderer=preload("res://addons/structures/pack_render_mesh.gd")
	var before:int=renderer.preparation_profile.lod_calls
	renderer.configure(resources.render_sources)
	var unchanged:=true
	for index in resources.render_sources.size():
		var mesh:Mesh=resources.render_sources[index];var metadata:Dictionary={}
		for key:StringName in mesh.get_meta_list():metadata[key]=mesh.get_meta(key)
		unchanged=unchanged and originals[index]==var_to_bytes(metadata)
		renderer.prepare(mesh)
	check(unchanged,"shared authored source metadata is read-only during preparation")
	check(renderer.preparation_profile.lod_calls==before,"scene registration reuses completed native render work")
	check(resources.independent_asset("res://addons/characters/runtime/assets/Human.crouch.res") and not resources.independent_asset("res://addons/structures/prefabs/house.tres"),"character prefetch remains separate from planning assets")
	owner.free();print("STARTUP_RESOURCES checks=",checks," failures=",failures);quit(1 if failures else 0)
