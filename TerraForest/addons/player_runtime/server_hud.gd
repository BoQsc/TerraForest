# SPDX-License-Identifier: 0BSD
extends PanelContainer
## One focus owner for server chat and the local command console.
const Mouse=preload("res://addons/world_runtime/mouse_ownership.gd")
const Focus=preload("text_input_focus.gd")
const HELP:="help     Show commands\nplayers     List player IDs and roles\nsay <message>     Public chat logged by the host\nadmin add me | #ID | name     Grant admin access (owner)\nadmin remove me | #ID | name     Revoke access (owner)\nclear     Clear console output\nAdmins · F2 destinations, Ctrl + click on map, Esc → Developer\nTab → Dev Bag, Dev Shapes or Dev Spawner"
var menu:Node
var social:RefCounted
var _service:RefCounted
var title:=Label.new()
var server_tab:Button
var party_tab:Button
var _party:=false
var _shown_party:=false
var _drafts:Dictionary={}
var _unread:Dictionary={}
var _chat_style:=StyleBoxFlat.new()
var _chat:VBoxContainer
var _chat_entry:=LineEdit.new()
var log_view:=RichTextLabel.new()
var entry:LineEdit:
	get:return _drawer.entry if mode=="console" else _chat_entry
var _drawer:ConsoleView
var _slide:Tween
var console:=PackedStringArray(["Type help for commands."])
var mode:=""
const DISPLAY_SECONDS:=5.0
const FADE_IN:=0.18
const FADE_OUT:=0.8
var _remaining:=0.0
var _recent:=PackedStringArray()

func _ready()->void:
	menu=get_parent()
	for provider:Dictionary in menu.game.package_context.packages.entries("game.session"):
		if "social" in provider.value:
			_service=provider.value
			social=provider.value.social
			provider.value.developer_spawned.connect(menu.spawner.present_spawn)
			social.reset.connect(menu.spawner.clear_shared)
	if social!=null:
		social.message_received.connect(_message)
		social.party_message_received.connect(_message.bind(true))
		social.roster_changed.connect(_membership_changed)
		social.reset.connect(_reset)
		menu.game.player_hud.bind_roster(social)
		social.bind_markers(menu.game.map_markers)
	_chat_style.bg_color=Color(0.018,0.055,0.05,0.86)
	_chat_style.set_corner_radius_all(8)
	_chat_style.border_color=Color("69d4aa")
	_chat_style.border_width_left=3
	_chat_style.set_content_margin_all(14)
	add_theme_stylebox_override("panel",_chat_style)
	_chat=VBoxContainer.new()
	add_child(_chat)
	_chat.add_theme_constant_override("separation",8)
	var header:=HBoxContainer.new()
	header.custom_minimum_size.y=34
	header.add_theme_constant_override("separation",8)
	_chat.add_child(header)
	server_tab=_tab(header,false)
	party_tab=_tab(header,true)
	title.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color",Color("80e3bb"))
	title.add_theme_font_size_override("font_size",16)
	header.add_child(title)
	log_view.size_flags_vertical=Control.SIZE_EXPAND_FILL
	log_view.add_theme_font_size_override("normal_font_size",19)
	log_view.scroll_following=true
	log_view.bbcode_enabled=false
	_chat.add_child(log_view)
	Focus.configure(entry)
	entry.custom_minimum_size.y=42
	entry.max_length=180
	entry.text_submitted.connect(_submit)
	_chat.add_child(entry)
	hide()
	set_process(false)

func _reset()->void:
	_party=false
	_shown_party=false
	_drafts.clear()
	_unread.clear()
	console=PackedStringArray(["Type help for commands."])
	if _drawer!=null:_drawer.output.clear()
	log_view.clear()
	_close(is_inside_tree(),false,false)

func _tab(header:HBoxContainer,to_party:bool)->Button:
	var button:=Button.new()
	button.focus_mode=Control.FOCUS_NONE
	button.toggle_mode=true
	button.custom_minimum_size.x=88
	var selected:=StyleBoxFlat.new()
	selected.bg_color=Color("f7ce89" if to_party else "92e3c3")
	selected.set_corner_radius_all(5)
	button.add_theme_stylebox_override("pressed",selected)
	button.add_theme_stylebox_override("hover_pressed",selected)
	button.add_theme_color_override("font_pressed_color",Color("102622"))
	button.add_theme_color_override("font_hover_pressed_color",Color("102622"))
	button.pressed.connect(_switch.bind(to_party))
	header.add_child(button)
	return button

