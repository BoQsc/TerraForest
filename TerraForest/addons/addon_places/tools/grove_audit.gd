# SPDX-License-Identifier: 0BSD
extends RefCounted
## Private inspection only. Compare the same live biome and shoreline with
## and without its saved grove table, without changing the resident scatterer.
static func measure(scatter:RefCounted,seed_value:int,density:float,region:bool,biome:int)->Dictionary:
	var started:=Time.get_ticks_usec()
	var rows:=[]
	for y in 32:
		for x in 32:rows.append(scatter.candidates(Vector2i(x,y),seed_value,density,region,biome))
	return {"us":Time.get_ticks_usec()-started,"rows":rows}

static func inspect(game:Node)->Dictionary:
	var source:RefCounted=game.ecosystem._scatter()
	var saved:PackedByteArray=source.capture_storage_snapshot()
	var count:=saved.decode_u32(4)
	var wild:RefCounted=ClassDB.instantiate("NativeVegetationScatter")
	var options:Dictionary=game.world_recipe.store.decode(game.world_recipe.store.capture_snapshot())
	if not wild.restore_storage_snapshot(saved) or not wild.configure_groves(PackedVector3Array()):return {}
	if not wild.configure_biome_field(options.get("biome_field",PackedByteArray())):return {}
	var seed_value:int=game.terrain.backend.world_seed
	var density:float=game.ecosystem.density
	var region:bool=game.terrain.backend.world_generator>=14
	var biome:int=game.ecosystem.biome_profile
	var samples:=[]
	var baseline:Array
	var planted:Array
	for scatter in [wild,wild,source]:
		var reading:=measure(scatter,seed_value,density,region,biome)
		samples.append(reading.us)
		if samples.size()==1:baseline=reading.rows
		elif samples.size()==2:
			if baseline!=reading.rows:return {}
		else:planted=reading.rows
	var roots:=0
	var additions:=[]
	for i in baseline.size():
		var a:Dictionary=baseline[i]
		var b:Dictionary=planted[i]
		roots+=a.ids.size()
		for j in a.ids.size():
			var k:int=b.ids.find(a.ids[j])
			if k<0 or a.points[j]!=b.points[k] or a.rotations[j]!=b.rotations[k] or a.scales[j]!=b.scales[k]:return {}
		for j in b.ids.size():
			if a.ids.has(b.ids[j]):continue
			var p:Vector3=b.points[j]
			var inside:=false
			for c in count:
				var pos:=8+c*12
				var diff:=Vector2(p.x-saved.decode_u32(pos),p.z-saved.decode_u32(pos+8))
				if diff.length()<saved.decode_u32(pos+4):inside=true
			if not inside:return {}
			additions.append(b.ids[j])
	return {"cells":baseline.size(),"draws":36*baseline.size(),"wild":roots,"added":additions,
			"us":samples,"snapshot_bytes":saved.size(),"groves":count}
