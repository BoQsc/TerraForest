# SPDX-License-Identifier: 0BSD
extends SceneTree
## Hollow Yew. Isolated native block + prop application, never loaded by gameplay.
const SITE := "339bf5349a9129850458"
const PREFAB := "reviews/cemetery/hollow_yew.tres"
var base: String
var out: String
var render := false
var world: Node3D
var library := {}
var bounds := {}
var report := {"views": {}, "failures": [], "checks": 0}
var materials := {}
var geom := {}
var camera: Camera3D
var env: Environment
var sun: DirectionalLight3D
var lamps := []
var moss: Node3D
var seeded := RandomNumberGenerator.new()

func _initialize() -> void:
	run.call_deferred()

func verify(pass_test: bool, label: String) -> bool:
	report.checks += 1
	if not pass_test:
		report.failures.append(label)
		print("FAIL ",label)
	return pass_test

func digest(data: PackedByteArray) -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(data)
	return ctx.finish().hex_encode()

func tex(file: String) -> Texture2D:
	var im := Image.new()
	if not verify(im.load_png_from_buffer(FileAccess.get_file_as_bytes(base.path_join(file))) == OK,file):
		return null
	im.generate_mipmaps()
	return ImageTexture.create_from_image(im)

func paint(key: String,tint: String,texture: Texture2D=null,metal:=0.0,rough:=0.88) -> void:
	var m := StandardMaterial3D.new()
	m.albedo_color=Color(tint)
	m.albedo_texture=texture
	m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.metallic=metal
	m.roughness=rough
	materials[key]=m

func palette() -> void:
	var e: Array=load("res://addons/structures/textures/arrays/expansion_v2.res").get_meta("images")
	var y: Array=load("res://addons/structures/textures/town_and_yard/surfaces.res").get_meta("images")
	var gray:=tex("addons/structures/textures/terraforest/concrete_albedo.png")
	var worn:=tex("addons/structures/textures/terraforest/metal_albedo.png")
	paint("ivory","ffefda",gray)
	paint("gray","b4b6a8",gray)
	paint("dark","676962",gray)
	paint("ash","969591",ImageTexture.create_from_image(e[7]))
	paint("trim","ffffff",ImageTexture.create_from_image(e[2]))
	paint("pine","ffffff",ImageTexture.create_from_image(y[1]))
	paint("iron","555452",worn,0.64,0.52)
	paint("bronze","dfab60",worn,0.48,0.56)
	paint("wax","c5b694")
	paint("flame","ffda90")
	materials.flame.emission_enabled=true
	materials.flame.emission=Color("ffb456")
	materials.flame.emission_energy_multiplier=1.75

# Render assets are assembled once in the authoring fixture. NativeStaticBatch
# owns each placed identity, its collision proxy and its saved transform.
func surface(key: String) -> SurfaceTool:
	if not geom.has(key):
		var tool:=SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		tool.set_material(materials[key])
		geom[key]=tool
	return geom[key]

func piece(source: Mesh, key: String, at: Vector3, basis:=Basis.IDENTITY) -> void:
	surface(key).append_from(source,0,Transform3D(basis,at))

func box(key: String,x:float,y:float,z:float,w:float,h:float,d:float,tilt:=0.0) -> void:
	var b:=BoxMesh.new()
	b.size=Vector3(w,h,d)
	piece(b,key,Vector3(x,y,z),Basis(Vector3.BACK,tilt))

func cone(key:String,at:Vector3,bottom:float,top:float,h:float,n:=12) -> void:
	var m:=CylinderMesh.new()
	m.height=h
	m.top_radius=top
	m.bottom_radius=bottom
	m.radial_segments=n
	m.rings=1
	piece(m,key,at)

func ring(key:String,x:float,y:float,z:float,r:float,gauge:float) -> void:
	var m:=TorusMesh.new()
	m.inner_radius=r-gauge
	m.outer_radius=r+gauge
	m.rings=28
	m.ring_segments=8
	piece(m,key,Vector3(x,y,z),Basis(Vector3.RIGHT,PI*.5))

func crosspiece(key:String,x:float,y:float,z:float,h:float,t:float) -> void:
	box(key,x,y,z,h*.155,h,t)
	for s in [-1,1]:
		box(key,x+s*h*.201,y+h*.175,z,h*.25,h*.15,t)
		box(key,x+s*h*.321,y+h*.175,z,h*.045,h*.208,t*1.07)
	box(key,x,y+h*.465,z,h*.21,h*.066,t*1.07)

