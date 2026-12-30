# SPDX-License-Identifier: 0BSD
# Explicit attended authoring or protected checks via ranged_weapons/check.py.
extends SceneTree
const Session=preload("pose_session.gd")
const C=preload("hand_controls.gd")
const Stage=preload("pose_stage.gd")
const PanelUI=preload("pose_panel.gd")
var pair:=Session.new()
var world:Stage
var ui:PanelUI
var folder:=""

func _initialize()->void:
	call_deferred("run")

func run()->void:
	var args:=OS.get_cmdline_user_args()
	var attended:="--edit-hands" in args
	var overview:="--overview" in args
	for arg in args:
		if arg.begins_with("--check-evidence-dir="):folder=arg.trim_prefix("--check-evidence-dir=")
	if not attended and ("--temporary" not in args or folder.is_empty() or ("--joints" not in args and "--skeleton" not in args and not overview)):
		quit(2)
		return
	root.add_child(pair)
	if not pair.setup():
		print("RIG setup ",pair.reason)
		quit(1)
		return
	if not attended and not preload("pose_checks.gd").new().check(pair):
		quit(1)
		return
	if attended or "--skeleton" in args or overview:
		root.content_scale_size=Vector2i(1280,720)
		root.content_scale_mode=Window.CONTENT_SCALE_MODE_VIEWPORT
		root.content_scale_aspect=Window.CONTENT_SCALE_ASPECT_KEEP
		world=Stage.new()
		root.add_child(world)
		world.setup(pair)
		ui=PanelUI.new()
		root.add_child(ui)
		ui.setup(world,attended)
		root.size_changed.connect(rescale)
		rescale()
		if attended:return
		var success:=await shared_view() if overview else await proof()
		if not success:
			print("RIG render or UI failed ",pair.reason)
			quit(1)
			return
	print("RANGED PASS")
	quit()

func rescale()->void:
	ui.scale=root.get_visible_rect().size/Vector2(1280,720)

func picture()->Image:
	await process_frame
	await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	image.convert(Image.FORMAT_RGB8)
	if image.get_size()!=Vector2i(1280,720):image.resize(1280,720,Image.INTERPOLATE_LANCZOS)
	return image

func save(img:Image,title:String,kib:int)->bool:
	var quality:=.925
	var data:=img.save_jpg_to_buffer(quality)
	while data.size()>kib*1024 and quality>.3:
		quality-=.05
		data=img.save_jpg_to_buffer(quality)
	if data.size()>kib*1024:return false
	var f:=FileAccess.open(folder.path_join(title+".jpg"),FileAccess.WRITE)
	return f!=null and f.store_buffer(data)

# A single camera for both hands keeps the bar continuous. Compare the
# palm and knuckle sides without changing the pose between captures.
func shared_view()->bool:
	ui.hide()
	var sheet:=Image.create_empty(1080,886,false,Image.FORMAT_RGB8)
	sheet.fill(Color("111a24"))
	for i in 2:
		var axis:=Vector3(0,-.22,-1) if i==0 else Vector3(0,.27,1)
		world.look(axis,Vector3(0,.038,-.022),.188,false)
		var frame:=await picture()
		var cut:=frame.get_region(Rect2i(0,100,1280,520))
		cut.resize(1080,439,Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(cut,Rect2i(0,0,1080,439),Vector2i(0,447*i))
	return save(sheet,"grip",61)

func proof()->bool:
	var held:=pair.serialize()
	ui.choose_pose(2)
	ui.start_drag()
	ui.sliders[0].value=18
	ui.sliders[0].value=21
	ui.end_drag(true)
	if not is_equal_approx(float(pair.hands[1].controls[5]),lerpf(C.REST[5],98.,.21)):return false
	ui.step_back()
	if pair.state()[1]!=C.preset("Relaxed"):return false
	ui.sliders[2].value=48
	if absf(pair.hands[1].controls[5]-48.)>.01:return false
	ui.step_back()
	ui.step_back()
	if pair.serialize()!=held:return false
	ui.sliders[1].value=C.SHAFT[4]
	if pair.serialize()!=held or pair.reason!="Handle contact":return false
	ui.choose_reference(2)
	if world.reference[1].mesh!=pair.references[1].mesh:return false
	ui.choose_reference(0)
	ui.skeleton.pressed.emit()
	ui.choose_view(1)
	await process_frame
	ui.toggle_guide()
	ui.hide()
	# Left half is always HandL. Match orthographic scale, lighting and
	# wrist space for both GLB references and the editor's fitted cylinder.
	var sheet:=Image.create_empty(1500,450,false,Image.FORMAT_RGB8)
	var sides:=[Image.create_empty(1184,592,false,Image.FORMAT_RGB8),Image.create_empty(1184,592,false,Image.FORMAT_RGB8)]
	for side in 2:
		var hand:=pair.hands[side]
		var sign_x:=hand.handed
		for row in 3:
			world.mode=[1,2,0][row]
			world.update_view()
			world.reference[1-side].hide()
			pair.hands[1-side].hide()
			for i in 5:
				var axis:Vector3=Stage.ANGLES[i]
				if i in [2,3]:axis*=sign_x
				world.look(axis,hand.position+Vector3(0,.063,-.018),.217,false)
				var tile:=await crop(150)
				sheet.blit_rect(tile,Rect2i(0,0,150,150),Vector2i((side*5+i)*150,row*150))
		for edge in 2:
			var dir:=Vector3(-.97*sign_x,.24,-.87) if edge==0 else Vector3(.94*sign_x,.29,-.77)
			var center:=hand.position+Vector3(-.009*sign_x,.041,-.023)
			world.look(dir,center,.146,false)
			var close:=await crop(592)
			sides[edge].blit_rect(close,Rect2i(0,0,592,592),Vector2i(592*side,0))
	print("RIG editor controls and five-angle comparisons passed")
	return save(sheet,"paired",55) and save(sides[0],"thumb-side",65) and save(sides[1],"little-side",65)

func crop(width:int)->Image:
	var image:=await picture()
	var tile:=image.get_region(Rect2i(280,0,720,720))
	tile.resize(width,width,Image.INTERPOLATE_LANCZOS)
	return tile
