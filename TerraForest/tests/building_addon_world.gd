# SPDX-License-Identifier: 0BSD
extends "res://tests/workshop_variant_world.gd"
## The existing owned saved-world fixture and real menus/placement/save pipeline.
## Definitions come from the actual runtime export, never a hidden fixture source.
var artifact:=""
var source_library:=""
var repeat_placements:=false
func completed(manager:Node,request:Dictionary)->Dictionary:return await manager.finished if request.ok else request
func bounded_box(bounds:AABB,keys:Array)->Dictionary:
	var origin:=Vector3i(bounds.position.floor());var size:=Vector3i(bounds.end.ceil())-origin
	var asset:Resource=game.structures.blocks.capture_prefab(origin,size)
	if asset==null:return {}
	var instances:Dictionary={}
	for key:String in keys:
		var collection:Node3D=game.structures.model(key)
		if collection==null:return {}
		var values:Dictionary={}
		for identity:int in collection.get_ids():
			var pose:PackedFloat32Array=collection.get_instance(identity)
			if pose.size()==12 and bounds.has_point(Vector3(pose[3],pose[7],pose[11])):values[identity]=pose
		instances[key]=values
	return {"records":asset.get_records(),"instances":instances}
func area_ready(bounds:AABB)->bool:
	var until:=Time.get_ticks_msec()+15000
	game.structures.set_model_focus(bounds.get_center())
	while Time.get_ticks_msec()<until:
		game.structures.step_region_paging(bounds.get_center());game.structures.step_model_paging(bounds.get_center())
		var origin:=Vector3i(bounds.position.floor());var size:=Vector3i(bounds.end.ceil())-origin
		if game.structures.blocks.capture_prefab(origin,size)!=null:return true
		await process_frame
	return false
func installed()->bool:
	check(game.offer_building_addon(artifact).ok,"normal export handoff opens Addons and selects the generated ZIP")
	var panel:Control=game.session_menu.pages["Addons"].get_child(0)
	var until:=Time.get_ticks_msec()+5000
	while panel._hash_task>=0 and Time.get_ticks_msec()<until:await process_frame
	check(panel._hash.text==FileAccess.get_sha256(artifact),"ordinary Addons local-file selection computes the exact archive digest")
	panel._trust.button_pressed=true
	var result:Dictionary=await completed(game.package_context.downloads,panel.install_selected())
	if not result.ok:print("BUILDING_INSTALL_REFUSAL ",result)
	check(result.ok and result.get("active",false),"ordinary Addons install activates the runtime-generated building pack")
	return result.ok and result.get("active",false)
func same_placements(expected:Dictionary)->bool:
	var exact:=true
	if expected.has("previous"):exact=await same_placements(expected.previous)
	for row:Dictionary in expected.placed:
		var ready_area:bool=await area_ready(row.bounds)
		# Native region paging may need several frames before model IDs publish.
		var until:=Time.get_ticks_msec()+15000
		var matches:=false
		while ready_area and Time.get_ticks_msec()<until:
			matches=bounded_box(row.bounds,row.native.instances.keys())==row.native
			if matches:break
			await process_frame
		check(matches,"saved bounded blocks and stable model IDs/transforms survive: "+str(row.target)+" / "+str(row.rotation))
		exact=exact and matches
	return exact
func verify_paid(expected:Dictionary)->void:
	var totals:Dictionary={4:1,102:4000}
	var definitions:Dictionary={}
	for entry:Dictionary in game.package_context.packages.entries("prefab.source"):
		definitions[entry.value.get_meta("tf_variant_id")]=entry.value
	for index in expected.placed.size():
		var row:Dictionary=expected.placed[index]
		var asset:Resource=definitions[expected.identities[index/4]]
		var origin:=Vector3i(row.bounds.position.floor())
		var offset:Vector3i=row.target-origin
		var composed:Resource=ClassDB.instantiate("NativeBlockPrefab")
		var exact:bool=composed.compose([asset],PackedInt32Array([0,offset.x,offset.y,offset.z,row.rotation]))
		exact=exact and composed.get_records()==row.native.records
		var poses:Dictionary={}
		for item:Dictionary in composed.get_model_attachments():
			var pose:Transform3D=item.transform;pose.origin+=Vector3(origin)
			if not poses.has(item.model):poses[item.model]=[]
			poses[item.model].append(PackedFloat32Array([pose.basis.x.x,pose.basis.y.x,pose.basis.z.x,pose.origin.x,pose.basis.x.y,pose.basis.y.y,pose.basis.z.y,pose.origin.y,pose.basis.x.z,pose.basis.y.z,pose.basis.z.z,pose.origin.z]))
		for key:String in row.native.instances:
			var wanted:Array=poses.get(key,[]).duplicate()
			for pose:PackedFloat32Array in row.native.instances[key].values():
				var at:int=wanted.find(pose)
				if at<0:exact=false
				else:wanted.remove_at(at)
			exact=exact and wanted.is_empty();poses.erase(key)
		exact=exact and poses.is_empty()
		check(exact,"saved paid placement equals its entire rotated definition: "+str(index))
		var recipe:Dictionary=game.construction_inventory._prefab_costs(asset,game._building_recipes())
		for at in range(0,recipe.costs.size(),2):totals[recipe.costs[at]]=totals.get(recipe.costs[at],0)-recipe.costs[at+1]
	var actual:Dictionary=amounts();actual.erase(0)
	check(actual==totals,"fresh saved inventory proves exact aggregate debit for all twelve paid placements")
