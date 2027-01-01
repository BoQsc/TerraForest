# SPDX-License-Identifier: 0BSD
extends RefCounted
## Each check runs after resolving an installed or privately staged runtime.
## Derive all site-specific expectations from the compiled entry.
const Registry = preload("../runtime/registry.gd")
const Recipe = preload("res://addons/world_runtime/world_recipe.gd")
const Planner = preload("res://addons/world_runtime/world_generation_plan.gd")
const Survey = preload("res://addons/world_runtime/survey_cache.gd")
var tree: SceneTree
var request: Dictionary
var report: Dictionary
var entry: Dictionary
var options: Dictionary

func check(ok:bool, reason:String) -> bool:
	return tree.check(ok,reason)

func run(owner:SceneTree) -> void:
	tree=owner
	request=tree.request
	report=tree.report
	entry=tree.entry
	options={"expedition":Recipe.DEFAULTS, "metropolis":Recipe.METROPOLIS,
			"island":Recipe.INHABITED_ISLAND}[request.recipe].duplicate(true)
	if request.recipe=="island":options.introduction=1
	if entry.site.DATA.has("start") and request.enabled:options["start_id"]=entry.site.DATA.start.id
	match request.mode:
		"compat":compatibility()
		"validate","occupied":await validate_generation()
		"encounters":
			var audit:Script=load("res://addons/addon_places/tools/encounter_audit.gd")
			if check(audit!=null and audit.can_instantiate(),"encounter audit"):await audit.new().run(tree)
		"providers":provider_budget()
		"catalogue":catalogue()
		"textureio","prefetchio","inputio":
			var probe:Script=load("res://addons/addon_places/tools/startup_probe.gd")
			if check(probe!=null and probe.can_instantiate(),"texture loader probe"):await probe.probe(tree)
		"replay":
			var replay:Script=load("res://addons/addon_places/tools/checkpoint_review.gd")
			if not check(replay!=null and replay.can_instantiate(),"checkpoint reader"):return
			var observer:RefCounted=replay.new()
			await observer.run(tree)
		"scatter":
			var script:Script=load("res://addons/addon_places/tools/scatter_cost.gd")
			if not check(script!=null and script.can_instantiate(),"cover assembly probe"):return
			var probe:RefCounted=script.new()
			await probe.run(tree)
		"approach":
			var script:Script=load("res://addons/addon_places/tools/approach_audit.gd")
			if not check(script!=null and script.can_instantiate(),"approach mask probe"):return
			await script.probe(tree)
		"fixtures":
			var script:Script=load("res://addons/addon_places/tools/fixture_probe.gd")
			if not check(script!=null and script.can_instantiate(),"fixture registration driver"):return
			await script.probe(tree)
		"placement","limits":
			var script:Script=load("res://addons/addon_places/tools/placement_cost.gd")
			if not check(script!=null and script.can_instantiate(),"placement cost driver"):return
			var comparison:RefCounted=script.new()
			if request.mode=="limits":await comparison.limits(tree)
			else:await comparison.run(tree)
		"contacts","rotations":
			var script:Script=load("res://addons/addon_places/tools/contact_audit.gd")
			if not check(script!=null and script.can_instantiate(),"contact audit driver"):return
			var audit:RefCounted=script.new()
			if request.mode=="rotations":await audit.rotations(tree)
			else:await audit.run(tree,options)
		"plan":await plan()
		"survey":await survey()
		_:await browser()

func sha(value:PackedByteArray) -> String:
	return Survey.digest(value).hex_encode()

func usage() -> Dictionary:
	return {"bytes":OS.get_static_memory_usage(),"peak":OS.get_static_memory_peak_usage(),
		"objects":Performance.get_monitor(Performance.OBJECT_COUNT),
		"resources":Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)}

