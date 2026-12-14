# SPDX-License-Identifier: 0BSD
extends CanvasLayer
const TextInputFocus=preload("res://addons/player_runtime/text_input_focus.gd")
const Mouse=preload("res://addons/world_runtime/mouse_ownership.gd")
# Session/global actions and input focus. Tool controls live in tool_workspace.gd.
# Optional host-owned destination; standalone addons do not depend on demo scenes.
var world_browser_path: String=""
var world_page_factory:Callable
var addon_page_factory:Callable
var authoring_page_factory:Callable
var multiplayer_page_factory:Callable
var close_guard:Callable
var surface_catalog:RefCounted
var surface_picker:OptionButton
var world_map:CanvasLayer
var game: Node
var opened:=false
var workspace:=false
var developer:=false
var gameplay_slot:=-1
var developer_hud: CanvasLayer
var tool_workspace:CanvasLayer
var tilde_down:=-1
var tilde_chord:=false
var panel: PanelContainer
var mode_label: Label
var close_button:Button
var quit_button:Button
var session_message:Label
var message:Label:
	get:return tool_workspace.message if workspace and tool_workspace!=null else session_message
var mode_button: Button
var entry_fly_in_toggle:CheckButton
var drop_physics_toggle:CheckButton
var drop_size_toggle:CheckButton
var third_person_toggle:CheckButton
var overview_toggle:CheckButton
var world_editor_button:Button
var first_person_toggle:CheckButton
var first_person_shadows_toggle:CheckButton
var fullscreen_toggle:CheckButton
var background_fps_toggle:CheckButton
var building_lod_toggle:CheckButton
var player_actions:CanvasLayer
var impact_toggle:CheckButton
var breakup_toggle:CheckButton
var impact_style:OptionButton
var confirmation: ConfirmationDialog
var pending_action: Callable
var leaving_world:=false
var pages: Dictionary={}
var developer_pages: Dictionary={}
var navigation: Dictionary={}
var current_page:="Session"
var scroll: ScrollContainer
var content: VBoxContainer
var ready_to_dock:=false
var built:=false
var spawner:RefCounted
var server_hud:PanelContainer
var dev_bag:RefCounted
var dev_shapes:RefCounted
var usage_panel:VBoxContainer
const SERVER_KEYS:=[KEY_F2,KEY_F3,KEY_F4,KEY_F6,KEY_F7,KEY_F8,KEY_F10]
var site_button:Button
const DESCRIPTIONS={1:"Pickaxe: hold left mouse to attack or dig. Most effective on stone.",2:"Hatchet: hold left mouse to attack or dig. Most effective on wood.",3:"Repair hammer: left mouse attacks; right mouse repairs damaged blocks, objects and vehicles at swing contact.",4:"Assembly tool: left mouse attacks the aimed target; right mouse places the selected object.",5:"Shovel: hold left mouse to dig terrain or attack, with a two-handed thrust and lift.",6:"Wooden torch: hold left mouse for a blunt melee strike. Lights while held; switch slots to put it away. G drops it.",7:"Carbine: left mouse fires, right mouse aims, R reloads. Uses carbine cartridges.",9:"PX9 Eclipse: hold left mouse to repeat fire; right mouse aims; R reloads; I inspects. Uses PX9 cartridges. G drops it.",8:"Ranger assault rifle: hold left mouse for automatic fire; right mouse aims; R reloads. Uses Ranger cartridges.",222:"Explosive barrel: right mouse places on nearby ground. Shoot it to detonate."}
func button(parent: Node,text: String,action: Callable) -> Button:
	var out:=Button.new();out.text=text;out.custom_minimum_size.y=40;out.pressed.connect(action);parent.add_child(out);return out
func label(parent: Node,text: String) -> Label:
	var out:=Label.new();out.text=text;out.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;parent.add_child(out);return out
func page(title: String) -> VBoxContainer:
	var out:=VBoxContainer.new();out.add_theme_constant_override("separation",12);content.add_child(out);pages[title]=out;out.hide();return out
func padded_developer_page(page: VBoxContainer) -> VBoxContainer:
	var margin:=MarginContainer.new();margin.name="DeveloperPagePadding"
	margin.size_flags_vertical=Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_left",18)
	margin.add_theme_constant_override("margin_right",18)
	margin.add_theme_constant_override("margin_top",14)
	margin.add_theme_constant_override("margin_bottom",18)
	page.add_child(margin)
	var body:=VBoxContainer.new();body.name="DeveloperPageBody";body.add_theme_constant_override("separation",12);body.size_flags_horizontal=Control.SIZE_EXPAND_FILL;body.size_flags_vertical=Control.SIZE_EXPAND_FILL;margin.add_child(body)
	return body
