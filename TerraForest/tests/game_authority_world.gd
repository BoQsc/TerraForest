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
		check(root.find_children("*","Camera3D",true,false).is_empty() and root.find_children("*","CanvasLayer",true,false).is_empty() and root.find_children("*","CharacterBody3D",true,false).is_empty(),"headless world has no phantom server player, camera or HUD")
		check(authority.structures.blocks.is_collision_only() and authority.vegetation.renderer.meshes.is_empty() and authority.ground_cover.batches.is_empty(),"the actual saved world uses shared collision-only structure, forest and boulder services")
		var bounds:=AABB(authority.focus-Vector3(3,2,3),Vector3(6,5,6))
		check(authority.collision_ready(bounds) and authority.world_queries.collision_ready(bounds),"player admission queries the actual shared native world readiness")
		check(authority.persistence.store.restore_ok and authority.persistence.location_baselines.world_identity().size() in [0,32],"native saved components restore with persistent lineage kept separate from runtime entities")
		check(authority.package_context.state_owner("player_loadout")==authority.player_inventory,"canonical saved inventory resolves from its actual capture owner without a HUD or a second owner table")
		var source=load("res://addons/tf_runtime/api/replication_source.gd").new();source.identity="test.players";source.required=true
		check(source.bind_owner(ClassDB.instantiate("NativePlayerReplica")),"one family binding discovers the actual native player codec without copied fields")
		var admission:Dictionary=load("res://addons/world_runtime/world_services.gd").prepare_identity(authority,[source])
		check(admission.get("ok",false),"actual world admission fingerprint derives from native binaries, physical settings, configured geometry and source codecs: "+str(admission.get("reason","")))
		if admission.get("ok",false):
			var repeated:Dictionary=load("res://addons/world_runtime/world_services.gd").prepare_identity(authority,[source])
			check(repeated.ok and admission.identity.descriptor()==repeated.identity.descriptor(),"read-only repeated discovery has stable identity and cannot redefine the underlying checkpoint")
		check(authority.set_interest(PackedVector3Array([authority.focus,authority.focus+Vector3(8,0,0)])),"shared collision owners accept a bounded multi-player interest batch")
	authority.close();authority.free();await process_frame
	quit(1 if failures else 0)
