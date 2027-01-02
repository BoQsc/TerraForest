# SPDX-License-Identifier: 0BSD
extends SceneTree
const Capture=preload("res://tests/coop_capture.gd")
var failures:=0
var assertions:=0
var admission_trace:Array=[]
var motion_control_port:=0

# Test-only. Aggregate existing native job timings until admission, never log
# individual tiles or poll native state from the interactive game.
class EntryMeasure extends RefCounted:
	var stream:WeakRef
	var jobs:Dictionary={}
	var phases:Dictionary={}
	var previous:=""
	var since:=0
	var peak_gap_ms:=0
	var local_population_started:=false
	var covered_frames:=0
	var restored_frames:=0
	var uncovered_render_disabled:=false
	var priority_frames:=0
	var ordinary_frames:=0
	var last_job_ms:=0
	func observe(scene:Node,now:int)->void:
		if scene==null or scene.scene_file_path!="res://demo/world.tscn":return
		if stream==null:
			stream=weakref(scene.terrain)
			scene.terrain.work_measured.connect(on_work)
		var phase:String="Scene setup" if not scene.startup_complete else scene.loading_stage_text if scene.loading_active else "Admission"
		if scene.startup_complete and scene.model_paging!=null:
			var radius:float=scene.model_paging.last_state.get("arrival_radius",0.0)
			if radius==64.0:priority_frames+=1
			elif radius==384.0:ordinary_frames+=1
		if scene.get_viewport().disable_3d:
			covered_frames+=1
			if not scene.loading_active or not scene.loading_layer.visible:uncovered_render_disabled=true
		elif covered_frames>0 and scene.loading_active:restored_frames+=1
		if scene.startup_complete and scene.zombies.population.last_focus.is_finite():local_population_started=true
		transition(phase.get_slice(" - ",0),now)
	func transition(phase:String,now:int)->void:
		if phase==previous:return
		if not previous.is_empty():phases[previous]=phases.get(previous,0)+now-since
		previous=phase;since=now
	func on_work(event:Dictionary)->void:
		if event.kind!="mesh":return
		var size:int=event.key[2]
		if not jobs.has(size):jobs[size]={"count":0,"cancelled":0,"worker_ms":0,"bytes":0,"triangles":0,"columns":0,"pipelined":0}
		var row:Dictionary=jobs[size]
		row.count+=1
		if event.cancelled:row.cancelled+=1;return
		if event.worker_ms!=null:row.worker_ms+=roundi(event.worker_ms)
		if event.bytes!=null:row.bytes+=event.bytes
		if event.triangles!=null:row.triangles+=event.triangles
		row.columns+=event.region_parts
		var now:=Time.get_ticks_msec()
		if last_job_ms>0:peak_gap_ms=maxi(peak_gap_ms,now-last_job_ms)
		last_job_ms=now
		var stages:Dictionary=event.region_stages
		for key:String in ["build_us","read_us","write_us","key_us","decode_us","recipes_us","light_us","parallel_columns"]:
			if stages.has(key):row[key]=row.get(key,0)+stages[key]
		if stages.has("pipeline"):
			row.pipelined+=1
			for key:String in ["snapshot_us","wait_us","shade_us","encode_us","total_us","geometry_cpu_us"]:
				row[key]=row.get(key,0)+stages.pipeline[key]
	func finish()->void:
		if stream==null:return
		transition("",Time.get_ticks_msec())
		var terrain:Node=stream.get_ref()
		if terrain!=null:terrain.work_measured.disconnect(on_work)
		print("COOP_ENTRY_WORK ",JSON.stringify({"phases_ms":phases,"mesh_jobs_by_size":jobs,"peak_delivery_gap_ms":peak_gap_ms,"priority_frames":priority_frames,"ordinary_frames":ordinary_frames}))

# Opt-in, moving client only. Partition process-to-process intervals. The
# trailing gap includes frame pacing and the next physics pass. GPU timings
# refer to older work and cannot attribute a stall to this particular frame.
class WalkTrace extends Node:
	var view:RID
	var scene:WeakRef
	var start_us:=0
	var callbacks_end:=0
	var draw_begin:=0
	var draw_end:=0
	var physics_begin:=0
	var physics_us:=0
	var physics_count:=0
	var count:=0
	var over_budget:=0
	var skipped:=0
	var worst:Dictionary={}
	var totals:Dictionary={}
	var stages:Dictionary={}
	var stage_max:Dictionary={}
	func begin(tree:SceneTree,game:Node)->void:
		scene=weakref(game)
		process_priority=1000000
		process_physics_priority=1000000
		tree.root.add_child(self)
		view=tree.root.get_viewport_rid()
		RenderingServer.viewport_set_measure_render_time(view,true)
		tree.physics_frame.connect(_physics_begin)
		tree.process_frame.connect(_boundary)
		RenderingServer.frame_pre_draw.connect(_pre_draw)
		RenderingServer.frame_post_draw.connect(_post_draw)
		game.terrain.stage_measured.connect(_stage)
	func _physics_begin()->void:
		physics_begin=Time.get_ticks_usec()
	func _physics_process(_delta:float)->void:
		if physics_begin>0:
			physics_us+=Time.get_ticks_usec()-physics_begin
			physics_count+=1
			physics_begin=0
	func _process(_delta:float)->void:
		callbacks_end=Time.get_ticks_usec()
	func _pre_draw()->void:
		draw_begin=Time.get_ticks_usec()
	func _post_draw()->void:
		draw_end=Time.get_ticks_usec()
	func _stage(label:String,ms:float)->void:
		stages[label]=stages.get(label,0)+roundi(ms*1000)
	func _boundary()->void:
		var now:=Time.get_ticks_usec()
		if start_us>0:
			if start_us<=callbacks_end and callbacks_end<=draw_begin and draw_begin<=draw_end and draw_end<=now:
				var span:=now-start_us
				var data:={"frame":span,"callbacks":callbacks_end-start_us,"before_draw":draw_begin-callbacks_end,
					"draw":draw_end-draw_begin,"tail":now-draw_end,"physics":physics_us,"ticks":physics_count,
					"gpu_delayed":roundi(RenderingServer.viewport_get_measured_render_time_gpu(view)*1000),
					"render_cpu_delayed":roundi(RenderingServer.viewport_get_measured_render_time_cpu(view)*1000),
					"draw_calls":int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))}
				count+=1
				if span>16393:over_budget+=1
				for key:String in data:totals[key]=totals.get(key,0)+data[key]
				for label:String in stages:stage_max[label]=maxi(stage_max.get(label,0),stages[label])
				if span>worst.get("frame",0):
					worst=data
					worst["stage"]=largest(stages)
					worst["draw_pipelines"]=int(Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_DRAW))
					worst["frame_id"]=Engine.get_process_frames()
			else:skipped+=1
		start_us=now
		physics_us=0
		physics_count=0
		stages.clear()
	func largest(values:Dictionary)->Dictionary:
		var best:=""
		for key:String in values:
			if values[key]>values.get(best,0):best=key
		return {best:values[best]} if not best.is_empty() else {}
	func finish(tree:SceneTree)->void:
		tree.physics_frame.disconnect(_physics_begin)
		tree.process_frame.disconnect(_boundary)
		RenderingServer.frame_pre_draw.disconnect(_pre_draw)
		RenderingServer.frame_post_draw.disconnect(_post_draw)
		RenderingServer.viewport_set_measure_render_time(view,false)
		var game:Node=scene.get_ref()
		if game!=null:game.terrain.stage_measured.disconnect(_stage)
		print("COOP_WALK_TRACE ",JSON.stringify({"samples":count,"misses":over_budget,"incomplete":skipped,
			"totals_us":totals,"worst_us":worst,"peak_stage_us":largest(stage_max),"cap":Engine.max_fps}))
		queue_free()

class WalkMeasure extends RefCounted:
	# Test-only bounded cadence; one summary after a normal-input walk.
	var gaps:=PackedInt64Array()
	var started:=0
	var last:=0
	var physics:=0
	var draws:=0
	var owner:WeakRef
	var world:WeakRef
	var before:Dictionary={}
	var truncated:=false
	var peak_visual_residual:=0.0
	var peak_visual_offset:=Vector3.ZERO
	var control:PacketPeerUDP
	var identity:=""
	var trace:WalkTrace
	func start(tree:SceneTree,game:Node,control_port:int=0)->bool:
		for provider:Dictionary in game.package_context.packages.entries("replication.source"):
			if "native_owner" in provider.value and provider.value.native_owner!=null and provider.value.native_owner.is_class("NativePlayerReplica"):
				owner=weakref(provider.value.native_owner);before=provider.value.native_owner.stats();break
		if owner==null:return false
		world=weakref(game)
		if OS.get_cmdline_user_args().has("--coop-walk-trace"):
			trace=WalkTrace.new()
			trace.begin(tree,game)
		started=Time.get_ticks_usec();last=started;physics=Engine.get_physics_frames();draws=Engine.get_frames_drawn()
		if control_port>0:
			control=PacketPeerUDP.new();control.set_dest_address("127.0.0.1",control_port)
			identity="%d:%d"%[OS.get_process_id(),started]
			control.put_packet(JSON.stringify({"kind":"walk_start","id":identity}).to_utf8_buffer())
		tree.process_frame.connect(sample)
		return true
	func sample()->void:
		var now:=Time.get_ticks_usec()
		if gaps.size()<8192:gaps.append(now-last)
		else:truncated=true
		last=now
		var game:Node=world.get_ref() if world!=null else null
		if game!=null and "player_view" in game:
			var residual:Vector3=game.player_view.correction_offset
			if residual.length()>peak_visual_residual:peak_visual_residual=residual.length();peak_visual_offset=residual
	func finish(tree:SceneTree,reached:bool)->void:
		tree.process_frame.disconnect(sample)
		if trace!=null:trace.finish(tree)
		gaps.sort()
		var native:RefCounted=owner.get_ref() if owner!=null else null
		var after:Dictionary=native.stats() if native!=null else {}
		if control!=null:
			control.put_packet(JSON.stringify({"kind":"walk_finish","id":identity}).to_utf8_buffer());control.close();control=null
		print("COOP_WALK_OFFSET ",JSON.stringify({"id":identity,"peak_vector":str(peak_visual_offset)}))
		var game:Node=world.get_ref() if world!=null else null
		if game!=null:
			for provider:Dictionary in game.package_context.packages.entries("game.session"):
				var adapter:RefCounted=provider.value._adapter()
				if adapter==null or adapter._socket==null:continue
				var link:ENetPacketPeer=adapter._socket.get_peer(1)
				if link==null or not link.is_active():continue
				var transport:Dictionary={}
				for label:String in ClassDB.class_get_enum_constants("ENetPacketPeer","PeerStatistic"):
					transport[label]=link.get_statistic(ClassDB.class_get_integer_constant("ENetPacketPeer",label))
				print("COOP_WALK_LINK ",JSON.stringify({"id":identity,"statistics":transport}))
		print("COOP_WALK_MEASURE ",JSON.stringify({"elapsed_ms":float(Time.get_ticks_usec()-started)/1000.0,"reached":reached,"main_frames":gaps.size(),"main_frame_p99_ms":float(gaps[int(ceil(gaps.size()*.99))-1])/1000.0 if not gaps.is_empty() else 0.0,"main_frame_max_ms":float(gaps[-1])/1000.0 if not gaps.is_empty() else 0.0,"physics_ticks":Engine.get_physics_frames()-physics,"rendered_frames":Engine.get_frames_drawn()-draws,"corrections":int(after.get("corrections",0))-int(before.get("corrections",0)),"replayed_steps":int(after.get("replays",0))-int(before.get("replays",0)),"largest_correction_before":before.get("largest_correction",0),"largest_correction_after":after.get("largest_correction",0),"peak_visual_residual_m":peak_visual_residual,"owner_retired":native==null,"samples_truncated":truncated,"scope":"One-computer isolated rendered ensemble, normal walking and authority settling; main-frame intervals differ from draw cadence. Cumulative correction maxima; residual is the sampled applied camera offset, not raw correction size. No foreground/device performance qualification."}))
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	assertions+=1
	if not ok:failures+=1
	print("PASS " if ok else "FAIL ",label)
func join_status(message:String)->void:
	print("PUBLIC_JOIN_PHASE ",message)
	if "timed out" not in message:return
	var game:Node=current_scene
	if game==null or game.scene_file_path!="res://demo/world.tscn" or not game.startup_complete:return
	print("PUBLIC_JOIN_STAGE ",game.loading_stage_text," · ",game.loading_work_text)
	var snapshot:Dictionary=preload("res://addons/world_runtime/loading_diagnostics.gd").snapshot(game)
	snapshot.world.erase("save_path");snapshot.world.erase("derived_cache_path")
	print("PUBLIC_JOIN_READINESS ",JSON.stringify(snapshot))
func run()->void:
	var path:=""
	for value:String in OS.get_cmdline_user_args():
		if value.begins_with("--coop-client-config="):path=value.trim_prefix("--coop-client-config=")
	var config:Variant=JSON.parse_string(FileAccess.get_file_as_string(path))
	if not config is Dictionary:quit(2);return
	motion_control_port=int(config.get("motion_control_port",0))
	var owned:String=config.owned
	# This process must have independent empty userdata, like computer B.
	check(OS.get_user_data_dir().replace("\\","/").begins_with(owned.replace("\\","/")),"client userdata is isolated before opening the normal browser")
	if failures:quit(1);return
	check(not DirAccess.dir_exists_absolute("user://worlds"),"empty client has no personal world or host save copy")
	var loader:=preload("res://addons/world_runtime/world_session.gd").obtain(self)
	var observation:={"status":""}
	loader.public_join_changed.connect(func(message:String):observation.status=message)
	loader.public_join_changed.connect(join_status)
	await process_frame
	loader.session_cache_directory=owned.path_join("cache")
	check(change_scene_to_file("res://demo/worlds.tscn")==OK,"client opens the actual normal world browser")
	await scene_changed;await process_frame
	if config.get("local_view_control",false):
		OS.set_environment("TF_M07_INVITATION","")
		await local_view_control(loader,config)
		return
	if config.get("compatibility_refusal","")=="incompatible":
		if not await install_incompatible_source(loader,String(config.required_source_archive)):quit(1);return
	elif config.get("compatibility_refusal","")=="missing":
		check(not DirAccess.dir_exists_absolute("user://addons/"+preload("res://tests/coop_source_pack.gd").FOLDER),"missing-required-source client starts without that local addon folder")
	var cache_present_before:=DirAccess.dir_exists_absolute(owned.path_join("cache"))
	var join_started:=Time.get_ticks_msec()
	if config.get("public_water_regions",false):ProjectSettings.set_setting("terraforest/test_public_water_regions",true)
	if config.get("partial_water_view",false):ProjectSettings.set_setting("terraforest/test_partial_water_view",true)
	var joined:Dictionary=loader.begin_public_join("127.0.0.1",int(config.port),OS.get_environment("TF_M07_INVITATION"))
	OS.set_environment("TF_M07_INVITATION","")
	check(joined.ok,"normal browser starts production join without a local world")
	if loader._joining_service!=null:
		var pending_service:RefCounted=loader._joining_service
		var adapter:RefCounted=pending_service._adapter()
		var service_probe:WeakRef=weakref(pending_service)
		var control_kind:int=adapter.session_constants().SESSION
		adapter.session_packet.connect(func(_peer:int,packet:Dictionary):
			var observed:RefCounted=service_probe.get_ref()
			if observed==null or packet.kind!=control_kind:return
			var decoded:Dictionary=preload("res://addons/addon_network_peer/wire.gd").decode_value(packet.body)
			if not decoded.get("ok",false) or not decoded.value is Array or decoded.value.is_empty() or not decoded.value[0] is String:return
			admission_trace.append({"control":String(decoded.value[0]).left(32),"time_ms":Time.get_ticks_msec(),"mode":observed.mode})
			if admission_trace.size()>16:admission_trace.pop_front())
		loader._joining_service.connection_failed.connect(func(reason:String):
			print("PRODUCTION_CLIENT_ABORT ",reason.left(256))
			var observed:RefCounted=service_probe.get_ref()
			if observed!=null:print("PRODUCTION_ADMISSION_TRACE ",JSON.stringify({"mode":observed.mode,"deadline_remaining_ms":observed._deadline-Time.get_ticks_msec(),"catalog_received":observed._catalog.size(),"catalog_expected":observed._catalog_expected,"view_received":observed._view_received,"view_ready":observed._view_ready,"controls":admission_trace}))
			if not String(config.get("compatibility_refusal","")).is_empty():observe_required_source(loader,observation))
	if not String(config.get("compatibility_refusal","")).is_empty():
		await required_source_refusal(loader,String(config.compatibility_refusal),observation);return
	if config.get("cancel_water",false):
		await cancel_water_preparing(loader)
		return
	if config.get("cancel_preparing",false):
		await cancel_download(loader,true)
		return
	if config.get("cancel_download",false):
		await cancel_download(loader)
		return
	var deadline:=Time.get_ticks_msec()+240000
	var next_diagnostic:=Time.get_ticks_msec()+15000
	var previous_join_frame:=Time.get_ticks_msec();var maximum_join_gap:=0
	var entry_measure:=EntryMeasure.new()
	while Time.get_ticks_msec()<deadline and loader._joining_service!=null and loader._joining_service.mode!="joined" and loader.last_error.is_empty():
		var join_frame:=Time.get_ticks_msec();maximum_join_gap=maxi(maximum_join_gap,join_frame-previous_join_frame);previous_join_frame=join_frame
		entry_measure.observe(current_scene,join_frame)
		if Time.get_ticks_msec()>=next_diagnostic:
			next_diagnostic=Time.get_ticks_msec()+15000
			var pending:RefCounted=loader._joining_service
			var facts:={"mode":pending.mode,"view":pending.view,"view_received":pending._view_received,"world_fence":pending._world_view_cursor,"view_ready":pending._view_ready,"frame_gap_max_ms":maximum_join_gap,"remaining_ms":deadline-join_frame,"scene_timings":loader.stage_timings}
			if pending._world_source!=null:facts.source=pending._world_source.status()
			if pending._world_joins.has(1) and pending._world_joins[1].get("flow")!=null:
				facts.transfer=pending._world_joins[1].flow.status()
				var offer:Dictionary=pending._world_joins[1].flow.offer();facts.offer={}
				for key:String in ["count","bytes","critical_bytes","manifest_bytes"]:facts.offer[key]=offer.get(key)
			if pending._world_joins.has(1) and pending._world_joins[1].get("history")!=null:facts.history=pending._world_joins[1].history.status()
			if pending._adapter()!=null:facts.transport=pending._adapter().session_stats()
			var scene:Node=current_scene
			if scene!=null and scene.scene_file_path=="res://demo/world.tscn":
				facts.startup={"stage":scene.startup_stage,"stages_ms":scene.startup_timings}
			if scene!=null and scene.scene_file_path=="res://demo/world.tscn" and scene.lakes.water!=null:
				if scene.loading_active:
					facts.loading=scene._additional_loading_diagnostics();facts.loading_work=scene.loading_work_text.left(256)
				var water:Dictionary=scene.lakes.statistics()
				facts.water={"projection":scene.lakes.session_projection,"public":water.get("public_regions",{}),"regions":water.regions,"dirty":water.dirty_meshes,"pending":water.pending_regions,"staged":water.staged_meshes,"batch_active":water.mesh_batch_active,"publish_pending":water.mesh_publish_pending,"published":water.published_mesh_batch,"ready":water.render_ready,"mesh_task":scene.lakes._mesh_task,"stage":scene.loading_stage_text}
			print("LIVE_REPLAY_FENCE ",JSON.stringify(facts))
		await process_frame
	entry_measure.finish()
	maximum_join_gap=maxi(maximum_join_gap,Time.get_ticks_msec()-previous_join_frame)
	var service:RefCounted=loader._joining_service
	check(service!=null and service.mode=="joined","same connection reaches shared play after downloaded scene preparation")
	if service==null or service.mode!="joined":print("PRODUCTION_JOIN_REFUSED ",observation.status," mode=",service.mode if service!=null else "closed"," elapsed_ms=",Time.get_ticks_msec()-join_started," frame_gap_max_ms=",maximum_join_gap," scene_timings=",JSON.stringify(loader.stage_timings))
	else:
		var game:Node=current_scene
		var gameplay_started:=Time.get_ticks_msec()
		var traffic_before:Dictionary=service._adapter().stats()
		check(game!=null and game.scene_file_path=="res://demo/world.tscn" and game.terrain.backend.public_cache!=null,"client enters the actual game scene on the verified session cache")
		check(loader.stage_timings.get("join_scene_ms",0)>0 and loader.stage_timings.get("join_prepared_assets",0)>0 and loader._join_scene==null and loader._join_assets==null and not loader._join_assets_busy,"the local scene preload releases its handles after the verified scene handoff")
		var bake=preload("res://addons/structures/render_bake.gd")
		var catalog:Dictionary=bake.receipt()
		check(not catalog.get("paths",[]).is_empty() and bake.hits>=catalog.paths.size(),"normal joined scene consumes the prepared object catalog from the ordinary launcher preflight")
		check(game.terrain.backend.readonly_snapshot and game.terrain.backend.generation_view and game.terrain.backend.world_seed==1703,"client restores authoritative saved terrain and read-only ownership")
		check(not game.persistence.location_baselines.state().ok,"public client has no private reset-baseline filesystem capability")
		var negotiated:bool=service._public_metadata.get("regional_water",false)
		if not config.get("public_water_regions",false) and not config.get("resume_profile",false):
			check(negotiated and game.terrain.backend.regional_water,"the normal generated-island join negotiates regional delivery without test overrides")
		if negotiated or config.get("public_water_regions",false):
			var public_water:Dictionary=game.lakes.statistics().get("public_regions",{})
			if negotiated or config.get("partial_water_view",false):
				check(public_water.get("projected",false) and public_water.get("partial",false) and public_water.get("view_ready",false) and game.lakes.water.is_public_region_ready(game.lakes.public_view_bounds()),"actual partial native view admits only authenticated local data/contact/surface publication")
				check(not public_water.get("complete",true) and game.lakes.water.statistics().deferred_regions>0,"actual local publication remains independent of genuinely deferred distant water owners")
			else:
				check(public_water.get("projected",false) and public_water.get("complete",false) and public_water.get("installed",0)>0 and not game.lakes.water.has_deferred_overlap(AABB(Vector3.ZERO,Vector3(2000,256,2000))),"actual public island uses bounded native water completion and retains full-water entry readiness")
		check(service.entity>0 and service._adapter().connected() and service._view_ready,"player admission follows native world and collision fences")
		check(not entry_measure.local_population_started and not game.zombies.population_enabled and game.zombies.residents.is_empty(),"a public client never scans or spawns a second resident population")
		check(service.activity!=null and service.activity.creatures.game==game,"the public view binds the host creature stream for this scene")
		if negotiated or config.get("partial_water_source",false):
			if negotiated and DisplayServer.get_name()!="headless":
				check(entry_measure.covered_frames>0 and entry_measure.restored_frames>=2 and not entry_measure.uncovered_render_disabled and not game.get_viewport().disable_3d,"rendered join skips only covered draws and restores 3D before the final readiness frames")
				var horizon:Dictionary=game.structures.blocks.distant_rendering_stats()
				check(horizon.get("max_visible_step_uploads",5)<=4 and horizon.max_step_uploads<=horizon.queue_result_limit and (horizon.mesh_chunks==0 or horizon.get("covered_uploads",0)>0),"distant publication uses bounded covered uploads and restores the ordinary visible limit")
				var paging:Dictionary=game.terrain.backend.native.residency_stats()
				check(paging.get("decoded_pages",65)<=64 and paging.get("region_reads",0)>0 and paging.get("storage_failures",1)==0,"shared terrain retains at most one full region of verified decoded pages")
				check(game.structure_prefabs.size()>4 and game.package_context.packages.changed.is_connected(game._refresh_package_prefabs) and is_instance_valid(game.prefab_preview.mesh),"the shared scene owns its template catalog and preview before admission")
				print("JOIN_RENDER_WORK ",JSON.stringify({"covered":entry_measure.covered_frames,"restored":entry_measure.restored_frames,"prepared_terrain_hits":game.terrain.backend.handoff_hits,"paging":paging,"derived":game.terrain.derived_metrics,"buildings":game.structures.blocks.distant_rendering_stats()}))
			check(loader._join_forest==null and loader.startup_forest_preparation==null and game.startup_forest_preparation.stats.get("published",false),"the verified scene owns and publishes the local forest preparation exactly once")
			check(game.structures.blocks.distant_rendering_stats().ready,"distant buildings are ready at shared play")
			print("REGIONAL_PREPARATION ",JSON.stringify({"local_population_started":entry_measure.local_population_started,"forest":game.startup_forest_preparation.stats}))
			var source_flow:Node=service._world_joins[1].get("flow") if service._world_joins.has(1) else null
			var source_offer:Dictionary=source_flow.offer() if source_flow!=null else {}
			var source_cache:Dictionary=game.terrain.backend.public_cache.state()
			check(not source_offer.is_empty() and int(source_offer.get("critical_bytes",0))>0 and int(source_offer.get("critical_bytes",0))<int(source_offer.get("bytes",0)) and source_cache.critical_ready and game.lakes.water.is_public_region_ready(game.lakes.public_view_bounds()),"actual optional-source entry still requires authenticated native local publication and every mandatory product")
			print("STREAMED_WATER_ENTRY ",JSON.stringify({"critical_bytes":source_offer.get("critical_bytes",0),"total_bytes":source_offer.get("bytes",0),"cache_complete":source_cache.get("complete",false),"cache_bytes":source_cache.get("bytes",0),"elapsed_ms":Time.get_ticks_msec()-join_started,"frame_gap_max_ms":maximum_join_gap,"scene_timings":loader.stage_timings,"startup_stages_ms":game.startup_timings,"water":game.lakes.statistics().get("public_regions",{})}))
		if config.get("warm_rejoin",false):
			check(warm_delivery(service,game,config,cache_present_before,join_started),"actual admitted cache publishes bounded native cold/warm delivery evidence")
		if config.get("container_contention",false) and not await normal_container_contention(service,game,config):
			await loader._cancel_public_join("Container contention validation failed")
			await process_frame;await process_frame
			print("COOP_JOIN_CLIENT assertions=",assertions," failures=",failures);quit(1);return
		if config.get("gathering_contention",false) and not await normal_gathering_contention(service,game,config):
			await loader._cancel_public_join("Gathering contention validation failed")
			await process_frame;await process_frame
			print("COOP_JOIN_CLIENT assertions=",assertions," failures=",failures);quit(1);return
		if config.get("tool_contention",false) and not await normal_tool_contention(service,game,config):
			await loader._cancel_public_join("Tool contention validation failed")
			await process_frame;await process_frame
			print("COOP_JOIN_CLIENT assertions=",assertions," failures=",failures);quit(1);return
		if config.get("observer",false):await observe_peer(service,game,config)
		else:
			if config.get("dedicated_pair",false):
				deadline=Time.get_ticks_msec()+90000
				while not FileAccess.file_exists(String(config.replay_oracle)+".observer_ready") and Time.get_ticks_msec()<deadline:await process_frame
				check(FileAccess.file_exists(String(config.replay_oracle)+".observer_ready"),"second independent client is playable before the first client's shared mutations")
				if not FileAccess.file_exists(String(config.replay_oracle)+".observer_ready"):
					# Retain the failed admission assertion; do not start dependent
					# gameplay after its peer failed and the host watchdog expires.
					await loader._cancel_public_join("Validation peer unavailable")
					await process_frame;await process_frame
					print("COOP_JOIN_CLIENT assertions=",assertions," failures=",failures);quit(1);return
			if config.get("moving_views",false) and not await moving_view_proof(service,game,config):
				await loader._cancel_public_join("Moving-view validation failed")
				await process_frame;await process_frame
				print("COOP_JOIN_CLIENT assertions=",assertions," failures=",failures);quit(1);return
			await profile_proof(service,game,config)
			if (config.get("crash_unacknowledged",false) or config.get("crash_before_publication",false)) and not config.get("resume_profile",false):
				if loader._joining_service!=null:await loader._cancel_public_join("Unacknowledged validation completed")
				await process_frame;await process_frame
				check(loader._joining_service==null and loader._public_cache==null and current_scene!=null and current_scene.scene_file_path=="res://demo/worlds.tscn","intentional host interruption returns through normal browser/cache/context cleanup")
				check(not DirAccess.dir_exists_absolute("user://worlds"),"intentional host interruption never creates or replaces a personal client world")
				print("COOP_JOIN_CLIENT assertions=",assertions," failures=",failures);quit(0 if failures==0 else 1);return
			if config.get("dedicated_pair",false):FileAccess.open(String(config.replay_oracle)+".client_completed",FileAccess.WRITE).store_8(1)
		if not is_instance_valid(game) or loader._joining_service==null or service.mode!="joined":
			check(false,"shared gameplay keeps its scene and authenticated connection through completion")
			print("COOP_JOIN_CLIENT assertions=",assertions," failures=",failures);quit(1);return
		if config.get("live_replay",false):await verify_live_replay(config,service,game)
		await RenderingServer.frame_post_draw
		if not config.get("live_replay",false):
			await movement_fence(game)
			entry_player_proof(service,game,bool(config.get("dedicated",false)) and not config.get("dedicated_pair",false))
		if config.get("profile_restart",false) and not game.get_meta("coop_paid_block_capture",false):
			play_key(KEY_TAB);await process_frame
			if game.player_hud.inventory_open:game.player_hud.show_side("Character")
			await RenderingServer.frame_post_draw
		var capture:Dictionary={}
		var capture_point:=Vector3.INF
		if config.get("terrain_collateral",false):
			var fixture:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(config.replay_oracle))
			var at:Array=fixture.collateral.point
			capture=await preload("res://tests/coop_capture.gd").collateral_capture(game,Vector3(at[0],at[1],at[2])+Vector3(1.5,0,0))
		elif config.get("live_replay",false):
			var fixture:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(config.replay_oracle))
			var at:Array=fixture.point;capture_point=Vector3(at[0],at[1],at[2])
			capture=await preload("res://tests/coop_capture.gd").collateral_capture(game,capture_point)
		if capture_point.is_finite():check(preload("res://tests/coop_capture.gd").target_visible(game,capture_point),"client existing evidence camera frames the actual replayed shoreline edit")
		var image:Image=root.get_texture().get_image();image.resize(1280,720,Image.INTERPOLATE_LANCZOS)
		var bytes:=image.save_jpg_to_buffer(.6)
		if bytes.size()<=192*1024:FileAccess.open(config.picture,FileAccess.WRITE).store_buffer(bytes)
		check(bytes.size()<=192*1024,"client evidence stays within its declared image bound")
		preload("res://tests/coop_capture.gd").restore_collateral_capture(capture)
		if config.get("dedicated_pair",false):
			if config.get("observer",false):FileAccess.open(String(config.replay_oracle)+".observer_presented",FileAccess.WRITE).store_8(1)
			else:
				deadline=Time.get_ticks_msec()+30000
				while not FileAccess.file_exists(String(config.replay_oracle)+".observer_presented") and Time.get_ticks_msec()<deadline:await process_frame
				check(FileAccess.file_exists(String(config.replay_oracle)+".observer_presented"),"initiating client stays connected until its peer finishes the actual public-view proof")
		if config.get("crash_unacknowledged",false) and config.get("resume_profile",false):await remote_old_epoch_proof(game,config)
		var traffic:Dictionary=service._adapter().stats();var motions:Array=[]
		for source_row:Dictionary in service._sources.values():
			var source:RefCounted=source_row.source
			if source.native_owner!=null and source.native_owner.is_class("NativePlayerReplica"):motions.append(source.native_owner.stats())
		print("COOP_PLAY_TRAFFIC ",JSON.stringify({"elapsed_ms":Time.get_ticks_msec()-gameplay_started,"sent_bytes":traffic.sent_bytes-traffic_before.sent_bytes,"received_bytes":traffic.received_bytes-traffic_before.received_bytes,"received_packets":traffic.received_packets-traffic_before.received_packets,"motion":motions,"session":service.stats(),"scope":"After playable admission, all game-protocol payloads; excludes ENet/IP overhead. Test-only endpoint counters, no periodic gameplay logging."}))
		await loader._cancel_public_join("Validation completed")
		await process_frame;await process_frame
		check(loader._public_cache==null,"leaving closes the backend before its owned public cache")
	print("COOP_JOIN_CLIENT assertions=",assertions," failures=",failures)
	await process_frame;await process_frame
	quit(0 if failures==0 else 1)

