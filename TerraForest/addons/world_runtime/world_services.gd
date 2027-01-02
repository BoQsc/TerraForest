# SPDX-License-Identifier: 0BSD
extends RefCounted
const Identity=preload("world_identity.gd")
## Shared world composition. Scene clients and the headless authority use the
## same catalog factory; UI and player input do not own collision definitions.
static func _ordered(value:Variant)->Variant:
	if value is Dictionary:
		var result:Dictionary={};var keys:Array=value.keys();keys.sort()
		for key:Variant in keys:result[key]=_ordered(value[key])
		return result
	if value is Array:
		var result:Array=[]
		for entry:Variant in value:result.append(_ordered(entry))
		return result
	return value
static func fingerprint(value:Variant)->String:
	var hash:=HashingContext.new()
	if hash.start(HashingContext.HASH_SHA256)!=OK or hash.update(var_to_bytes(_ordered(value)))!=OK:return ""
	return hash.finish().hex_encode()
static func implementation(owner:Object)->Dictionary:
	var result:Dictionary={};var pending:Array[String]=[]
	var script:Script=owner if owner is Script else owner.get_script() if owner!=null else null
	if script!=null and not script.resource_path.is_empty():pending.append(script.resource_path)
	while not pending.is_empty():
		var path:String=pending.pop_back()
		if result.has(path):continue
		if result.size()>=256 or not FileAccess.file_exists(path):return {}
		result[path]=FileAccess.get_sha256(path)
		# Follow actual script dependencies, including the shared driver/motor
		# bridge. Meshes, textures and instance records have separate owners.
		for dependency:String in ResourceLoader.get_dependencies(path):
			var parts:=dependency.split("::");var referenced:String=parts[parts.size()-1]
			if referenced.ends_with(".gd") and not result.has(referenced):pending.append(referenced)
	return result
static func native_profile()->Dictionary:
	# M06's exact prepared profile deliberately requires the same installed
	# native implementation set. Discover loaded libraries; no per-type list.
	var result:Dictionary={};var extensions:=GDExtensionManager.get_loaded_extensions();extensions.sort()
	for path:String in extensions:
		var selected:=preload("native_libraries.gd").selected_path(path)
		if selected.is_empty() or not FileAccess.file_exists(selected):return {}
		var digest:=FileAccess.get_sha256(selected)
		if digest.length()!=64:return {}
		result[digest]=int(result.get(digest,0))+1
	return result
static func prepare_identity(scene:Node,sources:Array,composition:Array=[])->Dictionary:
	if scene==null or not scene.startup_complete or scene.loading_active or not scene.terrain.world_ready:return {"ok":false,"reason":"World collision preparation is unfinished"}
	var native:Dictionary=native_profile()
	if native.is_empty():return {"ok":false,"reason":"Actual native implementation profile unavailable"}
	var settings:Dictionary={}
	for property:Dictionary in ProjectSettings.get_property_list():
		if str(property.name).begins_with("physics/"):settings[property.name]=ProjectSettings.get_setting(property.name)
	var geometry:Dictionary={};var models:Dictionary=scene.structures.all_model_collections();var keys:Array=models.keys();keys.sort()
	for key:String in keys:
		var identity:PackedByteArray=models[key].definition_identity()
		if identity.size()!=32:return {"ok":false,"reason":"Actual model definition unavailable: "+key}
		geometry[key]=identity.hex_encode()
	var vehicles:Dictionary={};var vehicle:Node=scene.world_vehicle
	if vehicle.activation!=null:
		for kind:String in vehicle.activation.parked_views:
			var identity:PackedByteArray=vehicle.activation.parked_views[kind].definition_identity()
			if identity.size()!=32:return {"ok":false,"reason":"Parked collision definition unavailable: "+kind}
			vehicles[kind]=identity.hex_encode()
	elif "car" in vehicle and is_instance_valid(vehicle.car):
		var body:RigidBody3D=vehicle.car;var collider:CollisionShape3D=vehicle.adapter(body).collision(body)
		if collider==null:return {"ok":false,"reason":"Live parked chassis unavailable"}
		var kind:String=vehicle.kind_of(body)
		var identity:PackedByteArray=ClassDB.class_call_static("NativeParkedVehicleRenderer",&"collision_identity",kind,collider.shape,body.global_transform.affine_inverse()*collider.global_transform)
		if identity.size()!=32:return {"ok":false,"reason":"Live parked collision definition unavailable"}
		vehicles[kind]=identity.hex_encode()
	var implementations:Dictionary={}
	for owner:Object in [scene.terrain,scene.terrain.backend,scene.structures,scene.vegetation,scene.ecosystem,scene.ground_cover,scene.lakes,scene.world_recipe]:implementations.merge(implementation(owner))
	var codecs:Dictionary={}
	for source:RefCounted in sources:
		if source.required:codecs[source.identity]={"codec":source.description(),"policy":source.policy(),"implementation":implementation(source)}
	var bindings:Dictionary={}
	for owner:Object in composition:bindings.merge(implementation(owner))
	if not bindings.is_empty():codecs["session_composition"]=bindings
	if codecs.is_empty():return {"ok":false,"reason":"Required simulation source unavailable"}
	var identity:=Identity.new()
	var physics:=fingerprint({"native":native,"scripts":implementations,"settings":settings,"engine":Engine.get_version_info(),"physics_hz":Engine.physics_ticks_per_second,"ground":scene.ground_enabled})
	if not identity.configure(scene.terrain.backend.snapshot_codec,scene.persistence.location_baselines.world_identity(),physics,fingerprint({"models":geometry,"vehicles":vehicles}),fingerprint(codecs)):return {"ok":false,"reason":"Verified world checkpoint identity unavailable"}
	return {"ok":true,"identity":identity}

