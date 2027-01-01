# SPDX-License-Identifier: 0BSD
extends "cemetery_review.gd"
const Codec = preload("res://addons/volumetric_terrain/mesh_codec.gd")
const Structures = preload("res://addons/structures/structures_world.gd")
const LOCATION = "addons/addon_places/next/hollow_yew/"
var recipe: Script
var fixtures: Script
var house: Resource
var meshes := {}
var job_core: RefCounted
var ops: RefCounted
var create := false
var prior := ""

class Backend extends RefCounted:
	var native: RefCounted
class Terrain extends Node:
	var backend := Backend.new()
	var world_ready:=true
	var pending_edit:=false
	var stopping:=false
	var diagnostics_pause_streaming:=true
	var epoch:=1
	var density_revision:=0
class Doors extends RefCounted:
	var collection: Node3D
class Host extends Node:
	var terrain:=Terrain.new()
	var structures:=Structures.new()
	var doors:=Doors.new()
	var shutdown_requested:=false

func grave(kind: String) -> void:
	super.grave(kind)
	box("ash",0,-.09,.77,.94,.18,2.1)

func attach() -> Host:
	var host:=Host.new()
	root.add_child(host)
	host.add_child(host.terrain)
	host.terrain.backend.native=job_core
	host.terrain.density_revision=job_core.execute(Codec.command(0)).decode_u32(12)
	host.add_child(host.structures)
	host.structures.collision_only=not render
	verify(host.structures.prepare(),"structures prepared")
	host.doors.collection=host.structures.register_model("architecture/wooden_door/v1",BoxMesh.new())
	verify(recipe.register(host.structures,meshes),"16 model definitions")
	verify(fixtures.define(host.structures),"durability and salvage profiles")
	var lamps_pool:Node3D=ClassDB.instantiate("NativeResidentLights")
	host.structures.add_child(lamps_pool)
	verify(lamps_pool.configure(fixtures.light_sources(host.structures,3),4),"shared light pool")
	host.structures.resident_lights=lamps_pool
	verify(host.structures.seal(),"seal")
	return host

func candidates(turn:int) -> PackedVector3Array:
	var points:=PackedVector3Array()
	for x in [736,984,1224,620,1140,890,1360,460]:
		for z in [1220,680,1060,875,1470,530,1140,760]:
			points.append(Vector3(x,turn,z))
	return points

func batch(host:Host,lot:Dictionary) -> Dictionary:
	var publisher:RefCounted=ClassDB.instantiate("NativeGenerationBuildings")
	if not publisher.start(host,[lot]):
		return {"ok":false,"reason":"Admission refused"}
	while not publisher.advance():
		await process_frame
	return publisher.get_result()

func submit(segments:Array) -> bool:
	var packets:Array=ops.compile(segments,[])
	if packets.size()!=segments.size():
		return false
	for packet in packets:
		if not Codec.reply_ok(job_core.execute(packet)):
			return false
	return true

