# SPDX-License-Identifier: 0BSD
extends "hollow_yew_native.gd"
# Regional persistence check with four real sections in a new private archive.
# Never bind the player's persistence service or publish a selectable world.
const SEED=1703
const GENERATOR=35
const MAX_BYTES=118*1024*1024
var archive:RefCounted
var path:String
var navigation:RefCounted
var world_options:Script

func run() -> void:
	var stamp:=""
	render=OS.get_cmdline_user_args().has("--isolated-render")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--check-evidence-dir="):
			out=arg.get_slice("=",1)
		if arg.begins_with("--reopen-yew="):
			prior=arg.get_slice("=",1)
	if out.is_empty() or not OS.get_cmdline_user_args().has("--temporary") or not ProjectSettings.globalize_path("res://").replace("\\","/").contains("/.build/block_capacity/hollow_yew/"):
		quit(2)
		return
	stamp=out.get_file() if prior.is_empty() else prior
	if stamp.length()!=22 or stamp!=stamp.get_file():
		quit(2)
		return
	base=get_script().resource_path.get_base_dir().get_base_dir()
	if not FileAccess.file_exists(get_script().resource_path+".uid"):
		FileAccess.open(get_script().resource_path+".uid",FileAccess.WRITE).store_line(ResourceUID.id_to_text(ResourceUID.create_id()))
	recipe=load("res://"+LOCATION+"site.gd")
	fixtures=load(base.path_join(LOCATION+"fixtures.gd"))
	house=recipe.asset()
	meshes=recipe.read_models(recipe.PATH+"props.res")
	GDExtensionManager.load_extension("res://addons/tf_runtime/tf_runtime.gdextension")
	GDExtensionManager.load_extension("res://addons/tf_vehicles/vehicle_runtime.gdextension")
	archive=ClassDB.instantiate("NativeWorldArchive")
	navigation=ClassDB.instantiate("NativeGeneratedRegion")
	ops=ClassDB.instantiate("NativeGenerationEarthworks")
	world_options=load("res://addons/world_runtime/world_recipe.gd")
	path=ProjectSettings.globalize_path("res://checkpoints/"+stamp+"/region.trw")
	report.before=memory()
	if prior.is_empty():
		await publish_region()
	else:
		await reopen()
	report.after=memory()
	FileAccess.open(out.path_join("results.json"),FileAccess.WRITE).store_string(JSON.stringify(report))
	if report.failures.is_empty():
		print("HOLLOW YEW PASS world ",report.checks)
	quit(int(not report.failures.is_empty()))

func publish_region() -> void:
	var planner:Script=load("res://addons/world_runtime/custom_world_plan.gd")
	var context:={}
	var plan:Dictionary=planner.build(SEED,GENERATOR,world_options.DEFAULTS,"",0,null,false,[],context,true,7200)
	if not verify(plan.get("ok",false) and plan.get("placed_sites",{}).has("place.next.hollow_yew"),"expedition plan "+str(plan.get("reason",""))):
		return
	var nav:Dictionary=plan.navigation
	verify(navigation.set_plan(SEED,GENERATOR,nav.places,nav.roads),"navigation")
	job_core=context.core
	var packets:Array=ops.compile(plan.works.segments,plan.material_deposits)
	if not verify(packets.size()==plan.works.segments.size()+plan.material_deposits.size(),"complete regional edits"):
		return
	for packet in packets:
		if not Codec.reply_ok(job_core.execute(packet)):
			verify(false,"regional edits")
			return
	var game:=attach()
	var placed:=await batch(game,recipe.lot(plan.placed_sites["place.next.hollow_yew"]))
	if not verify(placed.ok,"publish crypt"):
		game.free()
		return
	var terrain:PackedByteArray=job_core.execute(Codec.command(4))
	if not verify(Codec.reply_ok(terrain),"capture density"):
		game.free()
		return
	var parts:={"terrain":terrain.slice(12),"structures":game.structures.capture_snapshot(),
		"generated_region":navigation.capture_snapshot(),"world_recipe_v1":world_options.encode(world_options.DEFAULTS)}
	var raw:PackedByteArray=archive.encode(parts)
	game.free()
	report.location=[plan.placed_sites["place.next.hollow_yew"].origin.x,plan.placed_sites["place.next.hollow_yew"].origin.y,plan.placed_sites["place.next.hollow_yew"].origin.z,plan.placed_sites["place.next.hollow_yew"].rotation]
	report.archive_size=raw.size()
	report.structure=digest(parts.structures)
	report.terrain=digest(parts.terrain)
	report.plan=plan.plan_digest
	print("CHECKPOINT ",report.location," bytes=",raw.size())
	if not verify(not raw.is_empty() and raw.size()<=MAX_BYTES and not FileAccess.file_exists(path),"bounded new checkpoint"):
		return
	if not verify(archive.acquire(path),"acquire"):
		return
	verify(archive.publish(path,raw)==OK,"atomic publication")
	archive.release()
	report.file_sha256=digest(raw)

func reopen() -> void:
	var expected:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(out.get_base_dir().path_join(prior).path_join("results.json")))
	var raw:=FileAccess.get_file_as_bytes(path)
	if not verify(raw.size()==expected.archive_size and digest(raw)==expected.file_sha256,"fresh archive"):
		return
	var decoded:Dictionary=archive.decode(raw)
	if not verify(decoded.ok,"valid archive"):
		return
	raw[raw.size()-1]^=1
	verify(not archive.decode(raw).ok,"corrupt archive rejected")
	var parts:Dictionary=decoded.sections
	var at:Array=expected.location
	var p:=Vector3(at[0],at[1],at[2])
	var turn:=int(at[3])
	verify(world_options.encode(world_options.DEFAULTS)==parts.world_recipe_v1,"recipe")
	verify(navigation.restore_snapshot(parts.generated_region),"region")
	var center:=Vector3(.5,0,.5)
	var gate:=p+center+Basis(Vector3.UP,-turn*PI*.5)*(Vector3(0,0,17)-center)
	verify(navigation.get_place_position(7200).is_equal_approx(gate),"marker points at actual gate")
	job_core=ClassDB.instantiate("TerrainCore")
	var packet:=Codec.command(5)
	packet.append_array(parts.terrain)
	if not verify(Codec.reply_ok(job_core.execute(packet)),"restore terrain"):
		return
	verify(digest(job_core.execute(Codec.command(4)).slice(12))==expected.terrain,"replayed terrain")
	var game:=attach()
	verify(game.structures.restore_snapshot(parts.structures) and digest(game.structures.capture_snapshot())==expected.structure,"structure store")
	var total:=0
	for kind in recipe.KEYS:
		total+=game.structures.model("hollow_yew/"+kind+"/v1").get_ids().size()
	verify(game.structures.blocks.stats().cells==1960 and total==103,"restored crypt")
	await inspect_site(game,p,turn)
	game.free()
