# SPDX-License-Identifier: 0BSD
extends SceneTree
## Private native Place authoring stage. No world creation, runtime switches or saves.
const HOME := "res://addons/addon_places/next/alder_run/"
const KIT := "res://addons/addon_places/kits/workshop.gd"
class ReviewContext extends RefCounted:
	var package_id := "terraforest.places"
	func provide(service:String,owner:String,_provider:RefCounted)->bool:
		return service=="editor.library" and owner==package_id

var output:=""
func _initialize()->void:
	call_deferred("run")

func run()->void:
	var args:=OS.get_cmdline_user_args()
	if not "--temporary" in args:quit(1);return
	for arg in args:
		if arg.begins_with("--check-evidence-dir="):output=arg.get_slice("=",1)
	if output.is_empty():quit(1);return
	for file in ["res://tests/places_studio.gd",KIT,HOME+"site.gd",HOME+"fixtures.gd","res://addons/addon_places/tools/bake_planting.gd"]:
		if FileAccess.file_exists(file) and not FileAccess.file_exists(file+".uid"):
			FileAccess.open(file+".uid", FileAccess.WRITE).store_line(ResourceUID.id_to_text(ResourceUID.create_id()))
	if "--planting" in args or "--planting-preview" in args:
		for file in ["res://addons/addon_places/kits/woodland.gd",HOME+"planting.gd",HOME+"landscape.gd",HOME+"ground.gdshaderinc"]:
			if FileAccess.file_exists(file) and not FileAccess.file_exists(file+".uid"):
				FileAccess.open(file+".uid", FileAccess.WRITE).store_line(ResourceUID.id_to_text(ResourceUID.create_id()))
		if not ClassDB.class_exists("NativePlaceGrounds"):
			if GDExtensionManager.load_extension("res://addons/world_runtime/world_runtime.gdextension")!=OK:quit(1);return
		var baker:Script=load("res://addons/addon_places/tools/bake_planting.gd")
		if baker==null or not baker.can_instantiate() or not baker.compile_sheet(HOME,output if "--planting-preview" in args else ""):quit(1);return
		print("PLACES STUDIO PASS planting")
		quit(0)
		return
	if "--bake" in args:
		var script:Script=load(KIT)
		if script==null or not script.can_instantiate():quit(1);return
		var stock:Resource=script.new().bake()
		var spec:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(HOME+"world.json"))
		if stock==null or stock.get_meta("meshes",{}).size()!=spec.models.size() or not stock.get_meta("meshes").has_all(spec.models.keys()):quit(1);return
		if ResourceSaver.save(stock,HOME+"props.res",ResourceSaver.FLAG_COMPRESS)!=OK:quit(1);return
		print("PLACES STUDIO PASS bake")
		quit(0)
		return
	if not ClassDB.class_exists("NativePlayerMovement"):
		if GDExtensionManager.load_extension("res://addons/player_runtime/player_runtime.gdextension")!=OK:quit(1);return
	var site:Script=load(HOME+"site.gd")
	var defs:Script=load(HOME+"fixtures.gd")
	var library:=preload("res://addons/addon_places/library.gd").new()
	if not library.prepare(ReviewContext.new()) or not library.activate():fail("Places catalogue");return
	var row:=library.describe(site.DATA.id)
	if row.get("editable",true) or library.resolve(site.DATA.id).get("reason")!=row.note:fail("Unregistered workshop dependencies");return
	# The studio can inspect a draft or an admitted Place without changing its state.
	if site.ENABLED:
		var decision:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(HOME+"admission.json"))
		if decision.get("id")!=row.id or decision.get("revision")!=site.DATA.revision or not decision.get("world_generation_enabled",false):fail("Missing world decision");return
	library.deactivate()
	for filename in ["building.tres","props.res","reservations.json","review.json"]:
		print("SOURCE ",filename," ",FileAccess.get_sha256(HOME+filename))
	var asset:Resource=site.asset()
	var checks:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(HOME+"review.json"))
	var world:Node3D=preload("res://addons/structures/structures_world.gd").new()
	root.add_child(world)
	if not world.prepare():fail("World preparation");return
	var meshes:Dictionary=site.read_models(HOME+"props.res")
	if not site.register(world,meshes) or not defs.define(world):fail("Place bindings "+str(meshes.keys()));return
	var cells:PackedInt32Array=asset.get_records()
	var models:Array=asset.get_model_attachments()
	var finishes:={}
	for i in range(3,cells.size(),4):
		var data:Dictionary=world.blocks.decode_block(cells[i])
		if world.blocks.encode_block(data.shape,data.rotation,data.material,data.appearance)!=cells[i]:fail("block round trip");return
		finishes[data.appearance]=true
	print("STUDIO ",cells.size()/4," cells, ",models.size()," objects, ",meshes.size()," types, materials ",finishes.keys())
	if finishes.size()!=7 or cells.size()==0 or models.is_empty():fail("Incomplete palette or prefab");return
	var boxes:Array[AABB]=[]
	for i in models.size():
		var item:Dictionary=models[i]
		var mesh:Mesh=meshes[item.model.get_slice("/",1)]
		var box:AABB=(item.transform*mesh.get_aabb()).grow(-.0001)
		for j in boxes.size():
			if boxes[j].intersects(box):
				print("OVERLAP ",i," ",item.model," ",box," vs ",j," ",models[j].model," ",boxes[j])
		boxes.append(box)
		for c in range(0,cells.size(),4):
			var cell:=Vector3(cells[c],cells[c+1],cells[c+2])
			if box.intersects(AABB(cell,Vector3.ONE)):
				print("CELL OVERLAP ",i," ",item.model," ",box," vs ",cell)
				break
	var reservations:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(HOME+"reservations.json"))
	for reservation in reservations.clearances:
		var p:Array=reservation.min
		var d:Array=reservation.size
		var bay:=AABB(Vector3(p[0],p[1],p[2]),Vector3(d[0],d[1],d[2]))
		for box in boxes:
			if box.intersects(bay):fail("Object obstructs "+reservation.name);return
		for c in range(0,cells.size(),4):
			var pos:=Vector3(cells[c],cells[c+1],cells[c+2])
			if bay.intersects(AABB(pos,Vector3.ONE)):fail("Block obstructs "+reservation.name);return
		print("CLEAR ",reservation.name," ",bay)
	world.blocks.set_focus(Vector3(0,5,0))
	world.blocks.set_collision_radius(70)
	var placer:RefCounted=ClassDB.instantiate("NativePrefabPlacement")
	var empty:PackedByteArray=world.capture_storage_snapshot()
	for yaw in ([3,2,1,0] if "--check" in args else [0]):
		if yaw!=3 and "--check" in args and not world.restore_storage_snapshot(empty):fail("reset");return
		var placement:Dictionary=placer.place(world.blocks,asset,Vector3i.ZERO,yaw,world.model_collections(),[])
		if not placement.ok:fail("rotation "+str(yaw)+" "+str(placement));return
		print("Published rotation ",yaw)
	world.blocks.flush_bakes()
	world.set_model_focus(Vector3(0,4,0))
	for n in 12:await physics_frame
	if "--check" in args:
		var snapshot:PackedByteArray=world.capture_storage_snapshot()
		if snapshot.is_empty() or not world.restore_storage_snapshot(snapshot):fail("restore");return
		world.blocks.flush_bakes()
		world.set_model_focus(Vector3(0,4,0))
		for n in 14:await physics_frame
		if not await walk(checks):return
	else:
		if not await photos(checks,models):return
	print("PLACES STUDIO PASS")
	quit(0)

