# SPDX-License-Identifier: 0BSD
extends SceneTree
# Test-only process. Mount the matching private ABI before loading any
# scene scripts. The checkout's extension list and DLLs are never written.
const PROJECT="res://.build/block_capacity/hollow_yew/cb41154e3f0620bb713f/"
const FOLDER=PROJECT+"checkpoints/20261228T182326003246Z"
const SITE="res://addons/addon_places/next/hollow_yew/site.gd"
const GATE=Vector3(1784,50,1011)
var scene:Node
var target:Script
var output:=""
var failures:=0
var render:=false
var report:={"views":{}}
func _initialize()->void:
	run.call_deferred()

func check(ok:bool,reason:String)->bool:
	if not ok:
		failures+=1
		print("FAIL ",reason)
	return ok

func mount(with_site:bool=true)->bool:
	for addon:String in ["world_runtime","player_runtime","structures"]:
		var path:="res://addons/"+addon+"/"+addon+".gdextension"
		if GDExtensionManager.is_extension_loaded(path):
			var status:=GDExtensionManager.unload_extension(path)
			if not check(status==GDExtensionManager.LOAD_STATUS_OK,"private process could not detach "+addon+" "+str(status)):
				return false
	# Resolve both GDScript preloads and direct GDExtensionManager calls
	# to the same canonical paths, just in this process.
	var bundle:="bindings.zip" if with_site else "control.zip"
	if not check(ProjectSettings.load_resource_pack(PROJECT+"scene_review/"+bundle,true),"private pack"):return false
	for addon:String in ["structures","player_runtime","world_runtime"]:
		var path:="res://addons/"+addon+"/"+addon+".gdextension"
		if not check(FileAccess.get_file_as_string(path)==FileAccess.get_file_as_string(PROJECT+"scene_review/"+addon+".gdextension"),"private descriptor"):return false
		var status:=GDExtensionManager.load_extension(path)
		if not check(status==GDExtensionManager.LOAD_STATUS_OK,"private load "+addon+" "+str(status)):
			return false
	if not check(ClassDB.class_has_method("NativeGenerationEarthworks","plan_covered_region"),"candidate ABI"):
		return false
	target=load(SITE)
	if not check(target!=null and target.ENABLED==with_site,"private candidate"):return false
	print("YEW_PRIVATE_ABI_READY")
	return true

func checkpoint()->String:
	return FOLDER

func prepare_region_index()->bool:
	# Production world creation initializes the companion store before
	# publishing. This older inline fixture predates that step. An empty
	# index is correct because all of its records still live in region.trw.
	var location:=ProjectSettings.globalize_path(checkpoint()+"/region.trw.regions")
	if not DirAccess.dir_exists_absolute(location):
		if not check(DirAccess.make_dir_absolute(location)==OK,"fixture region folder"):return false
		var store:RefCounted=ClassDB.instantiate("NativeBlockRegionStore")
		var result:Dictionary=store.open_store(location,false,false)
		store.close()
		if not check(result.ok,"fixture region index"):return false
	report.region_index=FileAccess.get_sha256(location+"/catalog.tfrc")
	return check(not report.region_index.is_empty(),"region catalog")

