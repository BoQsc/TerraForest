# SPDX-License-Identifier: 0BSD
extends Node3D
## A data/physics host over the same native world owners as the scene client.
## Opening requires an existing checkpoint. No player, camera or HUD is created.
const Services=preload("world_services.gd")
const Items=preload("res://addons/player_runtime/item_catalog.gd")
const Codec=preload("res://addons/volumetric_terrain/mesh_codec.gd")
const StrokeSubmission=preload("res://addons/volumetric_terrain/stroke_submission.gd")
const Mutations=preload("res://addons/player_runtime/world_mutations.gd")
var world_attack=preload("res://addons/player_runtime/world_attack.gd").new()
var ground_interaction=preload("res://addons/world_ecosystem/ground_interaction.gd").new()
var mining_rewards=preload("res://addons/player_runtime/mining_rewards.gd").new()
var construction_inventory=preload("res://addons/player_runtime/construction_inventory.gd").new()
var model_tool=Mutations.ModelJournal.new()
var model_paging:Node
var material_id:=1
var stroke_buffer=preload("res://demo/brush_stroke.gd").new()
var preparing_stroke:Array[Dictionary]=[]
var preparing_epoch:=-1
var preparing_revision:=-1
var preparing_water_revision:=-1
var renew_preparation_us:=0
var last_stroke_rejection:=""
var terrain_pick_serial:=100000000
var terrain_pick_request:Dictionary={}
var terrain_pick_cache:Dictionary={}
var package_context=preload("res://addons/tf_runtime/engine/world_context.gd").new("server")
var package_registry=preload("runtime_modules.gd").new(package_context.packages)
var persistence=preload("world_persistence.gd").new(package_context.saves)
var terrain=preload("res://addons/volumetric_terrain/terrain_world.gd").new()
var structures=preload("res://addons/structures/structures_world.gd").new()
var vegetation=preload("res://addons/vegetation/vegetation_world.gd").new()
var ecosystem=preload("res://addons/world_ecosystem/world_ecosystem.gd").new()
var ground_cover=preload("res://addons/world_ecosystem/ground_cover.gd").new()
var lakes=preload("res://addons/volumetric_water/lake_world.gd").new()
var generated_region=preload("generated_region.gd").new()
var world_recipe=preload("world_recipe.gd").new()
var town_signs=preload("town_signs.gd").new()
var material_deposits=preload("material_deposits.gd").new()
var doors=preload("res://addons/structures/door_interaction.gd").new()
var world_vehicle=preload("res://addons/tf_vehicles/vehicle_world.gd").new()
var prefab_library=preload("res://addons/structures/prefab_library.gd").new()
var player_inventory:RefCounted
var reward_inbox:RefCounted
var progression:RefCounted
var equipment:RefCounted
var survival:RefCounted
var storage=preload("res://addons/player_runtime/container_data.gd").ChestOwner.new()
var pack_storage=preload("res://addons/player_runtime/container_data.gd").PackOwners.new()
var pickups=preload("material_pickups.gd").new()
var world_queries:RefCounted
var catalog:Dictionary={}
var world_catalog:Dictionary:
	get:return catalog
var object_entries:Array[Dictionary]=[]
var shutdown_requested:=false
var loading_active:=true
var startup_complete:=false
var temporary_world:=true
var ground_enabled:=true
var focus:=Vector3(1000,64,1000)
var interests:=PackedVector3Array()
var _interest_focus:=Vector3.INF
var error:=""
var stage:="idle"
var _opened:=false
var _closed:=false
var _pose_owner:RefCounted
var _pose:=PackedByteArray()
var _definitions:Array[Resource]=[]
var package_install_root:=""
var package_staging_root:=""
var object_mod_config:="user://mods/enabled.cfg"

