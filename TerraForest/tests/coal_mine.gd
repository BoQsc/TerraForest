# SPDX-License-Identifier: 0BSD
extends "res://tests/exploration_layouts.gd"
const Blackridge=preload("res://addons/exploration/coal_mine.gd")
const Rails=preload("res://addons/structures/mine_rail_catalog.gd")
const Generation=preload("res://addons/exploration/generation.gd")
const Coal=preload("res://addons/exploration/coal_resource.gd")

class StationField extends "res://tests/terrain_block_contract.gd".Field:
	var scans:=0
	var samples:=0
	var deep:=0
	var scan_us:=0
	var scan_cycles:=0
	var meter:RefCounted=ClassDB.instantiate("NativeResourceUsage")
	var rejected_columns:=0
	var stale_on_scan:=0
	var reject_first:=false
	func request_density_scan(batch:PackedVector3Array,token:int,depth:int,interpolated:bool)->bool:
		scans+=1
		samples+=batch.size()
		if depth>0:
			deep+=batch.size()
			if rejected_columns>0:
				# Use an actual air column for the chosen support sample.
				# Never edit the validator's copy of its world coordinates.
				batch=batch.duplicate()
				batch[0 if reject_first else -1]+=Vector3.UP*200
				rejected_columns-=1
		var before:PackedInt64Array=meter.thread_work()
		var started:=Time.get_ticks_usec()
		var queued:=super.request_density_scan(batch,token,depth,interpolated)
		scan_us+=Time.get_ticks_usec()-started
		scan_cycles+=meter.thread_work()[0]-before[0]
		if scans==stale_on_scan:set_deferred("density_revision",density_revision+1)
		return queued

class StationGame extends Node:
	var structures:Node
	var terrain:StationField
	var foundation_check:RefCounted
	var shutdown_requested:=false

func displaced_heap(asset:Resource,position:Vector3)->Resource:
	var copy:=asset.duplicate()
	var rows:Array=copy.get_model_attachments()
	if rows.back().model!=Coal.KEY:return null
	rows.back().transform=Transform3D(Basis.IDENTITY,position)
	if not copy.configure_model_attachments(rows):return null
	# Reproduce the original authored envelope as well as the attachment.
	if not copy.configure_attachment_envelope(copy.get_attachment_envelope().merge(
			(rows.back().transform*Coal.mesh().get_aabb()).grow(.01))):return null
	return copy

func check_heap_pick(world:Node,site:Dictionary,id:int)->void:
	# Approach on the station floor just south of the heap, outside the
	# railway, storage chest and the last row of sleeping residents.
	var target:=Vector3(site.origin)+Layouts.turn(Blackridge.STATION_RESERVE+Vector3.UP*.3,site.rotation)
	var eye:=Vector3(site.origin)+Layouts.turn(Vector3(5,1.65,58.5),site.rotation)
	var collection:Node=world.model(Coal.KEY)
	world.set_model_focus(eye)
	for tick in 12:await physics_frame
	var hit:Dictionary=world.blocks.raycast_scene(eye,target,0xFFFFFFFF,[])
	check(eye.distance_to(target)<3.5 and hit.get("collider")==collection and collection.placement_for_body(hit.rid)==id,
			"tool ray reaches the restored heap on turn %d"%site.rotation)

func station_case(game:StationGame,asset:Resource,site:Dictionary,label:String)->Resource:
	var field:=game.terrain
	field.scans=0;field.samples=0;field.deep=0;field.scan_us=0;field.scan_cycles=0
	var control:bool="--station-control" in OS.get_cmdline_user_args()
	var memory:=OS.get_static_memory_usage()
	var objects:=int(Performance.get_monitor(Performance.OBJECT_COUNT))
	var began:=Time.get_ticks_usec()
	var selected:=await Generation.fit_models(game,asset,site,not control)
	var elapsed:=Time.get_ticks_usec()-began
	print("RECOVERY_COST ",[label,site.rotation,selected!=null,field.scans,field.samples,field.deep,elapsed,
			OS.get_static_memory_usage()-memory,int(Performance.get_monitor(Performance.OBJECT_COUNT))-objects,
			OS.get_static_memory_peak_usage(),field.scan_us,field.scan_cycles])
	return selected

