# SPDX-License-Identifier: 0BSD
extends Control
const Mouse=preload("res://addons/world_runtime/mouse_ownership.gd")
const TextInputFocus=preload("res://addons/player_runtime/text_input_focus.gd")
const Launch=preload("res://demo/world_launch.gd")
const PackageHost=preload("res://addons/tf_runtime/engine/package_host.gd")
const WorldLibrary=preload("res://demo/world_library.gd")
const BUILT_IN_SETS:=["shipped","survey","expedition","campfire","diorama"]
var _small_text:Dictionary[Control,int]={}
var preview_mode:=false
var ui_set:Resource
var library:WorldLibrary
var continue_pending:=false
var worlds: ItemList
# Automation can configure the creation form before selecting its tab.
var name_field: LineEdit:
	get: _ensure_creation();return name_field
var start_choice:OptionButton
var start_note:Label
var start_id:=""
var seed_field: SpinBox:
	get: _ensure_creation();return seed_field
var preset: OptionButton:
	get: _ensure_creation();return preset
var ocean:CheckBox:
	get: _ensure_creation();return ocean
var buildable_ground:CheckBox:
	get: _ensure_creation();return buildable_ground
var buildable_roads:CheckBox:
	get: _ensure_creation();return buildable_roads
var material_veins:CheckBox:
	get: _ensure_creation();return material_veins
var introduction:CheckBox:
	get: _ensure_creation();return introduction
var generation_profile:=0
var biome:OptionButton:
	get: _ensure_creation();return biome
var settlement_count:OptionButton:
	get: _ensure_creation();return settlement_count
var district_count:OptionButton:
	get: _ensure_creation();return district_count
var road_network:OptionButton:
	get: _ensure_creation();return road_network
var offroads:OptionButton:
	get: _ensure_creation();return offroads
var world_style:OptionButton:
	get: _ensure_creation();return world_style
var style_description:Label
var recipe_summary:Label
var preview_metrics:Label
var preview_empty:Label
var preview_started:=0
var plan_progress:RefCounted
var gameplay: CheckBox
var notice: Label
var filter_field: LineEdit
var show_preparation:CheckBox
var sort_order:OptionButton
var saved_picture:TextureRect
var saved_caption:Label
var saved_details:Label
var saved_title:Label
var manage_button:Button
var manage_dialog:ConfirmationDialog
var _update_badge:Label
var _badge_timer:Timer
var _update_list:VBoxContainer
var _update_boxes:Dictionary={}
var _available_updates:Dictionary={}
var _choices:=ConfigFile.new()
var _management_title:Label
var _management_details:Label
var _management_warning:Label
var _managed_slot:=""
var _update_request:Dictionary={}
var preview_view:TextureRect
var preview_status:Label
var preview_worker:Thread
var preview_loading:=false
var preview_resources:RefCounted
var preview_key:=""
var preview_button:Button
var generate_button:Button
var shuffle_button:Button
var world_tabs:TabContainer
var server_browser:Control
var _server_tab:MarginContainer
var _pending_creation:MarginContainer
signal creation_ready(page:Control)
var preparation_panel:PanelContainer:
	get: _ensure_creation();return preparation_panel
const PREVIEW_DELAY_MS:=350
var preview_due_ms:=-1
var slots:=PackedStringArray()
var photograph_pid:=-1
var photograph_job:Node
var photograph_cancelling:=false
var preparation_job:Node
var session:Node
var photograph_log:=""
var photograph_deadline:=0
var photograph_slot:=""
var photograph_button:Button
var date_column:Control
var photograph_cancel:Button
var preparation_pid:=-1
var preparation_status:=""
var preparation_slot:=""
var preparation_gameplay:=true
var preparation_poll:=0.0
var preparation_started_msec:=0
var preparation_cancel:=""
var cancel_pending:=false
var quit_pending:=false
var cancel_button:Button
var generation_screen:CanvasLayer
var credits_button:Button
var credits_dialog:AcceptDialog
var community:Control
var hub_window:Node
func heading(parent: Node,text: String,size: int=24) -> Label:
	var label:=Label.new();label.text=text;label.add_theme_font_size_override("font_size",size);parent.add_child(label);return label
func button(parent: Node,text: String,action: Callable) -> Button:
	var out:=Button.new();out.text=text;out.custom_minimum_size.y=48;out.pressed.connect(action);parent.add_child(out);return out
var _menu_packages:PackageHost
var presentation_context:RefCounted
var presentation_host:Control
var default_visible:=true
var _default_visibility:Dictionary={}
func _ready() -> void:
	# The tray owner exists even for preview instances: closing the hub window
	# must never quit or trap the process because of which scene loaded it.
	# Experimental and opt-in: nothing is created unless the player enabled it
	# in the hub, so a default install never touches the notification area.
	if preload("res://addons/hub/settings.gd").tray_enabled():
		hub_window=load("res://addons/hub/hub_window.gd").ensure(get_tree())
		hub_window.hub_shown.call_deferred()
	if not preview_mode:
		preload("res://addons/world_runtime/session_options.gd").reset()
		session=preload("res://addons/world_runtime/world_session.gd").obtain(get_tree())
		continue_pending=session.take_continue_request(OS.get_cmdline_user_args())
		if continue_pending:session.begin_continue()
		get_tree().auto_accept_quit=false
		Engine.max_fps=60;DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED)
		Mouse.set_mode(self,Input.MOUSE_MODE_VISIBLE)
		# Discover descriptors once. Only a presentation provider needs a live
		# world context. The creation form can read biomes from the same catalog.
		_menu_packages=PackageHost.new()
		_menu_packages.discover_project()
		presentation_host=preload("res://addons/tf_ui/presentation_host.gd").new()
		presentation_host.bind(_menu_packages,session)
		presentation_host.fallback_changed.connect(_default_presentation)
		add_child(presentation_host)
		var identity:String=ProjectSettings.get_setting("terraforest/presentation","")
		var choices:Array=presentation_host.choices()
		if not choices.is_empty():
			presentation_context=load("res://addons/tf_runtime/engine/world_context.gd").new("client",_menu_packages)
			if identity.is_empty():identity=choices[0].id
			if not continue_pending and presentation_host.select(identity):return
	_default_presentation(true)

func select_presentation(identity:String)->bool:
	if presentation_host==null or preparation_pid>=0 or photograph_pid>=0 or preview_loading:return false
	return presentation_host.select(identity)

