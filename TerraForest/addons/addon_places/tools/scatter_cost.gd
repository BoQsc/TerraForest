# SPDX-License-Identifier: 0BSD
extends RefCounted
## Time actual cover packing through layer assembly, including approach work.
## Build the expected ID/transform stream independently outside the clock.
const Survey=preload("res://addons/world_runtime/survey_cache.gd")
# Longer windows separate the costs of comparable assembly paths from
# the single millisecond samples in the first merge experiment.
const REPEATS=96
var grounds:RefCounted
var native:RefCounted
var merged:bool
var combined:bool
var gate:float
var inverse:Transform3D
var layers:Array
var empty:=PackedByteArray()
var shelter:=PackedVector3Array()

func classify(active:bool)->Array:
	var packed:=[]
	for layer in layers.size():
		var row:Dictionary=layers[layer]
		var road:PackedByteArray=row.road
		if active and layer>0 and not merged:
			road=grounds.trail_mask(inverse,row.poses,road)
		var data:Array=native.pack_masked(row.ids,row.poses,row.removed,empty,empty,road,shelter)
		if data.size()!=9:return []
		packed.append(data)
	return packed

func assemble(active:bool)->Array:
	var packed:=classify(active)
	return combine(packed,active) if not packed.is_empty() else []

func combine(packed:Array,active:bool)->Array:
	if active and combined:
		var result:Dictionary=grounds.assemble_approach(inverse,packed,gate)
		return result.get("rows",[])
	var rows:Array=packed[0]
	for layer in range(1,layers.size()):
		for species in 9:
			rows[species].ids.append_array(packed[layer][species].ids)
			rows[species].transforms.append_array(packed[layer][species].transforms)
	if active and merged and grounds.trim_approach(inverse,rows,gate).x<0:return []
	return rows

func inside(p:Vector3)->bool:
	if absf(p.x)>2.25 or absf(p.y)>3.6 or p.z<gate or p.z>49.5:return false
	var turn:=smoothstep(25,33,p.z)
	var track:=.41*sin(p.z*.68)
	var centre:=lerpf(track*smoothstep(gate+1,gate+7,p.z),.79*sin((p.z-34)*.27)+.13*sin(p.z*.91),turn)
	var width:=1.17-.22*turn+.78*(1.-smoothstep(gate+.8,gate+6.,p.z))
	return absf(p.x-centre)<width

func stream(rows:Array,clean:bool)->Dictionary:
	var bytes:=PackedByteArray()
	var excluded:=[]
	var count:=0
	for kind in rows.size():
		var ids:PackedInt64Array=rows[kind].ids
		var transforms:PackedFloat32Array=rows[kind].transforms
		if transforms.size()!=12*ids.size():return {}
		bytes.append(kind)
		for j in ids.size():
			var off:=12*j
			var p:=inverse*Vector3(transforms[off+3],transforms[off+7],transforms[off+11])
			if clean and kind>0 and inside(p):
				excluded.append(ids[j])
				continue
			bytes.append_array(ids.slice(j,j+1).to_byte_array())
			bytes.append_array(transforms.slice(off,off+12).to_byte_array())
			count+=1
	return {"hash":Survey.digest(bytes).hex_encode(),"count":count,"inside":excluded}

func isolated(packs:Array,expected:Dictionary)->Array:
	# Hand both implementations the very same preclassified layers and
	# retain one completed batch per iteration. Include the original merge.
	var tests:=[]
	for batch in REPEATS:
		var inputs:=packs.duplicate()
		inputs[0]=packs[0].duplicate(true)
		tests.append(inputs)
	var meter:RefCounted=ClassDB.instantiate("NativeResourceUsage")
	var start:=OS.get_static_memory_usage()
	var initial:PackedInt64Array=meter.thread_work()
	var stamp:=Time.get_ticks_usec()
	for i in tests.size():
		tests[i]=combine(tests[i],true)
	var spent:=Time.get_ticks_usec()-stamp
	var last:PackedInt64Array=meter.thread_work()
	var delta:=OS.get_static_memory_usage()-start
	if tests[-1].size()!=9 or stream(tests[-1],false)!=expected:return []
	return [spent,last[0]-initial[0],last[1]-initial[1],delta]