func fail(why:String)->void:
	print("STUDIO FAILURE ",why)
	quit(1)

func walk(checks:Dictionary)->bool:
	var player:=CharacterBody3D.new()
	player.collision_mask=7
	player.collision_layer=8
	player.floor_snap_length=.35
	player.floor_max_angle=deg_to_rad(48)
	player.floor_constant_speed=true
	player.safe_margin=.004
	var shape:=CapsuleShape3D.new()
	shape.radius=.34
	shape.height=1.8
	var collider:=CollisionShape3D.new()
	collider.shape=shape
	collider.position.y=.9
	player.add_child(collider)
	player.position=Vector3(0,.01,9.3)
	root.add_child(player)
	var motor:RefCounted=ClassDB.instantiate("NativePlayerMovement")
	motor.set_step_radius(.34)
	var stops:Array[Vector3]=[]
	for p in checks.interior+checks["return"].slice(0,-2):
		stops.append(Vector3(p[0],p[1],p[2]))
	var visit:Dictionary=await preload("res://addons/addon_places/tools/site_review.gd").walk(self,player,motor,Transform3D.IDENTITY,stops)
	print("WALK ",visit.route)
	if not visit.ok:fail(visit.reason);return false
	return true

func scatter(mesh:Mesh,poses:Array[Transform3D])->void:
	var data:=MultiMesh.new()
	data.transform_format=MultiMesh.TRANSFORM_3D
	data.use_custom_data=true
	data.mesh=mesh
	data.instance_count=poses.size()
	for i in poses.size():
		data.set_instance_transform(i,poses[i])
		data.set_instance_custom_data(i,Color(.42,0,0,0))
	var node:=MultiMeshInstance3D.new()
	node.multimesh=data
	root.add_child(node)

func surface(name:String,at:Vector3,size:Vector2)->void:
	var node:=MeshInstance3D.new()
	var plane:=PlaneMesh.new()
	plane.size=size
	node.mesh=plane
	node.position=at
	var img:=Image.new()
	var file:="res://addons/volumetric_terrain/terrain_textures/"+name+"_albedo.trtex"
	if img.load_png_from_buffer(FileAccess.get_file_as_bytes(file))!=OK:fail(file);return
	img.generate_mipmaps()
	var mat:=StandardMaterial3D.new()
	mat.albedo_texture=ImageTexture.create_from_image(img)
	mat.uv1_scale=Vector3(size.x*.45,size.y*.45,1)
	mat.albedo_color=Color("aaa99a")
	mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	node.material_override=mat
	root.add_child(node)

