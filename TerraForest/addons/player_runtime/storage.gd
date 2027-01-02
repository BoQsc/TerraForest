# SPDX-License-Identifier: 0BSD
# Event-driven scene/UI coordination. Inventory mutation and encoding are native.
extends CanvasLayer
const Mouse=preload("res://addons/world_runtime/mouse_ownership.gd")
const Rules=preload("res://addons/player_runtime/container_rules.gd")
const WindowNav=preload("res://addons/player_runtime/window_navigation.gd")
var data_owner=preload("res://addons/player_runtime/container_data.gd").ChestOwner.new()
var town_loot:RefCounted:
	get:return data_owner.town_loot
var store:RefCounted:
	get:return data_owner.store
	set(value):data_owner.store=value
var game:Node:
	get:return data_owner.game
	set(value):data_owner.game=value
var collection:Node3D:
	get:return data_owner.collection
	set(value):data_owner.collection=value
var pending_restore:PackedByteArray:
	get:return data_owner.pending_restore
	set(value):data_owner.pending_restore=value
var chest_motion: RefCounted

func show_chest(id: int) -> void:
	if external:
		return
	if chest_motion==null:
		chest_motion = preload("res://addons/structures/props/chest_motion.gd").new()
	chest_motion.open(collection,id)

func _exit_tree() -> void:
	if chest_motion:chest_motion.reset()

var opened:=false
var identity:=0
var title_label: Label
var panel: PanelContainer
var player_list: GridContainer
var storage_list: GridContainer
var quantity: SpinBox
var message: Label
var player_state: Dictionary={}
var box_state: Dictionary={}
var prior_mouse:=Input.MOUSE_MODE_CAPTURED
var prior_hud_enabled:=true
var external_picker:Callable
var external:=false
var container_name:String:
	get:return data_owner.name
	set(value):data_owner.name=value
var shared_actions:RefCounted
func shared_key()->String:return game.corpse_loot.SHARED_KEY if external else data_owner.KEY
func container_descriptors()->Dictionary:
	return data_owner.container_descriptors()
func prepare_external(owner_game:Node,owner_store:RefCounted,picker:Callable)->void:
	game=owner_game;store=owner_store;data_owner.ui=weakref(self);external_picker=picker;external=true;container_name="ZOMBIE / LOOT STORAGE"
func protect(id:int,enabled:bool)->bool:
	return true if external else collection.set_removal_protected(id,enabled)
func prepare(owner_game: Node,persistence: RefCounted) -> bool:
	if not data_owner.prepare(owner_game,persistence,owner_game.player_hud.inventory,self):return false
	data_owner.changed.connect(func():set_process(true));return true
func stage_restore(bytes: PackedByteArray) -> bool:
	return data_owner.stage_restore(bytes)
func restore_structures(bytes: PackedByteArray) -> bool:
	return data_owner.restore_structures(bytes)
func allowed() -> bool:
	return game.app_focused and game.terrain.world_ready and not game.loading_active and not game.shutdown_requested and not game.terrain.pending_edit and not game.world_vehicle.driving
func aimed_id(shared_hit: Variant=null) -> int:
	if external:return external_picker.call(shared_hit)
	var origin: Vector3=game.camera.global_position
	var hit: Dictionary=game.structures.blocks.raycast_scene(origin,origin-game.camera.global_basis.z*3.0,7,[game.player.get_rid()]) if shared_hit==null else shared_hit
	if chest_motion and is_instance_valid(chest_motion.lid) and hit.get("collider")==chest_motion.lid:
		return chest_motion.identity
	if hit.is_empty() or hit.collider!=collection: return 0
	return collection.placement_for_body(hit.rid)
func try_open(shared_hit: Variant=null) -> bool:
	if not allowed() or game.fly or game.player_hud.inventory_open: return false
	var id:=aimed_id(shared_hit)
	if id<=0: return false
	if shared_actions!=null:return shared_actions.request_open(self,id)
	if store.is_locked(id):
		var result:Dictionary=store.attempt_unlock(id,game.player_hud.inventory,game.player_hud.inventory.snapshot().revision,store.lock_state(id).store_revision)
		if result.ok:
			game.terrain.changed_since_save=true;game.player_hud.refresh();protect(id,store.requires_protection(id))
		if not result.opened:
			game._show_lake_notice("Lockpick broke · Try another or break the lock" if result.get("broken_pick",false) else "Locked · Craft or buy a lockpick, or hit to break the lock")
			return true
	show_chest(id)
	_open_inventory(id)
	return true