func _default_presentation(shown:bool)->void:
	if shown and ui_set==null:_build_default_browser()
	if shown==default_visible:return
	default_visible=shown
	if shown:
		for control:Control in _default_visibility:
			if is_instance_valid(control):control.visible=_default_visibility[control].visible;control.process_mode=_default_visibility[control].mode
		_default_visibility.clear()
	else:
		for control:Node in get_children():
			if control is Control and control!=presentation_host:
				_default_visibility[control]={"visible":control.visible,"mode":control.process_mode};control.hide();control.process_mode=Node.PROCESS_MODE_DISABLED

func _build_default_browser()->void:
	ui_set=preload("res://addons/ui_sets/registry.gd").active()
	ui_set.browser_view.build(self)
	_server_tab=MarginContainer.new()
	_server_tab.name="Servers"
	world_tabs.add_child(_server_tab)
	world_tabs.tab_changed.connect(_tab_changed)
	if preview_mode:
		_ensure_servers()
		set_process(false);return
	if ui_set.id in BUILT_IN_SETS:
		# Scale the canvas immediately, but avoid reflowing tabs and fields
		# each time a drag crosses an integer font size.
		var refit:=Timer.new()
		refit.one_shot=true
		refit.wait_time=0.15
		add_child(refit)
		refit.timeout.connect(_fit_browser_text)
		get_viewport().size_changed.connect(refit.start)
		_register_browser_text(self)
	library=WorldLibrary.new();add_child(library)
	library.catalog_ready.connect(_catalog_ready)
	library.details_ready.connect(_saved_details_ready)
	library.update_preview.connect(_show_update_preview)
	refresh()
	if not session.last_error.is_empty():
		notice.text="Required gameplay components differ from the host. Use the same game and addon versions." if session.last_error=="codecs_mismatch" else session.last_error
		session.last_error=""

# Built-in adapters can populate a permanent tab without changing the selection.
# Studio previews and custom adapters still receive the complete browser up front.
func add_creation_tab()->void:
	if preview_mode or ui_set.id not in BUILT_IN_SETS:
		ui_set.creation_view.build(self,world_tabs)
		return
	_pending_creation=MarginContainer.new()
	_pending_creation.name="Create world"
	world_tabs.add_child(_pending_creation)

func _ensure_creation()->void:
	if _pending_creation==null:return
	var page:=_pending_creation
	_pending_creation=null
	ui_set.creation_view.build(self,page)
	_register_browser_text(page)
	creation_ready.emit(page)

func _ensure_servers()->void:
	if server_browser!=null:return
	server_browser=load("res://addons/hub/server_browser.gd").new(session)
	_server_tab.add_child(server_browser)

func _tab_changed(index:int)->void:
	var servers:=world_tabs.get_current_tab_control()==_server_tab
	gameplay.visible=not servers
	if index==0 and manage_button!=null and not manage_button.disabled:_badge_timer.start()
	if servers:_ensure_servers()
	elif index==1:
		_ensure_creation()
		if preview_view!=null and preview_view.texture==null:preview_due_ms=Time.get_ticks_msec()+PREVIEW_DELAY_MS

## Community overlay (chat, news, issues, update placeholder). Created lazily
## and kept alive so the Forge room stays connected while the hub is used.
func open_community()->void:
	if community==null:
		community=load("res://addons/hub/community_panel.gd").new()
		add_child(community)
	# Above the browser so the overlay receives clicks and covers the window.
	move_child(community,get_child_count()-1)
	community.open()
func open_ui_studio()->void:
	if preparation_pid>=0 or photograph_pid>=0:
		notice.text="Finish or cancel the current world job before changing UI sets.";return
	get_tree().change_scene_to_file("res://addons/ui_sets/studio.tscn")
func continue_last_world() -> void:
	# A Steam entry carries one fixed command line, so "continue" is decided here
	# instead of by an argument naming a slot: the catalog is newest first.
	if library.loading:continue_pending=true;return
	var arguments:=PackedStringArray(ProjectSettings.get_setting("terraforest/session_arguments",OS.get_cmdline_user_args()))
	if slots.is_empty():
		session.dismiss_continue();filter_list()
		notice.text="No saved world to continue."
		if "--continue-report" in arguments:
			print("continue-last: no saved world");get_tree().quit(1)
		return
	if "--continue-report" in arguments:
		# Verification hook: says which world the flag resolves to, then exits.
		print("continue-last: "+slots[0]);get_tree().quit(0)
		return
	var result:=Launch.command(slots[0],false,Launch.INTEGRATED_PRESET,1703,true)
	if not result.ok:
		session.dismiss_continue();filter_list();notice.text=result.reason;return
	_open_game(result.args)
func show_credits()->void:
	if credits_dialog==null:
		credits_dialog=load("res://demo/credits_dialog.gd").new();credits_dialog.theme=theme;add_child(credits_dialog)
		credits_dialog.confirmed.connect(func():credits_button.grab_focus.call_deferred())
		credits_dialog.canceled.connect(func():credits_button.grab_focus.call_deferred())
	credits_dialog.open()
func _register_browser_text(page:Control)->void:
	# Remember explicit caption sizes once per page, including lazy creation.
	for control:Control in page.find_children("*","Control",true,false):
		if control.has_theme_font_size_override("font_size"):
			var authored:=control.get_theme_font_size("font_size")
			if authored<18:_small_text[control]=authored
	_fit_browser_text()

func _fit_browser_text()->void:
	# Aim for 14 px controls and 12 px captions at 720p, within the form widths.
	var scale:=maxf(get_viewport().get_final_transform().get_scale().y,0.5)
	var body:=clampi(roundi(14.0/scale),18,21)
	if theme.default_font_size!=body:theme.default_font_size=body
	var caption:=mini(roundi(12.0/scale),18)
	for control:Control in _small_text:
		var pixels:=maxi(_small_text[control],caption)
		if control.get_theme_font_size("font_size")!=pixels:
			control.add_theme_font_size_override("font_size",pixels)

func _fit_browser(panel:Control)->void:
	var available:=get_viewport_rect().size
	var factor:=clampf(minf(available.y/900.0,available.x/1280.0),0.5,1.0)
	panel.scale=Vector2.ONE*factor;panel.size=available/factor
func refresh() -> void:
	if preparation_pid>=0 or photograph_pid>=0:return
	_close_management()
	if manage_button!=null:manage_button.disabled=true
	_clear_badge()
	notice.text="Finding saved worlds…"
	library.refresh(show_preparation.button_pressed,["played","created","name"][sort_order.selected])
