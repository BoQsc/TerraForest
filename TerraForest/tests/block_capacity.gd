# SPDX-License-Identifier: 0BSD
extends SceneTree
## Only the isolated lab invokes this script. No user:// writes or game startup.
const PREFABS := ["cottage_a2","church_c1","house_c1","school_s2","shop_b1","shop_b2","town_hall_t1","trader_t1","warehouse_w1"]
const HIGH := [199,200,201,202,203,204,254]
var folder := ""
var checks := 0
var failures: Array[String] = []
var report := {"scenes":{}, "runs":{}}
var camera: Camera3D
var trial := false
var graphics := false
var blocks: Node3D
var empty: PackedByteArray

func _initialize() -> void:
	root.set_flag(Window.FLAG_NO_FOCUS,true)
	run.call_deferred()

func verify(ok: bool, message: String) -> bool:
	checks += 1
	if not ok:
		failures.append(message)
		print("FAIL ",message)
	return ok

func digest(bytes: PackedByteArray) -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(bytes)
	return ctx.finish().hex_encode()

func memory() -> Dictionary:
	return {"static":OS.get_static_memory_usage(),"peak":OS.get_static_memory_peak_usage(),
		"objects":Performance.get_monitor(Performance.OBJECT_COUNT),
		"resources":Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT),
		"tex":Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED),
		"buffers":Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED)}

func make_world() -> void:
	blocks = ClassDB.instantiate("NativeBlockWorld")
	root.add_child(blocks)
	blocks.set_process(false)
	blocks.set_collision_radius(100)
	blocks.set_focus(Vector3(0,4,0))
	verify(blocks.set_texture_set("terraforest"),"existing base set")
	empty = blocks.capture_snapshot()

func stage() -> void:
	var scene := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("30383c")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("e4edff")
	env.ambient_light_energy = 0.62
	env.ssao_enabled = true
	env.ssao_radius = 0.52
	env.ssao_intensity = 2.0
	scene.environment = env
	root.add_child(scene)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-35,32,0)
	light.light_energy = 1.65
	light.light_color = Color("ffefda")
	light.shadow_enabled = true
	root.add_child(light)
	camera = Camera3D.new()
	root.add_child(camera)
	camera.current = true
	camera.position = Vector3(10,6.4,19.5)
	camera.fov = 39
	camera.look_at(Vector3(0,4.35,1))
	root.msaa_3d = Viewport.MSAA_4X
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)

func measure(label: String, shot: bool) -> Dictionary:
	var rid := root.get_viewport_rid()
	for i in 36:
		await RenderingServer.frame_post_draw
	var row := {"cpu":[],"gpu":[],"interval":[],"before":memory()}
	var last := Time.get_ticks_usec()
	for i in 64:
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		row.interval.append(now-last)
		last = now
		row.cpu.append(snappedf(RenderingServer.viewport_get_measured_render_time_cpu(rid),0.001))
		row.gpu.append(snappedf(RenderingServer.viewport_get_measured_render_time_gpu(rid),0.001))
	row.draws = Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	row.primitives = Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
	row.after = memory()
	var frame := root.get_texture().get_image()
	row.pixels = digest(frame.get_data())
	if shot:
		for q in [0.96,0.92,0.86,0.8,0.7,0.56,0.4]:
			var bytes := frame.save_jpg_to_buffer(q)
			if not bytes.is_empty() and bytes.size()<=384*1024:
				FileAccess.open(folder.path_join(label+".jpg"),FileAccess.WRITE).store_buffer(bytes)
				row.jpeg = digest(bytes)
				break
		verify(row.has("jpeg"),"bounded capture")
	return row

func mesh_hash(with_ids: bool) -> String:
	var parts := []
	for child in blocks.get_children():
		if child is MeshInstance3D and child.mesh!=null:
			var a: Array = child.mesh.surface_get_arrays(0)
			var payload := [child.position,a[Mesh.ARRAY_VERTEX],a[Mesh.ARRAY_NORMAL],a[Mesh.ARRAY_TEX_UV],a[Mesh.ARRAY_INDEX]]
			if with_ids:
				payload.append(a[Mesh.ARRAY_TEX_UV2])
			parts.append(digest(var_to_bytes(payload)))
	parts.sort()
	return digest(var_to_bytes(parts))

