# SPDX-License-Identifier: 0BSD
# Run tools/run_godot_check.py ground_cover_reuse --require GROUND_COVER_REUSE
# Add --isolated-render for same-frame comparisons along a moving camera path.
extends "res://tests/ground_cover_stream.gd"

const RegularCover = preload("res://addons/world_ecosystem/ground_cover.gd")
const KEY := Vector2i(30, 30)
const REPEATS := 24

class CountedTerrain extends Terrain:
	var batches := 0

	func request_surface_batch(points: PackedVector3Array, token: int) -> bool:
		if not super.request_surface_batch(points, token):
			return false
		batches += 1
		return true

func make_cover(cover, camera: Camera3D):
	var terrain := CountedTerrain.new()
	root.add_child(terrain)
	cover.terrain = terrain
	cover.camera = camera
	var storage = load("res://addons/world_runtime/world_persistence.gd").new()
	check(cover.prepare(storage), "prepared isolated ground cover")
	camera.get_parent().add_child(cover)
	cover.set_process(false)
	check(cover.removed.bind_world(cover.seed, 1), "bound isolated ground state")
	return cover

func settle(cover, key: Vector2i) -> void:
	cover._wanted[key] = true
	for step in 4:
		cover._advance_scatter()
		cover.terrain.reply()
		if cover.owner_available(key):
			return
	check(false, "cell settled within four dispatches")

func leave(cover, key: Vector2i) -> void:
	cover._wanted.erase(key)
	cover._retiring[key] = true
	cover._advance_retirement()

func next_tick() -> void:
	var current := Engine.get_process_frames()
	while Engine.get_process_frames() == current:
		await process_frame

func median_us(sorted: Array) -> float:
	var middle := sorted.size() >> 1
	return (sorted[middle - 1] + sorted[middle]) * 0.5

func make_camera(render: bool) -> Camera3D:
	var host: Viewport = root
	if render:
		var view := SubViewport.new()
		view.size = Vector2i(1920, 1080)
		view.own_world_3d = true
		view.render_target_update_mode = SubViewport.UPDATE_DISABLED
		root.add_child(view)
		host = view
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = Vector3(-52, -27, 0)
		sun.shadow_enabled = true
		host.add_child(sun)
	var camera := Camera3D.new()
	host.add_child(camera)
	camera.position = Vector3(960, 3, 960)
	return camera

func compare_motion(covers: Array, target: Vector3) -> void:
	# Both views render on the same frame so shader wind samples the same TIME.
	# Use settled fade weights. This checks appearance, not transition latency.
	for cover in covers:
		cover.get_viewport().render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var matches := 0
	var previous := PackedByteArray()
	var changes := 0
	for step in range(-12, 16):
		var t := maxf(step, 0) / 15.0
		for cover in covers:
			var eye: Camera3D = cover.camera
			eye.position = target + Vector3(4.0 * t - 2, 1.8, 8 - 5 * t)
			eye.look_at(target, Vector3.UP)
			for batch in cover.batches:
				batch.set_render_focus(eye.position)
			for material in cover.foliage_materials:
				material.set_shader_parameter("cover_eye", eye.position)
				material.set_shader_parameter("cover_clock", 1000000.0)
		await RenderingServer.frame_post_draw
		if step < 0: continue
		var a: PackedByteArray = covers[0].get_viewport().get_texture().get_image().get_data()
		var b: PackedByteArray = covers[1].get_viewport().get_texture().get_image().get_data()
		if not a.is_empty() and a == b: matches += 1
		if step > 0 and a != previous: changes += 1
		previous = a
	print("REVISIT_MOTION frames=16 identical=", matches, " changes=", changes)
	check(changes == 15 and matches == 16, "every moving view changes and matches the regenerated view")

