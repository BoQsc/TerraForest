# SPDX-License-Identifier: 0BSD
extends "res://tests/window_session_flow.gd"
var game:Node
var expected:Dictionary={}

func _initialize()->void:
	root.set_flag(Window.FLAG_NO_FOCUS,true);ProjectSettings.set_setting("terraforest/offscreen_session",true)
	node_added.connect(func(node:Node):
		if node.scene_file_path=="res://demo/world.tscn":ProjectSettings.set_setting("terraforest/offscreen_session",true))
	super._initialize()

func run()->void:
	var restoring:bool="--restore-quests" in OS.get_cmdline_user_args()
	var exercising:bool="--exercise-quests" in OS.get_cmdline_user_args()
	var baselines_only:bool="--baseline-check" in OS.get_cmdline_user_args()
	change_scene_to_file("res://demo/worlds.tscn");await scene_changed;await wait_for(browser_catalog_ready)
	var browser:=current_scene
	if restoring or exercising or baselines_only:
		expected=JSON.parse_string(FileAccess.get_file_as_string(folder.path_join("created_slot.json"))) if baselines_only else FileAccess.open(folder.path_join("expected.bin"),FileAccess.READ).get_var()
		if not check(str(expected.slot).begins_with("Quests_"),"reopen only an owned quest fixture"):await finish();return
		var selected:=-1
		for index in browser.worlds.item_count:
			if browser.worlds.get_item_metadata(index)==expected.slot:selected=index;break
		if not check(selected>=0,"normal selector lists the generated fixture"):await finish();return
		browser.worlds.select(selected);browser.launch_selected(false)
	else:
		expected.slot="Quests_1703_"+Crypto.new().generate_random_bytes(4).hex_encode()
		FileAccess.open(folder.path_join("created_slot.json"),FileAccess.WRITE).store_string(JSON.stringify({"slot":expected.slot}))
		browser.name_field.text=expected.slot;browser.seed_field.value=1703;browser.world_tabs.current_tab=1
		browser.world_style.item_selected.emit(preload("res://demo/world_creation_panel.gd").FRONTIER_EXPEDITION)
		check(browser.selected_options()==preload("res://addons/world_runtime/world_recipe.gd").DEFAULTS,"Frontier expedition retains the original generation options")
		browser.generate_button.pressed.emit()
	if not check(await wait_for(game_ready,520),"ordinary generation or loading reaches gameplay"):await finish();return
	game=current_scene;game.background_fps=60;game.app_focused=true;game.set_physics_process(false);game._clear_motion();game.zombies.update(0,game.player.global_position,false)
	var store:RefCounted=game.quests.store;var locations:Array=store.get_locations()
	check(game.persistence._providers.has("player_quests") and store.snapshot().seed==1703,"native quest component participates in the actual compound world save")
	if baselines_only or "--verify-originals" in OS.get_cmdline_user_args():
		if "--verify-live-reset" in OS.get_cmdline_user_args():
			await load("res://tests/location_reset_live_case.gd").new().run(self)
			await finish();return
		if "--verify-originals" in OS.get_cmdline_user_args():await verify_originals()
		if "--verify-reset-plan" in OS.get_cmdline_user_args():await verify_reset_plan()
		await verify_baseline_roundtrip();await finish();return
	if not restoring and not exercising:
		check(game.persistence.location_baselines.capture_storage_snapshot().size()==80,"ordinary generation publishes its world identity without placeholder owner patches")
		if not check(not locations.is_empty() and store.accept(locations[0].key,store.snapshot().revision).ok,"newly generated world accepts its first real location"):await finish();return
		remember(store)
		game.terrain.changed_since_save=true
		if not check(await leave(),"immediate post-generation save returns normally without waiting for a tour"):await finish();return
		browser=current_scene
		var selected:=-1
		for index in browser.worlds.item_count:
			if browser.worlds.get_item_metadata(index)==expected.slot:selected=index;break
		if not check(selected>=0,"first save remains in the ordinary selector"):await finish();return
		browser.worlds.select(selected);browser.launch_selected(false)
		if not check(await wait_for(game_ready,120),"first post-generation save reopens normally"):await finish();return
		game=current_scene;game.background_fps=60;game.app_focused=true;game.set_physics_process(false);game._clear_motion();game.zombies.update(0,game.player.global_position,false)
		store=game.quests.store;locations=store.get_locations()
		check(store.capture_storage_snapshot()==expected.quests,"first post-generation reservation restores exactly")
		check(game.persistence.location_baselines.capture_storage_snapshot()==expected.baselines,"published generation identity survives first normal save and reopen")
		if not check(store.abandon(store.snapshot().revision).ok,"owned first-save fixture clears its test reservation"):await finish();return
	if restoring:
		if expected.has("baselines"):check(game.persistence.location_baselines.capture_storage_snapshot()==expected.baselines,"fresh process preserves generation baseline identity")
		check(store.capture_storage_snapshot()==expected.quests,"fresh process restores exact generated ownership and accepted contract")
		check(store.snapshot().phase==1 and store.snapshot().key==expected.key,"travel reservation persists without inventing reset or kill progress")
		check(game.player_hud.inventory.capture_storage_snapshot()==expected.inventory and game.player_hud.progression.capture_storage_snapshot()==expected.progression,"metadata and reservation add no items or XP")
		check(game.storage.store.capture_storage_snapshot()==expected.storage,"quest metadata does not refill existing containers")
	else:
		if exercising and store.snapshot().phase!=0:
			if not check(store.abandon(store.snapshot().revision).ok,"owned fixture abandons only its previous reservation"):await finish();return
		var types:Array=[];var owned_residents:Dictionary={};var owned_chests:Dictionary={}
		for entry:Dictionary in locations:
			types.append(entry.layout)
			for key in entry.residents:owned_residents[key]=entry.key
			for identity in entry.containers:owned_chests[identity]=entry.key
		check(types.count("survey_mine")==1 and types.count("split_rock_cave")==1 and types.count("coal_mine")==1 and types.count("watchtower_w1")==2,"all underground layouts and both generated watchtowers publish location identities")
		var population:RefCounted=game.zombies.population.store;var found:=0
		for identity in range(1,population.statistics().slots+1):
			var resident:Dictionary=population.resident(identity)
			if owned_residents.has(resident.anchor):found+=1
		check(found==owned_residents.size() and found==20,"ownership refers to all twenty actual generated sleepers, not synthetic copies")
		var original_position:Vector3=game.player.global_position
		for entry:Dictionary in locations:
			if not await stream_to(entry.marker+Vector3.UP*2):await finish();return
			var chests_ready:bool=await wait_for(func():
				for identity in entry.containers:
					if game.storage.collection.get_instance(identity).size()!=12:return false
				return true,30)
			for identity in entry.containers:
				chests_ready=chests_ready and game.storage.store.has_contents(identity)
			check(chests_ready,"resident location owns actual stocked chest placements: "+entry.layout)
		if not await stream_to(original_position):await finish();return
		check(owned_chests.size()==12,"all twelve owned chests were checked through normal region streaming")
		var registry:PackedByteArray=store.capture_storage_snapshot()
		check(registry.size()<4096 and store.validate_snapshot(registry),"generated ownership stays compact without serializing the whole world")
		check(not locations.is_empty() and store.accept(locations[0].key,store.snapshot().revision).ok,"native travel reservation uses a real generated location")
		remember(store)
		print("QUEST_WORLD_OWNERSHIP bytes=",registry.size()," sites=",locations.size()," residents=",owned_residents.size()," chests=",owned_chests.size())
	game.terrain.changed_since_save=true
	check(await leave(),"normal save and return publishes quest state with the world")
	await finish()

