# SPDX-License-Identifier: 0BSD
extends HBoxContainer
## Shared pack navigation; source IDs stay independent of text/type filters.
signal selection_changed()
var selected:=""
var buttons:Dictionary={}
var content:VBoxContainer
var sidebar:VBoxContainer
var pack_list:VBoxContainer
var pack_scroll:ScrollContainer
var group:=ButtonGroup.new()
func _init()->void:
	size_flags_horizontal=Control.SIZE_EXPAND_FILL;add_theme_constant_override("separation",16)
	sidebar=VBoxContainer.new();sidebar.custom_minimum_size.x=190;sidebar.size_flags_vertical=Control.SIZE_SHRINK_BEGIN;sidebar.add_theme_constant_override("separation",8);add_child(sidebar)
	var title:=Label.new();title.text="Packs";sidebar.add_child(title)
	buttons[""]=_button("","All",sidebar);buttons[""].custom_minimum_size.y=56;buttons[""].add_theme_font_size_override("font_size",18)
	pack_scroll=ScrollContainer.new();pack_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;sidebar.add_child(pack_scroll)
	pack_list=VBoxContainer.new();pack_list.size_flags_horizontal=Control.SIZE_EXPAND_FILL;pack_list.add_theme_constant_override("separation",8);pack_scroll.add_child(pack_list)
	content=VBoxContainer.new();content.size_flags_horizontal=Control.SIZE_EXPAND_FILL;content.add_theme_constant_override("separation",12);add_child(content)
	_sync()
func _button(id:String,title:String,parent:VBoxContainer)->Button:
	var button:=Button.new();button.text=title;button.tooltip_text="All packs" if id.is_empty() else id
	button.custom_minimum_size.y=48;button.size_flags_horizontal=Control.SIZE_EXPAND_FILL;button.toggle_mode=true;button.button_group=group;button.focus_mode=Control.FOCUS_NONE;button.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	button.pressed.connect(select_pack.bind(id));parent.add_child(button);return button
func set_packs(packs:Dictionary)->void:
	for id:String in buttons.keys():
		if not id.is_empty() and not packs.has(id):pack_list.remove_child(buttons[id]);buttons[id].queue_free();buttons.erase(id)
	var ids:Array=packs.keys();ids.sort_custom(func(a:String,b:String):
		if a==b:return false
		if a=="builtin" or b=="builtin":return a=="builtin"
		var compared:=str(packs[a]).naturalnocasecmp_to(str(packs[b]));return a<b if compared==0 else compared<0)
	for id:String in ids:
		if id.is_empty():continue
		if not buttons.has(id):buttons[id]=_button(id,str(packs[id]),pack_list)
		else:buttons[id].text=str(packs[id])
		pack_list.move_child(buttons[id],ids.find(id))
	pack_scroll.custom_minimum_size.y=minf(360,packs.size()*56)
	if not buttons.has(selected):select_pack("")
	_sync()
func select_pack(id:String)->void:
	if not buttons.has(id) or selected==id:return
	selected=id;_sync();selection_changed.emit()
func _sync()->void:
	for id:String in buttons:
		buttons[id].set_pressed_no_signal(id==selected);buttons[id].modulate=Color(0.55,1,0.8) if id==selected else Color.WHITE
func accepts(id:String)->bool:return selected.is_empty() or selected==id
static func module_name(id:String)->String:
	return "TerraForest "+id.trim_prefix("terraforest.").replace("."," ").replace("_"," ").capitalize() if id.begins_with("terraforest.") else id.replace("."," ").replace("_"," ").capitalize()
