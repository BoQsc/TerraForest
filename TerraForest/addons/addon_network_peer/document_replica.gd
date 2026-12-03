# SPDX-License-Identifier: 0BSD
extends "state_transfer.gd"
## Standalone M04 command projection over shared bounded transfer machinery.
## Its reflected operation and existing wire format are preserved.
const Dispatch=preload("res://addons/tf_runtime/engine/command_dispatch.gd")
var _projection:RefCounted
var _session:RefCounted
var _local_request:=0
func configure(adapter:RefCounted,document:RefCounted,handler:Callable,domain:StringName,server:bool)->bool:
	if _adapter!=null or adapter==null or document==null:return false
	_operation=Dispatch.operation_for(handler,domain)
	if _operation.is_empty() or handler.get_object()!=document:return false
	_projection=Dispatch.new();_session=RefCounted.new()
	if not _projection.register(handler,document.revision,domain) or not _projection.bind_actor(_session,document.owner_actor):
		_projection.close();_projection=null;_session=null;return false
	if not _configure_transfer(adapter,document,server):
		_projection.close();_projection=null;_session=null;return false
	return true
func close()->void:
	super.close()
	if _projection!=null:_projection.close()
	_projection=null;_session=null
func _accepts_operation(operation_id:StringName)->bool:return operation_id==_operation
func _committed_bytes(publication:Dictionary)->PackedByteArray:
	var packet:Dictionary=publication.command;var result:Dictionary=publication.result
	return Wire.encode_value([packet.revision,result.revision,packet.operation,packet.arguments])
func _apply_committed(document:RefCounted,fields:Array)->bool:
	var request:=Command.new(_local_request+1,_operation,fields[3],document.revision())
	var result:Dictionary=_projection.execute(_session,request)
	if not result.ok or not result.get("changed",false):return false
	_local_request+=1;return true