func _in_party()->bool:return social!=null and social.party(social.local_id())!=0

func _membership_changed()->void:
	if not _in_party():
		_drafts.erase(true)
		_unread.erase(true)
		if _shown_party:
			_shown_party=false
			log_view.clear()
			_close(true)
		_party=false
	_update_header()

func _update_header()->void:
	var typing:=mode=="chat"
	if server_tab!=null:
		server_tab.visible=typing
		party_tab.visible=typing
		server_tab.text="Server" + (" •" if _unread.has(false) else "")
		party_tab.text="Party" + (" •" if _unread.has(true) else "")
		server_tab.set_pressed_no_signal(not _party)
		party_tab.set_pressed_no_signal(_party)
		party_tab.disabled=not _in_party()
		party_tab.tooltip_text="Party members only" if not party_tab.disabled else "Join a party in Tab → Players first"
	if mode=="console":
		_drawer.show_world(social)
		return
	if typing:
		title.text="Tab switch   ·   Enter send" if _in_party() else "Enter send   ·   Esc cancel"
		entry.placeholder_text="Party members only" if _party else "Public chat  ·  Logged by the host"
	else:
		title.text=("PARTY CHAT" if _shown_party else "SERVER CHAT")+"     /     "+("T to reply" if _party==_shown_party else "T then Tab to reply")
	title.add_theme_color_override("font_color",Color("f7ce89" if _shown_party else "80e3bb"))

func _switch(to_party:bool)->void:
	if mode!="chat" or (to_party and not _in_party()):return
	if _party!=to_party:
		_drafts[_party]=entry.text
		_party=to_party
		_open_channel()
	else:
		_update_header()
		entry.grab_focus()

func _open_channel()->void:
	_unread.erase(_party)
	if _shown_party!=_party:_remaining=0
	_shown_party=_party
	if social==null or social.local_id()==0:_display(PackedStringArray(["Join or host a server to chat."]))
	else:_display(social.party_messages if _party else social.messages)
	entry.text=_drafts.get(_party,"")
	entry.caret_column=entry.text.length()
	entry.grab_focus()

func _layout()->void:
	_restore_chat()
	var expanded:=mode!=""
	position=Vector2(88,258)
	# Only the entry and its 8 px gap collapse. The transcript keeps the
	# same width, height and scroll position when play resumes.
	entry.visible=expanded
	size=Vector2(446,284 if expanded else 234)
	_update_header()
	mouse_behavior_recursive=Control.MOUSE_BEHAVIOR_ENABLED if expanded else Control.MOUSE_BEHAVIOR_DISABLED
	mouse_filter=Control.MOUSE_FILTER_STOP if expanded else Control.MOUSE_FILTER_IGNORE
	modulate.a=1
	show()

func _append_line(line:String,newline:bool)->void:
	if newline:log_view.newline()
	var split:=line.find("   ")
	if split>0:
		log_view.push_color(Color("f7ce89" if _shown_party else "92e3c3"))
		log_view.add_text(line.left(split))
		log_view.pop()
		line=line.substr(split)
	log_view.add_text(line)

func _display(lines:PackedStringArray)->void:
	_layout()
	if mode=="chat" and _remaining>0 and _recent==lines:return
	_recent=lines.duplicate()
	log_view.clear()
	log_view.scroll_following=true
	for index in lines.size():_append_line(lines[index],index>0)
	log_view.scroll_to_line(maxi(0,log_view.get_line_count()-1))

func _message(line:String,to_party:bool=false)->void:
	if mode=="console":return
	# Incoming traffic never changes the recipient of a reply or its draft.
	if mode=="chat" and to_party!=_party:
		_unread[to_party]=true
		_update_header()
		return
	var opacity:=modulate.a if _remaining>0 else 0.0
	if mode=="" and (_remaining<=0 or _shown_party!=to_party):
		_shown_party=to_party
		_display(PackedStringArray([line]))
	else:
		# Follow the tail only if the reader was already there. In particular
		# a delayed server echo must not pull them away from older messages.
		var bar:=log_view.get_v_scroll_bar()
		var offset:=bar.value
		var follow:=offset+bar.page>=bar.max_value-1
		log_view.scroll_following=follow
		if social!=null and _recent.size()>=social.HISTORY:
			offset=maxf(0,offset-log_view.get_paragraph_offset(1))
			log_view.remove_paragraph(0)
			_recent.remove_at(0)
		_append_line(line,not _recent.is_empty())
		_recent.append(line)
		if not follow:bar.value=offset
	if mode=="chat":return
	modulate.a=opacity
	_remaining=DISPLAY_SECONDS
	set_process(true)
	_process(0.0)

