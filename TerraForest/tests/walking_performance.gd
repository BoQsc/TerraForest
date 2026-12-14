# SPDX-License-Identifier: 0BSD
extends "res://tests/vegetation_gameplay.gd"
# Reuse the human-checked source-world setup/input helpers, not its expensive
# capture/inspection loop. No runtime quality settings or population are reduced.
const COLUMNS := ["frame", "end_us", "frame_ms", "phase", "x", "y", "z", "yaw", "speed", "invalid", "grounded", "before_process_ms", "process_to_draw_ms", "draw_ms", "gpu_delayed_ms", "render_cpu_delayed_ms", "physics_monitor_ms", "draw_calls", "primitives", "pipeline_draw", "pipeline_specialization", "terrain_queued", "recorded_stage_sum_ms", "cover_ms", "forest_ms", "zombies_residency_ms", "thread_cycles", "thread_cpu_coarse_ms", "recorder_us", "cap", "vsync", "process_callbacks_ms", "after_process_ms", "physics_callbacks_ms", "physics_steps", "before_process_cycles", "process_cycles", "after_process_cycles", "draw_cycles"]
const CAPACITY := 24000
var samples := PackedFloat64Array()
var sample_count := 0
var recording := false
var cover_stats := {}
var cover_check := false

func check_cover_owners(point: Vector3) -> void:
	var cover = game.ground_cover
	var center := Vector2i(floori(point.x / 32), floori(point.z / 32))
	cover_stats.samples += 1
	cover_stats.peak_resident = maxi(cover_stats.peak_resident, cover.resident.size())
	for key: Vector2i in cover._wanted:
		if cover.owner_available(key): continue
		cover_stats.missing += 1
		if absi(center.x - key.x) <= 2 and absi(center.y - key.y) <= 2:
			cover_stats.near += 1
var diagnostic := false
var actor_body_profile:=false
var pacing := "uncapped"
var seconds := 30.0
var route_start := "outdoor"
var building_front:=false
var sprint_jump:=false
var jump_at_us:=0
var jump_down:=false
var jump_presses:=0
var route_landmark:Dictionary={}
var look_around:=false
var settlement_turn:=false
var turn_sweeps:=false
var turn_markers:Array=[]
var turn_first:=-1
var turn_overflow:=0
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
var requested_occlusion:=false
var occlusion_mismatch_frame:=-1
var pacing_control:=false
var pacing_controls:Array=[]
var canopy_node:Node
var canopy_count:=-1
var canopy_overflow:=0
var canopy_changes:Array=[]
var canopy_windows:Array=[]
var canopy_views:Array=[]
var render_trace:RefCounted
var render_marker_frames:Array=[]
var late_render_markers:Array=[]
var late_render_overflow:=0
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
var model_cache_result:Dictionary={}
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
var material_cluster_route_stats:Dictionary={}
var material_cluster_start_stats:Dictionary={}
var readiness_start_stats:Dictionary={}
var focus_events:Array=[]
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
	if actor_body_profile and is_instance_valid(game):
		for body in game.zombies.residents:
			if is_instance_valid(body):body.physics_profiling_enabled=true

func mark_process() -> void:
	process_stamp=Time.get_ticks_usec()
	if diagnostic:work_begin=sample_work()

func mark_draw() -> void:
	draw_stamp=Time.get_ticks_usec()
	if diagnostic:work_draw=sample_work()
	if recording and canopy_node!=null and canopy_node.rebuilds!=canopy_count:
		canopy_count=canopy_node.rebuilds
		if canopy_changes.size()<256:
			canopy_changes.append([sample_count,canopy_count,canopy_node.origin.x,canopy_node.origin.z])
		else:canopy_overflow+=1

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
	if not ready:return false
	began=Time.get_ticks_usec();ready=game.lakes.is_collision_region_ready(bounds)
	record_readiness("water",began)
	return ready

func record_readiness(label:String,began:int)->void:
	var elapsed:=Time.get_ticks_usec()-began
	readiness_profile[label]=int(readiness_profile.get(label,0))+elapsed
	readiness_profile[label+"_calls"]=int(readiness_profile.get(label+"_calls",0))+1

var _model_change_frame:=-1
var _model_changes:Array[String]=[]
var _model_change_peaks:Dictionary={}
var terrain_work:Dictionary={}
var refill_jobs:=0

func count_refills(stage:String,_ms:float)->void:
	if stage=="LOD refill":refill_jobs+=game.terrain.in_flight.size()

func terrain_progress()->Dictionary:
	var stream=game.terrain
	return {"built":stream.worker_builds,"refills":refill_jobs,"interest":stream.navigation_interest.size(),"wanted":stream.requested_keys.size(),"pieces":stream.collision_pieces_built+stream.collision_pieces_reused,
		"tiles":stream.tiles.size(),"active":stream.active_leaves.size(),"queued":stream.staging.size(),
		"paused":stream.paused_preparations.size(),"preparing":not stream.preparation.is_empty()}

func sample_terrain_work(frame_ms:float)->void:
	var queue:int=game.terrain.staging.size()
	terrain_work.max_queued=maxi(terrain_work.max_queued,queue)
	var staging:float=frame_stages.get("staging frame",0.0)
	if staging<=0.0:return
	# Split by actual simulation work. A lower total with a growing queue
	# would be deferred work, not a reduction in cost.
	var split:Dictionary=terrain_work.steps[mini(physics_steps,2)]
	split.frames+=1
	split.staging_ms+=staging
	split.attach_ms+=float(frame_stages.get("collision node attach",0.0))
	if staging>=1.0:
		split.heavy+=1
		if frame_ms>1000.0/61.0:split.late_heavy+=1

func _model_changed(asset:String)->void:
	var frame:=Engine.get_process_frames()
	if frame!=_model_change_frame:
		_model_change_frame=frame
		_model_changes.clear()
	if _model_changes.size()<8:_model_changes.append(asset)

func record_turn_markers(frame:int,markers:Dictionary)->void:
	# Only read already completed timestamps, after matching their host
	# interval. The split marker precedes more than just worker completion.
	if turn_markers.size()>=8192:
		turn_overflow+=1
		return
	var device:=RenderingServer.get_rendering_device()
	var split:=-1
	var split_gap:=-1
	var light_count:=0
	var light_start:=-1
	var light_us:=0
	var first_light:=false
	for i in markers.marker_count:
		var name:=device.get_captured_timestamp_name(i)
		if split>=0 and split_gap<0:
			split_gap=device.get_captured_timestamp_cpu_time(i)-split
			first_light=name.begins_with("> Render Light3D ")
		if name=="Cull DirectionalLight3D, Split 3":
			split=device.get_captured_timestamp_cpu_time(i)
		elif name.begins_with("> Render Light3D "):
			light_count+=1
			light_start=device.get_captured_timestamp_cpu_time(i)
		elif name.begins_with("< Render Light3D ") and light_start>=0:
			light_us+=device.get_captured_timestamp_cpu_time(i)-light_start
			light_start=-1
	turn_markers.append([frame,markers.device_frame,split_gap,first_light,light_count,light_us,
		markers.begin_cpu_us,markers.end_cpu_us,markers.end_gpu_ns-markers.begin_gpu_ns])

func sample_frame() -> void:
	if not recording:return
	var now:=Time.get_ticks_usec()
	if sample_count>=CAPACITY:
		overflow=true;return
	if occlusion_mismatch_frame<0 and root.use_occlusion_culling!=requested_occlusion:
		occlusion_mismatch_frame=sample_count
	var i:=sample_count*COLUMNS.size()
	var point:Vector3=game.player.position
	if cover_check and sample_count % 8 == 0: check_cover_owners(point)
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
		sample_terrain_work(samples[i+2])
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
		# Keep fast admissions visible after they leave the slowest frames.
		# The duration is for the whole scheduler pass, possibly several assets.
		if _model_change_frame==int(samples[i]) and is_instance_valid(game.model_paging):
			var paging_us:int=game.model_paging.last_process_us
			for asset:String in _model_changes:
				if _model_change_peaks.size()>=64 and not _model_change_peaks.has(asset):continue
				if paging_us>int(_model_change_peaks.get(asset,{}).get("process_us",-1)):
					_model_change_peaks[asset]={"frame":int(samples[i]),"process_us":paging_us,"step_us":int(game.model_paging.last_state.get("step_usec",-1)),"frame_ms":samples[i+2]}
		if detailed_frames.size()<24 or samples[i+2]>float(detailed_frames.back().frame_ms):
			var batches:Array=[]
			for batch in game.ground_cover.batches:batches.append(batch.render_frame_profile())
			var owners:Dictionary={}
			for pair in [["blocks",game.structures.blocks],["model_horizon",game.structures._model_horizon],["resident_lights",game.structures.resident_lights]]:
				if is_instance_valid(pair[1]) and pair[1].has_method("process_frame_profile"):owners[pair[0]]=pair[1].process_frame_profile()
			# Retain the scheduler's existing counters on slow diagnostic frames.
			# Reading these after the step avoids extra calls inside its time budget.
			if is_instance_valid(game.model_paging):
				var paging:Dictionary=game.model_paging.last_state.duplicate()
				paging["process_us"]=game.model_paging.last_process_us
				if _model_change_frame==int(samples[i]):paging["changed_assets"]=_model_changes.duplicate()
				owners["model_paging"]=paging
			detailed_frames.append({"frame":samples[i],"frame_ms":samples[i+2],"stages_ms":frame_stages.duplicate(),"cover_batches":batches,"native_process":owners,"zombie_phases_us":game.zombies.update_phase_us.duplicate()})
			if callback_probe != null: detailed_frames.back()["physics_callbacks"] = callback_probe.snapshot(stamp)
			if process_probe != null: detailed_frames.back()["process_callbacks"] = process_probe.snapshot(stamp)
			detailed_frames.back()["corpse_work_us"] = game.corpse_loot.update_profile.duplicate()
			detailed_frames.back()["terrain_occlusion_us"] = game.terrain.occlusion.last_us
			detailed_frames.back()["motion_queries_us"] = motion_profile
			if actor_body_profile:
				var work:Array=[]
				for body in game.zombies.residents:
					if not is_instance_valid(body):continue
					work.append({"id":body.get_instance_id(),"state":body.state,"alive":body.alive,"frame":body._physics_profile_frame,"work_us":body.physics_work_us.duplicate() if body._physics_profile_frame==Engine.get_process_frames() else {}})
				detailed_frames.back()["actor_body_work"]=work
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
					if turn_first>=0 and offset>=turn_first*COLUMNS.size() and markers.get("gpu_available",false) and not markers.gpu_reversed and not markers.reversed and not markers.truncated:
						record_turn_markers(int(samples[offset]),markers)
					# A long physics step can miss the deadline with a short draw.
					# Keep these matches independently of the 96 largest draw samples.
					if samples[offset+2]>1000.0/61.0 and markers.get("gpu_available",false) and not markers.get("gpu_reversed",0) and not markers.get("reversed",0) and not markers.get("truncated",false):
						# Bound the late index inside the existing renderer trace
						# reservation, even when the last turn is the heaviest phase.
						if late_render_markers.size()<4096:
							var gap:Dictionary=gaps.front() if not gaps.is_empty() else {}
							late_render_markers.append([int(samples[offset]),markers.device_frame,
								markers.begin_cpu_us,markers.end_cpu_us,int(markers.end_gpu_ns)-int(markers.begin_gpu_ns),
								markers.largest_cpu_us,String(gap.get("after","")).left(96),String(gap.get("before","")).left(96)])
						else:late_render_overflow+=1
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