static func catalog_entries(structures:Node3D,catalog:Dictionary)->Array[Dictionary]:
	var entries:Array[Dictionary]=[
		{"title":"Metal beam","mesh":catalog.beam,"collection":structures.model("architecture/metal_beam/v1"),"scale":Vector3(4,.2,.2),"costs":PackedInt64Array([104,4]),"cost_label":"4 metal"},
		{"title":"Floor panel","mesh":catalog.beam,"collection":structures.model("architecture/metal_beam/v1"),"scale":Vector3(4,.25,4),"costs":PackedInt64Array([104,8]),"cost_label":"8 metal"},
		{"title":"Doorway","mesh":catalog.doorway,"collection":catalog.door_models,"scale":Vector3.ONE,"costs":PackedInt64Array([103,8]),"cost_label":"8 concrete"}]
	entries.append_array(catalog.furniture);entries.append_array(catalog.pack_entries)
	entries.append(catalog.ladder);entries.append(catalog.chest);entries.append(catalog.window)
	entries.append_array(catalog.door_entries);entries.append(catalog.guardrail);entries.append(catalog.fence)
	entries.append_array(catalog.mine_rails);entries.append_array(catalog.light_entries)
	return entries

static func bind_landscape(terrain:Node3D,structures:Node3D,vegetation:Node3D,ecosystem:Node,cover:Node3D,lakes:Node3D,region:RefCounted,focus:Callable,camera:Camera3D=null)->void:
	ecosystem.world_coverage=true;ecosystem.terrain=terrain;ecosystem.structures=structures
	ecosystem.vegetation=vegetation;ecosystem.water=lakes;ecosystem.camera=camera;ecosystem.road_regions=region
	cover.terrain=terrain;cover.structures=structures;cover.water=lakes;cover.camera=camera
	cover.road_regions=region;cover.seed_source=func():return terrain.backend.world_seed
	cover.world_boulders=true;cover.shelter_source=ecosystem.ground_shelter
	const Places=preload("res://addons/addon_places/runtime/registry.gd")
	if Places.ENABLED:ecosystem.place_stands=Places.stand_cells
	if camera!=null and Places.ENABLED:Places.add_landscapes(cover)
	if camera==null:ecosystem.focus_source=focus;cover.focus_source=focus

static func configure_catalog_collision(structures:Node3D,catalog:Dictionary)->void:
	structures.model("architecture/metal_beam/v1").configure_collision(catalog.beam.get_aabb(),64,512,8)
	catalog.door_models.configure_compound_collision(catalog.doorway.get_meta("collision_boxes"),64,512,8,1536,24)
	# Include restored layouts even if the workshop has since been disabled.
	for batch:Node3D in structures.model_collections().values():
		batch.set_meta("dense_layout_collision",true)

