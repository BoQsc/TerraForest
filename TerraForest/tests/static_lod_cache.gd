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

func geometry_stream() -> void:
	const Geometry = preload("res://addons/tf_runtime/engine/model_geometry.gd")
	const Impostors = preload("res://addons/tf_runtime/engine/triangle_impostors.gd")
	var geometry := Geometry.new()
	var proxies := Impostors.new(true)
	var levels := {}
	var base := PackedInt32Array()
	for i in 2:
		var a := Vector3.RIGHT * i
		var b := a + Vector3.RIGHT
		var c := a + Vector3.UP
		geometry.triangle(a, b, c, Color.WHITE, Vector2.ZERO, Vector2.RIGHT, Vector2.UP)
		var indices := geometry.finish_level()
		if i == 0:
			base = indices
		check(indices == PackedInt32Array([3*i, 3*i+1, 3*i+2]), "a level owns only its new triangles")
		proxies.add(a, b, c, Vector3.BACK, Color.WHITE, Vector3.ONE * i, Vector2.ONE)
		levels[0.04 if i == 0 else 0.10] = proxies.finish_level()
	var authored := geometry.channels(base)
	check(authored[Mesh.ARRAY_VERTEX][1] == Vector3.UP and authored[Mesh.ARRAY_TANGENT].size() == 24,
			"winding and tangent channels survive both levels")
	var arrays := proxies.channels()
	var plain := Surfaces.impostor_layer(arrays, levels, null, false, Impostors.FLAGS)
	var blend := Surfaces.impostor_layer(arrays, levels, null, true, Impostors.FLAGS)
	check(plain.arrays[Mesh.ARRAY_INDEX].count(0) == 9 and blend.arrays[Mesh.ARRAY_INDEX].size() == 15
			and blend.lods[0.04] == levels[0.04] + levels[0.10] and levels[0.04].size() == 6
			and arrays[Mesh.ARRAY_INDEX] == null, "overlap keeps authored indices and the non-blended variant intact")
	check(arrays[Mesh.ARRAY_CUSTOM0][19] == 1.0 and arrays[Mesh.ARRAY_TEX_UV2].size() == 8,
			"the second level keeps its payload and source coordinates")
	var fit := Impostors.Fit.new()
	fit.include(Vector3.ZERO, Vector3.UP, Vector3.UP)
	check(fit.points().is_empty(), "a degenerate group cannot replace the original geometry")
	fit.include(Vector3.ZERO, Vector3.UP, Vector3.RIGHT)
	var triangle := fit.points()
	check((triangle[0] + triangle[1] + triangle[2]).is_equal_approx(Vector3.UP + Vector3.RIGHT),
			"a fitted proxy preserves the source centroid")

	fit = Impostors.Fit.new()
	fit.include(Vector3.ZERO, Vector3.RIGHT * 4.0, Vector3.UP)
	for seed: Vector3 in [Vector3.ZERO, Vector3.FORWARD]:
		triangle = fit.points(seed)
		check(triangle.size() == 3 and not (triangle[1] - triangle[0]).cross(triangle[2] - triangle[0]).is_zero_approx(),
				"a planar model keeps area when a trial axis lies outside its plane")
	const Detail = preload("res://addons/world_ecosystem/filtered_detail.gd")
	var mesh := ArrayMesh.new()
	check(Detail.install_stone(mesh, {"arrays": authored, "lods": {0.03: base}}) == null
			and mesh.get_surface_count() == 0, "an incompatible shader layout leaves the model to its provider")