func station_trials(field:StationField,asset:Resource,world:Node,origins:Array[Vector3i])->void:
	var game:=StationGame.new()
	game.terrain=field;game.structures=world;game.foundation_check=field.validator
	root.add_child(game)
	var old:=displaced_heap(asset,Vector3(4,0,59))
	check(old!=null,"original Blackridge station layout reconstructed")
	if old==null:game.free();return
	var control:bool="--station-control" in OS.get_cmdline_user_args()
	var before:Array=old.get_model_attachments()
	var placer:RefCounted=ClassDB.instantiate("NativePrefabPlacement")
	var models:Dictionary=world.model_collections()
	for turn in 4:
		var site:={"id":"coal_mine","origin":origins[turn],"rotation":turn,"last_shift":true}
		var normal:=await station_case(game,asset,site,"normal")
		check(normal==asset and field.scans==3,"supported station keeps the original asset and three scans")
		var original:=await station_case(game,old,site,"original")
		if control:
			check((original==null and field.validator.deep_support and field.validator.failure_point.is_finite())
					if turn in [1,2] else original==old,"historical deep contact outcome on turn %d"%turn)
			continue
		if turn in [0,3]:check(original==old and field.scans==3,"valid historical layout kept on turn %d"%turn)
		else:check(original!=null and original!=old and field.scans==5,"one complete retry on turn %d"%turn)
		field.rejected_columns=1
		var recovered:=await station_case(game,asset,site,"forced")
		check(recovered!=null and recovered!=asset and field.scans==5,"current layout recovers once on turn %d"%turn)
		if recovered==null:continue
		var after:Array=recovered.get_model_attachments()
		if turn in [1,2] and original!=null:
			check(original.get_model_attachments()==after,"same accepted transforms for both isolated failures")
		check(old.get_model_attachments()==before and after.slice(0,-1)==before.slice(0,-1)
				and after.back().transform.origin==Blackridge.STATION_RESERVE
				and recovered.get_records()==asset.get_records() and recovered.get_attachment_envelope()==asset.get_attachment_envelope(),
				"only the east heap moves, while the original stays immutable")
		check(placer.model_counts(recovered)==placer.model_counts(old) and placer.model_counts(recovered)[Coal.KEY]==4,
				"resource and attachment counts retained")
		var result:Dictionary=placer.place(world.blocks,recovered,origins[turn],turn,models,[])
		check(result.get("ok",false) and result.placements[Coal.KEY].size()==4,
				"native station publication retains four collectible heaps "+str(result.get("reason","")))
		var lower:Resource=Blackridge.lower_prefab(world.blocks)
		var installed:Dictionary=placer.place(world.blocks,lower,origins[turn],turn,models,[])
		check(installed.get("ok",false),"lower timbers, trestle and bell gate still fit")
		var collection:Node=world.model(Coal.KEY)
		var snapshot:PackedByteArray=collection.capture_snapshot()
		check(not snapshot.is_empty() and collection.restore_snapshot(snapshot) and collection.capture_snapshot()==snapshot,
				"the accepted heap transforms survive native snapshot restoration")
		if result.get("ok",false):await check_heap_pick(world,site,result.placements[Coal.KEY][-1])
	if not control:
		var site:={"id":"coal_mine","origin":origins[0],"rotation":0,"last_shift":true}
		var saved:PackedByteArray=world.model(Coal.KEY).capture_snapshot()
		field.rejected_columns=2
		var refused:=await station_case(game,asset,site,"exhausted")
		check(refused==null and field.scans==4 and field.rejected_columns==0,"no third attempt on unsafe ground")
		field.reject_first=true;field.rejected_columns=1
		refused=await station_case(game,asset,site,"other")
		check(refused==null and field.scans==2,"an unrelated support failure cannot move a heap")
		field.reject_first=false;field.rejected_columns=1;field.stale_on_scan=5
		refused=await station_case(game,asset,site,"stale")
		check(refused==null and field.scans==5,"a late change invalidates the accepted retry")
		game.shutdown_requested=true
		refused=await station_case(game,asset,site,"cancelled")
		check(refused==null and field.scans==0,"shutdown stops the survey")
		check(world.model(Coal.KEY).capture_snapshot()==saved,"rejected attempts leave the published collection intact")
	game.free()

# The two levels share ground. A valid station floor at the surface of
# a deposit can still span a void in its eight-metre support column.
func check_stacked_tunnels(layout:Dictionary,asset:Resource,world:Node)->void:
	var models:Dictionary=world.model_collections()
	var field:=StationField.new()
	field.core=ClassDB.instantiate("TerrainCore")
	field.validator=preload("res://addons/structures/foundation_check.gd").new()
	var initialized:=Codec.reply_ok(field.core.execute(Codec.command(6,[1703,35])))
	check(initialized,"stacked station fixture")
	if not initialized:field.free();return
	var origins:Array[Vector3i]=[]
	var segments:=[]
	for turn in 4:
		var origin:=Vector3i(512+192*turn,16,900)
		origins.append(origin)
		segments.append_array(Layouts.segments(layout,origin,turn))
		segments.append_array(Blackridge.layout({"origin":origin,"rotation":turn}).segments)
	var packets:Array=ClassDB.instantiate("NativeGenerationEarthworks").compile(segments,[])
	var baked:Dictionary=field.core.bake_generated_earthworks(packets)
	var complete:bool=not packets.is_empty() and baked.ok and baked.completed==packets.size()
	check(complete,"all four stacked stations excavated")
	if complete:
		field.density_revision=field.core.execute(Codec.command(0)).decode_u32(12)
		for turn in 4:
			var started:bool=field.validator.begin_ground_models(field,asset,origins[turn],turn,models)
			while started and field.validator.status=="checking":
				field.validator.tick(field)
				await process_frame
			check(started and field.validator.status=="supported",
					"stacked station props on solid ground, turn %d. %s" % [turn,field.validator.status])
		await station_trials(field,asset,world,origins)
	field.free()