func verify_baseline_roundtrip()->void:
	var manifest:PackedByteArray=game.persistence.location_baselines.capture_storage_snapshot()
	var quests:PackedByteArray=game.quests.store.capture_storage_snapshot()
	var count:int=game.persistence.location_baselines.state().locations
	check(manifest.size()==80+count*80,"ordinary generated world has its bounded identity and original references")
	var expected_path:=folder.path_join("baseline_expected.bin")
	if "--baseline-reopen" in OS.get_cmdline_user_args():
		check(FileAccess.get_file_as_bytes(expected_path)==manifest,"fresh process restores the exact generated world identity")
	else:FileAccess.open(expected_path,FileAccess.WRITE).store_buffer(manifest)
	game.terrain.changed_since_save=true
	if not check(await leave(),"normal save and return publishes baseline reference section"):return
	var browser:=current_scene;var selected:=-1
	for index in browser.worlds.item_count:
		if browser.worlds.get_item_metadata(index)==expected.slot:selected=index;break
	if not check(selected>=0,"generated world remains in ordinary selector"):return
	browser.worlds.select(selected);browser.launch_selected(false)
	if not check(await wait_for(game_ready,120),"normal selector reopens generated world with baseline metadata"):return
	game=current_scene;game.background_fps=60;game.app_focused=true;game.set_physics_process(false);game._clear_motion();game.zombies.update(0,game.player.global_position,false)
	check(game.persistence.location_baselines.capture_storage_snapshot()==manifest,"normal save/reopen keeps exact baseline identity")
	check(game.quests.store.capture_storage_snapshot()==quests,"baseline persistence does not bypass introduction or start a quest")
	check(await leave(),"baseline check closes through normal save path")