func _catalog_ready(found:PackedStringArray)->void:
	slots=found
	if is_instance_valid(date_column):date_column.cache.clear()
	if continue_pending:
		continue_pending=false;continue_last_world.call_deferred();return
	filter_list()
	if notice.text=="Finding saved worlds…":notice.text="%d saved worlds. Save from the Actions menu or with F5 while playing."%slots.size()
func filter_list() -> void:
	var selected:=""
	if not worlds.get_selected_items().is_empty():selected=str(worlds.get_item_metadata(worlds.get_selected_items()[0]))
	worlds.clear()
	for slot: String in slots:
		if filter_field.text.is_empty() or slot.to_lower().contains(filter_field.text.to_lower()):
			worlds.add_item(("[Preparation] " if Launch.preparation_slot(slot) else "")+slot)
			worlds.set_item_metadata(worlds.item_count-1,slot)
	_install_date_column()
	if worlds.item_count>0:
		var index:=0
		for i in worlds.item_count:
			if str(worlds.get_item_metadata(i))==selected:index=i;break
		worlds.select(index);show_saved_details(index)
	else:
		_close_management()
		if manage_button!=null:manage_button.disabled=true
		_clear_badge()
		library.select("")
		saved_title.text="No matching worlds";saved_picture.texture=null;saved_details.text=""
		_caption().visible=false
## The general-picture caption belongs to the selector, not to one UI set's
## builder, so it exists whichever set is installed.
func _caption()->Label:
	if saved_caption!=null and is_instance_valid(saved_caption):return saved_caption
	saved_caption=Label.new();saved_caption.text="No world picture yet"
	saved_caption.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	saved_caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;saved_caption.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	saved_caption.add_theme_font_size_override("font_size",20)
	saved_caption.add_theme_color_override("font_color",Color(1,1,1))
	saved_caption.add_theme_color_override("font_outline_color",Color(0,0,0,0.85))
	saved_caption.add_theme_constant_override("outline_size",6)
	saved_caption.visible=false
	if saved_picture!=null and is_instance_valid(saved_picture):saved_picture.add_child(saved_caption)
	else:add_child(saved_caption)
	return saved_caption

func show_saved_details(index:int)->void:
	if index<0 or index>=worlds.item_count:return
	var slot:=str(worlds.get_item_metadata(index))
	if _managed_slot!=slot:_close_management()
	if manage_button!=null:manage_button.disabled=library.loading or Launch.preparation_slot(slot)
	if library.selected_slot!=slot or not library.cache.has(slot):
		_clear_badge()
		if manage_button!=null and not manage_button.disabled:_badge_timer.start()
		saved_picture.texture=null;saved_details.text="Loading world details…"
		_caption().visible=false
	saved_title.text=slot
	saved_title.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	library.select(slot)
func _saved_details_ready(slot:String,data:Dictionary,picture:Texture2D)->void:
	if slot!=library.selected_slot:return
	saved_picture.texture=picture
	_caption().visible=bool(data.get("placeholder",false))
	var lines:=PackedStringArray()
	for entry in [["created","Created"],["last_played","Last played"],["saved","Last saved"]]:
		var value:int=int(data.get(entry[0],0))
		lines.append(entry[1]+": "+(Time.get_datetime_string_from_unix_time(value,true)+" UTC" if value>0 else "Not recorded"))
	if data.has("seed"):lines.append("Seed: "+str(int(data.seed)))
	if data.has("generator"):
		var id:int=int(data.generator)
		lines.append("Landscape: "+({17:"Regional inland",18:"Regional inland",19:"Regional coast",20:"Build-friendly inland",21:"Build-friendly coast",22:"Grid-preferred inland",23:"Grid-preferred coast",28:"Varied lakes / build-friendly inland",29:"Varied lakes / build-friendly coast",30:"Varied lakes / natural inland",31:"Varied lakes / natural coast",32:"Long lakes / build-friendly inland",33:"Long lakes / build-friendly coast",34:"Long lakes / natural inland",35:"Long lakes / natural coast",36:"Inhabited island / lowlands and asymmetric ridges",13:"Earlier regional recipe"}.get(id,Launch.PRESETS.get(id,"Saved recipe "+str(id)))))
	if data.has("settlement_layout"):lines.append("Layout: "+str(data.settlement_layout).capitalize())
	var options:Dictionary=data.get("world_options",{})
	if int(options.get("profile",0))==2:lines.append("Inhabited island · one city, two towns and four smaller communities")
	if int(options.get("profile",0))==1:lines.append("Metropolis · 3 city quarters and 6 outlying communities · required bridge crossings")
	elif options.has_all(["settlements","districts","biome"]) and int(options.biome) in [0,1,2]:lines.append("%d settlements · %d districts · %s"%[int(options.settlements),int(options.settlements)*int(options.districts),["Woodland","Woodland & meadow mosaic","Open grassland with groves"][int(options.biome)]])
	if options.has("road_grid"):lines.append("Road grid preference: "+("On" if int(options.road_grid)>0 else "Off"))
	if saved_picture.texture==null:lines.append("No photograph yet. Use Create / refresh photographs when you want one.")
	lines.append("Opening uses this world's saved generation settings.")
	saved_details.text="\n".join(lines)
## The list keeps its ItemList behaviour; the last-played column is drawn over it.
func _install_date_column()->void:
	if worlds==null:return
	if date_column==null or not is_instance_valid(date_column):
		date_column=load("res://demo/world_date_column.gd").new()
		date_column.name="LastPlayedColumn"
		worlds.add_child(date_column)
		date_column.bind(worlds,Callable(self,"last_played_text"))
	else:
		date_column.queue_redraw()

func last_played_text(slot:String)->String:
	# The catalog worker already read this metadata. Never touch disk from _draw.
	var stamp:=int(library.dates.get(slot,0)) if library!=null else 0
	if stamp<=0:return "never"
	var offset:int=int(Time.get_time_zone_from_system().bias)*60
	var date:Dictionary=Time.get_datetime_dict_from_unix_time(stamp+offset)
	return "%04d-%02d-%02d"%[int(date.year),int(date.month),int(date.day)]

