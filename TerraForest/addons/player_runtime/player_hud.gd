# SPDX-License-Identifier: 0BSD
# Presentation only. Stack rules and mutations live in NativePlayerInventory.
extends CanvasLayer
const TextInputFocus=preload("res://addons/player_runtime/text_input_focus.gd")
const Mouse=preload("res://addons/world_runtime/mouse_ownership.gd")
signal views_changed
signal hud_refreshed
signal interaction_changed(text: String)
signal target_changed(title: String, remaining: int, maximum: int)
var packages: RefCounted
var presentation := preload("res://addons/tf_ui/hud_host.gd").new()
var _inventory_bar: HBoxContainer
var interaction_text := ""
signal tool_requested(item: int)
signal developer_tool_requested(slot: int)
const DEV_TOOLS=["Sculpt sphere","Sculpt box","Voxel cube","Build blocks","Place objects","Vegetation","Roads","World tools","Actors","Empty"]
var developer_belt := false:
	set(value):
		developer_belt = value
		if _inventory_bar != null: _update_belt_visibility()
var developer_slot:=8
signal actions_requested
signal menu_changed(open: bool)
signal inventory_changed
signal crafted(item: int)
signal consumed(item: int)
signal progression_changed
signal survival_changed
signal navigation_changed(tab:String)
signal drop_requested(slot: int, revision: int, count: int)
const ItemCatalog=preload("res://addons/player_runtime/item_catalog.gd")
const CATALOG: Dictionary=ItemCatalog.CATALOG
var tool_names: Dictionary=ItemCatalog.CATALOG.duplicate()
const MATERIALS: Dictionary=ItemCatalog.MATERIALS
const UI_LAYER:=20
const DRAG_LAYER:=31
# UI metadata is local so this addon remains independently loadable.
# woodland_accents checks it against the ecosystem catalog.
class GroundCatalog:
	const COUNT:=9
	const ITEMS: Array[int]=[201,204,205,206,207,208,209,210,212]
	const COSTS: Array[int]=[201,204,205,206,207,208,209,102,212]
	const NAMES: Array[String]=["Stone","Fern","Grass clump","White wildflower","Golden wildflower","Violet wildflower","Low bush","Dry twigs","Woody bush"]
var RESOURCES: Dictionary=ItemCatalog.RESOURCES.duplicate()
var addon_catalog:RefCounted
const GROUND_ITEMS: Dictionary={201:0,204:1,205:2,206:3,207:4,208:5,209:6,210:7,212:8}
var ground_tools_enabled:=false
var inventory: RefCounted
## Optional authority binding. Offline callers keep the same native operation;
## queued authority results never optimistically alter the local inventory.
var transfer_request:Callable
var developer_request:Callable
var spawn_request:Callable
var vehicle_request:Callable
var _pending_shape:Dictionary={}
var social:RefCounted
var player_list:Label
var party_tools:VBoxContainer
var supply_drop_request:Callable
var supply_collect_request:Callable
var bucket_request:Callable
var craft_request:Callable
var skill_request:Callable
var equipment_request:Callable
var use_request:Callable
var session_hint:Callable
var _pending_profile:Dictionary={}
var _pending_transfer:Dictionary={}
var _pending_equip:=-1
var equipping_inventory:=false
var _painted_revision:=-1
var _painted_slot:=-1
var _painted_selection:=-1
var _painted_weapon:=0
var reward_inbox: RefCounted
var progression: RefCounted
const Progression=preload("res://addons/player_runtime/progression_rules.gd")
const Consumables=preload("res://addons/player_runtime/consumables.gd")
var survival:RefCounted
var survival_active:Callable
var survival_status:Label
var item_context:PopupMenu
var context_item:Dictionary={}
var journal_panel:Control
var inventory_open:=false
var selected_slot: int=-1
var previous_mouse: int=Input.MOUSE_MODE_CAPTURED
var slots: Dictionary={} # Backpack controls keyed by native storage slot (10..31).
var belt: Array[Button]=[]
var modal: Control
var message: Label
var recipe_buttons: Array[Button]=[]
var crafting_panel: PanelContainer
var crafting_message: Label
var equipment: RefCounted
var character_panel: Control
var skills_panel: Control
var crafting_content: Control
var side_tabs: HBoxContainer
var active_tab:="Backpack"
var backpack_panel:Control
var quests_panel:Control
var developer_panel:PanelContainer
var developer_content:VBoxContainer
var developer_pages:Dictionary={}
var developer_menu:Node
var quests_notice:Label
var drop_layer: CanvasLayer
const Crafting=preload("res://addons/player_runtime/crafting.gd")
var state: Dictionary={}
var enabled:=true
var drag_layer_raised:=false
var base_layer:=UI_LAYER
var default_loadout:=PackedByteArray()
var temporary_world:=true
var active_item:=0
var active_slot: int=-1
var belt_cursor: int=-1
var ground_species: int=-1
var ground_hint: Label
var mode_hint: Label
var action_hint: Label
# The equipped weapon can have a local display name while the item catalog,
# recipes and serialized inventory keep the same identities.
var equipped_weapon_id:=0
var equipped_weapon_name:=""
var weapon_carry_only:=false
var interaction_hint: Label
var damage_feedback:Control
var session_health:=-1
var resource_feed:Control
var resource_gains_allowed:Callable
var editor_hint: String=""
var ground_feedback: String=""
var gameplay_construction:=false

func show_target_damage(target_name:String,remaining:int,maximum:int)->void:
	target_changed.emit(target_name, remaining, maximum)
	if damage_feedback!=null:damage_feedback.show_hit(target_name,remaining,maximum)

func show_interaction_hint(text: String) -> void:
	if interaction_text != text:
		interaction_text = text
		interaction_changed.emit(text)
	if interaction_hint==null:return
	if interaction_hint.text!=text:interaction_hint.text=text
	interaction_hint.visible=not text.is_empty() and not inventory_open

func show_active_tool(item: int) -> void:
	active_item=item
	if not slots.is_empty(): refresh()

func show_ground_feedback(text: String) -> void:
	if text==ground_feedback: return
	ground_feedback=text
	_refresh_ground_hint()

func show_ground_tool(species: int) -> void:
	ground_feedback=""
	ground_species=species
	if not slots.is_empty(): refresh()

func _refresh_ground_hint() -> void:
	if ground_hint==null: return
	ground_hint.visible=ground_species>=0 and not inventory_open and not session_hint.is_valid()
	if ground_species<0: return
	var names: Array[String]=GroundCatalog.NAMES
	var items: Array[int]=GroundCatalog.COSTS
	var choices: Array[String]=[]
	var available:=0
	for i in range(GroundCatalog.COUNT):
		choices.append("%d %s%s"%[i+1,names[i]," [selected]" if i==ground_species else ""])
	for row: Dictionary in state.slots:
		if row.item==items[ground_species]: available+=int(row.count)
	var cost: String=("Place: 1 %s · have %d"%[MATERIALS.get(items[ground_species],names[ground_species]),available]) if gameplay_construction else "Free placement · editor"
	ground_hint.text=names[ground_species]+" · "+cost+"\n"+("E collect" if gameplay_construction else "LMB / E remove")+" · RMB place · Hold Alt: plant settings"
	if not ground_feedback.is_empty(): ground_hint.text+="\n"+ground_feedback