func cross_top(h:float,foot:float,stone:String) -> void:
	box("ash",0,foot+.07,0,h*.66,.14,h*.43)
	box(stone,0,foot+.19,0,h*.48,.10,h*.35)
	crosspiece(stone,0,foot+.24+h/2,0,h,.17)
	ring(stone,0,foot+.24+h*.675,0,h*.214,h*.033)
	crosspiece("dark",0,foot+.24+h*.54,.089,h*.60,.012)

func candle(x:float,y:float,z:float,h:float) -> void:
	cone("wax",Vector3(x,y+h/2,z),.044,.041,h)
	cone("flame",Vector3(x,y+h+.034,z),.021,.001,.068,8)

func lantern(y:float,z:float) -> void:
	box("iron",0,y+.016,z,.275,.047,.275)
	box("flame",0,y+.205,z,.173,.315,.173)
	for s in [-1,1]:
		for t in [-1,1]:
			box("iron",s*.098,y+.20,z+t*.098,.021,.34,.021)
		box("iron",0,y+.20,z+s*.10,.012,.33,.017)
		box("iron",s*.10,y+.20,z,.017,.33,.012)
	box("bronze",0,y+.37,z,.264,.039,.264)
	cone("iron",Vector3(0,y+.451,z),.225,.058,.129,4)
	cone("bronze",Vector3(0,y+.546,z),.041,.001,.076)

func fence(w:float,h:float) -> void:
	var count:=roundi(w/.158)
	for j in count:
		var x:float=((float(j)+.5)/count-.5)*w
		var tip:=h*(1.0-.12*absf(2*x/w))
		box("iron",x,(tip-.095)/2,0,.026,tip-.095,.026)
		cone("iron",Vector3(x,tip-.065,0),.059,0,.13,4)
		box("bronze",x,tip-.137,0,.05,.043,.05)
	for f in [.17,.66,.76]:
		box("iron",0,h*f,0,w,.04,.049)
	for s in [-1,1]:
		box("iron",s*(w*.5-.035),h*.45,0,.055,h*.90,.055)
	if w>1.3:
		ring("iron",0,h*.43,0,.34,.028)
		crosspiece("iron",0,h*.43,0,.66,.048)

func grave(kind: String) -> void:
	var stone: String="ivory" if kind=="round" else "gray"
	box("ash",0,.055,.77,.94,.11,2.1)
	box("dark",0,.114,.95,.8,.046,1.56)
	box("gray",0,.162,.95,.715,.06,1.48)
	box("dark",0,.194,.96,.092,.008,.94)
	box("dark",0,.195,.73,.48,.008,.088)
	box(stone,0,.176,0,.88,.17,.46)
	box("ash",0,.279,0,.78,.062,.38)
	if kind=="cross":
		cross_top(1.05,.31,stone)
	else:
		var tall:=.92 if kind=="round" else 1.13
		box(stone,0,.31+tall/2,0,.698,tall,.188)
		box("dark",0,.34+tall*.48,.097,.57,tall*.82,.027)
		box(stone,0,.34+tall*.48,.111,.52,tall*.76,.012)
		if kind=="round":
			var drum:=CylinderMesh.new()
			drum.top_radius=.35
			drum.bottom_radius=.35
			drum.height=.184
			drum.radial_segments=32
			piece(drum,stone,Vector3(0,1.226,0),Basis(Vector3.RIGHT,PI/2))
			ring("dark",0,1.233,.106,.167,.014)
			crosspiece("dark",0,1.188,.133,.35,.017)
		else:
			box("ash",0,1.46,0,.79,.07,.29)
			box(stone,0,1.525,0,.73,.064,.26)
			crosspiece("dark",0,1.074,.133,.43,.018)
		box("dark",0,.645,.123,.399,.146,.014)
		box("bronze",0,.645,.133,.361,.114,.009)
		for side in [-1,1]:
			box("iron",side*.147,.645,.14,.018,.018,.009,.7854)
	if kind=="round":
		candle(.29,.11,1.735,.18)
		candle(.14,.11,1.76,.11)

