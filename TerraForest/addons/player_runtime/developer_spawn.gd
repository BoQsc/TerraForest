# SPDX-License-Identifier: 0BSD
extends RefCounted
const TextInputFocus=preload("res://addons/player_runtime/text_input_focus.gd")
const ItemIcons=preload("res://addons/player_runtime/item_icons.gd")
const PackNavigation=preload("res://addons/player_runtime/catalog_packs.gd")
# Original code-built catalog silhouettes; generated icon images are CC0-1.0.
const FALLBACK_SVG={
	"zombie":'<svg xmlns="http://www.w3.org/2000/svg" width="96" height="96" viewBox="0 0 96 96"><rect x="3" y="3" width="90" height="90" rx="18" fill="#253b35"/><circle cx="48" cy="29" r="13" fill="#b2cf9a"/><path d="M34 45h28l13 22-10 6-10-16v28H41V57L29 73l-9-7z" fill="#b2cf9a"/><path d="M40 26h6v4h-6m12-4h6v4h-6m-10 6h12v3H42" fill="#253b35"/></svg>',
	"vehicle":'<svg xmlns="http://www.w3.org/2000/svg" width="96" height="96" viewBox="0 0 96 96"><rect x="3" y="3" width="90" height="90" rx="18" fill="#293b4a"/><path d="M28 27h36l12 23 7 6v16H13V56l7-6zm6 7-8 17h44l-9-17z" fill="#b8d5e8"/><rect x="19" y="64" width="13" height="15" rx="5" fill="#b8d5e8"/><rect x="64" y="64" width="13" height="15" rx="5" fill="#b8d5e8"/><path d="M20 58h13v6H20m43-6h13v6H63" fill="#293b4a"/></svg>'
}
static var fallback_icons:Dictionary={}
var game:Node
var menu:CanvasLayer
var status:Label
var entries:Dictionary={}
var catalog:Dictionary={}
var search:LineEdit
var category:OptionButton
var grid:GridContainer
var summary:Label
var empty:Label
var diagnostics:VBoxContainer
var last_spawn:CharacterBody3D
var vehicle_busy:=false
var busy_kind:=""
var pack_selector:PackNavigation
func build(host:Node,session:CanvasLayer,parent:VBoxContainer)->void:
	game=host;menu=session
	menu.label(parent,"Dev Spawner").add_theme_font_size_override("font_size",24)
	menu.label(parent,"Click a creature or vehicle to spawn it nearby. Spawned residents are saved with the world. Carried items belong in Dev Bag.")
	pack_selector=PackNavigation.new();parent.add_child(pack_selector);parent=pack_selector.content
	var filters:=HBoxContainer.new();parent.add_child(filters)
	search=LineEdit.new();TextInputFocus.configure(search);search.placeholder_text="Search creatures and vehicles…";search.clear_button_enabled=true;search.size_flags_horizontal=Control.SIZE_EXPAND_FILL;filters.add_child(search)
	category=OptionButton.new()
	for title:String in ["All","Vehicles","Creatures"]:category.add_item(title)
	filters.add_child(category)
	summary=menu.label(parent,"")
	var results:VBoxContainer=pack_selector.create_results()
	grid=GridContainer.new();grid.columns=3;grid.add_theme_constant_override("h_separation",10);grid.add_theme_constant_override("v_separation",10);results.add_child(grid)
	catalog["zombie"]={"name":"Zombie","category":2,"source":"creature","pack":"terraforest.actors"}
	entries["zombie"]=_tile("Zombie","Creature",_fallback_icon("zombie"),spawn_zombie)
	entries.zombie.tooltip_text="Spawn one zombie on clear nearby ground. The active population limit still applies."
	empty=menu.label(results,"No matching spawns. Clear the search or choose another category.")
	status=menu.label(parent,"")
	menu.label(parent,"Zombies use normal awareness, combat, anatomy and corpse storage. The six-active-zombie limit still applies. Resume to let creatures move and react.")
	diagnostics=VBoxContainer.new();results.add_child(diagnostics)
	search.text_changed.connect(func(_value:String):filter_entries());category.item_selected.connect(func(_index:int):filter_entries())
	pack_selector.selection_changed.connect(filter_entries)
	game.world_vehicle.catalog_changed.connect(_refresh_vehicles)
	_refresh_vehicles();refresh()
