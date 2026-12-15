# SPDX-License-Identifier: 0BSD
extends SceneTree
var failures:=0
func check(ok:bool,label:String)->void:
	if not ok:failures+=1
	print("PASS " if ok else "FAIL ",label)
func _initialize()->void:run.call_deferred()
func run()->void:
	var hand:=preload("res://addons/characters/runtime/held_item.gd").new()
	var depth:=preload("res://addons/player_runtime/first_person_depth.gd").new()
	depth.register(hand);depth.set_active(true)
	for item:int in [101,202,214,217,216,301,226,501,701,214,601,220,9001]:
		hand.configure(item,true)
		if item in [101,501,701]:
			check(not hand.visible,"placement leaves the hand free %d"%item)
			continue
		var ok:bool=hand.visible and (hand.mesh==hand.fallback)==(item==9001)
		for surface in hand.mesh.get_surface_count():
			var source:Material=hand.mesh.surface_get_material(surface)
			var shown:Material=hand.get_active_material(surface)
			ok=ok and source!=null and shown==depth.protected_material(source)
			if item in [214,216]:ok=ok and shown.vertex_color_use_as_albedo and (hand.mesh.surface_get_format(surface)&Mesh.ARRAY_FORMAT_COLOR)!=0
		check(ok and hand.sorting_offset==64.0,"held art and protected surface colors follow slot changes %d"%item)
	depth.dispose();hand.free()
	var catalog=preload("res://addons/player_runtime/item_catalog.gd")
	var placement=load("res://addons/player_runtime/object_placement.gd")
	var inventory:RefCounted=catalog.create_inventory()
	var batch:=inventory
	var index:=0;var capacity:int=batch.snapshot().slots.size()
	for item:int in catalog.Objects.ITEMS:
		if index>0 and index%capacity==0:batch=catalog.create_inventory()
		check(batch.grant(item,1,batch.snapshot().revision).ok,"carried object registered: "+catalog.item_name(item))
		check(catalog.matches(item,"object") and preload("res://addons/player_runtime/item_icons.gd").texture(item)!=null,"object searchable with existing model icon")
		index+=1
		if index%capacity==0 or index==catalog.Objects.ITEMS.size():
			var copy:RefCounted=catalog.create_inventory()
			check(copy.restore_storage_snapshot(batch.capture_storage_snapshot()) and copy.snapshot().slots==batch.snapshot().slots,"full carried-object batch round-trips with exact contents")
	var restored:RefCounted=catalog.create_inventory()
	check(restored.restore_storage_snapshot(inventory.capture_storage_snapshot()),"carried objects round-trip through existing inventory format")
	var legacy:RefCounted=catalog.create_inventory();legacy.grant(1,1,legacy.snapshot().revision)
	check(restored.restore_storage_snapshot(legacy.capture_storage_snapshot()),"ordinary older item-only snapshot still loads")
	var barrel:=AABB(Vector3(-.36,-.5,-.36),Vector3(.72,1.05,.72))
	check(placement.occupied_cells(barrel)==[Vector3i(0,0,0),Vector3i(0,1,0)],"barrel highlights both occupied building cells")
	check(placement.occupied_cells(AABB(Vector3(-.5,-.5,-.5),Vector3.ONE))==[Vector3i.ZERO],"exact grid boundaries do not include adjacent cells")
	check(placement.occupied_cells(AABB(Vector3.ZERO,Vector3.ONE*100)).is_empty(),"preview generation is bounded")
	var collection=ClassDB.instantiate("NativeStaticBatch");root.add_child(collection)
	check(collection.configure_asset("tests/carried_chair",BoxMesh.new()),"existing native model owner initialized")
	var history=ClassDB.instantiate("NativeStaticHistory");history.configure([collection],1048576,256)
	var coordinator=preload("res://addons/player_runtime/construction_inventory.gd").new();coordinator.gameplay=true
	var pose:=PackedFloat32Array([1,0,0,10,0,1,0,0,0,0,1,0])
	var id:int=coordinator.place_model(history,collection,inventory,pose,AABB(),PackedInt64Array([702,1]))
	check(id>0,"carried chair creates a persistent native model")
	var before:Dictionary=inventory.snapshot()
	check(coordinator.place_model(history,collection,inventory,pose,AABB(),PackedInt64Array([702,1]))==0 and inventory.snapshot()==before,"repeated click cannot place an unpaid chair")
	check(load("res://demo/world.gd")!=null and load("res://addons/player_runtime/player_hud.gd")!=null,"world and carried-item integration compile")
	collection.free();await process_frame
	print("CARRIED_OBJECTS failures=",failures);quit(1 if failures else 0)