func tomb() -> void:
	box("ash",0,.090,0,1.04,.18,2.36)
	box("gray",0,.228,0,.97,.103,2.22)
	box("dark",0,.52,0,.85,.5,2.09)
	for s in [-1,1]:
		for t in [-1,1]:
			box("ivory",s*.419,.52,t*1.014,.125,.51,.132)
		for k in [-1,0,1]:
			box("gray",s*.43,.515,k*.639,.052,.356,.54)
		box("gray",0,.52,s*1.05,.59,.35,.056)
		crosspiece("bronze",0,.51,s*1.086,.303,.021)
	box("ash",0,.793,0,1.018,.088,2.255)
	box("ivory",0,.88,0,1.08,.111,2.37)
	box("gray",0,.97,0,.95,.07,2.24)
	box("dark",0,1.018,0,.138,.034,1.68)
	box("dark",0,1.024,-.386,.665,.035,.137)
	for s in [-1,1]:
		box("bronze",s*.414,1.013,0,.021,.02,2.021)
		box("bronze",0,1.013,s*1.01,.85,.02,.021)

func asset(kind:String) -> ArrayMesh:
	geom.clear()
	match kind:
		"stele","cross","round":
			grave(kind)
		"chest":
			tomb()
		"railing":
			fence(.994,.897)
		"gate":
			fence(1.71,2.38)
		"grille":
			fence(1.87,1.32)
		"leaf":
			box("pine",0,.965,0,.931,1.924,.091)
			for y in [.174,1.012,1.74]:
				box("iron",0,y,0,.942,.084,.114)
				for x in [-.368,-.162,.162,.368]:
					box("bronze",x,y,0,.028,.028,.126)
			ring("bronze",.306,.94,.068,.071,.011)
			ring("bronze",.306,.94,-.068,.071,.011)
		"gate_finial":
			box("ash",0,.055,0,1.1,.11,1.1)
			cone("gray",Vector3(0,.224,0),.37,.19,.228,8)
			lantern(.34,0)
		"beacon":
			cone("ash",Vector3(0,.081,0),.25,.214,.16,8)
			cone("iron",Vector3(0,.314,0),.136,.064,.308)
			cone("iron",Vector3(0,1.149,0),.061,.044,1.38)
			for y in [.49,1.64,1.8]:
				cone("bronze",Vector3(0,y,0),.085,.085,.043)
			lantern(1.83,0)
		"sconce":
			box("iron",0,.233,0,.136,.48,.054)
			box("bronze",0,.05,.145,.05,.05,.27)
			lantern(.061,.236)
		"crest":
			cross_top(1.45,0,"trim")
		"relief":
			box("ash",0,0,.04,2.58,.806,.133)
			box("iron",0,0,.126,2.34,.687,.068)
			ring("bronze",0,0,.171,.246,.024)
			crosspiece("bronze",0,-.015,.181,.514,.041)
			for s in [-1,1]:
				for y in [-.05,.05]:
					box("bronze",s*.698,y,.163,.645,.017,.025)
				for k in 5:
					box("bronze",s*(.426+k*.132),0,.166,.032,.21-.03*k,.023)
		"ossuary":
			box("ash",0,1.52,.184,2.38,3.04,.345)
			for i in 2:
				for j in 4:
					var x:float=i*1.14-.57
					var y:float=j*.719+.46
					box("gray" if (i+j)%3 else "ivory",x,y,.394,1.085,.651,.109)
					box("dark",x,y,.45,.53,.222,.047)
					ring("bronze",x,y,.49,.078,.013)
			box("gray",0,3.112,.275,2.58,.145,.547)
		"shrine":
			box("ash",0,1.681,0,2.16,3.362,.295)
			box("dark",0,1.78,.16,1.78,2.78,.124)
			ring("bronze",0,2.361,.237,.587,.041)
			crosspiece("ivory",0,1.962,.288,2.18,.117)
			for s in [-1,1]:
				box("ivory",s*1.034,1.57,.14,.204,3.14,.28)
			box("gray",0,3.277,.037,2.526,.232,.521)
			box("gray",0,.361,.178,2.29,.722,.578)
			box("ivory",0,.775,.176,2.45,.117,.679)
			for x in [-.9,-.72,-.55,.47,.71,.9]:
				candle(x,.834,.381,.13+absf(x)*.21)
		"vigil":
			cone("iron",Vector3(0,.069,0),.26,.162,.135)
			cone("bronze",Vector3(0,.601,0),.061,.032,.93)
			cone("iron",Vector3(0,1.114,0),.164,.266,.12)
			for i in 7:
				candle(.15*cos(i*.898),1.173,.15*sin(i*.898),.165+(i%3)*.07)
	var mesh:=ArrayMesh.new()
	for key in geom:
		var st:SurfaceTool=geom[key]
		st.commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count()-1,materials[key])
	return mesh