func _ready() -> void:
	layer=40;developer=not game.construction_inventory.gameplay;game.help.hide()
	panel=PanelContainer.new();panel.position=Vector2(380,100);panel.size=Vector2(1160,800);panel.hide();add_child(panel)
	var style:=StyleBoxFlat.new();style.bg_color=Color(0.025,0.045,0.05,0.98)
	for edge in [SIDE_LEFT,SIDE_RIGHT,SIDE_TOP,SIDE_BOTTOM]:style.set_content_margin(edge,24)
	panel.add_theme_stylebox_override("panel",style)
	var root:=VBoxContainer.new();root.add_theme_constant_override("separation",14);panel.add_child(root)
	var header:=HBoxContainer.new();root.add_child(header)
	var title:=label(header,"TERRAFOREST / SESSION");title.add_theme_font_size_override("font_size",26);title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	close_button=button(header,"×",func():set_open(false));close_button.name="SessionClose";close_button.custom_minimum_size=Vector2(42,42);close_button.focus_mode=Control.FOCUS_NONE
	close_button.tooltip_text="Close menu · Esc";close_button.add_theme_font_size_override("font_size",26)
	mode_label=label(root,"")
	var columns:=HBoxContainer.new();columns.size_flags_vertical=Control.SIZE_EXPAND_FILL;columns.add_theme_constant_override("separation",24);root.add_child(columns)
	var sidebar:=VBoxContainer.new();sidebar.custom_minimum_size.x=220;columns.add_child(sidebar)
	navigation["Session"]=button(sidebar,"Session",show_page.bind("Session"))
	navigation["Player"]=button(sidebar,"Player",show_page.bind("Player"))
	navigation["Pistol trial"]=button(sidebar,"Pistol trial",show_page.bind("Pistol trial"))
	navigation["Graphics"]=button(sidebar,"Graphics",show_page.bind("Graphics"))
	navigation["Usage"]=button(sidebar,"Usage",show_page.bind("Usage"))
	if addon_page_factory.is_valid():navigation["Addons"]=button(sidebar,"Addons",show_page.bind("Addons"))
	if authoring_page_factory.is_valid():navigation["Authoring"]=button(sidebar,"Authoring",show_page.bind("Authoring"))
	if multiplayer_page_factory.is_valid():navigation["Multiplayer"]=button(sidebar,"Multiplayer",show_page.bind("Multiplayer"))
	navigation["Developer"]=button(sidebar,"Developer",show_page.bind("Developer"))
	if world_page_factory.is_valid():navigation["World"]=button(sidebar,"Destinations",show_page.bind("World"))
	quit_button=button(sidebar,"Save and quit",save_and_quit);quit_button.name="QuickSaveAndQuit"
	scroll=ScrollContainer.new();scroll.size_flags_horizontal=Control.SIZE_EXPAND_FILL;scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL;columns.add_child(scroll)
	content=VBoxContainer.new();content.size_flags_horizontal=Control.SIZE_EXPAND_FILL;scroll.add_child(content)
	if world_page_factory.is_valid():page("World").add_child(world_page_factory.call())
	if addon_page_factory.is_valid():page("Addons").add_child(addon_page_factory.call())
	if authoring_page_factory.is_valid():page("Authoring").add_child(authoring_page_factory.call())
	if multiplayer_page_factory.is_valid():page("Multiplayer").add_child(multiplayer_page_factory.call())
	var session:=page("Session")
	usage_panel=preload("res://addons/player_runtime/usage_panel.gd").new();page("Usage").add_child(usage_panel);usage_panel.build(game)
	var player:=page("Player")
	label(player,"Player").add_theme_font_size_override("font_size",22)
	game.combat.add_controls(self,player)
	game.combat.add_pistol_controls(self,page("Pistol trial"))
	drop_physics_toggle=CheckButton.new();drop_physics_toggle.text="Physical item drops"
	drop_physics_toggle.tooltip_text="Dropped items fall, bounce and settle. Applies to new drops; existing physical drops keep simulating. Off places new drops directly on clear ground."
	drop_physics_toggle.button_pressed=game.pickups.physics_enabled
	drop_physics_toggle.toggled.connect(game.pickups.set_physics_enabled);player.add_child(drop_physics_toggle)
	drop_size_toggle=CheckButton.new();drop_size_toggle.text="Original-size dropped items"
	drop_size_toggle.tooltip_text="Use the tool models' authored dimensions, including existing drops. Off keeps compact 35 cm representatives. Items without authored size metadata keep their current size."
	drop_size_toggle.button_pressed=game.pickups.full_size_enabled
	drop_size_toggle.toggled.connect(game.pickups.set_full_size_enabled);player.add_child(drop_size_toggle)
	var graphics:=page("Graphics")
	label(graphics,"Graphics").add_theme_font_size_override("font_size",22)
	if surface_catalog!=null:
		label(graphics,"Building surfaces")
		surface_picker=OptionButton.new();surface_picker.name="BuildingSurfaces";graphics.add_child(surface_picker)
		surface_picker.item_selected.connect(func(index:int):
			if surface_catalog.select(surface_picker.get_item_metadata(index)):game.terrain.changed_since_save=true)
		surface_catalog.changed.connect(_refresh_surfaces);_refresh_surfaces()
	fullscreen_toggle=CheckButton.new();fullscreen_toggle.text="Fullscreen (off: windowed)"
	fullscreen_toggle.toggled.connect(func(enabled:bool):game.Presentation.set_fullscreen(game.get_window(),enabled));graphics.add_child(fullscreen_toggle)
	background_fps_toggle=CheckButton.new();background_fps_toggle.name="LimitBackgroundFPS"
	background_fps_toggle.text="Limit to 15 FPS when the game is in the background"
	background_fps_toggle.tooltip_text="Reduce rendering while another window has focus. Multiplayer and loading keep their normal update rate."
	background_fps_toggle.set_pressed_no_signal(game.frame_pacing.limit_background)
	background_fps_toggle.toggled.connect(func(enabled:bool):
		var result:Error=game.frame_pacing.set_background_limit(enabled)
		if result!=OK:
			background_fps_toggle.set_pressed_no_signal(game.frame_pacing.limit_background)
			session_message.text="Could not save the background frame limit. "+error_string(result)
			return
		game._refresh_frame_cap())
	graphics.add_child(background_fps_toggle)
	var host:=get_tree().root.get_node_or_null("WorldSession")
	if host!=null and host.has_signal("presentation_changed"):
		host.presentation_changed.connect(func(enabled:bool):fullscreen_toggle.set_pressed_no_signal(enabled))
	building_lod_toggle=CheckButton.new();building_lod_toggle.text="Building distance detail (LOD)"
	building_lod_toggle.tooltip_text="Reduce distant building geometry conservatively. Near detail, individual blocks and collision stay unchanged."
	building_lod_toggle.toggled.connect(func(enabled:bool):preload("res://addons/structures/building_lod.gd").set_enabled(game.structures.blocks,enabled,not game.temporary_world));graphics.add_child(building_lod_toggle)
	label(session,"Your session").add_theme_font_size_override("font_size",22)
	label(session,"Hold Alt for tool controls. Tab: inventory · M: map (keep moving) · Ctrl: crouch · Hold `: player actions · Tap `: development belt.")
	button(session,"Save world",save_world)
	button(session,"Load saved world",func():confirm("Discard unsaved changes and reload?",reload_world))
	entry_fly_in_toggle=CheckButton.new();entry_fly_in_toggle.text="World entry fly-in (3 seconds)"
	entry_fly_in_toggle.tooltip_text="Start above the world after loading, then enter first person and play waking when applicable. Indoor arrivals fade into the character view. Space skips. Applies on the next world load."
	entry_fly_in_toggle.toggled.connect(game.player_view.entry.set_enabled);player.add_child(entry_fly_in_toggle)
	third_person_toggle=CheckButton.new();third_person_toggle.text="Third-person camera"
	third_person_toggle.toggled.connect(game.player_view.set_enabled);player.add_child(third_person_toggle)
	var feel_toggle:=CheckButton.new();feel_toggle.text="Player feel trial (movement and firing)"
	feel_toggle.tooltip_text="Subtle movement lag, landing response and firing kick. Turn off for the previous feel."
	feel_toggle.button_pressed=game.player_view.feel_enabled;feel_toggle.toggled.connect(game.player_view.set_feel_enabled)
	game.player_view.feel_toggle=feel_toggle;player.add_child(feel_toggle)
	var grip_toggle:=CheckButton.new();grip_toggle.name="NewEclipseGrip";grip_toggle.text="New Eclipse grip (preview)"
	grip_toggle.tooltip_text="Compare the new relaxed pistol hold. Off restores the original grip. Movement, aiming and actions retain their original animations during this preview."
	var grip_settings:=ConfigFile.new()
	var persist_grip:bool=not game.temporary_world and not ProjectSettings.get_setting("terraforest/offscreen_session",false)
	if persist_grip and grip_settings.load("user://eclipse_grip.cfg")==OK:
		game.tool_view.human.set_new_eclipse_grip(bool(grip_settings.get_value("grip","enabled",false)))
	grip_toggle.button_pressed=game.tool_view.human.handgun_grip.enabled
	grip_toggle.toggled.connect(func(enabled:bool):
		game.tool_view.human.set_new_eclipse_grip(enabled)
		if persist_grip:
			grip_settings.set_value("grip","enabled",enabled);grip_settings.save("user://eclipse_grip.cfg"))
	player.add_child(grip_toggle)
	overview_toggle=CheckButton.new();overview_toggle.text="World overview camera (preview)"
	overview_toggle.tooltip_text="Mouse orbits; wheel zooms from 3.4 to 1800 metres. WASD still moves your character. Terrain and distant buildings remain real geometry; full-world vegetation is not yet implemented. Turn off to return to your normal camera."
	overview_toggle.toggled.connect(game.player_view.set_overview);player.add_child(overview_toggle)
	first_person_toggle=CheckButton.new();first_person_toggle.text="First-person clipping protection"
	first_person_toggle.tooltip_text="Protect first-person hands, held items and effects from world clipping while keeping normal lighting and shadows. Does not change reach or allow hits through walls."
	first_person_toggle.toggled.connect(game.first_person_view.set_enabled);player.add_child(first_person_toggle)
	first_person_shadows_toggle=CheckButton.new();first_person_shadows_toggle.text="Detailed first-person shadows"
	first_person_shadows_toggle.tooltip_text="Optional separate close-up shadow pass. Off keeps the original world lighting and shadow detail using depth-only clipping protection."
	first_person_shadows_toggle.toggled.connect(game.first_person_view.set_shadows_enabled);player.add_child(first_person_shadows_toggle)
	var grid_settings:=VBoxContainer.new();grid_settings.name="BuildingGridFit";player.add_child(grid_settings)
	label(grid_settings,"Building-grid fit").add_theme_font_size_override("font_size",20)
	label(grid_settings,"Placement preference. Terrain and road generation preferences are grouped under Building-grid fit when creating a world.")
	var burial_toggle:=CheckButton.new();burial_toggle.text="Prefer embedding when it improves block fit"
	burial_toggle.tooltip_text="Keeps the integer grid. Never bury a cube more than 60 cm or replace a gap of 10 cm or less with deeper burial. Does not alter terrain or intentionally floating face placement."
	var burial_settings:=ConfigFile.new()
	var persist_burial:bool=not game.temporary_world and not ProjectSettings.get_setting("terraforest/offscreen_session",false)
	if persist_burial and burial_settings.load("user://building_preferences.cfg")==OK:game.prefer_block_burial=bool(burial_settings.get_value("building","prefer_embedding",true))
	burial_toggle.button_pressed=game.prefer_block_burial
	burial_toggle.toggled.connect(func(enabled:bool):
		game.prefer_block_burial=enabled
		if persist_burial:burial_settings.set_value("building","prefer_embedding",enabled);burial_settings.save("user://building_preferences.cfg"))
	grid_settings.add_child(burial_toggle)
	var developer_page:=page("Developer")
	label(developer_page,"Developer / diagnostics & experiments").add_theme_font_size_override("font_size",22)
	label(developer_page,"Global debugging and experimental settings. Item grants live in Dev Bag; block shapes live in Dev Shapes; entities and live vehicles live in Dev Spawner. Selected-tool controls remain on Alt.")
	mode_button=button(developer_page,"Development mode",toggle_developer)
	if game.has_method("open_world_editor"):
		world_editor_button=button(session,"World editor (preview)",game.open_world_editor)
	var diagnostics:=GridContainer.new();diagnostics.columns=2;developer_page.add_child(diagnostics)
	for entry in [["Diagnostics",KEY_F3],["Next test site",KEY_F2],["Next biome",KEY_F4],["LOD colours",KEY_F6],["Grass texture",KEY_F7],["Debug light",KEY_F8],["Terrain visualization",KEY_F10]]:
		var command:=button(diagnostics,entry[0],developer_command.bind(entry[1]))
		if entry[1]==KEY_F2:site_button=command
	if OS.has_feature("editor") and OS.has_feature("windows") and FileAccess.file_exists("res://tools/performance_lab.py"):
		button(diagnostics,"Performance lab…",open_performance_lab).name="PerformanceLab"
	var target_toggle:=CheckButton.new();target_toggle.text="Show targeting visuals for all tools / weapons (testing)"
	target_toggle.button_pressed=game.target_overlay.enabled
	target_toggle.toggled.connect(game.target_overlay.set_enabled);developer_page.add_child(target_toggle)
	if game.get("impact_effects")!=null:
		impact_toggle=CheckButton.new();impact_toggle.text="Impact particles (experimental)"
		impact_toggle.toggled.connect(game.impact_effects.set_enabled);developer_page.add_child(impact_toggle)
		var style_row:=HBoxContainer.new();developer_page.add_child(style_row)
		label(style_row,"Impact appearance").size_flags_horizontal=Control.SIZE_EXPAND_FILL
		impact_style=OptionButton.new();impact_style.add_item("Grounded");impact_style.add_item("Original baseline")
		impact_style.item_selected.connect(game.impact_effects.set_style);style_row.add_child(impact_style)
		breakup_toggle=CheckButton.new();breakup_toggle.text="Extra particles when objects break"
		breakup_toggle.toggled.connect(game.impact_effects.set_breakup_enabled);developer_page.add_child(breakup_toggle)
		game.impact_effects.settings_changed.connect(refresh_effects);refresh_effects()
	if game.get("startup_cooperative")==true:await get_tree().process_frame
	var dev_bag_page:=page("Dev Bag");var dev_bag_body:=padded_developer_page(dev_bag_page);dev_bag=preload("res://addons/player_runtime/developer_bag.gd").new();dev_bag.build(game,self,dev_bag_body);developer_pages["Dev Bag"]=dev_bag_page
	if game.get("startup_cooperative")==true:await get_tree().process_frame
	var dev_shapes_page:=page("Dev Shapes");var dev_shapes_body:=padded_developer_page(dev_shapes_page);dev_shapes=preload("res://addons/player_runtime/developer_shapes.gd").new();dev_shapes.build(game,self,dev_shapes_body);developer_pages["Dev Shapes"]=dev_shapes_page
	if game.get("startup_cooperative")==true:await get_tree().process_frame
	var dev_spawner_page:=page("Dev Spawner");var dev_spawner_body:=padded_developer_page(dev_spawner_page);spawner=preload("res://addons/player_runtime/developer_spawn.gd").new();spawner.build(game,self,dev_spawner_body);developer_pages["Dev Spawner"]=dev_spawner_page
	for page_title in developer_pages:
		var nav:Variant=navigation.get(page_title);if nav!=null:nav.queue_free();navigation.erase(page_title)
		pages.erase(page_title)
	if game.player_hud.has_method("mount_developer_pages"):game.player_hud.mount_developer_pages(self,developer_pages)
	server_hud=preload("server_hud.gd").new()
	add_child(server_hud)
	if not world_browser_path.is_empty():button(session,"World browser",func():confirm("Leave this temporary world and discard its changes?" if game.temporary_world else "Save this world and return to the world browser?",leave_to_browser))
	button(session,"Save and quit",save_and_quit)
	session_message=label(root,"")
	confirmation=ConfirmationDialog.new();confirmation.confirmed.connect(func():pending_action.call());add_child(confirmation)
	game.terrain.save_completed.connect(func(ok: bool):message.text="World saved" if ok else "Temporary world; changes are not saved" if game.temporary_world else "Save failed; check world status")
	game.player_hud.actions_requested.connect(func():set_open(true))
	game.player_hud.developer_tool_requested.connect(activate_developer_slot)
	game.player_hud.developer_belt=developer;game.player_hud.refresh()
	tool_workspace=preload("res://addons/player_runtime/tool_workspace.gd").new();tool_workspace.game=game;tool_workspace.menu=self;add_child(tool_workspace)
	developer_hud=preload("res://addons/player_runtime/developer_hud.gd").new();developer_hud.game=game;add_child(developer_hud)
	player_actions=preload("res://addons/player_runtime/player_actions.gd").new();player_actions.game=game;player_actions.menu=self;add_child(player_actions)
	panel.hide();refresh();dock_palettes.call_deferred();built=true
