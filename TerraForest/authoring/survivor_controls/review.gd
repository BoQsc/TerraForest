# SPDX-License-Identifier: 0BSD
# Use one actual skinned actor for both cameras. Crops of the same
# render also form the contact sheets. No gameplay or animation player.
extends RefCounted
const Figure=preload("figure.gd")
const H=preload("holds.gd")
var suite
var holds:H
var figure:=Figure.new()
var screen:=SubViewport.new()
var close:=SubViewport.new()
var lens:=Camera3D.new()
var labels:=[]
var prop:=MeshInstance3D.new()
var detail:=[]
var models:={}
var id:=-1
var main:SubViewport
var timebar:ColorRect
var backing:ColorRect
var top:Control
const WHITE=Color("f1f3f6")
const GREEN=Color("7de2c4")
const SOFT=Color("b1c8d6")
const GOLD=Color("ffd19d")
const BG=Color("14202b")
const YAW=[16.,62.,-48.,82.]

func text_at(loc:Vector2,size:int,color:Color)->void:
	var l:=Label.new()
	l.position=loc
	l.add_theme_font_size_override("font_size",size)
	l.add_theme_color_override("font_color",color)
	top.add_child(l)
	labels.append(l)

func pane(v:SubViewport,at:int)->void:
	var host:=SubViewportContainer.new()
	host.position=Vector2(at,72)
	host.size=Vector2(636,590)
	screen.add_child(host)
	host.add_child(v)
	v.size=Vector2i(636,590)
	v.render_target_update_mode=SubViewport.UPDATE_ALWAYS

func setup(context)->bool:
	suite=context
	holds=suite.holds
	suite.root.add_child(screen)
	screen.size=Vector2i(1280,720)
	screen.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	backing=ColorRect.new()
	backing.color=BG
	backing.size=Vector2(1280,720)
	screen.add_child(backing)
	main=SubViewport.new()
	pane(main,0)
	main.world_3d=World3D.new()
	main.add_child(figure)
	if not figure.setup():return false
	pane(close,644)
	close.world_3d=main.find_world_3d()
	close.add_child(lens)
	lens.projection=Camera3D.PROJECTION_ORTHOGONAL
	lens.environment=figure.camera.environment
	lens.near=.014
	lens.make_current()
	for m in figure.skeleton.get_parent().find_children("*","MeshInstance3D",true,false):
		if str(m.name).begins_with("Body"):models[str(m.name).trim_prefix("Body")]=m.mesh
	figure.add_child(prop)
	for i in 3:
		var obj:=MeshInstance3D.new()
		figure.add_child(obj)
		detail.append(obj)
	top=Control.new()
	screen.add_child(top)
	text_at(Vector2(19,15),29,WHITE)
	text_at(Vector2(438,21),19,GREEN)
	text_at(Vector2(666,19),23,WHITE)
	text_at(Vector2(1045,22),17,SOFT)
	text_at(Vector2(21,677),17,SOFT)
	text_at(Vector2(666,677),17,SOFT)
	timebar=ColorRect.new()
	timebar.color=GREEN
	timebar.position=Vector2(0,662)
	top.add_child(timebar)
	return true

func show_item(which:int,f:Dictionary)->void:
	if id!=which:
		id=which
		var m:Dictionary=holds.props[id]
		prop.mesh=models[m.name]
		for obj in detail:obj.hide()
		var slot:=0
		for p in m.extra:
			detail[slot].mesh=models[p]
			detail[slot].show()
			slot+=1
	figure.display(f)
	prop.transform=f.mount
	var j:=0
	for p in holds.props[id].extra:
		detail[j].transform=f.mount*holds.props[id].extra[p]
		j+=1

func camera(v:Camera3D,center:Vector3,yaw:float,elevation:float,size:float)->void:
	var a:=deg_to_rad(yaw)
	var dir:=Vector3(sin(a),tan(deg_to_rad(elevation)),-cos(a)).normalized()
	v.size=size
	v.look_at_from_position(center+3.5*dir,center,Vector3.UP)

