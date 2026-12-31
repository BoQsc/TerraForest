# SPDX-License-Identifier: 0BSD
extends RefCounted
## Isolated pack activation for this review. Uses the same native registration,
## collision, pack preparation and recipe tables as ordinary world objects.
const DIR := "res://reviews/city_buildings/atrium/"
const OFFICE := DIR+"construction/office"
const Packs = preload("res://addons/structures/pack_registry.gd")
const Renderer = preload("res://addons/structures/pack_render_mesh.gd")
const Catalog = preload("res://addons/structures/object_catalog.gd")
const TILES := ["detail/limestone","detail/oak","detail/epoxy","metal"]
const TILE_ID := "office_materials_v1"
const MAINTAINED := ["construction/finishes/clinker","construction/finishes/oak",
	"construction/finishes/aggregate","construction/finishes/zinc"]
const MAINTAINED_ID := "office_materials_v2"
const CLINICAL := ["construction/clinical/panel","detail/oak",
	"construction/clinical/floor","construction/clinical/fascia"]
const CLINICAL_ID := "office_materials_v3"
const DOOR_SKIN := "construction/clinical/laminate"
const STONE_ID := "office_silver_travertine"
const STONE := ["construction/palette/silver_travertine", CLINICAL[1], CLINICAL[2], CLINICAL[3]]
const PALETTES := {TILE_ID:TILES, MAINTAINED_ID:MAINTAINED, CLINICAL_ID:CLINICAL, STONE_ID:STONE}
var door_skin := ""
const MAP := {
	"nickel":"joinery/nickel","veneer":"joinery/veneer","powder":"joinery/powder",
	"archive":"joinery/archive","signs":"joinery/signs","cutpaper":"joinery/cutpaper",
	"indexes":"joinery/indexes","shelftimber":"joinery/shelftimber","bookcloth":"joinery/bookcloth",
	"seal":"detail/epoxy","trim":"joinery/powder","paint":"joinery/powder",
	"top":"fibre","enamel":"detail/patina","weave":"detail/weave","leaf":"detail/rubberleaf",
	"postcard":"detail/postcard","glass":"","frost":"","light":"","led":""}
var summary := {"objects":0,"materials":0,"collision_boxes":0,"hashes":{}}
var textures := {}
var materials := {}

func pixels(path:String, width:int) -> Image:
	var src := DIR+path+".trtex"
	var image := Image.new()
	if image.load_png_from_buffer(FileAccess.get_file_as_bytes(src))!=OK: return null
	summary.hashes[path] = FileAccess.get_sha256(src)
	if path==MAINTAINED[0]:
		# Align the scan at grout centres so the half-brick offset survives the repeat.
		if image.get_size()!=Vector2i(1254,1254): return null
		image = image.get_region(Rect2i(0,6,1254,1157))
	image.resize(width,width,Image.INTERPOLATE_LANCZOS)
	return image

func finish(mesh:Mesh) -> bool:
	for i in mesh.get_surface_count():
		var mat:StandardMaterial3D = mesh.surface_get_material(i) as StandardMaterial3D
		if mat==null: return false
		var key := mat.resource_name
		if not MAP.has(key):
			print("Unexpected material ",key)
			return false
		if materials.has(key):
			mesh.surface_set_material(i,materials[key])
			continue
		var path:String = MAP[key]
		if key=="veneer" and not door_skin.is_empty():
			path = door_skin
		if not path.is_empty():
			if not textures.has(path):
				var image := pixels(path,1024 if key in ["signs","indexes","veneer"] else 512)
				if image==null or image.generate_mipmaps()!=OK: return false
				textures[path] = ImageTexture.create_from_image(image)
			mat.albedo_texture = textures[path]
		mat.vertex_color_use_as_albedo = true
		mat.vertex_color_is_srgb = false
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		mat.roughness = .59
		match key:
			"veneer":
				mat.roughness = .43
				mat.albedo_color = Color("a7c7e4") if door_skin.is_empty() else Color.WHITE
			"nickel":
				mat.metallic = .72
				mat.roughness = .29
			"trim","powder","enamel":
				mat.roughness = .4
				mat.metallic = .19
			"led","light":
				mat.emission_enabled = true
				mat.emission = Color("ffa74f") if key=="led" else Color("fff0cb")
				mat.emission_energy_multiplier = 3.3
			"glass","frost":
				mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				mat.cull_mode = BaseMaterial3D.CULL_DISABLED
				mat.albedo_color = Color(.43,.58,.63,.17) if key=="glass" else Color(.87,.86,.801,.64)
				mat.roughness = .125 if key=="glass" else .62
			"leaf":
				mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
				mat.alpha_scissor_threshold = .49
				mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		materials[key] = mat
	return true