func dock_palettes() -> void:
	for pair in [["Building",game.construction_palette.panel],["Objects",game.model_tool.panel],["Roads",game.road_palette.panel]]:tool_workspace.dock(pair[0],pair[1])
	ready_to_dock=true;sync_panels()
	developer_hud.displayed_slot=-1;developer_hud.refresh()
func refresh_effects()->void:
	impact_toggle.set_pressed_no_signal(game.impact_effects.enabled)
	breakup_toggle.set_pressed_no_signal(game.impact_effects.breakup_enabled)
	breakup_toggle.disabled=not game.impact_effects.enabled
	impact_style.select(game.impact_effects.style);impact_style.disabled=not game.impact_effects.enabled
func save_and_quit()->void:
	if not leaving_world and not game.shutdown_requested:game._notification(NOTIFICATION_WM_CLOSE_REQUEST)

# Construct the tools only on demand. All sampling happens in a separate run.
func _lab_available()->bool:
	if leaving_world or game.shutdown_requested or game.loading_active or game.temporary_world or not game.terrain.world_ready:
		return false
	if not String(game.terrain.save_slot).is_valid_identifier():return false
	for provider:Dictionary in game.package_context.packages.entries("game.session"):
		if provider.value.mode!="idle":return false
	return true

func open_performance_lab()->void:
	if not _lab_available():
		message.text="Load a saved single-player world and finish any multiplayer session first."
		return
	var dialog:=_lab_dialog()
	add_child(dialog)
	dialog.close_requested.connect(dialog.queue_free)
	dialog.canceled.connect(dialog.queue_free)
	dialog.confirmed.connect(dialog.queue_free)
	dialog.popup_centered(Vector2i(530,305))