func exercise(seed_id:int,turn:int,mode:String) -> void:
	job_core=ClassDB.instantiate("TerrainCore")
	verify(Codec.reply_ok(job_core.execute(Codec.command(6,[seed_id,19]))),"generator ready")
	var hint:=candidates(turn)
	var start:=Time.get_ticks_usec()
	var result:Dictionary=recipe.plan(job_core,house,hint,[])
	if not verify(result.ok,"bounded survey "+str([seed_id,turn,result.get("reason","")])):
		return
	var planning_us:=Time.get_ticks_usec()-start
	var origin:Vector3i=result.origin
	verify(result.max_fill<=2 and result.max_cut<=3,"cut fill")
	if mode=="negative":
		var single:=PackedVector3Array([Vector3(origin.x,turn,origin.z)])
		verify(not recipe.plan(job_core,house,single,[result.reservation]).ok,"reserved site rejected")
		var invalid:=house.duplicate(true)
		invalid.covered_cells=PackedInt32Array([0,-2,-40,-6])
		verify(not recipe.plan(job_core,invalid,single,[]).ok,"absent roof rejected")
		invalid.covered_cells=PackedInt32Array([0,-1,16,-6])
		verify(not recipe.plan(job_core,invalid,single,[]).ok,"ground floor cannot claim roof cover")
		invalid.covered_cells=house.covered_cells.slice(0,4)+house.covered_cells.slice(0,4)
		verify(not recipe.plan(job_core,invalid,single,[]).ok,"duplicate cap rejected")
		var old:=house.duplicate(true)
		old.covered_cells=PackedInt32Array()
		verify(ops.prefab_fingerprint(old)!=ops.prefab_fingerprint(house),"distinct cache key")
		verify(old.terrain_surface_sample_count(0)==7930,"unmodified exposed rule")
		result.lot.asset=old
	var segments:Array=result.segments.duplicate(true)
	if mode=="obstructed":
		# Remove the transverse gallery excavation. The foundation and
		# covered roof alone must never suffice for publication.
		segments.remove_at(3)
	if mode=="bare":
		var missing:Dictionary=segments[2].duplicate(true)
		missing.start=Vector3(origin)+Vector3(0,-1.25,-17)
		missing.finish=Vector3(origin)+Vector3(0,-1.25,-15)
		missing.clearance=3.0
		segments.append(missing)
	if not verify(submit(segments),"native master edits"):
		return
	var host:=attach()
	var snapshot:PackedByteArray=host.structures.capture_snapshot()
	var published:Dictionary=await batch(host,result.lot)
	var data={"mode":mode,"seed":seed_id,"turn":turn,"origin":str(origin),"segments":segments.size(),
		"attempts":result.attempts,"planning_us":planning_us,"survey":result.survey_count,
		"max_cut":result.max_cut,"max_fill":result.max_fill,"published":published}
	report.sites.append(data)
	if mode!="place":
		print("REJECT ",mode," ",published.get("reason"))
		var expected: String = "Missing soil" if mode=="bare" else "Terrain intersects"
		verify(not published.ok and str(published.reason).begins_with(expected),mode+" rejected for expected reason")
		verify(host.structures.capture_snapshot()==snapshot,mode+" left no publication")
		host.free()
		return
	if not verify(published.ok,"site "+str([seed_id,turn])+" "+str(published.get("reason"))):
		host.free()
		return
	var checks:Dictionary=published.checks[0]
	verify(checks.soil_cover==2640 and checks.surfaces>5554 and published.cells==1960,"all checks")
	world=host.structures.blocks
	var count:=0
	for kind in recipe.KEYS:
		var b:Node3D=host.structures.model("hollow_yew/"+kind+"/v1")
		count+=b.get_ids().size()
	verify(count==103,"prop population")
	var packed:PackedByteArray=host.structures.capture_snapshot()
	var block_data:PackedByteArray=world.capture_snapshot()
	verify(block_data.decode_u32(4)==6 and not packed.is_empty(),"compact save")
	data.structure_sha256=digest(packed)
	if render:
		await inspect_site(host,Vector3(origin))
	if create and seed_id==1703 and turn==0:
		var raw:PackedByteArray=job_core.execute(Codec.command(4)).slice(12)
		verify(raw.size()+packed.size()<1024*1024,"bounded checkpoint")
		if raw.size()+packed.size()<1024*1024:
			FileAccess.open(out.path_join("structure.bin"),FileAccess.WRITE).store_buffer(packed)
			FileAccess.open(out.path_join("terrain.bin"),FileAccess.WRITE).store_buffer(raw)
	var cell:=origin+Vector3i(-14,2,-14)
	if turn==0:
		var previous:int=world.get_cell(cell)
		var destruction:RefCounted=ClassDB.instantiate("NativeDestructionCoordinator")
		var durability:RefCounted=ClassDB.instantiate("NativeWorldDurability")
		var impact:Dictionary=destruction.execute(world,durability,PackedInt32Array([cell.x,cell.y,cell.z,previous]),0,Vector3(cell)+Vector3.ONE*.5,1)
		verify(previous>=0xa000 and previous<0xb200 and impact.ok and world.get_cell(cell)==0,"single trim damage")
		var markers:Node3D=host.structures.model("hollow_yew/stele/v1")
		var ids:PackedInt64Array=markers.get_ids()
		verify(markers.remove_instances(PackedInt64Array([ids[0]])) and markers.get_ids().size()==ids.size()-1,"grave removal")
		var altered:PackedByteArray=host.structures.capture_snapshot()
		var check:=attach()
		verify(check.structures.restore_snapshot(altered) and check.structures.capture_snapshot()==altered and check.structures.blocks.get_cell(cell)==0,"destruction survives checkpoint")
		check.free()
		verify(host.structures.capture_snapshot()!=packed,"localized edit recorded")
	var restored:=attach()
	verify(restored.structures.restore_snapshot(packed) and restored.structures.capture_snapshot()==packed,"detached structures archive")
	verify(restored.structures.blocks.capture_snapshot()==block_data,"restored blocks identical")
	restored.free()
	host.free()

