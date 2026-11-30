# SPDX-License-Identifier: 0BSD
extends SceneTree
const Context=preload("res://addons/tf_runtime/engine/world_context.gd")
const Legacy=preload("res://addons/player_runtime/item_catalog.gd")
const Pickups=preload("res://addons/world_runtime/material_pickups.gd")
const Persistence=preload("res://addons/world_runtime/world_persistence.gd")
var checks:=0
var failures:=0
class Queries extends "res://addons/tf_runtime/api/world_queries.gd":
	func _raycast(from:Vector3,to:Vector3,_mask:int,_excluded:Array[RID])->Variant:return {"position":from.lerp(to,.5),"normal":Vector3.UP}
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures+=1
	print("PASS " if ok else "FAIL ",label)
func _initialize()->void:run.call_deferred()
func fixture(include_pack:bool)->Dictionary:
	var context:=Context.new("client");var host:RefCounted=context.packages;var inventory:=Legacy.create_inventory()
	for path:String in ["res://addons/tf_runtime/module.json","res://addons/tf_gameplay/module.json"]:host.stage(path,true)
	if include_pack:host.stage("res://addons/addon_survey_tools/module.json",true)
	var activation:Dictionary=host.activate("example.survey_tools" if include_pack else "terraforest.gameplay")
	if not activation.ok:print("ITEM_SETUP ",activation);return {"ok":false,"context":context}
	var entries:Array=host.entries("item.catalog")
	if entries.size()!=1:return {"ok":false,"context":context}
	var catalog:RefCounted=entries[0].value
	var pickup:=Pickups.new();root.add_child(pickup)
	var persistence:=Persistence.new(context.saves)
	var ready:bool=catalog.bind(host,inventory) and persistence.register_component("player_loadout",inventory.capture_storage_snapshot,inventory.restore_storage_snapshot,inventory,inventory.capture_storage_snapshot()) and pickup.prepare(persistence,inventory)
	return {"ok":ready,"context":context,"host":host,"inventory":inventory,"catalog":catalog,"pickups":pickup}
func close(value:Dictionary)->void:value.context.close();value.pickups.free()
func archive(context:RefCounted)->PackedByteArray:
	var sections:Dictionary=context.saves.capture().sections;sections["terrain"]=PackedByteArray([73,84,69,77])
	return ClassDB.instantiate("NativeWorldArchive").encode(sections)