func warm_delivery(service:RefCounted,game:Node,config:Dictionary,cache_present_before:bool,started:int)->bool:
	if not service._world_joins.has(1) or service._world_joins[1].get("flow")==null:return false
	var flow:Node=service._world_joins[1].flow
	var state:Dictionary=flow.status()
	var offer:Dictionary=flow.offer()
	var cache:Dictionary=game.terrain.backend.public_cache.state()
	var value:={"schema":1,"cache_present_before":cache_present_before,"elapsed_ms":Time.get_ticks_msec()-started,"received_bytes":int(state.get("received_bytes",-1)),"verified_bytes":int(state.get("verified_bytes",-1)),"manifest_bytes":int(state.get("manifest_bytes",-1)),"critical_bytes":int(offer.get("critical_bytes",-1)),"cache_bytes":int(cache.get("bytes",-1)),"ready":state.get("ready",false),"critical_ready":cache.get("critical_ready",false),"world":PackedByteArray(offer.get("world",PackedByteArray())).hex_encode(),"epoch":str(service._adapter().epoch)}
	if not value.ready or not value.critical_ready or JSON.stringify(value).to_utf8_buffer().size()>2048:return false
	return contention_publish(String(config.replay_oracle)+(".delivery_restart" if config.get("resume_profile",false) else ".delivery_first"),value)

func contention_wait(path:String)->bool:
	var deadline:=Time.get_ticks_msec()+20000
	while not FileAccess.file_exists(path) and Time.get_ticks_msec()<deadline:await process_frame
	return FileAccess.file_exists(path)

func contention_publish(path:String,value:Dictionary)->bool:
	var file:=FileAccess.open(path+".next",FileAccess.WRITE)
	if file==null:return false
	file.store_string(JSON.stringify(value));file.close()
	return DirAccess.rename_absolute(path+".next",path)==OK

func contention_idle(profiles:RefCounted)->bool:
	var deadline:=Time.get_ticks_msec()+15000
	while (not profiles.containers()._requests.is_empty() or not profiles._port._pending.is_empty() or not profiles._queued_action.is_empty()) and Time.get_ticks_msec()<deadline:await process_frame
	return profiles.containers()._requests.is_empty() and profiles._port._pending.is_empty() and profiles._queued_action.is_empty()

func contention_open(game:Node,profiles:RefCounted,fixture:Dictionary)->bool:
	if game.storage.opened:return game.storage.identity==int(fixture.identity)
	var bounds:AABB=game.storage.collection.instance_obstacle_bounds(int(fixture.identity))
	var deadline:=Time.get_ticks_msec()+15000
	while (not game.structures.is_collision_region_ready(bounds) or not game.structures.is_model_render_region_ready(bounds)) and Time.get_ticks_msec()<deadline:await process_frame
	game.app_focused=true;Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	await aim_gather(game,Vector3(fixture.target[0],fixture.target[1],fixture.target[2]))
	play_key(KEY_E);deadline=Time.get_ticks_msec()+15000
	while (not game.storage.opened or not profiles.containers()._requests.is_empty() or not profiles._port._pending.is_empty()) and Time.get_ticks_msec()<deadline:await process_frame
	return game.storage.opened and game.storage.identity==int(fixture.identity) and profiles.containers()._expected.has("revision")

func normal_container_contention(service:RefCounted,game:Node,config:Dictionary)->bool:
	# Files coordinate only the test gestures and compare observations. They
	# never install inventory, move a body or replace normal network commands.
	var initial_failures:=failures;var profiles:RefCounted
	for provider:Dictionary in game.package_context.packages.entries("gameplay.profiles"):profiles=provider.value
	var deadline:=Time.get_ticks_msec()+20000
	while profiles!=null and (not profiles.ready() or profiles._source()==null or not profiles._source().baseline_ready()) and Time.get_ticks_msec()<deadline:await process_frame
	check(profiles!=null and profiles.ready() and profiles._source()!=null and profiles._source().baseline_ready(),"both chest contenders first receive their own real admitted private baseline")
	if profiles==null or not profiles.ready() or profiles._source()==null or not profiles._source().baseline_ready():return false
	var fixture_path:=String(config.replay_oracle)+".container"
	if not await contention_wait(fixture_path):check(false,"actual host publishes the shared chest before the concurrent controls");return false
	var fixture:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(fixture_path))
	deadline=Time.get_ticks_msec()+20000
	while game.storage.collection.get_instance(int(fixture.identity)).size()!=12 and Time.get_ticks_msec()<deadline:await process_frame
	check(await contention_open(game,profiles,fixture),"normal E opens the same actual host chest for each competing player")
	if not game.storage.opened:return false
	check(game.storage.box_state.slots[1].item==201 and game.storage.box_state.slots[1].count==1,"each authorized viewer sees the same one remaining native stone before either Take gesture")
	var inventory:RefCounted=game.player_hud.inventory;var before:=inventory_amount(inventory,201)
	var before_bytes:PackedByteArray=inventory.capture_storage_snapshot()
	var adapter:RefCounted=service._adapter();var epoch:int=adapter.epoch
	var path:=String(config.replay_oracle)+".contend";var role:="observer" if config.get("observer",false) else "writer"
	var other:="writer" if role=="observer" else "observer"
	game.storage.storage_list.select(1);game.storage.quantity.value=1
	FileAccess.open(path+".open."+role,FileAccess.WRITE).store_8(1)
	check(await contention_wait(path+".authority"),"real host observes two distinct admitted native inventories before releasing simultaneous Take controls")
	if not FileAccess.file_exists(path+".authority"):return false
	if role=="writer":contention_publish(path+".go",{"at":Time.get_unix_time_from_system()+.25})
	if not await contention_wait(path+".go"):check(false,"both ordinary contenders receive the bounded gesture barrier");return false
	var barrier:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(path+".go"))
	while Time.get_unix_time_from_system()<float(barrier.at):await process_frame
	check(await contention_idle(profiles),"ordinary Take waits for existing private control and heartbeat requests to settle")
	var observation:={"request":-1,"received":false,"ok":false,"reason":""}
	var listener:=func(request:int,result:Dictionary):
		if request==int(observation.request):observation.received=true;observation.ok=result.get("ok",false);observation.reason=result.get("reason","")
	profiles._port.receipt.connect(listener)
	var queued:bool=game.storage.move_selected(false)
	# last_request is the completed watermark, not this UI gesture's request.
	# Observe the identity already retained by the actual container owner,
	# including a command queued behind another private operation.
	if queued and profiles.containers()._requests.size()==1:observation.request=profiles.containers()._requests.keys()[0]
	deadline=Time.get_ticks_msec()+15000
	while queued and (not observation.received or observation.ok and inventory_amount(inventory,201)==before) and Time.get_ticks_msec()<deadline:await process_frame
	profiles._port.receipt.disconnect(listener)
	var delta:=inventory_amount(inventory,201)-before
	check(delta in [0,1] and (not queued or observation.received) and (delta!=1 or observation.ok),"normal concurrent Take resolves to one authoritative item or a safe refusal without speculative private inventory")
	if delta==0:check(inventory.capture_storage_snapshot()==before_bytes,"the refused normal player retains byte-exact private inventory including native revision and metadata")
	check(contention_publish(path+".result."+role,{"delta":delta,"queued":queued,"accepted":observation.ok}),"bounded contention observations publish atomically without private inventory data")
	if not await contention_wait(path+".result."+other):check(false,"both actual clients report their completed Take result");return false
	var peer:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(path+".result."+other))
	check(delta+int(peer.delta)==1,"the two real networked Take gestures grant exactly one last item across independent private inventories")
	print("CONTAINER_CONTENTION ",JSON.stringify({"role":role,"delta":delta,"peer_delta":peer.delta,"queued":queued,"accepted":observation.ok,"reason":observation.reason}))
	if delta==1:
		check(game.storage.opened,"the successful normal Take retains its authorized chest UI for ordinary Store")
		if not game.storage.opened:return false
		check(await contention_idle(profiles),"ordinary Store waits for the real Take receipt and any private heartbeat to settle")
		var slot:=-1
		for index in inventory.snapshot().slots.size():
			if inventory.snapshot().slots[index].item==201:slot=index;break
		if slot<0:check(false,"the successful player owns the actual stone before Store");return false
		# The ordinary chest panel intentionally displays the backpack. Native
		# collection may fill a belt slot first, so use the existing HUD transfer
		# rather than selecting a slot that the panel cannot display.
		if slot<game.storage.player_list.first_slot:
			var destination:=-1
			for index in range(game.storage.player_list.first_slot,inventory.snapshot().slots.size()):
				if inventory.snapshot().slots[index].count==0:destination=index;break
			check(destination>=0,"the normal carried-storage grid has an actual empty backpack slot for the won item")
			if destination<0:return false
			var moved:Dictionary=game.player_hud.transfer_stack(slot,destination,1,inventory.get_revision())
			check(moved.get("ok",false),"normal HUD inventory transfer moves the won belt item into the chest panel's backpack")
			if not moved.get("ok",false):return false
			deadline=Time.get_ticks_msec()+15000
			while inventory.snapshot().slots[destination].item!=201 and Time.get_ticks_msec()<deadline:await process_frame
			check(inventory.snapshot().slots[destination].item==201 and await contention_idle(profiles),"actual native private publication completes the normal belt-to-backpack transfer before Store")
			slot=destination
		game.storage.refresh()
		game.storage.player_list.select(slot);game.storage.quantity.value=1
		var stored:bool=game.storage.move_selected(true)
		check(stored,"the winning player returns the last item through the normal Store button")
		if not stored:
			print("CONTENTION_STORE_REFUSED ",JSON.stringify({"opened":game.storage.opened,"focused":game.app_focused,"aimed":game.storage.aimed_id(),"identity":game.storage.identity,"terrain_pending":game.terrain.pending_edit,"message":game.storage.message.text,"requests":profiles.containers()._requests.keys()}));return false
		deadline=Time.get_ticks_msec()+15000
		while (inventory_amount(inventory,201)!=before or not profiles._port._pending.is_empty() or game.storage.box_state.slots[1].count!=1) and Time.get_ticks_msec()<deadline:await process_frame
		check(inventory_amount(inventory,201)==before and game.storage.box_state.slots[1].item==201 and game.storage.box_state.slots[1].count==1,"ordinary Store restores exact winning inventory quantity and the original shared last stack")
		FileAccess.open(path+".restored",FileAccess.WRITE).store_8(1)
	check(await contention_wait(path+".restored"),"both live clients observe completion of the real winning Store transaction")
	check(await contention_open(game,profiles,fixture),"the refused client can normally reopen its private chest view after contention")
	if not game.storage.opened:return false
	check(game.storage.box_state.slots[1].item==201 and game.storage.box_state.slots[1].count==1 and inventory_amount(inventory,201)==before,"both authorized normal views converge to exact restored shared stock and original private quantities")
	play_key(KEY_E);deadline=Time.get_ticks_msec()+15000
	while (game.storage.opened or not profiles._port._pending.is_empty() or not profiles.containers()._expected.is_empty()) and Time.get_ticks_msec()<deadline:await process_frame
	check(not game.storage.opened and profiles.containers()._expected.is_empty(),"both ordinary E controls close their private views before original shared gameplay continues")
	check(service.mode=="joined" and service._adapter()==adapter and adapter.epoch==epoch,"concurrent Take, refusal and Store preserve the same actual session and authority epoch")
	FileAccess.open(path+".done."+role,FileAccess.WRITE).store_8(1)
	check(await contention_wait(path+".done."+other),"both normal contenders finish before the original gathering and building proof")
	return failures==initial_failures

func normal_gathering_contention(service:RefCounted,game:Node,config:Dictionary)->bool:
	var initial_failures:=failures;var profiles:RefCounted
	for provider:Dictionary in game.package_context.packages.entries("gameplay.profiles"):profiles=provider.value
	var deadline:=Time.get_ticks_msec()+20000
	while profiles!=null and (not profiles.ready() or profiles._source()==null or not profiles._source().baseline_ready()) and Time.get_ticks_msec()<deadline:await process_frame
	check(profiles!=null and profiles.ready() and profiles._source()!=null and profiles._source().baseline_ready(),"both natural-resource contenders receive their actual independent private native baseline")
	if profiles==null or not profiles.ready():return false
	var path:=String(config.replay_oracle)+".ground_race"
	var role:="observer" if config.get("observer",false) else "writer"
	var other:="writer" if role=="observer" else "observer"
	var original:Vector3=game.player.global_position
	var catalog=preload("res://addons/world_ecosystem/ground_catalog.gd")
	if role=="writer":
		var selected:Dictionary={};var nearest:=24.0*24.0;var eligible:=0
		for rows:Array in game.ground_cover.resident.values():
			for species in catalog.COUNT:
				if catalog.HARVEST_ONLY[species]:continue
				var row:Dictionary=rows[species]
				for index in row.ids.size():
					if row.ids[index]>=4294967296 or game.ground_cover.removed.contains(int(row.ids[index])):continue
					var point:=Vector3(row.transforms[index*12+3],row.transforms[index*12+7],row.transforms[index*12+11])+Vector3.UP*.15
					eligible+=1
					var distance:float=point.distance_squared_to(game.player.global_position)
					if distance>=nearest or absf(point.y-game.player.global_position.y)>2:continue
					var obstruction:Dictionary=game.structures.blocks.raycast_scene(game.player.global_position+Vector3.UP*.5,point+Vector3.UP*.5,7,[game.player.get_rid()])
					if not obstruction.is_empty():continue
					selected={"id":int(row.ids[index]),"species":species,"item":catalog.REWARDS[species],"point":[point.x,point.y,point.z]};nearest=distance
		print("NATURAL_RACE_SELECTION ",JSON.stringify({"resident_cells":game.ground_cover.resident.size(),"eligible":eligible,"distance_squared":nearest,"selected":selected}))
		if not selected.is_empty():
			var approach:=Vector3(selected.point[0],selected.point[1],selected.point[2])
			check(await walk_ground_target(game,approach+Vector3(.8,0,0)),"normal walking reaches an existing natural target outside the initial spawn clearance")
			await aim_gather(game,approach)
			var actual:Dictionary=game.ground_interaction.pickup_probe(game.camera.global_position,game.camera.global_position-game.camera.global_basis.z*3.5)
			check(actual.get("ok",false) and actual.hit.id==int(selected.id),"walked natural target is verified by the actual normal pickup probe before publishing its observation")
			if not actual.get("ok",false) or actual.hit.id!=int(selected.id):return false
		check(not selected.is_empty() and contention_publish(path+".target",selected),"normal picker selects one existing undepleted reachable natural resource without a grant or fixture removal")
		if selected.is_empty():return false
	check(await contention_wait(path+".target"),"both normal clients receive the same bounded natural target observation")
	if not FileAccess.file_exists(path+".target"):return false
	var target:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(path+".target"))
	var point:=Vector3(target.point[0],target.point[1],target.point[2])
	check(await walk_ground_target(game,point+Vector3(.8 if role=="writer" else -.8,0,0)),"normal replicated walking reaches a distinct approach to the shared natural target")
	await aim_gather(game,point)
	var probe:Dictionary=game.ground_interaction.pickup_probe(game.camera.global_position,game.camera.global_position-game.camera.global_basis.z*3.5)
	check(probe.get("ok",false) and probe.hit.id==int(target.id),"both actual normal E probes identify the same natural resource before either gesture")
	if not probe.get("ok",false) or probe.hit.id!=int(target.id):return false
	FileAccess.open(path+".position."+role,FileAccess.WRITE).store_8(1)
	check(await contention_wait(path+".position."+other),"both contenders finish their actual walk and acknowledged aim before arming")
	check(await contention_idle(profiles),"natural E contention begins with settled actual private requests")
	var inventory:RefCounted=game.player_hud.inventory
	var before:PackedByteArray=inventory.capture_storage_snapshot();var amount:=inventory_amount(inventory,int(target.item))
	var port:RefCounted=profiles._port;var epoch:int=port.epoch
	var observation:={"request":-1,"received":false,"ok":false,"reason":""}
	var listener:=func(request:int,result:Dictionary):
		if request==int(observation.request):observation.received=true;observation.ok=result.get("ok",false);observation.reason=String(result.get("reason","")).left(128)
	port.receipt.connect(listener)
	FileAccess.open(path+".ready."+role,FileAccess.WRITE).store_8(1)
	check(await contention_wait(path+".authority"),"actual host captures both native owners before releasing the two normal E controls")
	var previous:Array=profiles._world_requests.keys()
	play_key(KEY_E)
	for request:int in profiles._world_requests:
		if not previous.has(request):observation.request=request
	check(observation.request>0 and port.pending_request()==int(observation.request),"normal E retains its actual pending world request on the original connection before host processing")
	check(inventory.capture_storage_snapshot()==before,"normal concurrent E never optimistically grants natural resources")
	contention_publish(path+".queued."+role,{"request":observation.request})
	deadline=Time.get_ticks_msec()+15000
	while (not observation.received or not game.ground_cover.removed.contains(int(target.id)) or observation.ok and inventory_amount(inventory,int(target.item))==amount) and Time.get_ticks_msec()<deadline:await process_frame
	port.receipt.disconnect(listener)
	var delta:=inventory_amount(inventory,int(target.item))-amount
	check(observation.received and delta in [0,1] and (delta!=1 or observation.ok),"actual normal E contender receives one native yield or a safe refusal without duplication")
	if delta==0:check(not observation.ok and inventory.capture_storage_snapshot()==before,"losing natural-resource contender retains byte-exact private inventory")
	check(game.ground_cover.removed.contains(int(target.id)),"both actual client worlds receive the one authoritative natural depletion")
	contention_publish(path+".done."+role,{"profile":port.actor,"request":observation.request,"received":observation.received,"accepted":observation.ok,"delta":delta})
	check(await contention_wait(path+".authority_done"),"actual native host verifies winner/loser conservation before original shared gameplay continues")
	check(service.mode=="joined" and profiles._port==port and port.epoch==epoch,"concurrent natural gathering keeps the same authenticated physical and gameplay session")
	if failures!=initial_failures:return false
	check(await walk_ground_target(game,original),"both contenders return through ordinary walking before the original gather/build proof")
	return failures==initial_failures