func register_models(prefab:Resource) -> void:
	for item in prefab.get_model_attachments():
		var id:String=item.model
		var kind:=id.get_slice("/",1)
		if not library.has(id):
			var mesh:=asset(kind)
			bounds[id]=mesh.get_aabb()
			var batch:Node3D=ClassDB.instantiate("NativeStaticBatch")
			verify(batch.configure_asset(id,mesh),id+" configured")
			verify(batch.lock_asset_identity(),id+" identity")
			if kind=="sconce":
				# Avoid projecting a magnified silhouette of the housing
				# backwards over the pier from its own point light.
				batch.set_casts_shadows(false)
			verify(batch.configure_render_streaming(true,128,128,4*1024*1024,12,2*1024*1024),id+" pages")
			verify(batch.configure_collision(mesh.get_aabb(),96,256,32),id+" collision")
			root.add_child(batch)
			batch.set_render_focus(Vector3(0,-2,-4))
			batch.set_collision_focus(Vector3(0,-2,-4))
			library[id]=batch
		if kind in ["sconce","beacon","vigil","gate_finial"]:
			var height:float={"sconce":.256,"beacon":2.04,"vigil":1.55,"gate_finial":.55}[kind]
			lamps.append(item.transform*Vector3(0,height,.535 if kind=="sconce" else .19))

func validate_route() -> void:
	var samples:=PackedVector3Array()
	var expected:=PackedByteArray()
	var route:=PackedVector3Array()
	for i in range(146):
		var z:=16.9375-i*.25
		var y:float=clampf(ceilf((z+1)*4)*.25,-6,0)
		route.append(Vector3(0,y,z))
	for z in [-12.0,-16.0,-19.405]:
		for side in [-1,1]:
			for i in range(5,25):
				route.append(Vector3(i*.25*side,-6,z))
	for side in [-1,1]:
		for i in 9:
			route.append(Vector3(side*1.58,-6,-19.405-i*.25))
		for i in 36:
			route.append(Vector3(side*5.25,-6,-11.125-i*.25))
	for point in route:
		for dx in [-.32,0,.32]:
			for h in [-.033,.057,.59,1.31,1.83]:
				samples.append(point+Vector3(dx,h,0))
				expected.append(int(h<0))
	var got:=PackedByteArray()
	for start in range(0,samples.size(),4096):
		got.append_array(world.sample_solid(samples.slice(start,start+4096)))
	if got!=expected:
		for i in mini(got.size(),expected.size()):
			if got[i]!=expected[i]:
				print("Block path mismatch ",samples[i]," expected ",expected[i])
				break
	verify(got==expected,"floor and headroom on six gallery approaches, nave and stair")
	report.path_probes=samples.size()
	var clear:=true
	for b in library.values():
		var tests:Array[Transform3D]=[]
		for point in route:
			tests.append(Transform3D(Basis.IDENTITY,point))
		var bits:PackedByteArray=b.overlap_mask(tests,AABB(Vector3(-.29,.035,-.29),Vector3(.58,1.81,.58)))
		clear=clear and bits.size()==route.size() and not bits.has(1)
	verify(clear,"passage clear of model bounds")

func memory() -> Dictionary:
	return {"objects":Performance.get_monitor(Performance.OBJECT_COUNT),"bytes":OS.get_static_memory_usage(),
		"peak":OS.get_static_memory_peak_usage(),"textures":Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)}

