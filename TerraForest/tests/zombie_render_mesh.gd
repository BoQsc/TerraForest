# SPDX-License-Identifier: 0BSD
extends SceneTree
const Zombie=preload("res://addons/characters/runtime/zombie.gd")
const RenderMesh=preload("res://addons/characters/runtime/zombie_render_mesh.gd")
var checks:=0
var failures:=0
var folder:=""
var actor:Node3D
var originals:Dictionary={}
var prepared:Dictionary={}
func _initialize()->void:
	for arg:String in OS.get_cmdline_user_args():
		if arg.begins_with("--check-evidence-dir="):folder=arg.trim_prefix("--check-evidence-dir=")
	run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures+=1
	print("PASS " if ok else "FAIL ",label)
func set_combined(enabled:bool)->void:
	for node:MeshInstance3D in originals:
		var weights:Array=[]
		for index in node.mesh.get_blend_shape_count():weights.append(node.get_blend_shape_value(index))
		node.mesh=prepared[node].mesh if enabled and prepared.has(node) else originals[node]
		for index in weights.size():node.set_blend_shape_value(index,weights[index])
func partial_actor(view:SubViewport)->Node3D:
	var staged:=Zombie.new()
	staged.defer_configuration=true
	staged.hide()
	staged.set_simulation_available(false)
	view.add_child(staged)
	for attempt in 16:
		staged.prepare_configuration_step(1)
		if staged._configuration_surface>0:break
	var untouched:bool=not staged.initialized and not staged.visible and not staged._prepared_visuals.is_empty()
	for part:String in staged.part_meshes:
		untouched=untouched and staged.part_meshes[part].mesh==originals[actor.part_meshes[part]]
	check(untouched,"a short preparation slice keeps all original meshes until publication")
	return staged
