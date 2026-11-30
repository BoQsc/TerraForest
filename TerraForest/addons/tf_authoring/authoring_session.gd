# SPDX-License-Identifier: 0BSD
extends "res://addons/tf_runtime/api/state_provider.gd"
## Small owned authoring document. Native blocks own edits, history, validation,
## asset capture and serialization. GUI and transport consume these same methods.
signal retired
const Workspace=preload("building_workspace.gd")
const MAX_BYTES:=1024*1024
var owner_actor:=1
var _document:Node3D
var _closed:=false
var _busy:=false
var _revision:=0
var _scope:WeakRef
var document:Node3D:
	get:return _document
func prepare(context:RefCounted)->bool:
	identity=context.package_id+".scene";_scope=weakref(context)
	_document=ClassDB.instantiate("NativeBlockWorld")
	if _document==null:return false
	_document.set_process(false)
	return _document.configure_history(2097152,128) and context.provide_state(self) and context.provide("editor.tool",context.package_id,self)
func material_catalog()->RefCounted:
	var scope:RefCounted=_scope.get_ref() if _scope!=null else null
	if scope==null or scope.cancelled:return null
	var entries:Array=scope.entries("material.catalog")
	return entries[0].value if entries.size()==1 else null
func title()->String:return "Scene workshop"
func activate()->bool:return not _closed and _document!=null
func quiesce()->bool:return not _busy
func deactivate()->void:
	_closed=true;retired.emit()
	if is_instance_valid(_document):_document.free()
	_document=null
func _notification(what:int)->void:
	if what==NOTIFICATION_PREDELETE and is_instance_valid(_document):_document.free()
func revision()->int:return _revision
func create_panel()->Control:return Workspace.new(self) if not _closed else null
func edit(actor:int,position:Vector3,word:int)->Dictionary:
	if not _admitted(actor):return {"ok":false,"reason":"author_unavailable"}
	if not position.is_finite() or position!=position.floor() or position.x<0 or position.y<0 or position.z<0 or position.x>=32 or position.y>=32 or position.z>=32:return {"ok":false,"reason":"document_bounds"}
	if word < -2147483648 or word > 2147483647:return {"ok":false,"reason":"invalid_word"}
	var before:int=_document.get_cell(Vector3i(position));_busy=true
	var ok:bool=_document.set_cells(PackedInt32Array([int(position.x),int(position.y),int(position.z),word]))
	return _finished(ok,ok and before!=_document.get_cell(Vector3i(position)))
func undo(actor:int)->Dictionary:
	if not _admitted(actor):return {"ok":false,"reason":"author_unavailable"}
	_busy=true;var ok:bool=_document.undo();return _finished(ok,ok)
func redo(actor:int)->Dictionary:
	if not _admitted(actor):return {"ok":false,"reason":"author_unavailable"}
	_busy=true;var ok:bool=_document.redo();return _finished(ok,ok)
func _admitted(actor:int)->bool:return not _closed and not _busy and _document!=null and actor==owner_actor and actor>0
func _finished(ok:bool,mutated:bool)->Dictionary:
	_document.set_process(false)
	if mutated:_revision+=1;changed.emit()
	_busy=false
	return {"ok":true,"changed":mutated,"revision":_revision} if ok else {"ok":false,"reason":"native_edit_refused"}
func capture_asset()->Resource:
	return _document.capture_prefab(Vector3i.ZERO,Vector3i(32,32,32)) if not _closed else null
func capture_state()->PackedByteArray:return _document.capture_snapshot() if _document!=null else PackedByteArray()
func validate_state(bytes:PackedByteArray,schema:int)->bool:return schema==1 and bytes.size()<=MAX_BYTES and _document!=null and _document.validate_snapshot(bytes)
func restore_state(bytes:PackedByteArray,schema:int)->bool:
	if _closed or _busy or not validate_state(bytes,schema) or not _document.restore_snapshot(bytes):return false
	_document.set_process(false);_revision+=1;changed.emit();return true