func compatibility() -> void:
	var world:Node3D=ClassDB.instantiate("NativeBlockWorld")
	var words:=PackedByteArray()
	words.resize(65536)
	var classic:=PackedByteArray()
	var word_count:=0
	var seen:=0
	var extended:bool=report.native_grounds
	var before:=Time.get_ticks_usec()
	for shape in range(1,40 if extended else 37):
		for spin in (4 if shape<=8 else 24):
			for material in 4:
				for finish in range(-1,15):
					var word:int=world.encode_block(shape,spin,material,finish)
					var read:Dictionary=world.decode_block(word)
					if not check(word>0 and word<=65535 and words[word]==0 and read.get("shape")==shape and
							read.rotation==spin and read.material==material and read.appearance==finish,"block word round trip"):
						world.free()
						return
					words[word]=1
					if shape<=36:
						classic.append(word&255)
						classic.append(word>>8)
					word_count+=1
		if shape==36:report.classic_us=Time.get_ticks_usec()-before
	for word in range(1,65536):
		if not world.decode_block(word).is_empty():
			if not check(words[word]==1,"unexpected block identifier"):break
			seen+=1
	report.classic_sha=sha(classic)
	report.words=word_count
	check(seen==word_count and seen==(49664 if extended else 45056),"unique supported encodings")
	report.archives={}
	var restore:Node3D=ClassDB.instantiate("NativeBlockWorld")
	for sample:Array in [[1,1,-1],[2,9,-1],[3,12,0],[4,24,8],[6,39,14]]:
		if sample[0]==6 and not extended:continue
		var cell:int=world.encode_block(sample[1],1,2,sample[2])
		if not check(world.set_cells(PackedInt32Array([sample[0],0,0,cell])),"write block"):break
		var snapshot:PackedByteArray=world.capture_snapshot()
		if not check(snapshot.size()>=44 and snapshot[4]==sample[0] and restore.restore_snapshot(snapshot)
				and snapshot==restore.capture_snapshot(),"stable save v"+str(sample[0])):break
		report.archives[str(sample[0])]=sha(snapshot)
		# A recomputed checksum must not make an invalid version valid.
		for bad in ([5,4] if sample[0]==6 else [5]):
			var payload:=snapshot.slice(0,-32)
			payload[4]=bad
			payload.append_array(Survey.digest(payload))
			check(not restore.restore_snapshot(payload) and restore.capture_snapshot()==snapshot,"transactional version rejection")
		if sample[0]==1:
			# The first RLE record starts after the header and chunk key.
			# Keep the checksum valid and challenge the parser itself.
			for record in [[24,0],[24,4097],[26,65535]]:
				var broken:=snapshot.slice(0,-32)
				broken.encode_u16(record[0],record[1])
				broken.append_array(Survey.digest(broken))
				check(not restore.restore_snapshot(broken) and restore.capture_snapshot()==snapshot,
						"invalid run must leave live cells intact")
	marker_test(world)
	edit_contract()
	archive_boundaries()
	archive_cost(classic)
	world.free()
	restore.free()

func archive_boundaries()->void:
	# Change the checksummed data itself, independently of cell assignment.
	var blocks:Node3D=ClassDB.instantiate("NativeBlockWorld")
	var maximum:=1048575
	var limits:=PackedInt32Array([-maximum,-maximum,-maximum,1,maximum,maximum,maximum,1])
	check(blocks.set_cells(limits),"both valid coordinate corners")
	var saved:PackedByteArray=blocks.capture_snapshot()
	check(blocks.validate_snapshot(saved) and blocks.restore_snapshot(saved) and
			blocks.capture_snapshot()==saved,"valid corner runs")
	var empty:=PackedInt32Array([0,0,0,1])
	var one:Node3D=ClassDB.instantiate("NativeBlockWorld")
	check(one.set_cells(empty),"single cell at origin")
	var archive:PackedByteArray=one.capture_snapshot().slice(0,-32)
	var invalid:Array[PackedByteArray]=[]
	for key in [12,16,20]:
		var broken:=archive.duplicate()
		broken.encode_s32(key,-65536)
		invalid.append(broken)
	var repeated:=archive.duplicate()
	repeated.append_array(archive.slice(12))
	repeated.encode_u32(8,2)
	invalid.append(repeated)
	var vacant:=archive.duplicate()
	vacant.encode_u16(26,0)
	invalid.append(vacant)
	invalid.append(archive.slice(0,-1))
	for payload in invalid:
		payload.append_array(Survey.digest(payload))
		check(not blocks.validate_snapshot(payload) and not blocks.restore_snapshot(payload) and
				blocks.capture_snapshot()==saved,"reject invalid chunk without touching live data")
	report.boundaries={"accepted":sha(saved),"rejected":invalid.size()}
	one.free()
	blocks.free()

