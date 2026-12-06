# SPDX-License-Identifier: 0BSD
extends SceneTree
var failures := 0
var assertions := 0
func _initialize() -> void: call_deferred("run")
func check(ok: bool,label: String) -> void:
	assertions += 1
	if not ok: failures += 1
	print("PASS " if ok else "FAIL ",label)
func sha(bytes: PackedByteArray) -> PackedByteArray:
	var hash := HashingContext.new(); hash.start(HashingContext.HASH_SHA256); hash.update(bytes); return hash.finish()
class Products:
	extends RefCounted
	var values := {}
	var calls := 0
	func read(hash: PackedByteArray) -> PackedByteArray:
		calls += 1; return values.get(hash.hex_encode(),PackedByteArray())
class HeldReader extends RefCounted:
	var entered:=Semaphore.new()
	var release:=Semaphore.new()
	var bytes:=PackedByteArray([31,4,7])
	func read(_hash: PackedByteArray) -> PackedByteArray:
		entered.post(); release.wait(); return bytes
func cache_publication_cost()->void:
	# Time only real verified cache completion, separately from transport and
	# scene work. This is diagnostic evidence, not a frame/device acceptance.
	var values:=Products.new();var rows:Array=[]
	for i in 128:
		var bytes:=PackedByteArray();bytes.resize(2048+i);bytes.fill(i)
		values.values[sha(bytes).hex_encode()]=bytes
		rows.append(descriptor("root" if i==0 else "region/%03d"%i,bytes,3 if i==0 else 1))
	var source:RefCounted=ClassDB.instantiate("NativeSessionWorld")
	check(source.prepare_source(sha("cache publication cost".to_utf8_buffer()),1,0,[{"reader":values.read,"records":rows}]),"cache publication diagnostic uses128 original actual native products")
	var directory:=ProjectSettings.globalize_path("user://coop_publication_%d.session-cache"%OS.get_process_id())
	var pair:=connect_pair(source,directory,32);var sender:RefCounted=pair[0];var receiver:RefCounted=pair[1]
	check(sender.configure_input_window(Bridge.MAX_JOBS,Bridge.MAX_INPUT_BYTES) and receiver.configure_input_window(Bridge.MAX_JOBS,Bridge.MAX_INPUT_BYTES),"cache publication diagnostic preserves the real worker job/byte profile")
	var samples:Array[int]=[];var valid:=true;var end_frames:=0;var start:=Time.get_ticks_usec()
	for tick in 10000:
		for frame:PackedByteArray in sender.drain():
			var end:bool=frame.decode_u16(6)==5
			if end:end_frames+=1
			if frame.decode_u16(6)==3:end=frame.decode_u64(56)+frame.size()-64==values.values[frame.slice(24,56).hex_encode()].size()
			var begin:=Time.get_ticks_usec()
			valid=receiver.receive(frame) and valid
			if end:samples.append(Time.get_ticks_usec()-begin)
		for frame:PackedByteArray in receiver.drain():valid=sender.receive(frame) and valid
		if receiver.state().ready and sender.state().pending_records==0:break
	var elapsed:=Time.get_ticks_usec()-start;samples.sort();var total:=0
	for sample:int in samples:total+=sample
	print("CACHE_PUBLICATION_COST ",JSON.stringify({"products":samples.size(),"end_total_us":total,"end_median_us":samples[samples.size()/2] if not samples.is_empty() else 0,"end_p95_us":samples[int(samples.size()*.95)] if not samples.is_empty() else 0,"all_us":elapsed}))
	check(valid and samples.size()==128 and receiver.state().ready,"every timed native completion follows exact full-product verification and publication")
	check(end_frames==0,"ordinary complete products verify from the final data span without an extra end-frame round trip")
	var manifest:PackedByteArray=source.source_manifest();sender.close();receiver.close()
	var fresh:RefCounted=ClassDB.instantiate("NativeSessionWorld")
	var restored:bool=fresh.open_cache(directory,manifest,4*1024*1024)
	for row:Dictionary in rows:
		var probe:Dictionary=fresh.probe_record(row.digest) if restored else {}
		restored=restored and probe.get("ready",false) and fresh.read_named_product(row.key)==values.values[row.digest.hex_encode()]
	check(restored and fresh.state().complete,"fresh native owners revalidate every timed published product and restore exact bytes")
	fresh.close();source.close()
func delayed_product_pipeline()->void:
	# A deterministic delayed native pipe isolates scheduling from OS/network
	# noise. Real ENet cold admission remains a separate required proof.
	var values:=Products.new();var rows:Array=[]
	for i in 128:
		var bytes:=PackedByteArray();bytes.resize(2048+i);bytes.fill(i)
		values.values[sha(bytes).hex_encode()]=bytes
		rows.append(descriptor("root" if i==0 else "region/%03d"%i,bytes,3 if i==0 else 1))
	var source:RefCounted=ClassDB.instantiate("NativeSessionWorld")
	check(source.prepare_source(sha("delayed native product pipeline".to_utf8_buffer()),1,0,[{"reader":values.read,"records":rows}]),"delayed native pipeline uses128 actual canonical small products")
	var directory:=ProjectSettings.globalize_path("user://coop_pipeline_%d.session-cache"%OS.get_process_id())
	var pair:=connect_pair(source,directory,33);var sender:RefCounted=pair[0];var receiver:RefCounted=pair[1]
	check(sender.configure_input_window(Bridge.MAX_JOBS,Bridge.MAX_INPUT_BYTES) and receiver.configure_input_window(Bridge.MAX_JOBS,Bridge.MAX_INPUT_BYTES),"delayed native pipeline preserves the64-job/256KiB worker profile")
	var down:Array=[];var up:Array=[];var down_bytes:=0;var up_bytes:=0;var peak_messages:=0;var peak_bytes:=0;var valid:=true;var rounds:=0;var idle_rounds:=0
	for tick in 10000:
		rounds=tick+1
		while not down.is_empty() and down[0].due<=tick:
			var entry:Dictionary=down.pop_front();down_bytes-=entry.frame.size();valid=receiver.receive(entry.frame) and valid
		while not up.is_empty() and up[0].due<=tick:
			var entry:Dictionary=up.pop_front();up_bytes-=entry.frame.size();valid=sender.receive(entry.frame) and valid
		var batch:Array=sender.drain()
		if batch.is_empty() and sender.state().pending_records>0 and sender.state().inflight_bytes<65536:idle_rounds+=1
		for frame:PackedByteArray in batch:down.append({"due":tick+3,"frame":frame});down_bytes+=frame.size()
		for frame:PackedByteArray in receiver.drain():up.append({"due":tick+3,"frame":frame});up_bytes+=frame.size()
		peak_messages=maxi(peak_messages,maxi(down.size(),up.size()));peak_bytes=maxi(peak_bytes,maxi(down_bytes,up_bytes))
		if not valid or peak_messages>Bridge.MAX_JOBS or peak_bytes>Bridge.MAX_INPUT_BYTES:break
		if receiver.state().ready and sender.state().pending_records==0 and down.is_empty() and up.is_empty():break
	print("DELAYED_PRODUCT_PIPELINE ",JSON.stringify({"rounds":rounds,"low_byte_credit_idle_rounds":idle_rounds,"peak_messages":peak_messages,"peak_bytes":peak_bytes,"products":128}))
	check(valid and receiver.state().ready and sender.state().pending_records==0,"delayed native pipe completes all products and explicit verified acknowledgements")
	check(peak_messages<=Bridge.MAX_JOBS and peak_bytes<=Bridge.MAX_INPUT_BYTES,"both delayed directions fit the unchanged real worker job and byte ceilings")
	var exact:=true
	for row:Dictionary in rows:exact=exact and receiver.cache().read_named_product(row.key)==values.values[row.digest.hex_encode()]
	check(exact,"delayed native pipeline publishes exact canonical product bytes")
	sender.close();receiver.close();source.close()