func open(slot:String,expected:PackedByteArray=PackedByteArray(),read_only:bool=true,cache_path:String="")->bool:
	if _opened or _closed or not is_inside_tree() or slot.is_empty() or not slot.is_valid_identifier() or expected.size() not in [0,32]:return false
	# Refuse before any world services or worker can generate a missing island.
	var checkpoint:String=terrain.storage_directory.path_join(slot+".trw")
	var base:String=terrain.backend.storage_base_path
	var writable_base:bool=not read_only and base.is_absolute_path() and terrain.backend.storage_base_identity.size()==32 and FileAccess.file_exists(base)
	if not FileAccess.file_exists(checkpoint) and not writable_base:return _fail("Existing world checkpoint required")
	_opened=true;temporary_world=read_only
	terrain.save_slot=slot;terrain.storage_cache_path=cache_path;terrain.collision_only=true
	terrain.backend.generation_view=read_only;terrain.backend.generation_identity=expected
	terrain.backend.readonly_snapshot=read_only;terrain.backend.temporary=read_only
	terrain.backend.disk_cache.byte_limit=8*1024*1024
	terrain.require_collision=true;terrain.focus=focus
	structures.collision_only=true;vegetation.collision_only=true;vegetation.root_limit=65536
	ground_cover.collision_only=true;lakes.immutable_queries=read_only
	if not package_context.bind_scene(self) or not package_context.start_host(get_tree(),60,30):return _fail("World service/clock ownership unavailable")
	add_child(terrain);add_child(vegetation)
	if vegetation.initialize()!=OK:return _fail("Native forest collision unavailable")
	if not ground_cover.prepare(persistence) or not ecosystem.prepare_persistence(persistence):return _fail("Landscape state unavailable")
	catalog=await Services.prepare_catalog(self,structures,package_registry,object_mod_config,_set_stage,func()->bool:return doors.prepare(self))
	if not catalog.structures_ready:return _fail("Shared structure definitions unavailable")
	Services.configure_catalog_collision(structures,catalog);object_entries=Services.catalog_entries(structures,catalog)
	if not world_attack.prepare(self,false) or not mining_rewards.attach(terrain,null):return _fail("Native world interaction owners unavailable")
	construction_inventory.gameplay=true
	model_tool.history=ClassDB.instantiate("NativeStaticHistory")
	if not model_tool.history.configure(structures.all_model_collections().values(),1024*1024,256):return _fail("Native model history unavailable")
	model_paging=preload("res://addons/structures/model_paging_coordinator.gd").new();add_child(model_paging)
	if not model_paging.attach(terrain,structures,model_tool.history,func()->Vector3:return focus):return _fail("Model paging lifecycle unavailable")
	terrain.density_ray_received.connect(_terrain_pick_received)
	if not world_recipe.prepare(persistence,ecosystem) or not generated_region.prepare(persistence):return _fail("World recipe/region state unavailable")
	add_child(town_signs)
	if not town_signs.prepare(persistence,structures) or not material_deposits.prepare(persistence,structures):return _fail("Shared saved model definitions unavailable")
	player_inventory=Items.create_inventory();_pose_owner=ClassDB.instantiate("NativePlayerPose")
	if player_inventory==null or _pose_owner==null:return _fail("Native world inventory/pose state unavailable")
	if not persistence.register_component("player_loadout",player_inventory.capture_storage_snapshot,player_inventory.restore_storage_snapshot,player_inventory,player_inventory.capture_storage_snapshot()):return _fail("Inventory registration refused")
	reward_inbox=ClassDB.instantiate("NativeRewardInbox");progression=preload("res://addons/player_runtime/progression_rules.gd").create()
	if reward_inbox==null or progression==null:return _fail("Native player reward/progression owners unavailable")
	if not persistence.register_component("pending_rewards",reward_inbox.capture_storage_snapshot,reward_inbox.restore_storage_snapshot,reward_inbox,reward_inbox.capture_storage_snapshot()):return _fail("Reward registration refused")
	if not persistence.register_component("player_progression",progression.capture_storage_snapshot,progression.restore_storage_snapshot,progression,progression.capture_storage_snapshot()):return _fail("Progression registration refused")
	equipment=Items.create_equipment(player_inventory);survival=preload("res://addons/player_runtime/consumables.gd").create()
	if equipment==null or survival==null:return _fail("Native player equipment/survival owners unavailable")
	if not persistence.register_component("player_equipment",equipment.capture_storage_snapshot,equipment.restore_storage_snapshot,equipment,equipment.capture_storage_snapshot()):return _fail("Equipment registration refused")
	if not persistence.register_component("player_survival",survival.capture_storage_snapshot,survival.restore_storage_snapshot,survival,survival.capture_storage_snapshot()):return _fail("Survival registration refused")
	if not persistence.register_component("player_pose",func()->PackedByteArray:return _pose,_restore_pose,_pose_owner,PackedByteArray()):return _fail("Pose registration refused")
	var started:Dictionary=package_context.start_packages(self,package_install_root,package_staging_root)
	if started.get("storage_unavailable",false):return _fail("Package storage unavailable")
	package_registry.load_enabled(object_mod_config)
	for provider:Dictionary in package_context.packages.entries("item.catalog"):
		if not provider.value.bind(package_context.packages,player_inventory):return _fail("Shared item definitions unavailable")
	if not storage.prepare(self,persistence,player_inventory) or not pack_storage.prepare(self,persistence,player_inventory):return _fail("Shared native container data unavailable")
	add_child(pickups)
	if not pickups.prepare(persistence,player_inventory,false) or not pickups.configure_physics(RID(),false):return _fail("Native pickup data/physics unavailable")
	package_context.saves.state_changed.connect(func(_identity:String):terrain.changed_since_save=true)
	pickups.changed.connect(func():terrain.changed_since_save=true)
	world_queries=preload("vehicle_world_queries.gd").new(terrain,structures,vegetation)
	world_queries.bind_physics(get_world_3d());package_context.queries=world_queries
	lakes.terrain=terrain;lakes.blocks=structures.blocks
	lakes.loading_active=func()->bool:return loading_active
	lakes.settling_enabled=func()->bool:return not temporary_world
	lakes.settling_active=func()->bool:return startup_complete and not _closed
	if not lakes.prepare():return _fail("Native water state unavailable")
	lakes.water_source_changed.connect(_bind_water);_bind_water(lakes.water);add_child(lakes)
	Services.bind_landscape(terrain,structures,vegetation,ecosystem,ground_cover,lakes,generated_region.store,func()->Vector3:return focus)
	ecosystem.loading_active=func()->bool:return loading_active
	ecosystem.admit_owner=func(key:Vector2i)->bool:return not loading_active or preload("coverage_window.gd").required(focus,640,key)
	ground_cover.rock_damage=world_attack.durability
	ground_interaction.cover=ground_cover
	ground_interaction.scene_ray=func(from:Vector3,to:Vector3)->Dictionary:return structures.blocks.raycast_scene(from,to,7)
	ground_interaction.changed.connect(func():terrain.changed_since_save=true)
	ecosystem.harvested.connect(func():terrain.changed_since_save=true)
	add_child(ecosystem);add_child(ground_cover)
	ground_cover.boulders.loading_active=ecosystem.loading_active
	ecosystem.additional_surface_candidates=ground_cover.boulders.candidates_for_page
	ecosystem.additional_surface_ready=ground_cover.boulders.accept_surface_page
	ground_cover.boulders.shared_surface_ready=func(key:Vector2i)->bool:return ecosystem.surface_owner_ready(key)
	world_vehicle.packs.collision_only = true
	world_vehicle.packs.registry=package_context.packages;add_child(world_vehicle)
	if not world_vehicle.initialize_native():return _fail("Native parked vehicle state unavailable")
	world_vehicle.request_scene()
	if not world_vehicle.configure_pool(self,world_queries,self):return _fail("Vehicle world binding refused")
	if not persistence.register_component("vehicles",world_vehicle.capture_snapshot,world_vehicle.restore_snapshot,world_vehicle.fleet,PackedByteArray(),true):return _fail("Vehicle state registration refused")
	var components:Array[Dictionary]=[
		{"name":"structures","capture":structures.capture_save_snapshot,"restore":storage.restore_structures,"validator":structures.snapshot_validator(),"empty":structures.empty_snapshot(),"public_state":true},
		{"name":"volumetric_water","capture":lakes.capture_storage_snapshot,"restore":lakes.restore_snapshot,"validator":lakes.snapshot_validator(),"empty":lakes.empty_snapshot(),"public_state":true}]
	if not persistence.register_components(components) or not persistence.enable_region_structures(true,false) or persistence.attach(terrain)!=OK:return _fail("Native world archive binding refused")
	structures.blocks.configure_streaming(true,96,256,64*1024*1024,16*1024*1024)
	var opened:Error=terrain.start(null,read_only)
	if opened!=OK:return _fail("World checkpoint/view ownership refused: "+str(opened))
	stage="Loading verified world";return true

