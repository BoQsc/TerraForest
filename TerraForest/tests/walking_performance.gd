# SPDX-License-Identifier: 0BSD
extends "res://tests/vegetation_gameplay.gd"
# Reuse the human-checked source-world setup/input helpers, not its expensive
# capture/inspection loop. No runtime quality settings or population are reduced.
const COLUMNS := ["frame", "end_us", "frame_ms", "phase", "x", "y", "z", "yaw", "speed", "invalid", "grounded", "before_process_ms", "process_to_draw_ms", "draw_ms", "gpu_delayed_ms", "render_cpu_delayed_ms", "physics_monitor_ms", "draw_calls", "primitives", "pipeline_draw", "pipeline_specialization", "terrain_queued", "recorded_stage_sum_ms", "cover_ms", "forest_ms", "zombies_residency_ms", "thread_cycles", "thread_cpu_coarse_ms", "recorder_us", "cap", "vsync", "process_callbacks_ms", "after_process_ms", "physics_callbacks_ms", "physics_steps", "before_process_cycles", "process_cycles", "after_process_cycles", "draw_cycles"]
const CAPACITY := 24000
var samples := PackedFloat64Array()
var sample_count := 0
var recording := false
var diagnostic := false
var pacing := "uncapped"
var seconds := 30.0
var route_start := "outdoor"
var building_front:=false
var route_landmark:Dictionary={}
var look_around:=false
var respawn_before_route:=false
var collision_start:Dictionary={}
var readiness_profile:Dictionary={}
var readiness_totals:Dictionary={}
var native_readiness_totals:Dictionary={}
var native_readiness_models:Array=[]
var readiness_detail:=false
var readiness_control:=false
var readiness_queries:Array[AABB]=[]
var readiness_sequence:=0
var readiness_comparison:Dictionary={}
var occlusion_publication_control:=false
var occlusion_publication_result:Dictionary={}
var pacing_control:=false
var pacing_controls:Array=[]
var render_trace:RefCounted
var render_marker_frames:Array=[]
var render_marker_stats:Dictionary={"captured":0,"unavailable":0,"repeated":0,"truncated":0,"reversed":0}
var survey_view:=Transform3D.IDENTITY
var survey_draws:=0.0
var stage_id := 0
var stamp := 0
var start_stamp := 0
var process_stamp := 0
var draw_stamp := 0
var stage_ms := 0.0
var native_probe: Object
var prior_work := PackedInt64Array()
var overflow := false
var setup_failed := false
var phases: Array = []
var presentation := {}
var source_file := ""
var process_end_stamp := 0
var physics_start_stamp := 0
var physics_us := 0
var physics_steps := 0
var boundary_probe_us := 0
var work_begin := PackedInt64Array()
var work_process_end := PackedInt64Array()
var work_draw := PackedInt64Array()
var observer: Node
var frame_stages := {}
var detailed_frames: Array = []
var population_frames:Array=[]
var render_control := false
var render_controls: Array = []
var mesh_cache_control := false
var mesh_cache_result := {}
var callback_profile := false
var callback_probe: Node
var process_probe: Node
var actions := false
var action_results: Dictionary = {}
var mining_contacts := 0
var action_contacts:Dictionary={}
var action_barrel := 0
var barrel_render_control := false
var barrel_view := Transform3D.IDENTITY
var barrel_render_controls:Array=[]
var barrel_model_inventory:Array=[]
var barrel_occlusion:Dictionary={}

# Original 0BSD diagnostic: equal-priority markers bracket each node in tree
# order, without changing the order, frequency or code of gameplay callbacks.
# Internal processing precedes regular processing on the same node. This
# measures their combined cost, not the later PhysicsServer simulation step.
class PhysicsSpan extends RefCounted:
	var subject: WeakRef
	var label := ""
	var category := ""
	var frame := -1
	var tick := -1
	var started := 0
	var ended := 0
	var elapsed := 0
	var calls := 0
	var had_profile := false
	var prior_profile := false

class PhysicsMarker extends Node:
	var span: PhysicsSpan
	var opening := false
	var idle := false
	func _ready()->void:
		set_process(idle);set_physics_process(not idle)
	func _physics_process(_delta: float) -> void:
		mark(Engine.get_physics_frames())
	func _process(_delta:float)->void:
		mark(Engine.get_process_frames())
	func mark(tick:int)->void:
		if opening:
			var subject: Node = span.subject.get_ref()
			if subject == null or not subject.can_process():
				span.tick = -1; return
			var active:bool=(subject.is_processing() or subject.is_processing_internal()) if idle else (subject.is_physics_processing() or subject.is_physics_processing_internal())
			if not active:
				span.tick = -1; return
			var frame := Engine.get_process_frames()
			if span.frame != frame: span.frame = frame; span.elapsed = 0; span.calls = 0
			span.tick = tick
			span.started = Time.get_ticks_usec()
		elif span.tick == tick:
			span.ended = Time.get_ticks_usec()
			span.elapsed += span.ended - span.started
			span.calls += 1; span.tick = -1

class PhysicsProbe extends Node:
	const LIMIT := 512
	var idle := false
	var source: Node
	var spans: Array[PhysicsSpan] = []
	var markers: Array[Node] = []
	var known: Dictionary = {}
	var skipped := 0
	func attach(subject: Node) -> void:
		source = subject
		var pending: Array[Node] = [subject]
		var subjects: Array[Node] = []
		while not pending.is_empty():
			var node: Node = pending.pop_back(); subjects.append(node)
			pending.append_array(node.get_children(true))
		for node in subjects: install(weakref(node))
		get_tree().node_added.connect(added)
	func added(node: Node) -> void:
		if not node is PhysicsMarker and is_instance_valid(source) and source.is_ancestor_of(node): install.call_deferred(weakref(node))
	func install(reference: WeakRef) -> void:
		var node: Node = reference.get_ref()
		if node == null or not node.is_inside_tree() or node is PhysicsMarker or known.has(node.get_instance_id()): return
		var active:bool=(node.is_processing() or node.is_processing_internal() or node.has_method("_process")) if idle else (node.is_physics_processing() or node.is_physics_processing_internal() or node.has_method("_physics_process"))
		if not active:return
		known[node.get_instance_id()] = true
		var parent := node.get_parent()
		if parent == null or spans.size() == LIMIT: skipped += 1; return
		# A regular sibling cannot bracket an internal child without changing its
		# internal-child ordering contract. Report those as uncovered instead.
		if not parent.get_children().has(node): skipped += 1; return
		var ancestor := node
		while ancestor != null:
			if ancestor.process_thread_group != Node.PROCESS_THREAD_GROUP_INHERIT: skipped += 1; return
			ancestor = ancestor.get_parent()
		var span := PhysicsSpan.new(); span.subject = reference
		if not idle and "physics_profiling_enabled" in node:
			span.had_profile = true; span.prior_profile = node.physics_profiling_enabled
			node.physics_profiling_enabled = true
		span.label = str(source.get_path_to(node))
		span.category = node.get_class() if node.get_script() == null else str(node.get_script().resource_path)
		var before := PhysicsMarker.new(); before.span = span; before.opening = true
		var after := PhysicsMarker.new(); after.span = span
		before.idle=idle;after.idle=idle
		if idle:
			before.process_priority=node.process_priority;after.process_priority=node.process_priority
		else:
			before.process_physics_priority = node.process_physics_priority
			after.process_physics_priority = node.process_physics_priority
		parent.add_child(before); parent.move_child(before, node.get_index())
		node.add_child(after, false, Node.INTERNAL_MODE_FRONT)
		node.move_child(after, 0)
		spans.append(span); markers.append(before); markers.append(after)
	func snapshot(since: int) -> Dictionary:
		var rows: Array = []; var categories: Dictionary = {}; var total := 0
		for span in spans:
			if span.ended < since or span.calls == 0: continue
			rows.append({"node":span.label,"kind":span.category,"us":span.elapsed,"ticks":span.calls})
			var subject: Node = span.subject.get_ref()
			if subject != null and span.had_profile: rows.back()["work_us"] = subject.physics_work_us.duplicate()
			categories[span.category] = int(categories.get(span.category,0)) + span.elapsed
			total += span.elapsed
		rows.sort_custom(func(a,b): return a.us > b.us)
		if rows.size() > 12: rows.resize(12)
		return {"total_us":total,"categories_us":categories,"top":rows,"owners":spans.size(),"skipped":skipped}
	func detach() -> void:
		if get_tree().node_added.is_connected(added): get_tree().node_added.disconnect(added)
		for span in spans:
			var subject: Node = span.subject.get_ref()
			if subject != null and span.had_profile: subject.physics_profiling_enabled = span.prior_profile
		for marker in markers:
			if is_instance_valid(marker): marker.free()
		markers.clear(); spans.clear(); source = null

