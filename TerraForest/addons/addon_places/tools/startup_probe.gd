# SPDX-License-Identifier: 0BSD
extends RefCounted
## Load the same texture dependencies that the world session prepares. Let
## go of the resources between rounds so the weak loader cache cannot hide
## a missing or overlapping allocation.
const Startup=preload("res://addons/world_runtime/startup_resources.gd")

# Isolate the same startup inputs used by generate_world_task.gd. The
# layout planner, water, earthworks and game handoff are measured by
# validate. Their task lengths cannot identify the cost of the loader.
static func preparation(tree:SceneTree)->void:
	var report:Dictionary=tree.report
	var owner:=Node.new()
	tree.root.add_child(owner)
	var job:=Startup.new()
	var meter:RefCounted=ClassDB.instantiate("NativeResourceUsage")
	for frame in 6:await tree.process_frame
	var before:=OS.get_static_memory_usage()
	report.cpu_window=[roundi(Time.get_unix_time_from_system()*1000000)]
	var first:PackedInt64Array=meter.thread_work()
	var started:=Time.get_ticks_usec()
	var ok:=await job.prepare_authoring(owner)
	report.authoring_us=Time.get_ticks_usec()-started
	var split:PackedInt64Array=meter.thread_work()
	job.begin_render_preparation()
	ok=ok and job.begin_independent("res://demo/world.gd")
	var prepared:=Time.get_ticks_usec()
	var completed:=-1
	var waiting:=0
	var worst:=0
	var slices:=0
	while ok and (job.render_cursor<job.render_sources.size() or not job.independent_pending.is_empty()
			or job.independent_cursor<job.independent_queue.size()):
		if Time.get_ticks_usec()-prepared>45000000:
			ok=false
			break
		var wake:=Time.get_ticks_usec()
		ok=job.advance_independent()
		if completed<0 and job.independent_pending.is_empty() and job.independent_cursor==job.independent_queue.size():
			completed=Time.get_ticks_usec()-prepared
			waiting=job.render_sources.size()-job.render_cursor
		job.advance_render_preparation()
		worst=maxi(worst,Time.get_ticks_usec()-wake)
		slices+=1
		await tree.process_frame
	ok=await job.finish_independent(owner) and ok
	report.elapsed_us=Time.get_ticks_usec()-started
	var end:PackedInt64Array=meter.thread_work()
	report.cpu_window.append(roundi(Time.get_unix_time_from_system()*1000000))
	report.thread_cycles=end[0]-first[0]
	report.thread_us=end[1]-first[1]
	report.overlap_thread_cycles=end[0]-split[0]
	report.overlap_thread_us=end[1]-split[1]
	report.bytes=OS.get_static_memory_usage()-before
	report.render_us=job.render_prepare_us
	report.rendered=job.render_cursor
	report.authoring=job.authoring_count
	report.started=job.independent_started
	report.completed=job.independent_completed
	report.window=job.peak_pending
	report.delivery_us=completed
	report.remaining=waiting
	report.longest_us=worst
	report.slices=slices
	report.render_profile=preload("res://addons/structures/pack_render_mesh.gd").preparation_profile.duplicate(true)
	var inputs:=PackedStringArray()
	var textures:=0
	for asset:Resource in job.retained:
		inputs.append(asset.resource_path)
		if asset is Texture2D and asset.get_rid().is_valid() and asset.get_width()>0 and asset.get_height()>0:
			textures+=1
	inputs.sort()
	report.inputs="\n".join(inputs).sha256_text()
	for frame in 6:await tree.process_frame
	tree.check(ok and completed>=0 and job.authoring_prepared and job.render_cursor==job.render_sources.size()
			and job.render_cursor+4==job.authoring_count and job.render_cursor>0,"all generation models")
	tree.check(job.peak_pending<=job.PREFETCH_LIMIT and job.independent_started==job.independent_completed
			and inputs.size()==job.authoring_count+textures and textures==job.independent_completed and textures>0,
			"all generation textures")
	owner.free()
	print("PLACES INPUTS ",report.inputs," models ",job.render_cursor," textures ",textures)

