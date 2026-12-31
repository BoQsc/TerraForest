# SPDX-License-Identifier: 0BSD
extends SceneTree
var game:Node
var checks:=0
var failures:=0
var capture_bytes:=0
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
	var player_hud:CanvasLayer
	var structure_material:=0
class PreviewItems extends RefCounted:
	signal changed()
	const Items=preload("res://addons/player_runtime/item_catalog.gd")
	var definitions:Dictionary={}
	func names(_active_only:bool=false)->Dictionary:
		var result:Dictionary={}
		for item:int in definitions:result[item]=definitions[item].name
		return result
	func stack_limit(item:int)->int:return Items.stack_limit(item)
	func can_use(_item:int)->bool:return false
	func mesh_for(_item:int)->Mesh:return null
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
	if name in ["spawn_catalog","bag_catalog","shapes_catalog","spawn_pack","bag_middle","bag_bottom","shapes_bottom","spawn_bottom"]:
		var bytes:=root.get_texture().get_image().save_jpg_to_buffer(0.85)
		if "--catalog-only" in OS.get_cmdline_user_args() and not check(capture_bytes+bytes.size()<=1536*1024,"catalog image output stays within 1.5 MiB"):return
		capture_bytes+=bytes.size();var file:=FileAccess.open(evidence.path_join(name+".jpg"),FileAccess.WRITE);file.store_buffer(bytes)
	else:root.get_texture().get_image().save_png(evidence.path_join(name+".png"))
func layout_frames()->void:
	for frame in 4:await process_frame
func wheel(control:Control)->void:
	var point:=control.get_global_rect().get_center()
	var motion:=InputEventMouseMotion.new();motion.position=point;motion.global_position=point;root.push_input(motion,true)
	for pressed:bool in [true,false]:
		var event:=InputEventMouseButton.new();event.button_index=MOUSE_BUTTON_WHEEL_DOWN;event.position=point;event.global_position=point;event.pressed=pressed;root.push_input(event,true)
	await layout_frames()
