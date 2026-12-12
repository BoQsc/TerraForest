# SPDX-License-Identifier: 0BSD
# Reuse the original water packet fixture without duplicating its binary schema.
# This driver overrides initialization/run; the parent's launcher never runs.
extends "res://tests/water_region_store.gd"
const Codec = preload("res://addons/volumetric_terrain/mesh_codec.gd")
var assertions := 0
func _initialize() -> void: call_deferred("run")
func check(ok: bool, label: String) -> void:
	assertions += 1
	if not ok: failures += 1
	print("PASS " if ok else "FAIL ",label)
func sha(bytes: PackedByteArray) -> PackedByteArray:
	var hash := HashingContext.new(); hash.start(HashingContext.HASH_SHA256); hash.update(bytes); return hash.finish()
func descriptor(key: String, payload: PackedByteArray, flags: int) -> Dictionary:
	return {"key":key,"codec":"test.native","version":1,"flags":flags,"bytes":payload.size(),"digest":sha(payload)}
func run() -> void:
	GDExtensionManager.load_extension("res://addons/world_runtime/world_runtime.gdextension")
	if not ClassDB.class_exists("NativeSessionWorld"):
		check(false,"native session-world cache registered"); quit(1); return
	var cache: RefCounted = ClassDB.instantiate("NativeSessionWorld")
	var other: RefCounted = ClassDB.instantiate("NativeSessionWorld")
	var world := sha("cache fixture lineage".to_utf8_buffer())
	var root := PackedByteArray(); root.resize(1500); root.fill(43)
	var region := PackedByteArray(); region.resize(600); region.fill(9)
	var root_hash := sha(root); var region_hash := sha(region)
	var manifest: PackedByteArray = cache.encode_manifest(world,1,7,[descriptor("root",root,3),descriptor("region/near",region,0)])
	var path := ProjectSettings.globalize_path("user://coop_cache_%d.session-cache" % OS.get_process_id())
	check(not cache.open_cache(path.trim_suffix(".session-cache"),manifest,4096),"cache requires explicit owned directory suffix")
	check(not cache.open_cache(path,manifest,1024),"critical products must fit admitted cache budget before allocating")
	check(cache.open_cache(path,manifest,4096),"owned empty native cache opens without host save copy")
	check(not other.open_cache(path,manifest,4096),"exclusive cache owner blocks second writer")
	check(cache.state().critical_missing == 1 and not cache.state().critical_ready,"missing root never reports a usable world")
	check(cache.missing_records(1).records[0].digest == root_hash and cache.missing_records(64,true).records.size() == 1,"native scheduling prioritizes bounded critical products")
	check(not cache.missing_records(65).ok,"missing-record window has a hard bound")
	var unknown := sha("unknown private object".to_utf8_buffer())
	check(not cache.begin_record(unknown).ok and not cache.append_record(unknown,0,root.slice(0,1)),"unadvertised digest cannot open or write a path")
	check(cache.begin_record(root_hash).offset == 0,"new download begins at exact native offset")
	check(not cache.append_record(root_hash,0,root) and not cache.append_record(root_hash,1,root.slice(0,32)),"oversized and out-of-order chunks rejected without advancing")
	check(cache.append_record(root_hash,0,root.slice(0,1024)),"first bounded chunk admitted")
	check(cache.append_record(root_hash,0,root.slice(0,1024)) and cache.begin_record(root_hash).offset == 1024,"identical chunk retry is idempotent")
	var used: int=cache.state().bytes
	cache.pause_records()
	check(cache.state().open and cache.state().pending==0 and cache.state().bytes==used and cache.probe_record(root_hash).offset==1024,"worker cancellation releases pending handles while retaining exact prefix bytes and accounting")
	check(cache.begin_record(root_hash).offset==1024,"same owned cache resumes its retained prefix after pending handles were released")
	var wrong := root.slice(0,1024); wrong[0] ^= 1
	check(not cache.append_record(root_hash,0,wrong),"conflicting duplicate rejected")
	check(not cache.finish_record(root_hash) and not cache.state().critical_ready,"partial product cannot cross readiness fence")
	cache.close()
	check(other.open_cache(path,manifest,4096) and other.begin_record(root_hash).offset == 1024,"cancel/reopen resumes declared prefix; full-product hash remains required")
	check(other.append_record(root_hash,1024,root.slice(1024)) and other.finish_record(root_hash),"complete hash-verified product publishes atomically")
	check(other.finish_record(root_hash),"completion retry is idempotent")
	check(other.state().critical_ready and not other.state().complete and other.state().bytes == 1500,"critical readiness differs from full-world residency")
	check(other.read_record(root_hash,1000,500) == root.slice(1000,1500),"native canonical bytes readable in bounded ranges")
	check(other.read_record(root_hash,0,1025).is_empty() and other.read_record(region_hash,0).is_empty(),"oversized read and missing product fail closed")
	check(other.begin_record(region_hash).offset == 0,"background region starts independently")
	var corrupt := region.duplicate(); corrupt[10] ^= 1
	check(other.append_record(region_hash,0,corrupt) and not other.finish_record(region_hash),"corrupt completed payload rejected before publication")
	check(other.state().rejected == 1 and other.state().missing == 1,"corrupt product remains unavailable")
	check(other.discard_record(region_hash) and other.state().bytes == 1500,"explicit retry discards only owned unpublished corrupt prefix")
	check(not other.discard_record(root_hash),"accepted immutable object cannot be discarded through partial-download API")
	check(other.begin_record(region_hash).offset == 0 and other.append_record(region_hash,0,region) and other.finish_record(region_hash),"clean retry recovers bad download rather than bypassing validation")
	check(other.state().complete and other.state().bytes == 2100,"all declared products available with exact disk accounting")
	other.close()
	check(not cache.open_cache(path,manifest,2099),"warm directory census charges optional products against the budget")
	check(cache.open_cache(path,manifest,2100),"warm directory census fits the exact on-disk budget")
	var census:Dictionary=cache.state()
	check(census.inventory_files==2 and census.bytes==2100 and census.reused_records==0 and census.critical_missing==1,"inventory alone never establishes trusted content or releases the world")
	check(cache.probe_record(root_hash).ready and cache.state().reused_bytes==1500 and cache.state().reused_records==1 and not cache.state().complete,"revalidate the required product and leave the distant one for streaming")
	cache.close()
	var extra:=path.path_join(unknown.hex_encode()+".part")
	var partial:=FileAccess.open(extra,FileAccess.WRITE)
	partial.store_8(42);partial.close()
	check(not cache.open_cache(path,manifest,2100) and cache.open_cache(path,manifest,2101) and cache.state().inventory_files==3 and cache.state().reused_bytes==0,"a resumable prefix counts even outside the new view and diagnostics reset on reopen")
	cache.close()
	DirAccess.remove_absolute(extra)
	var foreign:=path.path_join("unrecognized")
	var marker_file_test:=FileAccess.open(foreign,FileAccess.WRITE)
	marker_file_test.store_8(41);marker_file_test.close()
	check(not cache.open_cache(path,manifest,4096) and FileAccess.get_file_as_bytes(foreign)==PackedByteArray([41]),"unknown files prevent admission and remain untouched")
	DirAccess.remove_absolute(foreign)
	check(cache.open_cache(path,manifest,4096) and cache.begin_record(root_hash).ready and cache.begin_record(region_hash).ready,"warm cache revalidates hashes and requests zero payload bytes")
	check(cache.state().complete and cache.missing_records().records.is_empty(),"warm complete cache has no missing record")
	var file := FileAccess.open(path.path_join(root_hash.hex_encode()), FileAccess.WRITE)
	var damaged := root.duplicate(); damaged[12] ^= 1; file.store_buffer(damaged); file.close()
	check(cache.read_product(root_hash).is_empty() and not cache.state().critical_ready,"native owner read detects later cache corruption and revokes readiness")
	check(cache.import_record(root) and cache.read_product(root_hash) == root and cache.state().bytes == 2100,"bad owned cache object is replaced with canonical bytes without disabling cache or touching other products")
	check(not cache.import_record("unadvertised".to_utf8_buffer()),"native local import cannot bypass the declared manifest")
	cache.close()
	local_product_demand()
	concurrent_product_reads()
	terrain_products()
	structure_products(false)
	structure_products(true)
	await compound_products()
	water_products(false)
	water_products(true)
	source_messages()
	await stream_port()
	var other_world: PackedByteArray = other.encode_manifest(sha("different lineage".to_utf8_buffer()),1,7,[descriptor("root",root,3)])
	check(not other.open_cache(path,other_world,4096),"different world cannot claim an existing owned cache")
	check(cache.open_cache(path,manifest,4096) and cache.begin_record(root_hash).ready,"rejected different-world claim preserves original content")
	cache.close()
	var legacy:=path.path_join("derived")
	DirAccess.make_dir_recursive_absolute(legacy)
	var marker:=PackedByteArray([7,3,11,19]);var marker_file:=FileAccess.open(legacy.path_join("owned_cache_sample"),FileAccess.WRITE)
	marker_file.store_buffer(marker);marker_file.close()
	check(not other.open_cache(path,other_world,4096) and FileAccess.get_file_as_bytes(legacy.path_join("owned_cache_sample"))==marker,"foreign world cannot relocate or replace an existing derived cache")
	var repaired:bool=cache.open_cache(path,manifest,4096)
	check(repaired and not DirAccess.dir_exists_absolute(legacy) and FileAccess.get_file_as_bytes(path.trim_suffix(".session-cache")+".derived/owned_cache_sample")==marker,"same-world cache reopens after preserving its legacy derived child in an owned sibling")
	if repaired:check(cache.begin_record(root_hash).ready and cache.begin_record(region_hash).ready,"derived-cache repair preserves all canonical product hashes and warm hits")
	cache.close()
	if repaired:
		DirAccess.make_dir_recursive_absolute(legacy);DirAccess.make_dir_recursive_absolute(path.path_join("foreign"))
		marker_file=FileAccess.open(legacy.path_join("second_sample"),FileAccess.WRITE);marker_file.store_buffer(marker);marker_file.close()
		check(not cache.open_cache(path,manifest,4096) and FileAccess.get_file_as_bytes(legacy.path_join("second_sample"))==marker,"unknown cache directory refuses without moving recognized data or relaxing ownership")
		DirAccess.remove_absolute(path.path_join("foreign")) # Empty receipt-owned fixture only.
		check(cache.open_cache(path,manifest,4096) and FileAccess.get_file_as_bytes(path.trim_suffix(".session-cache")+".derived/owned_cache_sample")==marker and FileAccess.get_file_as_bytes(path.trim_suffix(".session-cache")+".legacy-derived/second_sample")==marker,"existing sibling and legacy cache bytes are both preserved without overwriting or merging")
		cache.close()
	# Leave the small exact cache to the launcher's receipt-owned retention.
	print("COOP_TRANSFER assertions=",assertions," failures=",failures)
	quit(0 if failures == 0 else 1)