func prepare(prefab: Resource) -> bool:
	world=ClassDB.instantiate("NativeBlockWorld")
	root.add_child(world)
	world.set_process(false)
	world.set_collision_radius(96)
	world.set_focus(Vector3(0,-3,-4))
	verify(world.set_texture_set("terraforest"),"base set")
	verify(world.has_method("bind_capacity_surfaces"),"isolated native extensions")
	palette()
	register_models(prefab)
	var placer:RefCounted=ClassDB.instantiate("NativePrefabPlacement")
	report.before=memory()
	var t0:=Time.get_ticks_usec()
	var result:Dictionary=placer.place(world,prefab,Vector3i.ZERO,0,library,[])
	if not verify(result.ok,"native placement "+str(result.get("error",result.get("reason","")))):
		print(result)
		# Diagnostic only. Identify the conflicting authored cell after the
		# native placement transaction rejects an overlap.
		var coords:PackedInt32Array=prefab.get_records()
		var placed: Array[AABB]=[]
		for item in prefab.get_model_attachments():
			var bb:AABB=(item.transform*bounds[item.model]).grow(-.0001)
			for prev in placed:
				if prev.intersects(bb):
					print("Object overlap ",item.model," ",bb," other ",prev)
			placed.append(bb)
			for j in range(0,coords.size(),4):
				var pos:=Vector3(coords[j],coords[j+1],coords[j+2])
				if bb.intersects(AABB(pos,Vector3.ONE)):
					print("Overlap ",item.model," ",bb," at ",pos)
					break
		return false
	var t1:=Time.get_ticks_usec()
	world.flush_bakes()
	var t2:=Time.get_ticks_usec()
	var saved:PackedByteArray=world.capture_snapshot()
	var t3:=Time.get_ticks_usec()
	verify(saved.decode_u32(4)==5 and world.restore_snapshot(saved) and world.capture_snapshot()==saved,"trial v5 roundtrip")
	world.flush_bakes()
	report.elapsed_us=[t1-t0,t2-t1,t3-t2,Time.get_ticks_usec()-t3]
	report.stats=world.stats()
	report.snapshot=digest(saved)
	report.models=result.models
	report.attachments={}
	report.model_validation=result.timing
	verify(report.stats.cells==prefab.get_cell_count() and report.stats.dirty_chunks==0 and report.stats.worker_jobs==0,"complete block bake")
	var total:=0
	for key in library:
		var b:Node3D=library[key]
		var count:int=b.get_ids().size()
		total+=count
		var bytes:PackedByteArray=b.capture_snapshot()
		verify(b.validate_snapshot(bytes) and b.restore_snapshot(bytes) and b.capture_snapshot()==bytes,key+" roundtrip")
		report.attachments[key]=count
	verify(total==result.models and total==prefab.get_model_attachments().size(),"all attached identities")
	validate_route()
	report.after=memory()
	return true

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	render=args.has("--isolated-render")
	for arg in args:
		if arg.begins_with("--check-evidence-dir="):
			out=arg.get_slice("=",1)
	if out.is_empty() or not args.has("--temporary") or not ProjectSettings.globalize_path("res://").replace("\\","/").contains("/.build/block_capacity/fixtures/"+SITE+"/"):
		quit(2)
		return
	var path:String=get_script().resource_path
	base=path.get_base_dir().get_base_dir()
	if not FileAccess.file_exists(path+".uid"):
		FileAccess.open(path+".uid",FileAccess.WRITE).store_line(ResourceUID.id_to_text(ResourceUID.create_id()))
	verify(not root.use_occlusion_culling,"occlusion disabled")
	var prefab:Resource=load(base.path_join(PREFAB))
	if verify(prefab!=null,"native review asset") and prepare(prefab):
		for i in 30:
			await process_frame
		var ready:=true
		for batch in library.values():
			ready=ready and batch.is_render_region_ready(prefab.get_bounds()) and batch.is_collision_region_ready(prefab.get_bounds())
		verify(ready,"model publication and collisions")
		if render and report.failures.is_empty():
			await gallery()
	report.final=memory()
	FileAccess.open(out.path_join("results.json"),FileAccess.WRITE).store_string(JSON.stringify(report))
	if report.failures.is_empty() and (not render or report.views.size()==6):
		print("CEMETERY PASS ",report.checks," checks ",report.stats.cells," cells ",report.models," models")
		quit()
	else:
		quit(1)

func instance_group(mesh: Mesh,poses: Array[Transform3D],shadows:=true) -> void:
	var mm:=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.mesh=mesh
	mm.instance_count=poses.size()
	for i in poses.size():
		mm.set_instance_transform(i,poses[i])
	var batch:=MultiMeshInstance3D.new()
	batch.multimesh=mm
	if not shadows:
		batch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	moss.add_child(batch)

