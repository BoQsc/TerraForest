# SPDX-License-Identifier: 0BSD
extends "hollow_yew_game.gd"
# Exercise the production lot list and publication transaction in RAM. The
# fixture owns no player, slot, map cache or publication directory.
func run()->void:
	var args:=OS.get_cmdline_user_args()
	for argument in args:
		if argument.begins_with("--check-evidence-dir="):
			output=argument.get_slice("=",1)
	if output.is_empty() or not args.has("--temporary") or not args.has("--yew-batch") or DisplayServer.get_name()!="headless" or not mount():
		quit(2)
		return
	if not FileAccess.file_exists(get_script().resource_path+".uid"):
		FileAccess.open(get_script().resource_path+".uid",FileAccess.WRITE).store_line(ResourceUID.id_to_text(ResourceUID.create_id()))
	var launch:Script=load("res://addons/world_runtime/session_options.gd")
	launch.set_arguments(PackedStringArray(["--temporary","--no-derived-cache","--no-audio"]),true)
	var experiment:Script=load("res://tests/hollow_yew_native.gd")
	var host:Node=experiment.Host.new()
	root.add_child(host)
	host.add_child(host.terrain)
	host.structures.collision_only=true
	host.structures.generation_only=true
	var services:Script=load("res://addons/world_runtime/world_services.gd")
	var catalog:Dictionary=await services.prepare_catalog(host,host.structures,null,PROJECT+"scene_review/no_mods.cfg",
		func(_stage:String):await process_frame,
		func()->bool:
			host.doors.collection=host.structures.model("architecture/wooden_door/v1")
			return host.doors.collection!=null)
	if check(catalog.structures_ready and host.structures.seal(),"world catalog"):
		await publish(host)
	host.free()
	await process_frame
	report.peak=OS.get_static_memory_peak_usage()
	report.failures=failures
	FileAccess.open(output.path_join("results.json"),FileAccess.WRITE).store_string(JSON.stringify(report))
	if not failures:print("HOLLOW YEW BATCH PASS")
	quit(int(failures!=0))

func publish(host:Node)->void:
	var planner:Script=load("res://addons/world_runtime/custom_world_plan.gd")
	var options:Script=load("res://addons/world_runtime/world_recipe.gd")
	var task:Script=load("res://addons/world_runtime/generate_world_task.gd")
	var codec:Script=load("res://addons/volumetric_terrain/mesh_codec.gd")
	var context:={}
	var started:=Time.get_ticks_usec()
	var plan:Dictionary=planner.build(1703,35,options.DEFAULTS,"",0,null,false,[],context)
	report.planner_us=Time.get_ticks_usec()-started
	if not check(plan.get("ok",false) and plan.get("placed_sites",{}).has("place.next.hollow_yew"),"automatic inclusion "+str(plan.get("reason",""))):return
	# The planner's cache key fingerprints the canonical DLL on disk.
	# In this private process it actually executes the mounted DLL. First
	# reproduce the exact live digest, then account for that single field.
	var survey:Script=load("res://addons/world_runtime/survey_cache.gd")
	var packed:Dictionary=plan.duplicate(true)
	for name in ["mineral_plan_ms","plan","market","plan_digest","cache_hit","cache_persisted","worker_ms","cache_profile","cache_path"]:
		packed.erase(name)
	for name in ["watchtowers","exploration"]:
		if packed.has(name):packed[name].erase("worker_ms")
	for district:Dictionary in packed.sites:
		for home:Dictionary in district.lots:home.erase("asset")
	report.source_digest=survey.digest(var_to_bytes(packed)).hex_encode()
	if not check(report.source_digest==plan.plan_digest,"cache serialization"):return
	var path:="addons/structures/bin/structures.windows.template_debug.x86_64.dll"
	report.installed=FileAccess.get_sha256("res://"+path)
	report.mounted=FileAccess.get_sha256(PROJECT+path)
	var fields:PackedStringArray=packed.recipe_key.split("|")
	if not check(fields[5]==report.installed and report.installed!=report.mounted,"structures cache field"):return
	fields[5]=report.mounted
	packed.recipe_key="|".join(fields)
	report.digest=survey.digest(var_to_bytes(packed)).hex_encode()
	report.watchtowers=plan.get("watchtowers",{}).get("sites",[]).size()
	if not check(plan.placed_sites["place.next.hollow_yew"].entrance.is_equal_approx(GATE),"planned gate"):return
	var homes:Array=[]
	for district:Dictionary in plan.sites:homes.append_array(district.lots)
	var lots:Array=task.building_publication(homes,plan)
	if not check(lots.size()==homes.size()+1 and lots[-1].label=="Hollow Yew","one independent cemetery"):return
	report.homes=homes.size()
	report.models=host.structures.model_collections().size()
	print("YEW_PLAN ",homes.size()," + 1 in ",report.planner_us)
	var ops:RefCounted=ClassDB.instantiate("NativeGenerationEarthworks")
	var packets:Array=ops.compile(plan.works.segments,plan.material_deposits)
	if not check(packets.size()==6398,"complete grading and minerals"):return
	started=Time.get_ticks_usec()
	for packet in packets:
		if not check(codec.reply_ok(context.core.execute(packet)),"apply master plan"):return
	report.grade_us=Time.get_ticks_usec()-started
	host.terrain.backend.native=context.core
	host.terrain.density_revision=context.core.execute(codec.command(0)).decode_u32(12)
	var publisher:RefCounted=ClassDB.instantiate("NativeGenerationBuildings")
	if not check(publisher.start(host,lots),"native admission"):return
	while not publisher.advance():await process_frame
	var result:Dictionary=publisher.get_result()
	report.publication=result
	print("YEW_PUBLISHED ",result.buildings," buildings ",result.cells," cells ",result.profile)
	if not check(result.ok and result.buildings==lots.size(),"all buildings "+str(result.reason)):return
	check(result.checks[-1].get("soil_cover",0)==2640,"roof soil")
	report.props=0
	for key in target.KEYS:
		report.props+=host.structures.model("hollow_yew/"+key+"/v1").get_ids().size()
	check(report.props==103,"published objects")
	var snapshot:PackedByteArray=host.structures.capture_snapshot()
	check(not snapshot.is_empty(),"structure archive")
	report.snapshot_bytes=snapshot.size()
	var hash:=HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(snapshot)
	report.snapshot=hash.finish().hex_encode()
	check(host.structures.restore_snapshot(snapshot) and host.structures.capture_snapshot()==snapshot,"complete batch round trip")