class ProbeCalibrationBody extends Node:
	var delay_us := 1200
	var idle:=false
	func _ready()->void:
		set_process(idle);set_physics_process(not idle)
	func _physics_process(_delta: float) -> void:
		burn()
	func _process(_delta:float)->void:
		burn()
	func burn()->void:
		var began := Time.get_ticks_usec()
		while Time.get_ticks_usec() - began < delay_us: pass

func check_callback_probe() -> void:
	var passed:bool=await check_one_callback_probe(false)
	passed=(await check_one_callback_probe(true)) and passed
	quit(0 if passed else 1)

func check_one_callback_probe(idle:bool)->bool:
	var parent := ProbeCalibrationBody.new(); var child := ProbeCalibrationBody.new()
	parent.idle=idle;child.idle=idle
	child.delay_us = 3600; root.add_child(parent); parent.add_child(child)
	# Timer emits from a native INTERNAL_* notification. A scripted callback
	# alone cannot prove that the markers include engine-internal processing.
	var native_work:=ProbeCalibrationBody.new();native_work.delay_us=2400
	parent.add_child(native_work);native_work.set_process(false);native_work.set_physics_process(false)
	var timer:=Timer.new();timer.wait_time=0.001
	timer.process_callback=Timer.TIMER_PROCESS_IDLE if idle else Timer.TIMER_PROCESS_PHYSICS
	parent.add_child(timer);timer.timeout.connect(native_work.burn);timer.start()
	var probe := PhysicsProbe.new();probe.idle=idle;root.add_child(probe);probe.attach(parent)
	var parent_times: Array[int] = []; var child_times: Array[int] = [];var native_times:Array[int]=[]
	for tick in 16:
		await physics_frame; await process_frame
		for span in probe.spans:
			if span.subject.get_ref() == parent: parent_times.append(span.elapsed / maxi(1,span.calls))
			if span.subject.get_ref() == child: child_times.append(span.elapsed / maxi(1,span.calls))
			if span.subject.get_ref() == timer:native_times.append(span.elapsed/maxi(1,span.calls))
	parent_times.sort(); child_times.sort();native_times.sort()
	var passed := parent_times.size() == 16 and child_times.size() == 16 and native_times.size()==16 and parent_times[8] >= 1200 and parent_times[8] < 3000 and child_times[8] >= 3600 and native_times[8]>=2400 and native_times[8]<3600
	parent.process_mode = Node.PROCESS_MODE_DISABLED
	var stopped := Time.get_ticks_usec(); await physics_frame; await process_frame
	passed = passed and probe.snapshot(stopped).total_us == 0
	probe.detach(); probe.free(); parent.free()
	print("CALLBACK_PROBE_CHECK ",JSON.stringify({"phase":"process" if idle else "physics","passed":passed,"parent_median_us":parent_times[8],"child_median_us":child_times[8],"native_timer_median_us":native_times[8],"scope":"Parent excludes children; native internal Timer callback is measured separately; disabled subtree contributes zero."}))
	await process_frame
	return passed

class BoundaryObserver extends Node:
	var lab: SceneTree
	func _process(_delta:float) -> void:
		lab.process_end_stamp=Time.get_ticks_usec()
		lab.work_process_end=lab.sample_work()
	func _physics_process(_delta:float) -> void:
		lab.physics_us+=Time.get_ticks_usec()-lab.physics_start_stamp
		lab.physics_steps+=1

func sample_work() -> PackedInt64Array:
	var began:=Time.get_ticks_usec()
	var result:=PackedInt64Array()
	if native_probe!=null and OS.get_thread_caller_id()==OS.get_main_thread_id():result=native_probe.thread_work()
	boundary_probe_us+=Time.get_ticks_usec()-began
	return result

func cycles(older:PackedInt64Array,newer:PackedInt64Array) -> float:
	return float(newer[0]-older[0]) if older.size()==2 and newer.size()==2 and older[0]>=0 and newer[0]>=older[0] else -1.0

func mark_physics() -> void:
	physics_start_stamp=Time.get_ticks_usec()

func mark_process() -> void:
	process_stamp=Time.get_ticks_usec()
	if diagnostic:work_begin=sample_work()

func mark_draw() -> void:
	draw_stamp=Time.get_ticks_usec()
	if diagnostic:work_draw=sample_work()

func mark_stage(_label: String, milliseconds: float) -> void:
	stage_ms+=milliseconds
	frame_stages[_label]=float(frame_stages.get(_label,0.0))+milliseconds

func profiled_collision_ready(bounds:AABB)->bool:
	# Preserve the production provider order and short-circuit semantics. Only
	# diagnostic runs redirect the character host's existing readiness callable.
	if readiness_control and recording:
		readiness_sequence+=1
		if readiness_sequence%127==1:
			if readiness_queries.size()<64:readiness_queries.append(bounds)
			else:readiness_queries[((readiness_sequence-1)/127)%64]=bounds
	var began:=Time.get_ticks_usec()
	var ready:bool=game.terrain.is_collision_region_ready(bounds)
	record_readiness("terrain",began)
	if not ready:return false
	began=Time.get_ticks_usec();ready=game.structures.is_collision_region_ready(bounds)
	record_readiness("structures",began)
	if not ready:return false
	began=Time.get_ticks_usec();ready=game.vegetation.is_collision_region_ready(bounds)
	record_readiness("vegetation",began)
	if not ready:return false
	if game.ground_enabled and game.ground_cover.rock_collision!=null:
		began=Time.get_ticks_usec();ready=game.ground_cover.rock_collision.is_collision_region_ready(bounds)
		record_readiness("rocks",began)
	return ready

func record_readiness(label:String,began:int)->void:
	var elapsed:=Time.get_ticks_usec()-began
	readiness_profile[label]=int(readiness_profile.get(label,0))+elapsed
	readiness_profile[label+"_calls"]=int(readiness_profile.get(label+"_calls",0))+1

