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
	await missing_pack_backend_restore()
	print("ITEM_PACK checks=",checks," failures=",failures);quit(int(failures>0))

func missing_pack_backend_restore()->void:
	GDExtensionManager.load_extension("res://addons/volumetric_terrain/terrain_core.gdextension")
	var codec=preload("res://addons/volumetric_terrain/mesh_codec.gd")
	var value:=fixture(true)
	check(value.ok,"missing-pack world restore fixture uses the actual registered item schema provider")
	if not value.ok:return
	var tool:int=value.catalog.native_id("example.survey_tools.probe.v1");var material:int=value.catalog.native_id("example.survey_tools.markers.v1")
	var source:RefCounted=ClassDB.instantiate("NativeContainerStore")
	check(source.configure(value.inventory,8,16) and value.inventory.grant(tool,1,0).ok and value.inventory.wear_tool(0,17,value.inventory.get_revision()).ok,"actual native inventory prepares a worn addon item for the saved container")
	check(source.deposit(7,value.inventory,0,1,value.inventory.get_revision(),source.snapshot(7).store_revision).ok and value.inventory.grant(material,5,value.inventory.get_revision()).ok,"real native container/inventory save contains optional item IDs and nonzero wear")
	var registration:Array[Dictionary]=[{"name":"chest_contents","capture":source.capture_storage_snapshot,"restore":source.restore_storage_snapshot,"validator":source,"empty":source.capture_storage_snapshot()}]
	check(value.context.saves.register_components(registration),"native chest registers through the same save-owner boundary as ordinary gameplay")
	var expected:Dictionary=source.snapshot(7).slots[0].duplicate(true)
	var frozen_schema:RefCounted=value.catalog.snapshot_schema()
	var corpse:RefCounted=ClassDB.instantiate("NativeCorpseStore");var stock:RefCounted=preload("res://addons/player_runtime/trader_inventory.gd").make_inventory()
	var trader:RefCounted=ClassDB.instantiate("NativeTraderStock")
	check(corpse.configure(value.inventory,8,16) and corpse.create_corpse(Vector3.ZERO,0,1703)>0 and stock.extend_catalog(preload("res://addons/tf_gameplay/item_provider.gd")._rows(value.catalog.contracts)) and stock.grant(tool,1,0).ok and stock.wear_tool(0,17,stock.get_revision()).ok and trader.configure(stock,PackedInt64Array([201,1])),"actual derived corpse and real merchant-catalog codecs retain configured optional-item schemas")
	var corpse_bytes:PackedByteArray=corpse.capture_corpse_snapshot();var trader_bytes:PackedByteArray=trader.capture_storage_snapshot()
	var captured:Dictionary=value.context.saves.capture().sections
	var contract_key:String=preload("res://addons/tf_runtime/api/state_provider.gd").section_name(value.catalog.identity)
	var sections:Dictionary={"player_loadout":captured.player_loadout,"chest_contents":captured.chest_contents,"corpse_contents":corpse_bytes,"trader_stock":trader_bytes}
	sections[contract_key]=captured[contract_key]
	var state=preload("res://addons/tf_runtime/api/state_provider.gd")
	var record:Dictionary=state.decode_record(sections[contract_key]);var changed:PackedByteArray=record.payload.duplicate()
	changed.encode_u32(4+changed.decode_u16(2),26)
	check(frozen_schema.prepare({"ok":true,"schema":record.schema,"payload":changed})==null,"frozen schema refuses an otherwise valid contract that changes an existing immutable stack limit")
	var folder:=ProjectSettings.globalize_path("user://item_pack_restore_%d"%OS.get_process_id());DirAccess.make_dir_recursive_absolute(folder)
	var path:=folder.path_join("world.trw")
	var core:RefCounted=ClassDB.instantiate("TerrainCore");core.execute(codec.command(6,[1703,19]))
	var response:PackedByteArray=core.execute(codec.command(4,[3]));var regions:RefCounted=ClassDB.instantiate("NativeTerrainRegionStore")
	check(regions.open_store(path+".terrain",true),"small native terrain checkpoint stays inside the owned component fixture")
	sections["terrain"]=regions.publish_snapshot(response.slice(12));regions.close()
	var archive:RefCounted=ClassDB.instantiate("NativeWorldArchive")
	var encoded:PackedByteArray=archive.encode(sections);var acquired:bool=archive.acquire(path)
	var written:int=archive.publish(path,encoded) if acquired else ERR_CANT_OPEN
	print("ITEM_RESTORE_FIXTURE ",JSON.stringify({"terrain_bytes":sections.terrain.size(),"native_reply_ok":codec.reply_ok(response),"raw_bytes":response.size()-12,"encoded_bytes":encoded.size(),"acquired":acquired,"publish":written,"sections":sections.keys()}))
	var published:bool=sections.terrain.size()==40 and acquired and written==OK
	check(published,"actual compound writer publishes canonical item contracts and native inventory/chest records")
	archive.release();var original:=FileAccess.get_file_as_bytes(path)
	close(value);await process_frame
	if not published:return
	value=fixture(false);var target:RefCounted=ClassDB.instantiate("NativeContainerStore")
	check(value.ok and target.configure(value.inventory,8,16) and value.catalog.definitions.is_empty(),"fresh world opens without the optional item package and with strict base native validators")
	var target_corpse:RefCounted=ClassDB.instantiate("NativeCorpseStore");var target_trader:RefCounted=ClassDB.instantiate("NativeTraderStock")
	check(target_corpse.configure(value.inventory,8,16) and target_trader.configure(preload("res://addons/player_runtime/trader_inventory.gd").make_inventory(),PackedInt64Array([201,1])),"fresh derived codecs retain their distinct real base catalogs before immutable schema preparation")
	var backend:RefCounted=preload("res://addons/volumetric_terrain/terrain_backend.gd").new()
	backend.save_path=path;backend.readonly_snapshot=true;backend.temporary=true;backend.disk_cache.enabled=false
	backend.snapshot_codec=ClassDB.instantiate("NativeWorldArchive")
	backend.snapshot_validators={"player_loadout":value.inventory,"chest_contents":target,"corpse_contents":target_corpse,"trader_stock":target_trader}
	if value.context.saves.has_method("snapshot_validation"):
		backend.set("snapshot_validation",value.context.saves.snapshot_validation(backend.snapshot_validators))
		var projection:RefCounted=backend.snapshot_validation
		var prepared:Dictionary=projection.prepare(sections)
		check(prepared.ok and prepared.validators.corpse_contents.is_class("NativeCorpseStore") and prepared.validators.corpse_contents.validate_snapshot(corpse_bytes) and not prepared.validators.corpse_contents.validate_snapshot(sections.chest_contents) and prepared.validators.trader_stock.validate_snapshot(trader_bytes),"reflected validation retains the derived corpse format and original trader configuration without substituting a generic container codec")
		var invalid:Dictionary=sections.duplicate(true);invalid[contract_key].append(0)
		check(not projection.prepare(invalid).ok,"malformed saved schema envelope fails before any live owner can restore")
		invalid=sections.duplicate(true);invalid.erase(contract_key);prepared=projection.prepare(invalid)
		check(prepared.ok and not prepared.validators.player_loadout.validate_snapshot(invalid.player_loadout) and not prepared.validators.chest_contents.validate_snapshot(invalid.chest_contents),"missing contracts never make unknown saved item IDs admissible")
		prepared=projection.prepare(sections);var broken:PackedByteArray=sections.player_loadout.slice(0,sections.player_loadout.size()-1)
		check(prepared.ok and not prepared.validators.player_loadout.validate_snapshot(broken),"prepared optional-item schemas retain strict native payload length checks")
		var conflict:RefCounted=ClassDB.instantiate("NativePlayerInventory");conflict.register_item(1,2)
		check(value.inventory.schema_view(conflict)==null and target.schema_view(conflict)==null and target_corpse.schema_view(conflict)==null and target_trader.schema_view(conflict)==null,"all schema factories refuse immutable base-catalog conflicts atomically")
	var before:PackedByteArray=value.inventory.capture_storage_snapshot();var untouched:PackedByteArray=target.capture_storage_snapshot()
	check(backend.start(true)==OK,"actual normal backend worker starts the saved missing-package restore")
	var startup:Dictionary={};var deadline:=Time.get_ticks_msec()+20000
	while startup.is_empty() and Time.get_ticks_msec()<deadline:
		for result:Dictionary in backend.poll():
			if result.get("kind","")=="startup":startup=result
		await process_frame
	var ready:bool=not startup.is_empty() and not String(startup.get("message","ERROR:")).begins_with("ERROR:")
	check(ready,"saved historical item contracts admit native inventory and chest payloads before live restore without the addon")
	check(value.inventory.capture_storage_snapshot()==before and target.capture_storage_snapshot()==untouched and value.catalog.contracts.is_empty(),"worker schema admission never mutates live inventory, containers or historical contracts")
	if ready:
		registration=[{"name":"chest_contents","capture":target.capture_storage_snapshot,"restore":target.restore_storage_snapshot,"validator":target,"empty":untouched}]
		check(value.context.saves.register_components(registration) and value.context.saves.begin_restore(startup.components,1) and value.context.saves.advance_restore(0),"validated missing-package snapshot restores through the ordinary save store")
		check(value.inventory.snapshot().slots[0].item==material and value.inventory.snapshot().slots[0].count==5 and target.snapshot(7).slots[0]==expected and value.catalog.item_name(tool).begins_with("Unavailable:"),"actual missing-package restore retains material count and exact worn tool metadata with dormant names")
	backend.stop();backend=null
	check(FileAccess.get_file_as_bytes(path)==original,"missing-package admission and restore preserve the exact original canonical save bytes")
	close(value);await process_frame