# Alternate original and revised queues on the very same loaded authoring
# data. Recreate the 17 textures and render meshes on every pass and
# preserve both CPU ledgers. No build, player slot or persistent cache.
static func overlap(tree:SceneTree)->void:
	var report:Dictionary=tree.report
	var owner:=Node.new()
	tree.root.add_child(owner)
	var original:Script=load("res://addons/addon_places/tools/previous_queue.gd")
	if not tree.check(original!=null and original.can_instantiate(),"original queue overlay"):
		owner.free()
		return
	var sources:=Startup.new()
	if not tree.check(await sources.prepare_authoring(owner),"cold authoring inputs"):
		owner.free()
		return
	report.authoring=sources.authoring_count
	report.rows=[]
	var meter:RefCounted=ClassDB.instantiate("NativeResourceUsage")
	const MeshCache=preload("res://addons/structures/pack_render_mesh.gd")
	var order:="AA"+"ABBAABBAABBA"
	for frame in 6:await tree.process_frame
	report.cpu_window=[roundi(Time.get_unix_time_from_system()*1000000)]
	for index in order.length():
		# configure clears all prepared meshes, arrays and layers. Reuse
		# only retained source data as in the actual generation overlap.
		MeshCache.configure([],false)
		var prev:Dictionary=MeshCache.preparation_profile.duplicate()
		var arm:=order.substr(index,1)
		var script:Script=original if arm=="A" else Startup
		var row:=await wave(tree,owner,script,meter)
		row.arm=arm
		for field:String in prev:row[field]=int(MeshCache.preparation_profile[field])-int(prev[field])
		report.rows.append(row)
		if not tree.check(row.ok and row.models+4==report.authoring and row.models>0
				and row.completed>0 and row.completed==row.started and row.completed==row.textures
				and row.surface_reads>0 and row.lod_calls>0,"complete overlap "+str(index)):break
		for field:String in ["models","completed","paths","surface_reads","lod_calls"]:
			tree.check(row[field]==report.rows[0][field],"identical input workload "+field)
		for frame in 4:await tree.process_frame
	report.cpu_window.append(roundi(Time.get_unix_time_from_system()*1000000))
	tree.check(report.rows.size()==order.length(),"complete paired preparation")
	for frame in 6:await tree.process_frame
	owner.free()
	print("PLACES OVERLAP ",report.rows.size()," waves of ",report.authoring," inputs")

static func wave(tree:SceneTree,owner:Node,script:Script,meter:RefCounted)->Dictionary:
	var job:RefCounted=script.new()
	var bytes:=OS.get_static_memory_usage()
	var row:={"window":[roundi(Time.get_unix_time_from_system()*1000000)]}
	var began:=Time.get_ticks_usec()
	var first:PackedInt64Array=meter.thread_work()
	job.begin_render_preparation()
	var ok:bool=job.begin_independent("res://demo/world.gd")
	var finished:=-1
	var queued:=-1
	var cycles:=0
	var slices:=0
	while ok and (job.render_cursor<job.render_sources.size() or not job.independent_pending.is_empty()
			or job.independent_cursor<job.independent_queue.size()):
		if Time.get_ticks_usec()-began>30000000:
			ok=false
			break
		ok=job.advance_independent()
		if finished<0 and job.independent_pending.is_empty() and job.independent_cursor==job.independent_queue.size():
			finished=Time.get_ticks_usec()-began
			queued=job.render_sources.size()-job.render_cursor
		var before:PackedInt64Array=meter.thread_work()
		job.advance_render_preparation()
		var after:PackedInt64Array=meter.thread_work()
		cycles+=after[0]-before[0]
		slices+=1
		await tree.process_frame
	ok=await job.finish_independent(owner) and ok
	var last:PackedInt64Array=meter.thread_work()
	row.window.append(roundi(Time.get_unix_time_from_system()*1000000))
	row.thread_cycles=last[0]-first[0]
	row.thread_us=last[1]-first[1]
	row.render_cycles=cycles
	row.slices=slices
	row.models=job.render_cursor
	row.started=job.independent_started
	row.completed=job.independent_completed
	row.remaining=queued
	row.delivery_us=finished
	row.retained_bytes=OS.get_static_memory_usage()-bytes
	row.peak_pending=job.peak_pending
	row.ok=ok and job.peak_pending<=job.PREFETCH_LIMIT and queued>=0 and job.independent_pending.is_empty()
	var paths:=PackedStringArray()
	for asset:Resource in job.retained:
		if asset is Texture2D and asset.get_rid().is_valid() and asset.get_width()>0 and asset.get_height()>0:
			paths.append("%s/%d/%d"%[asset.resource_path,asset.get_width(),asset.get_height()])
	row.textures=paths.size()
	for model:Resource in job.render_sources:paths.append(model.resource_path)
	paths.sort()
	row.paths="\n".join(paths).sha256_text()
	return row