func sample_frame() -> void:
	if not recording:return
	var now:=Time.get_ticks_usec()
	if sample_count>=CAPACITY:
		overflow=true;return
	var i:=sample_count*COLUMNS.size()
	var point:Vector3=game.player.position
	travelled+=point.distance_to(previous);previous=point
	var invalid:bool=not playable() or game.session_menu.visible_ui() or game.player_hud.inventory_open or game.fly
	if invalid:invalid_play_frames+=1
	samples[i]=Engine.get_process_frames();samples[i+1]=now-start_stamp
	samples[i+2]=(now-stamp)/1000.0;samples[i+3]=stage_id
	samples[i+4]=point.x;samples[i+5]=point.y;samples[i+6]=point.z
	samples[i+7]=game.yaw;samples[i+8]=game.player.velocity.length()
	samples[i+9]=float(invalid);samples[i+10]=float(game.player.is_on_floor())
	samples[i+11]=(process_stamp-stamp)/1000.0
	samples[i+12]=(draw_stamp-process_stamp)/1000.0;samples[i+13]=(now-draw_stamp)/1000.0
	if diagnostic:
		samples[i+31]=(process_end_stamp-process_stamp)/1000.0
		samples[i+32]=(draw_stamp-process_end_stamp)/1000.0
		samples[i+33]=physics_us/1000.0;samples[i+34]=physics_steps
		samples[i+14]=RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid())
		samples[i+15]=RenderingServer.viewport_get_measured_render_time_cpu(root.get_viewport_rid())
		samples[i+16]=Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)*1000.0
		samples[i+17]=Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		samples[i+18]=Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
		samples[i+19]=Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_DRAW)
		samples[i+20]=Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SPECIALIZATION)
		samples[i+21]=game.terrain.backend.queued();samples[i+22]=stage_ms
		samples[i+23]=game.ground_cover.last_process_us/1000.0
		samples[i+24]=game.vegetation.renderer.stats.get("update_us",0)/1000.0
		samples[i+25]=float(game.zombies.update_phase_us.get("residency",0))/1000.0
		if native_probe!=null and OS.get_thread_caller_id()==OS.get_main_thread_id():
			var work:PackedInt64Array=native_probe.thread_work()
			samples[i+35]=cycles(prior_work,work_begin);samples[i+36]=cycles(work_begin,work_process_end)
			samples[i+37]=cycles(work_process_end,work_draw);samples[i+38]=cycles(work_draw,work)
			if work.size()==2 and prior_work.size()==2:
				if work[0]>=prior_work[0] and prior_work[0]>=0:samples[i+26]=work[0]-prior_work[0]
				if work[1]>=prior_work[1] and prior_work[1]>=0:samples[i+27]=(work[1]-prior_work[1])/1000.0
			prior_work=work
		# Bounded worst-frame detail; never runs in qualification mode. Native
		# batch uploads/retirement are separate from ground_cover.gd's own timer.
		var motion_profile:Dictionary=game.zombies.navigator.take_motion_profile()
		var native_readiness:Dictionary=game.structures._queries.take_readiness_profile()
		for label:String in native_readiness:native_readiness_totals[label]=float(native_readiness_totals.get(label,0.0))+float(native_readiness[label])
		for label:String in readiness_profile:readiness_totals[label]=int(readiness_totals.get(label,0))+int(readiness_profile[label])
		var population=game.zombies.population
		if population.work_frame==Engine.get_process_frames():
			var cost:int=int(population.work_profile.get("total",0))
			if population_frames.size()<16 or cost>population_frames.back().population_us:
				var pending_info:Dictionary={}
				if not population.pending.is_empty():
					pending_info={"id":population.pending.record.id,"stage":population.pending.zombie._configuration_stage,"initialization_us":population.pending.zombie.initialization_us.duplicate()}
				population_frames.append({"frame":samples[i],"frame_ms":samples[i+2],"population_us":cost,"work_us":population.work_profile.duplicate(),"pending":pending_info})
				population_frames.sort_custom(func(a,b):return a.population_us>b.population_us)
				if population_frames.size()>16:population_frames.pop_back()
		if detailed_frames.size()<24 or samples[i+2]>float(detailed_frames.back().frame_ms):
			var batches:Array=[]
			for batch in game.ground_cover.batches:batches.append(batch.render_frame_profile())
			var owners:Dictionary={}
			for pair in [["blocks",game.structures.blocks],["model_horizon",game.structures._model_horizon],["resident_lights",game.structures.resident_lights]]:
				if is_instance_valid(pair[1]) and pair[1].has_method("process_frame_profile"):owners[pair[0]]=pair[1].process_frame_profile()
			detailed_frames.append({"frame":samples[i],"frame_ms":samples[i+2],"stages_ms":frame_stages.duplicate(),"cover_batches":batches,"native_process":owners,"zombie_phases_us":game.zombies.update_phase_us.duplicate()})
			if callback_probe != null: detailed_frames.back()["physics_callbacks"] = callback_probe.snapshot(stamp)
			if process_probe != null: detailed_frames.back()["process_callbacks"] = process_probe.snapshot(stamp)
			detailed_frames.back()["corpse_work_us"] = game.corpse_loot.update_profile.duplicate()
			detailed_frames.back()["terrain_occlusion_us"] = game.terrain.occlusion.last_us
			detailed_frames.back()["motion_queries_us"] = motion_profile
			detailed_frames.back()["readiness_providers_us"] = readiness_profile.duplicate()
			detailed_frames.back()["native_readiness_us"] = native_readiness
			detailed_frames.back()["population_work_us"] = game.zombies.population.work_profile.duplicate() if game.zombies.population.work_frame==Engine.get_process_frames() else {}
			detailed_frames.sort_custom(func(a,b):return a.frame_ms>b.frame_ms)
			if detailed_frames.size()>24:detailed_frames.pop_back()
	samples[i+29]=Engine.max_fps;samples[i+30]=DisplayServer.window_get_vsync_mode()
	if render_trace!=null:
		var markers:Dictionary=render_trace.capture(RenderingServer.get_rendering_device()) if RenderingServer.is_on_render_thread() else {"available":false,"reason":"callback is not on render thread"}
		if not markers.get("available",false):render_marker_stats.unavailable+=1
		elif markers.get("repeated",false):render_marker_stats.repeated+=1
		else:
			render_marker_stats.captured+=1
			render_marker_stats.truncated+=int(markers.get("truncated",false))
			render_marker_stats.reversed+=int(markers.get("reversed",0))
			markers["observed_process_frame"]=samples[i]
			var gaps:Array=markers.get("largest_cpu_gaps",[])
			markers["largest_cpu_us"]=int(gaps[0].cpu_us) if not gaps.is_empty() else 0
			# Completion is delayed. Match the entire CPU marker interval against
			# recent draw intervals, including the row currently being recorded.
			# Retain long waits outside the markers as well as work between them.
			markers["retention_us"]=markers.largest_cpu_us
			for lookback in mini(sample_count+1,16):
				var offset:=(sample_count-lookback)*COLUMNS.size()
				var frame_end:=start_stamp+int(samples[offset+1])
				var draw_begin:=frame_end-int(round(samples[offset+13]*1000.0))
				if int(markers.begin_cpu_us)>=draw_begin and int(markers.end_cpu_us)<=frame_end:
					markers["matched_process_frame"]=samples[offset]
					markers["matched_draw_ms"]=samples[offset+13]
					markers["before_markers_ms"]=float(int(markers.begin_cpu_us)-draw_begin)/1000.0
					markers["after_markers_ms"]=float(frame_end-int(markers.end_cpu_us))/1000.0
					markers.retention_us=maxi(markers.retention_us,frame_end-draw_begin)
					break
			if markers.get("gpu_available",false):
				markers["gpu_span_ms"]=float(int(markers.end_gpu_ns)-int(markers.begin_gpu_ns))/1000000.0
				markers.retention_us=maxi(markers.retention_us,int(markers.gpu_span_ms*1000.0))
			if render_marker_frames.size()<96 or markers.retention_us>render_marker_frames.back().retention_us:
				render_marker_frames.append(markers)
				render_marker_frames.sort_custom(func(a,b):return a.retention_us>b.retention_us)
				if render_marker_frames.size()>96:render_marker_frames.pop_back()
	samples[i+28]=Time.get_ticks_usec()-now+boundary_probe_us
	stamp=now;stage_ms=0.0;frame_stages.clear();readiness_profile.clear();physics_us=0;physics_steps=0;boundary_probe_us=0;sample_count+=1