func check_island(world_seed:int,asset:Resource,world:Node)->void:
	# The Places contact audit builds the real uncached recipe and applies
	# the entire native packet stream in memory, without a new world slot.
	var audit:=preload("res://addons/addon_places/tools/contact_audit.gd").new()
	audit.request={"seed":world_seed,"generator":38}
	audit.options=preload("res://addons/world_runtime/world_recipe.gd").INHABITED_ISLAND.duplicate()
	audit.options.introduction=1
	var worker:=Thread.new()
	if worker.start(audit.regional)!=OK:check(false,"island worker");return
	while worker.is_alive():await process_frame
	var region:Dictionary=worker.wait_to_finish()
	check(region.get("ok",false),"island %d regional plan and earthworks %s"%[world_seed,region.get("reason","")])
	if not region.get("ok",false):return
	var mines:Array=region.exploration.sites.filter(func(row):return row.id==Blackridge.ID)
	check(mines.size()==1 and mines[0].get("last_shift",false),"one complete Blackridge on the island")
	if mines.size()!=1:return
	var site:Dictionary=mines[0]
	print("RECOVERY_ISLAND ",[world_seed,site.origin,site.rotation,audit.report.buildings,audit.report.commands,
			audit.report.plan_digest,audit.report.command_hash,audit.report.planning_us,audit.report.bake_us])
	var game:=StationGame.new()
	root.add_child(game)
	var field:=StationField.new()
	field.core=audit.core
	field.density_revision=field.core.execute(Codec.command(0)).decode_u32(12)
	field.validator=preload("res://addons/structures/foundation_check.gd").new()
	game.terrain=field;game.structures=world;game.foundation_check=field.validator
	var started:bool=field.validator.begin(field,asset,site.origin,site.rotation)
	while started and field.validator.status=="checking":
		field.validator.tick(field);await process_frame
	check(started and field.validator.status=="supported","station blocks and exposed surfaces fit on the actual island")
	var normal:=await station_case(game,asset,site,"island")
	check(normal==asset,"the current station is unchanged")
	var old:=displaced_heap(asset,Vector3(4,0,59))
	var selected:=await station_case(game,old,site,"island_original")
	if world_seed==1703:
		var control:bool="--station-control" in OS.get_cmdline_user_args()
		check(selected==null if control else selected!=null and selected!=old,
				"1703 reproduces the reported failed column and uses the reserve only with recovery")
	else:
		check(selected!=null,"historical layout admitted or repaired")
	field.free();game.free()

