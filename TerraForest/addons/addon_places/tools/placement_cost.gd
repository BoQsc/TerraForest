# SPDX-License-Identifier: 0BSD
extends RefCounted
## Deterministic publication workload. Keep fixed placements, registration,
## overlap tests and final patches separate from mesh preparation and drawing.
const Structures=preload("res://addons/structures/structures_world.gd")
const Survey=preload("res://addons/world_runtime/survey_cache.gd")
var tree:SceneTree
var entry:Dictionary
var reference:Resource
var meshes:Dictionary
var report:Dictionary
var meter:RefCounted
var filler:=BoxMesh.new()

func check(ok:bool,what:String)->bool:
	return tree.check(ok,what)

func setup(count:int)->Node3D:
	var host:Node3D=Structures.new()
	host.generation_only=true
	tree.root.add_child(host)
	if not check(host.prepare() and entry.site.register(host,meshes),"placement assets"):return host
	var spare:int=count-host.model_collections().size()
	for i in spare:
		var batch:Node3D=host.register_model("control/batch_%03d/v1"%i,filler)
		if not check(batch!=null,"synthetic model registration"):break
		if i%2==0:
			var id:int=batch.insert_instance(PackedFloat32Array([1,0,0,i*2,0,1,0,50,0,0,1,-300]),AABB())
			if not check(id>0,"distant model placement"):break
	return host

func digest(host:Node3D)->String:
	var blocks:PackedByteArray=host.blocks.capture_snapshot()
	var records:=[Survey.digest(blocks)]
	var models:Dictionary=host.model_collections()
	var keys:Array=models.keys()
	keys.sort()
	for key:String in keys:records.append([key,Survey.digest(models[key].capture_snapshot())])
	return Survey.digest(var_to_bytes(records)).hex_encode()

func run(owner:SceneTree)->void:
	tree=owner
	report=tree.report
	entry=tree.entry
	reference=entry.site.asset()
	meshes=entry.site.read_models(entry.site.PATH+"props.res")
	meter=ClassDB.instantiate("NativeResourceUsage")
	report.matrix=[]
	report.models=reference.model_attachments.size()
	report.cells=reference.get_cell_count()
	for size in [entry.site.KEYS.size(),136,154,256]:
		if size<entry.site.KEYS.size():continue
		var cycles:=[]
		var stamps:=[]
		for repeat in 3:
			var host:=setup(size)
			if not tree.failures.is_empty():
				host.free()
				return
			var models:Dictionary=host.model_collections()
			var placement:RefCounted=ClassDB.instantiate("NativePrefabPlacement")
			var before:=OS.get_static_memory_usage()
			var clock:PackedInt64Array=meter.thread_work()
			var begin:=Time.get_ticks_usec()
			for i in 12:
				var point:=Vector3i(128+i%4*112,48,128+floori(i/4.)*112)
				var result:Dictionary=placement.place(host.blocks,reference,point,i%4,models,[])
				if not check(result.ok,"publish "+str(result.get("reason",""))):
					host.free()
					return
			var elapsed:=Time.get_ticks_usec()-begin
			var end:PackedInt64Array=meter.thread_work()
			cycles.append([elapsed,end[0]-clock[0],end[1]-clock[1],OS.get_static_memory_usage()-before,
					OS.get_static_memory_peak_usage(),Performance.get_monitor(Performance.OBJECT_COUNT)])
			var snapshot:=digest(host)
			stamps.append(snapshot)
			var blocked:Dictionary=placement.place(host.blocks,reference,Vector3i(128,48,128),0,models,[])
			check(not blocked.ok and digest(host)==snapshot,"overlap rejected atomically")
			check(host.blocks.stats().cells==12*report.cells,"complete structural output")
			host.free()
			await tree.process_frame
		check(stamps[0]==stamps[1] and stamps[1]==stamps[2],"repeat placement output")
		report.matrix.append({"bindings":size,"copies":12,"sha256":stamps[0],"costs":cycles})
		print("PLACES TRANSACTIONS ",size," ",stamps[0]," ",cycles)
	await rejection()