func _process(delta:float)->void:
	if menu.visible_ui() or menu.game.player_hud.inventory_open:
		hide()
		return
	_remaining=maxf(0.0,_remaining-delta)
	modulate.a=minf(move_toward(modulate.a,1.0,delta/FADE_IN),_remaining/FADE_OUT)
	visible=_remaining>0
	if not visible:
		_recent.clear()
		set_process(false)

func consume(event:InputEvent)->bool:
	if mode!="":
		if event is InputEventKey and event.pressed and not entry.has_focus():entry.grab_focus()
		if event is InputEventKey and event.physical_keycode in [KEY_ESCAPE,KEY_F1,KEY_TAB,KEY_ENTER,KEY_KP_ENTER] and not event.alt_pressed:
			if event.pressed and not event.echo:
				if event.physical_keycode in [KEY_ENTER,KEY_KP_ENTER]:_submit(entry.text)
				elif mode=="chat" and event.physical_keycode==KEY_TAB:_switch(not _party)
				else:_close(true)
			get_viewport().set_input_as_handled()
		return true # Other text and cursor events go to the GUI.
	if not event is InputEventKey or not event.pressed or event.echo or event.alt_pressed or event.ctrl_pressed or event.meta_pressed:return false
	if event.physical_keycode not in [KEY_T,KEY_F1,KEY_Y,KEY_N] or (event.shift_pressed and event.physical_keycode==KEY_F1):return false
	if Input.mouse_mode!=Input.MOUSE_MODE_CAPTURED or not _can_open():return false
	if event.physical_keycode in [KEY_Y,KEY_N]:
		var inviter:int=social.invitation(social.local_id()) if social!=null else 0
		if inviter==0:return false
		var reason:String=social.party_action("accept" if event.physical_keycode==KEY_Y else "decline",inviter)
		if not reason.is_empty():_message(reason)
		get_viewport().set_input_as_handled()
		return true
	get_viewport().set_input_as_handled()
	_begin_input("console" if event.physical_keycode==KEY_F1 else "chat")
	return true

func _can_open()->bool:
	var game:Node=menu.game
	return not (Focus.owns(get_viewport()) or menu.visible_ui() or menu.leaving_world or game.loading_active or game.shutdown_requested or not game.app_focused or game.player_hud.inventory_open or game.storage.opened)

func open_console_from_wheel()->void:
	# The solo wheel already owns the visible pointer.
	if menu.player_actions.opened and menu.game.motion_driver==null and _can_open():
		_begin_input("console")

func _begin_input(next_mode:String)->void:
	var game:Node=menu.game
	mode=next_mode
	set_process(false)
	game._clear_motion()
	game._cancel_edit_input()
	Mouse.set_mode(game,Input.MOUSE_MODE_VISIBLE)
	if mode=="console":
		_open_console()
	else:_open_channel()

func _open_console()->void:
	_remaining=0
	_recent.clear()
	_shown_party=false
	if _drawer==null:
		_drawer=ConsoleView.new()
		_drawer.hide()
		add_child(_drawer)
		_drawer.entry.text_submitted.connect(_submit)
		_drawer.close_button.pressed.connect(_close.bind(true))
		_drawer.action.pressed.connect(_run_action)
	if not _drawer.visible:
		_chat.hide()
		add_theme_stylebox_override("panel",_drawer.style)
		_drawer.show()
		set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
		set_anchor_and_offset(SIDE_BOTTOM,0.25,0)
		position.y=-size.y
	mouse_behavior_recursive=Control.MOUSE_BEHAVIOR_ENABLED
	mouse_filter=Control.MOUSE_FILTER_STOP
	modulate.a=1
	_drawer.show_world(social)
	_drawer.display(console)
	show()
	entry.grab_focus()
	_animate_console(true)

func _run_action()->void:
	if mode=="console":_submit("help" if entry.text.strip_edges().is_empty() else entry.text)

func _animate_console(opening:bool)->void:
	if _slide!=null:_slide.kill()
	_slide=create_tween().set_trans(Tween.TRANS_CUBIC)
	_slide.set_ease(Tween.EASE_OUT if opening else Tween.EASE_IN)
	_slide.tween_property(self,"position:y",0.0 if opening else -size.y,0.245 if opening else 0.17)
	if not opening:_slide.tween_callback(hide)