func edit_contract()->void:
	var blocks:Node3D=ClassDB.instantiate("NativeBlockWorld")
	var changes: Array[AABB]=[]
	blocks.cells_changed.connect(func(bounds:AABB):changes.append(bounds))
	check(blocks.configure_history(65536,8),"history budget")
	var empty:PackedByteArray=blocks.capture_snapshot()
	# Duplicate writes, negative chunks, crossing a storage page, then
	# revisiting a previously staged chunk with its original value.
	var batch:=PackedInt32Array([-17,-2,63,1, -16,-2,63,2, 17,3,63,3,
			16,4,65,4, -17,-2,63,2, -16,-2,63,0])
	check(blocks.set_cells(batch),"ordered block batch")
	var baseline:PackedByteArray=blocks.capture_snapshot()
	var expected:=AABB(Vector3(-17,-2,63),Vector3(35,7,3))
	check(changes.size()==1 and changes[0]==expected and blocks.get_cell(Vector3i(-17,-2,63))==2
			and blocks.get_cell(Vector3i(-16,-2,63))==0,"exact touched bounds and last write")
	for bad in [PackedInt32Array([0,1,2]),PackedInt32Array([0,1,2,1,0,1,3,65535]),
			PackedInt32Array([0,1,2,1,1048576,0,0,1])]:
		check(not blocks.set_cells(bad) and blocks.capture_snapshot()==baseline and changes.size()==1,
				"transactional rejection")
	check(blocks.undo() and blocks.capture_snapshot()==empty,"undo across chunks")
	check(not blocks.redo(expected) and blocks.capture_snapshot()==empty,"protected redo")
	check(blocks.redo() and blocks.capture_snapshot()==baseline,"redo across chunks")
	blocks.clear_history()
	var page:PackedByteArray=blocks.capture_region(Vector3i.ZERO)
	check(blocks.validate_region_snapshot(page) and blocks.unload_region(page),"unload a populated region")
	check(not blocks.set_cells(PackedInt32Array([-17,-2,63,0,17,3,63,2])) and blocks.get_cell(Vector3i(-17,-2,63))==2,
			"no partial write into a paged region")
	check(blocks.restore_region(page,PackedByteArray()) and blocks.capture_snapshot()==baseline,"restore region order")
	var limits:=PackedInt32Array([-1048575,0,0,1,1048575,0,0,1])
	check(blocks.set_cells(limits) and changes[-1]==AABB(Vector3(-1048575,0,0),Vector3(2097151,1,1)),
			"exact bounds at both cell limits")
	report.edits={"sha":sha(baseline),"page":sha(page),"bounds":str(expected),"signals":changes.size()}
	blocks.free()

func archive_cost(classic:PackedByteArray)->void:
	# Round trip each shipped code once in a real block collection. Setup
	# uses a fixed spatial layout outside the timed interval. No meshing
	# or physics callbacks are required to read a save.
	var count:=classic.size()>>1
	var cells:=PackedInt32Array()
	cells.resize(count*4)
	for i in count:
		cells[4*i]=i%64
		cells[4*i+1]=i>>12
		cells[4*i+2]=(i>>6)%64
		cells[4*i+3]=classic.decode_u16(i*2)
	var meter:RefCounted=ClassDB.instantiate("NativeResourceUsage")
	report.round_trip=[]
	report.ordinary=count
	var dense:=measure_archive(cells,meter)
	if dense.is_empty():return
	report.round_trip=dense.samples
	report.stage_cycles={"dense":dense.cycles}
	report.batch_sha=dense.sha
	report.batch_size=dense.size_bytes

	# Mixed singletons, long runs and partially occupied slices on both
	# sides of the coordinate origin. Keep the same number of public edits.
	# Reserve the first word for a v4 face so both saves must be v4.
	var courses:=PackedInt32Array()
	courses.resize(count*4)
	for i in count:
		var col:=i%256
		courses[4*i]=col-128
		courses[4*i+1]=(i>>8)%11-5
		courses[4*i+2]=floori((i>>8)/11.0)*16-128
		courses[4*i+3]=classic.decode_u16(((i>>6)%(count-1)+1)*2)
	courses[3]=classic.decode_u16(2*(count-1))
	report.courses=measure_archive(courses,meter)
	if not report.courses.is_empty():report.stage_cycles.sparse=report.courses.cycles

func measure_archive(cells:PackedInt32Array,meter:RefCounted)->Dictionary:
	var capture:={"samples":[],"cycles":[],"edits":cells.size()>>2}
	for trial in 9:
		var blocks:Node3D=ClassDB.instantiate("NativeBlockWorld")
		var restore:Node3D=ClassDB.instantiate("NativeBlockWorld")
		var before:=OS.get_static_memory_usage()
		var first:PackedInt64Array=meter.thread_work()
		var begin:=Time.get_ticks_usec()
		var ok:bool=blocks.set_cells(cells)
		var write:=Time.get_ticks_usec()
		var edited:PackedInt64Array=meter.thread_work()
		var snapshot:PackedByteArray=blocks.capture_snapshot()
		var captured:=Time.get_ticks_usec()
		var encoded:PackedInt64Array=meter.thread_work()
		ok=ok and restore.restore_snapshot(snapshot)
		var end:=Time.get_ticks_usec()
		var last:PackedInt64Array=meter.thread_work()
		capture.cycles.append([edited[0]-first[0],encoded[0]-edited[0],last[0]-encoded[0]])
		capture.samples.append([end-begin,last[0]-first[0],last[1]-first[1],
				OS.get_static_memory_usage()-before,write-begin,captured-write,end-captured])
		if trial==0:
			capture.sha=sha(snapshot)
			capture.size_bytes=snapshot.size()
			ok=ok and archive_columns(cells,blocks,restore)
		ok=ok and snapshot.size()>44 and snapshot[4]==4 and sha(snapshot)==capture.sha and restore.capture_snapshot()==snapshot
		blocks.free()
		restore.free()
		if not check(ok,"unchanged complete v4 collection"):return {}
	return capture