static func stack_limit(item:int)->int:
	return ItemCatalog.stack_limit(item)

func item_stack_limit(item:int)->int:
	return addon_catalog.stack_limit(item) if addon_catalog!=null else ItemCatalog.stack_limit(item)

func prepare() -> bool:
	if inventory!=null: return true
	if not ClassDB.class_exists("NativePlayerInventory"):
		GDExtensionManager.load_extension("res://addons/player_runtime/player_runtime.gdextension")
	if not ClassDB.class_exists("NativePlayerInventory"):
		push_error("Player inventory extension unavailable");enabled=false;return false
	inventory=ItemCatalog.create_inventory()
	if inventory==null:return false
	reward_inbox=ClassDB.instantiate("NativeRewardInbox")
	progression=Progression.create()
	if progression==null:inventory=null;return false
	survival=Consumables.create()
	if survival==null:inventory=null;return false
	equipment=ItemCatalog.create_equipment(inventory)
	if equipment==null:return false
	if not ItemCatalog.grant_starter_loadout(inventory,gameplay_construction):
		inventory=null
		return false
	default_loadout=inventory.capture_storage_snapshot()
	return true

func capture_snapshot() -> PackedByteArray:
	return inventory.capture_storage_snapshot()

func restore_snapshot(data: PackedByteArray) -> bool:
	if not inventory.restore_storage_snapshot(data): return false
	if resource_feed!=null:resource_feed.reset(inventory.snapshot(),equipment.snapshot(1))
	selected_slot=-1
	active_slot=-1;active_item=0;belt_cursor=-1
	if not slots.is_empty(): refresh()
	return true

func _ready() -> void:
	layer=UI_LAYER
	if not prepare(): return
	modal=Control.new()
	message=Label.new()
	var bar:=HBoxContainer.new()
	bar.position=Vector2(370,940)
	bar.add_theme_constant_override("separation",8)
	add_child(bar)
	for i in range(10):
		var button=preload("res://addons/player_runtime/inventory_slot.gd").new();button.controller=self;button.slot=i
		button.custom_minimum_size=Vector2(110,84)
		button.focus_mode=Control.FOCUS_NONE
		button.pressed.connect(func(): select_slot(i) if inventory_open and not developer_belt else select_belt_slot(i))
		bar.add_child(button);belt.append(button)
	add_child(modal);modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	item_context=PopupMenu.new();item_context.name="InventoryItemContext";item_context.add_item("Use",0);add_child(item_context)
	item_context.id_pressed.connect(func(_identity:int):
		if inventory_open and not context_item.is_empty():use_item(context_item.slot,context_item.revision))
	var survival_timer:=Timer.new();survival_timer.wait_time=1.0;survival_timer.timeout.connect(tick_survival);add_child(survival_timer);survival_timer.start()
	# Panels intercept UI input; the toolbelt remains reachable below them.
	modal.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var panel:=PanelContainer.new();panel.position=Vector2(660,200);panel.size=Vector2(1040,650)
	backpack_panel=panel
	modal.add_child(panel)
	var margin:=MarginContainer.new()
	for side in ["left","right","top","bottom"]: margin.add_theme_constant_override("margin_"+side,24)
	panel.add_child(margin)
	var column:=VBoxContainer.new();column.add_theme_constant_override("separation",16);margin.add_child(column)
	var title:=Label.new();title.text="BACKPACK";title.add_theme_font_size_override("font_size",28);var title_row:=HBoxContainer.new();title.size_flags_horizontal=Control.SIZE_EXPAND_FILL;title_row.add_child(title);column.add_child(title_row)
	var close_button:=Button.new();close_button.name="InventoryClose";close_button.text="×";close_button.custom_minimum_size=Vector2(42,42);close_button.focus_mode=Control.FOCUS_NONE
	close_button.tooltip_text="Close inventory · Tab / Esc";close_button.add_theme_font_size_override("font_size",26);close_button.pressed.connect(func():set_open(false))
	var detail:=Label.new()
	detail.text="Drag to move. Right-click a stack, then click a slot to place half."
	column.add_child(detail)
	var grid:=GridContainer.new();grid.columns=8;grid.add_theme_constant_override("h_separation",8);grid.add_theme_constant_override("v_separation",8);column.add_child(grid)
	for i in range(10,32):
		var button=preload("res://addons/player_runtime/inventory_slot.gd").new();button.controller=self;button.slot=i;button.custom_minimum_size=Vector2(110,75);button.focus_mode=Control.FOCUS_NONE
		button.pressed.connect(func(): select_slot(i))
		grid.add_child(button);slots[i]=button

	crafting_panel=PanelContainer.new();crafting_panel.position=Vector2(220,200);crafting_panel.size=Vector2(420,650);modal.add_child(crafting_panel)
	developer_panel=PanelContainer.new();developer_panel.position=Vector2(220,200);developer_panel.size=Vector2(1480,650);developer_panel.visible=false;modal.add_child(developer_panel)
	var developer_style:=StyleBoxFlat.new();developer_style.bg_color=Color(0.025,0.045,0.05,0.98);developer_style.set_corner_radius_all(8);developer_panel.add_theme_stylebox_override("panel",developer_style)
	developer_content=VBoxContainer.new();developer_content.size_flags_horizontal=Control.SIZE_EXPAND_FILL;developer_content.size_flags_vertical=Control.SIZE_EXPAND_FILL;developer_panel.add_child(developer_content)
	drop_layer=CanvasLayer.new();drop_layer.layer=19;add_child(drop_layer)
	var drop_target=preload("res://addons/player_runtime/world_drop_target.gd").new();drop_target.hud=self;drop_layer.add_child(drop_target);drop_target.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);drop_layer.hide()
	side_tabs=HBoxContainer.new();side_tabs.position=Vector2(220,142);side_tabs.size=Vector2(1480,48);side_tabs.add_theme_constant_override("separation",10);modal.add_child(side_tabs)
	for tab in ["Backpack","Character","Skills","Journal","Map","Quests","Players"]:
		var button:=Button.new();button.text=tab;button.custom_minimum_size=Vector2(122,48);button.focus_mode=Control.FOCUS_NONE;button.pressed.connect(show_side.bind(tab));side_tabs.add_child(button)
	var spacer:=Control.new();spacer.size_flags_horizontal=Control.SIZE_EXPAND_FILL;side_tabs.add_child(spacer);side_tabs.add_child(close_button)
	var craft_margin:=MarginContainer.new()
	for side in ["left","right","top","bottom"]:craft_margin.add_theme_constant_override("margin_"+side,20)
	crafting_panel.add_child(craft_margin)
	var side_host:=VBoxContainer.new();craft_margin.add_child(side_host)
	var scroll:=ScrollContainer.new();scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL;scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;side_host.add_child(scroll);crafting_content=scroll
	var recipes:=VBoxContainer.new();recipes.size_flags_horizontal=Control.SIZE_EXPAND_FILL;recipes.add_theme_constant_override("separation",14);scroll.add_child(recipes)
	character_panel=preload("res://addons/player_runtime/character_panel.gd").new();character_panel.hud=self;side_host.add_child(character_panel);character_panel.hide()
	skills_panel=preload("res://addons/player_runtime/skills_panel.gd").new();skills_panel.hud=self;side_host.add_child(skills_panel);skills_panel.hide()
	journal_panel=preload("res://addons/player_runtime/reading_journal.gd").new();journal_panel.hud=self;side_host.add_child(journal_panel);journal_panel.hide()
	quests_panel=VBoxContainer.new();side_host.add_child(quests_panel);quests_panel.hide()
	player_list=Label.new();side_host.add_child(player_list)
	player_list.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	player_list.custom_minimum_size.x=370
	player_list.add_theme_font_size_override("font_size",19)
	player_list.add_theme_color_override("font_color",Color("d4f5ea"))
	player_list.hide()
	party_tools=VBoxContainer.new();side_host.add_child(party_tools)
	party_tools.add_theme_constant_override("separation",10)
	party_tools.hide()
	_refresh_players()
	var quests_title:=Label.new();quests_title.text="QUESTS";quests_title.add_theme_font_size_override("font_size",26);quests_panel.add_child(quests_title)
	quests_notice=Label.new();quests_notice.text="No active quest.";quests_notice.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;quests_notice.custom_minimum_size=Vector2(370,80);quests_panel.add_child(quests_notice)
	var craft_label:=Label.new();craft_label.text="CRAFTING";craft_label.add_theme_font_size_override("font_size",26);recipes.add_child(craft_label)
	var craft_help:=Label.new();craft_help.text="Click a recipe to craft one batch.";recipes.add_child(craft_help)
	for i in Crafting.RECIPES.size():
		var button:=Button.new();button.custom_minimum_size=Vector2(370,94);button.alignment=HORIZONTAL_ALIGNMENT_LEFT;button.focus_mode=Control.FOCUS_NONE
		for visual in ["normal","hover","pressed","disabled"]:
			var style:=StyleBoxFlat.new();style.bg_color=Color("203a34") if visual in ["hover","pressed"] else Color("142420")
			style.border_color=Color("608d79") if visual!="disabled" else Color("33413c");style.set_border_width_all(1);style.set_corner_radius_all(6)
			for edge in [SIDE_LEFT,SIDE_RIGHT,SIDE_TOP,SIDE_BOTTOM]:style.set_content_margin(edge,12)
			button.add_theme_stylebox_override(visual,style)
		button.add_theme_color_override("font_disabled_color",Color("879b93"))
		button.pressed.connect(craft_recipe.bind(i));recipes.add_child(button);recipe_buttons.append(button)
	crafting_message=Label.new();crafting_message.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;crafting_message.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	crafting_message.text="Recipes use materials in your inventory. Mining adds resources directly.";recipes.add_child(crafting_message)
	message.text="Drag outside to drop. Right-click or Shift-drag to split a stack."
	message.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;message.custom_minimum_size.y=42
	column.add_child(message)
	_inventory_bar = bar
	if packages == null:
		# Small standalone inventory screens have no world or installation service.
		packages = preload("res://addons/tf_runtime/engine/package_host.gd").new()
		for folder in ["tf_runtime", "tf_ui", "tf_player_hud"]:
			var path := "res://addons/%s/module.json" % folder
			if FileAccess.file_exists(path): packages.stage(path, true)
		packages.activate_discovered()
	modal.hide()
	presentation.changed.connect(_bind_views)
	presentation.bind(packages, self)
	get_viewport().size_changed.connect(_layout_feed, CONNECT_DEFERRED)
	show_side("Crafting");refresh()

