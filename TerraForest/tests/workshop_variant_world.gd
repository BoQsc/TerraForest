# SPDX-License-Identifier: 0BSD
extends SceneTree
const Backend=preload("res://tests/fixtures/workshop_backend.gd")
var game:Node3D
var workspace:Control
var session:RefCounted
var fixture:String
var output:String
var phase:="produce"
var checks:=0
var failures:=0
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures+=1
	print("PASS " if ok else "FAIL ",label)
func _initialize()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--fixture="):fixture=arg.trim_prefix("--fixture=")
		if arg.begins_with("--phase="):phase=arg.trim_prefix("--phase=")
		if arg.begins_with("--output="):output=arg.trim_prefix("--output=")
	if output.is_empty():output=fixture
	run.call_deferred()
func ready()->bool:
	var until:=Time.get_ticks_msec()+120000
	while Time.get_ticks_msec()<until:
		if game.startup_complete and not game.loading_active and game.terrain.world_ready and not game.terrain.pending_edit:return true
		await process_frame
	return false
func workshop()->bool:
	game.session_menu.set_open(true);game.session_menu.show_page("Authoring");await process_frame
	if game.authoring_panel==null or game.authoring_panel.tools.is_empty():return false
	workspace=game.authoring_panel.tools.values()[0].control;session=workspace.session;return true
func capture(label:String)->void:
	await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image();image.resize(1280,720,Image.INTERPOLATE_LANCZOS)
	FileAccess.open(output.path_join(label+".webp"),FileAccess.WRITE).store_buffer(image.save_webp_to_buffer(true,.7))
func frames(count:int)->Dictionary:
	var values:Array[int]=[];var previous:=Time.get_ticks_usec()
	for frame in count:
		await process_frame
		var now:=Time.get_ticks_usec();values.append(now-previous);previous=now
	values.sort();return {"p95_us":values[int(values.size()*.95)],"max_us":values.back(),"samples":values.size()}
func idle_cost()->void:
	session.keep_draft(1);game.session_menu.show_page("Session");await frames(90)
	var closed:Dictionary=await frames(120)
	game.session_menu.show_page("Authoring");await frames(90)
	var opened:Dictionary=await frames(120)
	check(opened.p95_us-closed.p95_us<=2000 and opened.max_us<=50000,"full composed-workshop idle retains frozen added-p95 <=2 ms and steady-frame <=50 ms")
	FileAccess.open(output.path_join("workflow_cost.json"),FileAccess.WRITE).store_string(JSON.stringify({"closed_menu":closed,"open_workshop":opened,"models":session.capture_asset().get_model_attachments().size(),"scope":"Same paused-world menu, normal client processing and complete restored scene; viewport one-shot/disabled. No multiplayer or maximum-document claim."},"  "))
func pick(identity:String)->bool:
	for index in workspace.source_picker.item_count:
		if workspace.source_picker.get_item_metadata(index)==identity:workspace.source_picker.select(index);return true
	return false
func amounts()->Dictionary:
	var result:Dictionary={}
	for slot:Dictionary in game.player_hud.inventory.snapshot().slots:result[slot.item]=result.get(slot.item,0)+slot.count
	return result
func verify_cost(before:Dictionary,costs:PackedInt64Array)->bool:
	var expected:=before.duplicate()
	for at in range(0,costs.size(),2):expected[costs[at]]=expected.get(costs[at],0)-costs[at+1]
	var after:=amounts()
	for item:int in expected:
		if item!=0 and after.get(item,0)!=expected[item]:return false
	return true
func digest(bytes:PackedByteArray)->String:
	var context:=HashingContext.new();context.start(HashingContext.HASH_SHA256)
	if not bytes.is_empty():context.update(bytes)
	return context.finish().hex_encode()
func resident(bounds:AABB,expected:Dictionary={})->bool:
	var until:=Time.get_ticks_msec()+15000
	while Time.get_ticks_msec()<until:
		if phase!="consume":game.structures.step_region_paging(bounds.get_center());game.structures.step_model_paging(bounds.get_center())
		var origin:=Vector3i(bounds.position.floor());var size:=Vector3i(bounds.end.ceil())-origin
		if game.structures.blocks.capture_prefab(origin,size)!=null:
			var available:=true
			if phase=="consume":
				for key:String in expected.get("instances",{}):
					var collection:Node3D=game.structures.model_collections()[key]
					for id:int in expected.instances[key]:available=available and not collection.is_instance_paged_out(id) and collection.get_instance(id).size()==12
			else:
				for collection:Node3D in game.structures.model_collections().values():available=available and collection.placement_neighborhood_ready(bounds.get_center(),bounds.size.length())
			if available:return true
		await process_frame
	print("RESIDENCY_TIMEOUT bounds=",bounds," blocks=",game.structures.blocks.region_stats()," pager=",game.structures.region_paging_stats()," coordinator=",game.model_paging.operation," waiting_save=",game.model_paging.waiting_save," models=",game.model_paging.last_state)
	return false
