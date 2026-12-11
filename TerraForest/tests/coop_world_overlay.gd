# SPDX-License-Identifier: 0BSD
extends "res://tests/water_region_store.gd"
const Codec = preload("res://addons/volumetric_terrain/mesh_codec.gd")
var assertions := 0
func _initialize() -> void: call_deferred("run")
func check(ok: bool,label: String) -> void:
	assertions += 1
	if not ok: failures += 1
	print("PASS " if ok else "FAIL ",label)
func raw(core: RefCounted) -> PackedByteArray:
	var reply: PackedByteArray = core.execute(Codec.command(4,[3]))
	return reply.slice(12) if Codec.reply_ok(reply) else PackedByteArray()
func files(path: String) -> Dictionary:
	var result := {}
	for name: String in DirAccess.get_files_at(path): result[name] = FileAccess.get_file_as_bytes(path.path_join(name))
	return result
func run() -> void:
	GDExtensionManager.load_extension("res://addons/volumetric_terrain/terrain_core.gdextension")
	var directory := ProjectSettings.globalize_path("user://coop_overlay_%d" % OS.get_process_id())
	var base_path := directory+"_base"; var overlay_path := directory+"_writes"
	var original: RefCounted = ClassDB.instantiate("TerrainCore"); original.execute(Codec.command(6,[1703,19]))
	var points: Array[Vector3] = []
	for x in [808.0,1608.0]:
		var point := Vector3(x,0,x); point.y = original.execute(Codec.point_command(point)).decode_float(12)-0.6
		points.append(point)
		check(Codec.reply_ok(original.execute(Codec.brush(point,point,2.5,0,false,1))),"small native component fixture accepts distributed real terrain edits")
	var writer: RefCounted = ClassDB.instantiate("NativeTerrainRegionStore")
	check(writer.open_store(base_path,true),"owned component fixture creates a native base store")
	var base_bytes := raw(original); var reference: PackedByteArray = writer.publish_snapshot(base_bytes)
	check(reference.size() == 40,"real native base checkpoint publishes")
	var rejected: RefCounted = ClassDB.instantiate("NativeTerrainRegionStore")
	check(not rejected.open_overlay(overlay_path,writer),"overlay cannot inherit a writable source owner")
	writer.close()
	var before := files(base_path)
	var base: RefCounted = ClassDB.instantiate("NativeTerrainRegionStore")
	check(base.open_store(base_path,false),"immutable native base opens without writing it")
	check(not rejected.open_overlay(base_path,base) and not rejected.open_overlay(base_path.path_join("nested"),base),"protected source aliases and nested output directories are refused")
	var writes: RefCounted = ClassDB.instantiate("NativeTerrainRegionStore")
	check(writes.open_overlay(overlay_path,base,true),"owned native overlay opens without copying base products")
	check(writes.expand_snapshot(reference) == base_bytes and DirAccess.get_files_at(overlay_path).size() == 1,"inherited checkpoint reads exact native bytes while only the overlay lease exists")
	check(writes.publish_snapshot(base_bytes,reference) == reference and writes.stats().written_files == 0,"unchanged overlay save writes no inherited product bytes")
	var nested: RefCounted = ClassDB.instantiate("NativeTerrainRegionStore")
	check(not nested.open_overlay(directory+"_chain",writes),"recursive or mutable inheritance chains are refused")
	var core: RefCounted = ClassDB.instantiate("TerrainCore")
	check(core.mount_overlay_checkpoint(overlay_path,base,reference,16) and core.residency_stats().resident_pages == 0,"real native paged terrain mounts inherited checkpoint without expanded world copy")
	check(raw(core) == base_bytes,"native paged traversal matches the complete original field")
	var point: Vector3 = points[0]-Vector3.UP*1.5
	var command := Codec.brush(point,point,1.5,0,false,1)
	check(Codec.reply_ok(core.execute(command)) and Codec.reply_ok(original.execute(command)),"overlay and in-memory oracle accept the identical local excavation")
	var expected := raw(original); var capture: RefCounted = core.capture_storage_snapshot()
	var next: PackedByteArray = writes.publish_capture(capture,reference)
	check(next.size() == 40 and next != reference and core.commit_storage_snapshot(capture,next),"actual native dirty capture publishes and commits a changed overlay checkpoint")
	check(writes.expand_snapshot(next) == expected and writes.expand_snapshot(reference) == base_bytes,"overlay checkpoint retains both new excavation and exact distant inherited history")
	check(writes.stats().reused_regions > 0 and base.publish_snapshot(expected,reference).is_empty(),"save reuses unchanged base regions and cannot publish through the immutable base")
	check(files(base_path) == before,"real edit and save leave every original source file unchanged")
	core = null; writes.close(); base.close()
	check(base.open_store(base_path,false) and writes.open_overlay(overlay_path,base,true),"fresh native owners reopen the same base and saved overlay")
	var restored: RefCounted = ClassDB.instantiate("TerrainCore")
	check(restored.mount_overlay_checkpoint(overlay_path,base,next,16) and raw(restored) == expected,"fresh paged load restores real saved overlay without losing inherited edits")
	check(files(base_path) == before,"fresh save/reload preserves original native products")
	restored = null; writes.close(); base.close()
	compound_root(directory,reference)
	water_overlay(directory,false)
	water_overlay(directory,true)
	structure_overlay(directory,false)
	structure_overlay(directory,true)
	composed_archive(directory,reference)
	await backend_overlay(directory)
	print("COOP_OVERLAY assertions=",assertions," failures=",failures)
	quit(0 if failures == 0 else 1)

