# SPDX-License-Identifier: 0BSD
# Read the saved wrist guides and project them from the actual registered
# cameras. Comparison pictures stay local to the receipt.
extends "res://authoring/ranged_weapons/fitted_review.gd"

const HOME:="res://authoring/ranged_weapons/"
const PLATE:=Vector2(1672,941)
const CAL:=[Vector3(-100.487675,124.002568,389.229489),Vector3(-91.440780,36.126351,-215.763611),42.672945,0.828363]
const LEFT:="63f2e2"
const RIGHT:="ffce6d"
var tracks:={}
var source:=""
var shot_mode:=""

class Lines extends Control:
	var items:=[]
	func _draw() -> void:
		for item in items:
			var p:PackedVector2Array=item[0]
			var color:Color=item[1]
			var stroke:float=item[2]
			draw_polyline(p,Color(0.026,0.064,0.089,.68*color.a),stroke+2.,true)
			draw_polyline(p,color,stroke,true)

func read_curves(file:String) -> Dictionary:
	var lines:={}
	var key:=""
	var v:=PackedVector3Array()
	for raw in FileAccess.get_file_as_string(HOME+file).split("\n"):
		var s:=raw.strip_edges().split(" ",false)
		if s.is_empty():continue
		if s[0]=="v":v.append(Vector3(s[1].to_float(),s[2].to_float(),s[3].to_float()))
		if s[0]=="g":key=s[1]
		if s[0]=="l":
			var pts:=PackedVector3Array()
			for i in range(1,s.size()):
				var k:=s[i].to_int()-1
				if k<0 or k>=v.size():return {}
				pts.append(v[k])
			if key.is_empty() or lines.has(key):return {}
			lines[key]=pts
	return lines

func mount_guides() -> bool:
	var mounted:=read_curves("voran_guide.obj")
	if mounted.size()!=67:return false
	var error:=0.
	for i in 2:
		var local:=read_curves("voran_right_guide.obj" if i else "voran_left_guide.obj")
		if local.size()!=33+i:return false
		for key:String in local:
			if not mounted.has(key) or local[key].size()!=mounted[key].size():return false
			var pts:PackedVector3Array=hands[i].global_transform*local[key]
			for j in pts.size():
				error=maxf(error,pts[j].distance_to(mounted[key][j]))
			tracks[key]=pts
	print("VORAN mounted=",tracks.size()," worst_mm=",error*1000.)
	return error<.000002 and tracks.size()==67

func sheet(dim:Vector2i) -> SubViewport:
	var v:=SubViewport.new()
	v.size=dim
	v.disable_3d=true
	v.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(v)
	var background:=ColorRect.new()
	background.color=Color("111e29")
	background.size=dim
	v.add_child(background)
	return v

func label(v:SubViewport,x:int,y:int,value:String,sz:=21,color:="eef5f7") -> void:
	var l:=Label.new()
	l.text=value
	l.position=Vector2(x,y)
	l.add_theme_font_size_override("font_size",sz)
	l.add_theme_color_override("font_color",Color(color))
	v.add_child(l)

func tile(v:SubViewport,img:Image,region:Rect2i,where:Rect2i,lines:=false,details:=false,web:=false) -> void:
	var container:=Control.new()
	container.clip_contents=true
	container.position=where.position
	container.size=where.size
	v.add_child(container)
	var sub:=img.get_region(region)
	sub.resize(where.size.x,where.size.y,Image.INTERPOLATE_LANCZOS)
	var tex:=TextureRect.new()
	tex.texture=ImageTexture.create_from_image(sub)
	tex.size=where.size
	container.add_child(tex)
	if not lines:return
	var overlay:=Lines.new()
	overlay.size=where.size
	container.add_child(overlay)
	var start:=Vector2(region.position)/Vector2(img.get_size())
	var extent:=Vector2(region.size)/Vector2(img.get_size())
	var view_size:=root.get_visible_rect().size
	for key:String in tracks:
		var role:=key.split("_")[1]
		if web:
			if role!="Web":continue
		elif role not in ["Edge","Seam","Nail","Fold","Pad","Palm"]:continue
		if details and role in ["Pad","Palm"]:continue
		var point:=PackedVector2Array()
		for q:Vector3 in tracks[key]:
			var uv:=camera.unproject_position(q)/view_size
			point.append(((uv-start)/extent)*Vector2(where.size))
		var ink:=Color(LEFT if key.begins_with("L_") else RIGHT)
		var primary:=role in ["Edge","Nail","Seam"]
		if web:
			primary=key in ["R_Web_Slide","R_Web_Contact"]
			ink=Color("ffce6d" if primary else "70f6e5")
		var width:=(2.65 if details else 2.15) if primary else (1.7 if details else 1.4)
		ink.a=1. if primary else .74
		overlay.items.append([point,ink,width])