func _exit_tree() -> void:
	presentation.close()

func _bind_views() -> void:
	# Only the original components receive legacy widget writes. Independent
	# views bind to the state and signals on this controller instead.
	const CLASSIC := "terraforest.player_hud"
	action_hint = presentation.view("action_hint", CLASSIC)
	mode_hint = presentation.view("controls", CLASSIC)
	ground_hint = presentation.view("ground_hint", CLASSIC)
	interaction_hint = presentation.view("interaction", CLASSIC)
	survival_status = presentation.view("survival", CLASSIC)
	damage_feedback = presentation.view("target_health", CLASSIC)
	resource_feed = presentation.view("resource_feed", CLASSIC)
	if resource_feed != null and not resource_feed.initialized:
		resource_feed.reset(inventory.snapshot(), equipment.snapshot(1))
	_layout_feed()
	_update_belt_visibility()
	show_interaction_hint(interaction_text)
	if not state.is_empty():
		refresh_action_hint()
		refresh_survival()
	views_changed.emit()

func _layout_feed() -> void:
	if not is_instance_valid(resource_feed): return
	var counter := presentation.view("ammunition")
	var bottom := 72.0
	if counter != null and counter.has_method("bottom_clearance"):
		bottom = maxf(bottom, counter.bottom_clearance())
	resource_feed.offset_top = -bottom - 258
	resource_feed.offset_bottom = -bottom

func _update_belt_visibility() -> void:
	# The same ten controls double as inventory drop targets and editor tools.
	_inventory_bar.visible = modal.visible or developer_belt or presentation.uses_shared("toolbelt")

func notice_top() -> float:
	return action_hint.position.y - 44 if action_hint != null else get_viewport().get_visible_rect().size.y - 212

func refresh_action_hint()->void:
	_refresh_ground_hint()
	if session_hint.is_valid():
		if action_hint!=null:action_hint.text=session_hint.call(active_item)
		if mode_hint!=null:mode_hint.text="1–9 / 0 / Wheel equip · Tab inventory · T chat · F1 console · Esc menu" if transfer_request.is_valid() else "T chat · F1 console · Esc menu · Multiplayer"
		return
	if action_hint!=null:
		action_hint.text=editor_hint if not editor_hint.is_empty() else {0:"Empty hands | Left mouse: punch / dig | E interact",1:"Pickaxe | Hold left mouse: attack / dig | Best against stone",2:"Hatchet | Hold left mouse: attack / dig | Best against wood",3:"Repair hammer | Left mouse: attack | Right mouse: repair",4:"Assembly tool | Right mouse: place | Left mouse: attack | Hold Alt: tool settings",5:"Shovel | Hold left mouse: dig / attack | G drop",6:"Wooden torch | Hold left mouse: attack | Lights while held | G drop",7:"Carbine | Left mouse: fire | Right mouse: aim | R reload",9:"PX9 Eclipse | Hold left mouse: fire | Right mouse: aim | R reload | I inspect | G drop",8:"Ranger AR | Hold left mouse: automatic fire | Right mouse: aim | R reload",222:"Explosive barrel | Right mouse: place | H grid/free | R rotate | G drop | Shoot to detonate"}.get(active_item,"Holding "+MATERIALS.get(active_item,RESOURCES.get(active_item,"item"))+(" | Right mouse: place | H grid/free | R rotate | G drop" if ItemCatalog.Objects.ITEMS.has(active_item) else " | Right mouse: place | G drop" if active_item in MATERIALS or active_item in GROUND_ITEMS or active_item in [202,203,211,501] or ItemCatalog.Objects.ITEMS.has(active_item) else " | G drop | E interact"))
	if action_hint!=null and active_item==equipped_weapon_id and editor_hint.is_empty() and not equipped_weapon_name.is_empty():
		var fire:="automatic fire" if active_item==8 else "fire"
		var inspect:=" | I inspect" if active_item==9 else ""
		if weapon_carry_only:action_hint.text=equipped_weapon_name+" | Switch to first person to fire | G drop"
		else:action_hint.text=equipped_weapon_name+" | Hold left mouse: "+fire+" | Right mouse: aim | R reload"+inspect+" | G drop"
	if action_hint!=null and addon_catalog!=null and addon_catalog.can_use(active_item):action_hint.text=tool_names.get(active_item,"Tool")+" | Left mouse: use | G drop"
	if mode_hint!=null:mode_hint.text="1–9 / 0"+" / Wheel equip · Tab inventory · M map · F1 console · Esc menu · "+("Gameplay" if gameplay_construction else "Development")
	if action_hint!=null and active_item>0 and not developer_belt and not "G drop" in action_hint.text:action_hint.text+=" | G drop"
	if action_hint!=null and Consumables.ITEMS.has(active_item):action_hint.text="%s | Left mouse: %s | G drop"%[Consumables.ITEMS[active_item].name,Consumables.verb(active_item)]
	if action_hint!=null and active_slot>=0 and active_item>=401 and active_item<=411 and not developer_belt:
		var water_amount:int=state.slots[active_slot].water_ml
		var bucket_state:String="Full" if water_amount==1000000 else "Empty" if water_amount==0 else "Older partial: refill first"
		action_hint.text="Bucket - %s | Left mouse: collect 1 water unit | Right mouse: place 1 water unit | G drop"%bucket_state

