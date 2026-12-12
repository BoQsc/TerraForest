# SPDX-License-Identifier: 0BSD
extends SceneTree
var failures := 0
var assertions := 0
func _initialize() -> void:
	for argument:String in OS.get_cmdline_user_args():
		if argument.begins_with("--bulk-diagnostic-config="):
			bulk_diagnostic.call_deferred(argument.trim_prefix("--bulk-diagnostic-config="));return
	call_deferred("run")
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

func diagnostic_peer_statistics(peer:ENetPacketPeer)->Dictionary:
	var result:Dictionary={}
	if peer==null or not peer.is_active():return result
	# Installed native enum only; reading never resets or configures the peer.
	for label:String in ClassDB.class_get_enum_constants("ENetPacketPeer","PeerStatistic"):
		result[label]=peer.get_statistic(ClassDB.class_get_integer_constant("ENetPacketPeer",label))
	return result

func bulk_diagnostic(path:String)->void:
	# Test-only direct ENet/native transfer isolation. No game session, world,
	# player, production transport policy or performance gate is substituted.
	var config:Variant=JSON.parse_string(FileAccess.get_file_as_string(path))
	if not config is Dictionary:check(false,"explicit bounded transport diagnostic config supplied");quit(1);return
	var lanes:int=int(config.get("data_lanes",0));var directory:String=config.get("cache","")
	var channels:int=int(config.get("physical_channels",8));var return_stripes:bool=config.get("return_stripes",false)
	check(lanes in [1,4,16] and channels in [8,17] and channels>lanes and directory.is_absolute_path() and directory.ends_with(".session-cache"),"diagnostic owns a bounded cache and explicit ordered data-channel comparison")
	if failures:quit(1);return
	Engine.max_fps=60
	GDExtensionManager.load_extension("res://addons/world_runtime/world_runtime.gdextension")
	var values:=Products.new();var rows:Array=[];var payload_bytes:=0
	var product_count:int=int(config.get("products",128));var product_bytes:int=int(config.get("product_bytes",16384));var metadata_records:int=int(config.get("metadata_records",product_count))
	check(product_count in [128,512] and product_count*product_bytes==2*1024*1024 and metadata_records>=product_count and metadata_records<=8835,"diagnostic bounds payload, product granularity and native manifest cardinality")
	if failures:quit(1);return
	var first:=PackedByteArray()
	for index in product_count:
		var bytes:=PackedByteArray();bytes.resize(product_bytes+index%128);bytes.fill(index%256)
		bytes.encode_u32(0,index)
		if index==0:first=bytes
		values.values[sha(bytes).hex_encode()]=bytes;payload_bytes+=bytes.size()
		rows.append(descriptor("root" if index==0 else "region/%03d"%index,bytes,3 if index==0 else 1))
	check(values.values.size()==product_count,"diagnostic payload products have distinct content identities before logical aliases are added")
	# Extra noncritical logical aliases test catalog scaling without extra
	# payload, generated worlds or new optional downloads during handoff.
	for index in range(product_count,metadata_records):rows.append(descriptor("metadata/logical_alias/%05d"%index,first,0))
	var source:RefCounted=ClassDB.instantiate("NativeSessionWorld")
	check(source.prepare_source(sha("bounded ENet native diagnostic".to_utf8_buffer()),1,0,[{"reader":values.read,"records":rows}]),"direct transport comparison uses identical bounded canonical native products")
	if config.get("transport","direct")=="bridge":
		await bulk_bridge_diagnostic(config,source,values,rows,payload_bytes);return
	var pair:=connect_pair(source,directory,40);var sender:RefCounted=pair[0];var receiver:RefCounted=pair[1]
	check(sender.configure_input_window(Bridge.MAX_JOBS,Bridge.MAX_INPUT_BYTES) and receiver.configure_input_window(Bridge.MAX_JOBS,Bridge.MAX_INPUT_BYTES),"direct transport retains original64-job/256KiB/32-request native profile")
	var server:=ENetMultiplayerPeer.new();var client:=ENetMultiplayerPeer.new();var connection:={"peer":0}
	server.peer_connected.connect(func(peer:int):connection.peer=peer)
	var opened:bool=server.create_server(int(config.server_port),1,channels,4*1024*1024,4*1024*1024)==OK
	opened=opened and client.create_client("127.0.0.1",int(config.proxy_port),channels,4*1024*1024,4*1024*1024)==OK
	check(opened,"direct comparison opens only its owned ENet endpoints through the raw UDP fault link")
	var connect_started:=Time.get_ticks_msec();var deadline:=connect_started+10000
	while opened and (connection.peer==0 or client.get_connection_status()!=MultiplayerPeer.CONNECTION_CONNECTED) and Time.get_ticks_msec()<deadline:
		server.poll();client.poll();await process_frame
	opened=opened and connection.peer>0 and client.get_connection_status()==MultiplayerPeer.CONNECTION_CONNECTED
	check(opened,"direct native comparison completes the real ENet connection")
	var started:=Time.get_ticks_usec();deadline=Time.get_ticks_msec()+60000
	var valid:=opened and failures==0;var next_sample:=Time.get_ticks_msec();var samples:Array=[];var maximum_step:=0
	server.transfer_mode=MultiplayerPeer.TRANSFER_MODE_RELIABLE
	client.transfer_mode=MultiplayerPeer.TRANSFER_MODE_RELIABLE;client.transfer_channel=0;client.set_target_peer(1)
	var maximum_packet:=0
	while valid and Time.get_ticks_msec()<deadline:
		var step:=Time.get_ticks_usec();server.poll();client.poll()
		if client.get_connection_status()!=MultiplayerPeer.CONNECTION_CONNECTED:valid=false;break
		var count:=0
		while server.get_available_packet_count()>0 and count<32:
			valid=sender.receive(server.get_packet()) and valid;count+=1
		count=0
		while client.get_available_packet_count()>0 and count<32:
			valid=receiver.receive(client.get_packet()) and valid;count+=1
		for frame:PackedByteArray in sender.drain():
			var decoded:Dictionary=source.unframe_message(frame)
			if not decoded.ok:valid=false;break
			# Native decoding supplies the ordered key, never a copied wire layout.
			var key:PackedByteArray=decoded.digest
			server.transfer_channel=1+int(key.decode_u32(0)%lanes)
			maximum_packet=maxi(maximum_packet,frame.size());server.set_target_peer(connection.peer)
			valid=server.put_packet(frame)==OK and valid
		for frame:PackedByteArray in receiver.drain():
			if return_stripes:
				var decoded:Dictionary=source.unframe_message(frame)
				if not decoded.ok:valid=false;break
				var key:PackedByteArray=decoded.digest
				client.transfer_channel=1+int(key.decode_u32(0)%lanes)
			maximum_packet=maxi(maximum_packet,frame.size());valid=client.put_packet(frame)==OK and valid
		server.get_host().flush();client.get_host().flush()
		maximum_step=maxi(maximum_step,Time.get_ticks_usec()-step)
		if Time.get_ticks_msec()>=next_sample and samples.size()<61:
			next_sample=Time.get_ticks_msec()+1000
			samples.append({"elapsed_ms":(Time.get_ticks_usec()-started)/1000,"sent":sender.state().sent_bytes,"verified":receiver.state().verified_bytes,"inflight":sender.state().inflight_bytes,"enet_sender":diagnostic_peer_statistics(server.get_peer(connection.peer)),"enet_receiver":diagnostic_peer_statistics(client.get_peer(1))})
		if receiver.state().ready and sender.state().pending_records==0:break
		await process_frame
	var elapsed:=Time.get_ticks_usec()-started;var complete:bool=valid and receiver.state().ready and sender.state().pending_records==0
	check(complete,"direct impaired transfer reaches verified native readiness and committed sender completion")
	var exact:=complete
	if complete:
		for row:Dictionary in rows:exact=exact and receiver.cache().read_named_product(row.key)==values.values[row.digest.hex_encode()]
	check(exact,"direct channel comparison retains every advertised product hash and exact cache byte")
	print("BULK_DIAGNOSTIC ",JSON.stringify({"scope":"direct ENet/native only; no gameplay/frame/device qualification","data_lanes":lanes,"physical_channels":channels,"return_stripes":return_stripes,"maximum_packet_bytes":maximum_packet,"payload_bytes":payload_bytes,"manifest_sha256":source.source_manifest().hex_encode().sha256_text(),"connected_ms":Time.get_ticks_msec()-connect_started-elapsed/1000,"elapsed_us":elapsed,"maximum_step_us":maximum_step,"complete":complete,"exact":exact,"sender":sender.state(),"receiver":receiver.state(),"enet_sender":diagnostic_peer_statistics(server.get_peer(connection.peer)) if connection.peer>0 else {},"enet_receiver":diagnostic_peer_statistics(client.get_peer(1)) if client.get_connection_status()==MultiplayerPeer.CONNECTION_CONNECTED else {},"samples":samples}))
	server.close();client.close();sender.close();receiver.close();source.close()
	quit(0 if failures==0 else 1)