func run()->void:
	core=ClassDB.instantiate("TerrainCore");core.execute(Codec.command(6,[1703,29]))
	var layouts:=Layouts.load_catalog();var layout:Dictionary=layouts.filter(func(row:Dictionary):return row.id=="coal_mine")[0]
	var planned:Dictionary=core.plan_exploration_sites(layouts,[],[])
	var site:Dictionary=planned.sites.filter(func(row:Dictionary):return row.id=="coal_mine")[0]
	var anchors:=Layouts.sleepers(layout,site.origin,site.rotation)
	check(anchors.filter(func(row:Dictionary):return (int(row.key)&(1<<43))!=0).size()==10,"deep loading station owns exactly ten stable zombie identities")
	check(anchors.size()==13,"three smaller encounters supplement the ten station residents")
	var world:=preload("res://addons/structures/structures_world.gd").new();root.add_child(world)
	check(Rails.register(world).size()==5,"five modular rail models register with native collision")
	preload("res://addons/structures/storage_catalog.gd").register(world)
	preload("res://addons/structures/door_catalog.gd").register(world)
	preload("res://addons/exploration/coal_resource.gd").register(world)
	# Two eighth bends must connect as the quarter-turn module does, and must
	# actually publish together through native collision validation.
	var eighth:=Rails.mesh("eighth");var quarter:=Rails.mesh("curve")
	var second:=Transform3D(Basis(Vector3.UP,-PI*.25),eighth.get_meta("finish"))
	check((second*Vector3(eighth.get_meta("finish"))).distance_to(quarter.get_meta("finish"))<.001,"two 45-degree bends meet the 90-degree endpoint")
	var pair:Resource=ClassDB.instantiate("NativeBlockPrefab");pair.configure(PackedInt32Array())
	pair.configure_model_attachments([{"model":Rails.key("eighth"),"transform":Transform3D.IDENTITY},{"model":Rails.key("eighth"),"transform":second}])
	pair.configure_attachment_envelope(eighth.get_aabb().merge(second*eighth.get_aabb()).grow(.01))
	var joint:Dictionary=ClassDB.instantiate("NativePrefabPlacement").place(world.blocks,pair,Vector3i(300,40,300),0,world.model_collections(),[])
	check(joint.get("ok",false),"joined 45-degree modular bends publish: "+str(joint.get("reason","ok")))
	var asset:=Layouts.prefab(layout);check(asset!=null,"coal mine composes grid building and model attachments")
	if asset==null:world.free();quit(1);return
	for argument:String in OS.get_cmdline_user_args():
		if argument.begins_with("--station-island="):
			await check_island(argument.trim_prefix("--station-island=").to_int(),asset,world)
	await check_stacked_tunnels(layout,asset,world)
	var cuts:=Layouts.segments(layout,site.origin,site.rotation);cuts.push_front(site.approach)
	for packet:PackedByteArray in Earthworks.packets(cuts):check(Codec.reply_ok(core.execute(packet)),"native mountain excavation")
	var lower:=Blackridge.layout(site)
	var began:=Time.get_ticks_usec()
	var packets:=Earthworks.packets(lower.segments)
	check(packets.size()==16,"bounded lower works compiled")
	for rotation in 4:
		var variant:=Blackridge.layout({"origin":site.origin,"rotation":rotation})
		var upper:=AABB(Vector3(site.origin)-Vector3(32,2,32),Vector3(64,15,64))
		var expanded:=Blackridge.lower_entry({"origin":site.origin,"bounds":upper,"residents":PackedInt64Array()},variant)
		check(expanded.bounds.encloses(upper) and expanded.bounds.position.y==site.origin.y-9 and expanded.bounds.end==upper.end,"upgrade only extends the lower band · rotation "+str(rotation))
	for packet:PackedByteArray in packets:check(Codec.reply_ok(core.execute(packet)),"lower drive excavation")
	print("BLACKRIDGE_CUT_US ",Time.get_ticks_usec()-began)
	for segment:Dictionary in lower.segments:
		var clear:=true
		for index in 21:
			var foot:Vector3=segment.start.lerp(segment.finish,index/20.0)
			for height:float in [.4,1.8]:
				if density(foot+Vector3.UP*height)<.1:clear=false
		check(clear,"unobstructed terrain centerline "+str(segment.start))
	for sleeper:Dictionary in lower.sleepers:
		check(density(sleeper.position+Vector3.DOWN*.3)<0 and density(sleeper.position+Vector3.UP*.3)>0,"resident on floor "+str(sleeper.position))
	var placer=ClassDB.instantiate("NativePrefabPlacement")
	var attachments:Array=asset.get_model_attachments()
	# Diagnose real transformed compound proxies, including joins, not diagram counts.
	var boxes:Array=[]
	for index in attachments.size():
		var item:Dictionary=attachments[index];var mesh:Mesh
		if item.model=="storage/wooden_chest/v1":mesh=load(preload("res://addons/structures/props/world_art.gd").path("storage_chest"))
		else:mesh=preload("res://addons/exploration/coal_mine.gd").mesh_for(item.model)
		var parts:Array=mesh.get_meta("collision_parts",[mesh.get_aabb()])
		for bounds:AABB in parts:
			var actual:AABB=item.transform*bounds
			for previous:Dictionary in boxes:
				if previous.index!=index and previous.bounds.grow(-.001).intersects(actual.grow(-.001)):print("COAL_OVERLAP ",previous.index," ",index," ",actual," ",previous.bounds)
			boxes.append({"index":index,"bounds":actual})
		var single:Resource=ClassDB.instantiate("NativeBlockPrefab");single.configure(PackedInt32Array());single.configure_model_attachments([item]);single.configure_attachment_envelope(item.transform*mesh.get_aabb().grow(.05))
		var samples:Dictionary=placer.ground_model_samples(single,site.origin,site.rotation,world.model_collections())
		if not samples.get("ok",false):print("COAL_SAMPLES ",index," ",samples)
		else:
			for point:Vector3 in samples.clearance:
				if density(point)<0:print("COAL_TERRAIN ",index," ",item.model," point=",point," density=",density(point));break
	var field:=preload("res://tests/terrain_block_contract.gd").Field.new();root.add_child(field);field.core=core
	field.validator=preload("res://addons/structures/foundation_check.gd").new();field.density_revision=core.execute(Codec.command(0)).decode_u32(12)
	# Continuous dry grade, including the floor under a missed jump.
	var floor_samples:=[Vector3(-9.5,-2,22.5),Vector3(-12.5,-2,24.5)]
	for index in [2,3]:
		var ramp:Dictionary=lower.segments[index]
		for step in 17:
			var local:=Layouts.turn(ramp.start.lerp(ramp.finish,step/16.0)-Vector3(site.origin),4-site.rotation)
			floor_samples.append(local)
	var previous:=0.0
	for index in floor_samples.size():
		var foot:=Vector3(site.origin)+Layouts.turn(floor_samples[index],site.rotation)
		var floor_y:=NAN
		for layer in 28:
			var y:=foot.y+.4-layer*.1
			if density(Vector3(foot.x,y,foot.z))<0:floor_y=y;break
		check(is_finite(floor_y) and (index<3 or absf(previous-floor_y)<=.48),"dry walk and catch shelf "+str(floor_samples[index])+" floor "+str(floor_y))
		previous=floor_y
	check(field.validator.begin(field,asset,site.origin,site.rotation),"shared station support check begins")
	while field.validator.status=="checking":field.validator.tick(field);await process_frame
	check(field.validator.status=="supported","station building support and exposed surfaces: "+field.validator.status)
	check(field.validator.begin_ground_models(field,asset,site.origin,site.rotation,world.model_collections()),"shared model support check begins")
	while field.validator.status=="checking":field.validator.tick(field);await process_frame
	check(field.validator.status=="supported","all props and rail envelopes clear mountain: "+field.validator.status)
	var placed:Dictionary=placer.place(world.blocks,asset,site.origin,site.rotation,world.model_collections(),[])
	check(placed.get("ok",false),"atomic native blocks/models publication: "+str(placed.get("reason","ok")))
	if placed.get("ok",false):
		for part:String in Rails.PARTS:
			var collection:Node=world.model(Rails.key(part));var snapshot:PackedByteArray=collection.capture_snapshot()
			check(collection.restore_snapshot(snapshot) and collection.capture_snapshot()==snapshot,"exact rail identity restoration: "+part)
	var population=ClassDB.instantiate("NativeZombiePopulation");population.initialize(1703,Vector3.ZERO)
	check(population.register_sleepers(anchors).get("ok",false),"all thirteen keyed sleepers publish to normal population")
	var timbers:=Blackridge.lower_prefab(world.blocks)
	check(timbers!=null,"weigh house, trestle and bell gate form a valid prefab")
	if timbers!=null:
		var added:Dictionary=placer.place(world.blocks,timbers,site.origin,site.rotation,world.model_collections(),[])
		check(added.get("ok",false),"lower timbers and bell gate publish beside old track "+str(added.get("reason","")))
	check(population.register_sleepers(lower.sleepers).get("ok",false),"three additional sleepers register against existing population")
	var saved:PackedByteArray=population.capture_snapshot();check(population.restore_snapshot(saved) and saved==population.capture_snapshot(),"station residents and sleep state round-trip exactly")
	var awareness=ClassDB.instantiate("NativeZombieAwareness")
	check(awareness.configure(16,1703),"native bounded awareness admits the entire station")
	var oversized=ClassDB.instantiate("NativeZombieAwareness");check(not oversized.configure(17,1703),"awareness rejects capacity above the explicit encounter cap")
	field.free();world.free();await process_frame
	print("COAL_MINE checks=",checks," failures=",failures);quit(1 if failures else 0)

