# SPDX-License-Identifier: 0BSD
extends "res://tests/desert_review.gd"
## Read-only island review: native generation or explicit manual comparison.
var game: Node3D
var anchor := Vector3.ZERO
var review_center := Vector3.ZERO
var review_outside := Vector3.LEFT
var review_tangent := Vector3.FORWARD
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

func create_rig(mode:String)->Dictionary:
	if not OS.get_cmdline_user_args().has("--scatter"):return super.create_rig(mode)
	var batches:Array[Node3D]=[]
	for definition:Dictionary in definitions:
		for entry:Dictionary in game.package_context.packages.entries("world.model"):
			if entry.id==definition.id:batches.append(entry.value.collection)
	require(batches.size()==3,"ordinary bundled host activates desert models")
	return {"batches":batches,"context":null,"prepare_us":0} if batches.size()==3 else {}

func release_rig(rig:Dictionary)->Dictionary:
	if not OS.get_cmdline_user_args().has("--scatter"):return await super.release_rig(rig)
	return {"synchronous_us":0,"drain_wall_us":0}

func scatter_beach(rig:Dictionary)->void:
	require(totals(rig).resident_instances==0,"ordinary old-save loading adds no beach instances")
	var began:=Time.get_ticks_usec()
	var services:Array=game.package_context.packages.entries("world.beach")
	if not require(services.size()==1,"one bundled coastal generation provider"):return
	print("COAST INPUT ",game.terrain.backend.world_generator," water=",game.lakes.water.depth_at(Vector3(56,39.8,1008)))
	var empty_snapshots:Array[PackedByteArray]=[]
	for batch:Node3D in rig.batches:empty_snapshots.append(batch.capture_snapshot())
	var through_host:Dictionary=await preload("res://addons/structures/outdoor_generation.gd").publish(game,[],[],1703)
	var result:Dictionary=through_host.get(services[0].id,through_host)
	print("COAST FILTERS ",result.get("coastal_filter_counts",[])," placements=",result.get("placements",[]).size())
	if result.get("ok",false):
		var expected:Array[PackedByteArray]=[]
		for batch:Node3D in rig.batches:expected.append(batch.capture_snapshot())
		for index in 3:require(rig.batches[index].restore_snapshot(empty_snapshots[index]),"reset native generation fixture")
		var prior_pause:bool=game.terrain.diagnostics_pause_streaming
		var prior_offline:bool=game.lakes.offline_preparation
		game.terrain.diagnostics_pause_streaming=true;game.lakes.offline_preparation=true
		var repeated:Dictionary=await services[0].value.publish_beach(game,[],1703)
		game.lakes.offline_preparation=prior_offline;game.terrain.diagnostics_pause_streaming=prior_pause
		report["frozen_generation"]=repeated
		require(repeated.get("ok",false),"repeat native coastal job")
		for index in 3:require(rig.batches[index].capture_snapshot()==expected[index],"same seed produces exact stable native placement bytes")
	report["generation"]={"wall_ms":(Time.get_ticks_usec()-began)/1000.0,"result":result}
	if not require(result.get("ok",false),"actual native coastal job completes"):return
	var closest:=INF
	var target:=anchor
	var counts:=[0,0,0]
	for species in 3:
		for id:int in rig.batches[species].get_ids():
			var packed:PackedFloat32Array=rig.batches[species].get_instance(id)
			var pose:=Transform3D(Basis(Vector3(packed[0],packed[4],packed[8]),Vector3(packed[1],packed[5],packed[9]),Vector3(packed[2],packed[6],packed[10])),Vector3(packed[3],packed[7],packed[11]))
			placements.append({"id":id,"species":species,"pose":pose})
			counts[species]+=1
			if species==1 and pose.origin.distance_to(anchor)<closest:closest=pose.origin.distance_to(anchor);target=pose.origin
	report["population_by_species"]=counts
	require(not placements.is_empty() and placements.size()<=512,"coastal population is nonempty and bounded")
	audit_coast_coverage()
	var best_score:=-1
	var visible_counts:=[0,0,0]
	for candidate:Dictionary in placements:
		if candidate.species!=1:continue
		var local:Array[int]=[0,0,0]
		for other:Dictionary in placements:
			if candidate.pose.origin.distance_to(other.pose.origin)<12:local[other.species]+=1
		var kinds:=int(local[0]>0)+int(local[1]>0)+int(local[2]>0)
		var score:int=kinds*100+local[0]+local[1]+local[2]
		if score>best_score:best_score=score;target=candidate.pose.origin;visible_counts=local
	var neighbors:=0
	for other:Dictionary in placements:
		if target.distance_to(other.pose.origin)<12:review_center+=other.pose.origin;neighbors+=1
	if neighbors>0:review_center/=neighbors
	report["review_group_counts"]=visible_counts
	require(visible_counts[0]>0 and visible_counts[1]>0 and visible_counts[2]>0,"reviewed generated group contains shrub, deadwood and rock within 12 m")
	game.teleport(target+Vector3(10,2,8))
	if not await ready_world("automatic coastal destination"):return
	var hit:=ground(target)
	if not require(not hit.is_empty(),"generated deadwood terrain is resident"):return
	anchor=hit.position
	review_outside=Vector3(hit.normal.x,0,hit.normal.z)
	if review_outside.length()<0.005:review_outside=Vector3.LEFT
	review_outside=review_outside.normalized();review_tangent=review_outside.cross(Vector3.UP)
	camera.global_position=review_center+review_outside*10+review_tangent*3+Vector3.UP*3.2;camera.look_at(review_center+Vector3(0,.3,0))
	report["placements"]=placements
	await settle(rig)