func _tile(title:String,subtitle:String,icon:Texture2D,action:Callable)->Button:
	var tile:=Button.new();tile.custom_minimum_size=Vector2(0,112);tile.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	tile.text=title+"\n"+subtitle;tile.icon=icon;tile.expand_icon=true;tile.add_theme_constant_override("icon_max_width",72);tile.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	tile.pressed.connect(action);grid.add_child(tile);return tile
static func _fallback_icon(kind:String)->Texture2D:
	if not fallback_icons.has(kind):
		var image:=Image.new();image.load_svg_from_string(FALLBACK_SVG[kind]);fallback_icons[kind]=ImageTexture.create_from_image(image)
	return fallback_icons[kind]
func _vehicle_icon(kind:String,definition:Dictionary)->Texture2D:
	var path:Variant=definition.get("icon","")
	if path is String and not path.is_empty():
		if game.world_vehicle.packs.Host.Manifest.local_path(path):path=str(definition.get("manifest","")).get_base_dir().path_join(path)
		if ResourceLoader.exists(path,"Texture2D"):
			var texture:=load(path) as Texture2D
			if texture!=null:return texture
	return ItemIcons.texture(501) if kind==game.world_vehicle.Packs.DEFAULT else _fallback_icon("vehicle")
func _refresh_vehicles()->void:
	var vehicles:Dictionary=game.world_vehicle.packs.vehicles
	for kind:String in catalog.keys():
		if catalog[kind].category==1 and not vehicles.has(kind):
			grid.remove_child(entries[kind]);entries[kind].queue_free();entries.erase(kind);catalog.erase(kind)
	var kinds:Array=vehicles.keys();kinds.sort()
	for kind:String in kinds:
		var definition:Dictionary=vehicles[kind]
		catalog[kind]={"name":definition.name,"category":1,"source":definition.get("module",""),"pack":definition.get("module","builtin")}
		if not entries.has(kind):entries[kind]=_tile(definition.name,"Vehicle",_vehicle_icon(kind,definition),spawn_vehicle.bind(kind))
		else:entries[kind].icon=_vehicle_icon(kind,definition)
		grid.move_child(entries[kind],kinds.find(kind)+1)
	for child:Node in diagnostics.get_children():diagnostics.remove_child(child);child.queue_free()
	for problem:String in game.world_vehicle.packs.errors:menu.label(diagnostics,problem)
	for problem:Dictionary in game.world_vehicle.packs.registry.diagnostics:menu.label(diagnostics,str(problem.get("path",problem.get("module","content")))+": "+str(problem.get("reason","Unavailable")))
	var packs:Dictionary={}
	for entry:Dictionary in catalog.values():packs[entry.pack]=PackNavigation.module_name(entry.pack) if entry.pack!="builtin" else "TerraForest"
	pack_selector.set_packs(packs);_refresh_spawn_state();filter_entries()
func _refresh_spawn_state()->void:
	for kind:String in catalog:
		if catalog[kind].category!=1:continue
		var unavailable:bool=game.world_vehicle.packs.unavailable(kind)
		entries[kind].disabled=vehicle_busy or unavailable
		entries[kind].text=catalog[kind].name+"\n"+("Loading…" if kind==busy_kind else ("Unavailable" if unavailable else "Vehicle"))
		entries[kind].tooltip_text="Vehicle model is unavailable." if unavailable else "Spawn one live vehicle nearby. No aiming required."
func filter_entries()->void:
	var query:=search.text.strip_edges().to_lower();var matches:=0
	for kind:String in catalog:
		var entry:Dictionary=catalog[kind]
		var haystack:String=(entry.name+" "+kind+" "+str(entry.source)).to_lower()
		var found:bool=pack_selector.accepts(entry.pack) and (category.selected==0 or category.selected==entry.category)
		for term:String in query.split(" ",false):found=found and haystack.contains(term)
		entries[kind].visible=found
		if found:matches+=1
	empty.visible=matches==0;summary.text="%d / %d spawns · Click to spawn nearby"%[matches,catalog.size()]
