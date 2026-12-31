# SPDX-License-Identifier: 0BSD
# Local authoring UI. Events originate only from this scene's controls.
extends Control
const Rules=preload("motion.gd")
const Controls=preload("controller.gd")
const Figure=preload("figure.gd")
const INK=Color("f1f3f5")
const SOFT=Color("adc1d1")
const GREEN=Color("7de2c4")
const GOLD=Color("ffbf7e")
const RIGHT_EDGE=790.
var studio:Figure
var model:Controls
var active:=1
var linked:=true
var guides:=true
var live:=false
var page:=0
var orbit:=34.
var zoom:=1.
var note:Label
var status:Label
var title:Label
var rows:=VBoxContainer.new()
var sliders:={}
var fields:={}
var lock:=false
var start_key:Dictionary
var frames:Array=[]
var playing:=false
var cursor:=0.
var scrub:=HSlider.new()
var shown:Dictionary
var drag:=-1
var drag_plane:Plane
var drag_offset:=Vector3.ZERO
var previous:Dictionary
var camera_tab:=0
var sample_text:Label
var elapsed_text:Label
var pages:Array[Button]=[]
var hand_select:Button
var links:Button
var transport:Button
var trims:Array[Button]=[]
var detail:=-1

func label_at(t:String,x:int,y:int,w:int,size_px:int,color:Color)->Label:
	var l:=Label.new()
	l.text=t
	l.position=Vector2(x,y)
	l.size=Vector2(w,size_px+8)
	l.add_theme_font_size_override("font_size",size_px)
	l.add_theme_color_override("font_color",color)
	l.mouse_filter=MOUSE_FILTER_IGNORE
	add_child(l)
	return l

func button(t:String,x:int,y:int,w:int,act:Callable)->Button:
	var b:=Button.new()
	b.text=t
	b.position=Vector2(x,y)
	b.size=Vector2(w,31)
	b.add_theme_font_size_override("font_size",14)
	for k in ["normal","hover","pressed","disabled","focus"]:
		var style:=StyleBoxFlat.new()
		style.bg_color=Color("2a3b4b") if k=="normal" else Color("3c5664")
		if k=="focus":style.draw_center=false
		style.set_corner_radius_all(5)
		b.add_theme_stylebox_override(k,style)
	b.pressed.connect(act)
	add_child(b)
	return b

func setup(world:Figure,controller:Controls,attended:bool)->void:
	studio=world
	model=controller
	live=attended
	size=Vector2(1200,720)
	start_key=model.current
	var pane:=ColorRect.new()
	pane.color=Color("141e29")
	pane.position=Vector2(RIGHT_EDGE,0)
	pane.size=Vector2(410,720)
	add_child(pane)
	label_at("SURVIVOR    /    POSE STUDIO",23,14,385,15,GREEN)
	title=label_at("Rest",22,39,480,26,INK)
	button("Orbit",527,19,66,func():camera_tab=0; redraw())
	button("Wrist",601,19,68,func():camera_tab=1; redraw())
	button("Guides",677,19,85,func():guides=not guides; queue_redraw())
	label_at("01    BODY  &  REACH",811,14,351,15,GREEN)
	for k in Rules.NAMES.size():
		button(Rules.NAMES[k],811+(k%3)*126,44+(k/3)*36,118,preset.bind(k))
	hand_select=button("Right arm",811,128,116,switch_arm)
	links=button("Linked",936,128,116,toggle)
	button("Undo",1061,128,116,undo)
	for i in 4:
		pages.append(button(["Body","Arm","Wrist","Digits"][i],811+93*i,174,88,choose.bind(i)))
	rows.position=Vector2(811,220)
	rows.size=Vector2(367,260)
	rows.add_theme_constant_override("separation",7)
	add_child(rows)
	for k in 5:
		trims.append(button(Rules.Hand.DIGITS[k],811+75*k,421,70,trim_digit.bind(k)))
	label_at("02    HAND SHAPE",811,468,340,15,GREEN)
	for k in 6:
		var name_:String=["Source","Open","Relaxed","Curl","Point","Shaft"][k]
		button(name_,811+(k%3)*126,495+(k/3)*36,118,hand.bind(name_))
	note=label_at("",811,579,366,15,SOFT)
	note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	note.size.y=72
	button("Copy pose",811,669,177,copy)
	button("Paste pose",1000,669,177,paste)
	status=label_at("",23,580,744,16,INK)
	sample_text=label_at("Drag wrists to pose   /   Right-drag to orbit   /   Wheel to zoom",23,607,750,14,SOFT)
	button("Set start",23,663,99,set_start)
	button("Build path",132,663,111,prepare)
	transport=button("Play",253,663,79,play)
	scrub.position=Vector2(350,665)
	scrub.size=Vector2(291,28)
	scrub.min_value=0.
	scrub.step=1.
	scrub.value_changed.connect(seek)
	add_child(scrub)
	elapsed_text=label_at("0.00 s",662,663,124,16,GREEN)
	choose(1)
	update()
	set_process(live)