func normal_tool_contention(service:RefCounted,game:Node,config:Dictionary)->bool:
	var initial_failures:=failures;var profiles:RefCounted
	for provider:Dictionary in game.package_context.packages.entries("gameplay.profiles"):profiles=provider.value
	var fixture_path:=String(config.replay_oracle)+".container"
	check(profiles!=null and await contention_wait(fixture_path),"both tool contenders wait for the real authority resource fixture")
	if profiles==null or not FileAccess.file_exists(fixture_path):return false
	var fixture:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(fixture_path))
	var point:=Vector3(fixture.resource_target[0],fixture.resource_target[1],fixture.resource_target[2])
	var path:=String(config.replay_oracle)+".tool_race";var role:="observer" if config.get("observer",false) else "writer"
	var other:="writer" if role=="observer" else "observer";var original:Vector3=game.player.global_position
	var approach:=point+Vector3(1.7 if role=="writer" else -1.7,0,0);approach.y=original.y
	check(await walk_ground_target(game,approach),"normal replicated walking reaches a distinct approach to the shared mineral")
	game.session_menu.set_open(false);game.app_focused=true;Input.mouse_mode=Input.MOUSE_MODE_CAPTURED;play_key(KEY_1)
	await aim_gather(game,point)
	var target:Dictionary=game.world_attack.target();var inventory:RefCounted=game.player_hud.inventory;var slot:int=game.player_hud.active_slot
	check(target.get("kind","")=="model" and int(target.get("id",0))==int(fixture.resource_id) and game.equipped_tool==1 and slot>=0,"both normal pickaxes target the same actual native mineral identity")
	if failures!=initial_failures:return false
	check(await contention_idle(profiles),"both tool contenders settle earlier private requests before authored windup")
	var before:Dictionary=inventory.snapshot();var ore:=inventory_amount(inventory,202);var xp:int=game.player_hud.progression.snapshot().xp
	var feedback:int=profiles._feedback.presented_contacts;var epoch:int=profiles._port.epoch
	contention_publish(path+".ready."+role,{"profile":profiles._port.actor,"slot":slot,"ore":ore,"wear":before.slots[slot].wear,"xp":xp})
	check(await contention_wait(path+".ready."+other),"both normal tool inputs are armed before either swing")
	check(await contention_wait(path+".authority"),"actual authority captures both independent native owners before normal contacts")
	# Real gestures and authored contact timing; no command or damage injection.
	var press:=InputEventMouseButton.new();press.button_index=MOUSE_BUTTON_LEFT;press.pressed=true;Input.parse_input_event(press);Input.flush_buffered_events()
	var release:=InputEventMouseButton.new();release.button_index=MOUSE_BUTTON_LEFT;Input.parse_input_event(release);Input.flush_buffered_events()
	check(not game.world_attack.pending.is_empty() and inventory.snapshot().revision==before.revision,"normal simultaneous swing starts without local wear or speculative reward")
	var deadline:=Time.get_ticks_msec()+15000
	while (inventory_amount(inventory,202)<=ore or profiles._feedback.presented_contacts==feedback or not game.world_attack.pending.is_empty()) and Time.get_ticks_msec()<deadline:await process_frame
	var after:Dictionary=inventory.snapshot()
	check(inventory_amount(inventory,202)>ore and after.slots[slot].wear==before.slots[slot].wear+1 and game.player_hud.progression.snapshot().xp>xp,"each actual client receives its own native mineral yield, one tool wear and progression")
	check(profiles._feedback.presented_contacts==feedback+1 and profiles._feedback.last_contact.get("landed",false) and profiles._feedback.last_contact.get("contact",{}).get("kind","")=="model","each normal contender presents exactly one authoritative mineral contact after targeting the shared native identity")
	contention_publish(path+".done."+role,{"profile":profiles._port.actor,"ore":inventory_amount(inventory,202),"wear":after.slots[slot].wear,"xp":game.player_hud.progression.snapshot().xp})
	check(await contention_wait(path+".done."+other),"both normal contacts complete before either client's later gameplay")
	check(await contention_wait(path+".authority_done"),"native authority verifies both exact rewards and independent wear before later gameplay")
	check(service.mode=="joined" and profiles._port.epoch==epoch,"concurrent authored tool contacts preserve the actual session and authority epoch")
	check(await walk_ground_target(game,original),"normal tool contenders walk back before original gathering and building controls")
	return failures==initial_failures

func observe_peer(service:RefCounted,game:Node,config:Dictionary)->void:
	var pack=preload("res://tests/coop_building_pack.gd")
	var installed:Dictionary=await pack.install(game,String(config.building_archive))
	check(installed.ok,"second actual client independently installs the same exported building addon")
	var profiles:RefCounted
	for provider:Dictionary in game.package_context.packages.entries("gameplay.profiles"):profiles=provider.value
	var deadline:=Time.get_ticks_msec()+20000
	while profiles!=null and (not profiles.ready() or profiles._source()==null or not profiles._source().baseline_ready()) and Time.get_ticks_msec()<deadline:await process_frame
	check(profiles!=null and profiles.ready() and profiles._source()!=null and profiles._source().baseline_ready(),"second connection receives its own admitted private profile and native inventory")
	if profiles==null or not profiles.ready():return
	var inventory:PackedByteArray=game.player_hud.inventory.capture_storage_snapshot()
	var learned:PackedByteArray=game.player_hud.progression.capture_storage_snapshot()
	var equipment:PackedByteArray=game.player_hud.equipment.capture_storage_snapshot()
	FileAccess.open(String(config.replay_oracle)+".observer_ready",FileAccess.WRITE).store_8(1)
	deadline=Time.get_ticks_msec()+150000
	var awaiting_return:bool=config.get("moving_views",false)
	if awaiting_return and int(config.get("moving_distance",128))==384:deadline=Time.get_ticks_msec()+240000
	var tools:Dictionary={};var action:=false
	while not FileAccess.file_exists(String(config.replay_oracle)+".client_completed") and service.mode=="joined" and Time.get_ticks_msec()<deadline:
		# The added traversal has its own bounded phase. Start the unchanged
		# gameplay wait only after the independent authority observed return.
		if awaiting_return and FileAccess.file_exists(String(config.replay_oracle)+".moving_returned"):
			awaiting_return=false;deadline=Time.get_ticks_msec()+150000
		var carried:RefCounted=profiles.presentation()
		# Animated avatars consume supported tools directly. Only unsupported
		# items need a fallback mesh in _visuals. Observe the remote generation
		# that actually owns the view, never this client's own equipment.
		var motion:RefCounted=carried._motion.get_ref() if carried!=null and carried._motion!=null else null
		if motion!=null and (not tools.has(1) or not tools.has(2) or not action):
			var views:Dictionary=motion.presentation_views()
			for entity:int in views:
				if entity==service.entity:continue
				var view:Dictionary=views[entity]
				var held:Dictionary=carried.native_owner.get_value(entity*2)
				var cue:Dictionary=carried.native_owner.get_value(entity*2+1)
				if not held.get("ok",false) or held.generation!=view.generation:continue
				var accepted:bool=cue.get("ok",false) and cue.generation==view.generation and int(cue.value)!=0
				if view.node.has_method("present_carried"):
					var avatar:Node=view.node.get_parent()
					if avatar==null or not ("human" in avatar and "_action" in avatar) or avatar.human.current!=held.value:continue
					if Capture.visible_tool(avatar.human,held.value):tools[int(held.value)]=true
					action=action or (accepted and avatar._action==cue.value and Capture.action_playing(avatar.human,cue.value))
				elif carried._visuals.has(entity):
					tools[int(held.value)]=true
					action=action or accepted
		await process_frame
	check(FileAccess.file_exists(String(config.replay_oracle)+".client_completed") and service.mode=="joined","both independent clients remain on the same live dedicated session through shared gather/build completion")
	check(game.player_hud.inventory.capture_storage_snapshot()==inventory and game.player_hud.progression.capture_storage_snapshot()==learned and game.player_hud.equipment.capture_storage_snapshot()==equipment,"another player's gathering, crafting and building never mutate the second private inventory, progression or equipment")
	print("OBSERVER_CARRIED ",JSON.stringify({"pickaxe":tools.has(1),"hatchet":tools.has(2),"action":action}))
	check(tools.has(1) and tools.has(2) and action,"second client receives the other player's actual pickaxe, hatchet and accepted action cues")
	var gathering_path:=String(config.replay_oracle)+".gathering";var building_path:=String(config.replay_oracle)+".building";var variant_path:=String(config.replay_oracle)+".variant"
	check(FileAccess.file_exists(gathering_path) and FileAccess.file_exists(building_path) and FileAccess.file_exists(variant_path),"second-client comparison has bounded observations of the completed real public mutations")
	if not FileAccess.file_exists(gathering_path) or not FileAccess.file_exists(building_path) or not FileAccess.file_exists(variant_path):return
	var gathering:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(gathering_path));var building:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(building_path));var variant:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(variant_path))
	var bounds:=AABB(Vector3(variant.position[0],variant.position[1],variant.position[2]),Vector3(variant.size[0],variant.size[1],variant.size[2]));var cell:=Vector3i(building.cell[0],building.cell[1],building.cell[2])
	deadline=Time.get_ticks_msec()+20000
	while (pack.observe(game,bounds)!=variant.native or not game.structures.is_collision_region_ready(bounds) or not game.structures.is_model_render_region_ready(bounds)) and Time.get_ticks_msec()<deadline:await process_frame
	var origin:=Vector3i(gathering.origin[0],gathering.origin[1],gathering.origin[2]);var state:Dictionary=game.terrain.backend.native.field_patch_state();var field:PackedByteArray=game.terrain.backend.native.capture_field_patch(origin,Vector3i(5,5,5),state.revision,state.epoch)
	check(game.ground_cover.removed.contains(int(gathering.ground_id)) and field.hex_encode().sha256_text()==gathering.field,"second actual network client receives exact natural-ground depletion and changed terrain bytes")
	check(game.structures.blocks.get_cell(cell)==building.word,"second actual network client receives the paid native block")
	check(pack.observe(game,bounds)==variant.native and game.structures.is_collision_region_ready(bounds) and game.structures.is_model_render_region_ready(bounds),"second actual network client receives exact addon block/model identities, transforms and collision/view publication")

func moving_view_capture(_game:Variant,config:Dictionary,label:String)->void:
	await RenderingServer.frame_post_draw
	if not is_instance_valid(_game):return
	var image:Image=root.get_texture().get_image();image.resize(1280,720,Image.INTERPOLATE_LANCZOS)
	var picture:PackedByteArray=image.save_jpg_to_buffer(.6)
	check(picture.size()<=192*1024,"moving-view capture stays inside the unchanged per-image and ensemble report ceilings")
	if picture.size()<=192*1024:FileAccess.open(String(config.picture).trim_suffix(".jpg")+"_"+label+".jpg",FileAccess.WRITE).store_buffer(picture)

func moving_view_leg(game:Node,point:Vector3,sprint:bool)->bool:
	if sprint:held_key(KEY_SHIFT,true)
	var reached:bool=await walk_ground_target(game,point)
	if sprint:held_key(KEY_SHIFT,false);await physics_frame
	return reached and is_instance_valid(game)

func moving_view_proof(service:RefCounted,game:Node,config:Dictionary)->bool:
	# Only ordinary player input. The host observes its own body independently;
	# neither side installs transforms, content, collision or readiness answers.
	var profiles:RefCounted
	for provider:Dictionary in game.package_context.packages.entries("gameplay.profiles"):profiles=provider.value
	var deadline:=Time.get_ticks_msec()+15000
	while profiles!=null and (not profiles.ready() or profiles._source()==null or not profiles._source().baseline_ready()) and Time.get_ticks_msec()<deadline:await process_frame
	check(profiles!=null and profiles.ready() and profiles._source().baseline_ready(),"moving-view proof begins with the real admitted private baseline")
	if profiles==null or not profiles.ready():return false
	if not await movement_fence(game):return false
	var origin:Vector3=game.player.global_position;var positions:Array[Vector3]=[origin];var cells:Dictionary={}
	var inventory:PackedByteArray=game.player_hud.inventory.capture_storage_snapshot()
	var equipment:PackedByteArray=game.player_hud.equipment.capture_storage_snapshot()
	var epoch:int=service._adapter().epoch;var identity:PackedByteArray=game.terrain.backend.public_cache.state().identity
	var length:int=int(config.get("moving_distance",128));var ray_length:float=length+4.0
	check(length in [128,384],"moving-view distance stays inside the declared bounded cases")
	if length not in [128,384]:return false
	var minimum_cells:int=3 if length==128 else 5
	var prefix:String=String(config.replay_oracle)+".moving";var walked:=true;var ready:=true
	# A straight north route in the first receipt met an actual building wall.
	# Choose a clear heading through the existing physics owner; this is only
	# bounded test-route selection, not a navigation or collision substitute.
	await physics_frame
	if not is_instance_valid(game):return false
	var direction:=Vector3.ZERO;var clearance:=0.0;var rays:Array=[]
	for offset:Vector3 in [Vector3.RIGHT,Vector3.BACK,Vector3.LEFT,Vector3.FORWARD,Vector3(1,0,1).normalized(),Vector3(-1,0,1).normalized(),Vector3(1,0,-1).normalized(),Vector3(-1,0,-1).normalized()]:
		var start:Vector3=origin+Vector3.UP*1.1
		var ray:=PhysicsRayQueryParameters3D.create(start,start+offset*ray_length,7,[game.player.get_rid()])
		var hit:Dictionary=game.get_world_3d().direct_space_state.intersect_ray(ray)
		var available:float=ray_length if hit.is_empty() else start.distance_to(hit.position)
		rays.append([offset.x,offset.z,available])
		if available>clearance:clearance=available;direction=offset
	print("MOVING_VIEW_ROUTE ",JSON.stringify({"clearance":clearance,"direction":[direction.x,direction.z],"rays":rays}))
	check(clearance>=ray_length,"bounded test route has a clear physics line before ordinary traversal")
	if clearance<ray_length:
		await moving_view_capture(game,config,"blocked");return false
	var stride:int=8 if length==128 else 24
	for leg in length/stride:
		var goal:Vector3=origin+direction*(stride*(leg+1))
		if not await moving_view_leg(game,goal,length>128):walked=false;break
		var point:Vector3=game.player.global_position;positions.append(point)
		cells[Vector2i(floori(point.x/64.0),floori(point.z/64.0))]=true
		ready=ready and service.mode=="joined" and service._view_ready and game.terrain.player_region_ready and game._actor_collision_ready(AABB(point+Vector3(-.4,0,-.4),Vector3(.8,1.8,.8)))
	if not is_instance_valid(game):return false
	var distance:float=Vector2(game.player.global_position.x-origin.x,game.player.global_position.z-origin.z).length()
	check(walked and distance>=length-8 and cells.size()>=minimum_cells,"normal client movement crosses the required terrain cells and reaches the declared distant view")
	check(ready,"every sampled moving-view landing passes the existing actor/terrain collision and authenticated-view fences")
	if not walked or distance<length-8:
		await moving_view_capture(game,config,"blocked");return false
	check(await contention_wait(prefix+"_far"),"independent authority observes the actual remote body at the declared far distance")
	if not is_instance_valid(game) or not FileAccess.file_exists(prefix+"_far"):return false
	var far:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(prefix+"_far"))
	check(far.get("distance",0)>=length-16 and far.get("entity",0)==service.entity and far.get("epoch") is String and far.epoch==str(epoch),"far-view oracle comes from the same authoritative player and session epoch")
	await moving_view_capture(game,config,"far")
	if not is_instance_valid(game):return false
	check(contention_publish(prefix+"_returning",{"entity":service.entity}),"client publishes only an observation marker before normal return movement")
	for index in range(positions.size()-2,-1,-1):
		if not await moving_view_leg(game,positions[index],length>128):walked=false;break
	if not await movement_fence(game):return false
	distance=Vector2(game.player.global_position.x-origin.x,game.player.global_position.z-origin.z).length()
	check(walked and distance<=2.5 and await contention_wait(prefix+"_returned"),"normal return movement converges with the authority's original position after far-view traversal")
	if not is_instance_valid(game):return false
	check(service.mode=="joined" and service._view_ready and service._adapter().epoch==epoch and game.terrain.backend.public_cache.state().identity==identity,"outward/return views preserve one authenticated connection, epoch and immutable world-cache identity")
	check(game.player_hud.inventory.capture_storage_snapshot()==inventory and game.player_hud.equipment.capture_storage_snapshot()==equipment,"view movement never changes private inventory or equipment bytes")
	print("MOVING_VIEW_OBSERVATION ",JSON.stringify({"target_distance":length,"outward_legs":positions.size()-1,"terrain_cells":cells.size(),"return_distance":distance,"authority_far":far,"water":game.lakes.statistics().get("public_regions",{})}))
	return walked and distance<=2.5 and failures==0

func profile_proof(service:RefCounted,game:Node,config:Dictionary)->void:
	if config.get("profile_restart",false):
		var pack=preload("res://tests/coop_building_pack.gd")
		check(game.package_context.downloads!=null and game.package_context.downloads._root==ProjectSettings.globalize_path("user://addons").simplify_path() and not game.package_context.downloads._root.begins_with(game.terrain.backend.public_cache.root_archive_path().get_base_dir()),"joined addon installation owns only local userdata, outside the immutable host-world cache")
		var install_started:=Time.get_ticks_msec()
		var installed:Dictionary=await pack.install(game,String(config.building_archive))
		print("COOP_ADMISSION_WORK ",JSON.stringify({"stage":"building_install","elapsed_ms":Time.get_ticks_msec()-install_started,"time_ms":Time.get_ticks_msec(),"connected":service._adapter()!=null and service._adapter().connected()}))
		check(installed.ok and game.package_context.packages.is_active(pack.PACKAGE),"joined client independently installs the same exported building through the ordinary addon lifecycle")
		if not installed.ok:print("COOP_BUILDING_INSTALL_REFUSED ",installed.get("reason",""));return
	var profiles:RefCounted
	for provider:Dictionary in game.package_context.packages.entries("gameplay.profiles"):profiles=provider.value
	check(profiles!=null,"normal shared scene discovers its gameplay profile provider")
	if profiles==null:return
	var deadline:=Time.get_ticks_msec()+15000
	while Time.get_ticks_msec()<deadline and (not profiles.ready() or profiles._source()==null or not profiles._source().baseline_ready()):await process_frame
	check(profiles.ready() and profiles._source()!=null and profiles._source().baseline_ready(),"actual same-connection profile admission confirms and delivers a private native inventory baseline")
	if not profiles.ready() or not profiles._source().baseline_ready():
		var sources:Dictionary={}
		for component:String in ["inventory","progression","equipment","survival"]:
			var source:RefCounted=profiles.private_source(component)
			sources[component]={"bound":source!=null and source.native_owner!=null,"baseline":source!=null and source.baseline_ready(),"receiver_bound":source!=null and source._receiver_profile>0}
		var port:RefCounted=profiles._port
		var view_fence:={"received":service._view_received,"pending_domains":service._view_count,"world_cursor":service._world_view_cursor,"replay":service._world_source.status() if service._world_source!=null else {}}
		print("PROFILE_ADMISSION_STATE ",JSON.stringify({"ready":profiles.ready(),"confirmed":profiles._client_ready,"credential_saved":not profiles._credential.is_empty(),"port_bound":port!=null,"actor_bound":port!=null and port.actor>0,"pending_request":port.pending_request() if port!=null else -1,"last_request":port.last_request if port!=null else -1,"sources":sources,"session":service.stats(),"view_fence":view_fence,"profile_error":profiles.last_error.left(256),"session_error":service.last_error.left(256)}))
		return
	if config.get("crash_unsaved",false) and (not config.get("crash_before_publication",false) or config.get("resume_profile",false)):
		if config.get("resume_profile",false):
			await unsaved_client_restore(profiles,game,config);return
		var value:={"profile":profiles._port.actor,"inventory":game.player_hud.inventory.capture_storage_snapshot().hex_encode().sha256_text(),"equipment":game.player_hud.equipment.capture_storage_snapshot().hex_encode().sha256_text(),"progression":game.player_hud.progression.capture_storage_snapshot().hex_encode().sha256_text()}
		check(contention_publish(config.unsaved_client_baseline,value),"admitted client's bounded private observations precede any unsaved gameplay mutation")
		check(await contention_wait(config.unsaved_baseline),"ordinary client gameplay waits for the host's actual completed baseline Save")
		if not FileAccess.file_exists(config.unsaved_baseline):return
	if config.get("dedicated_pair",false):FileAccess.open(String(config.replay_oracle)+".writer_ready",FileAccess.WRITE).store_8(1)
	if config.get("profile_restart",false) and not config.get("dedicated",false):
		deadline=Time.get_ticks_msec()+5000
		while game.trader.session_stock==null and Time.get_ticks_msec()<deadline:await process_frame
		check(game.trader.session_stock!=null and game.trader.session_stock.stock!=game.trader.trader.stock and game.quests.session_view!=null and game.quests.session_view!=game.quests.store and profiles._merchant_sequence>0,"downloaded player receives separate merchant stock and private expedition state from the host")
		if config.get("shot_feedback",false):await guest_navigation(service,game)
		var carried:RefCounted=profiles.presentation();deadline=Time.get_ticks_msec()+10000
		while carried!=null and (not carried.native_owner.get_value(2).get("ok",false) or not remote_carried_visible(service,1,1)) and Time.get_ticks_msec()<deadline:await process_frame
		var held:Dictionary=carried.native_owner.get_value(2) if carried!=null else {}
		check(held.get("ok",false) and held.value==1 and remote_carried_visible(service,1,1),"actual downloaded client receives and draws the host's normally equipped pickaxe on its animated character through the native public carried family")
		check(carried!=null and not carried._visuals.has(service.entity),"shared carried projection never adds a second held mesh to the local first-person player")
	check(profiles.native_owner()==null,"public client never creates an authoritative profile table or imports its offline inventory")
	check(profiles._port.actor>=2 and profiles._port.is_domain_port() and profiles._port.epoch==service._adapter().epoch,"durable gameplay actor is admitted on the original connection and authority epoch")
	var key:String="user://player_profiles/"+service.world_identity().hex_encode()+".key"
	var file:=FileAccess.open(key,FileAccess.READ)
	check(file!=null and file.get_length()==40,"resumable credential is atomically persisted only in isolated client private userdata")
	if file!=null:file.close()
	var inventory:RefCounted=game.player_hud.inventory;var before:Dictionary=inventory.snapshot();var source:=-1;var target:=-1
	if config.get("resume_profile",false):
		var expected:Variant=JSON.parse_string(FileAccess.get_file_as_string(config.profile_oracle))
		check(expected is Dictionary and expected.profile==profiles._port.actor and expected.inventory==inventory.capture_storage_snapshot().hex_encode().sha256_text(),"fresh client resumes the same saved profile and exact inventory without refilling starter items")
		check(expected is Dictionary and expected.get("equipment")==game.player_hud.equipment.capture_storage_snapshot().hex_encode().sha256_text(),"fresh client restores its exact saved equipment through the same private canonical component source")
	for index in before.slots.size():
		if before.slots[index].count>0 and source<0:source=index
		elif before.slots[index].count==0 and target<0:target=index
	check(source>=0 and target>=0,"new remote profile receives canonical starters once with room for a real transfer")
	if source<0 or target<0:return
	check(game.player_hud.transfer_request.is_valid(),"normal inventory controls bind once to the discovered gameplay authority")
	var unack:={"request":-1,"accepted":false}
	var unack_port:RefCounted=profiles._port
	var unack_listener:=func(request:int,result:Dictionary):
		if request==int(unack.request) and result.get("ok",false):unack.accepted=true
	if config.get("crash_unacknowledged",false):
		check(await contention_idle(profiles),"unacknowledged normal drag begins with settled actual private requests")
		unack_port.receipt.connect(unack_listener)
	# Use the actual drag destination, rather than a test-only gameplay sender.
	game.player_hud.inventory_open=true
	game.player_hud.drop_stack("player",target,{"owner":game.player_hud.get_instance_id(),"side":"player","slot":source,"count":1,"revision":before.revision})
	game.player_hud.inventory_open=false
	check(inventory.snapshot().revision==before.revision and not game.player_hud._pending_transfer.is_empty(),"normal drag queues a reflected owner action without optimistically changing private inventory")
	if config.get("crash_unacknowledged",false):
		unack.request=unack_port.pending_request()
		check(unack.request>0,"actual normal drag retains its pending request identity before the fault")
		deadline=Time.get_ticks_msec()+35000
		while service.mode=="joined" and Time.get_ticks_msec()<deadline:await process_frame
		unack_port.receipt.disconnect(unack_listener)
		check(FileAccess.file_exists(config.unacknowledged_marker) and not unack.accepted,"applied inventory mutation is interrupted before any successful command acknowledgment reaches the actual client")
		check(service.mode!="joined","actual owned-host termination ends the old authenticated session without replaying its pending action")
		return
	while inventory.snapshot().revision==before.revision and Time.get_ticks_msec()<deadline:await process_frame
	var after:Dictionary=inventory.snapshot()
	check(after.revision==before.revision+1 and after.slots[target].item==before.slots[source].item and after.slots[target].count==1 and after.slots[target].wear==before.slots[source].wear and after.slots[target].water_ml==before.slots[source].water_ml,"host commits the real metadata-preserving inventory transfer and only its owner receives the result")
	if after.revision!=before.revision+1:return
	check(game.player_hud._pending_transfer.is_empty(),"private component publication completes the actual normal drag's inventory fence")
	while not profiles._port._pending.is_empty() and Time.get_ticks_msec()<deadline:await process_frame
	game.player_hud.inventory_open=true;game.player_hud.equip_inventory(target);game.player_hud.inventory_open=false
	deadline=Time.get_ticks_msec()+15000
	while (not game.player_hud._pending_transfer.is_empty() or not profiles._port._pending.is_empty()) and Time.get_ticks_msec()<deadline:await process_frame
	var equipped_slot:int=game.player_hud.active_slot
	check(equipped_slot>=0 and equipped_slot<10 and game.player_hud.active_item==before.slots[source].item,"actual backpack equip converges into an owned belt slot through the same authoritative transfer")
	if equipped_slot<0:return
	after=inventory.snapshot();target=equipped_slot
	if not await shared_drop_roundtrip(service,profiles,game,config,target):return
	if config.get("profile_restart",false):await container_proof(profiles,game,config)
	if profiles._port==null or not is_instance_valid(game):return
	if config.get("profile_restart",false):
		var path:String=config.profile_oracle+(".restart" if config.get("resume_profile",false) else "")
		var oracle:=FileAccess.open(path,FileAccess.WRITE)
		check(oracle!=null,"private inventory result oracle contains only profile ID and content hash")
		if oracle!=null:oracle.store_string(JSON.stringify({"profile":profiles._port.actor,"inventory":inventory.capture_storage_snapshot().hex_encode().sha256_text(),"equipment":game.player_hud.equipment.capture_storage_snapshot().hex_encode().sha256_text()}));oracle.close()

