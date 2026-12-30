# SPDX-License-Identifier: 0BSD
extends SceneTree

var output:=""
var task:=""
var stage:Node3D
var player:AnimationPlayer
var valid:=true
var rig
var model:String

func _initialize()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--take="):task=arg.trim_prefix("--take=")
		if arg.begins_with("--check-evidence-dir="):output=arg.trim_prefix("--check-evidence-dir=")
	call_deferred("review")

func review()->void:
	if output.is_empty() or not "--temporary" in OS.get_cmdline_user_args():
		quit(1)
		return
	model=task.get_slice("-",0)
	var mode:=task.get_slice("-",1)
	var path:="res://authoring/ranged_weapons/"+("KORVEN_K20_Iron.scn" if model=="korven" else "VORAN_Motion.scn")
	var before:=OS.get_static_memory_usage()
	var start:=Time.get_ticks_usec()
	if mode=="play":path="res://authoring/ranged_weapons/"+model.to_upper()+"_Reload.tscn"
	stage=load(path).instantiate()
	player=stage.get_node("AnimationPlayer")
	var firing:=player.autoplay
	player.autoplay=""
	if mode!="play":player.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	root.add_child(stage)
	if mode=="play":
		rig=stage.get("take")
		if not rig or not player.is_playing():
			quit(1)
			return
	elif mode=="rest":
		var clip:=player.get_animation(firing)
		for i in clip.get_track_count():
			if clip.track_get_type(i)==Animation.TYPE_AUDIO:clip.track_set_enabled(i,false)
		player.play(firing)
	else:
		var script:=load("res://authoring/ranged_weapons/reload_action.gd") as Script
		if not script or not script.can_instantiate():
			quit(1)
			return
		rig=script.new()
		if not rig.build(stage,model=="korven",mode!="play"):
			quit(1)
			return
	print("RELOAD setup_us=",Time.get_ticks_usec()-start," retained=",OS.get_static_memory_usage()-before)
	match mode:
		"trial":
			sample()
			await overview()
		"angles":
			var script:=load("res://authoring/ranged_weapons/reload_angles.gd") as Script
			if script and script.can_instantiate():valid=await script.new().compare(self,rig,output)
			else:valid=false
		"play":await playback()
		"rest","profile":await measure()
		"film":await record()
		_:valid=false
	player.stop()
	stage.free()
	for k in 8:await process_frame
	if valid:print("RELOAD PASS ",task)
	quit(0 if valid else 1)

func matrix(f:FileAccess,t:Transform3D)->void:
	for v in [t.basis.x,t.basis.y,t.basis.z,t.origin]:
		f.store_buffer(PackedFloat32Array([v.x,v.y,v.z]).to_byte_array())

func sample()->void:
	var f:=FileAccess.open(output.path_join("poses.bin"),FileAccess.WRITE)
	var original:Transform3D=rig.left.transform
	# Capture both bind meshes and uploaded stencils from the same
	# PackedScene as the replay. Deflate the arrays in memory.
	for wrist in [rig.left,rig.right]:
		matrix(f,wrist.transform)
		var skin:MeshInstance3D=wrist.get_node("Skin")
		var data:=skin.mesh.surface_get_arrays(0)
		for key in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_INDEX,Mesh.ARRAY_BONES,Mesh.ARRAY_WEIGHTS]:
			var raw:PackedByteArray=data[key].to_byte_array()
			var stream:=raw.compress(FileAccess.COMPRESSION_DEFLATE)
			f.store_32(stream.size())
			f.store_buffer(stream)
	for n in 241:
		player.seek(n/60.,true)
		var inverse:Transform3D=rig.base.global_transform.affine_inverse()
		matrix(f,rig.left.transform)
		for wrist in [rig.left,rig.right]:
			var skin:MeshInstance3D=wrist.get_node("Skin")
			var sk:=skin.get_node(skin.skeleton) as Skeleton3D
			sk.force_update_all_bone_transforms()
			for i in range(1,17 if wrist==rig.left else 2):
				matrix(f,sk.get_bone_global_pose(i)*skin.skin.get_bind_pose(i))
		for node in [rig.old,rig.fresh]:
			matrix(f,inverse*node.global_transform*rig.socket.affine_inverse())
			f.store_float(1. if node.visible else 0.)
		if n==0 or n==240:
			valid=valid and original.is_equal_approx(rig.left.transform) and rig.base.transform.is_equal_approx(Transform3D.IDENTITY)
	f.close()
	print("RELOAD samples=241 closed=",valid)

