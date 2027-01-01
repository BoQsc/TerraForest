# SPDX-License-Identifier: 0BSD
extends RefCounted
## Pure site operations. The native planner owns the survey and the single
## master terrain pass. A rejected candidate cannot append any earthworks.
const ARRAYS = {
	"base":"res://addons/structures/textures/arrays/terraforest.res",
	"expansion":"res://addons/structures/textures/arrays/expansion_v2.res",
	"yard":"res://addons/structures/textures/town_and_yard/surfaces.res"
}

static func identity(spec:Dictionary,source:Resource,profile:Array) -> String:
	var planner:RefCounted=ClassDB.instantiate("NativeGenerationEarthworks")
	return "|"+spec.id+"|"+spec.digest+"|"+planner.prefab_fingerprint(source)+"|"+PackedFloat32Array(profile).to_byte_array().hex_encode()

static func lot(spec:Dictionary,source:Resource,site:Dictionary) -> Dictionary:
	return {"asset":source,"label":spec.label,"origin":site.origin,"rotation":site.rotation,"bounds":site.bounds}

static func entrance(origin:Vector3i,rotation:int,gate:float) -> Vector3:
	var frame:=Basis(Vector3.UP,-rotation*PI*.5)
	var center:=Vector3(.5,0,.5)
	return Vector3(origin)+center+frame*(Vector3(0,0,gate)-center)

static func fit_region(spec:Dictionary,source:Resource,profile:Array,core:RefCounted,reserved:Array,works:Dictionary,seed_value:int) -> Dictionary:
	var planner:RefCounted=ClassDB.instantiate("NativeGenerationEarthworks")
	if not planner.has_method("plan_covered_region"):
		return {"ok":false,"reason":"This build cannot plan "+spec.label}
	var strips:=PackedFloat32Array(profile)
	var result:Dictionary=planner.plan_covered_region(core,source,reserved,works.segments,strips,seed_value)
	# Search more road stations for a required start. The native survey uses
	# this salt only for candidate order. The terrain and world seed are fixed.
	if spec.has("start") and spec.get("landscape",{}).get("driveway",false):
		for turn in range(1,8):
			if result.ok and result.roadside and result.has("verge_bounds"):break
			if not result.ok and result.reason!="No surveyed site meets clearance and grading budgets":return result
			result=planner.plan_covered_region(core,source,reserved,works.segments,strips,(seed_value+turn*104729)&0x7fffffff)
		if result.ok and (not result.roadside or not result.has("verge_bounds")):
			return {"ok":false,"reason":"No safe roadside landing for the entrance."}
	if not result.ok:
		return result
	works.segments.append_array(result.segments)
	works.bounds=works.bounds.merge(result.bounds)
	# The road landing is part of the survey, outside structural collision.
	if result.has("verge_bounds"):works.bounds=works.bounds.merge(result.verge_bounds)
	return {"ok":true,"origin":result.origin,"rotation":result.rotation,"bounds":result.bounds,
		"entrance":entrance(result.origin,result.rotation,profile[7]),"attempts":result.attempts,
		"roadside":result.roadside,"max_cut":result.max_cut,"max_fill":result.max_fill,"edits":result.segments.size()}

static func marker(spec:Dictionary,site:Dictionary) -> Dictionary:
	return {"id":spec.marker,"title":spec.label,"detail":spec.description,"position":site.entrance}

static func plan(spec:Dictionary,source:Resource,profile:Array,core:RefCounted,candidates:PackedVector3Array,reserved:Array) -> Dictionary:
	var planner:RefCounted=ClassDB.instantiate("NativeGenerationEarthworks")
	if not planner.has_method("plan_covered_site"):
		return {"ok":false,"reason":"This build cannot validate "+spec.label}
	var result:Dictionary=planner.plan_covered_site(core,source,candidates,reserved,PackedFloat32Array(profile))
	if result.ok:
		result["lot"]={"asset":source,"origin":result.origin,"rotation":result.rotation,"label":spec.label}
	return result

static func read_models(spec:Dictionary,source:String) -> Dictionary:
	var catalog:Resource=load(source)
	if catalog==null or catalog.get_meta("schema",0)!=1:return {}
	var palette:Dictionary=catalog.get_meta("palette",{})
	var images:Dictionary={}
	var layers:Dictionary={}
	for key:String in spec.get("materials",{}):
		var channel:Array=spec.materials[key]
		var group:String=channel[0]
		var index:int=channel[1]
		if not palette.get(key) is StandardMaterial3D or not ARRAYS.has(group):return {}
		if not images.has(group):
			var textures:Resource=load(ARRAYS[group])
			if textures==null:return {}
			images[group]=textures.get_meta("images",[])
		var id:=group+"/"+str(index)
		if not layers.has(id):
			if index<0 or index>=images[group].size() or not images[group][index] is Image:return {}
			layers[id]=ImageTexture.create_from_image(images[group][index])
		palette[key].albedo_texture=layers[id]
	return catalog.get_meta("meshes",{})

static func register(spec:Dictionary,structures:Node3D,meshes:Dictionary) -> bool:
	var keys:Array=spec.models
	if meshes.size()!=keys.size():return false
	var aliases:Dictionary=spec.get("aliases",{})
	var bindings:Array=keys+aliases.keys()
	var prefix:String=spec.key+"/"
	for key:String in bindings:
		if not meshes.get(aliases.get(key,key)) is ArrayMesh or structures.model(prefix+key+"/v1")!=null:return false
	for key:String in bindings:
		var mesh:ArrayMesh=meshes[aliases.get(key,key)]
		var collection:Node3D=structures.register_model(prefix+key+"/v1",mesh,true)
		if collection==null or not collection.configure_collision(mesh.get_aabb(),96,256,32):return false
		if key in spec.get("hinges",{}):collection.set_meta(&"place_door_bounds",mesh.get_aabb())
		if key in spec.get("no_shadow",[]):collection.set_casts_shadows(false)
	return true

static func define(_key:String,profiles:Dictionary,world:Node3D,hinges:Dictionary={}) -> bool:
	for kind:String in profiles:
		var id:String=profiles[kind][4]
		if world.model(id)==null or world.object_definitions.has(id):return false
	for kind:String in profiles:
		var row:Array=profiles[kind]
		var material:String=row[1]
		var id:String=row[4]
		var definition:={"name":row[0],"durability":{"health":row[2],"material":row[3]},
			"recipe":{material:6},"salvage":{material:2},"behavior":{"type":"fixed"}}
		if hinges.has(kind):
			var batch:Node3D=world.model(id)
			if not batch.has_meta(&"place_door_bounds"):return false
			var motion:Array=hinges[kind]
			definition.bounds=batch.get_meta(&"place_door_bounds")
			definition.visual={"source":"place"}
			definition.behavior={"type":"hinged_door","pivot":[motion[0],0,0],
				"opening_degrees":motion[1],"zombie_breakable":true}
		world.object_definitions[id]=definition
	return true

static func light_sources(key:String,lights:Array,world:Node3D,available:int) -> Array[Dictionary]:
	var sources:Array[Dictionary]=[]
	for light:Array in lights:
		if sources.size()>=available:break
		var collection:Node3D=world.model(key+"/"+light[0]+"/v1")
		if collection==null:continue
		var point:Array=light[1]
		sources.append({"collection":collection,"offset":Vector3(point[0],point[1],point[2]),
			"color":Color(light[2]),"energy":light[3],"range":light[4],"shadows":light[5]})
	return sources
