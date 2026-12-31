# SPDX-License-Identifier: 0BSD
extends RefCounted
const ZombieStyles=preload("res://addons/characters/runtime/zombie_style.gd")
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
const LOAD_TIMEOUT_MS:=15000
var _replicas:Dictionary={}
var _requests:Dictionary={}
var _generation:=0
var _description:Label
var _hint:Label
var pack_selector:PackNavigation
func build(host:Node,session:CanvasLayer,parent:VBoxContainer)->void:
	game=host;menu=session
	menu.label(parent,"Dev Spawner").add_theme_font_size_override("font_size",24)
	_description=menu.label(parent,"Click a creature or vehicle to spawn it nearby. Spawned residents are saved with the world. Carried items belong in Dev Bag.")
	pack_selector=PackNavigation.new();parent.add_child(pack_selector);parent=pack_selector.content
	var filters:=HBoxContainer.new();parent.add_child(filters)
	search=LineEdit.new();TextInputFocus.configure(search);search.placeholder_text="Search creatures and vehicles…";search.clear_button_enabled=true;search.size_flags_horizontal=Control.SIZE_EXPAND_FILL;filters.add_child(search)
	category=OptionButton.new()
	for title:String in ["All","Vehicles","Creatures"]:category.add_item(title)
	filters.add_child(category)
	summary=menu.label(parent,"")
	var results:VBoxContainer=pack_selector.create_results()
	grid=GridContainer.new();grid.columns=3;grid.add_theme_constant_override("h_separation",10);grid.add_theme_constant_override("v_separation",10);results.add_child(grid)
	catalog["zombie"]={"name":"Zombie A","category":2,"source":"creature","pack":"terraforest.actors"}
	catalog["zombie_r4"]={"name":"Zombie R4","category":2,"source":"creature legacy deprecated","pack":"terraforest.actors"}
	entries["zombie"]=_tile("Zombie A","World default",_fallback_icon("zombie"),spawn_zombie)
	entries["zombie_r4"]=_tile("Zombie R4","Legacy",_fallback_icon("zombie"),spawn_zombie.bind("zombie_r4"))
	entries.zombie.tooltip_text="Spawn Zombie A, the default world resident."
	entries.zombie_r4.tooltip_text="Spawn the deprecated R4 model with its original movement and reactions."
	empty=menu.label(results,"No matching spawns. Clear the search or choose another category.")
	status=menu.label(parent,"")
	_hint=menu.label(parent,"")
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
		grid.move_child(entries[kind],kinds.find(kind)+2)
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
	if game.get("motion_driver")!=null:
		_description.text="Admin spawns are placed near you and saved on the host. Carried items belong in Dev Bag."
		_hint.text="Press E beside a vehicle to drive. Zombies can pursue players on foot."
		status.text="Server decides placement and capacity."
	else:
		_description.text="Click a creature or vehicle to spawn it nearby. Spawned residents are saved with the world. Carried items belong in Dev Bag."
		_hint.text="Zombies use normal awareness, combat, anatomy and corpse storage. Resume to let creatures move and react."

func _request_shared(kind:String)->void:
	var hud:Node=game.player_hud
	if not hud.developer_allowed() or not hud.spawn_request.is_valid():return
	var result:Dictionary=hud.spawn_request.call(kind)
	status.text=result.reason
	if result.ok:hud.set_open(false)
	game._show_lake_notice(result.reason)

func _load_vehicle(kind:String)->bool:
	var deadline:=Time.get_ticks_msec()+LOAD_TIMEOUT_MS
	var generation:=_generation
	game.world_vehicle.request_scene(kind)
	while is_instance_valid(game) and game.is_inside_tree() and not game.shutdown_requested and generation==_generation:
		if game.world_vehicle.scene_ready(kind):return true
		if Time.get_ticks_msec()>=deadline or not game.world_vehicle.packs.vehicles.has(kind) or game.world_vehicle.packs.unavailable(kind):break
		await game.get_tree().process_frame
	return false