func compound_root(directory: String,terrain: PackedByteArray) -> void:
	GDExtensionManager.load_extension("res://addons/tf_runtime/tf_runtime.gdextension")
	var source_dir := directory+"_root_source"; var writes_dir := directory+"_root_writes"
	DirAccess.make_dir_recursive_absolute(source_dir); DirAccess.make_dir_recursive_absolute(writes_dir)
	var source_path := source_dir.path_join("world.trw"); var destination := writes_dir.path_join("world.trw")
	var original: RefCounted = ClassDB.instantiate("NativeWorldArchive")
	var sections := {"terrain":terrain,"unknown_addon":PackedByteArray([31,17,99]),"private_fixture":PackedByteArray([7,3])}
	var initial: PackedByteArray = original.encode(sections)
	check(original.acquire(source_path) and original.publish(source_path,initial) == OK,"native compound fixture publishes through its real save owner")
	original.release(); var before := files(source_dir)
	var base: RefCounted = ClassDB.instantiate("NativeWorldArchive")
	check(base.acquire_view(source_path),"compound overlay inherits only an already verified immutable native generation")
	var child: RefCounted = ClassDB.instantiate("NativeWorldArchive")
	check(not child.acquire_overlay(source_path,base) and not child.acquire_overlay(source_dir.path_join("nested.trw"),base),"compound output cannot alias or write inside the protected source directory")
	check(child.acquire_overlay(destination,base) and not FileAccess.file_exists(destination),"overlay mounts base in immutable shared memory without copying its root to disk")
	check(child.has_snapshot(destination) and child.read(destination) == initial and child.checkpoint_identity() == base.checkpoint_identity(),"logical snapshot presence and identity resolve to the pinned base before first save")
	check(child.decode(child.read(destination)).sections == sections,"compound overlay retains unknown and private local sections without another serializer")
	base.release()
	check(child.read(destination) == initial,"releasing original root view cannot switch a fork to a mutable live file")
	sections["unknown_addon"] = PackedByteArray([31,17,99,5]); var changed: PackedByteArray = child.encode(sections)
	check(child.publish(destination,changed) == OK and child.read(destination) == changed,"real compound save publishes changed data only to the owned output")
	check(child.read(destination+".bak").is_empty(),"first overlay publication does not fabricate a backup from the inherited base")
	check(child.publish(destination,changed) == OK and child.read(destination+".bak") == changed,"overlay backup is readable for exact checkpoint retention after repeated saves")
	check(child.read(source_path).is_empty() and child.read(destination+".unowned").is_empty(),"overlay reads remain confined to the owned root and its backup")
	check(files(source_dir) == before,"completed compound save leaves original root, lock and unknown data unchanged")
	child.release()
	check(base.acquire_view(source_path) and child.acquire_overlay(destination,base) and child.read(destination) == changed,"fresh native overlay restores its completed save with the same base lineage")
	child.release()
	var different: RefCounted = ClassDB.instantiate("NativeWorldArchive")
	var other_path := source_dir.path_join("other.trw"); sections["private_fixture"] = PackedByteArray([4])
	check(different.acquire(other_path) and different.publish(other_path,different.encode(sections)) == OK,"alternate lineage fixture publishes through the same actual native codec")
	different.release(); different.acquire_view(other_path)
	check(not child.acquire_overlay(destination,different) and FileAccess.get_file_as_bytes(destination) == changed,"mismatched base cannot adopt or overwrite an existing overlay")
	different.release()
	check(child.acquire_overlay(destination,base),"lineage refusal leaves the valid owned overlay reopenable")
	var bad := changed.duplicate(); bad[-1] ^= 1
	var file := FileAccess.open(destination,FileAccess.WRITE); file.store_buffer(bad); file.close()
	check(not child.decode(child.read(destination)).ok and child.read(destination) != initial,"bad owned save cannot be hidden by falling back to an older base")
	file = FileAccess.open(destination,FileAccess.WRITE); file.store_buffer(changed); file.close()
	check(child.decode(child.read(destination)).ok,"restoring exact owned save bytes repairs the failed read")
	child.release(); base.release()

func water_overlay(directory: String,generated: bool) -> void:
	GDExtensionManager.load_extension("res://addons/volumetric_water/volumetric_water.gdextension")
	var label := "generated" if generated else "edited"
	var source_dir := directory+"_water_"+label+"_source"; var own_dir := directory+"_water_"+label+"_writes"
	var source: RefCounted = ClassDB.instantiate("NativeWaterRegionStore")
	var original: PackedByteArray = packet(125000); var changed: PackedByteArray = packet(62500)
	check(source.open_store(source_dir),"owned "+label+" water component fixture opens")
	var reference: PackedByteArray = source.pack_generated_snapshot(original) if generated else source.publish_water_snapshot(original)
	check(not reference.is_empty() and source.expand_water_snapshot(reference) == original,"actual "+label+" water base checkpoint preserves canonical quantities")
	source.close(); var before := files(source_dir)
	var base: RefCounted = ClassDB.instantiate("NativeWaterRegionStore")
	var writes: RefCounted = ClassDB.instantiate("NativeWaterRegionStore")
	check(base.open_view(source_dir) and writes.open_overlay(own_dir,base,true),"native "+label+" overlay opens on a read-only source")
	check(writes.expand_water_snapshot(reference) == original,"native "+label+" overlay reads inherited canonical water without copying source packs")
	var same: PackedByteArray = writes.pack_generated_snapshot(original) if generated else writes.publish_water_snapshot(original)
	check(same == reference and DirAccess.get_files_at(own_dir).size() == 1,"unchanged "+label+" water publication writes no inherited product bytes")
	var next: PackedByteArray = writes.pack_generated_snapshot(changed) if generated else writes.publish_water_snapshot(changed)
	check(not next.is_empty() and next != reference and writes.expand_water_snapshot(next) == changed,"actual "+label+" water edit saves new quantities only to owned output")
	check(writes.expand_water_snapshot(reference) == original and files(source_dir) == before,"completed "+label+" water save preserves original quantities and every base file")
	writes.close(); base.close()
	check(base.open_view(source_dir) and writes.open_overlay(own_dir,base,true),"fresh "+label+" native water owners reopen the saved overlay")
	var restored: PackedByteArray = writes.expand_water_snapshot(next); var water: RefCounted = ClassDB.instantiate("NativeRegionalWater")
	check(restored == changed and water.restore_snapshot(restored) and water.statistics().water_ml == 62500,"fresh "+label+" overlay restores exact native quantities, contacts and ownership")
	check(files(source_dir) == before and base.publish_water_snapshot(changed).is_empty(),"read-only "+label+" source cannot publish or change during overlay restore")
	writes.close(); base.close()