func verify_reset_plan()->void:
	var location:Dictionary=game.quests.store.get_locations()[0]
	var original_position:Vector3=game.player.global_position
	game.teleport(location.bounds.get_center(),location.bounds.get_center().y+2)
	if not check(await wait_for(game_ready,120),"normal destination loading prepares the real reset location"):return
	game.terrain.diagnostics_pause_streaming=true
	game.ecosystem.set_process(false);game.ground_cover.set_process(false)
	var settled:bool=await wait_for(func()->bool:return game.terrain.backend.diagnostic_queue_snapshot().queued.is_empty() and game.lakes.statistics().pending_regions==0 and not game.lakes._busy and game.lakes._builder==null and game.model_paging.last_state.get("jobs",0)==0 and game.model_paging.operation=="",45)
	check(settled,"location jobs settle before cold reset planning")
	var plan=load("res://addons/world_runtime/location_reset_plan.gd").new()
	var started:=Time.get_ticks_usec()
	var result:Dictionary=await plan.load_and_prepare(game,location)
	print("GENERATED_RESET_PLAN ",JSON.stringify({"layout":location.layout,"bounds":str(location.bounds),"ok":result.ok,"reason":result.get("reason",""),"elapsed_us":Time.get_ticks_usec()-started,"bytes":result.get("bytes",0),"operations":plan.operations.size()}))
	check(result.ok,"actual generated original and resident owners produce a complete scoped reset plan")
	if result.ok:
		var batch:RefCounted=plan.create_batch()
		check(batch.status().phase=="prepared","real-world plan reaches preflight without recapturing or applying owners")
		batch.cancel();batch.advance()
		check(batch.status().phase=="rolled_back" and batch.status().applied==0,"read-only world check cancels without applying any reset")
	game.terrain.diagnostics_pause_streaming=false
	game.ecosystem.set_process(true);game.ground_cover.set_process(true)
	game.teleport(original_position,original_position.y)
	check(await wait_for(game_ready,120),"read-only planner check restores the original player destination")

func verify_originals()->void:
	var capture=load("res://addons/world_runtime/location_capture.gd")
	var locations:Array=game.quests.store.get_locations()
	var originals:RefCounted=game.persistence.location_baselines
	check(originals.state().locations==locations.size() and locations.size()==5,"ordinary default recipe publishes all five original locations")
	var containers:PackedByteArray=game.storage.store.capture_storage_snapshot()
	var definitions:PackedByteArray=game.quests.store.capture_storage_snapshot()
	var collections:Dictionary=game.structures.model_collections()
	for location:Dictionary in locations:
		var worker:=Thread.new()
		worker.start(originals.load_baseline.bind(location.key,capture.definition(location)))
		while worker.is_alive():await process_frame
		var original:Dictionary=worker.wait_to_finish()
		if not check(original.ok,"published "+location.layout+" resolves original from its own sidecar"):continue
		var decoded:Dictionary={};var complete:=true
		for kind:String in capture.OWNERS:
			decoded[kind]=capture.unpack(original.sections.get(kind,PackedByteArray()),kind,location.bounds)
			complete=complete and not decoded[kind].is_empty()
		if not check(complete,"all twelve "+location.layout+" owners have typed non-placeholder envelopes"):continue
		for row:Array in [["terrain",game.terrain.backend.native,"field"],["cubes",game.terrain.backend.native,"cube"],["blocks",game.structures.blocks,"cell"],["water",game.lakes.water,"water"],["containers",game.storage.store,"container"],["residents",game.zombies.population.store,"resident"],["corpses",game.corpse_loot.store,"corpse"]]:
			var valid:bool=not decoded[row[0]].records.is_empty()
			for bytes:PackedByteArray in decoded[row[0]].records:valid=valid and row[1].call("validate_"+row[2]+"_patch",bytes)
			check(valid,location.layout+" native "+row[0]+" payloads validate")
		var model_ids:Dictionary={};var models_valid:bool=decoded.models.records.size()==collections.size()
		for record:Array in decoded.models.records:
			models_valid=models_valid and collections.has(record[0]) and collections[record[0]].validate_placement_patch(record[1])
			model_ids[record[0]]=record[2]
		check(models_valid,location.layout+" originals include every model namespace, including empty scopes")
		check(model_ids.get("storage/wooden_chest/v1",PackedInt64Array())==location.containers,location.layout+" container identities match geometric ownership")
		var valid_doors:=true
		for record:Array in decoded.doors.records:valid_doors=valid_doors and game.doors.types.has(record[0]) and (record[1].is_empty() if record[2].is_empty() else game.doors.types[record[0]].state.validate_door_patch(record[2]))
		check(valid_doors,location.layout+" hinge originals retain namespaced ownership")
		check(game.ground_cover.removed.validate_ground_patch(decoded.ground.records[1]),location.layout+" native exact-root ground original validates")
		check(decoded.trees.records[0].is_empty() if decoded.trees.records[1].is_empty() else game.ecosystem.harvest_state.validate_harvest_patch(decoded.trees.records[1]),location.layout+" explicit natural tree original validates")
		check(decoded.damage.records[0]=="pristine_generation" and game.world_attack.durability.validate_snapshot(decoded.damage.records[1]) and decoded.damage.records[1].decode_u32(4)==0,location.layout+" original damage explicitly records validated pristine generation")
	check(game.storage.store.capture_storage_snapshot()==containers and game.quests.store.capture_storage_snapshot()==definitions,"loading originals cannot refill containers or progress quests")