# The session launcher pins and verifies the island and its sidecars. Keep
# world saves read-only. Publish and reopen the new baseline in the launcher cache.
class IslandCheck extends "res://addons/world_runtime/location_reset_live.gd":
	var saved_sections:Dictionary={}
	var isolated:RefCounted
	func _upgrade_store()->RefCounted:return isolated
	func _save()->bool:
		if not game.temporary_world or not game.terrain.backend.readonly_snapshot:return false
		# Exercise the save worker's water serialization without writing the world.
		var water:Variant=game.lakes.capture_storage_snapshot()
		if water is RefCounted:water=water.serialize_snapshot()
		var valid:bool=water is PackedByteArray and not water.is_empty() and game.lakes.snapshot_validator().validate_snapshot(water)
		print("BLACKRIDGE_WATER valid=",valid," bytes=",water.size()," contacts=",water.decode_u64(24) if water.size()>=32 else -1," usage=",game.lakes.capacity_usage())
		return valid
	func _publish_upgrade(old:Dictionary,entry:Dictionary,sections:Dictionary)->bool:
		if not game.temporary_world or not game.terrain.backend.readonly_snapshot:return false
		if not "--blackridge-store-check" in OS.get_cmdline_user_args():
			saved_sections=sections
			return true
		var folder:=""
		for arg:String in OS.get_cmdline_user_args():
			if arg.begins_with("--derived-cache=user://game_session_controls_"):
				folder=ProjectSettings.globalize_path(arg.trim_prefix("--derived-cache=")).path_join("mine")
		if folder.is_empty():return false
		isolated=ClassDB.instantiate("NativeLocationBaselineStore")
		if not isolated.open_store(folder,"isolated Blackridge".sha256_buffer()):return false
		var stub:Dictionary={}
		for kind:String in Capture.OWNERS:stub[kind]=PackedByteArray([1])
		var token:Dictionary=isolated.state()
		if not isolated.publish_baseline(old.key,Capture.definition(old),stub,token.revision,token.owner).ok:return false
		var checkpoint:PackedByteArray=isolated.capture_storage_snapshot()
		token=isolated.state()
		if isolated.upgrade_baseline(old.key,Capture.definition(entry),sections,token.revision,token.owner,"wrong".sha256_buffer()).ok:return false
		if not await super._publish_upgrade(old,entry,sections):return false
		var manifest:PackedByteArray=isolated.capture_storage_snapshot()
		if not isolated.restore_storage_snapshot(checkpoint) or not isolated.load_baseline(old.key,Capture.definition(old)).ok:return false
		if not isolated.restore_storage_snapshot(manifest):return false
		saved_sections=isolated.load_baseline(entry.key,Capture.definition(entry)).get("sections",{})
		return saved_sections==sections