func save_sheet(v:SubViewport,file:String,budget:int) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var im:=v.get_texture().get_image()
	v.free()
	im.convert(Image.FORMAT_RGB8)
	var q:=.975
	var bytes:=im.save_jpg_to_buffer(q)
	while bytes.size()>budget*1024 and q>.50:
		q-=.035
		bytes=im.save_jpg_to_buffer(q)
	if bytes.size()>budget*1024:
		valid=false
		return
	var f:=FileAccess.open(output.path_join(file+".jpg"),FileAccess.WRITE)
	if not f or not f.store_buffer(bytes):
		valid=false
		return
	f.close()
	print("VORAN saved ",file," ",im.get_size()," bytes=",bytes.size()," quality=",q)

func crop(r:Rect2i,im:Image) -> Rect2i:
	var s:=Vector2(im.get_size())/PLATE
	var xy:=Vector2i((Vector2(r.position)*s).round())
	return Rect2i(xy,Vector2i((Vector2(r.end)*s).round())-xy)

func front() -> void:
	var ref:=Image.load_from_file(source)
	if ref==null or ref.get_size()!=Vector2i(PLATE):
		valid=false
		return
	for k in 9:
		await process_frame
		await RenderingServer.frame_post_draw
	var real:=root.get_texture().get_image()
	real.convert(Image.FORMAT_RGB8)
	print("VORAN eye frame=",real.get_size()," camera=",camera.global_transform," fov=",camera.fov)
	var view:=sheet(Vector2i(1824,1024))
	var full:=Rect2i(879,450,596,491)
	var detail:=Rect2i(957,553,188,128)
	var marks:=["Reference","Current grip","3D guides on current grip"]
	for i in 3:
		var x:=10+i*604
		label(view,x,7,marks[i],22)
		var sample:Image=ref if i==0 else real
		tile(view,sample,crop(full,sample),Rect2i(x,46,596,491),i==2)
		label(view,x,548,["Reference with target edges","Current thumbs","Target nails and joint folds"][i],21)
		tile(view,sample,crop(detail,sample),Rect2i(x,585,596,406),i!=1,true)
	label(view,10,995,"VORAN    /    F267    /    Fixed reference view",17,"bdcbd5")
	label(view,1218,995,"Left support",17,LEFT)
	label(view,1376,995,"Right primary",17,RIGHT)
	await save_sheet(view,"voran-guides",840)
	var thumb:=sheet(Vector2i(1424,682))
	var hand_crop:=Rect2i(923,535,421,389)
	for i in 2:
		var sample:Image=real if i else ref
		var x:=8+708*i
		label(thumb,x,6,"Current with target guides" if i else "Reference with target guides",20)
		tile(thumb,sample,crop(hand_crop,sample),Rect2i(x,32,700,646),true)
	await save_sheet(thumb,"voran-match",470)