func _lab_dialog()->ConfirmationDialog:
	var dialog:=ConfirmationDialog.new()
	dialog.title="Performance lab"
	dialog.ok_button_text="Save, quit and run"
	var box:=VBoxContainer.new()
	box.add_theme_constant_override("separation",10)
	dialog.add_child(box)
	var scenarios:=OptionButton.new()
	scenarios.name="Scenario"
	box.add_child(scenarios)
	for entry in [["frames","Sprint and jump · frame breakdown"],["layers","Scene layers · two views"],["capacity","61 FPS capacity · minimal probes"],["streaming","Streaming · movement and turn"],["entities","Entities · callback timings"],["destruction","Mining and destruction"],["multiplayer","Local host and client · movement"]]:
		scenarios.add_item(entry[1])
		scenarios.set_item_metadata(scenarios.item_count-1,entry[0])
	var pacing:=OptionButton.new()
	box.add_child(pacing)
	for choice:String in ["Uncapped","Normal gameplay · 60 FPS with VSync","61 FPS cap"]:
		pacing.add_item(choice)
	var info:=label(box,"")
	info.custom_minimum_size.x=435
	var select:=func(index:int)->void:
		var mode:String=scenarios.get_item_metadata(index)
		pacing.disabled=mode in ["multiplayer","capacity"]
		if pacing.disabled:pacing.select(0)
		pacing.visible=mode!="multiplayer"
		var detail:="Run on a read-only snapshot of %s. The browser will open the local report."%game.terrain.save_slot
		if mode=="multiplayer":detail="Run two local processes on the isolated co-op fixture. The results folder will open."
		info.text="This will save and close the current game. "+detail+" Allow several minutes. Requires the Windows Python launcher."
	scenarios.item_selected.connect(select)
	select.call(0)
	dialog.confirmed.connect(func()->void:
		if not _lab_available() or (close_guard.is_valid() and not close_guard.call()):return
		var mode:String=scenarios.get_item_metadata(scenarios.selected)
		var args:=PackedStringArray(["-3","-B",ProjectSettings.globalize_path("res://tools/performance_lab.py"),
			"--after-pid",str(OS.get_process_id()),"--open","--mode",mode])
		if mode!="multiplayer":
			args.append_array(PackedStringArray(["--source",game.terrain.save_slot,"--godot",OS.get_executable_path(),
				"--pacing",["uncapped","gameplay","cap61"][pacing.selected]]))
		if OS.create_process("py.exe",args,false)<=0:
			message.text="Could not start the Windows Python launcher. The game is still open."
			return
		save_and_quit())
	return dialog