func local_product_demand()->void:
	var cache:RefCounted=ClassDB.instantiate("NativeSessionWorld")
	check(cache.has_method("request_named_products"),"native cache accepts bounded authenticated local-product demand")
	if not cache.has_method("request_named_products"):return
	var root:PackedByteArray="demand root".to_utf8_buffer()
	var a:PackedByteArray="background a".to_utf8_buffer()
	var b:PackedByteArray="near b".to_utf8_buffer()
	var c:PackedByteArray="near c".to_utf8_buffer()
	var manifest:PackedByteArray=cache.encode_manifest(sha("local demand world".to_utf8_buffer()),1,0,[descriptor("root",root,3),descriptor("a",a,0),descriptor("b",b,0),descriptor("c",c,0)])
	var directory:=ProjectSettings.globalize_path("user://demand_%d.session-cache"%OS.get_process_id())
	check(cache.open_cache(directory,manifest,4096),"local demand uses an ordinary bounded native session cache")
	check(not cache.request_named_products(PackedStringArray(["c","b"])) and cache.missing_records(1).records[0].key=="root","mandatory products retain priority over advertised regional demand")
	check(cache.import_record(root),"local demand root publishes with its original hash")
	var rows:Array=cache.missing_records().records
	check(rows.size()==3 and rows[0].key=="b" and rows[1].key=="c" and rows[2].key=="a","all requested local products precede untouched background in deterministic manifest order")
	check(cache.import_record(b) and cache.import_record(c) and cache.request_named_products(PackedStringArray(["b","c"])) and not cache.state().complete,"regional demand readiness does not claim full cache residency")
	check(cache.missing_records().records.size()==1 and cache.missing_records().records[0].key=="a","completed demand retires without suppressing ordinary background work")
	cache.close()
	check(cache.open_cache(directory,manifest,4096) and cache.import_record(root),"same cache reopens through original warm validation")
	check(not cache.request_named_products(PackedStringArray(["c","unknown"])) and cache.missing_records().records[0].key=="a","unadvertised demand refuses the whole request without changing priority")
	var too_many:=PackedStringArray();too_many.resize(257);too_many.fill("c")
	check(not cache.request_named_products(too_many) and cache.missing_records().records[0].key=="a","oversized demand refuses before changing native scheduling")
	check(cache.read_named_product("c").is_empty() and cache.missing_records().records[0].key=="c","an original regional read automatically prioritizes its missing advertised product")
	check(cache.import_record(c) and cache.read_named_product("c")==c,"missing regional data restores only through original authenticated product publication")
	check(not cache.has_product(sha(b)) and not cache.request_product(sha("unknown".to_utf8_buffer())) and cache.missing_records(1).records[0].key=="a","availability queries and unadvertised digests never alter transfer priority")
	var reader:RefCounted=ClassDB.instantiate("NativeRegionWorldArchive")
	var codec:RefCounted=ClassDB.instantiate("NativeStructuresSnapshot")
	check(reader.configure(ClassDB.instantiate("NativeWorldArchive"),codec,true,true) and reader.configure_public_cache(cache),"bind a public structure reader to the warm cache")
	check(reader.request_checkpoint_region_read(Vector3i.ZERO,sha(b),sha(root),1)==0 and cache.missing_records(1).records[0].key=="b","a deferred structure read moves its missing file ahead of unrelated warm products")
	check(cache.probe_record(sha(b)).ready and cache.request_product(sha(b)) and cache.missing_records(1).records[0].key=="a","only a verified digest releases demand and restores background order")
	reader.release()
	var file:=FileAccess.open(directory.path_join(sha(c).hex_encode()),FileAccess.WRITE);var corrupt:=c.duplicate();corrupt[0]^=1;file.store_buffer(corrupt);file.close()
	check(cache.read_named_product("c").is_empty() and cache.missing_records().records[0].key=="c" and cache.import_record(c) and cache.read_named_product("c")==c,"later corrupt regional data revokes readiness and prioritizes canonical repair")
	cache.close()

