# SPDX-License-Identifier: 0BSD
# Static authoring stage. Reuse F267, its verified camera and both wrist frames.
extends "res://authoring/ranged_weapons/voran_view.gd"

const FitSurface:=preload("voran_surface.gd")
var fitted:=false

func install() -> bool:
	if fitted:return true
	var gun:=Surface.new()
	gun.capture(prop)
	var pair:=Surface.new()
	var sample:Array[PackedVector3Array]=[]
	var started:=Time.get_ticks_usec()
	var retained:=OS.get_static_memory_usage()
	for i in 2:
		if not FitSurface.install(hands[i],i):
			print("VORAN failed to install ",i)
			return false
	print("VORAN install_us=",Time.get_ticks_usec()-started," retained_bytes=",OS.get_static_memory_usage()-retained)
	for i in 2:
		var a:=hands[i].skin.mesh.surface_get_arrays(0)
		sample.append(Surface.MM*hands[i].transform*a[Mesh.ARRAY_VERTEX])
		var hits:=gun.inspect(sample[i],hands[i],"mounted "+str(i))
		if hits.hits!=0:return false
	var faces:=PackedVector3Array()
	for i in hands[1].guard.index:faces.append(sample[1][i])
	pair.add_faces(faces,"right hand")
	if pair.inspect(sample[0],hands[0],"paired fit").hits!=0:return false
	if not gun.primary_wrap(sample[1],hands[1],false):return false
	if not gun.resting_index(sample[1],hands[1],false):return false
	fitted=true
	print("VORAN SURFACE PASS")
	return true

func fit_mode() -> String:
	for arg in args:
		if arg.begins_with("--fit="):return arg.trim_prefix("--fit=")
	return ""

# Retain the F267 construction guides. In the fitted review and portable
# scene, track the extended index with its actual centreline and sections.
func fitted_index_guides() -> bool:
	var hand=hands[1]
	if not tracks.has("R_Web_Contact"):
		var grid:=read_curves("voran_web_guide.obj")
		if grid.size()!=10:return false
		for key:String in grid:
			if not key.begins_with("R_Web_") or tracks.has(key) or grid[key].size()<3:return false
			var local:PackedVector3Array=grid[key]
			tracks[key]=hand.global_transform*local
		print("VORAN web verified 10 surface guides")
	var vertices:PackedVector3Array=hand.skin.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var points:PackedVector3Array=hand.global_transform*vertices
	var chain:PackedVector3Array=hand.layout.centers(points,0)
	if chain.size()!=34 or not tracks.has("R_Wrap_Index"):return false
	var prior:PackedVector3Array=tracks["R_Wrap_Index"]
	if chain[-1].distance_to(prior[-1])<.00001:return true
	tracks["R_Wrap_Index"]=chain
	for mark in ["PIP","DIP"]:
		var key:String="R_Joint_Index_"+mark
		if not tracks.has(key):return false
		var row:int=hand.layout.landmark(0,.409 if mark=="PIP" else .704)
		var band:=PackedVector3Array()
		for i:int in hand.layout.rings[0][row]:
			band.append(points[i].lerp(chain[row],.06))
		if band.size()!=32:return false
		band.append(band[0])
		tracks[key]=band
	print("VORAN fitted index guides verified 34 centres and two joint sections")
	return true

