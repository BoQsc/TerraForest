# SPDX-License-Identifier: 0BSD
extends RefCounted
## Portable data owners. The scene UI and dedicated host share the same native
## stores, legacy save identities and protection/restore operations.
const Rules=preload("res://addons/player_runtime/container_rules.gd")
const Packs=preload("res://addons/structures/pack_registry.gd")
static func storage_catalog(world:Node,packages:RefCounted=null)->Dictionary:
	if world==null:return {}
	var result:Dictionary={}
	var providers:Array=[]
	for name:String in ["storage","pack_storage"]:
		var value:Variant=world.get(name)
		if value is Object and value.has_method("container_descriptors"):providers.append(value)
	if packages!=null:
		for provider:Dictionary in packages.entries("storage.provider"):
			if provider.value.has_method("container_descriptors"):providers.append(provider.value)
	for provider:Object in providers:
		var owners:Dictionary=provider.container_descriptors()
		for key:String in owners:
			if result.has(key):return {}
			result[key]=owners[key]
	return result

class ChestOwner extends RefCounted:
	signal changed
	const KEY="storage/wooden_chest/v1"
	var game:Node
	var store:RefCounted
	var collection:Node3D
	var pending_restore:=PackedByteArray()
	var town_loot=preload("res://addons/player_runtime/town_loot.gd").new()
	var name:="WOODEN CHEST / STORAGE"
	var ui:WeakRef
	var _loot_retry:=0.0
	func prepare(world:Node,persistence:RefCounted,inventory:RefCounted,controller:Node=null)->bool:
		if store!=null or world==null or inventory==null:return false
		game=world;collection=world.structures.model(KEY)
		if controller!=null:ui=weakref(controller)
		store=ClassDB.instantiate("NativeContainerStore")
		if collection==null or not store.configure(inventory,Rules.CAPACITY,16,Rules.PICK_ITEM):return false
		collection.changed.connect(_rescan)
		return town_loot.prepare(persistence) and persistence.register_component("chest_contents",store.capture_storage_snapshot,stage_restore,store,store.capture_storage_snapshot())
	func _rescan()->void:town_loot.rescan();changed.emit()
	func _close_ui()->void:
		var controller:Node=ui.get_ref() if ui!=null else null
		if controller!=null:controller.close()
	func container_descriptors()->Dictionary:
		return {KEY:{"store":store,"collection":collection,"ui":ui.get_ref() if ui!=null else null,"name":name}}
	func protect(identity:int,enabled:bool)->bool:return collection!=null and collection.set_removal_protected(identity,enabled)
	func stage_restore(bytes:PackedByteArray)->bool:
		if store==null or not store.validate_snapshot(bytes):return false
		_close_ui();pending_restore=bytes;changed.emit();return true
	func restore_structures(bytes:PackedByteArray)->bool:
		_close_ui()
		for identity:int in store.get_ids():
			if not protect(identity,false):return false
		var packs:Object=game.get("pack_storage")
		if packs!=null:packs.restore_protection(false)
		if not game.structures.restore_storage_snapshot(bytes):
			for identity:int in store.get_ids():protect(identity,true)
			if packs!=null:packs.restore_protection(true)
			return false
		if not pending_restore.is_empty():
			if not store.restore_storage_snapshot(pending_restore):return false
			pending_restore=PackedByteArray()
		var ok:=true
		for identity:int in store.get_ids():ok=protect(identity,true) and ok
		if packs!=null:ok=packs.restore_protection(true) and ok
		return ok
	func advance(delta:float)->bool:
		if _loot_retry>0:_loot_retry-=delta;return false
		if game!=null and town_loot.step(self):return true
		if not town_loot.started:_loot_retry=.5
		return false

class PackOwners extends RefCounted:
	var stores:Dictionary={}
	var collections:Dictionary={}
	var names:Dictionary={}
	var ui:WeakRef
	func prepare(world:Node,persistence:RefCounted,inventory:RefCounted,controller:Node=null)->bool:
		if not stores.is_empty() or world==null or inventory==null or not Packs.discover():return false
		if controller!=null:ui=weakref(controller)
		for key:String in Packs.objects:
			var row:Dictionary=Packs.objects[key]
			if not row.has("container"):continue
			var batch:Node3D=world.structures.model(key)
			var native:RefCounted=ClassDB.instantiate("NativeContainerStore")
			if batch==null or not native.configure(inventory,Rules.CAPACITY,int(row.container),Rules.PICK_ITEM):return false
			stores[key]=native;collections[batch]=key;names[key]=row.name
			if not persistence.register_component("pack_contents_"+str(row.item),native.capture_storage_snapshot,restore_pack.bind(key),native,native.capture_storage_snapshot()):return false
		return true
	func _close_ui()->void:
		var controller:Node=ui.get_ref() if ui!=null else null
		if controller!=null:controller.close()
	func container_descriptors()->Dictionary:
		var result:Dictionary={}
		for batch:Node3D in collections:
			var key:String=collections[batch];result[key]={"store":stores[key],"collection":batch,"ui":ui.get_ref() if ui!=null else null,"name":names[key]}
		return result
	func restore_pack(bytes:PackedByteArray,key:String)->bool:
		_close_ui();return stores[key].restore_storage_snapshot(bytes)
	func restore_protection(enabled:bool)->bool:
		_close_ui();var ok:=true
		for batch:Node3D in collections:
			var native:RefCounted=stores[collections[batch]]
			for identity:int in native.get_ids():
				if not batch.set_removal_protected(identity,enabled and native.requires_protection(identity)):ok=false
		return ok