func add_manage_button(parent:Control)->Button:
	manage_button=button(parent,"Manage world",manage_selected)
	manage_button.disabled=true
	manage_button.custom_minimum_size.x=204
	_update_badge=Label.new()
	_update_badge.mouse_filter=Control.MOUSE_FILTER_IGNORE
	_update_badge.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	_update_badge.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	_update_badge.add_theme_font_size_override("font_size",14)
	_update_badge.add_theme_color_override("font_color",ui_set.background)
	var pill:=StyleBoxFlat.new()
	pill.bg_color=ui_set.accent
	pill.set_corner_radius_all(11)
	_update_badge.add_theme_stylebox_override("normal",pill)
	manage_button.add_child(_update_badge)
	_update_badge.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	_update_badge.offset_left=-33;_update_badge.offset_right=-11
	_update_badge.offset_top=-11;_update_badge.offset_bottom=11
	_badge_timer=Timer.new()
	_badge_timer.one_shot=true;_badge_timer.wait_time=0.4
	_badge_timer.timeout.connect(_check_selected_world)
	manage_button.add_child(_badge_timer)
	_clear_badge()
	return manage_button

func _clear_badge()->void:
	if manage_button==null:return
	_badge_timer.stop()
	_update_badge.hide()
	manage_button.tooltip_text="Review updates for this saved world"

func _check_selected_world()->void:
	if quit_pending or manage_button.disabled or not manage_button.is_visible_in_tree() or session.transitioning:return
	if library.loading or library.selected_slot.is_empty() or manage_dialog!=null:return
	if not library.cache.has(library.selected_slot):
		_badge_timer.start();return
	library.inspect_selected()

func manage_selected()->void:
	if preview_mode or library==null or library.loading or preparation_pid>=0 or photograph_pid>=0 or session.transitioning:return
	if manage_dialog!=null or worlds.get_selected_items().is_empty():return
	var slot:=str(worlds.get_item_metadata(worlds.get_selected_items()[0]))
	if not Launch.valid_slot(slot) or Launch.preparation_slot(slot) or slot!=library.selected_slot:return
	_badge_timer.stop()
	_managed_slot=slot
	manage_dialog=ConfirmationDialog.new()
	manage_dialog.title="Manage world"
	manage_dialog.exclusive=true
	manage_dialog.transient=true
	manage_dialog.theme=theme.duplicate() if theme!=null else Theme.new()
	var frame:=StyleBoxFlat.new()
	frame.bg_color=ui_set.panel_color
	frame.border_color=ui_set.accent
	frame.set_border_width_all(1)
	frame.set_corner_radius_all(8)
	frame.set_content_margin_all(20)
	manage_dialog.theme.set_stylebox("panel","AcceptDialog",frame.duplicate())
	frame.expand_margin_top=34
	for border in ["embedded_border","embedded_unfocused_border"]:
		manage_dialog.theme.set_stylebox(border,"Window",frame)
	manage_dialog.ok_button_text="Update & play"
	manage_dialog.cancel_button_text="Close"
	manage_dialog.get_ok_button().disabled=true
	manage_dialog.get_ok_button().hide()
	# Keep both actions in view even with long text or a small window.
	var scroll:=ScrollContainer.new()
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	manage_dialog.add_child(scroll)
	var content:=VBoxContainer.new()
	content.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation",14)
	scroll.add_child(content)
	var name_label:=heading(content,slot,24)
	name_label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	name_label.tooltip_text=slot
	content.add_child(HSeparator.new())
	_management_title=heading(content,"Checking for world updates…",20)
	_management_title.add_theme_color_override("font_color",ui_set.accent)
	_update_list=VBoxContainer.new()
	_update_list.add_theme_constant_override("separation",8)
	content.add_child(_update_list)
	_management_details=heading(content,"Reading this save without changing it.",16)
	_management_details.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	_management_warning=heading(content,"Update & play applies all checked changes together in solo mode. The game saves a checkpoint first. Your choices are remembered for this world.",16)
	_management_warning.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	_management_warning.hide()
	manage_dialog.canceled.connect(_close_management)
	manage_dialog.confirmed.connect(_confirm_update)
	add_child(manage_dialog)
	manage_dialog.popup_centered_clamped(Vector2i(780,600),0.9)
	manage_dialog.get_cancel_button().grab_focus()
	library.inspect_selected()

func _show_update_preview(slot:String,result:Dictionary)->void:
	if slot!=library.selected_slot or manage_button==null or manage_button.disabled:return
	var options:=WorldLibrary.available(result)
	_update_badge.text=str(options.size())
	_update_badge.visible=not options.is_empty()
	manage_button.tooltip_text=("%d update available" if options.size()==1 else "%d updates available")%options.size() if not options.is_empty() else result.message
	if manage_dialog==null or slot!=_managed_slot:return
	_available_updates=options
	var status:=PackedStringArray()
	if not result.has("request"):status.append(result.message)
	if result.has("supplies") and not result.supplies.has("request"):status.append(result.supplies.message)
	_management_details.text="\n".join(status)
	_management_details.visible=not status.is_empty()
	_choices.clear()
	var path:=_choice_path()
	if FileAccess.file_exists(path) and _choices.load(path)!=OK:
		_management_title.text="Saved choices could not be read"
		_management_details.text="Check your local world update preferences before continuing."
		_management_details.show()
		return
	for id:String in options:
		var item:Dictionary=options[id]
		var box:=CheckBox.new()
		box.text=item.title if item.get("selected_by_default",true) else item.title+"  ·  Opt in"
		box.add_theme_font_size_override("font_size",19)
		box.button_pressed=_choices.get_value(slot,id,item.get("selected_by_default",true))==true
		box.toggled.connect(_toggle_update.bind(id))
		_update_list.add_child(box)
		_update_boxes[id]=box
		var indent:=MarginContainer.new()
		indent.add_theme_constant_override("margin_left",32)
		_update_list.add_child(indent)
		var description:=heading(indent,"",16)
		description.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		description.text=item.message
	_management_warning.visible=not options.is_empty()
	manage_dialog.get_ok_button().visible=not options.is_empty()
	manage_dialog.cancel_button_text="Close" if options.is_empty() else "Cancel"
	_refresh_choices()
	manage_dialog.get_cancel_button().grab_focus()

func _choice_path()->String:
	return library.directory.path_join("update_choices.cfg")

func _toggle_update(enabled:bool,id:String)->void:
	if manage_dialog==null or _managed_slot!=library.selected_slot:return
	_refresh_choices()
	# Keep launcher preferences outside the game save. Cancel still remembers
	# unchecked updates, but never opens the world or edits its checkpoint.
	_choices.set_value(_managed_slot,id,enabled)
	var path:=_choice_path()
	if _choices.save(path+".tmp")!=OK or DirAccess.rename_absolute(path+".tmp",path)!=OK:
		_management_warning.text="Could not remember these choices. Update & play will still apply the checked changes to this save."