func compare_canopy_views(mat:ShaderMaterial,tex:ImageTexture,pixels:Image,region:Vector3)->void:
	# Replay real, distinct masks in motion order. All readbacks happen
	# after the timed route, with simulation held at its final state.
	var forest:Node=canopy_node.forest
	var source:Object=forest.renderer.native_selection
	var masks:Array[Image]=[]
	var regions:Array[Vector3]=[]
	for offset:int in [0,-16,0,16]:
		var origin:=Vector3(region.x,0,region.y+offset)
		var job:RefCounted=ClassDB.instantiate("NativeVegetationSelection")
		if not job.prepare_shadow_snapshot(source,origin,region.z,pixels.get_width(),forest.sun_direction):
			failures.append("Canopy snapshot unavailable")
			return
		var data:PackedByteArray=job.build_shadow_mask()
		if data.size()!=pixels.get_width()*pixels.get_height():
			failures.append("Invalid canopy mask dimensions")
			return
		masks.append(Image.create_from_data(pixels.get_width(),pixels.get_height(),false,Image.FORMAT_R8,data))
		regions.append(Vector3(origin.x,origin.z,region.z))
	if masks[0].get_data()==masks[1].get_data():
		failures.append("Canopy control needs distinct shadow masks")
		return
	var view:Transform3D=game.camera.global_transform
	# Immediate quarter-turns differed even between two original passes.
	# Stabilize the camera and prior mask first, then compare the very first
	# draw after changing the mask. Include a second original as a control.
	for i in masks.size():
		game.camera.global_transform=Transform3D(Basis(Vector3.UP,i*TAU/4)*view.basis,view.origin)
		var reference:Image
		var prior_index:=(i+1)%masks.size()
		for run_id in 5:
			var assign:=run_id in [0,1,3]
			tex.update(masks[prior_index])
			mat.set_shader_parameter("canopy_mask",tex)
			mat.set_shader_parameter("canopy_region",regions[prior_index])
			for warm in 12:await RenderingServer.frame_post_draw
			tex.update(masks[i])
			if assign:mat.set_shader_parameter("canopy_mask",tex)
			mat.set_shader_parameter("canopy_region",regions[i])
			await RenderingServer.frame_post_draw
			var frame:Image=root.get_texture().get_image()
			var data_ok:bool=tex.get_image().get_data()==masks[i].get_data()
			if not data_ok:failures.append("Canopy upload differed on pass %d view %d"%[run_id,i])
			if run_id==0:
				reference=frame
			else:
				var diff:Dictionary=reference.compute_image_metrics(frame,false)
				canopy_views.append({"run":run_id,"view":i,"assigned":assign,"exact_mask":data_ok,"difference":diff})
				if diff.max!=0:
					failures.append("Canopy replay differed on pass %d view %d"%[run_id,i])
	game.camera.global_transform=view
	tex.update(pixels)
	mat.set_shader_parameter("canopy_mask",tex)
	mat.set_shader_parameter("canopy_region",region)
	await RenderingServer.frame_post_draw

func shadow_pass_window(label:String,baseline:Image)->Dictionary:
	# Flush delayed GPU queries before collecting a different configuration.
	for warm in 12:await RenderingServer.frame_post_draw
	var window:={"owner":label,"samples":[]}
	var device:=RenderingServer.get_rendering_device()
	for sample in 24:
		await RenderingServer.frame_post_draw
		var markers:Dictionary=render_trace.capture(device)
		if not markers.get("gpu_available",false) or markers.gpu_reversed or markers.truncated:
			failures.append("Incomplete frozen shadow timestamps")
			break
		var times:={}
		for i in range(1,markers.marker_count):
			var key:=device.get_captured_timestamp_name(i-1)
			if key in ["Render OmniLight Shadows","Render Directional/SpotLight Shadows","Render Opaque Pass"]:
				times[key]=times.get(key,0)+device.get_captured_timestamp_gpu_time(i)-device.get_captured_timestamp_gpu_time(i-1)
		window.samples.append([markers.device_frame,markers.end_gpu_ns-markers.begin_gpu_ns,
			times.get("Render OmniLight Shadows",-1),times.get("Render Directional/SpotLight Shadows",-1),
			times.get("Render Opaque Pass",-1),Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])
	if baseline!=null:
		window["pixels"]=baseline.compute_image_metrics(root.get_texture().get_image(),false)
	return window

var shadow_windows:Array=[]
func compare_shadow_owners()->void:
	# Only after play. Restore one caster family before probing the next one.
	var mode:int=game.process_mode
	var speed:=Engine.time_scale
	game.process_mode=Node.PROCESS_MODE_DISABLED
	Engine.time_scale=0.0
	for settle in 16:await RenderingServer.frame_post_draw
	var baseline:=root.get_texture().get_image()
	var owners:={}
	var catalog:=preload("res://addons/world_ecosystem/ground_catalog.gd")
	for i in game.ground_cover.batches.size():owners[catalog.NAMES[i]]=game.ground_cover.batches[i]
	owners.merge({"cover":game.ground_cover,"forest":game.vegetation,"structures":game.structures,"terrain":game.terrain})
	shadow_windows.append(await shadow_pass_window("full",baseline))
	for label:String in owners:
		var original:={}
		for node:GeometryInstance3D in owners[label].find_children("*","GeometryInstance3D",true,false):
			if node.is_visible_in_tree() and node.cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
				original[node]=node.cast_shadow
				if node.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:node.hide()
				else:node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var window:=await shadow_pass_window(label,null)
		window["changed"]=original.size()
		shadow_windows.append(window)
		for node:GeometryInstance3D in original:
			if original[node]==GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:node.show()
			else:node.cast_shadow=original[node]
		shadow_windows.append(await shadow_pass_window("full",baseline))
	Engine.time_scale=speed
	game.process_mode=mode

func canopy_control()->void:
	if canopy_node==null or canopy_node.texture==null:
		failures.append("Missing canopy shadow texture")
		return
	var mat:ShaderMaterial=canopy_node.material
	var tex:ImageTexture=canopy_node.texture
	if mat.get_shader_parameter("canopy_mask")!=tex:
		failures.append("Unexpected canopy binding")
		return
	var mode:int=game.process_mode
	var speed:=Engine.time_scale
	game.process_mode=Node.PROCESS_MODE_DISABLED
	Engine.time_scale=0.0
	var pixels:=tex.get_image()
	if pixels==null or pixels.get_format()!=Image.FORMAT_R8:
		failures.append("Unreadable canopy shadow mask")
		Engine.time_scale=speed
		game.process_mode=mode
		return
	var region:Vector3=mat.get_shader_parameter("canopy_region")
	for warm in 12:await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	for kind:String in ["both","upload","sampler","region","region","sampler","upload","both"]:
		var updates:=[]
		var next:=[]
		for probe in 16:
			for settle in 3:await RenderingServer.frame_post_draw
			if kind=="both" or kind=="upload":tex.update(pixels)
			if kind=="both" or kind=="sampler":mat.set_shader_parameter("canopy_mask",tex)
			mat.set_shader_parameter("canopy_region",region)
			await RenderingServer.frame_post_draw
			updates.append(Time.get_ticks_usec()-draw_stamp)
			await RenderingServer.frame_post_draw
			next.append(Time.get_ticks_usec()-draw_stamp)
		var difference:=image.compute_image_metrics(root.get_texture().get_image(),false)
		canopy_windows.append({"kind":kind,"update_us":updates,"next_us":next,"pixels":difference})
		if difference.max>0:failures.append("Canopy control changed frozen pixels in "+kind)
	await compare_canopy_views(mat,tex,pixels,region)
	Engine.time_scale=speed
	game.process_mode=mode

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
	var modes:Array[String]=["reuse_frame","coverage_cache","coverage_cache","reuse_frame","coverage_cache","reuse_frame","reuse_frame","coverage_cache","full","instrumented","blocks_only","coverage_cache","coverage_cache","blocks_only","instrumented","full"]
	for window in 48:
		var mode:String=modes[window%modes.size()]
		queries.set_readiness_profiling(mode=="instrumented")
		var query:Callable=queries.is_collision_region_ready_reference if mode=="full" else queries.is_collision_region_ready
		if mode=="coverage_cache":query=queries.is_collision_region_ready_cached
		elif mode=="reuse_frame":query=queries.is_collision_region_ready_shared_frame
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

func pulse_jump()->void:
	var now:=Time.get_ticks_usec()
	if now<jump_at_us:return
	if not jump_down and not game.player.is_on_floor():return
	jump_down=not jump_down
	key(KEY_SPACE,jump_down)
	if jump_down:jump_presses+=1
	jump_at_us=now+(100000 if jump_down else 1450000)

func measure_sprint_jump()->void:
	# Use the same input events and physical body as play. Reversing without
	# turning keeps the same buildings on screen at both distances.
	key(KEY_SHIFT,true)
	jump_at_us=Time.get_ticks_usec()+500000
	for pass_id in 3:
		for code:Key in [KEY_S,KEY_W]:
			key(code,true)
			await measure(("retreat_" if code==KEY_S else "approach_")+str(pass_id+1),seconds/6.0,0.0,pulse_jump)
			key(code,false)
	if jump_down:key(KEY_SPACE,false)
	key(KEY_SHIFT,false)

func measure_settlement_turn()->void:
	# Back along the same physical path to bring nearby buildings into view.
	# Account for every frame, including the walk back and camera changes.
	var origin:Vector3=game.player.global_position
	var backward:=Vector3(sin(game.yaw),0,cos(game.yaw))
	var first:=sample_count
	stage_id=phases.size()
	var deadline:=Time.get_ticks_msec()+6000
	key(KEY_S,true)
	while (game.player.global_position-origin).dot(backward)<10.0 and Time.get_ticks_msec()<deadline and not overflow:
		game.app_focused=true
		await RenderingServer.frame_post_draw
	key(KEY_S,false)
	phases.append({"id":stage_id,"label":"settlement_return","first":first,"end":sample_count})
	if (game.player.global_position-origin).dot(backward)<10.0:
		failures.append("Settlement turn blocked before 10 m")
	game.pitch=0.0
	game.camera.rotation.x=0.0
	if turn_sweeps:turn_first=sample_count
	await measure("settlement_turn",8.0,TAU/8.0)
	if turn_sweeps:
		await measure("turn_reverse",8.0,-TAU/8.0)
		await measure("turn_repeat",8.0,TAU/8.0)
		await measure("turn_reverse_repeat",8.0,-TAU/8.0)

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
		if label in ["look_around","settlement_turn"] and diagnostic:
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

func compare_occlusion_cost(pose:String) -> void:
	# The world and camera are frozen by lab_layers. Read back outside the
	# timing windows to check the normal view and the original view again.
	var original:bool=root.use_occlusion_culling
	if game.terrain.occlusion.entries.is_empty() and int(game.structures.blocks.occlusion_stats().get("active",0))==0:
		failures.append("No active occluders for the viewport comparison at "+pose)
		return
	var reference:Image
	var candidate:Image
	for enabled:bool in [true,false,false,true,false,true,true,false]:
		root.use_occlusion_culling=enabled
		await capture_render_window("viewport_occlusion",enabled)
		barrel_render_controls.back()["pose"]=pose
		if enabled and reference==null:reference=root.get_texture().get_image()
		if not enabled and candidate==null:candidate=root.get_texture().get_image()
	root.use_occlusion_culling=original
	for warm in 96:await RenderingServer.frame_post_draw
	var repeat:=reference.compute_image_metrics(root.get_texture().get_image(),false)
	var difference:=reference.compute_image_metrics(candidate,false)
	barrel_render_controls.append({"owner":"viewport_occlusion_pixels","pose":pose,
		"camera":str(game.camera.global_position),"difference":difference,"repeat":repeat})
	print("OCCLUSION_VIEW ",pose," max pixel difference ",difference.max," repeat ",repeat.max)

