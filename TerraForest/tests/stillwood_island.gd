# SPDX-License-Identifier: 0BSD
extends SceneTree
# Exercise a real saved island without creating a save, cache or capture.
const Options = preload("res://addons/world_runtime/session_options.gd")
const SLOT := "Island_1703_720fdf74"
const SOURCE := "user://worlds/" + SLOT + ".trw"
const ADAPTER := "res://addons/stillwood/world.gd"
var game: Node
var adapter: Node3D
var probe: RefCounted
var failed := false
var fingerprint := ""
var start := 0
var fresh := false

class Production extends "res://addons/audio_runtime/world_audio.gd":
	# Isolate playback from per-user audition overrides and file logging.
	func reload_mapping(_force := false) -> int: return 0
	func note(_text: String) -> void: pass

func _initialize() -> void: run.call_deferred()

func expect(value: bool, label: String) -> bool:
	if not value:
		failed = true
		printerr("ISLAND FAIL ",label)
	return value

func run() -> void:
	if DisplayServer.get_name()!="headless" or not FileAccess.file_exists(SOURCE):
		printerr("ISLAND requires headless and the pinned M05 island")
		quit(1)
		return
	fingerprint = FileAccess.get_sha256(SOURCE)
	if fingerprint!="dfcdddb55f5c6a9533b09ce658ce2e032e5a51b93c155790d994fee1386d187b":
		printerr("ISLAND expected the pinned M05 root")
		quit(1)
		return
	fresh = "--legacy-audio" not in OS.get_cmdline_user_args()
	var args := PackedStringArray(["--world-slot="+SLOT,"--snapshot-readonly","--temporary","--no-derived-cache","--ground-cover","--gameplay-construction","--actors","--vehicle-fleet","--zombies"])
	if not fresh: args.append("--legacy-audio")
	Options.set_arguments(args,true)
	if not expect(Options.audio_path()==(ADAPTER if fresh else Options.LEGACY_AUDIO),"session selection"):
		quit(1)
		return
	seed(44017)
	start = Time.get_ticks_msec()
	print("ISLAND begin fresh=",fresh," fixture=",fingerprint)
	game = load("res://demo/world.tscn").instantiate()
	game.temporary_world = true
	game.background_fps = 60
	game.player_view.settings_path = ""
	root.add_child(game)
	while (game.loading_active or game.needs_floor_spawn or not game.startup_complete or not game.session_menu.built) and game.terrain.latest_error.is_empty() and Time.get_ticks_msec()-start<155000:
		await process_frame
	if not expect(game.startup_complete and game.terrain.world_ready and game.terrain.backend.readonly_snapshot and game.terrain.snapshot_restore_ok and not game.loading_active and not game.needs_floor_spawn,"read-only gameplay startup "+game.terrain.latest_error):
		await finish()
		return
	game.player_view.entry.finish()
	game.session_menu.set_open(false)
	game.app_focused = true
	probe = ClassDB.instantiate("NativeResourceUsage")
	print("ISLAND ready_ms=",Time.get_ticks_msec()-start," focus=",game.player.global_position," structures=",game.structures._models.size()," population=",game.zombies.population.status())
	if not expect(not game.has_node("WorldAudio") and probe!=null,"single isolated playback host"):
		await finish()
		return
	var mark := measure()
	if fresh:
		current_scene = game
		root.get_node("WorldSession")._attach_optional_audio()
		adapter = game.get_node_or_null("WorldAudio")
		if not expect(adapter!=null and adapter.get_script().resource_path==ADAPTER,"game session selected Stillwood"):
			await finish()
			return
		expect(game.combat.pistol_sounds==null and game.combat.impact_audio==null and game.combat.blast_audio==null,"no legacy combat bank")
	else:
		adapter = Production.new()
		game.add_child(adapter)
		adapter.attach(game)
	adapter.timer.stop()
	adapter.initialize()
	report("prepare",mark)
	if not expect(adapter.audio!=null and adapter.audio.enabled and adapter.active(),"active host and enabled audio"):
		await finish()
		return
	adapter.audio.random.seed = 44017
	var deadline := Time.get_ticks_msec()+15000
	while not game.zombies.population.initial_complete and Time.get_ticks_msec()<deadline:
		game.app_focused = true
		await physics_frame
	print("ISLAND settled ",game.zombies.population.status())
	var center: Vector3 = game.player.global_position
	var extra := 0
	for i in 48:
		if game.zombies.residents.size()>=6: break
		var around := center+Vector3.RIGHT.rotated(Vector3.UP,float(i%16)*TAU/16.0)*(7.0+floori(i/16.0)*3)
		if game.zombies.spawn_at(around)!=null: extra+=1
	print("ISLAND live=",game.zombies.residents.size()," added=",extra," point=",center," terrain=",game.terrain.epoch," combat=",is_instance_valid(game.combat.pistol_sounds))
	if expect(game.zombies.residents.size()>=3,"populated encounter"):
		await exercise(center)
	await finish()