func typing()->bool:return server_hud!=null and server_hud.mode!=""
func visible_ui() -> bool:return opened or workspace or typing() or (world_map!=null and world_map.opened)
func pauses_world()->bool:return opened or workspace or (player_actions!=null and player_actions.opened)
func set_open(value: bool) -> void:
	if value and server_hud!=null and server_hud.mode!="":server_hud._close(false)
	if not value and opened and close_guard.is_valid() and not close_guard.call():return
	if value and player_actions!=null:player_actions.cancel()
	if value and world_map!=null and world_map.opened:world_map.set_open(false)
	var changing_focus: bool=value or visible_ui() or game.storage.opened or game.player_hud.inventory_open
	if changing_focus and developer_hud!=null:developer_hud.end_mouse_access()
	game.storage.close();game.pack_storage.close();game.player_hud.set_open(false)
	workspace=false;opened=value;panel.visible=value
	preload("res://addons/world_runtime/action_log.gd").record("ui.session_menu",{"open":value})
	game.player_hud.inventory_open=value;game.player_hud.enabled=not value and (game.motion_driver==null or game.motion_driver.inventory_available())
	if changing_focus:game._clear_motion()
	Mouse.set_mode(game,Input.MOUSE_MODE_VISIBLE if value or (developer_hud!=null and developer_hud.mouse_access) else Input.MOUSE_MODE_CAPTURED)
	if value:current_page=game.motion_driver.default_page() if game.motion_driver!=null else "Session"
	refresh();sync_panels()
