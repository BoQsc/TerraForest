# SPDX-License-Identifier: 0BSD
extends RefCounted
## One native document, one reflected mutation callable. No parallel edit schema.
const Wire=preload("wire.gd")
const Command=preload("res://addons/tf_runtime/api/command.gd")
const Dispatch=preload("res://addons/tf_runtime/engine/command_dispatch.gd")
const MAX_BYTES:=1024*1024
const CHUNK_BYTES:=Wire.MAX_CHUNK_BYTES-4
const MAX_CHANGES:=32
const MAX_CHANGE_BYTES:=128*1024
const TRANSFER_MSEC:=30000
const RESYNC_MSEC:=250
signal updated(revision:int)
signal unavailable(reason:String)
var ready:=false
var revision:=0
var _adapter:WeakRef
var _document:WeakRef
var _operation:StringName
var _server:=false
var _projection:RefCounted
var _session:RefCounted
var _local_request:=0
var _observed:=0
var _next_id:=0
var _generation:=0
var _outgoing:Dictionary={}
var _incoming:Dictionary={}
var _buffer:=PackedByteArray()
var _want_sync:=false
var _last_sync:=-RESYNC_MSEC
var _deadline:=0
var _stats:Dictionary={"snapshots_sent":0,"snapshots_applied":0,"changes_sent":0,"changes_applied":0,"queue_peak":0,"snapshot_bytes_peak":0,"resyncs":0}

func configure(adapter:RefCounted,document:RefCounted,handler:Callable,domain:StringName,server:bool)->bool:
	if _adapter!=null or adapter==null or document==null:return false
	_operation=Dispatch.operation_for(handler,domain)
	if _operation.is_empty() or handler.get_object()!=document:return false
	_projection=Dispatch.new();_session=RefCounted.new()
	if not _projection.register(handler,document.revision,domain) or not _projection.bind_actor(_session,document.owner_actor):
		_projection.close();_projection=null;_session=null;return false
	_adapter=weakref(adapter);_document=weakref(document);_server=server;_observed=document.revision()
	adapter.document_packet.connect(_receive);adapter.admitted.connect(_admitted)
	adapter.peer_left.connect(_left);adapter.stopped.connect(_stopped)
	adapter.command_applied.connect(_committed);adapter.polled.connect(_tick)
	return true
func close()->void:
	var adapter:RefCounted=_adapter.get_ref() if _adapter!=null else null
	if adapter!=null:
		adapter.document_packet.disconnect(_receive);adapter.admitted.disconnect(_admitted)
		adapter.peer_left.disconnect(_left);adapter.stopped.disconnect(_stopped)
		adapter.command_applied.disconnect(_committed);adapter.polled.disconnect(_tick)
	if _projection!=null:_projection.close()
	_projection=null;_session=null;_document=null;_adapter=null;_outgoing.clear();_incoming.clear();_buffer=PackedByteArray();ready=false
func stats()->Dictionary:return _stats.duplicate()
func operation()->StringName:return _operation
func resynchronize()->bool:
	var adapter:RefCounted=_adapter.get_ref() if _adapter!=null else null
	if _server or not ready or adapter==null or not adapter.connected():return false
	_resync("requested");return true
func authority_epoch()->int:
	var adapter:RefCounted=_adapter.get_ref() if _adapter!=null else null
	return adapter.epoch if ready and adapter!=null else 0
func submit(request:Command,expected_epoch:int)->bool:
	var adapter:RefCounted=_adapter.get_ref() if _adapter!=null else null
	return not _server and ready and adapter!=null and request!=null and request.operation==_operation and adapter.submit(request,expected_epoch)
static func digest(bytes:PackedByteArray)->String:
	var hash:=HashingContext.new();hash.start(HashingContext.HASH_SHA256);hash.update(bytes);return hash.finish().hex_encode()
func _admitted(peer:int,_actor:int,_last:int)->void:
	if _server:_start(peer)
	else:
		ready=false;_generation=0;_incoming.clear();_buffer=PackedByteArray();_want_sync=false
		_deadline=Time.get_ticks_msec()+TRANSFER_MSEC
func _left(peer:int)->void:_outgoing.erase(peer)
func _stopped(_reason:String)->void:
	ready=false;_generation=0;_outgoing.clear();_incoming.clear();_buffer=PackedByteArray();_want_sync=false
	unavailable.emit("disconnected")