func unsaved_client_restore(profiles:RefCounted,game:Node,config:Dictionary)->void:
	var expected:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(config.unsaved_client_baseline))
	check(profiles._port.actor==expected.profile and game.player_hud.inventory.capture_storage_snapshot().hex_encode().sha256_text()==expected.inventory,"fresh normal client resumes its saved identity and exact pre-action inventory without a new starter grant")
	check(game.player_hud.equipment.capture_storage_snapshot().hex_encode().sha256_text()==expected.equipment and game.player_hud.progression.capture_storage_snapshot().hex_encode().sha256_text()==expected.progression,"unsaved equipment and earned progression roll back to the same native checkpoint as inventory")
	if config.get("crash_before_publication",false):
		var marker:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(config.prepublication_marker))
		var bounds:=AABB(Vector3(marker.position[0],marker.position[1],marker.position[2]),Vector3(marker.size[0],marker.size[1],marker.size[2]))
		check(preload("res://tests/coop_building_pack.gd").observe(game,bounds)==marker.native,"fresh downloaded client restores exact pre-placement native geometry without an unpaid addon")
		var gathered:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(String(config.replay_oracle)+".gathering"))
		var origin:=Vector3i(gathered.origin[0],gathered.origin[1],gathered.origin[2]);var state:Dictionary=game.terrain.backend.native.field_patch_state()
		check(game.ground_cover.removed.contains(int(gathered.ground_id)) and game.terrain.backend.native.capture_field_patch(origin,Vector3i(5,5,5),state.revision,state.epoch).hex_encode().sha256_text()==gathered.field,"fresh normal client retains the saved native gathering/terrain at the pre-placement checkpoint")
		var built:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(String(config.replay_oracle)+".building"))
		check(game.structures.blocks.get_cell(Vector3i(built.cell[0],built.cell[1],built.cell[2]))==built.word,"fresh normal client retains earlier saved paid construction while the prepared addon remains absent")
		return
	if config.get("crash_unacknowledged",false):
		var marker:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(config.unacknowledged_marker))
		var wire=preload("res://addons/addon_network_peer/wire.gd")
		var command:RefCounted=wire.decode_command(wire.unframe(String(marker.wire).hex_decode()))
		check(profiles._port.epoch!=int(marker.epoch),"fresh actual authority negotiates a distinct epoch after the lost-acknowledgment crash")
		var before:PackedByteArray=game.player_hud.inventory.capture_storage_snapshot()
		check(command!=null and not profiles._port.submit(command,int(marker.epoch)) and game.player_hud.inventory.capture_storage_snapshot()==before,"captured old-authority intent is refused by the existing submit boundary without replay or private mutation")
		return
	var observation:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(String(config.replay_oracle)+".gathering"))
	var origin:=Vector3i(observation.origin[0],observation.origin[1],observation.origin[2]);var state:Dictionary=game.terrain.backend.native.field_patch_state()
	var field:PackedByteArray=game.terrain.backend.native.capture_field_patch(origin,Vector3i(5,5,5),state.revision,state.epoch)
	check(not game.ground_cover.removed.contains(int(observation.ground_id)) and field.hex_encode().sha256_text()==observation.before_field,"fresh downloaded client receives pre-action native terrain and natural cover with its rolled-back private inventory")
	var building:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(String(config.replay_oracle)+".building"))
	check(game.structures.blocks.get_cell(Vector3i(building.cell[0],building.cell[1],building.cell[2]))!=building.word,"fresh normal client does not retain an unsaved paid block after payment rollback")
	var variant:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(String(config.replay_oracle)+".variant"))
	var bounds:=AABB(Vector3(variant.position[0],variant.position[1],variant.position[2]),Vector3(variant.size[0],variant.size[1],variant.size[2]))
	check(preload("res://tests/coop_building_pack.gd").observe(game,bounds)!=variant.native,"fresh normal client receives rollback of unsaved addon block/model geometry")

func remote_old_epoch_proof(game:Node,config:Dictionary)->void:
	var profiles:RefCounted
	for provider:Dictionary in game.package_context.packages.entries("gameplay.profiles"):profiles=provider.value
	check(profiles!=null and await contention_idle(profiles),"terminal old-frame proof begins only after ordinary current-authority work has settled")
	if profiles==null:return
	var port:RefCounted=profiles._port
	var marker:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(config.unacknowledged_marker))
	var before:PackedByteArray=game.player_hud.inventory.capture_storage_snapshot()
	var path:=String(config.unacknowledged_marker)+".remote"
	FileAccess.open(path+".ready",FileAccess.WRITE).store_8(1)
	check(await contention_wait(path+".authority"),"real host retains its actual native checkpoint before the remote stale-frame attempt")
	if not FileAccess.file_exists(path+".authority"):return
	# Intentionally bypass the already-tested local submit epoch guard. The
	# existing domain port wraps this exact captured old inner frame in the new
	# physical session, so only the real remote gameplay epoch gate can refuse it.
	check(port._send(1,String(marker.wire).hex_decode()),"actual retained ENet domain queues the captured old command frame under the new outer session")
	FileAccess.open(path+".sent",FileAccess.WRITE).store_8(1)
	check(await contention_wait(path+".refused"),"fresh actual host observes old-domain admission removal and no native mutation")
	check(game.player_hud.inventory.capture_storage_snapshot()==before,"remote stale-frame refusal leaves the actual client's private inventory unchanged")

func install_incompatible_source(loader:Node,archive:String)->bool:
	var context:RefCounted=preload("res://addons/tf_runtime/engine/world_context.gd").new("client")
	context.packages.discover_project()
	var active:Dictionary=context.packages.activate("terraforest.runtime")
	var attached:Dictionary=context.attach_installer(loader,ProjectSettings.globalize_path("user://addons"),ProjectSettings.globalize_path("user://addon_install_work")) if active.get("ok",false) else {"ok":false}
	check(active.get("ok",false) and attached.get("ok",false),"browser fixture attaches the ordinary trusted addon installer to its isolated userdata")
	if not attached.get("ok",false):context.close();return false
	var pack=preload("res://tests/coop_source_pack.gd")
	var installed:Dictionary=await pack.install(context,loader,archive)
	var source:RefCounted
	for provider:Dictionary in context.packages.entries("replication.source"):
		if provider.id==pack.SOURCE:source=provider.value
	var valid:bool=installed.get("ok",false) and source!=null and source.required and source.native_owner.is_class("NativePlayerReplica") and source.description()==source.native_owner.replication_description()
	check(valid,"ordinary install activates a real different native codec under the same required source identity before Join")
	context.close();await process_frame;await process_frame
	return valid

func observe_required_source(loader:Node,observation:Dictionary)->void:
	var context:RefCounted=loader._joining_context
	if context==null:return
	observation.runtime_observed=true
	for provider:Dictionary in context.packages.entries("replication.source"):
		if provider.id!=preload("res://tests/coop_source_pack.gd").SOURCE:continue
		var source:RefCounted=provider.value
		if source.native_owner!=null:
			observation.runtime_source_class=source.native_owner.get_class()
			observation.runtime_source_description=source.description()

func required_source_refusal(loader:Node,kind:String,observation:Dictionary)->void:
	var service:RefCounted=loader._joining_service
	var package_host:RefCounted=loader._joining_context.packages if loader._joining_context!=null else null
	var binding_changed:=func(_revision:int):observe_required_source(loader,observation)
	if package_host!=null:package_host.changed.connect(binding_changed)
	observe_required_source(loader,observation)
	var admitted:=false;var deadline:=Time.get_ticks_msec()+240000
	var key:String=preload("res://tests/coop_source_pack.gd").SOURCE
	var expected:="Install required source: "+key if kind=="missing" else "Source implementation mismatch: "+key
	var refused:=""
	while Time.get_ticks_msec()<deadline:
		if service!=null and service.mode=="joined":admitted=true;break
		if String(observation.get("status","")) in ["codecs_mismatch",expected]:refused=String(observation.status)
		if not refused.is_empty() and loader._joining_context==null and not loader._public_closing and not loader.transitioning:break
		await process_frame
	# The frozen world descriptor can refuse the actual required-codec hash
	# before individual family admission. Never accept timeout or arbitrary error.
	check(not admitted and refused in ["codecs_mismatch",expected],"normal browser refuses the actual missing or incompatible required simulation contract before shared play")
	var actual_class:String=observation.get("runtime_source_class","")
	check(observation.get("runtime_observed",false) and (actual_class.is_empty() if kind=="missing" else actual_class=="NativePlayerReplica"),"actual joining-world context confirms the required source is absent or its installed incompatible native codec is active")
	print("REQUIRED_SOURCE_REFUSAL ",JSON.stringify({"case":kind,"reason":refused,"admitted":admitted,"runtime_class":actual_class,"runtime_codec":observation.get("runtime_source_description",{})}))
	if loader._joining_context!=null:await loader._cancel_public_join("Required-source fixture finished")
	await process_frame;await process_frame
	check(loader._joining_context==null and loader._joining_service==null and loader._public_cache==null and not loader.transitioning and not loader._public_closing,"normal refusal drains scene/backend/cache ownership and closes the original connection")
	check(current_scene!=null and current_scene.scene_file_path=="res://demo/worlds.tscn","refused required addon returns to the actual normal world browser")
	if current_scene!=null and current_scene.scene_file_path=="res://demo/worlds.tscn":
		var notice:String=current_scene.notice.text
		check(("components" in notice and "host" in notice and "versions" in notice) if refused=="codecs_mismatch" else notice==refused,"browser shows an actionable compatibility notice after consuming the transient API error")
	var worlds:PackedStringArray=DirAccess.get_files_at("user://worlds") if DirAccess.dir_exists_absolute("user://worlds") else PackedStringArray()
	check(worlds.is_empty(),"required-addon refusal never creates a dummy or personal saved world")
	if package_host!=null and package_host.changed.is_connected(binding_changed):package_host.changed.disconnect(binding_changed)
	package_host=null
	service=null;await process_frame;await process_frame
	print("COOP_REQUIRED_SOURCE assertions=",assertions," failures=",failures);quit(int(failures>0))

func shared_drop_roundtrip(service:RefCounted,profiles:RefCounted,game:Node,config:Dictionary,target:int,capture:bool=true)->bool:
	var inventory:RefCounted=game.player_hud.inventory;var after:Dictionary=inventory.snapshot()
	var deadline:=Time.get_ticks_msec()+15000;var previous_failures:=failures
	var unchanged:PackedByteArray=inventory.capture_storage_snapshot()
	var submitted_before:int=profiles._port.pending_request();var queued_before:Dictionary=profiles._queued_action.duplicate()
	game.app_focused=true;Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	await physics_frame
	play_key(KEY_G,true);play_key(KEY_G,false,true)
	check(inventory.capture_storage_snapshot()==unchanged and profiles._port.pending_request()==submitted_before and profiles._queued_action==queued_before,"shared gameplay rejects G key repeat and Ctrl+G before queuing any owner mutation")
	game.player_hud.inventory_open=true;play_key(KEY_G);game.player_hud.inventory_open=false
	check(inventory.capture_storage_snapshot()==unchanged and profiles._port.pending_request()==submitted_before and profiles._queued_action==queued_before,"shared G cannot drop an inventory selection while its panels are open")
	var observation:={"received":false,"result":{},"request":-1,"receipts":[]}
	var listener:=func(request:int,result:Dictionary):
		if observation.receipts.size()<16:observation.receipts.append({"request":request,"ok":result.get("ok",false),"reason":String(result.get("reason","")).left(128)})
		if request==int(observation.request) and not observation.received:observation.received=true;observation.result=result.duplicate(true)
	profiles._port.receipt.connect(listener)
	var drop_watch=preload("res://tests/coop_capture.gd").GuestInputWatch.new()
	drop_watch.begin(game)
	play_key(KEY_G)
	if profiles._world_requests.size()!=1:
		print("SHARED_G_INPUT_STATE ",JSON.stringify({"focused":game.app_focused,"captured":Input.mouse_mode==Input.MOUSE_MODE_CAPTURED,"entry_blocks":game.player_view.entry.blocks_actions(),"menu":game.session_menu.visible_ui(),"developer":game.session_menu.developer,"workspace":game.session_menu.workspace,"inventory_open":game.player_hud.inventory_open,"active_slot":game.player_hud.active_slot,"fly":game.fly,"loading":game.loading_active,"shutdown":game.shutdown_requested,"terrain_ready":game.terrain.world_ready,"terrain_pending":game.terrain.pending_edit,"action_ready":profiles.action_ready(),"queued_action":not profiles._queued_action.is_empty(),"port_pending":profiles._port.pending_request(),"selection_request":profiles._selection_request,"view":service.view,"view_ready":service._view_ready,"message":game.player_hud.message.text.left(256)}))
	check(profiles._world_requests.size()==1,"normal G exposes its actual tracked intent identity after bounded local arbitration")
	if profiles._world_requests.size()==1:observation.request=profiles._world_requests.keys()[0]
	check(not profiles._port._pending.is_empty(),"normal G input requests the equipped owner's drop without supplying a body, position or profile")
	deadline=Time.get_ticks_msec()+15000
	while not observation.received and Time.get_ticks_msec()<deadline:await process_frame
	check(drop_watch.finish("drop"),"guest keeps movement input during the drop transaction")
	check(observation.received and observation.result.get("ok",false),"actual host validates physical placement and accepts the initiating profile's native drop")
	if not observation.result.get("ok",false):print("SHARED_DROP_REFUSED ",observation.result.get("reason","missing receipt"));profiles._port.receipt.disconnect(listener);return false
	while inventory.snapshot().revision==after.revision and Time.get_ticks_msec()<deadline:await process_frame
	var dropped:Dictionary=inventory.snapshot()
	check(dropped.revision==after.revision+1 and dropped.slots[target].count==0,"only the initiating private inventory receives the committed world-drop debit")
	var drop_id:int=observation.result.id;var batch:int=observation.result.store_item
	deadline=Time.get_ticks_msec()+15000
	while game.pickups.stores[batch].resolve_identity(drop_id)==0 and Time.get_ticks_msec()<deadline:await process_frame
	var handle:int=game.pickups.stores[batch].resolve_identity(drop_id)
	check(handle>0 and game.pickups.stacks[batch].snapshot(drop_id).slots[0]==after.slots[target],"actual public pickup component displays the host's dropped stable entity and exact native stack metadata")
	check(game.pickups.physics.statistics().active==0,"joined game displays shared drops without creating a client physics proxy")
	if handle>0:
		var first_point:Vector3=game.pickups.stores[batch].get_position(handle)
		deadline=Time.get_ticks_msec()+1500
		while game.pickups.stores[batch].get_position(handle).distance_squared_to(first_point)<.000001 and Time.get_ticks_msec()<deadline:await process_frame
		var point:Vector3=game.pickups.stores[batch].get_position(handle)
		var floor_hit:Dictionary=game.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(point+Vector3.UP*2,point-Vector3.UP*3,3,[game.player.get_rid()]))
		check(point.y<first_point.y-.001 or (not floor_hit.is_empty() and absf(point.y-floor_hit.position.y-.17)<.08),"client receives actual host gravity/settling or an already-resting canonical pickup")
		if capture:
			await RenderingServer.frame_post_draw
			var picture:Image=root.get_texture().get_image();picture.resize(1280,720,Image.INTERPOLATE_LANCZOS)
			var bytes:=picture.save_jpg_to_buffer(.6)
			check(bytes.size()<=192*1024,"shared pickup image remains within the declared capture bound")
			if bytes.size()<=192*1024:FileAccess.open(String(config.picture).get_basename()+".pickup.jpg",FileAccess.WRITE).store_buffer(bytes)
	# Ground-cover E has its original aimed priority over nearby loose items.
	# Fence an ordinary upward look before recollection, so this control selects
	# the nearby physical drop rather than an unrelated plant under a stale aim.
	await aim_gather(game,game.camera.global_position+Vector3.UP*2-game.camera.global_basis.z)
	var ground_probe:Dictionary=game.ground_interaction.pickup_probe(game.camera.global_position,game.camera.global_position-game.camera.global_basis.z*3.5)
	check(not ground_probe.get("ok",false),"physical recollection uses acknowledged ordinary aim without an unrelated natural ground target")
	observation.received=false;observation.result={};observation.request=-1
	play_key(KEY_E)
	check(profiles._world_requests.size()==1,"normal E exposes its actual tracked intent identity after bounded local arbitration")
	if profiles._world_requests.size()==1:observation.request=profiles._world_requests.keys()[0]
	check(not profiles._port._pending.is_empty(),"normal E input recollects through actual host-body reach rather than a client target coordinate")
	deadline=Time.get_ticks_msec()+15000
	var terminal_observed:=false
	while not observation.received and Time.get_ticks_msec()<deadline:
		await process_frame
		if not terminal_observed and not observation.received and not profiles._world_requests.has(observation.request):
			terminal_observed=true
			print("SHARED_RECOLLECTION_LOCAL_TERMINAL ",JSON.stringify({"request":observation.request,"last_request":profiles._port.last_request,"pending_request":profiles._port.pending_request(),"queued":not profiles._queued_action.is_empty(),"view":service.view,"notice":String(game._lake_notice).left(160)}))
	print("SHARED_RECOLLECTION_RESULT ",JSON.stringify({"ok":observation.result.get("ok",false),"item":observation.result.get("item",-1),"expected_item":after.slots[target].item,"reason":String(observation.result.get("reason","")).left(128),"request":observation.request,"last_request":profiles._port.last_request,"pending_request":profiles._port.pending_request(),"queued":not profiles._queued_action.is_empty(),"world_request_tracked":profiles._world_requests.has(observation.request),"notice":String(game._lake_notice).left(160),"receipts":observation.receipts}))
	check(observation.received and observation.result.get("ok",false) and observation.result.get("item",-1)==after.slots[target].item,"host performs the canonical pickup-to-owner transaction on the same connection")
	while inventory.snapshot().revision==dropped.revision and Time.get_ticks_msec()<deadline:await process_frame
	var recovered:Dictionary=inventory.snapshot();var exact:=false
	for row:Dictionary in recovered.slots:
		if row==after.slots[target]:exact=true
	check(recovered.revision==dropped.revision+1 and exact,"shared recollection restores exact item quantity, wear and bucket metadata through owner-private native records")
	deadline=Time.get_ticks_msec()+15000
	while (game.pickups.stores[batch].resolve_identity(drop_id)!=0 or game.pickups.stacks[batch].has_contents(drop_id)) and Time.get_ticks_msec()<deadline:await process_frame
	check(game.pickups.stores[batch].resolve_identity(drop_id)==0 and not game.pickups.stacks[batch].has_contents(drop_id),"actual shared collection retires both the public dropped entity and its projected metadata")
	profiles._port.receipt.disconnect(listener)
	return failures==previous_failures

func play_key(code:int,echo:bool=false,ctrl:bool=false)->void:
	var event:=InputEventKey.new();event.physical_keycode=code;event.keycode=code;event.unicode=103 if code==KEY_G else 101
	event.pressed=true;event.echo=echo;event.ctrl_pressed=ctrl;Input.parse_input_event(event);Input.flush_buffered_events()
	var release:=InputEventKey.new();release.physical_keycode=code;release.keycode=code;release.pressed=false;Input.parse_input_event(release);Input.flush_buffered_events()

func shared_container_count(game:Node)->int:
	var slots:Array=game.storage.box_state.get("slots",[])
	return int(slots[0].count) if game.storage.opened and not slots.is_empty() else -1
