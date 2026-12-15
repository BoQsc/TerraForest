# SPDX-License-Identifier: 0BSD
extends "res://tests/coop_join_client.gd"
## The real gather/build proof creates the paid addon placement first. This
## client then removes only its owned optional definition and installs it again.
## This is local definition/file lifecycle over a live session, not a claim
## about removing required host collision providers or the physical-device gate.
func profile_proof(service:RefCounted,game:Node,config:Dictionary)->void:
	await super.profile_proof(service,game,config)
	# Only the full profile scenario publishes a paid variant to uninstall.
	if not config.get("profile_restart",false) or failures>0 or service.mode!="joined":return
	var pack=preload("res://tests/coop_building_pack.gd")
	var inventory:PackedByteArray=game.player_hud.inventory.capture_storage_snapshot()
	var equipment:PackedByteArray=game.player_hud.equipment.capture_storage_snapshot()
	var progression:PackedByteArray=game.player_hud.progression.capture_storage_snapshot()
	var oracle:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(String(config.replay_oracle)+".variant"))
	var bounds:=AABB(Vector3(oracle.position[0],oracle.position[1],oracle.position[2]),Vector3(oracle.size[0],oracle.size[1],oracle.size[2]))
	var native:Dictionary=pack.observe(game,bounds)
	var adapter:RefCounted=service._adapter();var epoch:int=adapter.epoch
	var manager:Node=game.package_context.downloads
	check(not native.is_empty() and variant_available(game,pack.ID) and game.package_context.packages.is_active(pack.PACKAGE),"live addon lifecycle starts from the actual paid block/model placement and active installed definition")
	var changed:Dictionary=await package_operation(manager,manager.disable.bind(pack.PACKAGE))
	await process_frame
	check(changed.get("ok",false) and not game.package_context.packages.is_active(pack.PACKAGE) and not variant_available(game,pack.ID),"ordinary live Disable removes the optional building from normal Construction without closing the session")
	check(pack.observe(game,bounds)==native and game.structures.is_collision_region_ready(bounds),"disabling a local optional definition retains exact placed block/model identities, transforms and ready collision")
	changed=await package_operation(manager,manager.remove.bind(pack.PACKAGE))
	await process_frame
	check(changed.get("ok",false) and not game.package_context.packages.contains(pack.PACKAGE),"ordinary Remove retires the receipt-owned addon files and registry entry while the game stays joined")
	check(pack.observe(game,bounds)==native,"removing the local optional building definition never deletes the authoritative placed native records")
	changed=await pack.install(game,String(config.building_archive))
	await process_frame
	check(changed.get("ok",false) and game.package_context.packages.is_active(pack.PACKAGE) and variant_available(game,pack.ID),"ordinary reinstall activates the same exported building and restores its Construction definition live")
	check(service.mode=="joined" and service._adapter()==adapter and adapter.epoch==epoch and pack.observe(game,bounds)==native,"disable/remove/reinstall retains the same real connection, authority epoch and exact placed native identities")
	check(game.player_hud.inventory.capture_storage_snapshot()==inventory and game.player_hud.equipment.capture_storage_snapshot()==equipment and game.player_hud.progression.capture_storage_snapshot()==progression,"addon definition/file lifecycle retains exact private inventory, equipment and earned progression")

func variant_available(game:Node,identity:String)->bool:
	for asset:Resource in game.structure_prefabs:
		if asset.get_meta("tf_variant_id","")==identity:return true
	return false