func complete_prefix_resume()->void:
	# A crash may leave every byte in.part before the product was verified and
	# renamed. Wire3 must still verify that prefix through its explicit END path.
	var values:=Products.new();var bytes:=PackedByteArray();bytes.resize(8193);bytes.fill(52)
	var hash:=sha(bytes);values.values[hash.hex_encode()]=bytes
	var source:RefCounted=ClassDB.instantiate("NativeSessionWorld")
	check(source.prepare_source(sha("complete unpublished prefix".to_utf8_buffer()),1,0,[{"reader":values.read,"records":[descriptor("root",bytes,3)]}]),"complete-prefix resume binds actual canonical source metadata")
	var directory:=ProjectSettings.globalize_path("user://coop_complete_prefix_%d.session-cache"%OS.get_process_id())
	for corrupt:bool in [false,true]:
		var path:=directory.replace(".session-cache","_corrupt.session-cache") if corrupt else directory
		var cache:RefCounted=ClassDB.instantiate("NativeSessionWorld")
		var opened:bool=cache.open_cache(path,source.source_manifest(),4*1024*1024)
		var written:bool=opened and cache.begin_record(hash).get("ok",false)
		var payload:=bytes.duplicate()
		if corrupt:payload[0]^=1
		for offset in range(0,payload.size(),4096):written=written and cache.append_span(hash,offset,payload.slice(offset,mini(offset+4096,payload.size())))
		check(written and not cache.state().critical_ready,"a fully written unpublished prefix stays unready before full hash verification, corrupt=%s"%corrupt)
		cache.close()
		var pair:=connect_pair(source,path,35 if corrupt else 34);var sender:RefCounted=pair[0];var receiver:RefCounted=pair[1]
		var result:=pump(sender,receiver)
		if not corrupt:
			check(result.get("ok",false) and result.data==0 and receiver.cache().read_named_product("root")==bytes,"fresh native transfer verifies an entire existing prefix with zero payload retransmission")
		else:
			check(not result.get("ok",false) and "Corrupt product completion" in receiver.state().error and receiver.cache()==null,"corrupt full-length prefix fails explicit completion and never crosses readiness")
		sender.close();receiver.close()
		if corrupt:
			pair=connect_pair(source,path,36);sender=pair[0];receiver=pair[1];result=pump(sender,receiver)
			check(result.get("ok",false) and result.data==bytes.size() and receiver.cache().read_named_product("root")==bytes,"clean reconnect replaces only the rejected unpublished prefix and restores exact canonical bytes")
			sender.close();receiver.close()
	source.close()
func metadata_catalog()->void:
	var cache:RefCounted=ClassDB.instantiate("NativeSessionWorld")
	var bytes:=PackedByteArray([31,4,7])
	var rows:Array=[descriptor("root",bytes,3)];var critical:=1
	for i in 16383:
		var flags:=1 if i%2==0 else 0;critical+=flags
		rows.append(descriptor("region/%05d"%i,bytes,flags))
	var manifest:PackedByteArray=cache.encode_manifest(sha("metadata catalog".to_utf8_buffer()),1,0,rows)
	var directory:=ProjectSettings.globalize_path("user://coop_metadata_%d.session-cache"%OS.get_process_id())
	check(cache.open_cache(directory,manifest,65536),"full16384-record catalog opens within the fixed metadata and owned-cache bounds")
	check(cache.state().missing==16384 and cache.state().critical_missing==critical,"native readiness counts logical records including shared-digest aliases")
	var timings:Array[int]=[];var observed:=0
	for sample in 5:
		var start:=Time.get_ticks_usec()
		for i in 100:observed+=int(cache.state().missing)
		timings.append(Time.get_ticks_usec()-start)
	timings.sort();print("METADATA_STATE_100_MEDIAN_US ",timings[2])
	check(observed==16384*500,"repeated metadata observations retain exact readiness without mutation")
	check(cache.import_record(bytes) and cache.state().complete and cache.state().critical_missing==0 and cache.missing_records(64).records.is_empty(),"one verified shared product satisfies every logical alias exactly once")
	var file:=FileAccess.open(directory.path_join(sha(bytes).hex_encode()),FileAccess.WRITE);file.store_buffer(PackedByteArray([1,2,3]));file.close()
	check(cache.read_product(sha(bytes)).is_empty() and cache.state().missing==16384 and cache.state().critical_missing==critical and cache.root_archive_path().is_empty(),"post-import corruption invalidates all logical aliases and their critical/root fences")
	check(cache.import_record(bytes) and cache.state().complete and cache.read_named_product("region/00000")==bytes,"repair restores all aliases using canonical bytes without replacing the cache")
	check(DirAccess.remove_absolute(directory.path_join(sha(bytes).hex_encode()))==OK and cache.read_product(sha(bytes)).is_empty() and cache.state().critical_missing==critical and cache.state().bytes==0,"a missing published product clears critical/root readiness and releases its observed byte charge once")
	cache.close()
func descriptor(key: String,bytes: PackedByteArray,flags: int) -> Dictionary:
	return {"key":key,"codec":"test.native","version":1,"flags":flags,"bytes":bytes.size(),"digest":sha(bytes)}