func _refresh_choices()->void:
	var selected:Array=[]
	for id:String in _update_boxes:
		if _update_boxes[id].button_pressed:selected.append(id)
	_update_request=WorldLibrary.selected_request(_managed_slot,_available_updates,selected)
	_management_title.text="World updates" if _update_boxes.is_empty() else "Updates  ·  %d of %d selected"%[selected.size(),_update_boxes.size()]
	manage_dialog.get_ok_button().disabled=_update_request.is_empty()

func _close_management()->void:
	if manage_dialog==null:return
	library.cancel_inspection()
	manage_dialog.hide();manage_dialog.queue_free();manage_dialog=null
	_managed_slot="";_update_request={}
	_available_updates={};_update_boxes.clear()

func _confirm_update()->void:
	var request:=_update_request
	_close_management()
	if request.is_empty():return
	if quit_pending or library.loading or session.transitioning or preparation_pid>=0 or photograph_pid>=0:
		notice.text="World update failed. Another world operation is still running.";return
	var selection:=worlds.get_selected_items()
	if selection.is_empty() or worlds.get_item_metadata(selection[0])!=request.slot or request.slot!=library.selected_slot or Launch.preparation_slot(request.slot):
		notice.text="World update failed. The selected world changed.";return
	var launch:=Launch.command(request.slot,false,Launch.INTEGRATED_PRESET,0,gameplay.button_pressed,library.directory)
	if not launch.ok:notice.text="World update failed. "+str(launch.reason);return
	_open_game(launch.args,request)

func launch_selected(create: bool) -> void:
	if preparation_pid>=0 or photograph_pid>=0:return
	var slot:String
	var result:Dictionary
	if create:
		slot=name_field.text.strip_edges()
		if slot.is_empty():
			slot=Launch.generated_world_name();name_field.text=slot
		var layout:="connected" if settlement_count.selected>0 else "settlement"
		result=Launch.command(slot,true,preset.get_selected_id(),int(seed_field.value),gameplay.button_pressed,"user://worlds",ocean.button_pressed,layout,buildable_ground.button_pressed,selected_options(),selected_start())
	else:
		if worlds.get_selected_items().is_empty():notice.text="Select a saved world first.";return
		slot=str(worlds.get_item_metadata(worlds.get_selected_items()[0]))
		result=Launch.command(slot,false,Launch.INTEGRATED_PRESET,0,gameplay.button_pressed)
	if not result.ok:notice.text=result.reason;return
	if result.get("prepare",false):
		start_preparation(result,slot);return
	# The browser owns no world worker or canonical save. Launch one world and
	# exit the browser instead of replacing a live world's storage ownership.
	_open_game(result.args)

var preparation_started_unix_ms:=0

func start_preparation(result:Dictionary,slot:String)->void:
	if preparation_pid>=0 or photograph_pid>=0:return
	preparation_started_unix_ms=preload("res://addons/world_runtime/loading_timer.gd").unix_milliseconds()
	result.args.append("--loading-started-ms="+str(preparation_started_unix_ms))
	preparation_slot=slot;preparation_gameplay=gameplay.button_pressed
	preparation_status="user://world_preparation_%d_%d.json"%[OS.get_process_id(),Time.get_ticks_usec()]
	preparation_cancel=preparation_status+".cancel";cancel_pending=false
	result.args.append_array(PackedStringArray(["--status-file="+ProjectSettings.globalize_path(preparation_status),"--cancel-file="+ProjectSettings.globalize_path(preparation_cancel)]))
	preparation_pid=OS.get_process_id();preparation_started_msec=Time.get_ticks_msec()
	world_tabs.current_tab=1;_set_creation_busy(true)
	preview_due_ms=-1
	preparation_panel.reset(preparation_started_unix_ms)
	preparation_panel.show_progress("Generating "+slot,"Finishing the current preview…" if preview_worker!=null else "Starting world generation…",0)
	cancel_button.disabled=false
	# Reuse the finished plan without racing its cache writer or blocking the UI.
	while not quit_pending and (preview_worker!=null or preview_loading):await get_tree().process_frame
	if quit_pending:return
	if cancel_pending:
		preparation_pid=-1;_set_creation_busy(false)
		notice.text="Generation cancelled. Existing saves are preserved."
		return
	preparation_job=load("res://addons/world_runtime/scene_job.gd").new();session.add_child(preparation_job)
	preparation_job.start_path("res://addons/world_runtime/generation_coordinator.gd",preload("res://addons/world_runtime/session_options.gd").user_arguments(result.args),false)
	Engine.max_fps=60
	notice.text="Generating %s. Your world will load automatically when it is ready."%slot

func _set_creation_busy(active:bool)->void:
	notice.visible=not active
	world_tabs.set_tab_disabled(0,active)
	world_tabs.set_tab_disabled(world_tabs.get_tab_idx_from_control(_server_tab),active)
	generate_button.text="Cancel" if active else "Generate & play";generate_button.disabled=false
	shuffle_button.disabled=active;gameplay.disabled=active
	world_style.disabled=active or preset.get_selected_id()!=Launch.INTEGRATED_PRESET
	preview_button.disabled=active or preview_worker!=null
	if start_choice!=null:start_choice.disabled=active
	name_field.editable=not active;seed_field.editable=not active
	for toggle:CheckBox in [ocean,buildable_ground,buildable_roads,material_veins,introduction]:toggle.disabled=active
	for option:OptionButton in [preset,biome,settlement_count,district_count,road_network,offroads]:
		option.disabled=active or (option!=preset and preset.get_selected_id()!=Launch.INTEGRATED_PRESET)
	if generation_profile in [1,2]:settlement_count.disabled=true;district_count.disabled=true;introduction.disabled=active or generation_profile==1
	if generation_profile==2:ocean.disabled=true;buildable_ground.disabled=true
	if not active:preparation_panel.show_idle();update_recipe_summary()