func rejection()->void:
	var host:=setup(64)
	var models:Dictionary=host.model_collections()
	var tx:RefCounted=ClassDB.instantiate("NativePrefabPlacement")
	var parcel:Resource=ClassDB.instantiate("NativeBlockPrefab")
	var key:="control/batch_001/v1"
	var obstruction:Node3D=models["control/batch_003/v1"]
	var anchor:=Vector3(5,5,5)
	var pose:=Transform3D(Basis(),anchor)
	var safe:=AABB(anchor-Vector3(2,2,2),Vector3(4,4,4))
	check(parcel.configure(PackedInt32Array([0,0,0,1])) and parcel.configure_model_attachments([{"model":key,"transform":pose}]) and
		parcel.configure_attachment_envelope(safe),"small contact fixture")
	var packed:=PackedFloat32Array([1,0,0,anchor.x,0,1,0,anchor.y,0,0,1,anchor.z])
	var id:int=obstruction.insert_instance(packed,AABB())
	if not check(id>0,"resident obstacle"):
		host.free()
		return
	var packet:PackedByteArray=obstruction.capture_region(Vector3i.ZERO)
	report.obstacles=[]
	for mode in ["resident","paged","restored"]:
		if mode=="paged":check(obstruction.unload_region(packet),"unload obstacle")
		if mode=="restored":check(obstruction.restore_region(packet),"return obstacle")
		var result:Dictionary=tx.place(host.blocks,parcel,Vector3i.ZERO,0,models,[])
		report.obstacles.append(result.get("reason",""))
		check(not result.ok and str(result.reason).contains("overlap") and host.blocks.stats().cells==0,
				"rejected "+mode+" model before publication "+str(result))
	check(obstruction.remove_instances(PackedInt64Array([id])),"clear obstruction")
	check(tx.begin(host.blocks,parcel,Vector3i.ZERO,0,models,[]).ok,"empty model registry remains watched")
	obstruction.insert_instance(packed,AABB())
	check(not tx.advance(8,8,2000).ok and host.blocks.stats().cells==0,"intervening edit cancelled placement")
	check(not tx.place(host.blocks,parcel,Vector3i(50,0,0),0,models,[AABB(safe.position+Vector3(50,0,0),safe.size)]).ok,
		"protected actor rejected")
	check(tx.place(host.blocks,parcel,Vector3i(50,0,0),0,models,[]).ok,"clear space accepted")
	host.free()
	await tree.process_frame

# Use the same native class, typed block records, survey, terrain packets
# and placement transaction for the old maximum and the wider pad.
const Codec=preload("res://addons/volumetric_terrain/mesh_codec.gd")
const Review=preload("site_review.gd")
const Index=preload("../runtime/world_index.gd")

func limits(owner:SceneTree)->void:
	tree=owner
	report=tree.report
	entry=tree.entry
	meter=ClassDB.instantiate("NativeResourceUsage")
	var extended:bool=tree.request.control_build==null
	report.operations={"lights":2000,"survey":20}
	var host:Node3D=Structures.new()
	host.generation_only=true
	tree.root.add_child(host)
	if check(host.prepare(),"capacity owner"):
		await check_sources(host,extended)
		if tree.failures.is_empty():check_lots(host,extended)
	host.free()
	await tree.process_frame

func work(before:PackedInt64Array,started:int,bytes:int)->Array:
	var elapsed:=Time.get_ticks_usec()-started
	var after:PackedInt64Array=meter.thread_work()
	return [elapsed,after[0]-before[0],after[1]-before[1],OS.get_static_memory_usage()-bytes]

