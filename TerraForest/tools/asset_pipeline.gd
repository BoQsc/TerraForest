# SPDX-License-Identifier: 0BSD
## Build-only catalog and dependency receipts. Never load authoring data during play.
extends RefCounted

const Library = preload("res://addons/tf_content/asset_library.gd")
const DropModels=preload("res://tools/pickup_meshes.gd")
const CATALOG = "res://authoring/assets/catalog.json"
const DIR = "res://addons/tf_content/published/"
const RECEIPT = "res://authoring/assets/publication.json"
const RECIPE = [CATALOG,"res://tools/asset_pipeline.gd","res://tests/bake_assets.gd","res://addons/tf_content/asset_library.gd"]
const SEAT_INPUTS := ["res://addons/addon_character_calibration/anatomy/survivor_package.gd"]
var error := ""
var tree:SceneTree
var staged := {}
var temp := ""

static func read(path:String) -> Dictionary:
	if not FileAccess.file_exists(path):return {}
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	return data if data is Dictionary else {}

func reject(message:String) -> Dictionary:
	error=message
	return {}

func snapshot() -> Dictionary:
	error=""
	var catalog:=read(CATALOG)
	if catalog.get("schema")!=1 or not catalog.get("assets") is Dictionary or catalog.assets.is_empty():
		return reject("Missing or invalid asset catalog")
	var files:=RECIPE.duplicate()
	var dimensions:Dictionary=catalog.pickup_dimensions
	files.append_array([dimensions.ground,dimensions.geometry])
	files.append_array(dimensions.clothing.values())
	var ids:={}
	var forbidden:={}
	var registry:=read("res://docs/deprecations.json")
	if registry.is_empty():return reject("Missing deprecations register")
	for record in registry.entries:
		if record.status not in ["deprecated","retired"]:continue
		for path:String in record.get("paths",[]):
			forbidden[path.replace("TerraForest/","res://").to_lower()]=record.id
	var outputs:=[Library.INDEX]
	for key:String in catalog.assets:
		var row:Dictionary=catalog.assets[key]
		if not RegEx.create_from_string("^[a-z][a-z0-9._-]+$").search(key) or not row.get("builder") in ["rigid","published","supply"]:
			return reject("Invalid asset key or builder: "+key)
		if row.has("item"):
			var id:=int(row.item)
			if id<=0 or id!=row.item or ids.has(id):return reject("Duplicate or invalid item: "+key)
			ids[id]=key
		if row.get("license","")=="" or row.get("notice","")=="" or not row.get("roles") is Dictionary:
			return reject("Missing license, notice or roles: "+key)
		if not row.notice.begins_with("res://") or row.notice.simplify_path()!=row.notice:return reject("Invalid notice: "+key)
		files.append(row.notice)
		var paths:Dictionary=row.roles.duplicate()
		if paths.has("source") or (row.builder=="rigid" and paths.has("model")):return reject("Reserved role: "+key)
		if row.builder=="rigid":
			for role in ["icon","drop"]:
				if row.get(role,false) and paths.has(role):return reject("Duplicate role "+key+"/"+role)
		if paths.has("action_rig") and not row.get("approved",{}).has("action_rig"):return reject("Unverified rig: "+key)
		paths.source=row.get("source","")
		for role:String in paths:
			var path:String=paths[role]
			if forbidden.has(path.to_lower()):return reject(key+" uses retired or deprecated "+str(forbidden[path.to_lower()]))
			if not path.begins_with("res://") or path.simplify_path()!=path or (role!="source" and not path.begins_with("res://addons/")):
				return reject("Invalid resource path: "+path)
			files.append(path)
		if (row.builder=="supply" or (row.has("item") and (row.get("drop",false) or row.roles.has("drop")))) and not outputs.has(Library.BATCH):
			outputs.append(Library.BATCH)
			files.append("res://tools/pickup_meshes.gd")
		if row.builder=="supply":
			if row.source!="res://tools/pickup_meshes.gd" or row.roles.has("hand") or (not row.has("item") and key!="supply.pouch") or int(row.get("item",0)) not in [0,220,224,225,229,230,601]:
				return reject("Invalid supply recipe "+key)
			outputs.append(DIR+key+".res")
		if row.get("seated",false):
			if key!="character.survivor" or row.builder!="published" or not row.roles.has("body") or row.roles.has("seated"):
				return reject("Seated meshes require the published Survivor body")
			files.append_array(SEAT_INPUTS)
			outputs.append(DIR+key+".seated.res")
		if row.builder=="published":
			if row.roles.is_empty():return reject("Missing published roles: "+key)
			for role in paths:
				if not row.get("approved",{}).has(role):return reject("Pin specialized bake inputs and roles: "+key)
		for role:String in row.get("approved",{}):
			if not paths.has(role) or FileAccess.get_sha256(paths[role])!=row.approved[role]:
				return reject("Rebuild and review the fitted "+key+" "+role+" before updating its approval")
		if row.roles.has("first_person") and (not row.get("approved",{}).has("source") or not row.approved.has("first_person")):
			return reject("Fitted scene needs a paired source and scene approval: "+key)
		if row.builder=="rigid":
			if DIR+key+".res"==Library.BATCH:return reject("Reserved output: "+key)
			outputs.append(DIR+key+".res")
			if row.get("icon",false) or row.get("drop",false):outputs.append(DIR+key+".icon.res")
	var unique_outputs:={}
	for path:String in outputs:
		if unique_outputs.has(path) or files.has(path):return reject("Asset output collides with another path: "+path)
		unique_outputs[path]=true
	var inputs:={}
	for path:String in files:
		if not FileAccess.file_exists(path):return reject("Missing asset input "+path)
		inputs[path]=FileAccess.get_sha256(path)
	return {"inputs":inputs,"outputs":outputs}

