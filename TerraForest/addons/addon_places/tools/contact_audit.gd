# SPDX-License-Identifier: 0BSD
extends RefCounted
## Reapply the complete region in memory, then inspect the same foundation
## probes as publication. Diagnostics never change the placement decision.
const Plan=preload("res://addons/world_runtime/custom_world_plan.gd")
const Codec=preload("res://addons/volumetric_terrain/mesh_codec.gd")
const Survey=preload("res://addons/world_runtime/survey_cache.gd")
const Layouts=preload("res://addons/exploration/cave_layouts.gd")
const Towers=preload("res://addons/exploration/watchtower_sites.gd")
const Recipe=preload("res://addons/world_runtime/world_recipe.gd")
const Coal=preload("res://addons/exploration/coal_mine.gd")
const Registry=preload("../runtime/registry.gd")
var tree:SceneTree
var report:Dictionary
var core:RefCounted
var revision:int
var options:Dictionary
var request:Dictionary
var models:Dictionary={}

func run(owner:SceneTree,recipe:Dictionary)->void:
	tree=owner
	options=recipe
	report=tree.report
	request=tree.request
	var thread:=Thread.new()
	if not tree.check(thread.start(regional)==OK,"regional contact worker"):return
	while thread.is_alive():await tree.process_frame
	var region:Dictionary=thread.wait_to_finish()
	if not tree.check(region.get("ok",false),region.get("reason","regional bake")):return
	revision=core.execute(Codec.command(0)).decode_u32(12)
	report.probes=[]
	report.unsupported=0
	var layouts:=Layouts.load_catalog()
	for site:Dictionary in region.get("exploration",{}).get("sites",[]):
		var layout:Dictionary=layouts.filter(func(row):return row.id==site.id)[0]
		var asset:Resource=Layouts.prefab(layout)
		probe(site.id,asset,site.origin,site.rotation,true)
	for tower:Dictionary in region.get("watchtowers",{}).get("sites",[]):
		probe(tower.id,Towers.asset(),tower.origin,tower.rotation,false)
	for lot:Dictionary in Registry.lots(region):
		probe(lot.label,lot.asset,lot.origin,lot.rotation,false)
	for collection:Node3D in models.values():collection.free()
	models.clear()
	tree.check(report.unsupported==0,"All foundation and prop support columns must be solid")
	report.lake_audit=region.get("lake_audit",{})

func regional()->Dictionary:
	var context:={}
	var start:=Time.get_ticks_usec()
	var result:=Plan.build(int(request.seed),int(request.generator),options,"",0,null,false,[],context)
	if not result.get("ok",false):return result
	report.planning_us=Time.get_ticks_usec()-start
	report.plan_digest=result.plan_digest
	report.sites=result.get("placed_sites",{})
	report.exploration=result.get("exploration",{}).get("sites",[])
	report.buildings=result.building_count
	core=context.core
	var ops:RefCounted=ClassDB.instantiate("NativeGenerationEarthworks")
	var packets:Array=ops.compile(result.works.segments,result.material_deposits)
	report.commands=packets.size()
	report.command_hash=Survey.digest(var_to_bytes(packets)).hex_encode()
	start=Time.get_ticks_usec()
	var bake:Dictionary=core.bake_generated_earthworks(packets)
	report.bake_us=Time.get_ticks_usec()-start
	report.bake=bake
	if not bake.ok or bake.completed!=packets.size():return {"ok":false,"reason":"Incomplete region"}
	return result

func scan(points:PackedVector3Array,depth:int)->PackedFloat32Array:
	var values:=PackedFloat32Array()
	for first in range(0,points.size(),512):
		var chunk:=points.slice(first,first+512)
		var packet:=Codec.command(30,[revision,chunk.size(),depth]) if depth>0 else Codec.command(29,[revision,chunk.size()])
		packet.append_array(chunk.to_byte_array())
		var reply:PackedByteArray=core.execute(packet)
		if not tree.check(Codec.reply_ok(reply) and reply.size()==20+4*chunk.size() and
				reply.decode_u32(12)==revision and reply.decode_u32(16)==chunk.size(),"probe revision"):return PackedFloat32Array()
		values.append_array(reply.slice(20).to_float32_array())
	return values