func archive_columns(cells:PackedInt32Array,blocks:Node3D,restored:Node3D)->bool:
	# The renderer and growth masks use per-column occupancy. Equal encoded
	# cells alone cannot detect an incorrect height bit or transposed axis.
	var poses:Array[Transform3D]=[]
	var expected:=PackedByteArray()
	for i in range(0,cells.size(),97*4):
		var origin:=Vector3i(cells[i],cells[i+1],cells[i+2])
		for delta in [Vector3i.ZERO,Vector3i.UP,Vector3i.DOWN,Vector3i.LEFT,
				Vector3i.FORWARD,Vector3i.BACK,Vector3i(0,16,0),Vector3i(0,-16,0)]:
			var p:Vector3i=origin+delta
			poses.append(Transform3D(Basis.IDENTITY,Vector3(p)))
			expected.append(int(blocks.get_cell(p)!=0))
	var bounds:=AABB(Vector3(.125,.125,.125),Vector3(.75,.75,.75))
	return expected.has(0) and expected.has(1) and blocks.overlap_mask(poses,bounds)==expected \
			and restored.overlap_mask(poses,bounds)==expected

func marker_test(world:Node3D)->void:
	const Helper=preload("site_review.gd")
	var asset:Resource=ClassDB.instantiate("NativeBlockPrefab")
	if not check(asset.configure(PackedInt32Array([-1,0,0,1, 0,0,0,1, -1,1,-1,1])),"stock marker fixture"):return
	report.stock_turns=0
	for turn in 4:
		var origin:=Vector3i(64+turn*32,7,128)
		if not check(world.place_prefab(asset,origin,turn),"stock quarter turn"):return
		var frame:=Helper.frame({"rotation":turn,"origin":origin})
		var gate:=frame*Vector3(0,0,3.5)
		var candidates:=Helper.published_frames(world,asset,gate,3.5)
		if not check(candidates.size()==1 and candidates[0].is_equal_approx(frame),"stock marker recovery "+str(turn)):return
		report.stock_turns+=1
	check(Helper.published_frames(world,asset,Vector3.ZERO,3.5).is_empty(),"missing attachment position")

func survey() -> void:
	# Production retains the raw source meshes before handing prefab work
	# to the planner. Keep them alive across cold plans. Otherwise the next
	# worker can create a material while the last worker's meshes are freed.
	var inputs:=preload("res://addons/world_runtime/startup_resources.gd").new()
	var started:=Time.get_ticks_usec()
	var ready:bool=await inputs.prepare_authoring(tree.root)
	var references:=PackedStringArray()
	for resource:Resource in inputs.retained:references.append(resource.resource_path)
	if not check(ready and inputs.authoring_prepared and inputs.authoring_count>4
			and inputs.authoring_count==references.size(),"planner authoring inputs"):return
	report.authoring={"inputs":inputs.authoring_count,"us":Time.get_ticks_usec()-started,
			"sha256":"\n".join(references).sha256_text()}
	if request.has("survey_cases"):await survey_group()
	else:await plan()
	check(inputs.retained.size()==references.size(),"retained inputs across cold plans")

func survey_group()->void:
	var settings:=request
	var output:=report
	var jobs:Array=settings.survey_cases
	if not check(settings.mode=="survey" and jobs.size()>=2 and jobs.size()<=9,"bounded survey"):return
	output.cases=[]
	for scenario:Array in jobs:
		# Each plan gets a new worker, options and graph with no disk cache.
		# Reuse only the loaded scripts, libraries and authored resources.
		request=settings.duplicate()
		request.recipe=scenario[0];request.generator=scenario[1];request.seed=scenario[2]
		options={"expedition":Recipe.DEFAULTS, "metropolis":Recipe.METROPOLIS,
				"island":Recipe.INHABITED_ISLAND}[request.recipe].duplicate(true)
		if request.recipe=="island":options.introduction=1
		report={}
		var before:int=tree.failures.size()
		await plan()
		# Keep the failed case in the report. Finish the other seeds in this
		# bounded group so the author can diagnose every rejected preset.
		if not report.has("first") or tree.failures.size()!=before or report.first.cache_hit:
			check(false,"uncached survey "+str(scenario))
			output.cases.append({"scenario":scenario,"failures":tree.failures.slice(before)})
			continue
		output.cases.append({"scenario":scenario,"plan":report.first})
		# Let any unretained recipe instances leave the main queue before
		# a fresh generation worker takes ownership of the next preset.
		await tree.process_frame
		await tree.process_frame
	request=settings
	report=output
	check(output.cases.size()==jobs.size(),"all survey cases")

func build_plan(progress:RefCounted) -> Dictionary:
	return Planner.build(int(request.seed),int(request.generator),true,true,"" if request.mode=="survey" else "user://generation_plans",options,progress)