func configure(which:int,k:int,f:Dictionary,angle:float,t:float)->void:
	show_item(which,f)
	var right:Dictionary=f.arms[1]
	var left:Dictionary=f.arms[0]
	var high:float=maxf(f.bones.Head.origin.y+.21,maxf(right.tip.y,left.tip.y)+.14)
	var centre:Vector3=(f.mount*prop.mesh.get_aabb().get_center())
	var bounds:AABB=f.mount*prop.mesh.get_aabb()
	high=maxf(high,bounds.end.y)
	var x:float=clampf(centre.x*.35,-.19,.19)
	var z:float=clampf(centre.z*.36,-.28,.15)
	var target:=Vector3(x,high*.5,z)
	camera(figure.camera,target,angle,7.,high+maxf(.32,-centre.z*.53))
	var grip:Vector3=(right.tip*.41+centre*.37+right.palm*.22)
	if which<3:grip=right.tip.lerp(left.tip,.5).lerp(centre,.33)
	var span:float=[1.05,1.,1.4,.75,.66,.76,.62,.94,.46,.39,.45,.45,.42,.49,.5,.5][which]
	camera(lens,grip,(-40. if which<3 else 62.)-f.values[2]*.75,18. if which<3 else 24.,span)
	labels[0].text="%02d   %s"%[which+1,H.NAMES[which]]
	labels[1].text=H.TITLES[which][k]
	labels[2].text="Two-hand hold" if which<3 else "Right-hand hold"
	labels[3].text="SURVIVOR     /     16"
	labels[4].text="ELBOW     L   %d°      R   %d°         /         CROUCH     %d%%"%[roundi(left.bend),roundi(right.bend),roundi(f.values[0])]
	labels[5].text="WRIST     L   %d°      R   %d°         /         %s"%[roundi(rad_to_deg(left.wrist.basis.y.angle_to(left.tip-left.elbow))),roundi(rad_to_deg(right.wrist.basis.y.angle_to(right.tip-right.elbow))),str(holds.props[which].shape).to_upper()]
	timebar.size=Vector2(1280*t,3.)

func read()->Image:
	for i in 2:await RenderingServer.frame_post_draw
	var img:=screen.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	return img

func save(img:Image,filename:String,limit:int)->void:
	for q in [.92,.86,.78,.70,.60]:
		var data:=img.save_jpg_to_buffer(q)
		if data.size()>limit*1024:continue
		var file:=FileAccess.open(suite.directory.path_join(filename+".jpg"),FileAccess.WRITE)
		suite.expect(file!=null and file.store_buffer(data),filename)
		print("ITEM ",filename," bytes ",data.size())
		return
	suite.expect(false,"over plan "+filename)

func gallery()->void:
	var skin:=preload("skin_review.gd").new()
	skin.setup(figure,suite.directory)
	var contact:=Image.create_empty(4*470,4*480,false,Image.FORMAT_RGB8)
	for page in 2:
		var sheet:=Image.create_empty(4*408,8*426,false,Image.FORMAT_RGB8)
		for i in 8:
			var which:=page*8+i
			for k in 4:
				var f:=holds.sample(which,k,0.)
				if f.has("error"):
					suite.expect(false,H.NAMES[which]+" "+f.error)
					return
				configure(which,k,f,YAW[k],0.)
				var img:=await read()
				suite.expect(skin.measure(figure,H.NAMES[which],H.TITLES[which][k]),"skinning")
				var body:=img.get_region(Rect2i(0,0,636,664))
				body.resize(408,426,Image.INTERPOLATE_LANCZOS)
				sheet.blit_rect(body,Rect2i(0,0,408,426),Vector2i(k*408,i*426))
				if k==1:
					var item:=img.get_region(Rect2i(644,72,636,590))
					var light:=0
					for y in range(0,590,10):
						for x in range(0,636,10):
							if item.get_pixel(x,y).r>.59:light+=1
					suite.expect(light>15,"missing grip camera "+H.NAMES[which])
					item.resize(470,436,Image.INTERPOLATE_LANCZOS)
					var header:=img.get_region(Rect2i(0,0,636,72))
					header.resize(470,53,Image.INTERPOLATE_LANCZOS)
					var at:=Vector2i(which%4*470,which/4*480)
					contact.blit_rect(header,Rect2i(0,4,470,44),at)
					contact.blit_rect(item,Rect2i(0,0,470,436),at+Vector2i(0,44))
		save(sheet,["tools","supplies"][page],880)
	save(contact,"details",730)
	skin.file.close()
	print("ITEM skin edges ",skin.total," peak p99 ",skin.peak," max ",skin.worst," over 50% ",skin.seen)