func rejection(tree:SceneTree,untrimmed:Array)->void:
	var rows:=untrimmed.duplicate(true)
	var bad:PackedFloat32Array=rows[-1].transforms
	bad.append(0.)
	rows[-1].transforms=bad
	var sample:=var_to_bytes(rows)
	if combined:
		tree.check(grounds.assemble_approach(inverse,[rows],gate).is_empty() and var_to_bytes(rows)==sample,"atomic cover rejection")
		tree.check(grounds.assemble_approach(inverse,[untrimmed],27.).is_empty(),"invalid gate")
		tree.check(grounds.assemble_approach(inverse,[],gate).is_empty(),"incomplete cover")
		tree.check(grounds.assemble_approach(inverse,[untrimmed,untrimmed],gate).is_empty(),"oversized layers")
		var result:Dictionary=grounds.assemble_approach(inverse,[untrimmed],gate)
		if not tree.check(result.has("rows"),"combined first filter"):return
		var second:Dictionary=grounds.assemble_approach(inverse,[result.rows],gate)
		tree.check(second.has("rows") and second.counts.y==0 and stream(second.rows,false)==stream(result.rows,false),
				"repeatable adjacent reservations")
		return
	tree.check(grounds.trim_approach(inverse,rows,gate).x<0 and var_to_bytes(rows)==sample,"atomic cover rejection")
	tree.check(grounds.trim_approach(inverse,untrimmed,27.).x<0,"invalid gate")
	tree.check(grounds.trim_approach(inverse,[],gate).x<0,"incomplete cover")

func run(tree:SceneTree)->void:
	grounds=ClassDB.instantiate("NativePlaceGrounds")
	native=ClassDB.instantiate("NativeGroundCover")
	var meter:RefCounted=ClassDB.instantiate("NativeResourceUsage")
	gate=float(tree.entry.site.PROFILE[7]-tree.entry.site.PROFILE[8])+27.
	combined=grounds.has_method("assemble_approach")
	merged=combined or grounds.has_method("trim_approach")
	var report:Dictionary=tree.report
	var rng:=RandomNumberGenerator.new()
	rng.seed=18091
	report.scatter=[]
	report.merged=merged
	report.combined=combined
	var base:=Transform3D(Basis(Vector3.UP,PI*.5),Vector3(1785,50,1011))
	inverse=base.affine_inverse()
	for origin in [0.,13.,31.,52.]:
		layers=[]
		for layer in 16:
			var poses:Array[Transform3D]=[]
			var ids:=PackedInt64Array()
			var road:=PackedByteArray()
			var removed:=PackedByteArray()
			for i in 64:
				var p:=Vector3(rng.randf_range(-16,16),rng.randf_range(-1.,1.),rng.randf_range(origin,origin+32.))
				if i==10:p=Vector3(0,0,origin+20)
				poses.append(base.translated_local(p))
				ids.append(layer*63*63*64+i+1)
				road.append(1 if i%7==0 else 0)
				removed.append(1 if i%11==0 else 0)
			layers.append({"ids":ids,"poses":poses,"road":road,"removed":removed})
		var untrimmed:=assemble(false)
		if not tree.check(untrimmed.size()==9,"complete pack"):return
		if merged and origin==0.:rejection(tree,untrimmed)
		var expected:=stream(untrimmed,true)
		var active:bool=origin<=49.5
		var actual:=assemble(active)
		if not tree.check(actual.size()==9,"packed cover"):return
		var comparable:=stream(actual,true)
		var actual_stream:=stream(actual,false)
		if not tree.check(comparable.hash==expected.hash and (not merged or comparable.inside.is_empty()),
				"approach order, coverage or transforms"):return
		var samples:=[]
		for repeat in 9:
			var before:=OS.get_static_memory_usage()
			var first:PackedInt64Array=meter.thread_work()
			var started:=Time.get_ticks_usec()
			for batch in REPEATS:
				actual=assemble(active)
			var spent:=Time.get_ticks_usec()-started
			var last:PackedInt64Array=meter.thread_work()
			samples.append([spent,last[0]-first[0],last[1]-first[1],OS.get_static_memory_usage()-before])
		if not tree.check(stream(actual,false)==actual_stream,"repeatable scatter"):return
		var direct:=[]
		if active and merged:
			var packs:=classify(false)
			for repeat in 9:
				var entry:=isolated(packs,actual_stream)
				if not tree.check(entry.size()==4,"complete direct sample"):return
				direct.append(entry)
		report.scatter.append({"direct":direct,"origin":origin,"missing":comparable.inside.size(),"stones":actual[0].ids.size(),
				"hash":actual_stream.hash,"expected":expected.hash,"input":stream(untrimmed,false).hash,
				"rows":actual_stream.count,"cleared":expected.inside.size(),"repeats":REPEATS,"samples":samples})
		print("PLACES SCATTER ",origin," missed ",comparable.inside.size()," of ",expected.inside.size())
		await tree.process_frame
