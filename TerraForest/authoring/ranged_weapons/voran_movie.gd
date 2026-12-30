# SPDX-License-Identifier: 0BSD
# Read back the saved scene. All inspection cameras are temporary.
extends RefCounted

var tree:SceneTree
var root:Window
const WIDTH:=304
const MARGIN:=8
const LABEL:=154
const TIMES:=[0,72,112,124,127,162,240,299]
const TAGS:=["Ready","Raising","Aimed","First shot","Cycling","Second recovery","Lowering","Return"]
var output:=""
var camera:Camera3D
var player:AnimationPlayer
var scene:Node3D
var base:Node3D
var spent:=0
var valid:=true


func run(owner:SceneTree,take,mode:String,folder:String) -> bool:
	tree=owner
	root=tree.root
	scene=take.stage
	camera=take.camera
	camera.current=true
	base=take.assembly
	player=take.player
	output=folder
	await step(127)
	await step(124)
	await step(0)
	await step(0)
	if mode in ["film","detail"]:
		await record(mode)
	else:
		await overview()
		await trigger_detail()
		var reader=load("res://authoring/lab_survivor/fitted.gd").new()
		if not reader.read_current():return false
		await inspect(0,reader)
		await inspect(1,reader)
		print("VORAN review bytes=",spent)
	player.stop()
	return valid

func step(n:int) -> void:
	player.seek(float(n)/60.,true)
	await tree.process_frame
	await RenderingServer.frame_post_draw

func put(file:String,pic:Image,budget:int) -> void:
	var quality:=.95
	var bytes:=pic.save_jpg_to_buffer(quality)
	while bytes.size()>budget*1024 and quality>.4:
		quality-=.04
		bytes=pic.save_jpg_to_buffer(quality)
	if bytes.size()>budget*1024:
		valid=false
		return
	var f:=FileAccess.open(output.path_join(file+".jpg"),FileAccess.WRITE)
	if not f or not f.store_buffer(bytes):valid=false
	spent+=bytes.size()

func sheet(canvas:Image,labels:Array,file:String,budget:int) -> void:
	var view:=SubViewport.new()
	view.size=canvas.get_size()
	view.disable_3d=true
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var image:=TextureRect.new()
	image.texture=ImageTexture.create_from_image(canvas)
	image.size=view.size
	view.add_child(image)
	for label in labels:
		var text:=Label.new()
		text.text=label[2]
		text.position=Vector2(label[0],label[1])
		text.add_theme_font_size_override("font_size",18)
		text.add_theme_color_override("font_color",Color(label[3] if label.size()>3 else "e5ebf5"))
		view.add_child(text)
	await tree.process_frame
	await RenderingServer.frame_post_draw
	var pic:=view.get_texture().get_image()
	pic.convert(Image.FORMAT_RGB8)
	put(file,pic,budget)
	view.free()

func overview() -> void:
	var board:=Image.create(2*576+3*MARGIN,4*(324+36)+MARGIN,false,Image.FORMAT_RGB8)
	board.fill(Color("12202e"))
	var labels:=[]
	for i in TIMES.size():
		var n:int=TIMES[i]
		await step(n)
		var snap:=root.get_texture().get_image()
		snap.convert(Image.FORMAT_RGB8)
		if n==0 and not base.transform.is_equal_approx(Transform3D.IDENTITY):valid=false
		if n==124 and not scene.get_node("MuzzleFlash").visible:valid=false
		if n==127 and not scene.get_node("Brass0").visible:valid=false
		var x:int=MARGIN+(i%2)*(576+MARGIN)
		var y:int=MARGIN+(i/2)*360
		snap.resize(576,324,Image.INTERPOLATE_LANCZOS)
		board.blit_rect(snap,Rect2i(0,0,576,324),Vector2i(x,y+27))
		labels.append([x,y,TAGS[i]])
		labels.append([x+487,y,"%0.2f s"%(n/60.),"86e0d1"])
	await sheet(board,labels,"sequence",470)