func _paint_slot(i:int)->void:
	var row: Dictionary=state.slots[i]
	var item_name: String=tool_names.get(row.item,MATERIALS.get(row.item,RESOURCES.get(row.item,"Empty")))
	if row.item==equipped_weapon_id and not equipped_weapon_name.is_empty():item_name=equipped_weapon_name
	if i>=10:
		slots[i].set_appearance(row.count==0,false,i==selected_slot)
		slots[i].present(row,item_name)
	if i<10:
		belt[i].disabled=false
		if developer_belt:
			belt[i].clear_presentation()
			belt[i].text="%d\n%s"%[(i+1)%10,DEV_TOOLS[i]]
			belt[i].tooltip_text=DEV_TOOLS[i]
			belt[i].set_appearance(i==9,i==developer_slot,false)
		else:
			belt[i].present(row,item_name,str((i+1)%10))
			belt[i].set_appearance(row.count==0,i==active_slot,i==selected_slot)

func _record_belt()->void:
	_painted_revision=-1 if developer_belt or inventory_open else int(state.revision)
	_painted_slot=active_slot
	_painted_selection=selected_slot
	_painted_weapon=equipped_weapon_id

func refresh() -> void:
	_refresh_inventory(false)

func _refresh_inventory(selection_only:bool)->void:
	if equipping_inventory:return
	deliver_mining_rewards()
	# A count, water level, ownership or inventory revision change still
	# uses the full transaction path. An ordinary belt switch changes only
	# the two highlights, any alternate weapon labels and the action hint.
	if selection_only and not inventory_open and not developer_belt and _painted_revision==inventory.get_revision() and _painted_revision==state.get("revision",-1):
		refresh_action_hint()
		for i in 10:
			var id:int=state.slots[i].item
			if i==active_slot or i==_painted_slot or i==selected_slot or i==_painted_selection \
					or (id>0 and (id==_painted_weapon or id==equipped_weapon_id)):
				_paint_slot(i)
		_record_belt()
		hud_refreshed.emit()
		return
	var latest: Dictionary=inventory.snapshot()
	# A carried/worn transfer is one native transaction delivered by two private
	# components. Observe totals only after both owners publish that gesture.
	if resource_feed!=null and _pending_profile.get("kind","")!="equipment":resource_feed.observe(latest,equipment.snapshot(1))
	var inventory_changed_since_view: bool=latest.revision!=state.get("revision",-1)
	# Empty hands have no action slot, but the gameplay belt still highlights
	# its cursor. Only a refill of that empty position can restore the tool.
	if active_slot<0 and active_item==0 and enabled and not developer_belt and not inventory_open \
			and belt_cursor>=0 and belt_cursor<10 and not state.is_empty() \
			and state.slots[belt_cursor].count==0 and latest.slots[belt_cursor].count>0:
		active_slot=belt_cursor
		selected_slot=-1
	state=latest
	if active_slot>=0 and active_slot<32 and int(state.slots[active_slot].count)==0:
		active_slot=-1;active_item=0;_request_tool(0)
	elif inventory_changed_since_view and active_slot>=0 and active_item!=int(state.slots[active_slot].item):
		active_item=int(state.slots[active_slot].item);_request_tool(active_item)
	# Keep a real belt cursor even when the starting kit has no tools.
	if active_slot<0 and active_item==0 and enabled and not developer_belt and not inventory_open:
		if belt_cursor<0:belt_cursor=0
		selected_slot=belt_cursor
	refresh_action_hint()
	for i in range(32):_paint_slot(i)
	_record_belt()
	_refresh_recipes()
	character_panel.refresh()
	if skills_panel.visible:skills_panel.refresh()
	if journal_panel.visible:journal_panel.refresh()
	refresh_survival()
	hud_refreshed.emit()
	if developer_belt and mode_hint!=null:mode_hint.text="Development toolbelt | 1-9 / 0 / Wheel select | Hold Alt: tool controls | Esc: session | ~ gameplay"

func bind_roster(service:RefCounted)->void:
	social=service
	social.roster_changed.connect(_refresh_players)
	social.quality_changed.connect(_refresh_player_list)
	_refresh_players()

func _refresh_player_list()->void:
	if player_list==null:return
	if social==null or social.players.is_empty():player_list.text="PLAYERS\n\nNo active server."
	else:player_list.text="PLAYERS   /   %d connected\n\n%s"%[social.players.size(),"\n\n".join(social.roster_lines())]

func _refresh_players()->void:
	if player_list==null:return
	_refresh_player_list()
	_refresh_party()
	refresh_developer_tabs()

func _party_button(row:HBoxContainer,title:String,action:String,target:int=0)->void:
	var button:=Button.new()
	button.text=title
	button.custom_minimum_size.y=42
	button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	row.add_child(button)
	button.pressed.connect(func():
		var error:String=social.party_action(action,target)
		if not error.is_empty():message.text=error)

func _refresh_party()->void:
	for child in party_tools.get_children():
		party_tools.remove_child(child);child.queue_free()
	if social==null or not social.players.has(social.local_id()):return
	var id:int=social.local_id()
	var leader:int=social.party(id)
	var inviter:int=social.invitation(id)
	var heading:=Label.new()
	heading.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	heading.add_theme_color_override("font_color",Color("92e3c3"))
	heading.text="PARTY   /   Invite someone to share quests." if leader==0 else "PARTY   /   %s leads · %d members"%[social.players[leader].name,social.members(id).size()]
	party_tools.add_child(heading)
	var actions:=HBoxContainer.new();party_tools.add_child(actions)
	if inviter>0:
		heading.text="%s invited you to join their party."%social.players[inviter].name
		_party_button(actions,"Accept","accept",inviter)
		_party_button(actions,"Decline","decline",inviter)
		return
	if leader==0:_party_button(actions,"Create party","create")
	else:_party_button(actions,"Leave party","leave")
	if leader!=0 and leader!=id:return
	var choices:=OptionButton.new()
	choices.custom_minimum_size.y=42
	for other:int in social.players:
		if other==id or social.party(other) not in [0,id]:continue
		choices.add_item("#%d   %s"%[other,social.players[other].name])
		choices.set_item_metadata(choices.item_count-1,other)
	if choices.item_count==0:choices.free();return
	party_tools.add_child(choices)
	var manage:=HBoxContainer.new();party_tools.add_child(manage)
	var select_player:=func(index:int):
		for child in manage.get_children():
			manage.remove_child(child);child.queue_free()
		var target:int=choices.get_item_metadata(index)
		if social.party(target)==id:_party_button(manage,"Remove from party","kick",target)
		else:_party_button(manage,"Invite to party","invite",target)
	choices.item_selected.connect(select_player)
	select_player.call(0)

