# SPDX-License-Identifier: 0BSD
extends SceneTree
# Same prepared listener, control requests and playback counts. No world, input or captures.
func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var start := Time.get_ticks_usec()
	var before := OS.get_static_memory_usage()
	var objects := Performance.get_monitor(Performance.OBJECT_COUNT)
	var mixer: Node3D = load("res://addons/stillwood/mixer.gd").new()
	root.add_child(mixer)
	var ok: bool = mixer.prepare()
	if not ok:
		push_error("Audio preparation failed")
		quit(1)
		return
	mixer.random.seed = 44017
	print("prepare_us=",Time.get_ticks_usec()-start," heap=",OS.get_static_memory_usage()-before," objects=",Performance.get_monitor(Performance.OBJECT_COUNT)-objects)
	var point := Vector3(1,0,-1)
	var count := 0
	var loops := 0
	await process_frame
	if "--steps" in OS.get_cmdline_user_args():
		var ok_route := measure_route(mixer)
		mixer.clear()
		mixer.random.seed = 44017
		var ok_steps := measure_steps(mixer)
		mixer.queue_free()
		await create_timer(.18).timeout
		quit(0 if ok_route and ok_steps else 1)
		return
	start = Time.get_ticks_usec()
	before = OS.get_static_memory_usage()
	var warm := "--warm" in OS.get_cmdline_user_args()
	for i in range(-1 if warm else 0,1000):
		if i==0 and warm:
			if count!=7 or loops!=1 or mixer.dropped!=0:
				quit(1)
				return
			mixer.clear()
			await process_frame
			await physics_frame
			mixer.random.seed = 44017
			count = 0
			loops = 0
			before = OS.get_static_memory_usage()
			start = Time.get_ticks_usec()
		var a: int = mixer.step("wood",point,false,false)
		var b: int = mixer.step("grass",point,true,false)
		var c: int = mixer.at("infected/rest",point)
		var d: int = mixer.at("fight/strike",point)
		var e: int = mixer.at("work/chop",point)
		var f: int = mixer.at("work/pick",point)
		var g: int = mixer.at("camp/fire",point)
		if mixer.update_loop(g,point,-3): loops += 1
		for handle: int in [a,b,c,d,e,f,g]:
			if mixer.stop(handle): count += 1
	print("dispatch_us=",Time.get_ticks_usec()-start," net=",OS.get_static_memory_usage()-before," peak=",OS.get_static_memory_peak_usage()," voices=",count," updates=",loops," drops=",mixer.dropped)
	var rejected: bool = mixer.dropped!=0
	mixer.clear()
	mixer.queue_free()
	await create_timer(.18).timeout
	quit(0 if count==7000 and loops==1000 and not rejected else 1)

# Replay ten seconds each of walking, running and crouching on each surface.
# Stop queued contacts before playback. The fixed-count pass below measures
# decoding independently of how often the distance gate opens.
const FLOORS := ["grass","soil","wood","rock","water","metal","snow","mud"]

func measure_route(mixer: Node3D) -> bool:
	var cadence := preload("res://addons/world_runtime/footstep_cadence.gd").new()
	var probe = ClassDB.instantiate("NativeResourceUsage")
	var hits := PackedInt32Array([0,0,0])
	var speeds := [5.5,9.9,2.6]
	var before := OS.get_static_memory_usage()
	var start := Time.get_ticks_usec()
	var cpu: PackedInt64Array = probe.thread_work()
	for lap in 125:
		for floor_name in FLOORS:
			for i in speeds.size():
				var speed: float = speeds[i]
				cadence.reset()
				for tick in 600:
					if cadence.advance(speed/60.0,speed,true):
						var handle: int = mixer.step(floor_name,Vector3.ZERO,speed>7,true)
						if mixer.stop(handle): hits[i] += 1
	var done: PackedInt64Array = probe.thread_work()
	print("STEP_ROUTE ticks=1800000 hits=",hits," us=",Time.get_ticks_usec()-start,
		" cycles=",done[0]-cpu[0]," cpu_us=",done[1]-cpu[1],
		" net=",OS.get_static_memory_usage()-before," peak=",OS.get_static_memory_peak_usage())
	return hits[0]>0 and hits[1]>hits[0] and hits[2]>0 and hits[0]+hits[1]+hits[2]==mixer.played

# Render each selected baked stream to completion on this thread. Independent
# playbacks avoid racing the audio server and include the actual QOA decoder.
func measure_steps(mixer: Node3D) -> bool:
	var probe = ClassDB.instantiate("NativeResourceUsage")
	var rate := AudioServer.get_mix_rate()
	var frames := 0
	var count := 0
	var before := OS.get_static_memory_usage()
	var start := Time.get_ticks_usec()
	var cpu: PackedInt64Array = probe.thread_work()
	for i in 100:
		for floor_name in FLOORS:
			for running in [false,true]:
				var handle: int = mixer.step(floor_name,Vector3.ZERO,running,true)
				if not handle: return false
				var player: AudioStreamPlayer = mixer._lookup(handle).node
				var playback := player.stream.instantiate_playback()
				var length := ceili(player.stream.get_length()*rate/player.pitch_scale)
				playback.start()
				var pcm := playback.mix_audio(player.pitch_scale,length)
				if pcm.is_empty() or not mixer.stop(handle): return false
				frames += pcm.size()
				count += 1
	var done: PackedInt64Array = probe.thread_work()
	print("STEPS count=",count," frames=",frames," us=",Time.get_ticks_usec()-start,
		" cycles=",done[0]-cpu[0]," cpu_us=",done[1]-cpu[1]," net=",OS.get_static_memory_usage()-before,
		" peak=",OS.get_static_memory_peak_usage()," drops=",mixer.dropped)
	return count==1600 and mixer.dropped==0