func _set_stage(value:String)->void:stage=value
func _fail(reason:String)->bool:error=reason;stage="failed";return false
func _restore_pose(bytes:PackedByteArray)->bool:
	if bytes.is_empty():_pose=bytes;return true
	var value:Dictionary=_pose_owner.decode(bytes)
	if not value.get("ok",false):return false
	_pose=bytes;focus=value.position;terrain.focus=focus;return true
func _bind_water(source:RefCounted)->void:
	if world_queries!=null:world_queries.bind_water(source,AABB(Vector3.ZERO,Vector3(2000,256,2000)))
func water_depth(point:Vector3)->float:return lakes.depth_at(point)
func model_entries()->Array[Dictionary]:return object_entries
func authoring_sources()->Array[Dictionary]:
	var result:Array[Dictionary]=[]
	for asset:Resource in prefab_library.assets:result.append({"asset":asset,"kind":"library","package":"terraforest.runtime"})
	result.append({"id":"builtin.brick_cottage","asset":load("res://addons/structures/prefabs/brick_cottage.tres"),"kind":"prefab","package":"terraforest.runtime"})
	result.append({"id":"builtin.mine_entrance","asset":preload("res://addons/structures/mine_catalog.gd").entrance(),"kind":"structural_poi","package":"terraforest.runtime"})
	return result