func audit_coast_coverage()->void:
	# Fixture-specific straight shoreline audit, independent of the richest group.
	# Corners are excluded; nearest distance is alongshore, not visibility/terrain approval.
	var sides:Array=[[],[],[],[]]
	for row:Dictionary in placements:
		var point:Vector3=row.pose.origin
		var depths:Array=[point.z,2000-point.x,2000-point.z,point.x]
		var side:int=depths.find(depths.min())
		sides[side].append(point.x if side%2==0 else point.z)
	var coverage:Array=[]
	for side in 4:
		var distances:Array[float]=[]
		var covered:=0
		for station in range(144,1857,16):
			var nearest:=2000.0
			for tangent:float in sides[side]:nearest=minf(nearest,absf(tangent-station))
			distances.append(nearest)
			if nearest<=48:covered+=1
		sides[side].sort()
		var gap:=0.0
		for index in range(1,sides[side].size()):gap=maxf(gap,sides[side][index]-sides[side][index-1])
		var ratio:=float(covered)/distances.size()
		coverage.append({"side":["north","east","south","west"][side],"props":sides[side].size(),"stations":distances.size(),"within_48m":covered,"coverage":ratio,"worst_station_distance_m":distances.max(),"largest_prop_gap_m":gap})
		require(ratio>=0.9 and distances.max()<=80,"coast coverage: "+str(coverage.back().side)+" >=90% within 48 m, no audited station farther than 80 m")
	report["coast_coverage"]={"scope":"Amber Pines straight shores, stations 144..1856 m every 16 m; alongshore proximity only, excludes corners","sides":coverage}
	print("COAST COVERAGE ",coverage)
	if coverage[3].worst_station_distance_m>80:diagnose_west_gap()

func diagnose_west_gap()->void:
	var rows:Array=[]
	var paused:bool=game.terrain.diagnostics_pause_streaming
	game.terrain.diagnostics_pause_streaming=true
	for z in range(272,417,24):
		var points:=PackedVector3Array()
		for x in range(28,140,4):points.append(Vector3(x,40,z))
		var packet:=PackedByteArray();packet.resize(8);packet.encode_u32(0,17);packet.encode_u32(4,points.size());packet.append_array(points.to_byte_array())
		var reply:PackedByteArray=game.terrain.backend.native.execute(packet)
		if not require(reply.size()==16+points.size()*24,"gap surface survey reply"):break
		var heights:Array=[];var best:=Vector3.ZERO;var error:=INF
		for index in points.size():
			var point:=Vector3(reply.decode_float(16+index*12),reply.decode_float(20+index*12),reply.decode_float(24+index*12))
			heights.append([point.x,snappedf(point.y,.01)])
			if absf(point.y-40.9)<error:error=absf(point.y-40.9);best=point
		var box:=AABB(best-Vector3(.6,.1,.6),Vector3(1.2,1.3,1.2))
		var poses:Array[Transform3D]=[Transform3D()]
		var blocked:Array=[]
		for id:String in game.structures.all_model_collections():
			var owner:Node3D=game.structures.all_model_collections()[id]
			if owner.overlap_mask(poses,box)[0]!=0:blocked.append(id)
		rows.append({"z":z,"heights":heights,"best":best,"blocks":game.structures.blocks.overlap_mask(poses,box)[0],"models":blocked,"vehicles":game.world_vehicle.fleet.query_near(best,6,32,128)})
	game.terrain.diagnostics_pause_streaming=paused
	report["west_gap_diagnostics"]=rows

func capture_coast_coverage()->void:
	# Four predetermined shore midpoints, not the most populated photo location.
	var views:Array=[]
	for side in 4:
		var target:=Vector3.ZERO
		var nearest:=INF
		for row:Dictionary in placements:
			var point:Vector3=row.pose.origin
			var depth:float=[point.z,2000-point.x,2000-point.z,point.x][side]
			var distance:=absf((point.x if side%2==0 else point.z)-1000)
			if depth<140 and distance<nearest:target=point;nearest=distance
		if not require(nearest<80,"midshore capture has nearby generated content"):return
		if side==3 and report.has("west_gap_diagnostics"):target=report.west_gap_diagnostics[3].best
		var outside:Vector3=[Vector3.FORWARD,Vector3.RIGHT,Vector3.BACK,Vector3.LEFT][side]
		var tangent:=outside.cross(Vector3.UP)
		game.teleport(target-tangent*20+outside*2+Vector3.UP*2)
		if not await ready_world("coverage side "+str(side)):return
		camera.global_position=target+outside*8-tangent*10+Vector3.UP*3.2
		camera.look_at(target+tangent*6+Vector3.UP*.3);camera.current=true
		var name:String="beach_"+["north","east","south","west"][side]
		await capture(name)
		views.append({"capture":name+".jpg","target":target,"station_offset_m":nearest})
	report["coverage_views"]=views