func compare_spatial_model_cost()->void:
	# Synchronous frozen-only compiler. Full-detail LOD is forced equally in
	# both modes; this does not qualify production distance LOD or edit latency.
	var mode:int=game.process_mode;var speed:float=Engine.time_scale
	game.process_mode=Node.PROCESS_MODE_DISABLED;Engine.time_scale=0.0
	var renderer:Script=load("res://addons/structures/pack_render_mesh.gd")
	var compiler:RefCounted=ClassDB.instantiate("NativePackMesh")
	var pages:Array=[]
	for collection:Node3D in game.structures._all_model_list:
		for page:MultiMeshInstance3D in collection.find_children("*","MultiMeshInstance3D",true,false):
			if not page.is_visible_in_tree() or page.multimesh==null or not page.multimesh.mesh is ArrayMesh:continue
			var mesh:ArrayMesh=page.multimesh.mesh;var compatible:=true;var charge:=0
			for surface in mesh.get_surface_count():
				var material:Material=mesh.surface_get_material(surface)
				if not material is ShaderMaterial or material.shader==null or not material.shader.code.contains(renderer.PARAMETERS):compatible=false;break
				charge+=mesh.surface_get_array_len(surface)*72+mesh.surface_get_array_index_len(surface)*4
			if not compatible:continue
			var bounds:AABB=page.global_transform*page.get_aabb()
			if not game.camera.is_position_in_frustum(bounds.get_center()):continue
			var count:int=page.multimesh.instance_count if page.multimesh.visible_instance_count<0 else page.multimesh.visible_instance_count
			if count>0 and charge*count<=32*1024*1024:pages.append([float(charge*count)/maxi(1,mesh.get_surface_count()),page,count,charge*count])
	# Favor draw savings per copied byte, then verify actual submitted work.
	# The old nearest-page selection mostly chose already-culled pages.
	pages.sort_custom(func(a:Array,b:Array)->bool:return a[0]<b[0])
	var source_arrays:Dictionary={};var groups:Dictionary={};var selected:Array=[]
	var bytes:=0;var source_bytes:=0;var placements:=0;var probes:=0;var submitted_draws:=0
	for ranked_page:Array in pages.slice(0,256):
		if bytes+int(ranked_page[3])>32*1024*1024:continue
		var page:MultiMeshInstance3D=ranked_page[1];var count:int=ranked_page[2];var mesh:Mesh=page.multimesh.mesh
		var before:Vector2=await model_draw_snapshot();page.hide()
		var hidden:Vector2=await model_draw_snapshot();page.show()
		var repeated:Vector2=await model_draw_snapshot();probes+=1
		if before!=repeated or before.x<=hidden.x:continue
		submitted_draws+=int(before.x-hidden.x)
		if not source_arrays.has(mesh):
			var arrays:Array=[];var charge:=0
			for surface in mesh.get_surface_count():
				var data:Array=mesh.surface_get_arrays(surface);arrays.append(data)
				charge+=data[Mesh.ARRAY_VERTEX].size()*72+data[Mesh.ARRAY_INDEX].size()*4
			if source_bytes+charge>16*1024*1024:continue
			source_bytes+=charge;source_arrays[mesh]=arrays
		var charge:=0
		for arrays:Array in source_arrays[mesh]:charge+=arrays[Mesh.ARRAY_VERTEX].size()*72+arrays[Mesh.ARRAY_INDEX].size()*4
		if count==0 or bytes+charge*count>32*1024*1024:continue
		var pending:Array=[]
		for index in count:
			var pose:Transform3D=page.global_transform*page.multimesh.get_instance_transform(index)
			if not pose.is_finite() or absf(pose.basis.determinant())<.000000001:continue
			var cell:=Vector3i((pose.origin/128.0).floor());var centre:=Vector3(cell)*128.0
			pose.origin-=centre
			for surface in mesh.get_surface_count():pending.append([cell,centre,mesh.surface_get_material(surface),source_arrays[mesh][surface],pose])
		for entry:Array in pending:
			var key:=str(entry[0])+"/"+str(entry[2].get_instance_id())+"/"+str(page.cast_shadow)
			if not groups.has(key):groups[key]={"arrays":[],"poses":[],"origin":entry[1],"material":entry[2],"shadows":page.cast_shadow}
			groups[key].arrays.append(entry[3]);groups[key].poses.append(entry[4])
		bytes+=charge*count;placements+=count;selected.append([page,page.lod_bias]);page.lod_bias=1000000.0
	var nodes:Array[MeshInstance3D]=[];var compiled:=true
	for group:Dictionary in groups.values():
		var poses:Array[Transform3D]=[];poses.assign(group.poses)
		var arrays:Array=compiler.merge_transformed(group.arrays,poses)
		if arrays.is_empty():compiled=false;break
		var mesh:=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays);mesh.surface_set_material(0,group.material)
		var instance:=MeshInstance3D.new();instance.mesh=mesh;instance.position=group.origin;instance.cast_shadow=group.shadows;instance.hide();game.add_child(instance);nodes.append(instance)
	barrel_render_controls.append({"owner":"spatial_model_inventory","compiled":compiled,"selection":"actual stable submitted draws per copied byte","cell_m":128,"frustum_candidates":pages.size(),"page_probes":probes,"observed_page_draws":submitted_draws,"original_pages":selected.size(),"merged_pages":nodes.size(),"placements":placements,"output_cpu_bytes":bytes,"source_cpu_bytes":source_bytes,"scope":"Frozen exact common-material geometry; original and combined modes both force full detail. No production edit/LOD acceptance."})
	if not compiled or selected.is_empty():failures.append("Spatial model control did not compile bounded geometry")
	else:
		var captured:Dictionary={};var reference:Image;var candidate:Image;var repeat:Image
		for enabled:bool in [false,true,true,false,true,false,false,true]:
			for entry:Array in selected:entry[0].visible=not enabled
			for instance:MeshInstance3D in nodes:instance.visible=enabled
			await capture_render_window("spatial_models_full_detail",enabled)
			if not enabled and reference==null:reference=root.get_texture().get_image()
			elif enabled and candidate==null:candidate=root.get_texture().get_image()
			elif not enabled and repeat==null:repeat=root.get_texture().get_image()
			if not captured.has(enabled):
				var picture:=root.get_texture().get_image().save_jpg_to_buffer(.8)
				if picture.size()<=768*1024:FileAccess.open(output.path_join("model_draw_candidate.jpg" if enabled else "model_draw_baseline.jpg"),FileAccess.WRITE).store_buffer(picture)
				else:failures.append("Spatial model image exceeds admitted bound")
				captured[enabled]=true
		if reference!=null and candidate!=null and repeat!=null:barrel_render_controls.append({"owner":"spatial_model_pixels","candidate":reference.compute_image_metrics(candidate,false),"repeat":reference.compute_image_metrics(repeat,false)})
	for entry:Array in selected:entry[0].show();entry[0].lod_bias=entry[1]
	for instance:MeshInstance3D in nodes:instance.free()
	Engine.time_scale=speed;game.process_mode=mode

func compare_material_share_cost() -> void:
	# Frozen comparison changes only binding identity, keeping mesh bytes, LODs,
	# shader code, texture resources, lighting and every placement identical.
	var mode:int=game.process_mode;var speed:float=Engine.time_scale
	game.process_mode=Node.PROCESS_MODE_DISABLED;Engine.time_scale=0.0
	var renderer:Script=load("res://addons/structures/pack_render_mesh.gd")
	var assignments:Array=[];var seen:Dictionary={};var usage:Dictionary={}
	for mesh:Mesh in renderer.cache.values():
		if seen.has(mesh):continue
		seen[mesh]=true
		for surface in mesh.get_surface_count():
			var material:Material=mesh.surface_get_material(surface)
			if not material is ShaderMaterial or material.shader==null or not material.shader.code.contains(renderer.PARAMETERS):continue
			assignments.append([mesh,surface,material,material.duplicate(false)])
			usage[material]=int(usage.get(material,0))+1
	var shared_count:=0
	for count:int in usage.values():
		if count>1:shared_count+=count
	if shared_count==0:failures.append("Material sharing control found no shared surfaces")
	var captured:Dictionary={}
	for enabled:bool in [false,true,true,false,true,false,false,true]:
		for entry:Array in assignments:entry[0].surface_set_material(entry[1],entry[2] if enabled else entry[3])
		await capture_render_window("shared_model_materials",enabled)
		if not captured.has(enabled):
			var picture:=root.get_texture().get_image().save_jpg_to_buffer(.8)
			var filename:="model_draw_candidate.jpg" if enabled else "model_draw_baseline.jpg"
			if picture.size()<=768*1024:FileAccess.open(output.path_join(filename),FileAccess.WRITE).store_buffer(picture)
			else:failures.append("Material sharing image exceeds admitted bound")
			captured[enabled]=true
	for entry:Array in assignments:entry[0].surface_set_material(entry[1],entry[2])
	barrel_render_controls.append({"owner":"shared_model_materials_inventory","surfaces":assignments.size(),"materials":usage.size(),"shared_surfaces":shared_count,"scope":"Private copies versus shared bindings only; all copies retain shader and texture resources. Includes groups already shared before the null-key fix."})
	Engine.time_scale=speed;game.process_mode=mode

func verify_shadow_shape(source:ArrayMesh,caster:ArrayMesh,counts:Dictionary)->bool:
	# Read back after movement, once per distinct source. Check actual
	# positions, normal words and every original index at every switch.
	var groups:Dictionary={}
	for i in source.get_surface_count():
		var m:=source.surface_get_material(i)
		var policy:int=m.cull_mode if m is BaseMaterial3D else (2 if m.shader.code.contains("cull_disabled") else 0)
		if not groups.has(policy):groups[policy]=[]
		groups[policy].append(RenderingServer.mesh_get_surface(source.get_rid(),i))
	if groups.size()!=caster.get_surface_count():return false
	for i in caster.get_surface_count():
		var policy:int=caster.surface_get_material(i).cull_mode
		if not groups.has(policy):return false
		var combined:=RenderingServer.mesh_get_surface(caster.get_rid(),i)
		var bytes:PackedByteArray=combined.vertex_data
		var count:int=combined.vertex_count
		var stride:=RenderingServer.mesh_surface_get_format_normal_tangent_stride(combined.format,count)
		var offset:=0
		var thresholds:Dictionary={}
		var fixed:=false
		for part:Dictionary in groups[policy]:
			var data:PackedByteArray=part.vertex_data
			var n:int=part.vertex_count
			if data.slice(0,n*12)!=bytes.slice(offset*12,(offset+n)*12):return false
			var step:=RenderingServer.mesh_surface_get_format_normal_tangent_stride(part.format,n)
			for j in n:
				if data.decode_u32(12*n+j*step)!=bytes.decode_u32(12*count+(offset+j)*stride):return false
			offset+=n
			for lod:Dictionary in part.get("lods",[]):thresholds[lod.edge_length]=true
			if part.get("lods",[]).is_empty():fixed=true
		if offset!=count or combined.get("lods",[]).size()!=thresholds.size():return false
		if fixed and not thresholds.is_empty():counts.mixed+=1
		counts.vertices+=count
		var levels:Array=[{"edge_length":0.0,"index_data":combined.index_data}]
		levels.append_array(combined.get("lods",[]))
		for tier:Dictionary in levels:
			if tier.edge_length>0 and not thresholds.erase(tier.edge_length):return false
			var actual:PackedByteArray=tier.index_data
			var cursor:=0
			offset=0
			for part:Dictionary in groups[policy]:
				var indices:PackedByteArray=part.index_data
				for lod:Dictionary in part.get("lods",[]):
					if lod.edge_length<=tier.edge_length:indices=lod.index_data
				if cursor+indices.size()>actual.size():return false
				for j in range(0,indices.size(),2):
					if indices.decode_u16(j)+offset!=actual.decode_u16(cursor+j):return false
				cursor+=indices.size()
				offset+=int(part.vertex_count)
			if cursor!=actual.size():return false
			counts.indices+=cursor>>1;counts.tiers+=1
		groups.erase(policy)
	return groups.is_empty()