func codec_check() -> void:
	var blocks:Node3D=ClassDB.instantiate("NativeBlockWorld")
	var words:={}
	for shape in range(1,40):
		for spin in (4 if shape<=8 else 24):
			for material in 4:
				for finish in range(-1,15):
					var word:int=blocks.encode_block(shape,spin,material,finish)
					var read:Dictionary=blocks.decode_block(word)
					if word<=0 or word>65535 or words.has(word) or read.get("shape")!=shape or read.rotation!=spin or read.material!=material or read.appearance!=finish:
						verify(false,"word mismatch "+str([shape,spin,material,finish,word,read]))
						blocks.free()
						return
					words[word]=true
	for w in range(1,65536):
		if not words.has(w) and not blocks.decode_block(w).is_empty():
			verify(false,"alias "+str(w))
			break
	verify(words.size()==49664,"unique words "+str(words.size()))
	report.words=words.size()
	blocks.free()

func bake_models() -> bool:
	var data:=Resource.new()
	data.set_meta("schema",1)
	data.set_meta("meshes",meshes)
	data.set_meta("palette",materials)
	for mat in materials.values():
		mat.albedo_texture=null
	var path:=out.path_join("props.res")
	if ResourceSaver.save(data,path,ResourceSaver.FLAG_COMPRESS)!=OK:
		return false
	var loaded:Dictionary=recipe.read_models(path)
	if loaded.size()!=16:
		return false
	for key in meshes:
		if not meshes[key].get_aabb().is_equal_approx(loaded[key].get_aabb()):
			return false
	meshes=loaded
	return true

func restore_checkpoint() -> void:
	var location:=out.get_base_dir().path_join(prior)
	var expected:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(location.path_join("results.json")))
	var raw:=FileAccess.get_file_as_bytes(location.path_join("terrain.bin"))
	var packed:=FileAccess.get_file_as_bytes(location.path_join("structure.bin"))
	meshes=recipe.read_models(location.path_join("props.res"))
	job_core=ClassDB.instantiate("TerrainCore")
	var packet:=Codec.command(5)
	packet.append_array(raw)
	verify(Codec.reply_ok(job_core.execute(packet)),"new process restores terrain")
	var game:=attach()
	verify(game.structures.restore_snapshot(packed),"new process restores structure store")
	verify(digest(game.structures.capture_snapshot())==expected.sites[3].structure_sha256,"fresh archive matches")
	var count:=0
	for key in recipe.KEYS:
		count+=game.structures.model("hollow_yew/"+key+"/v1").get_ids().size()
	verify(count==103 and game.structures.blocks.stats().cells==1960,"restored population")
	verify(job_core.execute(Codec.command(4)).slice(12)==raw,"restored density snapshot")
	await inspect_site(game,Vector3(736,58,1140))
	game.free()

