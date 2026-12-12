extends RefCounted
const Icons=preload("res://addons/player_runtime/item_icons.gd")
const TextInputFocus=preload("res://addons/player_runtime/text_input_focus.gd")
const ItemCatalog=preload("res://addons/player_runtime/item_catalog.gd")
const PackNavigation=preload("res://addons/player_runtime/catalog_packs.gd")
const ObjectPacks=preload("res://addons/structures/pack_registry.gd")
var game:Node
var menu:CanvasLayer
var search:LineEdit
var category:OptionButton
var count:SpinBox
var summary:Label
var empty:Label
var entries:Dictionary={}
var catalog:Dictionary={}
var grid:GridContainer
var preview:PopupPanel
var pack_selector:PackNavigation
var item_packs:Dictionary={}
func build(host:Node,session:CanvasLayer,parent:VBoxContainer)->void:
	game=host;menu=session
	menu.label(parent,"Dev Bag").add_theme_font_size_override("font_size",24)
	menu.label(parent,"Click an item to add the chosen quantity. Hold Shift while clicking for one full stack, including ammunition. These are free developer grants, even in gameplay mode. Carried vehicle items stay here; live vehicles and creatures belong in Dev Spawner.")
	pack_selector=PackNavigation.new();parent.add_child(pack_selector);parent=pack_selector.content
	var row:=HBoxContainer.new();parent.add_child(row)
	search=LineEdit.new();TextInputFocus.configure(search);search.placeholder_text="Search items by name or ID…";search.clear_button_enabled=true;search.size_flags_horizontal=Control.SIZE_EXPAND_FILL;row.add_child(search)
	category=OptionButton.new()
	for title:String in ["All items","Tools","Building materials","Resources & plants","Clothing","Water containers","Vehicles","Objects & furniture"]:category.add_item(title)
	ObjectPacks.discover()
	row.add_child(category)
	count=SpinBox.new();count.custom_minimum_size.x=120;count.min_value=1;count.max_value=999;count.value=1;count.prefix="Qty ";row.add_child(count)
	summary=menu.label(parent,"")
	var results:VBoxContainer=pack_selector.create_results()
	grid=GridContainer.new();grid.columns=3;grid.add_theme_constant_override("h_separation",8);grid.add_theme_constant_override("v_separation",8);results.add_child(grid)
	catalog.merge(game.player_hud.tool_names);catalog.merge(game.player_hud.MATERIALS);catalog.merge(game.player_hud.RESOURCES)
	var identities:Array=catalog.keys();identities.sort()
	for item:int in identities:
		if item>=401 and item<=411:catalog[item]="Water bucket (empty)" if item==401 else "Water bucket (%d L)"%(item-401)
		var entry:=Button.new();entry.custom_minimum_size=Vector2(0,94);entry.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		entry.text="%s\n#%d"%[catalog[item],item];entry.icon=Icons.texture(item);entry.expand_icon=true;entry.add_theme_constant_override("icon_max_width",48)
		entry.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;entry.tooltip_text="Click: chosen quantity · Shift-click: full stack (%d)"%game.player_hud.item_stack_limit(item);entry.pressed.connect(give.bind(item));grid.add_child(entry);entries[item]=entry
	preview=preload("res://addons/player_runtime/item_preview.gd").new();parent.add_child(preview)
	if game.player_hud.addon_catalog!=null:game.player_hud.addon_catalog.changed.connect(_refresh_addon_items)
	empty=menu.label(results,"No matching items. Clear the search or choose another category.")
	search.text_changed.connect(func(_value:String):filter_items());category.item_selected.connect(func(_index:int):filter_items());filter_items()
	pack_selector.selection_changed.connect(filter_items)
	_refresh_addon_items()
func item_category(item:int)->int:
	if ItemCatalog.Objects.ITEMS.has(item) or item==222:return 7
	if game.player_hud.tool_names.has(item):return 1
	if game.player_hud.MATERIALS.has(item):return 2
	if item<301:return 3
	if item<401:return 4
	if item<501:return 5
	return 6
func filter_items()->void:
	var query:=search.text.strip_edges().to_lower();var matches:=0
	for item:int in entries:
		var found:bool=pack_selector.accepts(item_packs.get(item,"builtin")) and (category.selected==0 or category.selected==item_category(item)) and _matches(item,query)
		entries[item].visible=found
		if found:matches+=1
	empty.visible=matches==0;summary.text="%d / %d items · Shift-click: full stack · Full inventories are left unchanged"%[matches,catalog.size()]
func give(item:int)->void:
	if not catalog.has(item):menu.message.text="Unknown inventory item.";return
	if game.loading_active or game.shutdown_requested:menu.message.text="Wait for the world to be ready.";return
	var inventory:RefCounted=game.player_hud.inventory
	var quantity:int=game.player_hud.item_stack_limit(item) if Input.is_key_pressed(KEY_SHIFT) else int(count.value)
	if game.motion_driver!=null:
		game.player_hud.request_developer_items(item,quantity)
		return
	var result:Dictionary=inventory.grant(item,quantity,inventory.snapshot().revision)
	if not result.ok:
		menu.message.text="Not enough inventory space for %d × %s. Nothing was added."%[quantity,catalog[item]] if result.reason=="full" else "Could not add item: "+str(result.reason)
		return
	game.terrain.changed_since_save=true;game.player_hud.refresh()
	menu.message.text="Added %d × %s to your inventory. Tab opens your bag after resuming."%[quantity,catalog[item]]

func _matches(item:int,query:String)->bool:
	if item<0x40000000:return ItemCatalog.matches(item,query)
	var text:String=str(catalog.get(item,"" )).to_lower()+" "+str(item)
	for term:String in query.split(" ",false):
		if not text.contains(term):return false
	return true
func _refresh_addon_items()->void:
	if preview!=null:preview.hide();preview.model.mesh=null
	for item:int in entries.keys():
		if item>=0x40000000:entries[item].queue_free();entries.erase(item);catalog.erase(item)
	var service:RefCounted=game.player_hud.addon_catalog
	if service==null:_refresh_packs();filter_items();return
	for item:int in service.names(true):
		catalog[item]=service.names(true)[item]
		var entry:=Button.new();entry.custom_minimum_size=Vector2(0,94);entry.size_flags_horizontal=Control.SIZE_EXPAND_FILL;entry.text="%s\n#%d"%[catalog[item],item];entry.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;entry.tooltip_text="Click: add item; right click: preview shared authored mesh"
		entry.pressed.connect(give.bind(item));entry.gui_input.connect(func(event:InputEvent):
			if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_RIGHT:preview.show_mesh(service.mesh_for(item));entry.accept_event())
		grid.add_child(entry);entries[item]=entry
	_refresh_packs();filter_items()
func _refresh_packs()->void:
	item_packs.clear();var packs:Dictionary={}
	var service:RefCounted=game.player_hud.addon_catalog
	for item:int in entries:
		var source:Dictionary=ObjectPacks.by_item.get(item,{})
		var id:String=source.get("pack_id","builtin");var title:String=source.get("pack","TerraForest")
		if service!=null and service.definitions.has(item):
			id=service.definitions[item].module;title=PackNavigation.module_name(id)
		item_packs[item]=id;packs[id]=title
	pack_selector.set_packs(packs)