func transfer() -> RefCounted: return ClassDB.instantiate("NativeSessionTransfer")
func nonce(value: int) -> PackedByteArray:
	var bytes := PackedByteArray(); bytes.resize(16); bytes.fill(value); return bytes
func connect_pair(source: RefCounted,path: String,value: int = 1) -> Array:
	var host := transfer(); var client := transfer()
	check(host.configure_sender(source,nonce(value)),"pinned source configures native transfer")
	check(client.configure_receiver(path,host.offer(),nonce(value),4*1024*1024),"client configures only an admitted owned cache and public anchor")
	return [host,client]
func pump(host: RefCounted,client: RefCounted,background: bool = false) -> Dictionary:
	var messages := 0; var data := 0; var peak := 0; var pending := 0; var ok := true
	for tick in range(10000):
		var batch: Array = host.drain(); var batch_bytes := 0
		for frame: PackedByteArray in batch:
			batch_bytes += frame.size(); messages += 1
			if frame.decode_u16(6) == 3: data += frame.size()-64
			ok = client.receive(frame) and ok
		if batch.size() > 16 or batch_bytes > 65536: ok = false
		peak = maxi(peak,host.state().inflight_bytes); pending = maxi(pending,host.state().pending_records)
		for frame: PackedByteArray in client.drain(): ok = host.receive(frame) and ok
		if not host.state().error.is_empty() or not client.state().error.is_empty(): return {"ok":false,"host":host.state(),"client":client.state()}
		if client.state().ready and (not background or client.state().cache.complete) and host.state().pending_records == 0:
			return {"ok":ok,"data":data,"messages":messages,"peak":peak,"pending":pending}
	return {"ok":false,"timeout":true}
func run() -> void:
	var idle:=Bridge.Worker.new()
	idle.take(true)
	check(not idle._wake.try_wait(),"polling an empty transfer outbox leaves its I/O worker asleep")
	idle._frames=[PackedByteArray([31])]
	check(idle.take(false).frames.is_empty() and not idle._wake.try_wait(),"status reads retain queued output without scheduling idle work")
	check(idle.take(true).frames.size()==1 and idle._wake.try_wait(),"draining actual output wakes the worker to prepare its next bounded batch")
	var bridge_script: Script = Bridge
	if not bridge_script.can_instantiate(): check(false,"world transfer bridge compiles before any runtime fixture"); quit(1); return
	GDExtensionManager.load_extension("res://addons/world_runtime/world_runtime.gdextension")
	if not ClassDB.class_exists("NativeSessionTransfer"): check(false,"native transfer registers"); quit(1); return
	metadata_catalog()
	cache_publication_cost()
	delayed_product_pipeline()
	complete_prefix_resume()
	var owner: RefCounted = ClassDB.instantiate("NativeSessionWorld"); var products := Products.new(); var records: Array = []
	var root := PackedByteArray(); root.resize(2*1024*1024+31); root.fill(41)
	products.values[sha(root).hex_encode()] = root; records.append(descriptor("root",root,3))
	for i in range(70):
		var bytes := PackedByteArray(); bytes.resize(2048+i); bytes.fill(i+1)
		products.values[sha(bytes).hex_encode()] = bytes; records.append(descriptor("region/%03d" % i,bytes,1))
	var distant := PackedByteArray(); distant.resize(65537); distant.fill(99)
	products.values[sha(distant).hex_encode()] = distant; records.append(descriptor("region/distant",distant,0))
	check(owner.prepare_source(sha("scheduler fixture lineage".to_utf8_buffer()),7,123,[{"reader":products.read,"records":records}]),"source fixture exceeds one-megabyte legacy document transfer and one record window")
	var path := ProjectSettings.globalize_path("user://coop_scheduler_%d.session-cache" % OS.get_process_id())
	var pair := connect_pair(owner,path); var host: RefCounted = pair[0]; var client: RefCounted = pair[1]
	var offer: Dictionary = host.offer()
	check(offer.bytes > 2*1024*1024 and offer.count == 72 and not offer.has("records") and not offer.has("path"),"offer is a compact public native anchor without host paths or product arrays")
	check(not client.configure_receiver(path,offer,nonce(1),4*1024*1024) and client.cache() == null,"configured client cannot restart or expose an unready cache")
	var result := pump(host,client)
	check(result.ok,"bounded native sliding window delivers every critical record")
	if not result.ok: print(JSON.stringify(result)); host.close(); client.close(); quit(1); return
	check(result.peak > 4096 and result.peak <= 256*1024 and result.pending <= 64,"transfer keeps multiple spans in flight within frozen byte/record windows")
	check(client.state().ready and not client.state().cache.complete and client.cache().read_named_product("root") == root,"critical readiness exposes the exact root while distant data remains unavailable")
	check(client.cache().state().pending == 0 and client.state().cache.records == 72,"large request window does not require more open part handles")
	check(client.request_background(),"background delivery requires a ready initial view")
	var rest := pump(host,client,true)
	check(rest.ok and rest.data == distant.size() and client.cache().read_named_product("region/distant") == distant,"noncritical product delivery uses the same canonical stream after readiness")
	host.close(); client.close()
	pair = connect_pair(owner,path,2); host = pair[0]; client = pair[1]
	var warm := pump(host,client)
	check(warm.ok and warm.data == 0 and client.state().ready,"warm cache revalidates canonical products and sends no product payload")
	check(client.request_background() and pump(host,client,true).data == 0,"warm distant products need no retransmission")
	host.close(); client.close()
	# Interrupt an actually written prefix, then resume with a fresh nonce and
	# the same owned cache. No root/world copy or weakened validation is used.
	var interrupted := path.replace(".session-cache","_resume.session-cache")
	pair = connect_pair(owner,interrupted,3); host = pair[0]; client = pair[1]
	var partial := false; var old_message := PackedByteArray()
	for tick in range(1000):
		for frame: PackedByteArray in host.drain():
			check(client.receive(frame),"interrupted transfer accepts bounded canonical prefix")
			if frame.decode_u16(6) == 3:
				partial = true; old_message = frame; break
		for frame: PackedByteArray in client.drain(): host.receive(frame)
		if partial: break
	check(partial and not client.state().ready,"interruption cannot mark a partial root ready")
	host.close(); client.close()
	pair = connect_pair(owner,interrupted,4); host = pair[0]; client = pair[1]
	var resumed := pump(host,client)
	check(resumed.ok and resumed.data < result.data and client.cache().read_named_product("root") == root,"fresh transfer resumes verified-length prefix and completes exact full-product hashing")
	check(not client.receive(old_message) and not client.state().error.is_empty() and client.cache() == null,"old nonce cannot mutate or expose a new view")
	host.close(); client.close()
	# Corrupt data fails the full-product hash; the owned unpublished prefix is
	# retired, so a clean retry repairs the cause rather than disabling the cache.
	var corrupt_path := path.replace(".session-cache","_corrupt.session-cache")
	pair = connect_pair(owner,corrupt_path,5); host = pair[0]; client = pair[1]
	var corrupted := false; var rejected := false
	for tick in range(10000):
		for frame: PackedByteArray in host.drain():
			if not corrupted and frame.decode_u16(6) == 3: frame = frame.duplicate(); frame[-1] ^= 1; corrupted = true
			if not client.receive(frame): rejected = true; break
		if rejected: break
		for frame: PackedByteArray in client.drain(): host.receive(frame)
	check(corrupted and rejected and not client.state().ready,"corrupt product fails before world readiness")
	host.close(); client.close()
	pair = connect_pair(owner,corrupt_path,6); host = pair[0]; client = pair[1]
	check(pump(host,client).ok and client.cache().read_named_product("root") == root,"clean reconnect recovers corrupted owned download without losing valid cached products")
	host.close(); client.close()
	var unauthorized := transfer(); check(unauthorized.configure_sender(owner,nonce(7)),"refusal fixture binds pinned source")
	# Finish the manifest window before an otherwise well-formed source request.
	var manifest: PackedByteArray = owner.source_manifest()
	for i in range(100):
		var batch: Array = unauthorized.drain()
		for frame: PackedByteArray in batch:
			unauthorized.receive(owner.frame_message(4,nonce(7),sha(manifest),frame.decode_u64(56)+frame.size()-64,PackedByteArray()))
		if unauthorized.state().manifest_received == manifest.size(): break
	check(not unauthorized.receive(owner.frame_message(2,nonce(7),sha("private".to_utf8_buffer()),0,PackedByteArray())) and products.calls > 0,"unadvertised digest cannot access a component capability")
	unauthorized.close()
	pressure_controls(products,root)
	wire_queue_control(products,root,false)
	wire_queue_control(products,root,true)
	completion_credit()
	await consumed_worker_credit()
	owner.close()
	await closing_source()
	await closing_source_bundle()
	partial_cache_handoff()
	await worker_transport()
	await worker_transport(true)
	await worker_transport(false,true,true)
	await worker_transport(false,true,false)
	await browser_connection()
	await bootstrap_handshake()
	print("COOP_SCHEDULER assertions=",assertions," failures=",failures)
	quit(0 if failures == 0 else 1)

