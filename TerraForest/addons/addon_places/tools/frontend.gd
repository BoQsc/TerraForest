# SPDX-License-Identifier: 0BSD
extends RefCounted
## Use the real creation form and persistent host, including the transition
## from offline preparation to playable streaming. Never choose a real slot.
const Form = preload("res://demo/world_creation_panel.gd")
const Launch = preload("res://demo/world_launch.gd")
const Recipe = preload("res://addons/world_runtime/world_recipe.gd")
const Session = preload("res://addons/world_runtime/session_options.gd")
const Review = preload("site_review.gd")
const Survey = preload("res://addons/world_runtime/survey_cache.gd")
var tree: SceneTree
var request: Dictionary
var report: Dictionary
var entry: Dictionary
var creating: bool
var render: bool
var status_file := ""
var started: int
var game: Node
var source: Resource
var site_frame: Transform3D

func check(ok:bool,reason:String) -> bool:
	return tree.check(ok,reason)

func stage(label:String) -> void:
	if label.is_empty() or report.stages.has(label):return
	report.stages[label]=[Time.get_ticks_msec()-started,OS.get_static_memory_usage(),
		Performance.get_monitor(Performance.OBJECT_COUNT),OS.get_static_memory_peak_usage()]
	print("PLACES FRONTEND ",label," ",report.stages[label])