func step(n:int)->void:
	player.seek(n/60.,true)
	await process_frame
	await RenderingServer.frame_post_draw

func overview()->void:
	var frames:=[0,43,54,60,74,95,108,116,124,133,150,166,178,188,198,219]
	var canvas:=Image.create(4*484,4*274,false,Image.FORMAT_RGB8)
	canvas.fill(Color("12202e"))
	await step(0)
	for i in frames.size():
		await step(frames[i])
		var im:=root.get_texture().get_image()
		im.convert(Image.FORMAT_RGB8)
		im.resize(480,270,Image.INTERPOLATE_LANCZOS)
		canvas.blit_rect(im,Rect2i(0,0,480,270),Vector2i(i%4*484,(i/4)*274))
	var f:=FileAccess.open(output.path_join("sequence.jpg"),FileAccess.WRITE)
	var bytes:=canvas.save_jpg_to_buffer(.94)
	valid=valid and bytes.size()<1024*1024 and f.store_buffer(bytes)
	f.close()

func playback()->void:
	player.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
	var elapsed:=0.
	var voice:=-200.
	var swap:=false
	var first:=false
	var last:=0.
	while elapsed<7.:
		await process_frame
		elapsed+=stage.get_process_delta_time()
		var t:=player.current_animation_position
		if t<last-1.:break
		if t<.7 and rig.old.visible:first=true
		if t>2.3 and not rig.old.visible and rig.fresh.visible:swap=true
		last=t
		voice=maxf(voice,AudioServer.get_bus_peak_volume_left_db(0,0))
	print("RELOAD actual playback first=",first," swap=",swap," peak_db=",voice," time=",elapsed)
	valid=first and swap and voice> -50. and elapsed<6. and rig.old.visible and not rig.fresh.visible

func record()->void:
	var script:=ProjectSettings.globalize_path("res://authoring/ranged_weapons/reload_movie.py")
	var pipe:=OS.execute_with_pipe("py.exe",PackedStringArray(["-3","-B",script,output,model]))
	var film:FileAccess=pipe.get("stdio")
	if not film:
		valid=false
		return
	await step(0)
	for n in 240:
		await step(n)
		var img:Image=root.get_texture().get_image()
		img.convert(Image.FORMAT_RGB8)
		var bytes:=img.save_jpg_to_buffer(.97)
		film.store_32(bytes.size())
		if bytes.size()>800*1024 or not film.store_buffer(bytes):
			valid=false
			film.close()
			return
	var size:=film.get_32()
	film.close()
	valid=size>8192
	print("RELOAD frames=240 encoded=",size)

func measure() -> void:
	var rid:=root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid,true)
	var cpu:=PackedFloat64Array()
	var gpu:=PackedFloat64Array()
	var memory:=0
	var count:=0
	var work:=0
	var totals:=Vector3i.ZERO
	for i in range(-24,240):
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
	print("METRIC frames=240 seek_us=",work," cpu=",Vector2(cpu[120],cpu[227])," gpu=",Vector2(gpu[120],gpu[227]),
		" totals=",totals," object_delta=",Performance.get_monitor(Performance.OBJECT_COUNT)-count,
		" memory_delta=",OS.get_static_memory_usage()-memory," peak=",OS.get_static_memory_peak_usage(),
		" buffer=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_BUFFER_MEM_USED))
	valid=totals.x>0 and cpu[120]>0 and gpu[120]>0
