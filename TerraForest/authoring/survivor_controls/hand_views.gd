# SPDX-License-Identifier: 0BSD
# Compare the actual grip shader, using a fixed camera and identical key lights.
extends "hand_parity.gd"
var vp:=SubViewport.new()
var camera:=Camera3D.new()
var model:=MeshInstance3D.new()
var originals:=[]
var sheet:=Image.create_empty(1600,12*160,false,Image.FORMAT_RGB8)
const ROWS=["RelaxedL","RelaxedR","PowerGripL","PowerGripR","SlideL","SlideR","Pinch","Fist","Support","Cup","Wide","ThinEdge"]
const LEFT=["RelaxedL","PowerGripL","SlideL","Pinch","LeftPoint","Cradle","Support"]

func _initialize()->void:
	call_deferred("views")

func setup()->void:
	root.add_child(vp)
	vp.size=Vector2i(320,320)
	vp.own_world_3d=true
	vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	vp.add_child(camera)
	vp.add_child(model)
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=.241
	camera.current=true
	var light:=DirectionalLight3D.new()
	camera.add_child(light)
	light.rotation_degrees=Vector3(-42,-36,0)
	light.light_energy=1.35
	var env:=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("202b35")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("d9edf9")
	env.ambient_light_energy=.42
	camera.environment=env
	RenderingServer.viewport_set_measure_render_time(vp.get_viewport_rid(),true)

func orient(k:int,left:bool)->void:
	var s:float=-1. if left else 1.
	var dir:Vector3=[Vector3.BACK,Vector3.FORWARD,Vector3.LEFT*s,Vector3.RIGHT*s,Vector3(0,1,.87).normalized()][k]
	var focus:=Vector3(0,.085,-.012)
	camera.look_at_from_position(focus+dir*.39,focus,Vector3.BACK if k==4 else Vector3.UP)