func run(owner:SceneTree, options:Dictionary) -> void:
	tree=owner
	request=tree.request
	report=tree.report
	entry=tree.entry
	creating=request.mode in ["generate","create","recreate"]
	render=DisplayServer.get_name()!="headless"
	started=Time.get_ticks_msec()
	report.stages={}
	var slot:String=request.slot
	if not check(slot.begins_with("Places_") and Launch.valid_slot(slot) and report.private_profile,
			"isolated slot identity"):return
	if not check(FileAccess.file_exists("user://worlds/"+slot+".trw")!=creating,"expected profile state"):return
	if request.get("snapshot",false):
		await snapshot_route(slot)
		return
	stage("browser")
	if not check(tree.change_scene_to_file("res://demo/worlds.tscn")==OK,"open browser"):return
	await tree.scene_changed
	var form:Control=tree.current_scene
	var session:Node=form.session
	var until:=started+700000
	while form.library.loading and Time.get_ticks_msec()<until:await tree.process_frame
	if not check(not form.library.loading,"browser catalog deadline"):return
	var sibling:String=request.get("sibling","")
	var expected_slots:=int(not creating)
	if not sibling.is_empty():
		var controls:=[sibling]
		if slot==sibling+"_3":controls.append(sibling+"_2")
		for name:String in controls:
			if not check(FileAccess.file_exists("user://worlds/"+name+".trw")
					and form.slots.has(name),"missing private control "+name):return
		expected_slots+=controls.size()
	if not check(form.slots.size()==expected_slots and (creating or form.slots.has(slot)),
			"only known runner slots in the browser"):return
	var preview_requested:bool=request.get("preview_map",false)
	if creating or preview_requested:
		# Normal themes can build the creation controls lazily on tab entry.
		form.world_tabs.current_tab=1
		if not check(form.name_field!=null and form.seed_field!=null,"creation tab"):return
		form.name_field.text=slot
		form.seed_field.value=int(request.seed)
		report.default_options=form.selected_options()
		report.default_generator=Launch.terrain_generator(form.ocean.button_pressed,form.buildable_ground.button_pressed,form.generation_profile)
		if request.recipe!="island":
			Form.apply_style(form,Form.FRONTIER_EXPEDITION if request.recipe=="expedition" else 6)
			# Test normal presets without silently correcting their controls.
			# Historical worlds may opt into a different terrain generator.
			if int(request.generator)!=33:
				form.ocean.set_pressed_no_signal(int(request.generator) in [33,35])
				form.buildable_ground.set_pressed_no_signal(int(request.generator) in [32,33])
		var actual:=Launch.terrain_generator(form.ocean.button_pressed,form.buildable_ground.button_pressed,form.generation_profile)
		report.created_options=form.selected_options()
		if not check(Recipe.encode(options)==Recipe.encode(report.created_options)
				and actual==int(request.generator),"creation form differs "+str(report.created_options)+" "+str(actual)):return
		if entry.site.DATA.has("start") and request.enabled:
			var start:Dictionary=entry.site.DATA.start
			if not start.default:
				# Exercise the standard selector for optional new starting places.
				var menu:OptionButton=form.start_choice
				for index in menu.item_count:
					if menu.get_item_metadata(index)==start.id and not menu.is_item_disabled(index):
						menu.select(index)
						menu.item_selected.emit(index)
						break
			if not check(form.selected_start()==start.id,"starting location "+str(start.id)):return
		if preview_requested and not await preview_map(form,form.selected_plan(),until):return
	if creating:
		form.launch_selected(true)
		if not check(form.preparation_pid>=0,"preparation admission "+form.notice.text):return
		status_file=form.preparation_status
		stage("prepare")
	else:
		if preview_requested:form.world_tabs.current_tab=0
		session.begin_continue()
		form.continue_last_world()
		stage("continue")
	var poll:=0
	while Time.get_ticks_msec()<until:
		await tree.process_frame
		var current:Node=tree.current_scene
		if is_instance_valid(current) and current.scene_file_path=="res://demo/world.tscn":
			game=current
			if is_instance_valid(game.terrain) and not game.terrain.latest_error.is_empty():
				check(false,"world startup failed "+str(game.terrain.latest_error))
				break
			if game.shutdown_requested:break
			if game.startup_complete and game.terrain.world_ready and not game.loading_active and not game.needs_floor_spawn:
				stage("playable")
				break
		if Time.get_ticks_msec()<poll:continue
		poll=Time.get_ticks_msec()+750
		if session.transitioning:stage("loading")
		if creating and FileAccess.file_exists(status_file):
			var status:Variant=JSON.parse_string(FileAccess.get_file_as_string(status_file))
			if status is Dictionary:
				stage(status.get("progress",{}).get("stage",status.state))
				if status.state in ["cancelled","failed"]:
					check(false,"generation stopped "+str(status.get("reason","")))
					break
		if is_instance_valid(form) and form.preparation_pid<0 and not session.transitioning and not is_instance_valid(game):
			check(false,"browser declined "+form.notice.text+" "+session.last_error)
			break
	if not check(is_instance_valid(game) and report.stages.has("playable"),"normal world handoff"):
		if is_instance_valid(game):await close()
		return
	report.session=session.stage_timings
	report.startup=game.startup_timings
	var args:=Session.arguments()
	check(creating==args.has("--generation-handoff") and args.has("--world-slot="+slot) and
			not args.has("--temporary") and not args.has("--world-generator="+str(request.generator)),
			"persisted world with no generator override")
	if creating:
		var published:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(status_file))
		check(published.state=="ready" and published.slot==slot,"browser publication")
		report.publication=published.get("publication",{})
		report.validation=published.get("validation",{})
		report.generation=published.report
		if report.has("preview"):
			var folder:=str(report.generation).simplify_path()
			if check(folder.get_base_dir()==OS.get_user_data_dir().path_join("generation_reports").simplify_path(),"private generation report"):
				var identity=JSON.parse_string(FileAccess.get_file_as_string(folder.path_join("generation_plan_identity.json")))
				check(identity is Dictionary and identity.get("digest")==report.preview.digest
						and identity.get("cache_hit",false),"publication must reuse the previewed plan")
	game.session_menu.set_open(false)
	if render:
		# The normal first-visit photograph owns a post-draw readback.
		# Resolve it before moving the actor, switching camera or closing
		# an older save immediately after checking its map.
		var photo:Node=game.arrival_photograph
		var ready_by:=Time.get_ticks_msec()+60000
		while Time.get_ticks_msec()<ready_by and not game.shutdown_requested:
			if photo.validation_complete and photo.captured and not photo.capturing and photo.worker==null:break
			await tree.process_frame
		report.arrival={"validated":photo.validation_complete,"readbacks":photo.readbacks,
			"existing":photo.captured and photo.readbacks==0,"published":photo.published}
		if not check(photo.validation_complete and photo.captured and not photo.capturing and
				(report.arrival.existing or (photo.published and photo.readbacks==1)),
				"arrival photograph must be ready before visiting the site"):
			await close()
			return
	if check(game.terrain.save_slot==slot and not game.temporary_world and game.terrain.snapshot_restore_ok
			and game.terrain.backend.world_generator==int(request.generator)
			and game.terrain.backend.world_seed==int(request.seed) and not tree.root.use_occlusion_culling
			and game.construction_inventory.gameplay and not game.session_menu.developer,"ordinary gameplay state"):
		await inspect()
		if tree.failures.is_empty() and (request.mode=="switch" or request.has("expected_library")):
			var activation:Script=load("res://addons/addon_places/tools/activation.gd")
			if check(activation!=null and activation.can_instantiate(),"activation driver"):
				var operation:RefCounted=activation.new()
				await operation.run(self)
	await close()
	if request.mode=="inspect" and tree.failures.is_empty():
		report.terrain_inventory=Review.terrain_inventory(slot)
		var field:Dictionary=report.terrain_inventory
		if not check(not field.is_empty(),"saved terrain index after shutdown"):return
		if field.indexed:
			check(field.seed==int(request.seed) and field.generator==int(request.generator),
					"terrain index matches the region")
			print("PLACES TERRAIN ",field.pages," pages in ",field.regions," regions, ",
					field.samples," stored sample positions")