func frozen_render_control() -> void:
	# Explicit post-route counterfactual, not gameplay acceptance. Hold pose,
	# simulation and geometry while varying only the root's render scale.
	game.process_mode=Node.PROCESS_MODE_DISABLED;Engine.time_scale=0.0
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	for order in 2:
		for scale_value:float in ([1.0,0.5,0.5,1.0] if order==0 else [0.5,1.0,1.0,0.5]):
			root.scaling_3d_scale=scale_value
			for warm_frame in 48:await RenderingServer.frame_post_draw
			var gpu:=PackedFloat64Array();var wall:=PackedFloat64Array();var draws:=PackedFloat64Array();var primitives:=PackedFloat64Array()
			var prior:=Time.get_ticks_usec()
			for frame in 96:
				await RenderingServer.frame_post_draw
				var now:=Time.get_ticks_usec();wall.append((now-prior)/1000.0);prior=now
				gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()))
				draws.append(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
				primitives.append(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
			render_controls.append({"order":order,"scale":scale_value,"gpu_ms":gpu,"frame_ms":wall,"draw_calls":draws,"primitives":primitives})
	root.scaling_3d_scale=1.0;Engine.time_scale=1.0;game.process_mode=Node.PROCESS_MODE_INHERIT

func compare_readiness_queries()->void:
	# Replay real gameplay envelopes against one frozen current world. Every
	# mode runs synchronously, so no publication/retirement can interleave.
	# Blocks-only is an attribution control, never a movement authorization.
	game.process_mode=Node.PROCESS_MODE_DISABLED;Engine.time_scale=0.0
	var queries=game.structures._queries
	queries.set_readiness_profiling(false)
	var reference:Array[bool]=[]
	for bounds:AABB in readiness_queries:reference.append(queries.is_collision_region_ready_reference(game.structures.blocks,game.structures._all_model_list,bounds))
	var before:Dictionary=model_collision_totals()
	var windows:Array=[]
	var modes:Array[String]=["full","reuse_frame","blocks_only","instrumented","instrumented","blocks_only","reuse_frame","full","blocks_only","full","instrumented","reuse_frame","reuse_frame","instrumented","full","blocks_only"]
	for window in 48:
		var mode:String=modes[window%modes.size()]
		queries.set_readiness_profiling(mode=="instrumented")
		var query:Callable=queries.is_collision_region_ready_reference if mode=="full" else queries.is_collision_region_ready
		var models:Array=[] if mode=="blocks_only" else game.structures._all_model_list
		var mismatches:=0
		var work:PackedInt64Array=native_probe.thread_work()
		var began:=Time.get_ticks_usec()
		for repeat in 32:
			for index in readiness_queries.size():
				var answer:bool=query.call(game.structures.blocks,models,readiness_queries[index])
				if answer!=reference[index]:mismatches+=1
		var elapsed:=Time.get_ticks_usec()-began
		windows.append({"mode":mode,"queries":readiness_queries.size()*32,"us":elapsed,"thread_cycles":cycles(work,native_probe.thread_work()),"different_answers":mismatches})
		if mode!="blocks_only" and mismatches:failures.append("Readiness instrumentation changed an answer")
	queries.set_readiness_profiling(false)
	var unchanged:bool=before==model_collision_totals()
	if not unchanged:failures.append("Frozen readiness replay mutated collision state")
	readiness_comparison={"envelopes":readiness_queries.size(),"gameplay_queries_seen":readiness_sequence,"unchanged":unchanged,"windows":windows,"scope":"Alternating synchronous replay in one frozen final scene; historical gameplay envelopes, current collision state. Blocks-only bypass is diagnostic and never used by an actor. Includes GDScript dispatch equally in every mode; does not qualify gameplay cadence."}
	Engine.time_scale=1.0;game.process_mode=Node.PROCESS_MODE_INHERIT

func compare_occlusion_publication()->void:
	# Same scene and exact triangles throughout. Replace one resource at a time
	# to expose synchronous publication plus subsequent renderer work. No extra
	# occluder node is admitted; retained replacement geometry is <=128 KiB.
	var mode:int=game.process_mode;var speed:float=Engine.time_scale
	game.process_mode=Node.PROCESS_MODE_DISABLED;Engine.time_scale=0.0
	var selected:Dictionary={}
	for row:Dictionary in game.terrain.occlusion.entries.values():
		if is_instance_valid(row.occluder) and row.occluder.is_visible_in_tree() and int(row.bytes)>int(selected.get("bytes",0)):selected=row
	if selected.is_empty():
		failures.append("No live terrain occluder for publication control")
		Engine.time_scale=speed;game.process_mode=mode;return
	var node:OccluderInstance3D=selected.occluder
	var original:Occluder3D=node.occluder
	var vertices:PackedVector3Array=original.get_vertices();var indices:PackedInt32Array=original.get_indices()
	var windows:Array=[]
	for replace:bool in [false,true,true,false,true,false,false,true]:
		for warm in 32:await RenderingServer.frame_post_draw
		var prior:=Time.get_ticks_usec()
		var work:PackedInt64Array=native_probe.thread_work()
		var submitted:=prior
		if replace:
			var shape:=ArrayOccluder3D.new();shape.set_arrays(vertices,indices);node.occluder=shape
		var submission_us:=Time.get_ticks_usec()-submitted
		var frame_ms:=PackedFloat64Array();var frame_cycles:=PackedFloat64Array()
		for sample in 4:
			await RenderingServer.frame_post_draw
			var now:=Time.get_ticks_usec();var next_work:PackedInt64Array=native_probe.thread_work()
			frame_ms.append((now-prior)/1000.0);frame_cycles.append(cycles(work,next_work));prior=now;work=next_work
		windows.append({"replace":replace,"submission_us":submission_us,"frame_ms":frame_ms,"thread_cycles":frame_cycles})
	var identical:bool=node.occluder.get_vertices()==vertices and node.occluder.get_indices()==indices
	node.occluder=original
	if not identical:failures.append("Occlusion publication control changed geometry")
	occlusion_publication_result={"triangles":indices.size()/3,"bytes":int(selected.bytes),"identical":identical,"windows":windows,"scope":"Alternating one exact-geometry occluder-resource replacement and no-op in a frozen scene; first interval includes submission. This is diagnostic work, not gameplay or proof of an unavoidable engine limit."}
	Engine.time_scale=speed;game.process_mode=mode

func compare_pacing()->void:
	# Hold scene work constant while isolating the independent cap/sync policy.
	# Mode transitions and warm-up are outside each retained timing window.
	var mode:int=game.process_mode;var speed:float=Engine.time_scale
	var cap:int=Engine.max_fps;var sync:int=DisplayServer.window_get_vsync_mode()
	game.process_mode=Node.PROCESS_MODE_DISABLED;Engine.time_scale=0.0
	for pair:Array in [[60,1],[0,1],[60,0],[61,0],[0,0],[0,0],[61,0],[60,0],[0,1],[60,1]]:
		Engine.max_fps=int(pair[0]);DisplayServer.window_set_vsync_mode(int(pair[1]))
		for warm in 32:await RenderingServer.frame_post_draw
		var prior:=Time.get_ticks_usec();var work:PackedInt64Array=native_probe.thread_work()
		var frames:=PackedFloat64Array();var cpu_cycles:=PackedFloat64Array();var gpu:=PackedFloat64Array()
		for sample in 96:
			await RenderingServer.frame_post_draw
			var now:=Time.get_ticks_usec();var next_work:PackedInt64Array=native_probe.thread_work()
			frames.append((now-prior)/1000.0);cpu_cycles.append(cycles(work,next_work));prior=now;work=next_work
			gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()))
		pacing_controls.append({"cap":Engine.max_fps,"vsync":DisplayServer.window_get_vsync_mode(),"frame_ms":frames,"thread_cycles":cpu_cycles,"gpu_ms":gpu,"scope":"Same frozen scene; alternating cap/sync controls, including normal 60-cap VSync. Engine cadence, not physical presentation or gameplay qualification."})
	Engine.max_fps=cap;DisplayServer.window_set_vsync_mode(sync)
	Engine.time_scale=speed;game.process_mode=mode

func compare_mesh_cache() -> void:
	# Same rendered scene and identical isolated buffers/meshes. Only whether
	# Godot has a CPU copy differs. Never inspect individual baseline transforms:
	# that getter itself creates the CPU copy and would destroy this control.
	game.process_mode=Node.PROCESS_MODE_DISABLED;Engine.time_scale=0.0
	var original:MultiMesh
	for page in game.ground_cover.batches[2].get_children():
		if page is MultiMeshInstance3D and page.multimesh.instance_count>0:original=page.multimesh;break
	if original==null:failures.append("Mesh-cache control needs a real grass page");return
	var buffer:=original.buffer
	var meshes:Array[Mesh]=[original.mesh,original.mesh.duplicate()]
	var variants:Array[MultiMesh]=[]
	var integrity:Array=[]
	for cached in [false,true]:
		var multi:=MultiMesh.new();multi.transform_format=MultiMesh.TRANSFORM_3D
		multi.use_custom_data=original.use_custom_data;multi.use_colors=original.use_colors
		multi.mesh=meshes[0];multi.instance_count=original.instance_count
		multi.custom_aabb=original.custom_aabb
		if cached:multi.set_instance_transform(0,Transform3D.IDENTITY)
		multi.buffer=buffer;variants.append(multi)
		# get_buffer returns bytes without creating the per-instance CPU cache.
		integrity.append(multi.buffer==buffer)
	var windows:Array=[]
	for cached in [false,true,true,false,true,false,false,true]:
		var selected:MultiMesh=variants[1 if cached else 0]
		var elapsed:=PackedFloat64Array()
		for frame in 64:
			await process_frame
			var began:=Time.get_ticks_usec()
			selected.mesh=meshes[(frame+1)%2]
			elapsed.append((Time.get_ticks_usec()-began)/1000.0)
		windows.append({"cached":cached,"switch_ms":elapsed})
	for multi in variants:integrity.append(multi.buffer==buffer)
	var resident_bytes:=0
	for batch in game.ground_cover.batches:
		for page in batch.get_children():
			if page is MultiMeshInstance3D:resident_bytes+=page.multimesh.instance_count*(64 if page.multimesh.use_custom_data else 48)
	mesh_cache_result={"windows":windows,"byte_identity":integrity,"instances":original.instance_count,"buffer_bytes":buffer.size()*4,"all_cover_resident_buffer_bytes":resident_bytes,"scope":"Same background scene; two non-visible MultiMeshes with identical mesh data, bounds, buffers and instance counts. Cache enabled with one pre-upload transform write. Full-buffer getters outside timings do not create the CPU cache. Only mesh assignment is timed; no gameplay or GPU-time pass inferred."}
	if not integrity.all(func(value):return value):failures.append("Mesh cache changed instance bytes")
	Engine.time_scale=1.0;game.process_mode=Node.PROCESS_MODE_INHERIT