func bulk_bridge_diagnostic(config:Dictionary,source:RefCounted,values:Products,rows:Array,payload_bytes:int)->void:
	# Same products/fault link, now through the existing session envelope,
	# receiver-ready fence and worker bridge. No production transport edits.
	const Bootstrap=preload("res://addons/addon_game_session/world_bootstrap.gd")
	var host:RefCounted=Adapter.new();var client:RefCounted=Adapter.new()
	var authority:=RefCounted.new();var participant:=RefCounted.new();var dispatch:=Dispatch.new();var remote:=Dispatch.new()
	host.activate();client.activate()
	var opened:bool=host.acquire_session(authority,dispatch,2,4*1024*1024) and client.acquire_session(participant,remote,2,4*1024*1024)
	opened=opened and host.configure_session_credit(authority,65536,131072) and client.configure_session_credit(participant,65536,131072)
	check(opened,"worker comparison uses existing session owners,4MiB bandwidth and original64/128KiB credit bursts")
	if opened:opened=host.start_server(root,int(config.server_port)) and client.start_client(root,int(config.proxy_port),host.grant(42))
	var connect_started:=Time.get_ticks_msec();var deadline:=connect_started+10000
	while opened and not client.connected() and Time.get_ticks_msec()<deadline:await process_frame
	opened=opened and client.connected() and not host._peers.is_empty()
	check(opened,"worker comparison authenticates through actual ENet and unmodified session admission")
	if not opened:
		client.stop();host.stop();host.release_session(authority);client.release_session(participant);dispatch.close();remote.close();source.close();quit(1);return
	var connect_ms:=Time.get_ticks_msec()-connect_started
	var bundle:=preload("res://addons/world_runtime/session_world_source.gd").new();bundle.native=source
	var sender:=Bootstrap.new();var receiver:=Bootstrap.new();root.add_child(sender);root.add_child(receiver)
	var state:={"ready":false,"failed":"","accepted":false}
	sender.failed.connect(func(reason:String):state.failed=reason);receiver.failed.connect(func(reason:String):state.failed=reason)
	receiver.cache_ready.connect(func():state.ready=true)
	sender.control_requested.connect(func(target:int,fields:Array):host.send_session(target,host.session_constants().SESSION,host.session_constants().CONTROL,0,0,BootstrapWire.encode_value(fields)))
	receiver.control_requested.connect(func(target:int,fields:Array):client.send_session(target,client.session_constants().SESSION,client.session_constants().CONTROL,0,0,BootstrapWire.encode_value(fields)))
	var client_control:=func(_peer:int,packet:Dictionary):
		if packet.kind==client.session_constants().SESSION:
			var decoded:Dictionary=BootstrapWire.decode_value(packet.body)
			state.accepted=decoded.ok and receiver.start_receiver(client,participant,decoded.value,config.cache)
	client.session_packet.connect(client_control)
	var host_control:=func(peer:int,packet:Dictionary):
		if packet.kind==host.session_constants().SESSION:
			var decoded:Dictionary=BootstrapWire.decode_value(packet.body)
			if not decoded.ok or not sender.receive_control(peer,decoded.value):state.failed="Receiver control fence refused"
	host.session_packet.connect(host_control)
	var manifest_sha:String=source.source_manifest().hex_encode().sha256_text();var started:=Time.get_ticks_usec()
	check(sender.start_source(host,authority,host._peers.keys()[0],34,bundle,nonce(40)),"worker comparison starts the actual native source/offer/control fence")
	deadline=Time.get_ticks_msec()+60000;var next_sample:=Time.get_ticks_msec();var samples:Array=[]
	while Time.get_ticks_msec()<deadline and state.failed.is_empty():
		if Time.get_ticks_msec()>=next_sample and samples.size()<61:
			next_sample=Time.get_ticks_msec()+1000
			samples.append({"elapsed_ms":(Time.get_ticks_usec()-started)/1000,"sender":sender.status(),"receiver":receiver.status()})
		if state.ready and sender.status().get("pending_records",-1)==0:break
		await process_frame
	var elapsed:=Time.get_ticks_usec()-started;var complete:bool=state.ready and state.accepted and state.failed.is_empty() and sender.status().get("pending_records",-1)==0
	check(complete,"existing stream/worker reaches verified readiness and committed sender completion")
	var cache:RefCounted=receiver.take_cache() if state.ready else null;var exact:bool=complete and cache!=null
	if exact:
		for row:Dictionary in rows:exact=exact and cache.read_named_product(row.key)==values.values[row.digest.hex_encode()]
	check(exact,"existing stream/worker preserves every original advertised cache byte")
	print("BULK_DIAGNOSTIC ",JSON.stringify({"scope":"existing stream/worker isolation; no world/frame/device qualification","transport":"bridge","data_lanes":1,"payload_bytes":payload_bytes,"manifest_sha256":manifest_sha,"connected_ms":connect_ms,"elapsed_us":elapsed,"complete":complete,"exact":exact,"error":state.failed,"sender":sender.status(),"receiver":receiver.status(),"samples":samples}))
	sender.stop();receiver.stop()
	if cache!=null:cache.close()
	client.session_packet.disconnect(client_control);host.session_packet.disconnect(host_control)
	sender.free();receiver.free();host.stop();client.stop();host.release_session(authority);client.release_session(participant);dispatch.close();remote.close()
	await process_frame;quit(0 if failures==0 else 1)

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
func regional_offer() -> void:
	var source:RefCounted=ClassDB.instantiate("NativeSessionWorld")
	var products:=Products.new()
	var rows:Array=[]
	for key:String in ["root","index","edited","generated","future"]:
		var bytes:=key.to_utf8_buffer()
		products.values[sha(bytes).hex_encode()]=bytes
		var row:=descriptor(key,bytes,3 if key=="root" else 1)
		if key in ["root","generated","future"]:row.codec="water.generated_region.zstd"
		if key=="future":row.version=2
		rows.append(row)
	check(source.prepare_source(sha("regional".to_utf8_buffer()),7,123,[{"reader":products.read,"records":rows,"regional_codec":"water.generated_region.zstd"}]),"one pinned reader supplies both delivery modes")
	var host:=transfer()
	check(host.configure_sender(source,nonce(32)),"regional sender configured")
	var full:Dictionary=host.offer()
	check(full.has("regional_v1") and full.get("regional_bytes",0)==full.critical_bytes-9 and products.calls==0,"only generated version-one products can be deferred without reading payloads")
	if not full.has("regional_v1"):host.close();source.close();return
	var negotiation=preload("res://addons/addon_game_session/world_bootstrap.gd")
	var request:Dictionary=negotiation.select_offer(full,true)
	check(negotiation.select_offer(full,false)==full and negotiation.select_offer(request,true)==request and request.identity==full.regional_v1,"legacy source or client keeps the base offer and capable peers agree on a single identity")
	for malformed:Variant in [null,"",nonce(1),full.identity]:
		var bad:=full.duplicate(true);bad.regional_v1=malformed
		check(negotiation.select_offer(bad,true).is_empty(),"malformed or ambiguous regional identity is refused")
	for bad_size:Variant in [0,-1,full.critical_bytes,"9"]:
		var bad:=full.duplicate(true);bad.regional_bytes=bad_size
		check(negotiation.select_offer(bad,true).is_empty(),"unbounded regional critical count is refused")
	var path:=ProjectSettings.globalize_path("user://regional_%d.session-cache"%OS.get_process_id())
	var legacy:=connect_pair(source,path,33)
	check(not host.select_regional(sha("wrong".to_utf8_buffer())) and host.offer().identity==full.identity,"foreign selection cannot alter the pinned source")
	check(host.select_regional(full.regional_v1) and not host.select_regional(full.regional_v1),"only one valid pre-transfer selection is allowed")
	var selected:Dictionary=host.offer()
	check(selected==request,"wire negotiation and native source select identical anchors")
	check(selected.identity==full.regional_v1 and selected.root_digest==full.root_digest and selected.bytes==full.bytes and selected.count==full.count and selected.critical_bytes==full.regional_bytes,"selection changes readiness but preserves the root and complete product set")
	var client:=transfer()
	check(client.configure_receiver(path.replace(".session-cache","_partial.session-cache"),selected,nonce(32),4194304),"selected identity configures the ordinary verified receiver")
	var early:=pump(host,client)
	check(early.ok and early.data==selected.critical_bytes and not client.state().cache.complete,"root, edited data, index and unknown versions arrive before regional handoff")
	check(client.request_background() and pump(host,client,true).get("data")==9 and client.state().cache.complete,"only the deferred product remains for background delivery")
	check(pump(legacy[0],legacy[1]).get("data")==full.bytes and legacy[1].state().cache.complete and not legacy[0].select_regional(full.regional_v1),"a simultaneous legacy receiver stays full and cannot switch after transfer")
	client.close();host.close();legacy[0].close();legacy[1].close();source.close()