func prompt(id:int)->String:
	return "E · Unlock chest (lockpick) / Hit to break lock" if store.is_locked(id) else "E · Open wooden chest"

func _open_inventory(id:int)->void:
	var hud:Node=game.player_hud
	if not opened:
		_session+=1
		prior_mouse=Input.mouse_mode
		prior_hud_enabled=hud.enabled
		game._clear_motion()
		hud.inventory_open=true
		hud.enabled=false
		hud._inventory_bar.hide()
		hud.hud_refreshed.connect(_sync_inventory)
		Mouse.set_mode(game,Input.MOUSE_MODE_VISIBLE)
		panel.show()
	identity=id
	opened=true
	refresh()

func close() -> void:
	if not opened:return
	if shared_actions!=null:shared_actions.close_from_ui(self)
	if chest_motion:chest_motion.close()
	var hud:Node=game.player_hud
	hud.hud_refreshed.disconnect(_sync_inventory)
	if get_viewport().gui_is_dragging():get_viewport().gui_cancel_drag()
	opened=false;identity=0;panel.hide()
	hud.inventory_open=false;hud.enabled=prior_hud_enabled
	hud._update_belt_visibility()
	hud.refresh()
	game._clear_motion();Mouse.set_mode(game,prior_mouse)

func present_shared(_key:String,id:int)->void:
	if not opened or id!=identity:show_chest(id)
	_open_inventory(id)

const Grid=preload("res://addons/player_runtime/inventory_grid.gd")
const MINT:=Color("8ce2c0")
const GOLD:=Color("f1c782")
const MUTED:=Color("a7bfba")
var belt_list:GridContainer
var _pack_count:Label
var _box_count:Label
var _held:Label
var take_all_button:Button
var _recessed:Dictionary={}
var _selected:GridContainer
var _session:=0

func _label(parent:Control,text:String,size:int,color:Color)->Label:
	var label:=Label.new()
	label.text=text
	label.add_theme_font_size_override("font_size",size)
	label.add_theme_color_override("font_color",color)
	parent.add_child(label)
	return label

func _row(parent:Control,gap:int)->HBoxContainer:
	var row:=HBoxContainer.new()
	row.add_theme_constant_override("separation",gap)
	parent.add_child(row)
	return row

func _button(parent:Control,text:String,action:Callable,accent:=false)->Button:
	var button:=Button.new()
	button.text=text
	button.focus_mode=Control.FOCUS_NONE
	button.custom_minimum_size=Vector2(0,40)
	for state in ["normal","hover","pressed","disabled"]:
		var shape:=StyleBoxFlat.new()
		shape.set_corner_radius_all(6)
		shape.content_margin_left=16
		shape.content_margin_right=16
		shape.bg_color=Color("213631")
		if state=="disabled":shape.bg_color=Color("182825")
		elif accent:shape.bg_color=Color("aeecd5") if state=="hover" else MINT
		elif state!="normal":shape.bg_color=Color("39534a")
		button.add_theme_stylebox_override(state,shape)
		if accent and state!="disabled":button.add_theme_color_override("font_color" if state=="normal" else "font_"+state+"_color",Color("0a241d"))
	button.pressed.connect(action)
	parent.add_child(button)
	return button

func _bay(parent:Control,source:String,color:Color)->GridContainer:
	var bay:=VBoxContainer.new()
	bay.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	bay.add_theme_constant_override("separation",12)
	parent.add_child(bay)
	var header:=_row(bay,12)
	var title:=_label(header,"Backpack",23,color)
	title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	title.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	var count:=_label(header,"",16,MUTED)
	if source=="chest":
		title_label=title
		_box_count=count
	else:_pack_count=count
	var list:=Grid.new()
	list.configure(self,source,10 if source=="player" else 0)
	bay.add_child(list)
	return list

