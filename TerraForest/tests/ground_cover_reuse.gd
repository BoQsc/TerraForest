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

# Exercise the published Bracken layout against a repeatable level surface.
# Each request crosses the real Places sampling and mask boundaries.
class ClearPlot extends Node3D:
	signal vegetation_changed(bounds)
	func overlap_mask(poses:Array,_box:AABB)->PackedByteArray:
		return placement_mask(poses)
	func placement_mask(poses:Array,_radius:=0.)->PackedByteArray:
		var flags:=PackedByteArray()
		flags.resize(poses.size())
		return flags

class ClearRoad extends RefCounted:
	signal plan_changed(revision)
	func placement_mask(poses:Array,_radius:float)->PackedByteArray:
		var flags:=PackedByteArray()
		flags.resize(poses.size())
		return flags

func plant_cycle(garden, hole:=Vector3.INF,drop:=INF)->void:
	var terrain=garden.terrain
	for step in 80:
		garden._process(0.)
		if garden.ready_for_view:return
		if terrain.density_requests.is_empty():continue
		var request:Dictionary=terrain.density_requests.pop_front()
		var values:=PackedFloat32Array()
		for p:Vector3 in request.points:
			values.append(minf(8.,p.y+drop) if p.x==hole.x and p.z==hole.z else p.y)
		terrain.density_batch_ready.emit({"token":request.token,"status":"ok","epoch":terrain.epoch,
				"revision":terrain.density_revision,"worker_us":0,"values":values})
	check(false,"planting finished within the sampling budget")

func plot_fixture(camera:Camera3D):
	var cover:=RegularCover.new()
	cover.retain_plant_tiers=true
	make_cover(cover,camera)
	var masks:=ClearPlot.new()
	cover.add_child(masks)
	cover.structures=masks
	cover.water=masks
	cover.road_regions=ClearRoad.new()
	var garden:=preload("res://addons/addon_places/next/bracken_house/landscape.gd").new()
	cover.add_child(garden)
	garden.frame=Transform3D.IDENTITY
	garden.bounds=garden.plot
	garden.finish=Shader.new()
	garden.places=garden.configure_roots()
	camera.position=Vector3(0,1.7,6)
	camera.look_at(Vector3(6,1,24))
	cover._lod_metric=704.
	for mat:ShaderMaterial in cover.foliage_materials:
		mat.set_shader_parameter("near_lod_metric",cover._lod_metric)
		mat.set_shader_parameter("wind_strength",0.)
		mat.set_shader_parameter("cover_eye",camera.position)
	cover.set_process(true)
	plant_cycle(garden)
	return garden

func check_plot(render:bool)->void:
	var camera:=make_camera(render)
	var garden=plot_fixture(camera)
	var cover=garden.cover
	var total:int=garden.placed
	var original:Dictionary=garden.contacts.batches()
	var bushes:PackedFloat32Array=original[8]
	var root_point:=Vector3(bushes[3],0,bushes[11])
	var edit:=AABB(root_point-Vector3.ONE,Vector3.ONE*2)
	check(total==garden.places.size() and total>1000,"published Bracken density is intact")
	var old:Array=garden.get_children()
	var timings:=[]
	var gaps:=0
	var requests:=0
	for i in 12:
		var start:=Time.get_ticks_usec()
		garden._refresh(edit)
		if not garden.get_children().any(func(node):return node.visible):gaps+=1
		camera.position.x+=1.1 if i%2==0 else -1.1
		plant_cycle(garden)
		requests+=garden.checks
		timings.append(Time.get_ticks_usec()-start)
	timings.sort()
	print("PLANT_REFRESH roots=",total," gaps=",gaps," requests=",requests," median_us=",median_us(timings),
			" peak_bytes=",OS.get_static_memory_peak_usage())
	check(gaps==0 and garden.get_children()==old and garden.contacts.batches()==original,
			"repeated terrain strikes keep unchanged plants resident")
	var hazel:MultiMeshInstance3D
	for patch:MultiMeshInstance3D in garden.get_children():
		if patch.visible and patch.multimesh.mesh==cover.preview_meshes[8]:hazel=patch
	check(hazel!=null and hazel.lod_bias>1.0,"tall woodland keeps its detail beyond the small bush cutoff")
	cover.set_process(false)
	garden.set_process(false)
	if render:
		# Compare the same wind phase, including the animated fern proxies.
		var control:=make_camera(true)
		var reference=plot_fixture(control)
		reference.cover.set_process(false)
		reference.set_process(false)
		# Replay the same camera history. The native tier lists swap-remove
		# passing roots, so different walks can have different draw orders.
		for i in 12:
			control.position.x+=1.1 if i%2==0 else -1.1
			reference._process(0.)
		var view:=camera.get_viewport()
		view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
		control.get_viewport().render_target_update_mode=SubViewport.UPDATE_ALWAYS
		var rid:=view.get_viewport_rid()
		RenderingServer.viewport_set_measure_render_time(rid,true)
		for i in 4:await RenderingServer.frame_post_draw
		garden._refresh(edit)
		garden.set_process(false)
		var matches:=0
		var gpu:=[]
		for i in 16:
			camera.position.z=6.+i*.65
			control.transform=camera.transform
			for plot in [garden,reference]:
				for mat:ShaderMaterial in plot.cover.foliage_materials:mat.set_shader_parameter("cover_eye",camera.position)
				plot._process(0.)
			await RenderingServer.frame_post_draw
			gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(rid))
			var pixels:=view.get_texture().get_image().get_data()
			if not pixels.is_empty() and pixels==control.get_viewport().get_texture().get_image().get_data():matches+=1
		gpu.sort()
		print("PLANT_MOTION matches=",matches," median_gpu_ms=",median_us(gpu))
		check(matches==16,"moving woodland matches the unedited view throughout delayed terrain sampling")
		reference.cover.terrain.free()
		control.get_parent().free()
	cover.set_process(true)
	garden._refresh(edit)
	cover.terrain.pending_edit=true
	garden._process(0.)
	cover.terrain.pending_edit=false
	garden._process(0.)
	garden._refresh(edit)
	plant_cycle(garden,root_point)
	check(garden.placed==total-1 and garden.contacts.batches()[8].size()==bushes.size()-12,
			"overlapping edits retire only the unsupported root")
	var lawn:=Vector3.INF
	for p:Vector3 in garden.places:
		if absf(p.x)<9. and p.z>7. and p.z<9.:
			lawn=p
			break
	garden._refresh(edit)
	plant_cycle(garden,lawn,.6)
	check(lawn.is_finite() and garden.placed==total-1,"a shallow lawn cut cannot transplant roots into the pit")
	garden._refresh(edit)
	plant_cycle(garden,root_point,.6)
	check(garden.placed==total,"woodland beyond the graded bank follows a natural slope")
	garden._refresh(edit)
	plant_cycle(garden)
	check(garden.contacts.batches()==original,"restoring support preserves all planting transforms")
	garden.finish=null
	garden._reset()
	check(not garden.get_children().any(func(node):return node.visible),"reload retires the previous woodland")
	cover.terrain.free()
	cover.free()
	if render:camera.get_parent().free()
	else:camera.free()

func run() -> void:
	GDExtensionManager.load_extension("res://addons/world_runtime/world_runtime.gdextension")
	var render := DisplayServer.get_name() != "headless"
	await check_plot(render)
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