static func advance_storage(terrain:Node3D,structures:Node3D,focus:Vector3)->void:
	if structures.enable_region_paging(terrain.backend.snapshot_codec):structures.step_region_paging(focus)

static func prepare_catalog(owner:Node,structures:Node3D,registry:RefCounted,mod_config:String,stage:Callable,bind_doors:Callable)->Dictionary:
	await stage.call("Registering structure materials")
	structures.name = "Structures"
	owner.add_child(structures)
	var beam := BoxMesh.new()
	var beam_material := StandardMaterial3D.new()
	beam_material.albedo_color = Color("3b5359")
	beam.material = beam_material
	var structures_ready: bool = structures.prepare() and structures.register_model("architecture/metal_beam/v1",beam) != null
	const Places=preload("res://addons/addon_places/runtime/registry.gd")
	if Places.ENABLED:structures_ready=structures_ready and Places.register_models(structures)
	await stage.call("Registering building parts")
	var barrels:Node3D=preload("res://addons/player_runtime/combat_barrel.gd").register(structures)
	structures_ready=structures_ready and barrels!=null
	var doorway: Mesh = load("res://addons/structures/prefabs/doorway_model.tres")
	var door_models: Node3D = structures.register_model("architecture/doorway/v1",doorway)
	structures_ready = structures_ready and door_models != null
	structures_ready = structures_ready and preload("res://addons/structures/paving_catalog.gd").register(structures)
	var furniture: Array[Dictionary]=preload("res://addons/structures/furniture_catalog.gd").register(structures)
	var pack_entries: Array[Dictionary]=preload("res://addons/structures/pack_registry.gd").register(structures)
	await stage.call("Registering furniture and storage")
	structures_ready = structures_ready and furniture.size()==3 and preload("res://addons/structures/pack_registry.gd").discover() and pack_entries.size()==preload("res://addons/structures/pack_registry.gd").objects.size()
	var ladder: Dictionary=preload("res://addons/structures/ladder_catalog.gd").register(structures)
	structures_ready = structures_ready and not ladder.is_empty()
	var chest: Dictionary=preload("res://addons/structures/storage_catalog.gd").register(structures)
	structures_ready = structures_ready and not chest.is_empty()
	var window: Dictionary=preload("res://addons/structures/window_catalog.gd").register(structures)
	structures_ready = structures_ready and not window.is_empty()
	var door_entries: Array[Dictionary]=preload("res://addons/structures/door_catalog.gd").register_all(structures,mod_config)
	await stage.call("Registering doors and outdoor objects")
	structures_ready = structures_ready and not door_entries.is_empty() and bind_doors.call()
	var guardrail: Dictionary=preload("res://addons/structures/guardrail_catalog.gd").register(structures)
	structures_ready = structures_ready and not guardrail.is_empty()
	var fence: Dictionary=preload("res://addons/structures/fence_catalog.gd").register(structures)
	structures_ready = structures_ready and not fence.is_empty()
	var mine_rails:Array[Dictionary]=preload("res://addons/structures/mine_rail_catalog.gd").register(structures)
	structures_ready = structures_ready and mine_rails.size()==5
	var house_lights := preload("res://addons/house_lights/catalog.gd").new()
	var light_entries: Array[Dictionary] = []
	if house_lights.prepare(true, registry): light_entries = house_lights.register(structures)
	structures_ready = structures_ready and light_entries.size() >= 3
	if not light_entries.is_empty(): structures.resident_lights = house_lights.runtime(structures)
	structures_ready = structures_ready and structures.resident_lights != null
	structures_ready = structures_ready and preload("res://addons/exploration/coal_resource.gd").register(structures)
	return {"beam":beam,"barrels":barrels,"doorway":doorway,"door_models":door_models,"furniture":furniture,"pack_entries":pack_entries,"ladder":ladder,"chest":chest,"window":window,"door_entries":door_entries,"guardrail":guardrail,"fence":fence,"mine_rails":mine_rails,"light_entries":light_entries,"structures_ready":structures_ready}