func woodland() -> void:
	# The surrounding stage samples the existing spruce model and ground art
	# directly. No imports, saved scene or generated terrain edits.
	moss=Node3D.new()
	root.add_child(moss)
	var earth:=tex("addons/volumetric_terrain/terrain_textures/grass_albedo.trtex")
	for rect:Rect2 in [Rect2(-80,-80,75,160),Rect2(5,-80,75,160),Rect2(-5,-80,10,72),Rect2(-5,1,10,79)]:
		var soil:=StandardMaterial3D.new()
		soil.albedo_texture=earth
		soil.albedo_color=Color("92917a")
		soil.uv1_scale=Vector3(rect.size.x/6,rect.size.y/6,1)
		soil.uv1_offset=Vector3(rect.position.x/6,rect.position.y/6,0)
		soil.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		var plane:=PlaneMesh.new()
		plane.size=rect.size
		plane.material=soil
		var ground:=MeshInstance3D.new()
		ground.mesh=plane
		ground.position=Vector3(rect.get_center().x,-.011,rect.get_center().y)
		moss.add_child(ground)
	var decoder=load(base.path_join("addons/tf_runtime/engine/model_buffers.gd"))
	var file:=FileAccess.open(base.path_join("addons/vegetation/data/source.bin"),FileAccess.READ)
	verify(file.get_buffer(4).get_string_from_ascii()=="F11M" and file.get_32()==2,"spruce asset")
	var spruce:=ArrayMesh.new()
	for i in 2:
		var verts:=file.get_32()
		var indices:=file.get_32()
		verify(file.get_32()==i,"spruce surface")
		var arr:Array=decoder.surface(file,verts,indices)
		spruce.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr)
		var skin:=StandardMaterial3D.new()
		skin.albedo_texture=tex("addons/vegetation/data/"+("Bark" if i==0 else "Needles")+".BaseColor.trtex")
		skin.vertex_color_use_as_albedo=true
		skin.roughness=1
		skin.cull_mode=BaseMaterial3D.CULL_DISABLED
		if i==1:
			skin.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			skin.alpha_scissor_threshold=.24
		spruce.surface_set_material(i,skin)
	seeded.seed=7185
	var forest:Array[Transform3D]=[]
	for i in 74:
		var rad:=seeded.randf_range(20,54)
		var theta:=i*2.4001
		var at:=Vector3(sin(theta)*rad,-.2,cos(theta)*rad)
		if absf(at.x)<18 and at.z> -18 and at.z<28:
			continue
		forest.append(Transform3D(Basis(Vector3.UP,theta).scaled(Vector3.ONE*seeded.randf_range(.66,1.34)),at))
	# A second line of smaller spruce behind the walls softens the transition
	# from the site to the temporary flat woodland surround.
	for j in 22:
		var theta:=2.1+j*.109
		var at:=Vector3(sin(theta)*19.5,-.17,cos(theta)*20.5)
		forest.append(Transform3D(Basis(Vector3.UP,theta).scaled(Vector3.ONE*(.51+.19*sin(4.6*j))),at))
	instance_group(spruce,forest,false)
	forest.clear()
	for pt:Vector3 in [Vector3(-10,0,4.2),Vector3(-7,0,-6),Vector3(7,0,-4),Vector3(10,0,1.2),Vector3(-12,0,-12),Vector3(12.5,0,10.7)]:
		forest.append(Transform3D(Basis(Vector3.UP,pt.x).scaled(Vector3.ONE*.726),pt-Vector3.UP*.15))
	instance_group(spruce,forest)
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 32:
		var a:=i*2.4
		var s:=Vector3(cos(a),0,sin(a))
		var v:=s.cross(Vector3.UP)*seeded.randf_range(.009,.027)
		var u:=s*seeded.randf_range(.012,.134)
		var tip:=u+s*seeded.randf_range(.045,.201)+Vector3.UP*seeded.randf_range(.109,.362)
		for p in [u-v,u+v,tip]:
			st.set_normal((Vector3.UP+s*.38).normalized())
			st.set_color(Color("aaa064").srgb_to_linear() if p==tip else Color("374021").srgb_to_linear())
			st.add_vertex(p)
	var m:=StandardMaterial3D.new()
	m.vertex_color_use_as_albedo=true
	m.cull_mode=BaseMaterial3D.CULL_DISABLED
	st.set_material(m)
	var tufts:Array[Transform3D]=[]
	for i in 3600:
		var x:=seeded.randf_range(-18,18)
		var z:=seeded.randf_range(-15,19)
		if absf(x)<2.33 or (absf(x)<6.13 and z<4.0 and z> -8.5):
			continue
		var at:=Vector3(x,-.018,z)
		tufts.append(Transform3D(Basis(Vector3.UP,x).scaled(Vector3.ONE*seeded.randf_range(.33,1.18)),at))
	instance_group(st.commit(),tufts,false)

