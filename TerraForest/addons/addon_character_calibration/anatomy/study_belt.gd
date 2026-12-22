# SPDX-License-Identifier: 0BSD
# The yard owns a disposable rack inventory. Use TerraForest's actual
# selection, equip signals, slot presentation and passive toolbelt view.
extends "res://addons/player_runtime/player_hud.gd"

var strip:Control

func stock(items:Array)->bool:
	inventory=ItemCatalog.create_inventory()
	if not inventory:return false
	for id:int in items:
		if id and not inventory.grant(id,1,inventory.snapshot().revision).ok:return false
	return true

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