func measure() -> Array:
	return [Time.get_ticks_usec(),probe.thread_work(),OS.get_static_memory_usage(),Performance.get_monitor(Performance.OBJECT_COUNT)]

func report(label: String, previous: Array) -> void:
	var elapsed := Time.get_ticks_usec()-int(previous[0])
	var work: PackedInt64Array = probe.thread_work()
	print("ISLAND ",label," us=",elapsed," cycles=",work[0]-previous[1][0]," cpu_us=",work[1]-previous[1][1]," heap=",OS.get_static_memory_usage()-previous[2]," objects=",Performance.get_monitor(Performance.OBJECT_COUNT)-previous[3]," peak=",OS.get_static_memory_peak_usage())

const PERIOD := 360
var route := PackedVector3Array()
var targets := PackedVector3Array()

func exercise(center: Vector3) -> void:
	game.set_physics_process(false)
	game._clear_motion()
	game.fly = false
	var eye: Vector3 = game.camera.global_position-center
	for actor: CharacterBody3D in game.zombies.residents:
		if actor.alive: targets.append(actor.global_position)
	if not expect(targets.size()>=3,"living actors"): return
	for i in 48:
		var p := center + Vector3.RIGHT.rotated(Vector3.UP,i*TAU/48.0)*3.5
		var ground: Dictionary = game.structures.blocks.raycast_scene(p+Vector3.UP*4,p-Vector3.UP*5,7,[game.player.get_rid()])
		if not ground.is_empty(): route.append(ground.position+Vector3.UP*.025)
	print("ISLAND route=",route.size()," positions=",hash(route)," actors=",hash(targets)," eye=",eye)
	if not expect(route.size()==48 and hash(route)==3085495804 and hash(targets)==4098102462,"matching published collision and residents"): return
	# Settle the trailing startup and streaming work before either comparison.
	var settle_ticks := 1170 if "--settled-audio" in OS.get_cmdline_user_args() else 270
	for i in settle_ticks:
		game.app_focused = true
		await physics_frame
	print("ISLAND settled_before ticks=",settle_ticks," heap=",OS.get_static_memory_usage()," objects=",Performance.get_monitor(Performance.OBJECT_COUNT))
	# The deterministic pass does no image rendering or player input.
	var m: Node3D = adapter.audio
	var starts: int = m.played
	var drops: int = m.dropped
	var mark := measure()
	for block in 20:
		adapter.reset_world()
		for tick in PERIOD:
			var p := route[(tick/8)%route.size()]
			game.player.global_position = p
			game.camera.global_position = p+eye
			game.player.velocity = Vector3.ZERO
			adapter.tick()
			if tick%120==0: adapter.footstep(p,"walk")
			if tick%60==0:
				var where := p+Vector3.RIGHT
				var h: int = adapter._flame(where)
				if h: m.update_loop(h,where,-3); m.stop(h)
		adapter.reset_world()
	report("observations",mark)
	print("ISLAND accelerated plays=",m.played-starts," drops=",m.dropped-drops," surface=",adapter.last_surface)
	expect(m.played-starts==200 and m.dropped==drops,"accelerated admissions and cancellations")
	game.player.global_position = center
	game.camera.global_position = center+eye
	adapter.reset_world()
	await create_timer(.4).timeout
	# Let the downstream mixer actually render between actions.
	var capture := AudioEffectCapture.new()
	capture.buffer_length = .25
	var effect := AudioServer.get_bus_effect_count(0)
	AudioServer.add_bus_effect(0,capture)
	var peak := 0.0
	var frames := 0
	var audible := 0
	var times := PackedInt64Array()
	var dispatch := PackedInt64Array()
	dispatch.resize(PERIOD)
	var cost := 0
	var stamp := Time.get_ticks_usec()
	var act := 0
	var steps := 0
	var shot_count := 0
	var thread_cycles := 0
	var hit_count := 0
	var guard := 0
	starts = m.played
	drops = m.dropped
	mark = measure()
	for tick in PERIOD:
		await physics_frame
		var now := Time.get_ticks_usec()
		times.append(now-stamp)
		stamp = now
		var p := route[(tick/8)%route.size()]
		game.player.global_position = p
		game.camera.global_position = p+eye
		game.app_focused = true
		var before_cycles: PackedInt64Array = probe.thread_work()
		var began := Time.get_ticks_usec()
		adapter.tick()
		if tick%24==0:
			var before: int = m.played
			adapter.footstep(p,"walk")
			steps += int(m.played>before)
		if tick%90==20:
			var source := p.direction_to(targets[(tick/90)%targets.size()])
			# Project the actual direction to a fixed audible range across versions.
			adapter.play_event("zombie.vocal.idle",p+source*9,false)
			act+=1
		if tick%90==44:
			var before: int = m.played
			game.world_attack.break_sound({"kind":"tree","material":"wood","position":p+Vector3.FORWARD})
			hit_count += int(m.played>before)
		if tick%90==62:
			game.combat._shot_sound(p,9)
			game.combat._present_impact({"position":p+Vector3.FORWARD*3,"normal":Vector3.UP},"stone",false)
			shot_count+=1
		if tick%90==70: adapter.stop_sound("zombie.vocal.idle")
		dispatch[tick] = Time.get_ticks_usec()-began
		cost += dispatch[tick]
		var after_cycles: PackedInt64Array = probe.thread_work()
		thread_cycles += after_cycles[0]-before_cycles[0]
		if m.dropped!=drops+guard:
			print("ISLAND refusal tick=",tick)
			guard = m.dropped-drops
		if tick%5==4:
			var n := capture.get_frames_available()
			if n>0:
				var chunk := capture.get_buffer(n)
				frames += chunk.size()
				for j in range(0,chunk.size(),8):
					var high := maxf(absf(chunk[j].x),absf(chunk[j].y))
					if high>.00001: audible+=1
					peak = maxf(peak,high)
	report("paced",mark)
	print("INTERVALS ",JSON.stringify(times))
	var late := []
	for i in range(1,PERIOD):
		if times[i]>20000:
			late.append([i,times[i],dispatch[i-1]])
	dispatch.sort()
	print("ISLAND direct_max_us=",dispatch[-1]," late_tick_interval_dispatch=",late)
	times.sort()
	print("ISLAND playback_cycles=",thread_cycles," chops=",hit_count," host_pistol_pool=",game.combat.audio_pool.size()," ready_objects=",Performance.get_monitor(Performance.OBJECT_COUNT))
	print("ISLAND mix frames=",frames," signal=",audible," peak=",peak," dispatch_us=",cost," steps=",steps," calls=",act," shots=",shot_count," host_plays=",m.played-starts," drops=",m.dropped-drops," p95_us=",times[341]," max_us=",times[-1]," capture_loss=",capture.get_discarded_frames())
	AudioServer.remove_bus_effect(0,effect)
	expect(steps==15 and hit_count==4 and m.dropped==drops,"paced floor and admissions")
	expect(m.played-starts==(32 if fresh else 24) and shot_count==4 and act==4,"paced action count")
	if fresh:
		expect(game.combat.audio_pool.is_empty(),"no legacy combat pool")
	else:
		expect(game.combat.impact_audio.played==4 and not game.combat.audio_pool.is_empty(),"separate legacy combat mix")
	expect(frames>0 and audible>0 and is_finite(peak),"nonempty mixer output")
	game.player.global_position = center
	game.camera.global_position = center+eye
	adapter.reset_world()
	expect(peak<1.0 and capture.get_discarded_frames()==0,"no sampled clipping or overruns")
	game.set_physics_process(true)
	adapter.timer.start()
	for i in 90:
		game.app_focused = true
		await physics_frame
	print("ISLAND resumed active=",adapter.active()," residents=",game.zombies.residents.size()," position=",game.player.global_position)
	expect(game.zombies.residents.size()>=3 and adapter.active(),"live simulation after route")
	adapter.timer.stop()

func finish() -> void:
	if is_instance_valid(adapter) and adapter.audio: adapter.audio.clear()
	if is_instance_valid(game):
		game.shutdown_requested = true
		await game.terrain.shutdown_after_edits()
		game.free()
	await process_frame
	await process_frame
	expect(FileAccess.get_sha256(SOURCE)==fingerprint,"fixture root unchanged")
	print("ISLAND complete failures=",int(failed))
	quit(int(failed))