func trim_digit(k:int)->void:
	choose(3,-1 if detail==k else k)

func choose(i:int,digit:=-1)->void:
	page=i
	detail=digit
	for k in trims.size():
		trims[k].visible=page==3
		trims[k].add_theme_color_override("font_color",GREEN if detail==k else SOFT)
	for tab in pages.size():pages[tab].add_theme_color_override("font_color",GREEN if i==tab else SOFT)
	for child in rows.get_children():
		rows.remove_child(child)
		child.queue_free()
	sliders.clear()
	fields.clear()
	var j:=Rules.offset(active)
	var slots:Array=[range(6),range(j,j+5),range(j+5,j+9),range(5)][i]
	if detail>=0:slots=range(j+9+4*detail,j+13+4*detail)
	for index in slots:
		var line:=HBoxContainer.new()
		line.custom_minimum_size=Vector2(366,31)
		rows.add_child(line)
		var caption:=Label.new()
		caption.custom_minimum_size.x=125
		caption.add_theme_font_size_override("font_size",14)
		caption.text=Rules.Hand.DIGITS[index]+" curl" if i==3 and detail<0 else Rules.label(index).trim_prefix("Left ").trim_prefix("Right ")
		if detail>=0:caption.text=caption.text.trim_prefix(Rules.Hand.DIGITS[detail]+" ")
		line.add_child(caption)
		var bar:=HSlider.new()
		var ends:=Rules.span(index) if i!=3 or detail>=0 else Vector2(0,100)
		bar.min_value=ends.x
		bar.max_value=ends.y
		bar.step=1.
		bar.custom_minimum_size.x=176
		line.add_child(bar)
		bar.value_changed.connect(adjust.bind(index))
		bar.drag_started.connect(begin_edit)
		bar.drag_ended.connect(finish_edit)
		sliders[index]=bar
		var field:=Label.new()
		field.custom_minimum_size.x=52
		field.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		field.add_theme_font_size_override("font_size",14)
		field.add_theme_color_override("font_color",GREEN)
		line.add_child(field)
		fields[index]=field
	refresh()
	if not shown.is_empty():hint()

func hint()->void:
	if model.current.shaft:message("Power grip uses a separate mesh for both hands. Choose Source to edit curls.",false)
	elif page==3:message("Select a finger below the sliders to trim each joint. Select it again to return to curls.",false)
	else:message("Set a start pose, choose a destination, then build the path to check every frame.",false)

func begin_edit()->void:
	playing=false
	transport.text="Play"
	previous=model.current

func finish_edit(_changed:bool)->void:
	if previous and previous.values!=model.current.values:
		model.history.append(previous)
		if model.history.size()>48:model.history.pop_front()
	previous={}
	refresh()

func toggle()->void:
	linked=not linked
	links.text="Linked" if linked else "Separate"