func optional_item_storage(profiles:RefCounted,game:Node,config:Dictionary)->void:
	var items=preload("res://tests/coop_item_pack.gd");var catalog:RefCounted=items.catalog(game)
	var tool:int=items.native_id(items.TOOL);var material:int=items.native_id(items.MATERIAL)
	var host:RefCounted=game.package_context.packages;var manager:Node=game.package_context.downloads
	var inventory:RefCounted=game.player_hud.inventory
	check(not host.contains(items.PACKAGE) and catalog!=null and catalog.item_name(tool).begins_with("Unavailable:"),"joined client initially has no optional item package but discovers its historical public contracts automatically")
	if catalog==null:return
	var original:Dictionary=game.storage.box_state.slots[2].duplicate(true)
	check(original.item==tool and original.count==1 and original.wear==17 and game.storage.box_state.slots[1].item==material and game.storage.box_state.slots[1].count==17,"actual private chest view decodes future item IDs and nonzero tool wear without local definitions")
	var before:int=inventory.get_revision();var deadline:=Time.get_ticks_msec()+15000
	game.storage.storage_list.select(2);game.storage.quantity.value=1
	check(game.storage.move_selected(false),"normal Take items gesture requests the unknown optional tool through the existing authoritative container API")
	while (inventory.get_revision()==before or not profiles._port._pending.is_empty() or game.storage.box_state.slots[2].count!=0) and Time.get_ticks_msec()<deadline:await process_frame
	var slot:=-1
	for index in 32:
		if inventory.snapshot().slots[index].item==tool:slot=index
	check(slot>=0 and inventory.snapshot().slots[slot]==original and game.storage.box_state.slots[2].count==0,"ordinary network withdrawal preserves every optional tool metadata field and removes the authoritative chest stack once")
	if slot<0:return
	if inventory.snapshot().slots[slot]!=original or game.storage.box_state.slots[2].count!=0:
		print("OPTIONAL_ITEM_WITHDRAW_STATE ",JSON.stringify({"slot":slot,"carried":inventory.snapshot().slots[slot],"expected":original,"chest":game.storage.box_state.slots[2],"pending":profiles._port.pending_request()}));return
	var belt_before:Array=inventory.snapshot().slots.slice(0,10).duplicate(true)
	slot=await optional_item_roundtrip(profiles,game,config,slot,original)
	if slot<0:return
	if slot<10:
		before=inventory.get_revision();var moved:Dictionary=game.player_hud.move_belt_to_backpack(slot,1,before)
		check(moved.get("ok",false),"ordinary belt-to-backpack action makes the optional tool selectable in the storage player grid")
		deadline=Time.get_ticks_msec()+15000
		while (inventory.get_revision()==before or not profiles._port._pending.is_empty() or not game.player_hud._pending_transfer.is_empty()) and Time.get_ticks_msec()<deadline:await process_frame
		slot=-1
		for index in range(10,32):
			if inventory.snapshot().slots[index].item==tool:slot=index
	check(slot>=10,"optional tool occupies an actual selectable backpack slot before storage deposit")
	if slot<10:return
	# Equip can swap a backpack tool into a full belt. Restore the earlier
	# control fixture through ordinary owner transactions before its key tests.
	for target in 10:
		var expected_belt:Dictionary=belt_before[target]
		if expected_belt.count==0 or expected_belt.item==tool or inventory.snapshot().slots[target]==expected_belt:continue
		var source:=-1
		for index in 32:
			if inventory.snapshot().slots[index]==expected_belt:source=index;break
		print("OPTIONAL_ITEM_LAYOUT ",JSON.stringify({"target":target,"source":source,"before":expected_belt,"current":inventory.snapshot().slots[target]}))
		check(source>=0,"optional G/E retains the exact displaced native belt stack before restoring ordinary controls")
		if source<0:return
		before=inventory.get_revision();var restored:Dictionary=game.player_hud.transfer_stack(source,target,expected_belt.count,before)
		check(restored.get("ok",false),"ordinary owner HUD transfer restores the previous belt position after optional-tool equip")
		deadline=Time.get_ticks_msec()+15000
		while (inventory.get_revision()==before or not profiles._port._pending.is_empty() or not game.player_hud._pending_transfer.is_empty()) and Time.get_ticks_msec()<deadline:await process_frame
		check(inventory.snapshot().slots[target]==expected_belt,"original belt key fixture regains exact item quantity and wear without a grant or native restore shortcut")
	var exact:PackedByteArray=inventory.capture_storage_snapshot();var equipment:PackedByteArray=game.player_hud.equipment.capture_storage_snapshot()
	var progression:PackedByteArray=game.player_hud.progression.capture_storage_snapshot();var adapter:RefCounted=profiles._port;var epoch:int=adapter.epoch
	var installed:Dictionary=await items.install(game,String(config.item_archive))
	check(installed.get("ok",false) and host.is_active(items.PACKAGE) and catalog.item_name(tool)=="Cooperative durable handle","ordinary trusted data-only item ZIP activates its real definition live without a network router change")
	var result:Dictionary=await items.operate(game,manager.disable.bind(items.PACKAGE))
	check(result.get("ok",false) and not host.is_active(items.PACKAGE) and catalog.item_name(tool).begins_with("Unavailable:"),"live item Disable restores the existing dormant label while retaining its native identity")
	result=await items.operate(game,manager.remove.bind(items.PACKAGE))
	check(result.get("ok",false) and not host.contains(items.PACKAGE),"ordinary Remove retires the receipt-owned local item package while its native stack remains carried")
	installed=await items.install(game,String(config.item_archive))
	check(installed.get("ok",false) and host.is_active(items.PACKAGE) and catalog.item_name(tool)=="Cooperative durable handle","reinstall restores the same optional item definition over the live session")
	check(inventory.capture_storage_snapshot()==exact and game.player_hud.equipment.capture_storage_snapshot()==equipment and game.player_hud.progression.capture_storage_snapshot()==progression and profiles._port==adapter and adapter.epoch==epoch,"item install/disable/remove/reinstall preserves exact private native bytes and the original network connection")
	result=await items.operate(game,manager.disable.bind(items.PACKAGE))
	check(result.get("ok",false),"item fixture disables its local definition before the absent-package save/rejoin proof")
	result=await items.operate(game,manager.remove.bind(items.PACKAGE))
	check(result.get("ok",false) and not host.contains(items.PACKAGE),"item fixture leaves local package files absent for fresh-process restoration")
	before=inventory.get_revision();game.storage.refresh();game.storage.player_list.select(slot);game.storage.quantity.value=1
	print("OPTIONAL_ITEM_STORE_STATE ",JSON.stringify({"slot":slot,"selected":Array(game.storage.player_list.get_selected_items()),"opened":game.storage.opened,"allowed":game.storage.allowed(),"aimed":game.storage.aimed_id(),"identity":game.storage.identity,"pending":profiles._port.pending_request(),"notice":game.storage.message.text.left(160)}))
	check(game.storage.move_selected(true),"normal Store items returns the same unknown worn tool through the existing host API")
	deadline=Time.get_ticks_msec()+15000
	while (inventory.get_revision()==before or not profiles._port._pending.is_empty() or game.storage.box_state.slots[2].count!=1) and Time.get_ticks_msec()<deadline:await process_frame
	check(game.storage.box_state.slots[2]==original and game.storage.box_state.slots[1].item==material and game.storage.box_state.slots[1].count==17 and shared_container_count(game)==5,"native deposit restores exact optional tool wear and material quantity while retaining the original building-resource fixture")

