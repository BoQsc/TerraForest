# SPDX-License-Identifier: 0BSD
extends SceneTree
const Packs=preload("res://addons/structures/pack_registry.gd")
const RenderMesh=preload("res://addons/structures/pack_render_mesh.gd")
var checks:=0
var failures:=0
var folder:=""
var pixel_comparison: Dictionary={}
var reference:=""
var legacy_path:=""
var legacy_differences:Dictionary={}
var material_census:Dictionary={}
func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--check-evidence-dir="): folder=arg.trim_prefix("--check-evidence-dir=")
		if arg.begins_with("--legacy-mesh-script="):legacy_path=arg.trim_prefix("--legacy-mesh-script=")
		if arg.begins_with("--mesh-reference="): reference=arg.trim_prefix("--mesh-reference=")
	run.call_deferred()
func check(ok: bool,label: String) -> void:
	checks+=1
	if not ok: failures+=1
	print("PASS " if ok else "FAIL ",label)
func triangle_count(mesh: Mesh) -> int:
	var result:=0
	for index in mesh.get_surface_count(): result+=mesh.surface_get_array_index_len(index)/3
	return result
func run() -> void:
	if OS.get_cmdline_user_args().has("--null-keys-only"):
		var native_material:=StandardMaterial3D.new()
		var missing:Texture2D=native_material.albedo_texture;var keys:Dictionary={null:0};var boxed:Variant=missing
		print("TEXTURE_NULL_KEYS has_typed=",keys.has(missing)," has_boxed=",keys.has(boxed)," typed_type=",typeof(missing)," boxed_type=",typeof(boxed)," typed_hash=",hash(missing)," nil_hash=",hash(null)," normalized=",keys.has(RenderMesh.texture_key(missing)))
		quit();return
	var empty_material:=StandardMaterial3D.new()
	var native_null:Variant=empty_material.albedo_texture
	var null_table:Dictionary={null:0}
	print("TEXTURE_NULL_KEYS native_type=",typeof(native_null)," raw_lookup=",null_table.has(native_null)," normalized_lookup=",null_table.has(RenderMesh.texture_key(native_null)))
	check(null_table.has(RenderMesh.texture_key(native_null)),"native null texture maps to the shared white layer")
	check(Packs.discover(),"pack discovery succeeds")
	var sources: Array=[]
	for row: Dictionary in Packs.objects.values(): sources.append(load(row.directory+"/models/"+row.id+".tres"))
	var legacy:Script=load(legacy_path) if not legacy_path.is_empty() else null
	if legacy!=null:legacy.configure(sources)
	var configure_started:=Time.get_ticks_usec()
	var live_compiler:=OS.get_cmdline_user_args().has("--live-compiler-only")
	RenderMesh.configure(sources,not live_compiler)
	print("PACK_RENDER_COMPILER live_only=",live_compiler)
	var configure_us:=Time.get_ticks_usec()-configure_started
	if OS.get_cmdline_user_args().has("--spatial-source-only"):
		var identity_poses:Array[Transform3D]=[Transform3D.IDENTITY]
		for row:Dictionary in Packs.objects.values():
			var source:Mesh=load(row.directory+"/models/"+row.id+".tres")
			var mesh:Mesh=RenderMesh.prepare(source)
			for surface in mesh.get_surface_count():
				var material:Material=mesh.surface_get_material(surface)
				if not material is ShaderMaterial or material.shader==null or not material.shader.code.contains(RenderMesh.PARAMETERS):continue
				var data:Array=mesh.surface_get_arrays(surface)
				if RenderMesh.native.merge_transformed([data],identity_poses).is_empty():
					var channels:Array=[]
					for channel in Mesh.ARRAY_MAX:
						channels.append({"channel":channel,"type":typeof(data[channel]),"count":0 if data[channel]==null else data[channel].size()})
					print("SPATIAL_SOURCE_REJECT ",row.key,"/",surface," channels=",JSON.stringify(channels));quit();return
		print("SPATIAL_SOURCE_ALL_SUPPORTED");quit();return

	var prepare_us:=0;var fingerprints:Dictionary={}
	var before:=0;var after:=0;var lod_levels:=0
	var spatial_identity:Array[Transform3D]=[Transform3D.IDENTITY]
	for row: Dictionary in Packs.objects.values():
		var source: ArrayMesh=load(row.directory+"/models/"+row.id+".tres")
		var began:=Time.get_ticks_usec()
		var mesh: Mesh=RenderMesh.prepare(source)
		for surface in mesh.get_surface_count():
			var material:Material=mesh.surface_get_material(surface)
			if material==null:continue
			if OS.get_cmdline_user_args().has("--spatial-source-checks") and material is ShaderMaterial and material.shader!=null and material.shader.code.contains(RenderMesh.PARAMETERS):
				check(not RenderMesh.native.merge_transformed([mesh.surface_get_arrays(surface)],spatial_identity).is_empty(),"spatial compiler accepts exact decoded mesh channels: "+row.key+"/"+str(surface))
			var identity:=str(material.get_instance_id())
			if not material_census.has(identity):material_census[identity]={"kind":material.get_class(),"surfaces":0,"assets":[]}
			material_census[identity].surfaces+=1
			if not material_census[identity].assets.has(row.key):material_census[identity].assets.append(row.key)
		prepare_us+=Time.get_ticks_usec()-began
		fingerprints[row.key]=fingerprint(mesh)
		if legacy!=null:
			var prior_mesh:Mesh=legacy.prepare(source)
			var fields:Dictionary={}
			for surface_index in mini(mesh.get_surface_count(),prior_mesh.get_surface_count()):
				var old:Dictionary=RenderingServer.mesh_get_surface(prior_mesh.get_rid(),surface_index);var current:Dictionary=RenderingServer.mesh_get_surface(mesh.get_rid(),surface_index)
				for field in old:
					if field!="material" and var_to_bytes(old[field])!=var_to_bytes(current.get(field)):fields[str(field)]=true
			if not fields.is_empty():legacy_differences[row.key]=fields.keys()
		before+=source.get_surface_count();after+=mesh.get_surface_count()
		lod_levels+=int(mesh.get_meta("pack_lod_levels",0))
		check(mesh.get_aabb().is_equal_approx(source.get_aabb()) and triangle_count(source)==triangle_count(mesh),"unchanged bounds and triangle count: "+row.key)
		check(mesh.get_meta("collision_boxes")==source.get_meta("collision_boxes") and mesh.get_meta("authored_size")==source.get_meta("authored_size") and RenderMesh.prepare(source)==mesh,"collision, dimensions and cached ownership: "+row.key)
		for index in source.get_surface_count():
			var material: Material=source.surface_get_material(index)
			if RenderMesh.supported(material,source.surface_get_arrays(index)): continue
			var preserved:=false
			for j in mesh.get_surface_count(): preserved=preserved or mesh.surface_get_material(j)==material
			check(preserved,"unsupported material retained exactly: "+row.key+"/"+str(index))
	var native:RefCounted=ClassDB.instantiate("NativePackMesh")
	var triangle:Array=[];triangle.resize(Mesh.ARRAY_MAX)
	triangle[Mesh.ARRAY_VERTEX]=PackedVector3Array([Vector3.ZERO,Vector3.RIGHT,Vector3.FORWARD]);triangle[Mesh.ARRAY_NORMAL]=PackedVector3Array([Vector3.UP,Vector3.UP,Vector3.UP]);triangle[Mesh.ARRAY_TEX_UV]=PackedVector2Array([Vector2.ZERO,Vector2.RIGHT,Vector2.DOWN])
	var original:=var_to_bytes(triangle)
	var merged:Array=native.merge([triangle,triangle],PackedColorArray([Color.WHITE,Color.RED]),PackedVector2Array([Vector2.ONE,Vector2.ZERO]))
	check(merged.size()==Mesh.ARRAY_MAX and merged[Mesh.ARRAY_INDEX]==PackedInt32Array([0,1,2,3,4,5]) and merged[Mesh.ARRAY_COLOR][4]==Color.RED,"native merge supports unindexed surfaces and ordered offsets")
	check(var_to_bytes(triangle)==original,"native merge never mutates source channels")
	var prepared:Array=native.merge([triangle],PackedColorArray([Color.RED]),PackedVector2Array([Vector2(.7,.2)]))
	var prepared_bytes:=var_to_bytes(prepared)
	var posed:Array[Transform3D]=[Transform3D(Basis.from_scale(Vector3(2,3,4)),Vector3(10,20,30)),Transform3D(Basis.from_scale(Vector3(-1,1,1)),Vector3.ZERO)]
	var spatial:Array=native.merge_transformed([prepared,prepared],posed)
	check(not spatial.is_empty() and spatial[Mesh.ARRAY_VERTEX][1]==Vector3(12,20,30) and spatial[Mesh.ARRAY_NORMAL][1].is_equal_approx(Vector3.UP),"native spatial merge transforms exact positions and inverse-transpose normals")
	check(not spatial.is_empty() and spatial[Mesh.ARRAY_INDEX]==PackedInt32Array([0,1,2,3,5,4]) and spatial[Mesh.ARRAY_COLOR][4]==Color.RED and spatial[Mesh.ARRAY_TEX_UV2][4]==Vector2(.7,.2),"spatial merge preserves PBR channels and reflected winding")
	check(var_to_bytes(prepared)==prepared_bytes,"spatial merge leaves authoritative arrays unchanged")
	var tangent_source:Array=prepared.duplicate();tangent_source[Mesh.ARRAY_TANGENT]=PackedFloat32Array([1,0,0,1,1,0,0,1,1,0,0,1])
	var tangent_result:Array=native.merge_transformed([tangent_source,tangent_source],posed)
	check(not tangent_result.is_empty() and tangent_result[Mesh.ARRAY_TANGENT][0]==1 and tangent_result[Mesh.ARRAY_TANGENT][12]==-1 and tangent_result[Mesh.ARRAY_TANGENT][15]==-1,"spatial merge transforms engine-reconstructed tangents and reflected handedness")

	var singular:Array[Transform3D]=[Transform3D(Basis.from_scale(Vector3.ZERO),Vector3.ZERO)]
	check(native.merge_transformed([prepared],singular).is_empty() and native.merge_transformed([prepared],[]).is_empty(),"spatial merge rejects singular or mismatched poses before allocation")
	var unsupported:Array=prepared.duplicate();unsupported[Mesh.ARRAY_CUSTOM0]=PackedFloat32Array([1,0,0,1])
	var identity_poses:Array[Transform3D]=[Transform3D.IDENTITY]
	check(native.merge_transformed([unsupported],identity_poses).is_empty(),"spatial merge rejects unsupported channels instead of discarding them")
	var large:Array=prepared.duplicate()
	for channel in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_TEX_UV2,Mesh.ARRAY_COLOR]:
		var values:Variant=large[channel];values.resize(30000);large[channel]=values
	var repeated:Array=[];var repeated_poses:Array[Transform3D]=[]
	for index in 20:repeated.append(large);repeated_poses.append(Transform3D.IDENTITY)
	check(native.merge_transformed(repeated,repeated_poses).is_empty(),"spatial merge rejects outputs above 32 MiB before allocating output channels")


	triangle[Mesh.ARRAY_INDEX]=PackedInt32Array([0,1,9])
	check(native.merge([triangle],PackedColorArray([Color.WHITE]),PackedVector2Array([Vector2.ONE])).is_empty(),"native merge rejects invalid source indices")
	check(after<before,"material surfaces are actually consolidated")
	check(lod_levels>0,"distance-based index LODs are present without replacing full-detail surfaces")
	if legacy!=null:check(legacy_differences.is_empty(),"all native buffers and LODs equal the in-process legacy path")
	if not reference.is_empty():
		var prior=JSON.parse_string(FileAccess.get_file_as_string(reference))
		check(prior is Dictionary and prior.get("fingerprints",{})==fingerprints,"all render buffers, indices and LODs match the baseline exactly")
	print("PACK_RENDER_SURFACES before=",before," after=",after)
	var helper_script:Script=load("res://addons/structures/pack_render_mesh.gd")
	FileAccess.open(folder.path_join("pack_render_mesh.gd"),FileAccess.WRITE).store_string(helper_script.get_source_code())
	var shared_surface_count:=0;var shared_asset_count:=0
	for entry:Dictionary in material_census.values():
		if entry.assets.size()>1:shared_surface_count+=entry.surfaces;shared_asset_count+=entry.assets.size()
	print("PACK_SHARED_MATERIALS materials=",material_census.size()," shared_surfaces=",shared_surface_count," shared_asset_memberships=",shared_asset_count)
	if DisplayServer.get_name()!="headless": await compare_views()
	FileAccess.open(folder.path_join("render_mesh.json"),FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failures":failures,"legacy_differences":legacy_differences,"source_surfaces":before,"render_surfaces":after,"lod_levels":lod_levels,"pixels":pixel_comparison,"configure_us":configure_us,"prepare_us":prepare_us,"profile":RenderMesh.preparation_profile,"fingerprints":fingerprints,"material_census":material_census}))
	print("OBJECT_PACK_RENDER_MESH checks=",checks," failures=",failures);quit(1 if failures else 0)
func fingerprint(mesh:Mesh)->String:
	var hash:=HashingContext.new();hash.start(HashingContext.HASH_SHA256)
	for index in mesh.get_surface_count():
		var surface:Dictionary=RenderingServer.mesh_get_surface(mesh.get_rid(),index)
		# Material RIDs are process-local. The existing visual/material checks
		# cover them; compare all vertex/index/LOD/bounds data byte for byte here.
		surface.erase("material")
		var ordered:Dictionary={};var keys:Array=surface.keys();keys.sort()
		for key in keys:ordered[key]=surface[key]
		hash.update(var_to_bytes(ordered))
	return hash.finish().hex_encode()
func compare_views() -> void:
	var examples:=["homestead_07/chessboard","homestead_10/bread_basket","homestead_10/china_cabinet","homestead_07/floor_lamp","outdoor_01/bird_nest","outdoor_01/trash_can"]
	var original:=Image.create(1152,768,false,Image.FORMAT_RGB8);var combined:=Image.create(1152,768,false,Image.FORMAT_RGB8)
	var far_source:=Image.create(1152,768,false,Image.FORMAT_RGB8);var far_lods:=Image.create(1152,768,false,Image.FORMAT_RGB8)
	for index in examples.size():
		var source: Mesh=load("res://addons/structures/packs/"+examples[index].get_slice("/",0)+"/models/"+examples[index].get_slice("/",1)+".tres")
		var view:=SubViewport.new();view.size=Vector2i(384,384);view.own_world_3d=true;view.render_target_update_mode=SubViewport.UPDATE_ALWAYS;view.msaa_3d=Viewport.MSAA_4X;root.add_child(view)
		var environment:=WorldEnvironment.new();environment.environment=Environment.new();environment.environment.background_mode=Environment.BG_COLOR;environment.environment.background_color=Color("263c40");environment.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;environment.environment.ambient_light_color=Color.WHITE;environment.environment.ambient_light_energy=.65;view.add_child(environment)
		var sun:=DirectionalLight3D.new();sun.rotation_degrees=Vector3(-48,-35,0);sun.light_energy=1.8;sun.shadow_enabled=true;view.add_child(sun)
		var instance:=MeshInstance3D.new();instance.mesh=source;instance.lod_bias=1000000;view.add_child(instance)
		var bounds:=source.get_aabb();var centre:=bounds.get_center();var radius:=bounds.size.length()
		var camera:=Camera3D.new();view.add_child(camera);camera.projection=Camera3D.PROJECTION_ORTHOGONAL;camera.size=radius*1.1;camera.position=centre+Vector3(1,.8,-1.4 if index==2 else 1.4)*radius;camera.look_at(centre);camera.make_current()
		for frame in 6: await RenderingServer.frame_post_draw
		var pixels:=view.get_texture().get_image();pixels.convert(Image.FORMAT_RGB8);original.blit_rect(pixels,Rect2i(0,0,384,384),Vector2i((index%3)*384,(index/3)*384))
		instance.mesh=RenderMesh.prepare(source)
		for frame in 6: await RenderingServer.frame_post_draw
		pixels=view.get_texture().get_image();pixels.convert(Image.FORMAT_RGB8);combined.blit_rect(pixels,Rect2i(0,0,384,384),Vector2i((index%3)*384,(index/3)*384))
		camera.size*=4;instance.mesh=source
		for frame in 6: await RenderingServer.frame_post_draw
		pixels=view.get_texture().get_image();pixels.convert(Image.FORMAT_RGB8);far_source.blit_rect(pixels,Rect2i(0,0,384,384),Vector2i((index%3)*384,(index/3)*384))
		instance.mesh=RenderMesh.prepare(source);instance.lod_bias=1.0
		for frame in 6: await RenderingServer.frame_post_draw
		pixels=view.get_texture().get_image();pixels.convert(Image.FORMAT_RGB8);far_lods.blit_rect(pixels,Rect2i(0,0,384,384),Vector2i((index%3)*384,(index/3)*384));view.free()
	check(original.save_png(folder.path_join("source_materials.png"))==OK and combined.save_png(folder.path_join("combined_materials.png"))==OK,"paired geometry, PBR, textured, glass and emissive comparisons captured")
	check(far_source.save_png(folder.path_join("lod_source.png"))==OK and far_lods.save_png(folder.path_join("lod_render.png"))==OK,"matched small-screen-size LOD comparisons captured")
	var original_bytes:=original.get_data();var combined_bytes:=combined.get_data();var peak:=0;var total:=0
	for index in original_bytes.size():
		var difference:=absi(int(original_bytes[index])-int(combined_bytes[index]));peak=maxi(peak,difference);total+=difference
	pixel_comparison={"max_channel_error":peak,"mean_channel_error":float(total)/original_bytes.size(),"samples":original_bytes.size()}
	check(peak<=2 and pixel_comparison.mean_channel_error<=.01,"combined materials match original pixels within two 8-bit levels")