const Adapter = preload("res://addons/addon_network_peer/network_peer.gd")
const Dispatch = preload("res://addons/tf_runtime/engine/command_dispatch.gd")
const Bridge = preload("res://addons/addon_game_session/world_transfer.gd")
const BootstrapWire=preload("res://addons/addon_network_peer/wire.gd")
func partial_cache_handoff() -> void:
	var values:=Products.new();var initial:=PackedByteArray([31,9]);var distant:=PackedByteArray();distant.resize(8192);distant.fill(71)
	values.values[sha(initial).hex_encode()]=initial;values.values[sha(distant).hex_encode()]=distant
	var source: RefCounted=ClassDB.instantiate("NativeSessionWorld")
	check(source.prepare_source(sha(PackedByteArray([31,9])),1,0,[{"reader":values.read,"records":[descriptor("root",initial,3),descriptor("far",distant,0)]}]),"partial-handoff fixture uses separate critical and distant native products")
	var pair:=connect_pair(source,ProjectSettings.globalize_path("user://partial_handoff_%d.session-cache"%OS.get_process_id()),22)
	var host: RefCounted=pair[0];var client: RefCounted=pair[1]
	check(client.handoff_cache()==null and host.handoff_cache()==null,"unready receivers and source senders cannot transfer cache ownership")
	check(pump(host,client).ok and client.state().ready and client.request_background(),"partial-handoff fixture reaches critical readiness before background delivery")
	for frame: PackedByteArray in client.drain(): host.receive(frame)
	var frames: Array=host.drain()
	check(not frames.is_empty() and frames[0].decode_u16(6)==3 and client.receive(frames[0]) and client.state().cache.pending==1,"background transfer retains an actual incomplete native product handle")
	var cache: RefCounted=client.handoff_cache()
	check(cache!=null and client.handoff_cache()==null,"critical cache close ownership can be transferred exactly once")
	client.close();host.close()
	check(cache.state().open and cache.state().critical_ready and not cache.state().complete and cache.state().pending==0 and cache.read_named_product("root")==initial,"download shutdown closes pending handles while keeping the consumer's validated world ready")
	var hash:=sha(distant)
	check(cache.probe_record(hash).offset==4096 and cache.begin_record(hash).offset==4096,"paused background bytes remain an exact resumable prefix after transfer teardown")
	check(cache.append_span(hash,4096,distant.slice(4096)) and cache.finish_record(hash) and cache.read_named_product("far")==distant,"later import verifies and publishes the retained background prefix without data loss")
	cache.close();source.close()

func wire_queue_control(values: Products,bytes: PackedByteArray,small_records: bool) -> void:
	var rows: Array=[];var hashes: Array=[]
	if small_records:
		for i in 64:
			var payload:=PackedByteArray([31,i]);var hash:=sha(payload)
			values.values[hash.hex_encode()]=payload;hashes.append(hash)
			rows.append(descriptor("small/%02d"%i,payload,3 if i==0 else 1))
	else:
		hashes.append(sha(bytes));rows.append(descriptor("root",bytes,3))
	var source: RefCounted=ClassDB.instantiate("NativeSessionWorld")
	check(source.prepare_source(sha(PackedByteArray([31,8])),1,0,[{"reader":values.read,"records":rows}]),"wire-pressure fixture binds actual native products")
	var sender:=transfer();var token:=nonce(21 if small_records else 20)
	check(sender.configure_sender(source,token),"wire-pressure sender uses the actual native scheduler")
	if sender.has_method("configure_input_window"):
		check(sender.configure_input_window(Bridge.MAX_JOBS,Bridge.MAX_INPUT_BYTES),"native scheduler binds the real worker input ceilings before publication")
	var manifest: PackedByteArray=source.source_manifest()
	for round in 100:
		for frame: PackedByteArray in sender.drain(): sender.receive(source.frame_message(4,token,sha(manifest),frame.decode_u64(56)+frame.size()-64,PackedByteArray()))
		if sender.state().manifest_received==manifest.size(): break
	for hash: PackedByteArray in hashes: check(sender.receive(source.frame_message(2,token,hash,0,PackedByteArray())),"wire-pressure request selects an advertised native product")
	var queue:=Bridge.Worker.new();queue.configuration={"sender":false,"message_limit":4160}
	var accepted:=true;var total:=0;var frames:=0
	for round in 100:
		var batch: Array=sender.drain()
		if batch.is_empty(): break
		for frame: PackedByteArray in batch:
			accepted=queue.submit(frame) and accepted;total+=frame.size();frames+=1
	print("WIRE_QUEUE_PRESSURE small=",small_records," bytes=",total," frames=",frames," admitted=",accepted)
	check(accepted and total<=Bridge.MAX_INPUT_BYTES and frames<=Bridge.MAX_JOBS,"legitimate stalled native delivery fits both worker byte and message ceilings")
	queue.cancel();sender.close();source.close()

