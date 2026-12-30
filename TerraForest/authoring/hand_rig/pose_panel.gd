# SPDX-License-Identifier: 0BSD
extends Control
const C=preload("hand_controls.gd")
const Stage=preload("pose_stage.gd")
const Session=preload("pose_session.gd")
const INK:="ebf0f3"
const SOFT:="a8bccb"
const MINT:="7ce1c4"
var stage:Stage
var pair:Session
var side:=1
var digit:=0
var link:=true
var status:Label
var sliders:Array[HSlider]=[]
var readings:Array[Label]=[]
var names:Array[Label]=[]
var hand_buttons:Array[Button]=[]
var view_buttons:Array[Button]=[]
var reference_buttons:Array[Button]=[]
var mirror:Button
var skeleton:Button
var size_button:Button
var pose_title:Label
var selection:OptionButton
var moved:=false
var dragging:=false
var interactive:=false

func box(color:String)->StyleBoxFlat:
	var style:=StyleBoxFlat.new()
	style.bg_color=Color(color)
	style.set_corner_radius_all(5)
	return style

func place(widget:Control,x:int,y:int,w:int,h:int)->void:
	add_child(widget)
	widget.position=Vector2(x,y)
	widget.size=Vector2(w,h)

func caption(s:String,x:int,y:int,w:int,pt:=15,color:=INK)->Label:
	var label:=Label.new()
	label.text=s
	label.add_theme_font_size_override("font_size",pt)
	label.add_theme_color_override("font_color",Color(color))
	label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	place(label,x,y,w,26)
	return label

func button(s:String,x:int,y:int,w:int,action:Callable)->Button:
	var b:=Button.new()
	b.text=s
	b.add_theme_font_size_override("font_size",14)
	b.add_theme_stylebox_override("normal",box("2b3a47"))
	b.add_theme_stylebox_override("hover",box("41596a"))
	b.add_theme_stylebox_override("pressed",box("276051"))
	b.add_theme_color_override("font_pressed_color",Color(MINT))
	b.pressed.connect(action)
	place(b,x,y,w,34)
	return b

func row(texts:Array,x:int,y:int,w:int,action:Callable)->Array[Button]:
	var buttons:Array[Button]=[]
	for i in texts.size():
		var b:=button(texts[i],x+(w+5)*i,y,w,action.bind(i))
		b.toggle_mode=true
		buttons.append(b)
	return buttons

func setup(world:Stage,attended:bool)->void:
	stage=world
	pair=world.pair
	interactive=attended
	var panel:=ColorRect.new()
	panel.color=Color("111b24")
	place(panel,940,0,340,720)
	caption("SURVIVOR    /    HAND STUDY",28,16,480,14,MINT)
	pose_title=caption("Source",27,47,610,25)
	reference_buttons=row(["Pose","05B","Shaft"],600,22,99,choose_reference)
	view_buttons=row(Stage.LOOKS,28,655,91,choose_view)
	skeleton=button("Joints",528,655,101,toggle_guide)
	skeleton.toggle_mode=true
	size_button=button("Zoom",636,655,92,toggle_zoom)
	size_button.toggle_mode=true
	button("Undo",735,655,80,step_back)
	button("Reset",822,655,90,reset)
	var footer:=ColorRect.new()
	footer.color=Color("111b24ed")
	place(footer,0,594,940,126)
	move_child(footer,0)
	status=caption("",29,605,880,16,MINT)
	caption("Pose controls",962,16,280,21)
	hand_buttons=row(["Left","Right"],962,58,87,choose_hand)
	mirror=button("Link hands",1147,58,110,toggle_link)
	mirror.toggle_mode=true
	caption("STARTING POSE",962,107,275,13,SOFT)
	for i in C.PRESETS.size():
		button(C.PRESETS[i],962+100*(i%3),141+39*(i/3),95,choose_pose.bind(i))
	button("Fit bar",1162,180,95,fit_bar)
	selection=OptionButton.new()
	for name in C.DIGITS:selection.add_item(name)
	selection.item_selected.connect(choose_digit)
	place(selection,962,233,295,36)
	for i in 9:
		var y:=279+35*i+(42 if i>=5 else 0)
		if i==5:caption("WRIST AND PALM",962,y-36,280,13,SOFT)
		names.append(caption("",962,y,112,14,SOFT))
		var slider:=HSlider.new()
		slider.value_changed.connect(change.bind(i))
		slider.drag_started.connect(start_drag)
		slider.drag_ended.connect(end_drag)
		place(slider,1070,y+3,130,21)
		sliders.append(slider)
		var reading:=caption("",1203,y,54,14)
		reading.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		readings.append(reading)
	button("Open pose",962,661,144,file_dialog.bind(false))
	button("Save pose",1112,661,145,file_dialog.bind(true))
	refresh("Fitted survivor GLB   /   05B")

func start_drag()->void:
	dragging=true
	moved=false

func end_drag(_changed:bool)->void:
	dragging=false

