# SPDX-License-Identifier: 0BSD
# Warm both paths before alternating identical sequences. The image check
# is separate so readback and pixel comparison stay out of timed frames.
extends "hand_views.gd"

func _initialize()->void:
	call_deferred("benchmark")

func pass_views(surfaces:Dictionary,keys:Array,trial:int,source_name:String)->void:
	var rid:=vp.get_viewport_rid()
	var cpu:=0.
	var gpu:=0.
	var draws:=0
	var primitives:=0
	var requested:=0
	var morphs_used:=0
	var frames:=0
	var submission_us:=0
	var wall_us:=Time.get_ticks_usec()
	var before:=OS.get_static_memory_usage()
	var objects:=int(Performance.get_monitor(Performance.OBJECT_COUNT))
	for key in keys:
		var hand:ArrayMesh=surfaces[key]
		var start:=Time.get_ticks_usec()
		model.mesh=hand
		var morph:=hand.get_blend_shape_count()>0
		submission_us+=Time.get_ticks_usec()-start
		requested+=1
		for fraction in ([0.,.5,1.] if morph else [0.]):
			if morph:
				start=Time.get_ticks_usec()
				model.set_blend_shape_value(0,fraction)
				submission_us+=Time.get_ticks_usec()-start
				morphs_used+=1
			for i in 5:
				orient(i,key in LEFT)
				# Same stabilisation interval and sample as the matched sheet.
				for draw in 2:await RenderingServer.frame_post_draw
				gpu+=RenderingServer.viewport_get_measured_render_time_gpu(rid)
				cpu+=RenderingServer.viewport_get_measured_render_time_cpu(rid)
				draws+=RenderingServer.viewport_get_render_info(rid,RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE,RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
				primitives+=RenderingServer.viewport_get_render_info(rid,RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE,RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)
				frames+=1
	var elapsed:=Time.get_ticks_usec()-wall_us
	var retained:=OS.get_static_memory_usage()-before
	var delta_objects:=int(Performance.get_monitor(Performance.OBJECT_COUNT))-objects
	var peak:=OS.get_static_memory_peak_usage()
	print("COST ",trial," ",source_name," sampled ",frames," calls ",draws," primitives ",primitives," viewport CPU / GPU ms ",Vector2(cpu,gpu)," submit us ",submission_us," retained ",retained)
	results.store_csv_line(PackedStringArray([trial,source_name,requested,morphs_used,frames,draws,primitives,submission_us,cpu,gpu,elapsed,retained,delta_objects,peak]))
	expect(frames==270 and requested==38 and morphs_used==24,"same request count")
	expect(draws==270 and primitives==1514960,"matched GPU work")
	expect(cpu>0. and gpu>0.,"viewport counters available")

func benchmark()->void:
	var directory:=""
	var args:=OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--check-evidence-dir="):directory=arg.trim_prefix("--check-evidence-dir=")
		if arg.begins_with("--hand-stage="):stage=arg.trim_prefix("--hand-stage=")
		if arg.begins_with("--hand-glb="):source=arg.trim_prefix("--hand-glb=")
	if directory.is_empty() or source!=STAGED or not "--temporary" in args or not "--alternating" in args or stage!=LIBRARY:
		quit(2)
		return
	var reference:=load(Body.CURRENT) as MeshLibrary
	body._survivor.HandR=reference.get_item_mesh(reference.find_item_by_name("HandR"))
	var previous:=reference_library()
	if not previous:
		quit(1)
		return
	var old:=surfaces(previous)
	var candidate:=from_disk()
	var keys:=old.keys()
	keys.sort()
	var packaged:=candidate.keys()
	packaged.sort()
	if not loaded or loaded.get_meta("source_sha256")!=FileAccess.get_sha256(source) or keys!=packaged:
		print("FAIL mismatched surface catalogue")
		quit(1)
		return
	results=FileAccess.open(directory.path_join("cost.csv"),FileAccess.WRITE)
	if not results:
		quit(1)
		return
	results.store_csv_line(["trial","source","meshes","blend_values","samples","draw_calls","primitives","submit_us","render_cpu_ms","render_gpu_ms","elapsed_us","retained_bytes","net_objects","peak_bytes"])
	setup()
	for i in 3:await RenderingServer.frame_post_draw
	await pass_views(old,keys,-2,"warm_reference")
	await pass_views(candidate,keys,-1,"warm_glb")
	# Two reference passes then paired forward and reverse order.
	var schedule:=[false,false,false,true,true,false,false,true,true,false]
	for i in schedule.size():
		if schedule[i]:await pass_views(candidate,keys,i,"glb")
		else:await pass_views(old,keys,i,"reference")
	results.close()
	body.free()
	print("CONTROL ",checks," checks, ",failures," failures")
	if failures==0:print("CONTROL PASS")
	quit(1 if failures else 0)