func tree_files(directory: String,prefix: String = "") -> Dictionary:
	var result := {}
	for name: String in DirAccess.get_files_at(directory): result[prefix+name] = FileAccess.get_file_as_bytes(directory.path_join(name))
	for name: String in DirAccess.get_directories_at(directory): result.merge(tree_files(directory.path_join(name),prefix+name+"/"))
	return result

func composed_archive(directory: String,terrain: PackedByteArray) -> void:
	var source_dir := directory+"_composed_source"; var own_dir := directory+"_composed_writes"
	DirAccess.make_dir_recursive_absolute(source_dir); DirAccess.make_dir_recursive_absolute(own_dir)
	var path := source_dir.path_join("world.trw"); var destination := own_dir.path_join("world.trw"); var asset := "test/composed_overlay"
	var codec: RefCounted = ClassDB.instantiate("NativeStructuresSnapshot"); codec.configure_assets(PackedStringArray([asset]))
	var blocks: Node3D = ClassDB.instantiate("NativeBlockWorld"); blocks.set_cells(PackedInt32Array([1,1,1,1,129,1,1,2]))
	var model: Node3D = ClassDB.instantiate("NativeStaticBatch"); model.configure_collision_only(); model.configure_asset(asset,BoxMesh.new())
	model.upsert_instances(PackedInt64Array([1,2]),PackedFloat32Array([1,0,0,1,0,1,0,0,0,0,1,0, 1,0,0,129,0,1,0,0,0,0,1,0]))
	var raw: RefCounted = ClassDB.instantiate("NativeWorldArchive"); var writer: RefCounted = ClassDB.instantiate("NativeRegionWorldArchive")
	var resident: PackedByteArray = codec.encode(blocks.capture_snapshot(),{asset:model.capture_snapshot()})
	check(writer.configure(raw,codec,true,true) and writer.acquire(path) and writer.publish_sections(path,{"terrain":terrain,"structures":resident,"unknown_fixture":PackedByteArray([31,4,7])}) == OK,"real compound fixture publishes through all ordinary native storage owners")
	writer.release(); var before := tree_files(source_dir)
	var own_raw: RefCounted = ClassDB.instantiate("NativeWorldArchive"); var child: RefCounted = ClassDB.instantiate("NativeRegionWorldArchive")
	check(child.configure(own_raw,codec,true,true),"composed overlay reuses its actual native component codec")
	var initial := FileAccess.get_file_as_bytes(path); var hash := HashingContext.new(); hash.start(HashingContext.HASH_SHA256); hash.update(initial)
	var base: RefCounted = child.create_base_view(ClassDB.instantiate("NativeWorldArchive"),path,hash.finish())
	check(base != null and child.acquire_overlay(destination,base) and child.has_snapshot(destination),"complete native archive forks its pinned original generation without a world copy")
	if base == null or not child.has_snapshot(destination): blocks.free(); model.free(); return
	check(not FileAccess.file_exists(destination) and child.decode(child.read(destination)).sections.structures == base.decode(initial).sections.structures,"composed metadata load uses original block/model products before first owned root exists")
	blocks.set_cells(PackedInt32Array([1,1,1,3])); model.upsert_instances(PackedInt64Array([1]),PackedFloat32Array([1,0,0,2,0,1,0,0,0,0,1,0]))
	var changed: PackedByteArray = codec.encode(blocks.capture_snapshot(),{asset:model.capture_snapshot()})
	var sections: Dictionary = own_raw.decode(child.read(destination)).sections; sections["structures"] = changed
	check(child.publish_sections(destination,sections) == OK and FileAccess.file_exists(destination),"composed block/model edit saves an actual new compound root")
	check(tree_files(source_dir) == before,"composed real save preserves every original root, region, model, metadata and pin file")
	var source_view: RefCounted=child.create_source_view(ClassDB.instantiate("NativeWorldArchive"))
	check(source_view!=null,"running writable base/delta archive creates an independent native source generation")
	if source_view!=null:
		var frozen_root: PackedByteArray=source_view.read(destination)
		var products: Dictionary=source_view.session_records(Vector3i.ZERO,Vector3i(2000,256,2000),64)
		check(products.ok and products.records.size()>=4,"native source discovers its exact captured block/model checkpoints and inherited products")
		check(source_view.publish_sections(destination,sections)!=OK,"native source view cannot publish into its mutable host")
		for version in range(2):
			blocks.set_cells(PackedInt32Array([1,1,1,1+version])); model.upsert_instances(PackedInt64Array([1]),PackedFloat32Array([1,0,0,3+version,0,1,0,0,0,0,1,0]))
			changed=codec.encode(blocks.capture_snapshot(),{asset:model.capture_snapshot()}); sections["structures"]=changed
			var publication: int=child.publish_sections(destination,sections)
			check(publication==OK,"host keeps publishing while an older source generation is pinned")
		var exact: bool=products.ok
		for product: Dictionary in products.get("records",[]):
			var bytes: PackedByteArray=source_view.read_session_record(product.digest)
			exact=exact and not bytes.is_empty() and digest(bytes)==product.digest
		check(exact and source_view.read(destination)==frozen_root,"older native source stays byte-exact across later host saves and checkpoint reclamation")
		source_view.release()
		var after_source: int=child.publish_sections(destination,sections)
		check(after_source==OK,"closing the source releases its pins without closing host block/model stores")
	child.release()
	var restored_raw: RefCounted = ClassDB.instantiate("NativeWorldArchive"); var restored: RefCounted = ClassDB.instantiate("NativeRegionWorldArchive")
	check(restored.configure(restored_raw,codec) and restored.acquire_overlay(destination,base),"fresh complete native archive reopens its saved overlay")
	var decoded: Dictionary = restored.decode(restored.read(destination))
	check(decoded.ok and decoded.sections.structures == changed and decoded.sections.unknown_fixture == PackedByteArray([31,4,7]),"fresh complete native decode retains exact changed and inherited geometry plus opaque addon data")
	check(tree_files(source_dir) == before,"full restoration leaves original compound products unchanged")
	restored.release(); base.release(); blocks.free(); model.free()