func run()->void:
	var inventory:=Legacy.create_inventory()
	check(inventory.has_method("extend_catalog"),"shared native item schema accepts atomic live immutable additions")
	check(FileAccess.file_exists("res://addons/tf_gameplay/item_provider.gd"),"world-owned item provider retains saved optional item contracts")
	if not inventory.has_method("extend_catalog") or not FileAccess.file_exists("res://addons/tf_gameplay/item_provider.gd"):quit(1);return
	inventory.grant(1,1,0);var original:PackedByteArray=inventory.capture_storage_snapshot();var revision:int=inventory.snapshot().revision
	check(inventory.extend_catalog(PackedInt64Array([1900000001,1,123,1900000002,27,0])) and inventory.capture_storage_snapshot()==original and inventory.snapshot().revision==revision,"live schema additions preserve occupied inventory bytes and transaction revision")
	check(not inventory.extend_catalog(PackedInt64Array([1900000003,8,0,1,2,0])) and not inventory.grant(1900000003,1,revision).ok and inventory.capture_storage_snapshot()==original,"conflicting batch rejects atomically without a partial new item")
	check(not inventory.register_item(1900000004,1),"legacy sealed registration remains sealed after inventory transactions")
	var hud_script:Script=load("res://addons/player_runtime/player_hud.gd")
	check(hud_script.get_script_constant_map().get("CATALOG")==Legacy.CATALOG and hud_script.call("stack_limit",1)==1,"legacy HUD class constant and static stack helper remain available")
	var value:=fixture(true)
	check(value.ok,"independent item/tool folder activates and shares one world-owned native schema")
	if not value.ok:value.context.close();quit(1);return
	var catalog:RefCounted=value.catalog;inventory=value.inventory
	check(value.context.saves.begin_restore({},1) and value.context.saves.advance_restore(0),"item and pickup consumers establish one ordinary save epoch")
	var tool:int=catalog.native_id("example.survey_tools.probe.v1");var material:int=catalog.native_id("example.survey_tools.markers.v1")
	check(catalog.definitions.size()==2 and catalog.names()[tool]=="Survey probe" and catalog.stack_limit(material)==27,"data definitions supply stable IDs labels and stack rules without a central item edit")
	var other:=fixture(false)
	check(other.ok and other.catalog.definitions.is_empty() and not other.inventory.grant(tool,1,0).ok,"another world's schema has no cross-world optional item registration")
	close(other)
	check(inventory.grant(tool,1,inventory.snapshot().revision).ok and inventory.wear_tool(0,17,inventory.snapshot().revision).ok,"new durable tool enters the existing native inventory and retains wear")
	var expected:Dictionary=inventory.snapshot().slots[0];var point:=Vector3(3,2,0);var batch_count:int=value.pickups.renderers.size()
	var drop:Dictionary=value.pickups.drop_one(inventory,0,inventory.snapshot().revision,point)
	check(drop.ok and drop.item==tool and value.pickups.store_item(tool)==0 and value.pickups.renderers.size()==batch_count,"new tool drops through the existing universal native batch without dedicated drop art")
	check(inventory.grant(material,27,inventory.snapshot().revision).ok and inventory.snapshot().slots[0].count==27,"new material uses native stack transactions")
	var saved:=archive(value.context)
	check(not saved.is_empty(),"real native archive captures item contracts loadout and universal drops")
	check(value.host.disable("example.survey_tools").ok and not catalog.can_use(tool) and catalog.mesh_for(tool)==null and archive(value.context)==saved,"live disable withdraws behavior/art while retaining exact inventory and world-drop bytes")
	check(value.host.forget("example.survey_tools"),"source metadata can be absent without removing the native item contracts")
	close(value);await process_frame
	value=fixture(false);catalog=value.catalog;inventory=value.inventory
	var decoded:Dictionary=ClassDB.instantiate("NativeWorldArchive").decode(saved)
	check(decoded.get("ok",false),"item archive verifies before restoration")
	if not decoded.get("ok",false):close(value);quit(1);return
	check(value.context.saves.begin_restore(decoded.sections,2) and value.context.saves.advance_restore(0) and archive(value.context)==saved,"fresh host restores historical contracts before native loadout/drop consumers and resaves exact bytes")
	check(not catalog.can_use(tool) and catalog.names()[tool].begins_with("Unavailable:"),"missing pack gives an explicit dormant item label and no executable action")
	var collected:Dictionary=value.pickups.collect_near(point,inventory,func(_p:Vector3):return true)
	var recovered:Dictionary={}
	for row:Dictionary in inventory.snapshot().slots:
		if row.item==tool:recovered=row
	check(collected.ok and recovered==expected,"missing-pack universal pickup recollects the exact original worn tool")
	check(value.host.stage("res://addons/addon_survey_tools/module.json",true).ok and value.host.activate("example.survey_tools").ok and catalog.can_use(tool),"reinstalling the original folder restores the tool action without loadout migration")
	check(catalog.mesh_for(tool)!=null and catalog.mesh_for(tool)==load("res://addons/addon_survey_tools/probe.tres"),"held item and preview resolve the exact same package-owned mesh resource")
	var query:=Queries.new();var result:Dictionary=catalog.use(tool,query,Vector3.ZERO,Vector3(0,0,-8))
	check(result.ok and is_equal_approx(result.distance,4.0),"actual addon tool calls the bounded shared world query and measures the hit")
	var bytes:PackedByteArray=inventory.capture_storage_snapshot()
	check(not catalog.use(tool,query,Vector3.ZERO,Vector3.INF).ok and inventory.capture_storage_snapshot()==bytes,"invalid tool observation leaves native inventory unchanged")
	var tools:=preload("res://addons/player_runtime/tool_view.gd").new();root.add_child(tools);tools.set_process(false);tools.human.set_process(false)
	tools.human.held_item.set_catalog(catalog);tools.equip(tool);tools.human._process(.6)
	check(tools.human.held_item.visible and tools.human.held_item.mesh==catalog.mesh_for(tool),"real character hand displays the same independent tool mesh as preview")
	value.host.disable("example.survey_tools")
	check(tools.human.held_item.mesh==tools.human.held_item.fallback and not catalog.can_use(tool),"live disable updates the existing equipped hand through the catalog event")
	tools.free();close(value);await process_frame
	print("ITEM_PACK checks=",checks," failures=",failures);quit(int(failures>0))