func developer_allowed()->bool:
	if not transfer_request.is_valid() and (social==null or social.local_id()==0):return true
	return developer_request.is_valid() and social!=null and social.can_develop()

func request_developer_items(item:int,count:int,shape:int=0)->bool:
	if not developer_request.is_valid() or not developer_allowed() or not _pending_shape.is_empty():return false
	var revision:int=inventory.snapshot().revision
	var result:Dictionary=developer_request.call(item,count,revision)
	get_parent()._show_lake_notice(result.reason)
	if result.ok:
		if shape>0:
			_pending_shape={"item":item,"shape":shape,"request":result.get("request",0),"before":revision,"accepted":not result.get("pending",false)}
			_settle_shape()
			return true
		refresh()
		if inventory_open:show_side("Backpack")
	return result.ok

func developer_receipt(request:int,result:Dictionary)->void:
	if _pending_shape.get("request",-1)!=request:return
	if not result.ok:_pending_shape.clear();return
	_pending_shape.accepted=true
	_settle_shape()

func _settle_shape()->void:
	if _pending_shape.is_empty() or not _pending_shape.accepted or inventory.snapshot().revision<=_pending_shape.before:return
	var selection:=_pending_shape
	_pending_shape={}
	if not developer_allowed() or not inventory_open or active_tab!="Dev Shapes":return
	developer_menu.dev_shapes.equipped_shapes[selection.item]=selection.shape
	set_open(false)
	equip_item(selection.item)

func show_side(tab: String,focus_search:bool=true) -> void:
	if tab=="Crafting":tab="Backpack"
	if developer_pages.has(tab):
		if not developer_allowed():
			message.text="The server owner must grant admin access first.";return
		player_list.hide()
		party_tools.hide()
		active_tab=tab
		backpack_panel.visible=false;crafting_panel.visible=false;crafting_content.visible=false
		character_panel.visible=false;skills_panel.visible=false;journal_panel.visible=false;quests_panel.visible=false
		character_panel.set_active(false);developer_panel.visible=true
		for title in developer_pages:developer_pages[title].visible=title==tab
		if tab=="Dev Spawner" and developer_menu.get("spawner")!=null:developer_menu.spawner.refresh()
		if tab=="Dev Shapes" and developer_menu.get("dev_shapes")!=null:developer_menu.dev_shapes.refresh()
		for button in side_tabs.get_children():
			if button is Button:button.modulate=Color(0.55,1,0.8) if button.text==tab else Color.WHITE
		if inventory_open:
			if focus_search:
				var search:LineEdit
				match tab:
					"Dev Bag":search=developer_menu.dev_bag.search
					"Dev Shapes":search=developer_menu.dev_shapes.search
					"Dev Spawner":search=developer_menu.spawner.search
				if search!=null:search.grab_focus();search.select_all()
			navigation_changed.emit(tab)
		return
	if not tab in ["Backpack","Character","Skills","Journal","Map","Quests","Players"]:return
	active_tab=tab
	developer_panel.visible=false
	for page in developer_pages.values():page.visible=false
	backpack_panel.visible=tab!="Map";crafting_panel.visible=tab!="Map"
	crafting_content.visible=tab=="Backpack";character_panel.visible=tab=="Character"
	skills_panel.visible=tab=="Skills"
	journal_panel.visible=tab=="Journal"
	quests_panel.visible=tab=="Quests"
	player_list.visible=tab=="Players"
	party_tools.visible=tab=="Players"
	character_panel.set_active(inventory_open and tab=="Character")
	if skills_panel.visible:skills_panel.refresh()
	if journal_panel.visible:journal_panel.refresh()
	for button in side_tabs.get_children():
		if button is Button:button.modulate=Color(0.55,1,0.8) if button.text==tab else Color.WHITE
	if inventory_open:navigation_changed.emit(tab)

func mount_developer_pages(menu:Node,pages:Dictionary)->void:
	developer_menu=menu
	for title in ["Dev Bag","Dev Shapes","Dev Spawner"]:
		var page:Control=pages.get(title)
		if page==null:continue
		page.reparent(developer_content);page.visible=false;page.size_flags_horizontal=Control.SIZE_EXPAND_FILL;page.size_flags_vertical=Control.SIZE_EXPAND_FILL
		developer_pages[title]=page
		var tab:=Button.new();tab.text=title;tab.custom_minimum_size=Vector2(132,48);tab.focus_mode=Control.FOCUS_NONE;tab.pressed.connect(show_side.bind(title));side_tabs.add_child(tab);side_tabs.move_child(tab,side_tabs.get_child_count()-2)
	refresh_developer_tabs()

func show_developer_page(title:String)->void:
	if not developer_pages.has(title):return
	if developer_menu.opened or developer_menu.workspace:
		developer_menu.set_open(false)
		if developer_menu.opened or developer_menu.workspace:return
	if not inventory_open:set_open(true)
	show_side(title)

func refresh_developer_tabs()->void:
	if is_instance_valid(developer_menu) and developer_menu.has_method("refresh_server_access"):developer_menu.refresh_server_access()
	if developer_pages.is_empty():return
	var shared:bool=not developer_allowed()
	for button:Node in side_tabs.get_children():
		if button is Button and developer_pages.has(button.text):button.visible=not shared
	if active_tab in developer_pages:show_side("Backpack" if shared else active_tab,false)

# Bounded event-driven delivery. The persisted inbox is an internal safety journal,
# not a second inventory; legacy rewards and full-inventory overflow retry on changes.
func deliver_mining_rewards() -> int:
	if reward_inbox==null or inventory==null:return 0
	var result:Dictionary=reward_inbox.claim_available(inventory,inventory.get_revision())
	var delivered:int=result.get("delivered",0) if result.ok else 0
	if delivered>0:inventory_changed.emit()
	return delivered

func _equippable(item: int) -> bool:
	return item in tool_names or (ground_tools_enabled and item in GROUND_ITEMS)

func equip(slot: int) -> void:
	if slot<0 or slot>=10:return
	if developer_belt:
		developer_slot=slot;developer_tool_requested.emit(slot);refresh();return
	equip_inventory(slot)