func indexed_surface() -> Dictionary:
	var parts := []
	var vertices := 0
	var used := 0
	for child in blocks.get_children():
		if child is MeshInstance3D and child.mesh!=null:
			var a: Array=child.mesh.surface_get_arrays(0)
			var payload: Array=[child.position]
			var seen:={}
			for index in a[Mesh.ARRAY_INDEX]:
				payload.append(a[Mesh.ARRAY_VERTEX][index])
				payload.append(a[Mesh.ARRAY_NORMAL][index])
				payload.append(a[Mesh.ARRAY_TEX_UV][index])
				seen[index]=true
			parts.append(digest(var_to_bytes(payload)))
			vertices+=a[Mesh.ARRAY_VERTEX].size()
			used+=seen.size()
	parts.sort()
	return {"faces":digest(var_to_bytes(parts)),"vertices":vertices,"referenced":used,"lod":blocks.geometry_lod_stats()}

func material() -> ShaderMaterial:
	for child in blocks.get_children():
		if child is MeshInstance3D:
			return child.mesh.surface_get_material(0)
	return null

func catalogue() -> void:
	for key in PREFABS:
		var file: Resource = load("res://addons/structures/prefabs/expansion_"+key+"_e2.tres")
		var cells: PackedInt32Array = file.get_records()
		verify(blocks.restore_snapshot(empty) and blocks.set_cells(cells),"catalogue "+key)
		blocks.flush_bakes()
		var saved: PackedByteArray = blocks.capture_snapshot()
		var mesh := mesh_hash(true)
		var count: Dictionary = blocks.stats()
		verify(count.cells==file.get_cell_count() and count.dirty_chunks==0 and count.collision_chunks>0,"complete "+key)
		verify(blocks.restore_snapshot(saved) and blocks.capture_snapshot()==saved,"legacy reload "+key)
		blocks.flush_bakes()
		verify(mesh_hash(true)==mesh,"restored geometry "+key)
		report.scenes[key]={"snapshot":digest(saved),"mesh":mesh,"cells":count.cells,"chunks":count.chunks,
			"triangles":count.triangles,"collisions":count.collision_chunks,"bytes":count.cell_bytes}
	blocks.restore_snapshot(empty)
	blocks.flush_bakes()

func cottage(finish: int) -> PackedInt32Array:
	var file: Resource = load("res://addons/structures/prefabs/expansion_cottage_a2_e2.tres")
	var cells: PackedInt32Array = file.get_records()
	for i in range(3,cells.size(),4):
		var part: Dictionary = blocks.decode_block(cells[i])
		if part.appearance==0:
			cells[i]=blocks.encode_block(part.shape,part.rotation,part.material,finish)
	return cells

func benchmark(label: String, finish: int, shot: bool) -> void:
	var cells := cottage(finish)
	var r := {"place":[],"bake":[],"save":[],"load":[],"before":memory()}
	var ok := true
	for i in 17:
		var a := Time.get_ticks_usec()
		ok = blocks.set_cells(cells) and ok
		var b := Time.get_ticks_usec()
		blocks.flush_bakes()
		var c := Time.get_ticks_usec()
		var snap: PackedByteArray = blocks.capture_snapshot()
		var d := Time.get_ticks_usec()
		ok = blocks.restore_snapshot(snap) and ok
		var e := Time.get_ticks_usec()
		r.place.append(b-a)
		r.bake.append(c-b)
		r.save.append(d-c)
		r.load.append(e-d)
		blocks.flush_bakes()
		if i<16:
			ok = blocks.restore_snapshot(empty) and ok
			blocks.flush_bakes()
		else:
			r.snapshot=digest(snap)
			r.version=snap.decode_u32(4)
			r.snapshot_bytes=snap.size()
			ok = snap==blocks.capture_snapshot() and ok
	r.stats = blocks.stats()
	r.geometry = mesh_hash(false)
	r.mesh = mesh_hash(true)
	r.full = indexed_surface()
	r.after = memory()
	if graphics:
		r.render=await measure(label,shot)
	verify(ok and r.stats.cells==cells.size()/4 and r.stats.dirty_chunks==0 and r.stats.worker_jobs==0,label+" complete")
	report.runs[label]=r
	blocks.restore_snapshot(empty)
	blocks.flush_bakes()