func pressure_controls(values: Products,bytes: PackedByteArray) -> void:
	var source: RefCounted = ClassDB.instantiate("NativeSessionWorld")
	check(source.prepare_source(sha("pressure fixture lineage".to_utf8_buffer()),7,123,[{"reader":values.read,"records":[descriptor("root",bytes,3)]}]),"pressure source retains a single large canonical product")
	var directory := ProjectSettings.globalize_path("user://coop_pressure_%d.session-cache" % OS.get_process_id())
	var pair := connect_pair(source,directory,10); var host: RefCounted = pair[0]; var client: RefCounted = pair[1]
	for frame: PackedByteArray in host.drain(): check(client.receive(frame),"pressure fixture accepts native manifest")
	for frame: PackedByteArray in client.drain(): check(host.receive(frame),"pressure fixture admits the initial record request")
	var accepted := true
	for tick in range(10):
		for frame: PackedByteArray in host.drain(): accepted = client.receive(frame) and accepted
	check(accepted and host.state().inflight_bytes == 256*1024 and host.drain().is_empty(),"withheld acknowledgements stop publication at the frozen256KiB application window")
	check(not client.state().ready and client.state().cache.pending == 1,"credit stall cannot expose an incomplete world or allocate the full request window as open handles")
	for frame: PackedByteArray in client.drain(): check(host.receive(frame),"cumulative acknowledgements release only written bytes")
	check(pump(host,client).ok and client.cache().read_named_product("root") == bytes,"acknowledgement recovery resumes transfer without losing or replaying a product")
	host.close(); client.close()
	var malicious := transfer(); malicious.configure_sender(source,nonce(11))
	for frame: PackedByteArray in malicious.drain():
		malicious.receive(source.frame_message(4,nonce(11),sha(source.source_manifest()),frame.decode_u64(56)+frame.size()-64,PackedByteArray()))
	check(malicious.receive(source.frame_message(2,nonce(11),sha(bytes),0,PackedByteArray())),"future-ack fixture schedules only an advertised product")
	malicious.drain()
	check(not malicious.receive(source.frame_message(4,nonce(11),sha(bytes),bytes.size(),PackedByteArray())) and malicious.state().inflight_bytes < bytes.size(),"a future acknowledgement cannot mint credits for unsent bytes")
	malicious.close()

	var sender := transfer(); sender.configure_sender(source,nonce(12))
	var wrong: Dictionary = sender.offer(); wrong.world = sha("wrong negotiated lineage".to_utf8_buffer())
	var receiver := transfer()
	check(receiver.configure_receiver(directory.replace(".session-cache","_wrong.session-cache"),wrong,nonce(12),4*1024*1024),"structurally valid incompatible offer can be checked against its arriving manifest")
	var refused := false
	for frame: PackedByteArray in sender.drain():
		if not receiver.receive(frame): refused = true; break
	check(refused and not receiver.state().cache.open and receiver.cache() == null,"lineage disagreement refuses before allocating a cache or publishing a view")
	sender.close(); receiver.close(); source.close()
	var queue := Bridge.Worker.new(); queue.configuration = {"sender":false,"message_limit":4160}
	var message := PackedByteArray(); message.resize(4160); message.fill(1)
	var admitted := true
	for i in range(63): admitted = queue.submit(message) and admitted
	check(admitted and not queue.submit(message) and queue._input_bytes <= 256*1024,"worker input bytes are bounded before dispatch rather than after a large allocation")
	queue.cancel()
	queue = Bridge.Worker.new(); queue.configuration = {"sender":false,"message_limit":4160}
	admitted = true
	for i in range(64): admitted = queue.submit(PackedByteArray([1])) and admitted
	check(admitted and not queue.submit(PackedByteArray([1])) and not queue.submit(PackedByteArray()),"independent worker job-count and empty-message admission bounds hold")
	queue.cancel()