func remove_cycles(expected:Dictionary,expected_path:String)->void:
	for cycle in 3:
		var manager:Node=game.package_context.downloads
		var disabled:Dictionary=await completed(manager,manager.disable("example.shelters"))
		check(disabled.ok and game._package_prefabs.is_empty() and game.package_context.packages.is_active("example.building_props"),"live disable withdraws only building choices: cycle "+str(cycle))
		var removed:Dictionary=await completed(manager,manager.remove("example.shelters"))
		check(removed.ok and session.capture_state()==expected.draft and await same_placements(expected),"managed removal preserves draft, native blocks and stable poses: cycle "+str(cycle))
		if cycle<2:check(await installed(),"same archive reinstalls without respawn: cycle "+str(cycle))
	FileAccess.open(expected_path,FileAccess.WRITE).store_buffer(var_to_bytes(expected))
	await capture("pack_absent")
func run()->void:
	for argument:String in OS.get_cmdline_user_args():
		if argument.begins_with("--building-artifact="):artifact=argument.trim_prefix("--building-artifact=")
		if argument.begins_with("--source-library="):source_library=argument.trim_prefix("--source-library=")
		if argument=="--repeat-placements":repeat_placements=true
	var expected_path:=fixture.path_join("m03_expected.bin")
	var artifact_pointer:=fixture.path_join("m03_artifact.json")
	var base:=ProjectSettings.globalize_path("res://.build/").replace("\\","/")
	if fixture.is_empty() or not fixture.replace("\\","/").begins_with(base) or fixture.contains("..") or not FileAccess.file_exists(fixture.path_join("ownership.json")):push_error("Existing owned world fixture required");quit(2);return
	if phase!="export":
		if not FileAccess.file_exists(artifact_pointer):push_error("Actual live-workshop export is required first");quit(2);return
		var pointer:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(artifact_pointer));artifact=pointer.archive
		check(FileAccess.get_sha256(artifact)==pointer.sha256,"same exact generated archive is retained for every process phase")
	ProjectSettings.set_setting("terraforest/offscreen_session",true)
	preload("res://addons/world_runtime/session_options.gd").set_arguments(PackedStringArray(["--world-slot=Island_1703_b743c970","--gameplay-construction","--ground-cover","--actors"]),true)
	game=load("res://demo/world.tscn").instantiate();game._recorded_world_visit=true
	var backend:=Backend.new();backend.fixture=fixture.path_join("Island_1703_b743c970.trw");backend.cache=fixture.path_join("cache");game.terrain.backend=backend
	game.prefab_library.directory=source_library if phase=="export" else fixture.path_join("m03_clean_consumer_library" if repeat_placements else "m03_consumer_library")
	game.package_install_root=fixture.path_join("m03_addons");game.package_staging_root=fixture.path_join("m03_staging")
	root.add_child(game);check(await ready(),"existing owned world loads with ordinary package, model and UI services")
	if failures:await close();return
	game.player_view.entry.finish();game.fly=true;game.app_focused=true;game.set_physics_process(false);game.set_process(false);Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	game.player.global_position=Vector3(1140,115,1520)
	check(await workshop(),"normal ESC Authoring page opens the shared workshop")
	if failures:await close();return
	if phase=="paid-controls":
		await paid_controls();await close();return
	if phase=="inspect":
		var expected:Dictionary=bytes_to_var(FileAccess.get_file_as_bytes(expected_path))
		check(await same_placements(expected),"rendered installed pack retains every paid placement after original-source controls")
		game.session_menu.set_open(false)
		game.camera.global_position=Vector3(1080,126,1465);game.camera.look_at(Vector3(1080,96,1525))
		for i in 12:await process_frame
		await capture("installed_paid_variants");await close();return
	if phase=="export":
		check(not source_library.is_empty() and source_library.replace("\\","/").begins_with(base) and game.prefab_library.assets.size()==3,"three actually authored saved variants load from their owned library without fixture injection")
		workspace.open_export();await process_frame
		for i in workspace._export_variants.item_count:workspace._export_variants.select(i,false)
		workspace._export_id.text="example.shelters";workspace._export_version.text="1.0.0";workspace._export_path.text=output.path_join("live_export");workspace._export_rights.button_pressed=true
		await capture("export_selection")
		workspace._export_dialog.confirmed.emit();workspace._export_dialog.hide()
		var until:=Time.get_ticks_msec()+10000
		while workspace._export_result.is_empty() and Time.get_ticks_msec()<until:await process_frame
		var result:Dictionary=workspace._export_result
		check(result.get("ok",false),"ordinary live Export addon dialog completes through its owned worker and UI polling")
		if result.get("ok",false):
			FileAccess.open(artifact_pointer,FileAccess.WRITE).store_string(JSON.stringify({"archive":result.archive,"sha256":result.sha256}))
		await capture("export_complete");await close();return
	if phase=="complete-paid":
		var expected:Dictionary=bytes_to_var(FileAccess.get_file_as_bytes(expected_path))
		check(await same_placements(expected),"retry preserves all recorded fixture data before placement")
		check(game._package_prefabs.size()==3 and game.prefab_library.assets.is_empty(),"retry uses installed definitions and an empty personal library")
		var row:Dictionary=expected.placed[7]
		var untouched:bool=row.native.records.is_empty()
		for instances:Dictionary in row.native.instances.values():untouched=untouched and instances.is_empty()
		check(untouched,"retry targets only the previously refused empty destination")
		if failures:await close();return
		var prior_path:=fixture.path_join("m03_refused.bin")
		check(not FileAccess.file_exists(prior_path),"retain exact refused-placement expectations before completing proof")
		if failures:await close();return
		FileAccess.open(prior_path,FileAccess.WRITE).store_buffer(FileAccess.get_file_as_bytes(expected_path))
		for entry:Dictionary in game.package_context.packages.entries("prefab.source"):
			var asset:Resource=entry.value
			if asset.get_meta("tf_variant_id")!=expected.identities[1]:continue
			check(await area_ready(row.bounds) and game.place_authoring_variant(asset).ok,"ordinary paid mode admits the original refused destination after fresh load")
			game.structure_rotation=row.rotation
			var before:Dictionary=amounts();var recipe:Dictionary=game.construction_inventory._prefab_costs(asset,game._building_recipes())
			game._begin_direct_prefab(asset,row.target)
			for step in 100:
				if game._foundation_placement.is_empty():break
				game._advance_frontage_placement()
			var actual:Dictionary=bounded_box(row.bounds,row.native.instances.keys())
			var accepted:bool=game._foundation_placement.is_empty() and actual.records.size()==asset.get_cell_count()*4 and verify_cost(before,recipe.costs)
			if not accepted:print("PAID_RETRY_REFUSAL ",game.construction_inventory.reason," notice=",game.foundation_check.status," cells=",actual.records.size()/4," inventory=",amounts())
			check(accepted,"fresh ordinary staged placement completes once with exact debit")
			if failures:await close();return
			row.native=actual;expected.placed[7]=row
		verify_paid(expected)
		check(await workshop() and session.capture_state()==expected.draft,"completing paid proof preserves the editable draft")
		await remove_cycles(expected,expected_path)
	elif phase=="place":
		var previous:Dictionary={}
		if repeat_placements:
			previous=bytes_to_var(FileAccess.get_file_as_bytes(expected_path))
			check(previous.get("placed",[]).size()==12 and not previous.has("previous"),"bounded repeat requires exactly one prior proof batch")
			if failures:await close();return
			check(await same_placements(previous),"prior paid proof buildings remain exact before repeat")
			var manager:Node=game.package_context.downloads
			var draft:PackedByteArray=session.capture_state()
			var removed:Dictionary=await completed(manager,manager.remove("example.shelters"))
			check(removed.ok and game._package_prefabs.is_empty() and session.capture_state()==draft,"ordinary removal prepares reused fixture without resetting its saved data")
			if failures:await close();return
			var previous_path:=fixture.path_join("m03_previous.bin")
			check(not FileAccess.file_exists(previous_path),"repeat preserves the original expectation bytes once")
			if failures:await close();return
			FileAccess.open(previous_path,FileAccess.WRITE).store_buffer(FileAccess.get_file_as_bytes(expected_path))
		check(await installed(),"the generated artifact is usable through ordinary Addons")
		if failures:await close();return
		check(game._package_prefabs.size()==3 and game.prefab_library.assets.is_empty(),"cold consumer has three live pack choices with the original library unavailable")
		var inventory:RefCounted=game.player_hud.inventory
		for index in 32:
			var slot:Dictionary=inventory.snapshot().slots[index]
			if slot.count>0:inventory.consume(index,slot.count,inventory.snapshot().revision)
		check(inventory.grant(4,1,inventory.snapshot().revision).ok and inventory.grant(102,4000,inventory.snapshot().revision).ok,"owned fixture funds an ordinary assembly tool and construction wood")
		game.player_hud.refresh()
		var placed:Array=[];var identities:PackedStringArray=[];var index:=0
		for entry:Dictionary in game.package_context.packages.entries("prefab.source"):
			var asset:Resource=entry.value;identities.append(asset.get_meta("tf_variant_id"))
			check(game.place_authoring_variant(asset).ok and game.construction_inventory.gameplay and not game.session_menu.developer,"active building choice enters ordinary paid placement")
			for turn in 4:
				game.structure_rotation=turn;var target:=Vector3i(1040+turn*24+(256 if repeat_placements else 0),95,1500+index*24);var bounds:AABB=asset.placement_bounds(target,turn).grow(.05)
				check(await area_ready(bounds),"ordinary paging admits the complete building destination")
				var before:Dictionary=amounts();var recipe:Dictionary=game.construction_inventory._prefab_costs(asset,game._building_recipes())
				var accepted:=false
				if asset.get_model_attachments().is_empty():accepted=game._place_combined_prefab(asset,target,turn)
				else:
					game._begin_direct_prefab(asset,target)
					for step in 100:
						if game._foundation_placement.is_empty():break
						game._advance_frontage_placement()
					accepted=game._foundation_placement.is_empty() and bounded_box(bounds,[]).records.size()==asset.get_cell_count()*4
				if not accepted:print("PAID_PLACEMENT_REFUSAL ",game.construction_inventory.reason," notice=",game.foundation_check.status)
				check(accepted and verify_cost(before,recipe.costs),"normal native placement pays exact aggregate: variant "+str(index)+" / rotation "+str(turn))
				var keys:Dictionary={}
				for item:Dictionary in asset.get_model_attachments():keys[item.model]=true
				var actual:Dictionary=bounded_box(bounds,keys.keys());placed.append({"target":target,"rotation":turn,"bounds":bounds,"native":actual})
				before=amounts();check(not game._place_combined_prefab(asset,target,turn) and amounts()==before and bounded_box(bounds,keys.keys())==actual,"overlap refusal preserves geometry and inventory")
			index+=1
		check(placed.size()==12,"all three installed variants place in all four paid rotations")
		check(await workshop(),"ordinary workshop reopens after placement")
		check(pick("variant."+identities[2]),"installed building is an ordinary authoring source")
		workspace.open_selected();session.keep_draft(1)
		var expected:Dictionary={"placed":placed,"identities":identities,"draft":session.capture_state()}
		if repeat_placements:expected.previous=previous
		verify_paid(expected)
		await remove_cycles(expected,expected_path)
	else:
		var expected:Dictionary=bytes_to_var(FileAccess.get_file_as_bytes(expected_path))
		check(game._package_prefabs.is_empty() and game.package_context.packages.entries("prefab.source").is_empty(),"fresh absent consumer has no hidden source definition fallback")
		check(session.capture_state()==expected.draft and await same_placements(expected),"fresh absent consumer restores exact editable draft and bounded world data")
		if phase=="reinstall":
			check(await installed(),"fresh process reinstalls the exact original generated archive")
			check(game._package_prefabs.size()==3 and game.prefab_library.assets.is_empty(),"fresh consumer uses only installed definitions with no personal-library fallback")
			if repeat_placements:verify_paid(expected)
			var identities:PackedStringArray=[]
			for entry:Dictionary in game.package_context.packages.entries("prefab.source"):identities.append(entry.value.get_meta("tf_variant_id"))
			check(identities==expected.identities and session.capture_state()==expected.draft and await same_placements(expected),"reinstall returns the same definition identities without duplicated native instances")
			check(session.edit(1,Vector3(-8,1,0),33).ok and session.undo(1).ok,"retained scene remains editable after fresh reinstall")
			session.keep_draft(1);await idle_cost();await capture("reinstalled")
	check(await game.terrain.shutdown_after_edits(),"ordinary compound save publishes the current absent/reinstalled state")
	game.shutdown_requested=true;game.free();game=null;await process_frame;await process_frame
	print("BUILDING_ADDON_WORLD phase=",phase," checks=",checks," failures=",failures);quit(int(failures>0))