func pairs()->void:
	figure.floor_model.hide()
	for child in figure.skeleton.get_parent().find_children("*","MeshInstance3D",true,false):child.hide()
	var rows:=[[-1,0],[-1,1]]
	for which in 16:
		if which<3:rows.append([which,0])
		rows.append([which,1])
	var full:=Image.create_empty(1240,rows.size()*194,false,Image.FORMAT_RGB8)
	var bare:=Image.create_empty(1240,rows.size()*194,false,Image.FORMAT_RGB8)
	for img in [bare,full]:img.fill(BG)
	var header:Label=labels[0]
	header.add_theme_font_size_override("font_size",24)
	var hint:Label=labels[1]
	hint.position=Vector2(20,43)
	hint.add_theme_font_size_override("font_size",18)
	header.position.y=6
	for j in rows.size():
		var which:int=rows[j][0]
		var side:int=rows[j][1]
		var f:Dictionary
		if which<0:
			var a:=H.R.preset(1)
			for s in 2:
				for k in range(3,24):a[H.R.offset(s)+5+k]=H.R.Hand.REST[k]
			f=holds.player.evaluate(a,false)
			figure.display(f)
			header.text="Source"
		else:
			f=holds.sample(which,1,0.)
			if f.has("error"):
				suite.expect(false,f.error)
				return
			show_item(which,f)
			header.text=H.NAMES[which]
		hint.text="RIGHT" if side else "LEFT"
		figure.palms[side].show()
		figure.palms[1-side].hide()
		for col in 5:
			figure.close_hand(f,side,col)
			for img in [bare,full]:
				prop.visible=which>=0 and img==full
				for z in detail.size():detail[z].visible=prop.visible and z<holds.props[maxi(0,which)].extra.size()
				var frame:=await read()
				var tile:=frame.get_region(Rect2i(23,72,590,590))
				tile.resize(192,192,Image.INTERPOLATE_LANCZOS)
				img.blit_rect(tile,Rect2i(0,0,192,192),Vector2i(270+col*194,j*194))
				if col==0:
					img.blit_rect(frame,Rect2i(0,0,267,72),Vector2i(0,j*194+47))
	save(bare,"paired",940)
	save(full,"loaded",1120)

func reel()->void:
	var movie:Array[PackedByteArray]=[]
	for which in 16:
		var chapter:=movie.size()
		for k in 4:
			var steps:=H.steps(which,k)
			for i in range(0,steps,3):
				var t:=float(i)/steps
				var f:=holds.sample(which,k,t)
				if f.has("error"):
					suite.expect(false,H.NAMES[which]+" "+f.error)
					return
				var progress:float=(k+t)/4.
				var a:float=32.-28.*sin(progress*TAU) if which%2==0 else -35.+24.*sin(progress*TAU)
				configure(which,k,f,a,progress)
				var img:=await read()
				movie.append(img.save_jpg_to_buffer(.92))
		print("ITEM reel ",H.NAMES[which]," ",chapter," to ",movie.size()-1)
	write_clip(movie)

func write_clip(movie:Array[PackedByteArray])->void:
	suite.expect(movie.size()>1 and movie.size()<=1850,"reel duration")
	if suite.failures:return
	var path:=ProjectSettings.globalize_path("res://authoring/survivor_controls/encode.py")
	var job:=OS.execute_with_pipe("py.exe",PackedStringArray(["-3","-B",path,"--handling"]))
	suite.expect(not job.is_empty(),"encoder")
	if suite.failures:return
	var io:FileAccess=job.stdio
	io.store_32(movie.size())
	for jpeg in movie:
		io.store_32(jpeg.size())
		if not io.store_buffer(jpeg):
			suite.expect(false,"stream")
			io.close()
			return
	var n:=io.get_32()
	var out:=PackedByteArray()
	while out.size()<n and n<=5500*1024:
		var block:=io.get_buffer(mini(32768,n-out.size()))
		if block.is_empty():break
		out.append_array(block)
	io.close()
	if out.size()!=n or n<32 or out.slice(4,8).get_string_from_ascii()!="ftyp":
		suite.expect(false,"encoder "+out.slice(0,700).get_string_from_utf8())
		return
	var file:=FileAccess.open(suite.directory.path_join("handling.mp4"),FileAccess.WRITE)
	suite.expect(file!=null and file.store_buffer(out),"write reel")
	print("ITEM reel frames ",movie.size()," bytes ",n)