func equip_inventory(slot: int) -> void:
	if (not enabled and not inventory_open and not transfer_request.is_valid()) or inventory==null or slot<0 or slot>=32:return
	state=inventory.snapshot()
	if slot<10 and int(state.slots[slot].count)==0:
		active_slot=-1;active_item=0;selected_slot=slot;belt_cursor=slot;publish_equipment(0);return
	if slot>=10:
		# Equip from the backpack by moving/swapping into an actual belt slot.
		var destination: int=active_slot if active_slot>=0 and active_slot<10 else 0
		for i in 10:
			if state.slots[i].count==0:destination=i;break
		if state.slots[slot].count>0:
			var result: Dictionary=transfer_stack(slot,destination,state.slots[slot].count,state.revision)
			if not result.ok:message.text="Cannot equip that stack; inventory refreshed";refresh();return
			if result.get("pending",false):_pending_equip=destination;message.text="Equipping…";return
			inventory_changed.emit();state=inventory.snapshot()
		else:
			active_slot=-1;active_item=0;publish_equipment(0);return
		slot=destination
	active_slot=slot;active_item=int(state.slots[slot].item)
	selected_slot=-1;belt_cursor=slot
	publish_equipment(active_item)

func publish_equipment(item:int)->void:
	# The world synchronously updates mode, the tool model and hints. Draw
	# the belt and inventory once with all of those listener changes applied.
	_request_tool(item)
	_refresh_inventory(true)

func _request_tool(item:int)->void:
	var outer_equip:=equipping_inventory
	equipping_inventory=true
	tool_requested.emit(item)
	equipping_inventory=outer_equip

func equip_item(item: int) -> bool:
	state=inventory.snapshot()
	for i in 32:
		if state.slots[i].item==item:equip_inventory(i);return true
	return false

func equip_first_tool_if_unselected() -> bool:
	if not enabled or developer_belt or inventory==null or active_slot>=0:return false
	var current:Dictionary=inventory.snapshot()
	for slot in 10:
		if current.slots[slot].count>0 and current.slots[slot].item in tool_names:
			equip_inventory(slot);return true
	return false

func _refresh_recipes() -> void:
	var counts: Dictionary={}
	for row: Dictionary in state.slots:counts[row.item]=int(counts.get(row.item,0))+int(row.count)
	for i in recipe_buttons.size():
		var recipe: Dictionary=Crafting.RECIPES[i]
		var requirements: PackedStringArray=[]
		var affordable:=true
		for j in range(0,recipe.costs.size(),2):
			var item: int=recipe.costs[j];var cost: int=recipe.costs[j+1];var have: int=counts.get(item,0)
			requirements.append("%s %d / %d"%[RESOURCES.get(item,MATERIALS.get(item,"Item")),have,cost])
			affordable=affordable and have>=cost
		var output: int=recipe.outputs[0]
		recipe_buttons[i].text="%s x%d\n%s\n%s"%[MATERIALS.get(output,RESOURCES.get(output,"Item")),recipe.outputs[1]," | ".join(requirements),"Click to craft" if affordable else "Need more materials"]
		recipe_buttons[i].disabled=not affordable
		recipe_buttons[i].tooltip_text="Owned / required. One click crafts one batch; output space is checked before consuming materials."

func craft_recipe(recipe: int) -> void:
	if not enabled or not inventory_open: return
	if not _pending_profile.is_empty():return
	var result:Dictionary
	if craft_request.is_valid():result=craft_request.call(recipe,1,state.revision,progression.snapshot().revision)
	else:result=Crafting.craft(inventory,recipe,1,state.revision,null if developer_belt else progression,survival)
	if result.get("pending",false):
		_pending_profile={"kind":"craft","recipe":recipe,"inventory":inventory.snapshot().revision,"progression":progression.snapshot().revision,"xp":progression.snapshot().xp}
		message.text="Crafting…"
	elif result.ok:
		_craft_completed(recipe)
		_present_crafting_experience(result)
		message.text="Crafted supplies · "+("temporary world; not saved" if temporary_world else "F5 saves world")
		inventory_changed.emit()
	elif result.reason=="full": message.text="Not enough output space. Free a slot or craft fewer; inputs are retained."
	elif result.reason=="insufficient_items": message.text="Not enough materials. Gather the ingredients shown beside this recipe."
	else: message.text="Craft rejected (%s). Inventory refreshed; try again."%result.reason
	crafting_message.text=message.text
	refresh()

func _craft_completed(recipe: int) -> void:
	if recipe >= 0 and recipe < Crafting.RECIPES.size():
		crafted.emit(Crafting.RECIPES[recipe].outputs[0])

func _present_crafting_experience(result:Dictionary)->void:
	if int(result.get("experience",0))<=0:return
	progression_changed.emit()
	if resource_feed!=null:resource_feed.gain_experience(result.experience,result.level)

func spend_skill(skill:int,revision:int)->Dictionary:
	if not _pending_profile.is_empty():return {"ok":false,"reason":"Player action pending"}
	var result:Dictionary=skill_request.call(skill,revision) if skill_request.is_valid() else progression.spend(skill,revision)
	if result.get("pending",false):_pending_profile={"kind":"skill","inventory":inventory.snapshot().revision,"progression":progression.snapshot().revision}
	elif result.ok:progression_changed.emit()
	return result

func profile_action_receipt(kind:String,result:Dictionary)->void:
	if _pending_profile.get("kind","")==kind:
		if not result.get("ok",false):_pending_profile.clear()
		else:
			_pending_profile.received=true
			if kind=="craft":_pending_profile.required_xp=int(_pending_profile.xp)+int(result.get("experience",0))
			_settle_profile_action()
	if kind=="craft" and result.get("ok",false):_present_crafting_experience(result)
	if kind=="use" and result.get("ok",false):_present_use_result(result)
	if kind!="use" or not result.get("ok",false):message.text={"craft":"Supplies crafted","skill":"Skill improved","equipment":"Equipment changed"}.get(kind,"Action completed") if result.get("ok",false) else result.get("reason","Player action refused")
	crafting_message.text=message.text
	refresh()

func move_equipment(taking:bool,source:int,destination:int,revision:int,equipment_revision:int)->Dictionary:
	if not _pending_profile.is_empty():return {"ok":false,"reason":"Player action pending"}
	var result:Dictionary=equipment_request.call(taking,source,destination,revision,equipment_revision) if equipment_request.is_valid() else equipment.drag_slots(1,inventory,taking,not taking,source,destination,1,revision,equipment_revision)
	if result.get("pending",false):_pending_profile={"kind":"equipment","inventory":inventory.snapshot().revision,"equipment":equipment.container_patch_state().revision}
	return result

func _settle_equipment()->void:
	_settle_profile_action()

func _settle_profile_action()->void:
	# Private component records and command receipts use independent lanes.
	# Keep one normal gesture pending until both sides of that action arrive.
	if _pending_profile.is_empty() or not _pending_profile.get("received",false):return
	var complete:=false
	match String(_pending_profile.kind):
		"equipment":complete=inventory.snapshot().revision>_pending_profile.inventory and equipment.container_patch_state().revision>_pending_profile.equipment
		"craft":complete=inventory.snapshot().revision>_pending_profile.inventory and progression.snapshot().xp>=int(_pending_profile.get("required_xp",0))
		"skill":complete=progression.snapshot().revision>_pending_profile.progression
		"use":complete=inventory.snapshot().revision>_pending_profile.inventory and survival.snapshot().revision>_pending_profile.survival
	if complete:
		var recipe := int(_pending_profile.get("recipe",-1))
		_pending_profile.clear()
		if recipe>=0:_craft_completed(recipe)