func publish_authoring_variant(_asset:Resource)->void:pass # The real library and domain own saved definitions; no palette on a data host.
func construction_recipes()->Dictionary:
	var provided:Dictionary={}
	for entry:Dictionary in package_context.packages.entries("world.model"):provided[entry.id]=entry.value.recipe
	return preload("res://addons/structures/construction_catalog.gd").recipes(structures.object_definitions,provided)
func construction_protections()->Array:
	var result:Array=[]
	for entry:Dictionary in package_context.packages.entries("replication.source"):
		if entry.value.has_method("protection_bounds"):result.append_array(entry.value.protection_bounds())
	return result
func construction_site_ready(bounds:AABB)->bool:
	if not collision_ready(bounds):return false
	for protection:AABB in construction_protections():
		if bounds.intersects(protection):return false
	return true
func set_interest(points:PackedVector3Array)->bool:
	if points.size()>8:return false
	for point:Vector3 in points:
		if not point.is_finite():return false
	interests=points.duplicate()
	if not points.is_empty():focus=points[0]
	_interest_focus=focus
	terrain.focus=focus;terrain.set_navigation_interest(points,true);structures.blocks.set_focus(focus);structures.blocks.set_navigation_interest(points)
	structures.set_model_focus(focus);ground_cover.collision_interest=points
	if vegetation.trunk_collision!=null:vegetation.trunk_collision.set_navigation_interest(points);vegetation.trunk_collision.set_collision_focus(focus)
	if ground_cover.rock_collision!=null:ground_cover.rock_collision.set_navigation_interest(points);ground_cover.rock_collision.set_collision_focus(focus)
	for collection:Node3D in structures.all_model_collections().values():collection.set_navigation_interest(points)
	return true