func completion_credit()->void:
	var values:=Products.new();var rows:Array=[];var hashes:Array=[]
	for i in 64:
		var bytes:=PackedByteArray([31,i]);var hash:=sha(bytes);hashes.append(hash);values.values[hash.hex_encode()]=bytes
		rows.append(descriptor("completion/%02d"%i,bytes,3 if i==0 else 1))
	var source:RefCounted=ClassDB.instantiate("NativeSessionWorld");var sender:=transfer();var token:=nonce(29)
	check(source.prepare_source(sha("completion credits".to_utf8_buffer()),1,0,[{"reader":values.read,"records":rows}]) and sender.configure_sender(source,token) and sender.configure_input_window(Bridge.MAX_JOBS,Bridge.MAX_INPUT_BYTES),"completion pressure uses actual native source metadata and original bridge ceilings")
	var manifest:PackedByteArray=source.source_manifest()
	for round in 100:
		for frame:PackedByteArray in sender.drain():sender.receive(source.frame_message(4,token,sha(manifest),frame.decode_u64(56)+frame.size()-64,PackedByteArray()))
		if sender.state().manifest_received==manifest.size():break
	for hash:PackedByteArray in hashes:sender.receive(source.frame_message(2,token,hash,0,PackedByteArray()))
	var ends:Array=[]
	for round in 100:
		var frames:Array=sender.drain()
		if frames.is_empty():break
		for frame:PackedByteArray in frames:
			if frame.decode_u16(6)==3:
				sender.receive(source.frame_message(4,token,frame.slice(24,56),frame.decode_u64(56)+frame.size()-64,PackedByteArray()))
				ends.append(frame)
	check(ends.size()<=int(sender.state().input_frame_window) and sender.state().pending_records>0,"acknowledged bytes cannot free unsent or unacknowledged product-completion frame credits")
	var constants:PackedStringArray=ClassDB.class_get_integer_constant_list("NativeSessionWorld")
	if constants.has("RECORD_COMMITTED"):
		var committed:int=ClassDB.class_get_integer_constant("NativeSessionWorld","RECORD_COMMITTED")
		for frame:PackedByteArray in ends:sender.receive(source.frame_message(committed,token,frame.slice(24,56),frame.decode_u64(56)+frame.size()-64,PackedByteArray()))
		for round in 100:
			var frames:Array=sender.drain()
			if frames.is_empty():break
			for frame:PackedByteArray in frames:
				if frame.decode_u16(6)==3:sender.receive(source.frame_message(committed,token,frame.slice(24,56),frame.decode_u64(56)+frame.size()-64,PackedByteArray()))
		check(sender.state().pending_records==0 and sender.state().inflight_bytes==0 and sender.state().error.is_empty(),"explicit verified product completion releases every retained native frame and byte credit")
		var packet:PackedByteArray=source.frame_message(committed,token,hashes[0],2,PackedByteArray())
		for version:int in [1,2]:
			var old:=packet.duplicate();old.encode_u16(4,version)
			check(source.unframe_message(packet).ok and not source.unframe_message(old).ok,"terminal-span wire rejects incompatible earlier version%d before decoding"%version)
		var premature:=transfer();premature.configure_sender(source,nonce(31))
		for round in 100:
			for frame:PackedByteArray in premature.drain():premature.receive(source.frame_message(4,nonce(31),sha(manifest),frame.decode_u64(56)+frame.size()-64,PackedByteArray()))
			if premature.state().manifest_received==manifest.size():break
		check(premature.receive(source.frame_message(2,nonce(31),hashes[0],0,PackedByteArray())) and not premature.receive(source.frame_message(committed,nonce(31),hashes[0],2,PackedByteArray())) and premature.state().inflight_bytes==0,"forged completion before native data/end publication cannot mint any byte or frame credit")
		premature.close()
	sender.close();source.close()

func consumed_worker_credit()->void:
	var source:RefCounted=ClassDB.instantiate("NativeSessionWorld");var reader:=HeldReader.new();var token:=nonce(30)
	check(source.prepare_source(sha("consumed worker slots".to_utf8_buffer()),1,0,[{"reader":reader.read,"records":[descriptor("root",reader.bytes,3)]}]),"consumed-input fixture uses one actual pinned native product and a held I/O reader")
	var worker:=Bridge.Worker.new();worker.configuration={"sender":true,"source":source,"nonce":token,"message_limit":4160}
	var thread:=Thread.new();check(thread.start(worker.run)==OK and worker.open_gate(),"actual source worker publishes its normal manifest before held product I/O")
	var frames:Array=[];var deadline:=Time.get_ticks_msec()+15000
	while frames.is_empty() and Time.get_ticks_msec()<deadline:frames=worker.take(true).frames;await process_frame
	check(not frames.is_empty() and worker.submit(source.frame_message(2,token,sha(reader.bytes),0,PackedByteArray())),"actual source worker accepts an advertised product request")
	var entered:=false;deadline=Time.get_ticks_msec()+15000
	while not entered and Time.get_ticks_msec()<deadline:entered=reader.entered.try_wait();await process_frame
	check(entered,"source worker consumes its request before blocking in the actual native reader")
	var admitted:=true;var ack:PackedByteArray=source.frame_message(4,token,sha(source.source_manifest()),0,PackedByteArray())
	for i in Bridge.MAX_JOBS:admitted=worker.submit(ack) and admitted
	check(admitted and not worker.submit(ack),"already-consumed request slots are reusable during source I/O while exactly64 new messages retain the original ceiling")
	worker.cancel();reader.release.post();thread.wait_to_finish();source.close()
func until(predicate: Callable) -> bool:
	var deadline := Time.get_ticks_msec()+15000
	while not predicate.call() and Time.get_ticks_msec() < deadline: await process_frame
	return predicate.call()
