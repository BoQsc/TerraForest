# SPDX-License-Identifier: 0BSD
extends SceneTree
# Confirm the exact local cue from the gameplay contact path.
const Attack = preload("res://addons/player_runtime/world_attack.gd")
const Adapter = preload("res://addons/stillwood/world.gd")

func _initialize() -> void: run.call_deferred()

func run() -> void:
	var adapter := Adapter.new()
	adapter.name = "WorldAudio"
	root.add_child(adapter)
	adapter.audio = Adapter.Stage.new()
	adapter.add_child(adapter.audio)
	if not adapter.audio.prepare():
		quit(1)
		return
	var attack := Attack.new()
	attack.game = root
	var failures := 0
	for row in [["actor","other","fight/strike"],["zombie","other","fight/strike"],
			["tree","wood","work/chop"],["cover","stone","work/pick"],
			["block","wood","work/hammer"],["model","metal","work/metal"]]:
		adapter.audio.clear()
		attack.break_sound({"kind":row[0],"material":row[1]})
		var first = adapter.audio._channels[0]
		if not first.handle or first.key!=row[2]:
			failures += 1
			printerr("FAIL contact ",row[0]," expected ",row[2]," got ",first.key)
	adapter.audio.clear()
	adapter.queue_free()
	await create_timer(.2).timeout
	print("ACTOR_FLESH_MATERIAL failures=",failures)
	quit(1 if failures else 0)
