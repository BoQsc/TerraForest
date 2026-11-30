# SPDX-License-Identifier: 0BSD
extends SceneTree
class LoadingFixture extends "res://demo/world.gd":
	var vehicle_packet:=PackedByteArray()
	var injected:=false
	var withheld:=false
	func _additional_loading_ready()->bool:
		if not injected:
			injected=world_vehicle.restore_snapshot(vehicle_packet)
			if not injected:terrain.latest_error="Vehicle fixture restoration failed";return false
		var ready:=super._additional_loading_ready()
		withheld=withheld or loading_stage_text=="Preparing world vehicles"
		return ready
const SAVE:="user://worlds/recipe_generated_4644d8cfc8f97e43.trw"
var install_proof := "--package-install-proof" in OS.get_cmdline_user_args()
var game:Node3D
var failures:=0
var output:="res://reports/vehicle_horizon_world"
var samples:Array=[]
var discovery_fixture := "res://addons/addon_discovery_%d" % OS.get_process_id()
var surface_token:=-1
var surface_points:=PackedVector3Array()
func _initialize()->void:
	ProjectSettings.set_setting("terraforest/offscreen_session",true)
	run.call_deferred()
func check(ok:bool,label:String)->void:
	print("PASS " if ok else "FAIL ",label)
	if not ok:failures+=1
func until(predicate:Callable)->bool:
	var deadline:=Time.get_ticks_msec()+150000
	while not predicate.call() and Time.get_ticks_msec()<deadline and game.terrain.latest_error.is_empty():game.app_focused=true;await process_frame
	return predicate.call()
func surface_ready(token:int,points:PackedVector3Array,_normals:PackedVector3Array,_epoch:int,_revision:int)->void:
	if token==surface_token:surface_points=points
func capture(label:String,point:Vector3,offset:Vector3)->void:
	game.camera.global_position=point+offset;game.camera.look_at(point)
	for frame in 30:await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(output.path_join(label+".png"))
	samples.append({"view":label,"far":game.world_vehicle.activation.coverage_status(),"near":game.world_vehicle.activation.parked_status,"bodies":game.world_vehicle.activation.residents.size()})
