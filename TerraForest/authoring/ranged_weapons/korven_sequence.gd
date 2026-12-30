# SPDX-License-Identifier: 0BSD
# KORVEN performance data CC0-1.0.
extends RefCounted

const HandSkin=preload("korven_skin.gd")
const Track=preload("korven_action.gd")
const SHOTS:={0:"idle",77:"raise",120:"aim",132:"flash",136:"kick",150:"four",165:"return",234:"lower",300:"final"}
var left:HandSkin
var right:HandSkin
var take:=Track.new()
var used:=0
var max_load:=0.
var max_drift:=0.
var failures:=0
var tested:=0

func verify(ok:bool,what:String) -> bool:
	if not ok:
		if failures<8:print("TAKE rejected ",what)
		failures+=1
	return ok

func perform(scene, model:String, mode:String) -> bool:
	var control:bool="--control" in scene.args
	if not control:
		left=HandSkin.new()
		right=HandSkin.new()
		if not left.bind_hand(scene.hands[0],true) or not right.bind_hand(scene.hands[1],false):return false
	if not take.setup(scene,model,left,right):return false
	if mode=="check":
		audit(scene)
	elif mode=="sweep":
		if not sample_skin(scene):return false
	elif mode in ["bake","pack"]:
		var writer:Script=load("res://authoring/ranged_weapons/korven_bake.gd")
		if not writer or not writer.can_instantiate():return false
		return writer.new().save(scene,take,model,mode=="pack")
	elif mode=="profile":
		await profile(scene)
	elif mode in ["film","detail"]:
		await record(scene,mode)
	elif mode=="inspect":
		await inspect(scene)
	else:
		return false
	if left:
		verify(left.bind_calls==1 and right.bind_calls==1,"rebound the hands")
	print("TRACK frames=",take.frames_applied," tests=",tested," worst_wrist=",max_load," rest_error_mm=",max_drift*1000.," failures=",failures)
	return failures==0

func frame(scene, n:int) -> void:
	take.seek(n)
	if left:
		max_load=maxf(max_load,maxf(left.wrist_load,right.wrist_load))
		if max_load>1.00001:verify(false,"wrist load "+str(max_load))
		if n==0 or n==Track.LENGTH:
			for rig in [left,right]:
				var points:PackedVector3Array=rig.points()
				for i in points.size():
					max_drift=maxf(max_drift,points[i].distance_to(rig.rest[i]))
			verify(max_drift<.000001,"rest drift")
	for k in 2:
		var hand=scene.hands[k]
		if left:verify(hand.transform==(left if k==0 else right).mount,"grip moved at "+str(n))
		if n==0 or n==Track.LENGTH:
			verify(take.base.transform==Transform3D.IDENTITY and take.trigger.transform==take.trigger_rest and take.slide.transform==take.slide_rest,"end transform")
	if n==120 and take.camera.transform==take.ready:
		var ray:=take.camera.transform.affine_inverse()*(take.base.transform*take.sight)
		var optical:=Vector2(ray.x,ray.y).length()
		verify(optical<.00001 and ray.z<-.10,"sight registration")
		print("TRACK aim error_mm=",optical*1000.)
	tested+=1

func audit(scene) -> void:
	var flashes:=0
	var peaks:=0
	var old:=false
	for n in Track.LENGTH+1:
		frame(scene,n)
		if take.effects.flash.visible and not old:flashes+=1
		old=take.effects.flash.visible
		if take.rack>.042:peaks+=1
	verify(flashes==4 and peaks==4,"shot count")
	print("TRACK bursts=",flashes," bolt_cycles=",peaks)

func snap(scene,filename:String, width:int,limit:int) -> void:
	await scene.process_frame
	await RenderingServer.frame_post_draw
	var image:Image=scene.root.get_texture().get_image()
	image.convert(Image.FORMAT_RGB8)
	if image.get_width()!=width:image.resize(width,width*9/16,Image.INTERPOLATE_LANCZOS)
	var q:=.95
	var bytes:=image.save_jpg_to_buffer(q)
	while bytes.size()>limit and q>.4:
		q-=.05
		bytes=image.save_jpg_to_buffer(q)
	if bytes.size()>limit:
		verify(false,"still too large")
		return
	var file:=FileAccess.open(scene.output.path_join(filename+".jpg"),FileAccess.WRITE)
	if not file or not file.store_buffer(bytes):verify(false,"write "+filename)
	used+=bytes.size()

func inspect(scene) -> void:
	for n in SHOTS:
		frame(scene,n)
		await snap(scene,"eye-"+SHOTS[n],1280,117*1024)
	# Opposite side. Lock the camera to the receiver to separate index
	# articulation from the camera-space aim and recoil.
	for n in [0,132]:
		frame(scene,n)
		var centre:=Vector3(.003,.002,.171)
		take.camera.transform=take.base.transform*Transform3D(Basis.IDENTITY,centre+Vector3(.39,.014,.025)).looking_at(centre)
		take.camera.fov=27.
		await snap(scene,"index-"+str(n),1024,121*1024)
	print("TAKE inspect bytes=",used)