func bounded(asset:Resource,target:Vector3i,rotation:int)->Dictionary:
	var bounds:AABB=asset.placement_bounds(target,rotation).grow(.05)
	var origin:=Vector3i(bounds.position.floor());var size:=Vector3i(bounds.end.ceil())-origin
	var captured:Resource=game.structures.blocks.capture_prefab(origin,size)
	if captured==null:return {}
	var instances:Dictionary={};var keys:Dictionary={}
	for item:Dictionary in asset.get_model_attachments():keys[item.model]=true
	for key:String in keys:
		var collection:Node3D=game.structures.model_collections()[key];var values:Dictionary={}
		for id:int in collection.get_ids():
			var pose:PackedFloat32Array=collection.get_instance(id)
			if bounds.has_point(Vector3(pose[3],pose[7],pose[11])):values[id]=pose
		instances[key]=values
	return {"records":captured.get_records(),"instances":instances}
func run()->void:
	if fixture.is_empty():quit(2);return
	ProjectSettings.set_setting("terraforest/offscreen_session",true)
	preload("res://addons/world_runtime/session_options.gd").set_arguments(PackedStringArray(["--world-slot=Island_1703_b743c970","--gameplay-construction","--ground-cover","--actors"]),true)
	game=load("res://demo/world.tscn").instantiate();game._recorded_world_visit=true
	var backend:=Backend.new();backend.fixture=fixture.path_join("Island_1703_b743c970.trw");backend.cache=fixture.path_join("cache")
	game.terrain.backend=backend;game.prefab_library.directory=fixture.path_join("library");root.add_child(game)
	check(await ready(),"existing-world owned fixture loads through ordinary host")
	if failures:await close();return
	game.player_view.entry.finish();game.fly=true;game.app_focused=true;game.set_process(phase=="consume");game.set_physics_process(false);Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	print("WORLD_FIXTURE_ENTRY player=",game.player.global_position," camera=",game.camera.global_position)
	if phase=="consume":
		# Visit the saved builds through the normal client's focus/paging owner.
		game.player.global_position=Vector3(1140,115,1408);game.camera.global_position=game.player.global_position+Vector3.UP*1.65;game.camera.look_at(Vector3(1140,98,1408))
	for frame in 30:await process_frame
	check(await workshop(),"normal ESC Authoring page opens the installed workshop")
	if failures:await close();return
	if phase=="diagnose":
		for asset:Resource in game.prefab_library.assets:
			game.place_authoring_variant(asset);game.structure_rotation=0
			var cost:Dictionary=game.construction_inventory._prefab_costs(asset,preload("res://addons/structures/construction_catalog.gd").recipes(game.structures.object_definitions))
			print("PLACEMENT_DIAG asset=",asset.resource_name," costs=",cost," inventory=",amounts()," stats=",game.structures.blocks.region_stats())
			game._begin_direct_prefab(asset,Vector3i(1100,115,1408))
			print("BEGIN_DIAG ",game.construction_inventory.reason)
			for step in 100:
				if game._foundation_placement.is_empty():break
				game._advance_frontage_placement()
			print("ADVANCE_DIAG ",game.construction_inventory.reason)
			game.construction_inventory.cancel_prefab();game._foundation_placement={}
		await close();return
	if phase=="consume":
		var expected:Dictionary=bytes_to_var(FileAccess.get_file_as_bytes(fixture.path_join("expected.bin")))
		var restored:=true
		for placement:Dictionary in expected.placed:
			var asset:Resource
			for candidate:Resource in game.prefab_library.assets:
				if candidate.get_meta("tf_variant_id","")==placement.asset:asset=candidate;break
			if asset==null:restored=false;continue
			var loaded:bool=await resident(asset.placement_bounds(placement.target,placement.rotation).grow(.1),placement.native)
			var exact:bool=loaded and bounded(asset,placement.target,placement.rotation)==placement.native
			check(exact,"fresh bounded placement matches native records/IDs at "+str(placement.target)+" rotation "+str(placement.rotation))
			restored=restored and exact
			if not loaded:break
		check(restored,"fresh process restores exact bounded placed blocks and native model IDs/transforms")
		check(session.capture_state()==expected.draft,"fresh process restores complete authoring draft from normal world save")
		check(game.prefab_library.assets.size()==3,"fresh ordinary catalog restores three personal variants")
		for asset:Resource in game.prefab_library.assets:
			check(expected.variants.has(asset.get_meta("tf_variant_id","")) and asset.get_records()==expected.variants[asset.get_meta("tf_variant_id")].records and asset.get_model_attachments()==expected.variants[asset.get_meta("tf_variant_id")].models,"variant identity and complete content survive process restart")
		check(session.edit(1,Vector3(-11,1,0),1).ok,"restored complete scene remains editable")
		session.undo(1);session.keep_draft(1)
		await lifecycle(expected.draft)
		await idle_cost()
		await capture("reopened_workshop")
		await close();return
	var inventory:RefCounted=game.player_hud.inventory
	for index in 32:
		var slot:Dictionary=inventory.snapshot().slots[index]
		if slot.count>0:inventory.consume(index,slot.count,inventory.snapshot().revision)
	check(inventory.grant(4,1,inventory.snapshot().revision).ok,"owned fixture equips an ordinary assembly tool")
	for material in range(101,105):check(inventory.grant(material,4000,inventory.snapshot().revision).ok,"owned fixture funds normal construction material "+str(material))
	for resource in [201,204,225,226,227]:check(inventory.grant(resource,300,inventory.snapshot().revision).ok,"owned fixture funds ordinary furnished recipe resource "+str(resource))
	game.player_hud.refresh()
	var sources:Array[String]=["builtin.brick_cottage","","builtin.mine_entrance"]
	for entry:Dictionary in session.sources.sources():
		if entry.asset.resource_name=="Furnished cottage with storage" and entry.asset.get_model_attachments().size()==23:sources[1]=entry.id
	var expected_variants:Dictionary={};var placed:Array=[]
	for index in 3:
		check(not sources[index].is_empty() and pick(sources[index]),"ordinary picker exposes required complete source "+str(index))
		workspace.open_selected();await process_frame
		var original:Resource=session.capture_asset();var records:PackedInt32Array=original.get_records();var models:Array=original.get_model_attachments()
		check(session.edit(1,Vector3(-10,1,0),1).ok and session.undo(1).ok and session.redo(1).ok,"live block edit/undo/redo on required source "+str(index))
		if not models.is_empty():
			workspace.parts.select(0);workspace.select_models();workspace.offset_fields[0].value=1;workspace.transform_parts(false,false)
			check(session.undo(1).ok,"model move remains reversible before publishing a physically admissible source "+str(index))
		workspace.variant_name.text="M02 edited "+str(index)
		check(workspace.save_variant(),"ordinary Save variant publishes complete edited source "+str(index))
		var asset:Resource=workspace.last_saved
		if asset==null:continue
		check(original.get_records()==records and original.get_model_attachments()==models,"editing/publication leaves detached original unchanged "+str(index))
		expected_variants[asset.get_meta("tf_variant_id")]={"records":asset.get_records(),"models":asset.get_model_attachments()}
		await capture("edited_"+str(index))
		if index==1:
			var existing_recipe:Dictionary=game.construction_inventory._prefab_costs(original,preload("res://addons/structures/construction_catalog.gd").recipes(game.structures.object_definitions))
			var admission:Dictionary=inventory.can_afford(existing_recipe.costs,inventory.snapshot().revision)
			print("KNOWN_M02_B02 original_decorated_cost_values=",existing_recipe.costs.size()," refusal=",admission)
			check(existing_recipe.costs.size()>64 and not admission.ok and admission.reason=="invalid_costs","pre-existing decorated paid recipe exceeds unchanged inventory cost-row cap; failure recorded without repair")
		if game.session_menu.developer!=(index==1):game.session_menu.toggle_developer()
		workspace.place_variant();await process_frame
		check(not game.session_menu.opened and game.structure_mode and not game.model_tool.active and game.session_menu.developer==(index==1) and game.construction_inventory.gameplay==(index!=1) and game.structure_prefabs[game.structure_prefab_index]==asset,"Place saved variant preserves normal selected gameplay/free-build mode "+str(index))
		for rotation in 4:
			game.structure_rotation=rotation
			var target:=Vector3i(1100+rotation*28,95,1380+index*28)
			check(await resident(asset.placement_bounds(target,rotation).grow(.1)),"ordinary paging admits the complete destination "+str(index)+"/"+str(rotation))
			var before:Dictionary=amounts();var recipe:Dictionary=game.construction_inventory._prefab_costs(asset,preload("res://addons/structures/construction_catalog.gd").recipes(game.structures.object_definitions))
			check(game._prefab_allowed(asset,target),"ordinary prefab admission accepts clear explicit player build "+str(index)+"/"+str(rotation))
			var accepted:=false
			var cells_before:int=game.structures.blocks.stats().cells
			if asset.get_model_attachments().is_empty():accepted=game._place_combined_prefab(asset,target,rotation)
			else:
				game._begin_direct_prefab(asset,target)
				for step in 100:
					if game._foundation_placement.is_empty():break
					game._advance_frontage_placement()
				accepted=game._foundation_placement.is_empty() and game.structures.blocks.stats().cells==cells_before+asset.get_cell_count()
			if not accepted:print("PLACEMENT_REFUSED ",game.construction_inventory.reason)
			var actual:=bounded(asset,target,rotation)
			check(accepted and not actual.is_empty() and verify_cost(before,recipe.costs),"ordinary native placement debits exact combined recipe "+str(index)+"/"+str(rotation))
			placed.append({"asset":asset.get_meta("tf_variant_id"),"target":target,"rotation":rotation,"native":actual})
			var retained:=actual;before=amounts()
			check(not game._place_combined_prefab(asset,target,rotation) and bounded(asset,target,rotation)==retained and amounts()==before,"overlap rejection preserves bounded stores and paid inventory "+str(index)+"/"+str(rotation))
		check(await workshop(),"normal menu reopens after placement "+str(index))
	check(placed.size()==12,"all three complete variants exercise four ordinary rotations")
	game.prefab_library.select_corner(true,Vector3i(1088,94,1400));game.prefab_library.select_corner(false,Vector3i(1115,112,1428))
	var selected:Dictionary=session.open_selection(1,true);print("SELECTION_RESULT ",selected)
	check(selected.ok and session.source_identity().document_to_source.origin==Vector3(1088,94,1400) and session.capture_asset().get_cell_count()>0 and not session.capture_asset().get_model_attachments().is_empty(),"fully resident world selection reopens as detached scene with explicit original pivot")
	var draft:PackedByteArray=session.capture_state();session.keep_draft(1)
	var expected:={"draft":draft,"variants":expected_variants,"placed":placed}
	FileAccess.open(fixture.path_join("expected.bin"),FileAccess.WRITE).store_buffer(var_to_bytes(expected))
	await capture("world_selection")
	game.session_menu.set_open(false)
	game.camera.global_position=Vector3(1140,128,1340);game.camera.look_at(Vector3(1140,98,1410));await capture("placed_variants")
	var saved:bool=await game.terrain.shutdown_after_edits()
	if not saved:print("SAVE_FAILURE_PROFILE ",backend.save_profile()," ARCHIVE ",backend.snapshot_codec.publication_profile())
	check(saved,"ordinary compound save/shutdown publishes placed objects, variants and draft")
	game.shutdown_requested=true;game.free();game=null;await process_frame;await process_frame
	print("WORKSHOP_VARIANT_WORLD checks=",checks," failures=",failures);quit(int(failures>0))
