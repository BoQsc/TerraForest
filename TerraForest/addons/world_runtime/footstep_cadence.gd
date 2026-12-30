# SPDX-License-Identifier: 0BSD
extends RefCounted
## Actual movement only: a short lead-in, followed by the ordinary stride.
const FIRST_STEP_METRES := .15
const SLOW_STEP_METRES := 1.8
const WALK_STEP_METRES := 2.7
const RUN_STEP_METRES := 3.2
var distance := 0.0
var walking := false

func reset() -> void:
	distance = 0; walking = false

func advance(travelled: float, speed: float, allowed: bool) -> bool:
	# A positive range check rejects NaN as well as either infinity.
	if not (allowed and travelled >= .001 and travelled <= 2.0):
		reset(); return false
	distance += travelled
	var stride := FIRST_STEP_METRES
	if walking:
		if distance < SLOW_STEP_METRES: return false
		# About two contacts/s at 5.5 m/s, three at 9.9. Keep short crouched steps.
		stride = RUN_STEP_METRES if speed > 7 else (WALK_STEP_METRES if speed > 3 else SLOW_STEP_METRES)
	if distance < stride: return false
	distance = fmod(distance, stride); walking = true
	return true
