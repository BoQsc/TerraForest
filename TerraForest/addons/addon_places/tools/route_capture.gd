# SPDX-License-Identifier: 0BSD
extends RefCounted
## Record a precomputed route in a private game instance. No input, player
## movement, overlays, camera culling or presentation preferences are saved.
## Supply a planting node only if it exposes the optional tier counters.

# Optional timing probes for diagnosing a slow frame. Ordinary performance
# comparisons never collect these counters. Callback boundaries include
# scheduling and waits. Neither pre-draw nor post-draw measures scan-out.
class Phases:
	var meter:RefCounted
	var previous:=0
	var process_time:=0
	var process_cycles:=0
	var draw_time:=0
	var draw_cycles:=0
	var timings:=PackedInt64Array()
	var ticks:int
	var first_tick:int
	var count:=0
	var valid:=true

	func start(tree:SceneTree,source:RefCounted,size:int)->void:
		meter=source
		timings.resize(size*7)
		tree.process_frame.connect(processing)
		RenderingServer.frame_pre_draw.connect(drawing)

	func begin(cycles:int)->void:
		ticks=Engine.get_physics_frames()
		first_tick=ticks
		previous=cycles

	func processing()->void:
		process_time=Time.get_ticks_usec()
		if OS.get_thread_caller_id()!=OS.get_main_thread_id():valid=false
		process_cycles=meter.thread_work()[0]

	func drawing()->void:
		draw_time=Time.get_ticks_usec()
		if OS.get_thread_caller_id()!=OS.get_main_thread_id():valid=false
		draw_cycles=meter.thread_work()[0]

	func sample(started:int,now:int)->void:
		var ending:int=meter.thread_work()[0]
		var current:=Engine.get_physics_frames()
		if (process_time<started or draw_time<process_time or now<draw_time
				or previous<0 or process_cycles<previous or draw_cycles<process_cycles or ending<draw_cycles):
			valid=false
		var at:=count*7
		timings[at]=process_time-started
		timings[at+1]=draw_time-process_time
		timings[at+2]=now-draw_time
		timings[at+3]=process_cycles-previous
		timings[at+4]=draw_cycles-process_cycles
		timings[at+5]=ending-draw_cycles
		timings[at+6]=current-ticks
		previous=ending
		ticks=current
		count+=1

	func finish(tree:SceneTree,meta:Dictionary,initial:int)->bool:
		tree.process_frame.disconnect(processing)
		RenderingServer.frame_pre_draw.disconnect(drawing)
		meta.phases=timings
		meta.phase_cycles=previous-initial
		meta.ticks=ticks-first_tick
		return valid and count*7==timings.size()