func show_recovery()->void:
	if preparation_pid>=0 or photograph_pid>=0:return
	var dialog:=ConfirmationDialog.new();dialog.title="Recover interrupted publication";dialog.ok_button_text="Recover";dialog.min_size=Vector2i(580,220)
	var content:=VBoxContainer.new();dialog.add_child(content)
	var label:=Label.new();label.text="Enter the original world name. Recovery verifies existing staged data;\nit does not generate a different world or replace a published save.";content.add_child(label)
	var field:=LineEdit.new();TextInputFocus.configure(field);field.placeholder_text="Original world name";content.add_child(field)
	dialog.confirmed.connect(func():
		var slot:=field.text.strip_edges();var result:=Launch.recovery_command(slot)
		if result.ok:start_preparation(result,slot)
		else:notice.text=result.reason
		dialog.queue_free())
	dialog.canceled.connect(dialog.queue_free)
	add_child(dialog);dialog.popup_centered();field.grab_focus()

func _process(delta:float)->void:
	if not default_visible:return
	poll_preview()
	if photograph_pid>=0:
		if not photograph_job.done:
			if Time.get_ticks_msec()>photograph_deadline and not photograph_cancelling:cancel_photographs();notice.text="Photograph capture timed out. Saved world unchanged."
			return
		var code:int=photograph_job.code;photograph_job.queue_free();photograph_job=null
		photograph_pid=-1;Engine.max_fps=60;photograph_button.disabled=false;photograph_cancel.hide()
		if generation_screen!=null:generation_screen.queue_free();generation_screen=null
		refresh()
		notice.text="Photograph capture cancelled. Saved world unchanged." if photograph_cancelling else ("Photographs refreshed for "+photograph_slot+"." if code==0 else "Photograph capture failed. Saved world unchanged.")
		photograph_cancelling=false
		return
	if preparation_pid<0:return
	if preparation_job==null:return # Waiting for an already-running preview.
	preparation_poll-=delta
	if preparation_poll>0:return
	preparation_poll=0.5
	if not preparation_job.done:
		_update_preparation_notice();return
	preparation_pid=-1;preparation_job.queue_free();preparation_job=null;Engine.max_fps=60
	_set_creation_busy(false)
	var result:Variant=JSON.parse_string(FileAccess.get_file_as_string(preparation_status)) if FileAccess.file_exists(preparation_status) else null
	refresh()
	if cancel_pending:
		notice.text="Generation cancelled. Existing saves are preserved."
		if result is Dictionary and result.get("state","")=="ready":notice.text="Generation finished before cancellation. The world is saved; select it when ready to play."
		return
	if not result is Dictionary or result.get("state","")!="ready":
		notice.text="World generation did not finish. Existing saves are preserved. " + (str(result.get("reason",""))+" Logs: "+str(result.get("report","")) if result is Dictionary else "Check the generation report.")
		return
	var launch:=Launch.command(preparation_slot,false,12,0,preparation_gameplay)
	if not launch.ok:notice.text=launch.reason;return
	launch.args.append("--generation-handoff")
	launch.args.append("--loading-started-ms="+str(int(result.get("loading_started_ms",preparation_started_unix_ms))))
	_open_game(launch.args)

func _open_game(args:PackedStringArray,update:Dictionary={})->void:
	# This scene is about to be destroyed; the persistent host owns the await.
	if preview_loading:preview_resources.cancelled=true
	session.open_world(args,preparation_panel.timer if "--generation-handoff" in args else null,Callable(),update)

func _update_preparation_notice()->void:
	var result:Variant=JSON.parse_string(FileAccess.get_file_as_string(preparation_status)) if FileAccess.file_exists(preparation_status) else null
	if cancel_pending:
		notice.text="Cancelling generation…"
		preparation_panel.stop_timer("cancelling");preparation_panel.detail.text=notice.text;cancel_button.disabled=true
		return
	var stage:="Starting world generation"
	var state:=str(result.get("state","")) if result is Dictionary else ""
	var detail:Dictionary={}
	if result is Dictionary:
		match str(result.get("state","")):
			"creating":stage="Generating terrain, locations and saved world"
			"verifying":stage="Verifying saved terrain, buildings and water"
			"recovering":stage="Verifying and recovering interrupted publication"
			"publishing":stage="Publishing the verified world"
			"ready":stage="Loading your world"
			"failed":stage="Generation failed; collecting the result"
	if state=="creating" and result is Dictionary and result.get("progress",{}) is Dictionary:
		detail=result.get("progress",{})
		if not str(detail.get("stage","")).is_empty():
			stage=str(detail.get("details",{}).get("activity",detail.stage))
			if int(detail.get("total",0))>0 and not detail.get("details",{}).has("activity"):stage+=" · %d / %d"%[int(detail.get("completed",0)),int(detail.total)]
	preparation_panel.show_progress("Generating "+preparation_slot,stage,preload("res://addons/world_runtime/progress_meter.gd").coordinator(state,detail))
	preparation_panel.show_work(str(detail.get("details",{}).get("work","")))
	if state in ["failed","cancelled"]:preparation_panel.stop_timer(state)
	var elapsed:int=maxi(0,Time.get_ticks_msec()-preparation_started_msec)/1000
	notice.text="%s · %s · %d:%02d"%[preparation_slot,stage,elapsed/60,elapsed%60]

func cancel_preparation()->void:
	if preparation_pid<0 or cancel_pending:return
	var request:=FileAccess.open(preparation_cancel,FileAccess.WRITE)
	if request==null:notice.text="Could not request cancellation. Generation is still running.";return
	request.store_string("cancel");request.close()
	cancel_pending=true;cancel_button.disabled=true
	_update_preparation_notice()
func request_quit()->void:
	if quit_pending:return
	if preparation_pid>=0:
		cancel_preparation()
		if not cancel_pending:return # Keep a failed cancellation visible.
	quit_pending=true
	# Godot keeps the main window on screen during engine shutdown. Dismiss
	# it in the button callback, before waiting for any owned work.
	if DisplayServer.get_name()!="headless" and not Engine.is_embedded_in_editor():
		get_window().mode=Window.MODE_MINIMIZED
	hide()
	set_process(false)
	if library!=null:library.set_process(false)
	preview_due_ms=-1
	if preview_loading:preview_resources.cancelled=true
	if photograph_pid>=0 and not photograph_cancelling:cancel_photographs()
	if preparation_job!=null and preparation_job.loading_resources:preparation_job.cancel()
	# A minimized window stops automatic draws. A job already waiting on
	# frame_post_draw still needs its offscreen frame to reach cancellation.
	while (preparation_job!=null and not preparation_job.done) or (photograph_job!=null and not photograph_job.done):
		await get_tree().process_frame
		if get_window().mode==Window.MODE_MINIMIZED and RenderingServer.frame_post_draw.has_connections():
			RenderingServer.force_draw(false)
	# Join finished workers in _exit_tree without uploading a discarded preview.
	while preview_loading or (preview_worker!=null and preview_worker.is_alive()):
		await get_tree().process_frame
	get_tree().quit()