func zombie_loot_proof(profiles:RefCounted,game:Node,id:int)->void:
	var loot:Node=game.corpse_loot
	var deadline:=Time.get_ticks_msec()+12000
	while not loot.remote_bodies.has(id) and Time.get_ticks_msec()<deadline:await process_frame
	check(loot.remote_bodies.has(id) and loot.ui.store!=loot.store and not loot.ui.store.has_contents(id),"guest sees the fallen body without revealing private loot before search")
	if not loot.remote_bodies.has(id):return
	for attempt in 4:
		await aim_gather(game,loot.search_point(id))
		if loot.aimed_id()==id:break
	if loot.aimed_id()!=id:print("LOOT_AIM ",[game.camera.global_position,loot.search_point(id),loot.aimed_id()])
	check(loot.aimed_id()==id,"the guest can aim at the torso from the shared replica")
	deadline=Time.get_ticks_msec()+12000
	play_key(KEY_E)
	while not loot.ui.opened and Time.get_ticks_msec()<deadline:await process_frame
	check(loot.ui.opened and loot.ui.identity==id,"real guest E input opens the matching private zombie inventory")
	if not loot.ui.opened:return
	while not profiles.containers()._requests.is_empty() and Time.get_ticks_msec()<deadline:await process_frame
	var bag:RefCounted=game.player_hud.inventory
	var before:=inventory_amount(bag,102)
	var count:int=loot.ui.box_state.slots[1].count
	loot.ui.storage_list.select(1);loot.ui.quantity.value=1
	check(loot.ui.move_selected(false),"guest withdraws from the actual zombie loot grid")
	while (inventory_amount(bag,102)==before or loot.ui.box_state.slots[1].count==count) and Time.get_ticks_msec()<deadline:await process_frame
	check(inventory_amount(bag,102)==before+1 and loot.ui.box_state.slots[1].count==count-1 and not loot.store.has_contents(id),"guest receives one item and a refreshed loot view without modifying the saved local owner")
	if loot.ui.opened:play_key(KEY_E)
	while not profiles._port._pending.is_empty() and Time.get_ticks_msec()<deadline:await process_frame
	check(not loot.ui.opened and profiles.containers()._expected.is_empty(),"guest closes loot and returns to gameplay")

func container_proof(profiles:RefCounted,game:Node,config:Dictionary)->void:
	var path:String=String(config.replay_oracle)+".container";var deadline:=Time.get_ticks_msec()+30000;var fixture:Dictionary={}
	while Time.get_ticks_msec()<deadline:
		if FileAccess.file_exists(path):
			var decoded:Variant=JSON.parse_string(FileAccess.get_file_as_string(path))
			if decoded is Dictionary:fixture=decoded
		if not fixture.is_empty() and game.storage.collection.get_instance(int(fixture.identity)).size()==12:break
		await process_frame
	check(not fixture.is_empty() and game.storage.collection.get_instance(int(fixture.get("identity",0))).size()==12,"actual live world replay publishes the host's new chest before private storage admission")
	if fixture.is_empty():return
	deadline=Time.get_ticks_msec()+15000
	while game.player_hud.progression.capture_storage_snapshot().hex_encode().sha256_text()!=fixture.progression and Time.get_ticks_msec()<deadline:await process_frame
	check(game.player_hud.progression.capture_storage_snapshot().hex_encode().sha256_text()==fixture.progression,"actual owner-private canonical source delivers exact remote XP and skill ranks without including them in the public world")
	check(profiles.state_revision("progression",game.player_hud.progression.snapshot().revision)>=0,"joined controls obtain the real authoritative progression revision through the generic source")
	var bounds:AABB=game.storage.collection.instance_obstacle_bounds(int(fixture.identity))
	deadline=Time.get_ticks_msec()+15000
	while (not game.structures.is_collision_region_ready(bounds) or not game.structures.is_model_render_region_ready(bounds)) and Time.get_ticks_msec()<deadline:await process_frame
	check(game.structures.is_collision_region_ready(bounds) and game.structures.is_model_render_region_ready(bounds),"live model publication completes actual collider and render fences before the storage gesture")
	var target:=Vector3(fixture.target[0],fixture.target[1],fixture.target[2])
	var direction:Vector3=(target-game.camera.global_position).normalized()
	game.yaw=atan2(-direction.x,-direction.z);game.pitch=asin(direction.y);game.camera.rotation.x=game.pitch
	game.app_focused=true;Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	for frame in 8:await physics_frame
	var session:RefCounted=profiles._session.get_ref();var pose_source:RefCounted
	for provider:Dictionary in game.package_context.packages.entries("replication.source"):
		if provider.value.native_owner!=null and provider.value.native_owner.is_class("NativePlayerReplica"):pose_source=provider.value
	var sampled:int=pose_source._sequence if pose_source!=null else -1
	deadline=Time.get_ticks_msec()+15000
	while pose_source!=null and Time.get_ticks_msec()<deadline:
		var pose:Dictionary=pose_source.native_owner.actor_state(session.entity)
		if session.stats().view_ready and pose.get("baseline",false) and pose.get("ack",-1)>=sampled and sampled>0:break
		await process_frame
	var acknowledged:Dictionary=pose_source.native_owner.actor_state(session.entity) if pose_source!=null else {}
	check(session.stats().view_ready and sampled>0 and acknowledged.get("ack",-1)>=sampled,"actual authoritative player snapshot acknowledges the aimed input after the live collision-view transition")
	print("SHARED_CONTAINER_POSE ",JSON.stringify({"sampled":sampled,"acknowledged":acknowledged,"view":session.view,"view_ready":session.stats().view_ready,"pitch":game.pitch,"yaw":game.yaw}))
	check((-game.camera.global_basis.z).dot(direction)>.999,"normal input pose aims the real camera at the chest without an inverted vertical angle")
	var observation:={"received":false,"result":{},"request":profiles._port.last_request+1}
	var listener:=func(request:int,result:Dictionary):
		if request==int(observation.request) and not observation.received:observation.received=true;observation.result=result.duplicate(true)
	profiles._port.receipt.connect(listener);play_key(KEY_E)
	deadline=Time.get_ticks_msec()+15000
	while (not observation.received or not game.storage.opened) and Time.get_ticks_msec()<deadline:await process_frame
	check(observation.received and observation.result.get("ok",false) and game.storage.opened and game.storage.identity==int(fixture.identity),"normal E opens actual host-validated chest UI through its scoped private native snapshot")
	if not game.storage.opened:print("SHARED_CONTAINER_REFUSED ",observation.result.get("reason","missing receipt"));profiles._port.receipt.disconnect(listener);return
	check(game.storage.box_state.slots[0].item==102 and game.storage.box_state.slots[0].count==5,"actual client storage panel receives exact saved native chest contents")
	if config.get("optional_items",false):
		await optional_item_storage(profiles,game,config)
		if failures>0 or not game.storage.opened:return
	var before:int=game.player_hud.inventory.snapshot().revision
	game.storage.storage_list.select(0);game.storage.quantity.value=1;observation.received=false;observation.request=profiles._port.last_request+1
	check(game.storage.move_selected(false),"normal Take items button queues an authoritative container transaction")
	deadline=Time.get_ticks_msec()+15000
	while (not observation.received or game.player_hud.inventory.snapshot().revision==before or shared_container_count(game)!=4) and Time.get_ticks_msec()<deadline:await process_frame
	var withdrawn:bool=observation.received and observation.result.get("ok",false) and game.player_hud.inventory.snapshot().revision==before+1 and shared_container_count(game)==4
	check(withdrawn,"actual chest and initiating private inventory converge after native withdrawal")
	if not withdrawn:print("SHARED_WITHDRAW_REFUSED ",observation.result.get("reason","missing receipt"));profiles._port.receipt.disconnect(listener);return
	var slot:=-1
	for index in range(10,32):
		if game.player_hud.inventory.snapshot().slots[index].item==102:slot=index;break
	# Carried grants can merge onto a belt stack. Move it through the same HUD
	# action into a real backpack slot if the panel cannot select it directly.
	if slot<0:
		var source:=-1;var destination:=-1;var inventory:Dictionary=game.player_hud.inventory.snapshot()
		for index in range(32):
			if inventory.slots[index].item==102 and source<0:source=index
			if index>=10 and inventory.slots[index].count==0 and destination<0:destination=index
		if source>=0 and destination>=0:
			profiles.request_move_stack(source,destination,1,inventory.revision)
			while game.player_hud.inventory.snapshot().revision==inventory.revision and Time.get_ticks_msec()<deadline:await process_frame
			slot=destination
	check(slot>=10,"owned withdrawn item is selectable through the normal carried-storage grid")
	while not profiles._port._pending.is_empty() and Time.get_ticks_msec()<deadline:await process_frame
	if slot>=10:
		game.storage.refresh();game.storage.player_list.select(slot);game.storage.quantity.value=1;before=game.player_hud.inventory.snapshot().revision;observation.received=false;observation.request=profiles._port.last_request+1
		check(game.storage.move_selected(true),"normal Store items button returns the actual owned stack through the host")
		deadline=Time.get_ticks_msec()+15000
		while (not observation.received or game.player_hud.inventory.snapshot().revision==before or shared_container_count(game)!=5) and Time.get_ticks_msec()<deadline:await process_frame
		check(observation.received and observation.result.get("ok",false) and game.player_hud.inventory.snapshot().revision==before+1 and shared_container_count(game)==5,"native deposit restores exact shared contents without refilling either player")
	while not profiles._port._pending.is_empty() and Time.get_ticks_msec()<deadline:await process_frame
	play_key(KEY_E);deadline=Time.get_ticks_msec()+15000
	while (game.storage.opened or not profiles.containers()._views.is_empty() or not profiles._port._pending.is_empty()) and Time.get_ticks_msec()<deadline:await process_frame
	check(not game.storage.opened and profiles.containers()._expected.is_empty(),"normal E closes the private storage view and restores shared gameplay input")
	profiles._port.receipt.disconnect(listener)
	if int(fixture.get("loot_id",0))>0:await zombie_loot_proof(profiles,game,int(fixture.loot_id))
	var avatar_watch=preload("res://tests/coop_capture.gd").AvatarWatch.new()
	if config.get("shot_feedback",false):
		await torch_feedback(profiles,game,config)
		await watch_host_excavation(session,game,config)
		if not session._view_ready:
			check(false,"guest view is ready for subsequent gathering")
			return
		avatar_watch.begin(session)
	await gathering_proof(profiles,game,fixture,bool(config.get("resume_profile",false)))
	if not is_instance_valid(game):return
	await ground_terrain_proof(game,config)
	await normal_hud_proof(profiles,game,config)
	await normal_building_proof(profiles,game,config)
	if config.get("shot_feedback",false):
		check(avatar_watch.finish(),"host character stays visible to the guest on every frame through gathering and terrain edits")
	await normal_variant_proof(profiles,game,config)

func optional_item_storage(_profiles:RefCounted,_game:Node,_config:Dictionary)->void:
	check(false,"optional-item network proof requires its explicit addon client driver")

func normal_variant_proof(profiles:RefCounted,game:Node,config:Dictionary)->void:
	var pack=preload("res://tests/coop_building_pack.gd");var path:String=String(config.replay_oracle)+".variant"
	if not config.get("resume_profile",false) and not FileAccess.file_exists(String(config.replay_oracle)+".building"):
		check(false,"addon placement requires the preceding earned-material block proof to complete");return
	if config.get("resume_profile",false):
		var saved:Variant=JSON.parse_string(FileAccess.get_file_as_string(path))
		check(saved is Dictionary,"fresh client retains bounded coordinates for its paid addon building")
		if saved is Dictionary:
			var bounds:=AABB(Vector3(saved.position[0],saved.position[1],saved.position[2]),Vector3(saved.size[0],saved.size[1],saved.size[2]))
			var observed:Dictionary=pack.observe(game,bounds);var collision:bool=game.structures.is_collision_region_ready(bounds);var rendered:bool=game.structures.is_model_render_region_ready(bounds)
			if observed!=saved.native or not collision or not rendered:print("COOP_VARIANT_RESTORE_OBSERVATION ",JSON.stringify({"expected":saved.native,"actual":observed,"collision":collision,"rendered":rendered}))
			check(observed==saved.native and collision and rendered,"fresh downloaded client restores exact paid addon blocks, stable model IDs/transforms and real collider/view fences")
		return
	var hud:Node=game.player_hud;var inventory:RefCounted=hud.inventory;var index:=-1;var slot:=-1
	for at in game.structure_prefabs.size():
		if game.structure_prefabs[at].get_meta("tf_variant_id","")==pack.ID:index=at;break
	for at in 32:
		if inventory.snapshot().slots[at].item==101:slot=at;break
	check(index>=0 and slot>=0,"ordinary construction catalog discovers the installed addon definition without another network registration")
	if index<0 or slot<0:return
	hud.equip_inventory(slot);var deadline:=Time.get_ticks_msec()+15000
	while (hud.active_item!=101 or not hud._pending_transfer.is_empty()) and Time.get_ticks_msec()<deadline:await process_frame
	held_key(KEY_ALT,true);await process_frame
	var details:Button
	for button:Node in game.session_menu.developer_hud.content.find_children("*","Button",true,false):
		if button.text=="Prefabs / detailed settings":details=button;break
	if details==null:check(false,"normal Building settings remain available for the addon");held_key(KEY_ALT,false);return
	details.pressed.emit();held_key(KEY_ALT,false);await process_frame
	game.construction_palette.prefab.select(index+1);game.construction_palette.prefab.item_selected.emit(index+1)
	check(game.session_menu.current_page=="Building" and game.structure_prefab_index==index and not game.session_menu.developer,"normal visible Building dropdown selects the installed addon without developer authoring")
	play_key(KEY_ESCAPE);await process_frame;game.app_focused=true;Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	var block:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(String(config.replay_oracle)+".building"))
	var cell:=Vector3i(block.cell[0],block.cell[1],block.cell[2])
	await aim_gather(game,Vector3(cell)+Vector3(.5,1,.5))
	var response:={"result":{}}
	var listener:=func(_request:int,result:Dictionary):
		if not result.get("ok",false) or result.get("status","") in ["placed","refused","resync"]:response.result=result
	var port:RefCounted=profiles._port;port.receipt.connect(listener)
	if config.get("crash_before_publication",false):
		check(await contention_idle(profiles),"pre-publication fault starts with settled actual private requests")
		var expected:={"profile":port.actor,"inventory":inventory.capture_storage_snapshot().hex_encode().sha256_text(),"equipment":game.player_hud.equipment.capture_storage_snapshot().hex_encode().sha256_text(),"progression":game.player_hud.progression.capture_storage_snapshot().hex_encode().sha256_text()}
		check(contention_publish(config.unsaved_client_baseline,expected),"ordinary addon controls publish only bounded private checkpoint observations before requesting preparation")
		check(await contention_wait(config.unsaved_baseline),"normal addon request waits for the actual completed pre-placement native Save")
		if not FileAccess.file_exists(config.unsaved_baseline):port.receipt.disconnect(listener);return
	var before:PackedByteArray=inventory.capture_storage_snapshot();var brick:=inventory_amount(inventory,101);var wood:=inventory_amount(inventory,102)
	var press:=InputEventMouseButton.new();press.button_index=MOUSE_BUTTON_RIGHT;press.pressed=true;Input.parse_input_event(press);Input.flush_buffered_events()
	var release:=InputEventMouseButton.new();release.button_index=MOUSE_BUTTON_RIGHT;Input.parse_input_event(release);Input.flush_buffered_events()
	check(inventory.capture_storage_snapshot()==before,"normal addon right click retains all private materials while native preparation is pending")
	check(profiles._building._starting>=0 or not profiles._building._ticket.is_empty(),"ordinary addon right click reaches the same reflected authority binding as native unit controls")
	if config.get("construction_refusal",false):
		deadline=Time.get_ticks_msec()+25000
		while response.result.is_empty() and profiles._port==port and is_instance_valid(game) and Time.get_ticks_msec()<deadline:await process_frame
		check(response.result.get("status","")=="refused","actual remote preparing request receives its asynchronous refused terminal result")
		check(inventory.capture_storage_snapshot()==before,"asynchronous remote refusal preserves the entire private inventory byte exactly without a partial payment")
		deadline=Time.get_ticks_msec()+15000
		while (profiles._building._starting>=0 or not profiles._building._ticket.is_empty()) and Time.get_ticks_msec()<deadline:await process_frame
		check(profiles._building._starting<0 and profiles._building._ticket.is_empty(),"normal client retires the refused preparation ticket instead of leaving Construction blocked")
		var refusal_path:String=String(config.replay_oracle)+".build_refusal"
		check(await contention_wait(refusal_path),"ordinary client retry waits for the authority's real queued Save and definition reactivation")
		if not FileAccess.file_exists(refusal_path):port.receipt.disconnect(listener);return
		var facts:Variant=JSON.parse_string(FileAccess.get_file_as_string(refusal_path))
		check(facts is Dictionary and facts.get("saved",false) and facts.get("reactivated",false) and facts.get("status","")=="refused" and facts.get("inventory","")==before.hex_encode().sha256_text(),"independent authority/client facts agree on rejected preparation, intact materials and actual completed Save")
		response.result={}
		Input.parse_input_event(press);Input.flush_buffered_events();Input.parse_input_event(release);Input.flush_buffered_events()
		check(profiles._building._starting>=0 or not profiles._building._ticket.is_empty(),"a second ordinary right click starts a fresh request after the asynchronous refusal")
	if config.get("crash_before_publication",false):
		deadline=Time.get_ticks_msec()+35000
		while profiles._port==port and is_instance_valid(game) and Time.get_ticks_msec()<deadline:await process_frame
		port.receipt.disconnect(listener)
		check(FileAccess.file_exists(config.prepublication_marker) and response.result.get("status","")!="placed" and (profiles._port!=port or not is_instance_valid(game)),"actual owned-host interruption ends native preparation before successful addon publication reaches the client")
		return
	deadline=Time.get_ticks_msec()+25000
	while response.result.is_empty() and profiles._port==port and is_instance_valid(game) and Time.get_ticks_msec()<deadline:await process_frame
	port.receipt.disconnect(listener)
	var placed:bool=response.result.get("status","")=="placed"
	check(placed,"actual authoritative addon placement completes original native preparation, private payment and coherent journal publication")
	if not placed:print("COOP_VARIANT_REFUSED ",response.result.get("reason","No completed placement receipt"));return
	var bounds:AABB=response.result.bounds
	deadline=Time.get_ticks_msec()+15000
	while (not profiles._building._ticket.is_empty() or inventory_amount(inventory,101)!=brick-1 or inventory_amount(inventory,102)!=wood-2) and Time.get_ticks_msec()<deadline:await process_frame
	var observed:Dictionary=pack.observe(game,bounds)
	check(inventory_amount(inventory,101)==brick-1 and inventory_amount(inventory,102)==wood-2 and not observed.is_empty() and observed.models.size()==1 and game.structures.is_collision_region_ready(bounds) and game.structures.is_model_render_region_ready(bounds),"same client receives exact private block/model recipe debit, stable native instance and collider/view fences before success feedback")
	var value:=JSON.stringify({"position":[bounds.position.x,bounds.position.y,bounds.position.z],"size":[bounds.size.x,bounds.size.y,bounds.size.z],"native":observed})
	check(value.length()<4096,"addon observation contains only bounded geometry identities and no profile or world copy")
	if value.length()<4096:FileAccess.open(path,FileAccess.WRITE).store_string(value)
	game.structure_prefab_index=-1;game.structure_mode=false;play_key(KEY_1)
	await aim_gather(game,bounds.get_center());game.set_meta("coop_paid_block_capture",true)

func normal_hud_proof(profiles:RefCounted,game:Node,config:Dictionary)->void:
	var hud:Node=game.player_hud
	check(hud.enabled and hud.craft_request.is_valid() and hud.skill_request.is_valid() and hud.equipment_request.is_valid() and hud.use_request.is_valid(),"normal joined scene enables the complete HUD only with authority-bound player operations")
	var developer_hidden:=true
	for child:Node in hud.side_tabs.get_children():
		if child is Button and hud.developer_pages.has(child.text) and child.visible:developer_hidden=false
	check(developer_hidden,"actual shared HUD hides unported developer inventory pages")
	hud.show_side("Dev Bag",false)
	check(hud.active_tab!="Dev Bag" and not hud.developer_panel.visible,"actual shared HUD refuses direct unported developer navigation")
	if not config.get("resume_profile",false):await gather_recipe_fibre(game,2)
	play_key(KEY_TAB);await process_frame
	check(hud.inventory_open and hud.modal.visible,"normal Tab opens the actual shared backpack")
	if not hud.inventory_open:return
	var inventory:RefCounted=hud.inventory
	if not config.get("resume_profile",false):
		var craft=preload("res://addons/player_runtime/crafting.gd");var recipe:=-1
		for i in craft.RECIPES.size():
			if craft.RECIPES[i].outputs==[301,1]:recipe=i;break
		var before:PackedByteArray=inventory.capture_storage_snapshot();var fiber:int=inventory_amount(inventory,204);var xp:int=hud.progression.snapshot().xp
		check(recipe>=0 and fiber>=2,"normal ground gathering supplies actual fibre for the original hood recipe without an inventory grant")
		if recipe<0 or fiber<2:play_key(KEY_TAB);return
		hud.recipe_buttons[recipe].pressed.emit()
		check(inventory.capture_storage_snapshot()==before and hud._pending_profile.get("kind","")=="craft","normal recipe button queues costs/output/XP without local mutation")
		var deadline:=Time.get_ticks_msec()+15000
		while (inventory_amount(inventory,301)!=1 or hud.progression.snapshot().xp<=xp or not hud._pending_profile.is_empty()) and Time.get_ticks_msec()<deadline:await process_frame
		check(inventory_amount(inventory,301)==1 and inventory_amount(inventory,204)==fiber-2 and hud.progression.snapshot().xp==xp+preload("res://addons/player_runtime/progression_rules.gd").crafting_xp(craft.RECIPES[recipe]),"actual host crafting consumes gathered fibre once and privately delivers original output and XP")
		hud.show_side("Character");var slot:=-1
		for i in 32:
			if inventory.snapshot().slots[i].item==301:slot=i;break
		check(slot>=0,"crafted clothing remains an actual carried native item before equipping")
		if slot>=0:
			var data:Dictionary=hud.drag_data("player",slot);before=inventory.capture_storage_snapshot()
			hud.character_panel.drop_stack("equipment",0,data)
			check(inventory.capture_storage_snapshot()==before and hud._pending_profile.get("kind","")=="equipment","normal Character drag requests its own clothing transaction without optimistic debit")
			deadline=Time.get_ticks_msec()+15000
			while (hud.equipment.snapshot(1).slots[0].item!=301 or not hud._pending_profile.is_empty()) and Time.get_ticks_msec()<deadline:await process_frame
			check(hud.equipment.snapshot(1).slots[0].item==301 and inventory_amount(inventory,301)==0 and hud._pending_profile.is_empty(),"actual private inventory/equipment publication completes the normal clothing gesture")
			check(hud.resource_feed.active.all(func(entry:Dictionary)->bool:return entry.item!=301 or entry.count<=1),"actual shared clothing feedback never counts one crafted hood again when worn")
		hud.show_side("Skills");var progression:Dictionary=hud.progression.snapshot();var rank:int=progression.skills[2]
		check(progression.points>0,"actual native profile has a skill point for the normal Skills control")
		if progression.points>0:
			hud.skills_panel.buttons[1].pressed.emit();deadline=Time.get_ticks_msec()+15000
			print("SHARED_SKILL_QUEUED ",JSON.stringify({"before":progression,"shown_revision":hud.skills_panel.shown_revision,"pending":hud._pending_profile,"transport_pending":not profiles._port._pending.is_empty(),"message":hud.message.text.left(128)}))
			check(hud._pending_profile.get("kind","")=="skill" and hud.progression.snapshot().skills[2]==rank,"normal Skills button queues the current private projection without an optimistic local rank change")
			while (hud.progression.snapshot().skills[2]==rank or not hud._pending_profile.is_empty()) and Time.get_ticks_msec()<deadline:await process_frame
			print("SHARED_SKILL_RESULT ",JSON.stringify({"before":progression,"after":hud.progression.snapshot(),"pending":hud._pending_profile,"transport_pending":not profiles._port._pending.is_empty(),"message":hud.message.text.left(128)}))
			check(hud.progression.snapshot().skills[2]==rank+1 and hud.progression.snapshot().points==progression.points-1,"normal Skills button spends exactly one authoritative point in the initiating native profile")
	else:
		hud.show_side("Character")
		check(hud.equipment.snapshot(1).slots[0].item==301 and inventory_amount(inventory,301)==0,"fresh normal Character view retains crafted/worn clothing without duplication or a new grant")
	play_key(KEY_TAB);await process_frame
	check(not hud.inventory_open and profiles.ready(),"normal Tab closes shared HUD and returns to the same playable profile")