func _restore_chat()->void:
	if _drawer==null or not _drawer.visible:return
	if _slide!=null:_slide.kill()
	_drawer.hide()
	_chat.show()
	add_theme_stylebox_override("panel",_chat_style)
	set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)

func _close(restore:bool,keep_transcript:bool=false,animate:bool=true)->void:
	var opened:=mode!=""
	var closing_console:=mode=="console" and restore and animate
	if mode=="chat":_drafts.erase(_party)
	if entry.is_inside_tree():entry.release_focus()
	entry.clear()
	mode=""
	if keep_transcript and not _recent.is_empty():
		_remaining=DISPLAY_SECONDS
		_layout()
		set_process(true)
	else:
		_remaining=0
		_recent.clear()
		set_process(false)
		if closing_console:
			mouse_behavior_recursive=Control.MOUSE_BEHAVIOR_DISABLED
			mouse_filter=Control.MOUSE_FILTER_IGNORE
			_animate_console(false)
		else:
			hide()
			_restore_chat()
	if opened and restore and menu.game.app_focused and not menu.visible_ui() and not menu.game.shutdown_requested:
		Mouse.set_mode(menu.game,Input.MOUSE_MODE_CAPTURED)

func _submit(value:String)->void:
	var line:=value.strip_edges()
	entry.clear()
	if mode=="chat":
		var error:="" if line.is_empty() else _say(line,_party)
		if not error.is_empty():_message(error,_party)
		_close(true,not line.is_empty())
		return
	if mode!="console":return
	if line=="clear":console.clear()
	elif not line.is_empty():
		console.append("›  "+line)
		var output:=_command(line)
		if not output.is_empty():console.append(output)
		while console.size()>48:console.remove_at(0)
	_drawer.display(console,line.get_slice(" ",0).to_lower()=="help")
	entry.grab_focus()

func _say(value:String,to_party:bool=false)->String:return social.send(value,to_party) if social!=null else "No active server."
func _command(line:String)->String:
	var args:=line.split(" ",false,2)
	match args[0].to_lower():
		"help":return HELP+"\nannounce <message>     Server announcement (admin)\nnet   sync   pending   perf   version     Session diagnostics\nreport <message>     Send a private bug report with game state to the host"
		"net","sync","pending","perf","version","report":
			if _service==null:return "Session diagnostics unavailable."
			return _service.console_command(args[0].to_lower(),line.substr(args[0].length()).strip_edges())
		"announce":return social.announce(line.substr(8)) if social!=null else "No active server."
		"players":
			if social==null or social.players.is_empty():return "No connected players."
			return "\n".join(social.roster_lines())
		"say":return _say(line.substr(3))
		"admin":
			if social==null:return "No active server."
			if args.size()!=3:return "Usage  admin add/remove me | #ID | name"
			return social.admin(args[1].to_lower(),args[2].strip_edges())
	return "Unknown command. Type help."