func run()->void:
	var options:=PackedStringArray(["--world-slot=recipe_generated_4644d8cfc8f97e43","--snapshot-readonly","--temporary","--ground-cover","--vehicle-fleet","--no-zombies"])
	for argument:String in OS.get_cmdline_user_args():
		if argument.begins_with("--view-output="):output=argument.trim_prefix("--view-output=")
		if argument.begins_with("--derived-cache="):options.append(argument)
	DirAccess.make_dir_recursive_absolute(output)
	DirAccess.make_dir_recursive_absolute(discovery_fixture)
	var discovery_file := FileAccess.open(discovery_fixture.path_join("module.json"),FileAccess.WRITE)
	discovery_file.store_string(JSON.stringify({"schema":2,"api":2,"id":"sample.project_discovery","version":"1.0.0","role":"client","activation":"live","providers":[{"capability":"sample.discovery","id":"sample.project_discovery","value":17}]}));discovery_file.close()
	var original:=FileAccess.get_sha256(SAVE)
	preload("res://addons/world_runtime/session_options.gd").set_arguments(options,true)
	game=load("res://demo/world.tscn").instantiate();game.temporary_world=true;game.background_fps=60;game.player_view.settings_path=""
	if install_proof:game.package_install_root=output.path_join("installation/addons");game.package_staging_root=output.path_join("installation/state")
	root.add_child(game)
	check(await until(func():return not game.loading_active),"populated read-only world loads with vehicle coverage gate")
	if failures:await finish(original);return
	game.set_process(false);game.set_physics_process(false);game.player_view.set_process(false);game._clear_motion()
	var session:Node=game.world_vehicle;var activation:RefCounted=session.activation
	check(session.restore_snapshot(PackedByteArray()),"test fleet resets only in-memory state")
	var roads:Array=game.generated_region.describe(game.terrain.backend.world_seed,game.terrain.backend.world_generator).get("roads",[])
	roads=roads.filter(func(road:Dictionary):return float(road.width)>=7.0)
	roads.sort_custom(func(first:Dictionary,second:Dictionary):return first.a.distance_squared_to(first.b)>second.a.distance_squared_to(second.b))
	check(not roads.is_empty(),"fixture has actual generated regional roads")
	if failures:await finish(original);return
	var road:Dictionary=roads[0]
	var direction:Vector3=(road.b-road.a).normalized();var point:Vector3=road.a+direction*8+Vector3.UP*.85
	var identities:=PackedInt64Array()
	var probes:=PackedVector3Array()
	for index in 4:probes.append(point+direction*index*8)
	surface_token=preload("res://addons/volumetric_terrain/surface_tokens.gd").allocate()
	game.terrain.surface_batch_ready.connect(surface_ready)
	check(game.terrain.request_surface_batch(probes,surface_token) and await until(func():return surface_points.size()==4),"test vehicle poses use actual terrain samples, not interpolated road endpoint heights")
	game.terrain.surface_batch_ready.disconnect(surface_ready)
	if failures:await finish(original);return
	point=surface_points[0]+Vector3.UP*.85
	for position:Vector3 in surface_points:identities.append(session.fleet.spawn(Transform3D(Basis.IDENTITY,position+Vector3.UP*.85)))
	var saved:PackedByteArray=session.fleet.capture_storage_snapshot()
	game.terrain.focus=Vector3(1900,80,1900)
	check(await until(func():return activation.prepare_from_saved() and activation.coverage_status().ready),"never-near vehicle kind prepares across the full saved world")
	check(activation.coverage_status().rendered==4 and activation.residents.is_empty(),"all distant cars draw without activating driving bodies")
	check(activation.parked_view.horizon_statistics().parts==1,"production distant Ranger uses the verified offline consolidated prototype")
	var meshes:=0;var lods:=0
	for body:RigidBody3D in activation.bodies:
		for node:MeshInstance3D in body.find_children("*","MeshInstance3D",true,false):
			if node.mesh==null:continue
			meshes+=1
			for surface in node.mesh.get_surface_count():
				var data:Dictionary=RenderingServer.mesh_get_surface(node.mesh.get_rid(),surface)
				lods+=data.get("lods",[]).size()
	check(meshes==32 and lods>0,"actual Ranger retains existing imported geometry LODs rather than a proxy box")
	await capture("far_owned_near_view",point,Vector3(18,10,24))
	activation.refresh_parked(game.terrain.focus)
	check(activation.parked_status.rendered==0 and activation.coverage_status().rendered==4,"remote physics focus does not retire distant vehicles")
	game.terrain.focus=point;activation.refresh_parked(game.terrain.focus)
	check(activation.parked_status.rendered==4 and activation.coverage_status().rendered==0,"near promotion replaces exact far visuals without double rendering")
	await capture("near_owned",point,Vector3(18,10,24))
	game.terrain.focus=Vector3(1900,80,1900);activation.refresh_parked(game.terrain.focus)
	check(activation.coverage_status().rendered==4 and activation.parked_status.rendered==0,"leaving 128 m restores every far car immediately")
	await capture("far_owned_distant_view",point,Vector3(0,180,350))
	check(session.fleet.capture_storage_snapshot()==saved,"render and near/far handoffs never alter canonical fleet bytes")
	check(session.restore_snapshot(saved),"vehicle component snapshot restores")
	check(await until(func():return activation.prepare_from_saved() and activation.coverage_status().ready) and activation.coverage_status().rendered==4,"restored component reconstructs full vehicle coverage")
	session.fleet.remove(identities[0])
	check(await until(func():return activation.coverage_status().ready) and activation.coverage_status().rendered==3,"far despawn removes its visual without a local visit")
	check(Input.mouse_mode!=Input.MOUSE_MODE_CAPTURED,"offscreen test never captures the OS mouse")
	game.shutdown_requested=true;await game.terrain.shutdown_after_edits();game.free();await process_frame;await process_frame
	preload("res://addons/world_runtime/session_options.gd").set_arguments(options,true)
	var restored:=LoadingFixture.new();restored.vehicle_packet=saved;restored.temporary_world=true;restored.background_fps=60;restored.player_view.settings_path=""
	if install_proof:restored.package_install_root=output.path_join("installation/addons");restored.package_staging_root=output.path_join("installation/state")
	game=restored;root.add_child(game)
	check(await until(func():return not game.loading_active) and restored.injected and restored.withheld,"production loading gate withholds play until restored vehicle visuals are ready")
	var state:Dictionary=restored.world_vehicle.activation.coverage_status()
	var near:int=restored.world_vehicle.activation.parked_status.get("rendered",0)
	check(state.ready and state.rendered+near+restored.world_vehicle.activation.residents.size()==4,"restored vehicles have exactly one representation when play is allowed")
	samples.append({"view":"restored_loading_gate","far":state,"near":near,"withheld":restored.withheld})
	world_water_binding_checks(restored)
	var service_scope: RefCounted = preload("res://addons/tf_runtime/api/package_context.gd").new(restored.package_context.packages,"sample.inspection",1)
	check("world" in service_scope and "queries" in restored.package_context and service_scope.get("world")==restored.package_context and restored.package_context.get("queries")==restored.world_queries,"production addon activation resolves the same shared queries and authority services as built-in consumers")
	service_scope._revoke()
	var discovered: Array = restored.package_registry.host.entries("sample.discovery")
	check(discovered.size()==1 and discovered[0].id=="sample.project_discovery" and discovered[0].value==17,"production startup discovers a newly added independent addon folder without a game code change")
	await live_boat_world_checks(restored)
	if "--content-pack-proof" in OS.get_cmdline_user_args():content_world_checks(restored)
	if "--item-pack-proof" in OS.get_cmdline_user_args():await item_world_checks(restored)
	if "--editor-pack-proof" in OS.get_cmdline_user_args():await authoring_world_checks(restored)
	if "--actor-pack-proof" in OS.get_cmdline_user_args():await actor_world_checks(restored)
	if "--model-pack-proof" in OS.get_cmdline_user_args():await model_world_checks(restored)
	if install_proof:await installed_world_checks(restored)
	await finish(original)