func measure(label:String,duration:float,turn_rate:float=0.0,activity:Callable=Callable()) -> void:
	stage_id=phases.size()
	var first:=sample_count
	var began:=Time.get_ticks_usec()
	var last:=began
	while Time.get_ticks_usec()-began<int(duration*1000000) and not overflow:
		game.app_focused=true
		var now:=Time.get_ticks_usec()
		game.yaw+=turn_rate*(now-last)/1000000.0;game.player.rotation.y=game.yaw;last=now
		if activity.is_valid(): activity.call()
		await RenderingServer.frame_post_draw
		if label=="look_around" and diagnostic:
			var draws:=Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
			if draws>survey_draws:survey_draws=draws;survey_view=game.camera.global_transform
	phases.append({"id":stage_id,"label":label,"first":first,"end":sample_count})

func model_collision_totals()->Dictionary:
	var result:Dictionary={}
	for collection:Node3D in game.structures._all_model_list:
		var state:Dictionary=collection.collision_stats()
		for field:String in ["body_builds","shape_builds","shape_reuses","selection_queries","selection_node_visits","resident_bodies","resident_shapes","geometry_variants"]:
			result[field]=int(result.get(field,0))+int(state.get(field,0))
	return result

func action_contact(target:Dictionary) -> void:
	var kind:String=target.get("kind","")
	action_contacts[kind]=int(action_contacts.get(kind,0))+1
	if target.get("kind","")=="terrain": mining_contacts+=1

func try_action_barrel() -> void:
	if action_barrel>0:return
	var before:PackedInt64Array=game.combat.barrels.get_ids()
	if game.combat.place_barrel():
		for identity:int in game.combat.barrels.get_ids():
			if not before.has(identity):action_barrel=identity;break

func fire_action_barrel() -> void:
	if action_barrel<=0 or not game.combat.barrels.get_ids().has(action_barrel):return
	game.camera.look_at(game.combat.barrel_position(action_barrel)+Vector3.UP*.5)
	game.combat.fire()

func compare_barrel_rendering() -> void:
	if barrel_view==Transform3D.IDENTITY:barrel_view=survey_view if survey_view!=Transform3D.IDENTITY else game.camera.global_transform
	# Post-route attribution only. Preserve every gameplay interval above;
	# vary one visible owner at a time in the same stationary scene here.
	var mode:int=game.process_mode;var speed:float=Engine.time_scale
	var view:Transform3D=game.camera.global_transform
	game.process_mode=Node.PROCESS_MODE_DISABLED;Engine.time_scale=0.0
	game.camera.global_transform=barrel_view
	# Horizon is a scheduler Node; its visual pages belong to model collections.
	for pair:Array in [["terrain",game.terrain],["structures",game.structures],["structure_blocks",game.structures.blocks],["models",game.structures._all_model_list],["resident_lights",game.structures.resident_lights],["ground_cover",game.ground_cover],["forest",game.vegetation],["water",game.lakes]]:
		var owners:Array=pair[1] if pair[1] is Array else [pair[1]]
		var nodes:Array[Node3D]=[];var shown:Array[bool]=[]
		for owner in owners:
			if owner is Node3D:nodes.append(owner);shown.append(owner.visible)
		for enabled:bool in [true,false,true]:
			for index in nodes.size():nodes[index].visible=shown[index] if enabled else false
			await capture_render_window(pair[0],enabled)
		for index in nodes.size():nodes[index].visible=shown[index]
	# Distinguish shadow submissions from the ordinary visible pass. This remains
	# an attribution control, never a gameplay or qualification setting.
	for pair:Array in [["terrain_shadows",game.terrain],["structure_shadows",game.structures]]:
		var geometry:Array=pair[1].find_children("*","GeometryInstance3D",true,false)
		var shadows:Array=[]
		for node:GeometryInstance3D in geometry:shadows.append(node.cast_shadow)
		for enabled:bool in [true,false,true]:
			for index in geometry.size():geometry[index].cast_shadow=shadows[index] if enabled else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			await capture_render_window(pair[0],enabled)
		for index in geometry.size():geometry[index].cast_shadow=shadows[index]
	for collection:Node3D in game.structures._all_model_list:
		var pages:=0;var surfaces:=0;var instances:=0;var mesh_path:=""
		for node:MultiMeshInstance3D in collection.find_children("*","MultiMeshInstance3D",true,false):
			if node.multimesh==null or node.multimesh.mesh==null:continue
			pages+=1;surfaces+=node.multimesh.mesh.get_surface_count();instances+=node.multimesh.instance_count;mesh_path=node.multimesh.mesh.resource_path
		barrel_model_inventory.append({"asset":collection.stats().asset_id,"pages":pages,"surfaces":surfaces,"instances":instances,"mesh":mesh_path})
	for warm in 8:await RenderingServer.frame_post_draw
	var picture:PackedByteArray=(await compare_terrain_occlusion()).save_jpg_to_buffer(.9)
	if picture.size()<=1024*1024:FileAccess.open(output.path_join("barrel_render_view.jpg"),FileAccess.WRITE).store_buffer(picture)
	game.camera.global_transform=view;Engine.time_scale=speed;game.process_mode=mode

