# SPDX-License-Identifier: 0BSD
extends SceneTree
## Production data/physics host over the existing protected island, read-only.
## The runner supplies the pinned slot and a bounded disposable derived cache.
var failures:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,label:String)->void:
	print("PASS " if ok else "FAIL ",label)
	if not ok:failures+=1
func run()->void:
	var slot:=""
	for argument:String in OS.get_cmdline_user_args():
		if argument.begins_with("--world-slot="):slot=argument.trim_prefix("--world-slot=")
	if slot.is_empty():check(false,"runner must provide an existing protected checkpoint");quit(1);return
	var authority=load("res://addons/world_runtime/game_authority.gd").new();root.add_child(authority)
	check(await authority.open(slot),"headless authority opens the existing native generation view without a playable world copy")
	var deadline:=Time.get_ticks_msec()+90000;var notice:=Time.get_ticks_msec()+20000
	while not authority.startup_complete and authority.error.is_empty() and Time.get_ticks_msec()<deadline:
		await process_frame
		if Time.get_ticks_msec()>=notice:print("AUTHORITY_LOADING ",JSON.stringify(authority.diagnostics()));notice=Time.get_ticks_msec()+20000
	check(authority.startup_complete,"actual island terrain, landscape and structure collision reach ready without player presentation")
	print("AUTHORITY_WORLD ",JSON.stringify({"stage":authority.stage,"error":authority.error,"terrain":authority.terrain.world_ready,"focus":authority.focus,"forest":authority.ecosystem.local_coverage_status(authority.focus),"boulders":authority.ground_cover.boulders.local_coverage_status(authority.focus) if authority.ground_cover.boulders!=null else {}}))
	if authority.startup_complete:
		check(authority.terrain.backend.generation_view and authority.terrain.backend.temporary and authority.terrain.backend.readonly_snapshot,"read-only authority proof cannot publish or overwrite the protected root")
		var presentation:Array=root.find_children("*","Camera3D",true,false)+root.find_children("*","CanvasLayer",true,false)+root.find_children("*","CharacterBody3D",true,false)
		if not presentation.is_empty():print("AUTHORITY_PRESENTATION_NODES ",JSON.stringify(presentation.slice(0,16).map(func(node:Node)->Array:return [str(node.get_path()),node.get_class(),str(node.get_script().resource_path) if node.get_script()!=null else ""])))
		check(presentation.is_empty(),"headless world has no phantom server player, camera or HUD")
		check(authority.structures.blocks.is_collision_only() and authority.vegetation.renderer.meshes.is_empty() and authority.ground_cover.batches.is_empty(),"the actual saved world uses shared collision-only structure, forest and boulder services")
		var parking: RefCounted = authority.world_vehicle.activation
		var physical: bool = authority.world_vehicle.packs.collision_only and parking.parked_status.get("upload_bytes",0)==0
		for view: Node3D in parking.parked_views.values():
			physical = physical and view.get_child_count()==0 and view.horizon_statistics().is_empty() and view.definition_identity().size()==32
		check(physical,"authority parking keeps chassis definitions without near or distant render batches")
		var bounds:=AABB(authority.focus-Vector3(3,2,3),Vector3(6,5,6))
		check(authority.collision_ready(bounds) and authority.world_queries.collision_ready(bounds),"player admission queries the actual shared native world readiness")
		check(authority.persistence.store.restore_ok and authority.persistence.location_baselines.world_identity().size() in [0,32],"native saved components restore with persistent lineage kept separate from runtime entities")
		check(authority.package_context.state_owner("player_loadout")==authority.player_inventory,"canonical saved inventory resolves from its actual capture owner without a HUD or a second owner table")
		check(authority.package_context.state_owner("chest_contents")==authority.storage.store and authority.storage.pending_restore.is_empty(),"dedicated original chest state restores through the same native store and compound structure barrier as scene storage")
		var containers:Dictionary=preload("res://addons/player_runtime/container_data.gd").storage_catalog(authority,authority.package_context.packages)
		var portable:bool=containers.has("storage/wooden_chest/v1") and containers.size()==authority.pack_storage.stores.size()+1
		var protected_contents:=true
		for owner:Dictionary in containers.values():
			portable=portable and owner.ui==null and owner.store.get_class()==&"NativeContainerStore" and owner.store.validate_snapshot(owner.store.capture_storage_snapshot())
			for identity:int in owner.store.get_ids():
				if owner.store.requires_protection(identity) and not owner.collection.is_removal_protected(identity):protected_contents=false
		check(portable,"original and pack container descriptors expose real native owners without creating a UI")
		check(protected_contents,"dedicated compound restore preserves removal protection for all nonempty or locked native containers")
		check(authority.package_context.state_owner("player_equipment")!=null and authority.package_context.state_owner("player_survival")!=null,"dedicated authority registers the original canonical equipment and survival owners without a HUD")
		var profiles:RefCounted
		for provider:Dictionary in authority.package_context.packages.entries("gameplay.profiles"):profiles=provider.value
		check(profiles!=null,"dedicated world discovers the same gameplay profile provider as the normal scene")
		if profiles!=null:
			for component:String in ["inventory","progression","equipment","survival"]:
				var private_source:RefCounted=profiles.private_source(component)
				var begun:bool=private_source!=null and private_source.begin(authority,true)
				check(begun,"dedicated data owner binds the actual private "+component+" source")
				if begun:private_source.stop()
		check(authority.package_context.state_owner("world_durability")==authority.world_attack.durability and authority.terrain.edit_admission==authority.mining_rewards.admit,"dedicated gathering reuses the real saved damage owner and canonical native terrain reward admission")
		check(authority.model_tool.history!=null and authority.model_paging.attached and not authority.model_tool is Node,"dedicated salvage uses actual native model history and the original paging/save barrier without editor controls")
		var cover:Node3D=authority.ground_cover
		var key:=Vector2i(floori(authority.focus.x/32),floori(authority.focus.z/32))
		var natural_deadline:=Time.get_ticks_msec()+30000
		while not cover.owner_available(key) and Time.get_ticks_msec()<natural_deadline:await process_frame
		var natural:=false
		if cover.owner_available(key):
			for row:Dictionary in cover.resident[key]:
				for identity:int in row.ids:
					if identity>0 and identity<4294967296:natural=true;break
		check(natural and cover.batches.is_empty(),"dedicated native scatter publishes natural collectible cover identities without foliage renderers")
		var private_inventory:RefCounted=preload("res://addons/player_runtime/item_catalog.gd").create_inventory()
		var host_before:PackedByteArray=authority.player_inventory.capture_storage_snapshot()
		var collected:=false
		if natural:
			for species:int in cover.Catalog.COUNT:
				if not (cover.Catalog.PICKUP_SPECIES_MASK&(1<<species)):continue
				var row:Dictionary=cover.resident[key][species]
				for index:int in mini(32,row.ids.size()):
					var point:=Vector3(row.transforms[index*12+3],row.transforms[index*12+7],row.transforms[index*12+11])
					var result:Dictionary=authority.ground_interaction.collect(point+Vector3.UP*1.4,point-Vector3.UP*.1,private_inventory,true)
					if result.ok:
						collected=cover.removed.contains(result.id);break
				if collected:break
		check(collected and authority.player_inventory.capture_storage_snapshot()==host_before,"original E collection commits real native cover exclusion and initiating inventory on a data host without changing the legacy host inventory")
		var tree:=0
		for owner_key:Vector2i in authority.ecosystem._samples:
			if not authority.ecosystem.surface_owner_ready(owner_key):continue
			for identity:int in authority.ecosystem._samples[owner_key].active:
				if authority.vegetation.has_root(identity) and not authority.ecosystem.harvest_state.contains(identity):tree=identity;break
			if tree>0:break
		var harvested:Dictionary=authority.ecosystem.harvest_root(tree,private_inventory) if tree>0 else {"ok":false}
		check(harvested.ok and authority.ecosystem.harvest_state.contains(tree) and not authority.vegetation.has_root(tree),"original native-authorized tree harvest retires the real dedicated trunk and records durable depletion without renderer roots")
		var exact:PackedByteArray=private_inventory.capture_storage_snapshot()
		check(not authority.ecosystem.harvest_root(tree,private_inventory).ok and private_inventory.capture_storage_snapshot()==exact and authority.player_inventory.capture_storage_snapshot()==host_before,"depleted dedicated trunk cannot reward twice or mutate another player's inventory")
		var source=load("res://addons/tf_runtime/api/replication_source.gd").new();source.identity="test.players";source.required=true
		check(source.bind_owner(ClassDB.instantiate("NativePlayerReplica")),"one family binding discovers the actual native player codec without copied fields")
		var admission:Dictionary=load("res://addons/world_runtime/world_services.gd").prepare_identity(authority,[source])
		check(admission.get("ok",false),"actual world admission fingerprint derives from native binaries, physical settings, configured geometry and source codecs: "+str(admission.get("reason","")))
		if admission.get("ok",false):
			var repeated:Dictionary=load("res://addons/world_runtime/world_services.gd").prepare_identity(authority,[source])
			check(repeated.ok and admission.identity.descriptor()==repeated.identity.descriptor(),"read-only repeated discovery has stable identity and cannot redefine the underlying checkpoint")
		check(authority.set_interest(PackedVector3Array([authority.focus,authority.focus+Vector3(8,0,0)])),"shared collision owners accept a bounded multi-player interest batch")
		var separated:=PackedVector3Array([authority.focus,authority.focus+Vector3(384,0,0)])
		check(authority.set_interest(separated),"dedicated collision interests accept players separated beyond the single-player128m horizon")
		var stream:Node=authority.terrain
		var planned:Dictionary=stream.planner.requests_navigation(stream.focus,true,Vector3.ZERO,Vector3.INF,stream.navigation_interest,stream.tiles,stream.split_state,stream.visible_cut,true,false,Vector3.INF,1.0,stream.service_navigation)
		check(planned.get("ok",false),"actual dedicated navigation configuration keeps separated players valid in the native terrain planner")
		var oversized:=separated.duplicate();oversized.resize(9)
		check(not authority.set_interest(oversized) and not authority.set_interest(PackedVector3Array([Vector3.INF])) and authority.interests==separated,"invalid or oversized dedicated interest batches leave the previous valid interest unchanged")
	authority.close();authority.free();await process_frame
	print("HOST_READY failures=",failures)
	quit(1 if failures else 0)
