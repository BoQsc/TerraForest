# SPDX-License-Identifier: 0BSD
extends SceneTree
const Session=preload("../hand_rig/pose_session.gd")
const Rules=preload("motion.gd")
var pair:=Session.new()
var rules:=Rules.new()
var controller:=preload("controller.gd").new()
const Figure=preload("figure.gd")
const PanelUI=preload("panel.gd")
var figure:Figure
var ui:PanelUI
var host:SubViewportContainer
var screen:SubViewport
var issues:={}
var directory:=""
var failures:=0
var checks:=0

func _initialize()->void:
	call_deferred("run")

func expect(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		if issues.size()<18 and not issues.has(what):print("FAIL ",what)
		issues[what]=issues.get(what,0)+1
		failures+=1

func run()->void:
	var args:=OS.get_cmdline_user_args()
	var attended:="--edit-survivor" in args
	for arg in args:
		if arg.begins_with("--check-evidence-dir="):directory=arg.trim_prefix("--check-evidence-dir=")
	if not attended and ("--temporary" not in args or directory.is_empty() or not ("--test" in args or "--views" in args or "--preview" in args)):
		quit(2)
		return
	root.add_child(pair)
	pair.hide()
	if not pair.setup() or not rules.bind(pair.reader.data.bones):
		print("FAIL survivor bind ",pair.reason)
		quit(1)
		return
	if not controller.setup(pair,rules):
		print("FAIL controller ",controller.reason)
		quit(1)
		return
	if "--test" in args:
		var hand_tests:=preload("../hand_rig/pose_checks.gd").new()
		expect(hand_tests.check(pair),"paired hand suite")
		audit()
		verify()
		preflight()
		preload("tests.gd").new().run(self)
	else:
		host=SubViewportContainer.new()
		screen=SubViewport.new()
		root.add_child(host)
		host.add_child(screen)
		screen.size=Vector2i(1200,720)
		screen.own_world_3d=true
		screen.render_target_update_mode=SubViewport.UPDATE_ALWAYS
		host.size=Vector2(1200,720)
		host.stretch=false
		root.size_changed.connect(rescale)
		rescale()
		figure=Figure.new()
		screen.add_child(figure)
		if not figure.setup():
			print("FAIL actor")
			quit(1)
			return
		ui=PanelUI.new()
		screen.add_child(ui)
		ui.setup(figure,controller,attended)
		if attended:return
		if "--views" in args:await views()
		if "--preview" in args:await preview()
	print("CONTROL ",checks," checks, ",failures," failures")
	if not failures:print("CONTROL PASS")
	quit(1 if failures else 0)

func audit()->void:
	# The GLB contains solved optical arms as well as body actions. Audit
	# them as captured without feeding them back through IK.
	var totals:=[Vector4i.ZERO,Vector4i.ZERO]
	var worst:=[Vector3.ZERO,Vector3.ZERO]
	var at:=["",""]
	var rows:=[]
	for name in pair.reader.performance.takes:
		var take:Dictionary=pair.reader.performance.takes[name]
		if not take.has("frames"):continue
		var view:=int(name.begins_with("FP_"))
		var peak:=0.
		var worst_tick:=0
		var worst_side:=""
		var flagged:=Vector3i.ZERO
		var frames:=pair.reader.bytes(take.frames).to_float32_array()
		for tick in range(frames.size()/89):
			for side in 2:
				var p:int=tick*89+36*side
				var a:=Vector3(frames[p+9],frames[p+10],frames[p+11])
				var b:=Vector3(frames[p+21],frames[p+22],frames[p+23])
				var c:=Vector3(frames[p+33],frames[p+34],frames[p+35])
				var axis:=Vector3(frames[p+27],frames[p+28],frames[p+29])
				var bend:=rad_to_deg((b-a).angle_to(c-b))
				var wrist:=rad_to_deg((c-b).angle_to(axis))
				var stretch:=maxf(absf(a.distance_to(b)-rules.length.x),absf(b.distance_to(c)-rules.length.y))
				if wrist>peak:
					peak=wrist
					worst_tick=tick
					worst_side=Rules.SOCKET[side]
				flagged+=Vector3i(int(bend<Rules.MIN_BEND or bend>Rules.MAX_BEND),int(wrist>55.),int(stretch>.001))
				if name=="AxeChopMiss" and tick==44 and side==1:
					expect(wrist>110. and stretch<.00001,"axis warning despite rigid links")
				if wrist>worst[view].y:at[view]=name+" "+str(tick)+" "+Rules.SOCKET[side]
				worst[view]=worst[view].max(Vector3(bend,wrist,stretch*1000.))
				totals[view]+=Vector4i(1,int(bend<Rules.MIN_BEND or bend>Rules.MAX_BEND),int(wrist>55.),int(stretch>.001))
				expect(is_finite(bend) and is_finite(wrist) and is_finite(stretch),"finite source "+name)
		rows.append([name,frames.size()/89,flagged.x,flagged.y,flagged.z,snappedf(peak,.01),worst_side,worst_tick])
	var csv:=FileAccess.open(directory.path_join("motion_audit.csv"),FileAccess.WRITE)
	csv.store_csv_line(["clip","frames","elbow_flags","wrist_flags","length_flags","peak_wrist_deg","side","tick"])
	for row in rows:csv.store_csv_line(PackedStringArray(row))
	csv.close()
	expect(rows.size()==115,"all optical and body arm captures")
	for view in 2:
		print("AUDIT ",["body","optical"][view]," samples,elbow,wrist,span ",totals[view]," peak deg,deg,mm ",worst[view]," wrist ",at[view])

func verify()->void:
	for k in Rules.NAMES.size():
		var result:=rules.solve(Rules.preset(k))
		expect(not result.has("error"),Rules.NAMES[k]+" "+str(result.get("error","")))
		if result.has("error"):continue
		print("CONTROL ",Rules.NAMES[k]," right elbow ",result.arms[1].bend," knee ",result.legs[1].bend)

func preflight()->void:
	var last:=controller.current
	for k in [1,2,1,3,1,4,5,0]:
		if not controller.edit(Rules.preset(k),false):
			expect(false,Rules.NAMES[k]+" "+controller.reason)
			continue
		var path:=controller.path(last,controller.current)
		expect(not path.is_empty(),Rules.NAMES[k]+" transition "+controller.reason)
		last=controller.current
	print("CONTROL path solves ",controller.checks," shapes ",controller.builds)

func rescale()->void:
	var space:=root.get_visible_rect().size
	var ratio:=minf(space.x/1200.,space.y/720.)
	host.scale=Vector2.ONE*ratio
	host.position=(space-host.size*ratio)*.5

func capture()->Image:
	for i in 2:await RenderingServer.frame_post_draw
	var img:=screen.get_texture().get_image()
	expect(img.get_size()==Vector2i(1200,720),"fixed working view")
	img.convert(Image.FORMAT_RGB8)
	return img

func save(img:Image,name_:String,limit:int)->void:
	var data:=img.save_jpg_to_buffer(.91)
	if data.size()>limit*1024:data=img.save_jpg_to_buffer(.78)
	expect(data.size()<limit*1024,"capture budget "+name_)
	if data.size()<limit*1024:
		var file:=FileAccess.open(directory.path_join(name_+".jpg"),FileAccess.WRITE)
		expect(file!=null and file.store_buffer(data),"capture "+name_)

func exercise_panel()->void:
	ui.preset(1)
	ui.choose(1)
	ui.begin_edit()
	ui.sliders[37].value=35.
	ui.finish_edit(true)
	expect(ui.shown.values[8]==35 and ui.shown.values[37]==35,"linked reach")
	ui.undo()
	expect(ui.shown.values==Rules.preset(1),"undo slider gesture")
	ui.hand("Source")
	ui.choose(2)
	ui.toggle()
	ui.sliders[42].value=18.
	expect(ui.shown.values[13]==3 and ui.shown.values[42]==18,"right roll only")
	ui.switch_arm()
	ui.sliders[11].value=55.
	expect(not controller.reason.is_empty() and ui.shown.values[11]==4,"blocked edit resets slider")
	ui.choose(3)
	ui.trim_digit(0)
	ui.sliders[15].value=23
	expect(ui.shown.values[15]==23 and ui.shown.values[44]==20,"left index trim")
	ui.trim_digit(0)
	ui.sliders[0].value=8.
	expect(absf(ui.shown.values[15]-24.56)<.001,"linked hinges "+controller.reason)
	ui.switch_arm()
	ui.toggle()
	ui.hand("Shaft")
	expect(ui.shown.shaft and not ui.sliders[0].editable,"fixed shaft "+controller.reason)
	ui.hand("Relaxed")
	ui.preset(1)
	ui.set_start()
	ui.preset(2)
	ui.prepare()
	ui.seek(ui.frames.size()*.5)
	var mid:float=ui.shown.values[37]
	ui.choose(0)
	ui.sliders[4].value=1.
	expect(is_equal_approx(ui.shown.values[37],mid) and mid<52. and mid>32.,"edit from scrubbed pose")
	ui.preset(0)
	ui.set_start()
	ui.choose(1)

func views()->void:
	exercise_panel()
	ui.preset(2)
	ui.prepare()
	expect(ui.frames.size()>1,"studio path "+controller.reason)
	ui.seek(ui.frames.size()-1)
	save(await capture(),"studio",165)
	ui.hide()
	var sheet:=Image.create_empty(1600,940,false,Image.FORMAT_RGB8)
	for i in 8:
		var k:int=[0,1,2,3,4,4,2,5][i]
		ui.preset(k)
		expect(controller.reason=="","display "+Rules.NAMES[k]+" "+controller.reason)
		figure.look(Vector3(0,(1.075 if k==3 else .94) if k!=4 else .73,-.08),[16.,48.,-65.,29.,8.,87.,16.,-27.][i],7.,1.75 if k==4 else (2.34 if k==3 else 2.12))
		var img:=await capture()
		for key in ui.shown.bones:
			var actual:=figure.skeleton.get_bone_global_pose(figure.ids[key])
			var wanted:Transform3D=ui.shown.bones[key]
			expect(actual.origin.distance_to(wanted.origin)<.00001 and actual.basis.is_equal_approx(wanted.basis),"skin pose "+key)
		for side in 2:
			var socket:=figure.skeleton.get_bone_global_pose(figure.ids["Hand_"+Rules.SOCKET[side]])
			expect(socket.origin.distance_to(figure.palms[side].position)<.00001,"fitted wrist to skin")
		var tile:=img.get_region(Rect2i(294,0,612,720))
		tile.resize(400,470,Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(tile,Rect2i(0,0,400,470),Vector2i(i%4*400,i/4*470))
	save(sheet,"body",210)
	ui.preset(5)
	var study:=Image.create_empty(1400,1120,false,Image.FORMAT_RGB8)
	figure.floor_model.hide()
	for child in figure.skeleton.get_parent().find_children("*","MeshInstance3D",true,false):child.hide()
	for row in 4:
		var side:=row%2
		ui.hand("Source" if row<2 else "Shaft")
		expect(controller.reason.is_empty(),"grip "+controller.reason)
		figure.palms[side].show()
		figure.palms[1-side].hide()
		for col in 5:
			figure.close_hand(ui.shown,side,col)
			var img:=await capture()
			var tile:=img.get_region(Rect2i(240,0,720,720))
			tile.resize(280,280,Image.INTERPOLATE_LANCZOS)
			study.blit_rect(tile,Rect2i(0,0,280,280),Vector2i(col*280,row*280))
	save(study,"hands",270)

var movie:Array[PackedByteArray]=[]

func record_frame(hold:=1)->void:
	var img:=await capture()
	var data:=img.save_jpg_to_buffer(.92)
	for i in hold:movie.append(data)

func shot(caption:String,description:String,tab:int,angle:float,close:float,lines:bool)->void:
	ui.title.text=caption
	ui.sample_text.text="Half speed     /     "+description
	ui.orbit=angle
	ui.guides=lines
	ui.camera_tab=int(close>0.)
	ui.zoom=close if close>0. else 1.
	ui.choose(tab)
	ui.redraw()

func record_path(caption:String,target:Dictionary)->void:
	if failures:return
	var first:=ui.shown
	ui.start_key=first
	expect(controller.edit(target.values,target.shaft),caption+" target "+controller.reason)
	ui.prepare()
	expect(ui.frames.size()>1,caption+" path "+controller.reason)
	if failures:return
	ui.title.text=caption
	ui.transport.text="Pause"
	for i in ui.frames.size():
		ui.seek(i)
		await record_frame()
	ui.transport.text="Play"
	await record_frame(6)

func pose(k:int,shaft:=false)->Dictionary:
	var a:=Rules.preset(k)
	if shaft:
		for side in 2:
			for i in range(3,24):a[Rules.offset(side)+5+i]=controller.shaft_angles[i]
	return {"values":a,"shaft":shaft}

func preview()->void:
	shot("01    Stand and reach","Follow the shoulder, elbow and wrist",1,63.,0.,true)
	await record_frame(12)
	await record_path("01    Stand and reach",pose(1))
	await record_path("01    Stand and reach",pose(2))
	if failures:return
	var stable:=ui.shown
	ui.sliders[37].value=58.
	expect(ui.shown==stable and controller.reason.contains("reach"),"demonstrate invalid reach")
	ui.title.text="Reach limit    /    Last safe pose"
	ui.sample_text.text="The attempted reach was blocked. The arm keeps its length."
	await record_frame(38)
	shot("02    Raise and lower","Shoulder lift follows the reach",1,27.,0.,false)
	await record_path("02    Raise and lower",pose(3))
	await record_path("02    Raise and lower",pose(1))
	shot("03    Crouch and rise","The pelvis moves back and both feet stay planted",0,91.,0.,true)
	await record_path("03    Crouch and rise",pose(4))
	await record_path("03    Crouch and rise",pose(1))
	ui.toggle()
	shot("04    Forearm and wrist","Independent right arm",2,64.,1.24,false)
	var turn:=pose(1)
	turn.values[40]=-17
	turn.values[41]=8
	turn.values[42]=-35
	await record_path("04    Forearm and wrist",turn)
	turn.values[40]=19
	turn.values[41]=-9
	turn.values[42]=39
	await record_path("04    Forearm and wrist",turn)
	await record_path("04    Forearm and wrist",pose(1))
	shot("05    Curl and release","Open hand to curled fingers and back",3,87.,1.88,false)
	ui.hand("Open")
	var unfolded:=ui.shown
	await record_frame(8)
	var curl:=pose(1)
	var shape:=Rules.Hand.preset("Curl")
	for k in range(3,24):curl.values[40+k]=shape[k]
	await record_path("05    Curl and release",curl)
	await record_path("05    Curl and release",unfolded)
	if failures:return
	ui.toggle()
	ui.hand("Shaft")
	expect(ui.shown.shaft,"closed hand "+controller.reason)
	shot("06    Power grip","Separate closed mesh   /   Both hands",1,57.,1.15,false)
	await record_frame(14)
	await record_path("06    Power grip",pose(2,true))
	await record_path("06    Power grip",pose(5,true))
	if failures:return
	await record_frame(14)
	print("CONTROL encode frames ",movie.size())
	expect(movie.size()<=720,"preview duration")
	if failures:return
	var path:=ProjectSettings.globalize_path("res://authoring/survivor_controls/encode.py")
	var job:=OS.execute_with_pipe("py.exe",PackedStringArray(["-3","-B",path]))
	expect(not job.is_empty(),"preview encoder")
	if failures:return
	var io:FileAccess=job.stdio
	io.store_32(movie.size())
	for jpeg in movie:
		io.store_32(jpeg.size())
		if not io.store_buffer(jpeg):
			expect(false,"JPEG stream")
			io.close()
			return
	var length:=io.get_32()
	var out:=PackedByteArray()
	while out.size()<length and length<=2190*1024:
		var data:=io.get_buffer(mini(32768,length-out.size()))
		if data.is_empty():break
		out.append_array(data)
	io.close()
	if out.size()!=length or length<32 or out.slice(4,8).get_string_from_ascii()!="ftyp":
		expect(false,"encoder "+out.slice(0,700).get_string_from_utf8())
		return
	var file:=FileAccess.open(directory.path_join("preview.mp4"),FileAccess.WRITE)
	expect(file!=null and file.store_buffer(out),"save preview")
	print("CONTROL preview frames ",movie.size()," bytes ",length)