func scenery()->void:
	surface("grass",Vector3(0,-.047,0),Vector2(280,280))
	surface("gravel",Vector3(0,-.024,28),Vector2(6,34))
	var src:=preload("res://addons/vegetation/source.gd").new()
	if not src.open():fail("Tree assets");return
	var trees:Mesh=src.mesh([src.material("res://addons/vegetation/bark.gdshader",0),
		src.material("res://addons/vegetation/surface.gdshader",1)])
	var rng:=RandomNumberGenerator.new()
	rng.seed=1071
	var poses:Array[Transform3D]=[]
	for i in 226:
		var x:=rng.randf_range(-48,48)
		var z:=rng.randf_range(-49,-18)
		if i<84:
			x=(1 if i%2 else -1)*rng.randf_range(23,41)
			z=rng.randf_range(-20,25)
		var basis:=Basis(Vector3.UP,rng.randf_range(-PI,PI)).scaled(Vector3.ONE*rng.randf_range(.71,1.33))
		poses.append(Transform3D(basis,Vector3(x,-.11,z)))
	scatter(trees,poses)
	for kind in [8,2]:
		var mesh:Mesh=preload("res://addons/world_ecosystem/woodland_mesh.gd").build(kind,false)
		mesh.surface_get_material(0).set_shader_parameter("wind_strength",0.0)
		poses.clear()
		for i in (580 if kind==8 else 3500):
			var x:=rng.randf_range(-28,28)
			var z:=rng.randf_range(-23,23)
			if i%3==0:z=rng.randf_range(11.76,16.75)
			if absf(x)<22 and z>-15 and z<11.62:continue
			if z>11 and absf(x)<3.55:continue
			var size:=rng.randf_range(.42,1.55)
			if z>11 and absf(x)<17:size*=.50
			poses.append(Transform3D(Basis(Vector3.UP,rng.randf_range(-PI,PI)).scaled(Vector3.ONE*size),Vector3(x,-.058,z)))
		scatter(mesh,poses)

func photos(checks:Dictionary,models:Array)->bool:
	if DisplayServer.get_name()=="headless":fail("Views need isolated rendering");return false
	var env:=Environment.new()
	env.background_mode=Environment.BG_SKY
	env.sky=Sky.new()
	var sky:=ProceduralSkyMaterial.new()
	sky.sky_top_color=Color("597695")
	sky.sky_horizon_color=Color("b0bdc4")
	env.sky.sky_material=sky
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("ced8e2")
	env.ambient_light_energy=.435
	env.tonemap_mode=Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure=.98
	env.ssao_enabled=true
	env.ssao_intensity=3
	env.ssao_radius=.73
	env.ssao_light_affect=.52
	env.fog_enabled=true
	env.fog_density=.00086
	env.fog_sky_affect=.26
	env.adjustment_enabled=true
	env.adjustment_contrast=1.08
	env.adjustment_saturation=.9
	env.fog_light_color=Color("abbfcc")
	var background:=WorldEnvironment.new()
	background.environment=env
	root.add_child(background)
	var sun:=DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-32,13,0)
	sun.light_energy=1.46
	sun.light_color=Color("ffe4be")
	sun.shadow_enabled=true
	sun.directional_shadow_max_distance=94
	root.add_child(sun)
	for item:Dictionary in models:
		if item.model!="alder_run/pendant/v1":continue
		var light:=OmniLight3D.new()
		light.position=item.transform.origin+Vector3(0,-.22,0)
		light.light_energy=1.4
		light.light_color=Color("ffb667")
		light.omni_range=5.2
		root.add_child(light)
	scenery()
	root.msaa_3d=Viewport.MSAA_4X
	var camera:=Camera3D.new()
	root.add_child(camera)
	camera.current=true
	camera.near=.04
	camera.far=210
	# The studio has a six-frame budget. Wider world views can also be requested individually.
	var args:=OS.get_cmdline_user_args()
	var views:Array=checks.views.slice(0,6) if "--views" in args else checks.views
	for arg in args:
		if arg.begins_with("--view="):
			var requested:=arg.get_slice("=",1)
			views=views.filter(func(v):return v[0]==requested)
			if views.size()!=1:fail("Expected one view "+requested);return false
	if views.is_empty() or views.size()>6:fail("Studio view budget");return false
	for row in views:
		var eye:Array=row[1]
		var aim:Array=row[2]
		camera.fov=row[3]
		camera.position=Vector3(eye[0],eye[1],eye[2])
		camera.look_at(Vector3(aim[0],aim[1],aim[2]))
		for i in 9:await process_frame
		await RenderingServer.frame_post_draw
		var img:=root.get_texture().get_image()
		if img==null or img.is_empty():fail("No frame");return false
		var quality:=.95
		var data:=img.save_jpg_to_buffer(quality)
		while data.size()>418*1024 and quality>.48:
			quality-=.04
			data=img.save_jpg_to_buffer(quality)
		if data.size()>418*1024:fail("Image exceeds reservation");return false
		var file:=FileAccess.open(output.path_join(row[0]+".jpg"),FileAccess.WRITE)
		if file==null:fail("Cannot open view");return false
		file.store_buffer(data)
		file.close()
		print("VIEW ",row[0]," ",data.size())
	return true