func verify_model_shadows(expected:int)->void:
	var checked:Dictionary={}
	var counts:={"owner":"shadow_geometry","pages":0,"shapes":0,"tiers":0,"vertices":0,"indices":0,"mixed":0}
	for collection:Node3D in game.structures._all_model_list:
		for page in collection.get_children():
			if not page is MultiMeshInstance3D:continue
			var child:=page.get_node_or_null("ModelShadowBatch") as MultiMeshInstance3D
			if child==null:continue
			if child.cast_shadow!=3 or page.cast_shadow!=0 or page.global_transform!=child.global_transform or page.multimesh.custom_aabb!=child.multimesh.custom_aabb or page.multimesh.buffer!=child.multimesh.buffer:
				failures.append("Active shadow page diverged from visible poses or bounds");return
			counts.pages+=1
			if checked.has(page.multimesh.mesh):continue
			if not verify_shadow_shape(page.multimesh.mesh,child.multimesh.mesh,counts):
				failures.append("Shadow topology differs for "+str(collection.stats().asset_id));return
			checked[page.multimesh.mesh]=true
	counts.shapes=checked.size()
	if counts.pages!=expected or checked.is_empty():failures.append("Incomplete active shadow coverage")
	barrel_render_controls.append(counts)

func compare_model_shadows() -> void:
	var mode:int=game.process_mode;var speed:float=Engine.time_scale
	game.process_mode=Node.PROCESS_MODE_DISABLED;Engine.time_scale=0.0
	barrel_render_controls.append({"owner":"shadow_sources","horizon":game.structures._model_horizon.statistics()})
	var initial:bool=game.structures.model_horizon_stats().shadow_batches_enabled
	if OS.get_cmdline_user_args().has("--model-shadow-batches") and not initial:failures.append("Shadow batches did not survive movement")
	var view:Transform3D=game.camera.global_transform
	var zoom:float=game.camera.fov
	await compare_shadow_view("model_shadows")
	game.camera.global_transform=Transform3D(Basis(Vector3.UP,-.55)*view.basis,view.origin)
	game.camera.fov=43
	await compare_shadow_view("model_shadows_zoom")
	game.camera.global_transform=view;game.camera.fov=zoom
	if not game.structures.set_model_shadow_batches(initial):failures.append("Model shadow option failed to restore")
	game.process_mode=mode;Engine.time_scale=speed

func compare_shadow_view(label:String)->void:
	var reference:Image;var candidate:Image;var repeat:Image
	for enabled:bool in [false,true,true,false]:
		var started:=Time.get_ticks_usec()
		if not game.structures.set_model_shadow_batches(enabled):
			failures.append("Could not switch model shadow batches");break
		var setup_us:=Time.get_ticks_usec()-started
		await capture_render_window(label,enabled)
		barrel_render_controls.back()["setup_us"]=setup_us
		var stats:Dictionary=game.structures.model_horizon_stats()
		if bool(stats.shadow_batches_enabled)!=enabled or (enabled and stats.shadow_batch_pages==0) or stats.charged_bytes>stats.byte_limit:
			failures.append("Model shadow page or byte check failed")
		barrel_render_controls.back()["horizon"]=stats
		if not enabled and reference==null:reference=root.get_texture().get_image()
		elif enabled and candidate==null:
			candidate=root.get_texture().get_image()
			if label=="model_shadows":verify_model_shadows(stats.shadow_batch_pages)
		elif not enabled:repeat=root.get_texture().get_image()
	if reference!=null and candidate!=null and repeat!=null:
		var difference:=reference.compute_image_metrics(candidate,false)
		var drift:=reference.compute_image_metrics(repeat,false)
		barrel_render_controls.append({"owner":"model_shadow_pixels","view":label,"candidate":difference,"repeat":drift})
		if difference.root_mean_squared>drift.root_mean_squared or difference.max>drift.max:failures.append("Model shadow pixels differ beyond the repeat")
		if label!="model_shadows":return
		for suffix:String in ["reference","candidate"]:
			var image:Image=reference if suffix=="reference" else candidate
			var picture:=image.save_jpg_to_buffer(.85)
			if picture.size()>768*1024:failures.append("Shadow capture exceeded its admitted size")
			else:FileAccess.open(output.path_join("shadow_"+suffix+".jpg"),FileAccess.WRITE).store_buffer(picture)

func compare_model_draw_cost() -> void:
	var mode:int=game.process_mode;var speed:float=Engine.time_scale
	game.process_mode=Node.PROCESS_MODE_DISABLED;Engine.time_scale=0.0
	if not OS.get_cmdline_user_args().has("--model-all-individuals"):
		# First-write control: fresh identical buffers each time. Per-instance getters
		# would prime the cache, so validate full-buffer bytes only AFTER timing.
		var payload:=PackedFloat32Array();payload.resize(256*12)
		for index in 256:
			payload[index*12]=1;payload[index*12+5]=1;payload[index*12+10]=1
			payload[index*12+3]=index*.1
		var probe_mesh:=BoxMesh.new();var first_writes:Array=[]
		for cached:bool in [false,true,true,false,true,false,false,true]:
			var multi:=MultiMesh.new();multi.transform_format=MultiMesh.TRANSFORM_3D
			multi.mesh=probe_mesh;multi.instance_count=256
			if cached:multi.set_instance_transform(0,Transform3D.IDENTITY)
			multi.buffer=payload
			await RenderingServer.frame_post_draw
			var began:=Time.get_ticks_usec()
			multi.set_instance_transform(0,Transform3D.IDENTITY)
			var elapsed:=Time.get_ticks_usec()-began
			var identical:bool=multi.buffer==payload
			if not identical:failures.append("Model transform cache control changed authoritative bytes")
			first_writes.append({"cached":cached,"first_write_us":elapsed,"identical":identical})
		model_cache_result={"instances":256,"buffer_bytes":payload.size()*4,"samples":first_writes,"scope":"Alternating fresh non-visible model-style buffers in the same rendered scene; only the first single-transform write is timed. Full bytes are checked afterward."}
	var horizon:Node=game.structures._model_horizon
	if horizon==null:
		failures.append("Model draw control requires the native world horizon")
	else:
		var captured:Dictionary={}
		var reference:Image;var candidate:Image;var repeat:Image
		for enabled:bool in [false,true,true,false,true,false,false,true]:
			horizon.set_individual_draw_control(enabled)
			var deadline:=Time.get_ticks_msec()+30000
			while not horizon.statistics().ready and Time.get_ticks_msec()<deadline:
				horizon.advance(4096,32,10000)
				await RenderingServer.frame_post_draw
			if not horizon.statistics().ready:failures.append("Model draw control did not settle");break
			await capture_render_window("full_model_draws" if OS.get_cmdline_user_args().has("--model-all-individuals") else "sparse_model_draws",enabled)
			if not enabled and reference==null:reference=root.get_texture().get_image()
			elif enabled and candidate==null:candidate=root.get_texture().get_image()
			elif not enabled and repeat==null:repeat=root.get_texture().get_image()
			if not captured.has(enabled):
				var picture:=root.get_texture().get_image().save_jpg_to_buffer(.8)
				if picture.size()<=768*1024:
					FileAccess.open(output.path_join("model_draw_candidate.jpg" if enabled else "model_draw_baseline.jpg"),FileAccess.WRITE).store_buffer(picture)
				else:failures.append("Model draw image exceeds admitted bound")
				captured[enabled]=true
		if reference!=null and candidate!=null and repeat!=null:barrel_render_controls.append({"owner":"full_model_pixels","candidate":reference.compute_image_metrics(candidate,false),"repeat":reference.compute_image_metrics(repeat,false)})
		horizon.set_individual_draw_control(OS.get_cmdline_user_args().has("--model-individual-draws"))
		var restore_deadline:=Time.get_ticks_msec()+30000
		while not horizon.statistics().ready and Time.get_ticks_msec()<restore_deadline:
			horizon.advance(4096,32,10000);await RenderingServer.frame_post_draw
		if not horizon.statistics().ready:failures.append("Model draw control restoration did not settle")
	Engine.time_scale=speed;game.process_mode=mode

func compare_barrel_rendering() -> void:
	if barrel_view==Transform3D.IDENTITY:barrel_view=survey_view if survey_view!=Transform3D.IDENTITY else game.camera.global_transform
	# Post-route attribution only. Preserve every gameplay interval above;
	# vary one visible owner at a time in the same stationary scene here.
	var mode:int=game.process_mode;var speed:float=Engine.time_scale
	var view:Transform3D=game.camera.global_transform
	game.process_mode=Node.PROCESS_MODE_DISABLED;Engine.time_scale=0.0
	# Use the actual final measured firing view, including its aim rotation.
	game.camera.global_transform=view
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
	# Attribute the held-item depth path and real-world shadows in the same worst
	# action view. These controls are restored and never qualify gameplay capacity.
	var protected:bool=game.first_person_view.enabled
	for enabled:bool in [true,false,true]:
		game.first_person_view.set_enabled(protected if enabled else false,false)
		await capture_render_window("first_person_protection",enabled)
	game.first_person_view.set_enabled(protected,false)
	var lights:Array=game.find_children("*","Light3D",true,false)
	var light_shadows:Array=[]
	for light:Light3D in lights:light_shadows.append(light.shadow_enabled)
	for enabled:bool in [true,false,true]:
		for index in lights.size():lights[index].shadow_enabled=light_shadows[index] if enabled else false
		await capture_render_window("all_world_shadows",enabled)
	for index in lights.size():lights[index].shadow_enabled=light_shadows[index]
	# Distinguish the packed furnishings from built-in architecture without
	# changing the camera or any other owner's visibility.
	for packed:bool in [false,true]:
		var selected:Array=[];var shown:Array=[]
		for owner:Node3D in game.structures._all_model_list:
			if str(owner.stats().asset_id).begins_with("packs/")==packed:selected.append(owner);shown.append(owner.visible)
		for enabled:bool in [true,false,true]:
			for index in selected.size():selected[index].visible=shown[index] if enabled else false
			await capture_render_window("packed_models" if packed else "builtin_models",enabled)
		for index in selected.size():selected[index].visible=shown[index]
	if OS.get_cmdline_user_args().has("--lab-model-owner-control"):await compare_model_owners()
	if OS.get_cmdline_user_args().has("--lab-far-building-occlusion-control"):
		var before_buildings:=root.use_occlusion_culling
		root.use_occlusion_culling=true
		await compare_far_building_occlusion()
		root.use_occlusion_culling=before_buildings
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
	var before_terrain:=root.use_occlusion_culling
	root.use_occlusion_culling=true
	var picture:PackedByteArray=(await compare_terrain_occlusion()).save_jpg_to_buffer(.9)
	root.use_occlusion_culling=before_terrain
	if picture.size()<=1024*1024:FileAccess.open(output.path_join("barrel_render_view.jpg"),FileAccess.WRITE).store_buffer(picture)
	game.camera.global_transform=view;Engine.time_scale=speed;game.process_mode=mode