# Revisit the sealed, runner-owned save without opening a browser, taking
# an arrival photo or writing a new generation of the active terrain index.
# The separate browser visit verifies Last World and the addon selection.
func snapshot_route(slot:String)->void:
	var visit:bool=request.mode=="inspect" and not render
	var stills:bool=request.mode=="resume" and request.config=="installed"
	var trip:bool=(request.mode=="travel" or stills) and render and OS.get_cmdline_user_args().has("--isolated-render")
	if not check((visit or trip) and request.created_with_site and request.has("read_only_world"),
			"read-only inspection or camera trip"):return
	Session.set_arguments(PackedStringArray(["--world-slot="+slot,"--snapshot-readonly","--temporary",
			"--no-derived-cache","--no-audio","--ground-cover","--gameplay-construction",
			"--actors","--vehicle-fleet"]),true)
	tree.root.content_scale_size=Vector2i(1920,1080)
	tree.root.size=Vector2i(1920,1080)
	var packed:PackedScene=load("res://demo/world.tscn")
	if not check(packed!=null,"read-only gameplay scene"):return
	stage("snapshot")
	game=packed.instantiate()
	game.temporary_world=true
	game.max_fps=60
	game.background_fps=60
	tree.root.add_child(game)
	var until:=Time.get_ticks_msec()+360000
	while Time.get_ticks_msec()<until:
		await tree.process_frame
		if game.shutdown_requested or not game.terrain.latest_error.is_empty():break
		if game.startup_complete and game.terrain.world_ready and not game.loading_active and not game.needs_floor_spawn:break
	if check(game.startup_complete and game.terrain.world_ready and game.terrain.snapshot_restore_ok
			and game.terrain.save_slot==slot and game.terrain.backend.readonly_snapshot and game.temporary_world
			and game.terrain.backend.world_generator==int(request.generator)
			and game.terrain.backend.world_seed==int(request.seed) and not game.loading_active
			and not game.needs_floor_spawn and not game.shutdown_requested and not tree.root.use_occlusion_culling,
			"checkpoint restore "+str(game.terrain.latest_error)):
		# Temporary worlds skip the browser's map barrier. Drive exactly the
		# same preparation and verify the resulting roads and markers below.
		game.session_menu.set_open(true)
		var deadline:=Time.get_ticks_msec()+130000
		var ready:=false
		while Time.get_ticks_msec()<deadline and not game.shutdown_requested:
			if game.world_map.prepare_for_play():
				ready=game.world_map.warm_error.is_empty()
				break
			await tree.process_frame
		if check(ready,"snapshot map preparation "+str(game.world_map.warm_error)):
			game.session_menu.set_open(false)
			await inspect()
	game.shutdown_requested=true
	check(await game.terrain.shutdown_after_edits(),"close read-only checkpoint")
	game.free()
	await tree.process_frame

func preview_plan(options:Dictionary)->Dictionary:
	# Ask the real planner to reopen the same cached map after the actual
	# UI worker has finished. The UI image and the published save must
	# agree on the same plan, even when the cache was already warm.
	const Planner=preload("res://addons/world_runtime/world_generation_plan.gd")
	var seed_value:=int(request.seed)
	var generator:=int(request.generator)
	var cached:Dictionary=Planner.preview(seed_value,generator,true,true,true,"user://cartography/generation",options)
	if not cached.get("ok",false) or not cached.get("plan_cache_hit",false) or not cached.get("preview_cache_hit",false):
		return {}
	var plan:Dictionary=Planner.build(seed_value,generator,true,true,"user://generation_plans",options)
	if not plan.get("ok",false) or not plan.get("cache_hit",false) or plan.plan_digest!=cached.plan_digest:
		return {}
	var fit:Dictionary=plan.get("placed_sites",{}).get(entry.id,{})
	if fit.is_empty():return {}
	return {"digest":cached.plan_digest,"marker":str(fit.entrance),"buildings":int(cached.building_count),
			"pixel_hash":Survey.digest(cached.pixels).hex_encode()}

