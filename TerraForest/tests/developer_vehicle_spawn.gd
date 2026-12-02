# SPDX-License-Identifier: 0BSD
extends SceneTree
var game:Node
var checks:=0
var failures:=0
var evidence:="res://reports/developer_vehicle_spawn"
class PreviewVehicles extends Node:
	signal catalog_changed()
	const Packs=preload("res://addons/tf_vehicles/vehicle_catalog.gd")
	var packs=Packs.new()
class PreviewZombies extends Node:
	const LIMIT=6
	var residents:Array=[]
class PreviewWorld extends Node:
	var world_vehicle:Node
	var zombies:Node
func _initialize()->void:
	var arguments:=OS.get_cmdline_user_args()
	for flag:String in ["--vehicle-fleet","--gameplay-construction"]:
		if not flag in arguments:arguments.append(flag)
	ProjectSettings.set_setting("terraforest/session_arguments",arguments)
	run.call_deferred()
func check(ok:bool,label:String)->bool:
	checks+=1
	if not ok:failures+=1
	print("PASS " if ok else "FAIL ",label);return ok
func wait_for(predicate:Callable,seconds:int=10)->bool:
	var deadline:=Time.get_ticks_msec()+seconds*1000
	while not predicate.call() and Time.get_ticks_msec()<deadline:await process_frame
	return predicate.call()
func capture(name:String)->void:
	if DisplayServer.get_name()=="headless" or "--no-captures" in OS.get_cmdline_user_args():return
	await process_frame;await RenderingServer.frame_post_draw
	if name=="spawn_catalog":root.get_texture().get_image().save_jpg(evidence.path_join(name+".jpg"),0.9)
	else:root.get_texture().get_image().save_png(evidence.path_join(name+".png"))
func run()->void:
	for argument:String in OS.get_cmdline_user_args():
		if argument.begins_with("--vehicle-spawn-evidence="):evidence=argument.trim_prefix("--vehicle-spawn-evidence=")
		if argument.begins_with("--check-evidence-dir="):evidence=argument.trim_prefix("--check-evidence-dir=")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(evidence))
	if "--catalog-only" in OS.get_cmdline_user_args():await catalog_preview();return
	game=load("res://demo/world.tscn").instantiate();game.temporary_world=true;game.background_fps=60;game.player_view.settings_path="";game.zombies.population_enabled=false;root.add_child(game)
	if not check(await wait_for(func():return not game.loading_active and not game.needs_floor_spawn,50),"playable forest and player floor ready"):await finish();return
	game.set_physics_process(false);game._clear_motion();game.app_focused=true;game.fly=false
	var session=game.world_vehicle;var menu=game.session_menu
	check(session.fleet_enabled and not menu.developer,"fixture starts in ordinary gameplay without entering development mode")
	menu.set_open(true);menu.show_page("Dev Spawner")
	var spawner:RefCounted=menu.spawner
	var default_kind:String=session.Packs.DEFAULT
	check(spawner.entries.size()==session.packs.vehicles.size()+1 and spawner.entries.has("zombie") and spawner.entries.has(default_kind),"grid has one creature tile and one tile per registered vehicle")
	check(spawner.grid.columns==3 and spawner.entries.values().all(func(tile):return tile.icon!=null and tile.get_parent()==spawner.grid),"all tiles share the three-column grid and cached images")
	check(root.gui_get_focus_owner()==spawner.search,"opening the catalog focuses search immediately")
	var scene_count:int=session.packs.scenes.size();var requested_count:int=session.packs.requested.size()
	spawner.search.text="  ZOM BIE  ";spawner.filter_entries()
	check(spawner.entries.zombie.visible and not spawner.entries[default_kind].visible,"trimmed case-insensitive search requires every term")
	spawner.category.select(1);spawner.filter_entries()
	check(spawner.empty.visible,"vehicle filter combines with creature search and reports no matches")
	spawner.search.clear();spawner.filter_entries()
	check(not spawner.entries.zombie.visible and spawner.entries[default_kind].visible,"Vehicles filter shows the actual registered vehicle tiles")
	spawner.category.select(2);spawner.filter_entries()
	check(spawner.entries.zombie.visible and not spawner.entries[default_kind].visible,"Creatures filter shows the existing zombie")
	spawner.category.select(0);spawner.search.text=default_kind.to_upper();spawner.filter_entries()
	check(spawner.entries[default_kind].visible and not spawner.entries.zombie.visible,"search accepts the stable provider ID")
	var original_tile:Button=spawner.entries[default_kind];var original_icon:Texture2D=spawner.entries.zombie.icon
	var extra:Dictionary=session.packs.vehicles[default_kind].duplicate();var extra_kind:="test.catalog.vehicle"
	extra.name="Catalog probe";extra.icon="missing_optional_icon.png";session.packs.vehicles[extra_kind]=extra;session.catalog_changed.emit()
	check(spawner.entries.has(extra_kind) and spawner.entries[extra_kind].icon!=null and not spawner.entries[extra_kind].visible,"live catalog addition gets a fallback image and preserves the current filter")
	extra.icon="res://addons/player_runtime/art/coins.svg";session.catalog_changed.emit()
	check(spawner.entries[extra_kind].icon==load(extra.icon),"provider-supplied catalog image replaces the generic fallback")
	check(spawner.entries[default_kind]==original_tile and spawner.entries.zombie.icon==original_icon,"catalog notifications reuse existing tiles and cached fallback images")
	spawner.search.text="probe";spawner.filter_entries();session.packs.vehicles.erase(extra_kind);session.catalog_changed.emit()
	check(not spawner.entries.has(extra_kind) and spawner.empty.visible,"live removal withdraws the tile and updates the empty state")
	check(session.packs.scenes.size()==scene_count and session.packs.requested.size()==requested_count and menu.developer_pages["Dev Spawner"].find_children("*","SubViewport",true,false).is_empty(),"catalog browsing never requests vehicle scenes or creates preview viewports")
	spawner.search.clear();spawner.filter_entries()
	spawner.vehicle_busy=true;spawner.busy_kind=default_kind;spawner.refresh()
	check(spawner.entries[default_kind].disabled and spawner.entries[default_kind].text.contains("Loading"),"loading disables duplicate vehicle requests and labels the busy tile")
	spawner.vehicle_busy=false;spawner.busy_kind="";spawner.refresh()
	await capture("spawn_catalog")
	var before:int=session.fleet.statistics().records
	game.camera.rotation=Vector3(1.2,0,0) # Looking at sky must not reject spawning.
	session.interaction_available=func():return false # Focus/publication gates do not cancel an explicit spawn.
	menu.spawner.entries[default_kind].pressed.emit()
	check(await wait_for(func():return not menu.spawner.vehicle_busy,15),"one Dev Spawner click waits for the actual vehicle resource without requiring another key")
	print("VEHICLE_MENU_RESULT ",game._lake_notice," · ",menu.message.text)
	if not check(session.last_spawn_identity>0 and session.fleet.statistics().records==before+1,"first gameplay-mode click spawns despite sky aim and unavailable ordinary placement"):await capture("failure");await finish();return
	var id:int=session.last_spawn_identity
	check(not menu.opened and session.activation.residents.has(id) and session.activation.residents[id].visible and session.activation.residents[id].freeze,"first click immediately shows a frozen live vehicle and closes the menu")
	var car:RigidBody3D=session.activation.residents[id]
	check(not menu.developer and game.construction_inventory.gameplay,"spawning does not require or switch the player's gameplay mode")
	game.camera.look_at(car.global_position+Vector3.UP*.3);await capture("nearby_vehicle")
	before=session.fleet.statistics().records
	menu.set_open(true);menu.show_page("Dev Bag");menu.dev_bag.entries[501].pressed.emit()
	check(session.fleet.statistics().records==before and game.player_hud.inventory.snapshot().slots.any(func(row):return row.item==501) and not menu.developer,"vehicle item tile grants a real carried vehicle rather than also spawning a duplicate car")
	menu.show_page("Dev Spawner");spawner.entries.zombie.pressed.emit()
	if check(is_instance_valid(spawner.last_spawn),"creature tile spawns a real zombie on supported nearby ground: "+menu.message.text):
		var identity:int=spawner.last_spawn.get_meta("world_zombie_id",0)
		var population:RefCounted=game.zombies.population
		check(identity>0 and population.store.resident(identity).state==1,"spawned creature receives a persistent world identity")
		check(spawner.last_spawn.process_mode==Node.PROCESS_MODE_DISABLED,"spawned creature remains frozen while inventory is open")
		var saved:PackedByteArray=population.capture()
		check(population.restore(saved),"creature population snapshot restores through its existing save component")
		game.zombies.readiness=func(_bounds):return false
		var stable:PackedByteArray=population.capture();spawner.entries.zombie.pressed.emit()
		check(not is_instance_valid(spawner.last_spawn) and population.capture()==stable and menu.message.text.contains("clear, loaded ground"),"blocked creature spawn explains the failure and preserves population bytes")
	await finish()