func structure_overlay(directory: String,models: bool) -> void:
	GDExtensionManager.load_extension("res://addons/structures/structures.gdextension")
	var label := "models" if models else "blocks"; var asset := "test/overlay_asset"
	var source_dir := directory+"_"+label+"_source"; var own_dir := directory+"_"+label+"_writes"
	DirAccess.make_dir_recursive_absolute(source_dir); DirAccess.make_dir_recursive_absolute(own_dir)
	var geometry: Node3D = ClassDB.instantiate("NativeStaticBatch" if models else "NativeBlockWorld")
	if models:
		geometry.configure_collision_only(); geometry.configure_asset(asset,BoxMesh.new())
		geometry.upsert_instances(PackedInt64Array([1,2]),PackedFloat32Array([1,0,0,1,0,1,0,0,0,0,1,0, 1,0,0,-1,0,1,0,0,0,0,1,0]))
	else: geometry.set_cells(PackedInt32Array([1,1,1,1,129,1,1,2]))
	var source: RefCounted = ClassDB.instantiate("NativeModelRegionStore" if models else "NativeBlockRegionStore")
	var original: PackedByteArray = geometry.capture_snapshot()
	var opened: Dictionary = source.open_store(source_dir,asset) if models else source.open_store(source_dir)
	check(opened.ok,"real native "+label+" overlay fixture opens")
	var published: Dictionary = source.publish_snapshot(original) if models else source.publish_block_snapshot(original)
	var pinned: Dictionary = source.pin_checkpoint()
	check(published.ok and pinned.ok,"actual "+label+" source publishes immutable checkpoint")
	if not pinned.ok: source.close(); geometry.free(); return
	var reference: PackedByteArray = pinned.checkpoint
	if models: check(source.bake_metadata(reference).ok,"native model fixture owns its existing canonical metadata cache")
	source.close(); var before := tree_files(source_dir)
	var base: RefCounted = ClassDB.instantiate("NativeModelRegionStore" if models else "NativeBlockRegionStore")
	var writes: RefCounted = ClassDB.instantiate("NativeModelRegionStore" if models else "NativeBlockRegionStore")
	opened = base.open_generation(source_dir,asset,reference) if models else base.open_generation(source_dir,reference)
	check(opened.ok,"read-only "+label+" source pins the actual saved generation")
	opened = writes.open_overlay(own_dir,asset,base,reference) if models else writes.open_overlay(own_dir,base,reference)
	check(opened.ok,"owned "+label+" fork seeds native metadata without copying region payloads")
	if not opened.ok: print(JSON.stringify(opened)); base.close(); geometry.free(); return
	check(DirAccess.get_files_at(own_dir.path_join("blobs")).is_empty(),"initial "+label+" overlay has no copied source blobs")
	var read: Dictionary = writes.read_checkpoint(reference) if models else writes.read_block_checkpoint(reference)
	check(read.ok and read.get("snapshot" if models else "blocks") == original,"inherited "+label+" checkpoint reconstructs byte-exact canonical data")
	if models:
		var metadata: Dictionary = writes.read_metadata(reference)
		check(metadata.ok and metadata.metadata == base.read_metadata(reference).metadata and metadata.regions_read == 0,"model metadata stays pinned in its source without scanning distant placements")
		geometry.upsert_instances(PackedInt64Array([1]),PackedFloat32Array([1,0,0,2,0,1,0,0,0,0,1,0]))
	else: geometry.set_cells(PackedInt32Array([1,1,1,3]))
	var changed: PackedByteArray = geometry.capture_snapshot()
	published = writes.publish_snapshot(changed) if models else writes.publish_block_snapshot(changed)
	var next: Dictionary = writes.pin_checkpoint()
	check(published.ok and next.ok and next.checkpoint != reference,"actual changed "+label+" geometry publishes through ordinary native save API")
	read = writes.read_checkpoint(next.checkpoint) if models else writes.read_block_checkpoint(next.checkpoint)
	check(read.ok and read.get("snapshot" if models else "blocks") == changed,"saved "+label+" delta includes changed geometry and untouched inherited region")
	check(DirAccess.get_files_at(own_dir.path_join("blobs")).size() == 1,"local "+label+" edit writes only its changed region")
	check(tree_files(source_dir) == before,"completed "+label+" save leaves every original blob, catalog and pin unchanged")
	writes.close(); base.close()
	opened = base.open_generation(source_dir,asset,reference) if models else base.open_generation(source_dir,reference)
	opened = writes.open_overlay(own_dir,asset,base,reference) if models and opened.ok else writes.open_overlay(own_dir,base,reference) if opened.ok else opened
	check(opened.ok,"fresh "+label+" native owners reopen existing saved overlay")
	read = writes.read_checkpoint(next.checkpoint) if models else writes.read_block_checkpoint(next.checkpoint)
	check(read.ok and read.get("snapshot" if models else "blocks") == changed and tree_files(source_dir) == before,"fresh "+label+" reload preserves saved delta, distant history and original source")
	writes.close(); base.close(); geometry.free()