func same(a: String,b: String,legacy: bool) -> void:
	var x: Dictionary=report.runs[a]
	var y: Dictionary=report.runs[b]
	verify(x.full.faces==y.full.faces,"same indexed vertices, normals and UVs "+b)
	verify(x.full.lod.index_bytes==y.full.lod.index_bytes and x.full.lod.lowest_triangles==y.full.lod.lowest_triangles,"same LOD workload "+b)
	verify(x.geometry==y.geometry and x.stats.collision_chunks==y.stats.collision_chunks,"same geometry "+b)
	if legacy:
		verify(x.snapshot==y.snapshot and x.mesh==y.mesh,"same storage and mesh "+b)
	if graphics:
		verify(x.render.pixels==y.render.pixels and x.render.draws==y.render.draws and x.render.primitives==y.render.primitives,"matching pixels and work "+b)

func codec() -> void:
	var valid := 0
	var old := PackedInt32Array()
	for word in 65536:
		var d: Dictionary=blocks.decode_block(word)
		if d.is_empty():
			continue
		valid+=1
		old.append_array(PackedInt32Array([word,d.shape,d.rotation,d.material,d.appearance,d.format]))
	verify(valid==45056,"all legacy words")
	report.codec=digest(old.to_byte_array())
	if not trial:
		return
	var count := 0
	var good := true
	for shape in [1,8,9,36,37,38,512]:
		for rotation in (4 if shape<=8 else 24):
			for m in 4:
				for f in range(-1,255):
					var word: int=blocks.encode_block(shape,rotation,m,f)
					var d: Dictionary=blocks.decode_block(word)
					good=good and word>0 and d.shape==shape and d.rotation==rotation and d.material==m and d.appearance==f
					count+=1
	report.combinations=count
	verify(good and count==131072,"all appearance slots through both ID boundaries")
	verify(blocks.encode_block(39,0,0,199)==-1 and blocks.preview_mesh(39,0)==null and blocks.encode_block(513,0,0)==-1 and blocks.encode_block(1,0,0,255)==-1 and blocks.encode_block(512,24,0,199)==-1,"reject unregistered and out-of-range values")
	for word in [0x1000000,0x1000000|(24<<9)|511,0x2000000,0x100000001,-1]:
		verify(blocks.decode_block(word).is_empty(),"malformed or aliased "+str(word))