func finish(original:String)->void:
	game.shutdown_requested=true;await game.terrain.shutdown_after_edits();game.free();await process_frame;await process_frame
	check(FileAccess.get_sha256(SAVE)==original,"populated source save remains unchanged")
	var file:=FileAccess.open(output.path_join("result.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify({"failures":failures,"samples":samples,"scope":"Populated read-only world with an in-memory four-Ranger fleet; component binary restored into a second world before its production play gate. Not a persisted compound-save or physical driving endurance test."},"  "));file.close()
	DirAccess.remove_absolute(discovery_fixture.path_join("module.json"));DirAccess.remove_absolute(discovery_fixture)
	print("VEHICLE_HORIZON_WORLD failures=",failures)
	quit(1 if failures else 0)

func world_water_binding_checks(world: Node3D) -> void:
	var queries: RefCounted = world.get("world_queries") if "world_queries" in world else null
	var integrated: bool = queries != null and queries == world.world_vehicle.world_queries and world.lakes.has_signal("water_source_changed")
	check(integrated,"production world shares explicit queries bound to the actual water owner")
	if not integrated:return
	var source: RefCounted = world.lakes.water
	var identity: Dictionary = source.query_revision(); var quantity: int = source.total_water_ml()
	var points := PackedVector3Array([Vector3(1000,255,1000)])
	var sample: Dictionary = queries.water_samples(points)
	var replacement: RefCounted = ClassDB.instantiate("NativeRegionalWater")
	var ride_navigation: Node3D = world.trader.ride.navigator
	var invalidations: int = ride_navigation.invalidation_stats().count
	world.lakes.water = replacement
	check(world.zombies.water_depth.get_object() == replacement and world.zombies.water_footprint.get_object() == replacement,"native character callbacks follow the actual replacement water source without script sampling wrappers")
	check(ride_navigation.invalidation_stats().count == invalidations+1,"actual trader navigator rebinds water and invalidates its old native routes on source replacement")
	var replaced: Dictionary = queries.water_samples(points)
	check(sample.ok and sample.revision == identity and sample.depths[0] == source.depth_at(points[0]) and replaced.ok and replaced.revision == replacement.query_revision() and not queries.water_samples(points,identity).ok,"production water replacement automatically changes the shared native query source")
	world.lakes.water = source
	world.lakes.water = source
	check(world.zombies.water_depth.get_object() == source and world.zombies.water_footprint.get_object() == source and ride_navigation.invalidation_stats().count == invalidations+2,"native water readers restore the retained source without duplicate route invalidation")
	check(queries.water_samples(points).revision == identity and source.query_revision() == identity and source.total_water_ml() == quantity,"production water binding restores the retained source without changing native state")

func picker_has(picker: OptionButton, kind: String) -> bool:
	for index in picker.item_count:
		if picker.get_item_metadata(index)==kind: return true
	return false

func live_boat_world_checks(world: Node3D) -> void:
	world.set_process(false); world.set_physics_process(false); world._clear_motion()
	var session: Node = world.world_vehicle
	var host: RefCounted = world.package_context.packages
	var picker: OptionButton = world.session_menu.spawner.vehicle_kind
	var original_fleet: PackedByteArray = session.capture_snapshot()
	var ranger_preparation: RefCounted = session.packs.preparation[session.Packs.DEFAULT]
	var kind := "example.boats.rowboat.v1"
	check(host.is_active("example.boats") and host.is_active("example.boat_fishing") and picker_has(picker,kind),"actual world startup discovers boats and exposes them in its existing developer picker")
	for index in picker.item_count:
		if picker.get_item_metadata(index)==kind: picker.select(index)
	check(host.disable("example.boats").ok and session.capture_snapshot()==original_fleet and session.packs.preparation[session.Packs.DEFAULT]==ranger_preparation,"live boat removal preserves the populated world's existing Ranger bytes and preparation")
	check(not picker_has(picker,kind) and picker.selected>=0 and picker.get_item_metadata(picker.selected)==session.Packs.DEFAULT,"existing open vehicle picker removes disabled boats and selects the available default immediately")
	check(host.activate("example.boats").ok and picker_has(picker,kind),"live activation adds boats back to the same existing production picker")
	session.request_scene(kind)
	check(await until(func(): return session.scene_ready(kind)),"actual world loads the addon through its ordinary vehicle scene loader")
	if not session.scene_ready(kind): return
	session.spawn_requested(world,kind)
	var identity: int = session.last_spawn_identity
	check(identity>0 and session.activation.residents.has(identity),"ordinary developer spawn creates a real boat in the populated world")
	if identity<=0 or not session.activation.residents.has(identity): return
	var body: RigidBody3D = session.activation.residents[identity]
	body.boat_name="World restoration proof"; body.set_paint(Color(.15,.55,.8,1))
	var saved: PackedByteArray = session.capture_snapshot()
	check(host.disable("example.boats").ok and not is_instance_valid(body) and not session.activation.parked_views.has(kind) and session.capture_snapshot()==saved,"production live disable removes the spawned body and render owner while preserving its actual component snapshot")
	check(host.activate("example.boat_fishing").ok and session.packs.preparation[session.Packs.DEFAULT]==ranger_preparation,"production dependency reactivation keeps the independent Ranger resources")
	session.request_scene(kind); session.packs.take(kind)
	check(session.activation.admit(identity,true) and session.activation.residents[identity].boat_name=="World restoration proof" and session.activation.residents[identity].paint.is_equal_approx(Color(.15,.55,.8,1)),"production pool reactivation restores the saved boat name and appearance")
	check(session.restore_snapshot(original_fleet) and session.capture_snapshot()==original_fleet,"boat proof restores the original four-Ranger in-memory component exactly")

func package_operation(manager: Node, request: Dictionary) -> Dictionary:
	return await manager.finished if request.ok else request
func package_zip(source: String, target: String) -> String:
	var zip := ZIPPacker.new(); if zip.open(target)!=OK:return ""
	for name: String in DirAccess.get_files_at(source):
		zip.start_file(source.get_file()+"/"+name); zip.write_file(FileAccess.get_file_as_bytes(source.path_join(name))); zip.close_file()
	zip.close(); return FileAccess.get_sha256(target)
func installed_world_checks(world: Node3D) -> void:
	var manager: Node=world.package_context.downloads
	check(manager!=null and world.session_menu.pages.has("Addons"),"populated production world exposes its actual host-owned installer through the session menu")
	if manager==null:return
	var panel: VBoxContainer=world.session_menu.pages["Addons"].get_child(0)
	var host: RefCounted=world.package_context.packages; var session: Node=world.world_vehicle
	var original: PackedByteArray=session.capture_snapshot(); var independent: RefCounted=session.packs.preparation[session.Packs.DEFAULT]
	check(host.disable("example.boats").ok and host.forget("example.boat_fishing") and host.forget("example.boats"),"test withdraws only in-memory bundled boat metadata before admitting an independent installed copy")
	var boats := output.path_join("boats.zip"); var expected := package_zip("res://addons/addon_boats",boats)
	var fishing := output.path_join("fishing.zip"); var fish_hash := package_zip("res://addons/addon_boat_fishing",fishing)
	panel._location.text=boats; panel._hash.text=expected; panel._trust.button_pressed=true
	var response := await package_operation(manager,panel.install_selected())
	check(response.ok and response.active and picker_has(world.session_menu.spawner.vehicle_kind,"example.boats.rowboat.v1"),"actual Addons page installs boats live and updates the existing production vehicle picker")
	if not response.ok:return
	var installed: String=response.path
	response=await package_operation(manager,manager.install_zip(fishing,fish_hash,true))
	check(response.ok and host.is_active("example.boat_fishing"),"production world admits an independently installed dependent through the same API")
	var kind := "example.boats.rowboat.v1"; session.request_scene(kind)
	check(await until(func():return session.scene_ready(kind)),"installed scene prepares through the populated world's normal vehicle loader")
	if not session.scene_ready(kind):return
	session.spawn_requested(world,kind); var identity: int=session.last_spawn_identity
	check(identity>0 and session.activation.residents.has(identity),"ordinary developer spawn creates the actual installed boat in the populated world")
	if not session.activation.residents.has(identity):return
	var body: RigidBody3D=session.activation.residents[identity]; body.freeze=true; body.linear_velocity=Vector3.ZERO; body.angular_velocity=Vector3.ZERO; var pose := body.global_transform
	body.boat_name="Installed world proof"; body.set_paint(Color(.15,.55,.8,1)); host.entries("boat.fishing")[0].value.select_boat(identity)
	var saved: PackedByteArray=session.capture_snapshot()
	var sections: Dictionary=world.package_context.saves.capture().sections
	# Capture the actual opaque addon records; no playable world is created.
	var owned := {}
	for name: String in sections:
		if name.begins_with("package_"):owned[name]=sections[name]
	check(ProjectSettings.globalize_path(body.get_script().resource_path).begins_with(installed+"/"),"populated world executes the installed script instead of borrowing bundled boat resources")
	response=await package_operation(manager,panel.request_action("disable","example.boats"))
	check(response.ok and not is_instance_valid(body) and not host.is_active("example.boat_fishing") and session.capture_snapshot()==saved,"production menu disable retires actual bodies and retains the exact fleet and dependent state")
	response=await package_operation(manager,panel.request_action("remove","example.boats"))
	var retained: Dictionary=world.package_context.saves.capture().sections; var same := true
	for name: String in owned:same=same and retained.get(name)==owned[name]
	check(response.ok and not DirAccess.dir_exists_absolute(installed) and session.capture_snapshot()==saved and same,"production physical folder removal preserves all opaque addon bytes and the original boat record")
	response=await package_operation(manager,panel.install_selected())
	check(response.ok and response.active and host.is_active("example.boat_fishing") and session.capture_snapshot()==saved,"production reinstall resumes the dependent and restores exact fleet bytes")
	session.request_scene(kind); session.packs.take(kind)
	check(session.activation.admit(identity,true) and session.activation.residents[identity].boat_name=="Installed world proof" and session.activation.residents[identity].paint.is_equal_approx(Color(.15,.55,.8,1)) and session.activation.residents[identity].global_transform.is_equal_approx(pose) and host.entries("boat.fishing")[0].value.selected_boat==identity,"actual reinstalled world boat restores its identity pose name paint and dependent selection")
	check(session.packs.preparation[session.Packs.DEFAULT]==independent and session.restore_snapshot(original) and session.capture_snapshot()==original,"live installed package operations preserve independent Ranger resources and restore the original in-memory fixture")
	response=await package_operation(manager,panel.request_action("remove","example.boat_fishing"))
	response=await package_operation(manager,panel.request_action("remove","example.boats"))
	check(response.ok and host.stage("res://addons/addon_boats/module.json",true).ok and host.stage("res://addons/addon_boat_fishing/module.json",true).ok and host.activate("example.boat_fishing").ok,"fixture restores bundled metadata after removing only its owned installed copies")

func content_world_checks(world:Node3D)->void:
	var menu:CanvasLayer=world.session_menu;var host:RefCounted=world.package_context.packages
	check(menu.surface_catalog!=null and menu.surface_picker!=null,"actual world binds its package-owned material catalog and Graphics picker")
	if menu.surface_catalog==null or menu.surface_picker==null:return
	var catalog:RefCounted=menu.surface_catalog;var identity:="example.clay_surfaces.palette.v1";var baseline:String=world.structures.blocks.get_texture_set()
	var cells:PackedByteArray=world.structures.blocks.capture_snapshot();var previous:String=catalog.requested
	for i in menu.surface_picker.item_count:
		if menu.surface_picker.get_item_metadata(i)==identity:menu.surface_picker.item_selected.emit(i);break
	check(world.structures.blocks.get_texture_set()==identity and catalog.requested==identity,"production Graphics control applies the independent palette to the actual native blocks")
	var saved:PackedByteArray=catalog.capture_state()
	check(host.disable("example.clay_surfaces").ok and world.structures.blocks.get_texture_set()==baseline and catalog.capture_state()==saved and menu.surface_picker.item_count==1,"production disable immediately falls back in the same picker while retaining saved selection")
	check(host.activate("example.clay_surfaces").ok and world.structures.blocks.get_texture_set()==identity and catalog.capture_state()==saved and menu.surface_picker.item_count==2,"production reactivation restores the actual surfaces and same open picker")
	check(world.structures.blocks.capture_snapshot()==cells,"production palette changes retain exact canonical block bytes")
	catalog.select(baseline);catalog.requested=previous

func item_world_checks(world:Node3D)->void:
	var hud:CanvasLayer=world.player_hud;var host:RefCounted=world.package_context.packages;var bag:RefCounted=world.session_menu.dev_bag
	check(hud.addon_catalog!=null and world.pickups.item_catalog==hud.addon_catalog,"production HUD and universal pickups use the same world-owned item catalog")
	if hud.addon_catalog==null:return
	var catalog:RefCounted=hud.addon_catalog;var tool:int=catalog.native_id("example.survey_tools.probe.v1");var markers:int=catalog.native_id("example.survey_tools.markers.v1")
	check(hud.tool_names.get(tool)=="Survey probe" and hud.RESOURCES.get(markers)=="Survey markers" and bag.entries.has(tool),"production Dev Bag and inventory discover names and native stack rules from the independent pack")
	var original:PackedByteArray=hud.inventory.capture_storage_snapshot();var was_developer:bool=world.session_menu.developer;var previous:int=world.equipped_tool;var was_belt:bool=hud.developer_belt
	hud.enabled=true;hud.developer_belt=false;world.session_menu.developer=false
	bag.give(tool)
	check(hud.equip_item(tool) and world.equipped_tool==tool and world.tool_view.human.held_item.mesh==catalog.mesh_for(tool),"actual Dev Bag grant and gameplay equip display the package mesh in the real character hand")
	bag.preview.show_mesh(catalog.mesh_for(tool));await process_frame;await RenderingServer.frame_post_draw
	check(bag.preview.visible and bag.preview.model.mesh==world.tool_view.human.held_item.mesh and bag.preview.view.render_target_update_mode in [SubViewport.UPDATE_ONCE,SubViewport.UPDATE_DISABLED],"actual on-demand preview renders the same held resource without a permanent rendering loop")
	bag.preview.hide()
	world.session_menu.developer=false;world.session_menu.set_open(false);hud.enabled=true;world.app_focused=true;world.player_view.entry.finish();Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	world.tool_view.human._process(.6)
	var before_use:PackedByteArray=hud.inventory.capture_storage_snapshot();var began:bool=world.world_item_use.begin()
	check(began,"actual item-use bridge accepts the discovered readonly tool through its ordinary gesture")
	if began:world.tool_view.human._process(1.6)
	check(world.world_item_use.pending.is_empty() and hud.inventory.capture_storage_snapshot()==before_use,"production tool gesture completes its shared query without consuming or rewriting inventory")
	var selected:int=hud.active_slot;var saved:PackedByteArray=catalog.capture_state()
	check(host.disable("example.survey_tools").ok and not bag.entries.has(tool) and world.tool_view.human.held_item.mesh==world.tool_view.human.held_item.fallback and catalog.capture_state()==saved,"production live disable removes Dev Bag entries and hand art while retaining exact item contracts")
	check(world.pickups.item_name(tool).begins_with("Unavailable:") and hud.RESOURCES.get(tool,"").begins_with("Unavailable:"),"production missing-pack inventory and pickup labels expose the dormant stable identity")
	var point:Vector3=world.player.global_position+Vector3(0,2,3);var row:Dictionary=hud.inventory.snapshot().slots[selected]
	var dropped:Dictionary=world.pickups.drop_one(hud.inventory,selected,hud.inventory.snapshot().revision,point)
	var collected:Dictionary=world.pickups.collect_near(point,hud.inventory,func(_p:Vector3):return true)
	check(dropped.ok and collected.ok and collected.item==tool,"actual missing-pack item still drops and recollects through universal native transactions")
	check(host.activate("example.survey_tools").ok and bag.entries.has(tool) and world.pickups.item_name(tool)=="Survey probe","production reactivation immediately restores the ordinary item catalog and Dev Bag")
	hud.inventory.restore_storage_snapshot(original);hud.active_slot=-1;hud.active_item=0;hud.refresh();world.tool_view.equip(previous);world.session_menu.developer=was_developer;hud.developer_belt=was_belt
	check(hud.inventory.capture_storage_snapshot()==original,"item proof restores original populated-world loadout bytes exactly")

func authoring_world_checks(world:Node3D)->void:
	var menu:CanvasLayer=world.session_menu;var host:RefCounted=world.package_context.packages
	check(menu.pages.has("Authoring"),"actual game exposes the generic Authoring destination")
	if not menu.pages.has("Authoring"):return
	var page:Control=menu.pages["Authoring"].get_child(0)
	check(page.tools.is_empty(),"unopened production authoring page owns no preview viewport")
	var scene:PackedByteArray=world.structures.blocks.capture_snapshot();var was_dirty:bool=world.terrain.changed_since_save
	menu.show_page("Authoring");await process_frame
	check(page.tools.has("example.scene_workshop"),"ordinary Authoring navigation opens the independent workshop")
	if not page.tools.has("example.scene_workshop"):return
	var room:Control=page.tools["example.scene_workshop"].control;var doc:RefCounted=host.entries("editor.tool")[0].value;var original:PackedByteArray=doc.capture_state()
	world.terrain.changed_since_save=false;room.apply();room.coordinates[0].value=1;room.material_picker.select(1);room.apply();var authored:PackedByteArray=doc.capture_state()
	check(doc.document.stats().cells==2 and room.preview.capture_snapshot()==authored and world.terrain.changed_since_save,"actual document controls update native preview and notify ordinary world autosave")
	check(doc.undo(1).ok and doc.redo(1).ok and doc.capture_state()==authored,"actual in-game authoring uses native undo redo")
	var palette:RefCounted=menu.surface_catalog;var selected:String=palette.selected;var requested:String=palette.requested
	palette.select("example.clay_surfaces.palette.v1")
	check(room.preview.get_texture_set()==palette.selected,"authoring preview consumes the world's actual selected addon surface definitions")
	palette.select(selected);palette.requested=requested
	await RenderingServer.frame_post_draw
	var bytes:PackedByteArray=world.package_context.saves.capture().sections[preload("res://addons/tf_runtime/api/state_provider.gd").section_name(doc.identity)]
	check(host.disable("example.scene_workshop").ok and page.tools.is_empty() and world.package_context.saves.capture().sections[preload("res://addons/tf_runtime/api/state_provider.gd").section_name("example.scene_workshop.scene")]==bytes,"production live editor disable retires owned controls and preserves exact authored save envelope")
	await process_frame
	check(host.activate("example.scene_workshop").ok and page.tools.has("example.scene_workshop"),"production reactivation rebuilds the same generic tool destination")
	doc=host.entries("editor.tool")[0].value;room=page.tools["example.scene_workshop"].control
	check(doc.capture_state()==authored and room.preview.capture_snapshot()==authored and world.structures.blocks.capture_snapshot()==scene,"production restored authoring retains data without changing canonical world blocks")
	doc.restore_state(original,1);menu.set_open(false);world.terrain.changed_since_save=was_dirty

func actor_world_checks(world:Node3D)->void:
	var host:RefCounted=world.package_context.packages;var entries:Array=host.entries("actor.profile")
	check(world.package_context.component("actors")==world.actors and entries.size()==2,"actual game discovers its public actor service and independent actor definitions automatically")
	if entries.size()!=2:return
	var population:RefCounted
	for entry:Dictionary in entries:
		if entry.value.behavior=="orders":population=entry.value
	var original:PackedByteArray=population.capture_state();var legacy:PackedByteArray=world.actors.store.capture_storage_snapshot();var blocks:PackedByteArray=world.structures.blocks.capture_snapshot();var was_dirty:bool=world.terrain.changed_since_save
	check(population.pool==null and population.renderer==null,"ordinary startup leaves empty addon actor definitions free of physics/render nodes")
	world.terrain.changed_since_save=false;var point:Vector3=world.player.global_position+Vector3(4,0,0);var added:Dictionary=population.spawn(1,point)
	check(added.ok and world.terrain.changed_since_save and population.order(1,added.identity,point+Vector3(4,0,0),true).ok,"real game actor operations update native population/order data and ordinary world save dirtiness")
	var state:PackedByteArray=population.capture_state();world.actors.update_simulation(1.0/60,point,true,func(_bounds:AABB):return false)
	check(population.pool!=null and population.renderer!=null and population.pool.get_child_count()==population.active_capacity and population.renderer.multimesh.visible_instance_count==1 and population.capture_state()==state,"production actor service uses the addon mesh in an actual native GPU batch and preserves unavailable collision state")
	var section:String=preload("res://addons/tf_runtime/api/state_provider.gd").section_name(population.identity);var envelope:PackedByteArray=world.package_context.saves.capture().sections[section];var before:WeakRef=weakref(population.pool)
	check(host.disable("example.entity_profiles").ok and world.actors.populations().is_empty() and before.get_ref()==null and world.package_context.saves.capture().sections[section]==envelope,"actual world live actor disable releases owned native batches/bodies and retains exact saved envelopes")
	check(host.activate("example.entity_profiles").ok,"actual world can restore the disabled actor addon live")
	for entry:Dictionary in host.entries("actor.profile"):
		if entry.value.behavior=="orders":population=entry.value
	check(population.capture_state()==state and population.store.resolve_identity(added.identity)!=0 and population.pool==null,"actual world restores native actor identity/orders before creating presentation or bodies")
	population.restore_state(original,1);world.terrain.changed_since_save=was_dirty
	check(world.actors.store.capture_storage_snapshot()==legacy and world.structures.blocks.capture_snapshot()==blocks and population.capture_state()==original,"actor proof restores its optional data and preserves original legacy actors and canonical block bytes")

func model_world_checks(world:Node3D)->void:
	var host:RefCounted=world.package_context.packages;var entries:Array=host.entries("world.model")
	check(entries.size()==1 and world.package_context.component("structures")==world.structures,"production world discovers the prepared model through its actual public structure service")
	if entries.size()!=1:return
	var model:RefCounted=entries[0].value;var native:Node3D=model.collection
	var original:PackedByteArray=model.capture_state();var legacy:PackedByteArray=world.structures.capture_storage_snapshot();var was_dirty:bool=world.terrain.changed_since_save
	var legacy_count:int=world.structures.model_collections().size()
	check(native.get_parent()==world.structures and world.structures.all_model_collections().size()==legacy_count+1 and native.stats().instances==0,"ordinary startup owns one empty optional native batch outside the sealed legacy catalog")
	world.terrain.changed_since_save=false
	var point:Vector3=world.player.global_position+Vector3(6,12,6);var pose:=Transform3D(Basis.IDENTITY,point)
	var added:Dictionary=model.place(1,pose)
	check(added.ok and world.terrain.changed_since_save,"real-world model placement updates canonical native instance data and ordinary save dirtiness")
	if added.ok:
		var poses:Array[Transform3D]=[pose]
		check(world.structures.overlap_mask(poses,model.mesh.get_aabb())==PackedByteArray([1]),"production native overlap queries include the package model")
		world.structures.set_model_focus(point)
		check(await until(func():return native.collision_stats().resident_bodies==1 and native.render_stats().resident_instances==1),"actual native model owns a bounded physics proxy and GPU instance batch in the populated game")
	var state:PackedByteArray=model.capture_state();var section:String=preload("res://addons/tf_runtime/api/state_provider.gd").section_name(model.identity)
	var envelope:PackedByteArray=world.package_context.saves.capture().sections[section];var previous:WeakRef=weakref(native)
	check(host.disable("example.sparse_content").ok and previous.get_ref()==null and world.structures.all_model_collections().size()==legacy_count and world.package_context.saves.capture().sections[section]==envelope,"real-world disable removes native collision/render/query ownership and retains every saved model byte")
	check(host.activate("example.sparse_content").ok,"production world reinstalls the same prepared model addon without a world restart")
	model=host.entries("world.model")[0].value
	check(model.capture_state()==state and (not added.ok or model.collection.get_instance(added.identity).size()==12),"real-world reactivation restores native poses and stable model identities before publication")
	var recipe:PackedByteArray=world.world_recipe.store.capture_snapshot();var options:Dictionary=world.world_recipe.store.decode(recipe)
	var definition:Dictionary=preload("res://addons/tf_content/biome_catalog.gd").choices(host)[0]
	var scatter:RefCounted=world.ecosystem._scatter();var samples_before:Array[PackedByteArray]=[]
	for z in range(0,32,4):
		for x in range(0,32,4):samples_before.append(scatter.candidates(Vector2i(x,z),1703,.82,true,1).ids.to_byte_array())
	options["biome_id"]=definition.id;options["biome_field"]=definition.field
	check(world.world_recipe.configure(options) and world.world_recipe.store.decode(world.world_recipe.store.capture_snapshot())==options,"ordinary durable world recipe applies the exact prepared biome field to its actual vegetation owner")
	var different:=false;var cursor:=0
	for z in range(0,32,4):
		for x in range(0,32,4):different=different or scatter.candidates(Vector2i(x,z),1703,.82,true,1).ids.to_byte_array()!=samples_before[cursor];cursor+=1
	check(different,"actual production native vegetation decisions consume the package biome instead of a fixed numeric-kind branch")
	check(world.world_recipe.restore_snapshot(recipe) and world.world_recipe.store.capture_snapshot()==recipe,"restoring the original native recipe clears the optional field without requiring an installed definition")
	model.restore_state(original,1);world.terrain.changed_since_save=was_dirty
	check(model.capture_state()==original and world.structures.capture_storage_snapshot()==legacy,"content proof restores optional state and preserves every original canonical structure/storage byte")
