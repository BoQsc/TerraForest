# SPDX-License-Identifier: 0BSD
extends GridContainer
var buttons: Array[Button]=[]
var selected:=-1
var first_slot:=0
var capacity:=32
var empty_slots: Array[bool]=[]
var active:=-1
func configure(controller: Object,side: String,start_slot:int=0) -> void:
	first_slot=clampi(start_slot,0,32)
	var belt:=side=="belt"
	columns=10 if belt else 6
	add_theme_constant_override("h_separation",6);add_theme_constant_override("v_separation",6)
	for i in (10 if belt else 32):
		var button=preload("res://addons/player_runtime/inventory_slot.gd").new()
		button.controller=controller;button.side=side;button.slot=i;button.custom_minimum_size=Vector2(96,84 if belt else 76)
		button.size_flags_horizontal=Control.SIZE_EXPAND_FILL;button.focus_mode=Control.FOCUS_NONE
		button.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		button.pressed.connect(_clicked.bind(button));add_child(button);buttons.append(button);empty_slots.append(true)
	set_capacity(32)
func _clicked(button:Button)->void:
	if button.quick_click:
		button.quick_click=false
		button.controller.quick_move(button.side,button.slot)
	else:
		button.controller.choose(button.side,button.slot)
func contains_slot(index:int)->bool:
	return index>=first_slot and index<capacity
func set_capacity(count:int)->void:
	capacity=clampi(count,0,buttons.size())
	for index in buttons.size():buttons[index].visible=contains_slot(index)
	if not contains_slot(selected):select(-1)
func select(index: int) -> void:
	var old:=selected
	selected=index if contains_slot(index) else -1
	for i in [old,selected]:
		if i>=0:buttons[i].set_appearance(empty_slots[i],i==active,i==selected)
func get_selected_items() -> PackedInt32Array:
	return PackedInt32Array([selected]) if selected>=0 else PackedInt32Array()