func _notification(what:int)->void:
	if preview_mode:return
	if what!=NOTIFICATION_WM_CLOSE_REQUEST:return
	# Closing the hub leaves the process in the notification area; the tray
	# icon is the way back and the only way out (besides the Quit button).
	var tray:Node=hub_window if hub_window!=null else get_tree().root.get_node_or_null("HubWindow")
	if tray!=null and tray.handles_close():
		tray.minimize()
		return
	request_quit()

func selected_start()->String:
	return start_id if preset.get_selected_id()==Launch.INTEGRATED_PRESET else ""

func selected_plan()->Dictionary:
	return preload("res://addons/world_runtime/world_recipe.gd").planning(selected_options(),selected_start())

func selected_preview_key()->String:
	return selected_start()+"/"+"%d/%d/%s"%[int(seed_field.value),Launch.terrain_generator(ocean.button_pressed,buildable_ground.button_pressed,generation_profile),preload("res://addons/world_runtime/world_recipe.gd").encode(selected_options()).hex_encode()] if preset.get_selected_id()==Launch.INTEGRATED_PRESET else "%d/%d"%[int(seed_field.value),preset.get_selected_id()]
func extend_biome_choices()->void:
	var host:=_menu_packages if _menu_packages!=null else PackageHost.new()
	if _menu_packages==null:host.discover_project()
	for definition:Dictionary in load("res://addons/tf_content/biome_catalog.gd").choices(host):
		biome.add_item(definition.name);biome.set_item_metadata(biome.item_count-1,definition)
	if _menu_packages==null:host.close()

func selected_options()->Dictionary:
	if preset.get_selected_id()!=Launch.INTEGRATED_PRESET:return {}
	var options:Dictionary={"biome":biome.selected,"settlements":settlement_count.selected+1,"districts":district_count.selected+1,"network":road_network.selected,"trails":offroads.selected,"road_grid":preload("res://addons/world_runtime/world_recipe.gd").DEFAULTS.road_grid if buildable_roads.button_pressed else 0,"material_veins":int(material_veins.button_pressed),"introduction":int(introduction.button_pressed)}
	if biome.selected>=3:
		var definition:Dictionary=biome.get_item_metadata(biome.selected)
		options.biome=0;options["biome_id"]=definition.id;options["biome_field"]=definition.field
	if generation_profile in [1,2]:
		options.settlements=7;options.districts=1;options["profile"]=generation_profile
	return options
func update_recipe_summary()->void:
	var towns:=settlement_count.selected+1;var districts:=district_count.selected+1
	recipe_summary.text="%d settlements · %d districts · %s"%[towns,towns*districts,biome.get_item_text(biome.selected)]
	if generation_profile==1:recipe_summary.text="Large city · 6 outlying communities · 2 large bridges + 1 small"
	if generation_profile==2:recipe_summary.text="Inhabited island · 1 city · 2 towns · 4 smaller communities"
	recipe_summary.tooltip_text=recipe_summary.text
func invalidate_preview()->void:
	preload("res://demo/world_creation_panel.gd").sync_style(self)
	preload("res://demo/world_creation_panel.gd").refresh_starts(self)
	reset_preview_message()
	preview_view.texture=null
	preview_due_ms=Time.get_ticks_msec()+PREVIEW_DELAY_MS
	preview_empty.show();preview_metrics.text="UPDATING PREVIEW…";update_recipe_summary()
	preview_status.text="The preview updates automatically after you finish changing settings."
func reset_preview_message()->void:
	preview_status.tooltip_text=""
	preview_metrics.add_theme_color_override("font_color",preload("res://demo/world_creation_panel.gd").ACCENT)
	preview_empty.add_theme_color_override("font_color",preload("res://demo/world_creation_panel.gd").MUTED)
	preview_empty.text="YOUR WORLD STARTS HERE\n\nChoose a seed and recipe. The preview updates automatically.\nTerrain, buildings, roads and water are planned together."
func show_preview_failure(reason:String)->void:
	if reason.strip_edges().is_empty():reason="The planner returned no error details."
	var error_color:=Color("f0a28f")
	preview_view.texture=null
	preview_metrics.text="PLAN UNAVAILABLE"
	preview_metrics.add_theme_color_override("font_color",error_color)
	preview_empty.text="Could not plan seed %d\n\n%s\n\nAdjust the recipe or try another seed. No world was created."%[int(seed_field.value),reason]
	preview_empty.add_theme_color_override("font_color",error_color)
	preview_empty.show()
	preview_status.text=reason
	preview_status.tooltip_text=reason
	var generator:int=Launch.terrain_generator(ocean.button_pressed,buildable_ground.button_pressed,generation_profile) if preset.get_selected_id()==Launch.INTEGRATED_PRESET else preset.get_selected_id()
	push_warning("World preview failed: seed=%d terrain=%d recipe=%s reason=%s"%[int(seed_field.value),generator,str(selected_options()),reason])
func start_preview()->void:
	if preview_worker!=null or preview_loading or preparation_pid>=0 or photograph_pid>=0 or session.transitioning:return
	reset_preview_message()
	preview_due_ms=-1
	var generator:int=Launch.terrain_generator(ocean.button_pressed,buildable_ground.button_pressed,generation_profile)
	if preset.get_selected_id()!=Launch.INTEGRATED_PRESET:generator=preset.get_selected_id()
	if generator>=10000:preview_status.text="Select the current regional world to preview terrain.";return
	preview_started=Time.get_ticks_msec();preview_key=selected_preview_key();preview_status.text="Surveying terrain, fitting districts and connecting roads…";preview_button.disabled=true;preview_empty.hide()
	preview_loading=true;preview_resources=load("res://addons/world_runtime/startup_resources.gd").new()
	var prepared:bool=await preview_resources.prepare(self,"res://addons/world_runtime/world_generation_plan.gd")
	preview_loading=false
	if quit_pending:
		preview_resources=null
		return
	if not prepared:
		preview_resources=null;preview_button.disabled=preparation_pid>=0
		if preview_key==selected_preview_key():show_preview_failure("Could not load the world-planning resources.")
		return
	if preview_key!=selected_preview_key():preview_resources=null;preview_button.disabled=preparation_pid>=0;return
	preview_worker=Thread.new()
	plan_progress=load("res://addons/world_runtime/world_plan_progress.gd").new()
	# Load native helper initializers on the owner thread, only when requested.
	var job:Callable=load("res://addons/world_runtime/world_generation_plan.gd").preview.bind(int(seed_field.value),generator,preset.get_selected_id()==Launch.INTEGRATED_PRESET,true,true,"user://cartography/generation",selected_plan(),plan_progress)
	if preview_worker.start(job)!=OK:preview_worker=null;preview_resources=null;preview_button.disabled=false;show_preview_failure("Could not start the terrain preview worker.")
