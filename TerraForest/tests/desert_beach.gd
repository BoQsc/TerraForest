# SPDX-License-Identifier: 0BSD
extends "res://tests/desert_review.gd"
## Explicit test placements in a read-only island; never generation or scatter.
var game: Node3D
var anchor := Vector3.ZERO
var placements: Array[Dictionary] = []
var saved_hash := ""
const SAVE := "user://worlds/Amber_Pines.trw"

func capture(name: String) -> void:
	await frames(30)
	var image := root.get_texture().get_image()
	var encoded := PackedByteArray()
	var quality_used := 0.0
	for quality: float in [0.85,0.70,0.55,0.40]:
		encoded=image.save_jpg_to_buffer(quality)
		quality_used=quality
		if encoded.size()<=384*1024:break
	if not require(not encoded.is_empty() and encoded.size()<=384*1024,"capture fits admitted image bound before writing"):return
	var file:=FileAccess.open(output.path_join(name+".jpg"),FileAccess.WRITE)
	file.store_buffer(encoded);file.close()
	report.captures.append(name+".jpg")
	if not report.has("capture_quality"):report["capture_quality"]={}
	report.capture_quality[name]=quality_used

func ready_world(label: String) -> bool:
	var until := Time.get_ticks_msec() + 120000
	while Time.get_ticks_msec() < until:
		game.app_focused = true
		if game.startup_complete and game.terrain.world_ready and not game.loading_active and not game.terrain.pending_edit:
			await frames(60)
			print("BEACH READY ", label)
			return true
		if not game.terrain.latest_error.is_empty(): break
		await process_frame
	return require(false, "island ready: " + label)

func ground(point: Vector3) -> Dictionary:
	return game.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(point.x,80,point.z),Vector3(point.x,10,point.z),1))

func publish_beach(rig: Dictionary, present: bool) -> void:
	for species in 3:
		var ids := PackedInt64Array()
		var poses: Array[Transform3D] = []
		for row: Dictionary in placements:
			if row.species == species:
				ids.append(row.id); poses.append(row.pose)
		if present: require(rig.batches[species].upsert_transforms(ids, poses), "publish authored beach props")
		else:
			var resident: PackedInt64Array = rig.batches[species].get_ids()
			if not resident.is_empty(): require(rig.batches[species].remove_instances(resident), "remove temporary authored props")
		rig.batches[species].set_render_focus(anchor)
		rig.batches[species].set_collision_focus(anchor)
	await settle(rig)

func beach_pose(rig: Dictionary) -> void:
	# Nine explicit authored locations, not a population rule. Positive x is inland.
	var layout := [[1,0.0,0.0,0.20],[1,1.8,5.0,1.2],[2,2.4,-3.0,0.4],[2,3.8,3.0,1.0],[2,5.7,-0.5,2.0],[0,6.0,4.0,0.2],[0,7.0,-4.0,1.4],[0,8.5,1.5,2.4],[0,9.0,5.8,0.7]]
	for index in layout.size():
		var row: Array = layout[index]
		var species: int = row[0]
		var hit := ground(anchor + Vector3(row[1],0,row[2]))
		if not require(not hit.is_empty(), "authored location has resident terrain"): continue
		var mesh: Mesh = load(DIRECTORY + definitions[species].mesh)
		var basis := Basis(Vector3.UP, row[3])
		if species!=0: basis=Basis(Quaternion(Vector3.UP,hit.normal))*basis
		var bounds := mesh.get_aabb()
		var support: Array[float] = []
		for offset: Vector2 in [Vector2.ZERO,Vector2(-0.4,-0.4),Vector2(-0.4,0.4),Vector2(0.4,-0.4),Vector2(0.4,0.4)]:
			var probe := ground(hit.position + basis * Vector3(offset.x*bounds.size.x,0,offset.y*bounds.size.z))
			if not require(not probe.is_empty(), "footprint terrain resident"): continue
			support.append(probe.position.y)
		support.sort()
		if support.size()!=5: continue
		require(support.back()-support.front()<0.35, "bounded natural footprint slope")
		var burial := 0.06 if species==2 else (0.035 if species==1 else 0.025)
		var pose := Transform3D(basis,hit.position-basis*Vector3(0,bounds.position.y+burial,0))
		placements.append({"id":index+1,"species":species,"pose":pose,"ground_range":support.back()-support.front(),"burial_m":burial})
	require(placements.size()==9,"nine manual placements, no scatter")
	await publish_beach(rig,true)
	for row: Dictionary in placements:
		var mesh: Mesh=load(DIRECTORY+definitions[row.species].mesh)
		var core: AABB=mesh.get_meta("collision_boxes")[0]
		var center:Vector3=row.pose*core.get_center()
		var hit:Dictionary=game.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(center+Vector3.UP*2,center-Vector3.UP*2,2))
		require(not hit.is_empty(),"beach prop native core is resident")
	report["placements"]=placements

