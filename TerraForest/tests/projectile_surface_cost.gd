# SPDX-License-Identifier: 0BSD
extends "res://tests/projectile_surfaces.gd"
## Same private viewport and placements throughout. Compare the old two
## static marks with each new state after the GPU and shaders have warmed.
func run() -> void:
	combat.glass.shared_cracks=not "--uncached-cracks" in OS.get_cmdline_user_args()
	await super.run()

func capture(label: String) -> void:
	if "--shot-pairs" in OS.get_cmdline_user_args():
		if label=="intact" and DisplayServer.get_name()!="headless": await shot_pairs()
		return
	if label!="frame" or DisplayServer.get_name()=="headless": return
	if "--paired-views" in OS.get_cmdline_user_args():
		await paired_views()
		return
	var original_limit := Engine.max_fps
	Engine.max_fps=0
	var glass = combat.glass
	var saved: PackedByteArray=glass.capture_snapshot()
	var viewport := root.get_viewport_rid()
	combat.holes.clear()
	for i in 180: await RenderingServer.frame_post_draw
	for phase in ["legacy","crack","broken","legacy","broken","crack","legacy"]:
		combat.holes.clear()
		glass.restore_snapshot(PackedByteArray())
		var before := Time.get_ticks_usec()
		match phase:
			"legacy":
				for i in 2: combat.holes.add(Vector3(.4,1.15,.1),Vector3.BACK)
			"crack":
				glass.apply(1,1,Vector2(.4,1.15))
			"broken":
				glass.restore_snapshot(saved)
				combat.holes.add(Vector3(.4,1.15,-1),Vector3.BACK)
		var setup := Time.get_ticks_usec()-before
		var gpu := PackedFloat64Array()
		var submit := PackedFloat64Array()
		for i in 140:
			await RenderingServer.frame_post_draw
			if i<40: continue
			gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(viewport))
			submit.append(RenderingServer.viewport_get_measured_render_time_cpu(viewport))
		gpu.sort()
		submit.sort()
		print("PAIRED_VIEW ",phase," setup_us=",setup," gpu_median_ms=",gpu[50]," gpu_p95_ms=",gpu[94]," submit_median_ms=",submit[50]," draws=",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)," bytes=",OS.get_static_memory_usage()," peak=",OS.get_static_memory_peak_usage())
	combat.holes.clear()
	glass.restore_snapshot(saved)
	Engine.max_fps=original_limit

# Simultaneous controls remove the clock drift of consecutive scenes.
# Swap the reference and candidate between render targets in each pair.
func fixture() -> Dictionary:
	var view := SubViewport.new()
	view.own_world_3d=true
	view.size=Vector2i(1920,1080)
	view.msaa_3d=root.msaa_3d
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var camera := Camera3D.new()
	view.add_child(camera)
	camera.transform=root.get_camera_3d().transform
	var light := DirectionalLight3D.new()
	view.add_child(light)
	light.rotation_degrees=Vector3(-30,25,0)
	var structures := preload("res://addons/structures/structures_world.gd").new()
	view.add_child(structures)
	assert(structures.prepare())
	var batch: Node3D=Windows.register(structures).collection
	place(batch,1,Transform3D.IDENTITY)
	var glazing := preload("res://addons/player_runtime/window_damage.gd").new()
	glazing.attach(batch)
	var holes := preload("res://addons/player_runtime/bullet_holes.gd").new()
	view.add_child(holes)
	var rid := view.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid,true)
	return {"view":view,"rid":rid,"glass":glazing,"holes":holes}

func paired_views() -> void:
	var a := fixture()
	var b := fixture()
	for i in 45: await RenderingServer.frame_post_draw
	for phase in [0,1,2]:
		for swap in [false,true]:
			var control: Dictionary=a if swap else b
			var trial: Dictionary=b if swap else a
			for scene: Dictionary in [a,b]:
				scene.glass.restore_snapshot(PackedByteArray())
				scene.holes.clear()
			for i in phase: control.holes.add(Vector3(.4,1.15,.1),Vector3.BACK)
			if phase: trial.glass.apply(1,phase,Vector2(.4,1.15))
			if phase==2: trial.holes.add(Vector3(.4,1.15,-1),Vector3.BACK)
			var gpu := PackedFloat64Array()
			var cpu := PackedFloat64Array()
			var reference := PackedFloat64Array()
			for i in 116:
				await RenderingServer.frame_post_draw
				if i<20: continue
				var ref := RenderingServer.viewport_get_measured_render_time_gpu(control.rid)
				reference.append(ref)
				gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(trial.rid)-ref)
				cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(trial.rid)-RenderingServer.viewport_get_measured_render_time_cpu(control.rid))
			reference.sort()
			gpu.sort()
			cpu.sort()
			print("PAIRED_TARGET stage=",phase," swap=",swap," control_ms=",reference[48]," gpu_delta_ms=",gpu[48]," p95_delta_ms=",gpu[91]," cpu_delta_ms=",cpu[48])
	a.view.free()
	b.view.free()