func run() -> void:
	GDExtensionManager.load_extension("res://addons/world_runtime/world_runtime.gdextension")
	var render := DisplayServer.get_name() != "headless"
	var base = make_cover(RegularCover.new(), make_camera(render))
	var trial = make_cover(RegularCover.new(), make_camera(render))
	base.reuse_retired_cells = false
	check(trial.reuse_retired_cells, "normal gameplay reuses retired natural ground cover")
	var covers := [base, trial]
	for cover in covers:
		settle(cover, KEY)
		cover.terrain.batches = 0
	var reference: Array = base.resident[KEY].duplicate(true)
	var grass_ids = base.batches[2].get_ids()
	var timings := [[], []]
	var exact := true
	var detached := true
	for i in REPEATS:
		var costs := [0, 0]
		for index in [i % 2, 1 - i % 2]:
			var cover = covers[index]
			var start := Time.get_ticks_usec()
			leave(cover, KEY)
			costs[index] = Time.get_ticks_usec() - start
			detached = detached and not cover.owner_available(KEY) and cover.batches[2].get_ids().is_empty()
		if i == 0:
			trial._wanted[KEY] = true
			trial._advance_scatter()
			check(not trial.owner_available(KEY) and trial.terrain.requests.is_empty(), "no restore during retirement")
		await next_tick()
		for index in [i % 2, 1 - i % 2]:
			var cover = covers[index]
			var start := Time.get_ticks_usec()
			settle(cover, KEY)
			timings[index].append(costs[index] + Time.get_ticks_usec() - start)
			exact = exact and cover.resident.get(KEY, []) == reference and cover.batches[2].get_ids() == grass_ids
	check(detached, "retired owners and grass leave the live scene")
	check(exact, "all species, IDs and transforms match regeneration on every return")
	check(base.terrain.batches == 16 * REPEATS and trial.terrain.batches == 0 and trial.reuse_hits == REPEATS,
		"every valid return avoids 16 terrain requests")
	for samples: Array in timings:
		samples.sort()
	print("REVISIT_COST ", JSON.stringify({"returns": REPEATS, "batches": [base.terrain.batches, trial.terrain.batches],
		"median_us": [median_us(timings[0]), median_us(timings[1])],
		"max_us": [timings[0].back(), timings[1].back()]}))

	var transforms: PackedFloat32Array = reference[2].transforms
	var target := Vector3(transforms[3], transforms[7], transforms[11])
	var original: Dictionary = base.picker.pick(target + Vector3.UP, target - Vector3.UP)
	var restored: Dictionary = trial.picker.pick(target + Vector3.UP, target - Vector3.UP)
	check(original.hit and original == restored, "returned natural plant has the identical interaction proxy")
	if render: await compare_motion(covers, target)

	leave(trial, KEY)
	trial.terrain.published_revision += 1
	# Stale rows must fall back immediately even on the retirement tick.
	trial._wanted[KEY] = true
	trial._advance_scatter()
	check(trial.terrain.requests.size() == 8 and trial._retired_cells.is_empty(), "a stale entry never blocks the first fresh wave")
	trial.terrain.reply()
	settle(trial, KEY)
	check(trial.terrain.batches == 16 and trial.resident[KEY] == reference, "changed terrain forces regeneration")
	var removed_id: int = reference[2].ids[0]
	check(trial.removed.mark(removed_id), "edit a resident just before retirement")
	leave(trial, KEY)
	await next_tick()
	settle(trial, KEY)
	check(trial.terrain.batches == 32 and not trial.resident[KEY][2].ids.has(removed_id), "a stale placement cannot resurrect a removed plant")
	leave(trial, KEY)
	trial._exclusion_changed(AABB(Vector3(976, 0, 976), Vector3.ONE))
	check(trial._retired_cells.is_empty(), "changed exclusions discard retired cells")
	for i in RegularCover.MAX_RETIRED_CELLS + 1:
		var key := KEY + Vector2i(i, 0)
		settle(trial, key)
		leave(trial, key)
	check(trial._retired_cells.size() == RegularCover.MAX_RETIRED_CELLS and not trial._retired_cells.has(KEY), "one-way travel evicts the oldest entry")
	var first := KEY + Vector2i.RIGHT
	var second := first + Vector2i.RIGHT
	trial._wanted[first] = true
	trial._wanted[second] = true
	await next_tick()
	trial._advance_scatter()
	trial._advance_scatter()
	check(trial.owner_available(first) and not trial.owner_available(second), "burst of returns restores one owner per tick")
	await next_tick()
	trial._advance_scatter()
	check(trial.owner_available(second) and trial.reuse_hits == REPEATS + 2, "deferred owner restores on the next tick")
	leave(trial, first)
	trial.shelter_source = func(_key): return PackedVector3Array([Vector3(998, 0, 966)])
	await next_tick()
	var before: int = trial.terrain.batches
	settle(trial, first)
	check(trial.terrain.batches == before + 16, "changed shelter points require new placements")
	leave(trial, first)
	var authored: int = trial.removed.add(0, Transform3D(Basis.IDENTITY, Vector3(998, 20, 966)))
	await next_tick()
	trial._wanted[first] = true
	trial._advance_scatter()
	trial.terrain.reply()
	finish_support(trial, trial.terrain)
	check(authored > 0 and trial.batches[0].get_ids().has(authored), "authored addition during absence goes through support validation")
	leave(trial, first)
	check(not trial._retired_cells.has(first), "owners with authored objects never enter the cache")
	trial.reset()
	check(trial._retired_cells.is_empty() and trial._placement_inputs.is_empty(), "reset clears retained data")
	for cover in covers:
		check(cover.rejected_batches == 0, "no rejected batches")
		var terrain = cover.terrain
		var camera: Camera3D = cover.camera
		cover.free()
		terrain.free()
		if render: camera.get_parent().free()
		else: camera.free()
	print("GROUND_COVER_REUSE ", JSON.stringify({"checks": checks, "failures": failures}))
	quit(1 if failures else 0)