func probe(label:String,asset:Resource,origin:Vector3i,rotation:int,loose_models:bool)->void:
	var depth:=mini(8,maxi(0,origin.y-4))
	if asset.get_cell_count()>0:
		check_points(label,origin,rotation,"blocks",asset.foundation_samples(origin,rotation,int(asset.get_meta("site_sample_band",0))),depth)
	if not loose_models:return
	for attachment:Dictionary in asset.model_attachments:
		var key:String=attachment.model
		if models.has(key):continue
		var mesh:Mesh=load(preload("res://addons/structures/props/world_art.gd").path("storage_chest")) if key=="storage/wooden_chest/v1" else Coal.mesh_for(key)
		var batch:Node3D=ClassDB.instantiate("NativeStaticBatch")
		if not tree.check(batch.configure_asset(key,mesh),"ground model catalogue "+key):
			batch.free()
			return
		models[key]=batch
	var placer:RefCounted=ClassDB.instantiate("NativePrefabPlacement")
	var probes:Dictionary=placer.ground_model_samples(asset,origin,rotation,models)
	if not tree.check(probes.ok,probes.get("reason","ground support")):return
	check_points(label,origin,rotation,"objects",probes.support,depth)

func check_points(label:String,origin:Vector3i,rotation:int,kind:String,points:PackedVector3Array,depth:int)->void:
	var row:={"site":label,"origin":origin,"rotation":rotation,"kind":kind,"count":points.size(),"bad":0,"examples":[]}
	for length in [0,depth]:
		var data:=scan(points,length)
		row["support_"+str(length)]=Survey.digest(data.to_byte_array()).hex_encode()
		for i in data.size():
			if is_finite(data[i]) and data[i]<0:continue
			row.bad+=1
			if row.examples.size()>=4:continue
			var column:=PackedVector3Array()
			for offset in depth+1:column.append(points[i]-Vector3.UP*offset)
			row.examples.append({"sample":points[i],"depth":length,"density":scan(column,0)})
	report.unsupported+=row.bad
	report.probes.append(row)
	print("PLACES CONTACT ",label," ",kind," ",origin," ",rotation," ",points.size()," bad=",row.bad," ",row.examples.slice(0,1))


# Exercise the real asynchronous response parser on a later page. The
# branch must report the exact sample, including the offset on that page.
func verify_diagnostics()->void:
	var site:={"id":"example","origin":Vector3i(100,24,280),"rotation":2}
	var reasons:=[]
	for path in ["support","clearance"]:
		var test:=preload("res://addons/structures/foundation_check.gd").new()
		var failed:=Vector3(100.5,23.75,281.75)
		test.status="checking";test.offset=1;test.waiting=true
		test.points=PackedVector3Array([Vector3.ZERO,Vector3.ONE,failed])
		test.clearance=path=="clearance"
		test.model_clearance=test.points;test.clearance_total=test.points.size()
		test.receive({"token":0,"epoch":0,"revision":0,"status":"ok",
				"values":PackedFloat32Array([1,-1] if test.clearance else [-1,1])})
		var status:Dictionary=preload("res://addons/exploration/generation.gd").contact_error(test,site,"props")
		tree.check(test.status!="checking" and test.failure_point==failed and not status.ok
				and status.reason.contains("example props") and status.reason.contains("turn 2")
				and status.reason.contains(str(failed)),"actionable "+path+" message")
		reasons.append(status.reason)
	report.diagnostics=reasons