func product_reader(cache:RefCounted,payload:PackedByteArray,hash:PackedByteArray,gate:Semaphore,count:int)->Dictionary:
	gate.wait()
	var result:={"valid":0,"empty":0,"invalid":0}
	for index in count:
		var bytes:PackedByteArray=cache.read_product(hash)
		if bytes==payload:result.valid+=1
		elif bytes.is_empty():result.empty+=1
		else:result.invalid+=1
	return result

func concurrent_product_reads()->void:
	var cache:RefCounted=ClassDB.instantiate("NativeSessionWorld")
	# Repeated reads exercise overlap without adding a multi-megabyte fixture.
	var payload:=PackedByteArray();payload.resize(256*1024);payload.fill(37)
	var cycles:=128
	var hash:=sha(payload)
	var manifest:PackedByteArray=cache.encode_manifest(sha("concurrent cache readers".to_utf8_buffer()),1,0,[descriptor("root",payload,3)])
	var directory:=ProjectSettings.globalize_path("user://parallel_%d.session-cache"%OS.get_process_id())
	check(cache.open_cache(directory,manifest,payload.size()) and cache.import_record(payload),"concurrent readers use one authenticated bounded immutable cache")
	var gate:=Semaphore.new();var first:=Thread.new();var second:=Thread.new()
	first.start(product_reader.bind(cache,payload,hash,gate,cycles));second.start(product_reader.bind(cache,payload,hash,gate,cycles))
	gate.post();gate.post()
	var observed:=false;var maximum_us:=0;var queries:=0
	while first.is_alive() or second.is_alive():
		var started:=Time.get_ticks_usec();var state:Dictionary=cache.state()
		var ready:bool=cache.has_product(hash);maximum_us=maxi(maximum_us,Time.get_ticks_usec()-started);queries+=1
		observed=observed or (state.get("product_readers",0)>0 and ready)
		OS.delay_usec(100)
	var a:Dictionary=first.wait_to_finish();var b:Dictionary=second.wait_to_finish()
	check(a.valid==cycles and b.valid==cycles and a.invalid==0 and b.invalid==0,"two native readers independently return exact hash-verified product bytes")
	check(observed and cache.state().get("product_readers",-1)==0,"main-thread metadata remains available during active native product reads")
	print("CACHE_READ_QUERY queries=",queries," max_us=",maximum_us," scope=diagnostic_not_hardware_acceptance")
	first=Thread.new();first.start(product_reader.bind(cache,payload,hash,gate,cycles*8));gate.post()
	observed=false
	while first.is_alive():
		if cache.state().get("product_readers",0)>0:observed=true;break
		OS.delay_usec(100)
	cache.close();a=first.wait_to_finish()
	check(observed and a.invalid==0 and a.valid+a.empty==cycles*8 and not cache.state().open and cache.state().get("product_readers",-1)==0,"close drains active product readers and later reads fail closed without partial bytes")
	check(cache.open_cache(directory,manifest,payload.size()) and cache.begin_record(hash).ready and cache.read_product(hash)==payload,"cache survives concurrent close and reopens with exact canonical bytes")
	cache.close()

