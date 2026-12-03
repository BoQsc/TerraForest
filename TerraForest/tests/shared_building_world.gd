# SPDX-License-Identifier: 0BSD
extends SceneTree
## Actual game controls over the pinned read-only island. The explicit test
## scope is used only while M05's production manifest remains unpublished.
const Context=preload("res://addons/tf_runtime/engine/world_context.gd")
const Scope=preload("res://addons/tf_runtime/api/package_context.gd")
const Shared=preload("res://addons/addon_shared_building/shared_session.gd")
const Items=preload("res://addons/player_runtime/item_catalog.gd")
const Furniture=preload("res://addons/structures/furniture_catalog.gd")
class HudOwner:
	extends RefCounted
	var inventory:RefCounted=Items.create_inventory()
class ModelChoices:
	extends RefCounted
	var catalog:Array[Dictionary]=[]
class AuthorityScene:
	extends Node3D
	var structures=preload("res://addons/structures/structures_world.gd").new()
	var model_tool:=ModelChoices.new()
	var player_hud:=HudOwner.new()
	var prefab_library=preload("res://addons/structures/prefab_library.gd").new()
	var shutdown_requested:=false
	var sources:Array[Dictionary]=[]
	func _init()->void:add_child(structures)
	func authoring_sources()->Array[Dictionary]:return sources
	func publish_authoring_variant(_asset:Resource)->void:pass
	func construction_recipes()->Dictionary:return Furniture.recipes()
	func construction_protections()->Array:return []
	func construction_site_ready(_bounds:AABB)->bool:return true
var checks:=0
var failures:=0
var game:Node3D
var server:RefCounted
var client:RefCounted
var authority:Node3D
var server_context:RefCounted
var scopes:Array[Dictionary]=[]
var output:="user://tests/shared_building_world"
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures+=1
	print("PASS " if ok else "FAIL ",label)
func _initialize()->void:run.call_deferred()
func attach(context:RefCounted)->RefCounted:
	for entry:Dictionary in context.packages.entries("editor.session"):
		if entry.id=="example.shared_building":return entry.value
	var scope:=Scope.new(context.packages,"example.shared_building",99)
	var service:=Shared.new()
	if not service.prepare(scope) or not service.activate():return null
	var plan:Dictionary=context.saves.prepare_activation([scope])
	if not plan.ok or not context.saves.commit_activation(plan):service.deactivate();return null
	# The admitted explicit-host fixture publishes the actual prepared objects;
	# no production registration list or duplicate API definition is introduced.
	context.packages._providers.merge(scope._providers)
	scope._seal();scope._commit();context.packages.changed.emit(context.packages.revision)
	scopes.append({"scope":scope,"context":context,"service":service})
	return service
func ready()->bool:
	var deadline:=Time.get_ticks_msec()+120000
	while Time.get_ticks_msec()<deadline:
		if game.startup_complete and not game.loading_active and game.terrain.world_ready and not game.terrain.pending_edit:return true
		await process_frame
	return false
func settled()->bool:
	var deadline:=Time.get_ticks_msec()+15000
	while Time.get_ticks_msec()<deadline:
		if client.replication()!=null and client.replication().ready and client.replication().revision==server.revision() and client._intent.is_empty():return true
		await process_frame
	return false