# Frozen attribution only; a draw-count sweep identifies submitted work before
# spending cost windows on a short list. Every original visibility is restored.
# Exact opaque distant wall surfaces; no inferred boxes, filled windows or
# gameplay mutations. Compile only after the measured action route has ended.
func compare_far_building_occlusion()->void:
	var horizon:Node=game.structures.blocks.get_node_or_null("DistantBuildings")
	if horizon==null:failures.append("Distant building horizon unavailable");return
	var candidates:Array=[];var eye:Vector3=game.camera.global_position
	for node:MeshInstance3D in horizon.find_children("*","MeshInstance3D",true,false):
		if not node.is_visible_in_tree() or not node.mesh is ArrayMesh:continue
		var bounds:AABB=node.global_transform*node.get_aabb()
		var distance:float=eye.distance_squared_to(eye.clamp(bounds.position,bounds.end))
		if distance<=512.0*512.0 and game.camera.is_position_in_frustum(bounds.get_center()):candidates.append([distance,node])
	candidates.sort_custom(func(a:Array,b:Array)->bool:return a[0]<b[0])
	var renderer:Script=load("res://addons/structures/pack_render_mesh.gd")
	var occluders:Array[OccluderInstance3D]=[];var bytes:=0;var triangles:=0
	for item:Array in candidates:
		if occluders.size()>=128:break
		var node:MeshInstance3D=item[1];var mesh:ArrayMesh=node.mesh
		if mesh.get_surface_count()!=1:continue
		var material:Material=mesh.surface_get_material(0)
		if not material is ShaderMaterial or material.shader==null:continue
		var code:String=material.shader.code
		if not code.contains("varying flat float material_code;") or code.contains("ALPHA") or code.contains("VERTEX"):continue
		var source_charge:int=mesh.surface_get_array_len(0)*64+mesh.surface_get_array_index_len(0)*4
		var charge:int=mesh.surface_get_array_len(0)*12+mesh.surface_get_array_index_len(0)*4
		if source_charge>512*1024 or charge<=0 or bytes+charge>4*1024*1024:continue
		var data:Dictionary=renderer.read_surface(mesh,0)
		if not data.get("lods",{}).is_empty():continue # Use the actual fixed distant mesh, never an inferred LOD.
		var arrays:Array=mesh.surface_get_arrays(0)
		var vertices:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX];var indices:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
		if indices.is_empty():continue
		var shape:=ArrayOccluder3D.new();shape.set_arrays(vertices,indices)
		var occluder:=OccluderInstance3D.new();occluder.occluder=shape;occluder.hide();game.add_child(occluder);occluder.global_transform=node.global_transform
		occluders.append(occluder);bytes+=charge;triangles+=indices.size()/3
	barrel_render_controls.append({"owner":"far_building_occlusion_inventory","nodes":occluders.size(),"bytes":bytes,"triangles":triangles,"candidates":candidates.size(),"scope":"Exact fixed opaque distant mesh surfaces; 128 nodes / 4 MiB payload / 512 KiB per decoded source. No saved data or visibility reduction."})
	if occluders.is_empty():failures.append("No bounded exact distant building occluders were prepared");return
	var reference:Image;var candidate:Image;var repeat:Image
	for enabled:bool in [false,true,true,false,true,false,false,true]:
		for occluder:OccluderInstance3D in occluders:occluder.visible=enabled
		await capture_render_window("far_building_occlusion",enabled)
		if not enabled and reference==null:reference=root.get_texture().get_image()
		elif enabled and candidate==null:candidate=root.get_texture().get_image()
		elif not enabled and repeat==null:repeat=root.get_texture().get_image()
	if reference!=null and candidate!=null and repeat!=null:
		barrel_render_controls.append({"owner":"far_building_occlusion_pixels","candidate":reference.compute_image_metrics(candidate,false),"repeat":reference.compute_image_metrics(repeat,false)})
		for pair:Array in [["model_draw_baseline.jpg",reference],["model_draw_candidate.jpg",candidate]]:
			var image:Image=pair[1];var picture:=image.save_jpg_to_buffer(.8)
			if picture.size()<=768*1024:FileAccess.open(output.path_join(pair[0]),FileAccess.WRITE).store_buffer(picture)
			else:failures.append("Far building image exceeds admitted bound")
	for occluder:OccluderInstance3D in occluders:occluder.free()

func model_draw_snapshot()->Vector2:
	for warm in 6:await RenderingServer.frame_post_draw
	return Vector2(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))

func compare_model_owners()->void:
	if game.structures._all_model_list.size()>256:
		failures.append("Model owner sweep exceeds the 256-collection bound");return
	var ranked:Array=[];var stable:=true
	for owner:Node3D in game.structures._all_model_list:
		if not owner.visible:continue
		var before:Vector2=await model_draw_snapshot()
		owner.visible=false
		var hidden:Vector2=await model_draw_snapshot()
		owner.visible=true
		var after:Vector2=await model_draw_snapshot()
		stable=stable and before==after
		var draws:float=before.x-hidden.x
		if draws>0:ranked.append({"asset":str(owner.stats().asset_id),"draws":draws,"primitives":before.y-hidden.y,"before":before,"repeat":after,"node":owner})
	ranked.sort_custom(func(a:Dictionary,b:Dictionary)->bool:return a.draws>b.draws)
	var rows:Array=[]
	for row:Dictionary in ranked:
		var record:Dictionary=row.duplicate();record.erase("node");rows.append(record)
	barrel_render_controls.append({"owner":"model_owner_sweep","stable":stable,"families":rows,"scope":"Same frozen final camera; per-family visibility draw counts, restored before next family. No gameplay or quality change."})
	for index in mini(6,ranked.size()):
		var entry:Dictionary=ranked[index];var owner:Node3D=entry.node
		for shown:bool in [true,false,false,true]:
			owner.visible=shown
			await capture_render_window("model_asset:"+str(entry.asset),shown)
		owner.visible=true

func compare_cover_rendering()->void:
	var coverage=preload("res://addons/world_ecosystem/filtered_grass.gd")
	var entries:Array=[]
	for material:ShaderMaterial in game.ground_cover.foliage_materials:
		var reference:Shader=coverage.reference_shader(material.shader)
		var candidate:Shader=coverage.coverage_shader(reference,true)
		if candidate!=reference:entries.append({"material":material,"original":material.shader,"reference":reference,"candidate":candidate})
	if entries.is_empty():failures.append("No analytic cover materials found");return
	var mode:int=game.process_mode;var speed:float=Engine.time_scale
	game.process_mode=Node.PROCESS_MODE_DISABLED;Engine.time_scale=0.0
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	var reference_image:Image;var candidate_image:Image;var repeat_image:Image
	for opaque:bool in [false,true,true,false,true,false,false,true]:
		for entry:Dictionary in entries:entry.material.shader=entry.candidate if opaque else entry.reference
		await capture_render_window("opaque_analytic_cover",opaque)
		if not opaque and reference_image==null:reference_image=root.get_texture().get_image()
		elif opaque and candidate_image==null:candidate_image=root.get_texture().get_image()
		elif not opaque and repeat_image==null:repeat_image=root.get_texture().get_image()
	for pair:Array in [["cover_reference.jpg",reference_image],["cover_candidate.jpg",candidate_image]]:
		var picture:PackedByteArray=pair[1].save_jpg_to_buffer(.85)
		if picture.size()<=768*1024:FileAccess.open(output.path_join(pair[0]),FileAccess.WRITE).store_buffer(picture)
		else:failures.append("Cover comparison image exceeds admitted bound")
	barrel_render_controls.append({"owner":"analytic_cover_pixels","materials":entries.size(),"candidate":reference_image.compute_image_metrics(candidate_image,false),"repeat":reference_image.compute_image_metrics(repeat_image,false),"scope":"New stochastic far coverage requires visual/motion review; near geometry and plant identities are unchanged."})
	for entry:Dictionary in entries:entry.material.shader=entry.original
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),diagnostic)
	Engine.time_scale=speed;game.process_mode=mode

func compare_ground_owners()->void:
	var mode:int=game.process_mode;var speed:float=Engine.time_scale
	game.process_mode=Node.PROCESS_MODE_DISABLED;Engine.time_scale=0.0
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	var catalog=preload("res://addons/world_ecosystem/ground_catalog.gd")
	var owners:Array=[]
	for index in game.ground_cover.batches.size():owners.append(["ground:"+catalog.NAMES[index],game.ground_cover.batches[index]])
	if game.ground_cover.fractures is Node3D:owners.append(["ground:world_boulders",game.ground_cover.fractures])
	for pair:Array in owners:
		var node:Node3D=pair[1];var shown:bool=node.visible
		for enabled:bool in [true,false,true]:
			node.visible=shown if enabled else false
			await capture_render_window(pair[0],enabled)
		node.visible=shown
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),diagnostic)
	Engine.time_scale=speed;game.process_mode=mode

func focus_entered_sample()->void:
	if recording and focus_events.size()<32:focus_events.append({"frame":Engine.get_process_frames(),"focused":true})

func focus_exited_sample()->void:
	if recording and focus_events.size()<32:focus_events.append({"frame":Engine.get_process_frames(),"focused":false})

