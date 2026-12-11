# SPDX-License-Identifier: 0BSD
extends SceneTree
## Read-only source I/O control. This subset does not qualify the five paired
## session/frame/fairness/action-view measurements required by M07.
var assertions:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	assertions+=1
	if not ok:failures+=1
	print("PASS " if ok else "FAIL ",label)
func run()->void:
	var path:=""
	var compression:=false
	var census:=false
	for argument:String in OS.get_cmdline_user_args():
		if argument.begins_with("--source-world="):path=argument.trim_prefix("--source-world=")
		if argument=="--transport-compression":compression=true
		if argument=="--water-window-census":census=true
	check(path.is_absolute_path() and path.ends_with(".trw"),"source-cost control requires an explicit existing world, never generation or a world copy")
	if failures:quit(1);return
	GDExtensionManager.load_extension("res://addons/world_runtime/world_runtime.gdextension")
	GDExtensionManager.load_extension("res://addons/volumetric_water/volumetric_water.gdextension")
	var archive:RefCounted=ClassDB.instantiate("NativeWorldArchive")
	check(archive.acquire_view(path),"existing compound generation opens through the immutable native owner")
	if failures:quit(1);return
	var root:Dictionary=archive.decode(archive.read(path))
	check(root.get("ok",false) and root.sections.get("volumetric_water") is PackedByteArray,"actual native compound decoder supplies its canonical water reference")
	if failures:archive.release();quit(1);return
	var reference:PackedByteArray=root.sections.volumetric_water
	var source:RefCounted=ClassDB.instantiate("NativeWaterRegionStore")
	check(source.open_view(path+".water"),"source-cost fixture opens only a read-only water generation")
	if failures:archive.release();quit(1);return
	var exported:Dictionary=source.session_records(reference,16384)
	check(exported.get("ok",false),"real native source authenticates and enumerates its advertised products")
	if failures:source.close();archive.release();quit(1);return
	var products:Array=exported.records.filter(func(product:Dictionary):return product.codec=="water.generated_region.zstd")
	products.sort_custom(func(a:Dictionary,b:Dictionary):return a.key<b.key)
	check(products.size()>=128,"source-cost fixture contains enough generated products for a bounded network-order read sample")
	if failures:source.close();archive.release();quit(1);return
	var payload_bytes:=0;var exact:=true;var started:=Time.get_ticks_usec()
	var sample:Array[PackedByteArray]=[]
	for product:Dictionary in products.slice(0,128):
		var bytes:PackedByteArray=source.read_session_record(reference,product.digest)
		var digest:=HashingContext.new();digest.start(HashingContext.HASH_SHA256);digest.update(bytes)
		exact=exact and bytes.size()==product.bytes and digest.finish()==product.digest
		payload_bytes+=bytes.size()
		if compression:sample.append(bytes)
	var stats:Dictionary=source.index_stats();var elapsed:=Time.get_ticks_usec()-started
	print("WATER_SOURCE_COST ",JSON.stringify({"products":128,"payload_bytes":payload_bytes,"source_read_bytes":stats.session_read_bytes,"retained_pack_bytes":stats.session_pack_cache_bytes,"elapsed_usec":elapsed}))
	check(exact and stats.session_record_reads==128,"network-order reads retain every exact native advertised product hash and length")
	check(stats.session_read_bytes<=payload_bytes,"source reads only the advertised product bytes rather than re-reading packed neighbours")
	check(stats.session_pack_cache_bytes==0,"session source retains no full generated-water pack buffer")
	check(source.read_session_record(reference,PackedByteArray()).is_empty(),"unadvertised source identity still fails closed")
	if compression:transport_compression(sample)
	if census:window_census(source)
	source.close();archive.release()
	print("COOP_COST assertions=",assertions," failures=",failures," scope=source-read-only;paired-session-costs-unqualified")
	quit(0 if failures==0 else 1)

func window_census(source:RefCounted)->void:
	# Representative protected-island town windows, not a claim that the actual
	# scene/mesh/collider can enter with only these overlapping records.
	var before:Dictionary=source.index_stats();var windows:Array=[]
	for radius:float in [64.0,128.0,256.0,512.0]:
		var bounds:=AABB(Vector3(793-radius,0,907-radius),Vector3(radius*2,256,radius*2))
		var facts:Dictionary=source.inspect_session_window(bounds)
		check(facts.get("ok",false) and facts.current_required_bytes==facts.bytes and facts.spatial_lower_bound_bytes<=facts.current_required_bytes,"native representative water-window census preserves complete current admission at radius "+str(radius))
		facts["radius"]=radius;windows.append(facts)
	check(source.index_stats()==before,"window census performs no extra native source reads")
	print("WATER_SOURCE_WINDOWS ",JSON.stringify({"scope":"read-only spatial byte lower bounds; hydration/collider/readiness unqualified","center_xz":[793,907],"windows":windows}))

func transport_compression(sample:Array[PackedByteArray])->void:
	# Read-only diagnostic of existing compressed products. No transport,
	# native water/cache representation or accepted readiness is changed.
	var bytes:=PackedByteArray()
	for product:PackedByteArray in sample:bytes.append_array(product)
	check(not bytes.is_empty() and bytes.size()<=1024*1024,"compression diagnostic retains at most1MiB of actual advertised compressed water products")
	if bytes.is_empty() or bytes.size()>1024*1024:return
	for batch_size:int in [64*1024,256*1024]:
		var compressed_bytes:=0;var encode_us:=0;var decode_us:=0;var exact:=true
		for offset in range(0,bytes.size(),batch_size):
			var original:PackedByteArray=bytes.slice(offset,mini(offset+batch_size,bytes.size()))
			var started:=Time.get_ticks_usec();var compressed:PackedByteArray=original.compress(FileAccess.COMPRESSION_ZSTD)
			encode_us+=Time.get_ticks_usec()-started;compressed_bytes+=compressed.size()
			started=Time.get_ticks_usec();var restored:PackedByteArray=compressed.decompress(original.size(),FileAccess.COMPRESSION_ZSTD)
			decode_us+=Time.get_ticks_usec()-started;exact=exact and restored==original
		check(exact,"bounded compression sample restores exact original advertised bytes, batch=%d"%batch_size)
		print("WATER_TRANSPORT_COMPRESSION ",JSON.stringify({"batch_bytes":batch_size,"sample_bytes":bytes.size(),"compressed_bytes":compressed_bytes,"encode_us":encode_us,"decode_us":decode_us,"scope":"single read-only sample; not whole-world wire/performance qualification"}))