func run()->void:
	DirAccess.make_dir_recursive_absolute(output)
	game=load("res://demo/world.tscn").instantiate()
	game.temporary_world=true;game.prefab_library.directory=output.path_join("client_library")
	root.add_child(game)
	check(await ready(),"pinned island loads through the actual read-only game scene")
	if failures:await close();return
	check(game.terrain.backend.readonly_snapshot and game.temporary_world,"client world keeps immutable read-only save ownership")
	game.player_view.entry.finish();game.fly=true;game.app_focused=true;game.set_physics_process(false);game._clear_motion()
	var source:Dictionary={}
	for entry:Dictionary in game.authoring_sources():
		if entry.asset.resource_path=="res://addons/structures/prefabs/doorway_wall.tres":source=entry;break
	check(not source.is_empty(),"existing complete doorway prefab is discovered from the real world catalog")
	if source.is_empty():await close();return
	authority=AuthorityScene.new();root.add_child(authority);authority.structures.prepare()
	authority.prefab_library.directory=output.path_join("host_library")
	authority.model_tool.catalog=Furniture.register(authority.structures)
	authority.sources.assign([source])
	for entry:Dictionary in authority.model_tool.catalog:
		var id:String=entry.collection.stats().asset_id
		var last:int=game.structures.model(id).stats().last_identity
		# One native fixture sentinel reserves IDs beyond the existing world's
		# identities; the bounded projection must retain every outside record.
		entry.collection.upsert_transforms(PackedInt64Array([last+1]),[Transform3D(Basis.IDENTITY,Vector3(-10000,500,-10000))])
	server_context=Context.new("server");server_context.bind_scene(authority)
	for name:String in ["tf_runtime","tf_content","tf_authoring","addon_network_peer"]:
		check(server_context.packages.stage("res://addons/"+name+"/module.json",true).ok,"authority dependency stages: "+name)
	check(server_context.packages.activate("example.network_peer").ok,"actual authority transport activates")
	server=attach(server_context);client=attach(game.package_context)
	check(game.package_context.packages._active.has("example.shared_building"),"normal startup discovers and activates the installed shared-building manifest")
	check(server!=null and client!=null,"actual providers prepare through admitted ownership and automatic discovery")
	if server==null or client==null:await close();return
	var socket:=PacketPeerUDP.new();socket.bind(0,"127.0.0.1");var port:int=socket.get_local_port();socket.close()
	check(server.host(root,port).ok,"headless authority starts independently of the rendered client's focus and HUD")
	var grant:Dictionary=server.grant_builder();server.transfer_writer(grant.actor)
	var joined:Dictionary=client.join(root,port,grant.token)
	var synchronized:bool=joined.get("ok",false) and await settled()
	check(synchronized,"actual read-only game joins and receives a complete authority view")
	if not synchronized:print("M05_JOIN_REFUSAL ",joined.get("reason","projection_not_ready"));await close();return
	game.session_menu.set_open(true);game.session_menu.show_page("Authoring");await process_frame
	var panel:Control=game.authoring_panel
	check(panel.tools.has("example.shared_building"),"normal Authoring page discovers the shared provider")
	var slot:Control=panel.tools["example.shared_building"].slot
	if slot!=null:panel._tabs.current_tab=slot.get_index();await process_frame
	var shared:Control=panel.tools["example.shared_building"].control
	var workspace:Control=shared.workspace
	var selected:=-1
	var source_id:=""
	for entry:Dictionary in workspace.session.sources.sources():
		if entry.asset==source.asset:source_id=entry.id;break
	for i:int in workspace.source_picker.item_count:
		if workspace.source_picker.get_item_metadata(i)==source_id:selected=i;break
	check(selected>=0,"ordinary source picker includes the existing prefab")
	if selected<0:await close();return
	workspace.source_picker.select(selected);workspace.find_child("OpenPrefab",true,false).pressed.emit()
	check(await settled() and server.authoritative_document().capture_asset().get_records()==source.asset.get_records(),"ordinary Open prefab imports exact signed source geometry through authority admission")
	workspace.coordinates[0].value=5;workspace.coordinates[1].value=0;workspace.coordinates[2].value=0;workspace.apply()
	check(await settled() and server.authoritative_document().document.get_cell(Vector3i(5,0,0))!=0,"ordinary block Apply commits on the authority and updates the complete workspace")
	workspace.find_child("Undo",true,false).pressed.emit();check(await settled(),"ordinary shared Undo completes")
	workspace.find_child("Redo",true,false).pressed.emit();check(await settled(),"ordinary shared Redo completes")
	selected=-1
	for i:int in workspace.objects.item_count:
		if workspace.objects.get_item_metadata(i)=="furniture/table/v1":selected=i;break
	check(selected>=0,"the full shared workspace discovers the real attached-model catalog")
	workspace.objects.select(selected);workspace.coordinates[0].value=4;workspace.coordinates[1].value=1;workspace.coordinates[2].value=3;workspace.add_object()
	check(await settled() and server.authoritative_document().capture_asset().get_model_attachments().size()==1,"ordinary model insertion commits the actual mesh identity and transform")
	workspace.variant_name.text="M05 shared doorway workshop";workspace.save_variant()
	check(await settled() and workspace.last_saved!=null,"ordinary Save variant creates and receives one verified definition")
	if workspace.last_saved==null or failures:await close();return
	var asset:Resource=workspace.last_saved
	check(authority.prefab_library.assets.size()==1 and game.prefab_library.assets.is_empty(),"variant publication writes only the host's owned fixture library")
	var at:=Vector3i(game.player.position.floor())+Vector3i(0,12,8)
	var origin:=at-Vector3i(8,1,8);var size:=Vector3i(24,12,24)
	var inventory:RefCounted=authority.player_hud.inventory
	var recipe:Dictionary=ClassDB.instantiate("NativePrefabPlacement").compile_costs(asset,authority.construction_recipes())
	var supplies:PackedInt64Array=recipe.costs.duplicate()
	for i:int in range(1,supplies.size(),2):supplies[i]*=2
	check(inventory.grant_items(supplies,inventory.snapshot().revision).ok,"host fixture funds two copies of the actual native recipe within normal stack/slot limits")
	var key:="furniture/table/v1";var models:Dictionary={key:authority.structures.model(key)}
	check(server.configure_site(authority.structures.blocks,models,inventory,origin,size,authority.construction_recipes(),authority.construction_protections,authority.construction_site_ready).ok and await settled(),"host grants one bounded site and its material inventory")
	var personal_inventory:RefCounted=game.player_hud.inventory
	if not personal_inventory.can_afford(PackedInt64Array([4,1]),personal_inventory.snapshot().revision).ok:
		check(personal_inventory.grant(4,1,personal_inventory.snapshot().revision).ok,"read-only fixture supplies the ordinary owned assembly tool")
	game.player_hud.refresh()
	workspace.place_variant();await process_frame
	check(game.structure_prefab_index>=0 and game.structure_prefabs[game.structure_prefab_index].get_meta("tf_variant_id","")==asset.get_meta("tf_variant_id"),"ordinary Place hands the received variant to the real Construction tool")
	if game.structure_prefab_index<0:print("M05_PREVIEW_REFUSAL ",workspace.feedback.text);await close();return
	# The actual camera ray targets an owned RAM-only anchor in the granted site.
	var anchor:=at-Vector3i.UP
	authority.structures.blocks.set_cells(PackedInt32Array([anchor.x,anchor.y,anchor.z,65]))
	game.structures.blocks.set_cells(PackedInt32Array([anchor.x,anchor.y,anchor.z,65]));game.structures.blocks.flush_bakes()
	game.camera.global_position=Vector3(anchor)+Vector3(.5,3,.5);game.camera.look_at(Vector3(anchor)+Vector3(.5,.5,.5),Vector3.FORWARD)
	game.structure_rotation=1;game.app_focused=true;Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	for i:int in 5:await physics_frame
	game.camera.global_position=Vector3(anchor)+Vector3(.5,3,.5);game.camera.look_at(Vector3(anchor)+Vector3(.5,.5,.5),Vector3.FORWARD)
	var hit:Dictionary=game._structure_target(false)
	check(not hit.is_empty() and hit.get("target")==at,"ordinary Construction camera ray resolves the intended shared placement cell")
	if hit.is_empty():print("M05_RAY_FIXTURE ",{"anchor":anchor,"cell":game.structures.blocks.get_cell(anchor),"camera":game.camera.global_position,"gameplay":game.construction_inventory.gameplay});await close();return
	var before:PackedByteArray=game.player_hud.inventory.capture_storage_snapshot()
	var material_revision:int=inventory.snapshot().revision
	game._edit_structure(false)
	var deadline:=Time.get_ticks_msec()+15000
	while (server._placement._outcomes.is_empty() or server._placement.busy() or not client._intent.is_empty()) and Time.get_ticks_msec()<deadline:await process_frame
	check(await settled() and server._placement._outcomes.size()==1 and server._placement._outcomes.values()[0].status=="placed","ordinary Construction input reaches one terminal paid authority placement")
	if server._placement._outcomes.is_empty():print("M05_PLACEMENT_REFUSAL ",game.recent_action_messages.slice(-3));await close();return
	if server._placement._outcomes.values()[0].status!="placed":print("M05_PLACEMENT_REFUSAL ",server._placement._outcomes.values()[0].reason);await close();return
	check(inventory.snapshot().revision==material_revision+1 and inventory.can_afford(recipe.costs,inventory.snapshot().revision).ok and not inventory.can_afford(supplies,inventory.snapshot().revision).ok,"accepted Construction charges one exact host recipe")
	var live:Node3D=game.structures.model(key);var version:Dictionary=live.placement_patch_state();var host:Node3D=models[key];var host_version:Dictionary=host.placement_patch_state()
	var actual:PackedByteArray=live.capture_placement_patch(origin,size,version.revision,version.owner)
	check(live.placement_patch_members(actual).ids.size()==1 and actual==host.capture_placement_patch(origin,size,host_version.revision,host_version.owner),"actual client world contains the exact authoritative model IDs and rotated transforms")
	check(game.player_hud.inventory.capture_storage_snapshot()==before and client.materials_view().capture_storage_snapshot()==inventory.capture_storage_snapshot(),"Construction preserves client personal materials and shows the exact charged host balance")
	await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image();image.resize(960,540,Image.INTERPOLATE_LANCZOS)
	var jpg:=image.save_jpg_to_buffer(.55)
	check(jpg.size()<=128*1024,"rendered placement evidence fits the frozen image bound")
	if jpg.size()<=128*1024:FileAccess.open(output.path_join("placed.jpg"),FileAccess.WRITE).store_buffer(jpg)
	await close()
func close()->void:
	if client!=null:client.leave()
	if server!=null:server.leave()
	for entry:Dictionary in scopes:
		entry.service.deactivate();entry.scope._revoke();entry.context.saves.release_owners(["example.shared_building"])
		for key:String in entry.context.packages._providers.keys():
			if entry.context.packages._providers[key].module=="example.shared_building":entry.context.packages._providers.erase(key)
	scopes.clear()
	if server_context!=null:server_context.close()
	if authority!=null:authority.free()
	if game!=null:
		game.shutdown_requested=true;await game.terrain.shutdown_after_edits();game.free();game=null
	await process_frame;await process_frame
	print("SHARED_BUILDING_WORLD checks=",checks," failures=",failures)
	quit(int(failures>0))
