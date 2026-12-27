# SPDX-License-Identifier: 0BSD
extends SceneTree
# Charge weapon setup as well as environment setup. The island creates
# its weapons earlier than its world adapter, during streamed startup.
const Island = preload("res://tests/stillwood_island.gd")
const Fixtures = preload("res://tests/stillwood.gd")

class Baseline extends Island.Production:
	func soundscape() -> void: _environment(Vector3.ZERO,true,false)

class Candidate extends "res://addons/stillwood/world.gd":
	func soundscape() -> void: _environment(Vector3.ZERO,true,false)

func _initialize() -> void: run.call_deferred()

var tick_work := PackedInt64Array()

func finish_tick(index: int, started: int) -> void:
	# Ordered behind the mixer's deferred starts on the same scene queue.
	tick_work[index] = Time.get_ticks_usec()-started

# In this Godot build each newly registered Object advances the generation
# in ObjectID. Calibrate with known transient objects before using deltas.
# This includes objects freed inside a frame. It excludes raw heap allocations.
func object_generation() -> int:
	return (RefCounted.new().get_instance_id() >> 24) & ((1 << 39)-1)

func check_counter() -> bool:
	var before := object_generation()
	for i in 64:
		var instance := Node.new()
		instance.free()
		var temporary := RefCounted.new()
		if not is_instance_valid(temporary): return false
	return object_generation()-before==129

func run() -> void:
	var fresh := "--legacy-audio" not in OS.get_cmdline_user_args()
	var sustained := "--sustained" in OS.get_cmdline_user_args()
	var trace_ticks := sustained and "--audio-ticks" in OS.get_cmdline_user_args()
	var seconds := 12 if sustained else 4
	if not check_counter():
		printerr("FAIL unsupported ObjectID counter")
		quit(1)
		return
	var game := Fixtures.Fixture.new()
	root.add_child(game)
	var camera := Camera3D.new()
	game.player.add_child(camera)
	camera.current = true
	# Only exercise the sound callbacks. This host has no projectile simulator.
	game.combat.set_physics_process(false)
	game.combat.game = game
	ProjectSettings.set_setting("terraforest/px9_audio_settings_path","")
	var probe = ClassDB.instantiate("NativeResourceUsage")
	await create_timer(.15).timeout
	var heap := OS.get_static_memory_usage()
	var objects := Performance.get_monitor(Performance.OBJECT_COUNT)
	var allocated := object_generation()
	var cpu: PackedInt64Array = probe.thread_work()
	var start := Time.get_ticks_usec()
	var host: Node3D
	if fresh:
		host = Candidate.new()
	else:
		host = Baseline.new()
		game.combat._prepare_original_sounds()
		game.combat.impact_audio.random.seed = 44017
	game.add_child(host)
	host.attach(game)
	host.timer.stop()
	host.initialize()
	var m: Node3D = host.audio
	m.random.seed = 44017
	var elapsed := Time.get_ticks_usec()-start
	var work: PackedInt64Array = probe.thread_work()
	print("SETUP us=",elapsed," cycles=",work[0]-cpu[0]," cpu_us=",work[1]-cpu[1]," bytes=",OS.get_static_memory_usage()-heap," objects=",Performance.get_monitor(Performance.OBJECT_COUNT)-objects," created=",object_generation()-allocated-1)
	var point := Vector3(1,0,-1)
	var fire := 0
	var updates := 0
	var cycles := 0
	var actions := 0
	var frames := 0
	var high := 0.0
	var capture := AudioEffectCapture.new()
	# In sustained mode read back the stereo buffer only after the timed pass.
	capture.buffer_length = seconds+1.0 if sustained else .30
	var index := AudioServer.get_bus_effect_count(0)
	AudioServer.add_bus_effect(0,capture)
	var prior := OS.get_static_memory_usage()
	var retained := Performance.get_monitor(Performance.OBJECT_COUNT)
	var intervals := PackedInt64Array()
	intervals.resize(seconds*60)
	if trace_ticks: tick_work.resize(intervals.size())
	if sustained: await create_timer(.2).timeout
	capture.clear_buffer()
	allocated = object_generation()
	var run_start: PackedInt64Array = probe.thread_work()
	print("BEGIN_PLAY seconds=",seconds," mix_rate=",AudioServer.get_mix_rate())
	var stamp := Time.get_ticks_usec()
	for i in seconds*60:
		await physics_frame
		var now := Time.get_ticks_usec()
		intervals[i] = now-stamp
		stamp = now
		cpu = probe.thread_work()
		host.tick()
		if i==0: fire = host._flame(point)
		if i%10==0 and m.update_loop(fire,point,-6): updates += 1
		if i%20==1: host._contact("wood",Vector3.ZERO,"walk",true)
		if i%60==8:
			host.play_event("zombie.vocal.idle",Vector3(9,0,0),false)
		if i%60==28:
			if fresh: host.tool_contact({"kind":"tree"},point,true)
			else: host.play_event("world.break.wood",point,true)
		if i%60==36: host.stop_sound("zombie.vocal.idle")
		if i%60==48:
			game.combat._shot_sound(point,9)
			game.combat._present_impact({"position":point,"normal":Vector3.UP},"stone",false)
		work = probe.thread_work()
		cycles += work[0]-cpu[0]
		if trace_ticks: finish_tick.call_deferred(i,now)
		if not sustained and i%5==4 and capture.get_frames_available()>0:
			var samples := capture.get_buffer(capture.get_frames_available())
			frames += samples.size()
			for sample in samples:
				high = maxf(high,maxf(absf(sample.x),absf(sample.y)))
	if trace_ticks: await process_frame
	var completed: PackedInt64Array = probe.thread_work()
	print("END_PLAY cycles=",completed[0]-run_start[0]," cpu_us=",completed[1]-run_start[1]," created=",object_generation()-allocated-1," delta=",OS.get_static_memory_usage()-prior," peak=",OS.get_static_memory_peak_usage())
	if sustained:
		print("INTERVALS ",JSON.stringify(intervals))
		if trace_ticks:
			print("WORK_US ",JSON.stringify(tick_work))
			if tick_work.has(0):
				printerr("FAIL incomplete tick sample")
				quit(1)
				return
		var buffer := capture.get_buffer(capture.get_frames_available())
		frames = buffer.size()
		for sample in buffer:
			high = maxf(high,maxf(absf(sample.x),absf(sample.y)))
	actions = m.played
	if not fresh and game.combat.impact_audio.played==seconds and not game.combat.audio_pool.is_empty(): actions += seconds*2
	var ok: bool = actions==seconds*7+2 and updates==seconds*6 and m.dropped==0 and frames>AudioServer.get_mix_rate()*(seconds-.4) and high>0 and high<1 and capture.get_discarded_frames()==0
	AudioServer.remove_bus_effect(0,index)
	ok = m.stop(fire) and ok
	host.reset_world()
	for player in game.combat.audio_pool: player.stop()
	if not fresh: game.combat.impact_audio.clear()
	await create_timer(.4).timeout
	print("SESSION actions=",actions," updates=",updates," drops=",m.dropped," frames=",frames," peak=",high," cycles=",cycles," heap=",OS.get_static_memory_usage()-prior," objects=",Performance.get_monitor(Performance.OBJECT_COUNT)-retained," engine_peak=",OS.get_static_memory_peak_usage())
	game.queue_free()
	await create_timer(.2).timeout
	quit(0 if ok else 1)