func switch_arm()->void:
	active=1-active
	hand_select.text="Right arm" if active else "Left arm"
	choose(page,detail)
	show_frame(shown)

func refresh()->void:
	lock=true
	var f:Dictionary=model.current if shown.is_empty() else shown
	for i in sliders:
		var value:float=f.values[i]
		sliders[i].editable=not (f.shaft and (page==3 or i==Rules.offset(active)+8))
		if page==3 and detail<0:
			var j:int=Rules.offset(active)+9+i*4
			var base:float=Rules.Hand.REST[4+i*4]
			value=clampf(inverse_lerp(base,41. if i==4 else 77., f.values[j])*100.,0.,100.)
		sliders[i].value=value
		fields[i].text=str(roundi(value))+("%" if (page==3 and detail<0) or i==0 else ("" if Rules.channel(i) in [6,7,8] else "°"))
	lock=false

func adjust(value:float,i:int)->void:
	if lock:return
	var a:Array=shown.values.duplicate()
	if page==3 and detail<0:
		if shown.shaft:return
		for side in 2:
			if not linked and side!=active:continue
			var j:=Rules.offset(side)+5
			var finger:=a.slice(j,j+24)
			Rules.Hand.curl(finger,i,value*.01)
			for k in 4:a[j+4+4*i+k]=finger[4+4*i+k]
	else:
		a[i]=value
		if i>=6 and linked:a[Rules.offset(1-active)+i-Rules.offset(active)]=value
	update(model.edit(a,shown.shaft,previous.is_empty()))

func preset(index:int)->void:
	var a:=Rules.preset(index)
	for side in 2:
		var j:=Rules.offset(side)+8
		for k in 21:a[j+k]=shown.values[j+k]
	if model.edit(a,shown.shaft):
		title.text=Rules.NAMES[index]
	update()

func hand(pose:String)->void:
	update(model.fingers(pose,active,linked,shown))

func undo()->void:
	update(model.undo())

func copy()->void:
	if live:
		DisplayServer.clipboard_set(Controls.serialize(shown))
		message("Pose copied. Paste into the studio to restore it.",false)

func paste()->void:
	if live:update(model.restore(DisplayServer.clipboard_get()))

func message(t:String,bad:bool)->void:
	note.text=t
	note.add_theme_color_override("font_color",GOLD if bad else SOFT)

func update(ok:=true)->void:
	playing=false
	transport.text="Play"
	if ok:
		frames.clear()
		cursor=0.
		elapsed_text.text="0.00 s"
		scrub.set_value_no_signal(0)
		scrub.max_value=0.
		hint()
	else:message(model.reason,true)
	show_frame(model.current if ok else shown)

func show_frame(f:Dictionary)->void:
	shown=f
	studio.display(f)
	var hand_:Dictionary=f.arms[active]
	var wrist:=rad_to_deg(hand_.wrist.basis.y.angle_to(hand_.tip-hand_.elbow))
	status.text="%s arm     /     Elbow  %d°      Reach  %d%%      Wrist  %d°      Shoulder  %d°      Knee  %d°"%["Right" if active else "Left",roundi(hand_.bend),roundi(hand_.reach*100.),roundi(wrist),roundi(hand_.lift),roundi(f.legs[active].bend)]
	status.add_theme_color_override("font_color",GOLD if hand_.reach>.97 or wrist>44. or hand_.bend>128. else INK)
	refresh()
	redraw()

func redraw()->void:
	var rise:=maxf(0.,maxf(shown.arms[0].palm.y,shown.arms[1].palm.y)-1.69)
	var centre:=Vector3(0,.765+.41*rise,0)
	if camera_tab:centre=shown.arms[active].tip
	studio.look(centre,orbit,10.,(.78 if camera_tab else 3.06+1.6*rise)/zoom,.285)
	queue_redraw()

func set_start()->void:
	if not model.edit(shown.values,shown.shaft):
		update(false)
		return
	start_key=model.current
	update()
	message("Start recorded. Move the controls to set the end.",false)