func terrain_products() -> void:
	GDExtensionManager.load_extension("res://addons/volumetric_terrain/terrain_core.gdextension")
	var source: RefCounted = ClassDB.instantiate("NativeTerrainRegionStore")
	var core: RefCounted = ClassDB.instantiate("TerrainCore")
	var source_path := ProjectSettings.globalize_path("user://coop_terrain_source_%d" % OS.get_process_id())
	check(source.open_store(source_path, true), "real native terrain fixture owns a separate tiny test store")
	core.execute(Codec.command(6,[1703,19]))
	for x: float in [808.0,1608.0]:
		var p := Vector3(x,0,x); p.y = core.execute(Codec.point_command(p)).decode_float(12)-0.6
		check(Codec.reply_ok(core.execute(Codec.brush(p,p,2.5,0,false,1))), "real distributed native edit fixture")
	var raw: PackedByteArray = core.execute(Codec.command(4,[3])).slice(12)
	var reference: PackedByteArray = source.publish_snapshot(raw)
	var description: Dictionary = source.describe_snapshot(reference)
	check(description.get("ok",false) and description.coordinates.size() >= 6, "fixture has distinct near and distant saved regions")
	if not description.get("ok",false) or description.coordinates.size() < 6: source.close(); return
	var coordinates: PackedInt32Array = description.coordinates
	var near := Vector3i(coordinates[0],coordinates[1],coordinates[2])
	var far := Vector3i(coordinates[-3],coordinates[-2],coordinates[-1])
	var exported: Dictionary = source.session_records(reference,near,near)
	check(exported.ok and exported.records.size() == coordinates.size()/3+1, "native owner discovers exact index/region products without copying packed sidecars")
	if not exported.ok: source.close(); return
	check(not source.session_records(reference,Vector3i(-1,0,0),near).ok, "invalid public interest window rejected")
	var products: Array = exported.records.duplicate(); products.append(descriptor("root",reference,3))
	var cache: RefCounted = ClassDB.instantiate("NativeSessionWorld")
	var manifest: PackedByteArray = cache.encode_manifest(sha("native terrain public fixture".to_utf8_buffer()),2,10,products)
	var cache_path := ProjectSettings.globalize_path("user://coop_terrain_%d.session-cache" % OS.get_process_id())
	check(cache.open_cache(cache_path,manifest,2*1024*1024) and cache.import_record(reference), "canonical native terrain products admitted to bounded owned CAS")
	for product: Dictionary in exported.records:
		if product.flags & 1:
			check(cache.import_record(source.read_session_record(reference,product.digest)), "required terrain product imports through its actual owner codec")
	var view: RefCounted = ClassDB.instantiate("NativeTerrainRegionStore")
	check(view.open_public_view(cache,reference) and view.describe_snapshot(reference) == source.describe_snapshot(reference), "public view uses the unchanged canonical native index")
	var region: Dictionary = view.read_region(reference,near)
	check(region.get("ok",false) and region == source.read_region(reference,near), "downloaded near terrain has exact authoritative density/material pages")
	check(not view.read_region(reference,far).get("ok",true), "missing distant product fails closed instead of generating default terrain or inventing an empty region")
	check(view.publish_snapshot(raw).is_empty(), "client public view cannot publish into host terrain storage")
	check(view.public_window_ready(reference,near,near) and not view.public_window_ready(reference,far,far),"native public admission validates the actual requested window, not global cache readiness")
	check(view.public_window_available(reference,near,near) and not view.public_window_available(reference,far,far),"native mesh scheduling distinguishes received and pending authored regions without reading their payloads")
	var invalid_reference:=reference.duplicate();invalid_reference.encode_u32(4,2)
	check(not view.public_window_available(invalid_reference,near,near),"cached index cannot bypass checkpoint version validation during mesh scheduling")
	check(not view.public_window_ready(reference,Vector3i(-1,0,0),near) and not source.public_window_ready(reference,near,near),"invalid windows and private source owners cannot select partial public admission")
	var mounted: RefCounted = ClassDB.instantiate("TerrainCore")
	check(mounted.mount_public_checkpoint(cache,reference,near,near,16),"real native field mounts the verified initial public window while distant records are missing")
	check(mounted.residency_stats().catalog_pages == core.residency_stats().catalog_pages and mounted.residency_stats().resident_pages == 0,"public mount preserves every known edited-page identity without eagerly loading distant samples")
	var at := Vector3(808,32,808) if near.x == 12 else Vector3(1608,32,1608)
	at.y = clampf(core.execute(Codec.point_command(at)).decode_float(12),near.y*64+2,near.y*64+61)
	var near_ray := Codec.density_ray_command(at+Vector3.UP,at-Vector3.UP,512,0,true)
	check(Codec.reply_ok(mounted.execute(near_ray)) and mounted.execute(near_ray)==core.execute(near_ray),"received near region serves exact native density, topology and normals")
	check(not mounted.mount_public_checkpoint(cache,reference,far,far,16) and mounted.execute(near_ray)==core.execute(near_ray),"missing-window mount fails without replacing the already verified field")
	var distant := Vector3(1608,32,1608) if near.x == 12 else Vector3(808,32,808)
	distant.y = clampf(core.execute(Codec.point_command(distant)).decode_float(12),far.y*64+2,far.y*64+61)
	var far_ray := Codec.density_ray_command(distant+Vector3.UP,distant-Vector3.UP,512,0,true)
	check(not Codec.reply_ok(mounted.execute(far_ray)),"a cold distant edited page is unavailable instead of becoming procedural terrain")
	for product: Dictionary in exported.records:
		check(cache.import_record(source.read_session_record(reference,product.digest)), "remaining terrain product downloads on demand")
	check(view.public_window_ready(reference,far,far),"arrived canonical distant products open their exact native readiness fence")
	check(view.public_window_available(reference,far,far),"pending mesh readiness opens after exact distant product import")
	check(Codec.reply_ok(mounted.execute(far_ray)) and mounted.execute(far_ray)==core.execute(far_ray),"mounted public pager reads newly received distant edits without replacing the field")
	check(mounted.execute(Codec.command(4,[3])).slice(12)==raw,"complete public paged field retains byte-exact authoritative saved terrain")
	check(view.read_region(reference,far) == source.read_region(reference,far), "distant native region becomes exact after its product arrives")
	check(view.expand_snapshot(reference) == raw and source.expand_snapshot(reference) == raw, "complete public view reconstructs identical native saved edits while host source remains unchanged")
	view.close(); cache.close(); source.close()

class ProductReader:
	extends RefCounted
	var bytes := PackedByteArray()
	var calls := 0
	func read(_digest: PackedByteArray) -> PackedByteArray:
		calls += 1
		return bytes