func preview_map(form:Control,options:Dictionary,until:int)->bool:
	stage("preview")
	if not check(render and request.created_with_site and form.preview_button!=null and
			not form.preview_button.disabled,"private browser preview"):return false
	form.preview_button.pressed.emit()
	while (form.preview_loading or form.preview_worker!=null) and Time.get_ticks_msec()<until:
		await tree.process_frame
	if not check(form.preview_worker==null and not form.preview_loading and
			form.preview_key==form.selected_preview_key() and form.preview_view.texture!=null,
			"browser map "+form.preview_status.text):return false
	var image:Image=form.preview_view.texture.get_image()
	if not check(image!=null and image.get_size()==Vector2i(256,256),"preview texture"):return false
	var worker:=Thread.new()
	if not check(worker.start(preview_plan.bind(options.duplicate(true)))==OK,"plan readback worker"):return false
	while worker.is_alive():await tree.process_frame
	var result=worker.wait_to_finish()
	if not check(result is Dictionary and not result.is_empty(),"preview did not leave a reusable plan"):return false
	if not check(Survey.digest(image.get_data()).hex_encode()==result.pixel_hash and
			form.preview_metrics.text.begins_with(str(result.buildings)+" "),"UI and cached map differ"):return false
	if not check(image.save_png(tree.output.path_join("preview.png"))==OK,"save actual preview texture"):return false
	report.preview=result
	report.preview.metrics=form.preview_metrics.text
	return true

