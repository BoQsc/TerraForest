# SPDX-License-Identifier: 0BSD
extends SceneTree
func _initialize() -> void: call_deferred("run")
func run() -> void:
	GDExtensionManager.load_extension("res://addons/vegetation_runtime/vegetation_runtime.gdextension")
	var native=ClassDB.instantiate("NativeVegetationScatter")
	var reference: Array=JSON.parse_string(FileAccess.get_file_as_string("res://tests/scatter_reference.json"))
	var failures:=0
	failures+=publication_checks(native)
	var ecosystem=load("res://addons/world_ecosystem/world_ecosystem.gd").new()
	for row: Dictionary in reference:
		ecosystem.seed=int(row.seed);ecosystem.density=row.density
		var integrated: Dictionary=ecosystem._candidates(Vector2i(int(row.x),int(row.z)))
		var actual: Dictionary=native.candidates(Vector2i(int(row.x),int(row.z)),int(row.seed),row.density)
		for field in ["points","ids","rotations","scales"]:
			if integrated[field].to_byte_array().hex_encode()!=row[field]: failures+=1;print("FAIL integrated bytes ",field)
			if actual[field].to_byte_array().hex_encode()!=row[field]:
				failures+=1;print("FAIL legacy bytes ",row.seed," ",row.x," ",row.z," ",row.density," ",field)
	for cell in [Vector2i(-1,0),Vector2i(32,0),Vector2i(0,-1),Vector2i(0,32)]:
		if not native.candidates(cell,1703,1.0).ids.is_empty(): failures+=1
	for density in [-1.0,2.0,NAN,INF]:
		if not native.candidates(Vector2i(12,20),1703,density).ids.is_empty(): failures+=1
	ecosystem.seed=1703;ecosystem.density=0.82
	var begin:=Time.get_ticks_usec()
	for sample in range(1000): ecosystem._candidates(Vector2i(12,20))
	var facade_us:=(Time.get_ticks_usec()-begin)/1000.0
	begin=Time.get_ticks_usec()
	for sample in range(1000): native.candidates(Vector2i(12,20),1703,0.82)
	var native_us:=(Time.get_ticks_usec()-begin)/1000.0
	ecosystem.free()
	print("NATIVE_SCATTER ",JSON.stringify({"legacy_cases":reference.size(),"byte_checks":reference.size()*8,"invalid_cases":8,"failures":failures,"facade_mean_us":facade_us,"native_mean_us":native_us}))
	quit(1 if failures else 0)

func publication_checks(native:RefCounted)->int:
	var failures:=0
	var cover:RefCounted=ClassDB.instantiate("NativeGroundCover")
	failures+=packed_cover_checks(cover)
	var prototype:=AABB(Vector3(-1,-.2,-2),Vector3(2,8,4))
	for count in [0,1,9,64]:
		var poses:Array[Transform3D]=[];var ids:=PackedInt64Array();var roots:Array[Transform3D]=[];var probes:Array[Transform3D]=[]
		var bounds:=AABB();var masks:Array=[];var road:=PackedByteArray()
		for kind in 4:masks.append(PackedByteArray())
		for index in count:
			var pose:=Transform3D(Basis.from_euler(Vector3(.1,index*.13,.2)).scaled(Vector3(1,1.5,2)),Vector3(index*3-90,index*.7,70-index*4))
			poses.append(pose);ids.append(index+1)
			bounds=pose*prototype if index==0 else bounds.merge(pose*prototype)
			var root_pose:=pose;root_pose.origin.y+=.2;roots.append(root_pose)
			probes.append(Transform3D(Basis.IDENTITY,pose.origin))
			for side in 8:probes.append(Transform3D(Basis.IDENTITY,pose.origin+Vector3(cos(side*TAU/8),0,sin(side*TAU/8))*4.0))
			for kind in 4:masks[kind].append(1 if index%(kind+3)==kind else 0)
			for side in 9:road.append(1 if (index+side)%17==0 else 0)
		var before:=poses.duplicate();var prepared:Dictionary=native.prepare_publication(poses,prototype)
		if prepared.bounds!=bounds or prepared.surface_roots!=roots or cover.boulder_road_probes(poses)!=probes or before!=poses:
			failures+=1;print("FAIL native publication probes count=",count," bounds=",prepared.bounds==bounds," roots=",prepared.surface_roots==roots," road=",cover.boulder_road_probes(poses)==probes," input=",before==poses)
			for index in count:
				if prepared.surface_roots[index]!=roots[index]:print("ROOT_DIFFERENCE ",index," ",var_to_bytes(prepared.surface_roots[index]).hex_encode()," ",var_to_bytes(roots[index]).hex_encode());break
		for disabled in 16:
			var selected:Array=[]
			for kind in 4:selected.append(PackedByteArray() if disabled&(1<<kind) else masks[kind])
			var expected_ids:=PackedInt64Array();var expected_poses:Array[Transform3D]=[]
			for index in count:
				var excluded:=false
				for mask:PackedByteArray in selected:excluded=excluded or (not mask.is_empty() and mask[index]!=0)
				if not excluded:expected_ids.append(ids[index]);expected_poses.append(poses[index])
			var actual:Dictionary=native.filter_publication(ids,poses,selected)
			if actual.ids!=expected_ids or actual.transforms!=expected_poses:failures+=1;print("FAIL native publication mask combination ",disabled)
			var combined_mask:=PackedByteArray()
			for index in count:combined_mask.append(0 if expected_ids.has(ids[index]) else 1)
			var removed:PackedByteArray=selected[0].duplicate()
			if removed.is_empty():removed.resize(count)
			var original:=removed.duplicate()
			if cover.pack_masked(ids,poses,removed,selected[1],selected[2],selected[3],PackedVector3Array())!=cover.pack(ids,poses,combined_mask) or original!=removed:
				failures+=1;print("FAIL combined ground masks ",disabled)
		var combined:PackedByteArray=masks[0].duplicate();var original_mask:PackedByteArray=masks[0].duplicate()
		for index in count:
			if masks[1][index] or masks[2][index]:combined[index]=1
			for side in 9:
				if road[index*9+side]:combined[index]=1
		if cover.boulder_exclusion_mask(masks[0],masks[1],masks[2],road)!=combined or masks[0]!=original_mask:failures+=1;print("FAIL boulder publication mask")
	if not native.filter_publication(PackedInt64Array([1]),[],[PackedByteArray(),PackedByteArray(),PackedByteArray(),PackedByteArray()]).is_empty():failures+=1
	if not native.filter_publication(PackedInt64Array(),[],[PackedByteArray([1]),PackedByteArray(),PackedByteArray(),PackedByteArray()]).is_empty():failures+=1
	if not cover.boulder_exclusion_mask(PackedByteArray([0]),PackedByteArray(),PackedByteArray(),PackedByteArray([0])).is_empty():failures+=1
	print("NATIVE_PUBLICATION cases=75 failures=",failures)
	return failures

