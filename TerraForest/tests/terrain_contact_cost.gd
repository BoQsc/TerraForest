# SPDX-License-Identifier: 0BSD
# Compare the real district plans on identical undeveloped terrain. No saves,
# scene publication, movement or presentation participate in these timings.
extends SceneTree

const Codec=preload("res://addons/volumetric_terrain/mesh_codec.gd")
const Lots=preload("res://addons/structures/terrain_lot_planner.gd")
const Works=preload("res://addons/world_runtime/generation_earthworks.gd")
const Civic=preload("res://addons/structures/civic_catalog.gd")
const City=preload("res://addons/structures/city_catalog.gd")
const ORDER:=[0,0,0,1,1,0,0,1,1,0,0,1]
var meter:RefCounted
var failures:=0
var comparisons:=0

func _initialize()->void:
	run.call_deferred()

func fail(reason:String)->void:
	failures+=1
	print("COST_FAIL ",reason)

func core_for(seed_value:int,generator:int)->RefCounted:
	var field:RefCounted=ClassDB.instantiate("TerrainCore")
	if not Codec.reply_ok(field.execute(Codec.command(6,[seed_value,generator]))):fail("initialization")
	return field

func expansion(center:Vector3)->Array:
	var lots:=Civic.recipe(center)
	for i in lots.size():lots[i].asset=load("res://addons/structures/prefabs/expansion_"+Civic.IDS[i]+"_e2.tres")
	return lots

func district(seed_value:int,kind:String)->Dictionary:
	var core:=core_for(seed_value,25)
	var hint:Vector3=preload("res://addons/volumetric_terrain/generated_layout.gd").describe(seed_value,16).sites[3].position
	match kind:
		"civic":return Lots.locate(core,hint,[],Rect2(),Civic.recipe,Civic.streets,Vector2(180,224))
		"expansion":return Lots.locate(core,hint,[],Rect2(),expansion,Civic.streets,Vector2(180,224))
		"city":return Lots.locate(core,hint,[],Rect2(),City.recipe,City.streets,Vector2(180,224))
	return Lots.locate(core,hint)

# Compare the actual terrain samples by page ID. Page order, revision and
# checksum can differ even when density and material storage are identical.
func pages_for(core:RefCounted)->Dictionary:
	var dump:PackedByteArray=core.execute(Codec.command(4,[3])).slice(12)
	var stride:=4+4096*3
	if dump.size()<32 or dump.decode_u32(16)!=0 or dump.size()<32+dump.decode_u32(12)*stride:return {}
	var pages:={}
	for i in dump.decode_u32(12):
		var at:=32+i*stride
		pages[dump.decode_u32(at)]=dump.slice(at+4,at+stride)
	if pages.size()!=dump.decode_u32(12):return {}
	return pages

func stamp()->PackedInt64Array:
	var sample:PackedInt64Array=meter.thread_work()
	sample.append(Time.get_ticks_usec())
	return sample

func measure_rows(seed_value:int,plan:Dictionary,label:String,mode:int)->Dictionary:
	var field:=core_for(seed_value,25)
	var before:=OS.get_static_memory_usage()
	var start:=stamp()
	var works:=Lots.earthworks(plan,mode!=0)
	if not works.get("ok",false):fail(label+" invalid district");return {}
	var packets:=Works.packets(works.segments)
	if packets.is_empty() or packets.size()!=works.segments.size():fail(label+" missing packet");return {}
	var planned:=stamp()
	var live:=OS.get_static_memory_usage()-before
	if not field.bake_generated_earthworks(packets).get("ok",false):fail(label+" bake failed");return {}
	var done:=stamp()
	var bytes:=0
	for p:PackedByteArray in packets:bytes+=p.size()
	var count:=[packets.size(),bytes,0]
	var pages:=pages_for(field)
	if pages.is_empty():fail(label+" empty bake");return {}
	return {"count":count,"pages":pages,"bounds":works.bounds,
		"row":[mode,planned[0]-start[0],done[0]-planned[0],0,done[0]-start[0],done[2]-start[2],done[1]-start[1],live]}