const Backend = preload("res://addons/volumetric_terrain/terrain_backend.gd")
func backend_result(backend: RefCounted,kind: String,operation: String = "") -> Dictionary:
	var deadline := Time.get_ticks_msec()+15000
	while Time.get_ticks_msec() < deadline:
		for value: Dictionary in backend.poll():
			if value.kind == kind and (operation.is_empty() or value.get("operation","") == operation): return value
		await process_frame
	return {}
func backend_overlay(directory: String) -> void:
	var source_dir := directory+"_backend_source"; var own_dir := directory+"_backend_writes"
	DirAccess.make_dir_recursive_absolute(source_dir); DirAccess.make_dir_recursive_absolute(own_dir)
	var path := source_dir.path_join("world.trw"); var destination := own_dir.path_join("world.trw")
	var original: RefCounted = ClassDB.instantiate("TerrainCore"); original.execute(Codec.command(6,[1703,19]))
	var point := Vector3(808,0,808); point.y = original.execute(Codec.point_command(point)).decode_float(12)-0.6
	original.execute(Codec.brush(point,point,2.5,0,false,1)); var terrain_bytes := raw(original)
	var terrain: RefCounted = ClassDB.instantiate("NativeTerrainRegionStore"); terrain.open_store(path+".terrain",true)
	var reference: PackedByteArray = terrain.publish_snapshot(terrain_bytes); terrain.close()
	var water_store: RefCounted = ClassDB.instantiate("NativeWaterRegionStore"); water_store.open_store(path+".water")
	var water_bytes: PackedByteArray = packet(125000); var water_reference: PackedByteArray = water_store.pack_generated_snapshot(water_bytes); water_store.close()
	var codec: RefCounted = ClassDB.instantiate("NativeStructuresSnapshot"); var blocks: Node3D = ClassDB.instantiate("NativeBlockWorld")
	check(codec.configure_assets(PackedStringArray()),"backend fixture configures the actual empty structural asset catalog")
	var structures: PackedByteArray = codec.encode(blocks.capture_snapshot(),{})
	var source: RefCounted = ClassDB.instantiate("NativeWorldArchive")
	check(source.acquire(path) and source.publish(path,source.encode({"terrain":reference,"volumetric_water":water_reference,"structures":structures,"unknown_fixture":PackedByteArray([14,71])})) == OK,"backend fixture is a real native terrain/water compound snapshot")
	source.release(); var before := tree_files(source_dir); var initial := FileAccess.get_file_as_bytes(path)
	var hash := HashingContext.new(); hash.start(HashingContext.HASH_SHA256); hash.update(initial); var identity := hash.finish()
	var water: RefCounted = ClassDB.instantiate("NativeRegionalWater"); water.restore_snapshot(water_bytes)
	var backend := Backend.new(); backend.save_path = destination; backend.cache_path = own_dir.path_join("derived")
	backend.storage_base_path = path; backend.storage_base_identity = identity
	backend.snapshot_codec = ClassDB.instantiate("NativeRegionWorldArchive")
	backend.snapshot_codec.configure(ClassDB.instantiate("NativeWorldArchive"),codec)
	backend.snapshot_validators["volumetric_water"] = water
	backend.snapshot_validators["structures"] = codec
	# Capture the actual native component owner. Unknown loaded sections remain
	# with the existing backend's canonical retention; durable publication is real.
	var owner: WeakRef = weakref(backend); var catalog: PackedByteArray = water.snapshot_catalog(water_bytes)
	backend.snapshot_capture = func() -> Dictionary: return {"epoch":owner.get_ref().component_epoch,"sections":{"volumetric_water":water.capture_snapshot(catalog),"structures":codec.encode(blocks.capture_snapshot(),{})}}
	check(backend.start(false) == OK,"ordinary backend starts an owned writable overlay from pinned source")
	var startup: Dictionary = await backend_result(backend,"startup")
	check(not startup.is_empty() and not startup.message.begins_with("ERROR:") and raw(backend.native) == terrain_bytes,"normal backend loads original paged terrain instead of generating a new world")
	if startup.is_empty() or startup.message.begins_with("ERROR:"): print(startup); backend.stop(); return
	check(startup.components.volumetric_water == water_bytes and not FileAccess.file_exists(destination),"backend restores actual water while no copied root exists")
	var policy: RefCounted=preload("res://addons/tf_runtime/engine/save_store.gd").PublicProjection.new({"volumetric_water":"","structures":""})
	var request: Dictionary={"kind":"public_source","token":1,"projection":policy,"world":digest(PackedByteArray([31,4])),"epoch":1,"watermark":0,"minimum":Vector3i.ZERO,"maximum":Vector3i(15,4,15)}
	var invalid: Dictionary=request.duplicate(); invalid.maximum=Vector3i(32,4,15)
	check(not backend.submit(invalid),"public source bounds are validated before entering the worker")
	check(backend.submit(request),"normal world worker accepts a frozen public-generation request")
	var prepared: Dictionary=await backend_result(backend,"public_source")
	var public_source: RefCounted=prepared.get("source")
	if public_source==null: print("PUBLIC_SOURCE_REFUSED ",prepared.get("reason","missing worker result"))
	check(prepared.get("success",false) and public_source!=null,"actual worker pins the inherited archive and prepares its native public products")
	var frozen_manifest:=PackedByteArray()
	var public_root:=PackedByteArray()
	if public_source!=null:
		frozen_manifest=public_source.native.source_manifest()
		var manifest: Dictionary=public_source.native.decode_manifest(frozen_manifest)
		var complete: bool=manifest.ok
		for product: Dictionary in manifest.get("records",[]):
			var bytes: PackedByteArray=public_source.native.read_source_record(product.digest)
			complete=complete and digest(bytes)==product.digest
			if product.key=="world/root": public_root=bytes
		var public_sections: Dictionary=source.decode(public_root)
		check(complete and public_sections.ok and public_sections.sections.has("terrain") and public_sections.sections.has("volumetric_water") and not public_sections.sections.has("unknown_fixture"),"worker-generated source reads all native products and excludes undeclared private state")
	var command := Codec.brush(point-Vector3.UP*1.5,point-Vector3.UP*1.5,1.5,0,false,1)
	check(backend.submit({"kind":"edit","command":command,"epoch":1,"ticket":1,"tiles":[]}),"real ordered terrain mutation enters existing worker queue")
	var edited: Dictionary = await backend_result(backend,"edit_done")
	check(not edited.is_empty() and backend.write_allowed,"queued native edit completes through actual backend")
	original.execute(command); var expected := raw(original)
	check(backend.submit({"kind":"save"}),"ordinary save queues actual component capture and native publication")
	var saved: Dictionary = await backend_result(backend,"message","save")
	check(saved.get("success",false) and FileAccess.file_exists(destination),"backend reports success only after real owned compound save completes")
	if public_source!=null:
		check(public_source.native.source_manifest()==frozen_manifest,"normal edit/save preserves the earlier public source manifest")
		var manifest: Dictionary=public_source.native.decode_manifest(frozen_manifest)
		var exact: bool=manifest.ok
		for product: Dictionary in manifest.get("records",[]): exact=exact and digest(public_source.native.read_source_record(product.digest))==product.digest
		check(exact,"earlier worker source products remain byte-exact after the host publishes its changed root")
	request.token=2
	check(backend.submit(request),"second live bootstrap generation enters the same worker")
	var second: Dictionary=await backend_result(backend,"public_source")
	var second_source: RefCounted=second.get("source")
	if second_source==null: print("PUBLIC_SOURCE_REFUSED ",second.get("reason","missing worker result"))
	check(second.get("success",false) and second_source!=null,"worker prepares a second independent durable generation after save")
	request.token=3; backend.submit(request)
	var limited: Dictionary=await backend_result(backend,"public_source")
	check(not limited.get("success",true) and limited.get("source")==null,"two active public source generations bound native pin and reader lifetime")
	if public_source!=null: public_source.close()
	request.token=4; backend.submit(request)
	var resumed: Dictionary=await backend_result(backend,"public_source")
	check(resumed.get("success",false),"closing a source permits a later generation without changing the source budget")
	if resumed.get("source")!=null:resumed.source.close()
	var journal:RefCounted=ClassDB.instantiate("NativeSessionJournal")
	check(journal.configure(request.world,request.epoch) and journal.publish([{"key":"fixture/owner","codec":"fixture.native","version":1,"expected":0,"revision":1,"removed":false,"payload":PackedByteArray([31])}]).ok,"real source checkpoint fixture has a committed native owner cursor")
	var checkpoint:Dictionary=request.duplicate();checkpoint.token=5;checkpoint.journal=journal
	var wrong:RefCounted=ClassDB.instantiate("NativeSessionJournal");wrong.configure(request.world,2)
	var denied:Dictionary=checkpoint.duplicate();denied.journal=wrong
	check(not backend.submit(denied),"a foreign authority cursor is refused before checkpoint capture")
	check(backend.submit(checkpoint),"public checkpoint captures real components and native cursor on one main-thread boundary")
	# Advancing the journal after submission cannot rewrite the captured cursor.
	journal.publish([{"key":"fixture/owner","codec":"fixture.native","version":1,"expected":1,"revision":2,"removed":false,"payload":PackedByteArray([32])}])
	var later:=Codec.brush(point-Vector3.UP*2.0,point-Vector3.UP*2.0,1.5,0,false,1)
	check(backend.submit({"kind":"edit","command":later,"epoch":1,"ticket":2,"tiles":[]},true),"a later foreground edit queues behind the checkpoint publication/pin barrier")
	var pinned:Dictionary=await backend_result(backend,"public_source")
	var atomic_source:RefCounted=pinned.get("source")
	check(pinned.get("success",false) and atomic_source!=null,"the ordered worker completes a real compound checkpoint and immutable public pin")
	if atomic_source!=null:
		var anchor:Dictionary=atomic_source.native.inspect_manifest(atomic_source.native.source_manifest())
		var decoded:Dictionary=source.decode(atomic_source.native.read_source_record(anchor.root_digest))
		check(anchor.watermark==1 and journal.state().sequence==2,"offered watermark is the captured commit cursor, not a later observation or session tick")
		check(decoded.ok and atomic_source._terrain.expand_snapshot(decoded.sections.terrain)==expected,"priority foreground mutation cannot leak into the earlier pinned terrain baseline")
		atomic_source.close()
	original.execute(later);expected=raw(original)
	check(backend.submit({"kind":"save"}),"later accepted mutation still uses the normal durable save path")
	saved=await backend_result(backend,"message","save")
	check(saved.get("success",false),"later mutation saves after its earlier source pin without losing either generation")
	journal.close();wrong.close()
	backend.stop()
	check((second_source==null or second_source.native==null) and (resumed.get("source")==null or resumed.source.native==null),"backend shutdown drains public source readers before releasing borrowed native stores")
	check(tree_files(source_dir) == before,"worker edit, save and shutdown leave every original source byte unchanged")
	var restored := Backend.new(); restored.save_path = destination; restored.cache_path = own_dir.path_join("derived")
	restored.storage_base_path = path; restored.storage_base_identity = identity
	restored.snapshot_codec = ClassDB.instantiate("NativeRegionWorldArchive"); restored.snapshot_codec.configure(ClassDB.instantiate("NativeWorldArchive"),codec)
	restored.snapshot_validators["volumetric_water"] = water
	restored.snapshot_validators["structures"] = codec
	var restored_owner: WeakRef = weakref(restored)
	restored.snapshot_capture = func() -> Dictionary: return {"epoch":restored_owner.get_ref().component_epoch,"sections":{"volumetric_water":water.capture_snapshot(catalog),"structures":codec.encode(blocks.capture_snapshot(),{})}}
	check(restored.start(false) == OK,"fresh ordinary backend starts on completed overlay save")
	startup = await backend_result(restored,"startup")
	check(not startup.is_empty() and not startup.message.begins_with("ERROR:") and raw(restored.native) == expected and startup.components.volumetric_water == water_bytes and startup.components.unknown_fixture == PackedByteArray([14,71]),"fresh backend restores actual edited terrain, water and opaque data without source mutation")
	restored.stop(); check(tree_files(source_dir) == before,"fresh backend reload and shutdown preserve protected base products")
	await public_backend(directory,path,codec,reference,water_reference,structures,terrain_bytes,water_bytes)
	check(tree_files(source_dir) == before,"public backend load/save refusal leaves every original private source file unchanged")
	blocks.free()

