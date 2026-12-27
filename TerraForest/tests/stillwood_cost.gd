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
