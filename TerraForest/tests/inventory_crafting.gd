# SPDX-License-Identifier: 0BSD
extends SceneTree
const Crafting=preload("res://addons/player_runtime/crafting.gd")
var checks:=0
var failures:=0
func check(ok: bool,label: String) -> void:
	checks+=1
	if not ok: failures+=1
	print(("PASS " if ok else "FAIL ")+label)
func _initialize() -> void: call_deferred("run")
# Recipe order is a menu choice. Identify the exact economic transaction.
func recipe(costs:Array,outputs:Array)->int:
	var index:=-1
	for i in Crafting.RECIPES.size():
		var entry:Dictionary=Crafting.RECIPES[i]
		if entry.costs==costs and entry.outputs==outputs:
			if index!=-1:return -1
			index=i
	return index

func run() -> void:
	GDExtensionManager.load_extension("res://addons/player_runtime/player_runtime.gdextension")
	var inventory=ClassDB.instantiate("NativePlayerInventory")
	for item in [101,103,104,201,202,203]: inventory.register_item(item,10)
	var brick:=recipe([201,2],[101,1])
	check(brick>=0,"one starter brick recipe")
	inventory.grant(201,320,0)
	var before: Dictionary=inventory.snapshot()
	check(not Crafting.craft(inventory,brick,1,before.revision).ok and inventory.snapshot()==before,"full output capacity preserves inputs and revision")
	check(inventory.exchange_items(PackedInt64Array([201,10]),PackedInt64Array([101,1]),before.revision).ok,"consumed input slot can hold crafted output")
	check(inventory.snapshot().revision==before.revision+1 and inventory.snapshot().slots[0].item==101,"exchange publishes one revision")
	before=inventory.snapshot()
	for outputs in [PackedInt64Array(),PackedInt64Array([999,1]),PackedInt64Array([101,1,104,-1]),PackedInt64Array([101,32000001])]:
		check(not inventory.exchange_items(PackedInt64Array([201,10]),outputs,before.revision).ok and inventory.snapshot()==before,"invalid outputs cannot consume inputs")
	check(not inventory.exchange_items(PackedInt64Array([201,1000]),PackedInt64Array([101,1]),before.revision).ok and inventory.snapshot()==before,"insufficient ingredients change nothing")
	check(not Crafting.craft(inventory,brick,1,before.revision-1).ok and inventory.snapshot()==before,"stale craft cannot replay")
	check(not Crafting.craft(inventory,Crafting.RECIPES.size(),1,before.revision).ok and not Crafting.craft(inventory,brick,1001,before.revision).ok and inventory.snapshot()==before,"recipe and batch bounds enforced")
	var fresh=ClassDB.instantiate("NativePlayerInventory")
	for item in [101,103,104,201,202,203]: fresh.register_item(item,999)
	fresh.grant_items(PackedInt64Array([201,5,202,2,203,2]),0)
	for index in [brick,recipe([201,3],[103,1]),recipe([202,2],[104,1]),recipe([203,2],[104,1])]:
		check(Crafting.craft(fresh,index,1,fresh.snapshot().revision).ok,"starter recipe %d succeeds"%index)
	check(not fresh.can_afford(PackedInt64Array([201,1]),fresh.snapshot().revision).ok and fresh.can_afford(PackedInt64Array([101,1,103,1,104,2]),fresh.snapshot().revision).ok,"recipes conserve specified inputs and outputs")
	var weapons=ClassDB.instantiate("NativePlayerInventory")
	for item in [8,9,102,104,201,223,228]:weapons.register_item(item,1 if item in [8,9] else 999)
	check(weapons.grant_items(PackedInt64Array([104,33,102,8,201,3]),0).ok,"exact costs for two firearms and ammunition")
	for index in [recipe([104,10,102,2],[9,1]),recipe([104,2,201,1],[228,15]),recipe([104,18,102,6],[8,1]),recipe([104,3,201,2],[223,30])]:
		check(Crafting.craft(weapons,index,1,weapons.snapshot().revision).ok,"firearm or cartridge recipe %d succeeds"%index)
	var totals:={}
	for row:Dictionary in weapons.snapshot().slots:
		if row.count>0:totals[row.item]=totals.get(row.item,0)+row.count
	check(totals=={8:1,9:1,223:30,228:15},"firearm recipes preserve both weapons and matching cartridges")
	print("INVENTORY_CRAFTING ",JSON.stringify({"checks":checks,"failures":failures}))
	quit(1 if failures else 0)