func _ready() -> void:
	layer=20
	var center:=CenterContainer.new()
	center.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel=PanelContainer.new()
	panel.custom_minimum_size.x=1392
	var style:=StyleBoxFlat.new()
	style.bg_color=Color("0a1718fa")
	style.set_corner_radius_all(14)
	style.set_border_width_all(1)
	style.border_color=Color("435955")
	style.shadow_color=Color(0,0,0,.4)
	style.shadow_size=20
	for side in [SIDE_LEFT,SIDE_RIGHT,SIDE_TOP,SIDE_BOTTOM]:style.set_content_margin(side,26)
	panel.add_theme_stylebox_override("panel",style)
	center.add_child(panel)
	panel.hide()
	var column:=VBoxContainer.new()
	column.add_theme_constant_override("separation",15)
	panel.add_child(column)
	var header:=_row(column,24)
	_label(header,"STORAGE",17,MUTED)
	message=_label(header,"",16,MUTED)
	message.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	message.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	message.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	_button(header,"Close    Esc",close).tooltip_text="E, Esc or Tab"
	var bays:=_row(column,13)
	storage_list=_bay(bays,"chest",GOLD)
	var divider:=ColorRect.new()
	divider.custom_minimum_size.x=2
	divider.color=Color(MUTED,.48)
	divider.mouse_filter=Control.MOUSE_FILTER_IGNORE
	bays.add_child(divider)
	player_list=_bay(bays,"player",MINT)
	var actions:=_row(column,10)
	take_all_button=_button(actions,"Take All    R",take_all,true)
	take_all_button.custom_minimum_size.x=168
	take_all_button.tooltip_text="Move what fits into your backpack. Leave the rest here."
	# Keep the scripted move_selected API outside the visible layout.
	quantity=SpinBox.new()
	quantity.min_value=1;quantity.max_value=1000000;quantity.value=1
	quantity.hide()
	add_child(quantity)
	column.add_child(HSeparator.new())
	var belt_header:=_row(column,16)
	_label(belt_header,"Toolbelt",21,MINT)
	_held=_label(belt_header,"",16,MUTED)
	belt_list=Grid.new()
	belt_list.configure(self,"belt")
	column.add_child(belt_list)
	var tips:=_row(column,34)
	for tip in [["Shift + click","Quick move"],["Right-click","Pick up half"],["Drag","Move to slot"],["Shift + drag","Move half"]]:
		var pair:=_row(tips,9)
		_label(pair,tip[0],16,MINT)
		_label(pair,tip[1],16,MUTED)

func _grid(side:String)->GridContainer:
	match side:
		"player":return player_list
		"belt":return belt_list
		"chest":return storage_list
	return null

func _recess(list:GridContainer,index:int)->void:
	if list==belt_list or index==list.selected:return
	var cell:Button=list.buttons[index]
	var empty:bool=list.empty_slots[index]
	if not _recessed.has(empty):
		var style:StyleBoxFlat=cell.get_theme_stylebox("normal").duplicate()
		style.bg_color=Color("071113") if empty else Color("172b2c")
		style.border_color=Color("040c0d") if empty else Color("0a191b")
		style.set_border_width(SIDE_TOP,3)
		style.shadow_color=Color("314747") if empty else Color("47615e")
		style.shadow_size=1
		style.shadow_offset=Vector2(0,1)
		_recessed[empty]=style
	cell.add_theme_stylebox_override("normal",_recessed[empty])

func _redraw(list:GridContainer,state:Dictionary,previous:Dictionary)->int:
	var hud:Node=game.player_hud
	var active:int=hud.active_slot if list==belt_list else -1
	var old_active:int=list.active
	list.active=active
	var occupied:=0
	var capacity:int=10 if list==belt_list else state.get("capacity",32)
	if list.capacity!=capacity:list.set_capacity(capacity)
	for i in range(list.first_slot,list.capacity):
		var row:Dictionary=state.slots[i]
		var empty:bool=row.count==0
		if not empty:occupied+=1
		if not previous.is_empty() and i<previous.get("capacity",32) and previous.slots[i]==row and (old_active==active or (i!=active and i!=old_active)):continue
		var cell:Button=list.buttons[i]
		var title:String=hud.tool_names.get(row.item,hud.MATERIALS.get(row.item,hud.RESOURCES.get(row.item,"Item")))
		if row.item==hud.equipped_weapon_id and not hud.equipped_weapon_name.is_empty():title=hud.equipped_weapon_name
		list.empty_slots[i]=empty
		cell.set_appearance(empty,i==active,i==list.selected)
		_recess(list,i)
		cell.present(row,title,str((i+1)%10) if list==belt_list else str(i-list.first_slot+1))
		cell.key_label.modulate=MINT if list==belt_list else Color("829895")
		if empty:cell.item_label.text=""
	return occupied

