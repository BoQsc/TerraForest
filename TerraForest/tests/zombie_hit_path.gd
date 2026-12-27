extends SceneTree
## Prove the real hit path silences the groan: apply_hit must hand every valid
## hit to the trigger, and _hush_groan must stop playback and defer the next one.
## Uses a stand-in live actor so the anatomy physics is not required.

const ZombieWorld = preload("res://addons/characters/runtime/zombie_world.gd")
const Adapter = preload("res://addons/stillwood/world.gd")

var failures := 0
func check(ok: bool, label: String) -> void:
	if ok: print("PASS ", label)
	else: failures += 1; print("FAIL ", label)

class Actor extends CharacterBody3D:
	## Mirrors zombie.gd's contract that apply_hit validates against.
	var PARTS := {"torso": {"health": 180.0}, "head": {"health": 90.0}}
	# zombie.gd records intact parts as missing=false; an absent key means severed.
	var missing := {"torso": false, "head": false}
	var alive := true
	var received := 0
	func receive_hit(_part: String, _damage: float, _point := Vector3.ZERO, _direction := Vector3.ZERO, _sever := false, _impact := "melee", _reaction := true, _animation := true) -> void:
		received += 1

class Awareness extends RefCounted:
	var provoked := 0
	func provoke(_id, _target) -> void:
		provoked += 1

func _init() -> void:
	run.call_deferred()

func run() -> void:
	var adapter := Adapter.new()
	adapter.name = "WorldAudio"
	root.add_child(adapter)
	var runtime := Adapter.Stage.new()
	adapter.audio = runtime
	adapter.add_child(runtime)
	check(runtime.prepare(), "Stillwood ready")

	var world = ZombieWorld.new()
	world.name = "Zombies"
	root.add_child(world)
	world.enabled = true
	world.awareness = Awareness.new()
	var actor := Actor.new()
	world.add_child(actor)
	world.residents.append(actor)
	world.target = actor
	var id: int = actor.get_instance_id()

	# Start a real groan, then land a real hit on that same resident.
	world._groan(id, actor, 10.0, Vector3.ZERO)
	check(runtime.played==1 and adapter._idle_key=="infected/breath", "nearby zombie vocal is playing before the hit")
	var hit := {"zombie": actor, "part": "torso", "position": actor.global_position + Vector3.UP}
	# Report each guard so a rejected hit is diagnosable rather than opaque.
	print("DIAG impact_ok=", "melee" in ["unarmed","melee","cutting","heavy","firearm"],
		" part_has=", actor.PARTS.has("torso"), " missing_torso=", actor.missing.get("torso", true),
		" pos_finite=", hit.position.is_finite())
	check(world.apply_hit(hit, 10.0, Vector3.FORWARD, "melee"), "apply_hit accepts a valid hit")
	check(actor.received == 1, "the hit reached the actor")
	check(not runtime._channels.any(func(slot):return slot.handle and slot.key.begins_with("infected/")), "a hit interrupts the same zombie")
	check(runtime.played==2 and runtime._channels[0].key=="fight/strike", "one close melee impact")
	check(world.apply_hit(hit, 10.0, Vector3.FORWARD, "firearm") and runtime.played==2, "firearm feedback stays with the projectile")
	check(absf(float(world._groan_clock[id]) - 14.0) < 0.01, "that zombie is held back after the hit, got %.1f s" % world._groan_clock[id])

	# An invalid hit must not silence anything.
	world._groan_wait = 0.0
	world._groan_clock[id] = 0.0
	world._groan(id, actor, 1.0, Vector3.ZERO)
	check(not world.apply_hit({"zombie": actor, "part": "tail", "position": Vector3.UP}, 10.0, Vector3.FORWARD, "melee"), "an unknown body part is rejected")
	check(runtime._channels.any(func(slot):return slot.handle and slot.key.begins_with("infected/")), "a rejected hit leaves the groan playing")
	runtime.clear()
	world.queue_free(); adapter.queue_free()
	await create_timer(.2).timeout
	print("ZOMBIE_HIT_PATH failures=%d" % failures)
	quit(1 if failures > 0 else 0)