func spawn_vehicle(kind:String="")->void:
	if vehicle_busy or game.loading_active or game.shutdown_requested:return
	if kind.is_empty():kind=game.world_vehicle.Packs.DEFAULT
	if game.motion_driver!=null:_request_shared(kind);return
	if not game.world_vehicle.packs.vehicles.has(kind):menu.message.text="Vehicle is no longer available.";return
	vehicle_busy=true;busy_kind=kind;_refresh_spawn_state();menu.set_open(false)
	var loaded:=await _load_vehicle(kind)
	vehicle_busy=false;busy_kind=""
	if not is_instance_valid(game) or game.shutdown_requested:return
	_refresh_spawn_state()
	if game.motion_driver!=null:return
	if not loaded:
		menu.show_page("Dev Spawner");status.text="Vehicle model unavailable or timed out. Try again."
		menu.message.text=status.text;return
	var message:String=game.world_vehicle.spawn_requested(game,kind)
	if game.world_vehicle.last_spawn_identity==0:menu.show_page("Dev Spawner");menu.message.text=message;status.text=message
	game._show_lake_notice(message)
func spawn_zombie(kind:="zombie")->void:
	if game.motion_driver!=null:_request_shared(kind);return
	var message:=_place_zombie(game.player,-game.player.global_basis.z,kind)
	menu.message.text=message
	status.text=message

func _place_zombie(actor:CharacterBody3D,forward:Vector3,kind:="zombie")->String:
	last_spawn=null
	if game.loading_active or game.shutdown_requested or game.terrain.pending_edit or game.world_vehicle.driving:
		return "Spawn on foot after the current world edit or loading finishes."
	var host:Node3D=game.zombies
	if host.residents.size()>=mini(host.LIMIT,host.residency_limit):return "All active zombie slots are occupied."
	forward.y=0
	if forward.length_squared()<.0001:forward=-actor.global_basis.z
	forward=forward.normalized()
	var point:=Vector3.INF
	for distance:float in [4.0,6.0,8.0]:
		for angle:float in [0.0,-0.5,0.5,-1.0,1.0,-1.57,1.57,-2.35,2.35,PI]:
			var candidate:=actor.global_position+forward.rotated(Vector3.UP,angle)*distance
			point=host.supported_point(candidate)
			if not point.is_finite():
				point=host.supported_roam_point(candidate)
				if point.is_finite():point=host.supported_resident_point(point,true)
			if point.is_finite():
				for other:Node3D in host.residents:
					if other.global_position.distance_squared_to(point)<1.44:point=Vector3.INF;break
			if point.is_finite():break
		if point.is_finite():break
	if not point.is_finite():return "No clear, loaded ground nearby. Move to an open, dry area and try again."
	var population:RefCounted=host.population
	if population==null or not population.store.initialize(game.terrain.backend.world_seed,game._initial_generation_spawn):
		return "World population storage is unavailable."
	if population.store.statistics().slots>=2756:return "This world has reached its 256 additional developer-zombie limit."
	var was_enabled:bool=host.enabled;host.enabled=true
	var zombie:CharacterBody3D=host.spawn_at(point,false,true,0,0,false,kind=="zombie_r4")
	if zombie==null:host.enabled=was_enabled;return "Zombie placement changed. Try again on clear ground."
	var identity:int=population.store.add_resident(zombie.global_position,zombie.global_rotation.y,zombie.anatomy.capture_vitals())
	if identity==0:
		host._retire(host.residents.find(zombie));host.enabled=was_enabled;return "Could not save the new zombie. No entity was kept."
	if kind=="zombie_r4":population.styles.set_legacy(identity)
	zombie.set_meta("world_zombie_id",identity);zombie.died.connect(func():population.sync(zombie))
	zombie.set_simulation_available(false);zombie.set_behavior(false)
	game.player.collision_mask|=host.CHARACTER_LAYER;game.terrain.changed_since_save=true
	last_spawn=zombie
	return "Zombie spawned nearby · Save world to keep it"

func authority_spawn(state:Dictionary,kind:String,session:RefCounted)->Dictionary:
	if not session.social.is_admin(state.principal) or session.mode!="hosting":return {"ok":false,"reason":"Server admin required"}
	if not session.spawn_capacity_available():return {"ok":false,"reason":"Shared spawn limit reached"}
	if game.loading_active or game.shutdown_requested or game.terrain.pending_edit:return {"ok":false,"reason":"Wait for the current edit or load to finish"}
	if kind in ["zombie","zombie_r4"]:
		var message:=_place_zombie(state.body,state.direction,kind)
		if not is_instance_valid(last_spawn):return {"ok":false,"reason":message}
		session.publish_spawn("z%d"%last_spawn.get_meta("world_zombie_id"),kind,last_spawn.global_transform)
		return {"ok":true,"reason":"Zombie spawned nearby"}
	if vehicle_busy:return {"ok":false,"reason":"A vehicle is still loading"}
	if not game.world_vehicle.packs.vehicles.has(kind):return {"ok":false,"reason":"Vehicle unavailable on host"}
	game.world_vehicle.request_scene(kind)
	if game.world_vehicle.scene_ready(kind):return _commit_vehicle(session,state,kind)
	vehicle_busy=true;busy_kind=kind;_refresh_spawn_state()
	var player:Dictionary=session.social.players[state.principal]
	_finish_shared_vehicle.call_deferred(session,state,kind,player,player.role_revision,_generation)
	return {"ok":true,"reason":"Loading vehicle on server…"}

