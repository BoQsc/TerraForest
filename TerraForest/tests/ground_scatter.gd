# SPDX-License-Identifier: 0BSD
extends SceneTree
var checks:=0
var failures:=0
func check(ok: bool,label: String) -> void:
	checks+=1
	if not ok: failures+=1
	print(("PASS " if ok else "FAIL ")+label)
func _initialize() -> void: call_deferred("run")
func run() -> void:
	GDExtensionManager.load_extension("res://addons/vegetation_runtime/vegetation_runtime.gdextension")
	var scatter=ClassDB.instantiate("NativeGroundCover")
	var wanted: Array=scatter.wanted(Vector2i(30,30))
	check(wanted.size()==81 and wanted[0]==Vector2i(30,30),"bounded nearest-first residency")
	var previous: int=-1
	var ordered:=true
	for cell in wanted:
		var distance: int=(cell-Vector2i(30,30)).length_squared()
		ordered=ordered and distance>=previous
		previous=distance
	check(ordered,"residency distance order")
	check(scatter.wanted(Vector2i(-999999,0)).is_empty(),"far outside world rejects safely")
	check(scatter.wanted(Vector2i.ZERO).size()==25,"world edge clips residency")
	var eye:=Vector3(976,3,976)
	var ordinary:Dictionary=scatter.wanted_view(eye,Vector3.FORWARD,75.0,16.0/9.0)
	check(ordinary.cells==wanted and ordinary.range==124.0,"ordinary camera preserves exact original owners")
	var zoom:Dictionary=scatter.wanted_view(eye,Vector3.FORWARD,35.0,16.0/9.0)
	check(zoom.cells.size()<=81 and zoom.range>180.0 and zoom.range<=248.0,"zoom extends visible range with fixed owner bound")
	var keeps_near:=true
	for z in range(29,32):
		for x in range(29,32):keeps_near=keeps_near and zoom.cells.has(Vector2i(x,z))
	check(keeps_near,"zoom retains nearby owners including behind player")
	var opposite:Dictionary=scatter.wanted_view(eye,Vector3.BACK,35.0,16.0/9.0)
	check(zoom.cells!=opposite.cells and zoom.cells.has(Vector2i(30,24)) and not opposite.cells.has(Vector2i(30,24)),"zoom selects distant owners in viewing direction")
	check(scatter.wanted_view(Vector3(NAN,0,0),Vector3.FORWARD,35,1.7).cells.is_empty(),"invalid view rejects safely")
	check(scatter.wanted_view(eye,Vector3.UP,35,1.7).cells==wanted,"vertical view safely retains local cover")
	var cone_complete:=true
	for angle in range(0,360,45):
		var direction:=Vector3(sin(deg_to_rad(angle)),0,cos(deg_to_rad(angle)))
		for fov in [20.0,35.0,55.0]:
			var view:Dictionary=scatter.wanted_view(eye,direction,fov,16.0/9.0)
			var half:float=atan(tan(deg_to_rad(fov)*0.5)*16.0/9.0)
			for side in [-0.99,0.0,0.99]:
				var ray:Vector3=direction.rotated(Vector3.UP,half*side)
				for distance in range(1,int(view.range),8):
					var point:Vector3=eye+ray*distance
					cone_complete=cone_complete and view.cells.has(Vector2i(floori(point.x/32),floori(point.z/32)))
	check(cone_complete,"zoom center and frustum edges have no owner gaps throughout reported range")
	var valid:=true
	var total:=0
	# Every owner uses its own ID interval, so uniqueness is checked without a huge set.
	for z in range(63):
		for x in range(63):
			var cell:=Vector2i(x,z)
			var data: Dictionary=scatter.candidates(cell,1703)
			valid=valid and data.ids.size()<=64 and data.ids.size()==data.points.size()
			var last: int=(z*63+x)*64
			for i in range(data.ids.size()):
				var point: Vector3=data.points[i]
				valid=valid and data.ids[i]>last and data.ids[i]<=(z*63+x+1)*64
				valid=valid and point.x>=2 and point.z>=2 and point.x<1998 and point.z<1998
				valid=valid and floori(point.x/32)==x and floori(point.z/32)==z
				last=data.ids[i]
				total+=1
	check(valid and total>200000,"all world candidates have unique owner identities and bounded positions")
	var data: Dictionary=scatter.candidates(Vector2i(30,30),1703)
	check(data==scatter.candidates(Vector2i(30,30),1703),"regeneration is deterministic")
	var other: Dictionary=scatter.candidates(Vector2i(30,30),1704)
	check(data.ids==other.ids and data.points!=other.points,"seed changes distribution within stable owner namespace")
	check(scatter.candidates(Vector2i(-1,0),1703).ids.is_empty() and scatter.candidates(Vector2i.ZERO,-1).ids.is_empty(),"invalid owner or seed rejected")
	var normals:=PackedVector3Array()
	normals.resize(data.ids.size());normals.fill(Vector3.UP)
	var placed: Dictionary=scatter.place(data.ids,data.points,normals)
	check(placed.ok and placed.ids==data.ids,"valid support preserves individual identities")
	normals[0]=Vector3.ZERO;normals[1]=Vector3(1,0.1,0)*100;normals[2]=Vector3(NAN,0,0)
	var rejected: Dictionary=scatter.place(data.ids,data.points,normals)
	check(rejected.ok and rejected.ids.size()==61 and not rejected.ids.has(data.ids[0]) and not rejected.ids.has(data.ids[1]) and not rejected.ids.has(data.ids[2]),"missing nonfinite and steep support rejected regardless of normal magnitude")
	var duplicate: PackedInt64Array=data.ids.duplicate();duplicate[1]=duplicate[0]
	check(not scatter.place(duplicate,data.points,normals).ok,"duplicate placement identities reject entire batch")
	var ids_back: PackedInt64Array=data.ids.duplicate()
	var samples_back: PackedVector3Array=data.points.duplicate()
	ids_back.reverse()
	samples_back.reverse()
	var slopes:=PackedVector3Array()
	slopes.resize(ids_back.size())
	slopes.fill(Vector3.UP)
	var backwards:Dictionary=scatter.place(ids_back,samples_back,slopes)
	var poses_back:Array=placed.transforms.duplicate()
	poses_back.reverse()
	check(backwards.ok and backwards.ids==ids_back and backwards.transforms==poses_back,
		"validation keeps source order and exact transforms")
	slopes.fill(Vector3.DOWN)
	var bare:Dictionary=scatter.place(ids_back,samples_back,slopes)
	check(bare.ok and bare.ids.is_empty() and bare.transforms.is_empty()
		and bare.transforms.get_typed_builtin()==TYPE_TRANSFORM3D, "unsupported layer has typed empty outputs")
	ids_back[-1]=ids_back[0]
	check(not scatter.place(ids_back,samples_back,slopes).ok,
		"invalid final ID rejects the entire unsupported layer")
	check(scatter.place(PackedInt64Array(),PackedVector3Array(),PackedVector3Array()).ok,
		"a zero-candidate reply is valid")
	var across:=PackedInt64Array([1,65,129,63*63*1024])
	var some:=PackedVector3Array([Vector3.UP,Vector3.UP,Vector3.UP,Vector3.UP])
	var joined:Dictionary=scatter.place(across,some,some)
	check(joined.ok and joined.ids==across,"different layers can share a slot")
	across[3]=65
	check(not scatter.place(across,some,some).ok,"exact duplicate in mixed layers")
	across[3]=63*63*1024+1
	check(not scatter.place(across,some,some).ok,"late out-of-range ID in mixed layers")
	var state=ClassDB.instantiate("NativeHarvestState")
	check(state.mark(data.ids[5]),"individual procedural removal recorded")
	var fresh=ClassDB.instantiate("NativeHarvestState")
	check(fresh.restore_storage_snapshot(state.capture_storage_snapshot()),"removal snapshot restores into new native state")
	var packed: Array=scatter.pack(placed.ids,placed.transforms,fresh.mask(placed.ids))
	var count:=0
	var correct:=packed.size()==9
	for species in packed:
		count+=species.ids.size()
		correct=correct and not species.ids.has(data.ids[5]) and species.transforms.size()==species.ids.size()*12
		for i in range(species.ids.size()):
			var index: int=placed.ids.find(species.ids[i])
			var t: Transform3D=placed.transforms[index]
			# Independent reference for Godot's row-major MultiMesh buffer.
			var expected: Array=[t.basis.x.x,t.basis.y.x,t.basis.z.x,t.origin.x,t.basis.x.y,t.basis.y.y,t.basis.z.y,t.origin.y,t.basis.x.z,t.basis.y.z,t.basis.z.z,t.origin.z]
			for j in range(12): correct=correct and is_equal_approx(species.transforms[i*12+j],expected[j])
	check(correct and count==63,"packing keeps neighbours and exact transforms while excluding only removed identity")
	check(scatter.pack(duplicate,placed.transforms,fresh.mask(placed.ids)).is_empty(),"duplicate packed identities rejected")
	var poses: Array[Transform3D]=placed.transforms.duplicate()
	poses[0]=Transform3D(Basis(Vector3.ZERO,Vector3.ZERO,Vector3.ZERO),Vector3.ZERO)
	check(scatter.pack(placed.ids,poses,fresh.mask(placed.ids)).is_empty(),"singular transform rejected before renderer mutation")
	check(scatter.pack(placed.ids,placed.transforms,PackedByteArray()).is_empty(),"mismatched exclusion mask rejected")
	var dense_ids:Dictionary={}
	var dense_state=ClassDB.instantiate("NativeGroundCoverState")
	check(dense_state.bind_world(1703,1),"dense cover retains legacy persistence profile")
	var extra_id:=0
	var detail_counts:Array[int]=[0,0,0,0,0,0,0,0,0]
	for layer in 16:
		var batch:Dictionary=scatter.candidates(Vector2i(30,30),1703,layer)
		check(batch.ids.size()==64,"density layer keeps 64-query bound")
		for id in batch.ids:
			check(not dense_ids.has(id),"layer identity unique")
			dense_ids[id]=true
		if layer>0:
			extra_id=batch.ids[0]
			var up:=PackedVector3Array();up.resize(batch.ids.size());up.fill(Vector3.UP)
			var support:Dictionary=scatter.place(batch.ids,batch.points,up)
			var empty:=PackedByteArray();empty.resize(support.ids.size())
			var mix:Array=scatter.pack(support.ids,support.transforms,empty)
			check(mix==scatter.pack(support.ids,support.transforms,empty),"detail species distribution remains deterministic")
			for species in 9:detail_counts[species]+=mix[species].ids.size()
	check(detail_counts[1]>0 and detail_counts[2]>800 and detail_counts[6]>0 and detail_counts[3]+detail_counts[4]+detail_counts[5]<15,"detail layers mix understory while grass dominates and flowers remain rare")
	check(dense_ids.size()==1024 and dense_state.mark(extra_id),"1024 unique natural clumps with editable added grass")
	var dense_restore=ClassDB.instantiate("NativeGroundCoverState")
	check(dense_restore.restore_storage_snapshot(dense_state.capture_storage_snapshot()) and dense_restore.contains(extra_id),"added grass removal survives reload")
	check(scatter.candidates(Vector2i(30,30),1703,16).ids.is_empty(),"out of range density layer rejects")
	# Compare the whole stable scatter with singleton results in reverse input
	# order. Compare bytes to cover signed zero and the complete row layout.
	var reverse_ids:PackedInt64Array=placed.ids.duplicate()
	var reverse_poses:Array[Transform3D]=placed.transforms.duplicate()
	reverse_ids.reverse()
	reverse_poses.reverse()
	var mask:=PackedByteArray()
	mask.resize(reverse_ids.size())
	var single:=[]
	for species in 9:single.append([PackedInt64Array(),PackedFloat32Array()])
	for i in reverse_ids.size():
		mask[i]=int(i%5==1)
		if mask[i]:continue
		var one:Array[Transform3D]=[reverse_poses[i]]
		var result:Array=scatter.pack(PackedInt64Array([reverse_ids[i]]),one,PackedByteArray([0]))
		for species in 9:
			single[species][0].append_array(result[species].ids)
			single[species][1].append_array(result[species].transforms)
	var reverse_packed:Array=scatter.pack(reverse_ids,reverse_poses,mask)
	var equal:=reverse_packed.size()==9
	for species in reverse_packed.size():
		equal=equal and single[species][0]==reverse_packed[species].ids and single[species][1].to_byte_array()==reverse_packed[species].transforms.to_byte_array()
	check(equal,"sparse masks preserve per-species identity order and transform bytes")
	mask.fill(1)
	var empty_rows:Array=scatter.pack(reverse_ids,reverse_poses,mask)
	check(empty_rows.size()==9 and empty_rows.all(func(r):return r.ids.is_empty() and r.transforms.is_empty()),"empty species keep both typed buffers")
	reverse_ids[reverse_ids.size()-1]=reverse_ids[0]
	check(scatter.pack(reverse_ids,reverse_poses,mask).is_empty(),"masked duplicate still invalidates the batch")
	var report:={"checks":checks,"failures":failures,"world_candidates":total}
	DirAccess.make_dir_recursive_absolute("res://reports")
	var file:=FileAccess.open("res://reports/ground_scatter.json",FileAccess.WRITE)
	file.store_string(JSON.stringify(report));file.close()
	print("GROUND_SCATTER ",JSON.stringify(report))
	quit(1 if failures else 0)