func remember(store:RefCounted)->void:
	expected.key=store.snapshot().key
	expected.baselines=game.persistence.location_baselines.capture_storage_snapshot()
	expected.quests=store.capture_storage_snapshot();expected.inventory=game.player_hud.inventory.capture_storage_snapshot();expected.progression=game.player_hud.progression.capture_storage_snapshot();expected.storage=game.storage.store.capture_storage_snapshot()
	FileAccess.open(folder.path_join("expected.bin"),FileAccess.WRITE).store_var(expected)

func stream_to(point:Vector3)->bool:
	game.teleport(point)
	if not check(await wait_for(game_ready,100),"normal streaming reaches quest location"):return false
	game.set_physics_process(false);game.app_focused=true;game._clear_motion();game.fly=false
	game.zombies.update(0,game.player.global_position,false)
	return true

func save_diagnostic()->void:
	if not is_instance_valid(game):return
	var pager:Node=game.model_paging
	print("QUEST_SAVE_DIAGNOSTIC ",JSON.stringify({"manual":game.terrain._manual_save_requested,"pending_edit":game.terrain.pending_edit,"closing":game.terrain.closing,"stopping":game.terrain.stopping,"world_ready":game.terrain.world_ready,"error":game.terrain.latest_error,"message":game.session_menu.message.text,"leaving":game.session_menu.leaving_world,"shutdown":game.shutdown_requested,"pager_operation":pager.operation,"pager_waiting":pager.waiting_save,"pager":pager.last_state,"queue":game.terrain.backend.diagnostic_queue_snapshot()}))

func leave()->bool:
	var began:=Time.get_ticks_usec()
	save_diagnostic()
	game.terrain.save_completed.connect(func(success:bool):print("QUEST_SAVE_PROFILE ",JSON.stringify({"success":success,"elapsed_us":Time.get_ticks_usec()-began,"profile":game.terrain.backend.save_profile(),"capture":game.persistence.last_capture})),CONNECT_ONE_SHOT)
	current_scene.session_menu.leave_to_browser()
	var deadline:=Time.get_ticks_msec()+40000
	var next_report:=Time.get_ticks_msec()+5000
	while not browser_catalog_ready() and Time.get_ticks_msec()<deadline:
		await process_frame
		if Time.get_ticks_msec()>=next_report:
			save_diagnostic();next_report=Time.get_ticks_msec()+5000
	if not browser_catalog_ready():save_diagnostic()
	return browser_catalog_ready()

func finish()->void:
	check(Input.mouse_mode!=Input.MOUSE_MODE_CAPTURED and preload("res://addons/world_runtime/mouse_ownership.gd").captures==0,"quest checks never capture or reposition the desktop pointer")
	if game_ready():current_scene.shutdown_requested=true;await current_scene.terrain.shutdown_after_edits()
	if is_instance_valid(current_scene):current_scene.free()
	print("QUESTS_WORLD checks=",checks," failures=",failures);quit(1 if failures else 0)
