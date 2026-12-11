# SPDX-License-Identifier: 0BSD
extends SceneTree
## Focused actual data-host terrain producer, independent of transport/UI.
## The runner admits one native writable overlay over the protected island.
var failures:=0
var world:Node3D
const Context=preload("res://addons/player_runtime/world_action_context.gd")
const Items=preload("res://addons/player_runtime/item_catalog.gd")
func _initialize()->void:run.call_deferred()
func check(ok:bool,label:String)->void:
	print("PASS " if ok else "FAIL ",label)
	if not ok:failures+=1
func readiness(point:Vector3)->Dictionary:
	var bounds:=AABB(point+Vector3(-.34,-.3,-.34),Vector3(.68,2.4,.68)).grow(2.05)
	return {"terrain":world.terrain.is_collision_region_ready(bounds),"structures":world.structures.is_collision_region_ready(bounds),"forest":world.vegetation.is_collision_region_ready(bounds),"ground":world.ground_cover.rock_collision!=null and world.ground_cover.rock_collision.is_collision_region_ready(bounds),"pending":world.terrain.pending_edit,"waiting_stroke":world.has_waiting_mining_strike(),"field_revision":world.terrain.density_revision,"forest_coverage":world.ecosystem.local_coverage_status(point).ready,"boulder_coverage":world.ground_cover.boulders.local_coverage_status(point).ready}
func settled(state:Dictionary)->bool:return state.terrain and state.structures and state.forest and state.ground and not state.pending and not state.waiting_stroke
func water_records(point:Vector3)->Dictionary:
	var result:Dictionary={};var center:=Vector3i((point/4).floor())
	for z in range(-1,2):
		for y in range(-1,2):
			for x in range(-1,2):
				var coordinate:=center+Vector3i(x,y,z);var data:PackedByteArray=world.lakes.water.capture_region_snapshot(coordinate)
				if not data.is_empty():result[str(coordinate)]=data.hex_encode().sha256_text()
	return result
func field_bytes(point:Vector3)->PackedByteArray:
	var state:Dictionary=world.terrain.backend.native.field_patch_state()
	return world.terrain.backend.native.capture_field_patch(Vector3i(point.floor())-Vector3i(2,2,2),Vector3i(5,5,5),state.revision,state.epoch)
func open_host(config:Dictionary)->bool:
	world=preload("res://addons/world_runtime/game_authority.gd").new();root.add_child(world)
	world.terrain.storage_directory=String(config.owned).path_join("worlds");world.terrain.backend.storage_base_path=config.source;world.terrain.backend.storage_base_identity=String(config.identity).hex_decode()
	world.package_install_root=String(config.owned).path_join("addons");world.package_staging_root=String(config.owned).path_join("package_work");world.object_mod_config=String(config.owned).path_join("mods.cfg")
	return await world.open(config.slot,PackedByteArray(),false,String(config.owned).path_join("derived"))