func check_extended() -> void:
	var p := PackedInt32Array()
	for i in 7:
		var shape: int=[1,8,19,36,37,38,512][i]
		p.append_array(PackedInt32Array([14+i,0,0,blocks.encode_block(shape,3,i%4,HIGH[i])]))
	var prefab: Resource=ClassDB.instantiate("NativeBlockPrefab")
	verify(prefab.configure(p) and prefab.get_material_counts()==PackedInt64Array([2,2,2,1]),"mixed prefab costs")
	verify(blocks.place_prefab(prefab,Vector3i.ZERO,1),"rotated extended prefab")
	var ok:=true
	for i in 7:
		var expected: Dictionary=blocks.decode_block(p[i*4+3])
		ok=ok and blocks.get_cell(Vector3i(0,0,14+i))==blocks.encode_block(expected.shape,0,i%4,HIGH[i])
	verify(ok,"rotated words preserve IDs")
	blocks.restore_snapshot(empty)
	verify(blocks.set_cells(p),"cross-chunk extended placement")
	blocks.flush_bakes()
	var saved: PackedByteArray=blocks.capture_snapshot()
	verify(saved.decode_u32(4)==5 and blocks.restore_snapshot(saved) and blocks.capture_snapshot()==saved,"v5 mixed snapshot")
	var bad:=saved.slice(0,-32)
	bad.encode_u32(4,4)
	bad.append_array(digest(bad).hex_decode())
	verify(not blocks.restore_snapshot(bad) and blocks.capture_snapshot()==saved,"refuse mislabeled payload atomically")
	var packet: PackedByteArray=blocks.capture_region(Vector3i.ZERO)
	verify(blocks.validate_region_snapshot(packet) and blocks.unload_region(packet) and blocks.restore_region(packet,PackedByteArray()) and blocks.capture_snapshot()==saved,"extended region round trip")
	var state: Dictionary=blocks.cell_patch_state()
	var patch: PackedByteArray=blocks.capture_cell_patch(Vector3i(14,0,0),Vector3i(7,1,1),state.revision,state.epoch)
	verify(patch.decode_u32(4)==2 and blocks.validate_cell_patch(patch),"extended edit packet")
	blocks.configure_history(1048576,32)
	verify(blocks.set_cells(PackedInt32Array([20,0,0,0])) and blocks.undo() and blocks.capture_snapshot()==saved and blocks.redo(),"wide undo and redo")
	state=blocks.cell_patch_state()
	verify(blocks.restore_cell_patch(patch,state.revision,state.epoch).ok and blocks.capture_snapshot()==saved,"wide edit restoration")
	var combat: RefCounted=ClassDB.instantiate("NativeCombatState")
	verify(combat.support_probes(p,Vector3i.ZERO).size()==7 and combat.set_blast_jobs([{"records":p,"center":Vector3.ZERO,"offset":0}]) and combat.validate_snapshot(combat.capture_storage_snapshot()),"player blast and support records")
	verify(blocks.erase_cells(p,blocks.survey_revision_id()) and blocks.capture_snapshot()==empty,"destructive removal")
	blocks.configure_history(0,0)
	blocks.restore_snapshot(empty)
	blocks.flush_bakes()
	var all_hulls:=true
	for shape in [37,38,512]:
		var shapes_ok:=true
		for rot in 24:
			var word: int=blocks.encode_block(shape,rot,2,199)
			var mesh: Mesh=blocks.preview_mesh(shape,rot)
			var a: Array=mesh.surface_get_arrays(0)
			var positions: PackedVector3Array=a[Mesh.ARRAY_VERTEX]
			var indices: PackedInt32Array=a[Mesh.ARRAY_INDEX]
			var probes:=PackedVector3Array()
			for i in range(0,indices.size(),3):
				var u:=positions[indices[i]]
				var v:=positions[indices[i+1]]
				var w:=positions[indices[i+2]]
				var center:=(u+v+w)/3.0
				var n:=(w-u).cross(v-u).normalized()
				probes.append(center-n*.0001)
				probes.append(center+n*.0001)
			shapes_ok=shapes_ok and blocks.set_cells(PackedInt32Array([0,0,0,word]))
			var flags: PackedByteArray=blocks.sample_solid(probes)
			for i in flags.size():
				shapes_ok=shapes_ok and flags[i]==1-i%2
			shapes_ok=shapes_ok and not flags.is_empty() and flags.size()==probes.size()
		all_hulls=all_hulls and shapes_ok
	verify(all_hulls,"72 native mesh and hull orientations")
	var lintel: int=blocks.encode_block(512,0,2,199)
	verify(blocks.set_cells(PackedInt32Array([0,0,0,lintel])) and blocks.raycast_cells(Vector3(.5,2,.25),Vector3(.5,-1,.25)).get("word",0)==lintel,"extended ray picking")
	blocks.restore_snapshot(empty)
	var legacy: int=blocks.encode_block(1,0,2,4)
	blocks.set_cells(PackedInt32Array([0,0,0,legacy]))
	var original: PackedByteArray=blocks.capture_snapshot()
	state=blocks.cell_patch_state()
	var small: PackedByteArray=blocks.capture_cell_patch(Vector3i.ZERO,Vector3i.ONE,state.revision,state.epoch)
	verify(small.decode_u32(4)==1 and blocks.validate_cell_patch(small),"compact patch for legacy blocks")
	var wide: int=blocks.encode_block(1,0,2,254)
	blocks.set_cells(PackedInt32Array([1,0,0,wide]))
	verify(blocks.stats().extension_bytes==8192,"one extra plane on demand")
	blocks.set_cells(PackedInt32Array([1,0,0,0]))
	verify(blocks.stats().extension_bytes==0 and blocks.capture_snapshot()==original,"return to legacy bytes after last extended edit")
	var dense:=PackedInt32Array()
	for i in 4096:
		dense.append_array(PackedInt32Array([i%16,(i/16)%16,i/256,wide if i%2 else legacy]))
	verify(blocks.set_cells(dense),"dense mixed cells")
	var dense_save: PackedByteArray=blocks.capture_snapshot()
	verify(dense_save.size()<=16450 and blocks.restore_snapshot(dense_save) and blocks.capture_snapshot()==dense_save,"bounded raw fallback for pathological runs")
	blocks.restore_snapshot(empty)
	blocks.flush_bakes()