func scrolling_checks(hud:CanvasLayer,catalog:RefCounted,title:String,image_prefix:String)->void:
	await layout_frames()
	var packs:HBoxContainer=catalog.pack_selector
	var scroll:ScrollContainer=packs.result_scroll
	var panel:Rect2=hud.developer_panel.get_global_rect()
	var frame:Rect2=packs.result_frame.get_global_rect();var view:Rect2=scroll.get_global_rect()
	check(panel.encloses(frame) and panel.end.y-frame.end.y>=17,title+" result frame keeps a permanent bottom gutter inside the window")
	check(view.position.x-frame.position.x>=11 and view.position.y-frame.position.y>=11 and frame.end.y-view.end.y>=11,title+" content clips inside an inset result well")
	check(scroll.get_v_scroll_bar().is_visible_in_tree() and scroll.size.y>100,title+" has a visible scrollbar and a usable bounded viewport")
	var search_position:Vector2=catalog.search.global_position;var all_position:Vector2=packs.buttons[""].global_position
	var heading:Control=hud.developer_pages[title].get_node("DeveloperPagePadding/DeveloperPageBody").get_child(0)
	var heading_position:Vector2=heading.global_position
	check(scroll.get_v_scroll_bar().max_value>scroll.get_v_scroll_bar().page,title+" overflowing fixtures require scrolling")
	await wheel(scroll)
	check(scroll.scroll_vertical>0,title+" actual mouse-wheel input scrolls its results")
	check(catalog.search.global_position==search_position and packs.buttons[""].global_position==all_position and heading.global_position==heading_position,title+" heading, filters and pack navigation stay fixed while scrolling")
	if image_prefix=="bag":await capture("bag_middle")
	scroll.scroll_vertical=1000000;await layout_frames()
	var grid:GridContainer=catalog.entries.values()[0].get_parent()
	var last:Control
	for tile:Control in grid.get_children():
		if tile.visible:last=tile
	check(last!=null and scroll.get_global_rect().grow(0.5).encloses(last.get_global_rect()),title+" final row is fully reachable inside the viewport")
	await capture(image_prefix+"_bottom")
	var result_offset:=scroll.scroll_vertical
	packs.pack_scroll.scroll_vertical=1000000;await layout_frames()
	check(scroll.scroll_vertical==result_offset and packs.buttons[""].global_position==all_position,title+" pack scrolling cannot move results or the All button")
	var last_pack:Control=packs.pack_list.get_child(packs.pack_list.get_child_count()-1)
	check(packs.pack_scroll.get_global_rect().grow(0.5).encloses(last_pack.get_global_rect()),title+" final pack button stays reachable")
	packs.pack_scroll.scroll_vertical=0;scroll.scroll_vertical=0;await layout_frames()
	var original_size:Vector2=hud.developer_panel.size
	hud.developer_panel.size=Vector2(original_size.x,540);await layout_frames()
	check(hud.developer_panel.get_global_rect().encloses(packs.result_frame.get_global_rect()) and packs.result_scroll.size.y>80,title+" compact window keeps the result frame inside its border")
	hud.developer_panel.size=original_size;await layout_frames()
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
	check(spawner.entries.size()==session.packs.vehicles.size()+2 and spawner.entries.has("zombie") and spawner.entries.has("zombie_r4") and spawner.entries.has(default_kind),"grid has Zombie A, legacy R4 and one tile per registered vehicle")
	check(spawner.grid.columns==3 and spawner.entries.values().all(func(tile):return tile.icon!=null and tile.get_parent()==spawner.grid),"all tiles share the three-column grid and cached images")
	check(root.gui_get_focus_owner()==spawner.search,"opening the catalog focuses search immediately")
	check(spawner.pack_selector.selected.is_empty(),"spawn catalog defaults to All packs")
	spawner.pack_selector.select_pack("terraforest.actors")
	check(spawner.entries.zombie.visible and not spawner.entries[default_kind].visible,"Actors pack filters out vehicle tiles")
	spawner.category.select(1);spawner.filter_entries();check(spawner.empty.visible,"pack and category filters combine")
	spawner.pack_selector.select_pack("");spawner.category.select(0);spawner.filter_entries()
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
	extra.name="Catalog probe";extra.module="example.catalog_probe";extra.icon="missing_optional_icon.png";session.packs.vehicles[extra_kind]=extra;session.catalog_changed.emit()
	check(spawner.entries.has(extra_kind) and spawner.entries[extra_kind].icon!=null and not spawner.entries[extra_kind].visible,"live catalog addition gets a fallback image and preserves the current filter")
	extra.icon="res://addons/player_runtime/art/coins.svg";session.catalog_changed.emit()
	check(spawner.entries[extra_kind].icon==load(extra.icon),"provider-supplied catalog image replaces the generic fallback")
	check(spawner.entries[default_kind]==original_tile and spawner.entries.zombie.icon==original_icon,"catalog notifications reuse existing tiles and cached fallback images")
	spawner.pack_selector.select_pack(extra.module)
	check(spawner.pack_selector.selected==extra.module,"live vehicle provider publishes its own selectable pack")
	spawner.search.text="probe";spawner.filter_entries();session.packs.vehicles.erase(extra_kind);session.catalog_changed.emit()
	check(not spawner.entries.has(extra_kind) and spawner.empty.visible,"live removal withdraws the tile and updates the empty state")
	check(spawner.pack_selector.selected.is_empty() and not spawner.pack_selector.buttons.has(extra.module),"removing the selected vehicle pack falls back to All")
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
	var hud=preload("res://addons/player_runtime/player_hud.gd").new();host.add_child(hud);host.player_hud=hud
	var items:=PreviewItems.new();hud.addon_catalog=items
	var menu=preload("res://addons/player_runtime/session_menu.gd").new()
	var pages:Dictionary={"Dev Bag":VBoxContainer.new(),"Dev Shapes":VBoxContainer.new(),"Dev Spawner":VBoxContainer.new()}
	var staging:=VBoxContainer.new();host.add_child(staging)
	for page:Control in pages.values():staging.add_child(page)
	menu.dev_bag=preload("res://addons/player_runtime/developer_bag.gd").new();menu.dev_bag.build(host,menu,menu.padded_developer_page(pages["Dev Bag"]))
	menu.dev_shapes=preload("res://addons/player_runtime/developer_shapes.gd").new();menu.dev_shapes.build(host,menu,menu.padded_developer_page(pages["Dev Shapes"]))
	menu.spawner=preload("res://addons/player_runtime/developer_spawn.gd").new()
	menu.spawner.build(host,menu,menu.padded_developer_page(pages["Dev Spawner"]))
	hud.mount_developer_pages(menu,pages);hud.show_developer_page("Dev Spawner")
	staging.free()
	for frame in 4:await process_frame
	check(menu.spawner.grid.is_visible_in_tree() and menu.spawner.entries.size()==3,"production inventory shell renders Zombie, Ranger and Rowboat catalog tiles")
	check(root.gui_get_focus_owner()==menu.spawner.search,"rendered catalog search owns keyboard focus")
	check(host.world_vehicle.packs.scenes.is_empty() and pages["Dev Spawner"].find_children("*","SubViewport",true,false).is_empty(),"spawn catalog preview loads no vehicle scenes and uses no live 3D thumbnails")
	await capture("spawn_catalog")
	menu.spawner.pack_selector.select_pack("example.boats");await process_frame
	check(menu.spawner.entries.has("example.boats.rowboat.v1") and menu.spawner.entries["example.boats.rowboat.v1"].visible and not menu.spawner.entries.zombie.visible,"boat pack displays only its associated spawn")
	await capture("spawn_pack");menu.spawner.pack_selector.select_pack("")
	if "--scroll-layout" in OS.get_cmdline_user_args():
		for i in 18:
			var definition:Dictionary=host.world_vehicle.packs.vehicles[host.world_vehicle.Packs.DEFAULT].duplicate();definition.name="Scroll fixture %02d"%i;definition.module="test.scroll_catalog"
			host.world_vehicle.packs.vehicles["test.scroll.%02d"%i]=definition
		host.world_vehicle.catalog_changed.emit();await scrolling_checks(hud,menu.spawner,"Dev Spawner","spawn")
		for id:String in host.world_vehicle.packs.vehicles.keys():
			if id.begins_with("test.scroll."):host.world_vehicle.packs.vehicles.erase(id)
		host.world_vehicle.catalog_changed.emit()
	hud.show_developer_page("Dev Bag");await process_frame
	var bag:RefCounted=menu.dev_bag
	check(bag.pack_selector.selected.is_empty(),"bag defaults to All packs")
	check(bag.pack_selector.pack_scroll.custom_minimum_size.y<=360 and bag.pack_selector.pack_list.get_child_count()==bag.pack_selector.buttons.size()-1,"long pack lists use a bounded independent scroller with All outside it")
	check(bag.pack_selector.pack_list.get_child(0)==bag.pack_selector.buttons["builtin"],"base-game pack stays first below All")
	var object_pack:=""
	for item:int in bag.item_packs:
		if bag.item_packs[item]!="builtin":object_pack=bag.item_packs[item];break
	if check(not object_pack.is_empty(),"bag exposes the discovered object packs"):
		bag.pack_selector.select_pack(object_pack)
		check(bag.entries.keys().all(func(item):return not bag.entries[item].visible or bag.item_packs[item]==object_pack),"object pack selection filters the carried-object tiles")
		bag.category.select(1);bag.filter_items();check(bag.empty.visible,"object pack combines with item category filtering")
		bag.category.select(0);bag.pack_selector.select_pack("");bag.filter_items()
	var item_id:int=preload("res://addons/tf_gameplay/item_provider.gd").native_id("example.catalog_probe.item")
	items.definitions[item_id]={"name":"Pack probe item","module":"example.catalog_probe"};items.changed.emit()
	check(bag.pack_selector.buttons.has("example.catalog_probe"),"live addon items publish their source pack")
	bag.pack_selector.select_pack("example.catalog_probe")
	check(bag.entries[item_id].visible and not bag.entries[1].visible,"addon item pack excludes base items")
	items.definitions.clear();items.changed.emit();await process_frame
	check(bag.pack_selector.selected.is_empty() and not bag.pack_selector.buttons.has("example.catalog_probe"),"removing the selected item pack returns to All")
	await capture("bag_catalog")
	if "--scroll-layout" in OS.get_cmdline_user_args():await scrolling_checks(hud,bag,"Dev Bag","bag")
	hud.show_developer_page("Dev Shapes");await process_frame
	var shapes:RefCounted=menu.dev_shapes
	check(shapes.pack_selector.buttons.size()==2 and shapes.pack_selector.buttons.has("builtin"),"native shapes expose All and their real base-game pack")
	shapes.pack_selector.select_pack("builtin")
	check(shapes.entries.values().all(func(tile):return tile.visible),"base shape pack preserves the complete native catalog")
	shapes.search.text="Slab";shapes.filter_shapes();check(shapes.entries[2].visible and not shapes.entries[1].visible,"shape search combines with its pack selection")
	shapes.search.clear();shapes.filter_shapes();shapes.pack_selector.select_pack("")
	await capture("shapes_catalog")
	if "--scroll-layout" in OS.get_cmdline_user_args():await scrolling_checks(hud,shapes,"Dev Shapes","shapes")
	menu.free();host.free();await process_frame;await process_frame
	print("DEVELOPER_VEHICLE_SPAWN checks=",checks," failures=",failures);quit(1 if failures else 0)
func finish()->void:
	game.shutdown_requested=true;await game.terrain.shutdown_after_edits();game.free();await process_frame;await process_frame
	print("DEVELOPER_VEHICLE_SPAWN checks=",checks," failures=",failures);quit(1 if failures else 0)
