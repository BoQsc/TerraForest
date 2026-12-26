# SPDX-License-Identifier: 0BSD
extends SceneTree
const Surfaces = preload("res://addons/tf_runtime/engine/model_surfaces.gd")
var failures:=0
func check(ok:bool,label:String)->void:
	if not ok:failures+=1
	print("CHECK ","PASS " if ok else "FAIL ",label)
func _initialize()->void:run.call_deferred()
func settle()->void:
	for frame in 12:await RenderingServer.frame_post_draw
func read_rows(batch:Node)->Dictionary:
	var result:Dictionary={}
	for page in batch.get_children():
		if not page is MultiMeshInstance3D or not page.visible:continue
		# Full-buffer readback does not prime the engine's per-instance cache.
		var data:PackedFloat32Array=page.multimesh.buffer
		for index in page.multimesh.instance_count:
			var row:=data.slice(index*16,(index+1)*16)
			result[roundi(row[3]+page.position.x)]=row
	return result
func page_modes(batch:Node)->Array:
	var result:Array=[]
	for page in batch.get_children():
		if page is MultiMeshInstance3D and page.visible:
			result.append(page.multimesh.mesh.get_instance_id())
	return result

func moving_cover(camera:Camera3D,full:ArrayMesh,near:ArrayMesh,far:ArrayMesh)->void:
	# Force a fresh read of every node on the control batch. Compare the
	# actual selected mesh per page through movement, zoom and invalidation.
	var batches:Array=[ClassDB.instantiate("NativeStaticBatch"),ClassDB.instantiate("NativeStaticBatch")]
	var ids:=PackedInt64Array()
	var poses:Array[Transform3D]=[]
	for x in range(-8,8):
		for z in range(-8,8):
			ids.append(ids.size()+1)
			poses.append(Transform3D(Basis.IDENTITY,Vector3(x*16+8,1,z*16+8)))
	full.set_meta("surface_lod_begin",.024)
	full.set_meta("surface_lod_error",.046)
	for batch in batches:
		root.add_child(batch)
		check(batch.configure_appearance_fade() and batch.configure_asset("cover/fixture",full) and batch.configure_render_streaming(true,256,256,65536,64,65536) and batch.configure_render_partitions(2,.05),"partitioned cover")
		var bound: bool = Surfaces.configure_batch(batch, full) if batch == batches[0] else batch.configure_surface_lod(near,far,.046)
		check(bound and batch.set_shadow_distance(48),"overlapping tiers with shadows")
		batch.set_render_focus(Vector3.ZERO)
		check(batch.upsert_transforms(ids,poses),"populate partitioned cover")
	await settle()
	var moving=batches[0]
	var control=batches[1]
	var matched:=true
	var changed:=0
	var elapsed:=[0,0]
	var counts:Dictionary={}
	var last:=page_modes(moving)
	check(last.size()==256,"all 256 cover pages resident")
	for frame in 120:
		camera.position=Vector3(-60+frame,2,5)
		camera.fov=(44.0 if frame>=60 else 75.0)+.12*exp(-float(frame%12)*.4)
		for batch in batches:
			if frame==30:batch.position=Vector3(10,0,2)
			if frame==42:batch.scale=Vector3(1.25,1,1.1)
			if frame==70:batch.set_shadow_distance(8)
			if frame==85:batch.set_casts_shadows(false)
			if frame==96:
				check(batch.upsert_transforms(PackedInt64Array([1]),[Transform3D(Basis.IDENTITY,Vector3(-118,2,-118))]),"refresh resident bounds")
		control.set_casts_shadows(frame<85)
		for index in 2:
			var start:=Time.get_ticks_usec()
			batches[index].update_surface_lod()
			elapsed[index]+=Time.get_ticks_usec()-start
		var current:=page_modes(moving)
		matched=matched and current==page_modes(control) and current.size()==256
		if current!=last:changed+=1
		last=current
		for key in current:counts[key]=true
	check(matched and changed>30 and counts.size()==3,"all page meshes match the fresh scene through movement, zoom, transforms, shadows and edits")
	print("COVER_PAGE_US ",JSON.stringify(elapsed)," changes=",changed," modes=",counts.size())
	for batch in batches:batch.free()