func walk_ground_target(game:Variant,point:Vector3)->bool:
	if not is_instance_valid(game):return false
	var measure:=WalkMeasure.new()
	if not measure.start(self,game,motion_control_port):check(false,"walking measurement binds the actual native player owner");return false
	var reached:bool=await _walk_ground_target(game,point)
	measure.finish(self,reached)
	return reached

func _walk_ground_target(game:Variant,point:Vector3)->bool:
	# Like the existing tree-walk adapter, restore gameplay capture on the
	# non-input test desktop after ordinary UI owners have released the mouse.
	if not is_instance_valid(game):return false
	game.app_focused=true;Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	await physics_frame
	if not is_instance_valid(game):return false
	var deadline:=Time.get_ticks_msec()+12000
	var progress_at:=Time.get_ticks_msec();var previous:Vector3=game.player.global_position
	var detour_until:=0;var jump_until:=0;var detours:=0
	held_key(KEY_W,true)
	while is_instance_valid(game) and Time.get_ticks_msec()<deadline:
		if Vector2(game.player.global_position.x-point.x,game.player.global_position.z-point.z).length()<=.95:
			# Predicted arrival is provisional. Release normally and observe the
			# acknowledged authority pose before deciding whether we arrived.
			held_key(KEY_W,false);held_key(KEY_A,false);held_key(KEY_D,false);held_key(KEY_SPACE,false)
			detour_until=0;jump_until=0
			if not await movement_fence(game):return false
			if Vector2(game.player.global_position.x-point.x,game.player.global_position.z-point.z).length()<=1.8:break
			held_key(KEY_W,true)
		var now:=Time.get_ticks_msec()
		if now-progress_at>=900:
			if game.player.global_position.distance_squared_to(previous)<.04:
				detours+=1;detour_until=now+1100;jump_until=now+180
				print("GROUND_WALK_DETOUR ",JSON.stringify({"attempt":detours,"position":str(game.player.global_position),"goal":str(point),"slide_collisions":game.player.get_slide_collision_count()}))
			previous=game.player.global_position;progress_at=now
		# Bounded human-input manoeuvres around a blocking trunk/stone or small
		# excavation edge. This makes no AI/global route qualification claim.
		held_key(KEY_D,now<detour_until and detours%4<3);held_key(KEY_A,now<detour_until and detours%4>=3);held_key(KEY_SPACE,now<jump_until)
		var toward:Vector3=point-game.player.global_position;game.yaw=atan2(-toward.x,-toward.z);game.pitch=0;game.camera.rotation.x=0;await process_frame
	# Disconnect can free the scene at any yield. Always release injected input
	# before returning the original failed route to the caller.
	held_key(KEY_W,false);held_key(KEY_A,false);held_key(KEY_D,false);held_key(KEY_SPACE,false)
	if not is_instance_valid(game):return false
	var available:bool=game._movement_input_available();var observed_key:bool=game.controls.held.has(KEY_W)
	if not await movement_fence(game):return false
	var landing_deadline:=Time.get_ticks_msec()+3000
	while is_instance_valid(game) and not game.player.is_on_floor() and Time.get_ticks_msec()<landing_deadline:await physics_frame
	if not is_instance_valid(game):return false
	var distance:float=Vector2(game.player.global_position.x-point.x,game.player.global_position.z-point.z).length()
	print("GROUND_WALK_OBSERVATION ",JSON.stringify({"elapsed_ms":Time.get_ticks_msec()-deadline+12000,"remaining_horizontal":distance,"height_difference":point.y-game.player.global_position.y,"input_available":available,"key_observed":observed_key,"position":str(game.player.global_position),"goal":str(point),"detours":detours,"grounded":game.player.is_on_floor()}))
	return distance<=1.8 # Native E probe and authority still enforce actual reach.
func gather_building_stone(game:Node)->void:
	var inventory:RefCounted=game.player_hud.inventory
	var blocked:Dictionary={};var catalog=preload("res://addons/world_ecosystem/ground_catalog.gd")
	for attempt in 12:
		if inventory_amount(inventory,201)>=2:return
		var selected:Dictionary={};var nearest:=40.0*40.0
		for rows:Array in game.ground_cover.resident.values():
			var row:Dictionary=rows[0]
			for index in row.ids.size():
				if row.ids[index]>=4294967296 or blocked.has(int(row.ids[index])) or game.ground_cover.removed.contains(int(row.ids[index])):continue
				var point:=Vector3(row.transforms[index*12+3],row.transforms[index*12+7],row.transforms[index*12+11])
				var distance:float=game.player.global_position.distance_squared_to(point)
				if distance>=nearest or absf(point.y-game.player.global_position.y)>2:continue
				var obstruction:Dictionary=game.structures.blocks.raycast_scene(game.player.global_position+Vector3.UP*.5,point+Vector3.UP*.5,7,[game.player.get_rid()])
				if not obstruction.is_empty():continue
				selected={"id":row.ids[index],"point":point};nearest=distance
		check(not selected.is_empty(),"existing natural stone is available for the original brick recipe without a grant")
		if selected.is_empty():return
		var point:Vector3=selected.point
		check(await walk_ground_target(game,point),"normal replicated walking reaches the undepleted stone inside conservative E reach")
		await aim_gather(game,point+Vector3.UP*.1)
		var aimed:Dictionary=game.ground_interaction.pickup_probe(game.camera.global_position,game.camera.global_position-game.camera.global_basis.z*3.5)
		if not aimed.get("ok",false) or aimed.hit.get("large",false) or int(aimed.hit.id)>=4294967296:
			blocked[int(selected.id)]=true;continue
		# Normal E can meet a nearer flower/fern before the stone. Observe that
		# actual target and its canonical reward; never reinterpret it as stone.
		var actual:Dictionary=aimed.hit;var item:int=catalog.REWARDS[int(actual.species)]
		print("STONE_E_TARGET ",JSON.stringify({"selected":selected.id,"actual":actual.id,"species":actual.species,"reward":item}))
		var before:int=inventory_amount(inventory,item);play_key(KEY_E);var deadline:=Time.get_ticks_msec()+15000
		while (inventory_amount(inventory,item)<=before or not game.ground_cover.removed.contains(int(actual.id))) and Time.get_ticks_msec()<deadline:await process_frame
		var collected:bool=inventory_amount(inventory,item)>before and game.ground_cover.removed.contains(int(actual.id))
		check(collected,"normal E depletes its actual natural target and delivers the original native reward while gathering building stone")
		if not collected:return

func guest_navigation(service:RefCounted,game:Node)->void:
	var roster:RefCounted=service.social
	var guide=game.destination_guide
	var deadline:=Time.get_ticks_msec()+5000
	while roster.invitation(service.principal)==0 and Time.get_ticks_msec()<deadline:await process_frame
	check(roster.invitation(service.principal)==1 and roster.party_action("accept",1).is_empty(),"guest accepts the host's live party invitation")
	deadline=Time.get_ticks_msec()+5000
	while (guide.team.is_empty() or not guide.team[0].position.is_finite()) and Time.get_ticks_msec()<deadline:await process_frame
	check(guide.team.size()==1 and guide.team[0].id==1 and guide.team[0].position.is_finite(),"guest receives the actual host's party position")
	game.session_menu.set_open(false);game.app_focused=true;Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	var panel:Control=game.session_menu.pages.Addons.get_child(0)
	var custom:="addon.player_hud"
	var mounted:bool=game.package_context.packages.is_active(custom)
	if not mounted:check(panel.request_action("enable",custom).ok,"guest enables the alternate HUD")
	deadline=Time.get_ticks_msec()+5000
	while game.package_context.downloads.status!="idle" and Time.get_ticks_msec()<deadline:await process_frame
	await process_frame
	var widget:Control=game.player_hud.presentation.view("minimap")
	if widget!=null:widget._sample()
	print("GUEST_MINIMAP mounted=",widget!=null," visible=",widget!=null and widget.visible," party=",widget.party if widget!=null else [])
	check(widget!=null and widget.visible and widget.party.size()==1 and widget.party[0].z==1,"the guest minimap shows the host's matching party badge")
	var atlas=game.world_map
	var ready:bool=atlas.texture!=null
	var builds:int=atlas.builds
	var started:=Time.get_ticks_msec()
	play_key(KEY_M);await process_frame;await RenderingServer.frame_post_draw
	print("GUEST_MAP_OPEN prepared=",ready," builds=",builds," elapsed_ms=",Time.get_ticks_msec()-started," trader=",game.trader.ride.spawn_position()," introduction=",game.quests.current().introduction)
	check(ready and atlas.opened and atlas.texture!=null and atlas.builds==builds,"guest M opens the prepared map without starting a survey")
	check(atlas.view.party_labels.size()==1,"guest M draws the nearby host's named party marker")
	var merchant:Vector3=game.trader.ride.spawn_position()
	if game.quests.current().phase==0 and game.quests.current().cycle==0:
		check(guide.destination.get("position",Vector3.INF)==merchant,"first-time guest gets directions to the actual trader")
	check(merchant.is_finite() and atlas.trader_button.visible and atlas.view.trader_label.has_area(),"guest M shows the trader even outside the viewport")
	atlas.trader_button.pressed.emit()
	check(guide.destination.get("position",Vector3.INF)==merchant and atlas.view.center.is_equal_approx(Vector2(merchant.x,merchant.z)),"guest chooses the trader without changing quest progress")
	guide.clear();guide.refresh()
	play_key(KEY_M);await process_frame
	check(atlas.block_survey.ticket==0 and atlas.model_survey.ticket==0 and atlas.block_survey.lease==0 and atlas.model_survey.lease==0,"closing guest M releases unfinished overlay reads and checkpoints")
	if not mounted:check(panel.request_action("disable",custom).ok,"guest restores the original HUD")
	deadline=Time.get_ticks_msec()+5000
	while game.package_context.downloads.status!="idle" and Time.get_ticks_msec()<deadline:await process_frame
	check(game.package_context.packages.is_active(custom)==mounted and game.terrain.backend.native.residency_stats().storage_failures==0,"map use restores the original HUD and reads only available pages")
	check(roster.party_action("leave").is_empty(),"guest can leave the party after checking markers")
	deadline=Time.get_ticks_msec()+5000
	while not guide.team.is_empty() and Time.get_ticks_msec()<deadline:await process_frame
	check(guide.team.is_empty(),"departed party no longer supplies live positions")

func normal_building_proof(profiles:RefCounted,game:Node,config:Dictionary)->void:
	var path:String=String(config.replay_oracle)+".building"
	var blocks:Node3D=game.structures.blocks;var hud:Node=game.player_hud;var inventory:RefCounted=hud.inventory
	if config.get("resume_profile",false):
		var saved:Variant=JSON.parse_string(FileAccess.get_file_as_string(path))
		check(saved is Dictionary,"fresh client retains bounded coordinates for its previous paid building")
		if saved is Dictionary:
			var cell:=Vector3i(saved.cell[0],saved.cell[1],saved.cell[2]);var bounds:=AABB(Vector3(cell),Vector3.ONE)
			check(blocks.get_cell(cell)==saved.word and blocks.is_publication_region_ready(bounds),"fresh downloaded scene restores the exact earned-material paid block and its native mesh/collider")
			game.set_meta("coop_paid_block_capture",true)
		return
	await gather_building_stone(game)
	var stone:int=inventory_amount(inventory,201);var brick_before:int=inventory_amount(inventory,101)
	check(stone>=2,"real normal gathering funds the original two-stone brick recipe")
	if stone<2:return
	play_key(KEY_TAB);await process_frame
	var craft=preload("res://addons/player_runtime/crafting.gd");var recipe:=-1
	for index in craft.RECIPES.size():
		if craft.RECIPES[index].outputs==[101,1]:recipe=index;break
	check(hud.inventory_open and recipe>=0,"ordinary backpack exposes the original brick recipe during shared play")
	if not hud.inventory_open or recipe<0:return
	hud.recipe_buttons[recipe].pressed.emit();var deadline:=Time.get_ticks_msec()+15000
	while (inventory_amount(inventory,101)!=brick_before+1 or not hud._pending_profile.is_empty()) and Time.get_ticks_msec()<deadline:await process_frame
	check(inventory_amount(inventory,201)==stone-2 and inventory_amount(inventory,101)==brick_before+1,"actual authoritative recipe converts exactly two earned stones into one private brick")
	var slot:=-1
	for index in 32:
		if inventory.snapshot().slots[index].item==101:slot=index;break
	if slot<0:return
	hud.equip_inventory(slot);deadline=Time.get_ticks_msec()+15000
	while (hud.active_item!=101 or not hud._pending_transfer.is_empty()) and Time.get_ticks_msec()<deadline:await process_frame
	play_key(KEY_TAB);await process_frame
	check(game.motion_driver.construction_available() and game.structure_mode and game.equipped_tool==101,"normal native belt equip enables material construction through the authority binding")
	held_key(KEY_ALT,true);await process_frame
	var details:Button
	for button:Node in game.session_menu.developer_hud.content.find_children("*","Button",true,false):
		if button.text=="Prefabs / detailed settings":details=button;break
	check(game.session_menu.developer_hud.mouse_access and details!=null and details.is_visible_in_tree() and not details.disabled,"ordinary held-material Alt controls expose the actual Building settings button")
	if details==null:held_key(KEY_ALT,false);return
	details.pressed.emit();held_key(KEY_ALT,false);await process_frame
	check(game.session_menu.workspace and game.session_menu.current_page=="Building" and not game.session_menu.developer,"ordinary Building workspace opens during shared gameplay without enabling the developer mode")
	play_key(KEY_ESCAPE);await process_frame
	game.app_focused=true;Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	var selected:Dictionary={};var codec=preload("res://addons/volumetric_terrain/mesh_codec.gd")
	for offset:Vector3 in [Vector3(0,0,-2.2),Vector3(2.2,0,0),Vector3(0,0,2.2),Vector3(-2.2,0,0),Vector3(1.7,0,1.7),Vector3(-1.7,0,-1.7)]:
		var point:Vector3=game.player.global_position+offset
		var probe:Dictionary=codec.decode_density_ray(game.terrain.backend.native.execute(codec.density_ray_command(point+Vector3.UP*3,point-Vector3.UP*3,128,game.terrain.backend.build_epoch,true)))
		if probe.status!="hit":continue
		await aim_gather(game,probe.position)
		var candidate:Dictionary=game._structure_target(false)
		if candidate.get("placement_ok",false) and game._block_player_clear(candidate.target):selected=candidate;break
	check(not selected.is_empty(),"actual ordinary construction preview finds nearby supported clearance for the earned brick")
	if selected.is_empty():return
	var steady:=true
	for frame in 8:
		await process_frame
		if not game.shape_preview.is_visible_in_tree() or not game.prefab_preview.is_visible_in_tree():steady=false
	check(steady,"guest sees the block and its outline on every frame before placement")
	var response:={"result":{}}
	var listener:=func(_request:int,result:Dictionary)->void:
		if result.has("cell"):response.result=result
	profiles._port.receipt.connect(listener)
	var before:PackedByteArray=inventory.capture_storage_snapshot();var count:int=inventory_amount(inventory,101)
	var world_revision:int=blocks.cell_patch_state().revision
	var session:RefCounted=profiles._session.get_ref()
	var placement_view:int=session.view
	var inputs=preload("res://tests/coop_capture.gd").GuestInputWatch.new()
	inputs.begin(game)
	var press:=InputEventMouseButton.new();press.button_index=MOUSE_BUTTON_RIGHT;press.pressed=true;Input.parse_input_event(press);Input.flush_buffered_events()
	var release:=InputEventMouseButton.new();release.button_index=MOUSE_BUTTON_RIGHT;Input.parse_input_event(release);Input.flush_buffered_events()
	check(inventory.capture_storage_snapshot()==before and blocks.cell_patch_state().revision==world_revision,"normal right click queues paid construction without local inventory or geometry mutation")
	deadline=Time.get_ticks_msec()+20000
	while response.result.is_empty() and Time.get_ticks_msec()<deadline:await process_frame
	profiles._port.receipt.disconnect(listener)
	if not response.result.get("ok",false):inputs.finish("rejected_block")
	check(response.result.get("ok",false),"host accepts the normal construction intent using its current authoritative aim and native private inventory")
	if not response.result.get("ok",false):return
	var cell:Vector3i=response.result.cell;var word:int=response.result.word;var bounds:=AABB(Vector3(cell),Vector3.ONE)
	deadline=Time.get_ticks_msec()+20000
	while (blocks.get_cell(cell)!=word or inventory_amount(inventory,101)!=count-1 or not blocks.is_publication_region_ready(bounds)) and Time.get_ticks_msec()<deadline:await process_frame
	check(blocks.get_cell(cell)==word and inventory_amount(inventory,101)==count-1 and blocks.is_publication_region_ready(bounds),"same session publishes the paid native block, exact initiating debit and actual mesh/collider before acceptance")
	for frame in 8:await physics_frame
	check(inputs.finish("paid_block") and session.view==placement_view and session._view_ready,"guest keeps movement through paid placement and collision publication")
	var text:=JSON.stringify({"cell":[cell.x,cell.y,cell.z],"word":word})
	check(text.length()<256,"paid building observation contains only bounded coordinates and native block identity")
	if text.length()<256:FileAccess.open(path,FileAccess.WRITE).store_string(text)
	game.structure_mode=false;play_key(KEY_1)
	await aim_gather(game,Vector3(cell)+Vector3.ONE*.5)
	if config.get("shot_feedback",false):await shot_feedback(profiles,game,config,cell)
	game.set_meta("coop_paid_block_capture",true)

func watch_host_excavation(session:RefCounted,game:Node,config:Dictionary)->void:
	var watch=preload("res://tests/coop_capture.gd").AvatarWatch.new()
	watch.begin(session)
	if not is_instance_valid(watch.human):check(false,"guest has the host character before digging");return
	var host_pos:Vector3=watch.human.global_position
	var feet:Vector3=game.player.global_position
	await aim_gather(game,host_pos+Vector3.UP)
	var first_view:int=session.view
	var path:=String(config.replay_oracle)
	var native:RefCounted=game.terrain.backend.native
	var before:int=native.field_patch_state().revision
	var host_actions=preload("res://tests/coop_capture.gd").GuestInputWatch.new()
	host_actions.begin(game)
	FileAccess.open(path+".watching",FileAccess.WRITE).store_8(1)
	var deadline:=Time.get_ticks_msec()+35000
	var focused:bool=game.app_focused
	game.app_focused=true
	while Time.get_ticks_msec()<deadline and not FileAccess.file_exists(path+".dug"):await process_frame
	for frame in 180:await physics_frame
	check(host_actions.finish("host_drop_and_digs"),"guest keeps movement through another player's drop and both excavations")
	var done_file:=FileAccess.open(path+".dug",FileAccess.READ)
	var drop_id:=done_file.get_64() if done_file!=null else 0
	var batch:=done_file.get_32() if done_file!=null else 0
	var world:Dictionary=done_file.get_var() if done_file!=null else {}
	check(not world.is_empty(),"guest receives the host comparison after excavation")
	if not world.is_empty():
		var entry:Dictionary=game.doors.types[world.model]
		var bounds:AABB=entry.collection.instance_obstacle_bounds(world.id)
		var distance:=feet.distance_to(bounds.get_center())
		var body:bool=entry.collection.collision_body_for(world.id).is_valid()
		var render:bool=game.structures.is_model_render_region_ready(bounds)
		var state:Dictionary=native.field_patch_state()
		var field:PackedByteArray=native.capture_field_patch(world.origin,Vector3i(11,11,11),state.revision,state.epoch)
		var cursor:int=session._world_source.cursor()
		print("GUEST_WORLD ",JSON.stringify({"distance":distance,"render":render,"body":body,"cursor":cursor,"target":world.cursor,"waiting":session._world_source._waiting,"revisions":state.revision-before}))
		check(distance>68 and not body and render,"guest renders the distant door outside local physics coverage")
		check(entry.state.is_open(world.id) and not entry.state.is_moving(world.id) and entry.collection.get_instance(world.id)==world.pose,"guest has the exact final host hinge pose")
		check(cursor>=world.cursor and state.revision==before+2 and not field.is_empty() and field.hex_encode().sha256_text()==world.field,"guest confirms through both digs with the exact host terrain after the distant hinge")
	check(drop_id>0 and game.pickups.stores.has(batch) and game.pickups.stores[batch].resolve_identity(drop_id)>0,"watching guest receives the host's exact dropped entity")
	game.app_focused=focused
	check(session.view>first_view and session._view_ready and game.motion_driver!=null and watch.source.local_action_ready(),"guest resumes input after watching two host terrain removals")
	check(game.player.global_position.distance_to(feet)<.3 and is_instance_valid(watch.human) and watch.human.global_position.distance_to(host_pos)<.3,"host and watching guest keep their positions across host excavation")
	check(watch.finish(),"guest sees the same host character on every frame during host excavation and recovery")
	check(watch.walking and watch.crouching,"guest sees host walking and crouching on the downloaded character")

func torch_feedback(profiles:RefCounted,game:Node,config:Dictionary)->void:
	# The paid block can be over 20 m from spawn. Exercise the 16 m flame
	# near the shared chest before the guest walks out to gather materials.
	var marker:=FileAccess.open(String(config.replay_oracle)+".torch",FileAccess.WRITE)
	marker.store_8(1);marker.close()
	var hud:Node=game.player_hud
	var bag:RefCounted=hud.inventory
	var deadline:=Time.get_ticks_msec()+9000
	while not hud.developer_allowed() and Time.get_ticks_msec()<deadline:await process_frame
	var revision:int=bag.snapshot().revision
	var grant:Dictionary=hud.developer_request.call(6,1,revision)
	while grant.ok and bag.snapshot().revision==revision and Time.get_ticks_msec()<deadline:await process_frame
	check(grant.ok and bag.snapshot().revision>revision,"guest obtains a test torch at the shared chest")
	hud.equip_inventory(bag.snapshot().slots.find_custom(func(row):return row.item==6))
	var audio:Node=game.get_node_or_null("WorldAudio")
	while audio!=null and (not audio.fire_handles.has("held-torch") or hud.developer_allowed()) and Time.get_ticks_msec()<deadline:await process_frame
	check(audio!=null and audio.fire_handles.has("held-torch") and not hud.developer_allowed(),"guest hears the local held torch and host confirms nearby playback")
	play_key(KEY_1)
	while not profiles.action_ready() and Time.get_ticks_msec()<deadline:await process_frame

