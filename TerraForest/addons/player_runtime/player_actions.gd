extends CanvasLayer
const Mouse=preload("res://addons/world_runtime/mouse_ownership.gd")
enum { FLY, OBJECTS, CONSOLE, DEVELOPMENT }
const OBJECTS_CARD:=Rect2(-190,-335,380,90)
const CONSOLE_CARD:=Rect2(-190,245,380,90)
const DEVELOPMENT_CARD:=Rect2(-190,350,380,90)
var game:Node
var menu:CanvasLayer
var opened:=false
var choice:=-1
var view:Control
var captions:=Control.new()
class Wheel extends Control:
	var radial:CanvasLayer
	func _draw()->void:radial.paint(self)
func _ready()->void:
	layer=46;view=Wheel.new();view.radial=self;view.mouse_filter=Control.MOUSE_FILTER_IGNORE;add_child(view);view.hide()
	get_viewport().size_changed.connect(view.queue_redraw)
	# Hover only changes the highlights. Keep the text until the next opening or resize.
	captions.mouse_filter=Control.MOUSE_FILTER_IGNORE
	view.add_child(captions)
	captions.draw.connect(_draw_captions)
	get_viewport().size_changed.connect(captions.queue_redraw)
func available()->bool:
	return game.app_focused and not game.loading_active and not game.shutdown_requested and game.terrain.world_ready and not menu.visible_ui() and not game.player_hud.inventory_open and not game.world_vehicle.driving
func cancel()->void:
	var restore:=opened;opened=false;choice=-1;menu.tilde_down=-1;menu.tilde_chord=false;view.hide()
	if restore and available():Mouse.set_mode(game,Input.MOUSE_MODE_CAPTURED)
func consume(event:InputEvent)->bool:
	if opened and event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_ESCAPE:cancel();return true
			KEY_1,KEY_F:choice=FLY;activate();return true
			KEY_2,KEY_O:choice=OBJECTS;activate();return true
			KEY_3:choice=CONSOLE;activate();return true
			KEY_4:choice=DEVELOPMENT;activate();return true
			KEY_F1:
				if not (event.shift_pressed or event.ctrl_pressed or event.alt_pressed or event.meta_pressed):
					choice=CONSOLE;activate()
				return true
	if opened and event is InputEventMouseButton:
		if event.pressed:
			if event.button_index==MOUSE_BUTTON_LEFT:_update_choice();activate()
			elif event.button_index==MOUSE_BUTTON_RIGHT:cancel()
		return true
	if not event is InputEventKey or event.echo or event.physical_keycode!=KEY_QUOTELEFT:return opened
	if event.pressed:
		if not available():return false
		menu.tilde_down=Time.get_ticks_msec();menu.tilde_chord=false;game._cancel_edit_input();view.show()
	elif menu.tilde_down>=0:
		if opened:_update_choice();activate()
		else:
			var tap:bool=not menu.tilde_chord;cancel()
			if tap:menu.toggle_developer()
	return true
func _process(_delta:float)->void:
	if menu.tilde_down<0:return
	if not available():cancel();return
	if not opened:
		view.queue_redraw()
		if menu.tilde_chord or Time.get_ticks_msec()-menu.tilde_down<350:return
		opened=true;game._clear_motion()
		captions.queue_redraw()
		if Mouse.set_mode(game,Input.MOUSE_MODE_VISIBLE):Input.warp_mouse(get_viewport().get_visible_rect().size*.5)
	var previous:=choice
	_update_choice()
	if previous!=choice:view.queue_redraw()
func _update_choice()->void:
	var offset:=view.get_global_mouse_position()-get_viewport().get_visible_rect().size*.5
	if offset.length_squared()<=220.0*220.0:choice=FLY
	elif OBJECTS_CARD.has_point(offset):choice=OBJECTS
	elif CONSOLE_CARD.has_point(offset):choice=CONSOLE
	elif DEVELOPMENT_CARD.has_point(offset):choice=DEVELOPMENT
	else:choice=-1
func activate()->void:
	# Transfer focus before cancel so the camera never recaptures between UIs.
	if choice==CONSOLE and available():menu.server_hud.open_console_from_wheel()
	var selected:=choice;cancel()
	if selected==FLY and available():menu.toggle_flight()
	elif selected==DEVELOPMENT and available():menu.toggle_developer()
	elif selected==OBJECTS and available():
		if not menu.developer: menu.toggle_developer()
		if menu.developer:
			game.object_inspector.enabled=true
			menu.developer_hud.displayed_slot=-1
			menu.activate_developer_slot(4); menu.developer_hud.hidden_by_user=false; menu.developer_hud.refresh()
func paint(canvas:Control)->void:
	var center:=get_viewport().get_visible_rect().size*.5
	if not opened:
		canvas.draw_arc(center,30,-PI*.5,-PI*.5+TAU*clampf(float(Time.get_ticks_msec()-menu.tilde_down)/350,0,1),32,Color("8ee0bc"),4,true);return
	canvas.draw_circle(center,190,Color(.015,.03,.035,.94))
	canvas.draw_arc(center,178,0,TAU,64,Color("8ce2bb") if choice==FLY else Color("45665a"),8,true)
	_card(canvas,center,OBJECTS_CARD,choice==OBJECTS)
	_card(canvas,center,CONSOLE_CARD,choice==CONSOLE)
	_card(canvas,center,DEVELOPMENT_CARD,choice==DEVELOPMENT)

func _card(canvas:Control,center:Vector2,rect:Rect2,selected:bool)->void:
	rect.position+=center
	canvas.draw_rect(rect,Color("31594c") if selected else Color("18332e"))
	if selected:canvas.draw_rect(rect,Color("8ce2bb"),false,3)

func _draw_captions()->void:
	if not opened:return
	var center:=get_viewport().get_visible_rect().size*.5
	var canvas:=captions
	var font:Font=ThemeDB.fallback_font
	canvas.draw_string(font,center+Vector2(-160,-24),"1 · Return to walking" if game.fly else "1 · Enable fly",HORIZONTAL_ALIGNMENT_CENTER,320,22,Color("daf4e7"))
	canvas.draw_string(font,center+Vector2(-160,18),"Release ~ or click to select",HORIZONTAL_ALIGNMENT_CENTER,320,16,Color("daf4e7"))
	canvas.draw_string(font,center+Vector2(-160,44),"Esc or right-click to cancel",HORIZONTAL_ALIGNMENT_CENTER,320,16,Color("c2d9cf"))
	_caption(center,OBJECTS_CARD,"2 · Objects / inspection","Then hold Alt to select nearby names")
	_caption(center,CONSOLE_CARD,"3 · Developer console","F1 shortcut · Type help for commands")
	_caption(center,DEVELOPMENT_CARD,"4 · Development mode","Turn off · Return to gameplay" if menu.developer else "Turn on · Switch to the development belt")

func _caption(center:Vector2,rect:Rect2,title:String,hint:String)->void:
	rect.position+=center
	var font:Font=ThemeDB.fallback_font
	captions.draw_string(font,rect.position+Vector2(0,40),title,HORIZONTAL_ALIGNMENT_CENTER,rect.size.x,22,Color("daf4e7"))
	captions.draw_string(font,rect.position+Vector2(0,65),hint,HORIZONTAL_ALIGNMENT_CENTER,rect.size.x,15,Color("c2d9cf"))