func reference_filter(row:Dictionary,mask:PackedByteArray)->Dictionary:
	var ids:PackedInt64Array=row.ids.duplicate()
	var values:PackedFloat32Array=row.transforms
	for i in range(mask.size()-1,-1,-1):
		if mask[i]:
			ids.remove_at(i)
			values=values.slice(0,i*12)+values.slice((i+1)*12)
	return {"ids":ids,"transforms":values}

func packed_cover_checks(cover:RefCounted)->int:
	var failures:=0
	var ids:=PackedInt64Array()
	var values:=PackedFloat32Array()
	var large:=PackedByteArray()
	var roads:=PackedByteArray()
	var mask:=PackedByteArray()
	for i in 256:
		ids.append(4294967296+i)
		var scale:=6.0 if i%3==0 else 5.99
		values.append_array(PackedFloat32Array([scale,0,-0.0,i,0,1,0,i+1,0,0,1,-i]))
		large.append(int(i%3==0))
		mask.append(int(i%6==0))
		if i%3==0:
			for probe in 9:roads.append(int(i%6==0 and probe==(i/6)%9))
	var row:={"ids":ids,"transforms":values}
	var before:=var_to_bytes(row)
	var expected:=reference_filter(row,mask)
	if var_to_bytes(cover.filter_packed(row,roads,true))!=var_to_bytes(expected):failures+=1
	if var_to_bytes(cover.boulder_rows(row,false))!=var_to_bytes(reference_filter(row,large)):failures+=1
	for i in large.size():large[i]=1-large[i]
	if var_to_bytes(cover.boulder_rows(row,true))!=var_to_bytes(reference_filter(row,large)):failures+=1
	for pattern in [0,1,2,3,4,5]:
		for i in mask.size():
			mask[i]=int([false,true,i==0,i==255,i%2==0,i>=56][pattern])
		if var_to_bytes(cover.filter_packed(row,mask,false))!=var_to_bytes(reference_filter(row,mask)):failures+=1
	if not cover.filter_packed(row,mask.slice(1),false).is_empty():failures+=1
	if not cover.filter_packed(row,roads.slice(1),true).is_empty():failures+=1
	if not cover.filter_packed({"ids":ids,"transforms":values.slice(1)},mask,false).is_empty():failures+=1
	if not cover.pack_masked(PackedInt64Array(),[],PackedByteArray(),PackedByteArray([1]),PackedByteArray(),PackedByteArray(),PackedVector3Array()).is_empty():failures+=1
	if var_to_bytes(row)!=before:failures+=1
	if failures:
		print("FAIL packed cover filter checks=",failures)
		return failures
	for i in mask.size():mask[i]=int(i%3==0)
	var start:=Time.get_ticks_usec()
	for repeat in 128:reference_filter(row,mask)
	var previous_us:=Time.get_ticks_usec()-start
	start=Time.get_ticks_usec()
	for repeat in 128:cover.filter_packed(row,mask,false)
	print("COVER_FILTER rows=256 repeats=128 old_us=",previous_us," native_us=",Time.get_ticks_usec()-start," failures=",failures)
	return failures