static func probe(tree:SceneTree)->void:
	if tree.request.get("input_pairs",false):
		await overlap(tree)
		return
	if tree.request.mode=="inputio":
		await preparation(tree)
		return
	var info:Dictionary=tree.report
	var owner:=Node.new()
	tree.root.add_child(owner)
	var graph:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://addons/world_runtime/startup_index.json"))
	var assets:Array[String]=[]
	var paths:Array[String]=[]
	var setup:=Startup.new()
	setup._collect("res://demo/world.gd",graph,{},assets)
	for path:String in assets:
		if path.get_extension().to_lower() in ["svg","png","webp","jpg","jpeg","ctex","trtex"]:paths.append(path)
	if not tree.check(paths.size()>=4,"enough uncached world textures"):
		owner.free()
		return
	info.textures=paths
	info.samples=[]
	info.rows=[]
	info.waves=0
	var independent:bool=tree.request.mode=="prefetchio"
	var meter:RefCounted=ClassDB.instantiate("NativeResourceUsage")
	for frame in 6:await tree.process_frame
	info.cpu_window=[roundi(Time.get_unix_time_from_system()*1000000)]
	for trial in 40:
		var job:=Startup.new()
		var count:=0
		for path:String in paths:
			if ResourceLoader.has_cached(path):count+=1
		var bytes:=OS.get_static_memory_usage()
		var first:PackedInt64Array=meter.thread_work()
		var started:=Time.get_ticks_usec()
		var ok:=true
		if independent:
			job.independent_queue.assign(paths)
			while ok and (job.independent_cursor<paths.size() or not job.independent_pending.is_empty()):
				ok=job.advance_independent()
				await tree.process_frame
			ok=await job.finish_independent(owner) and ok and job.independent_completed==paths.size()
		else:ok=await job._prepare_ordered(owner,paths,Callable())
		var elapsed:=Time.get_ticks_usec()-started
		var last:PackedInt64Array=meter.thread_work()
		if not tree.check(ok and job.retained.size()==paths.size(),"startup resource coverage"):break
		info.samples.append([elapsed,last[0]-first[0],last[1]-first[1],OS.get_static_memory_usage()-bytes,
				count,job.peak_pending])
		if independent:job.retained.sort_custom(func(a:Resource,b:Resource):return paths.find(a.resource_path)<paths.find(b.resource_path))
		var rows:=[]
		for i in paths.size():
			var texture:Texture2D=job.retained[i] as Texture2D
			if not tree.check(texture!=null and texture.resource_path==paths[i] and texture.get_rid().is_valid()
					and texture.get_width()>0 and texture.get_height()>0,"valid "+paths[i]):break
			rows.append([texture.get_width(),texture.get_height()])
		if trial==0:info.rows=rows
		if not tree.check(info.rows==rows and rows.size()==paths.size(),"ordered texture extents"):break
		job.retained.clear()
		info.waves+=1
		await tree.process_frame
	info.cpu_window.append(roundi(Time.get_unix_time_from_system()*1000000))
	for frame in 6:await tree.process_frame
	owner.free()
	tree.check(info.waves==40,"all texture waves")
	print("PLACES STARTUP ",paths.size()," textures x ",info.waves)