func _commit_vehicle(session:RefCounted,state:Dictionary,kind:String)->Dictionary:
	var vehicles:Node=game.world_vehicle
	if not vehicles.fleet_enabled and vehicles.car_identity in vehicles.occupied_vehicle_ids():return {"ok":false,"reason":"Vehicle occupied"}
	var message:String=vehicles.spawn_requested(game,kind,state.body,state.direction)
	var id:int=vehicles.last_spawn_identity
	if id==0:return {"ok":false,"reason":message}
	var body:Node3D=vehicles.activation.residents.get(id) if vehicles.fleet_enabled else vehicles.car
	session.publish_spawn("v%d"%id,kind,body.global_transform)
	return {"ok":true,"reason":"Vehicle parked nearby"}

func _finish_shared_vehicle(session:RefCounted,state:Dictionary,kind:String,player:Dictionary,revision:int,generation:int)->void:
	if generation!=_generation or not is_instance_valid(game):return
	var loaded:=await _load_vehicle(kind)
	if generation!=_generation or not is_instance_valid(game) or game.shutdown_requested:return
	vehicle_busy=false;busy_kind="";_refresh_spawn_state()
	if not is_same(player,session.social.players.get(state.principal)) or not player.admin or player.role_revision!=revision:return
	if not loaded or not is_instance_valid(state.body) or not state.body.is_inside_tree() or game.terrain.pending_edit or not session.spawn_capacity_available():
		session.spawn_notice(state.principal,"Vehicle unavailable or world changed. Try again.")
		return
	var result:=_commit_vehicle(session,state,kind)
	session.spawn_notice(state.principal,result.reason)

func forget_replica(key:String)->void:
	# Invalidate an in-flight model request as well as an already visible car.
	_requests.erase(key)
	if is_instance_valid(_replicas.get(key)):_replicas[key].queue_free()
	_replicas.erase(key)

func clear_shared()->void:
	_generation+=1
	vehicle_busy=false;busy_kind=""
	_requests.clear()
	for node:Node in _replicas.values():
		if is_instance_valid(node):node.queue_free()
	_replicas.clear()

## The host owns the persistent resident. Clients show the selected catalog
## model only, with no second fleet, simulation or local save record.
func present_spawn(key:String,kind:String,pose:Transform3D)->void:
	if not is_instance_valid(game) or game.shutdown_requested:return
	var ticket:=RefCounted.new()
	_requests[key]=ticket
	var model:Node3D
	if kind in ["zombie","zombie_r4"]:
		model=ZombieStyles.model(kind==ZombieStyles.LEGACY_KIND)
		model.set_meta("zombie_kind",kind)
		model.process_mode=Node.PROCESS_MODE_DISABLED
		game.add_child(model)
		model.global_transform=pose
		for animation:AnimationPlayer in model.find_children("*","AnimationPlayer",true,false):
			for clip:String in animation.get_animation_list():
				if clip.ends_with("Zombie_Idle"):
					model.set_meta("session_animation",animation)
					animation.play(clip)
					animation.advance(0)
					break
	else:
		var vehicles:Node=game.world_vehicle
		if not vehicles.packs.vehicles.has(kind):return
		var loaded:=await _load_vehicle(kind)
		if not loaded or not is_instance_valid(game) or _requests.get(key)!=ticket:return
		model=vehicles.create_body(game,pose,kind,PackedByteArray(),vehicles.world_queries,game)
		if model==null:return
		model.process_mode=Node.PROCESS_MODE_DISABLED
		model.freeze=true
		model.collision_layer=0;model.collision_mask=0
		for collider:CollisionObject3D in model.find_children("*","CollisionObject3D",true,false):
			collider.collision_layer=0;collider.collision_mask=0
	if is_instance_valid(_replicas.get(key)):_replicas[key].queue_free()
	_replicas[key]=model
