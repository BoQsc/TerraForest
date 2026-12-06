# SPDX-License-Identifier: 0BSD
extends "world_transfer.gd"
## The same sleeping stream worker and physical transport; only native framing
## and immutable batches cross this scene boundary.
signal batch_ready(batch:Dictionary)
var _last_batch:=-1
func start_history_source(port:RefCounted,peer:int,journal:RefCounted,nonce:PackedByteArray,watermark:int)->bool:
	return _start(port,peer,{"catchup":true,"sender":true,"journal":journal,"nonce":nonce,"watermark":watermark})
func start_history_receiver(port:RefCounted,world:PackedByteArray,epoch:int,nonce:PackedByteArray,watermark:int)->bool:
	return _start(port,1,{"catchup":true,"sender":false,"world":world,"epoch":epoch,"nonce":nonce,"watermark":watermark})
func wake_source()->void:
	if _worker!=null:_worker.nudge()
func acknowledge_scene(through:int)->bool:return _worker!=null and _worker.applied(through)
func _poll()->void:
	if _worker==null or _failed:return
	var result:Dictionary=_worker.take(_outgoing.is_empty());_snapshot=result.state
	if not _snapshot.get("error","").is_empty():_refuse(_snapshot.error);return
	if _outgoing.is_empty():_outgoing=result.frames
	if not _prepared and _snapshot.get("configured",false):_prepared=true;prepared.emit({})
	if _worker==null:return
	while not _outgoing.is_empty():
		if not _port.send_stream(_peer,_lane,_sequence,_outgoing[0]):break
		_sequence=(_sequence+1)&0xffffffff;_outgoing.pop_front()
	var batch:Dictionary=result.batch
	if not batch.is_empty() and int(batch.through)>_last_batch:
		_last_batch=batch.through;batch_ready.emit(batch)