func source_messages() -> void:
	var source: RefCounted = ClassDB.instantiate("NativeSessionWorld")
	var cache: RefCounted = ClassDB.instantiate("NativeSessionWorld")
	var reader := ProductReader.new(); reader.bytes.resize(8197); reader.bytes.fill(31)
	var hash := sha(reader.bytes); var nonce := PackedByteArray(); nonce.resize(16); nonce.fill(7)
	var world := sha("bounded source capabilities".to_utf8_buffer())
	check(not source.prepare_source(world,2,9,[{"reader":Callable(),"records":[]}]),"source refuses an invalid local reader capability")
	check(source.prepare_source(world,2,9,[{"reader":reader.read,"records":[descriptor("root",reader.bytes,3)]}]),"source binds actual native product metadata and a local reader once")
	var manifest: PackedByteArray = source.source_manifest(); var summary: Dictionary = source.inspect_manifest(manifest)
	check(summary.ok and summary.count == 1 and summary.critical_bytes == 8197 and not summary.has("records"),"production manifest inspection returns a small native anchor without per-record script traversal")
	check(source.read_source_record(hash) == reader.bytes and reader.calls == 1,"source verifies actual owner bytes against the pinned product digest")
	check(source.read_source_record(sha("private".to_utf8_buffer())).is_empty() and reader.calls == 1,"unadvertised source digest never invokes a component reader")
	reader.bytes[0] ^= 1
	check(source.read_source_record(hash).is_empty(),"changed source bytes cannot cross an older pinned watermark")
	reader.bytes[0] ^= 1
	var directory := ProjectSettings.globalize_path("user://coop_span_%d.session-cache" % OS.get_process_id())
	check(not source.open_cache(directory,manifest,16384) and cache.open_cache(directory,manifest,16384),"source capabilities and writable client cache cannot share one owner")
	check(not cache.prepare_source(world,2,9,[{"reader":reader.read,"records":[descriptor("root",reader.bytes,3)]}]),"client cache cannot be changed into a public host source")
	check(cache.begin_record(hash).ok and not cache.append_span(hash,0,reader.bytes),"span writer refuses payloads larger than the fixed network span")
	for offset in range(0,reader.bytes.size(),4096):
		var span := reader.bytes.slice(offset,mini(offset+4096,reader.bytes.size()))
		var frame: PackedByteArray = source.frame_message(3,nonce,hash,offset,span)
		var decoded: Dictionary = cache.unframe_message(frame)
		check(frame.size() <= 4160 and decoded.ok and decoded.offset == offset and decoded.body == span,"native data message fits the unchanged session frame budget")
		check(cache.append_span(decoded.digest,decoded.offset,decoded.body),"native bounded span advances exact sequential cache bytes")
	check(cache.finish_record(hash) and cache.read_named_product("root") == reader.bytes,"native span assembly publishes exact canonical product bytes")
	check(cache.read_named_product("unknown").is_empty(),"named product index cannot resolve an undeclared key")
	for kind in [2,4,5]:
		var control: PackedByteArray = source.frame_message(kind,nonce,hash,8197,PackedByteArray())
		check(cache.unframe_message(control).ok and not cache.unframe_message(control + PackedByteArray([1])).ok,"native request/ack/end controls reject trailing payload")
	check(source.frame_message(1,nonce,hash,4*1024*1024,PackedByteArray([1])).is_empty(),"manifest data cannot exceed the fixed manifest bound")
	check(source.frame_message(3,nonce,hash,-1,PackedByteArray([1])).is_empty() and source.frame_message(3,nonce,hash,0,PackedByteArray()).is_empty(),"negative offsets and empty data messages fail closed")
	nonce.fill(0)
	check(source.frame_message(3,nonce,hash,0,PackedByteArray([1])).is_empty() and not cache.unframe_message(PackedByteArray([1])).ok,"zero nonce and truncated messages are rejected")
	source.close(); cache.close()
	check(source.source_manifest().is_empty() and source.read_source_record(hash).is_empty(),"source retirement releases all reader capabilities")

const Adapter = preload("res://addons/addon_network_peer/network_peer.gd")
const Dispatch = preload("res://addons/tf_runtime/engine/command_dispatch.gd")
func wait_until(predicate: Callable) -> bool:
	var deadline := Time.get_ticks_msec()+5000
	while not predicate.call() and Time.get_ticks_msec() < deadline: await process_frame
	return predicate.call()
func stream_port() -> void:
	GDExtensionManager.load_extension("res://addons/tf_runtime/tf_runtime.gdextension")
	var legacy: RefCounted = ClassDB.instantiate("NativeReplication")
	check(legacy.configure(2,128*1024) and legacy.stats().peer_credit_bytes == 12288 and legacy.stats().global_credit_bytes == 24576,"default native session retains the original credit profile")
	check(not legacy.configure_credit_window(8192,128*1024) and legacy.configure_credit_window(64*1024,128*1024) and not legacy.configure_credit_window(64*1024,128*1024),"larger burst is explicit, bounded and configured once before peer admission")
	var probe := PacketPeerUDP.new(); probe.bind(0,"127.0.0.1"); var port_number := probe.get_local_port(); probe.close()
	var host: RefCounted = Adapter.new(); var client: RefCounted = Adapter.new()
	var owner := RefCounted.new(); var remote := RefCounted.new(); var provider := RefCounted.new()
	var dispatch := Dispatch.new(); var client_dispatch := Dispatch.new()
	host.activate(); client.activate()
	check(host.acquire_session(owner,dispatch,2,4*1024*1024) and client.acquire_session(remote,client_dispatch,2,4*1024*1024),"public bootstrap uses the existing physical session owner")
	check(host.configure_session_credit(owner,64*1024,128*1024) and not host.configure_session_credit(remote,64*1024,128*1024),"only the actual owner may opt into bulk credits before opening")
	check(host.start_server(root,port_number),"real ENet stream fixture starts")
	var token: String = host.grant(42)
	check(client.start_client(root,port_number,token) and await wait_until(func() -> bool: return client.connected()),"real ENet stream fixture admits a physical peer")
	if not client.connected(): client.stop(); host.stop(); return
	var peer: int = host._peers.keys()[0]; var constants: Dictionary = host.session_constants()
	var outgoing: RefCounted = host.create_stream_port(owner,provider,31)
	var incoming: RefCounted = client.create_stream_port(remote,provider,31)
	check(outgoing != null and incoming != null and outgoing.connected() and incoming.connected(),"raw world stream shares the admitted session without a document actor")
	check(outgoing._socket == null and incoming._socket == null and incoming._pump == null and incoming.actor == 0,"raw stream allocates no second socket, pump or player role")
	var received: Array = []; var inputs: Array = []
	incoming.session_packet.connect(func(_peer: int,packet: Dictionary): received.append(packet.body))
	host.session_packet.connect(func(_peer: int,packet: Dictionary): inputs.append(packet.body))
	var data := PackedByteArray(); data.resize(4160); data.fill(73)
	check(outgoing.send_stream(peer,constants.BULK,1,data) and client.send_session(1,constants.INTENT,constants.INPUT,9,1,PackedByteArray([17]),9),"bounded world data and current input use independent existing lanes")
	check(await wait_until(func() -> bool:
		client.send_session(1,constants.INTENT,constants.INPUT,9,1,PackedByteArray([17]),9)
		return not received.is_empty() and not inputs.is_empty()),"raw bulk and live input both progress over one real ENet connection")
	check(received.size() == 1 and received[0] == data and inputs[0] == PackedByteArray([17]),"raw stream preserves exact opaque bytes and independent input")
	check(not host.configure_session_credit(owner,64*1024,128*1024) and not outgoing.send_stream(peer,constants.MOTION,2,data),"active session credit changes and raw motion-lane misuse are refused")
	check(host.release_domain_port(owner,31) and host.connected() and host.create_stream_port(owner,provider,31) == null,"stream retirement leaves the physical session running and never reuses its epoch ID")
	check(incoming.send_stream(1,constants.CONTROL,2,PackedByteArray([9])),"late in-flight retired stream packet can reach the parent")
	await process_frame; await process_frame
	check(host.connected() and client.connected(),"late retired stream packet cannot disconnect or recreate the game")
	client.stop(); host.stop()
	check(client.release_session(remote) and host.release_session(owner),"world stream teardown releases the original native transport lease")
	dispatch.close(); client_dispatch.close()
	await process_frame

