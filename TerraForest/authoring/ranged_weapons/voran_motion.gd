# SPDX-License-Identifier: 0BSD
# Protected authoring entry point. Render the saved animation itself.
extends SceneTree

const DIR:="res://authoring/ranged_weapons/"
var mode:=""
var output:=""
var stage:Node3D
var player:AnimationPlayer
var valid:=true

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--take="):mode=arg.trim_prefix("--take=")
		if arg.begins_with("--check-evidence-dir="):output=arg.trim_prefix("--check-evidence-dir=")
	call_deferred("review")

func review() -> void:
	if output.is_empty() or not "--temporary" in OS.get_cmdline_user_args():
		quit(1)
		return
	var start:=Time.get_ticks_usec()
	var memory:=OS.get_static_memory_usage()
	var source:=mode in ["rest","bake"]
	var file:=DIR+("VORAN_Fitted.scn" if source else "VORAN_Motion.scn")
	var bundle:=ResourceLoader.load(file,"PackedScene",ResourceLoader.CACHE_MODE_IGNORE_DEEP) as PackedScene
	stage=bundle.instantiate()
	player=stage.get_node_or_null("AnimationPlayer")
	if player and mode!="play":player.autoplay=""
	root.add_child(stage)
	print("VORAN install_us=",Time.get_ticks_usec()-start," retained=",OS.get_static_memory_usage()-memory)
	if mode=="play":
		await auto_review()
	elif mode=="rest":
		var base:=stage.get_node("VORAN_Assembly")
		for name in ["Trigger","Body","Slide","Bridge","RearSight","Muzzle"]:
			var n:=base.find_child(name,true,false) as Node3D
			if n:print("VORAN ",base.get_path_to(n)," ",n.global_transform)
		print("VORAN lens ",stage.get_node("FirstPerson").transform)
		await measure()
	else:
		var script:=load(DIR+"voran_action.gd") as Script
		if not script or not script.can_instantiate():
			quit(1)
			return
		var action=script.new()
		if source:
			valid=action.build(self,stage,output)
		else:
			valid=action.setup_replay(stage,player)
			if valid:
				if mode=="profile":await measure()
				elif mode=="sweep":valid=action.verify(self,stage) and action.sweep(output)
				elif mode=="check":valid=action.verify(self,stage)
				else:valid=await action.render(self,mode,output)
	if valid:print("VORAN PASS ",mode)
	quit(0 if valid else 1)

func measure() -> void:
	var rid:=root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid,true)
	var cpu:=PackedFloat64Array()
	var gpu:=PackedFloat64Array()
	var memory:=0
	var count:=0
	var work:=0
	var totals:=Vector3i.ZERO
	for i in range(-24,300):
		if i==0:
			memory=OS.get_static_memory_usage()
			count=Performance.get_monitor(Performance.OBJECT_COUNT)
		var start:=Time.get_ticks_usec()
		if player:player.seek(maxi(i,0)/60.,true)
		if i>=0:work+=Time.get_ticks_usec()-start
		await process_frame
		await RenderingServer.frame_post_draw
		if i<0:continue
		cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(rid))
		gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(rid))
		totals.x+=root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
		totals.y+=root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)
		totals.z+=root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_OBJECTS_IN_FRAME)
	cpu.sort()
	gpu.sort()
	print("METRIC frames=300 seek_us=",work," cpu=",Vector2(cpu[150],cpu[284])," gpu=",Vector2(gpu[150],gpu[284]),
		" totals=",totals," object_delta=",Performance.get_monitor(Performance.OBJECT_COUNT)-count,
		" memory_delta=",OS.get_static_memory_usage()-memory," peak=",OS.get_static_memory_peak_usage(),
		" buffer=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_BUFFER_MEM_USED))
	valid=totals.x>0 and cpu[150]>0 and gpu[150]>0

func auto_review() -> void:
	var sound:AudioStreamPlayer=stage.get_node("Sidearm")
	var muzzle:Node3D=stage.get_node("MuzzleFlash")
	var seen:=[false,false,false]
	var samples:=0
	var loops:=0
	var heard:=false
	var previous:=0.
	var max_volume:=-200.
	var fired:=false
	var first_voice:=-1.
	var started:=Time.get_ticks_msec()
	var assembly:Node3D=stage.get_node("VORAN_Assembly")
	var cam:Camera3D=stage.get_node("FirstPerson")
	var rig:Skeleton3D=assembly.get_node("Primary/PrimaryRig")
	var full_curl:=0.
	var nearest:=1000.
	var angle_at_seam:=1000.
	while Time.get_ticks_msec()-started<18000:
		await process_frame
		if not player.is_playing() or player.current_animation!="VORAN_Idle_Aim_Fire_Recovery":
			valid=false
			break
		var t:=player.current_animation_position
		if t<previous-1.:
			loops+=1
			nearest=assembly.position.length()*1000.
			angle_at_seam=rig.get_bone_pose_rotation(2).get_angle()
			break
		if sound.playing:
			if not heard:first_voice=t
			heard=true
		max_volume=maxf(max_volume,AudioServer.get_bus_peak_volume_left_db(0,0))
		if muzzle.visible:fired=true
		for i in 3:
			if stage.get_node("Brass"+str(i)).visible:seen[i]=true
		full_curl=maxf(full_curl,rig.get_bone_pose_rotation(2).get_angle())
		previous=t
		samples+=1
	print("VORAN autoplay loop samples=",samples," loops=",loops," camera=",cam.current," fired=",fired," cases=",seen," first_voice=",first_voice," peak_db=",max_volume," curl_rad=",full_curl," seam_mm=",nearest," seam_rad=",angle_at_seam)
	if not cam.current or loops!=1 or not fired or seen.has(false):valid=false
	if first_voice<2.0 or first_voice>2.16 or max_volume< -50.:valid=false
	if nearest>.05 or angle_at_seam>.001 or full_curl<.01:valid=false
	player.stop()
	stage.free()
	for k in 8:await process_frame