func worker_transport(owned_source: bool=false,handoff: bool=false,take_ownership: bool=true) -> void:
	GDExtensionManager.load_extension("res://addons/tf_runtime/tf_runtime.gdextension")
	var source: RefCounted = ClassDB.instantiate("NativeSessionWorld"); var values := Products.new()
	var bytes := PackedByteArray(); bytes.resize(257 if handoff and not take_ownership else 2*1024*1024+57); bytes.fill(71)
	values.values[sha(bytes).hex_encode()] = bytes
	check(source.prepare_source(sha("real worker stream".to_utf8_buffer()),4,5,[{"reader":values.read,"records":[descriptor("root",bytes,3)]}]),"worker fixture uses actual pinned native source")
	var probe := PacketPeerUDP.new(); probe.bind(0,"127.0.0.1"); var number := probe.get_local_port(); probe.close()
	var host: RefCounted = Adapter.new(); var client: RefCounted = Adapter.new()
	var authority := RefCounted.new(); var participant := RefCounted.new(); var provider := RefCounted.new()
	var dispatch := Dispatch.new(); var remote := Dispatch.new()
	host.activate(); client.activate()
	check(host.acquire_session(authority,dispatch,2,4*1024*1024) and client.acquire_session(participant,remote,2,4*1024*1024),"worker fixture leases one physical session per peer")
	host.configure_session_credit(authority,65536,131072); client.configure_session_credit(participant,65536,131072)
	check(host.start_server(root,number),"worker fixture starts real ENet")
	check(client.start_client(root,number,host.grant(42)) and await until(func() -> bool: return client.connected()),"worker fixture admits the real peer before opening its raw stream")
	if not client.connected(): client.stop(); host.stop(); return
	var peer: int = host._peers.keys()[0]
	var outgoing: RefCounted = host.create_stream_port(authority,provider,32)
	var incoming: RefCounted = client.create_stream_port(participant,provider,32)
	var sender := Bridge.new(); var receiver := Bridge.new(); root.add_child(sender); root.add_child(receiver)
	var state := {"offer":false,"receiver":false,"ready":false,"failed":"","cache":null,"inputs":0}
	var variant: int=3 if handoff and not take_ownership else 2 if handoff else int(owned_source)
	var directory := ProjectSettings.globalize_path("user://coop_worker_%d_%d.session-cache" % [OS.get_process_id(),variant])
	# Parent transport tests retain their real lane behavior. The worker bridge
	# emits its offer before the sender gate is opened, fencing cross-lane startup.
	sender.prepared.connect(func(offer: Dictionary):
		state.offer = true
		if not receiver.start_receiver(incoming,offer,nonce(9),directory,4*1024*1024): state.failed = "receiver start refused")
	receiver.prepared.connect(func(_offer: Dictionary): state.receiver = sender.release_sender())
	receiver.view_ready.connect(func(cache: RefCounted): state.ready = true; state.cache = cache)
	sender.failed.connect(func(reason: String): state.failed = reason)
	receiver.failed.connect(func(reason: String): state.failed = reason)
	host.session_packet.connect(func(_peer: int,packet: Dictionary):
		if packet.body == PackedByteArray([31]): state.inputs += 1)
	var owner_lifetime: WeakRef
	var started: bool
	if owned_source:
		var bundle:=preload("res://addons/world_runtime/session_world_source.gd").new()
		bundle.native=source;owner_lifetime=weakref(bundle)
		started=sender.start_source(outgoing,peer,bundle,nonce(9));bundle=null
		check(owner_lifetime.get_ref()!=null,"sender worker retains the source lifetime after the caller releases its handle")
	else: started=sender.start_sender(outgoing,peer,source,nonce(9))
	check(started,"bridge starts one sleeping I/O worker without a second socket or pump")
	check(await until(func() -> bool:
		client.send_session(1,client.session_constants().INTENT,client.session_constants().INPUT,9,1,PackedByteArray([31]),9)
		return state.ready or not state.failed.is_empty()),"real ENet worker transfer reaches a terminal readiness result")
	if not state.failed.is_empty(): print("WORKER_TRANSFER_REFUSED ",state.failed," sender=",sender.status()," receiver=",receiver.status())
	check(state.failed.is_empty() and state.offer and state.receiver and state.ready,"offer and receiving-worker gates precede critical world readiness")
	check(state.ready and state.cache.read_named_product("root") == bytes and receiver.status().cache.pending == 0,"worker-native delivery preserves exact multi-megabyte bytes and closes all product handles")
	check(state.inputs > 1 and outgoing._socket == null and incoming._socket == null and host.connected() and client.connected(),"current input progresses while multi-megabyte bulk uses the same session")
	check(receiver.status().pending_records <= 64 and sender.status().inflight_bytes <= 256*1024,"worker keeps native request and byte windows within frozen bounds")
	var adopted: RefCounted
	if handoff:
		var ownership: Dictionary={"ready":false}
		receiver.cache_handoff_ready.connect(func(_cache: RefCounted): ownership.ready=true)
		check(receiver.take_cache()==null,"borrowed readiness alone cannot transfer cache-close ownership")
		check(receiver.request_cache_handoff() and not receiver.request_cache_handoff(),"cache ownership request is queued once on the existing worker")
		check(await until(func() -> bool: return ownership.ready or not state.failed.is_empty()),"cache ownership handoff reaches a worker acknowledgement")
		check(ownership.ready and state.failed.is_empty(),"ownership fence is acknowledged before a scene can claim the cache")
		if take_ownership:
			adopted=receiver.take_cache()
			check(adopted!=null and adopted==state.cache and receiver.take_cache()==null,"one consumer takes the existing verified cache without copying its products")
	sender.stop(); receiver.stop()
	if handoff:
		if take_ownership:
			check(adopted!=null and adopted.state().open and adopted.read_named_product("root")==bytes,"taken world cache remains exact after the download worker and stream stop")
			if adopted!=null: adopted.close()
			check(adopted!=null and not adopted.state().open,"world consumer explicitly releases the cache after its own lifetime ends")
		else: check(not state.cache.state().open,"cancellation closes an acknowledged handoff that no scene claimed")
	if owned_source:
		check(source.source_manifest().is_empty() and owner_lifetime.get_ref()==null,"sender cancellation drains the native transfer before closing and releasing its owned source")
	check(not sender._thread.is_started() and not receiver._thread.is_started() and host.connected() and client.connected(),"worker cancellation joins owned jobs and leaves the physical session available")
	sender.free(); receiver.free(); host.release_domain_port(authority,32); client.release_domain_port(participant,32)
	client.stop(); host.stop(); client.release_session(participant); host.release_session(authority)
	dispatch.close(); remote.close(); source.close()
	await process_frame

func closing_source() -> void:
	var reader:=HeldReader.new()
	var owner: RefCounted=ClassDB.instantiate("NativeSessionWorld")
	check(owner.prepare_source(sha(PackedByteArray([9])),1,0,[{"reader":reader.read,"records":[descriptor("root",reader.bytes,3)]}]),"reader-drain fixture uses the actual native source")
	var reading:=Thread.new(); var closing:=Thread.new()
	check(reading.start(owner.read_source_record.bind(sha(reader.bytes)))==OK,"native source read enters an independently owned I/O job")
	reader.entered.wait()
	check(closing.start(owner.close)==OK,"source close can drain an in-flight reader")
	var entered:=false
	for frame in 120:
		if owner.state().source_closing: entered=true;break
		await process_frame
	check(entered and closing.is_alive() and owner.state().source_readers==1,"closing waits without releasing a borrowed store under its active reader")
	reader.release.post()
	var result: PackedByteArray=reading.wait_to_finish();closing.wait_to_finish()
	check(result.is_empty() and owner.source_manifest().is_empty() and owner.state().source_readers==0,"cancelled source read drains before close returns and cannot publish stale bytes")

func closing_source_bundle() -> void:
	var reader:=HeldReader.new()
	var owner: RefCounted=ClassDB.instantiate("NativeSessionWorld")
	check(owner.prepare_source(sha(PackedByteArray([31,10])),1,0,[{"reader":reader.read,"records":[descriptor("root",reader.bytes,3)]}]),"concurrent-close fixture owns an actual native source")
	var bundle:=preload("res://addons/world_runtime/session_world_source.gd").new();bundle.native=owner
	var reading:=Thread.new();var first:=Thread.new();var second:=Thread.new()
	check(reading.start(owner.read_source_record.bind(sha(reader.bytes)))==OK,"source bundle begins an actual in-flight read before shutdown")
	reader.entered.wait();check(first.start(bundle.close)==OK,"first lifecycle owner begins source cancellation")
	var entered:=false
	for frame in 120:
		if owner.state().source_closing: entered=true;break
		await process_frame
	check(entered and first.is_alive(),"first close waits for its borrowed native reader")
	check(second.start(bundle.close)==OK,"world and transfer cancellation may request close together")
	await process_frame
	check(second.is_alive() and bundle.native==owner,"second close preserves the same live capability until reader drainage")
	reader.release.post();var result: PackedByteArray=reading.wait_to_finish();first.wait_to_finish();second.wait_to_finish()
	check(result.is_empty() and bundle.native==null and owner.state().source_readers==0,"concurrent close owners finish once the native source drains without stale data")