## Built on first use. The console owns its typography and controls,
## while the HUD continues to route commands and arbitrate gameplay focus.
class ConsoleView extends VBoxContainer:
	const MINT:=Color("83efc5")
	const TEXT:=Color("edf6f3")
	const MUTED:=Color("b1c4bf")
	const RULE:=Color("cee9e026")
	const PAD:=32
	var style:=StyleBoxFlat.new()
	var world:=Label.new()
	var close_button:=Button.new()
	var output:=RichTextLabel.new()
	var entry:=LineEdit.new()
	var action:=Button.new()

	func _init()->void:
		style.bg_color=Color("081114ed")
		style.border_width_bottom=3
		style.border_color=Color("69d4aa")
		add_theme_constant_override("separation",0)
		var mono:=SystemFont.new()
		mono.font_names=PackedStringArray(["Consolas","Liberation Mono","monospace"])

		var header:=_bar(52,Color("12252570"),SIDE_BOTTOM)
		var title:=Label.new()
		title.text="›_  CONSOLE"
		title.add_theme_color_override("font_color",MINT)
		title.add_theme_font_size_override("font_size",20)
		header.add_child(title)
		_divider(header)
		world.add_theme_font_size_override("font_size",20)
		world.add_theme_color_override("font_color",MUTED)
		world.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		world.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		header.add_child(world)
		_button(header,close_button,"Close")
		close_button.alignment=HORIZONTAL_ALIGNMENT_RIGHT
		close_button.custom_minimum_size.x=204
		var keys:=HBoxContainer.new()
		keys.mouse_filter=Control.MOUSE_FILTER_IGNORE
		keys.add_theme_constant_override("separation",10)
		close_button.add_child(keys)
		keys.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
		keys.grow_vertical=Control.GROW_DIRECTION_BOTH
		var cap:=StyleBoxFlat.new()
		cap.bg_color=Color("b0d2ce16")
		cap.border_color=Color("cdece040")
		cap.set_border_width_all(1)
		cap.set_corner_radius_all(5)
		cap.content_margin_left=8
		cap.content_margin_right=8
		for key:String in ["F1","/","Esc"]:
			var label:=Label.new()
			label.text=key
			label.add_theme_font_override("font",mono)
			label.add_theme_font_size_override("font_size",19)
			label.add_theme_color_override("font_color",MUTED if key=="/" else TEXT)
			if key!="/":label.add_theme_stylebox_override("normal",cap)
			keys.add_child(label)

		var margin:=StyleBoxEmpty.new()
		margin.content_margin_left=PAD
		margin.content_margin_right=PAD
		margin.content_margin_top=10
		margin.content_margin_bottom=10
		output.add_theme_stylebox_override("normal",margin)
		output.add_theme_font_override("normal_font",mono)
		output.add_theme_font_size_override("normal_font_size",23)
		output.add_theme_color_override("default_color",TEXT)
		output.size_flags_vertical=Control.SIZE_EXPAND_FILL
		output.scroll_following=true
		output.bbcode_enabled=false
		add_child(output)

		var row:=_bar(59,Color("040e10a6"),SIDE_TOP)
		var prompt:=Label.new()
		prompt.text="›"
		prompt.add_theme_color_override("font_color",MINT)
		prompt.add_theme_font_size_override("font_size",32)
		row.add_child(prompt)
		Focus.configure(entry)
		entry.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		entry.add_theme_font_override("font",mono)
		entry.add_theme_font_size_override("font_size",24)
		entry.add_theme_color_override("font_color",TEXT)
		entry.add_theme_color_override("font_placeholder_color",MUTED)
		entry.add_theme_color_override("caret_color",MINT)
		entry.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
		entry.add_theme_stylebox_override("focus",StyleBoxEmpty.new())
		entry.placeholder_text="Type a command or help"
		entry.max_length=180
		row.add_child(entry)
		_divider(row)
		_button(row,action,"help")
		action.add_theme_font_override("font",mono)
		action.add_theme_font_size_override("font_size",23)
		action.add_theme_color_override("font_color",MINT)
		action.custom_minimum_size.x=80
		entry.text_changed.connect(func(value:String):action.text="help" if value.strip_edges().is_empty() else "Enter")

	func _bar(height:int,color:Color,edge:Side)->HBoxContainer:
		var panel:=PanelContainer.new()
		var fill:=StyleBoxFlat.new()
		fill.bg_color=color
		fill.border_color=RULE
		fill.set_border_width(edge,1)
		fill.content_margin_left=PAD
		fill.content_margin_right=PAD
		panel.add_theme_stylebox_override("panel",fill)
		panel.custom_minimum_size.y=height
		add_child(panel)
		var row:=HBoxContainer.new()
		row.add_theme_constant_override("separation",20)
		panel.add_child(row)
		return row

	func _divider(row:HBoxContainer)->void:
		var divider:=VSeparator.new()
		divider.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		divider.custom_minimum_size.y=22
		row.add_child(divider)

	func _button(row:HBoxContainer,button:Button,caption:String)->void:
		button.text=caption
		button.flat=true
		button.focus_mode=Control.FOCUS_NONE
		button.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
		button.add_theme_font_size_override("font_size",20)
		button.add_theme_color_override("font_color",MUTED)
		button.add_theme_color_override("font_hover_color",MINT)
		row.add_child(button)

	func show_world(social:RefCounted)->void:
		if social==null or social.local_id()==0:world.text="Single player"
		elif social.players.has(1):world.text=str(social.players[1].name)+"’s world"
		else:world.text="Multiplayer"

	func display(lines:PackedStringArray,show_help:bool=false)->void:
		output.clear()
		output.scroll_following=not show_help
		var last_command:=0
		for i in lines.size():
			if i>0:output.newline()
			var echo:=lines[i].begins_with("›  ")
			if echo:last_command=output.get_paragraph_count()-1
			output.push_color(MINT if echo else TEXT)
			output.add_text(lines[i])
			output.pop()
		if show_help:output.scroll_to_paragraph(last_command)
		else:output.scroll_to_line(maxi(0,output.get_line_count()-1))