func sequence(id:int,keys:Array,surfaces:Dictionary)->void:
	var gpu:=0.
	var cpu:=0.
	var draws:=0
	var triangles:=0
	var index:=0
	var sum:=0
	var peak:=0
	var samples:=0
	var changed_views:=0
	var rid:=vp.get_viewport_rid()
	for label in keys:
		var mesh:ArrayMesh=surfaces[label]
		model.mesh=mesh
		var morph:bool=mesh.get_blend_shape_count()>0
		for fraction in ([0.,.5,1.] if morph else [0.]):
			if morph:model.set_blend_shape_value(0,fraction)
			var local:=0
			for i in 5:
				orient(i,label in LEFT)
				for repeat in 2:await RenderingServer.frame_post_draw
				gpu+=RenderingServer.viewport_get_measured_render_time_gpu(rid)
				cpu+=RenderingServer.viewport_get_measured_render_time_cpu(rid)
				draws+=RenderingServer.viewport_get_render_info(rid,RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE,RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
				triangles+=RenderingServer.viewport_get_render_info(rid,RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE,RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)
				var img:=vp.get_texture().get_image()
				img.convert(Image.FORMAT_RGB8)
				img.resize(158,158,Image.INTERPOLATE_LANCZOS)
				if ROWS.has(label) and id in [0,2] and (not morph or fraction==1.):
					sheet.blit_rect(img,Rect2i(0,0,158,158),Vector2i((int(id==2)*5+i)*160,ROWS.find(label)*160))
				var bytes:=img.get_data()
				if id==0:originals.append(bytes)
				else:
					var src:PackedByteArray=originals[index]
					if src!=bytes:
						changed_views+=1
						for j in bytes.size():
							var delta:=absi(bytes[j]-src[j])
							sum+=delta
							local=maxi(local,delta)
					if id==2:originals[index]=bytes
					samples+=bytes.size()
				index+=1
			peak=maxi(peak,local)
			results.store_csv_line(PackedStringArray([id,label,fraction,local]))
	print("COST sample ",id," views ",index," draws ",draws," primitives ",triangles," CPU ms ",cpu," GPU ms ",gpu)
	print("ITEM changed views ",changed_views," peak byte ",peak," mean abs ",float(sum)/maxi(1,samples))
	if id in [1,3]:expect(changed_views==0,"repeatable lighting "+str(id))
	expect(draws>=index and triangles>index,"geometry visible")
	expect(index==originals.size() and index>=270,"angle coverage")

func views()->void:
	var directory:=""
	var args:=OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--check-evidence-dir="):directory=arg.trim_prefix("--check-evidence-dir=")
		if arg.begins_with("--hand-stage="):stage=arg.trim_prefix("--hand-stage=")
		if arg.begins_with("--hand-glb="):source=arg.trim_prefix("--hand-glb=")
	var release:="--lighting" in args and source==STAGED and stage==LIBRARY
	var baseline_only:="--surfaces" in args and source==Bake.Reader.CURRENT and stage.begins_with("res://.build/survivor_hands/")
	var publishing:="--player-pair" in args and source==Bake.Reader.CURRENT and stage=="res://.build/survivor_player/presentation.res"
	if directory.is_empty() or not "--temporary" in args or not (release or baseline_only or publishing) or stage.contains(".."):
		quit(2)
		return
	var library:=load(Body.CURRENT) as MeshLibrary
	for i in library.get_item_list():
		if library.get_item_name(i)=="HandR":body._survivor.HandR=library.get_item_mesh(i)
	setup()
	results=FileAccess.open(directory.path_join("lighting.csv"),FileAccess.WRITE)
	results.store_csv_line(["trial","surface","morph","peak_difference_8bit"])
	var previous:MeshLibrary
	if release:
		previous=reference_library()
		if not previous:
			quit(1)
			return
	for trial in 4:
		var before:=OS.get_static_memory_usage()
		var start:=Time.get_ticks_usec()
		var one:Mesh
		if trial<2 and not release:
			live=Hands.new(body)
			one=live.rest.right
		else:
			loaded=ResourceLoader.load(REFERENCE if trial<2 else stage,"MeshLibrary",ResourceLoader.CACHE_MODE_IGNORE) as MeshLibrary
			if publishing:loaded=loaded.get_meta("hands")
			one=loaded.get_item_mesh(loaded.get_meta("slots")["RelaxedR"])
			one.surface_get_material(0).set_shader_parameter("cloth_or_skin",body.open_right_hand().surface_get_material(0).get_shader_parameter("cloth_or_skin"))
		print("COST initial pair ",trial," us ",Time.get_ticks_usec()-start," retained ",OS.get_static_memory_usage()-before)
		one=null
		loaded=null
		live=null
		body.empty_pose=null
		body.grip_skin=null
	var old:=surfaces(previous) if release else from_runtime()
	var candidate:Dictionary
	if publishing:
		loaded=(load(stage) as MeshLibrary).get_meta("hands")
		candidate=surfaces(loaded)
	else:candidate=from_disk()
	expect(loaded.get_meta("source_sha256")==FileAccess.get_sha256(source),"current GLB")
	var keys:=candidate.keys()
	keys.sort()
	for id in 4:
		var memory:=OS.get_static_memory_usage()
		await sequence(id,keys,candidate if id>=2 else old)
		print("COST memory ",id," retained ",OS.get_static_memory_usage()-memory," peak ",OS.get_static_memory_peak_usage())
	results.close()
	var jpg:=sheet.save_jpg_to_buffer(.94)
	if jpg.size()>1350*1024:jpg=sheet.save_jpg_to_buffer(.72)
	if jpg.size()<1350*1024:
		var f:=FileAccess.open(directory.path_join("sheet.jpg"),FileAccess.WRITE)
		expect(f.store_buffer(jpg),"hand views")
		f.close()
	else:expect(false,"sheet cap")
	body.free()
	print("CONTROL ",checks," checks, ",failures," failures")
	if failures==0:print("CONTROL PASS")
	quit(1 if failures else 0)