func show_page(title: String) -> void:
	if game.motion_driver!=null and title in ["Developer","World"] and not server_admin():return
	preload("res://addons/world_runtime/action_log.gd").record("ui.session_page",{"page":title})
	if developer_pages.has(title):
		if game.player_hud.has_method("show_developer_page"):game.player_hud.show_developer_page(title)
		if title=="Dev Spawner":spawner.refresh()
		if title=="Dev Shapes":dev_shapes.refresh()
		return
	# Compatibility for addon callers; tool pages never enter the session window.
	if title=="Development":title="World tools"
	if title in tool_workspace.pages:open_tool_page(title);return
	if not pages.has(title):return
	if not opened:set_open(true)
	current_page=title;session_message.text="";scroll.set_deferred("scroll_vertical",0);refresh();sync_panels()
	if title=="Dev Spawner":spawner.refresh()
	if title=="Dev Shapes":dev_shapes.refresh()
func open_tool_page(title:String) -> void:
	if not ready_to_dock or not tool_workspace.pages.has(title):return
	if title=="Building" and not developer and game.equipped_tool not in game.player_hud.MATERIALS:return
	if title in ["Terrain","Roads","World tools","Actors","Water"] and not developer:return
	if game.world_vehicle.driving:message.text="Exit the vehicle before configuring tools.";return
	if game.loading_active or game.shutdown_requested:return
	if title in ["Building","Objects"]:
		set_open(false)
		if developer:activate_developer_slot(3 if title=="Building" else 4)
		elif title=="Objects" and game.equipped_tool!=4 and not game.player_hud.equip_item(4):
			game._show_lake_notice("Equip an owned assembly tool first.");return
	elif developer:
		var slot:int={"Terrain":game.player_hud.developer_slot if game.player_hud.developer_slot in [0,1,2] else 0,"Vegetation":5,"Roads":6,"World tools":7,"Water":7,"Actors":8}[title]
		if title!="Terrain" or not game.editor_tool_active or game.player_hud.developer_slot not in [0,1,2]:activate_developer_slot(slot)
	set_open(false);workspace=true;current_page=title
	game.player_hud.enabled=false;Mouse.set_mode(game,Input.MOUSE_MODE_VISIBLE);game._clear_motion()
	developer_hud.end_mouse_access();refresh();sync_panels()
func open_current_tool() -> void:
	var slot:int=developer_hud.context_slot()
	if slot>=0 and slot<tool_workspace.SLOT_PAGES.size():
		var title:String=tool_workspace.SLOT_PAGES[slot]
		if not title.is_empty():open_tool_page(title)
func sync_panels() -> void:
	for title in pages:pages[title].visible=opened and title==current_page
	if usage_panel!=null:usage_panel.set_active(opened and current_page=="Usage")
	if tool_workspace==null:return
	tool_workspace.panel.visible=workspace
	for title in tool_workspace.docked:tool_workspace.docked[title].visible=workspace and title==current_page
	for control in game.construction_palette.editor_controls:control.visible=developer
	if workspace:tool_workspace.show_tool(current_page)
func server_admin()->bool:
	return game.motion_driver!=null and game.player_hud.developer_allowed() and server_hud!=null and server_hud.social!=null and server_hud.social.can_develop()

func refresh_server_access()->void:
	if game.motion_driver==null:return
	var allowed:=server_admin()
	for title in ["Developer","World"]:
		if navigation.has(title):navigation[title].disabled=not allowed
	if not allowed and current_page in ["Developer","World"]:
		current_page="Multiplayer";sync_panels()
	if world_map!=null and world_map.opened:world_map.travel_hint.visible=allowed

func refresh() -> void:
	if world_editor_button!=null:world_editor_button.visible=developer
	building_lod_toggle.set_pressed_no_signal(game.structures.blocks.is_geometry_lod_enabled())
	fullscreen_toggle.set_pressed_no_signal(DisplayServer.window_get_mode() in [DisplayServer.WINDOW_MODE_FULLSCREEN,DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN])
	mode_label.text="DEVELOPMENT / free authoring" if developer else "GAMEPLAY / items and material costs"
	mode_button.text="Return to gameplay" if developer else "Enter development (~)"
	mode_button.visible=game.motion_driver==null
	site_button.text="Next test site" if game.motion_driver==null else "Destinations"
	for title in navigation:navigation[title].modulate=Color(0.65,1,0.8) if title==current_page else Color.WHITE
	if developer_hud!=null:developer_hud.refresh()
	if game.player_hud.has_method("refresh_developer_tabs"):game.player_hud.refresh_developer_tabs()
func choose_plant(species: int) -> void:
	if not game.ground_enabled:message.text="Ground cover is disabled in this launch.";return
	set_open(false)
	if developer:
		game.player_hud.active_slot=-1;game.player_hud.active_item=0;game.equipped_tool=0;game.tool_view.equip(0)
		game.player_hud.developer_slot=5;game.editor_tool_active=true;game._activate_ground_tool(species)
	elif not game.player_hud.equip_item(game.player_hud.GroundCatalog.ITEMS[species]):
		game._show_lake_notice("Gather this plant or stone first; its stack must be in your inventory.")
func editor_tool(tool: int) -> void:
	if not developer:return
	set_open(false);game.player_hud.active_slot=-1;game.player_hud.active_item=0;game.editor_tool_active=true;game.equipped_tool=0;game.tool_view.equip(0)
	game.player_hud.developer_slot={3:0,2:1,4:1,1:2}.get(tool,0);game._set_player_tool_mode(false,false,tool)
func open_inventory() -> void:
	if game.world_vehicle.driving:message.text="Exit the vehicle before opening inventory.";return
	set_open(false);game.player_hud.set_open(true)