func structure_products(models: bool) -> void:
	GDExtensionManager.load_extension("res://addons/structures/structures.gdextension")
	var label := "models" if models else "blocks"
	var geometry: Node3D = ClassDB.instantiate("NativeStaticBatch" if models else "NativeBlockWorld")
	var source: RefCounted = ClassDB.instantiate("NativeModelRegionStore" if models else "NativeBlockRegionStore")
	var source_path := ProjectSettings.globalize_path("user://coop_structure_%s_%d" % [label,OS.get_process_id()])
	var asset := "test/coop_asset"
	if models:
		geometry.configure_collision_only(); geometry.configure_asset(asset,BoxMesh.new())
		geometry.upsert_instances(PackedInt64Array([1,2]),PackedFloat32Array([1,0,0,1,0,1,0,0,0,0,1,0, 1,0,0,-1,0,1,0,0,0,0,1,0]))
	else:
		check(geometry.set_cells(PackedInt32Array([1,1,1,1,129,1,1,2])),"ordinary native block fixture")
	var raw: PackedByteArray = geometry.capture_snapshot()
	check(DirAccess.make_dir_recursive_absolute(source_path) == OK,"owned "+label+" test directory created before opening existing-store API")
	var opened: Dictionary = source.open_store(source_path,asset) if models else source.open_store(source_path)
	check(opened.ok,"real native "+label+" source opens independently")
	if not opened.ok: geometry.free(); return
	var published: Dictionary = source.publish_snapshot(raw) if models else source.publish_block_snapshot(raw)
	var pinned: Dictionary = source.pin_checkpoint()
	check(published.ok and pinned.ok,"actual "+label+" owner publishes and pins canonical source")
	if not pinned.ok: source.close(); geometry.free(); return
	var pin: PackedByteArray = pinned.checkpoint
	var keys: PackedInt32Array = source.list_regions()
	check(keys.size() == 6,"native "+label+" fixture has two different regions")
	if keys.size() != 6: source.close(); geometry.free(); return
	var near := Vector3i(keys[0],keys[1],keys[2]); var far := Vector3i(keys[3],keys[4],keys[5])
	var exported: Dictionary = source.session_records(pin,near,near)
	check(exported.ok,"actual "+label+" owner exports retained catalog and payload products")
	if not exported.ok: source.close(); geometry.free(); return
	var products: Array = exported.records.duplicate(); products.append(descriptor("root",pin,3))
	var cache: RefCounted = ClassDB.instantiate("NativeSessionWorld")
	var manifest: PackedByteArray = cache.encode_manifest(sha(("native "+label+" public fixture").to_utf8_buffer()),3,11,products)
	var path := ProjectSettings.globalize_path("user://coop_%s_%d.session-cache" % [label,OS.get_process_id()])
	check(cache.open_cache(path,manifest,2*1024*1024) and cache.import_record(pin),"bounded "+label+" CAS imports declared root")
	for product: Dictionary in exported.records:
		var payload: PackedByteArray = source.read_session_record(pin,product.digest)
		check(sha(payload) == product.digest and payload.size() == product.bytes,"native "+label+" descriptor derives its exact content hash without another serializer")
		if product.flags & 1: check(cache.import_record(payload),"critical "+label+" product imports")
	var view: RefCounted = ClassDB.instantiate("NativeModelRegionStore" if models else "NativeBlockRegionStore")
	var admitted: Dictionary = view.open_public_generation(cache,asset,pin) if models else view.open_public_generation(cache,pin)
	check(admitted.ok and view.checkpoint_regions(pin) == source.checkpoint_regions(pin),"public "+label+" native catalog retains exact region checksums and generation")
	check(view.read_region(near) == source.read_region(near),"downloaded "+label+" packet reconstructs original canonical bytes")
	check(not view.read_region(far).ok,"missing "+label+" product stays unavailable rather than becoming an empty region")
	check(not view.publish_region(source.read_region(near).bytes,source.checksum(near)).ok,"public "+label+" reader rejects host storage mutation")
	if models:
		var metadata: Dictionary = view.read_metadata(pin)
		check(metadata.ok and metadata.metadata == source.read_metadata(pin).metadata and metadata.regions_read == 0,"public model metadata uses canonical owner product without downloading distant placements")
	for product: Dictionary in exported.records:
		check(cache.import_record(source.read_session_record(pin,product.digest)),"remaining "+label+" product installs on demand")
	check(view.read_region(far) == source.read_region(far),"late "+label+" region matches the pinned host")
	var restored: Dictionary = view.read_checkpoint(pin) if models else view.read_block_checkpoint(pin)
	check(restored.ok and restored["snapshot" if models else "blocks"] == raw,"public "+label+" products restore exact complete native snapshot")
	view.close(); cache.close(); source.close(); geometry.free()