func current(state:Dictionary) -> bool:
	if state.is_empty():return false
	var record:=read(RECEIPT)
	if record.get("inputs")!=state.inputs or not record.get("outputs") is Dictionary or record.outputs.size()!=state.outputs.size():return false
	for path:String in state.outputs:
		if not FileAccess.file_exists(path) or record.outputs.get(path)!=FileAccess.get_sha256(path):return false
	return true

func save(resource:Resource,path:String) -> bool:
	var target:=temp+path.get_file()
	if ResourceSaver.save(resource,target,ResourceSaver.FLAG_COMPRESS)!=OK or not ResourceLoader.get_dependencies(target).is_empty():
		error="Unable to pack self-contained "+path
		return false
	var copy=ResourceLoader.load(target,"",ResourceLoader.CACHE_MODE_IGNORE)
	if not copy or copy.get_class()!=resource.get_class():
		error="Cannot reopen "+path
		return false
	staged[path]=target
	return true

func publish(host:SceneTree,state:Dictionary) -> bool:
	tree=host
	var root:=ProjectSettings.globalize_path(DIR)
	if DirAccess.make_dir_recursive_absolute(root)!=OK:return false
	temp=DIR+".pending_"+str(OS.get_process_id())+"/"
	if DirAccess.make_dir_absolute(ProjectSettings.globalize_path(temp))!=OK:return false
	var ok:bool=await generate(state)
	for path in DirAccess.get_files_at(temp):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(temp+path))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(temp))
	return ok