func authoritative_equipment_received()->void:
	_settle_equipment();refresh()

func authoritative_survival_received()->void:
	_settle_profile_action()
	survival_changed.emit();refresh_survival()

func authoritative_progression_received()->void:
	_settle_profile_action()
	progression_changed.emit()
	if skills_panel!=null and skills_panel.visible:skills_panel.refresh()

func award_experience(amount:int)->int:
	if progression==null or developer_belt or amount<=0:return 0
	var result:Dictionary=progression.award(survival.scale_experience(amount),progression.snapshot().revision)
	if not result.ok or result.gained==0:return 0
	progression_changed.emit()
	if resource_feed!=null:resource_feed.gain_experience(result.gained,result.level)
	if skills_panel!=null and skills_panel.visible:skills_panel.refresh()
	return result.gained

func skill_damage(skill:int,base:int)->int:
	return base if progression==null or developer_belt else survival.scale_damage(progression.scale_action(skill,base))

func use_item(slot:int,expected_revision:int)->bool:
	if (not enabled and not inventory_open) or developer_belt:return false
	if not _pending_profile.is_empty():return false
	var result:Dictionary=use_request.call(slot,expected_revision,survival.snapshot().revision) if use_request.is_valid() else survival.use(inventory,progression,slot,expected_revision,survival.snapshot().revision)
	if not result.ok:
		message.text={"already_full":"Already full; food kept.","stale_revision":"Inventory changed; select the item again."}.get(result.reason,"Item cannot be used.")
		return false
	if result.get("pending",false):
		_pending_profile={"kind":"use","inventory":inventory.snapshot().revision,"survival":survival.snapshot().revision};message.text="Using item…";return true
	result.merge({"slot":slot});_present_use_result(result)
	return true

func _present_use_result(result:Dictionary)->void:
	var entry:Dictionary=Consumables.ITEMS[result.item]
	consumed.emit(result.item)
	if entry.xp>0:message.text="Read %s · +%d XP\n%s"%[entry.name,result.xp,entry.text]
	elif entry.get("drink",false):message.text="Drank %s · Food restored"%entry.name
	else:message.text="Ate %s · Food restored"%entry.name
	inventory_changed.emit();survival_changed.emit()
	if result.xp>0:
		progression_changed.emit()
		if resource_feed!=null:resource_feed.gain_experience(result.xp,result.level)
	if int(result.get("slot",-1))==active_slot and active_slot>=0:equip_inventory(active_slot)
	else:refresh()

func item_input(slot:int,event:InputEvent)->bool:
	if not inventory_open or developer_belt or not event is InputEventMouseButton or not event.pressed:return false
	if slot<0 or slot>=32 or not Consumables.ITEMS.has(int(state.slots[slot].item)):return false
	if event.button_index==MOUSE_BUTTON_LEFT and event.double_click:
		use_item(slot,state.revision);return true
	if event.button_index==MOUSE_BUTTON_RIGHT:
		context_item={"slot":slot,"revision":state.revision};item_context.position=Vector2i(get_viewport().get_mouse_position());item_context.popup();return true
	return false

func tick_survival()->void:
	if not use_request.is_valid() and survival_active.is_valid() and survival_active.call() and survival.advance(1000):survival_changed.emit()
	refresh_survival()

func refresh_survival()->void:
	if survival_status==null:return
	survival_status.visible=enabled and not developer_belt and not inventory_open and survival_active.is_valid() and survival_active.call()
	if not survival_status.visible:return
	var condition:Dictionary=survival.snapshot()
	var percent:=ceili(float(condition.food_ms)*100.0/condition.food_max_ms)
	var lines:=PackedStringArray(["Food %d%%%s"%[percent," · Starving: -20% damage" if percent==0 else " · Hungry: -10% damage" if percent<=20 else ""]])
	if session_health>=0:lines.insert(0,"Health %d%%"%session_health if session_health>0 else "Defeated · returning to spawn")
	for identity:int in condition.effects:
		var seconds:=ceili(condition.effects[identity]/1000.0)
		lines.append("%s · %d:%02d"%[Consumables.EFFECTS[identity].name,seconds/60,seconds%60])
	var text:="\n".join(lines)
	if survival_status.text!=text:survival_status.text=text

func select_slot(slot: int) -> void:
	# Click selects; dragging moves. Selection must never relocate an item.
	selected_slot=-1 if selected_slot==slot else slot
	belt_cursor=slot if slot>=0 and slot<10 else belt_cursor
	refresh()

func select_belt_slot(slot:int)->void:
	if slot<0 or slot>=10:return
	belt_cursor=slot
	if developer_belt:
		developer_slot=slot;developer_tool_requested.emit(slot);refresh();return
	if inventory_open:
		select_slot(slot);return
	var state_now:Dictionary=inventory.snapshot()
	if int(state_now.slots[slot].count)>0:
		equip_inventory(slot)
	else:
		active_slot=-1;active_item=0;selected_slot=slot;tool_requested.emit(0);refresh()

func cycle_toolbelt(direction:int)->void:
	if direction==0:return
	var current:=belt_cursor
	if current<0:current=active_slot
	if current<0:
		current=9 if direction<0 else 0
	else:
		current=posmod(current+direction,10)
	belt_cursor=current
	if developer_belt:
		developer_slot=current;developer_tool_requested.emit(current);refresh();return
	if inventory_open:
		selected_slot=current;refresh();return
	var state_now:Dictionary=inventory.snapshot()
	if int(state_now.slots[current].count)>0:
		equip_inventory(current)
	else:
		active_slot=-1;active_item=0;selected_slot=current;tool_requested.emit(0);refresh()

func pointer_over_toolbelt()->bool:
	var point:=get_viewport().get_mouse_position()
	for button in belt:
		if is_instance_valid(button) and button.is_visible_in_tree() and button.get_global_rect().has_point(point):return true
	return false

func set_open(value: bool) -> void:
	if not enabled or inventory==null or inventory_open==value: return
	if not value and get_viewport().gui_is_dragging():get_viewport().gui_cancel_drag()
	inventory_open=value
	if not value:item_context.hide();context_item={}
	if value:
		if damage_feedback!=null:damage_feedback.clear()
		previous_mouse=Input.mouse_mode
		Mouse.set_mode(get_parent(),Input.MOUSE_MODE_VISIBLE)
	else:
		Mouse.set_mode(get_parent(),previous_mouse)
		selected_slot=-1
	refresh()
	modal.visible=value
	_update_belt_visibility()
	drop_layer.visible=value
	menu_changed.emit(value)
	if value:show_side("Backpack")
	else:character_panel.set_active(false)