func paid_controls()->void:
	var inventory:RefCounted=game.player_hud.inventory
	for index in 32:
		var slot:Dictionary=inventory.snapshot().slots[index]
		if slot.count>0:inventory.consume(index,slot.count,inventory.snapshot().revision)
	check(inventory.grant(4,1,inventory.snapshot().revision).ok,"paid regression owns the ordinary assembly tool")
	for item in range(101,105):check(inventory.grant(item,4000,inventory.snapshot().revision).ok,"paid regression funds existing material "+str(item))
	for item in [201,204,225,226,227]:check(inventory.grant(item,300,inventory.snapshot().revision).ok,"paid regression funds existing resource "+str(item))
	var sources:Array[String]=["builtin.brick_cottage","","builtin.mine_entrance"]
	for entry:Dictionary in session.sources.sources():
		if entry.asset.resource_name=="Furnished cottage with storage" and entry.asset.get_model_attachments().size()==23:sources[1]=entry.id
	for index in 3:
		check(pick(sources[index]),"ordinary picker exposes unchanged original control "+str(index))
		workspace.open_selected();await process_frame
		var original:Resource=session.capture_asset()
		workspace.variant_name.text="Paid original control "+str(index)
		check(workspace.save_variant(),"ordinary Save variant retains the complete original control "+str(index))
		var asset:Resource=workspace.last_saved
		check(asset!=null and asset.get_records()==original.get_records() and asset.get_model_attachments()==original.get_model_attachments(),"paid control has unchanged complete original geometry and models "+str(index))
		var recipe:Dictionary=game.construction_inventory._prefab_costs(asset,game._building_recipes())
		check(recipe.ok and recipe.costs.size()<=64 and inventory.can_afford(recipe.costs,inventory.snapshot().revision).ok,"unchanged original has an affordable bounded aggregated recipe "+str(index))
		workspace.place_variant();await process_frame
		check(game.structure_prefab_index>=0 and game.structure_prefabs[game.structure_prefab_index]==asset and game.structure_mode and game.construction_inventory.gameplay and not game.session_menu.developer,"ordinary Place saved variant selects its paid original control "+str(index))
		for turn in 4:
			game.structure_rotation=turn
			var target:=Vector3i(1040+turn*36,115,1620+index*36);var bounds:AABB=asset.placement_bounds(target,turn).grow(.1)
			check(await area_ready(bounds) and game._prefab_allowed(asset,target),"ordinary native admission accepts clear original control "+str(index)+" / "+str(turn))
			var before:Dictionary=amounts();var count:int=game.structures.blocks.stats().cells
			var accepted:=false
			if asset.get_model_attachments().is_empty():accepted=game._place_combined_prefab(asset,target,turn)
			else:
				game._begin_direct_prefab(asset,target)
				for step in 200:
					if game._foundation_placement.is_empty():break
					game._advance_frontage_placement()
				accepted=game._foundation_placement.is_empty() and game.structures.blocks.stats().cells==count+asset.get_cell_count()
			if not accepted:print("PAID_CONTROL_REFUSAL ",game.construction_inventory.reason)
			check(accepted and game.construction_inventory.gameplay and not game.session_menu.developer and verify_cost(before,recipe.costs),"unchanged original places with exact ordinary paid debit "+str(index)+" / "+str(turn))
		check(await workshop(),"normal authoring remains usable after original paid control "+str(index))
	game.session_menu.set_open(false);game.camera.global_position=Vector3(1100,125,1570);game.camera.look_at(Vector3(1100,98,1650));await capture("original_paid_controls")