func check_sources(host:Node3D,extended:bool)->void:
	var rows:Array[Dictionary]=[]
	var fixtures:Array=[]
	# The final fixture must beat all earlier ones. Keep its instance ID
	# identical to the others so both halves of the identity are tested.
	for i in Index.SOURCE_LIMIT+1:
		var batch:Node3D=host.register_model("capacity/source_%03d/v1"%i,filler)
		if not check(batch!=null,"fixture source "+str(i)):return
		var distance:=1 if i==Index.SOURCE_LIMIT-1 else 5+i%8
		if not check(batch.insert_instance(PackedFloat32Array([1,0,0,distance,0,1,0,0,0,0,1,0]),AABB())>0,"source instance"):return
		rows.append({"collection":batch,"offset":Vector3.ZERO,"color":Color.WHITE,"energy":1.0,"range":6.0,"shadows":false})
		fixtures.append(batch)
	var original:Node3D=ClassDB.instantiate("NativeResidentLights")
	host.add_child(original)
	if not check(original.configure(rows.slice(0,8),4),"eight original sources"):return
	original.set_process(false)
	report.lamps=[]
	for rep in 6:
		var bytes:=OS.get_static_memory_usage()
		var before:PackedInt64Array=meter.thread_work()
		var started:=Time.get_ticks_usec()
		for i in int(report.operations.lights):
			original.set_focus(Vector3(i%4,0,0))
			original.set_enabled(true)
			original.notification(Node.NOTIFICATION_PROCESS)
		var sample:=work(before,started,bytes)
		if rep>0:report.lamps.append(sample)
	var summary:Dictionary=original.statistics()
	report.light_ids=summary.lights
	if not check(summary.active==4 and summary.sources==8 and summary.visited==8 and
			summary.updates==6*report.operations.lights,"complete light refreshes "+str(summary)):return
	original.free()
	var pool:Node3D=ClassDB.instantiate("NativeResidentLights")
	host.add_child(pool)
	if not check(not pool.configure(rows,4) and pool.get_child_count()==0,"reject source overflow atomically"):return
	report.extended=pool.configure(rows.slice(0,Index.SOURCE_LIMIT),4)
	if not check(report.extended==extended,"light source boundary"):return
	if extended:
		pool.set_focus(Vector3.ZERO)
		var until:=Time.get_ticks_msec()+3000
		while Time.get_ticks_msec()<until and pool.statistics().updates==0:
			await tree.process_frame
			check(pool.statistics().visited<=512,"bounded light selection")
		var stats:Dictionary=pool.statistics()
		report.fixture_count=stats.sources
		check(stats.sources==Index.SOURCE_LIMIT and stats.active==4 and pool.get_child_count()==4,"four active slots")
		check(stats.lights.any(func(light):return light.source==Index.SOURCE_LIMIT-1),"last fixture selected")
		pool.set_enabled(false)
		check(pool.statistics().active==0,"switch off")
	else:check(pool.get_child_count()==0,"old runtime rejects excess fixtures")
	pool.free()

func plate(half:int,span:int)->Resource:
	var asset:Resource=ClassDB.instantiate("NativeBlockPrefab")
	var cells:=PackedInt32Array()
	for x in range(-half+1,half-1):
		for z in range(-span+1,span-1):
			cells.append_array(PackedInt32Array([x,-1,z,1]))
	if not check(asset.configure(cells),"floor fixture"):return null
	return asset