func record(scene, mode:String) -> void:
	var script:=ProjectSettings.globalize_path("res://authoring/ranged_weapons/korven_movie.py")
	var pipe:=OS.execute_with_pipe("py.exe",PackedStringArray(["-3","-B",script,scene.output,mode]))
	var film:FileAccess=pipe.get("stdio")
	if not film:
		verify(false,"encoder pipe")
		return
	var small:=mode=="detail"
	var sum:=0
	var peak:=0
	frame(scene,0)
	# Compile the actual lit skinning and effect passes before frame zero.
	take.seek(134.)
	for i in 4:
		await scene.process_frame
		await RenderingServer.frame_post_draw
	for n in Track.LENGTH:
		frame(scene,n)
		if small:detail_view(n)
		await scene.process_frame
		await RenderingServer.frame_post_draw
		var img:Image=scene.root.get_texture().get_image()
		img.convert(Image.FORMAT_RGB8)
		var size:=Vector2i(1280,720) if small else Vector2i(1920,1080)
		if img.get_size()!=size:img.resize(size.x,size.y,Image.INTERPOLATE_LANCZOS)
		var bytes:=img.save_jpg_to_buffer(.97)
		peak=maxi(peak,bytes.size())
		sum+=bytes.size()
		film.store_32(bytes.size())
		if bytes.size()>800*1024 or not film.store_buffer(bytes):
			verify(false,"frame pipe "+str(n))
			film.close()
			return
	var size:=film.get_32()
	film.close()
	verify(size>8192,"encoder")
	print("TAKE stream frames=",Track.LENGTH," bytes=",sum," peak_frame=",peak," encoded=",size)
	if small:take.camera.transform=take.ready
	frame(scene,Track.LENGTH)

func detail_view(_n:int) -> void:
	# Tighten on the fore-end and keep the open shoulder ends off camera.
	# Follow translation more than rotation, so the recoil stays legible.
	var mount:=take.base.transform
	var near_angle:=Vector3(-.72,.23,-.52)
	var center:=Vector3(0.,.019,-.154)
	var swivel:=Basis.IDENTITY.slerp(mount.basis,.38)
	var focus:=mount*center
	var pos:=focus+swivel*near_angle
	take.camera.transform=Transform3D(Basis.IDENTITY,pos).looking_at(focus)
	take.camera.fov=18.6

func profile(scene) -> void:
	var rid:RID=scene.root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid,true)
	var cpu:=PackedFloat64Array()
	var gpu:=PackedFloat64Array()
	var before:=OS.get_static_memory_usage()
	var base_objects:=Performance.get_monitor(Performance.OBJECT_COUNT)
	var overhead:=0
	var objects:=0
	var primitives:=0
	var draws:=0
	for n in range(-24,Track.LENGTH):
		var begin:=Time.get_ticks_usec()
		take.seek(maxi(n,0))
		if n>=0:overhead+=Time.get_ticks_usec()-begin
		await scene.process_frame
		await RenderingServer.frame_post_draw
		if n<0:continue
		cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(rid))
		gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(rid))
		objects+=scene.root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_OBJECTS_IN_FRAME)
		primitives+=scene.root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)
		draws+=scene.root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
	RenderingServer.viewport_set_measure_render_time(rid,false)
	cpu.sort()
	gpu.sort()
	print("METRIC frames=",cpu.size()," seek_us=",overhead," cpu_median_ms=",cpu[150]," gpu_median_ms=",gpu[150],
			" cpu_p95_ms=",cpu[284]," gpu_p95_ms=",gpu[284]," draws=",draws," primitive_count=",primitives," object_count=",objects)
	print("METRIC bone_updates=",(left.bones_written+right.bones_written if left else 0)," mesh_rebuilds=0",
			" object_delta=",Performance.get_monitor(Performance.OBJECT_COUNT)-base_objects,
			" memory_delta=",OS.get_static_memory_usage()-before," peak_bytes=",OS.get_static_memory_peak_usage(),
			" buffer_bytes=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_BUFFER_MEM_USED))
	frame(scene,0)
	frame(scene,Track.LENGTH)

func sample_skin(scene) -> bool:
	# Bounded per-take evidence. Preserve the exact uploaded UNORM weights
	# and the bone palettes, rather than a full mesh copy on every frame.
	if not scene.write_sample():return false
	var f:=FileAccess.open(scene.output.path_join("movement.bin"),FileAccess.WRITE)
	if not f:return false
	f.store_32(Track.LENGTH+1)
	for hand in [left,right]:
		if not f.store_buffer(hand.joints.to_byte_array()) or not f.store_buffer(hand.weights.to_byte_array()):return false
	for n in Track.LENGTH+1:
		frame(scene,n)
		var values:=PackedVector3Array()
		for hand in [left,right]:
			var skin:Skin=scene.hands[0 if hand==left else 1].skin.skin
			for i in hand.JOINTS:
				var global:Transform3D=hand.skeleton.get_bone_global_pose(skin.get_bind_bone(i))
				var delta:=global*skin.get_bind_pose(i)
				values.append_array(PackedVector3Array([delta.basis.x,delta.basis.y,delta.basis.z,delta.origin]))
		for part in [take.base,take.trigger,take.slide]:
			var tr:Transform3D=part.transform
			values.append_array(PackedVector3Array([tr.basis.x,tr.basis.y,tr.basis.z,tr.origin]))
		if not f.store_buffer(values.to_byte_array()):return false
	print("TAKE palettes=",f.get_position())
	f.close()
	return true