func inspect() -> void:
	if not preload("catalogue_audit.gd").audit(self):return
	# Inspect the actual material after restoration, without changing its code.
	var ground:ShaderMaterial=game.terrain.material
	var base:=FileAccess.get_file_as_string("res://addons/volumetric_terrain/terrain.gdshader")
	var text:=ground.shader.code
	var surfaces:PackedStringArray=[]
	for row:Dictionary in preload("../runtime/registry.gd").Index.ENTRIES:
		if row.site.ENABLED and row.finish and game.generated_region.store.get_place_position(row.marker).is_finite():
			surfaces.append(row.id)
	var texture_count:=0
	for name:String in ["grass","gravel","sand","snow"]:
		if ground.get_shader_parameter(name) is Texture2D:texture_count+=1
	report.surfaces={"present":Array(surfaces),"compiled":maxi(text.count(" layer=place_layer_"),int(text.contains("#define PLACE_GROUND"))),
			"base":base.sha256_text(),"loaded":text.sha256_text(),"textures":texture_count,"bytes":text.length()}
	if not check(texture_count==4,"original terrain inputs survived restoration"):return
	if not check(report.surfaces.compiled==surfaces.size() and
			(surfaces.size()>0 or report.surfaces.base==report.surfaces.loaded),
			"terrain layers must follow the actual map "+str(report.surfaces)):return
	var plan:Dictionary=game.generated_region.store.get_plan()
	var gate:Vector3=game.generated_region.store.get_place_position(entry.marker)
	var selected:Array=plan.places.filter(func(item):return item.id==entry.marker)
	var ordinary:Array=plan.places.filter(func(item):return item.id!=entry.marker)
	report.navigation=Survey.digest(var_to_bytes([plan.roads,ordinary])).hex_encode()
	report.roads=plan.roads.size()
	report.places=plan.places.size()
	report.landmarks=[]
	for item:Dictionary in plan.places:
		if int(item.id) in [3000,3001,3002]:report.landmarks.append(int(item.id))
	report.models=game.structures.model_collections().size()
	report.marker=str(gate)
	if report.has("preview"):check(report.preview.marker==report.marker,"preview and saved entrance differ")
	report.horizon=game.structures.model_horizon_stats()
	if not check(game.world_map.places.size()==report.places and game.world_map.roads.size()==report.roads,"map matches navigation"):return
	check(report.horizon.active and report.horizon.ready,"resident object streaming")
	if not request.created_with_site:
		check(selected.is_empty() and not gate.is_finite(),"existing world did not gain a newly generated location")
		return
	if not check(selected.size()==1 and gate.is_finite() and selected[0].position.is_equal_approx(gate),"generated map marker"):return
	source=entry.site.asset()
	if entry.site.DATA.has("start"):
		# Match the Frontier probe. Give the private SceneTree logical
		# focus for the animation. Leave desktop and input focus alone.
		game.app_focused=true
		var arrival_deadline:=Time.get_ticks_msec()+30000
		while (game.player_view.entry.pending or game.player_view.entry.active) and Time.get_ticks_msec()<arrival_deadline:
			await tree.process_frame
		var life:Dictionary=game.player_life.state.snapshot()
		report.first_entry={"position":game.player.position,"shelter":life.get("spawn",Vector3.ZERO),"wakes":game.player_view.entry.wake_starts,
			"driver":game.character_driver!=null,"pending":game.player_view.entry.wake_pending,"focused":game.app_focused}
		if entry.site.DATA.start.has("belt"):
			var belt:={}
			var slots:Array=game.player_hud.inventory.snapshot().slots
			for i in slots.size():
				if slots[i].count>0:belt[(i+1)%10 if i<10 else i+1]=[slots[i].item,slots[i].count]
			report.first_entry["belt"]=belt
			if creating:
				var wanted:={}
				for stack:Array in entry.site.DATA.start.belt:wanted[stack[0]]=[stack[1],stack[2]]
				check(belt==wanted,"actual starting belt without extra tools")
		if request.has("expected_supply"):
			var taken:Dictionary=request.expected_supply
			var store:RefCounted=game.pickups.stores[int(taken.batch)]
			var saved:Dictionary=game.player_hud.inventory.snapshot().slots[int(taken.slot)]
			check(store.resolve_identity(int(taken.id))==0 and saved.item==int(taken.item) and saved.count==int(taken.count),
					"collected supply stays in inventory without restocking on Continue")
			report.collected_supply=taken
		print("PLACES ENTRY ",report.first_entry)
		if not check(not game.player_view.entry.pending and not game.player_view.entry.active and
				not game.player_view.entry.wake_pending and report.first_entry.wakes==int(creating),
				"single first wake and no replay"):return
		if entry.site.DATA.start.shelter and not check(life.has_spawn and
				(not creating or game.player.position.distance_to(life.spawn)<.25),"initial shelter and player agree"):return
	if request.mode=="inspect":
		report.prefab=Review.inventory(game.structures.blocks,source)
		if not check(not report.prefab.is_empty() and report.prefab.cells==source.get_cell_count(),
				"native shape count for authored cells"):return
		print("PLACES INVENTORY ",report.prefab.shapes.size()," shapes in ",report.prefab.cells,
				" cells (",report.prefab.below_origin," below origin), ",report.prefab.attachments," props")
	stage("arrive")
	game.teleport(gate+Vector3.UP*1.6,gate.y+1.6)
	var expected:Dictionary={}
	for row:Dictionary in source.model_attachments:
		expected[row.model]=int(expected.get(row.model,0))+1
	if request.has("removed"):
		var key:String=request.removed.asset
		if not check(expected.has(key) and expected[key]>0,"valid removed asset"):return
		expected[key]-=1
	var deadline:=Time.get_ticks_msec()+90000
	var loaded:Dictionary={}
	var grounds:Node3D
	if entry.landscape:grounds=game.ground_cover.get_node_or_null(entry.key.to_pascal_case()+"Grounds")
	while Time.get_ticks_msec()<deadline:
		await tree.process_frame
		if game.shutdown_requested:break
		if game.loading_active or game.needs_floor_spawn:continue
		loaded.clear()
		for name:String in expected:
			var collection:Node3D=game.structures.model(name)
			if collection==null:continue
			if entry.site.DATA.has("start") and grounds!=null and grounds.ready_for_view:
				# Pack objects can also belong to other houses in the same world.
				var local:Transform3D=grounds.frame.affine_inverse()
				var envelope:AABB=source.get_bounds().grow(.1)
				var count:=0
				for key:int in collection.get_ids():
					var a:PackedFloat32Array=collection.get_instance(key)
					if a.size()==12 and envelope.has_point(local*Vector3(a[3],a[7],a[11])):count+=1
				loaded[name]=count
			else:loaded[name]=collection.get_ids().size()
		if loaded!=expected:continue
		if entry.landscape and (grounds==null or not grounds.ready_for_view or grounds.road_pending):continue
		if not entry.landscape:
			var frames:=Review.published_frames(game.structures.blocks,source,gate,entry.site.PROFILE[7])
			if frames.is_empty():continue
			if not check(frames.size()==1,"ambiguous entrance orientation, check the approach start"):return
			site_frame=frames[0]
			report.basis=str(site_frame)
			report.road_access=false
		break
	report.loaded=loaded
	report.expected=expected
	if not check(loaded==expected and not game.loading_active and (entry.landscape or report.has("basis")),
			"building orientation and model counts after paging"):return
	if entry.landscape:
		if not check(grounds!=null and grounds.ready_for_view and not grounds.road_pending,"authored planting and road survey after paging"):return
		site_frame=grounds.frame
		if entry.site.DATA.has("start") and report.has("first_entry"):
			var feet:Array=entry.site.DATA.start.feet
			var bedroom:Vector3=site_frame*Vector3(feet[0],feet[1],feet[2])
			if not creating:
				for alternate:Dictionary in entry.site.DATA.start.get("alternatives",[]):
					var a:Array=alternate.feet
					var prior:=site_frame*Vector3(a[0],a[1],a[2])
					if prior.distance_to(report.first_entry.shelter)<.1:bedroom=prior
			if entry.site.DATA.start.shelter and not check(bedroom.distance_to(report.first_entry.shelter)<.1,
					"actual shelter matches rotated local feet"):return
			if not creating and not check(bedroom.distance_to(report.first_entry.position)>1.,
					"reload restores the inspected position away from the bedroom"):return
		check((site_frame*Vector3(0,0,entry.site.PROFILE[7])).distance_to(gate)<.02,"marker aligned with landscape")
		report.basis=str(site_frame)
		report.population=grounds.population.duplicate(true)
		report.road_access=grounds.road_access
		report.roots=grounds.placed
		report.plot_max_us=grounds.max_update_usec
		report.plant_work={"setup_us":grounds.setup_usec,"batches":grounds.checks,
				"requests_us":grounds.request_usec,"workers_us":grounds.worker_usec,
				"surface_us":grounds.surface_usec,"publish_us":grounds.publish_usec,
				"max_callback_us":grounds.max_callback_usec}
	var problem:String=grounds.road_problem if entry.landscape else ""
	var connection:=Review.connection(entry.site.DATA,report.road_access,problem)
	if entry.site.DATA.get("landscape",{}).get("driveway",false):
		connection.edge=[grounds.road_edge.x,grounds.road_edge.y,grounds.road_edge.z]
		connection.survey_us=grounds.survey_usec
		connection.surveys=grounds.survey_count
		if render and report.road_access:
			var prefix:String=grounds.layer_prefix
			var mat:ShaderMaterial=game.terrain.material
			connection.bound=mat.get_shader_parameter(prefix+"access")==true and \
				mat.get_shader_parameter(prefix+"road")==grounds.road_edge and \
				mat.get_shader_parameter(prefix+"drive")==Vector2(entry.site.PROFILE[7],entry.site.PROFILE[10])
			if not connection.bound:
				connection.state="missing"
				connection.reason="driveway survey is not bound to the terrain material"
	report.road_connection=connection
	print("PLACES ROAD ",entry.id," ",connection)
	if connection.state=="missing" and connection.has("kind"):
		check(false,"Missing required road link for "+entry.id+" - "+connection.reason)
		return
	stage("resident")
	if request.mode in ["inspect","resume","interact","recreate"]:
		record_woodland()
		if request.mode in ["inspect","interact"] and not entry.site.DATA.get("landscape",{}).get("groves",[]).is_empty():
			var audit:Dictionary=preload("grove_audit.gd").inspect(game)
			if not check(not audit.is_empty(),"groves must preserve wild tree IDs and positions"):return
			report.grove_audit=audit
			print("PLACES GROVE AUDIT ",audit.wild," wild, ",audit.added.size()," added ",audit.us)
	if request.has("expected_open") and not verify_hinges():return
	if request.has("removed") and not preload("asset_actions.gd").restored(self,request.removed):return
	if request.mode in ["interact","damage"]:
		var service:Script=load("res://addons/addon_places/tools/interaction.gd")
		if not check(service!=null and service.can_instantiate(),"interaction driver"):return
		var visit:RefCounted=service.new()
		await visit.run(self)
	elif request.mode=="travel":
		if not check(render and (not entry.landscape or grounds!=null),"populated road owner"):return
		var review:Script=load("res://addons/addon_places/tools/route_review.gd")
		if not check(review!=null and review.can_instantiate(),"route recording"):return
		await review.run(self,grounds)
	elif render and request.mode in ["create","recreate","resume"]:
		await pictures()
		if report.road_access:
			await preload("approach_audit.gd").installed(self)
			report.path_work={"candidates":grounds.path_checked,"hits":grounds.path_cleared,"us":grounds.path_usec}

		var probe:Dictionary=Review.recipe(entry.site).get("collect",{})
		if creating and not probe.is_empty() and tree.failures.is_empty():
			await collect_supply(probe)

