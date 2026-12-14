# SPDX-License-Identifier: 0BSD
extends PanelContainer
## One focus owner for server chat and the local command console.
const Mouse=preload("res://addons/world_runtime/mouse_ownership.gd")
const Focus=preload("text_input_focus.gd")
const HELP:="help     Show commands\nplayers     List player IDs and roles\nsay <message>     Public chat logged by the host\nadmin add me | #ID | name     Grant admin access (owner)\nadmin remove me | #ID | name     Revoke access (owner)\nclear     Clear console output\nAdmins · F2 destinations, Ctrl + click on map, Esc → Developer\nTab → Dev Bag, Dev Shapes or Dev Spawner"
var menu:Node
var social:RefCounted
var title:=Label.new()
var server_tab:Button
var party_tab:Button
var _party:=false
var _shown_party:=false
var _drafts:Dictionary={}
var _unread:Dictionary={}
var log_view:=RichTextLabel.new()
var entry:=LineEdit.new()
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
	var style:=StyleBoxFlat.new()
	style.bg_color=Color(0.018,0.055,0.05,0.86)
	style.set_corner_radius_all(8)
	style.border_color=Color("69d4aa")
	style.border_width_left=3
	style.set_content_margin_all(14)
	add_theme_stylebox_override("panel",style)
	var stack:=VBoxContainer.new()
	add_child(stack)
	stack.add_theme_constant_override("separation",8)
	var header:=HBoxContainer.new()
	header.custom_minimum_size.y=34
	header.add_theme_constant_override("separation",8)
	stack.add_child(header)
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
	stack.add_child(log_view)
	Focus.configure(entry)
	entry.custom_minimum_size.y=42
	entry.max_length=180
	entry.text_submitted.connect(_submit)
	stack.add_child(entry)
	hide()
	set_process(false)

func _reset()->void:
	_party=false
	_shown_party=false
	_drafts.clear()
	_unread.clear()
	console=PackedStringArray(["Type help for commands."])
	log_view.clear()
	_close(is_inside_tree())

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
	if mode=="console":title.text="CONSOLE     /     F1 or Esc to close"
	elif typing:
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
	var expanded:=mode!=""
	position=Vector2(88,258)
	# Only the entry and its 8 px gap collapse. The transcript keeps the
	# same width, height and scroll position when play resumes.
	entry.visible=expanded
	size=Vector2(700,386) if mode=="console" else Vector2(446,284 if expanded else 234)
	_update_header()
	mouse_behavior_recursive=Control.MOUSE_BEHAVIOR_ENABLED if expanded else Control.MOUSE_BEHAVIOR_DISABLED
	mouse_filter=Control.MOUSE_FILTER_STOP if expanded else Control.MOUSE_FILTER_IGNORE
	modulate.a=1
	show()

func _append_line(line:String,newline:bool)->void:
	if newline:log_view.newline()
	var split:=line.find("   ") if mode!="console" else -1
	if split>0:
		log_view.push_color(Color("f7ce89" if _shown_party else "92e3c3"))
		log_view.add_text(line.left(split))
		log_view.pop()
		line=line.substr(split)
	log_view.add_text(line)

func _display(lines:PackedStringArray)->void:
	_layout()
	if mode=="chat" and _remaining>0 and _recent==lines:return
	_recent=lines.duplicate() if mode!="console" else PackedStringArray()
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
	var game:Node=menu.game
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
	if event.physical_keycode not in [KEY_T,KEY_F1,KEY_Y,KEY_N] or (event.shift_pressed and event.physical_keycode==KEY_F1) or Focus.owns(get_viewport()):return false
	if menu.visible_ui() or menu.leaving_world or game.loading_active or game.shutdown_requested or not game.app_focused or game.player_hud.inventory_open or game.storage.opened or Input.mouse_mode!=Input.MOUSE_MODE_CAPTURED:return false
	if event.physical_keycode in [KEY_Y,KEY_N]:
		var inviter:int=social.invitation(social.local_id()) if social!=null else 0
		if inviter==0:return false
		var reason:String=social.party_action("accept" if event.physical_keycode==KEY_Y else "decline",inviter)
		if not reason.is_empty():_message(reason)
		get_viewport().set_input_as_handled()
		return true
	get_viewport().set_input_as_handled()
	mode="console" if event.physical_keycode==KEY_F1 else "chat"
	set_process(false)
	game._clear_motion()
	game._cancel_edit_input()
	Mouse.set_mode(game,Input.MOUSE_MODE_VISIBLE)
	entry.clear()
	if mode=="console":
		_shown_party=false
		entry.placeholder_text="Command  ·  help"
		_display(console)
		entry.grab_focus()
	else:_open_channel()
	return true

func _close(restore:bool,keep_transcript:bool=false)->void:
	var opened:=mode!=""
	if mode=="chat":_drafts.erase(_party)
	mode=""
	if entry.is_inside_tree():entry.release_focus()
	entry.clear()
	if keep_transcript and not _recent.is_empty():
		_remaining=DISPLAY_SECONDS
		_layout()
		set_process(true)
	else:
		_remaining=0
		_recent.clear()
		hide()
		set_process(false)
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
	_display(console)
	entry.grab_focus()

func _say(value:String,to_party:bool=false)->String:return social.send(value,to_party) if social!=null else "No active server."
func _command(line:String)->String:
	var args:=line.split(" ",false,2)
	match args[0].to_lower():
		"help":return HELP+"\nannounce <message>     Server announcement (admin)"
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
