# SPDX-License-Identifier: 0BSD
extends SceneTree
const Context = preload("res://addons/tf_runtime/engine/world_context.gd")
var checks := 0
var failures := 0
func check(ok: bool, label: String) -> void:
	checks+=1
	if not ok:failures+=1
	print("PASS " if ok else "FAIL ",label)
func _initialize() -> void:run.call_deferred()
func sha(bytes: PackedByteArray) -> String:
	var hash := HashingContext.new();hash.start(HashingContext.HASH_SHA256);hash.update(bytes);return hash.finish().hex_encode()
func blocks_fixture() -> Node3D:
	var blocks: Node3D=ClassDB.instantiate("NativeBlockWorld");root.add_child(blocks)
	blocks.set_cells(PackedInt32Array([0,0,0,1,2,0,0,33,4,0,0,65,6,0,0,97]));blocks.flush_bakes();return blocks
func material_for(blocks: Node3D) -> ShaderMaterial:
	for child: Node in blocks.get_children():
		if child is MeshInstance3D:return child.mesh.surface_get_material(0)
	return null
func core(host: RefCounted, include_pack: bool) -> bool:
	for path: String in ["res://addons/tf_runtime/module.json","res://addons/tf_materials/module.json"]:
		if not host.stage(path,true).ok:return false
	if include_pack and not host.stage("res://addons/addon_clay_surfaces/module.json",true).ok:return false
	return host.activate("example.clay_surfaces" if include_pack else "terraforest.materials").ok
func archive(context: RefCounted) -> PackedByteArray:
	var sections: Dictionary=context.saves.capture().sections;sections["terrain"]=PackedByteArray([83,85,82,70])
	return ClassDB.instantiate("NativeWorldArchive").encode(sections)
func run() -> void:
	var blocks := blocks_fixture()
	check(blocks.has_method("set_texture_layers"),"prepared addon layers use the existing native shared-material path")
	check(FileAccess.file_exists("res://addons/tf_materials/material_catalog.gd"),"material catalog derives active package definitions without a second API inventory")
	if not blocks.has_method("set_texture_layers") or not FileAccess.file_exists("res://addons/tf_materials/material_catalog.gd"):blocks.free();quit(1);return
	var context := Context.new("client");var host: RefCounted=context.packages
	check(core(host,true),"surface and runtime folders activate through the ordinary dependency host")
	var entries: Array=host.entries("material.catalog")
	check(entries.size()==1,"actual package entry publishes one reflected material/state service")
	if entries.size()!=1:context.close();blocks.free();quit(1);return
	var catalog: RefCounted=entries[0].value
	check(catalog.bind(host,blocks),"material service binds the actual native block owner")
	var baseline: String=blocks.get_texture_set();var material := material_for(blocks)
	var original: PackedByteArray=blocks.capture_snapshot();var collision: Dictionary=blocks.collision_stats();var published: int=blocks.stats().published_bakes;var children := blocks.get_child_count()
	var identity := "example.clay_surfaces.palette.v1"
	check(catalog.definitions.has(identity) and catalog.select(identity),"independent surface data selects live without a host pack-ID edit")
	var tiles: Texture2DArray=material.get_shader_parameter("tiles")
	for index in 4:
		var source := Image.new();var path: String=catalog.definitions[identity].layers[index];var resource: Texture2D=load(path);source=resource.get_image();var loaded := not source.is_empty()
		source.convert(Image.FORMAT_RGB8);source.generate_mipmaps()
		var image := tiles.get_layer_data(index)
		check(loaded and image.get_size()==Vector2i(128,128) and image.has_mipmaps() and sha(image.get_data())==sha(source.get_data()),"actual GPU layer %d matches its package asset and native mip chain"%index)
	check(not catalog._images[identity][0].has_mipmaps(),"native preparation leaves authored source images unmodified")
	check(material_for(blocks)==material and blocks.get_child_count()==children and blocks.capture_snapshot()==original and blocks.collision_stats()==collision and blocks.stats().published_bakes==published,"appearance uses the same shared material with no save geometry collision or node changes")
	var invalid: Array[Image]=[]
	check(not blocks.set_texture_layers("example.invalid",invalid) and material.get_shader_parameter("tiles")==tiles and blocks.get_texture_set()==identity,"incomplete layer sets reject before changing the active GPU resource")
	for i in 4:invalid.append(Image.create(128,128,false,Image.FORMAT_RGB8))
	invalid[3]=Image.create(129,129,false,Image.FORMAT_RGB8)
	check(not blocks.set_texture_layers("example.invalid",invalid) and material.get_shader_parameter("tiles")==tiles,"invalid dimensions preserve the previous complete palette")
	var saved := archive(context)
	check(host.disable("example.clay_surfaces").ok and blocks.get_texture_set()==baseline and catalog.requested==identity and archive(context)==saved,"live disable restores the original surfaces and retains exact selected-pack state")
	check(host.activate("example.clay_surfaces").ok and blocks.get_texture_set()==identity and archive(context)==saved,"live reactivation restores the requested surfaces through catalog events")
	check(blocks.capture_snapshot()==original and blocks.collision_stats()==collision and blocks.stats().published_bakes==published,"repeated activation never rewrites canonical blocks or rebuilds collision/geometry")
	context.close();check(blocks.get_texture_set()==baseline,"package teardown releases the palette and restores the prior material set")
	blocks.free();await process_frame
	context=Context.new("client");host=context.packages;blocks=blocks_fixture();core(host,false)
	catalog=host.entries("material.catalog")[0].value;catalog.bind(host,blocks)
	var decoded: Dictionary=ClassDB.instantiate("NativeWorldArchive").decode(saved)
	check(decoded.get("ok",false),"native archive accepts captured package state")
	if not decoded.get("ok",false):context.close();blocks.free();quit(1);return
	check(context.saves.begin_restore(decoded.sections,2) and context.saves.advance_restore(0) and catalog.requested==identity and archive(context)==saved,"fresh host restores and resaves missing-pack selection bytes unchanged")
	check(blocks.get_texture_set()==baseline,"missing optional surface pack leaves the existing native default usable")
	check(host.stage("res://addons/addon_clay_surfaces/module.json",true).ok and host.activate("example.clay_surfaces").ok and blocks.get_texture_set()==identity and archive(context)==saved,"adding the original folder restores its saved selection without a migration")
	context.close();blocks.free();await process_frame
	print("CONTENT_PACK checks=",checks," failures=",failures)
	quit(int(failures>0))
