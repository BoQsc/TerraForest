# SPDX-License-Identifier: 0BSD
extends "res://tests/coop_join_client.gd"
## The real gather/build proof creates the paid addon placement first. This
## client then removes only its owned optional definition and installs it again.
## This is local definition/file lifecycle over a live session, not a claim
## about removing required host collision providers or the physical-device gate.
func profile_proof(service:RefCounted,game:Node,config:Dictionary)->void:
	await super.profile_proof(service,game,config)
	if failures>0 or service.mode!="joined":return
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

func package_operation(manager:Node,operation:Callable)->Dictionary:
	var observation:={"result":{}}
	var listener:=func(result:Dictionary):observation.result=result
	manager.finished.connect(listener)
	var started:Dictionary=operation.call()
	var deadline:=Time.get_ticks_msec()+15000
	while started.get("ok",false) and observation.result.is_empty() and Time.get_ticks_msec()<deadline:await process_frame
	manager.finished.disconnect(listener)
	return observation.result if not observation.result.is_empty() else {"ok":false,"reason":started.get("reason","Owned addon lifecycle timed out")}