func optional_item_roundtrip(profiles:RefCounted,game:Node,config:Dictionary,slot:int,expected:Dictionary)->int:
	var inventory:RefCounted=game.player_hud.inventory
	game.app_focused=true;Input.mouse_mode=Input.MOUSE_MODE_CAPTURED;play_key(KEY_E)
	var deadline:=Time.get_ticks_msec()+15000
	while (game.storage.opened or not profiles.containers()._views.is_empty() or not profiles._port._pending.is_empty()) and Time.get_ticks_msec()<deadline:await process_frame
	check(not game.storage.opened and profiles.containers()._views.is_empty(),"future addon-item drop closes the normal chest view before gameplay input")
	if game.storage.opened:return -1
	game.player_hud.inventory_open=true;game.player_hud.equip_inventory(slot);game.player_hud.inventory_open=false
	deadline=Time.get_ticks_msec()+15000
	while (game.player_hud.active_item!=expected.item or not game.player_hud._pending_transfer.is_empty() or not profiles._port._pending.is_empty()) and Time.get_ticks_msec()<deadline:await process_frame
	slot=game.player_hud.active_slot
	check(slot>=0 and slot<10 and inventory.snapshot().slots[slot]==expected,"normal equip selects the unknown worn addon item without changing any native metadata")
	if slot<0 or slot>=10 or inventory.snapshot().slots[slot]!=expected:return -1
	# Face away from the chest using acknowledged ordinary input; do not inject
	# a client target coordinate or bypass the host's real drop placement checks.
	await aim_gather(game,game.camera.global_position+game.camera.global_basis.x*2+Vector3.UP)
	var service:RefCounted=profiles._session.get_ref()
	if not await shared_drop_roundtrip(service,profiles,game,config,slot,false):return -1
	var fixture:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(String(config.replay_oracle)+".container"))
	await aim_gather(game,Vector3(fixture.target[0],fixture.target[1],fixture.target[2]))
	play_key(KEY_E);deadline=Time.get_ticks_msec()+15000
	while (not game.storage.opened or profiles.containers()._views.is_empty() or not profiles._port._pending.is_empty()) and Time.get_ticks_msec()<deadline:await process_frame
	check(game.storage.opened and shared_container_count(game)==5,"normal E reopens the same real chest after future-item G/E without changing its building resources")
	if not game.storage.opened:return -1
	for index in 32:
		if inventory.snapshot().slots[index]==expected:return index
	check(false,"future addon-item G/E retains the exact worn native stack before normal Store")
	return -1

func package_operation(manager:Node,operation:Callable)->Dictionary:
	var observation:={"result":{}}
	var listener:=func(result:Dictionary):observation.result=result
	manager.finished.connect(listener)
	var started:Dictionary=operation.call()
	var deadline:=Time.get_ticks_msec()+15000
	while started.get("ok",false) and observation.result.is_empty() and Time.get_ticks_msec()<deadline:await process_frame
	manager.finished.disconnect(listener)
	return observation.result if not observation.result.is_empty() else {"ok":false,"reason":started.get("reason","Owned addon lifecycle timed out")}