func compound_products() -> void:
	GDExtensionManager.load_extension("res://addons/tf_runtime/tf_runtime.gdextension")
	var path := ProjectSettings.globalize_path("user://coop_compound_%d.trw" % OS.get_process_id())
	var codec: RefCounted = ClassDB.instantiate("NativeStructuresSnapshot")
	var asset := "test/coop_compound"
	codec.configure_assets(PackedStringArray([asset]))
	var blocks: Node3D = ClassDB.instantiate("NativeBlockWorld")
	blocks.set_cells(PackedInt32Array([1,1,1,1,129,1,1,2]))
	var model: Node3D = ClassDB.instantiate("NativeStaticBatch")
	model.configure_collision_only(); model.configure_asset(asset,BoxMesh.new())
	model.upsert_instances(PackedInt64Array([1,2]),PackedFloat32Array([1,0,0,1,0,1,0,0,0,0,1,0, 1,0,0,129,0,1,0,0,0,0,1,0]))
	var resident: PackedByteArray = codec.encode(blocks.capture_snapshot(),{asset:model.capture_snapshot()})
	var raw: RefCounted = ClassDB.instantiate("NativeWorldArchive")
	var writer: RefCounted = ClassDB.instantiate("NativeRegionWorldArchive")
	check(writer.configure(raw,codec,true,true) and writer.acquire(path),"tiny native compound fixture owns canonical root and sidecars")
	check(writer.publish(path,raw.encode({"terrain":PackedByteArray([42]),"structures":resident})) == OK,"real compound publisher writes block/model checkpoints")
	writer.release()
	var source: RefCounted = ClassDB.instantiate("NativeRegionWorldArchive")
	check(source.configure(raw,codec,true,true) and source.acquire_view(path),"native compound source pins immutable world generation")
	var root: PackedByteArray = source.read(path)
	var exported: Dictionary = source.session_records(Vector3i.ZERO,Vector3i.ZERO,16384)
	check(exported.ok and exported.records.size() == 7,"compound owner discovers actual child catalogs, metadata and region products")
	if not exported.ok: source.release(); blocks.free(); model.free(); return
	var distant: Dictionary = source.session_records(Vector3i(128,0,0),Vector3i(130,2,2),16384)
	var required_regions := 0
	for product: Dictionary in distant.get("records",[]):
		if product.codec.ends_with(".region") and product.flags & 1: required_regions += 1
	check(distant.ok and required_regions == 2,"compound world bounds use each native block/model quantizer without a duplicate transport size table")
	check(not source.session_records(Vector3i.ZERO,Vector3i.ZERO,1).ok,"compound metadata obeys caller's record budget without publishing a partial source map")
	var records: Array = exported.records.duplicate(); records.append(descriptor("root",root,3))
	var cache: RefCounted = ClassDB.instantiate("NativeSessionWorld")
	var manifest: PackedByteArray = cache.encode_manifest(sha("compound public fixture".to_utf8_buffer()),4,12,records)
	var directory := ProjectSettings.globalize_path("user://coop_compound_%d.session-cache" % OS.get_process_id())
	check(cache.open_cache(directory,manifest,2*1024*1024) and cache.root_archive_path().is_empty(),"public root is unavailable before its verified record arrives")
	check(cache.import_record(root),"public compound root imports into owned content cache")
	for product: Dictionary in exported.records:
		if product.flags & 1: check(cache.import_record(source.read_session_record(product.digest)),"compound critical product imports from actual native child owner")
	var client_raw: RefCounted = ClassDB.instantiate("NativeWorldArchive")
	var view: RefCounted = ClassDB.instantiate("NativeRegionWorldArchive")
	check(view.configure(client_raw,codec,true,true) and view.configure_public_cache(cache),"public cache binds once at compound native reader boundary")
	check(not view.acquire(path),"configured public reader cannot acquire a host writer")
	check(view.acquire_view(cache.root_archive_path(),cache.state().root_digest),"native compound reader opens cached root with negotiated digest and no host sidecar directories")
	var decoded: Dictionary = view.decode(root)
	check(decoded.ok and decoded.sections.structures == source.decode(root).sections.structures,"normal native bootstrap decoder produces identical canonical metadata before distant data arrives")
	var pin: PackedByteArray = codec.decode_reference(raw.decode(root).sections.structures).checkpoint
	var far := Vector3i(2,0,0)
	var expected: PackedByteArray = blocks.capture_region(far).slice(-32)
	check(not view.read_storage_region(far,expected,pin).ok,"compound reader preserves missing-region refusal")
	var model_pin:=PackedByteArray()
	for product:Dictionary in exported.records:
		if product.codec=="model.catalog":model_pin=product.digest
	var model_far:=Vector3i(4,0,0)
	var model_expected:PackedByteArray=model.capture_region(model_far).slice(-32)
	check(view.start_region_reads(8,16*1024*1024),"public compound view starts its real bounded asynchronous block/model reader")
	check(view.request_checkpoint_region_read(far,expected,pin,7)==0 and view.request_model_checkpoint_region_read(asset,model_far,model_expected,model_pin,7)==0,"pending public products defer asynchronous residency without false checkpoint-read failures")
	for product: Dictionary in exported.records:
		check(cache.import_record(source.read_session_record(product.digest)),"compound background product imports without raw save or directory copy")
	var result: Dictionary = view.read_storage_region(far,expected,pin)
	check(result.ok and result.bytes == source.read_storage_region(far,expected,pin).bytes,"normal compound regional reader consumes exact late cached packet")
	var block_ticket:int=view.request_checkpoint_region_read(far,expected,pin,7)
	var model_ticket:int=view.request_model_checkpoint_region_read(asset,model_far,model_expected,model_pin,7)
	var seen:Dictionary={}
	for frame in 120:
		for row:Dictionary in view.poll_region_reads(8):seen[row.ticket]=row
		for row:Dictionary in view.poll_model_region_reads(8):seen[row.ticket]=row
		if seen.size()==2:break
		await process_frame
	check(block_ticket>0 and model_ticket>0 and seen.size()==2,"exact arriving public products resume normal asynchronous block and model admission")
	check(seen.get(block_ticket,{}).get("checkpoint_verified",false) and seen.get(model_ticket,{}).get("checkpoint_verified",false),"resumed public residency retains strict checkpoint verification for both native families")
	check(view.publish(cache.root_archive_path(),root) != OK and source.read(path) == root,"client publication denied and original pinned host root preserved")
	view.release(); source.release(); cache.close()
	var legacy := path+".legacy.trw"
	check(raw.acquire(legacy) and raw.publish(legacy,raw.encode({"terrain":PackedByteArray([42]),"structures":resident})) == OK,"legacy self-contained native compound fixture published without regional conversion")
	raw.release()
	check(source.acquire_view(legacy) and source.session_records(Vector3i.ZERO,Vector3i.ZERO,16384).get("records",[false]).is_empty(),"legacy inline native source needs no invented sidecar products")
	check(source.decode(source.read(legacy)).get("sections",{}).get("structures") == resident,"legacy native compound decoding remains byte-identical")
	source.release(); blocks.free(); model.free()