func compare_material_clusters()->void:
	var horizon:Node=game.structures._model_horizon
	if horizon==null:failures.append("Material-cluster horizon unavailable");return
	var mode:int=game.process_mode;var speed:float=Engine.time_scale
	game.process_mode=Node.PROCESS_MODE_DISABLED;Engine.time_scale=0.0
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	var deadline:=Time.get_ticks_msec()+15000
	while int(horizon.get_meta("model_material_cluster_stats",{}).get("active_clusters",0))==0 and Time.get_ticks_msec()<deadline:
		horizon.advance(4096,32,10000);await RenderingServer.frame_post_draw
	var ready:Dictionary=horizon.get_meta("model_material_cluster_stats",{})
	if int(ready.get("active_clusters",0))==0:failures.append("No active material clusters in the actual action view")
	barrel_render_controls.append({"owner":"material_cluster_inventory","route":material_cluster_route_stats,"frozen":ready})
	var reference:Image;var candidate:Image;var repeat:Image
	for enabled:bool in [false,true,true,false,true,false,false,true]:
		horizon.set_meta("model_material_clusters_enabled",enabled)
		await capture_render_window("material_clusters",enabled)
		if not enabled and reference==null:reference=root.get_texture().get_image()
		elif enabled and candidate==null:candidate=root.get_texture().get_image()
		elif not enabled and repeat==null:repeat=root.get_texture().get_image()
	for pair:Array in [["material_cluster_reference.jpg",reference],["material_cluster_candidate.jpg",candidate]]:
		var picture:PackedByteArray=pair[1].save_jpg_to_buffer(.85)
		if picture.size()<=768*1024:FileAccess.open(output.path_join(pair[0]),FileAccess.WRITE).store_buffer(picture)
		else:failures.append("Material-cluster image exceeds admitted bound")
	var pixels:Dictionary=reference.compute_image_metrics(candidate,false)
	var noise:Dictionary=reference.compute_image_metrics(repeat,false)
	barrel_render_controls.append({"owner":"material_cluster_pixels","candidate":pixels,"repeat":noise,"rounding_gate":{"mean":0.005,"root_mean_squared":0.1},"scope":"Allows bounded GPU rounding only; image and motion acceptance remain separate."})
	if float(pixels.get("mean",INF))>float(noise.get("mean",0))+.005 or float(pixels.get("root_mean_squared",INF))>float(noise.get("root_mean_squared",0))+.1:failures.append("Material clusters changed the frozen view beyond the rounding gate")
	if OS.get_cmdline_user_args().has("--gpu-model-batches"):await compare_gpu_model_pixels(horizon)
	if int(material_cluster_route_stats.get("active_clusters",0))==0:failures.append("Material clusters were not active during the measured route")
	# Exercise an actual resident, unprotected provider edit in this read-only
	# loaded world after all measured gameplay. The original save stays intact.
	var checked:=false;var probes:=0
	var cluster_root:Node=horizon.get_parent().get_node_or_null("ModelMaterialClusters")
	for collection:Node3D in game.structures._all_model_list:
		if checked or probes>=4096:break
		for identity in collection.get_ids():
			probes+=1
			if probes>=4096:break
			if collection.is_removal_protected(identity):continue
			var record:Dictionary=horizon.visual_record(collection,identity)
			if record.is_empty():continue
			var page:MultiMeshInstance3D=record.node
			if page.get_base().is_valid() and page.cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:continue
			var cell:=Vector3((page.global_position/128.0).floor())*128.0
			var old_cluster:GeometryInstance3D
			if cluster_root!=null:
				for node:Node in cluster_root.get_children():
					if not node is GeometryInstance3D or not node.is_visible_in_tree():continue
					var has_page:bool=node.has_meta("source_page_nodes") and PackedInt64Array(node.get_meta("source_page_nodes")).has(page.get_instance_id())
					if node.has_meta("source_page_nodes") and not has_page:continue
					if has_page or (node is MeshInstance3D and node.global_position.is_equal_approx(cell)) or (node is MultiMeshInstance3D and int(node.get_meta("view_source_id",0))==page.multimesh.mesh.get_instance_id()):old_cluster=node;break
			if old_cluster==null:continue
			var removed:bool=collection.remove_instances(PackedInt64Array([identity]))
			if not removed:continue
			horizon.advance(4096,32,10000)
			var hidden:bool=not is_instance_valid(old_cluster) or not old_cluster.is_visible_in_tree()
			var gone:bool=horizon.visual_record(collection,identity).is_empty()
			var fallback:bool=not is_instance_valid(page) or (page.get_base().is_valid() and page.cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)
			await RenderingServer.frame_post_draw
			barrel_render_controls.append({"owner":"material_cluster_real_world_edit","asset":collection.stats().asset_id,"identity":identity,"removed":removed,"old_cluster_hidden":hidden,"canonical_representation_removed":gone,"original_fallback":fallback,"scope":"Post-measurement resident provider mutation; ordinary mining and paid explosion remain in the full recorded route."})
			if not hidden or not gone or not fallback:failures.append("Material-cluster edit did not restore the original renderer atomically")
			checked=true;break
	if not checked:failures.append("No merged resident unprotected model was available for edit-fallback verification")
	compare_readiness_retirement()
	horizon.set_meta("model_material_clusters_enabled",true)
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),diagnostic)
	Engine.time_scale=speed;game.process_mode=mode

func compare_gpu_model_pixels(horizon:Node)->void:
	# Actual loaded-world PBR asset, after all timed actions. Isolate its
	# collection so walls cannot hide a shader error in the wide street image.
	horizon.set_meta("material_cluster_debug",true)
	var selected:Node3D;var record:Dictionary;var selected_identity:=0;var closest:=INF
	for collection:Node3D in game.structures._all_model_list:
		if String(collection.stats().asset_id)!="furniture/table/v1":continue
		for identity in collection.get_ids():
			var candidate:Dictionary=horizon.visual_record(collection,identity)
			if candidate.is_empty():continue
			var world_pose:Transform3D=collection.global_transform*candidate.transform
			var distance:float=game.camera.global_position.distance_squared_to(world_pose.origin)
			if distance<closest:selected=collection;record=candidate;selected_identity=identity;closest=distance
	if selected==null:failures.append("Actual PBR table unavailable for GPU appearance comparison");return
	var original_camera:Transform3D=game.camera.global_transform;var visibility:Array=[]
	for collection:Node3D in game.structures._all_model_list:
		visibility.append([collection,collection.visible]);collection.visible=collection==selected
	visibility.append([game.structures.blocks,game.structures.blocks.visible]);game.structures.blocks.hide()
	var page:MultiMeshInstance3D=record.node
	var bounds:AABB=(selected.global_transform*record.transform)*page.multimesh.mesh.get_aabb()
	var centre:=bounds.get_center();var radius:=maxf(.5,bounds.size.length()*.5);var active_views:=0
	for view_index in 2:
		game.camera.global_position=centre+Vector3(.7,.5,1.0).normalized()*radius*(2.5 if view_index==0 else 90.0)
		game.camera.look_at(centre)
		var images:Array[Image]=[];var active:=false
		for enabled:bool in [false,true,false]:
			horizon.set_meta("model_material_clusters_enabled",enabled)
			for warm in 12:await RenderingServer.frame_post_draw
			var frame:Image=root.get_texture().get_image();var size:=Vector2i(480,480)
			images.append(frame.get_region(Rect2i((Vector2i(frame.get_size())-size)/2,size)))
			if enabled:active=not page.get_base().is_valid() or page.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		var metrics:Dictionary=images[0].compute_image_metrics(images[1],false)
		var repeat:Dictionary=images[0].compute_image_metrics(images[2],false)
		barrel_render_controls.append({"owner":"gpu_actual_pbr_pixels","view":view_index,"active":active,"candidate":metrics,"repeat":repeat,"admission":horizon.visual_record(selected,selected_identity).get("material_debug",{}),"scope":"Actual normal/metal/roughness-mapped table; other model collections and block occlusion hidden after timing, camera restored afterwards. Fallback views do not qualify changed GPU geometry."})
		if active:active_views+=1
		if float(metrics.get("mean",INF))>float(repeat.get("mean",0))+.005 or float(metrics.get("root_mean_squared",INF))>float(repeat.get("root_mean_squared",0))+.1:failures.append("GPU PBR table changed near/far appearance")
		for side in 2:
			var picture:PackedByteArray=images[side].save_jpg_to_buffer(.85)
			if picture.size()>192*1024:failures.append("GPU PBR image exceeds admitted bound");continue
			FileAccess.open(output.path_join("gpu_pbr_%d_%d.jpg"%[view_index,side]),FileAccess.WRITE).store_buffer(picture)
	game.camera.global_transform=original_camera
	for item:Array in visibility:item[0].visible=item[1]
	horizon.set_meta("model_material_clusters_enabled",true)
	horizon.set_meta("material_cluster_debug",false)
	for warm in 12:await RenderingServer.frame_post_draw
	if active_views==0:failures.append("GPU appearance comparison exercised only canonical fallback")

func compare_readiness_retirement()->void:
	# Real loaded-world negative witness, after timing and images. A normal
	# owner exit retires its live colliders; the save and authored records remain
	# unchanged. Restore its parent synchronously before any render callback.
	var queries=game.structures._queries
	for collection:Node3D in game.structures._all_model_list:
		var ids:PackedInt64Array=collection.collision_identities()
		if ids.is_empty():continue
		var bounds:AABB=collection.instance_obstacle_bounds(ids[0]).grow(.01)
		if not queries.is_collision_region_ready_cached(game.structures.blocks,game.structures._all_model_list,bounds):continue
		var parent:Node=collection.get_parent();var index:int=collection.get_index()
		parent.remove_child(collection)
		var retired:bool=queries.is_collision_region_ready_cached(game.structures.blocks,game.structures._all_model_list,bounds)
		var reference:bool=queries.is_collision_region_ready_reference(game.structures.blocks,game.structures._all_model_list,bounds)
		parent.add_child(collection);parent.move_child(collection,index)
		var restored:bool=queries.is_collision_region_ready_cached(game.structures.blocks,game.structures._all_model_list,bounds)
		var restored_reference:bool=queries.is_collision_region_ready_reference(game.structures.blocks,game.structures._all_model_list,bounds)
		barrel_render_controls.append({"owner":"readiness_actual_collider_retirement","asset":collection.stats().asset_id,"retired_ready":retired,"retired_reference":reference,"restored_ready":restored,"restored_reference":restored_reference,"scope":"Post-measurement owner exit/reentry in the loaded latest world; no saved-world write."})
		if retired or reference or restored!=restored_reference:failures.append("Positive readiness proof survived actual collider retirement")
		return
	failures.append("No resident collider was available for readiness retirement verification")