func ready_world(label: String) -> bool:
	var until := Time.get_ticks_msec() + 120000
	while Time.get_ticks_msec() < until:
		game.app_focused = true
		if game.startup_complete and game.terrain.world_ready and not game.loading_active and not game.terrain.pending_edit:
			await frames(60)
			if game.loading_active or game.terrain.pending_edit:continue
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
	if OS.get_cmdline_user_args().has("--scatter"):
		await scatter_beach(rig);return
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
	var middle:=ground(anchor)
	var direction:=Vector3.FORWARD
	if not middle.is_empty():
		var tangent:=Vector3(-middle.normal.z,0,middle.normal.x)
		if tangent.length()>0.005:direction=tangent.normalized()
	var start := ground(anchor-direction*3)
	if not require(not start.is_empty(),"walk route terrain resident"): return
	game.teleport(start.position+Vector3.UP, start.position.y+1)
	if not await ready_world("walk start"):return
	game.fly=false; game.yaw=atan2(-direction.x,-direction.z); game.player.rotation.y=game.yaw
	game.session_menu.developer_hud.mouse_access=true
	for tick in 60:await physics_frame
	var before:Vector3=game.player.position
	game.controls.set_key(KEY_W,true,Time.get_ticks_usec())
	for tick in 120:
		game.app_focused=true
		await physics_frame
	game.controls.set_key(KEY_W,false,Time.get_ticks_usec())
	var after:Vector3=game.player.position
	require((after-before).dot(direction)>3.0,"production player crosses the deadwood strip without getting stuck")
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
	game.player_view.entry.finish();game.fly=true;game.app_focused=true;game.session_menu.developer=true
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
	var fatal:=false
	for error:String in errors:
		if not error.begins_with("coast coverage:"):fatal=true
	if fatal:await release_rig(rig);await finish_beach();return
	report["scope"]="Native automatic coastal placement on a read-only island" if OS.get_cmdline_user_args().has("--scatter") else "Nine manually authored temporary props on actual Amber Pines island coast"
	if OS.get_cmdline_user_args().has("--scatter"):
		# Publication invalidates real world coverage. Compare settled populations
		# in grouped windows, rather than measuring the intervening loading views.
		for present:bool in [false,true]:
			await publish_beach(rig,present)
			if not await ready_world("automatic props " + str(present)):await finish_beach();return
			camera.current=true
			for repeat in 5:
				var row:Dictionary=await sample(rig,"beach_props" if present else "beach_empty",0,repeat)
				row.erase("count_per_species");row["population_by_species"]=report.population_by_species if present else [0,0,0]
				report.windows.append(row)
			if not OS.get_cmdline_user_args().has("--coverage-review"):await capture("beach_after" if present else "beach_before")
		report["timing_design"]="Grouped settled populations, not randomized/interleaved; temporal bias remains"
		if not OS.get_cmdline_user_args().has("--coverage-review"):
			camera.global_position=anchor+Vector3(-1.5,1.5,2.5);camera.look_at(anchor+Vector3(0,.2,0));await capture("beach_deadwood")
			camera.global_position=review_center+review_outside*6-review_tangent*9+Vector3.UP*3.2;camera.look_at(review_center+Vector3(0,.3,0));await capture("beach_inland")
	else:
		# Warm both states, alternate order, and keep screenshot readback outside timing.
		await sample(rig,"warmup",3,0)
		for repeat in 5:
			for present:bool in ([false,true] if repeat%2==0 else [true,false]):
				await publish_beach(rig,present)
				var row:Dictionary=await sample(rig,"beach_props" if present else "beach_empty",3 if present else 0,repeat)
				row.erase("count_per_species")
				row["population_by_species"]=report.get("population_by_species",[4,2,3]) if present else [0,0,0]
				report.windows.append(row)
		await publish_beach(rig,false);await capture("beach_before")
		await publish_beach(rig,true);await capture("beach_after")
		camera.global_position=anchor+Vector3(-1.5,1.5,2.5);camera.look_at(anchor+Vector3(0,0.2,0));await capture("beach_deadwood")
		camera.global_position=anchor+Vector3(11,2,7);camera.look_at(anchor+Vector3(4,0.4,0));await capture("beach_inland")
	await walk_beach()
	if OS.get_cmdline_user_args().has("--coverage-review"):await capture_coast_coverage()
	await release_rig(rig)
	await finish_beach()

func finish_beach() -> void:
	require(FileAccess.get_sha256(SAVE)==saved_hash,"original save bytes unchanged")
	report["errors"]=errors;report["save_sha256"]=saved_hash
	FileAccess.open(output.path_join("review.json"),FileAccess.WRITE).store_string(JSON.stringify(report))
	game.terrain.shutdown();game.free();await process_frame;await process_frame
	print("DESERT BEACH COMPLETE; failures=",errors.size())
	quit(0 if errors.is_empty() else 1)