func toggle_developer() -> void:
	if game.motion_driver!=null:return
	if game.loading_active or game.shutdown_requested or game.site_preparation.status=="running" or game.site_survey.busy or not game._foundation_placement.is_empty() or not game.road_palette.pending.is_empty() or not game.road_authoring.phase.is_empty() or game.terrain.pending_edit or game.construction_inventory.busy or not game.construction_inventory.pending_prefab.is_empty():
		message.text="Wait for the current world edit to finish.";return
	if not developer:gameplay_slot=game.player_hud.active_slot
	session_message.text=""
	developer=not developer
	game.construction_inventory.gameplay=not developer;game.model_tool.gameplay=not developer;game.player_hud.gameplay_construction=not developer;game.mining_rewards.enabled=not developer
	if not developer:game.fly=false
	developer_hud.end_mouse_access()
	var had_ui:=visible_ui();set_open(false)
	game.player_hud.developer_belt=developer;game.player_hud.active_slot=-1;game.player_hud.active_item=0;game._equip_player_tool(0)
	if developer:activate_developer_slot(game.player_hud.developer_slot)
	elif gameplay_slot>=0:game.player_hud.equip(gameplay_slot)
	else:game.player_hud.equip_first_tool_if_unselected()
	game.player_hud.refresh()
	if had_ui:set_open(true)
	refresh()
func activate_developer_slot(slot: int) -> void:
	if not developer or game.world_vehicle.driving:return
	game.player_hud.developer_slot=slot
	match slot:
		0:editor_tool(3)
		1:editor_tool(2)
		2:editor_tool(1)
		3,4:
			set_open(false);game.editor_tool_active=true;game.equipped_tool=0;game.tool_view.equip(0)
			game._set_player_tool_mode(true,slot==4,game.tool)
		5:choose_plant(maxi(0,game.player_hud.ground_species))
		6,7,8:
			set_open(false);game._equip_player_tool(0)
			game.player_hud.editor_hint="DEVELOPMENT | "+({6:"Roads",7:"World tools",8:"Actors"}[slot])+" | Hold Alt: tool controls"
		_:
			set_open(false);game._equip_player_tool(0)
	game.player_hud.refresh();refresh()

func toggle_flight() -> void:
	if game.world_vehicle.driving or game.loading_active or game.shutdown_requested:return
	game.fly=not game.fly;game.player.velocity=Vector3.ZERO;game._cancel_edit_input();refresh()
func confirm(text: String,action: Callable) -> void:
	pending_action=action;confirmation.dialog_text=text;confirmation.popup_centered(Vector2i(450,160))
func save_world() -> void:
	if game.world_vehicle.driving and not game.world_vehicle.safe_exit_position(game).is_finite():message.text="Park beside clear ground before saving.";return
	game.terrain.save_world();message.text="Saving..."
func reload_world() -> void:set_open(false);game.terrain.reload_world(false)
func leave_to_browser() -> void:
	if world_browser_path.is_empty() or not ResourceLoader.exists(world_browser_path):
		message.text="No world browser is configured by this project.";return
	if leaving_world or game.shutdown_requested:return
	if game.loading_active or not game.terrain.world_ready or game.terrain.stopping:
		message.text="Wait for world loading before leaving.";return
	if game.world_vehicle.driving and not game.world_vehicle.safe_exit_position(game).is_finite():
		message.text="Park beside clear ground before saving.";return
	leaving_world=true;panel.process_mode=Node.PROCESS_MODE_DISABLED
	game.shutdown_requested=true;game._cancel_edit_input();game._clear_motion()
	if not game.temporary_world:
		message.text="Saving before returning to worlds..."
		var result:={"received":false,"ok":false}
		var listener:=func(ok: bool):result.received=true;result.ok=ok
		game.terrain.save_completed.connect(listener)
		game.terrain.save_world()
		var deadline:=Time.get_ticks_msec()+30000
		while not result.received and game.terrain.latest_error.is_empty() and Time.get_ticks_msec()<deadline:
			await get_tree().process_frame
		game.terrain.save_completed.disconnect(listener)
		if not result.received or not result.ok:
			leaving_world=false;panel.process_mode=Node.PROCESS_MODE_INHERIT;game.shutdown_requested=false
			message.text="Save did not complete. Staying in this world; retry after checking world status.";return
	# Load the browser resource before stopping workers so a missing resource
	# leaves the current session usable.
	var browser=load(world_browser_path)
	if browser==null:
		leaving_world=false;panel.process_mode=Node.PROCESS_MODE_INHERIT;game.shutdown_requested=false;message.text="World browser could not be loaded.";return
	game._close_journal()
	await game.terrain.shutdown_after_edits()
	get_tree().change_scene_to_packed(browser)
func populate_settlement() -> void:
	if not developer:return
	set_open(false)
	game._populate_settlement_actors()
func patrol_actor() -> void:
	if not developer:return
	set_open(false)
	game._show_lake_notice(game.actor_authoring.command(game,false,true))
func run_command(key: int,shift: bool=false) -> void:
	if not developer:return
	set_open(false);var event:=InputEventKey.new();event.pressed=true;event.physical_keycode=key;event.shift_pressed=shift;game._unhandled_input(event)
func developer_command(key:int)->void:
	if game.motion_driver!=null:
		if not server_admin() or key not in SERVER_KEYS:return
		if key==KEY_F2:show_page("World");return
		set_open(false)
		game.server_diagnostic(key)
		return
	if not developer:message.text="Enter development mode above to use world diagnostics.";return
	run_command(key)