static func preview_island(test:SceneTree,game:Node)->void:
	var old:Dictionary=game.quests.mine_entry()
	test.check(game.temporary_world and game.terrain.backend.readonly_snapshot and old.get("residents",[]).size()==13,"read-only island has original Blackridge")
	if not game.temporary_world or not game.terrain.backend.readonly_snapshot or old.is_empty():return
	const Library=preload("res://demo/world_library.gd")
	var preview:=Library.inspect_update(game.terrain.save_slot,game.terrain.storage_directory)
	var choices:=Library.available(preview)
	var request:=Library.selected_request(game.terrain.save_slot,choices,["lower_workings","road_stop"])
	test.check(request.get("key",0)==old.key and request.get("lower_workings",false) and request.get("stop_at",Vector3.INF).is_finite(),"Manage world offers both the mine and road stop")
	var mine_only:=Library.selected_request(game.terrain.save_slot,choices,["lower_workings"])
	var stop_only:=Library.selected_request(game.terrain.save_slot,choices,["road_stop"])
	test.check(mine_only.has("lower_workings") and not mine_only.has("stop_at") and not stop_only.has("lower_workings") and stop_only.has("stop_at"),"each mine option can be deselected independently")
	test.check(request.get("checkpoint",PackedByteArray()).size()==32 and request.checkpoint==game.terrain.backend.snapshot_codec.checkpoint_identity(),"the browser and loaded island identify the same checkpoint")
	var town_before:PackedByteArray=game.storage.town_loot.capture_snapshot()
	var supplies:Dictionary=preview.get("supplies",{}).get("request",{})
	test.check(supplies.get("town_supplies",false) and supplies.get("checkpoint")==request.checkpoint,"the same saved island has a separate town supply choice")
	supplies["slot"]=game.terrain.save_slot
	test.check(not game.quests.resetter.begin({},supplies).ok and game.storage.town_loot.capture_snapshot()==town_before,"supplies cannot change a read-only world")
	var runner:=IslandCheck.new();runner.game=game;game.add_child(runner)
	var errors:=PackedStringArray()
	game.world_update_failed.connect(func(message:String):errors.append(message),CONNECT_ONE_SHOT)
	game.world_update=request
	game._begin_loading("Checking Manage world")
	var ready_by:=Time.get_ticks_msec()+30000
	while game.loading_active and Time.get_ticks_msec()<ready_by:await test.process_frame
	test.check(not game.loading_active and game.world_update.is_empty() and not game.quests.resetter.busy and errors.size()==1 and errors[0].begins_with("World update failed.") and game.player_notices.general.text==errors[0],"loading consumes the request once and reports a hard error on a read-only world")
	if game.loading_active or game.quests.resetter.busy:return
	var force_test:bool="--blackridge-force-check" in OS.get_cmdline_user_args()
	if force_test:
		var logbook:RefCounted=game.quests.store
		test.check(preload("res://addons/player_runtime/quest_world.gd").start_shared(logbook,old.key).ok,"start the original expedition before updating")
		logbook.record_defeated(old.residents[0],logbook.snapshot().cycle)
		var active:=Library.preview_sections({"player_quests":logbook.capture_storage_snapshot(),"generated_region":game.generated_region.store.capture_snapshot(),"location_baselines_v1":game.persistence.location_baselines.capture_storage_snapshot()},ProjectSettings.globalize_path(game.terrain.backend.save_path),request.checkpoint)
		test.check(Library.available(active).has("lower_workings"),"a running quest still offers the update")
	var state:Dictionary=game.quests.store.snapshot()
	state.location=old;state.key=old.key;state["upgrade"]=request.lower_workings
	var with_stop:bool=not "--blackridge-mine-only" in OS.get_cmdline_user_args()
	if with_stop:state["stop_at"]=request.stop_at
	var initial:PackedByteArray=game.quests.store.capture_storage_snapshot()
	game.player_view.entry.finish()
	runner.busy=true;runner.upgrading=true;runner._epoch=game.terrain.epoch
	runner._physics_enabled=game.is_physics_processing();game.set_physics_process(false)
	game._begin_loading("Checking Blackridge")
	print("BLACKRIDGE_FIXTURE ",old.origin," ",old.rotation," ",old.bounds," player ",game.player.global_position)
	# Let the loading and streaming barriers observe the test runner just as
	# they observe the normal resetter while a real upgrade is in progress.
	var previous:Node=game.quests.resetter
	game.quests.resetter=runner
	if not await runner._wait(runner._mine_pages.bind(old.bounds),30):
		test.check(false,"Blackridge owner data is available");return
	var top:=Vector3i((Vector3(old.origin)+Layouts.turn(Vector3(.5,1,16.5),old.rotation)).floor())
	var deep:=top-Vector3i(0,6,0)
	if force_test:
		var store:RefCounted=game.storage.store
		var inventory:RefCounted=game.player_hud.inventory
		var chest:int=old.containers[0]
		test.check(store.withdraw(chest,inventory,0,1,inventory.snapshot().revision,store.snapshot(chest).store_revision).ok,"take an item from an original chest before updating")
		var blocks:Node=game.structures.blocks
		test.check(blocks.set_cells(PackedInt32Array([top.x,top.y,top.z,1,deep.x,deep.y,deep.z,1])),"build obstructions on both floors in memory")
		var field:RefCounted=game.terrain.backend.native
		for point:Vector3 in [Vector3(top),Vector3(deep)]:
			test.check(Codec.reply_ok(field.execute(Codec.brush(point,point,1.5,0,point==Vector3(top),1))),"alter the old tunnel and hollow out rock underneath")
		game.player.global_position=Vector3(top)
		test.check(not runner.exclusion(old).is_empty(),"normal quest reset still refuses an occupied mine")
	var inspection:=IslandCheck.Plan.new()
	var result:Dictionary=await inspection.load_and_prepare(game,old)
	test.check(result.ok,"the original mine is readable")
	var changed:=PackedStringArray()
	for op:Dictionary in inspection.operations:
		if op.captured!=op.original:changed.append(op.kind)
	print("BLACKRIDGE_AUDIT changes=",changed," full_reset=",runner.exclusion(old)," settling=",game.lakes.water.runtime_state().settling_regions)
	await runner._run(state)
	game.quests.resetter=previous
	test.check(runner.last_result.get("ok",false),"island extension and reset validation "+str(runner.last_result))
	if not runner.last_result.get("ok",false):return
	var entry:Dictionary=game.quests.mine_entry()
	var upgraded:PackedByteArray=game.quests.store.capture_storage_snapshot()
	for op:Dictionary in inspection.operations:
		if op.target==game.storage.store:
			var containers:=IslandCheck.Capture.unpack(runner.saved_sections.containers,"containers",entry.bounds)
			test.check(containers.records[0]==op.original and (not force_test or op.original!=op.captured),"future resets retain the five original supplies")
		elif op.kind not in ["resident","corpse","damage"]:continue
		test.check(IslandCheck.Capture.patch(op.target,op.kind,op.arguments)==op.captured,"upgrade preserves live "+op.kind)
	var reset_owners:=runner._encounter_original(entry,runner.saved_sections)
	test.check(not reset_owners.is_empty(),"extended encounter is a restorable original")
	for op:Dictionary in inspection.operations:
		if op.kind not in ["resident","corpse"]:continue
		test.check(IslandCheck.Capture.patch(reset_owners[op.kind+"s"],op.kind,op.arguments)==op.original,"expanded reset preserves original "+op.kind)
	var updated:=Library.preview_sections({"player_quests":upgraded,"generated_region":game.generated_region.store.capture_snapshot()},ProjectSettings.globalize_path(game.terrain.backend.save_path),request.get("checkpoint",PackedByteArray()))
	if with_stop:
		test.check(not updated.has("request") and updated.message.contains("up to date"),"one update includes both the mine and its road stop")
	else:
		test.check(updated.get("request",{}).get("stop_at",Vector3.INF)==request.stop_at and Blackridge.on_foot(game,entry),"unchecked road stop stays available for later")
	test.check(game.storage.town_loot.capture_snapshot()==town_before,"updating Blackridge never authorizes or restocks town supplies")
	test.check(Blackridge.extended(entry) and entry.containers==old.containers and entry.residents.slice(0,13)==old.residents and upgraded.size()==initial.size()+24,"existing identities, supplies and 16 objectives survive migration")
	test.check(game.quests.store.restore_storage_snapshot(upgraded),"upgraded quest journal reopens")
	if force_test:
		var current:Dictionary=game.quests.store.snapshot()
		test.check(current.phase==3 and current.defeated==1 and current.target_count==16,"active expedition keeps progress and gains three objectives")
		test.check(game.player.global_position.distance_to(old.marker)<1.0,"player inside the excavation returns to the approach")
		test.check(game.structures.blocks.get_cell(top)==0 and game.structures.blocks.get_cell(deep)==0,"both obstructions are gone")
		var rock:=IslandCheck.Capture.patch(game.terrain.backend.native,"field",[deep,Vector3i.ONE])
		test.check(ClassDB.instantiate("NativeBlackridge").buried(rock),"the lower cavity was repaired before carving")
	elif state.phase==0 and state.introduction==0 and state.cycle==0:
		test.check(game.quests.store.snapshot().introduction==1,"upgraded island reopens at trader introduction")
	var lower:=Blackridge.layout(old)
	test.check(Blackridge.water_volume(game,lower)>0 and runner.saved_sections.size()==12,"saved mine contains actual water and all 12 reset sections")
	var origin:=Vector3(old.origin)
	var camera:=origin+Layouts.turn(Vector3(-9.5,1.55,17.5),old.rotation)
	var target:=origin+Layouts.turn(Vector3(-10,.65,25),old.rotation)
	game.teleport(camera,camera.y-1.55)
	var deadline:=Time.get_ticks_msec()+60000
	while game.loading_active and Time.get_ticks_msec()<deadline:await test.process_frame
	test.check(not game.loading_active,"updated mine streams for play")
	if game.loading_active:return
	test.check(game.lakes.depth_at(lower.seed)>0,"sump is wet in the published occupancy")
	game.player_hud.hide();game.tool_view.hide()
	var view:=Camera3D.new();game.add_child(view)
	view.global_position=camera;view.look_at(target);view.make_current()
	var lamp:=OmniLight3D.new();view.add_child(lamp);lamp.light_color=Color("ffe5bf");lamp.light_energy=3.;lamp.omni_range=15.
	for frame in 20:await test.process_frame
	if not test.preview_folder().is_empty():
		await RenderingServer.frame_post_draw
		var sheet:=Image.create(1280,720,false,Image.FORMAT_RGB8)
		var frames:=[
			[Vector3(-9.5,1.6,18.75),Vector3(-10,.27,25)],
			[Vector3(-14.1,-.38,24.5),Vector3(-6.5,-1.55,24)],
			[Vector3(-12.4,.85,42),Vector3(-12.4,-1.5,51)],
			[Vector3(10.5,-4.45,54.8),Vector3(10.3,-4.55,50.5)]]
		for index in frames.size():
			view.global_position=origin+Layouts.turn(frames[index][0],old.rotation)
			view.look_at(origin+Layouts.turn(frames[index][1],old.rotation))
			for frame in 6:await test.process_frame
			await RenderingServer.frame_post_draw
			var shot:Image=test.root.get_texture().get_image()
			shot.convert(Image.FORMAT_RGB8);shot.resize(640,360,Image.INTERPOLATE_LANCZOS)
			sheet.blit_rect(shot,Rect2i(0,0,640,360),Vector2i((index%2)*640,(index/2)*360))
		test.save_preview(sheet)
		var gate:Dictionary=game.doors.types["architecture/wooden_door/v1"]
		var region:=Vector3i((origin+Layouts.turn(Vector3(10,-6,50.5),old.rotation)).floor())-Vector3i(2,1,2)
		var ready_until:=Time.get_ticks_msec()+10000
		while not gate.collection.placement_neighborhood_ready(Vector3(region)+Vector3.ONE*2.5,4) and Time.get_ticks_msec()<ready_until:await test.process_frame
		test.check(gate.collection.placement_neighborhood_ready(Vector3(region)+Vector3.ONE*2.5,4),"shortcut placements are resident before querying the gate")
		var patch:=IslandCheck.Capture.patch(gate.collection,"placement",[region,Vector3i(5,5,5)])
		var ids:PackedInt64Array=gate.collection.placement_patch_members(patch).get("ids",PackedInt64Array())
		test.check(ids.size()==1,"one registered shortcut door · %d ids, %d bytes"%[ids.size(),patch.size()])
		if ids.size()==1:
			var opened:Dictionary=game.doors.start_swing(gate,ids[0],AABB())
			test.check(opened.ok and is_instance_valid(game.quests._shift) and game.quests._shift.last_ring>0,"opening the shortcut rings the attached shift bell")
	print("BLACKRIDGE_ISLAND_COMPLETE")
