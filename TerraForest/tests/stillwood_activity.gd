# SPDX-License-Identifier: 0BSD
extends SceneTree
# Headless world adapter cost, no simulated keyboard input or persistent state.
func _initialize() -> void:
	activity.call_deferred()

class Activity extends "res://addons/stillwood/world.gd":
	# Isolate the bridge. The host supplies the same fixed forest observation.
	func soundscape() -> void: _environment(Vector3.ZERO,true,false)

func activity() -> void:
	var game = load("res://tests/stillwood.gd").Fixture.new()
	root.add_child(game)
	var host := Activity.new()
	game.add_child(host)
	host.attach(game)
	host.timer.stop()
	var initial := OS.get_static_memory_usage()
	var objects := Performance.get_monitor(Performance.OBJECT_COUNT)
	host.initialize()
	host.reset_world()
	var stage = host.audio
	stage.random.seed = 44017
	print("prepare_bytes=",OS.get_static_memory_usage()-initial," objects=",Performance.get_monitor(Performance.OBJECT_COUNT)-objects)
	await create_timer(.15).timeout
	var heap := OS.get_static_memory_usage()
	var start := Time.get_ticks_usec()
	for block in 100:
		for tick in 240:
			host.tick()
			if tick%40==0: host._contact("wood",Vector3.ZERO,"walk",true)
			if tick==80: host.tool_contact({"kind":"tree"},Vector3.ZERO,true)
			if tick==110: game.player_hud.menu_changed.emit(true)
			if tick==180: game.player_hud.menu_changed.emit(false)
			if tick==200: host.play_event("zombie.vocal.idle",Vector3(20,0,0),false)
		host.reset_world()
	print("ACTIVITY frames=24000 us=",Time.get_ticks_usec()-start," net=",OS.get_static_memory_usage()-heap," peak=",OS.get_static_memory_peak_usage()," samples=",game.lakes.samples," plays=",stage.played," drops=",stage.dropped)
	var passed: bool = stage.played==1100 and stage.dropped==0
	await create_timer(.25).timeout
	game.queue_free()
	await create_timer(.45).timeout
	quit(0 if passed else 1)
