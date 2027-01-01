# SPDX-License-Identifier: 0BSD
extends SceneTree
var failures:=0
var checks:=0
func check(value:bool,label:String)->void:
	checks+=1
	if not value:failures+=1;push_error(label)
	else:print("PASS ",label)
func _initialize()->void:run.call_deferred()
func run()->void:
	var builder=preload("res://tools/compile_render_bake.gd").new()
	check(builder.begin(),"render bake compiler accepts all declared inputs")
	if not builder.error.is_empty():print(builder.error);quit(1);return
	if not builder.reused:
		while not builder.advance():await process_frame
	check(builder.publish(),"render bake publishes a verified immutable artifact")
	var bake=preload("res://addons/structures/render_bake.gd")
	var saved:=bake.receipt()
	check(bake.current(builder.state,saved),"published bake is fresh by content identity")
	# Compile the original path in this same process and compare the serialized
	# engine surface records, LODs, bounds and metadata against the saved artifact.
	var packs=load("res://addons/structures/pack_registry.gd")
	var sources:Array[Mesh]=[]
	for row:Dictionary in packs.objects.values():sources.append(load(row.directory+"/models/"+row.id+".tres"))
	var renderer=load("res://addons/structures/pack_render_mesh.gd")
	renderer.capture_images=true
	renderer.configure(sources,false)
	var expected:Dictionary={}
	for mesh:Mesh in sources:expected[mesh.resource_path]=renderer.prepare(mesh)
	var decoded:Dictionary=bake.load_catalog(sources)
	check(decoded.size()==sources.size(),"all canonical meshes use the persistent bake")
	var geometry_equal:=true;var metadata_equal:=true;var materials_equal:=true
	var raw:Dictionary=ResourceLoader.load(saved.artifact,"",ResourceLoader.CACHE_MODE_IGNORE).get_meta("render_bake")
	var material_images:Dictionary={}
	var atlases:Dictionary={}
	var atlases_equal:=true
	for binding:Dictionary in raw.bindings:material_images[binding.material]=raw.image_sets[binding.images]
	for path:String in expected:
		if not decoded.has(path):geometry_equal=false;continue
		var a:Mesh=expected[path];var b:Mesh=decoded[path]
		geometry_equal=geometry_equal and a.get_surface_count()==b.get_surface_count() and a.get_aabb()==b.get_aabb()
		for i in mini(a.get_surface_count(),b.get_surface_count()):
			var left:=RenderingServer.mesh_get_surface(a.get_rid(),i)
			var right:=RenderingServer.mesh_get_surface(b.get_rid(),i)
			left.erase("material");right.erase("material")
			geometry_equal=geometry_equal and left==right
			var original:Material=a.surface_get_material(i)
			var stored:Material=raw.meshes[raw.paths.find(path)].surface_get_material(i)
			# Unmerged meshes keep their authored materials. Repeated references
			# to one external atlas must survive the self-contained round trip.
			if original is StandardMaterial3D and original.albedo_texture is ImageTexture:
				var atlas:ImageTexture=original.albedo_texture
				if not stored is StandardMaterial3D or not stored.albedo_texture is ImageTexture:
					atlases_equal=false
				elif atlases.has(atlas):
					atlases_equal=atlases_equal and atlases[atlas]==stored.albedo_texture
				else:
					atlases[atlas]=stored.albedo_texture
					var src:Image=atlas.get_image()
					var dst:Image=stored.albedo_texture.get_image()
					atlases_equal=atlases_equal and src.get_size()==dst.get_size() and src.get_format()==dst.get_format() and src.has_mipmaps()==dst.has_mipmaps() and src.get_data()==dst.get_data()
			if original is ShaderMaterial and renderer.shaders.values().has(original.shader):
				materials_equal=materials_equal and stored is ShaderMaterial and stored.shader.code==original.shader.code and material_images.has(stored)
				var texture:Texture2DArray=original.get_shader_parameter("surfaces")
				if renderer.texture_images.has(texture) and material_images.has(stored):
					var images:Array=renderer.texture_images[texture];var loaded:Array=material_images[stored]
					materials_equal=materials_equal and images.size()==loaded.size()
					for layer in mini(images.size(),loaded.size()):materials_equal=materials_equal and images[layer].get_data()==loaded[layer].get_data() and images[layer].get_format()==loaded[layer].get_format() and images[layer].get_size()==loaded[layer].get_size()
		for key:StringName in a.get_meta_list():metadata_equal=metadata_equal and b.has_meta(key) and a.get_meta(key)==b.get_meta(key)
	check(atlases_equal and not atlases.is_empty(),"shared albedo atlases keep exact image data and resource identity")
	check(geometry_equal,"baked full-detail and LOD surface bytes match the source compiler")
	check(metadata_equal,"bake retains collision, storage and authored metadata")
	check(materials_equal,"baked shader bindings and every CPU texture layer match the source compiler")
	renderer.capture_images=false
	var calls:int=renderer.preparation_profile.lod_calls
	renderer.shared_signature=PackedInt64Array();renderer.configure(sources)
	for mesh:Mesh in sources:renderer.prepare(mesh)
	check(renderer.preparation_profile.lod_calls==calls,"warm catalog admission performs no LOD generation")
	var altered:Dictionary=builder.state.duplicate(true);altered.inputs[altered.inputs.keys()[0]]="changed"
	check(not bake.current(altered,saved),"content changes invalidate the bake without a manual version bump")
	var corrupt:Dictionary=saved.duplicate(true);corrupt.sha256="corrupt"
	check(not bake.artifact_valid(corrupt),"corrupt artifact is rejected")
	var image_inputs:Dictionary={}
	bake.collect("res://addons/world_runtime/assets/general_world.png",image_inputs)
	var imported:PackedStringArray=[]
	for path:String in image_inputs:
		if path.begins_with("res://.godot/imported/"):imported.append(path)
	check(not imported.is_empty(),"source image fingerprints include importer-declared runtime payloads")
	var imported_valid:=true
	for path:String in imported:
		if FileAccess.file_exists(path):imported_valid=imported_valid and image_inputs[path]==FileAccess.get_sha256(path)
	check(imported_valid,"effective imported image bytes participate in freshness")
	var variant:Mesh=sources[0].duplicate(true)
	check(bake.load_catalog([variant]).is_empty(),"ad hoc authored variants keep their live preparation path")
	var authored:Mesh=sources[0]
	var material:Material=authored.surface_get_material(0)
	if material is StandardMaterial3D:
		var color:Color=material.albedo_color
		material.albedo_color=Color(1.0-color.r,color.g,color.b,color.a)
		renderer.invalidate_edited_resource(material)
		check(not renderer.cache.has(authored),"unsaved material editing invalidates the live prepared cache")
		material.albedo_color=color
	print("RENDER_BAKE checks=",checks," failures=",failures," meshes=",sources.size()," bytes=",FileAccess.open(saved.get("artifact",""),FileAccess.READ).get_length())
	quit(1 if failures else 0)
