# SPDX-License-Identifier: 0BSD
extends SceneTree
# Same prepared listener, control requests and playback counts. No world, input or captures.
func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var fresh := "--legacy-audio" not in OS.get_cmdline_user_args()
	var start := Time.get_ticks_usec()
	var before := OS.get_static_memory_usage()
	var objects := Performance.get_monitor(Performance.OBJECT_COUNT)
	var mixer: Node3D
	if fresh:
		mixer = load("res://addons/stillwood/mixer.gd").new()
	else:
		mixer = load("res://addons/audio_runtime/audio_runtime.gd").new()
	root.add_child(mixer)
	var ok: bool
	if fresh:
		ok = mixer.prepare()
	else:
		ok = mixer.prepare(mixer.Catalog.enabled_paths("user://stillwood_absent_config.cfg"))
	if not ok:
		push_error("Audio preparation failed")
		quit(1)
		return
	mixer.random.seed = 44017
	print("prepare_us=",Time.get_ticks_usec()-start," heap=",OS.get_static_memory_usage()-before," objects=",Performance.get_monitor(Performance.OBJECT_COUNT)-objects)
	var point := Vector3(1,0,-1)
	var context := {"position":point,"surface":"wood","gait":"walk"}
	var ground := {"position":point,"surface":"grass","gait":"run"}
	var where := {"position":point}
	var count := 0
	var loops := 0
	await process_frame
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
		var a: int
		var b: int
		var c: int
		var d: int
		var e: int
		var f: int
		var g: int
		if fresh:
			a = mixer.step("wood",point,false,false)
			b = mixer.step("grass",point,true,false)
			c = mixer.at("infected/rest",point)
			d = mixer.at("fight/strike",point)
			e = mixer.at("work/chop",point)
			f = mixer.at("work/pick",point)
			g = mixer.at("camp/fire",point)
		else:
			a = mixer.emit_event("movement.footstep",context)
			b = mixer.emit_event("movement.footstep",ground)
			c = mixer.emit_event("zombie.vocal.idle",where)
			d = mixer.emit_event("flesh.hit",where)
			e = mixer.emit_event("world.break.wood",where)
			f = mixer.emit_event("world.break.stone",where)
			g = mixer.start_loop("fire.burn",where)
		if mixer.update_loop(g,point,-3): loops += 1
		for handle: int in [a,b,c,d,e,f,g]:
			if mixer.stop(handle): count += 1
	print("dispatch_us=",Time.get_ticks_usec()-start," net=",OS.get_static_memory_usage()-before," peak=",OS.get_static_memory_peak_usage()," voices=",count," updates=",loops," drops=",mixer.dropped)
	var rejected: bool = mixer.dropped!=0
	mixer.clear()
	mixer.queue_free()
	await create_timer(.18).timeout
	quit(0 if count==7000 and loops==1000 and not rejected else 1)