func refresh()->void:
	_refresh_spawn_state();filter_entries()
	status.text="Active zombies: %d / %d"%[game.zombies.residents.size(),game.zombies.LIMIT]
func spawn_vehicle(kind:String="")->void:
	if vehicle_busy or game.loading_active or game.shutdown_requested:return
	if kind.is_empty():kind=game.world_vehicle.Packs.DEFAULT
	if not game.world_vehicle.packs.vehicles.has(kind):menu.message.text="Vehicle is no longer available.";return
	vehicle_busy=true;busy_kind=kind;_refresh_spawn_state();menu.set_open(false)
	game.world_vehicle.request_scene(kind)
	if not game.world_vehicle.scene_ready(kind):game._show_lake_notice("Loading vehicle model…")
	while is_instance_valid(game) and not game.shutdown_requested and not game.world_vehicle.scene_ready(kind):
		if game.world_vehicle.packs.unavailable(kind):
			vehicle_busy=false;busy_kind="";_refresh_spawn_state();menu.show_page("Dev Spawner");menu.message.text="Vehicle model could not be loaded.";return
		await game.get_tree().process_frame
	if not is_instance_valid(game) or game.shutdown_requested:return
	var message:String=game.world_vehicle.spawn_requested(game,kind)
	vehicle_busy=false;busy_kind="";_refresh_spawn_state()
	if game.world_vehicle.last_spawn_identity==0:menu.show_page("Dev Spawner");menu.message.text=message
	game._show_lake_notice(message)
func spawn_zombie()->void:
	last_spawn=null
	if game.loading_active or game.shutdown_requested or game.terrain.pending_edit or game.world_vehicle.driving:
		menu.message.text="Spawn on foot after the current world edit or loading finishes.";return
	var host:Node3D=game.zombies
	if host.residents.size()>=host.LIMIT:
		menu.message.text="All six active zombie slots are occupied. Move away from this group or defeat a zombie before spawning another.";refresh();return
	var forward:Vector3=-game.player.global_basis.z;forward.y=0;forward=forward.normalized()
	var point:=Vector3.INF
	for distance:float in [4.0,6.0,8.0]:
		for angle:float in [0.0,-0.5,0.5,-1.0,1.0]:
			point=host.supported_point(game.player.global_position+forward.rotated(Vector3.UP,angle)*distance)
			if point.is_finite():break
		if point.is_finite():break
	if not point.is_finite():menu.message.text="No clear, loaded ground nearby. Move to an open, dry area and try again.";return
	var population:RefCounted=host.population
	if population==null or not population.store.initialize(game.terrain.backend.world_seed,game._initial_generation_spawn):
		menu.message.text="World population storage is unavailable.";return
	if population.store.statistics().slots>=2756:menu.message.text="This world has reached its 256 additional developer-zombie limit.";return
	var was_enabled:bool=host.enabled;host.enabled=true
	var zombie:CharacterBody3D=host.spawn_at(point)
	if zombie==null:host.enabled=was_enabled;menu.message.text="Zombie placement changed; try again on clear ground.";return
	var identity:int=population.store.add_resident(zombie.global_position,zombie.global_rotation.y,zombie.anatomy.capture_vitals())
	if identity==0:
		host._retire(host.residents.find(zombie));host.enabled=was_enabled;menu.message.text="Could not save the new zombie; no entity was kept.";return
	zombie.set_meta("world_zombie_id",identity);zombie.died.connect(func():population.sync(zombie))
	zombie.set_simulation_available(false);zombie.set_behavior(false)
	game.player.collision_mask|=host.CHARACTER_LAYER;game.terrain.changed_since_save=true
	last_spawn=zombie;menu.message.text="Zombie spawned nearby · Resume to play · Save world to keep it";refresh()