func active_pack() -> void:
	var data: Resource=load("res://addons/structures/textures/town_and_yard/surfaces.res")
	var images: Array[Image]=[]
	images.assign(data.get_meta("images"))
	var metals:=PackedInt32Array([0,0,0,1,0,0,1])
	verify(not blocks.bind_capacity_surfaces(PackedInt32Array([199,199,201,202,203,204,254]),images,metals),"duplicate ID rejected")
	report.before_pack=memory()
	var t:=Time.get_ticks_usec()
	verify(blocks.bind_capacity_surfaces(PackedInt32Array(HIGH),images,metals),"seven approved sparse bindings")
	report.bind_us=Time.get_ticks_usec()-t
	if graphics:
		for i in 10:
			await RenderingServer.frame_post_draw
	report.after_pack=memory()
	verify(blocks.stats().capacity_layers==7,"only seven active layers")
	await benchmark("remapped",199,true)
	same("reference","remapped",false)
	verify(report.runs.remapped.version==5 and report.runs.reference.version==4,"version selection")
	check_extended()
	verify(report.has("combinations"),"capacity codec ran")

func sample_profiles() -> void:
	# A temporary masonry bay exercises the three trial profiles together.
	# Opening trim uses the existing limestone. No prefab is edited.
	var cells:=PackedInt32Array()
	for x in range(-3,3):
		for y in range(5):
			var front:=x in [-3,2] or y in [0,4]
			var finish:=199 if front else 200
			cells.append_array(PackedInt32Array([x,y,-1 if front else -2,blocks.encode_block(1,0,2,finish)]))
		for z in 3:
			cells.append_array(PackedInt32Array([x,-1,z,blocks.encode_block(1,0,2,201)]))
		cells.append_array(PackedInt32Array([x,4,0,blocks.encode_block(512,0,2,2)]))
		if x in [-3,2]:
			for y in 4:
				cells.append_array(PackedInt32Array([x,y,0,blocks.encode_block(38,0,2,2)]))
		else:
			cells.append_array(PackedInt32Array([x,1,-1,blocks.encode_block(37,0,2,2)]))
			cells.append_array(PackedInt32Array([x,3,-1,blocks.encode_block(512,0,2,2)]))
	verify(blocks.set_cells(cells),"assemble three new profiles")
	var saved: PackedByteArray=blocks.capture_snapshot()
	verify(blocks.restore_snapshot(saved) and saved==blocks.capture_snapshot(),"restore three-profile assembly")
	blocks.flush_bakes()
	camera.position=Vector3(5.2,5.65,11.0)
	camera.fov=34
	camera.look_at(Vector3(0,2,0))
	report.profiles=await measure("profiles",true)