func replacement() -> void:
	var model := ArrayMesh.new()
	var shape := BoxMesh.new()
	var opaque := Surfaces.Layer.new(shape.get_mesh_arrays(), {}, StandardMaterial3D.new())
	var proxy := Surfaces.Layer.new(QuadMesh.new().get_mesh_arrays(), {}, StandardMaterial3D.new())
	Surfaces.publish(model, opaque, proxy, .045)
	Surfaces.shadows(model, opaque.arrays, {})
	model.set_meta("surface_lod_begin", .037)
	model.set_meta("representation_fade", true)
	shape.size = Vector3(3, 2, 10)
	opaque.arrays = shape.get_mesh_arrays()
	Surfaces.publish(model, opaque, proxy, .06)
	check(model.custom_aabb == shape.get_aabb() and model.shadow_mesh == null
			and not model.has_meta("surface_lod_begin") and not model.has_meta("representation_fade"),
			"a replacement derives fresh bounds and discards the old caster and transition")
	var bounds := shape.get_aabb().grow(.32)
	model.custom_aabb = bounds
	Surfaces.publish(model, opaque, proxy, .07)
	check(model.custom_aabb == bounds, "a caller can supply explicit replacement bounds")
	# Revising the same input resource must update every fade feature.
	const Fade = preload("res://addons/world_ecosystem/opaque_lod_fade.gd")
	const Transition = preload("res://addons/world_ecosystem/representation_fade.gd")
	var source := Shader.new()
	for revision in 2:
		var marker := "// model %d" % revision
		source.code = preload("res://addons/world_ecosystem/woodland.gdshader").code + "\n" + marker + "\n"
		var material := ShaderMaterial.new()
		material.shader = source
		var test_mesh := ArrayMesh.new()
		var levels := {.01: PackedInt32Array([0, 2, 1])}
		Surfaces.Layer.new(opaque.arrays, levels, material).append_to(test_mesh, levels)
		Fade.finish(test_mesh, opaque.arrays, levels, material, false)
		Transition.apply(test_mesh, 3)
		check(material.shader.code.contains(marker)
				and material.shader.code.contains("const bool cover_lod_transition = true;"),
				"combined fade uses the current model source")
		# A builder can finish the layout before compiling the opaque shader.
		var pending := ShaderMaterial.new()
		pending.set_shader_parameter("wind_strength", 0.125)
		var fresh := ArrayMesh.new()
		Surfaces.Layer.new(opaque.arrays, levels, pending).append_to(fresh, levels)
		Fade.finish(fresh, opaque.arrays, levels, pending, false)
		Transition.apply(fresh, 3, true, false, source)
		check(pending.shader == material.shader and pending.get_shader_parameter("wind_strength") == 0.125,
				"late binding preserves parameters and shares only the current final program")
		var fallback := ShaderMaterial.new()
		var single := ArrayMesh.new()
		Surfaces.Layer.new(opaque.arrays, {}, fallback).append_to(single, {})
		Transition.apply(single, 3, false, false, source)
		check(fallback.shader == source, "a model without transitions keeps its original shader")

func independent_views() -> void:
	const Woodland = preload("res://addons/world_ecosystem/woodland_mesh.gd")
	var views: Array[SubViewport] = []
	var batches: Array[Node] = []
	var models: Array[ArrayMesh] = []
	var poses: Array[Transform3D] = [Transform3D.IDENTITY]
	for i in 2:
		var view := SubViewport.new()
		view.size = Vector2i(960, 540)
		view.own_world_3d = true
		view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(view)
		views.append(view)
		var camera := Camera3D.new()
		view.add_child(camera)
		camera.current = true
		var model := Woodland.build(2, true, true, false, true, true, true)
		models.append(model)
		var batch: Node = ClassDB.instantiate("NativeStaticBatch")
		view.add_child(batch)
		batches.append(batch)
		check(batch.configure_appearance_fade() and batch.configure_asset("views/fixture", model)
				and batch.configure_render_streaming(true, 96, 8, 4096, 2, 1024)
				and Surfaces.configure_batch(batch, model), "each view binds a complete prepared model")
		batch.set_casts_shadows(false)
		batch.set_render_focus(Vector3.ZERO)
		check(batch.upsert_transforms(PackedInt64Array([1]), poses), "both cameras observe the same placement")
	await settle()
	var a: ShaderMaterial = models[0].surface_get_material(0)
	var b: ShaderMaterial = models[1].surface_get_material(0)
	check(a != b and a.shader == b.shader, "shared program with independent viewer parameters")
	var snapshot: PackedByteArray = batches[0].capture_snapshot()
	for step in 3:
		for i in 2:
			var near := (i + step) % 2 == 0
			var camera := views[i].get_camera_3d()
			camera.position = Vector3(0, .2, 3 if near else 250)
			models[i].surface_get_material(0).set_shader_parameter("cover_eye", camera.position)
			batches[i].update_surface_lod()
			var expected: ArrayMesh = models[i].get_meta("surface_lod_near" if near else "surface_lod_far")
			check(page_modes(batches[i]) == [expected.get_instance_id()] and batches[i].capture_snapshot() == snapshot,
					"opposite camera choices preserve the same authoritative snapshot")
		check(a.get_shader_parameter("cover_eye") != b.get_shader_parameter("cover_eye"), "one camera cannot move the other")
		await settle()
	for view in views:
		view.free()

func run()->void:
	if DisplayServer.get_name()=="headless":push_error("Rendered buffer verification required");quit(1);return
	geometry_stream()
	replacement()
	await independent_views()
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