func inspect_site(game:Host,p:Vector3,rotation:int=0) -> void:
	var basis:=Basis(Vector3.UP,-rotation*PI*.5)
	var half:=Vector3(.5,0,.5)
	var frame:=Transform3D(basis,p+half-basis*half)
	world=game.structures.blocks
	world.set_focus(p)
	world.set_collision_radius(96)
	if render:
		world.set_texture_set("terraforest")
	world.flush_bakes()
	game.structures.set_model_focus(p)
	var epoch:int=job_core.execute(Codec.command(13)).decode_u32(12)
	var faces:=PackedVector3Array()
	var ground:ShaderMaterial
	if render:
		ground=load("res://addons/volumetric_terrain/runtime_assets.gd").make_terrain_material()
		if not verify(ground!=null,"native terrain material"):
			return
		ground.set_shader_parameter("regional_temperate",true)
	var grid:=Vector3i((p/16).floor())*16
	for x in range(grid.x-48,grid.x+64,16):
		for z in range(grid.z-48,grid.z+64,16):
			# TerrainCore owns complete 32 m vertical regions.
			for y in range(maxi(0,(grid.y/32-1)*32),mini((grid.y/32+2)*32,256),32):
				var region:Dictionary=Codec.decode_mesh(job_core.build_owned_region(x,z,16,1,y,y+32,epoch))
				if not verify(not region.has("error"),"terrain region "+str([x,y,z,region.get("error","")])):
					return
				faces.append_array(region.faces)
				if render and not region.faces.is_empty():
					var surface_mesh:=ArrayMesh.new()
					surface_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,region.arrays)
					var section:=MeshInstance3D.new()
					section.mesh=surface_mesh
					section.material_override=ground
					game.add_child(section)
	var field:=StaticBody3D.new()
	var shape:=ConcavePolygonShape3D.new()
	shape.set_faces(faces)
	var collision:=CollisionShape3D.new()
	collision.shape=shape
	field.add_child(collision)
	game.add_child(field)
	var bounds:AABB=house.placement_bounds(Vector3i(p),rotation)
	for j in 100:
		await physics_frame
		if j>8 and game.structures.is_collision_region_ready(bounds):
			break
	verify(game.structures.is_collision_region_ready(bounds),"structure collision ready")
	if render:
		moss=Node3D.new()
		root.add_child(moss)
		setup_light()
		for child in root.get_children():
			if child is OmniLight3D:
				child.free()
		for shot in [["cemetery",Vector3(5.55,3.54,14.55),Vector3(-.25,2.13,.7),48],
				["grounds",Vector3(-17,27,31),Vector3(0,0,-2),60],
				["descent",Vector3(.06,1.38,-1.22),Vector3(0,-4.41,-8.92),69],
				["nave",Vector3(.42,-4.32,-8.30),Vector3(0,-4.28,-17),72]]:
			var eye:Vector3=frame*shot[1]
			game.structures.set_model_focus(eye)
			await shoot(shot[0],eye,frame*shot[2],shot[3],shot[0]=="nave")
			report.views[shot[0]]["resident"]=game.structures.resident_lights.statistics()
		verify(report.views.nave.resident.active>0 and report.views.nave.resident.active<=4,"native resident crypt lighting")
		return
	var player:=CharacterBody3D.new()
	var motor:RefCounted=ClassDB.instantiate("NativePlayerMovement")
	verify(motor.configure_body(player),"actual player body")
	# demo/world.gd::_setup_scene extends the base terrain-only layer mask.
	player.collision_mask |= 14
	game.add_child(player)
	var approach:=Vector3(.03,0,21)
	var query:=PhysicsRayQueryParameters3D.create(frame*approach+Vector3.UP,frame*approach+Vector3.DOWN,1)
	var hit:=field.get_world_3d().direct_space_state.intersect_ray(query)
	if not verify(hit.get("collider")==field and hit.normal.y>.90,"walkable approach terrain"):
		return
	approach.y=hit.position.y-p.y
	player.position=frame*approach+Vector3.UP*.08
	var stops:=[Vector3(0,0,1.2)]
	for z in [-12.0,-16.0,-19.405]:
		stops.append(Vector3(0,-6,z))
		for side in [-1,1]:
			stops.append(Vector3(5.25*side,-6,z))
			stops.append(Vector3(0,-6,z))
	stops.append(Vector3(0,-6,-8.8))
	stops.append(Vector3(0,0,1.2))
	stops.append(approach)
	var tick:=0
	for goal:Vector3 in stops:
		var done:=false
		for j in 360:
			await physics_frame
			tick+=1
			var delta:Vector3=frame*goal-player.position
			delta.y=0
			if delta.length()<.10 and absf(player.position.y-p.y-goal.y)<.22:
				done=true
				break
			motor.set_simulation_tick(tick)
			if not motor.prepare_movement(player,delta.normalized(),1./60.,false,false) or not motor.integrate_prepared(player,1./60.):
				break
		if not verify(done,"walk "+str(goal)+" from "+str(player.position-p)):
			break
	verify(player.is_on_floor() and absf(player.position.y-p.y-approach.y)<.035,"land on surveyed approach")
	print("WALK ticks=",tick," finish=",player.position-p," terrain=",approach.y)
	game.structures.set_model_focus(p+Vector3.RIGHT*650)
	world.set_focus(p+Vector3.RIGHT*650)
	for j in 30:
		await physics_frame
	verify(not game.structures.is_collision_region_ready(bounds),"distant collision retires")
	game.structures.set_model_focus(p)
	world.set_focus(p)
	for j in 120:
		await physics_frame
		if game.structures.is_collision_region_ready(bounds):
			break
	verify(game.structures.is_collision_region_ready(bounds),"local collision restores")

