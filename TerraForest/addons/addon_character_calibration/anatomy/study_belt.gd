# SPDX-License-Identifier: 0BSD
# The yard owns a disposable rack inventory. Use TerraForest's actual
# selection, equip signals, slot presentation and passive toolbelt view.
extends "res://addons/player_runtime/player_hud.gd"

const Supplies=preload("res://addons/player_runtime/held_supplies.gd")
const SAMPLES:=[230,229,218,217,219,214,215,216]
var strip:Control
var _tools:RefCounted
var _supplies:RefCounted

func stock(items:Array)->bool:
	var rack:=ItemCatalog.create_inventory()
	if not rack:return false
	for id:int in items:
		if id and not rack.grant(id,1,rack.snapshot().revision).ok:return false
	inventory=rack
	return true

func show_supplies(value:bool)->bool:
	if not _tools:_tools=inventory
	if value and not _supplies:
		if not stock(SAMPLES):return false
		_supplies=inventory
	inventory=_supplies if value else _tools
	state=inventory.snapshot()
	for i in belt.size():
		var row:Dictionary=state.slots[i]
		belt[i].present(row,ItemCatalog.item_name(row.item),str((i+1)%10))
	views_changed.emit()
	return true

func show_item(presenter:RefCounted,item:int)->void:
	Supplies.show_item(presenter,item)

func supply_hint()->String:
	return ItemCatalog.item_name(active_item)+"     Left click   "+Supplies.Consumables.verb(active_item).capitalize()

func _ready()->void:
	# Leave all input and pause ownership with the lab. Do not mount the
	# session HUD, backpack, developer controls, profile or world services.
	set_process_input(false)
	set_process_unhandled_key_input(false)
	state=inventory.snapshot()
	for i in 10:
		var slot=preload("res://addons/player_runtime/inventory_slot.gd").new()
		slot.controller=self
		slot.slot=i
		slot.hide()
		add_child(slot)
		belt.append(slot)
		var row:Dictionary=state.slots[i]
		slot.present(row,ItemCatalog.item_name(row.item),str((i+1)%10))
	strip=load("res://addons/addon_player_hud/toolbelt.gd").new()
	strip.bind_hud(self,"toolbelt")
	add_child(strip)
	views_changed.emit()

func refresh()->void:
	# Selecting an item never consumes or moves any stack in this rack.
	hud_refreshed.emit()