# Reproduce vertical clearance above stacked tunnels without rerunning the
# settlement search. A single native field holds four disjoint rotations.
func rotations(owner:SceneTree)->void:
	tree=owner
	report=tree.report
	request=tree.request
	report.probes=[]
	report.unsupported=0
	verify_diagnostics()
	var layout:Dictionary=Layouts.load_catalog().filter(func(row):return row.id==Coal.ID)[0]
	var asset:=Layouts.prefab(layout)
	var tunnels:=[]
	var origins:Array[Vector3i]=[]
	var atlas:RefCounted=ClassDB.instantiate("NativeBlackridge")
	for rotation in 4:
		var origin:=Vector3i(512+192*rotation,16,900)
		origins.append(origin)
		tunnels.append_array(Layouts.segments(layout,origin,rotation))
		tunnels.append_array(atlas.layout(origin,rotation).segments)
	core=ClassDB.instantiate("TerrainCore")
	if not tree.check(Codec.reply_ok(core.execute(Codec.command(6,[int(request.seed),int(request.generator)]))),"rotation fixture"):return
	var ops:RefCounted=ClassDB.instantiate("NativeGenerationEarthworks")
	var packets:Array=ops.compile(tunnels,[])
	report.commands=packets.size()
	report.command_hash=Survey.digest(var_to_bytes(packets)).hex_encode()
	var start:=Time.get_ticks_usec()
	var result:Dictionary=core.bake_generated_earthworks(packets)
	report.bake_us=Time.get_ticks_usec()-start
	if not tree.check(result.ok and result.completed==packets.size(),"stacked tunnel excavation"):return
	revision=core.execute(Codec.command(0)).decode_u32(12)
	for rotation in 4:
		probe(layout.id,asset,origins[rotation],rotation,true)
	measure_contacts(asset,origins,layout)
	for collection:Node3D in models.values():collection.free()
	models.clear()
	tree.check(report.unsupported==0,"stacked tunnel clearance across all four rotations")


# Repeated identical transforms. Count all support queries on the same baked
# field, including rejected positions. Error examples and console output are
# deliberately outside the measured operation.
func measure_contacts(asset:Resource,origins:Array[Vector3i],layout:Dictionary)->void:
	var meter:RefCounted=ClassDB.instantiate("NativeResourceUsage")
	if not tree.check(meter!=null and meter.has_method("thread_work"),"thread cost counter"):return
	var placer:RefCounted=ClassDB.instantiate("NativePrefabPlacement")
	report.contact_samples=[]
	report.contact_batches=32
	var total:=0
	var expected_failures:=0
	for row:Dictionary in report.probes:
		if row.kind=="objects":
			total+=row.count*2
			expected_failures+=row.bad
	report.contact_queries=total
	# A fresh process can have a different scheduler or clock history.
	# Also alternate the one changed pose in this exact terrain revision.
	# The original asset is a local copy. No published object is touched.
	var control:Resource=Layouts.prefab(layout)
	var objects:Array=control.model_attachments
	var matched:=0
	for model:Dictionary in objects:
		if model.model!=preload("res://addons/exploration/coal_resource.gd").KEY:continue
		if model.transform.origin!=Vector3(5,0,57.5):continue
		matched+=1
		model.transform.origin=Vector3(4,0,59)
	if not tree.check(matched<=1 and control.configure_model_attachments(objects),"reference mine pose"):return
	var order:="AAABABAB".repeat(4) if matched else "A".repeat(9)
	report.contact_order=order
	var first_bad:=-1
	# Warm up once before either measured control.
	for sample in range(-1,order.length()):
		var old:=sample<0 or order[sample]=="A"
		var tested:Resource=control if old else asset
		var baseline:=OS.get_static_memory_usage()
		var begin:PackedInt64Array=meter.thread_work()
		var started:=Time.get_ticks_usec()
		var examined:=0
		var failures:=0
		for repetition in report.contact_batches:
			for rotation in 4:
				var origin:=origins[rotation]
				var probes:Dictionary=placer.ground_model_samples(tested,origin,rotation,models)
				if not probes.ok:
					tree.check(false,"ground samples in contact timing")
					return
				for depth in [0,mini(8,maxi(0,origin.y-4))]:
					var data:=scan(probes.support,depth)
					examined+=data.size()
					for value:float in data:
						if not is_finite(value) or value>=0:failures+=1
		var elapsed:=Time.get_ticks_usec()-started
		var end:PackedInt64Array=meter.thread_work()
		var delta:=OS.get_static_memory_usage()-baseline
		if sample<0:first_bad=failures
		if not tree.check(examined==total*report.contact_batches and failures==(first_bad if old else expected_failures*report.contact_batches),
				"complete support timing workload"):return
		if sample>=0:report.contact_samples.append([elapsed,end[0]-begin[0],end[1]-begin[1],delta])
	report.control_unsupported=first_bad/report.contact_batches
	if matched and int(request.seed)==1703 and int(request.generator)==35:
		tree.check(report.control_unsupported==20 and report.unsupported==0,"regression on original unsupported mine prop")
	report.contact_peak=OS.get_static_memory_peak_usage()