func generate(state:Dictionary) -> bool:
	var rows:=read(CATALOG)
	var index:=Resource.new()
	var entries:={}
	PortableCompressedTexture2D.set_keep_all_compressed_buffers(true)
	for key:String in rows.assets:
		var row:Dictionary=rows.assets[key]
		var entry:={"roles":row.roles.duplicate(),"source_hash":state.inputs[row.source]}
		for prop in ["item","profile","title","sockets"]:
			if row.has(prop):entry[prop]=row[prop]
		entries[key]=entry
		if row.get("seated",false):
			var poses:=seat_detail(entry)
			entry.roles.seated=DIR+key+".seated.res"
			if not poses or not save(poses,entry.roles.seated):return false
		if row.builder=="rigid":
			if not await rigid(key,row,entry):return false
		elif row.builder=="supply":
			var mesh:=DropModels.new().build(int(row.get("item",0)))
			mesh.set_meta("asset_id",key)
			entry.roles.hand=DIR+key+".res"
			if not save(mesh,entry.roles.hand):return false
			var copy:=ResourceLoader.load(staged[entry.roles.hand],"",ResourceLoader.CACHE_MODE_IGNORE) as ArrayMesh
			if copy.get_surface_count()!=1 or var_to_bytes(mesh.surface_get_arrays(0))!=var_to_bytes(copy.surface_get_arrays(0)):
				error="Supply geometry changed on disk: "+key
				return false
	if state.outputs.has(Library.BATCH):
		# Assemble shared geometry and its shader once, before publication.
		var drops:={}
		var sizes:={}
		for entry:Dictionary in entries.values():
			if not entry.has("item"):continue
			if entry.roles.has("pickup_parts"):
				# The original carbine's two rigid surfaces already share a
				# rest frame. This drop-only role has no replacement hand rig.
				var parts:Resource=load(entry.roles.pickup_parts)
				var art:={"body":parts.get_meta("body"),"magazine":parts.get_meta("magazine")}
				var bounds:AABB=art.body.get_aabb().merge(art.magazine.get_aabb())
				var image:Image=await portrait(art,bounds,{})
				image.resize(128,128,Image.INTERPOLATE_LANCZOS)
				image.fix_alpha_edges()
				var icon:=ImageTexture.create_from_image(image)
				if not silhouette(icon,image,bounds):return false
				entry.drop_size=Vector3(bounds.size.z,bounds.size.x,bounds.size.y)
				sizes[int(entry.item)]=entry.drop_size
				drops[int(entry.item)]=icon
				continue
			if not entry.roles.has("drop"):continue
			var path:String=staged.get(entry.roles.drop,entry.roles.drop)
			var texture:=ResourceLoader.load(path,"",ResourceLoader.CACHE_MODE_IGNORE) as Texture2D
			if not texture or not texture.has_meta("vertices") or not texture.has_meta("uv"):
				error="Missing shared pickup profile "+path
				return false
			drops[int(entry.item)]=texture
			if entry.has("drop_size"):sizes[int(entry.item)]=entry.drop_size
		var batch:=DropModels.new().bake_pickup_mesh(drops,sizes)
		if not batch or not save(batch,Library.BATCH):return false
	if state!=snapshot():
		error="Asset inputs changed during publication"
		return false
	index.set_meta("assets",entries)
	index.set_meta("pickup_spans",pickup_spans(rows.pickup_dimensions))
	if not save(index,Library.INDEX):return false
	var record:={"inputs":state.inputs,"outputs":{}}
	for path:String in state.outputs:record.outputs[path]=FileAccess.get_sha256(staged[path])
	var pending:=temp+"publication.json"
	var file:=FileAccess.open(pending,FileAccess.WRITE)
	if not file:return false
	file.store_string(JSON.stringify(record,"  ",true)+"\n")
	file.close()
	# All resources verified before replacing any published file. Commit the
	# dependency receipt last, so an interrupted install cannot look current.
	staged[RECEIPT]=pending
	for path:String in staged:
		if DirAccess.rename_absolute(ProjectSettings.globalize_path(staged[path]),ProjectSettings.globalize_path(path))!=OK:
			error="Cannot install "+path
			return false
	return current(state)