func measure_fit() -> void:
	var rid:=root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid,true)
	var cpu:=PackedFloat32Array()
	var gpu:=PackedFloat32Array()
	var initial:=0
	for i in 114:
		await process_frame
		await RenderingServer.frame_post_draw
		if i<24:continue
		if i==24:initial=OS.get_static_memory_usage()
		cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(rid))
		gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(rid))
	cpu.sort()
	gpu.sort()
	var kind:=Viewport.RENDER_INFO_TYPE_VISIBLE
	print("FIT cost ",fit_mode()," n=",cpu.size()," cpu_50_95_ms=",Vector2(cpu[45],cpu[85]),
		" gpu_50_95_ms=",Vector2(gpu[45],gpu[85])," draws=",root.get_render_info(kind,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
		" primitives=",root.get_render_info(kind,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME),
		" objects=",root.get_render_info(kind,Viewport.RENDER_INFO_OBJECTS_IN_FRAME),
		" buffer=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_BUFFER_MEM_USED),
		" peak=",OS.get_static_memory_peak_usage()," delta=",OS.get_static_memory_usage()-initial)
	RenderingServer.viewport_set_measure_render_time(rid,false)

func frame_image() -> Image:
	# Sample the same 3D world at double the reference dimensions. The
	# root window on the dedicated test desktop may clamp to 1920 × 1080.
	var capture:=SubViewport.new()
	capture.size=Vector2i(3344,1882)
	capture.world_3d=root.world_3d
	capture.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(capture)
	var lens:=camera.duplicate() as Camera3D
	capture.add_child(lens)
	lens.global_transform=camera.global_transform
	lens.current=true
	for i in 9:
		await process_frame
		await RenderingServer.frame_post_draw
	var im:=capture.get_texture().get_image()
	capture.free()
	im.convert(Image.FORMAT_RGB8)
	return im

func comparison(reference:Image,now:Image,window:Rect2i,size:Vector2i,file:String,budget:int) -> void:
	var panel:=sheet(Vector2i(size.x*2+24,size.y+50))
	for i in 2:
		var x:=8+(size.x+8)*i
		label(panel,x,6,"Reference" if not i else "VORAN    /    Fitted hands",21)
		var src:=reference if not i else now
		tile(panel,src,crop(window,src),Rect2i(Vector2i(x,42),size))
	await save_sheet(panel,file,budget)

func review_light() -> void:
	camera.environment.ambient_light_energy=.41
	for node in stage.get_children():
		if node is DirectionalLight3D:
			node.shadow_opacity=.47
			node.light_energy=1.13 if node.shadow_enabled else .235

func web_detail(reference:Image,now:Image) -> void:
	var control:=""
	for arg:String in args:
		if arg.begins_with("--web-control="):control=arg.trim_prefix("--web-control=")
	var hand=hands[1]
	var skin:MeshInstance3D=hand.skin
	var mesh:=skin.mesh
	var material:=skin.material_override
	if control.is_empty() or not FitSurface.install(hand,1,control):
		valid=false
		return
	var before:=await frame_image()
	skin.mesh=mesh
	skin.material_override=material
	print("VORAN web control restored")
	var board:=sheet(Vector2i(1832,530))
	var knuckle:="--knuckle" in args
	var area:=Rect2i(1086,554,240,192) if knuckle else Rect2i(1054,526,240,192)
	var views:=[reference,before,now]
	for i in 3:
		var x:=8+i*608
		label(board,x,6,["Reference","Previous fit","Rounded knuckle" if knuckle else "Refined web"][i],21)
		tile(board,views[i],crop(area,views[i]),Rect2i(x,42,600,480))
	await save_sheet(board,"voran-knuckle" if knuckle else "voran-web",210 if knuckle else 175)

# Match the first right-side inspection in the same pistol-local frame.
# Work on a private copy of the scene so the saved eye and lights never move.
func right_photo(view:SubViewport,scene:Node3D,profile:bool) -> Image:
	var cam:Camera3D=scene.get_node("FirstPerson")
	var eye:=Vector3(.58,0.,0.) if profile else Vector3(.34,.122,.261)
	var aim:=Vector3(0.,-.023,.010) if profile else Vector3(.019,-.009,.013)
	cam.global_position=aim+eye
	cam.look_at(aim,Vector3.UP)
	cam.near=.008
	cam.far=2.
	cam.keep_aspect=Camera3D.KEEP_HEIGHT
	cam.projection=Camera3D.PROJECTION_ORTHOGONAL if profile else Camera3D.PROJECTION_PERSPECTIVE
	if profile:cam.size=.196
	else:cam.fov=rad_to_deg(2.*atan(.151/(2.*eye.length())))
	var main:DirectionalLight3D=scene.get_node("Key")
	var fill:DirectionalLight3D=scene.get_node("Fill")
	main.global_basis=cam.global_basis*Basis.from_euler(Vector3(-.72,.69,0.))
	fill.global_basis=cam.global_basis*Basis.from_euler(Vector3(-.21,-1.,0.))
	main.light_energy=.94
	fill.light_energy=.28
	main.shadow_opacity=.57
	for i in 12:
		await process_frame
		await RenderingServer.frame_post_draw
	var im:=view.get_texture().get_image()
	im.convert(Image.FORMAT_RGB8)
	im.resize(1792,1008,Image.INTERPOLATE_LANCZOS)
	return im

func right_review() -> void:
	var path:=""
	for arg:String in args:
		if arg.begins_with("--side-photo="):path=arg.trim_prefix("--side-photo=")
	var before:=Image.load_from_file(path)
	if not before or before.get_size()!=Vector2i(1792,1008):
		valid=false
		return
	var view:=SubViewport.new()
	view.size=Vector2i(3584,2016)
	view.own_world_3d=true
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var scene:=preload("voran_bake.gd").new().build(self)
	view.add_child(scene)
	var assembly:Node3D=scene.get_node("VORAN_Assembly")
	var eye:Camera3D=scene.get_node("FirstPerson")
	eye.current=true
	for i in 2:
		var hand:Node3D=assembly.get_node("Primary" if i else "Support")
		if not hand.transform.is_equal_approx(hands[i].transform) or not hand.is_visible_in_tree():
			valid=false
	if not assembly.get_node("Pistol").is_visible_in_tree() or assembly.get_node("Guides").visible:
		valid=false
	var now:=await right_photo(view,scene,true)
	if fit_mode()=="profile":
		for i in 2:
			var im:Image=now if i==0 else await right_photo(view,scene,false)
			var file:="right-profile.jpg" if i==0 else "right-quarter.jpg"
			var bytes:=im.save_jpg_to_buffer(.975)
			if bytes.size()>438*1024:bytes=im.save_jpg_to_buffer(.935)
			var out:=FileAccess.open(output.path_join(file),FileAccess.WRITE)
			if bytes.size()>438*1024 or not out or not out.store_buffer(bytes):valid=false
	view.free()
	var board:=sheet(Vector2i(1880,570))
	var lowered:="--shape-profile" in args
	var straight:=lowered or "--index-profile" in args
	var detail:=Rect2i(556,78,928,520) if straight else Rect2i(286,75,928,520)
	var title:="Straight index" if straight else "Smoothed right profile"
	if lowered:title="Lowered index"
	if ("--dorsum-profile" in args or "--level-profile" in args or "--skin-profile" in args
			or "--rear-profile" in args or "--contact-profile" in args or "--skin-detail-profile" in args):
		detail=Rect2i(357,78,928,520)
		title="Level with index" if "--level-profile" in args else "Revised hand"
		if "--skin-profile" in args:title="Thumb and slide transition"
		if "--rear-profile" in args:title="Rounded web"
		if "--contact-profile" in args:title="Fitted thumb contact"
		if "--skin-detail-profile" in args:title="Thumb and web shading"
	for i in 2:
		var left:=8+936*i
		label(board,left,6,"Previous grip" if i==0 else title,21)
		tile(board,before if i==0 else now,detail,Rect2i(left,42,928,520))
	await save_sheet(board,"right-compare",344)
	if valid:print("VORAN RIGHT PASS. Same wrist transforms and pistol.")

func front() -> void:
	if fit_mode()=="base":
		await measure_fit()
		return
	if fit_mode()!="cost":review_light()
	if not install():
		valid=false
		return
	if fit_mode()=="cost":
		await measure_fit()
		return
	if not fitted_index_guides():
		valid=false
		return
	if fit_mode() in ["profile","side-trial"]:
		await right_review()
		return
	if fit_mode() in ["bake","reopen"]:
		var packed:=preload("voran_bake.gd").new()
		var instance:=packed.reopen(self)
		if not instance:
			valid=false
			return
		stage.hide()
		camera.current=false
		root.add_child(instance)
		camera=instance.get_node("FirstPerson")
		camera.current=true
		var capture:=await frame_image()
		var panel:=sheet(Vector2i(1230,1048))
		label(panel,8,6,"VORAN    /    Reopened Godot scene",20)
		tile(panel,capture,crop(Rect2i(874,442,607,499),capture),Rect2i(8,42,1214,998))
		await save_sheet(panel,"fit-reopened",445)
		return
	var ref:=Image.load_from_file(source)
	if ref==null or ref.get_size()!=Vector2i(PLATE):
		valid=false
		return
	var now:=await frame_image()
	print("VORAN output size ",now.get_size())
	if fit_mode()=="detail":
		await web_detail(ref,now)
		return
	var area:=Rect2i(874,442,607,499)
	await comparison(ref,now,area,Vector2i(850,699),"fit-compare",485)
	if fit_mode()!="compare":return
	await comparison(ref,now,Rect2i(935,548,337,243),Vector2i(842,607),"fit-detail",445)
	await comparison(ref,now,Rect2i(0,0,1672,941),Vector2i(1100,619),"fit-eye",365)
	var board_view:=sheet(Vector2i(1904,454))
	var focus:=Rect2i(981,547,312,202)
	for i in 3:
		var x:=8+i*632
		label(board_view,x,6,["Reference    /    target contours","VORAN    /    same contours","VORAN    /    fitted 3D surface guides"][i],20)
		var im:=ref if i==0 else now
		tile(board_view,im,crop(focus,im),Rect2i(x,42,624,404),true,true,i==2)
	await save_sheet(board_view,"fit-overlay",384)

func angle_sheet(side:int) -> void:
	review_light()
	if not install() or not fitted_index_guides():
		valid=false
		return
	await super.angle_sheet(side)
