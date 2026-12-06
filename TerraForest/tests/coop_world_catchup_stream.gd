# SPDX-License-Identifier: 0BSD
extends SceneTree
var assertions:=0
var failures:=0
var world:=PackedByteArray()
var last_end:=PackedByteArray()
var peak:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	assertions+=1
	if not ok:failures+=1
	print("PASS " if ok else "FAIL ",label)
func sha(bytes:PackedByteArray)->PackedByteArray:
	var hash:=HashingContext.new();hash.start(HashingContext.HASH_SHA256);hash.update(bytes);return hash.finish()
func nonce()->PackedByteArray:
	var bytes:=PackedByteArray();bytes.resize(16);bytes.fill(9);return bytes
func journal()->RefCounted:
	var value:RefCounted=ClassDB.instantiate("NativeSessionJournal");value.configure(world,7);return value
func publish(owner:RefCounted,revision:int,payload:PackedByteArray)->bool:
	return owner.publish([{"key":"world/fixture","codec":"fixture.native","version":1,"expected":revision-1,"revision":revision,"removed":false,"payload":payload}]).ok
func pair(owner:RefCounted,cursor:int=0,epoch:int=7)->Array:
	var source:RefCounted=ClassDB.instantiate("NativeSessionCatchup");var client:RefCounted=ClassDB.instantiate("NativeSessionCatchup")
	check(source.configure_sender(owner,nonce(),cursor) and client.configure_receiver(world,epoch,nonce(),cursor),"native catch-up binds one existing world/epoch/nonce/cursor")
	return [source,client]
func drive(source:RefCounted,client:RefCounted)->bool:
	for i in 2000:
		var batch:Array=source.drain();var bytes:=0
		for frame:PackedByteArray in batch:
			bytes+=frame.size()
			if frame.decode_u16(6)==5:last_end=frame.duplicate()
			if not client.receive(frame):return false
		if batch.size()>16 or bytes>65536:return false
		peak=maxi(peak,source.state().inflight_bytes)
		if peak>65536:return false
		for frame:PackedByteArray in client.drain():
			if not source.receive(frame):return false
		if client.state().pending:return true
		if not source.state().error.is_empty() or not client.state().error.is_empty():return false
	return false
func finish(source:RefCounted,client:RefCounted)->bool:
	if not client.acknowledge_applied(client.state().through):return false
	for frame:PackedByteArray in client.drain():
		if not source.receive(frame):return false
	return true
func run()->void:
	GDExtensionManager.load_extension("res://addons/world_runtime/world_runtime.gdextension")
	if not ClassDB.class_exists("NativeSessionCatchup"):check(false,"native catch-up registers");quit(1);return
	world=sha("canonical public world".to_utf8_buffer())
	var history:=journal();var bytes:=PackedByteArray();bytes.resize(1024*1024);bytes.fill(31)
	check(publish(history,1,bytes) and publish(history,2,PackedByteArray([32])),"source commits products larger than one application byte-credit window")
	var flow:=pair(history);var source:RefCounted=flow[0];var client:RefCounted=flow[1]
	check(drive(source,client),"actual native byte stream delivers a complete validated journal batch within bounded windows")
	check(client.pending().commits.size()==2 and client.pending().commits[0].changes[0].payload==bytes,"stream preserves opaque canonical owner bytes and compound sequence boundaries")
	check(client.state().cursor==0 and source.state().cursor==0 and source.state().inflight_bytes==1,"verified arrival does not acknowledge the actual scene/collider publication")
	check(source.drain().is_empty() and not client.acknowledge_applied(1),"source waits without busy resending and partial publication cannot advance its frontier")
	var old_end:=last_end.duplicate()
	check(publish(history,3,PackedByteArray([33])) and source.state().current==3,"authoritative gameplay continues while a client installs an earlier view")
	check(finish(source,client) and source.state().cursor==2 and client.state().cursor==2 and not client.acknowledge_applied(2),"one applied acknowledgement advances both cursors exactly once")
	var begin:Array=source.drain()
	check(begin.size()==1 and client.receive(begin[0]) and client.receive(old_end),"late duplicate completion cannot overwrite a newer active batch identity")
	for frame:PackedByteArray in client.drain():check(source.receive(frame),"current/previous acknowledgement remains scoped to its exact batch")
	check(drive(source,client) and client.pending().after==2 and client.pending().through==3,"new commits catch up on the same stream without repeating the earlier batch")
	check(finish(source,client) and source.state().cursor==3,"later scene publication owns its separate applied frontier")
	check(source.drain().is_empty() and source.state().buffered_bytes==0 and client.state().buffered_bytes==0,"caught-up stream retains no batch payload or recurring serialization")
	check(not client.receive(old_end) or client.state().cursor==3,"old data cannot roll the accepted scene cursor backward")
	source.close();client.close();history.close()
	for scenario in ["corrupt","epoch","nonce"]:
		history=journal();publish(history,1,PackedByteArray([1,2,3]));flow=pair(history,0,8 if scenario=="epoch" else 7);source=flow[0];client=flow[1]
		begin=source.drain();var first:PackedByteArray=begin[0]
		if scenario=="nonce":
			first[8]^=1;check(not client.receive(first) and client.state().cursor==0,"foreign session nonce refuses before payload buffering")
		else:
			client.receive(first)
			for frame:PackedByteArray in client.drain():source.receive(frame)
			var refused:=false
			for frame:PackedByteArray in source.drain():
				if scenario=="corrupt" and frame.decode_u16(6)==3:frame[frame.size()-1]^=1
				if not client.receive(frame):refused=true;break
			check(refused and not client.state().pending and client.state().cursor==0,"invalid "+scenario+" never exposes owner products or advances the view")
		source.close();client.close();history.close()
	history=journal()
	for i in 260:publish(history,i+1,PackedByteArray([31]))
	flow=pair(history);source=flow[0];client=flow[1]
	check(source.drain().is_empty() and not source.state().error.is_empty() and history.state().sequence==260,"expired catch-up history explicitly requires a fresh baseline without blocking host commits")
	source.close();client.close();history.close()
	history=journal()
	for i in 20:publish(history,i+1,PackedByteArray([i+1]))
	flow=pair(history);source=flow[0];client=flow[1]
	check(drive(source,client) and client.pending().through==16 and finish(source,client),"per-batch commit cap retains the exact first sixteen operations")
	check(drive(source,client) and client.pending().after==16 and client.pending().through==20 and finish(source,client),"remaining commits continue from the applied watermark without loss")
	source.close();client.close();history.close()
	print("COOP_WORLD_CATCHUP_STREAM assertions=",assertions," failures=",failures," peak_inflight=",peak)
	quit(0 if failures==0 else 1)