func walk_beach() -> void:
	var start := ground(anchor+Vector3(0,0,3))
	if start.is_empty(): return
	game.teleport(start.position+Vector3.UP, start.position.y+1)
	if not await ready_world("walk start"):return
	game.fly=false; game.yaw=0; game.player.rotation.y=0
	game.session_menu.developer_hud.mouse_access=true
	for tick in 60:await physics_frame
	var before:Vector3=game.player.position
	game.controls.set_key(KEY_W,true,Time.get_ticks_usec())
	for tick in 120:
		game.app_focused=true
		await physics_frame
	game.controls.set_key(KEY_W,false,Time.get_ticks_usec())
	var after:Vector3=game.player.position
	require(before.z-after.z>3.0,"production player crosses the deadwood strip without getting stuck")
	require(after.y>35 and game.player.is_on_floor(),"player remains supported on the beach")
	report["walk"]={"start":before,"end":after,"grounded":game.player.is_on_floor(),"scope":"One forward production-controller traversal; not slope/vehicle qualification"}
	game.fly=true

func run() -> void:
	if not FileAccess.file_exists("res://tests/desert_beach.gd.uid"):
		FileAccess.open("res://tests/desert_beach.gd.uid",FileAccess.WRITE).store_string(ResourceUID.id_to_text(ResourceUID.create_id())+"\n")
	if output.is_empty() or not FileAccess.file_exists(SAVE):quit(2);return
	saved_hash=FileAccess.get_sha256(SAVE)
	preload("res://addons/world_runtime/session_options.gd").set_arguments(PackedStringArray(["--world-slot=Amber_Pines","--snapshot-readonly","--temporary","--no-derived-cache","--gameplay-construction","--ground-cover","--actors"]),true)
	game=load("res://demo/world.tscn").instantiate();game.temporary_world=true;game._recorded_world_visit=true;root.add_child(game)
	world=game
	root.size=Vector2i(1920,1080)
	if not await ready_world("initial"):await finish_beach();return
	require(game.terrain.backend.readonly_snapshot,"existing island is read-only")
	game.player_view.entry.finish();game.fly=true;game.app_focused=true
	game.teleport(Vector3(45,44,1008),44)
	if not await ready_world("coast"):await finish_beach();return
	var best:=INF
	for x in range(10,100,2):
		var hit:=ground(Vector3(x,0,1008))
		if not hit.is_empty() and absf(hit.position.y-41.0)<best:
			best=absf(hit.position.y-41.0);anchor=hit.position
	if not require(best<1.0,"actual upper beach found near sea level 40"):await finish_beach();return
	print("BEACH ANCHOR ",anchor)
	game.fly=false;game.teleport(anchor+Vector3(12,0,-8))
	if not await ready_world("grounded observer"):await finish_beach();return
	for tick in 60:await physics_frame
	definitions=JSON.parse_string(FileAccess.get_file_as_string(DIRECTORY+"models.json"))
	camera=Camera3D.new();game.add_child(camera);camera.current=true;camera.fov=65;camera.far=2048
	camera.global_position=anchor+Vector3(-6,3,9);camera.look_at(anchor+Vector3(3,0.5,1))
	caption=Label.new();root.add_child(caption);caption.hide()
	game.tool_view.visible=false
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	var rig:=create_rig("pack")
	if rig.is_empty():await finish_beach();return
	await beach_pose(rig)
	report["scope"]="Nine manually authored temporary props on actual Amber Pines island coast; unchanged world, no scatter, stationary paired scene timings"
	# Warm both states, alternate order, and keep screenshot readback outside timing.
	await sample(rig,"warmup",3,0)
	for repeat in 5:
		for present:bool in ([false,true] if repeat%2==0 else [true,false]):
			await publish_beach(rig,present)
			var row:Dictionary=await sample(rig,"beach_props" if present else "beach_empty",3 if present else 0,repeat)
			row.erase("count_per_species")
			row["population_by_species"]=[4,2,3] if present else [0,0,0]
			report.windows.append(row)
	await publish_beach(rig,false);await capture("beach_before")
	await publish_beach(rig,true);await capture("beach_after")
	camera.global_position=anchor+Vector3(-1.5,1.5,2.5);camera.look_at(anchor+Vector3(0,0.2,0));await capture("beach_deadwood")
	camera.global_position=anchor+Vector3(11,2,7);camera.look_at(anchor+Vector3(4,0.4,0));await capture("beach_inland")
	await walk_beach()
	await release_rig(rig)
	await finish_beach()

func finish_beach() -> void:
	require(FileAccess.get_sha256(SAVE)==saved_hash,"original save bytes unchanged")
	report["errors"]=errors;report["save_sha256"]=saved_hash
	FileAccess.open(output.path_join("review.json"),FileAccess.WRITE).store_string(JSON.stringify(report))
	game.terrain.shutdown();game.free();await process_frame;await process_frame
	print("DESERT BEACH COMPLETE; failures=",errors.size())
	quit(0 if errors.is_empty() else 1)