func shot_feedback(profiles:RefCounted,game:Node,config:Dictionary,cell:Vector3i)->void:
	var capture=preload("res://tests/coop_capture.gd")
	var combat:Node=game.combat
	var hud:Node=game.player_hud
	var bag:RefCounted=hud.inventory
	var deadline:=Time.get_ticks_msec()+12000
	while not hud.developer_allowed() and Time.get_ticks_msec()<deadline:await process_frame
	for item:int in [9,228]:
		var revision:int=bag.snapshot().revision
		var grant:Dictionary=hud.developer_request.call(item,15 if item==228 else 1,revision)
		while grant.ok and bag.snapshot().revision==revision and Time.get_ticks_msec()<deadline:await process_frame
		check(grant.ok and bag.snapshot().revision>revision,"guest obtains session test item "+str(item))
	var slot:int=bag.snapshot().slots.find_custom(func(row):return row.item==9)
	if slot<0:return
	var reloads:={"paid":0,"errors":0}
	var observe:=func(_request:int,result:Dictionary):
		if not result.ok:reloads.errors+=1
		elif result.get("reason","")=="Reloaded":reloads.paid+=1
	profiles._port.receipt.connect(observe)
	var actions=capture.GuestInputWatch.new()
	actions.begin(game)
	hud.equip_inventory(slot)
	while (game.equipped_tool!=9 or game.tool_view.human.current!=9 or not profiles.action_ready()) and Time.get_ticks_msec()<deadline:await process_frame
	game.app_focused=true;Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	if combat.displayed_count(9)==0:play_key(KEY_R)
	while (combat.displayed_count(9)<2 or combat.reload_slot>=0) and Time.get_ticks_msec()<deadline:await process_frame
	for tick in 12:await physics_frame
	profiles._port.receipt.disconnect(observe)
	check(actions.finish("equip"),"guest keeps movement input through equipment animation and confirmation")
	check(reloads.paid==1 and reloads.errors==0 and combat.reload_slot<0 and combat.session_reload_request<0,"one guest reload completes without a second animation or stale payment request")
	check(combat.displayed_count(9)>=2,"guest magazine is ready for the two confirmed inputs")
	var contacts:Array=[]
	var record:=func(target:Dictionary):contacts.append(target)
	combat.firearm_impact.connect(record)
	for kind:String in ["block","terrain"]:
		var target:=Vector3(cell)+Vector3.ONE*.5 if kind=="block" else Vector3(game.player.global_position)+Vector3(.3,-.25,.25)
		await aim_gather(game,target)
		for i in 20:await physics_frame
		var before:int=combat.holes.holes.size()
		var count:int=combat.displayed_count(9)
		var sound:AudioEffectCapture=capture.begin_shot_capture()
		var action_watch=capture.GuestInputWatch.new()
		action_watch.begin(game)
		for down:bool in [true,false]:
			var click:=InputEventMouseButton.new();click.button_index=MOUSE_BUTTON_LEFT;click.pressed=down
			Input.parse_input_event(click);Input.flush_buffered_events()
		deadline=Time.get_ticks_msec()+4500
		while (combat.holes.holes.size()==before or combat.displayed_count(9)==count) and Time.get_ticks_msec()<deadline:await process_frame
		check(action_watch.finish("action_"+kind),"guest retains movement input through action feedback on "+kind)
		for i in 18:await physics_frame
		var peak:float=capture.finish_shot_capture(sound)
		check(peak>.001 and combat.displayed_count(9)==count-1,"guest trigger spends one round and reaches the mixer for "+kind+" peak "+str(peak))
		var marked:bool=combat.holes.holes.size()==before+1 and not contacts.is_empty() and contacts.back().kind==kind
		check(marked,"guest sees a single confirmed mark on "+kind)
		if marked:
			var hole:MeshInstance3D=combat.holes.holes.back().node
			check(hole.is_visible_in_tree() and await capture.mark_picture(game,hole,String(config.picture).get_basename()+"."+kind+".jpg"),"guest close-up records the "+kind+" mark")
	var response:AudioEffectCapture=capture.begin_shot_capture()
	var marker:=FileAccess.open(String(config.replay_oracle)+".shots",FileAccess.WRITE)
	marker.store_8(1);marker.close()
	deadline=Time.get_ticks_msec()+5000
	while contacts.size()<3 and Time.get_ticks_msec()<deadline:await process_frame
	for i in 18:await physics_frame
	var peak:float=capture.finish_shot_capture(response)
	check(peak>.001 and contacts.size()==3 and contacts.back().kind=="block","guest hears the host return shot and receives the block impact, peak "+str(peak))
	combat.firearm_impact.disconnect(record)
	play_key(KEY_1)
	await aim_gather(game,Vector3(cell)+Vector3.ONE*.5)

func gather_recipe_fibre(game:Node,required:int)->void:
	var inventory:RefCounted=game.player_hud.inventory
	var catalog=preload("res://addons/world_ecosystem/ground_catalog.gd");var species:int=catalog.REWARDS.find(204)
	for attempt in 3:
		if inventory_amount(inventory,204)>=required:return
		await aim_gather(game,game.player.global_position+Vector3.FORWARD)
		var selected:Dictionary={};var goal:=Vector3.ZERO;var nearest:=16.0*16.0
		for rows:Array in game.ground_cover.resident.values():
			var row:Dictionary=rows[species]
			for index in row.ids.size():
				if row.ids[index]>=4294967296 or game.ground_cover.removed.contains(int(row.ids[index])):continue
				var point:=Vector3(row.transforms[index*12+3],row.transforms[index*12+7],row.transforms[index*12+11])+Vector3.UP*.15
				var distance:float=point.distance_squared_to(game.player.global_position)
				if distance>=nearest or absf(point.y-game.player.global_position.y)>2:continue
				var obstruction:Dictionary=game.structures.blocks.raycast_scene(game.player.global_position+Vector3.UP*.5,point+Vector3.UP*.5,7,[game.player.get_rid()])
				if not obstruction.is_empty():continue
				selected={"id":row.ids[index]};goal=point;nearest=distance
		check(not selected.is_empty(),"existing undepleted natural fern is available for the actual recipe ingredient")
		if selected.is_empty():return
		check(await walk_ground_target(game,goal),"normal replicated walking reaches the actual recipe fern inside conservative E reach")
		await aim_gather(game,goal)
		var aimed:Dictionary=game.ground_interaction.pickup_probe(game.camera.global_position,game.camera.global_position-game.camera.global_basis.z*3.5)
		check(aimed.get("ok",false) and int(aimed.hit.species)==species,"actual normal E probe identifies recipe fibre after the acknowledged walk")
		if not aimed.get("ok",false) or int(aimed.hit.species)!=species:return
		selected=aimed.hit
		var before:=inventory_amount(inventory,204);play_key(KEY_E)
		var deadline:=Time.get_ticks_msec()+15000
		while (inventory_amount(inventory,204)<=before or not game.ground_cover.removed.contains(int(selected.id))) and Time.get_ticks_msec()<deadline:await process_frame
		check(inventory_amount(inventory,204)>before and game.ground_cover.removed.contains(int(selected.id)),"normal E supplies the remaining recipe fibre through actual native depletion and private inventory delivery")
		if inventory_amount(inventory,204)<=before:return

func gathering_proof(profiles:RefCounted,game:Node,fixture:Dictionary,resumed:bool=false)->void:
	profiles._port.receipt.connect(func(request:int,result:Dictionary):print("GATHER_COMMAND_RECEIPT ",JSON.stringify({"request":request,"ok":result.get("ok",false),"reason":String(result.get("reason","")).left(256)})))
	if not fixture.has("resource_id"):check(false,"normal gathering fixture supplies a real resource identity");return
	var resource:Node3D=game.structures.model(str(fixture.resource_asset));var identity:int=fixture.resource_id
	check(resource!=null and resource.get_instance(identity).size()==12,"actual shared world journal delivers the gatherable resource placement")
	if resource==null or resource.get_instance(identity).size()!=12:return
	var target:=Vector3(fixture.resource_target[0],fixture.resource_target[1],fixture.resource_target[2]);var direction:Vector3=(target-game.camera.global_position).normalized()
	game.yaw=atan2(-direction.x,-direction.z);game.pitch=asin(direction.y);game.camera.rotation.x=game.pitch
	var service:RefCounted
	for provider:Dictionary in game.package_context.packages.entries("game.session"):service=provider.value
	var bridge:RefCounted
	for provider:Dictionary in game.package_context.packages.entries("replication.source"):
		if provider.value.has_method("authoritative_actor"):bridge=provider.value
	# A chest update can publish a new view while the aim is in flight.
	# Acknowledgements restart at zero there. Require two actual inputs in
	# that view and the same readiness predicate as the ordinary click.
	var deadline:=Time.get_ticks_msec()+15000
	var sequence:int=bridge._sequence if bridge!=null else -1
	var view:int=bridge._view if bridge!=null else -1
	var accepted:=false
	while bridge!=null and is_instance_valid(game) and service.mode=="joined" and Time.get_ticks_msec()<deadline:
		if bridge._view!=view:view=bridge._view;sequence=bridge._sequence
		var pose:Dictionary=bridge.native_owner.actor_state(service.entity)
		if service.stats().view_ready and profiles.action_ready() and pose.get("ack",-1)>=sequence+2:
			accepted=true;break
		await process_frame
	check(accepted,"first gathering click requires private baselines and acknowledged input in the current world view")
	if not accepted:return
	game.session_menu.set_open(false);game.app_focused=true;Input.mouse_mode=Input.MOUSE_MODE_CAPTURED;play_key(KEY_2)
	check(game.equipped_tool==2,"normal belt key changes to the carried hatchet through the shared driver")
	play_key(KEY_1)
	var inventory:RefCounted=game.player_hud.inventory;var before:Dictionary=inventory.snapshot();var slot:int=game.player_hud.active_slot
	var visible_pick:bool=game.tool_view.is_visible_in_tree() and game.tool_view.current==1
	if game.tool_view.presenter!=null:
		# Network prediction detaches the solo motor but retains the selected hands.
		var display:Node3D=game.player_view.network_character
		visible_pick=(is_instance_valid(display) and display.action_presenter()==game.tool_view.presenter
				and display.held_item==1 and is_instance_valid(display.held_visual)
				and display.held_visual.mesh!=null and display.held_visual.is_visible_in_tree())
	check(slot>=0 and before.slots[slot].item==1 and game.equipped_tool==1 and visible_pick,"normal belt key equips the actual carried pickaxe and visible authored tool")
	if slot<0 or before.slots[slot].item!=1 or game.equipped_tool!=1 or not visible_pick:
		print("GATHER_BELT_STATE ",JSON.stringify({"slot":slot,"equipped":game.equipped_tool,"visible":visible_pick,"belt":before.slots.slice(0,10)}))
	if slot<0 or before.slots[slot].item!=1:return
	var earned:int=game.player_hud.progression.snapshot().xp;var ore_before:=0
	for row:Dictionary in before.slots:
		if row.item==202:ore_before+=int(row.count)
	var feedback_before:int=profiles._feedback.presented_contacts if profiles._feedback!=null else 0
	var contact:={"count":0,"target":{}}
	var contact_listener:=func(value:Dictionary):contact.count+=1;contact.target=value.duplicate()
	game.world_attack.contact_effect.connect(contact_listener)
	var audio:Node=game.get_node_or_null("WorldAudio")
	var sound_before:=preload("res://tests/coop_capture.gd").mining_handle(audio)
	var press:=InputEventMouseButton.new();press.button_index=MOUSE_BUTTON_LEFT;press.pressed=true;Input.parse_input_event(press);Input.flush_buffered_events()
	var release:=InputEventMouseButton.new();release.button_index=MOUSE_BUTTON_LEFT;release.pressed=false;Input.parse_input_event(release);Input.flush_buffered_events()
	check(not game.world_attack.pending.is_empty() and inventory.snapshot().revision==before.revision,"normal left click starts authored windup without local wear, resources or world mutation")
	deadline=Time.get_ticks_msec()+15000
	while inventory.snapshot().revision==before.revision and Time.get_ticks_msec()<deadline:await process_frame
	var after:Dictionary=inventory.snapshot();var ore_after:=0
	for row:Dictionary in after.slots:
		if row.item==202:ore_after+=int(row.count)
	check(ore_after>ore_before and int(after.slots[slot].wear)==int(before.slots[slot].wear)+1,"host live aim and authored contact grant real mining yield and exactly one tool wear through private native records")
	while (profiles._feedback==null or profiles._feedback.presented_contacts==feedback_before) and Time.get_ticks_msec()<deadline:await process_frame
	if not is_instance_valid(game):return
	game.world_attack.contact_effect.disconnect(contact_listener)
	check(profiles._feedback!=null and profiles._feedback.presented_contacts==feedback_before+1 and profiles._feedback.last_contact.landed and contact.count==1 and contact.target.get("kind","")=="model","actual owner-private contact reaches the normal client effects exactly once after authoritative hit resolution")
	check(profiles._feedback!=null and profiles._feedback.fallback_queries==0,"ordinary contact feedback arrives as a private event without result polling or an extra request round trip")
	if profiles._feedback!=null and profiles._feedback.last_contact.get("damage",{}).has("target"):
		var damage:Dictionary=profiles._feedback.last_contact.damage;var panel:Control=game.player_hud.damage_feedback
		check((damage.remaining<=0 and not panel.visible) or (panel.visible and panel.remaining==damage.remaining and panel.maximum==damage.maximum and panel.name_label.text==damage.target),"normal client target display uses the exact authoritative remaining/maximum values and original destruction clearing")
	check(preload("res://tests/coop_capture.gd").mining_handle(audio)>sound_before,"initiating client hears the confirmed stone strike")
	while game.player_hud.progression.snapshot().xp==earned and Time.get_ticks_msec()<deadline:await process_frame
	check(game.player_hud.progression.snapshot().xp>earned,"normal shared gathering earns initiating native progression through its owner-private source")
	while not game.world_attack.pending.is_empty() and Time.get_ticks_msec()<deadline:await process_frame
	check(game.world_attack.pending.is_empty(),"normal visible swing finishes its authored recovery")
	check(inventory.snapshot().slots[slot].wear==before.slots[slot].wear+1,"one ordinary click cannot create a second hidden hit during recovery")
	await tree_gathering_proof(profiles,game,fixture,resumed)

func inventory_amount(inventory:RefCounted,item:int)->int:
	var count:=0
	for row:Dictionary in inventory.snapshot().slots:
		if row.item==item:count+=int(row.count)
	return count
func terrain_yield_count(inventory:RefCounted)->int:
	var total:=0
	for row:Dictionary in inventory.snapshot().slots:
		if preload("res://addons/player_runtime/mining_rewards.gd").TERRAIN_ITEMS.has(int(row.item)):total+=int(row.count)
	return total
func movement_fence(game:Variant)->bool:
	if not is_instance_valid(game):return false
	var bridge:RefCounted;var service:RefCounted
	for provider:Dictionary in game.package_context.packages.entries("replication.source"):
		if provider.value.has_method("local_action_ready"):bridge=provider.value
	for provider:Dictionary in game.package_context.packages.entries("game.session"):service=provider.value
	if bridge==null or service==null:return false
	var view:int=bridge._view;var sequence:int=bridge._sequence+1;var deadline:=Time.get_ticks_msec()+15000
	while is_instance_valid(game) and service.mode=="joined" and Time.get_ticks_msec()<deadline:
		if bridge._view!=view:view=bridge._view;sequence=bridge._sequence+1
		var state:Dictionary=bridge.native_owner.actor_state(service.entity)
		if service._view_ready and bridge.local_action_ready() and state.get("ack",-1)>=sequence and Vector2(game.player.velocity.x,game.player.velocity.z).length()<.1:break
		await physics_frame
	if not is_instance_valid(game) or service.mode!="joined":return false
	var state:Dictionary=bridge.native_owner.actor_state(service.entity)
	var ready:bool=service._view_ready and bridge.local_action_ready() and state.get("ack",-1)>=sequence
	check(ready,"normal stationary pose waits for authority acknowledgement of the released movement in the current world view")
	return ready
func aim_gather(game:Node,point:Vector3)->void:
	var direction:Vector3=(point-game.camera.global_position).normalized()
	for frame in 15:
		direction=(point-game.camera.global_position).normalized()
		game.yaw=atan2(-direction.x,-direction.z);game.pitch=asin(direction.y);game.camera.rotation.x=game.pitch
		await physics_frame
	var profiles:RefCounted
	for provider:Dictionary in game.package_context.packages.entries("gameplay.profiles"):profiles=provider.value
	var deadline:=Time.get_ticks_msec()+15000
	while profiles!=null and not profiles.action_ready() and Time.get_ticks_msec()<deadline:
		direction=(point-game.camera.global_position).normalized()
		game.yaw=atan2(-direction.x,-direction.z);game.pitch=asin(direction.y);game.camera.rotation.x=game.pitch
		await physics_frame
	check(profiles!=null and profiles.action_ready(),"normal gathering waits for actual new-view input acknowledgement after world publication")
	await movement_fence(game)
func nearby_ground_pickup(game:Node)->Dictionary:
	var catalog=preload("res://addons/world_ecosystem/ground_catalog.gd")
	var blocked:=false
	for rows:Array in game.ground_cover.resident.values():
		for species in catalog.COUNT:
			if catalog.HARVEST_ONLY[species]:continue
			var row:Dictionary=rows[species]
			for index in row.ids.size():
				if row.ids[index]>=4294967296:continue
				var point:=Vector3(row.transforms[index*12+3],row.transforms[index*12+7],row.transforms[index*12+11])+Vector3.UP*.15
				if point.distance_squared_to(game.camera.global_position)>9:continue
				var direction:Vector3=(point-game.camera.global_position).normalized()
				var probe:Dictionary=game.ground_interaction.pickup_probe(game.camera.global_position,game.camera.global_position+direction*3.5)
				if probe.ok and probe.hit.id<4294967296:return {"hit":probe.hit,"goal":point}
				if probe.get("blocked",false):blocked=true
	return {"blocked":blocked}
func ground_terrain_proof(game:Node,config:Dictionary)->void:
	var path:String=String(config.replay_oracle)+".gathering"
	var codec=preload("res://addons/volumetric_terrain/mesh_codec.gd")
	if config.get("resume_profile",false):
		var saved:Variant=JSON.parse_string(FileAccess.get_file_as_string(path))
		check(saved is Dictionary,"fresh client has bounded observation metadata for its previous natural gathering")
		if not saved is Dictionary:return
		var origin:=Vector3i(saved.origin[0],saved.origin[1],saved.origin[2]);var size:=Vector3i(5,5,5)
		var state:Dictionary=game.terrain.backend.native.field_patch_state()
		var packet:PackedByteArray=game.terrain.backend.native.capture_field_patch(origin,size,state.revision,state.epoch)
		check(game.ground_cover.removed.contains(int(saved.ground_id)) and packet.hex_encode().sha256_text()==saved.field,"fresh downloaded client preserves its collected natural ground identity and exact mined terrain without a local save copy")
		return
	var catalog=preload("res://addons/world_ecosystem/ground_catalog.gd")
	var pickup:=nearby_ground_pickup(game)
	var ready_by:=Time.get_ticks_msec()+3000
	while pickup.get("blocked",false) and Time.get_ticks_msec()<ready_by:
		await process_frame
		pickup=nearby_ground_pickup(game)
	var selected:Dictionary=pickup.get("hit",{})
	var goal:Vector3=pickup.get("goal",Vector3.ZERO)
	check(not selected.is_empty(),"existing natural cover supplies an actually reachable normal E target after tree gathering")
	if selected.is_empty():return
	await aim_gather(game,goal)
	var inventory:RefCounted=game.player_hud.inventory;var item:int=catalog.REWARDS[selected.species];var count:=inventory_amount(inventory,item)
	print("GROUND_INPUT_POSE ",JSON.stringify({"origin":str(game.camera.global_position),"direction":str(-game.camera.global_basis.z),"goal":str(goal),"expected":selected.id}))
	var pickup_input=preload("res://tests/coop_capture.gd").GuestInputWatch.new()
	pickup_input.begin(game)
	play_key(KEY_E);var deadline:=Time.get_ticks_msec()+15000
	while (not game.ground_cover.removed.contains(selected.id) or inventory_amount(inventory,item)<=count) and Time.get_ticks_msec()<deadline:await process_frame
	check(game.ground_cover.removed.contains(selected.id) and inventory_amount(inventory,item)>count,"normal E collects actual natural cover once through live host aim, canonical native ground flags and initiating private inventory")
	# Input now continues during scatter publication. The old movement
	# reset incidentally waited for the picker to retire this identity.
	var local_cover:=AABB(goal-Vector3.ONE,Vector3.ONE*2)
	var published_by:=Time.get_ticks_msec()+3000
	while not game.ground_cover.ground_replay_ready(local_cover) and Time.get_ticks_msec()<published_by:await process_frame
	check(pickup_input.finish("ground_publication") and game.ground_cover.ground_replay_ready(local_cover),"guest keeps moving until the collected ground owner is ready for the next pick")
	play_key(KEY_1)
	await aim_gather(game,goal)
	var floor_hit:Dictionary={}
	for opening in 10:
		var context=preload("res://addons/player_runtime/world_action_context.gd").local(game);var blocker:Dictionary={}
		for offset:Vector3 in [Vector3(0,0,-.8),Vector3(.8,0,0),Vector3(0,0,.8),Vector3(-.8,0,0),Vector3(0,0,-1.6),Vector3(1.6,0,0),Vector3(0,0,1.6),Vector3(-1.6,0,0),Vector3(-1,0,-1),Vector3(1,0,-1),Vector3(-1,0,1),Vector3(1,0,1)]:
			var probe:Dictionary=codec.decode_density_ray(game.terrain.backend.native.execute(codec.density_ray_command(game.player.global_position+offset+Vector3.UP*3,game.player.global_position+offset-Vector3.UP*3,128,game.terrain.backend.build_epoch,true)))
			if probe.status!="hit":continue
			context.direction=(probe.position-context.origin).normalized()
			var target:Dictionary=game.world_attack.target(context)
			if target.get("kind")=="terrain":floor_hit=target;break
			if target.get("kind")=="cover" and blocker.is_empty():blocker=target
		if not floor_hit.is_empty() or blocker.is_empty():break
		# Natural cover legitimately occludes terrain. Use normal pickaxe input;
		# never remove it through a fixture mutation or bypass the target policy.
		await aim_gather(game,blocker.position)
		var clear_revision:int=inventory.get_revision()
		var clear_press:=InputEventMouseButton.new();clear_press.button_index=MOUSE_BUTTON_LEFT;clear_press.pressed=true;Input.parse_input_event(clear_press);Input.flush_buffered_events()
		var clear_release:=InputEventMouseButton.new();clear_release.button_index=MOUSE_BUTTON_LEFT;Input.parse_input_event(clear_release);Input.flush_buffered_events()
		var clear_deadline:=Time.get_ticks_msec()+5000
		while (inventory.get_revision()==clear_revision or not game.world_attack.pending.is_empty()) and Time.get_ticks_msec()<clear_deadline:await process_frame
		print("TERRAIN_COVER_CONTACT ",JSON.stringify({"identity":blocker.id,"wear_published":inventory.get_revision()>clear_revision,"opening":opening}))
		if inventory.get_revision()==clear_revision:break
	check(not floor_hit.is_empty(),"normal terrain mining identifies an exposed actual scene surface inside tool reach")
	if floor_hit.is_empty():return
	await aim_gather(game,floor_hit.position)
	print("TERRAIN_INPUT_POSE ",JSON.stringify({"kind":game.world_attack.target().get("kind","miss"),"origin":str(game.camera.global_position),"direction":str(-game.camera.global_basis.z),"goal":str(floor_hit.position)}))
	var origin:=Vector3i(floor_hit.position.floor())-Vector3i(2,2,2);var state:Dictionary=game.terrain.backend.native.field_patch_state()
	var before:PackedByteArray=game.terrain.backend.native.capture_field_patch(origin,Vector3i(5,5,5),state.revision,state.epoch)
	var excavated:=terrain_yield_count(inventory);var slot:int=game.player_hud.active_slot;var wear:int=inventory.snapshot().slots[slot].wear
	var strikes:=2 if config.get("shot_feedback",false) or config.get("fault_phase","")=="gameplay" else 1
	var revision:int=state.revision
	var dig_inputs=preload("res://tests/coop_capture.gd").GuestInputWatch.new()
	dig_inputs.begin(game)
	var press:=InputEventMouseButton.new();press.button_index=MOUSE_BUTTON_LEFT;press.pressed=true;Input.parse_input_event(press);Input.flush_buffered_events()
	var release:=InputEventMouseButton.new();release.button_index=MOUSE_BUTTON_LEFT;Input.parse_input_event(release);Input.flush_buffered_events()
	if strikes==2:
		for i in 8:await physics_frame
		for event:InputEventMouseButton in [press,release]:
			Input.parse_input_event(event);Input.flush_buffered_events()
		check(game.world_attack.queued_click,"guest buffers a second distinct click during the first swing")
	deadline=Time.get_ticks_msec()+25000;var after:=before
	while Time.get_ticks_msec()<deadline:
		state=game.terrain.backend.native.field_patch_state();after=game.terrain.backend.native.capture_field_patch(origin,Vector3i(5,5,5),state.revision,state.epoch)
		if after!=before and not game.terrain.pending_edit and terrain_yield_count(inventory)>excavated and inventory.snapshot().slots[slot].wear>=wear+strikes and state.revision>=revision+strikes:break
		await process_frame
	check(dig_inputs.finish("dig"),"guest keeps sending movement through successive dig contacts without a one-second pause")
	print("TERRAIN_NATIVE_RESULT ",JSON.stringify({"field_changed":after!=before,"pending":game.terrain.pending_edit,"yield_before":excavated,"yield_after":terrain_yield_count(inventory),"wear_before":wear,"wear_after":inventory.snapshot().slots[slot].wear}))
	check(after!=before and state.revision>=revision+strikes and not game.terrain.pending_edit and terrain_yield_count(inventory)>excavated and inventory.snapshot().slots[slot].wear==wear+strikes,"each normal pickaxe contact changes actual shared terrain and rewards only its initiating profile after asynchronous native publication")
	if after==before or terrain_yield_count(inventory)<=excavated:return
	check(await movement_fence(game),"guest regains movement and tool input on the same connection after digging")
	var facts:={"ground_id":selected.id,"origin":[origin.x,origin.y,origin.z],"field":after.hex_encode().sha256_text(),"before_field":before.hex_encode().sha256_text()}
	var text:=JSON.stringify(facts);check(text.length()<1024,"natural gathering observation contains only bounded identity, coordinates and hash")
	if text.length()<1024:FileAccess.open(path,FileAccess.WRITE).store_string(text)