func poll_preview()->void:
	if preview_worker==null:
		if preview_due_ms>=0 and Time.get_ticks_msec()>=preview_due_ms and world_tabs.current_tab==1:start_preview()
		return
	if preview_worker.is_alive():
		preview_metrics.text="PLANNING  ·  %.1f s elapsed  ·  Native worker / UI remains interactive"%((Time.get_ticks_msec()-preview_started)/1000.0)
		if plan_progress!=null and preview_key==selected_preview_key():
			var current:Dictionary=plan_progress.snapshot()
			if not current.is_empty():preview_status.text=current.activity+"\n"+current.work
		return
	var completed=preview_worker.wait_to_finish();preview_worker=null;preview_resources=null;preview_button.disabled=preparation_pid>=0
	if preview_key!=selected_preview_key():return # A debounced preview of the latest recipe is pending.
	if not completed is Dictionary:show_preview_failure("The terrain preview worker did not return a plan. Check the generator log.");return
	var result:Dictionary=completed
	if not result.get("ok",false):show_preview_failure(str(result.get("reason","Terrain preview failed.")));return
	preview_empty.hide()
	preview_view.texture=ImageTexture.create_from_image(Image.create_from_data(256,256,false,Image.FORMAT_RGBA8,result.pixels))
	if result.has("building_count"):
		preview_status.text="World plan · north is up · 2 km × 2 km\n%d buildings · surface colors\n"%int(result.building_count)
		preview_status.text+="The bake reuses this cached placement plan." if result.get("plan_reusable",false) else "Cache unavailable; generation will repeat this deterministic plan."
		var network:Dictionary=result.get("network",{})
		preview_metrics.text="%d BUILDINGS  ·  %.2f km regional roads  ·  %.2f km trails"%[result.building_count,float(network.get("road_length_m",0))/1000,float(network.get("trail_length_m",0))/1000]
		if result.has("options"):
			var layout_description:String="Inhabited island / 1 city, 2 towns, 4 smaller communities.\n" if int(result.options.get("profile",0))==2 else "Large city / 3 quarters · 6 outlying communities · 3 bridges.\n" if int(result.options.get("profile",0))==1 else "%d settlements / %d districts · %d trails · %d alternate routes.\n"%[result.options.settlements,result.options.settlements*result.options.districts,network.get("trail_count",0),network.get("loop_count",0)]
			preview_status.text=layout_description+("Placement plan cached for generation." if result.get("plan_reusable",false) else "Deterministic plan ready; disk cache unavailable.")
			if result.options.network>0 and network.get("loop_count",0)==0:preview_status.text+=" No additional inter-district route fits this plan."
			elif network.get("optional_loops_reduced",false):preview_status.text+=" Optional loops reduced by terrain limits."
			if network.get("trail_count",0)<network.get("requested_trails",0):preview_status.text+=" Some trails could not fit."
	else:preview_status.text="Terrain preview · north is up · 2 km × 2 km"
func _exit_tree()->void:
	if presentation_host!=null:presentation_host.close()
	if presentation_context!=null:presentation_context.close()
	elif _menu_packages!=null:_menu_packages.close()
	_default_visibility.clear()
	if preview_worker!=null:preview_worker.wait_to_finish();preview_worker=null
	preview_resources=null

func refresh_photographs()->void:
	if preparation_pid>=0 or photograph_pid>=0 or worlds.get_selected_items().is_empty():return
	photograph_slot=str(worlds.get_item_metadata(worlds.get_selected_items()[0]))
	var command:=Launch.photograph_command(photograph_slot)
	if not command.ok:notice.text=command.reason;return
	photograph_log=ProjectSettings.globalize_path("user://photograph_%d_%d.log"%[OS.get_process_id(),Time.get_ticks_usec()])
	var args:PackedStringArray=command.args
	var separator:=args.find("--");args.insert(separator,"--log-file");args.insert(separator+1,photograph_log)
	var cancel_path:=photograph_log+".cancel"
	args.append("--cancel-file="+cancel_path)
	photograph_job=load("res://addons/world_runtime/scene_job.gd").new();session.add_child(photograph_job)
	photograph_job.start(load("res://addons/world_runtime/capture_world_previews_task.gd"),preload("res://addons/world_runtime/session_options.gd").user_arguments(args))
	photograph_pid=OS.get_process_id();photograph_cancelling=false
	generation_screen=load("res://addons/world_runtime/generation_screen.gd").new();generation_screen.cancel_path=cancel_path;add_child(generation_screen)
	generation_screen.cancel_requested.connect(cancel_photographs)
	generation_screen.panel.show_progress("Refreshing world photographs","Loading the saved world in an offscreen viewport…",0)
	generation_screen.cancel_button.text="Cancel photographs"
	generation_screen.diagnostics.provider=photograph_job.task.diagnostics
	var photograph:Texture2D=preload("res://addons/world_runtime/world_presentation.gd").image_for(photograph_slot)
	if photograph!=null:generation_screen.picture.texture=photograph
	photograph_job.task.progress_changed.connect(func(stage:String,completed:int,total:int,detail:Dictionary):
		if generation_screen!=null:
			var fraction:float=float(detail.get("stage_fraction",float(completed)/maxi(1,total)))
			generation_screen.panel.show_progress("Refreshing world photographs",str(detail.get("activity",stage)),fraction*100)
			generation_screen.panel.show_work(str(detail.get("work","")))
			generation_screen.diagnostics.observe(stage,{"completed":completed,"total":total,"details":detail}))
	photograph_deadline=Time.get_ticks_msec()+150000
	Engine.max_fps=60;photograph_button.disabled=true;photograph_cancel.disabled=false;photograph_cancel.show()
	notice.text="Photographing "+photograph_slot+" offscreen. Its saved world will not change."
func cancel_photographs()->void:
	if photograph_pid<0:return
	photograph_cancelling=true;photograph_job.cancel();photograph_cancel.disabled=true
	notice.text="Cancelling photograph capture…"