func run()->void:
	var args:=OS.get_cmdline_user_args()
	if not args.has("--yew-readonly") or not args.has("--temporary"):
		quit(2)
		return
	render=args.has("--isolated-render")
	for arg in args:
		if arg.begins_with("--check-evidence-dir="):
			output=arg.get_slice("=",1)
	if output.is_empty() or not FileAccess.file_exists(checkpoint()+"/region.trw") or not mount() or not prepare_region_index():
		quit(1)
		return
	var launch:Script=load("res://addons/world_runtime/session_options.gd")
	launch.set_arguments(PackedStringArray(["--temporary","--snapshot-readonly","--world-slot=region",
		"--world-generator=35","--world-seed=1703","--no-derived-cache","--no-audio",
		"--ground-cover","--gameplay-construction","--actors","--vehicle-fleet"]),true)
	root.content_scale_size=Vector2i(1920,1080)
	root.size=Vector2i(1920,1080)
	var game:PackedScene=load("res://demo/world.tscn")
	if not check(game!=null,"game scene"):
		quit(1)
		return
	scene=game.instantiate()
	scene.temporary_world=true
	scene.terrain.storage_directory=ProjectSettings.globalize_path(checkpoint())
	scene._initial_generation_spawn=GATE+Vector3(4,0,0)
	scene.max_fps=60
	scene.background_fps=60
	var started:=Time.get_ticks_msec()
	root.add_child(scene)
	if not await settled(360):
		print("FAIL game startup ",scene.terrain.latest_error)
		scene.shutdown_requested=true
		await scene.terrain.shutdown_after_edits()
		scene.free()
		await process_frame
		quit(1)
		return
	scene.session_menu.set_open(false)
	report.start_ms=Time.get_ticks_msec()-started
	print("YEW_GAME_READY ",report.start_ms," ms ",scene.player.global_position)
	check(scene.terrain.backend.readonly_snapshot and scene.terrain.snapshot_restore_ok and scene.terrain.backend.world_generator==35,"read-only terrain")
	check(scene.generated_region.store.get_place_position(7200).is_equal_approx(GATE),"map gate position")
	var props:=0
	for key in target.KEYS:
		var batch:Node3D=scene.structures.model("hollow_yew/"+key+"/v1")
		if check(batch!=null,"registration "+key):
			props+=batch.get_ids().size()
	report.horizon=scene.structures.model_horizon_stats()
	check(report.horizon.active and report.horizon.ready,"resident model horizon")
	report.props=props
	report.models=scene.structures.model_collections().size()
	print("YEW_GAME_MODELS ",report.models," props ",props)
	check(props==103,"prop population")
	check(not root.use_occlusion_culling,"occlusion disabled")
	report.arrival=str(scene.player.global_position)
	if render and props>0:
		await pictures()
	report.static_peak=OS.get_static_memory_peak_usage()
	report.failures=failures
	FileAccess.open(output.path_join("results.json"),FileAccess.WRITE).store_string(JSON.stringify(report))
	scene.shutdown_requested=true
	await scene.terrain.shutdown_after_edits()
	scene.free()
	await process_frame
	if not failures:
		print("HOLLOW YEW GAME PASS")
	quit(int(failures!=0))

func settled(timeout:int)->bool:
	var next_log:=0
	var deadline:=Time.get_ticks_msec()+timeout*1000
	while Time.get_ticks_msec()<deadline:
		await process_frame
		if Time.get_ticks_msec()>=next_log:
			next_log=Time.get_ticks_msec()+7500
			print("YEW_STAGE ",Time.get_ticks_msec()," ",scene.loading_stage_text," ",scene.loading_work_text.left(115)," ",scene.player.global_position if scene.player!=null and scene.player.is_inside_tree() else Vector3.ZERO)
		if str(scene.terrain.latest_error).begins_with("ERROR:"):
			print("YEW_ERROR source=",scene.terrain.backend.save_path," model=",scene.structures.model("hollow_yew/stele/v1")!=null," registered=",scene.structures.model_collections().size())
			return false
		if scene.shutdown_requested or not scene.terrain.snapshot_restore_ok:
			return false
		if scene.startup_complete and scene.terrain.world_ready and not scene.loading_active and not scene.needs_floor_spawn:
			return true
	return false