func run()->void:
	if DisplayServer.get_name()=="headless":push_error("Rendered buffer verification required");quit(1);return
	var camera:=Camera3D.new();root.add_child(camera);camera.current=true;camera.position=Vector3(2,2,5)
	var prototype:=BoxMesh.new();var arrays:=prototype.get_mesh_arrays()
	var full := ArrayMesh.new()
	var opaque := Surfaces.Layer.new(arrays, {}, StandardMaterial3D.new())
	var proxy := Surfaces.Layer.new(QuadMesh.new().get_mesh_arrays(), {}, StandardMaterial3D.new())
	Surfaces.publish(full, opaque, proxy, .03)
	Surfaces.shadows(full, arrays, {})
	var near: ArrayMesh = full.get_meta("surface_lod_near")
	var far: ArrayMesh = full.get_meta("surface_lod_far")
	check(full.custom_aabb == prototype.get_aabb() and near.custom_aabb == full.custom_aabb and far.custom_aabb == full.custom_aabb, "page bounds come from the opaque model")
	check(near.surface_get_material(0) == opaque.material and far.surface_get_material(0) == proxy.material and full.surface_get_material(1) == proxy.material, "both single tiers share the corresponding live material")
	check(near.shadow_mesh.get_surface_count() == 1 and full.shadow_mesh.get_surface_count() == 2 and far.shadow_mesh == null, "only the authored caster survives the overlap")
	var batch=ClassDB.instantiate("NativeStaticBatch");root.add_child(batch)
	check(batch.configure_asset("cache/fixture",full) and batch.configure_appearance_fade() and batch.configure_render_streaming(true,96,8,4096,2,1024),"bounded native fade batch")
	full.remove_meta("surface_lod_far")
	check(not Surfaces.configure_batch(batch, full), "missing impostor cannot replace a model")
	full.set_meta("surface_lod_far", far)
	far.custom_aabb = full.custom_aabb.grow(1)
	check(not Surfaces.configure_batch(batch, full), "a different culling envelope cannot be streamed")
	far.custom_aabb = full.custom_aabb
	full.set_meta("surface_lod_begin", .04)
	check(not Surfaces.configure_batch(batch, full), "a reversed overlap is rejected")
	full.remove_meta("surface_lod_begin")
	check(Surfaces.configure_batch(batch, full), "native surface LOD enabled before allocation")
	batch.set_casts_shadows(false);batch.set_render_focus(Vector3(2,0,0))
	var poses:Array[Transform3D]=[Transform3D(Basis.IDENTITY,Vector3(1,0,0)),Transform3D(Basis.IDENTITY,Vector3(2,0,0))]
	check(batch.upsert_transforms(PackedInt64Array([1,2]),poses),"initial authoritative transforms")
	await settle();var first:=read_rows(batch);var saved:PackedByteArray=batch.capture_snapshot()
	check(first.size()==2 and first[1][0]==1.0 and first[1][5]==1.0 and first[1][10]==1.0 and first[1][3]==1.0 and first[2][3]==2.0 and first[1][13]==1.0,"cache initialization is overwritten by exact pose and appearance data")
	var modes:Dictionary={}
	for distance in [5.0,200.0,5.0,200.0,5.0]:
		camera.position=Vector3(2,2,distance);batch.update_surface_lod();await settle()
		for page in batch.get_children():
			if page is MultiMeshInstance3D and page.visible:modes[page.multimesh.mesh.get_instance_id()]=true
		check(read_rows(batch)==first and batch.capture_snapshot()==saved,"mesh switch preserves GPU bytes and authoritative snapshot")
	check(modes.size()>=2,"camera actually exercises multiple surface meshes")
	check(batch.upsert_transforms(PackedInt64Array([3]),[Transform3D(Basis.IDENTITY,Vector3(3,0,0))]),"grow native page")
	await settle();var grown:=read_rows(batch)
	check(grown.size()==3 and grown[1]==first[1] and grown[2]==first[2] and grown[3][3]==3.0,"reallocation preserves old buffers and initializes new identity")
	check(batch.remove_instances(PackedInt64Array([3])),"shrink native page")
	await settle();check(read_rows(batch)==first and batch.capture_snapshot()==saved,"count reduction preserves remaining bytes")
	batch.set_render_focus(Vector3(1000,0,1000));await settle()
	batch.set_render_focus(Vector3(2,0,0));await settle()
	check(read_rows(batch)==first and batch.capture_snapshot()==saved,"pool reuse restores exact transforms and stable appearance births")
	batch.free()
	await moving_cover(camera,full,near,far)
	for path in ["res://tests/static_lod_cache.gd","res://tests/walking_performance.gd"]:
		if not FileAccess.file_exists(path+".uid"):FileAccess.open(path+".uid",FileAccess.WRITE).store_string(ResourceUID.id_to_text(ResourceUID.create_id())+"\n")
	print("STATIC_LOD_CACHE failures=",failures);quit(0 if failures==0 else 1)