func collision_ready(bounds:AABB)->bool:
	return startup_complete and terrain.is_collision_region_ready(bounds) and structures.is_collision_region_ready(bounds) and vegetation.is_collision_region_ready(bounds) and ground_cover.rock_collision!=null and ground_cover.rock_collision.is_collision_region_ready(bounds)
func _process(_delta:float)->void:
	if not _opened or _closed or not error.is_empty():return
	if not terrain.latest_error.is_empty():_fail(terrain.latest_error);return
	if not terrain.world_ready or not terrain.snapshot_restore_ok or persistence.store.restoring:stage="Restoring native world";return
	if _interest_focus!=focus:set_interest(interests if not interests.is_empty() else PackedVector3Array([focus]))
	Services.advance_storage(terrain,structures,focus)
	ecosystem.seed=terrain.backend.world_seed
	if not world_vehicle.activation.prepare_from_saved():stage="Preparing parked collision";return
	world_vehicle.activation.refresh_parked(focus)
	if not ecosystem.local_coverage_status(focus).ready or not ground_cover.boulders.local_coverage_status(focus).ready:stage="Preparing landscape collision";return
	var bounds:=AABB(focus-Vector3(3,2,3),Vector3(6,5,6))
	if not terrain.is_collision_region_ready(bounds) or not structures.is_collision_region_ready(bounds) or not vegetation.is_collision_region_ready(bounds) or not ground_cover.rock_collision.is_collision_region_ready(bounds):stage="Waiting for physical collision";return
	startup_complete=true;loading_active=false;stage="ready"
	storage.advance(_delta)
	if has_waiting_mining_strike():_consume_stroke()
func diagnostics()->Dictionary:
	var bounds:=AABB(focus-Vector3(3,2,3),Vector3(6,5,6))
	return {"stage":stage,"error":error,"focus":focus,"terrain_ready":terrain.world_ready,"terrain_collision":terrain.is_collision_region_ready(bounds),"terrain_worker":terrain.backend.startup_diagnostics(),"structures":structures.is_collision_region_ready(bounds),"forest_collision":vegetation.is_collision_region_ready(bounds),"forest":ecosystem.local_coverage_status(focus),"boulders":ground_cover.boulders.local_coverage_status(focus) if ground_cover.boulders!=null else {}}
func _physics_process(delta:float)->void:
	if _opened and not _closed:package_context.advance_host(delta)
func close()->void:
	if _closed:return
	_closed=true;shutdown_requested=true;startup_complete=false
	package_context.close()
	if world_vehicle.activation!=null:world_vehicle.activation.close()
	if world_queries!=null:world_queries.bind_water(null);world_queries.bind_physics(null)
	terrain.shutdown();prefab_library.shutdown_frontage()
	for node:Node in [terrain,structures,vegetation,ecosystem,ground_cover,lakes,town_signs,doors,world_vehicle,pickups]:
		if is_instance_valid(node) and node.get_parent()==null:node.free()
func _exit_tree()->void:close()

func has_waiting_mining_strike()->bool:return StrokeSubmission.waiting(self)
func _consume_stroke()->void:StrokeSubmission.consume(self)
func _terrain_pick(from:Vector3,to:Vector3,cell_budget:int=256)->Dictionary:return StrokeSubmission.pick(self,from,to,cell_budget)
func _terrain_pick_received(reply:Dictionary)->void:StrokeSubmission.received(self,reply)
func _record_stroke_message(text:String)->void:last_stroke_rejection=text
func _message(text:String)->void:terrain.message_changed.emit(text)
func _reject_placement(text:String)->void:last_stroke_rejection=text;_message(text)
func _terrain_placement_feedback()->void:pass
func _brush_overlaps_player(_center:Vector3,_radius:float)->bool:return true # Data-host stroke admission only accepts the existing excavation command.
func _remove_inventory_model(history:RefCounted,collection:Node3D,identity:int,context:RefCounted)->bool:
	var result:Dictionary=Mutations.remove_model(self,history,collection,identity,context.inventory,construction_inventory)
	model_tool.placement_failure=result.reason;context.refresh();return result.ok
