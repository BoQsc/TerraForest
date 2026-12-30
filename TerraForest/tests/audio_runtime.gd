# SPDX-License-Identifier: 0BSD
extends SceneTree
const Cadence = preload("res://addons/world_runtime/footstep_cadence.gd")
var checks := 0
var failures := 0

func check(value: bool, message: String) -> void:
	checks += 1
	if not value: failures += 1; print("FAIL ", message)
	else: print("PASS ", message)

func _initialize() -> void:
	var cadence := Cadence.new()
	check(not cadence.advance(0, 0, true), "standing still has no step")
	var first_tick := 0
	for i in 60:
		if cadence.advance(5.5 / 60, 5.5, true): first_tick = i + 1; break
	check(first_tick > 0 and first_tick <= 3, "walking onset triggers within 50 ms at 60 Hz")
	var next_tick := 0
	for i in 60:
		if cadence.advance(5.5 / 60, 5.5, true): next_tick = i + 1; break
	check(next_tick >= 29 and next_tick <= 30, "walking settles near two steps per second")
	for speed: float in [5.5,9.9,2.6]:
		cadence.reset()
		var hits := 0
		for tick in 600:
			if cadence.advance(speed/60.0,speed,true): hits += 1
		var expected := 31 if speed==9.9 else (21 if speed==5.5 else 15)
		check(hits==expected,"ten seconds at %s m/s give %d contacts" % [speed,expected])
	check(not cadence.advance(0, 0, true) and not cadence.walking, "stopping rearms the short lead-in")
	check(not cadence.advance(.1, 5.5, true) and cadence.advance(.1, 5.5, true), "resuming movement gets a prompt first step")
	check(not cadence.advance(.2, 9.9, false) and not cadence.walking, "airborne or disabled movement cannot emit steps")
	check(not cadence.advance(5, 5.5, true), "teleport discontinuity does not emit a footstep")
	check(not cadence.advance(INF, 5.5, true), "invalid displacement is rejected")
	check(not cadence.advance(NAN, 5.5, true) and cadence.distance==0.0, "NaN cannot poison the next stride")
	print("AUDIO_RUNTIME checks=",checks," failures=",failures)
	quit(1 if failures>0 else 0)