func setup_light() -> void:
	env=Environment.new()
	env.background_mode=Environment.BG_SKY
	env.sky=Sky.new()
	var sk:=ProceduralSkyMaterial.new()
	sk.sky_top_color=Color("4e6577")
	sk.sky_horizon_color=Color("bfc9c5")
	sk.ground_horizon_color=Color("a7b3b0")
	sk.ground_bottom_color=Color("4a5353")
	env.sky.sky_material=sk
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("c4d2ec")
	env.reflected_light_source=Environment.REFLECTION_SOURCE_DISABLED
	env.ssao_enabled=true
	env.ssao_intensity=3.0
	env.ssao_radius=.68
	env.ssao_light_affect=.48
	env.tonemap_mode=Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure=1.02
	env.glow_enabled=true
	env.glow_intensity=.19
	env.glow_bloom=.018
	env.fog_enabled=true
	env.fog_light_color=Color("aebfc2")
	env.fog_sky_affect=.6
	var sky_node:=WorldEnvironment.new()
	sky_node.environment=env
	root.add_child(sky_node)
	sun=DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-31,46,0)
	sun.light_energy=1.42
	sun.light_color=Color("ffdfad")
	sun.light_angular_distance=.72
	sun.shadow_enabled=true
	sun.directional_shadow_max_distance=65
	root.add_child(sun)
	for at:Vector3 in lamps:
		var light:=OmniLight3D.new()
		light.position=at
		light.light_color=Color("ffac60")
		light.light_energy=1.63 if at.y<0 else .96
		light.omni_attenuation=1.27
		light.omni_range=4.76 if at.y<0 else 3.8
		light.shadow_enabled=at.y<0 and is_equal_approx(absf(at.x),2.5) and at.z > -17
		light.light_size=.055
		root.add_child(light)
	var fill:=OmniLight3D.new()
	fill.position=Vector3(0,2.38,-2.14)
	fill.light_color=Color("f9bb73")
	fill.light_energy=1.55
	fill.omni_range=5.1
	root.add_child(fill)
	camera=Camera3D.new()
	camera.current=true
	camera.near=.042
	camera.far=108
	root.add_child(camera)
	root.msaa_3d=Viewport.MSAA_4X
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)

func shoot(label:String,at:Vector3,aim:Vector3,lens:float,down:=false) -> void:
	camera.position=at
	camera.fov=lens
	camera.look_at(aim)
	sun.visible=not down
	moss.visible=not down
	env.fog_density=.0038 if not down else .002
	env.fog_light_energy=.46 if not down else .14
	env.ambient_light_energy=.38 if not down else .145
	for i in 28:
		await RenderingServer.frame_post_draw
	var row:={"cpu":[],"gpu":[],"interval":[],"before":memory(),"from":str(at),"to":str(aim),"fov":lens}
	var rid:=root.get_viewport_rid()
	var last:=Time.get_ticks_usec()
	for i in 32:
		await RenderingServer.frame_post_draw
		var now:=Time.get_ticks_usec()
		row.interval.append(now-last)
		last=now
		row.cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(rid))
		row.gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(rid))
	row.draws=Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	row.primitives=Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
	row.after=memory()
	var image:=root.get_texture().get_image()
	row.pixels=digest(image.get_data())
	for q in [.97,.93,.89,.84,.78,.70,.60,.48,.36]:
		var data:=image.save_jpg_to_buffer(q)
		if data.size()>0 and data.size()<=480*1024:
			FileAccess.open(out.path_join(label+".jpg"),FileAccess.WRITE).store_buffer(data)
			row.jpeg=digest(data)
			break
	verify(row.has("jpeg"),label+" captured")
	report.views[label]=row

func gallery() -> void:
	woodland()
	setup_light()
	await shoot("cemetery",Vector3(5.55,3.54,14.55),Vector3(-.25,2.13,.7),48)
	await shoot("portal",Vector3(-2.87,1.82,10.5),Vector3(-.32,3.54,.72),52)
	await shoot("grounds",Vector3(-11.3,25.0,26.5),Vector3(0,0,4.25),60)
	await shoot("descent",Vector3(.06,1.38,-1.22),Vector3(0,-4.41,-8.92),69)
	await shoot("nave",Vector3(.42,-4.32,-8.30),Vector3(0,-4.28,-17),72,true)
	await shoot("vault",Vector3(4.45,-4.31,-12.87),Vector3(7.43,-4.83,-16.32),65,true)