func plan() -> void:
	report.before=usage()
	for step in (["first"] if request.mode=="survey" else ["first","repeat"]):
		var thread:=Thread.new()
		var progress:=preload("res://addons/world_runtime/world_plan_progress.gd").new()
		var start:=Time.get_ticks_usec()
		var next:=start+10000000
		print("PLACES PLANNING ",request.recipe," seed ",request.seed," version ",request.generator)
		if not check(thread.start(build_plan.bind(progress))==OK,"start regional planner"):return
		while thread.is_alive():
			await tree.process_frame
			if Time.get_ticks_usec()>=next:
				next=Time.get_ticks_usec()+10000000
				var state:Dictionary=progress.snapshot()
				print("PLACES SURVEY ",request.recipe," ",request.seed," ",state.get("activity","starting"),
						" ",state.get("completed",0),"/",state.get("total",0))
		var result:Dictionary=thread.wait_to_finish()
		var dt:=Time.get_ticks_usec()-start
		if request.get("diagnose_layout",false) and request.mode=="survey" and not result.get("ok",false):
			# Only a known upstream layout refusal is diagnostic data. Missing
			# or malformed inputs, publication errors and site failures still fail.
			if str(result.get("reason","")).ends_with("No complete terrain-fitting layout in bounded search") \
					and result.has_all(["attempts","street_candidates","road_rejections","lot_rejections","best_missing","grid_rejections"]):
				var reason:Dictionary={}
				for key:String in ["reason","attempts","street_candidates","road_rejections","lot_rejections","best_missing","grid_rejections"]:
					reason[key]=result[key]
				report[step]={"cache_hit":false,"layout_refusal":reason}
				print("PLACES NO REGIONAL LAYOUT ",request.recipe," ",request.seed," ",reason.reason)
				return
		if not check(result.get("ok",false),result.get("reason","regional plan failed")):return
		var navigation:Dictionary=result.navigation
		var ordinary:Array=navigation.places.filter(func(item):return item.id!=entry.marker)
		var fit:Dictionary=result.get("placed_sites",{}).get(entry.id,{})
		var skipped:String=result.get("skipped_sites",{}).get(entry.id,"")
		var rows:Array=navigation.places.filter(func(item):return item.id==entry.marker)
		var summary:={"us":dt,"worker_ms":result.get("worker_ms",0),"cache_hit":result.cache_hit,"phases":progress.timings(),
			"digest":result.plan_digest,"places":navigation.places.size(),"roads":navigation.roads.size(),
			"ordinary":sha(var_to_bytes([navigation.roads,ordinary])),"buildings":result.building_count,
			"fit":fit,"skipped":skipped,"cache_profile":result.get("cache_profile",{}),"memory":usage(),"lake_audit":result.get("lake_audit",{})}
		report[step]=summary
		if request.enabled and int(request.generator)>=int(entry.generator):
			if not fit.is_empty():
				check(rows.size()==1 and rows[0].position==fit.entrance,"unique entrance marker")
				check(Registry.lots(result).size()==result.placed_sites.size(),"place publication count")
			else:check(skipped==Registry.NO_FIT and rows.is_empty(),"explicit no-fit result")
		else:check(rows.is_empty() and fit.is_empty(),"disabled or unsupported site")
		if step=="repeat":
			check(result.cache_hit and report.first.digest==result.plan_digest
					and report.first.ordinary==summary.ordinary and report.first.fit==fit,"cached plan parity")
		print("PLACES PLAN ", step," ", summary.us, " ", summary.buildings," ",fit.get("entrance",skipped))

func browser() -> void:
	var frontend:Script=load("res://addons/addon_places/tools/frontend.gd")
	if not check(frontend!=null and frontend.can_instantiate(),"frontend check"):return
	var flow:RefCounted=frontend.new()
	await flow.run(tree,options)


var current_stage:=""
var started:=0

func validate_generation()->void:
	var session:Script=load("res://addons/world_runtime/session_options.gd")
	var slot:=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--world-slot=check_"):slot=arg
	if not check(slot.length()==51 and report.private_profile,"private temporary generation"):return
	var argv:=PackedStringArray(["--temporary","--no-derived-cache","--no-audio",
		"--world-seed="+str(int(request.seed)),"--world-generator="+str(int(request.generator)),slot,
		"--world-recipe="+Marshalls.raw_to_base64(Recipe.encode(options)),
		"--preparation-output="+ProjectSettings.globalize_path(tree.work),
		"--actors","--ground-cover","--vehicle-fleet","--gameplay-construction"])
	if options.has("start_id"):argv.append("--world-start="+options.start_id)
	session.set_arguments(argv,true)
	var job:Node=load("res://addons/world_runtime/generate_world_task.gd").new()
	job.private_preparation=true
	job.progress_changed.connect(observe_generation)
	report.stages={}
	for frame in 6:await tree.process_frame
	report.before=usage()
	report.cpu_window=[roundi(Time.get_unix_time_from_system()*1000000)]
	started=Time.get_ticks_usec()
	tree.root.add_child(job)
	var code:int=await job.finished
	report.elapsed_us=Time.get_ticks_usec()-started
	report.cpu_window.append(roundi(Time.get_unix_time_from_system()*1000000))
	job.queue_free()
	await tree.process_frame
	report.after=usage()
	for frame in 6:await tree.process_frame
	check(code==0 and report.get("published",false),"generation stopped at "+current_stage)
	var worlds:=DirAccess.open("user://worlds")
	if worlds!=null:
		worlds.include_hidden=true
		check(worlds.get_files().is_empty() and worlds.get_directories().is_empty(),"temporary task wrote a save")