# One physical render target avoids a systematic first/second viewport bias.
# Each sample includes the actual sweep, chip damage and feedback on impact.
func shot_pairs() -> void:
	var fps:=Engine.max_fps
	var vsync:=DisplayServer.window_get_vsync_mode()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps=0
	var viewport:=root.get_viewport_rid()
	var durability:RefCounted=game.world_attack.durability
	var eye:=Vector3(.4,1.15,1)
	var cell:=Vector3i(0,1,-2)
	var correct:=true
	for i in 200: await RenderingServer.frame_post_draw
	for cycle in 4:
		for stage: int in [0,1,2,3,4]:
			# The final ray begins beyond the glass. Both arms deliver one
			# ordinary direct hit to the same concrete cell.
			var rounds:=1 if stage>=3 else stage
			var origin:=Vector3(.4,1.15,-.25) if stage==4 else Vector3(.01,1.15,1) if stage==3 else eye
			for enabled: bool in [cycle%2==1,cycle%2==0]:
				combat.holes.clear()
				combat.glass.restore_snapshot(PackedByteArray())
				combat.set_projectile_surfaces(enabled)
				game.world_attack.durability=ClassDB.instantiate("NativeWorldDurability")
				events.clear()
				for i in 12: await RenderingServer.frame_post_draw
				var memory:=OS.get_static_memory_usage()
				var objects:=int(Performance.get_monitor(Performance.OBJECT_COUNT))
				var started:=Time.get_ticks_usec()
				for i in rounds: shoot(origin)
				var usec:=Time.get_ticks_usec()-started
				var growth:=OS.get_static_memory_usage()-memory
				var allocated:=int(Performance.get_monitor(Performance.OBJECT_COUNT))-objects
				var state:int=combat.glass.stage(1)
				var hit:=damage(cell)
				var expected:=stage if enabled and stage<3 else 0
				var backing:=18 if stage==4 else 8 if expected==2 else 0
				correct=correct and state==expected and hit==backing and events.size()==rounds+int(expected==2) and combat.projectiles.is_empty()
				var gpu:=PackedFloat64Array()
				var submit:=PackedFloat64Array()
				var gaps:=PackedInt64Array()
				var previous:=started
				for i in 80:
					await RenderingServer.frame_post_draw
					var now:=Time.get_ticks_usec()
					gaps.append(now-previous)
					previous=now
					gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(viewport))
					submit.append(RenderingServer.viewport_get_measured_render_time_cpu(viewport))
				var warm:=gpu.slice(16)
				warm.sort()
				var cpu:=submit.slice(16)
				cpu.sort()
				print("SHOT_PAIR ",JSON.stringify({"cycle":cycle,"stage":stage,"trial":enabled,"end":Time.get_unix_time_from_system(),"setup_us":usec,"objects":allocated,"bytes":growth,"shots":rounds,"glass":state,"behind":hit,"contacts":events.size(),"gpu":warm[32],"cpu":cpu[32],"draws":Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),"peak":OS.get_static_memory_peak_usage(),"frames_us":gaps,"gpu_ms":gpu,"submit_ms":submit}))
	check(correct,"paired shots finish with the expected contact count and damage")
	await moving_marks(viewport)
	combat.holes.clear()
	combat.glass.restore_snapshot(PackedByteArray())
	combat.set_projectile_surfaces(true)
	game.world_attack.durability=durability
	events.clear()
	DisplayServer.window_set_vsync_mode(vsync)
	Engine.max_fps=fps
	await process_frame

# Stress the moving-body path independently of window rendering. The car
# fixture deliberately uses the same opaque box in both arms. Deliver 32
# contacts in identical order and check every projected mark at the end.
func moving_marks(viewport:RID) -> void:
	var body:=RigidBody3D.new()
	body.freeze=true
	game.add_child(body)
	game.world_vehicle.car=body
	var shell:=MeshInstance3D.new()
	var box:=BoxMesh.new()
	box.size=Vector3(1.6,.9,.4)
	shell.mesh=box
	body.add_child(shell)
	var correct:=true
	for enabled:bool in [false,true,true,false]:
		combat.holes.clear()
		combat.set_projectile_surfaces(enabled)
		events.clear()
		body.position=Vector3(0,1,.4)
		for i in 12:await RenderingServer.frame_post_draw
		var before:=OS.get_static_memory_usage()
		var objects:=int(Performance.get_monitor(Performance.OBJECT_COUNT))
		var start:=Time.get_ticks_usec()
		var points:Array[Vector3]=[]
		for i in 32:
			var local:=Vector3((i%8-3.5)*.18,(floori(i/8.)-1.5)*.18,.2)
			points.append(local)
			combat.impact({"collider":body,"position":body.position+local,"normal":Vector3.BACK},Vector3.FORWARD)
		var setup:=Time.get_ticks_usec()-start
		var growth:=OS.get_static_memory_usage()-before
		var allocated:=int(Performance.get_monitor(Performance.OBJECT_COUNT))-objects
		var times:=PackedFloat64Array()
		var total:=0
		var gaps:=PackedInt64Array()
		var previous:=start
		combat.holes.set_process(false)
		for i in 96:
			body.position.x=sin(i*.1)*.14
			start=Time.get_ticks_usec()
			combat.holes._process(1./60)
			total+=Time.get_ticks_usec()-start
			await RenderingServer.frame_post_draw
			var now:=Time.get_ticks_usec()
			gaps.append(now-previous)
			previous=now
			times.append(RenderingServer.viewport_get_measured_render_time_gpu(viewport))
		var marks:Array=combat.holes.holes
		correct=correct and events.size()==32 and marks.size()==(32 if enabled else 0)
		for i in marks.size():
			correct=correct and marks[i].node.visible and marks[i].node.global_position.distance_to(body.position+points[i])<.005
		var warm:=times.slice(16)
		warm.sort()
		print("MOVING_MARKS ",JSON.stringify({"trial":enabled,"end":Time.get_unix_time_from_system(),"setup_us":setup,"update96_us":total,"objects":allocated,"bytes":growth,"gpu":warm[40],"gpu_ms":times,"frames_us":gaps}))
	check(correct,"all 32 marks follow the moving vehicle without extra contacts")
	body.free()
	game.world_vehicle.car=null