func capture_render_window(label:String,enabled:bool)->void:
	for warm in 32:await RenderingServer.frame_post_draw
	var gpu:=PackedFloat64Array();var cpu:=PackedFloat64Array();var draws:=PackedFloat64Array();var primitives:=PackedFloat64Array();var wall:=PackedFloat64Array()
	var prior:=Time.get_ticks_usec()
	for frame in 64:
		await RenderingServer.frame_post_draw
		var now:=Time.get_ticks_usec();wall.append((now-prior)/1000.0);prior=now
		gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()))
		cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(root.get_viewport_rid()))
		draws.append(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		primitives.append(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	barrel_render_controls.append({"owner":label,"visible":enabled,"gpu_ms":gpu,"render_cpu_ms":cpu,"draw_calls":draws,"primitives":primitives,"frame_ms":wall})

func compare_terrain_occlusion()->Image:
	# Exact current terrain, bounded to 96 nearby meshes / 2 MiB. GPU mesh reads
	# happen only in this frozen diagnostic, outside every cost window.
	var candidates:Array=[];var eye:Vector3=game.camera.global_position
	for node:MeshInstance3D in game.terrain.find_children("*","MeshInstance3D",true,false):
		if not node.is_visible_in_tree() or node.mesh==null:continue
		var bounds:AABB=node.global_transform*node.get_aabb()
		var distance:float=eye.distance_squared_to(eye.clamp(bounds.position,bounds.end))
		if distance<=256.0*256.0:candidates.append([distance,node])
	candidates.sort_custom(func(a:Array,b:Array)->bool:return a[0]<b[0])
	var occluders:Array[OccluderInstance3D]=[];var bytes:=0;var triangles:=0
	var production:bool=not game.terrain.occlusion.entries.is_empty()
	if production:
		for row:Dictionary in game.terrain.occlusion.entries.values():
			if is_instance_valid(row.occluder):occluders.append(row.occluder);bytes+=int(row.bytes);triangles+=row.occluder.occluder.get_indices().size()/3
	for candidate:Array in candidates:
		if production:break
		if occluders.size()>=96:break
		var node:MeshInstance3D=candidate[1]
		if node.mesh.get_surface_count()!=1:continue
		var arrays:Array=node.mesh.surface_get_arrays(0)
		var vertices:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX];var indices:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
		var charge:int=vertices.size()*12+indices.size()*4
		if indices.is_empty() or charge>128*1024 or bytes+charge>2*1024*1024:continue
		var shape:=ArrayOccluder3D.new();shape.set_arrays(vertices,indices)
		var occluder:=OccluderInstance3D.new();occluder.occluder=shape;node.add_child(occluder);occluder.hide()
		occluders.append(occluder);bytes+=charge;triangles+=indices.size()/3
	var reference:Image;var candidate_image:Image
	var images:Array[Image]=[]
	for enabled:bool in [false,true,false,true]:
		for node:OccluderInstance3D in occluders:node.visible=enabled
		await capture_render_window("terrain_occlusion",enabled)
		images.append(root.get_texture().get_image())
	reference=images[0];candidate_image=images[1]
	var region:=Rect2i(0,200,1920,670)
	barrel_occlusion={"production":production,"nodes":occluders.size(),"bytes":bytes,"triangles":triangles,"viewport_enabled":root.use_occlusion_culling,"image_candidate":reference.get_region(region).compute_image_metrics(candidate_image.get_region(region),false),"image_repeat":reference.get_region(region).compute_image_metrics(images[2].get_region(region),false)}
	var jpeg:=reference.save_jpg_to_buffer(.72)
	if jpeg.size()<=512*1024:FileAccess.open(output.path_join("barrel_occlusion_reference.jpg"),FileAccess.WRITE).store_buffer(jpeg)
	for node:OccluderInstance3D in occluders:
		if production:node.show()
		else:node.free()
	return candidate_image

func measure_actions() -> void:
	# Continuous cadence includes equipment, aiming, interaction and recovery.
	# Inventory provisioning occurs before recording. No geometry inspections,
	# screenshots, teleports, scripted damage or direct detonations run here.
	game.world_attack.contact_effect.connect(action_contact)
	var revision:int=game.terrain.published_revision
	var sequence:int=game.world_attack.sequence
	# The nonactivating launcher can leave the OS window unfocused. Walking and
	# firearms already own synthetic input; melee additionally checks this
	# engine mouse mode on both swing admission and the real animation contact.
	Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	game.pitch=deg_to_rad(-60);game.camera.rotation.x=game.pitch
	if not game.player_hud.equip_item(1):failures.append("Pickaxe equip failed")
	await measure("mining",8.0,0.0,func():game.world_attack.attack())
	await measure("mining_recovery",2.0)
	game.world_attack.contact_effect.disconnect(action_contact)
	action_results["mining"]={"contacts":mining_contacts,"contact_kinds":action_contacts,"swings":game.world_attack.sequence-sequence,"mouse_mode":Input.mouse_mode,"published":game.terrain.published_revision>revision,"settled":not game.terrain.pending_edit,"rejection":game.world_attack.rejection_reason}
	if mining_contacts==0 or not action_results.mining.published or not action_results.mining.settled:failures.append("Mining action did not complete")
	# Turn away from the newly dug ground and place through normal paid input.
	game.yaw+=PI;game.player.rotation.y=game.yaw
	game.pitch=deg_to_rad(-32);game.camera.rotation.x=game.pitch
	var equipped:=Time.get_ticks_usec()
	if not game.player_hud.equip_item(222):failures.append("Barrel equip failed")
	action_results["barrel_equip_us"]=Time.get_ticks_usec()-equipped
	await measure("barrel_placement",2.0,0.0,try_action_barrel)
	# Retreat sideways, avoiding the hole just dug behind the player.
	key(KEY_A,true);await measure("barrel_retreat",3.0);key(KEY_A,false)
	var distance:float=game.player.global_position.distance_to(game.combat.barrel_position(action_barrel)) if action_barrel>0 else 0.0
	action_results["barrel_distance_m"]=distance
	barrel_view=game.camera.global_transform
	var shots:int=game.combat.shots;var explosions:int=game.combat.explosions
	equipped=Time.get_ticks_usec()
	if not game.player_hud.equip_item(9):failures.append("Handgun equip failed")
	action_results["handgun_equip_us"]=Time.get_ticks_usec()-equipped
	action_results["handgun_setup_us"]=game.tool_view.human.last_equip_stages.duplicate()
	if distance<9.0:failures.append("Physical retreat blocked before barrel firing")
	await measure("barrel_fire",6.0,0.0,fire_action_barrel if distance>=9.0 else Callable())
	await measure("explosion_recovery",4.0)
	action_results["explosion"]={"placed":action_barrel>0,"shots":game.combat.shots-shots,"explosions":game.combat.explosions-explosions,"settled":not game.terrain.pending_edit}
	if action_barrel<=0 or action_results.explosion.shots<2 or action_results.explosion.explosions<1 or not action_results.explosion.settled:failures.append("Barrel action did not complete")

func fail_setup(reason:String) -> void:
	failures.append(reason);setup_failed=true
	await finish_lab()

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--check-evidence-dir="):output=arg.trim_prefix("--check-evidence-dir=")
		if arg.begins_with("--gameplay-source-slot="):slot=arg.trim_prefix("--gameplay-source-slot=")
		if arg.begins_with("--lab-seconds="):seconds=float(arg.trim_prefix("--lab-seconds="))
		if arg.begins_with("--lab-pacing="):pacing=arg.trim_prefix("--lab-pacing=")
		if arg.begins_with("--lab-start="):route_start=arg.trim_prefix("--lab-start=")
		if arg=="--lab-look-around":look_around=true
		if arg=="--lab-building-front":building_front=true
		if arg=="--lab-respawn-before-route":respawn_before_route=true
		if arg=="--lab-diagnostic":diagnostic=true
		if arg=="--lab-render-control":render_control=true
		if arg=="--lab-mesh-cache-control":mesh_cache_control=true
		if arg=="--lab-callback-profile":callback_profile=true
		if arg=="--lab-readiness-detail":readiness_detail=true
		if arg=="--lab-readiness-control":readiness_control=true
		if arg=="--lab-occlusion-publication-control":occlusion_publication_control=true
		if arg=="--lab-pacing-control":pacing_control=true
		if arg=="--lab-render-stages":render_trace=preload("res://addons/world_runtime/render_trace.gd").new()
		if arg=="--lab-actions":actions=true
		if arg=="--lab-barrel-render-control":barrel_render_control=true
	if "--lab-callback-self-test" in OS.get_cmdline_user_args():await check_callback_probe();return
	if callback_profile and not diagnostic:push_error("Callback profiling requires diagnostic mode");quit(1);return
	if (readiness_detail or readiness_control) and not diagnostic:push_error("Readiness profiling requires diagnostic mode");quit(1);return
	if occlusion_publication_control and not diagnostic:push_error("Occlusion publication control requires diagnostic mode");quit(1);return
	if pacing_control and not diagnostic:push_error("Pacing control requires diagnostic mode");quit(1);return
	if render_trace!=null and not diagnostic:push_error("Renderer markers require diagnostic mode");quit(1);return
	if building_front and not route_start in ["flats","cathedral","tower"]:push_error("Building-front route requires a building landmark");quit(1);return
	if barrel_render_control and not diagnostic:push_error("Scene rendering control requires diagnostic mode");quit(1);return
	if output.is_empty() or not slot.is_valid_identifier() or seconds<30 or seconds>120 or not pacing in ["uncapped","cap61","gameplay"]:
		push_error("Use admitted walking lab with 30..120 seconds and uncapped/cap61/gameplay pacing");quit(1);return
	source_file="user://worlds/"+slot+".trw"
	if not FileAccess.file_exists(source_file):await fail_setup("Source save unavailable");return
	source_hash=FileAccess.get_sha256(source_file)
	samples.resize(CAPACITY*COLUMNS.size());samples.fill(-1.0)
	preload("res://addons/world_runtime/session_options.gd").set_arguments(PackedStringArray(["--world-slot="+slot,"--snapshot-readonly","--temporary","--no-derived-cache","--ground-cover","--gameplay-construction","--actors","--vehicle-fleet"]),true)
	game=WalkingWorld.new();game.name="TerraForest";game.temporary_world=true;game.max_fps=60;game.background_fps=60;root.add_child(game)
	if not await ready_within(func():return not game.loading_active and not game.needs_floor_spawn,90):await fail_setup("Source world load timeout");return
	game.session_menu.set_open(true)
	if not await ready_within(playable,90):await fail_setup("Arrival timeout");return
	if respawn_before_route:
		# Explicit alternative fixture: retain the original low-health failure,
		# then exercise normal defeat/respawn before this separately labelled run.
		# No health assignment, invulnerability or altered damage during timing.
		observe_preparation("before_ordinary_respawn")
		game.session_menu.set_open(false);game.app_focused=true
		game.player_life.damage(float(game.player_life.state.snapshot().health)+1.0)
		if not game.player_life.dead:await fail_setup("Ordinary respawn setup rejected defeat");return
		if not await ready_within(playable,90):await fail_setup("Ordinary respawn setup timeout");return
		game.session_menu.set_open(true)
		observe_preparation("after_ordinary_respawn")
	if route_start=="outdoor":game.teleport(Vector3(1740,0,1700))
	elif route_start=="trader":
		if not game.trader.anchor.is_finite():await fail_setup("Saved world has no trader");return
		game.teleport(game.trader.anchor+Vector3(0,0,16))
	elif route_start in ["flats","cathedral","tower"]:
		var plan:Dictionary=game.generated_region.store.get_plan()
		var wanted:int={"flats":3000,"cathedral":3001,"tower":3002}[route_start]
		for place:Dictionary in plan.get("places",[]):
			if int(place.id)==wanted:route_landmark=place.duplicate();break
		if route_landmark.is_empty():await fail_setup("Latest save lacks requested building landmark: "+route_start);return
		# Start on the nearest published street, outside the building's envelope.
		# This one setup teleport is untimed; all subsequent movement is physical.
		var entrance:Vector3=route_landmark.position;var arrival:=entrance;var nearest:=80.0*80.0
		for road:Dictionary in plan.get("roads",[]):
			var point:=Geometry3D.get_closest_point_to_segment(entrance,road.a,road.b)
			var distance:=entrance.distance_squared_to(point)
			if distance<nearest:nearest=distance;arrival=point
		route_landmark["street_start"]=str(arrival)
		game.teleport(arrival+Vector3.UP)
	elif route_start!="saved":await fail_setup("Unknown route start");return
	if not await ready_within(playable,90):await fail_setup("Outdoor destination timeout");return
	if not await ready_within(func():return game.ecosystem.coverage_status().ready,45):await fail_setup("Forest coverage timeout");return
	if game.session_menu.developer:game.session_menu.toggle_developer()
	game._clear_motion();game.fly=false;game.pitch=deg_to_rad(-12.0);game.camera.rotation.x=game.pitch
	await ready_within(func():return false,6)
	game.yaw=approach_heading();game.player.rotation.y=game.yaw
	if building_front:
		var facing:Vector3=route_landmark.position-game.player.position
		game.yaw=atan2(-facing.x,-facing.z);game.player.rotation.y=game.yaw
		game.pitch=0.0;game.camera.rotation.x=0.0
	observe_preparation("settled_outdoor_route")
	if not playable() or not game.player.is_on_floor():await fail_setup("Invalid or ungrounded starting pose");return
	if actions:
		var inventory=game.player_hud.inventory
		if not inventory.grant_items(PackedInt64Array([222,1,9,1,228,12]),inventory.snapshot().revision).ok:await fail_setup("Action supplies do not fit inventory");return
		game.combat.action_input_owned=func()->bool:return true
		game.object_placement.action_input_owned=func()->bool:return true
	var restore:Callable=root.get_node("WorldSession")._restore_presentation.call_deferred
	if root.focus_entered.is_connected(restore):root.focus_entered.disconnect(restore)
	game.max_fps=0 if pacing=="uncapped" else (60 if pacing=="gameplay" else 61);game.background_fps=game.max_fps;Engine.max_fps=game.max_fps
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if pacing=="gameplay" else DisplayServer.VSYNC_DISABLED)
	if diagnostic:
		RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
		game.ground_cover.profiling_enabled=true;game.vegetation.renderer.profiling_enabled=true;game.zombies.profiling_enabled=true
		game.zombies.population.profiling_enabled=true
		game.zombies.readiness=profiled_collision_ready
		game.structures._queries.set_readiness_profiling(readiness_detail)
		game.terrain.stage_measured.connect(mark_stage)
		if ClassDB.class_exists("NativeResourceUsage"):native_probe=ClassDB.instantiate("NativeResourceUsage")
		game.structures.blocks.set_process_profiling_enabled(true)
		observer=BoundaryObserver.new();observer.lab=self;observer.process_priority=1000000;observer.process_physics_priority=1000000;root.add_child(observer)
		physics_frame.connect(mark_physics)
		if callback_profile:
			callback_probe=PhysicsProbe.new();root.add_child(callback_probe);callback_probe.attach(game)
			process_probe=PhysicsProbe.new();process_probe.idle=true;root.add_child(process_probe);process_probe.attach(game)
	presentation=preload("res://addons/presentation/fullscreen_policy.gd").measurement(root)
	presentation["refresh_hz"]=DisplayServer.screen_get_refresh_rate()
	presentation["renderer"]=RenderingServer.get_current_rendering_method()
	presentation["adapter"]=RenderingServer.get_video_adapter_name()
	presentation["engine"]=Engine.get_version_info()
	presentation["debug_build"]=OS.is_debug_build()
	presentation["editor_feature"]=OS.has_feature("editor")
	presentation["isolated_desktop"]=OS.get_cmdline_user_args().has("--isolated-render")
	presentation["scope"]="Engine post-draw cadence, not physical display presentation. Desktop isolation is recorded separately."
	process_frame.connect(mark_process);RenderingServer.frame_pre_draw.connect(mark_draw);RenderingServer.frame_post_draw.connect(sample_frame)
	physics_frame.connect(physics_tick)
	if OS.get_cmdline_user_args().has("--lab-stack-sample"):
		FileAccess.open(output.path_join("stack_request.json"),FileAccess.WRITE).store_string(JSON.stringify({"pid":OS.get_process_id()}))
		var wait_started:=Time.get_ticks_msec()
		while not FileAccess.file_exists(output.path_join("stack_ready.json")) and Time.get_ticks_msec()-wait_started<15000:
			await process_frame
		if not FileAccess.file_exists(output.path_join("stack_ready.json")):
			failures.append("Owned stack sampler did not become ready");await finish_lab();return
		var ticks_before:=Time.get_ticks_usec()
		var unix_us:=int(Time.get_unix_time_from_system()*1000000.0)
		var ticks_after:=Time.get_ticks_usec()
		FileAccess.open(output.path_join("stack_start.json"),FileAccess.WRITE).store_string(JSON.stringify({"ticks_before":ticks_before,"unix_us":unix_us,"ticks_after":ticks_after,"pid":OS.get_process_id()}))
	game.session_menu.set_open(false)
	collision_start=model_collision_totals()
	# One untimed frame establishes the boundary; every subsequent interval counts.
	await RenderingServer.frame_post_draw
	previous=game.player.position;capture_start=previous;stamp=Time.get_ticks_usec();start_stamp=stamp;stage_ms=0.0
	# Observers also ran in the untimed boundary frame; none of that work belongs
	# to the first recorded interval.
	physics_us=0;physics_steps=0;boundary_probe_us=0;frame_stages.clear()
	if diagnostic:
		game.zombies.navigator.take_motion_profile()
		readiness_profile.clear();readiness_totals.clear()
		game.structures._queries.set_readiness_profiling(readiness_detail);native_readiness_totals.clear()
		prior_work=sample_work();boundary_probe_us=0
	recording=true
	if building_front:
		# Normal physical strafing along the street, then retreat. Keep the
		# initial building-facing camera instead of departing with our back to it.
		key(KEY_D,true);await measure("building_strafe_right",seconds*14.0/30.0)
		key(KEY_D,false);key(KEY_A,true);await measure("building_strafe_left",seconds*10.0/30.0)
		key(KEY_A,false);key(KEY_S,true);await measure("building_retreat",seconds*6.0/30.0)
		key(KEY_S,false)
	else:
		key(KEY_W,true);await measure("walk",seconds*14.0/30.0)
		await measure("walk_turn",seconds*10.0/30.0,-0.10)
		key(KEY_W,false);key(KEY_D,true);await measure("strafe",seconds*6.0/30.0)
		key(KEY_D,false)
	if look_around:await measure("look_around",8.0,TAU/8.0)
	if actions:await measure_actions()
	recording=false
	if OS.get_cmdline_user_args().has("--lab-stack-sample"):
		FileAccess.open(output.path_join("stack_stop.json"),FileAccess.WRITE).store_string("{\"reason\":\"route finished\"}")
		game.session_menu.set_open(true)
		var decoding_started:=Time.get_ticks_msec()
		while not FileAccess.file_exists(output.path_join("stack_done.json")) and Time.get_ticks_msec()-decoding_started<120000:
			await process_frame
		if not FileAccess.file_exists(output.path_join("stack_done.json")):failures.append("Stack decoding did not finish")
	if diagnostic:
		native_readiness_models=game.structures._queries.readiness_model_profile()
		game.structures._queries.set_readiness_profiling(false)
		game.zombies.readiness=game._actor_collision_ready
	if physics_frame.is_connected(physics_tick):physics_frame.disconnect(physics_tick)
	if readiness_control:compare_readiness_queries()
	if occlusion_publication_control:await compare_occlusion_publication()
	if pacing_control:await compare_pacing()
	if render_control:await frozen_render_control()
	if mesh_cache_control:await compare_mesh_cache()
	if barrel_render_control:await compare_barrel_rendering()
	await finish_lab()