static func capture(tree:SceneTree,world:Node,cam:Camera3D,path:Array[Transform3D],
		memory:Callable,plants:Node3D=null,phases:bool=false)->Array:
	var meter:RefCounted=ClassDB.instantiate("NativeResourceUsage")
	if meter==null or not meter.has_method("thread_work") or path.size()<60:return []
	var root:=tree.root
	var vp:=root.get_viewport_rid()
	var revision:int=world.terrain.published_revision
	var region:Dictionary=world.ecosystem.coverage_status()
	if not region.ready or root.get_camera_3d()!=cam or root.use_occlusion_culling:return []
	cam.global_transform=path[0]
	for i in 100:await RenderingServer.frame_post_draw
	var laps:=[]
	for lap in 4:
		var frames:=PackedInt32Array()
		var gpu:=PackedFloat32Array()
		var cpu:=PackedFloat32Array()
		var draws:=PackedInt32Array()
		var primitives:=PackedInt32Array()
		var updates:=PackedInt32Array()
		frames.resize(path.size())
		cpu.resize(path.size())
		gpu.resize(path.size())
		draws.resize(path.size())
		primitives.resize(path.size())
		updates.resize(path.size())
		var meta:={"before":memory.call(),"first_ms":int(Time.get_unix_time_from_system()*1000),
			"limit":Engine.max_fps,"sync":DisplayServer.window_get_vsync_mode()}
		var last_update:int=plants.update_usec if plants!=null else 0
		var spans:Phases=Phases.new() if phases else null
		if phases:spans.start(tree,meter,path.size())
		var initial:PackedInt64Array=meter.thread_work()
		if phases:spans.begin(initial[0])
		var last:=Time.get_ticks_usec()
		for i in path.size():
			cam.global_transform=path[i]
			await RenderingServer.frame_post_draw
			var now:=Time.get_ticks_usec()
			frames[i]=now-last
			if phases:spans.sample(last,now)
			last=now
			gpu[i]=RenderingServer.viewport_get_measured_render_time_gpu(vp)
			cpu[i]=RenderingServer.viewport_get_measured_render_time_cpu(vp)
			draws[i]=int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
			primitives[i]=int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
			if plants!=null:
				updates[i]=plants.update_usec-last_update
				last_update=plants.update_usec
		var ending:PackedInt64Array=meter.thread_work()
		meta.last_ms=int(Time.get_unix_time_from_system()*1000)
		if phases and not spans.finish(tree,meta,initial[0]):return []
		meta.after=memory.call()
		meta.cycles=ending[0]-initial[0]
		meta.thread_us=ending[1]-initial[1]
		meta.frame_usec=frames
		meta.cpu=cpu
		meta.gpu=gpu
		meta.draws=draws
		meta.triangles=primitives
		meta.updates=updates
		if plants!=null:meta.bands=plants.foliage.statistics()
		laps.append(meta)
		print("PLACES ROUND TRIP ",lap," thread ",meta.thread_us," us, limit ",meta.limit)
		if world.ecosystem.coverage_status()!=region or world.terrain.published_revision!=revision:return []
		if root.get_camera_3d()!=cam or root.use_occlusion_culling:return []
		if meta.limit!=Engine.max_fps or meta.sync!=DisplayServer.window_get_vsync_mode():return []
	return laps

static func both(tree:SceneTree,world:Node,cam:Camera3D,path:Array[Transform3D],
		memory:Callable,plants:Node3D=null,phases:bool=false)->Dictionary:
	# The second pass isolates GPU work from the gameplay cap. Only change
	# cadence on a protected desktop, after all ordinary laps have finished.
	if not OS.get_cmdline_user_args().has("--isolated-render"):return {}
	var gameplay:=await capture(tree,world,cam,path,memory,plants,phases)
	if gameplay.size()!=4:return {}
	var fps:int=world.max_fps
	var background:int=world.background_fps
	var engine_cap:=Engine.max_fps
	var sync:=DisplayServer.window_get_vsync_mode()
	world.max_fps=0
	world.background_fps=0
	world.frame_pacing.configure(0,0)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var free:=await capture(tree,world,cam,path,memory,plants,phases)
	world.max_fps=fps
	world.background_fps=background
	world.frame_pacing.configure(fps,background)
	Engine.max_fps=engine_cap
	DisplayServer.window_set_vsync_mode(sync)
	if free.size()!=4:return {}
	for row:Dictionary in free:
		if row.limit!=0 or row.sync!=DisplayServer.VSYNC_DISABLED:return {}
	return {"gameplay":gameplay,"uncapped":free}

static func archive(timings:Dictionary,path:String)->Dictionary:
	# Lossless compression happens after both windows. Keep every sample.
	if timings.is_empty() or FileAccess.file_exists(path):return {}
	var source:=JSON.stringify(timings).to_utf8_buffer()
	var packed:=source.compress(FileAccess.COMPRESSION_DEFLATE)
	if packed.is_empty() or packed.decompress(source.size(),FileAccess.COMPRESSION_DEFLATE)!=source:return {}
	var file:=FileAccess.open(path,FileAccess.WRITE)
	if file==null:return {}
	file.store_buffer(packed)
	file.close()
	return {"bytes":source.size(),"packed":packed.size(),"sha256":FileAccess.get_sha256(path)}