func _start(peer:int)->void:
	var adapter:RefCounted=_adapter.get_ref();var document:RefCounted=_document.get_ref()
	if adapter==null or document==null or _next_id>=0xffffffff:return
	var current:int=document.revision()
	if current<0 or current>0xffffffff:return
	if _outgoing.has(peer):
		_outgoing[peer].bytes=PackedByteArray();_outgoing[peer].queue.clear()
	var bytes:PackedByteArray=document.capture_state()
	if bytes.is_empty() or bytes.size()>MAX_BYTES:adapter._reject(peer);return
	_next_id+=1
	var row:={"id":_next_id,"bytes":bytes,"offset":0,"snapshot":true,"revision":current,"queue":[],"queued_bytes":0,"waiting":[0,0],"deadline":Time.get_ticks_msec()+TRANSFER_MSEC,"last_resync":Time.get_ticks_msec()}
	_outgoing[peer]=row;_stats.snapshots_sent+=1
	_stats.snapshot_bytes_peak=maxi(_stats.snapshot_bytes_peak,bytes.size())
	_send(peer,Wire.Kind.SNAPSHOT_BEGIN,row.id,Wire.encode_value([current,document.schema_version,bytes.size(),digest(bytes),_operation]))
func _send(peer:int,kind:int,id:int,bytes:PackedByteArray)->void:
	var adapter:RefCounted=_adapter.get_ref()
	if adapter!=null and not adapter.send_document(peer,kind,id,bytes):adapter._reject(peer)
func _next(peer:int)->void:
	if not _outgoing.has(peer):return
	var row:Dictionary=_outgoing[peer]
	if row.snapshot:
		if row.offset<row.bytes.size():
			var end:=mini(row.offset+CHUNK_BYTES,row.bytes.size())
			var body:=PackedByteArray();body.resize(4);body.encode_u32(0,row.offset);body.append_array(row.bytes.slice(row.offset,end))
			row.offset=end;row.waiting=[0,end];_send(peer,Wire.Kind.SNAPSHOT_CHUNK,row.id,body)
		else:
			row.waiting=[2,row.offset];_send(peer,Wire.Kind.SNAPSHOT_END,row.id,PackedByteArray())
	elif not row.queue.is_empty():
		var change:Dictionary=row.queue.pop_front();row.queued_bytes-=change.bytes.size()
		row.waiting=[1,change.revision];row.deadline=Time.get_ticks_msec()+TRANSFER_MSEC
		_stats.changes_sent+=1;_send(peer,Wire.Kind.CHANGE,row.id,change.bytes)
	else:row.waiting=[]
func _committed(_peer:int,_request:Command,_result:Dictionary)->void:
	if not _server:return
	var adapter:RefCounted=_adapter.get_ref();var publication:Dictionary=adapter.active_commit()
	if publication.is_empty():return
	var packet:Dictionary=publication.command;var result:Dictionary=publication.result
	_observed=result.revision
	var bytes:=Wire.encode_value([packet.revision,result.revision,packet.operation,packet.arguments])
	for peer:int in _outgoing.keys():
		var row:Dictionary=_outgoing[peer]
		if packet.operation!=_operation or bytes.is_empty() or result.revision>0xffffffff or row.queue.size()>=MAX_CHANGES or row.queued_bytes+bytes.size()>MAX_CHANGE_BYTES:
			_start(peer);continue
		row.queue.append({"bytes":bytes,"revision":result.revision});row.queued_bytes+=bytes.size()
		_stats.queue_peak=maxi(_stats.queue_peak,row.queue.size())
		if row.waiting.is_empty():_next(peer)