func change(value:float,slot:int)->void:
	var a:Array=pair.hands[side].controls.duplicate()
	if slot==0:
		# Adjust relative to the accepted angles. Keep the artist's knuckle
		# trim, spread and thumb placement when grabbing the linked slider.
		var j:=4+digit*4
		var goal:=C.REST.duplicate()
		C.curl(goal,digit,1.)
		var t:=inverse_lerp(C.REST[j+1],goal[j+1],a[j+1])
		for k in (3 if digit<4 else 4):
			var span:=C.limits(j+k)
			a[j+k]=clampf(a[j+k]+(value/100.-t)*(goal[j+k]-C.REST[j+k]),span.x,span.y)
	else:a[channel(slot)]=value
	if pair.edit(side,a,link,not dragging or not moved):
		moved=true
		stage.mode=0
		refresh("Pose valid")
	else:refresh("",true)

func channel(slot:int)->int:
	return slot-5 if slot>=5 else 4+4*digit+slot-1

func choose_digit(i:int)->void:
	digit=i
	refresh()

func choose_reference(i:int)->void:
	stage.mode=i
	refresh()

func choose_hand(i:int)->void:
	side=i
	stage.active=i
	refresh()

func choose_view(i:int)->void:
	stage.view=i
	refresh()

func toggle_guide()->void:
	stage.guides=not stage.guides
	stage.mode=0
	refresh()

func toggle_zoom()->void:
	stage.zoom=1.48 if stage.zoom==1. else 1.
	refresh()

func toggle_link()->void:
	link=not link
	if link and not pair.edit(side,pair.hands[side].controls,true):
		link=false
		refresh("",true)
		return
	refresh()

func choose_pose(i:int)->void:
	var a:=C.preset(C.PRESETS[i])
	var values:=pair.state()
	values[side]=a
	if link or pair.bar:values[1-side]=a
	finish(pair.apply_pair(values,false),C.PRESETS[i]+" pose")

func fit_bar()->void:
	finish(pair.grasp(),"20 mm bar    /    Palm and finger contact")

func reset()->void:
	finish(pair.apply_pair([C.REST,C.REST],false),"Fitted survivor GLB   /   05B")

func step_back()->void:
	finish(pair.undo(),"Previous pose restored")

func finish(success:bool,message:String)->void:
	if success:
		stage.mode=0
		if pair.hands[0].controls!=pair.hands[1].controls:link=false
	refresh(message,not success)

func refresh(message:="",blocked:=false)->void:
	var a:Array=pair.hands[side].controls
	var start:=4+digit*4
	for i in sliders.size():
		var slider:=sliders[i]
		var j:=channel(i)
		var span:=Vector2(0,100) if i==0 else C.limits(j)
		var amount:=float(a[j])
		var title:String
		if i==0:
			title="Linked curl"
			var ref:=C.REST.duplicate()
			C.curl(ref,digit,1.)
			amount=clampf(inverse_lerp(C.REST[start+1],ref[start+1],a[start+1]),0.,1.)*100.
		elif i>=5:title=C.CHANNELS[j]
		else:title=(C.THUMB if digit==4 else C.FINGER)[i-1]
		names[i].text=title
		slider.set_block_signals(true)
		slider.min_value=span.x
		slider.max_value=span.y
		slider.step=.1
		slider.value=amount
		slider.set_block_signals(false)
		readings[i].text=str(snappedf(amount,.1))+("%" if i==0 else "°")
	for i in 2:hand_buttons[i].set_pressed_no_signal(side==i)
	for i in view_buttons.size():view_buttons[i].set_pressed_no_signal(stage.view==i)
	for i in 3:reference_buttons[i].set_pressed_no_signal(stage.mode==i)
	mirror.set_pressed_no_signal(link)
	skeleton.set_pressed_no_signal(stage.guides and stage.mode==0)
	size_button.set_pressed_no_signal(stage.zoom>1.)
	pose_title.text=["Handle fit" if pair.bar else "Editable pose","05B reference","Shaft reference"][stage.mode]
	status.add_theme_color_override("font_color",Color("ffb28c" if blocked else MINT))
	if blocked:status.text="Edit blocked    /    "+pair.reason+"    /    Last valid pose kept"
	elif stage.mode!=0:status.text="Reference only    /    Your pose is preserved"
	else:status.text=message if message else ("Hands linked" if link else "Independent hands")
	stage.update_view()

func file_dialog(write:bool)->void:
	if not interactive:return
	var dialog:=FileDialog.new()
	dialog.access=FileDialog.ACCESS_FILESYSTEM
	dialog.file_mode=FileDialog.FILE_MODE_SAVE_FILE if write else FileDialog.FILE_MODE_OPEN_FILE
	dialog.filters=PackedStringArray(["*.json ; Survivor hand pose"])
	dialog.current_dir=OS.get_user_data_dir()
	if write:dialog.current_file="survivor-pose.json"
	add_child(dialog)
	dialog.file_selected.connect(on_file.bind(write))
	dialog.visibility_changed.connect(func():
		if not dialog.visible:dialog.queue_free())
	dialog.popup_centered(Vector2i(700,480))

func on_file(path:String,write:bool)->void:
	if write:
		var f:=FileAccess.open(path,FileAccess.WRITE)
		if f and f.store_string(pair.serialize()):
			f.close()
			refresh("Pose saved")
		else:refresh("Could not save pose")
		return
	var f:=FileAccess.open(path,FileAccess.READ)
	if not f or f.get_length()>16384:
		refresh("Could not read pose")
		return
	finish(pair.restore(f.get_as_text()),"Pose loaded")