func water_products(generated: bool) -> void:
	GDExtensionManager.load_extension("res://addons/volumetric_water/volumetric_water.gdextension")
	var label := "generated" if generated else "edited"
	var original: PackedByteArray = packet(125000)
	var source: RefCounted = ClassDB.instantiate("NativeWaterRegionStore")
	var source_path := ProjectSettings.globalize_path("user://coop_water_%s_%d" % [label,OS.get_process_id()])
	check(source.open_store(source_path),"owned "+label+" water fixture opens")
	var component: PackedByteArray = source.pack_generated_snapshot(original) if generated else source.publish_water_snapshot(original)
	check(not component.is_empty() and source.expand_water_snapshot(component) == original,"original native "+label+" decoder establishes canonical fixture bytes")
	var exported: Dictionary = source.session_records(component,16384)
	check(exported.ok and exported.records.size() == 2,"native "+label+" water owner exposes index and independent compressed region")
	if not exported.ok: source.close(); return
	check(not source.session_records(component,1).ok,"water source record budget rejects before partial publication")
	var records: Array = exported.records.duplicate(); records.append(descriptor("root",component,3))
	var cache: RefCounted = ClassDB.instantiate("NativeSessionWorld")
	var manifest: PackedByteArray = cache.encode_manifest(sha((label+" water public fixture").to_utf8_buffer()),5,13,records)
	var directory := ProjectSettings.globalize_path("user://coop_water_%s_%d.session-cache" % [label,OS.get_process_id()])
	check(cache.open_cache(directory,manifest,2*1024*1024) and cache.import_record(component),"bounded "+label+" water cache imports root")
	var body := {}; var wire := PackedByteArray()
	for product: Dictionary in exported.records:
		var payload: PackedByteArray = source.read_session_record(component,product.digest)
		check(payload.size() == product.bytes and sha(payload) == product.digest,"actual "+label+" water product matches declared native content hash")
		if product.codec.ends_with("_index"): check(cache.import_record(payload),"native water index imports before region data")
		else: body = product; wire = payload
	var view: RefCounted = ClassDB.instantiate("NativeWaterRegionStore")
	check(view.open_public_view(cache) and view.expand_water_snapshot(component).is_empty() and not cache.state().critical_ready,"missing "+label+" water region cannot become empty or partially ready water")
	check(cache.import_record(wire),"compressed "+label+" water region installs independently of packed neighbours")
	var restored: PackedByteArray = view.expand_water_snapshot(component)
	var water: RefCounted = ClassDB.instantiate("NativeRegionalWater")
	check(restored == original and water.restore_snapshot(restored) and water.statistics().water_ml == 125000,"public "+label+" water retains exact quantities, contacts, ownership and canonical snapshot bytes")
	check(not view.publish_region(Vector3i(1,9,250),original).ok and not view.open_store(source_path),"public water reader cannot publish into host storage")
	var damaged := wire.duplicate(); damaged[0] ^= 1
	var file := FileAccess.open(directory.path_join(body.digest.hex_encode()),FileAccess.WRITE); file.store_buffer(damaged); file.close()
	check(view.expand_water_snapshot(component).is_empty(),"corrupt "+label+" water cache fails closed before applying quantities")
	check(cache.import_record(wire) and view.expand_water_snapshot(component) == original,"corrupt owned water cache repairs through canonical retransfer")
	view.close(); cache.close()
	check(cache.open_cache(directory,manifest,2*1024*1024),"warm "+label+" cache reopens")
	for product: Dictionary in records:
		var payload: PackedByteArray = component if product.key == "root" else source.read_session_record(component,product.digest)
		check(cache.import_record(payload),"warm water product revalidates without another host save")
	check(view.open_public_view(cache) and view.expand_water_snapshot(component) == original,"fresh native water view restores exact cached data")
	if generated:generated_source_spans(source,source_path,component,body,wire)
	check(source.session_records(original,16384).get("records",[false]).is_empty(),"legacy inline water needs no invented products")
	var catalog: PackedByteArray = ClassDB.instantiate("NativeLakeCatalog").encode([])
	check(source.session_records(catalog,16384).get("records",[false]).is_empty(),"legacy lake catalog remains self contained")
	check(not source.session_records(PackedByteArray([1,2,3]),16384).ok,"invalid water root cannot publish product metadata")
	view.close(); cache.close(); source.close()

func generated_source_spans(source:RefCounted,directory:String,reference:PackedByteArray,product:Dictionary,expected:PackedByteArray)->void:
	var names:Array=[]
	for name:String in DirAccess.get_files_at(directory):
		if name.ends_with(".wpack"):names.append(name)
	check(names.size()==1,"generated span safety uses only the owned single-pack component fixture")
	if names.size()!=1:return
	var path:String=directory.path_join(names[0]);var original:=FileAccess.get_file_as_bytes(path)
	var corrupt:=original.duplicate();corrupt[0]^=1
	var file:=FileAccess.open(path,FileAccess.WRITE);file.store_buffer(corrupt);file.close()
	check(source.read_session_record(reference,product.digest).is_empty(),"changed advertised compressed bytes refuse after metadata admission and an earlier valid read")
	file=FileAccess.open(path,FileAccess.WRITE);file.store_buffer(original.slice(0,original.size()-1));file.close()
	check(source.read_session_record(reference,product.digest).is_empty(),"truncated source pack refuses a bounded region span")
	file=FileAccess.open(path,FileAccess.WRITE);file.store_buffer(original);file.close()
	check(source.read_session_record(reference,product.digest)==expected,"restored source product revalidates the complete advertised hash")
	var base:RefCounted=ClassDB.instantiate("NativeWaterRegionStore");var overlay:RefCounted=ClassDB.instantiate("NativeWaterRegionStore")
	check(base.open_view(directory) and overlay.open_overlay(directory+"_source_span_overlay",base,true),"generated source span opens a normal owned overlay over an immutable water base")
	check(overlay.session_records(reference,16384).get("ok",false) and overlay.read_session_record(reference,product.digest)==expected,"bounded source span resolves the inherited pack without copying or publishing it")
	check(DirAccess.get_files_at(directory+"_source_span_overlay").size()==1,"inherited source span leaves only the overlay lease and no copied pack")
	overlay.close();base.close()