# Reuse the native drop meshes. Only undo the old 35 cm normalization
# where it shrank an actual item. Never regenerate foliage in gameplay.
func pickup_spans(sources:Dictionary)->Dictionary:
	var spans:={101:1.,102:1.,103:1.,104:1.}
	for key:String in sources.clothing:
		var mesh:Mesh=load(sources.clothing[key])
		spans[int(key)]=mesh.get_aabb().get_longest_axis_size()
	var woodland:Script=load(sources.ground)
	var species:=[0,0,0,1,2,3,4,5,6,7,0,8]
	var sizes:={}
	for i in species.size():
		var kind:int=species[i]
		if not sizes.has(kind):
			var mesh:Mesh=woodland.build(kind,false)
			sizes[kind]=mesh.get_aabb().get_longest_axis_size()
		if sizes[kind]>.35:spans[201+i]=sizes[kind]
	print("PICKUP_SPANS ",spans)
	return spans

# Generate distance indices from the actual current skin, including the
# relaxed hands. Materials are bound once from the same package at runtime.
func seat_detail(entry:Dictionary) -> Resource:
	const Package=preload("res://addons/addon_character_calibration/anatomy/survivor_package.gd")
	if not Package.load_verified(entry.roles.body,entry.source_hash):return null
	var sources:=Package.seated_sources()
	var meshes:={}
	for part:String in sources:
		var source:=sources[part] as ArrayMesh
		if not source:return null
		var imported:=ImporterMesh.from_mesh(source)
		imported.generate_lods(60,0,[])
		var mesh:=imported.get_mesh()
		for i in mesh.get_surface_count():
			mesh.surface_set_material(i,null)
		meshes[part]=mesh
	var result:=Resource.new()
	result.set_meta("source_sha256",entry.source_hash)
	result.set_meta("meshes",meshes)
	return result

func rigid(key:String,row:Dictionary,entry:Dictionary) -> bool:
	var doc:=GLTFDocument.new()
	var state:=GLTFState.new()
	state.handle_binary_image=GLTFState.HANDLE_BINARY_EMBED_AS_UNCOMPRESSED
	if doc.append_from_file(row.source,state)!=OK:return false
	var clips:=[]
	for animation in state.json.get("animations",[]):clips.append(animation.get("name",""))
	for clip in row.get("clips",[]):
		if not clip in clips:
			error=key+" missing motion "+clip
			return false
	var model:=doc.generate_scene(state,60,false,false) as Node3D
	if not model:return false
	tree.root.add_child(model)
	var art:=assemble(model,row)
	model.free()
	if art.is_empty():return false
	var out:=Resource.new()
	var bounds:AABB=art.body.get_aabb()
	for part:String in art:
		bounds=bounds.merge(art[part].get_aabb())
	if not bounds.has_volume() or not bounds.is_finite():return false
	if row.has("sockets"):
		var combined:=skin(art,row.sockets)
		if not combined:return false
		var joints:=PackedStringArray()
		for name:String in art:joints.append(row.sockets[name])
		out.set_meta("joints",joints)
		out.set_meta("skinned",combined)
	else:
		out.set_meta("parts",art)
	out.set_meta("asset_id",key)
	out.set_meta("source_hash",entry.source_hash)
	out.set_meta("authored_size",bounds.size)
	out.set_meta("bounds",bounds)
	out.set_meta("clips",clips)
	entry.roles.model=DIR+key+".res"
	if not save(out,entry.roles.model):return false
	if row.get("icon",false) or row.get("drop",false):
		var image:Image=await portrait(art,bounds,row)
		if not image or image.get_used_rect().size.x<32:return false
		image.resize(128,128,Image.INTERPOLATE_LANCZOS)
		image.fix_alpha_edges()
		image.generate_mipmaps()
		var texture:=PortableCompressedTexture2D.new()
		texture.create_from_image(image,PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS)
		texture.set_meta("asset_id",key)
		texture.set_meta("source_hash",entry.source_hash)
		if row.get("drop",false) and not silhouette(texture,image,bounds):return false
		var path:=DIR+key+".icon.res"
		if not save(texture,path):return false
		if row.get("icon",false):entry.roles.icon=path
		if row.get("drop",false):
			entry.roles.drop=path
			# The profile lies on its side. Keep the fitted world dimensions
			# available to data-only authorities without loading the weapon.
			entry.drop_size=Vector3(bounds.size.z,bounds.size.x,bounds.size.y)
	return true