func run()->void:
	var view:=SubViewport.new();view.size=Vector2i(512,512);view.own_world_3d=true;view.msaa_3d=Viewport.MSAA_4X;view.render_target_update_mode=SubViewport.UPDATE_ALWAYS;root.add_child(view)
	actor=Zombie.new();actor.merge_render_materials=false;actor.set_simulation_available(false);view.add_child(actor)
	check(actor.initialized,"original rig initializes")
	var meshes:Array=[]
	for node:MeshInstance3D in actor.part_meshes.values():originals[node]=node.mesh;meshes.append(node.mesh)
	for pair:Dictionary in actor.caps.values():
		for node:MeshInstance3D in pair.values():originals[node]=node.mesh;meshes.append(node.mesh)
	var image_sources:Dictionary={}
	check(RenderMesh.configure(meshes,image_sources),"shared PBR arrays retain original texture sizes and mipmaps")
	check(actor.geometry_source.has_merged_render(),"offline render bundle is available before actor admission")
	var before:=0;var after:=0
	for node:MeshInstance3D in originals:
		var source:ArrayMesh=originals[node];before+=source.get_surface_count()
		var packet:Dictionary=actor._bake_source(source)
		var original_packet:Dictionary=packet.duplicate(true)
		var live:Dictionary=RenderMesh.prepare(source,packet)
		check(packet==original_packet,"render preparation leaves original CPU indices and attributes immutable: "+str(node.name))
		var result:Dictionary=actor.geometry_source.merged_render_packet(source)
		check(result.is_empty()==live.is_empty(),"offline preparation preserves merge eligibility: "+str(node.name))
		if result.is_empty():
			after+=source.get_surface_count()
			if source.get_surface_count()>1:
				var rejected:Array=[]
				for index in source.get_surface_count():
					var material:=source.surface_get_material(index)
					if not RenderMesh.supported(material):
						var differences:Dictionary={}
						for property:Dictionary in RenderMesh.defaults.get_property_list():
							if property.usage&PROPERTY_USAGE_STORAGE and material.get(property.name)!=RenderMesh.defaults.get(property.name):differences[property.name]=str(material.get(property.name))
						rejected.append(differences)
				print("RENDER_FALLBACK ",node.name," ",JSON.stringify(rejected))
			continue
		prepared[node]=result;after+=result.mesh.get_surface_count()
		check(result.packet==live.packet,"offline render attributes and morphs equal live preparation: "+str(node.name))
		if result.packet!=live.packet and str(node.name) in ["Z_Torso","Z_Cap_Head_body"]:
			for key:String in live.packet:
				if result.packet.get(key)!=live.packet[key]:print("PACKET_DIFFERENCE ",node.name," key=",key," saved_type=",typeof(result.packet.get(key))," live_type=",typeof(live.packet[key]))
			for channel in Mesh.ARRAY_MAX:
				var a:Variant=result.packet.surfaces[0][channel];var b:Variant=live.packet.surfaces[0][channel]
				if a!=b:print("CHANNEL_DIFFERENCE ",node.name," channel=",channel," types=",typeof(a),"/",typeof(b)," saved_first=",str(a[0]) if a!=null and a.size()>0 else "empty"," live_first=",str(b[0]) if b!=null and b.size()>0 else "empty")
		var saved_lods:=ImporterMesh.from_mesh(result.mesh);var live_lods:=ImporterMesh.from_mesh(live.mesh)
		var same_lods:bool=saved_lods.get_surface_lod_count(0)==live_lods.get_surface_lod_count(0)
		for level in live_lods.get_surface_lod_count(0):
			same_lods=same_lods and saved_lods.get_surface_lod_size(0,level)==live_lods.get_surface_lod_size(0,level) and saved_lods.get_surface_lod_indices(0,level)==live_lods.get_surface_lod_indices(0,level)
		check(same_lods,"every offline LOD threshold and index equals live preparation: "+str(node.name))
		if not same_lods and str(node.name)=="Z_Torso":
			print("LOD_COUNTS ",saved_lods.get_surface_lod_count(0),"/",live_lods.get_surface_lod_count(0))
			for level in mini(saved_lods.get_surface_lod_count(0),live_lods.get_surface_lod_count(0)):
				print("LOD_DIFFERENCE level=",level," saved=",saved_lods.get_surface_lod_size(0,level)," live=",live_lods.get_surface_lod_size(0,level)," equal_indices=",saved_lods.get_surface_lod_indices(0,level)==live_lods.get_surface_lod_indices(0,level))
		var positions:=PackedVector3Array();var bones:=PackedInt32Array();var weights:=PackedFloat32Array();var triangles:=0
		for values:Array in packet.surfaces:
			positions.append_array(values[Mesh.ARRAY_VERTEX]);bones.append_array(values[Mesh.ARRAY_BONES]);weights.append_array(values[Mesh.ARRAY_WEIGHTS]);triangles+=values[Mesh.ARRAY_INDEX].size()/3
		var combined:Array=result.packet.surfaces[0]
		check(combined[Mesh.ARRAY_VERTEX]==positions and combined[Mesh.ARRAY_BONES]==bones and combined[Mesh.ARRAY_WEIGHTS]==weights and combined[Mesh.ARRAY_INDEX].size()/3==triangles,"exact source-order vertices, skin weights and triangles: "+str(node.name))
		check(result.mesh.get_blend_shape_count()==source.get_blend_shape_count() and result.mesh.custom_aabb==source.get_aabb(),"morph count and original culling bounds preserved: "+str(node.name))
	check(after<before/2,"material submissions fall by more than half")
	print("ZOMBIE_RENDER_SURFACES before=",before," after=",after)
	if not prepared.is_empty():
		var material:ShaderMaterial=prepared.values()[0].mesh.surface_get_material(0)
		var same_material:bool=material.shader.code==RenderMesh.shared.shader.code
		for parameter:String in ["base_colors","pbr","layers","flags"]:same_material=same_material and material.get_shader_parameter(parameter)==RenderMesh.shared.get_shader_parameter(parameter)
		check(same_material,"offline shader and every material parameter equal live preparation")
		for family:String in ["colors","normals"]:
			for size:int in RenderMesh.SIZES:
				var parameter:=family+str(size)
				var saved:Texture2DArray=material.get_shader_parameter(parameter);var live:Texture2DArray=RenderMesh.shared.get_shader_parameter(parameter)
				var same_pixels:bool=saved.get_layers()==live.get_layers() and saved.get_width()==live.get_width() and saved.get_height()==live.get_height() and saved.has_mipmaps()==live.has_mipmaps()
				for layer in live.get_layers():
					var saved_image:Image=material.texture_images[parameter][layer] if DisplayServer.get_name()=="headless" else saved.get_layer_data(layer)
					var live_image:Image=image_sources[parameter][layer] if DisplayServer.get_name()=="headless" else live.get_layer_data(layer)
					same_pixels=same_pixels and saved_image.get_data()==live_image.get_data()
				check(same_pixels,"offline texture pixels, resolution and mipmaps equal live preparation: "+parameter)
	var comparison:Dictionary={}
	if DisplayServer.get_name()!="headless" and not prepared.is_empty():comparison=await compare_views(view)
	var original:Mesh=originals.values()[0]
	var replacement:Mesh=original.duplicate()
	check(actor.geometry_source.merged_render_packet(replacement).is_empty(),"same-path replacement mesh cannot reuse another source's offline render")
	var cancelled:=partial_actor(view)
	var pending_model:Node=cancelled.model
	cancelled.free()
	check(not is_instance_valid(pending_model),"cancellation frees a partially prepared model")
	var staged:=partial_actor(view)
	var source_material:Material=original.surface_get_material(0)
	source_material.emit_changed()
	check(not actor.geometry_source.has_merged_render(),"source material edits invalidate the offline render bundle")
	staged.configure()
	var preserved:bool=staged.initialized and staged._prepared_visuals.is_empty()
	for part:String in staged.part_meshes:
		preserved=preserved and staged.part_meshes[part].mesh==originals[actor.part_meshes[part]]
	check(preserved,"material edits during preparation discard every pending override")
	var edited:=Zombie.new();edited.set_simulation_available(false);view.add_child(edited)
	var live_sources:=edited.initialized
	for part:String in actor.part_meshes:live_sources=live_sources and edited.part_meshes[part].mesh==originals[actor.part_meshes[part]]
	check(live_sources,"new admission after material edits uses the actual original meshes")
	view.free();await process_frame
	FileAccess.open(folder.path_join("zombie_render_mesh.json"),FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failures":failures,"surfaces_before":before,"surfaces_after":after,"pixels":comparison}))
	print("ZOMBIE_RENDER_MESH checks=",checks," failures=",failures);quit(1 if failures else 0)
func compare_views(view:SubViewport)->Dictionary:
	var environment:=WorldEnvironment.new();environment.environment=Environment.new();environment.environment.background_mode=Environment.BG_COLOR;environment.environment.background_color=Color("263c40");environment.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;environment.environment.ambient_light_color=Color.WHITE;environment.environment.ambient_light_energy=.65;view.add_child(environment)
	var sun:=DirectionalLight3D.new();sun.rotation_degrees=Vector3(-48,-35,0);sun.light_energy=1.8;sun.shadow_enabled=not OS.get_cmdline_user_args().has("--no-shadows");view.add_child(sun)
	var camera:=Camera3D.new();camera.projection=Camera3D.PROJECTION_ORTHOGONAL;view.add_child(camera);camera.make_current()
	var original:=Image.create(1024,1536,false,Image.FORMAT_RGB8);var combined:=Image.create(1024,1536,false,Image.FORMAT_RGB8)
	var views:Array[Dictionary]=[]
	for index in 6:
		set_combined(false)
		actor.animation_player.play(actor._animation_key("Zombie_Attack_Bite" if index==2 else "Zombie_Attack_Left"));actor.animation_player.seek(.65 if index==2 else .3,true);actor.animation_player.pause();actor.skeleton.force_update_all_bone_transforms()
		var center:=Vector3(0,1.62,0) if index in [2,3] else Vector3(0,.9,0)
		camera.projection=Camera3D.PROJECTION_PERSPECTIVE if index>=4 else Camera3D.PROJECTION_ORTHOGONAL
		camera.size=.5 if index in [2,3] else 2.15
		camera.position=center+(Vector3(0,0,6 if index==4 else 24) if index>=4 else Vector3(1,.15,2 if index%2==0 else -2)*2);camera.look_at(center)
		for frame in 8:await RenderingServer.frame_post_draw
		var pixels:=view.get_texture().get_image();pixels.convert(Image.FORMAT_RGB8);original.blit_rect(pixels,Rect2i(0,0,512,512),Vector2i(index%2*512,index/2*512))
		var source_pixels:=pixels.get_data()
		var source_primitives:=view.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)
		set_combined(true)
		for frame in 8:await RenderingServer.frame_post_draw
		pixels=view.get_texture().get_image();pixels.convert(Image.FORMAT_RGB8);combined.blit_rect(pixels,Rect2i(0,0,512,512),Vector2i(index%2*512,index/2*512))
		var comparison:=pixel_error(source_pixels,pixels.get_data())
		comparison.source_primitives=source_primitives;comparison.combined_primitives=view.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)
		views.append(comparison)
		check(comparison.mean<.1 and float(comparison.channels_over_2)/comparison.channels<.001,"original appearance preserved in view "+str(index))
	check(views[5].combined_primitives<views[0].combined_primitives and views[5].source_primitives<views[0].source_primitives,"distance LODs remain active in both rigs")
	check(original.save_png(folder.path_join("zombie_source.png"))==OK and combined.save_png(folder.path_join("zombie_combined.png"))==OK,"paired full-body, face/morph and distance views captured")
	var result:=pixel_error(original.get_data(),combined.get_data());result.views=views
	print("ZOMBIE_RENDER_PIXELS ",JSON.stringify(result))
	return result
func pixel_error(a:PackedByteArray,b:PackedByteArray)->Dictionary:
	var peak:=0;var total:=0;var changed:=0
	for index in a.size():
		var error:=absi(int(a[index])-int(b[index]));peak=maxi(peak,error);total+=error
		if error>2:changed+=1
	return {"peak":peak,"mean":float(total)/a.size(),"channels_over_2":changed,"channels":a.size()}