func _input(event: InputEvent) -> void:
	if drag_layer_raised and event is InputEventMouseButton and not event.pressed:restore_drag_layer()
	if not enabled: return
	if event is InputEventKey and not event.echo and event.physical_keycode not in [KEY_ESCAPE,KEY_TAB] and TextInputFocus.owns(get_viewport()):return
	if event is InputEventKey and event.pressed and not event.echo:
		if inventory_open and event.physical_keycode==KEY_ESCAPE and get_viewport().gui_is_dragging():
			get_viewport().gui_cancel_drag()
			get_viewport().set_input_as_handled()
			return
		if event.physical_keycode==KEY_ESCAPE and item_context.visible:
			item_context.hide();get_viewport().set_input_as_handled();return
		# OS window switching must never open (or close) the inventory.
		if event.physical_keycode==KEY_TAB and (event.alt_pressed or event.meta_pressed or Input.is_physical_key_pressed(KEY_ALT)):return
		if event.physical_keycode==KEY_TAB or (inventory_open and event.physical_keycode==KEY_ESCAPE):
			set_open(not inventory_open);get_viewport().set_input_as_handled();return
		if event.alt_pressed and event.physical_keycode in [KEY_1,KEY_2,KEY_3,KEY_4,KEY_5,KEY_6,KEY_7,KEY_8,KEY_9,KEY_0]:
			equip(9 if event.physical_keycode==KEY_0 else event.physical_keycode-KEY_1);get_viewport().set_input_as_handled();return

func _unhandled_key_input(_event: InputEvent) -> void:
	# Let quantity entry and dropdown navigation receive GUI keyboard events.
	if inventory_open: get_viewport().set_input_as_handled()

func drag_data(_side: String,slot: int,whole:=false) -> Dictionary:
	if inventory==null or not inventory_open or (developer_belt and slot<10):return {}
	var current:Dictionary=inventory.snapshot()
	var row: Dictionary=current.slots[slot]
	if row.count==0:return {}
	selected_slot=-1
	return {"owner":get_instance_id(),"side":"player","equipment_revision":equipment.snapshot(1).store_revision,"slot":slot,"count":maxi(1,int(row.count)/2) if not whole and Input.is_key_pressed(KEY_SHIFT) else row.count,"revision":current.revision}

func raise_drag_layer()->void:
	if drag_layer_raised:return
	drag_layer_raised=true;layer=DRAG_LAYER

func restore_drag_layer()->void:
	if not drag_layer_raised:return
	drag_layer_raised=false;layer=base_layer

func set_above_ui(value:bool)->void:
	base_layer=DRAG_LAYER if value else UI_LAYER
	if not drag_layer_raised:layer=base_layer
func accepts_drag(_side: String,_slot: int,data: Variant) -> bool:
	return inventory_open and not (developer_belt and _slot<10) and data is Dictionary and data.get("owner",0)==get_instance_id()
func drop_stack(side: String,slot: int,data: Variant) -> void:
	if not accepts_drag(side,slot,data):return
	var result: Dictionary
	if data.get("side","")=="equipment":
		# Clothing may leave the character only into an empty or compatible carried slot.
		var target: Dictionary=inventory.snapshot().slots[slot]
		if target.item!=0 and preload("res://addons/player_runtime/character_panel.gd").TYPES.get(int(target.item),-1)!=data.slot:return
		result=move_equipment(true,data.slot,slot,data.revision,data.equipment_revision)
	else:result=transfer_stack(data.slot,slot,data.count,data.revision)
	if result.ok and not result.get("pending",false):inventory_changed.emit()
	message.text="Moving stack…" if result.get("pending",false) else "Stack moved" if result.ok else "Cannot move that stack; inventory refreshed"
	selected_slot=-1;refresh()

func move_belt_to_backpack(slot:int,count:int,expected_revision:int)->Dictionary:
	if inventory==null or not inventory_open or slot<0 or slot>=10 or count<1:return {"ok":false,"reason":"invalid_transfer"}
	var current:Dictionary=inventory.snapshot()
	if current.revision!=expected_revision:return {"ok":false,"reason":"stale_revision"}
	var row:Dictionary=current.slots[slot]
	var item:int=row.item
	if item<=0 or int(row.count)<count:return {"ok":false,"reason":"insufficient_items"}
	var destination:=-1
	if item_stack_limit(item)>1:
		for index in range(10,32):
			var target:Dictionary=current.slots[index]
			if target.item==item and int(target.count)+count<=item_stack_limit(item):destination=index;break
	if destination<0:
		for index in range(10,32):
			if int(current.slots[index].count)==0:destination=index;break
	if destination<0:return {"ok":false,"reason":"full"}
	var result:Dictionary=transfer_stack(slot,destination,count,expected_revision)
	if not result.ok:return result
	if result.get("pending",false):return result
	if slot==active_slot and int(inventory.snapshot().slots[slot].count)==0:
		active_slot=-1;active_item=0;tool_requested.emit(0)
	inventory_changed.emit();refresh()
	return {"ok":true,"destination":destination}

func transfer_stack(source:int,destination:int,count:int,revision:int)->Dictionary:
	if not _pending_transfer.is_empty():return {"ok":false,"reason":"Inventory action pending"}
	var result:Dictionary=transfer_request.call(source,destination,count,revision) if transfer_request.is_valid() else inventory.transfer(source,destination,count,revision)
	if result.get("ok",false) and result.get("pending",false):_pending_transfer={"revision":revision}
	return result

func inventory_transfer_receipt(result:Dictionary)->void:
	if not result.get("ok",false):_pending_transfer.clear();_pending_equip=-1
	if message!=null:message.text="Stack moved" if result.get("ok",false) else result.get("reason","Inventory action refused")
	refresh()

func authoritative_inventory_received()->void:
	_settle_shape()
	_settle_equipment()
	if _pending_profile.get("kind","")=="use":authoritative_survival_received()
	if not _pending_transfer.is_empty() and inventory.snapshot().revision>_pending_transfer.revision:
		_pending_transfer.clear()
		var equip_slot:=_pending_equip;_pending_equip=-1
		if equip_slot>=0:equip_inventory(equip_slot)
	# Reconcile the received slot once, through the same refresh as solo play.
	refresh()

func clear_transfer_binding(binding:Callable)->void:
	if transfer_request!=binding:return
	for name:String in ["supply_drop_request","supply_collect_request","bucket_request","craft_request","skill_request","equipment_request","use_request"]:
		var action:Callable=get(name)
		if action.is_valid() and action.get_object()==binding.get_object():set(name,Callable())
	developer_request=Callable()
	spawn_request=Callable()
	vehicle_request=Callable()
	_pending_shape.clear()
	transfer_request=Callable();_pending_transfer.clear();_pending_profile.clear();_pending_equip=-1
	refresh_developer_tabs()

func set_item_catalog(catalog:RefCounted)->void:
	if addon_catalog!=null and addon_catalog.changed.is_connected(_refresh_item_catalog):addon_catalog.changed.disconnect(_refresh_item_catalog)
	addon_catalog=catalog
	if addon_catalog!=null:addon_catalog.changed.connect(_refresh_item_catalog)
	_refresh_item_catalog()
func _refresh_item_catalog()->void:
	tool_names=ItemCatalog.CATALOG.duplicate();RESOURCES=ItemCatalog.RESOURCES.duplicate()
	if addon_catalog!=null:
		RESOURCES.merge(addon_catalog.names())
		for item:int in addon_catalog.definitions:
			if addon_catalog.can_use(item):tool_names[item]=addon_catalog.definitions[item].name;RESOURCES.erase(item)
	if resource_feed!=null:
		resource_feed.names=tool_names.duplicate();resource_feed.names.merge(MATERIALS);resource_feed.names.merge(RESOURCES)
	if not slots.is_empty():refresh()