func digest(bytes: PackedByteArray) -> PackedByteArray:
	var hash := HashingContext.new(); hash.start(HashingContext.HASH_SHA256); hash.update(bytes); return hash.finish()

func public_backend(directory: String,source_path: String,codec: RefCounted,terrain_reference: PackedByteArray,water_reference: PackedByteArray,structures: PackedByteArray,terrain_bytes: PackedByteArray,water_bytes: PackedByteArray) -> void:
	GDExtensionManager.load_extension("res://addons/world_runtime/world_runtime.gdextension")
	var terrain: RefCounted=ClassDB.instantiate("NativeTerrainRegionStore")
	var water: RefCounted=ClassDB.instantiate("NativeWaterRegionStore")
	check(terrain.open_store(source_path+".terrain",false) and water.open_view(source_path+".water"),"public backend fixture reads actual immutable native products")
	var minimum := Vector3i.ZERO; var maximum := Vector3i(31,4,31)
	var terrain_products: Dictionary=terrain.session_records(terrain_reference,minimum,maximum)
	var water_products: Dictionary=water.session_records(water_reference,1024)
	check(terrain_products.ok and water_products.ok,"actual owners discover this public backend's terrain and water records")
	if not terrain_products.ok or not water_products.ok: terrain.close(); water.close(); return
	public_terrain_demand(directory,terrain,terrain_reference,terrain_products.records,water_products.records)
	var raw_archive: RefCounted=ClassDB.instantiate("NativeWorldArchive")
	var public_root: PackedByteArray=raw_archive.encode({"terrain":terrain_reference,"volumetric_water":water_reference,"structures":structures})
	var records: Array=terrain_products.records.duplicate(); records.append_array(water_products.records)
	records.append({"key":"root","codec":"world.archive","version":1,"flags":3,"bytes":public_root.size(),"digest":digest(public_root)})
	var cache: RefCounted=ClassDB.instantiate("NativeSessionWorld")
	var manifest: PackedByteArray=cache.encode_manifest(digest("public backend fixture".to_utf8_buffer()),3,7,records)
	check(cache.open_cache(directory+"_public.session-cache",manifest,2*1024*1024) and cache.import_record(public_root),"public root is an owned verified CAS product, not a local saved-world copy")
	var waiting := Backend.new()
	check(not waiting.configure_public_world(cache,minimum,maximum),"backend refuses an incomplete critical world view before opening a worker")
	for pair: Array in [[terrain,terrain_products.records],[water,water_products.records]]:
		var imported := true
		for product: Dictionary in pair[1]:
			var reference: PackedByteArray=terrain_reference if pair[0]==terrain else water_reference
			var bytes: PackedByteArray=pair[0].read_session_record(reference,product.digest)
			imported=imported and cache.import_record(bytes)
		check(imported,"canonical public component imports through its actual source owner")
	var backend := Backend.new()
	backend.snapshot_codec=ClassDB.instantiate("NativeRegionWorldArchive")
	check(backend.snapshot_codec.configure(ClassDB.instantiate("NativeWorldArchive"),codec),"public backend uses the existing real compound structures adapter")
	var water_validator: RefCounted=ClassDB.instantiate("NativeRegionalWater")
	backend.snapshot_validators["volumetric_water"]=water_validator; backend.snapshot_validators["structures"]=codec
	check(backend.configure_public_world(cache,minimum,maximum) and not backend.configure_public_world(cache,minimum,maximum),"one trusted cache binds once with its manifest and public root identities")
	var facade: Node=load("res://addons/volumetric_terrain/terrain_world.gd").new()
	facade.backend=backend; facade.collision_only=true; facade.save_slot="session"
	facade.storage_directory=directory+"_unused_personal_worlds"; facade.storage_cache_path=directory+"_public_derived"
	var persistence:=preload("res://addons/world_runtime/world_persistence.gd").new()
	persistence._terrain=facade;persistence.location_baselines=ClassDB.instantiate("NativeLocationBaselineStore")
	check(persistence._restore_location_baselines(PackedByteArray()) and not persistence.location_baselines.state().ok,"public restore omits private reset archives without granting filesystem capability")
	check(not persistence._restore_location_baselines(PackedByteArray([1])),"public restore rejects unexpected private reset-baseline bytes")
	check(facade.start()==OK,"actual terrain facade starts the public worker without a local saved world")
	var startup: Dictionary=await backend_result(backend,"startup")
	var loaded: bool=not startup.is_empty() and not startup.message.begins_with("ERROR:")
	check(loaded,"existing backend worker restores the verified public compound root")
	if loaded:
		check(backend.readonly_snapshot and backend.generation_view and backend.generation_identity==digest(public_root),"public read-only generation remains bound to its exact negotiated root")
		check(startup.components.volumetric_water==water_bytes and startup.components.structures==structures,"public water and structures restore through unchanged native codecs")
		check(raw(backend.native)==terrain_bytes,"public worker mounts byte-exact authoritative native terrain")
		check(not DirAccess.dir_exists_absolute(facade.storage_directory) and backend.save_path==cache.root_archive_path(),"facade neither creates nor selects a personal world directory")
		check(backend.submit({"kind":"save"}),"public save request enters the same bounded lifecycle queue")
		var saved: Dictionary=await backend_result(backend,"message","save")
		check(not saved.is_empty() and not saved.get("success",true),"a client cache never reports a local durable save")
		check(FileAccess.get_file_as_bytes(cache.root_archive_path())==public_root,"refused client save preserves the immutable public root")
	else: print(startup)
	facade.shutdown(); facade.free()
	var closed := Backend.new(); closed.snapshot_codec=ClassDB.instantiate("NativeWorldArchive")
	check(closed.configure_public_world(cache,minimum,maximum),"a fresh backend binds a complete immutable cache before cancellation")
	cache.close()
	check(closed.start(false)!=OK,"cache closure before startup fails without creating a replacement world")
	closed.stop(); terrain.close(); water.close()