func check_lots(host:Node3D,extended:bool)->void:
	var ops:RefCounted=ClassDB.instantiate("NativeGenerationEarthworks")
	var core:RefCounted=ClassDB.instantiate("TerrainCore")
	if not check(Codec.reply_ok(core.execute(Codec.command(6,[int(tree.request.seed),int(tree.request.generator)]))),"lot field"):return
	var candidates:=PackedVector3Array()
	for x in [736,984,1224,620,1140,890,1360,460,1500,310,1670,1340,510,725,997,840]:
		for z in [1220,680,1060,875,1470,530,1140,760,310,1630,940,590,1580,380,871,1270]:
			candidates.append(Vector3(x,0,z))
	var old:=PackedFloat32Array([-8,8,0,16,8,0,6,7,17,0,3,8,0,6])
	var small:=plate(16,8)
	var result:Dictionary=ops.plan_covered_site(core,small,candidates,[],old)
	if not check(result.ok,"ordinary pad "+str(result.get("reason",""))):return
	var one:=PackedVector3Array([candidates[int(result.attempts)-1]])
	report.survey_points=result.survey_count
	report.pad=[]
	for rep in 6:
		var bytes:=OS.get_static_memory_usage()
		var before:PackedInt64Array=meter.thread_work()
		var started:=Time.get_ticks_usec()
		for i in int(report.operations.survey):
			result=ops.plan_covered_site(core,small,one,[],old)
			if not result.ok:break
		var sample:=work(before,started,bytes)
		if not check(result.ok,"repeat ordinary pad"):return
		if rep>0:report.pad.append(sample)
	var regular:Array=ops.compile(result.segments,[])
	var shaped:Dictionary=core.bake_generated_earthworks(regular)
	if not check(shaped.ok and shaped.completed==regular.size(),"ordinary grading"):return
	report.surface=sha_surface(core,regular)
	if not check(Codec.reply_ok(core.execute(Codec.command(6,[int(tree.request.seed),int(tree.request.generator)]))),"fresh wide ground"):return
	var wide:=PackedFloat32Array([-24,24,0,48,8,0,6,23,33,0,3,8,0,6])
	var floor_asset:=plate(48,24)
	for index in [3,10]:
		var invalid:=wide.duplicate()
		invalid[index]+=1 if index==3 else 14
		check(not ops.plan_covered_site(core,floor_asset,candidates,[],invalid).ok,"invalid strip width")
	var full:Dictionary=ops.plan_covered_site(core,floor_asset,candidates,[],wide)
	if not full.ok and extended:
		report.floor_count=floor_asset.terrain_surface_sample_count(0)
		report.mask=floor_asset.terrain_surface_clearance(Vector3i(980,40,985),0,0,true).get("reason","ok")
		report.attempts=full.get("attempts",0)
	report.wide=full.ok
	if not check(full.ok==extended,"wide admission "+str(full.get("reason",""))):return
	if not extended:
		check(full.reason=="Invalid covered site","original width rejection")
		return
	var origin:Vector3i=full.origin
	var picked:=PackedVector3Array([candidates[int(full.attempts)-1]])
	check(not ops.plan_covered_site(core,floor_asset,picked,[full.reservation],wide).ok,"lot overlap")
	check(full.max_cut<=3 and full.max_fill<=2 and full.survey_count==97*49+13*21,"all pad and walk samples")
	var packets:Array=ops.compile(full.segments,[])
	if not check(packets.size()==full.segments.size() and packets.size()>2,"wide native packets"):return
	var bad:PackedByteArray=packets[0].duplicate()
	if not check(bad.size()==56 and bad.decode_float(28)==48,"wide bank packet"):return
	bad.encode_float(28,49.0)
	check(not Codec.reply_ok(core.execute(bad)),"reject excessive width")
	bad=packets[0].slice(0,52)
	check(not Codec.reply_ok(core.execute(bad)),"legacy widths stay bounded")
	var bake:Dictionary=core.bake_generated_earthworks(packets)
	if not check(bake.ok and bake.completed==packets.size(),"grade full pad "+str(bake)):return
	report.wide_surface=sha_surface(core,packets)
	report.wide_count=floor_asset.records.size()/4
	report.wide_origin=str(origin)
	report.max_cut=full.max_cut
	report.max_fill=full.max_fill
	var tx:RefCounted=ClassDB.instantiate("NativePrefabPlacement")
	var placed:Dictionary=tx.place(host.blocks,floor_asset,origin,0,{},[])
	check(placed.ok and host.blocks.stats().cells==94*46,"single large prefab "+str(placed.get("reason","")))
	for x in [-46,0,46]:
		for z in [-22,0,22]:
			var height:=Review.height(core,Vector3(origin)+Vector3(x,0,z))
			check(is_finite(height) and height>=-.35 and height<=-.02,"floor contact "+str([x,z,height]))

func sha_surface(core:RefCounted,packets:Array)->String:
	return Survey.digest(var_to_bytes([packets,Survey.digest(core.execute(Codec.command(4)).slice(12))])).hex_encode()
