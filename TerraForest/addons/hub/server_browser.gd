# SPDX-License-Identifier: 0BSD
extends VBoxContainer
## Common tab for all world browser themes. Browsing only connects while shown.
const Directory=preload("server_directory.gd")
const Form=preload("res://demo/world_creation_panel.gd")
var directory:=Directory.new()
var servers:=Tree.new()
var status:=Label.new()
var refresh:=Button.new()
var join_world:=Button.new()
var join:=Button.new()
var _session:Node
var _dirty:=true

func _init(session:Node)->void:
	name="Servers"
	_session=session
	add_theme_constant_override("separation",16)
	var header:=HBoxContainer.new()
	add_child(header)
	var title:=Label.new()
	title.text="Public servers"
	title.add_theme_font_size_override("font_size",26)
	title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var username:=Label.new()
	username.text="Username  "
	header.add_child(username)
	header.add_child(preload("res://addons/hub/settings.gd").player_field())
	refresh.text="Refresh"
	refresh.custom_minimum_size=Vector2(130,44)
	refresh.pressed.connect(directory.refresh)
	header.add_child(refresh)
	join_world.text="Join a world"
	join_world.tooltip_text="Enter the host's address, port and invitation."
	join_world.custom_minimum_size=Vector2(170,44)
	join_world.pressed.connect(func():_session.show_join_dialog())
	header.add_child(join_world)
	status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	add_child(status)
	servers.columns=4
	servers.hide_root=true
	servers.column_titles_visible=true
	servers.select_mode=Tree.SELECT_ROW
	servers.custom_minimum_size.y=260
	servers.size_flags_vertical=Control.SIZE_EXPAND_FILL
	servers.add_theme_constant_override("v_separation",12)
	servers.add_theme_stylebox_override("panel",Form.box(Color("14292e")))
	var highlight:=Form.box(Color("224940"),Color("477566"),4)
	servers.add_theme_stylebox_override("selected",highlight)
	servers.add_theme_stylebox_override("selected_focus",highlight)
	servers.add_theme_color_override("font_color",Color("d9ede5"))
	servers.auto_translate_mode=Node.AUTO_TRANSLATE_MODE_DISABLED
	servers.set_column_title(0,"Server")
	servers.set_column_title_alignment(0,HORIZONTAL_ALIGNMENT_LEFT)
	servers.set_column_title(1,"Slots used")
	servers.set_column_title(2,"Address")
	servers.set_column_title(3,"Core build")
	servers.set_column_custom_minimum_width(3,170)
	servers.set_column_expand_ratio(0,3)
	servers.set_column_custom_minimum_width(1,140)
	servers.set_column_custom_minimum_width(2,240)
	servers.item_selected.connect(_selection)
	servers.item_activated.connect(_join)
	add_child(servers)
	var actions:=HBoxContainer.new()
	add_child(actions)
	var note:=Label.new()
	note.text="Only join hosts you trust. Your own saves stay separate."
	note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	note.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	actions.add_child(note)
	join.custom_minimum_size=Vector2(190,48)
	join.pressed.connect(_join)
	actions.add_child(join)
	directory.changed.connect(_invalidate)
	visibility_changed.connect(_visibility)
	set_process(false)

func _ready()->void:
	var build:=get_tree().root.get_node_or_null("BuildIdentity")
	if build!=null and not build.complete:build.resolved.connect(func(_value:String):_invalidate(),CONNECT_ONE_SHOT)
	_visibility()

func _visibility()->void:
	var active:=is_visible_in_tree() and _session!=null
	set_process(active)
	if active:directory.start()
	else:directory.stop()
	_render()

func _exit_tree()->void:
	directory.stop()

func _invalidate()->void:
	_dirty=true

func _process(delta:float)->void:
	directory.tick(delta)
	if _dirty:_render()

func _selected()->String:
	var item:=servers.get_selected()
	return item.get_metadata(0) if item!=null else ""

func _render()->void:
	_dirty=false
	var previous:=_selected()
	var previous_id:String=servers.get_selected().get_metadata(1) if not previous.is_empty() else ""
	servers.clear()
	var root:=servers.create_item()
	var local:=Directory.Build.local_tag()
	for sender:String in directory.rows:
		var row:Dictionary=directory.rows[sender]
		var item:=servers.create_item(root)
		item.set_metadata(0,sender)
		item.set_metadata(1,row.id)
		item.set_text(0,row.name)
		item.set_text(1,"%d / %d"%[row.used,row.capacity])
		item.set_text(2,"%s:%d"%[row.ip,row.port])
		var match_text:=Directory.Build.compare_tags(local,row.get("build",""))
		item.set_text(3,match_text)
		item.set_text_alignment(3,HORIZONTAL_ALIGNMENT_CENTER)
		item.set_custom_color(3,Color("91d5b4") if match_text=="Core matches" else Color("e4bf87"))
		item.set_tooltip_text(3,"Core check only. Joining verifies the full world.\nYou  %s\nHost  %s"%[local if local!="" else "Unknown",row.get("build","Unknown")])
		item.set_text_alignment(1,HORIZONTAL_ALIGNMENT_CENTER)
		item.set_text_alignment(2,HORIZONTAL_ALIGNMENT_CENTER)
		item.set_custom_color(1,Color("91d5b4") if row.used<row.capacity else Color("e4bf87"))
		if sender==previous and row.id==previous_id:item.select(0)
	refresh.disabled=not directory.online
	join_world.disabled=_session==null
	status.text=directory.status
	if directory.online:
		var count:=directory.rows.size()
		status.text="No public servers yet. Open a world and choose Multiplayer to host one." if count==0 else "%d public server%s · updated automatically"%[count,"" if count==1 else "s"]
	_selection()

func _selection()->void:
	var row:Dictionary=directory.rows.get(_selected(),{})
	var full:bool=not row.is_empty() and row.used>=row.capacity
	var mismatch:=Directory.Build.compare_tags(Directory.Build.local_tag(),row.get("build",""))=="Libraries differ"
	join.text="Libraries differ" if mismatch else "Server full" if full else "Join server"
	join.tooltip_text="Close both games, update both computers and use the same Multiplayer.cmd revision." if mismatch else ""
	join.disabled=_session==null or row.is_empty() or full or mismatch or not directory.online

func _join()->void:
	if join.disabled:return
	var row:Dictionary=directory.rows.get(_selected(),{})
	if row.is_empty() or row.used>=row.capacity or row.id!=servers.get_selected().get_metadata(1):return
	_session.join_listed_server(row)