# Runner-owned new world only. Move the real body into reach and use the
# normal E interaction with its obstruction test. Save through ordinary shutdown.
func collect_supply(probe:Dictionary)->void:
	var pickup:Dictionary=entry.site.DATA.pickups[int(probe.index)]
	var item:=int(pickup.item)
	var batch:int=game.pickups.store_item(item)
	var store:RefCounted=game.pickups.stores[batch]
	var at:Array=pickup.at
	var center:=site_frame*Vector3(at[0],at[1]+.17,at[2])
	var nearby:Dictionary=store.query_sphere(game.pickups.to_local(center),.04,4,32)
	if not check(nearby.ids.size()==1,"single authored supply after load"):return
	var id:int=store.persistent_id(nearby.ids[0])
	var a:Array=probe.feet
	var feet:=site_frame*Vector3(a[0],a[1],a[2])
	game.teleport(feet,feet.y+.04)
	var until:=Time.get_ticks_msec()+30000
	while (game.waiting_spawn or game.loading_active) and Time.get_ticks_msec()<until:await tree.process_frame
	if not check(not game.waiting_spawn and not game.loading_active and
			game.player.global_position.distance_to(feet)<.2,"ready at collection point"):return
	var inv:RefCounted=game.player_hud.inventory
	var result:Dictionary=game.pickups.collect_near(game.player.global_position+Vector3.UP*.5,inv,
			game.pickups.reachable_from.bind(game.player))
	if not check(result.ok and store.resolve_identity(id)==0,"ordinary E pickup "+str(result)):return
	var slots:Array=inv.snapshot().slots
	for i in slots.size():
		if slots[i].item==item:
			report.collected_supply={"item":item,"slot":i,"count":slots[i].count,"batch":batch,"id":id}
			print("PLACES COLLECTED ",report.collected_supply)
			return
	check(false,"missing carried item after collection")

