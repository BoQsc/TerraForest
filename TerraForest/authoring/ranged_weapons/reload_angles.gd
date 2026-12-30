# SPDX-License-Identifier: 0BSD
# Use the same wrist-local comparison and 05B source as the fitted grip.
extends "voran_movie.gd"

var rifle:bool

func compare(owner:SceneTree,take,folder:String)->bool:
	tree=owner
	root=tree.root
	scene=take.stage
	camera=take.cam
	base=take.base
	player=take.player
	output=folder
	rifle=take.rifle
	var reader=load("res://authoring/lab_survivor/fitted.gd").new()
	if not reader.read_current():return false
	await step(0)
	await reload_view(0,reader)
	await reload_view(1,reader)
	return valid

func reload_view(hand:int,reader) -> void:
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
	var native:="Supply227" if not rifle else ("Corner" if right else "Round")
	var names:=["05B",native,"Idle","Release","Carry","Seated","Return"]
	var phases:=["Relaxed","Input","Hand only","Hand only","Mounted","Mounted","Hand only"]
	var ticks:=[0,0,0,49,108,133,239]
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
	print("RELOAD angles side=",hand," frames=",ticks.size()*5)
	await sheet(board,labels,"primary" if right else "support",585)