func capture_render_window(label:String,enabled:bool)->void:
	for warm in 32:await RenderingServer.frame_post_draw
	var gpu:=PackedFloat64Array();var cpu:=PackedFloat64Array();var draws:=PackedFloat64Array();var primitives:=PackedFloat64Array();var wall:=PackedFloat64Array()
	var prior:=Time.get_ticks_usec()
	var window_start:=prior
	for frame in 64:
		await RenderingServer.frame_post_draw
		var now:=Time.get_ticks_usec();wall.append((now-prior)/1000.0);prior=now
		gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()))
		cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(root.get_viewport_rid()))
		draws.append(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		primitives.append(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	barrel_render_controls.append({"owner":label,"visible":enabled,"gpu_ms":gpu,"render_cpu_ms":cpu,"draw_calls":draws,"primitives":primitives,"frame_ms":wall})
	if label.begins_with("lab/"):
		barrel_render_controls.back()["window_us"]=[window_start,prior]

# The lab changes only visual nodes and only after the entire movement trace.
# Move the body to each view before freezing. A camera teleport leaves shader
# origins, collision demand and the resident instance set at the previous view.
func lab_layers(stages:PackedStringArray,occlusion_only:bool=false)->void:
	var mode:int=game.process_mode
	var speed:float=Engine.time_scale
	var start:Vector3=game.player.global_position
	for pose:String in ["departure","turn"]:
		if pose=="turn":
			key(KEY_SHIFT,true)
			key(KEY_S,true)
			var deadline:=Time.get_ticks_msec()+8500
			while game.player.global_position.distance_to(start)<45.0 and Time.get_ticks_msec()<deadline:
				game.app_focused=true
				await RenderingServer.frame_post_draw
			key(KEY_S,false)
			key(KEY_SHIFT,false)
			# Let in-flight residency updates finish before freezing the turn.
			var settle_until:=Time.get_ticks_msec()+2000
			while Time.get_ticks_msec()<settle_until:await RenderingServer.frame_post_draw
			if game.player.global_position.distance_to(start)<40.0 or not playable():
				failures.append("Lab turn unavailable on this route")
				return
		game.process_mode=Node.PROCESS_MODE_DISABLED
		Engine.time_scale=0.0
		if occlusion_only:await compare_occlusion_cost(pose)
		else:await lab_view(pose,stages)
		Engine.time_scale=speed
		game.process_mode=mode

func lab_view(pose:String,stages:PackedStringArray)->void:
	var camera:Camera3D=game.camera
	var eye:Vector3=game.ground_cover.grass_material.get_shader_parameter("cover_eye")
	if eye.distance_to(camera.global_position)>0.1:
		failures.append("Ground cover focus disagrees with lab camera")
		return
	var owners:Dictionary={"terrain":game.terrain,"water":game.lakes,"forest":game.vegetation,
		"cover":game.ground_cover,"buildings":game.structures,"entities":game.zombies}
	var groups:Dictionary={"other":[],"lighting":[]}
	for name:String in owners:groups[name]=[]
	# Keep geometry registered in the scenario. Removing/reinserting visible
	# instances changed a shadow draw at the turn even after restoring flags.
	var masks:Dictionary={}
	var lights:Dictionary={}
	for node:Node in game.find_children("*","VisualInstance3D",true,false):
		if not node.is_visible_in_tree():continue
		if node is Light3D:
			lights[node]=node.shadow_enabled
			groups.lighting.append(node)
		elif node is GeometryInstance3D:
			masks[node]=node.layers
			var category:="other"
			for name:String in owners:
				if owners[name]==node or owners[name].is_ancestor_of(node):
					category=name
					break
			groups[category].append(node)
	var mask:=camera.cull_mask
	var reference:Image
	var repeat:Dictionary
	var steps:Array[String]=["empty"]
	for stage in stages:steps.append(stage)
	# Before/after full scene plus a balanced forward/reverse staircase.
	# Omitted groups stay hidden only inside the staircase.
	var order:Array[int]=[-1]
	for i in steps.size():order.append(i)
	for i in range(steps.size()-1,-1,-1):order.append(i)
	order.append(-1)
	var counts:Dictionary={}
	for name:String in groups:counts[name]=groups[name].size()
	for index in order:
		var active:=steps.slice(0,index+1)
		var full:=index<0
		camera.cull_mask=0 if index==0 else mask
		for name:String in groups:
			var show_group:=full or name in active
			for node:VisualInstance3D in groups[name]:
				if not is_instance_valid(node):continue
				if node is Light3D:
					if node.visible!=show_group:node.visible=show_group
				else:
					var layer:int=masks[node] if show_group else 0
					if node.layers!=layer:node.layers=layer
		for light:Light3D in lights:
			if is_instance_valid(light):
				var cast:bool=lights[light] and (full or "shadows" in active)
				if light.shadow_enabled!=cast:light.shadow_enabled=cast
		var label:="full" if full else steps[index]
		await capture_render_window("lab/"+pose+"/"+label,true)
		if full and reference==null:
			reference=root.get_texture().get_image()
			for settle in 96:await RenderingServer.frame_post_draw
			repeat=reference.compute_image_metrics(root.get_texture().get_image(),false)
	var restored:Image=root.get_texture().get_image()
	var diff:=reference.compute_image_metrics(restored,false)
	var exact:=camera.cull_mask==mask and camera.global_position.distance_to(eye)<=0.1
	for name:String in groups:
		for node:VisualInstance3D in groups[name]:
			if not is_instance_valid(node) or not node.is_visible_in_tree():exact=false
			elif masks.has(node) and masks[node]!=node.layers:exact=false
	for light:Light3D in lights:
		if not is_instance_valid(light) or light.shadow_enabled!=lights[light]:exact=false
	barrel_render_controls.append({"owner":"lab/"+pose+"/check","camera":str(camera.global_position),
		"eye":str(eye),"groups":counts,"restored":exact,"difference":diff,"repeat":repeat})
	if not exact:failures.append("Lab visibility restoration failed at "+pose)
	print("PERFORMANCE_VIEW ",pose," ",camera.global_position," max pixel difference ",diff.max)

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
	# A decorated window can lose pixels to the desktop work area. Use the
	# private 1080p desktop without changing the player's saved preference.
	if "--isolated-render" in OS.get_cmdline_user_args() and DisplayServer.screen_get_size()==Vector2i(1920,1080):
		preload("res://addons/presentation/fullscreen_policy.gd").set_fullscreen(root,true,false)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--check-evidence-dir="):output=arg.trim_prefix("--check-evidence-dir=")
		if arg.begins_with("--gameplay-source-slot="):slot=arg.trim_prefix("--gameplay-source-slot=")
		if arg.begins_with("--lab-seconds="):seconds=float(arg.trim_prefix("--lab-seconds="))
		if arg.begins_with("--lab-pacing="):pacing=arg.trim_prefix("--lab-pacing=")
		if arg.begins_with("--lab-start="):route_start=arg.trim_prefix("--lab-start=")
		if arg=="--lab-look-around":look_around=true
		if arg=="--lab-settlement-turn":settlement_turn=true
		if arg=="--lab-turn-sweeps":turn_sweeps=true
		if arg=="--lab-building-front":building_front=true
		if arg=="--lab-sprint-jump":sprint_jump=true
		if arg=="--lab-respawn-before-route":respawn_before_route=true
		if arg=="--lab-diagnostic":diagnostic=true
		if arg=="--lab-actor-body-profile":actor_body_profile=true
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
	# Never infer the expected policy from the viewport. A project or preset
	# regression would silently make the expensive streamed index the baseline.
	var occlusion_control:=OS.get_cmdline_user_args().has("--lab-occlusion-cost-control")
	var original_occlusion:=root.use_occlusion_culling
	requested_occlusion=occlusion_control or occlusion_publication_control
	if requested_occlusion:root.use_occlusion_culling=true
	elif original_occlusion:failures.append("Gameplay inherited enabled occlusion before world startup")
	game=WalkingWorld.new();game.name="TerraForest";game.temporary_world=true;game.max_fps=60;game.background_fps=60;root.add_child(game)
	if diagnostic:game.terrain.stage_measured.connect(count_refills)
	if not await ready_within(func():return not game.terrain.latest_error.is_empty() or (not game.loading_active and not game.needs_floor_spawn),90):await fail_setup("Source world load timeout");return
	if not game.terrain.latest_error.is_empty():await fail_setup("Source world load failed: "+game.terrain.latest_error);return
	if root.use_occlusion_culling!=requested_occlusion or bool(game.structures.blocks.occlusion_stats().get("enabled",false))!=requested_occlusion:
		failures.append("World did not honor the host viewport occlusion setting")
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
	game.yaw=approach_heading()
	# Non-landmark departures start by backing along the checked clear path.
	if sprint_jump and not building_front:game.yaw+=PI
	game.player.rotation.y=game.yaw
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
		var collections:Dictionary=game.structures.all_model_collections()
		for asset:String in collections:
			collections[asset].changed.connect(_model_changed.bind(asset))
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
	presentation["threaded_cull_minimum_instances"]=ProjectSettings.get_setting_with_override("rendering/limits/spatial_indexer/threaded_cull_minimum_instances")
	presentation["worker_pool_max_threads"]=ProjectSettings.get_setting_with_override("threading/worker_pool/max_threads")
	presentation["logical_processors"]=OS.get_processor_count()
	if OS.get_cmdline_user_args().has("--performance-lab"):
		if OS.has_feature("editor") and OS.has_feature("windows"):
			var menu:CanvasLayer=game.session_menu
			var dialog:ConfirmationDialog=menu._lab_dialog()
			var choices:OptionButton=dialog.find_child("Scenario",true,false)
			if menu.find_child("PerformanceLab",true,false)==null or menu._lab_available() or choices==null or choices.item_count!=7:
				failures.append("Developer lab missing or available on a temporary world")
			dialog.free()
		presentation["processor"]=OS.get_processor_name()
		presentation["msaa_3d"]=root.msaa_3d
		presentation["camera_far"]=game.camera.far
		presentation["fov"]=game.camera.fov
		presentation["building_lod"]=game.structures.blocks.is_geometry_lod_enabled()
	for argument:String in OS.get_cmdline_user_args():
		if argument.begins_with("--lab-cull-min="):
			presentation["cull_control_requested"]=true
			if int(presentation.threaded_cull_minimum_instances)!=argument.trim_prefix("--lab-cull-min=").to_int():failures.append("Renderer culling override was not loaded before startup")
		if argument.begins_with("--lab-worker-threads="):
			presentation["cull_control_requested"]=true
			if int(presentation.worker_pool_max_threads)!=argument.trim_prefix("--lab-worker-threads=").to_int():failures.append("Engine worker override was not loaded before startup")
	presentation["debug_build"]=OS.is_debug_build()
	presentation["focused_at_measurement_start"]=root.has_focus()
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
	if not OS.get_cmdline_user_args().has("--isolated-render"):DisplayServer.window_move_to_foreground()
	root.focus_entered.connect(focus_entered_sample);root.focus_exited.connect(focus_exited_sample)
	game.session_menu.set_open(false)
	collision_start=model_collision_totals()
	# One untimed frame establishes the boundary; every subsequent interval counts.
	await RenderingServer.frame_post_draw
	presentation["focused_at_measurement_start"]=root.has_focus()
	readiness_start_stats=game.structures._queries.readiness_cache_stats().duplicate(true)
	if (OS.get_cmdline_user_args().has("--model-material-clusters") or OS.get_cmdline_user_args().has("--model-view-buckets")):
		material_cluster_start_stats=game.structures._model_horizon.get_meta("model_material_cluster_stats",{}).duplicate(true)
	cover_check = "--lab-check-cover" in OS.get_cmdline_user_args()
	if cover_check:
		var cover = game.ground_cover
		cover_stats = {"enabled": cover.reuse_retired_cells, "hits": -cover.reuse_hits,
			"requests": -cover.surface_batches, "rejected": -cover.rejected_batches,
			"samples": 0, "near": 0, "missing": 0, "peak_resident": 0}
	previous=game.player.position;capture_start=previous;stamp=Time.get_ticks_usec();start_stamp=stamp;stage_ms=0.0
	# Observers also ran in the untimed boundary frame; none of that work belongs
	# to the first recorded interval.
	physics_us=0;physics_steps=0;boundary_probe_us=0;frame_stages.clear()
	if diagnostic:
		terrain_work={"start":terrain_progress(),"max_queued":0,"steps":[]}
		for i in 3:terrain_work.steps.append({"frames":0,"staging_ms":0.0,"attach_ms":0.0,"heavy":0,"late_heavy":0})
		game.zombies.navigator.take_motion_profile()
		readiness_profile.clear();readiness_totals.clear()
		game.structures._queries.set_readiness_profiling(readiness_detail);native_readiness_totals.clear()
		prior_work=sample_work();boundary_probe_us=0
	if "--lab-canopy-control" in OS.get_cmdline_user_args():
		canopy_node=game.get_node_or_null("CanopyShadows")
		if canopy_node!=null:canopy_count=canopy_node.rebuilds
		else:failures.append("Canopy renderer unavailable")
	recording=true
	if sprint_jump:
		await measure_sprint_jump()
	elif building_front:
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
	if settlement_turn:await measure_settlement_turn()
	if actions:await measure_actions()
	recording=false
	if cover_check:
		cover_stats.hits += game.ground_cover.reuse_hits
		cover_stats.requests += game.ground_cover.surface_batches
		cover_stats.rejected += game.ground_cover.rejected_batches
		cover_stats.retained = game.ground_cover._retired_cells.size()
	# Check cumulative publication before any frozen comparison changes the view.
	if occlusion_mismatch_frame>=0 or root.use_occlusion_culling!=requested_occlusion:
		failures.append("Viewport occlusion disagreed with the requested policy during movement")
	if not requested_occlusion:
		var blocks:Dictionary=game.structures.blocks.occlusion_stats()
		if blocks.get("enabled",false) or int(blocks.get("published",0))>0:
			failures.append("Gameplay enabled or published streamed building occluders")
		if game.terrain.occlusion.uploads!=0:
			failures.append("Gameplay published streamed terrain occluders")
	if diagnostic:terrain_work["end"]=terrain_progress()
	if (OS.get_cmdline_user_args().has("--model-material-clusters") or OS.get_cmdline_user_args().has("--model-view-buckets")):
		material_cluster_route_stats=game.structures._model_horizon.get_meta("model_material_cluster_stats",{}).duplicate(true)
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
	if "--lab-canopy-control" in OS.get_cmdline_user_args():await canopy_control()
	if "--lab-shadow-owners" in OS.get_cmdline_user_args():
		if not settlement_turn or render_trace==null or not render_trace.gpu_enabled or not RenderingServer.is_on_render_thread():
			failures.append("Shadow control requires GPU timestamps on the main thread after a settlement turn")
		else:await compare_shadow_owners()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--lab-layers="):
			await lab_layers(arg.trim_prefix("--lab-layers=").split(",",false))
	if readiness_control:compare_readiness_queries()
	if occlusion_publication_control:await compare_occlusion_publication()
	if pacing_control:await compare_pacing()
	if occlusion_control:await lab_layers(PackedStringArray(),true)
	if requested_occlusion:root.use_occlusion_culling=original_occlusion
	if OS.get_cmdline_user_args().has("--lab-spatial-model-cost-control"):await compare_spatial_model_cost()
	if OS.get_cmdline_user_args().has("--lab-material-share-cost-control"):await compare_material_share_cost()
	if OS.get_cmdline_user_args().has("--lab-model-draw-cost-control"):await compare_model_draw_cost()
	if OS.get_cmdline_user_args().has("--lab-model-shadow-control"):await compare_model_shadows()
	if render_control:await frozen_render_control()
	if mesh_cache_control:await compare_mesh_cache()
	if barrel_render_control:await compare_barrel_rendering()
	if OS.get_cmdline_user_args().has("--lab-cover-render-control"):await compare_cover_rendering()
	if OS.get_cmdline_user_args().has("--lab-material-cluster-control"):await compare_material_clusters()
	if OS.get_cmdline_user_args().has("--lab-ground-owner-control"):await compare_ground_owners()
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
	if root.focus_entered.is_connected(focus_entered_sample):root.focus_entered.disconnect(focus_entered_sample)
	if root.focus_exited.is_connected(focus_exited_sample):root.focus_exited.disconnect(focus_exited_sample)
	if is_instance_valid(observer):observer.free()
	if callback_probe != null:callback_probe.detach();callback_probe.free();callback_probe=null
	if process_probe != null:process_probe.detach();process_probe.free();process_probe=null
	if not source_hash.is_empty() and FileAccess.get_sha256(source_file)!=source_hash:failures.append("Canonical save changed")
	if overflow:failures.append("Recorder capacity exceeded; run invalid")
	if invalid_play_frames>0:failures.append("Route entered invalid gameplay state")
	if not setup_failed and travelled<40.0:failures.append("Insufficient physical traversal")
	samples.resize(sample_count*COLUMNS.size())
	var raw:=samples.to_byte_array()
	var digest:=HashingContext.new();digest.start(HashingContext.HASH_SHA256)
	if not raw.is_empty():digest.update(raw)
	var raw_hash:=digest.finish().hex_encode()
	var compressed:=raw.compress(FileAccess.COMPRESSION_DEFLATE)
	if compressed.size()>1536*1024:push_error("Evidence exceeds admitted binary bound");quit(1);return
	FileAccess.open(output.path_join("walking.frames.zlib"),FileAccess.WRITE).store_buffer(compressed)
	var result:Dictionary={"schema":1,"columns":COLUMNS,"dtype":"little-endian float64","frames":sample_count,"raw_bytes":raw.size(),"sha256":raw_hash,"diagnostic":diagnostic or OS.get_cmdline_user_args().has("--lab-stack-sample"),"pacing":pacing,"requested_seconds":seconds,"slot":slot,"save_sha256":source_hash,"failures":failures,"overflow":overflow,"travelled_m":travelled,"start":str(capture_start),"end":str(previous),"physics_frames":physics_frames,"grounded_frames":grounded_frames,"invalid_play_frames":invalid_play_frames,"phases":phases,"preparation":preparation,"presentation":presentation,"route":"Saved pose or one untimed setup teleport to the selected destination; normal pause while settling; choose clear departure; W walk, W turn, D strafe; no teleport, actor/collision/streaming suppression during measurement.","budget_ms":1000.0/61.0,"critical_ms":1000.0/60.0,"headroom_ms":0.8*1000.0/61.0,"notes":"Missing diagnostic counters are -1; delayed GPU/render values are not matched to the current frame. Thread CPU time is coarse. Phase wall times overlap subsystem timings; never sum them. All walking frames retained; no outlier removal."}
	if OS.get_cmdline_user_args().has("--lab-separate-render-control"):
		result.diagnostic=true
		result["render_thread_control"]="separate; post-draw callback is deferred to main thread, so phase markers are not synchronous drawing scopes"
	result["external_stack_sampling"]=OS.get_cmdline_user_args().has("--lab-stack-sample")
	result["actor_body_profile"]=actor_body_profile
	result["model_readiness_cache_stats"]=game.structures._queries.readiness_cache_stats()
	result["model_readiness_cache_start"]=readiness_start_stats
	if presentation.get("cull_control_requested",false):result.diagnostic=true
	if OS.get_cmdline_user_args().has("--model-readiness-envelope"):
		result.diagnostic=true;result["model_readiness_envelope"]=true
	if OS.get_cmdline_user_args().has("--structure-readiness-cache"):
		result.diagnostic=true;result["model_readiness_cache_control"]=true
	if OS.get_cmdline_user_args().has("--disable-model-readiness-cache"):
		result.diagnostic=true;result["model_readiness_cache_control"]=false
	if OS.get_cmdline_user_args().has("--shared-single-surfaces"):
		result.diagnostic=true;result["shared_single_surfaces"]=true
	if OS.get_cmdline_user_args().has("--opaque-cover-control") or OS.get_cmdline_user_args().has("--lab-cover-render-control"):
		result.diagnostic=true;result["opaque_cover_control"]=OS.get_cmdline_user_args().has("--opaque-cover-control")
	if OS.get_cmdline_user_args().has("--model-individual-draws"):
		result.diagnostic=true;result["individual_model_control"]=true
	if OS.get_cmdline_user_args().has("--model-shadow-batches"):
		result["model_shadow_batches"]=game.structures.model_horizon_stats()
		if not result.model_shadow_batches.shadow_batches_enabled or result.model_shadow_batches.shadow_batch_pages==0:
			failures.append("Expected active model shadow batches")
	for argument:String in OS.get_cmdline_user_args():
		if argument.begins_with("--model-render-page-span="):
			result.diagnostic=true;result["model_render_page_span"]=argument.trim_prefix("--model-render-page-span=").to_int()
	result["window_focus_events"]=focus_events
	result["focused_at_measurement_end"]=root.has_focus()
	if (OS.get_cmdline_user_args().has("--model-material-clusters") or OS.get_cmdline_user_args().has("--model-view-buckets")):
		result.diagnostic=true;result["material_model_clusters"]=material_cluster_route_stats
		result["material_model_clusters_start"]=material_cluster_start_stats
	result["worst_frame_details"]=detailed_frames
	if cover_check: result["ground_cover_reuse"] = cover_stats
	if diagnostic:result["terrain_work"]=terrain_work
	if diagnostic:result["model_change_peaks"]=_model_change_peaks
	result["population_worst_frames"]=population_frames
	var admissions:Array=game.zombies.population.admission_trace
	result["population_admissions"]=admissions.slice(maxi(0,admissions.size()-32))
	result["actions_requested"]=actions
	result["actions"]=action_results
	result["barrel_render_controls"]=barrel_render_controls
	result["barrel_model_inventory"]=barrel_model_inventory
	result["barrel_occlusion"]=barrel_occlusion
	result["block_occlusion"]=game.structures.blocks.occlusion_stats() if is_instance_valid(game.structures.blocks) else {}
	result["occlusion_policy"]={"requested":requested_occlusion,"first_mismatch_frame":occlusion_mismatch_frame}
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
	if render_trace!=null:
		result["late_render_matches"]={"columns":["process_frame","device_frame","begin_cpu_us","end_cpu_us","gpu_span_ns","largest_cpu_gap_us","after","before"],
			"rows":late_render_markers,"overflow":late_render_overflow}
	result["render_marker_stats"]=render_marker_stats
	result["render_profile_stdout_suppressed"]=OS.get_cmdline_user_args().has("--lab-quiet-profile")
	result["render_marker_scope"]="Completed-device CPU/GPU marker gaps. CPU bounds match absolute recorded draw intervals, never the observing frame; GPU clock is independent. At most 96 device frames ranked by matched draw, CPU gap or optional GPU span; eight gaps each. Diagnostic profiling changes overhead."
	result["respawn_before_route"]=respawn_before_route
	result["survey"]={"draw_calls":survey_draws,"view":str(survey_view),"scope":"Ordinary full turn; optional frozen controls use the highest observed draw-count angle. Draw counts are delayed by the engine; this is a framing choice, not matched-frame GPU attribution."}
	if actions:result["requested_seconds"]=seconds+25.0
	result["route_start"]=route_start
	if not canopy_windows.is_empty():
		result["canopy_changes"]=canopy_changes
		result["canopy_overflow"]=canopy_overflow
		result["canopy_windows"]=canopy_windows
		result["canopy_views"]=canopy_views
	if settlement_turn:result["settlement_turn"]=true
	result["building_front"]=building_front
	result["route"]="Start at %s; normal pause while settling; choose clear departure; W walk, W turn, D strafe; no teleport, actor/collision/streaming suppression during measurement."%route_start
	if building_front:result["route"]="Start on the landmark street facing the building; D then A strafe, S retreat; no teleport, actor/collision/streaming suppression during measurement."
	if sprint_jump:
		result["sprint_jump"]=true
		result["jump_presses"]=jump_presses
		result["route"]="Three physical Shift+S / Shift+W passes with repeated Space presses, fixed heading and ordinary collisions."
	if settlement_turn:
		result["requested_seconds"]=seconds+8.0
		result["route"]+=" Back up 10 m on foot and turn at eye level for eight seconds."
	if turn_sweeps:
		result["turn_sweeps"]=true
		result["requested_seconds"]=seconds+32.0
		result["route"]+=" Reverse direction three more times, eight seconds per full turn."
		if render_trace!=null and render_trace.gpu_enabled:
			result["turn_markers"]={"columns":["frame","device","split_gap_us","next_light","lights","light_us","begin_us","end_us","gpu_ns"],
				"rows":turn_markers,"overflow":turn_overflow}
	result["post_route_render_control"]=render_controls
	if not shadow_windows.is_empty():
		result["shadow_owners"]={"columns":["device","gpu_ns","omni_ns","sun_spot_ns","opaque_ns","draws","primitives"],"windows":shadow_windows}
	result["mesh_cache_control"]=mesh_cache_result
	result["model_transform_cache_control"]=model_cache_result
	FileAccess.open(output.path_join("walking.json"),FileAccess.WRITE).store_string(JSON.stringify(result,"\t"))
	if is_instance_valid(game):game.shutdown_requested=true;await game.terrain.shutdown_after_edits();game.free();await process_frame
	# Quiet engine profiling keeps errors on stderr. Preserve the completion
	# marker there too; all preparation and measured frames remain in the JSON.
	if OS.get_cmdline_user_args().has("--lab-quiet-profile"):
		printerr("WALKING_LAB_COMPLETE frames=",sample_count," validity_failures=",failures.size())
	else:print("WALKING_LAB_COMPLETE frames=",sample_count," validity_failures=",failures.size())
	quit(0 if failures.is_empty() else 1)