func compare_district(seed_value:int,kind:String)->void:
	var label:=kind+"_"+str(seed_value)
	var plan:=district(seed_value,kind)
	if not plan.get("ok",false):fail(label+" planning failed");return
	var calls:=[[],[]]
	var rows:=[]
	var reference:={}
	var bounds:=AABB()
	for mode:int in [0,1]+ORDER:
		var sample:=measure_rows(seed_value,plan,label,mode)
		if sample.is_empty():return
		var count:Array=sample.count
		var pages:Dictionary=sample.pages
		if reference.is_empty():
			reference=pages
			bounds=sample.bounds
		elif bounds!=sample.bounds or reference!=pages:
			fail(label+" changed site bounds, density or material")
			return
		if calls[mode].is_empty():
			calls[mode]=count
			continue
		if calls[mode]!=count:fail(label+" changed workload");return
		rows.append(sample.row)
	if rows.size()!=ORDER.size() or calls[1][0]>=calls[0][0] or calls[1][1]>=calls[0][1]:
		fail(label+" no packet reduction")
		return
	print("COST_RECORD ",JSON.stringify({"label":label,"calls":calls,"pages":[reference.size(),reference.size(),0,0],"rows":rows}))
	comparisons+=1

# Expand each compact rectangle into its original row keys, independently
# of the native merger. Reject duplicates, wider seams and missing cells.
func coverage(runs:Array)->Dictionary:
	var rows:={}
	for run:Dictionary in runs:
		var a:Vector3=run.start
		var b:Vector3=run.finish
		var w:float=run.half_width
		var first:=a.z-w+.125
		var end:=a.z+w-.125
		if not run.rectangular or not run.cut_only or run.phase!="surface_clearance" or run.clearance!=4 or run.shoulder!=0:return {}
		if a.y!=b.y or a.z!=b.z or first!=floor(first) or end!=floor(end) or w<.5 or w>16 or a.x<w+5 or b.x>1995-w:return {}
		for z in range(int(first),int(end)):
			var key:=Vector3(a.x,z,b.x)
			if rows.has(key):return {}
			rows[key]=a.y
	return rows

func check_geometry()->void:
	var encoder:Node=ClassDB.instantiate("NativeBlockWorld")
	var block:int=encoder.encode_block(8,0,1,3)
	encoder.free()
	var prefab:Resource=ClassDB.instantiate("NativeBlockPrefab")
	var cells:=PackedInt32Array()
	for z in 65:
		for x in 6:
			if z==9 or (z==17 and x==2):continue
			cells.append_array(PackedInt32Array([x,-2 if z==20 else -1,z,block]))
	if not prefab.configure(cells):fail("split rows fixture");return
	for turn in 4:
		for origin in [Vector3i(100,48,100),Vector3i(7,48,7),Vector3i(1987,48,1928)]:
			var rows:Dictionary=prefab.terrain_surface_clearance(origin,turn,4095)
			var compact:Dictionary=prefab.terrain_surface_clearance(origin,turn,4095,true)
			if rows.ok!=compact.ok:fail("changed rejection at world edge");return
			if not rows.ok:continue
			var reference:=coverage(rows.segments)
			if reference.is_empty() or coverage(compact.segments)!=reference:fail("changed footprint, height or gap");return
			if origin.x==100 and turn==0 and rows.segments.size()<=compact.segments.size():fail("unmerged flat surface");return
	print("DISTRICT_ROWS geometry=ok")

func run()->void:
	check_geometry()
	if not failures and not "--rows-only" in OS.get_cmdline_user_args():
		meter=ClassDB.instantiate("NativeResourceUsage")
		print("COST_SCHEMA calls=commands,bytes,extra_probes pages=A,B,changed,different_bytes rows=variant,plan_cycles,bake_cycles,extra_check_cycles,total_cycles,wall_us,thread_us_coarse,plan_live_bytes")
		for seed_value:int in [42,1703]:
			for kind:String in ["neighborhood","civic","city","expansion"]:
				compare_district(seed_value,kind)
		if comparisons!=8:fail("incomplete district comparison")
	print("CONTACT_COST comparisons=",comparisons," changed=0 engine_peak_bytes=",OS.get_static_memory_peak_usage()," failures=",failures)
	quit(1 if failures else 0)