func assemble(model:Node3D,row:Dictionary) -> Dictionary:
	var groups:={}
	for name in row.get("exclude",[]):groups[name]=""
	for part:String in row.get("parts",{}):
		if part=="" or part=="body":return reject("Invalid part name")
		for name in row.parts[part]:
			if groups.has(name):return reject("Duplicate part "+name)
			groups[name]=part
	var used:={}
	var builders:={}
	var materials:={}
	var fit:Dictionary=row.get("fit",{})
	var offset:Array=fit.get("offset",[0,0,0])
	var scale:Array=fit.get("scale",[1,1,1])
	var basis:=Basis(Vector3.UP,deg_to_rad(float(fit.get("yaw",0)))).scaled(Vector3(scale[0],scale[1],scale[2]))
	var transform:=Transform3D(basis,Vector3(offset[0],offset[1],offset[2]))
	for node:MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		var name:=String(node.name)
		if node.skin:return reject("Skinned assets need a fitted scene adapter: "+name)
		used[name]=true
		var part:String=groups.get(name,"body")
		if part=="":continue
		if not builders.has(part):builders[part]={}
		for surface in node.mesh.get_surface_count():
			var src:=node.mesh.surface_get_material(surface) as StandardMaterial3D
			if not src:return reject("Missing PBR material on "+name)
			if not materials.has(src):
				var mat:=src.duplicate() as StandardMaterial3D
				var textures:={}
				for channel in ["albedo_texture","normal_texture","metallic_texture","roughness_texture","ao_texture"]:
					var tex:Texture2D=src.get(channel)
					if not tex:continue
					if not textures.has(tex):
						var image:=tex.get_image()
						if image.is_compressed():image.decompress()
						var ratio:=minf(1.,float(row.get("texture_limit",512))/maxi(image.get_width(),image.get_height()))
						image.resize(maxi(1,roundi(image.get_width()*ratio)),maxi(1,roundi(image.get_height()*ratio)),Image.INTERPOLATE_LANCZOS)
						image.generate_mipmaps(channel=="normal_texture")
						image.compress(Image.COMPRESS_S3TC)
						textures[tex]=ImageTexture.create_from_image(image)
					mat.set(channel,textures[tex])
				materials[src]=mat
			if not builders[part].has(src):
				var st:=SurfaceTool.new()
				st.begin(Mesh.PRIMITIVE_TRIANGLES)
				st.set_material(materials[src])
				builders[part][src]=st
			builders[part][src].append_from(node.mesh,surface,transform*node.global_transform)
	for name in groups:
		if not used.has(name):return reject("Missing required mesh "+name)
	if not builders.has("body"):return reject("No primary geometry")
	var result:={}
	for part:String in builders:
		var mesh:=ArrayMesh.new()
		for st:SurfaceTool in builders[part].values():
			st.index()
			st.optimize_indices_for_cache()
			st.commit(mesh)
		var imported:=ImporterMesh.from_mesh(mesh)
		imported.generate_lods(60,60,[])
		result[part]=imported.get_mesh()
	return result

# Bake rigid points into one skinned draw. Bone indices refer to slots in
# the published socket order. Each viewer supplies its own skeleton rest poses.
func skin(parts:Dictionary,sockets:Dictionary) -> ArrayMesh:
	var groups:={}
	for name:String in parts:
		var mesh:Mesh=parts[name]
		if not sockets.has(name):return null
		var joint:int=parts.keys().find(name)
		for surface in mesh.get_surface_count():
			var material:=mesh.surface_get_material(surface)
			if not groups.has(material):
				var tool:=SurfaceTool.new()
				tool.begin(Mesh.PRIMITIVE_TRIANGLES)
				tool.set_material(material)
				groups[material]=tool
			var arrays:=mesh.surface_get_arrays(surface)
			var bones:=PackedInt32Array()
			var weights:=PackedFloat32Array()
			bones.resize(arrays[Mesh.ARRAY_VERTEX].size()*4)
			weights.resize(bones.size())
			for i in range(0,bones.size(),4):
				bones[i]=joint
				weights[i]=1.
			arrays[Mesh.ARRAY_BONES]=bones
			arrays[Mesh.ARRAY_WEIGHTS]=weights
			var piece:=ArrayMesh.new()
			piece.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
			groups[material].append_from(piece,0,Transform3D.IDENTITY)
	var result:=ArrayMesh.new()
	for tool:SurfaceTool in groups.values():
		tool.index()
		tool.optimize_indices_for_cache()
		tool.commit(result)
	return result