func inspect(hand:int,reader) -> void:
	var right:=hand==1
	var wrist:Node3D=base.get_node("Primary" if right else "Support")
	var other:Node3D=base.get_node("Support" if right else "Primary")
	var gun:Node3D
	for child in base.get_children():
		if child!=wrist and child!=other:gun=child
	var skin:MeshInstance3D=wrist.get_node("Skin")
	other.hide()
	var input:=MeshInstance3D.new()
	wrist.add_child(input)
	var views:=[Vector3.BACK,Vector3.FORWARD,Vector3.LEFT if right else Vector3.RIGHT,
			Vector3.RIGHT if right else Vector3.LEFT,Vector3.UP]
	var titles:=["Back","Palm","Thumb edge","Little edge","Fingertips"]
	var native:="Supply227"
	var names:=["05B",native,"Idle","Squeeze","Mounted","Mounted","Return"]
	var phases:=["Relaxed","Input","No pistol","No pistol","Aimed","Fired","No pistol"]
	var ticks:=[0,0,0,124,111,126,299]
	var board:=Image.create(LABEL+5*(WIDTH+MARGIN),42+ticks.size()*(WIDTH+MARGIN),false,Image.FORMAT_RGB8)
	board.fill(Color("12202e"))
	var labels:Array=[[MARGIN,7,"RIGHT" if right else "LEFT","86e0d1"]]
	for k in 5:labels.append([LABEL+k*(WIDTH+MARGIN),7,titles[k]])
	var lights:Array=scene.find_children("*","DirectionalLight3D",true,false)
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=.246
	for row in ticks.size():
		player.seek(ticks[row]/60.,true)
		for j in scene.get_children():
			if j is Node3D and j!=base and j!=camera and not j is DirectionalLight3D:j.hide()
		input.visible=row<2
		skin.visible=row>=2
		if row<2:
			input.mesh=reader.hand(right,"Relaxed" if row==0 else native)
			var m:ShaderMaterial=input.mesh.surface_get_material(0).duplicate()
			m.set_shader_parameter("free_fingers",false)
			input.material_override=m
		gun.visible=row in [4,5]
		var y:int=42+row*(WIDTH+MARGIN)
		labels.append([MARGIN,y+WIDTH/2-24,names[row]])
		labels.append([MARGIN,y+WIDTH/2,phases[row],"a1bbd1"])
		for k in 5:
			var offset:Vector3=views[k]
			var pivot:=Vector3(0.,.068,-.032)
			var eye:=Transform3D(Basis.IDENTITY,pivot+offset*.55).looking_at(pivot,Vector3.BACK if k==4 else Vector3.UP)
			camera.global_transform=wrist.global_transform*eye
			for i in lights.size():
				lights[i].global_basis=camera.global_basis*Basis.from_euler(Vector3(-.65,-.70,0.) if i==0 else Vector3(-.15,1.32,0.))
			await tree.process_frame
			await RenderingServer.frame_post_draw
			var snap:=root.get_texture().get_image()
			var h:=snap.get_height()
			var tile:=snap.get_region(Rect2i((snap.get_width()-h)/2,0,h,h))
			tile.convert(Image.FORMAT_RGB8)
			tile.resize(WIDTH,WIDTH,Image.INTERPOLATE_LANCZOS)
			board.blit_rect(tile,Rect2i(0,0,WIDTH,WIDTH),Vector2i(LABEL+k*(WIDTH+MARGIN),y))
	input.free()
	gun.show()
	other.show()
	skin.show()
	print("VORAN angles side=",hand," frames=",ticks.size()*5)
	await sheet(board,labels,"primary" if right else "support",585)


func trigger_detail() -> void:
	var board:=Image.create(2*720+3*MARGIN,2*(405+36)+MARGIN,false,Image.FORMAT_RGB8)
	board.fill(Color("12202e"))
	var labels:Array=[]
	var lights:Array=scene.find_children("*","DirectionalLight3D",true,false)
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=.106
	var pivot:=Vector3(0.,-.001,-.029)
	var eye:=Transform3D(Basis.IDENTITY,pivot+Vector3.RIGHT*.6).looking_at(pivot)
	for k in 4:
		var frame:int=[0,94,111,124][k]
		player.seek(frame/60.,true)
		for j in scene.get_children():
			if j is Node3D and j!=base and j!=camera and not j is DirectionalLight3D:j.hide()
		camera.global_transform=base.global_transform*eye
		for i in lights.size():
			lights[i].global_basis=camera.global_basis*Basis.from_euler(Vector3(-.65,-.70,0.) if i==0 else Vector3(-.15,1.32,0.))
		await tree.process_frame
		await RenderingServer.frame_post_draw
		var snap:=root.get_texture().get_image()
		snap.convert(Image.FORMAT_RGB8)
		snap.resize(720,405,Image.INTERPOLATE_LANCZOS)
		var x:int=MARGIN+(k%2)*(720+MARGIN)
		var y:int=MARGIN+(k/2)*441
		board.blit_rect(snap,Rect2i(0,0,720,405),Vector2i(x,y+27))
		labels.append([x,y,["Ready","Reaching","Contact","Squeeze"][k]])
		labels.append([x+632,y,"%0.2f s"%(frame/60.),"86e0d1"])
	await sheet(board,labels,"trigger",485)

func record(mode:String) -> void:
	var script:=ProjectSettings.globalize_path("res://authoring/ranged_weapons/voran_movie.py")
	var pipe:=OS.execute_with_pipe("py.exe",PackedStringArray(["-3","-B",script,output,mode]))
	var film:FileAccess=pipe.get("stdio")
	if not film:
		valid=false
		return
	var sum:=0
	var peak:=0
	var side:=mode=="detail"
	var pivot:=Vector3(0.,-.006,-.018)
	var eye:=Transform3D(Basis.IDENTITY,pivot+Vector3(.58,-.025,-.072)).looking_at(pivot)
	var lights:=scene.find_children("*","DirectionalLight3D",true,false)
	if side:
		camera.projection=Camera3D.PROJECTION_ORTHOGONAL
		camera.size=.132
	for n in 300:
		if side:
			player.seek(n/60.,true)
			# The side lens follows the trigger and crops the muzzle. Keep
			# the moving brass and slide visible without flash or glare.
			scene.get_node("MuzzleFlash").hide()
			camera.global_transform=base.global_transform*eye
			for i in lights.size():
				lights[i].global_basis=camera.global_basis*Basis.from_euler(Vector3(-.65,-.70,0.) if i==0 else Vector3(-.15,1.32,0.))
			await tree.process_frame
			await RenderingServer.frame_post_draw
		else:await step(n)
		var img:Image=root.get_texture().get_image()
		img.convert(Image.FORMAT_RGB8)
		if img.get_size()!=Vector2i(1920,1080):
			valid=false
			film.close()
			return
		if side:img.resize(1280,720,Image.INTERPOLATE_LANCZOS)
		var bytes:=img.save_jpg_to_buffer(.97)
		peak=maxi(peak,bytes.size())
		sum+=bytes.size()
		film.store_32(bytes.size())
		if bytes.size()>800*1024 or not film.store_buffer(bytes):
			valid=false
			film.close()
			return
	var size:=film.get_32()
	film.close()
	valid=size>8192
	print("VORAN stream frames=300 bytes=",sum," peak_frame=",peak," encoded=",size)