func held_key(code:int,pressed:bool)->void:
	var event:=InputEventKey.new();event.physical_keycode=code;event.keycode=code;event.pressed=pressed;Input.parse_input_event(event);Input.flush_buffered_events()
func tree_gathering_proof(profiles:RefCounted,game:Node,fixture:Dictionary,resumed:bool)->void:
	var identity:int=fixture.get("tree_id",0)
	check(identity>0,"normal hatchet proof identifies an existing natural tree")
	if identity<=0:return
	if resumed:
		check(game.ecosystem.harvest_state.contains(identity) and not game.vegetation.renderer.roots.has(identity) and game.vegetation.trunk_collision.get_instance(identity).is_empty(),"fresh downloaded client preserves the harvested tree's exact native exclusion without regrowing its mesh or collider")
		return
	var point:=Vector3(fixture.tree_target[0],fixture.tree_target[1],fixture.tree_target[2]);var deadline:=Time.get_ticks_msec()+12000
	game.session_menu.set_open(false);game.app_focused=true;Input.mouse_mode=Input.MOUSE_MODE_CAPTURED;play_key(KEY_2)
	for attempt in 4:
		deadline=Time.get_ticks_msec()+12000
		held_key(KEY_W,true)
		while Vector2(game.player.global_position.x-point.x,game.player.global_position.z-point.z).length()>2.0 and Time.get_ticks_msec()<deadline:
			var toward:Vector3=point-game.player.global_position;game.yaw=atan2(-toward.x,-toward.z);game.pitch=0;game.camera.rotation.x=0;await process_frame
		held_key(KEY_W,false)
		await movement_fence(game)
		if Vector2(game.player.global_position.x-point.x,game.player.global_position.z-point.z).length()<=2.8:break
	check(Vector2(game.player.global_position.x-point.x,game.player.global_position.z-point.z).length()<=2.8,"normal replicated movement reaches actual settled hatchet range after authority acknowledges its release")
	await aim_gather(game,point+Vector3.UP*1.2)
	var aimed:Dictionary=game.world_attack.target()
	print("HATCHET_INPUT_TARGET ",JSON.stringify({"kind":aimed.get("kind","miss"),"id":aimed.get("id",0),"expected":identity,"position":str(game.player.global_position)}))
	check(aimed.get("kind")=="tree" and aimed.get("id")==identity,"normal hatchet input actually aims at the intended live trunk after movement settles")
	if aimed.get("kind")!="tree" or aimed.get("id")!=identity:return
	var inventory:RefCounted=game.player_hud.inventory;var wood_before:=0;var slot:int=game.player_hud.active_slot;var wear_before:int=inventory.snapshot().slots[slot].wear
	for row:Dictionary in inventory.snapshot().slots:
		if row.item==102:wood_before+=int(row.count)
	check(game.equipped_tool==2 and inventory.snapshot().slots[slot].item==2,"normal belt equips the initiating profile's actual hatchet")
	for strike in 6:
		if game.ecosystem.harvest_state.contains(identity):break
		await aim_gather(game,point+Vector3.UP*1.2)
		# The previous removal may arrive during the movement acknowledgement.
		# Do not send an extra click at the grass behind the departed trunk.
		if game.ecosystem.harvest_state.contains(identity):break
		var press:=InputEventMouseButton.new();press.button_index=MOUSE_BUTTON_LEFT;press.pressed=true;Input.parse_input_event(press);Input.flush_buffered_events()
		var release:=InputEventMouseButton.new();release.button_index=MOUSE_BUTTON_LEFT;release.pressed=false;Input.parse_input_event(release);Input.flush_buffered_events()
		deadline=Time.get_ticks_msec()+4000
		while not game.world_attack.pending.is_empty() and Time.get_ticks_msec()<deadline:await process_frame
		for frame in 4:await physics_frame
	deadline=Time.get_ticks_msec()+15000
	while (not game.ecosystem.harvest_state.contains(identity) or game.vegetation.renderer.roots.has(identity) or not game.vegetation.trunk_collision.get_instance(identity).is_empty()) and Time.get_ticks_msec()<deadline:await process_frame
	check(game.ecosystem.harvest_state.contains(identity) and not game.vegetation.renderer.roots.has(identity) and game.vegetation.trunk_collision.get_instance(identity).is_empty(),"normal host-authoritative hatchet depletion reaches the actual client forest mesh and collider through the native journal")
	check(game.vegetation.falling_trees.count()>0,"guest renders the falling tree after the host removes its trunk")
	var wood_after:=0
	for row:Dictionary in inventory.snapshot().slots:
		if row.item==102:wood_after+=int(row.count)
	check(wood_after>wood_before and inventory.snapshot().slots[slot].wear>wear_before,"actual initiating inventory receives wood and native hatchet wear without a host grant")

func remote_carried_visible(service:RefCounted,entity:int,item:int)->bool:
	for row:Dictionary in service._sources.values():
		var source:RefCounted=row.source
		if not source.has_method("presentation_views"):continue
		var view:Dictionary=source.presentation_views().get(entity,{})
		var eye:Node=view.get("node")
		var avatar:Node=eye.get_parent() if is_instance_valid(eye) else null
		if Capture.visible_tool(Capture.character(avatar),item):return true
	return false

func entry_player_proof(service:RefCounted,game:Node,dedicated:bool=false)->void:
	var baseline:=false;var avatars:=0;var characters:=0;var separated:=true;var poses:Array=[]
	for row:Dictionary in service._sources.values():
		var source:RefCounted=row.source
		if source.native_owner==null or not source.native_owner.is_class("NativePlayerReplica"):continue
		baseline=source.native_owner.actor_state(service.entity).get("baseline",false)
		poses.append({"kind":"local","position":str(game.player.global_position),"baseline":baseline})
		for avatar:Node3D in source._avatars.values():
			var visual:Node3D=instance_from_id(avatar.get_meta("_tf_player_visual",0))
			if visual==null:continue
			avatars+=1
			if avatar.has_method("present_motion") and Capture.character_ready(Capture.character(avatar)) and avatar.find_children("*","CollisionObject3D",true,false).is_empty():characters+=1
			poses.append({"kind":"remote","position":str(visual.global_position)})
			if Vector2(visual.global_position.x-game.player.global_position.x,visual.global_position.z-game.player.global_position.z).length()<.8 and absf(visual.global_position.y-game.player.global_position.y)<1.8:separated=false
	print("PRODUCTION_ENTRY_POSES ",JSON.stringify(poses))
	check(baseline,"normal Join reaches playable state with the actual authoritative local player baseline")
	if dedicated:check(avatars==0,"one-client dedicated proof has no phantom local authority avatar")
	else:
		check(avatars>0 and separated,"normal entry shows a distinct remote player outside the local camera/body capsule")
		check(characters==avatars,"ordinary installed avatar provider renders animated characters without extra collision bodies")

func verify_live_replay(config:Dictionary,service:RefCounted,game:Node)->void:
	# This file contains expected hashes only. It never supplies installable world
	# records: actual native state arrives solely over the original game connection.
	for phase in [1,2]:
		var deadline:=Time.get_ticks_msec()+90000;var oracle:Dictionary={}
		while Time.get_ticks_msec()<deadline and service.mode=="joined":
			if FileAccess.file_exists(config.replay_oracle):
				var value:Variant=JSON.parse_string(FileAccess.get_file_as_string(config.replay_oracle))
				if value is Dictionary and value.get("phase")==phase:oracle=value
			if not oracle.is_empty() and service._view_ready and service._world_source.cursor()>=int(oracle.cursor) and service._world_joins[1].history.status().get("cursor",-1)>=int(oracle.cursor):break
			await process_frame
		check(not oracle.is_empty() and service.mode=="joined" and service._view_ready and service._world_source.cursor()>=int(oracle.get("cursor",2147483647)) and service._world_joins[1].history.status().get("cursor",-1)>=int(oracle.get("cursor",2147483647)),"actual world publication and same-stream acknowledgment complete replay phase "+str(phase))
		if oracle.is_empty() or service.mode!="joined":return
		var native:RefCounted=game.terrain.backend.native;var state:Dictionary=native.field_patch_state()
		var origin:=Vector3i(int(oracle.origin[0]),int(oracle.origin[1]),int(oracle.origin[2]));var size:=Vector3i(int(oracle.size[0]),int(oracle.size[1]),int(oracle.size[2]))
		var field:PackedByteArray=native.capture_field_patch(origin,size,state.revision,state.epoch)
		var cubes:PackedByteArray=native.capture_cube_patch(origin,size,state.revision,state.epoch)
		check(not field.is_empty() and field.hex_encode().sha256_text()==oracle.field,"actual client density and material bytes match the edited host "+str(phase))
		check(not cubes.is_empty() and cubes.hex_encode().sha256_text()==oracle.cubes,"actual client block bytes match the edited host "+str(phase))
		check(game.ecosystem.harvest_state.capture_storage_snapshot().hex_encode().sha256_text()==oracle.trees and game.ground_cover.removed.capture_storage_snapshot().hex_encode().sha256_text()==oracle.ground,"actual client tree and ground exclusions match the same committed host terrain consequences "+str(phase))
		if config.get("terrain_collateral",false):
			check(oracle.has("collateral") and game.ecosystem.harvest_state.contains(int(oracle.collateral.tree)) and game.ground_cover.removed.contains(int(oracle.collateral.ground)),"actual client receives the selected nonempty native tree and ground removals "+str(phase))
		var water_ok:bool=not oracle.water.is_empty()
		if config.get("terrain_collateral",false) and oracle.water.is_empty():
			# Full canonical water readiness is unchanged. Check every sampled
			# region, rather than treating an unavailable product as dry water.
			water_ok=true;var at:=Vector3i((Vector3(oracle.point[0],oracle.point[1],oracle.point[2])/4).floor())
			for z in range(-1,2):
				for y in range(-1,2):
					for x in range(-1,2):water_ok=game.lakes.water.capture_region_snapshot(at+Vector3i(x,y,z)).is_empty() and water_ok
		for row:Array in oracle.water:
			var packet:PackedByteArray=game.lakes.water.capture_region_snapshot(Vector3i(int(row[0]),int(row[1]),int(row[2])))
			var matches:bool=not packet.is_empty() and packet.hex_encode().sha256_text()==row[3] and packet.decode_u64(16)==int(row[4])
			if not matches:print("LIVE_REPLAY_WATER_DIFFERENCE ",JSON.stringify({"phase":phase,"coordinate":row.slice(0,3),"expected_ml":row[4],"actual_ml":packet.decode_u64(16) if not packet.is_empty() else -1,"expected_hash":row[3],"actual_hash":packet.hex_encode().sha256_text() if not packet.is_empty() else "unowned_or_unavailable"}))
			water_ok=water_ok and matches
		check(water_ok,"actual client native water window and quantities match the host "+str(phase))
		var point:=Vector3(oracle.point[0],oracle.point[1],oracle.point[2])
		if oracle.has("surface"):
			var differences:=0
			for z in range(-2,3):
				for x in range(-2,3):
					var sample:=point+Vector3(x,0,z)
					var surface:Dictionary=game.lakes.water.raycast_surface(sample+Vector3.UP*2,sample-Vector3.UP*3)
					var expected:Variant=oracle.surface[(z+2)*5+x+2]
					if surface.hit!=(expected!=null) or (surface.hit and absf(surface.point.y-expected)>.001):differences+=1
			check(differences==0 and oracle.surface.count(null)<25,"guest published shoreline surface agrees at 25 probes including visible water "+str(phase)+" differences="+str(differences))
		var hit:Dictionary=game.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(point+Vector3.UP*8,point-Vector3.UP*12,1))
		check(not hit.is_empty() and absf(hit.position.y-float(oracle.floor))<.001,"actual client shoreline collider matches the published host "+str(phase))
		check(game.lakes.session_projection and not game.terrain.pending_edit,"downloaded client stays a non-simulating water projection after replay "+str(phase))
		check(game.lakes.water.runtime_state().settling_regions==0 and not game.lakes._local_response_pending,"projection publication never queues a local quantity settlement "+str(phase))
		FileAccess.open(String(config.replay_oracle)+".ack"+str(phase),FileAccess.WRITE).store_string("observed")
		print("LIVE_REPLAY_CLIENT phase=",phase," cursor=",service._world_source.cursor())
	if not config.get("terrain_collateral",false):
		await guest_shore_dig(service,game)
		if service.mode=="joined":await observe_host_boulder(String(config.replay_oracle),service,game)

func observe_host_boulder(path:String,service:RefCounted,game:Node)->void:
	var watch=preload("res://tests/coop_capture.gd").GuestInputWatch.new()
	var before:int=service.view
	var cursor:int=service._world_source.cursor()
	watch.begin(game)
	var fixture=preload("res://tests/coop_capture.gd")
	var at:Vector3=fixture.shore_boulder(game,path)
	check(at.is_finite(),"guest starts with an intact resident shoreline boulder")
	if not at.is_finite():watch.finish("boulder_missing");return
	var rock:int=fixture.shore_rock(at)
	FileAccess.open(path+".rock_ready",FileAccess.WRITE).store_string("watching")
	var deadline:=0
	for stage in [1,2,3]:
		deadline=Time.get_ticks_msec()+5000
		while Time.get_ticks_msec()<deadline and service.mode=="joined" and game.ground_cover.fractures.stage(rock)!=stage:await process_frame
		var visible:bool=game.ground_cover.fractures.stage(rock)==stage and game.ground_cover.removed.contains(rock)==(stage==3)
		check(visible,"guest sees host fracture stage "+str(stage)+" with matching removal state")
		if not visible:break
		FileAccess.open(path+".rock_seen"+str(stage),FileAccess.WRITE).store_string("observed")
	deadline=Time.get_ticks_msec()+5000
	while service._world_source.cursor()<=cursor and service.mode=="joined" and Time.get_ticks_msec()<deadline:await process_frame
	check(watch.finish("host_boulder") and service.view==before and service.mode=="joined" and service._world_source.cursor()>cursor,"host boulder removal installs without interrupting guest movement")

func guest_shore_dig(service:RefCounted,game:Node)->void:
	game.session_menu.set_open(false);game.app_focused=true;Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	if not await movement_fence(game):check(false,"shared shore has live guest input");return
	var atlas=game.world_map
	var opened_at:=Time.get_ticks_msec()
	print("GUEST_MAP_ENTRY prepared=",atlas.texture!=null," builds=",atlas.builds," trader=",game.trader.ride.spawn_position()," quest=",game.quests.current().get("introduction",-1)," marker=",game.quests.marker().get("title","none"))
	play_key(KEY_M)
	while atlas.opened and atlas.texture==null and Time.get_ticks_msec()-opened_at<12000:await process_frame
	print("GUEST_MAP_OPEN open=",atlas.opened," ready=",atlas.texture!=null," elapsed_ms=",Time.get_ticks_msec()-opened_at)
	check(atlas.opened and atlas.texture!=null and atlas.trader_position().is_finite(),"guest map opens with a real survey and trader location")
	if atlas.opened:
		atlas.trader_button.pressed.emit()
		check(game.destination_guide.destination.get("title","")=="Trader","the guest can navigate to the trader using the map")
	if atlas.opened:play_key(KEY_M)
	await process_frame
	play_key(KEY_1)
	var inventory:RefCounted=game.player_hud.inventory
	var slot:int=game.player_hud.active_slot
	check(slot>=0 and game.equipped_tool==1,"guest can equip the ordinary pickaxe after two shoreline updates")
	if slot<0 or game.equipped_tool!=1:return
	var codec=preload("res://addons/volumetric_terrain/mesh_codec.gd")
	var context=preload("res://addons/player_runtime/world_action_context.gd").local(game)
	var goal:=Vector3.INF;var closest:=INF
	for step in 16:
		var offset:=Vector3.LEFT.rotated(Vector3.UP,TAU*(step%8)/8)*(1.5 if step<8 else .8)
		var origin:Vector3=game.player.global_position+offset
		var probe:Dictionary=codec.decode_density_ray(game.terrain.backend.native.execute(codec.density_ray_command(origin+Vector3.UP*3,origin-Vector3.UP*4,128,game.terrain.backend.build_epoch,true)))
		if probe.status!="hit":continue
		context.direction=(probe.position-context.origin).normalized()
		var target:Dictionary=game.world_attack.target(context)
		if target.get("kind")!="terrain":continue
		var distance:=absf(target.position.y-40)
		if distance<closest:goal=target.position;closest=distance
	print("GUEST_SHORE_TARGET feet=",game.player.global_position," goal=",goal)
	check(goal.is_finite() and closest<3,"guest finds a reachable shoreline surface")
	if not goal.is_finite() or closest>=3:return
	await aim_gather(game,goal)
	var before:int=game.terrain.backend.native.field_patch_state().revision
	var cursor:int=service._world_source.cursor()
	var wear:int=inventory.snapshot().slots[slot].wear
	var watch=preload("res://tests/coop_capture.gd").GuestInputWatch.new()
	watch.begin(game)
	for pressed:bool in [true,false]:
		var click:=InputEventMouseButton.new();click.button_index=MOUSE_BUTTON_LEFT;click.pressed=pressed
		Input.parse_input_event(click);Input.flush_buffered_events()
	var deadline:=Time.get_ticks_msec()+20000
	var applied:=false
	while Time.get_ticks_msec()<deadline and service.mode=="joined":
		if service._world_source.cursor()>cursor and not game.terrain.pending_edit and game.terrain.backend.native.field_patch_state().revision>before and inventory.snapshot().slots[slot].wear==wear+1 and service._view_ready:
			applied=true;break
		await process_frame
	check(watch.finish("guest_shore") and applied,"guest pickaxe advances the live shoreline, wears once and preserves movement")
	check(service.mode=="joined" and await movement_fence(game),"guest regains confirmed tool and movement input on the original connection")

func cancel_download(loader:Node,preparing:bool=false)->void:
	var browser:Node=current_scene
	var deadline:=Time.get_ticks_msec()+120000
	var partial:=false
	while loader._joining_service!=null and Time.get_ticks_msec()<deadline:
		var service:RefCounted=loader._joining_service
		if preparing and service._adapter()!=null and service._adapter().actor>0:
			partial=true
			check(service.entity==0 and service._sources.is_empty() and loader._public_cache==null,"authenticated preparing join has no actor, scene sources or public cache")
			break
		if service.mode=="world_downloading" and service._world_joins.has(1):
			var flow:Node=service._world_joins[1].flow
			if flow!=null and flow.status().get("received_bytes",0)>0:
				partial=true
				check(service.entity==0 and service._sources.is_empty(),"partial download has no native player or scene simulation binding")
				break
		if loader._public_cache!=null or not loader.last_error.is_empty():break
		await process_frame
	check(partial,"cancellation occurs after authentication while checkpoint preparation waits" if preparing else "cancellation occurs after actual public bytes arrive and before cache/scene admission")
	loader.cancel_public_join()
	deadline=Time.get_ticks_msec()+20000
	while (loader._joining_context!=null or loader._public_closing) and Time.get_ticks_msec()<deadline:await process_frame
	check(loader._joining_context==null and loader._joining_service==null and loader._public_cache==null and not loader._public_closing,"normal Cancel drains the transfer/context and releases cache ownership")
	check(loader._join_forest==null and loader._join_scene==null and loader._join_assets==null and not loader._join_assets_busy,"Cancel drains local startup requests, forest work and any prepared packed scene")
	for i in 8:await process_frame
	check(current_scene==browser and current_scene.scene_file_path=="res://demo/worlds.tscn" and not loader.transitioning,"a cancelled background operation cannot open an unowned scene after returning to the browser")
	check(not DirAccess.dir_exists_absolute("user://worlds"),"cancelled transfer creates no personal world or host-save copy")
	print("COOP_CANCEL_CLIENT assertions=",assertions," failures=",failures)
	quit(0 if failures==0 else 1)

func cancel_water_preparing(loader:Node)->void:
	var deadline:=Time.get_ticks_msec()+120000;var io:RefCounted;var cache:RefCounted;var pending:=false
	while loader._joining_service!=null and Time.get_ticks_msec()<deadline:
		var scene:Node=current_scene
		if scene!=null and scene.scene_file_path=="res://demo/world.tscn" and scene.get("lakes")!=null and scene.lakes._public_io!=null:
			var candidate:RefCounted=scene.lakes._public_io;var state:Dictionary=candidate.stats()
			if not scene.lakes._public_complete and state.outstanding>0:
				io=candidate;cache=loader._public_cache;pending=true
				check(scene.lakes.water.is_public_projection() and scene.lakes.session_projection and state.reserved_bytes>0,"cancellation observes an actual projected scene and reserved native water job")
				check(loader._joining_service.entity==0 and loader._joining_service._sources.is_empty(),"scene preparation has no admitted player or gameplay simulation binding")
				break
		if not loader.last_error.is_empty():break
		await process_frame
	check(pending and io!=null and cache!=null,"normal cancellation begins while the actual scene-owned native water worker has outstanding credit")
	loader.cancel_public_join();deadline=Time.get_ticks_msec()+20000
	while (loader._joining_context!=null or loader._public_closing) and Time.get_ticks_msec()<deadline:await process_frame
	check(loader._joining_context==null and loader._joining_service==null and loader._public_cache==null and not loader._public_closing,"normal Cancel drains scene/backend/context before releasing the public cache")
	if io!=null:check(io.stats().outstanding==0 and io.stats().reserved_bytes==0 and io.poll().is_empty(),"cancelled native water I/O joins its worker and retires all pending/completed results")
	if cache!=null:check(not cache.state().open and cache.state().get("source_readers",0)==0,"cache closes only after the actual borrowed water reader has drained")
	for frame in 8:await process_frame
	check(current_scene!=null and current_scene.scene_file_path=="res://demo/worlds.tscn" and not loader.transitioning,"cancelled scene preparation returns to the ordinary browser without a late scene reopening")
	check(not DirAccess.dir_exists_absolute("user://worlds"),"scene cancellation never creates a personal world or host-save copy")
	print("COOP_WATER_CANCEL_CLIENT assertions=",assertions," failures=",failures)
	quit(0 if failures==0 else 1)

func local_view_control(loader:Node,config:Dictionary)->void:
	# Attribution only: the original local generation-view branch, no public
	# cache or session. The source remains an explicit immutable fixture.
	var configure:=func(node:Node):
		if node.scene_file_path!="res://demo/world.tscn":return
		node.terrain.storage_directory=String(config.source).get_base_dir()
		node.terrain.storage_cache_path=String(config.owned).path_join("local_derived")
		node.terrain.backend.generation_view=true
		node.terrain.backend.generation_identity=String(config.identity).hex_decode()
		node.terrain.backend.disk_cache.byte_limit=8*1024*1024
		node.package_install_root=String(config.owned).path_join("addons")
		node.package_staging_root=String(config.owned).path_join("package_work")
	node_added.connect(configure)
	var opened:bool=await loader.open_world(PackedStringArray(["--","--world-slot="+config.slot,"--snapshot-readonly","--session-view","--gameplay-construction","--ground-cover","--actors"]))
	node_added.disconnect(configure)
	check(opened,"baseline opens the actual local readonly scene through the persistent loader")
	var game:Node=current_scene;var deadline:=Time.get_ticks_msec()+120000
	while is_instance_valid(game) and game.loading_active and game.terrain.latest_error.is_empty() and Time.get_ticks_msec()<deadline:await process_frame
	check(is_instance_valid(game) and not game.loading_active and game.terrain.backend.public_cache==null and loader._joining_service==null,"baseline reaches ordinary local play without transfer/cache/session ownership")
	if is_instance_valid(game):
		game.player_view.entry.finish();game.shutdown_requested=true;game._cancel_edit_input();game._clear_motion()
		check(await game.terrain.shutdown_after_edits(),"baseline drains original readonly terrain lifecycle")
		loader._return_to_world_browser()
	await process_frame;await process_frame;await process_frame;await process_frame
	print("LOCAL_VIEW_CONTROL assertions=",assertions," failures=",failures)
	quit(0 if failures==0 else 1)