func browser_connection() -> void:
	var context:=preload("res://addons/tf_runtime/engine/world_context.gd").new("client")
	context.packages.discover_project()
	check(context.packages.activate("example.game_session").ok,"actual session package activates in a browser context without a world scene")
	var session: RefCounted
	for provider: Dictionary in context.packages.entries("game.session"): session=provider.value
	check(session!=null and context.scene==null,"browser discovers its actual session provider without creating a fake world")
	if session==null: context.close();return
	var host: RefCounted=Adapter.new();var authority:=RefCounted.new();var dispatch:=Dispatch.new();host.activate()
	check(host.acquire_session(authority,dispatch,2,4*1024*1024),"browser connection fixture leases the actual native host transport")
	var probe:=PacketPeerUDP.new();probe.bind(0,"127.0.0.1");var number:=probe.get_local_port();probe.close()
	check(host.start_server(root,number),"browser connection fixture starts real ENet")
	check(session.begin_world_join(root,number,host.grant(42)).ok,"client connects before selecting or loading any personal world")
	check(await until(func() -> bool: return session._adapter()!=null and session._adapter().connected() and session.principal==42),"worldless client reaches real authenticated transport admission")
	check(context.scene==null and session._sources.is_empty() and session.entity==0 and session.mode=="world_connecting","transport admission alone creates no simulation sources or player body")
	var player: RefCounted
	for provider: Dictionary in context.packages.entries("replication.source"): player=provider.value
	check(player!=null and player.native_owner==null,"installed player source remains unbound until an actual world is ready")
	var adapter: RefCounted=session._adapter()
	check(session.stop() and not adapter.connected() and context.scene==null,"browser cancellation releases its connection without entering a world")
	context.close();host.stop();host.release_session(authority);dispatch.close();await process_frame

func bootstrap_handshake() -> void:
	const Bootstrap=preload("res://addons/addon_game_session/world_bootstrap.gd")
	var values:=Products.new();var bytes:=PackedByteArray();bytes.resize(16384+31);bytes.fill(73)
	values.values[sha(bytes).hex_encode()]=bytes
	var source: RefCounted=ClassDB.instantiate("NativeSessionWorld")
	check(source.prepare_source(sha(PackedByteArray([31,11])),1,0,[{"reader":values.read,"records":[descriptor("root",bytes,3)]}]),"bootstrap control fixture binds actual native source metadata")
	var bundle:=preload("res://addons/world_runtime/session_world_source.gd").new();bundle.native=source
	var host: RefCounted=Adapter.new();var client: RefCounted=Adapter.new();var authority:=RefCounted.new();var participant:=RefCounted.new()
	var dispatch:=Dispatch.new();var remote:=Dispatch.new();host.activate();client.activate()
	check(host.acquire_session(authority,dispatch,2,4*1024*1024) and client.acquire_session(participant,remote,2,4*1024*1024),"bootstrap control fence uses existing physical session owners")
	host.configure_session_credit(authority,65536,131072);client.configure_session_credit(participant,65536,131072)
	var probe:=PacketPeerUDP.new();probe.bind(0,"127.0.0.1");var number:=probe.get_local_port();probe.close()
	check(host.start_server(root,number) and client.start_client(root,number,host.grant(42)) and await until(func() -> bool: return client.connected()),"bootstrap peers authenticate over real ENet")
	var peer: int=host._peers.keys()[0]
	var sender:=Bootstrap.new();var receiver:=Bootstrap.new();root.add_child(sender);root.add_child(receiver)
	var state: Dictionary={"ready":false,"failed":"","accepted":false}
	sender.failed.connect(func(reason: String):state.failed=reason);receiver.failed.connect(func(reason: String):state.failed=reason)
	receiver.cache_ready.connect(func():state.ready=true)
	var directory:=ProjectSettings.globalize_path("user://bootstrap_control_%d.session-cache"%OS.get_process_id())
	sender.control_requested.connect(func(target: int,fields: Array):host.send_session(target,host.session_constants().SESSION,host.session_constants().CONTROL,0,0,BootstrapWire.encode_value(fields)))
	receiver.control_requested.connect(func(target: int,fields: Array):client.send_session(target,client.session_constants().SESSION,client.session_constants().CONTROL,0,0,BootstrapWire.encode_value(fields)))
	var client_control:=func(_peer: int,packet: Dictionary):
		if packet.kind==client.session_constants().SESSION:
			var decoded: Dictionary=BootstrapWire.decode_value(packet.body)
			state.accepted=decoded.ok and receiver.start_receiver(client,participant,decoded.value,directory)
	client.session_packet.connect(client_control)
	var host_control:=func(target: int,packet: Dictionary):
		if packet.kind==host.session_constants().SESSION:
			var decoded: Dictionary=BootstrapWire.decode_value(packet.body)
			if not decoded.ok or not sender.receive_control(target,decoded.value):state.failed="Receiver control fence refused"
	host.session_packet.connect(host_control)
	check(sender.start_source(host,authority,peer,34,bundle,nonce(23)),"bootstrap source offers only a native anchor through the session control lane")
	check(await until(func() -> bool:return state.ready or not state.failed.is_empty()),"control offer and receiver-ready fence reach a terminal result")
	check(state.ready and state.accepted and state.failed.is_empty(),"existing control messages fence the native bulk stream before cache readiness")
	var cache: RefCounted=receiver.take_cache()
	check(cache!=null and cache.read_named_product("root")==bytes and receiver.take_cache()==null,"bootstrap consumer takes one exact native cache without a local saved world")
	sender.stop();receiver.stop()
	check(host.connected() and client.connected() and cache!=null and cache.state().open,"bootstrap completion releases logical streams while keeping the session and claimed cache alive")
	if cache!=null:cache.close()
	client.session_packet.disconnect(client_control);host.session_packet.disconnect(host_control)
	sender.free();receiver.free();host.stop();client.stop();host.release_session(authority);client.release_session(participant);dispatch.close();remote.close();await process_frame