func portrait(art:Dictionary,bounds:AABB,row:Dictionary) -> Image:
	var viewport:=SubViewport.new()
	viewport.size=Vector2i(512,512)
	viewport.own_world_3d=true
	viewport.transparent_bg=true
	viewport.msaa_3d=Viewport.MSAA_4X
	viewport.render_target_update_mode=SubViewport.UPDATE_ONCE
	tree.root.add_child(viewport)
	var pose:=Basis(Vector3.UP,deg_to_rad(float(row.get("icon_yaw",90))))
	pose=Basis(Vector3.RIGHT,.12)*pose
	var box:=Transform3D(pose,Vector3.ZERO)*bounds
	for mesh:Mesh in art.values():
		var part:=MeshInstance3D.new()
		part.mesh=mesh
		part.transform=Transform3D(pose,-box.get_center())
		viewport.add_child(part)
	var camera:=Camera3D.new()
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=maxf(box.size.x,box.size.y)*1.09
	camera.position.z=box.size.z+1.
	camera.far=box.size.z*2+2.
	camera.environment=Environment.new()
	camera.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	camera.environment.ambient_light_color=Color.WHITE
	camera.environment.ambient_light_energy=1.15
	viewport.add_child(camera)
	var sun:=DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-36,-30,0)
	sun.light_energy=2.
	viewport.add_child(sun)
	await RenderingServer.frame_post_draw
	var image:=viewport.get_texture().get_image()
	viewport.free()
	return image

# The universal batch uses a 34 cm upright physics box. Derive a compact
# extruded outline from the actual silhouette and center it on that floor.
func silhouette(texture:Texture2D,image:Image,bounds:AABB) -> bool:
	var mask:=BitMap.new()
	mask.create_from_image_alpha(image,.45)
	var polygons:=mask.opaque_to_polygons(Rect2i(Vector2i.ZERO,image.get_size()),2.75)
	var vertices:=PackedVector3Array()
	var uvs:=PackedVector2Array()
	var width:=clampf(bounds.size.x/maxf(bounds.size.z,bounds.size.y)*.32,.014,.075)
	var rect:=image.get_used_rect()
	var size:=.32/maxi(rect.size.x,rect.size.y)
	for polygon:PackedVector2Array in polygons:
		# Image Y becomes world Z. Keep wall winding consistent across islands.
		if Geometry2D.is_polygon_clockwise(polygon):polygon.reverse()
		var indices:=Geometry2D.triangulate_polygon(polygon)
		if indices.size()<3:continue
		var center:=Vector2(rect.get_center())
		for side in [-1,1]:
			for i in indices.size():
				var point:=polygon[indices[i if side==1 else indices.size()-1-i]]
				var v:Vector2=(point-center)*size
				vertices.append(Vector3(v.x,-.17+width*(side+1)*.5,v.y))
				uvs.append(point/128.)
		for i in polygon.size():
			var a:Vector2=(polygon[i-1]-center)*size
			var b:Vector2=(polygon[i]-center)*size
			var p:=Vector3(a.x,-.17,a.y)
			var q:=Vector3(b.x,-.17,b.y)
			var h:=Vector3.UP*width
			vertices.append_array([p,q,p+h,q,q+h,p+h])
			for j in 6:uvs.append(Vector2(-1,-1))
	if vertices.is_empty():return false
	texture.set_meta("vertices",vertices)
	texture.set_meta("uv",uvs)
	return true
