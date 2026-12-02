# SPDX-License-Identifier: 0BSD
extends SceneTree
const OUTPUT:="res://addons/characters/runtime/assets/Zombie.geometry.res"
const RECEIPT:="res://addons/characters/runtime/assets/Zombie.geometry.bake.json"
const GeometryData=preload("res://addons/characters/runtime/zombie_geometry_data.gd")
const RenderMesh=preload("res://addons/characters/runtime/zombie_render_mesh.gd")
const RenderMaterial=preload("res://addons/characters/runtime/zombie_render_material.gd")
const SOURCES:=["res://tools/bake_zombie_geometry.gd","res://addons/characters/runtime/zombie_geometry_data.gd","res://addons/characters/runtime/zombie_render_mesh.gd","res://addons/characters/runtime/zombie.gd","res://addons/characters/runtime/assets/Zombie.r4.glb","res://addons/characters/runtime/assets/Zombie.r4.glb.import","res://addons/world_runtime/native/zombie_anatomy.cpp","res://addons/world_runtime/native/zombie_anatomy.hpp","res://addons/world_runtime/native/zombie_geometry.cpp"]
func _initialize()->void:run.call_deferred()
func run()->void:
	var sources:Dictionary={}
	sources["res://addons/characters/runtime/zombie_render_material.gd"]=FileAccess.get_sha256("res://addons/characters/runtime/zombie_render_material.gd")
	for path:String in SOURCES:
		sources[path]=FileAccess.get_sha256(path)
		if sources[path].is_empty():push_error("Missing zombie geometry source: "+path);quit(1);return
	var engine:String=Engine.get_version_info().string
	var previous:Variant=JSON.parse_string(FileAccess.get_file_as_string(RECEIPT)) if FileAccess.file_exists(RECEIPT) else null
	if previous is Dictionary and previous.get("sources")==sources and previous.get("engine")==engine and previous.get("output_sha256")==FileAccess.get_sha256(OUTPUT):
		print("ZOMBIE_GEOMETRY_BAKE current");quit();return
	if "--check-only" in OS.get_cmdline_user_args():push_error("Zombie geometry bake is stale");quit(1);return
	var Zombie=load("res://addons/characters/runtime/zombie.gd")
	var zombie:Node3D=Zombie.new()
	zombie.geometry_source=null
	zombie.process_mode=Node.PROCESS_MODE_DISABLED
	root.add_child(zombie)
	if not zombie.initialized:push_error("Zombie reference anatomy failed");zombie.free();quit(1);return
	var bundle:=GeometryData.new()
	bundle.source_model=Zombie.DEFAULT_MODEL
	bundle.data=zombie.anatomy.capture_geometry_data()
	var meshes:Array=zombie.part_meshes.values()
	for pair:Dictionary in zombie.caps.values():meshes.append_array(pair.values())
	var sources_meshes:Array=[]
	for source:MeshInstance3D in meshes:sources_meshes.append(source.mesh)
	var image_sources:Dictionary={}
	if not RenderMesh.configure(sources_meshes,image_sources):push_error("Character render material bake failed");zombie.free();quit(1);return
	var material:=RenderMaterial.new();material.shader=RenderMesh.shared.shader
	for parameter:String in ["base_colors","pbr","layers","flags"]:material.set_shader_parameter(parameter,RenderMesh.shared.get_shader_parameter(parameter))
	material.texture_images=image_sources
	for source:MeshInstance3D in meshes:
		if bundle.render_packets.has(source.mesh.resource_path):continue
		if source.mesh.resource_path.is_empty():push_error("Baked render mesh lacks stable source path");quit(1);return
		var packet:Dictionary=zombie._bake_source(source.mesh).duplicate()
		packet.erase("mesh_id") # Runtime identities are deliberately not serialized.
		bundle.render_packets[source.mesh.resource_path]=packet
		var rendered:Dictionary=RenderMesh.prepare(source.mesh,packet)
		if not rendered.is_empty():
			rendered.mesh.surface_set_material(0,material)
			bundle.merged_render[source.mesh.resource_path]=rendered
	var stats:Dictionary=zombie.anatomy.geometry_stats()
	zombie.free()
	if bundle.data.is_empty():push_error("Zombie geometry data unavailable");quit(1);return
	material.prepare_for_bake_save()
	var pending:=OUTPUT.trim_suffix(".res")+".pending.res"
	if ResourceSaver.save(bundle,pending,ResourceSaver.FLAG_COMPRESS)!=OK:quit(1);return
	if DirAccess.rename_absolute(pending,OUTPUT)!=OK:quit(1);return
	var receipt:Dictionary={"schema":3,"engine":engine,"sources":sources,"output_sha256":FileAccess.get_sha256(OUTPUT),"vertices":stats.vertices,"parts":14,"render_meshes":bundle.render_packets.size(),"merged_meshes":bundle.merged_render.size(),"recipe":"Exact existing R4 anatomy, render attributes and morphs plus the existing merged render meshes, original index LODs, shader and original-resolution texture arrays with mipmaps; no simplification. Derived data retains inherited character provenance GAP-002; original preparation code is 0BSD."}
	var file:=FileAccess.open(RECEIPT+".pending",FileAccess.WRITE);file.store_string(JSON.stringify(receipt,"  ")+"\n");file.close()
	if DirAccess.rename_absolute(RECEIPT+".pending",RECEIPT)!=OK:quit(1);return
	print("ZOMBIE_GEOMETRY_BAKE complete vertices=",stats.vertices);quit()