func _receive(peer:int,packet:Dictionary)->void:
	var adapter:RefCounted=_adapter.get_ref()
	if adapter==null or packet.epoch!=adapter.epoch:return
	if _server:
		if not _outgoing.has(peer):return
		var row:Dictionary=_outgoing[peer]
		if packet.kind==Wire.Kind.RESYNC:
			if not packet.body.is_empty():adapter._reject(peer);return
			if Time.get_ticks_msec()-row.last_resync>=RESYNC_MSEC:_stats.resyncs+=1;_start(peer)
			return
		if packet.kind!=Wire.Kind.SNAPSHOT_ACK or packet.sequence<row.id:return
		var value:=Wire.decode_value(packet.body)
		if packet.sequence!=row.id or not value.ok or not value.value is Array or value.value.size()!=2 or not value.value[0] is int or not value.value[1] is int:adapter._reject(peer);return
		if value.value!=row.waiting:return
		if value.value[0]==2:row.snapshot=false;row.bytes=PackedByteArray()
		_next(peer);return
	if packet.kind==Wire.Kind.SNAPSHOT_BEGIN:_begin(packet);return
	if packet.sequence<_generation:return
	if packet.sequence!=_generation:_resync("unknown_transfer");return
	match packet.kind:
		Wire.Kind.SNAPSHOT_CHUNK:
			if _incoming.is_empty() or packet.body.size()<5:_resync("unexpected_chunk");return
			var offset:int=packet.body.decode_u32(0);var amount:int=packet.body.size()-4
			if offset!=_buffer.size() or amount>_incoming.size-_buffer.size():_resync("chunk_bounds");return
			_buffer.append_array(packet.body.slice(4));_ack(0,_buffer.size())
		Wire.Kind.SNAPSHOT_END:
			if _incoming.is_empty() or not packet.body.is_empty() or _buffer.size()!=_incoming.size or digest(_buffer)!=_incoming.hash:_resync("snapshot_integrity");return
			var document:RefCounted=_document.get_ref()
			if document==null or not document.validate_state(_buffer,_incoming.schema) or not document.restore_state(_buffer,_incoming.schema):_resync("native_snapshot_refused");return
			revision=_incoming.revision;var size:=_buffer.size();_incoming.clear();_buffer=PackedByteArray();ready=true;_want_sync=false
			_stats.snapshots_applied+=1;_ack(2,size);updated.emit(revision)
		Wire.Kind.CHANGE:_change(packet)
func _begin(packet:Dictionary)->void:
	if packet.sequence<=_generation:return
	var value:=Wire.decode_value(packet.body)
	if not value.ok or not value.value is Array or value.value.size()!=5:_resync("snapshot_header");return
	var fields:Array=value.value
	if not fields[0] is int or fields[0]<0 or fields[0]>0xffffffff or not fields[1] is int or not fields[2] is int or fields[2]<=0 or fields[2]>MAX_BYTES or not fields[3] is String or fields[3].length()!=64 or fields[4]!=_operation:_resync("snapshot_limits");return
	_generation=packet.sequence;ready=false;_buffer=PackedByteArray();_want_sync=false
	_incoming={"revision":fields[0],"schema":fields[1],"size":fields[2],"hash":fields[3]}
	_deadline=Time.get_ticks_msec()+TRANSFER_MSEC;_stats.snapshot_bytes_peak=maxi(_stats.snapshot_bytes_peak,fields[2]);_ack(0,0)
func _change(packet:Dictionary)->void:
	var value:=Wire.decode_value(packet.body)
	if not ready or not value.ok or not value.value is Array or value.value.size()!=4:_resync("change_header");return
	var fields:Array=value.value
	if not fields[0] is int or not fields[1] is int or fields[0]<0 or fields[1]<0 or fields[1]>0xffffffff or fields[2]!=_operation or not fields[3] is Array:_resync("change_values");return
	if fields[1]<=revision:_ack(1,fields[1]);return
	if fields[0]!=revision or fields[1]!=revision+1:_resync("revision_gap");return
	var document:RefCounted=_document.get_ref()
	if document==null:_resync("document_unavailable");return
	var request:=Command.new(_local_request+1,_operation,fields[3],document.revision())
	var result:Dictionary=_projection.execute(_session,request)
	if not result.ok or not result.get("changed",false):_resync("projection_refused");return
	_local_request+=1;revision=fields[1];_stats.changes_applied+=1;_ack(1,revision);updated.emit(revision)
func _ack(phase:int,index:int)->void:_send(1,Wire.Kind.SNAPSHOT_ACK,_generation,Wire.encode_value([phase,index]))
func _resync(reason:String)->void:
	if ready:_deadline=Time.get_ticks_msec()+TRANSFER_MSEC
	ready=false;_incoming.clear();_buffer=PackedByteArray();_want_sync=true;unavailable.emit(reason)
func _tick()->void:
	var adapter:RefCounted=_adapter.get_ref();var document:RefCounted=_document.get_ref()
	if adapter==null or document==null:return
	var now:=Time.get_ticks_msec()
	if _server:
		if document.revision()!=_observed:
			_observed=document.revision()
			for peer:int in _outgoing.keys():_start(peer)
		for peer:int in _outgoing.keys():
			var row:Dictionary=_outgoing[peer]
			if not row.waiting.is_empty() and now>=row.deadline:adapter._reject(peer)
	elif adapter.connected():
		if not ready and now>=_deadline:adapter._reject(1);return
		if _want_sync and now-_last_sync>=RESYNC_MSEC:
			_last_sync=now;_stats.resyncs+=1
			_send(1,Wire.Kind.RESYNC,_generation,PackedByteArray())
