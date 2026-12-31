# SPDX-License-Identifier: 0BSD
extends "hollow_yew_game.gd"
# Run the shipping world creation task through arrival in a temporary world.
# No slot commit, no generated map export and no write access to player worlds.
var task:Node
var phase:=""
var control:=false
func run()->void:
	var args:=OS.get_cmdline_user_args()
	var slot:=""
	for argument in args:
		if argument.begins_with("--check-evidence-dir="):
			output=argument.get_slice("=",1)
		if argument.begins_with("--world-slot=check_"):
			slot=argument
	var mounted:=args.has("--yew-mounted-control")
	control=mounted or args.has("--yew-control")
	if output.is_empty() or slot.is_empty() or not args.has("--temporary") or control==args.has("--yew-generate") or DisplayServer.get_name()!="headless":
		quit(2)
		return
	if control and not mounted:
		target=load(SITE)
		if not check(not target.ENABLED,"installed baseline"):quit(1);return
	elif not mount(not control):
		quit(2)
		return
	if not FileAccess.file_exists(get_script().resource_path+".uid"):
		FileAccess.open(get_script().resource_path+".uid",FileAccess.WRITE).store_line(ResourceUID.id_to_text(ResourceUID.create_id()))
	var area:=PROJECT+"scene_review/generation/"+output.get_file()
	if not check(FileAccess.file_exists(area+"/owner.json"),"unadmitted task"):quit(1);return
	var launch:Script=load("res://addons/world_runtime/session_options.gd")
	var recipe:Script=load("res://addons/world_runtime/world_recipe.gd")
	launch.set_arguments(PackedStringArray(["--temporary","--no-derived-cache","--no-audio",
		"--world-seed=1703","--world-generator=35",slot,"--world-recipe="+Marshalls.raw_to_base64(recipe.encode(recipe.DEFAULTS)),
		"--preparation-output="+ProjectSettings.globalize_path(area),"--actors","--ground-cover","--vehicle-fleet","--gameplay-construction"]),true)
	task=load("res://addons/world_runtime/generate_world_task.gd").new()
	task.private_preparation=true
	task.progress_changed.connect(observe)
	report.control=control
	report.private_loader=mounted or not control
	report.phases={}
	report.before=[OS.get_static_memory_usage(),Performance.get_monitor(Performance.OBJECT_COUNT)]
	var started:=Time.get_ticks_msec()
	root.add_child(task)
	var code:int=await task.finished
	check(code==0 and report.get("published",false),"generation stopped at "+phase)
	report.elapsed_ms=Time.get_ticks_msec()-started
	task.queue_free()
	await process_frame
	report.peak=OS.get_static_memory_peak_usage()
	report.failures=failures
	FileAccess.open(output.path_join("results.json"),FileAccess.WRITE).store_string(JSON.stringify(report))
	if not failures:print("HOLLOW YEW GENERATION PASS")
	quit(int(failures!=0))

func observe(stage:String,_done:int,_total:int,_details:Dictionary)->void:
	if stage==phase:return
	phase=stage
	report.phases[stage]=[Time.get_ticks_usec(),OS.get_static_memory_usage(),Performance.get_monitor(Performance.OBJECT_COUNT)]
	print("YEW_GENERATION ",Time.get_ticks_msec()," ",stage)
	if stage!="World generation complete":return
	for game:Node in root.get_children():
		if game.scene_file_path!="res://demo/world.tscn":continue
		report.published=true
		report.props=0
		for key in target.KEYS:
			var collection:Node3D=game.structures.model("hollow_yew/"+key+"/v1")
			if not check((collection==null)==control,"model registration"):return
			if collection!=null:report.props+=collection.get_ids().size()
		check(report.props==(0 if control else 103) and game.temporary_world,"temporary publication")
		var plan:Dictionary=game.generated_region.store.get_plan()
		var places:Array=plan.places.filter(func(item):return item.id!=7200)
		var survey:Script=load("res://addons/world_runtime/survey_cache.gd")
		report.ordinary_map=survey.digest(var_to_bytes([plan.roads,places])).hex_encode()
		check(places.size()==plan.places.size()-(0 if control else 1),"marker count")
		if not control:
			var marker:Vector3=game.generated_region.store.get_place_position(7200)
			report.marker=str(marker)
			check(marker.is_equal_approx(GATE),"arrival marker")
		report.places=game.world_map.places.size()
		report.roads=game.world_map.roads.size()
		report.models=game.structures.model_collections().size()
		check(report.places>1 and report.roads>0,"regional navigation")
		return