func _sync_inventory()->void:
	if not opened:return
	var hud:Node=game.player_hud
	var latest:Dictionary=hud.inventory.snapshot()
	var occupied:=_redraw(player_list,latest,player_state)
	_pack_count.text="%d / 22"%occupied
	_redraw(belt_list,latest,player_state)
	_held.text="Equipped   "+belt_list.buttons[hud.active_slot].item_label.text if hud.active_slot>=0 and hud.active_slot<10 else "Empty hands"
	if _selected and _selected!=storage_list and latest.revision!=player_state.get("revision",-1):_clear_selection()
	player_state=latest

func _clear_selection()->void:
	for list:GridContainer in [player_list,belt_list,storage_list]:
		if list.selected>=0:
			var old:int=list.selected
			list.select(-1)
			_recess(list,old)
	_selected=null
	quantity.max_value=1000000
	quantity.value=1

func refresh() -> void:
	_clear_selection()
	_sync_inventory()
	var latest:Dictionary=store.snapshot(identity)
	var occupied:=_redraw(storage_list,latest,box_state)
	box_state=latest
	_box_count.text="%d / %d"%[occupied,storage_list.capacity]
	title_label.text=container_name
	title_label.tooltip_text=container_name+("\nClose to save. Loot stays with the body." if external and external_picker.is_valid() else "\nClose to save. Empty the container before removal.")
	take_all_button.disabled=occupied==0
	message.text=""

func take_all()->void:
	if not opened or take_all_button.disabled:return
	if not allowed() or aimed_id()!=identity:
		close()
		return
	if shared_actions!=null:
		var queued:Dictionary=shared_actions.request_take_all(self,player_state.revision)
		if not queued.ok:message.text=queued.get("reason","Container unavailable")
		return
	var hud:Node=game.player_hud
	var result:=Rules.take_all(store,identity,hud.inventory,player_state.revision,box_state.store_revision,hud)
	if result.ok and result.changed:
		if not store.requires_protection(identity):protect(identity,false)
		game.terrain.changed_since_save=true
		hud.refresh()
	refresh()
	if not result.ok or not result.changed:message.text=result.reason
	elif not take_all_button.disabled:message.text="Backpack full. Remaining items stayed here."

func choose(side:String,slot:int)->void:
	var list:=_grid(side)
	if not opened or not list or not list.contains_slot(slot):return
	var row:Dictionary=(box_state if side=="chest" else player_state).slots[slot]
	_clear_selection()
	if row.count==0:
		message.text="Select an item or drag a stack here."
		return
	_selected=list
	list.select(slot)
	quantity.max_value=row.count
	quantity.value=row.count
	message.text=list.buttons[slot].item_label.text+"   × "+str(row.count)

func quick_move(side:String,slot:int)->void:
	# A quick take can never fill or swap a belt slot. Ask the same native
	# drag transaction for one exact compatible destination on either side.
	var data:=drag_data(side,slot,true)
	if data.is_empty():return
	var taking:=side=="chest"
	var row:Dictionary=(box_state if taking else player_state).slots[slot]
	var target:GridContainer=player_list if taking else storage_list
	var rows:Array=(player_state if taking else box_state).slots
	var limit:int=game.player_hud.item_stack_limit(row.item)
	var destination:=-1
	for i in range(target.first_slot,target.capacity):
		var other:Dictionary=rows[i]
		if other.count==0 and destination<0:destination=i
		if other.item==row.item and other.count+row.count<=limit and limit>1:
			destination=i
			break
	if destination<0:
		message.text="No room for this stack in your backpack." if taking else "No room for this stack in the container."
		return
	drop_stack("player" if taking else "chest",destination,data)