func pictures()->void:
	var frame:=Transform3D(Basis(Vector3.UP,PI*.5),Vector3(1767,50,1011))
	var garden:Node3D=scene.ground_cover.get_node_or_null("HollowYewGrounds")
	if not check(garden!=null,"missing grounds owner"):return
	var deadline:=Time.get_ticks_msec()+30000
	while not garden.ready_for_view and Time.get_ticks_msec()<deadline:await process_frame
	print("YEW_GROUNDS ",garden.frame," ",garden.placed," / ",garden.places.size()," ",garden.checks," batches")
	if not check(garden.ready_for_view and garden.frame.is_equal_approx(frame),"site orientation and cover ready"):return
	for file:String in ["landscape.gd","ground.gdshaderinc"]:
		var uid:String=target.PATH+file+".uid"
		if not FileAccess.file_exists(uid):FileAccess.open(uid,FileAccess.WRITE).store_line(ResourceUID.id_to_text(ResourceUID.create_id()))
	check(garden.placed>350 and garden.placed<=garden.places.size() and garden.places.size()<=2048,"bounded ground cover")
	check(garden.get_child_count()<=7 and garden.get_child_count()>=4,"shared species batches")
	var rows:={}
	for patch:MultiMeshInstance3D in garden.get_children():
		var species:int=scene.ground_cover.preview_meshes.find(patch.multimesh.mesh)
		check(species>0,"ecosystem mesh")
		rows[species]=patch.multimesh.instance_count
		for i in patch.multimesh.instance_count:
			var spot:=frame.affine_inverse()*patch.multimesh.get_instance_transform(i).origin
			var bank:=absf(spot.x)>14.14 or spot.z>17.19 or spot.z< -14.19
			check(absf(spot.y)<(2.85 if bank else .85) and not (absf(spot.x)<2.0 and spot.z>0 or absf(spot.x)<6.0 and spot.z>1 and spot.z<4 or absf(spot.x)<5 and spot.z>=-8 and spot.z<=1),"plant in masonry or below grade")
	report.landscape={"positions":garden.places.size(),"planted":garden.placed,"species":rows,"batches":garden.checks,
		"setup_usec":garden.setup_usec,"surface_usec":garden.surface_usec,"worker_usec":garden.worker_usec,"publish_usec":garden.publish_usec}
	report.pairs={}
	report.timings={}
	deadline=Time.get_ticks_msec()+60000
	while not scene.ecosystem.coverage_status().ready and Time.get_ticks_msec()<deadline:await process_frame
	report.forest=scene.ecosystem.coverage_status()
	if not check(report.forest.ready and report.forest.owners==1024,"woodland streaming finished"):return
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	for i in 70:await process_frame
	scene.yaw=PI*.5
	scene.pitch=-.04
	scene.player.rotation.y=scene.yaw
	scene.camera.rotation.x=scene.pitch
	if scene.character_driver!=null:
		scene.character_driver.look_yaw=scene.yaw
		scene.character_driver.look_pitch=scene.pitch
	for i in 30:await RenderingServer.frame_post_draw
	check(root.get_camera_3d()==scene.camera,"entry camera")
	capture("player",scene.camera)
	var cam:=Camera3D.new()
	scene.add_child(cam)
	cam.current=true
	for shot in [["gate",Vector3(3.2,1.7,24),Vector3(0,1.6,10),66],
			["courtyard",Vector3(5.55,3.54,14.55),Vector3(-.25,2.13,.7),48],
			["grounds",Vector3(-18,24,30),Vector3(0,0,-1),62],
			["overhead",Vector3(0,60,3),Vector3(0,0,3),58],
			["stairs"],
			["crypt"]]:
		if shot[0] in ["stairs","crypt"]:
			scene.camera.current=true
			var crypt:bool=shot[0]=="crypt"
			scene.teleport(frame*(Vector3(0,-6,-9.4) if crypt else Vector3(0,0,-.52)),44 if crypt else 50)
			if not check(await settled(45),"player arrival"):return
			scene.pitch=-.065 if crypt else -.58
			scene.camera.rotation.x=scene.pitch
			if scene.character_driver!=null:
				scene.character_driver.look_pitch=scene.pitch
			for i in 55:await RenderingServer.frame_post_draw
			check(root.get_camera_3d()==scene.camera,"live camera")
			capture(shot[0],scene.camera)
			continue
		cam.current=true
		cam.global_position=frame*shot[1]
		cam.look_at(frame*shot[2],frame.basis*Vector3.FORWARD if shot[0]=="overhead" else Vector3.UP)
		cam.fov=shot[3]
		if shot[0] in ["courtyard","grounds","overhead"]:
			await compare(shot[0],cam,garden)
			continue
		for i in 40:await RenderingServer.frame_post_draw
		capture(shot[0],cam)