func catalog_preview()->void:
	# Render production controls with provider metadata, independently of world bakes.
	var host:=PreviewWorld.new();root.add_child(host)
	host.world_vehicle=PreviewVehicles.new();host.add_child(host.world_vehicle)
	host.zombies=PreviewZombies.new();host.add_child(host.zombies)
	for path:String in ["res://addons/tf_ranger/module.json","res://addons/addon_boats/module.json"]:
		var manifest:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(path))
		for definition:Dictionary in manifest.providers:
			if definition.capability=="vehicle":
				definition.module=manifest.id;definition.manifest=path;host.world_vehicle.packs.vehicles[definition.id]=definition
	var hud=preload("res://addons/player_runtime/player_hud.gd").new();host.add_child(hud)
	var menu=preload("res://addons/player_runtime/session_menu.gd").new()
	var pages:Dictionary={"Dev Bag":VBoxContainer.new(),"Dev Shapes":VBoxContainer.new(),"Dev Spawner":VBoxContainer.new()}
	for page:Control in pages.values():menu.add_child(page)
	menu.spawner=preload("res://addons/player_runtime/developer_spawn.gd").new()
	menu.spawner.build(host,menu,menu.padded_developer_page(pages["Dev Spawner"]))
	hud.mount_developer_pages(menu,pages);hud.show_developer_page("Dev Spawner")
	for frame in 4:await process_frame
	check(menu.spawner.grid.is_visible_in_tree() and menu.spawner.entries.size()==3,"production inventory shell renders Zombie, Ranger and Rowboat catalog tiles")
	check(root.gui_get_focus_owner()==menu.spawner.search,"rendered catalog search owns keyboard focus")
	check(host.world_vehicle.packs.scenes.is_empty() and hud.find_children("*","SubViewport",true,false).is_empty(),"catalog preview loads no vehicle scenes and uses no live 3D thumbnails")
	await capture("spawn_catalog")
	menu.free();host.free();await process_frame;await process_frame
	print("DEVELOPER_VEHICLE_SPAWN checks=",checks," failures=",failures);quit(1 if failures else 0)
func finish()->void:
	game.shutdown_requested=true;await game.terrain.shutdown_after_edits();game.free();await process_frame;await process_frame
	print("DEVELOPER_VEHICLE_SPAWN checks=",checks," failures=",failures);quit(1 if failures else 0)