func observe_generation(stage:String,_done:int,_total:int,_details:Dictionary)->void:
	if stage==current_stage:return
	current_stage=stage
	report.stages[stage]=[Time.get_ticks_usec()-started,OS.get_static_memory_usage(),Performance.get_monitor(Performance.OBJECT_COUNT)]
	print("PLACES GENERATION ",stage," ",report.stages[stage])
	if stage!="World generation complete":return
	for game:Node in tree.root.get_children():
		if game.scene_file_path!="res://demo/world.tscn":continue
		report.published=true
		if request.mode=="occupied":
			var population:RefCounted=game.zombies.population.store
			report.residents=population.statistics()
			var bytes:PackedByteArray=population.capture_snapshot()
			report.population_bytes=bytes.size()
			var restored:RefCounted=ClassDB.instantiate("NativeZombiePopulation")
			if not check(restored.restore_snapshot(bytes) and restored.capture_snapshot()==bytes,"generated population round trip"):return
			report.encounters={}
			for row:Dictionary in Registry.Index.ENTRIES:
				if not row.site.ENABLED:continue
				var keys:=PackedInt64Array()
				var group:Array=row.site.DATA.get("encounters",{}).get("residents",[])
				for resident:Dictionary in group:keys.append(Registry.encounter_key(row.marker,resident.slot))
				var ids:PackedInt64Array=restored.authored_identities(keys)
				var gate:Vector3=game.generated_region.store.get_place_position(row.marker)
				var points:=[]
				for i in ids.size():
					if ids[i]==0:continue
					var r:Dictionary=restored.resident(ids[i])
					var state:String=group[i].state
					var pose:=0 if r.sleep.is_empty() else int(r.sleep.decode_u32(0))
					check(pose==["awake","seated","lying"].find(state),"saved encounter state")
					var local:Array=group[i].at
					var offset:=Vector3(local[0],local[1]+.002,local[2]-row.site.PROFILE[7])
					var turn:float=r.yaw-deg_to_rad(group[i].yaw)
					check(gate.is_finite() and (gate+Basis(Vector3.UP,turn)*offset).distance_to(r.position)<.003,"anchor aligns with generated gate")
					points.append([ids[i],group[i].slot,state,str(r.position)])
				if not group.is_empty() and gate.is_finite() and group.any(func(item):return item.chance==100):
					check(not points.is_empty(),"guaranteed resident group missing from "+row.id)
				report.encounters[row.id]=points
		var plan:Dictionary=game.generated_region.store.get_plan()
		var marker:Vector3=game.generated_region.store.get_place_position(entry.marker)
		var ordinary:Array=plan.places.filter(func(item):return item.id!=entry.marker)
		report.marker=str(marker)
		report.navigation=sha(var_to_bytes([plan.roads,ordinary]))
		report.roads=plan.roads.size()
		report.places=plan.places.size()
		report.models=game.structures.model_collections().size()
		check(game.temporary_world and not tree.root.use_occlusion_culling,"ordinary terrain and construction settings")
		check(game.world_map.places.size()==report.places and game.world_map.roads.size()==report.roads,"map count matches navigation")
		var placed:=marker.is_finite()
		check(ordinary.size()+int(placed)==report.places,"unique navigation marker")
		if request.enabled and int(request.generator)>=int(entry.generator):
			check(placed,"requested test seed did not place "+str(entry.id))
			var models:Dictionary={}
			for attachment:Dictionary in entry.site.asset().model_attachments:
				models[attachment.model]=int(models.get(attachment.model,0))+1
			report.loaded={}
			for key:String in models:
				var batch:Node3D=game.structures.model(key)
				report.loaded[key]=batch.get_ids().size() if batch!=null else -1
			check(report.loaded==models,"generated prop counts")
		else:check(not placed,"unexpected marker on control")
		return