func register(world:Node3D, selection:String) -> bool:
	if selection!="terraforest" and not PALETTES.has(selection): return false
	if selection==MAINTAINED_ID: door_skin = MAINTAINED[1]
	if selection in [CLINICAL_ID, STONE_ID]: door_skin = DOOR_SKIN
	var pack:Dictionary = JSON.parse_string(FileAccess.get_file_as_string(OFFICE+"/pack.json"))
	var problem:String = Packs.validate(pack,"office",Packs.by_item,Packs.objects)
	if not problem.is_empty():
		print(problem)
		return false
	if Packs.objects.size()+pack.objects.size()>Packs.MAX_OBJECTS or Packs.packs.size()>=Packs.MAX_PACKS: return false
	var doors := Catalog.new()
	var door:Dictionary = JSON.parse_string(FileAccess.get_file_as_string(OFFICE+"/office.object.json"))
	if not doors.prepare() or not doors._admit(door,OFFICE): return false
	var leaf:Mesh = doors.visuals.load_visual(door.visual,OFFICE)
	if not leaf or not finish(leaf):
		print("Hinged leaf ",doors.visuals.error)
		return false
	if doors.register_all(world).size()!=2: return false
	if selection!="terraforest":
		var layers:Array[Image] = []
		for tile in PALETTES[selection]:
			var img := pixels(tile,512)
			if not img: return false
			layers.append(img)
		if not world.blocks.set_texture_layers(selection,layers) or world.blocks.get_texture_set()!=selection: return false
	var meshes := {}
	pack.directory = OFFICE
	pack.folder = "office"
	for i in pack.objects.size():
		var row:Dictionary = pack.objects[i]
		row.key = "packs/office/"+row.id+"/v1"
		row.pack = pack.name
		row.pack_id = pack.id
		row.directory = OFFICE
		row.item = int(row.item)
		row.icon_index = i
		row.title = pack.name+" · "+row.name
		var source:String = "models/"+row.id+".glb"
		var mesh:Mesh = doors.visuals.load_visual({"source":source},OFFICE)
		if not mesh or not finish(mesh):
			print("Office asset ",row.id," ",doors.visuals.error)
			return false
		summary.hashes[source] = FileAccess.get_sha256(OFFICE+"/"+source)
		var bounds:Array[AABB] = []
		for v in row.boxes:
			var box:=AABB(Vector3(v[0],v[1],v[2]),Vector3(v[3],v[4],v[5]))
			if not box.has_volume() or not box.is_finite() or not box.intersects(mesh.get_aabb()): return false
			bounds.append(box)
		if bounds.is_empty() or bounds.size()>64: return false
		mesh.set_meta("collision_boxes",bounds)
		mesh.set_meta("world_render_region_span",4)
		meshes[row.key]=mesh
		summary.collision_boxes += bounds.size()
	Renderer.configure(meshes.values(),false)
	for row:Dictionary in pack.objects:
		var mesh:Mesh = Renderer.prepare(meshes[row.key])
		var collection:Node3D = world.register_model(row.key,mesh)
		if not collection or not collection.configure_compound_collision(mesh.get_meta("collision_boxes"),64,256,8,1792,56): return false
	# Publish only inside this single-use check process. Never overwrite an installed pack.
	Packs.packs.append(pack)
	for row:Dictionary in pack.objects:
		Packs.by_item[row.item]=row
		Packs.by_title[row.title]=row
		Packs.objects[row.key]=row
	summary.objects = meshes.size()
	summary.materials = materials.size()
	summary.textures = textures.size()
	for f in ["pack.json","office.object.json","models/office_leaf.glb"]:
		summary.hashes[f] = FileAccess.get_sha256(OFFICE+"/"+f)
	var key := "packs/office/bookcase/v1"
	return not Packs.profile(key).is_empty() and Packs.recipes().has(key) and world.model(key)!=null