func move_selected(deposit: bool) -> bool:
	if not opened or not allowed() or aimed_id()!=identity:
		close();return false
	var list: GridContainer=player_list if deposit else storage_list
	if deposit and _selected==belt_list:list=belt_list
	var selected: PackedInt32Array=list.get_selected_items()
	if selected.is_empty(): message.text="Select a stack first.";return false
	quantity.apply()
	if shared_actions!=null:
		var queued:Dictionary=shared_actions.request_move(self,deposit,selected[0],int(quantity.value),player_state.revision)
		message.text="Waiting for host…" if queued.ok else queued.get("reason","Container action unavailable")
		return queued.ok
	var existed: bool=store.requires_protection(identity)
	if deposit and not protect(identity,true):
		message.text="Chest is currently unavailable.";return false
	var result: Dictionary=store.deposit(identity,game.player_hud.inventory,selected[0],int(quantity.value),player_state.revision,box_state.store_revision) if deposit else store.withdraw(identity,game.player_hud.inventory,selected[0],int(quantity.value),player_state.revision,box_state.store_revision)
	if (not result.ok and not existed) or (result.ok and not store.requires_protection(identity)):
		protect(identity,false)
	refresh()
	if result.ok:
		game.terrain.changed_since_save=true;game.player_hud.refresh();message.text="Items moved.";return true
	var explanations: Dictionary={"stale_container_view":"Contents changed. Select the stack again.","stale_revision":"Inventory changed. Select the stack again.","invalid_count_or_slot":"Choose a nonempty stack and an available quantity.","destination_rejected":"There is not enough compatible space in the destination.","container_capacity":"The world's storage limit has been reached.","empty_container":"This chest is empty."}
	message.text=explanations.get(result.reason,"These items could not be moved.");return false
func _input(event: InputEvent) -> void:
	if not opened or not event is InputEventKey or not event.pressed or event.echo:return
	if event.physical_keycode==KEY_ESCAPE and get_viewport().gui_is_dragging():
		get_viewport().gui_cancel_drag()
		get_viewport().set_input_as_handled()
		return
	if event.physical_keycode==KEY_R and event.get_modifiers_mask()==0:
		if not game.app_focused or preload("text_input_focus.gd").owns(get_viewport()):return
		get_viewport().set_input_as_handled()
		if not get_viewport().gui_is_dragging():take_all()
		return
	if event.physical_keycode==KEY_E:
		close();get_viewport().set_input_as_handled();return
	WindowNav.close_window(self,event,close)

func drag_data(side: String,slot: int,whole:=false) -> Dictionary:
	var list:=_grid(side)
	if not opened or not list or not list.contains_slot(slot):return {}
	var row:Dictionary=(box_state if side=="chest" else player_state).slots[slot]
	if row.count==0:return {}
	return {"owner":get_instance_id(),"identity":identity,"session":_session,"side":side,"slot":slot,
		"count":maxi(1,int(row.count)/2) if not whole and Input.is_key_pressed(KEY_SHIFT) else row.count,
		"player_revision":player_state.revision,"store_revision":box_state.store_revision}

func accepts_drag(side: String,slot: int,data: Variant) -> bool:
	var target:=_grid(side)
	if not opened or not target or not target.contains_slot(slot) or not data is Dictionary:return false
	if data.get("owner",0)!=get_instance_id() or data.get("session",-1)!=_session or data.get("identity",0)!=identity:return false
	var source:=_grid(data.get("side",""))
	return source!=null and source.contains_slot(data.get("slot",-1)) and data.player_revision==player_state.revision and data.store_revision==box_state.store_revision

func drop_stack(side: String,slot: int,data: Variant) -> void:
	if not accepts_drag(side,slot,data):return
	if not allowed() or aimed_id()!=identity:close();return
	if shared_actions!=null:
		var queued:Dictionary=shared_actions.request_drag(self,data.side=="chest",side=="chest",data.slot,slot,data.count,data.player_revision)
		message.text="Waiting for host…" if queued.ok else queued.get("reason","Container action unavailable")
		return
	if not protect(identity,true):return
	var result: Dictionary=store.drag_slots(identity,game.player_hud.inventory,data.side=="chest",side=="chest",data.slot,slot,data.count,data.player_revision,data.store_revision)
	if not store.requires_protection(identity):protect(identity,false)
	if result.ok:game.terrain.changed_since_save=true
	refresh();game.player_hud.refresh()
	message.text="Moved %d"%data.count if result.ok else "Cannot move this stack here. Check space and try again."

func _process(delta:float)->void:
	if external:set_process(false);return
	if data_owner.advance(delta):set_process(false)