func prepare()->void:
	playing=false
	transport.text="Play"
	frames=model.path(start_key,model.current)
	if frames.is_empty():
		message(model.reason,true)
		return
	scrub.max_value=frames.size()-1
	seek(0.)
	message("%d frames checked at 60 Hz. Scrub or play the transition."%frames.size(),false)

func play()->void:
	if frames.is_empty():prepare()
	if frames.is_empty():return
	if not playing and cursor>=frames.size()-1:seek(0.)
	playing=not playing
	transport.text="Pause" if playing else "Play"

func seek(t:float)->void:
	if frames.is_empty():return
	cursor=clampf(t,0.,frames.size()-1.)
	var index:=roundi(cursor)
	scrub.set_value_no_signal(index)
	elapsed_text.text="%.2f s"%(cursor/Controls.FPS)
	show_frame(frames[index])

func _process(dt:float)->void:
	if playing:
		seek(cursor+dt*Controls.FPS)
		if cursor>=frames.size()-1:
			playing=false
			transport.text="Play"

func project(at:Vector3)->Vector2:
	return studio.camera.unproject_position(at)

func _draw()->void:
	if shown.is_empty():return
	draw_rect(Rect2(0,0,RIGHT_EDGE,90),Color("141e29c2"))
	draw_rect(Rect2(0,566,RIGHT_EDGE,154),Color("141e29e8"))
	if not guides:return
	for side in 2:
		var limb:Dictionary=shown.arms[side]
		var leg:Dictionary=shown.legs[side]
		var tint:=GREEN if side==active else GOLD
		for chain in [[leg.hip,leg.knee,leg.ankle],[limb.shoulder,limb.elbow,limb.tip,limb.palm],[shown.bones.Pelvis.origin,shown.bones.Chest.origin,limb.shoulder]]:
			var p:=project(chain[0])
			for i in range(1,chain.size()):
				var q:=project(chain[i])
				draw_line(p,q,Color(tint,.63),2.,true)
				draw_circle(p,3.,tint,true,-1.,true)
				p=q
		draw_arc(project(limb.tip),10.,0.,TAU,32,tint,2.,true)

func _gui_input(event:InputEvent)->void:
	if not live:return
	if event is InputEventMouseButton:
		if event.button_index==MOUSE_BUTTON_LEFT and not event.pressed:
			drag=-1
			finish_edit(false)
			return
		if not event.pressed or event.position.x>=RIGHT_EDGE:return
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			zoom=clampf(zoom*(1.12 if event.button_index==MOUSE_BUTTON_WHEEL_UP else .89),.65,2.4)
			redraw()
		elif event.button_index==MOUSE_BUTTON_LEFT and not camera_tab:
			for side in [active,1-active]:
				var wrist:Vector3=shown.arms[side].tip
				if project(wrist).distance_to(event.position)>20.:continue
				if active!=side:switch_arm()
				drag=side
				drag_plane=Plane(studio.camera.global_basis.z,wrist)
				drag_offset=studio.camera.project_position(event.position,3.5)-wrist
				begin_edit()
				break
	if event is InputEventMouseMotion:
		if event.button_mask&MOUSE_BUTTON_MASK_RIGHT:
			orbit+=event.relative.x*.45
			redraw()
		elif drag>=0 and event.button_mask&MOUSE_BUTTON_MASK_LEFT:
			var p:Vector3=drag_plane.project(studio.camera.project_position(event.position,3.5)-drag_offset)
			var delta:Vector3=shown.bones.Chest.basis.transposed()*(p-shown.arms[drag].shoulder)*100.
			var a:Array=shown.values.duplicate()
			for side in 2:
				if not linked and side!=drag:continue
				var j:=Rules.offset(side)
				a[j]=delta.x*(1 if drag else -1)
				a[j+1]=delta.y
				a[j+2]=-delta.z
			update(model.edit(a,shown.shaft,false))