func catalogue()->void:
	# A legacy decoder must still accept a save taken with unused Places
	# installed. Use real registered identities for this recipe, including aliases.
	var base:=PackedStringArray()
	var optional:=PackedStringArray()
	var collections:={}
	var empty:={}
	var mesh:=BoxMesh.new()
	var fixtures:Script=load(entry.site.PATH+"fixtures.gd")
	for i in 136:base.append(("architecture" if i%2 else "tools")+"/test_%03d/v1"%i)
	for row:Array in fixtures.PROFILES.values():optional.append(row[4])
	if not check(not optional.is_empty() and base.size()+optional.size()<=256,"model schema fits"):return
	var ids:=base+optional
	var blocks:Node3D=ClassDB.instantiate("NativeBlockWorld")
	for id:String in ids:
		var batch:Node3D=ClassDB.instantiate("NativeStaticBatch")
		batch.configure_collision_only()
		if not check(batch.configure_asset(id,mesh),"model fixture"):batch.free();break
		batch.lock_asset_identity()
		collections[id]=batch
		if base.has(id) and base.find(id)%3==0:
			if not check(batch.upsert_instances(PackedInt64Array([2]),PackedFloat32Array(
					[1,0,0,36,0,1,0,0,0,0,1,32])),"retain original occupants"):break
		empty[id]=batch.capture_snapshot()
	if collections.size()==ids.size():exercise_catalogue(blocks,collections,empty,base,optional)
	blocks.free()
	for model:Node3D in collections.values():model.free()

func exercise_catalogue(blocks:Node3D,collections:Dictionary,empty:Dictionary,base:PackedStringArray,optional:PackedStringArray)->void:
	var archive:RefCounted=ClassDB.instantiate("NativeStructuresSnapshot")
	var legacy:RefCounted=ClassDB.instantiate("NativeStructuresSnapshot")
	var dense:RefCounted=ClassDB.instantiate("NativeStructuresSnapshot")
	var meter:RefCounted=ClassDB.instantiate("NativeResourceUsage")
	var ids:=base+optional
	var sparse:=archive.has_method("configure_with_optional_assets")
	report.sparse=sparse
	if sparse:
		check(not archive.configure_with_optional_assets(ids,PackedStringArray(["missing/id"])) and
				not archive.configure_with_optional_assets(ids,optional+optional),"invalid optional registry rejected")
		if not check(archive.configure_with_optional_assets(ids,optional) and not archive.configure_assets(ids),"sealed optional registry"):return
	elif not check(archive.configure_assets(ids),"sealed original registry"):return
	if not check(legacy.configure_assets(base) and dense.configure_assets(ids),"reference codecs"):return
	var block_bytes:PackedByteArray=blocks.capture_snapshot()
	var old:Dictionary=empty.duplicate()
	for id:String in optional:old.erase(id)
	var expected:PackedByteArray=legacy.encode(block_bytes,old)
	report.mandatory=base.size()
	report.optional=optional.size()
	report.expected=sha(expected)
	report.cases=[]
	var corrupt:=empty.duplicate()
	var damaged:PackedByteArray=empty[optional[0]].duplicate()
	damaged[-1]^=1
	corrupt[optional[0]]=damaged
	check(archive.encode(block_bytes,corrupt).is_empty(),"bad empty checksum")
	corrupt[optional[0]]=empty[base[0]]
	check(archive.encode(block_bytes,corrupt).is_empty() and archive.encode(block_bytes,old).is_empty(),
			"wrong identity and absent input both fail")
	# Count configuration as part of the first real save. A fast warm path
	# cannot hide a cost transferred into startup or extra retained buffers.
	report.first_save=[]
	var ordinary:int=base.size()
	for trial in 40:
		var mem:=OS.get_static_memory_usage()
		var first:PackedInt64Array=meter.thread_work()
		var start:=Time.get_ticks_usec()
		var initial:RefCounted=ClassDB.instantiate("NativeStructuresSnapshot")
		var ready:bool=initial.configure_with_optional_assets(ids,optional) if sparse else initial.configure_assets(ids)
		var sealed:=Time.get_ticks_usec()
		var held:=OS.get_static_memory_usage()-mem
		var frozen:RefCounted=initial.capture_save_snapshot(blocks,collections,PackedByteArray())
		var bytes:PackedByteArray=frozen.serialize_snapshot()
		var elapsed:=Time.get_ticks_usec()-start
		var last:PackedInt64Array=meter.thread_work()
		report.first_save.append([elapsed,last[0]-first[0],last[1]-first[1],OS.get_static_memory_usage()-mem,sealed-start,held])
		if not check(ready and bytes==(expected if sparse else dense.encode(block_bytes,empty)),"first save at registration"):return
	report.resident_base=(ordinary+2)/3
	for row:String in ["absent","present","paged"]:
		if row=="present":
			for id:String in optional:
				if not check(collections[id].upsert_instances(PackedInt64Array([1]),PackedFloat32Array(
						[1,0,0,100,0,1,0,40,0,0,1,100])),"add optional record"):return
		if row=="paged":
			for id:String in optional:
				var batch:Node3D=collections[id]
				var packet:PackedByteArray=batch.capture_region(Vector3i(3,1,3))
				if not check(not packet.is_empty() and batch.unload_region(packet),"nonresident model"):return
		var oracle:PackedByteArray=dense.capture_save_snapshot(blocks,collections,PackedByteArray()).serialize_snapshot()
		var target:=expected if sparse and row=="absent" else oracle
		var result:={"kind":row,"full":sha(oracle),"actual":sha(target),"size":target.size(),"samples":[]}
		for trial in 40:
			var mem:=OS.get_static_memory_usage()
			var first:PackedInt64Array=meter.thread_work()
			var start:=Time.get_ticks_usec()
			var frozen:RefCounted=archive.capture_save_snapshot(blocks,collections,PackedByteArray())
			var bytes:PackedByteArray=frozen.serialize_snapshot()
			var elapsed:=Time.get_ticks_usec()-start
			var last:PackedInt64Array=meter.thread_work()
			result.samples.append([elapsed,last[0]-first[0],last[1]-first[1],OS.get_static_memory_usage()-mem])
			if not check(not bytes.is_empty() and bytes==target,"preserve "+row):return
			if trial==0:
				var decoded:Dictionary=archive.decode_storage(bytes) if row=="paged" else archive.decode(bytes)
				if not check(decoded.get("ok",false),"decode "+row):return
				result.owners=decoded.models.size()
				result.frozen=frozen.stats().capture_bytes
				result.records=frozen.stats().model_records
				result.nonresident=frozen.stats().missing_regions
				result.legacy=legacy.validate_storage_snapshot(bytes)
				if not check(result.legacy==(row=="absent" and sparse) and
						result.owners==ids.size()-int(result.legacy)*optional.size() and
						result.records==report.resident_base+int(row=="present")*optional.size() and
						result.nonresident==int(row=="paged")*optional.size(),"full owner and page coverage"):return
		report.cases.append(result)