func run()->void:
	var path:=""
	for argument:String in OS.get_cmdline_user_args():
		if argument.begins_with("--terrain-authority-config="):path=argument.trim_prefix("--terrain-authority-config=")
	var config:Variant=JSON.parse_string(FileAccess.get_file_as_string(path))
	if not config is Dictionary:quit(2);return
	check(await open_host(config),"actual mutable data host opens the protected native base through an owned overlay")
	var deadline:=Time.get_ticks_msec()+105000
	while not world.startup_complete and world.error.is_empty() and Time.get_ticks_msec()<deadline:await process_frame
	check(world.startup_complete,"data-only native world reaches original startup readiness")
	check(not world.lakes.immutable_queries and world.lakes.is_processing() and world.terrain.water_edit_admission.is_valid() and world.lakes.settling_active.is_valid() and world.lakes.settling_active.call(),"writable data host retains the original native water edit admission and settlement lifecycle")
	check(world.lakes._meshes.is_empty(),"headless data authority restores canonical water without allocating water scene meshes")
	var point:=Vector3(791.2336,47.08408,883.6781)
	if config.get("shoreline",false):
		var distance:=INF
		for x in range(4,1000,4):
			var hit:Dictionary=world.Codec.decode_density_ray(world.terrain.backend.native.execute(world.Codec.density_ray_command(Vector3(x,100,1008),Vector3(x,0,1008),1024,world.terrain.backend.build_epoch,true)))
			if hit.status=="hit" and absf(hit.position.y-39.8)<distance:distance=absf(hit.position.y-39.8);point=hit.position
		check(distance<1,"focused mutable-host proof uses actual saved shoreline geometry")
		print("DATA_SHORE_POSITION ",str(point)," depth=",world.lakes.depth_at(point))
	world.set_interest(PackedVector3Array([point]));deadline=Time.get_ticks_msec()+30000
	while world.startup_complete and not settled(readiness(point)) and Time.get_ticks_msec()<deadline:await process_frame
	var before:Dictionary=readiness(point);print("DATA_COLLISION_BEFORE ",JSON.stringify(before));check(settled(before),"actual data-host movement envelope is ready before the terrain edit")
	if settled(before):
		var water_before:Dictionary=water_records(point)
		var actor:=Context.new();actor.world=world;actor.inventory=world.player_inventory.clone_schema();Items.grant_starter_loadout(actor.inventory,true)
		actor.reward_inbox=ClassDB.instantiate("NativeRewardInbox");actor.progression=preload("res://addons/player_runtime/progression_rules.gd").create();actor.profile=2;actor.active_slot=0;actor.item=1
		var center:=point+Vector3(0,-.004,1.6)
		check(world.stroke_buffer.push_sweep(center,center-Vector3.UP*.35,.65,world.Codec.CONTACT_MINING_SHAPE,false,world.material_id,false,actor),"original stroke buffer accepts a native-accounted contact without a HUD or scripted geometry mutation")
		deadline=Time.get_ticks_msec()+45000;var next_report:=0;var state:Dictionary=readiness(point)
		while Time.get_ticks_msec()<deadline:
			state=readiness(point)
			if state.field_revision>before.field_revision and settled(state):break
			if Time.get_ticks_msec()>=next_report:print("DATA_COLLISION_AFTER ",JSON.stringify(state));next_report=Time.get_ticks_msec()+1000
			await process_frame
		print("DATA_COLLISION_FINAL ",JSON.stringify(state))
		check(state.field_revision>before.field_revision and world.terrain.last_edit_outcome.get("status","")=="published","canonical native terrain edit actually publishes its changed density generation")
		check(settled(state),"all real data-host movement collision owners become ready again after terrain publication")
		if config.get("shoreline",false):
			var water_after:Dictionary=water_records(point)
			print("DATA_WATER_RESULT ",JSON.stringify({"before_regions":water_before.size(),"after_regions":water_after.size(),"changed":water_before!=water_after,"settlement_ticket":world.lakes._settlement_ticket,"terrain_ticket":world.terrain.edit_ticket,"joint_pending":world.terrain.joint_edit_pending()}))
			# Untouched ocean is implicit; only changed native regions need files.
			check(not water_after.is_empty() and water_before!=water_after and world.lakes._settlement_ticket==world.terrain.edit_ticket and not world.terrain.joint_edit_pending(),"real shoreline density and native water records publish together on the writable data host")
	check(world.lakes._meshes.is_empty(),"headless shoreline edits publish native water queries and quantities without allocating scene mesh owners")
	var saved_water:Dictionary=water_records(point);var saved_field:PackedByteArray=field_bytes(point)
	world.shutdown_requested=true;check(await world.terrain.shutdown_after_edits(),"focused data-host edit completes its real owned compound save")
	world.close();world.queue_free();await process_frame;await process_frame
	if config.get("shoreline",false) and failures==0:
		check(await open_host(config),"fresh data-host owners reopen the actual completed delta over the unchanged original island")
		deadline=Time.get_ticks_msec()+105000
		while not world.startup_complete and world.error.is_empty() and Time.get_ticks_msec()<deadline:await process_frame
		check(world.startup_complete,"reopened native terrain/water/landscape reaches ordinary startup readiness")
		if not world.startup_complete:
			print("DATA_REOPEN_STARTUP ",JSON.stringify({"stage":world.stage,"error":world.error,"terrain_ready":world.terrain.world_ready,"snapshot_ok":world.terrain.snapshot_restore_ok,"restoring":world.persistence.store.restoring,"pending_edit":world.terrain.pending_edit,"focus":str(world.focus),"collision":readiness(world.focus)}))
			world.close();world.queue_free();await process_frame;await process_frame
			quit(1);return
		world.set_interest(PackedVector3Array([point]));deadline=Time.get_ticks_msec()+30000
		while not settled(readiness(point)) and Time.get_ticks_msec()<deadline:await process_frame
		check(not saved_field.is_empty() and field_bytes(point)==saved_field,"reopened data host restores exact committed shoreline density and materials")
		check(water_records(point)==saved_water,"reopened data host restores exact changed native shoreline water records")
		check(settled(readiness(point)),"reopened shoreline retains all movement collision readiness barriers")
		world.close();world.queue_free();await process_frame;await process_frame
	quit(0 if failures==0 else 1)