func small_record_delivery() -> void:
	var source:RefCounted=ClassDB.instantiate("NativeSessionWorld")
	var products:=Products.new()
	var rows:Array=[]
	for i in range(515):
		var bytes:=PackedByteArray()
		bytes.resize(230 if i<513 else 5000)
		bytes.encode_u32(0,i)
		products.values[sha(bytes).hex_encode()]=bytes
		var row:=descriptor("item/%04d"%i,bytes,3 if i==0 else 1)
		if i==514:row.codec="water.generated_region.zstd"
		rows.append(row)
	check(source.prepare_source(sha("small".to_utf8_buffer()),7,123,[{"reader":products.read,"records":rows,"regional_codec":"water.generated_region.zstd"}]),"small records use an ordinary pinned catalog")
	var path:=ProjectSettings.globalize_path("user://small_%d.session-cache"%OS.get_process_id())
	for attempt in 5:
		var host:=transfer()
		var client:=transfer()
		var token:=nonce(71+attempt)
		check(host.configure_sender(source,token) and host.select_regional(host.offer().regional_v1),"select a fresh bounded session")
		var offer:Dictionary=host.offer()
		if attempt==3:offer.erase("small_records_v1")
		var folder:=path if attempt!=3 else path.replace(".session-cache","_single.session-cache")
		check(client.configure_receiver(folder,offer,token,4194304) and client.configure_input_window(Bridge.MAX_JOBS,Bridge.MAX_INPUT_BYTES) and host.configure_input_window(Bridge.MAX_JOBS,Bridge.MAX_INPUT_BYTES),"same input credit, cache and file budget")
		if attempt==0:
			var corrupt:=false
			for tick in 50:
				for frame:PackedByteArray in host.drain():
					if frame.decode_u16(6)==3:
						if frame.size()>64+230 and frame.size()<=64+4096:
							frame[-1]=frame[-1]^1
							corrupt=not client.receive(frame) and not client.state().ready and client.state().cache.critical_missing>0
						break
					if not client.receive(frame):break
				if corrupt or client.state().manifest_received==offer.manifest_bytes and host.state().pending_records>0:break
				for frame:PackedByteArray in client.drain():
					if not host.receive(frame):break
			check(corrupt,"a damaged member cannot complete its group or release the scene")
		elif attempt==4:
			# One bad early record among hundreds of hits. The worker must
			# send its repair before the rest of the cache has been scanned.
			var damaged:=FileAccess.open(folder.path_join(rows[1].digest.hex_encode()),FileAccess.WRITE)
			damaged.store_buffer(PackedByteArray(products.values[rows[2].digest.hex_encode()]))
			damaged.close()
			var requested:=false
			for tick in 50:
				for frame:PackedByteArray in host.drain():
					if not client.receive(frame):break
				for frame:PackedByteArray in client.drain():
					if frame.decode_u16(6)==2:requested=true
					if not host.receive(frame):break
				if requested:break
			var first:Dictionary=client.state()
			check(requested and first.get("scan_pending",false) and first.cache.critical_missing>400 and not first.ready,"send a corrupt cache miss before finishing the warm scan, keeping admission closed")
			var repaired:=pump(host,client)
			check(repaired.ok and repaired.data==230 and client.state().cache.reused_records==513 and client.state().verified_bytes==offer.critical_bytes,"resume cache-only work and replace only the damaged record without double counting")
		else:
			var result:=pump(host,client)
			check(result.ok and client.state().cache.critical_ready and not client.state().cache.complete,"every required item was verified separately and distant water remains deferred")
			if result.ok:
				check(result.pending<=32 and result.peak<=262144,"request and byte windows still apply")
				if attempt==1:
					check(client.state().get("known_absent",0)>450 and client.state().get("known_absent",515)<514,"restart skips negative filesystem probes only for members absent from the leased inventory")
					check(result.messages<70 and result.data>0 and result.data<offer.critical_bytes,"reuse individually verified members after an interrupted batch and coalesce the rest")
					check(client.state().grouped_records>450 and client.state().grouped_frames<=34,"hundreds of small records travel in bounded spans")
				if attempt==2:
					check(result.data==0,"warm join reuses the same cache without any container or re-download")
					check(client.state().get("known_absent",-1)==0,"a warm cache still revalidates every product")
					var metrics:Dictionary=client.state().cache
					check(metrics.get("window_hits",0)>=512,"bounded native reads check small cache products in parallel")
					check(metrics.inventory_files==514 and metrics.reused_records==514 and metrics.reused_bytes==offer.critical_bytes,"warm entry verifies each required cached digest once and reports reused bytes separately")
					print("WARM_JOIN files=",metrics.inventory_files," inventory_us=",metrics.inventory_us," verification_us=",metrics.probe_us," reused_bytes=",metrics.reused_bytes," payload_bytes=",result.data)
				if attempt==3:check(result.messages>510 and result.data==offer.critical_bytes,"missing capability falls back to original single-record delivery")
		client.close();host.close()
	var header:PackedByteArray=rows[0].digest
	var extra:PackedByteArray=rows[1].digest
	var limit:=PackedByteArray()
	limit.resize(16*32)
	check(source.frame_message(7,nonce(75),header,0,limit).is_empty() and source.frame_message(7,nonce(75),header,0,extra.slice(1)).is_empty() and source.frame_message(7,nonce(75),header,1,extra).is_empty(),"group requests reject excess digests, truncated members and partial offsets")
	for i in 4:
		var sender:=transfer()
		var token:=nonce(76+i)
		var configured:bool=sender.configure_sender(source,token)
		if i!=0:configured=configured and sender.select_regional(sender.offer().regional_v1)
		var manifest_bytes:=0
		for packet:PackedByteArray in sender.drain():manifest_bytes+=packet.size()-64
		var tail:PackedByteArray=[extra,header,rows[513].digest,sha("unlisted".to_utf8_buffer())][i]
		var before:int=products.calls
		check(configured and manifest_bytes==sender.offer().manifest_bytes and not sender.receive(source.frame_message(7,token,header,0,tail)) and products.calls==before,"reject unsupported, duplicate, oversized or unknown members before reading data %d"%i)
		sender.close()
	source.close()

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
	regional_offer()
	small_record_delivery()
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
	await worker_transport(false,true,true,true)
	await model_worker_reconnect()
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
func model_worker_reconnect()->void:
	GDExtensionManager.load_extension("res://addons/structures/structures.gdextension")
	var geometry:Node3D=ClassDB.instantiate("NativeStaticBatch");var asset:="test/network_model"
	geometry.configure_collision_only();geometry.configure_asset(asset,BoxMesh.new())
	geometry.upsert_instances(PackedInt64Array([1,2]),PackedFloat32Array([1,0,0,1,0,1,0,0,0,0,1,0,1,0,0,-1,0,1,0,0,0,0,1,0]))
	var raw:PackedByteArray=geometry.capture_snapshot();var owner:RefCounted=ClassDB.instantiate("NativeModelRegionStore")
	var path:=ProjectSettings.globalize_path("user://coop_worker_model_%d"%OS.get_process_id())
	check(DirAccess.make_dir_recursive_absolute(path)==OK and owner.open_store(path,asset).ok and owner.publish_snapshot(raw).ok,"real model recovery publishes original native instance geometry into its owned store")
	var pinned:Dictionary=owner.pin_checkpoint();var keys:PackedInt32Array=owner.list_regions()
	check(pinned.get("ok",false) and keys.size()==6,"real model recovery pins two distinct nonempty native regions")
	if not pinned.get("ok",false) or keys.size()!=6:owner.close();geometry.free();return
	var near:=Vector3i(keys[0],keys[1],keys[2]);var far:=Vector3i(keys[3],keys[4],keys[5]);var pin:PackedByteArray=pinned.checkpoint
	var products:Dictionary=owner.session_records(pin,near,near);var payloads:Dictionary={}
	check(products.get("ok",false),"model recovery enumerates the original native catalog, metadata and regional product descriptors")
	if not products.get("ok",false):owner.close();geometry.free();return
	for product:Dictionary in products.records:payloads[product.digest.hex_encode()]=owner.read_session_record(pin,product.digest)
	payloads[sha(pin).hex_encode()]=pin
	var rows:Array=products.records.duplicate();rows.append(descriptor("root",pin,3))
	var far_hash:PackedByteArray=owner.checksum(far);var optional:=false
	for product:Dictionary in products.records:if product.digest==far_hash and not product.flags&1:optional=true
	check(optional and payloads.has(far_hash.hex_encode()),"lost model case uses a real advertised optional region rather than a synthetic or mandatory placeholder")
	if optional:await worker_transport(false,true,true,true,"",{"asset":asset,"pin":pin,"raw":raw,"owner":owner,"far":far,"hash":far_hash,"records":rows,"values":payloads})
	owner.release_checkpoint(pin);owner.close();geometry.free()