func provider_budget()->void:
	var script:Script=load("res://addons/world_runtime/world_persistence.gd")
	var archive:RefCounted=ClassDB.instantiate("NativeWorldArchive")
	var meter:RefCounted=ClassDB.instantiate("NativeResourceUsage")
	var health:RefCounted=ClassDB.instantiate("NativeWorldDurability")
	var limit:=ClassDB.class_get_integer_constant("NativeWorldArchive","MAX_SECTIONS")-1
	var rows:Array[Dictionary]=[]
	var snapshots:={"terrain":PackedByteArray([42])}
	var empty:PackedByteArray=health.capture_storage_snapshot()
	for i in limit+1:
		var name:="owner_%04d"%i
		rows.append({"name":name,"capture":health.capture_storage_snapshot,
				"restore":health.restore_storage_snapshot,"validator":health,"empty":empty})
		if i<limit:snapshots[name]=empty
	var normal:Array[Dictionary]=rows.slice(0,127)
	report.normal_calls=0
	report.samples=[]
	report.before=usage()
	# Exercise the common registration workload first. Time only the store
	# registration calls, excluding the full archive boundary check below.
	for sample in 96:
		var store:RefCounted=script.new()
		var start:PackedInt64Array=meter.thread_work()
		var began:=Time.get_ticks_usec()
		for i in normal.size():
			if not store.register_components(normal.slice(i,i+1)):
				check(false,"registration of original components")
				return
		var elapsed:=Time.get_ticks_usec()-began
		var end:PackedInt64Array=meter.thread_work()
		report.samples.append([elapsed,end[0]-start[0],end[1]-start[1],OS.get_static_memory_usage()])
		report.normal_calls+=normal.size()
		if not check(store.store.providers.size()==127 and not store.register_components(normal.slice(0,1)),"atomic duplicate failure"):return
	var boundary:RefCounted=script.new()
	if not check(boundary.register_components(normal),"legacy registration"):return
	report.next_accepted=boundary.register_components(rows.slice(127,135))
	report.archive_limit=limit
	report.after=usage()
	var use_world:bool=request.providers=="world" or (request.providers==null and script.source_code.contains("store.register_world_components("))
	var use_native:bool=use_world or request.providers in ["archive","counted"]
	check(report.next_accepted==use_native,"save components use chosen bound")
	if report.next_accepted:
		check(boundary.register_components(rows.slice(135,limit)),"reach native limit")
		check(not boundary.register_components(rows.slice(limit)) and boundary.store.providers.size()==limit,"overflow rejected atomically")
		var blob:PackedByteArray=archive.encode(snapshots)
		var reopened:Dictionary=archive.decode(blob)
		check(reopened.ok and reopened.sections==snapshots,"all components round trip")
		var retained:RefCounted=script.new()
		retained.store._retained={"retained":PackedByteArray([1])}
		check(not retained.register_components(rows.slice(0,limit)) and retained.store.providers.is_empty(),"retained section reserves capacity")
	else:check(boundary.store.providers.size()==127,"unchanged after failed batch")
	if use_world:
		var regression:Script=load("res://tests/package_save_retention.gd")
		report.capacity=regression.world_capacity()
		check(report.capacity.size()==9 and not report.capacity.values().has(false),
				"mixed saved provider limits "+str(report.capacity))
	print("PLACES PROVIDERS legacy=127 plus_eight=",report.next_accepted," limit=",limit)