func angle_sheet(side:int) -> void:
	var right:=side==1
	var hand:=hands[side]
	var skin:=hand.skin
	var other:=hands[1-side]
	var material:=skin.material_override
	var neutral:=StandardMaterial3D.new()
	neutral.albedo_color=Color("adbac2")
	neutral.roughness=.91
	neutral.metallic_specular=.11
	var input:=MeshInstance3D.new()
	hand.add_child(input)
	other.hide()
	var views:=[Vector3.BACK,Vector3.FORWARD,Vector3.LEFT if right else Vector3.RIGHT,
			Vector3.RIGHT if right else Vector3.LEFT,Vector3.UP]
	var titles:=["Back","Palm","Thumb edge","Little edge","Fingertips"]
	var labs:=["05B","Supply227","F267","F267","Targets"]
	var info:=["Relaxed","Input","No pistol","Mounted","Over F267"]
	if "--fit=views" in args:
		labs[2]="Fitted"
		labs[3]="Fitted"
		info[4]="Over fit"
	var lights:Array=stage.find_children("*","DirectionalLight3D",true,false)
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=.246
	var text_color:=RIGHT if right else LEFT
	var sheet_view:=sheet(Vector2i(1770,1670))
	label(sheet_view,12,10,"RIGHT" if right else "LEFT",20,text_color)
	for i in 5:label(sheet_view,152+324*i,10,titles[i],20)
	for row in 5:
		input.visible=row<2
		skin.visible=row>=2
		skin.material_override=neutral if row==4 else material
		if row<2:
			input.mesh=reader.hand(right,"Relaxed" if row==0 else "Supply227")
			var m:ShaderMaterial=input.mesh.surface_get_material(0).duplicate()
			m.set_shader_parameter("free_fingers",false)
			input.material_override=m
		prop.visible=row==3
		var y:=46+324*row
		label(sheet_view,12,y+126,labs[row],21)
		label(sheet_view,12,y+155,info[row],17,"acc2cf")
		for i in 5:
			var dir:Vector3=views[i]
			var center:=Vector3(0.,.068,-.032)
			var lens:=Transform3D(Basis.IDENTITY,center+dir*.55).looking_at(center,Vector3.BACK if i==4 else Vector3.UP)
			camera.global_transform=hand.global_transform*lens
			for k in lights.size():
				lights[k].global_basis=camera.global_basis*Basis.from_euler(Vector3(-.65,-.70,0.) if k==0 else Vector3(-.15,1.32,0.))
			await process_frame
			await RenderingServer.frame_post_draw
			var im:=root.get_texture().get_image()
			var h:=im.get_height()
			var area:=Rect2i((im.get_width()-h)/2,0,h,h)
			var dest:=Rect2i(152+324*i,y,316,316)
			im.convert(Image.FORMAT_RGB8)
			tile(sheet_view,im,area,dest)
			if row!=4:continue
			var overlay:=Lines.new()
			overlay.clip_contents=true
			overlay.position=dest.position
			overlay.size=dest.size
			sheet_view.add_child(overlay)
			var half:=(root.get_visible_rect().size.x-root.get_visible_rect().size.y)*.5
			for key:String in tracks:
				if not key.begins_with("R_" if right else "L_"):continue
				var role:=key.split("_")[1]
				var ink:=Color(text_color)
				if role=="Web":ink=Color("70f6e5")
				var width:=1.6
				if role in ["Base","Joint","Wrap","Ring","Rail","Axis"]:
					ink.a=.52
					width=1.05
				elif role in ["Fold","Palm","Behind","Pad"]:
					ink.a=.68
					width=1.25
				var p:=PackedVector2Array()
				for q:Vector3 in tracks[key]:
					var uv:=camera.unproject_position(q)
					p.append((uv-Vector2(half,0.))*(316./root.get_visible_rect().size.y))
				overlay.items.append([p,ink,width])
	skin.material_override=material
	other.show()
	prop.show()
	input.free()
	await save_sheet(sheet_view,"voran-right" if right else "voran-left",662)

func run() -> void:
	for arg in args:
		if arg.begins_with("--reference="):source=arg.trim_prefix("--reference=")
		if arg.begins_with("--review="):shot_mode=arg.trim_prefix("--review=")
	root.add_child(stage)
	stage.add_child(camera)
	if not reader.read_current():
		quit(2)
		return
	var profiles:Script=Profiles
	registered=profiles.get_script_constant_map().duplicate()
	registered.VORAN_STATIC=Profiles.VORAN_RIGID
	for suffix in ["PRIMARY_ARM","SUPPORT_ARM","PRIMARY_ROLL","SUPPORT_ROLL","PRIMARY_PALM","SUPPORT_PALM"]:
		registered["VORAN_"+suffix]=registered["VORAN_RIGID_"+suffix]
	registered.VORAN_CAMERA=CAL
	rigid_profile="RIGID"
	paired=true
	contact_static=true
	strain_reader=preload("res://authoring/survivor_controls/hand_strain.gd")
	rigid_reader=preload("res://authoring/survivor_controls/rigid_thumb.gd")
	studio()
	if not assemble("voran"):
		print("VORAN assembly failed")
		quit(1)
		return
	var eye_setting:Array=registered.VORAN_CAMERA
	camera.position=eye_setting[0]*.001
	camera.look_at(eye_setting[1]*.001)
	camera.rotate_object_local(Vector3.FORWARD,deg_to_rad(eye_setting[3]))
	camera.fov=eye_setting[2]
	var lights:=preload("res://authoring/ranged_weapons/guide_view.gd").new()
	lights.light_study(stage,camera,false)
	print("VORAN F267 camera=",eye_setting," geometry_check=",valid)
	if not valid or not mount_guides():
		quit(1)
		return
	if shot_mode=="front":
		await front()
	elif shot_mode=="angles":
		await angle_sheet(0)
		await angle_sheet(1)
	else:valid=false
	if valid:print("VORAN GUIDES PASS")
	quit(0 if valid else 1)