func _input(event: InputEvent) -> void:
	if server_hud!=null and server_hud.consume(event):return
	if world_editor_button!=null and game.world_editor_active():
		if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode==KEY_ESCAPE:
			game.world_editor.close()
			get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.physical_keycode==KEY_ESCAPE:
		if event.pressed and not event.echo and not leaving_world:preload("res://addons/player_runtime/escape_policy.gd").close_or_pause(self)
		get_viewport().set_input_as_handled();return
	if game.motion_driver!=null and event is InputEventKey and event.physical_keycode in SERVER_KEYS and server_admin():
		if event.pressed and not event.echo and not (event.ctrl_pressed or event.alt_pressed or event.meta_pressed) and not visible_ui() and not game.player_hud.inventory_open and not game.storage.opened and not TextInputFocus.owns(get_viewport()):
			developer_command(event.physical_keycode)
		get_viewport().set_input_as_handled();return
	if game.motion_driver!=null and game.motion_driver.menu_input(event):get_viewport().set_input_as_handled();return
	if event is InputEventKey and not event.echo and event.physical_keycode!=KEY_ESCAPE and TextInputFocus.owns(get_viewport()):return
	if (opened or workspace) and event is InputEventKey and event.pressed and not event.echo and event.physical_keycode==KEY_TAB:
		set_open(false);get_viewport().set_input_as_handled();return
	if game.motion_driver==null and game.vehicle_radial.consume(event):get_viewport().set_input_as_handled();return
	if player_actions!=null and player_actions.consume(event):get_viewport().set_input_as_handled();return
	if world_map!=null and world_map.opened:
		if world_map.embedded:
			if event is InputEventKey and event.pressed and not event.echo:
				if event.physical_keycode==KEY_M:game.player_hud.show_side("Backpack");get_viewport().set_input_as_handled()
				elif event.physical_keycode==KEY_TAB:game.player_hud.set_open(false);get_viewport().set_input_as_handled()
			return
		if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode in [KEY_M,KEY_ESCAPE,KEY_TAB]:
			world_map.set_open(false)
		if event is InputEventKey and event.physical_keycode not in [KEY_W,KEY_A,KEY_S,KEY_D,KEY_SPACE,KEY_CTRL,KEY_SHIFT]:get_viewport().set_input_as_handled()
		return
	if world_map!=null and event is InputEventKey and event.pressed and not event.echo and event.physical_keycode==KEY_M and tilde_down<0:
		world_map.set_open(true);get_viewport().set_input_as_handled();return

	if leaving_world:
		get_viewport().set_input_as_handled();return
	if game.player_view.consume(event):get_viewport().set_input_as_handled();return
	if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		var over_belt:bool=game.player_hud.pointer_over_toolbelt()
		if not visible_ui() and (not game.player_hud.inventory_open or over_belt) and not game.storage.opened and not game.world_vehicle.driving and not game.loading_active and game.app_focused and (Input.mouse_mode==Input.MOUSE_MODE_CAPTURED or over_belt):
			var step:=1 if event.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1
			game.player_hud.cycle_toolbelt(step)
			get_viewport().set_input_as_handled()
		return
	if not event is InputEventKey or event.echo:return
	# Consume chords before gameplay input; F must never reach the headlamp.
	if tilde_down>=0:
		# Movement releases must reach the controller while the chord is held.
		if event.physical_keycode in [KEY_W,KEY_A,KEY_S,KEY_D,KEY_SPACE,KEY_SHIFT,KEY_CTRL]:return
		if event.pressed:
			tilde_chord=true
			if event.physical_keycode==KEY_F:
				if not developer:toggle_developer()
				toggle_flight()
		get_viewport().set_input_as_handled();return
	if workspace:
		# GUI gets typing, dropdowns and scrolling; world keys never reach tools.
		return
	if visible_ui() or (developer_hud.mouse_access and Input.mouse_mode!=Input.MOUSE_MODE_CAPTURED):return
	if event.pressed and not game.player_hud.inventory_open:
		if event.physical_keycode==KEY_G:
			if game.motion_driver!=null and not game.player_hud.supply_drop_request.is_valid():get_viewport().set_input_as_handled();return
			if not developer and not (event.ctrl_pressed or event.alt_pressed or event.meta_pressed) and game.player_hud.active_slot>=0 and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
				game._drop_inventory_supply(game.player_hud.active_slot,game.player_hud.inventory.snapshot().revision,1)
			get_viewport().set_input_as_handled();return
		if event.physical_keycode in [KEY_1,KEY_2,KEY_3,KEY_4,KEY_5,KEY_6,KEY_7,KEY_8,KEY_9,KEY_0]:
			game.player_hud.equip(9 if event.physical_keycode==KEY_0 else event.physical_keycode-KEY_1);get_viewport().set_input_as_handled()
		elif (event.ctrl_pressed and event.physical_keycode==KEY_R) or (event.physical_keycode==KEY_H and game.motion_driver==null) or event.physical_keycode in [KEY_B,KEY_P,KEY_T,KEY_G] or (not developer and event.physical_keycode in [KEY_F2,KEY_F3,KEY_F4,KEY_F6,KEY_F7,KEY_F8,KEY_F10,KEY_J,KEY_K,KEY_V,KEY_L]):
			get_viewport().set_input_as_handled()

func _notification(what: int) -> void:
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT:tilde_down=-1;tilde_chord=false

func _refresh_surfaces()->void:
	if surface_picker==null:return
	surface_picker.clear()
	for entry:Dictionary in surface_catalog.choices():
		surface_picker.add_item(entry.name);var index:=surface_picker.item_count-1
		surface_picker.set_item_metadata(index,entry.id)
		if entry.id==surface_catalog.selected:surface_picker.select(index)