func memory()->Dictionary:
	return {"static":OS.get_static_memory_usage(),"peak":OS.get_static_memory_peak_usage(),
		"objects":Performance.get_monitor(Performance.OBJECT_COUNT),"resources":Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT),
		"tex":Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED),"buffers":Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED)}

func sample_view()->Dictionary:
	var viewport:=root.get_viewport_rid()
	for i in 36:await RenderingServer.frame_post_draw
	var sample:={"cpu":[],"gpu":[],"draws":[],"primitives":[],"start":memory()}
	for i in 48:
		await RenderingServer.frame_post_draw
		sample.cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(viewport))
		sample.gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(viewport))
		sample.draws.append(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		sample.primitives.append(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	sample.end=memory()
	return sample

func compare(label:String,cam:Camera3D,garden:Node3D)->void:
	# Same game, terrain, camera, props and HUD. Render both states through
	# the live viewport. Only the place finish and understorey are toggled.
	var camera_pose:=cam.global_transform
	var revision:int=scene.terrain.published_revision
	garden.show_finish(false)
	var first:Dictionary=await sample_view()
	var second:Dictionary=await sample_view()
	var before:=root.get_texture().get_image()
	garden.show_finish(true)
	var after_cost:Dictionary=await sample_view()
	report.timings[label]=[first,second,after_cost]
	check(cam.global_transform.is_equal_approx(camera_pose) and cam==root.get_camera_3d() and scene.terrain.published_revision==revision,"matched camera and terrain")
	var after:=root.get_texture().get_image()
	check(before.get_size()==Vector2i(1920,1080) and after.get_size()==before.get_size(),"matched views")
	var pair:=Image.create(3840,1080,false,before.get_format())
	var rect:=Rect2i(Vector2i.ZERO,before.get_size())
	pair.blit_rect(before,rect,Vector2i.ZERO)
	pair.blit_rect(after,rect,Vector2i(1920,0))
	capture(label,cam,after)
	for quality in [.94,.9,.86,.81,.76,.67,.59,.49,.35]:
		var encoded:=pair.save_jpg_to_buffer(quality)
		if encoded.size()>0 and encoded.size()<710*1024:
			var path:=output.path_join(label+"-pair.jpg")
			FileAccess.open(path,FileAccess.WRITE).store_buffer(encoded)
			report.pairs[label]={"size":str(pair.get_size()),"hash":FileAccess.get_sha256(path),"bytes":encoded.size(),"pose":str(camera_pose),"fov":cam.fov}
			break
	check(report.pairs.has(label),"bounded comparison "+label)

func capture(label:String,cam:Camera3D,rgb:Image=null)->void:
	print("YEW_PHOTO ",label," ",cam.global_position)
	if rgb==null:rgb=root.get_texture().get_image()
	for q in [.94,.9,.86,.81,.76,.67,.59,.49,.35]:
		var bytes:=rgb.save_jpg_to_buffer(q)
		if bytes.size()>0 and bytes.size()<355*1024:
			FileAccess.open(output.path_join(label+".jpg"),FileAccess.WRITE).store_buffer(bytes)
			report.views[label]={"size":str(rgb.get_size()),"hash":FileAccess.get_sha256(output.path_join(label+".jpg")),"bytes":bytes.size(),"at":str(cam.global_position),"lights":scene.structures.resident_lights.statistics() if scene.structures.resident_lights!=null else {}}
			break
	check(report.views.has(label),label)