# Read the published native tree owners after paging. This is diagnostic work
# outside creation, movement and capture. The actual forest owns every trunk.
func record_woodland()->void:
	var region:PackedByteArray=game.ecosystem._scatter().capture_storage_snapshot()
	var count:int=region.decode_u32(4)
	var circles:=[]
	for i in count:
		var at:=8+i*12
		circles.append([region.decode_u32(at),region.decode_u32(at+4),region.decode_u32(at+8)])
	var inverse:=site_frame.affine_inverse()
	var local:={}
	var nearby:=0
	var window:=AABB(site_frame.origin-Vector3(65,64,65),Vector3(130,128,130))
	for key:Vector2i in game.ecosystem._sample_keys(window):
		var owner:Dictionary=game.ecosystem._samples[key]
		for i in owner.active.size():
			var p:Vector3=inverse*owner.active_transforms[i].origin
			if maxf(absf(p.x),absf(p.z))>64:continue
			local[str(owner.active[i])]=[snappedf(p.x,.01),snappedf(p.z,.01)]
			if maxf(absf(p.x),absf(p.z))<=36:nearby+=1
	report.woodland={"groves":circles,"bytes":region.size(),"nearby":nearby,"trees":local,
			"snapshot":Survey.digest(region).hex_encode()}
	print("PLACES WOODLAND ",circles," trees within 36 m square radius ",nearby)