func stress() -> void:
	# Diagnostic layer tags, not artwork. One distinct RGB value per stable ID.
	var ids:=PackedInt32Array()
	var images: Array[Image]=[]
	var metals:=PackedInt32Array()
	var cells:=PackedInt32Array()
	var hashes:={}
	for j in 200:
		var id:=254-j
		ids.append(id)
		metals.append(j%2)
		var img:=Image.create(512,512,false,Image.FORMAT_RGB8)
		img.fill(Color8(j,(j*37)%256,255-j))
		img.generate_mipmaps()
		images.append(img)
		hashes[id]=digest(img.get_data())
		cells.append_array(PackedInt32Array([j%20,j/20,0,blocks.encode_block(1,0,j%4,id)]))
	report.before_stress=memory()
	var begin:=Time.get_ticks_usec()
	var bound:bool=blocks.bind_capacity_surfaces(ids,images,metals)
	report.stress_bind_us=Time.get_ticks_usec()-begin
	if not verify(bound,"200 simultaneous 512px layers"):
		return
	images.clear()
	verify(blocks.set_cells(cells),"200 unique cells")
	blocks.flush_bakes()
	var saved: PackedByteArray=blocks.capture_snapshot()
	verify(blocks.restore_snapshot(saved) and blocks.capture_snapshot()==saved,"200 layer storage")
	blocks.flush_bakes()
	camera.position=Vector3(10,5,20)
	camera.look_at(Vector3(10,5,0))
	report.stress=await measure("stress",false)
	var array: Texture2DArray=material().get_shader_parameter("capacity_tiles")
	var valid:=array.get_layers()==200
	var codes:={}
	for child in blocks.get_children():
		if child is MeshInstance3D:
			for uv: Vector2 in child.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2]:
				codes[int(uv.x)]=true
	for j in 200:
		var code:=64+32*(j/16)+j%16+1024*(j%2)
		valid=valid and codes.has(code) and digest(array.get_layer_data(j).get_data())==hashes[ids[j]]
	verify(valid and codes.size()==200,"all 200 GPU layers, distinct materials and mip chains")
	report.stress_stats=blocks.stats()

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--check-evidence-dir="):
			folder=arg.get_slice("=",1)
	graphics=args.has("--isolated-render")
	if folder.is_empty() or not args.has("--temporary") or not ProjectSettings.globalize_path("res://").replace("\\","/").contains("/.build/block_capacity/fixtures/"):
		quit(2)
		return
	var uid: String=get_script().resource_path+".uid"
	if not FileAccess.file_exists(uid):
		FileAccess.open(uid,FileAccess.WRITE).store_line(ResourceUID.id_to_text(ResourceUID.create_id()))
	verify(not root.use_occlusion_culling,"occlusion off")
	make_world()
	trial=blocks.has_method("bind_capacity_surfaces")
	report.trial=trial
	if graphics:
		stage()
	await benchmark("a",0,false)
	await benchmark("b",0,false)
	same("a","b",true)
	await benchmark("reference",8,not trial)
	catalogue()
	codec()
	if trial:
		await active_pack()
		if graphics:
			await sample_profiles()
			blocks.free()
			for i in 12:
				await RenderingServer.frame_post_draw
			make_world()
			for i in 20:
				await RenderingServer.frame_post_draw
			await stress()
			verify(report.has("stress_stats"),"GPU validation ran")
	blocks.free()
	report.checks=checks
	report.failures=failures
	FileAccess.open(folder.path_join("results.json"),FileAccess.WRITE).store_string(JSON.stringify(report))
	if failures.is_empty() and report.scenes.size()==9 and (not trial or report.has("combinations") and report.runs.has("remapped")):
		print("CAPACITY PASS checks=",checks," trial=",trial)
		quit()
	else:
		quit(1)