func region_check(action:String) -> void:
	var art:Script=load("res://addons/structures/props/world_art.gd")
	for id in ["table","storage_chest","shelf"]:
		if not verify(load(art.path(id)) is Mesh,"furnishing mesh "+id):
			return
	for index in range(1,11):
		var folder:="res://addons/structures/packs/homestead_%02d/"%index
		if not verify(FileAccess.file_exists(folder+"pack.json"),"furnishing pack "+folder):
			return
		for item in JSON.parse_string(FileAccess.get_file_as_string(folder+"pack.json")).objects:
			if not verify(load(folder+"models/"+item.id+".tres") is Mesh,"pack mesh "+item.id):
				return
	var enabled:=action!="baseline"
	var island:=action=="island"
	var generation:=38 if island else 35
	var seed_id:=1703
	if not ClassDB.class_exists("NativeRoadJourney"):
		GDExtensionManager.load_extension("res://addons/tf_vehicles/vehicle_runtime.gdextension")
	var planner:Script=load("res://addons/world_runtime/custom_world_plan.gd")
	var options:Script=load("res://addons/world_runtime/world_recipe.gd")
	var context:={}
	var t:=Time.get_ticks_usec()
	var plan:Dictionary=planner.build(seed_id,generation,options.INHABITED_ISLAND if island else options.DEFAULTS,"",0,null,false,[],context,enabled,7200 if enabled else 0)
	report.planner_us=Time.get_ticks_usec()-t
	if not verify(plan.get("ok",false),"regional plan "+str(plan.get("reason",""))):
		return
	report.plan_memory=memory()
	report.generator=generation
	report.seed=seed_id
	report.buildings=plan.building_count
	report.place=plan.get("placed_sites",{}).get("place.next.hollow_yew",{})
	report.recipe_digest=plan.plan_digest
	if not verify(plan.get("placed_sites",{}).has("place.next.hollow_yew")==enabled,"regional registration "+str(plan.get("skipped_sites",{}).get("place.next.hollow_yew",""))):
		return
	var nav:Dictionary=plan.navigation
	var region:RefCounted=ClassDB.instantiate("NativeGeneratedRegion")
	verify(region.set_plan(seed_id,generation,nav.places,nav.roads),"navigation catalog")
	var replay:RefCounted=ClassDB.instantiate("NativeGeneratedRegion")
	verify(replay.restore_snapshot(region.capture_snapshot()),"navigation restore")
	var edits:int=report.place.get("edits",0)
	var segments:Array=plan.works.segments
	var prefix:Array=segments.slice(0,segments.size()-edits)
	report.edits=segments.size()
	report.ordinary_edits=digest(var_to_bytes(ops.compile(prefix,[])))
	report.ordinary_navigation=digest(var_to_bytes([nav.roads,nav.places.slice(0,nav.places.size()-int(enabled))]))
	var lots:=[]
	for district:Dictionary in plan.sites:
		for home:Dictionary in district.lots:
			lots.append([home.origin,home.rotation,home.label,ops.prefab_fingerprint(home.asset)])
	report.ordinary_lots=digest(var_to_bytes(lots))
	report.minerals=plan.get("material_deposits",[]).size()
	job_core=context.core
	t=Time.get_ticks_usec()
	var packets:Array=ops.compile(segments,plan.get("material_deposits",[]))
	if not verify(packets.size()==segments.size()+report.minerals,"master plan compilation"):
		return
	for index in packets.size():
		if not Codec.reply_ok(job_core.execute(packets[index])):
			verify(false,"grade failed at "+str(index))
			return
	report.grade_us=Time.get_ticks_usec()-t
	report.grade_memory=memory()
	print("REGION ",action," ",report.place," edits=",report.edits," us=",report.planner_us,"/",report.grade_us)
	if enabled:
		verify(replay.get_place_position(7200).is_equal_approx(report.place.entrance),"map pin restored")
		meshes=recipe.read_models(recipe.PATH+"props.res")
		var game:=attach()
		var published:=await batch(game,recipe.lot(report.place))
		report.publication=published
		if verify(published.ok,"placement on regional terrain "+str(published.get("reason",""))):
			verify(published.cells==1960 and published.checks[0].soil_cover==2640,"regional footprint")
			report.archive=digest(game.structures.capture_snapshot())
			if render or island:
				await inspect_site(game,Vector3(report.place.origin),report.place.rotation)
		game.free()

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--restore="):
			prior=arg.get_slice("=",1)
		if arg.begins_with("--check-evidence-dir="):
			out=arg.get_slice("=",1)
	if out.is_empty() or not args.has("--temporary") or args.has("--isolated-render"):
		quit(2)
		return
	create=args.has("--create")
	render=args.has("--isolated-render")
	base=get_script().resource_path.get_base_dir().get_base_dir()
	recipe=load(base.path_join(LOCATION+"site.gd"))
	house=load(base.path_join(LOCATION+"site.tres"))
	ops=ClassDB.instantiate("NativeGenerationEarthworks")
	if not verify(house!=null and ops.has_method("plan_covered_site"),"native runtime"):
		quit(1)
		return
	fixtures=load(base.path_join(LOCATION+"fixtures.gd"))
	for path in [get_script().resource_path,recipe.resource_path,fixtures.resource_path]:
		if not FileAccess.file_exists(path+".uid") and not str(path).begins_with("res://"):
			FileAccess.open(path+".uid",FileAccess.WRITE).store_line(ResourceUID.id_to_text(ResourceUID.create_id()))
	report.sites=[]
	report.before=memory()
	for action in ["baseline","region","island"]:
		if args.has("--"+action):
			await region_check(action)
			report.after=memory()
			FileAccess.open(out.path_join("results.json"),FileAccess.WRITE).store_string(JSON.stringify(report))
			if report.failures.is_empty():
				print("HOLLOW YEW PASS ",report.checks)
			quit(int(not report.failures.is_empty()))
			return
	codec_check()
	if not prior.is_empty():
		await restore_checkpoint()
		if report.failures.is_empty():
			print("HOLLOW YEW PASS restore ",report.checks)
		quit(int(not report.failures.is_empty()))
		return
	palette()
	# The two right hinges are aliases. Only bake the 16 authored meshes.
	for k in recipe.DATA.models:
		meshes[k]=asset(k)
	if create and not verify(bake_models(),"standalone mesh catalog"):
		quit(1)
		return
	for mode in ["negative","bare","obstructed"]:
		await exercise(1703,0,mode)
	for seed_id in [1703,42,0]:
		for turn in 4:
			await exercise(seed_id,turn,"place")
	report.after=memory()
	FileAccess.open(out.path_join("results.json"),FileAccess.WRITE).store_string(JSON.stringify(report))
	if report.failures.is_empty() and report.sites.size()==15:
		print("HOLLOW YEW PASS ",report.checks)
		quit(0)
	else:
		quit(1)