func verify_hinges() -> bool:
	var poses:={}
	for kind:String in entry.site.DATA.get("hinges",{}):
		var key:String=entry.key+"/"+kind+"/v1"
		if not check(game.doors.types.has(key),"restored door type "+key):return false
		var leaf:Dictionary=game.doors.types[key]
		for id:int in leaf.collection.get_ids():
			if not leaf.state.is_open(id):continue
			var token:=key+":"+str(id)
			if not check(not leaf.state.is_moving(id) and request.expected_open.has(token),"restored open state "+token):return false
			var pose:PackedFloat32Array=leaf.collection.get_instance(id)
			var prior:=PackedFloat32Array(request.expected_open[token])
			if not check(pose.size()==12 and pose==prior,"reloaded door pose "+token):return false
			poses[token]={"pose":Array(pose)}
	report.opened=poses
	return check(poses.size()==request.expected_open.size(),"every opened door survived reload")

func pictures() -> void:
	var original:Camera3D=tree.root.get_camera_3d()
	if not check(original!=null,"gameplay camera"):return
	var camera:=Camera3D.new()
	game.add_child(camera)
	camera.current=true
	var pause:bool=game.is_physics_processing()
	game.set_physics_process(false)
	var visible:bool=game.player.visible
	# These detached review cameras are positioned in the actor's view
	# layer. Do not frame the avatar standing on the destination marker.
	game.player.visible=false
	game._clear_motion()
	report.pictures=[]
	var selection:Array=Review.recipe(entry.site).get("in_game",[])
	var views:=Review.views(entry.site)
	if request.get("connection_views",false):
		# Keep the surveyed shoulder clear of the HUD in both comparisons.
		selection=[]
		var exit_z:float=entry.site.PROFILE[8]
		views=[
			["junction",Vector3(0,29,exit_z+17),Vector3(0,0,exit_z+16),54.0],
			["approach",Vector3(1.7,4.0,exit_z+25.75),Vector3(0,1.3,exit_z+7),60.0],
			["access",Vector3(0,86,exit_z+2),Vector3(0,0,exit_z+1),57.0]]
	for shot:Array in views:
		if not selection.is_empty() and not selection.has(shot[0]):continue
		if report.pictures.size()>=7:break
		if shot[0]=="street":
			# A road can run above *or* below the selected building pad.
			var eye:Vector3=shot[1]
			var aim:Vector3=shot[2]
			var surface:=Review.height(game.terrain.backend.native,site_frame*Vector3(eye.x,0,eye.z))
			var target:=Review.height(game.terrain.backend.native,site_frame*Vector3(aim.x,0,aim.z))
			if not check(is_finite(surface) and is_finite(target),"street surface and target"):break
			eye.y=surface+1.72
			aim.y=target+.88
			shot[1]=eye
			shot[2]=aim
			report.street={"camera":str(eye),"target":str(aim)}
		Review.aim(camera,site_frame,shot)
		camera.reset_physics_interpolation()
		var expected:=camera.global_transform
		for i in 48:
			# Player view can reclaim the viewport during its idle update.
			# Bind the review pose after that update, only for this draw.
			await RenderingServer.frame_pre_draw
			if tree.root.get_camera_3d()!=camera:camera.make_current()
			await RenderingServer.frame_post_draw
		var matched:=tree.root.get_camera_3d()==camera and camera.global_transform.is_equal_approx(expected) and is_equal_approx(camera.fov,float(shot[3]))
		if not check(matched,"review camera for "+str(shot[0])):break
		var rgb:Image=tree.root.get_texture().get_image()
		if not check(rgb!=null and rgb.get_width()==1920 and rgb.get_height()==1080,"full-size game view"):break
		var path:String=tree.output.path_join(shot[0]+".jpg")
		if check(rgb.save_jpg(path,.91)==OK,"save "+str(shot[0])):report.pictures.append(shot[0])
	check(not report.pictures.is_empty(),"no in-game camera selected")
	original.current=true
	game.player.visible=visible
	camera.free()
	game.set_physics_process(pause)

func close() -> void:
	report.save_providers=game.persistence._providers.size()
	report.provider_limit=ClassDB.class_get_integer_constant("NativeWorldArchive","MAX_SECTIONS")-1
	stage("shutdown")
	game.shutdown_requested=true
	check(await game.terrain.shutdown_after_edits(),"ordinary compound shutdown")
	game.free()
	game=null
	await tree.process_frame
	stage("complete")