func finish_lab() -> void:
	recording=false
	if OS.get_cmdline_user_args().has("--lab-stack-sample") and not FileAccess.file_exists(output.path_join("stack_stop.json")):
		FileAccess.open(output.path_join("stack_stop.json"),FileAccess.WRITE).store_string("{\"reason\":\"lab finished\"}")
	if physics_frame.is_connected(physics_tick):physics_frame.disconnect(physics_tick)
	if physics_frame.is_connected(mark_physics):physics_frame.disconnect(mark_physics)
	if process_frame.is_connected(mark_process):process_frame.disconnect(mark_process)
	if RenderingServer.frame_pre_draw.is_connected(mark_draw):RenderingServer.frame_pre_draw.disconnect(mark_draw)
	if RenderingServer.frame_post_draw.is_connected(sample_frame):RenderingServer.frame_post_draw.disconnect(sample_frame)
	if is_instance_valid(observer):observer.free()
	if callback_probe != null:callback_probe.detach();callback_probe.free();callback_probe=null
	if process_probe != null:process_probe.detach();process_probe.free();process_probe=null
	if not source_hash.is_empty() and FileAccess.get_sha256(source_file)!=source_hash:failures.append("Canonical save changed")
	if overflow:failures.append("Recorder capacity exceeded; run invalid")
	if invalid_play_frames>0:failures.append("Route entered invalid gameplay state")
	if not setup_failed and travelled<40.0:failures.append("Insufficient physical traversal")
	samples.resize(sample_count*COLUMNS.size())
	var raw:=samples.to_byte_array()
	var digest:=HashingContext.new();digest.start(HashingContext.HASH_SHA256);digest.update(raw)
	var raw_hash:=digest.finish().hex_encode()
	var compressed:=raw.compress(FileAccess.COMPRESSION_DEFLATE)
	if compressed.size()>1536*1024:push_error("Evidence exceeds admitted binary bound");quit(1);return
	FileAccess.open(output.path_join("walking.frames.zlib"),FileAccess.WRITE).store_buffer(compressed)
	var result:Dictionary={"schema":1,"columns":COLUMNS,"dtype":"little-endian float64","frames":sample_count,"raw_bytes":raw.size(),"sha256":raw_hash,"diagnostic":diagnostic or OS.get_cmdline_user_args().has("--lab-stack-sample"),"pacing":pacing,"requested_seconds":seconds,"slot":slot,"save_sha256":source_hash,"failures":failures,"overflow":overflow,"travelled_m":travelled,"start":str(capture_start),"end":str(previous),"physics_frames":physics_frames,"grounded_frames":grounded_frames,"invalid_play_frames":invalid_play_frames,"phases":phases,"preparation":preparation,"presentation":presentation,"route":"Saved pose or one untimed setup teleport to the selected destination; normal pause while settling; choose clear departure; W walk, W turn, D strafe; no teleport, actor/collision/streaming suppression during measurement.","budget_ms":1000.0/61.0,"critical_ms":1000.0/60.0,"headroom_ms":0.8*1000.0/61.0,"notes":"Missing diagnostic counters are -1; delayed GPU/render values are not matched to the current frame. Thread CPU time is coarse. Phase wall times overlap subsystem timings; never sum them. All walking frames retained; no outlier removal."}
	result["external_stack_sampling"]=OS.get_cmdline_user_args().has("--lab-stack-sample")
	result["worst_frame_details"]=detailed_frames
	result["population_worst_frames"]=population_frames
	var admissions:Array=game.zombies.population.admission_trace
	result["population_admissions"]=admissions.slice(maxi(0,admissions.size()-32))
	result["actions_requested"]=actions
	result["actions"]=action_results
	result["barrel_render_controls"]=barrel_render_controls
	result["barrel_model_inventory"]=barrel_model_inventory
	result["barrel_occlusion"]=barrel_occlusion
	result["terrain_occlusion"]={"nodes":game.terrain.occlusion.entries.size(),"bytes":game.terrain.occlusion.bytes,"uploads":game.terrain.occlusion.uploads,"last_us":game.terrain.occlusion.last_us,"max_us":game.terrain.occlusion.max_us}
	result["landmark"]=route_landmark
	result["model_collision"]={"before":collision_start,"after":model_collision_totals()}
	result["readiness_providers_us"]=readiness_totals
	result["native_readiness_us"]=native_readiness_totals
	result["native_readiness_models"]=native_readiness_models
	result["readiness_detail"]=readiness_detail
	result["readiness_comparison"]=readiness_comparison
	result["occlusion_publication_control"]=occlusion_publication_result
	result["pacing_controls"]=pacing_controls
	result["start_ticks_us"]=start_stamp
	result["render_marker_frames"]=render_marker_frames
	result["render_marker_stats"]=render_marker_stats
	result["render_profile_stdout_suppressed"]=OS.get_cmdline_user_args().has("--lab-quiet-profile")
	result["render_marker_scope"]="Completed-device CPU/GPU marker gaps. CPU bounds match absolute recorded draw intervals, never the observing frame; GPU clock is independent. At most 96 device frames ranked by matched draw, CPU gap or optional GPU span; eight gaps each. Diagnostic profiling changes overhead."
	result["respawn_before_route"]=respawn_before_route
	result["survey"]={"draw_calls":survey_draws,"view":str(survey_view),"scope":"Ordinary full turn; optional frozen controls use the highest observed draw-count angle. Draw counts are delayed by the engine; this is a framing choice, not matched-frame GPU attribution."}
	if actions:result["requested_seconds"]=seconds+25.0
	result["route_start"]=route_start
	result["building_front"]=building_front
	result["route"]="Start at %s; normal pause while settling; choose clear departure; W walk, W turn, D strafe; no teleport, actor/collision/streaming suppression during measurement."%route_start
	if building_front:result["route"]="Start on the landmark street facing the building; D then A strafe, S retreat; no teleport, actor/collision/streaming suppression during measurement."
	result["post_route_render_control"]=render_controls
	result["mesh_cache_control"]=mesh_cache_result
	FileAccess.open(output.path_join("walking.json"),FileAccess.WRITE).store_string(JSON.stringify(result,"\t"))
	if is_instance_valid(game):game.shutdown_requested=true;await game.terrain.shutdown_after_edits();game.free();await process_frame
	# Quiet engine profiling keeps errors on stderr. Preserve the completion
	# marker there too; all preparation and measured frames remain in the JSON.
	if OS.get_cmdline_user_args().has("--lab-quiet-profile"):
		printerr("WALKING_LAB_COMPLETE frames=",sample_count," validity_failures=",failures.size())
	else:print("WALKING_LAB_COMPLETE frames=",sample_count," validity_failures=",failures.size())
	quit(0 if failures.is_empty() else 1)