func lifecycle(draft:PackedByteArray)->void:
	var packages:RefCounted=game.package_context.packages
	var state:PackedByteArray=session.capture_state()
	check(packages.disable("example.scene_workshop").ok,"live workshop removal uses ordinary package lifecycle")
	await process_frame;await process_frame
	check(game.authoring_panel.tools.is_empty(),"removed workshop retires its complete UI/viewport")
	check(packages.activate("example.scene_workshop").ok,"workshop can reactivate without definition changes")
	await process_frame;check(await workshop(),"reactivated workshop view is discovered automatically")
	check(session.capture_state()==state and state==draft and session.edit(1,Vector3(-12,1,0),1).ok,"removed/reinstalled complete draft is exact and editable")
	session.undo(1);session.keep_draft(1)
	var catalog:Array=game.model_tool.catalog.duplicate();game.model_tool.catalog.clear();session.sources.invalidate_catalog();state=session.capture_state()
	check(not session.edit(1,Vector3(-13,1,0),1).ok and session.capture_state()==state,"missing attachment definitions refuse edits while preserving canonical saved bytes")
	game.model_tool.catalog.assign(catalog);session.sources.invalidate_catalog()
	check(session.edit(1,Vector3(-13,1,0),1).ok and session.undo(1).ok,"restored content definitions make retained scene editable again")
	session.keep_draft(1)
func close()->void:
	if game!=null:
		game.shutdown_requested=true;await game.terrain.shutdown_after_edits();game.free();game=null;await process_frame;await process_frame
	print("WORKSHOP_VARIANT_WORLD checks=",checks," failures=",failures);quit(int(failures>0))