func worker_transport(owned_source: bool=false,handoff: bool=false,take_ownership: bool=true,repair:bool=false,resume_directory:String="",model_case:Dictionary={}) -> void:
	GDExtensionManager.load_extension("res://addons/tf_runtime/tf_runtime.gdextension")
	var source: RefCounted = ClassDB.instantiate("NativeSessionWorld"); var values := Products.new()
	var bytes := PackedByteArray(); bytes.resize(257 if repair or not resume_directory.is_empty() or handoff and not take_ownership else 2*1024*1024+57); bytes.fill(71)
	values.values[sha(bytes).hex_encode()] = bytes
	var records:Array=[descriptor("root",bytes,3)]
	if not model_case.is_empty():bytes=model_case.pin;values.values=model_case.values;records=model_case.records
	check(source.prepare_source(sha("real worker stream".to_utf8_buffer()),4,5,[{"reader":values.read,"records":records}]),"worker fixture uses actual pinned native source")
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
	var variant: int=4 if repair else 3 if handoff and not take_ownership else 2 if handoff else int(owned_source)
	var directory := ProjectSettings.globalize_path("user://coop_worker_%d_%d.session-cache" % [OS.get_process_id(),variant])
	if not resume_directory.is_empty():
		directory=resume_directory
		check(not FileAccess.file_exists(directory.path_join((model_case.hash if not model_case.is_empty() else sha(bytes)).hex_encode())),"fresh real transport resumes the exact owned cache with its canonical product still missing")
	if not model_case.is_empty() and resume_directory.is_empty():directory=directory.replace(".session-cache","_model.session-cache")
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
	if not model_case.is_empty():check(receiver.request_background() and await until(func()->bool:return receiver.status().cache.complete and sender.status().pending_records==0),"real model background products finish through the existing network and native credit path")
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
			if adopted!=null and not model_case.is_empty():
				var view:RefCounted=ClassDB.instantiate("NativeModelRegionStore")
				check(view.open_public_generation(adopted,model_case.asset,model_case.pin).ok and view.read_region(model_case.far)==model_case.owner.read_region(model_case.far),"actual network model product materializes exact original native far-region bytes")
				var snapshot:Dictionary=view.read_checkpoint(model_case.pin);var restored:Node3D=ClassDB.instantiate("NativeStaticBatch")
				restored.configure_collision_only();restored.configure_asset(model_case.asset,BoxMesh.new())
				check(snapshot.get("ok",false) and restored.restore_snapshot(snapshot.snapshot) and restored.capture_snapshot()==model_case.raw,"received native model checkpoint restores exact original instance geometry without a second serializer")
				restored.free();view.close()
				if repair:
					check(DirAccess.remove_absolute(directory.path_join(model_case.hash.hex_encode()))==OK,"only the owned verified optional model CAS product is removed for recovery")
					view=ClassDB.instantiate("NativeModelRegionStore")
					check(view.open_public_generation(adopted,model_case.asset,model_case.pin).ok and not view.read_region(model_case.far).ok and not adopted.has_product(model_case.hash) and adopted.state().critical_ready,"fresh native model reader keeps a lost optional packet unavailable while retaining valid mandatory data")
					view.close()
			if repair and adopted!=null and model_case.is_empty():
				check(await until(func()->bool:return sender.status().pending_records==0),"cache-loss control waits for actual completed transfer credit before invalidating an owned product")
				check(DirAccess.remove_absolute(directory.path_join(sha(bytes).hex_encode()))==OK and adopted.read_named_product("root").is_empty() and not adopted.state().critical_ready,"the actual scene-owned cache detects its missing verified product and revokes readiness")
			if not resume_directory.is_empty():check(values.calls==1,"fresh authenticated transfer repairs the missing canonical product exactly once without a local import or cache reset")
	sender.stop(); receiver.stop()
	if handoff:
		if take_ownership:
			if repair and model_case.is_empty():check(adopted!=null and adopted.state().open and not adopted.state().critical_ready and adopted.read_named_product("root").is_empty(),"normal consumer teardown keeps lost cache bytes unavailable until the fresh connection repairs them")
			else:check(adopted!=null and adopted.state().open and adopted.read_named_product("root")==bytes,"taken world cache remains exact after the download worker and stream stop")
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
	if repair:await worker_transport(false,true,true,false,directory,model_case)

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
	var distant:=PackedByteArray([14,57,98,1])
	values.values[sha(distant).hex_encode()]=distant
	var source: RefCounted=ClassDB.instantiate("NativeSessionWorld")
	check(source.prepare_source(sha(PackedByteArray([31,11])),1,0,[{"reader":values.read,"records":[descriptor("root",bytes,3),descriptor("distant",distant,0)]}]),"bootstrap control fixture binds actual native source metadata")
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
	await create_timer(.2).timeout
	check(values.calls==1 and not cache.has_product(sha(distant)) and cache.state().critical_ready,"scene initialization leaves optional data idle after the critical cache handoff")
	check(receiver.begin_streaming() and not receiver.begin_streaming(),"the scene can start optional streaming exactly once")
	check(await until(func()->bool:return cache.state().complete and sender.status().pending_records==0) and cache.read_named_product("distant")==distant,"the original connection delivers exact optional bytes after scene initialization")
	sender.stop();receiver.stop()
	check(host.connected() and client.connected() and cache!=null and cache.state().open,"bootstrap completion releases logical streams while keeping the session and claimed cache alive")
	if cache!=null:cache.close()
	client.session_packet.disconnect(client_control);host.session_packet.disconnect(host_control)
	sender.free();receiver.free();host.stop();client.stop();host.release_session(authority);client.release_session(participant);dispatch.close();remote.close();await process_frame