func public_terrain_demand(directory:String,terrain:RefCounted,reference:PackedByteArray,products:Array,water_products:Array)->void:
	# Real optional terrain products with an unrelated, earlier background key.
	# No transport, world scene or fabricated readiness result participates.
	var rows:Array=[]
	for product:Dictionary in products:
		var row:Dictionary=product.duplicate();row.flags=1 if row.codec=="terrain.index" else 0;rows.append(row)
	var unrelated:Dictionary=water_products[0].duplicate();unrelated.key="aaa/background";unrelated.flags=0;rows.append(unrelated)
	var raw_archive:RefCounted=ClassDB.instantiate("NativeWorldArchive")
	var root_bytes:PackedByteArray=raw_archive.encode({"terrain":reference})
	rows.append({"key":"root","codec":"world.archive","version":1,"flags":3,"bytes":root_bytes.size(),"digest":digest(root_bytes)})
	var cache:RefCounted=ClassDB.instantiate("NativeSessionWorld")
	var manifest:PackedByteArray=cache.encode_manifest(digest("regional demand fixture".to_utf8_buffer()),1,0,rows)
	check(cache.open_cache(directory+"_terrain_demand.session-cache",manifest,2*1024*1024) and cache.import_record(root_bytes),"regional-demand fixture owns real checkpoint metadata and an independent CAS")
	for product:Dictionary in products:
		if product.codec=="terrain.index":check(cache.import_record(terrain.read_session_record(reference,product.digest)),"only critical terrain index is present before optional-region readiness")
	var view:RefCounted=ClassDB.instantiate("NativeTerrainRegionStore")
	check(view.open_public_view(cache,reference) and cache.state().critical_ready,"native regional scheduling starts from an admitted immutable checkpoint")
	var coordinates:PackedInt32Array=terrain.describe_snapshot(reference).coordinates
	var point:=Vector3i(coordinates[0],coordinates[1],coordinates[2])
	var key:String="terrain/r_%d"%(1+point.x+32*(point.z+32*point.y))
	check(cache.missing_records(1,false).records[0].key=="aaa/background","unrelated background precedes the optional terrain region before demand")
	check(not view.public_window_available(reference,Vector3i(-1,0,0),point) and cache.missing_records(1,false).records[0].key=="aaa/background","invalid terrain window cannot change product scheduling")
	check(not view.public_window_available(reference,point,point),"missing authoritative terrain keeps the original readiness fence closed")
	check(cache.missing_records(1,false).records[0].key==key,"required native terrain window promotes its missing product ahead of unrelated background")
	check(view.stats().region_reads==0,"readiness scheduling reads no terrain payload or decoded page")
	for product:Dictionary in products:
		if product.key==key:check(cache.import_record(terrain.read_session_record(reference,product.digest)),"only the demanded exact terrain product is imported")
	check(view.public_window_available(reference,point,point) and view.public_window_ready(reference,point,point),"exact authenticated terrain arrival opens both availability and verified-readiness fences")
	check(not cache.state().complete and not cache.has_product(unrelated.digest),"local terrain readiness never requires or invents unrelated background data")
	view.close();cache.close()
