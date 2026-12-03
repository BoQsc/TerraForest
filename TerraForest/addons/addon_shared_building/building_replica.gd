# SPDX-License-Identifier: 0BSD
extends "res://addons/addon_network_peer/state_transfer.gd"
## A received view installs native committed data; it never replays a paid or
## authoring command. M04 and this owner share the same bounded chunk machinery.
var _service:WeakRef
var _native_observed:=-1
func configure(adapter:RefCounted,document:RefCounted,server:bool,service:RefCounted)->bool:
	if service==null:return false
	_operation=&"example.shared_building";_service=weakref(service)
	if not _configure_transfer(adapter,document,server,service):_service=null;return false
	_native_observed=document.native_revision()
	if server:document.changed.connect(_document_changed)
	return true
func close()->void:
	var document:RefCounted=_document.get_ref() if _document!=null else null
	if _server and document!=null and document.changed.is_connected(_document_changed):document.changed.disconnect(_document_changed)
	super.close();_service=null
func _committed(_peer:int,_request:Command,_result:Dictionary)->void:pass
func _document_changed()->void:
	var document:RefCounted=_document.get_ref()
	if document==null:return
	var previous:=_observed;var current:int=_revision_for(document)
	var bytes:PackedByteArray=document.capture_change(_native_observed)
	_native_observed=document.native_revision();_observed=current
	if bytes.is_empty():refresh();return
	var metadata:Dictionary=_metadata(document,true)
	metadata.previous=previous
	_enqueue_payload(bytes,[current,3,bytes.size(),digest(bytes),_operation,metadata],previous,current)
func _metadata(document:RefCounted,delta:bool)->Dictionary:
	var service:RefCounted=_service.get_ref()
	if service==null:return {}
	var out:Dictionary=service.projection_descriptor(document)
	if out.is_empty():return {}
	out=out.duplicate(true);out.delta=delta;out.dirty=document.dirty()
	if not delta:
		var stats:Dictionary=document.history_stats()
		out.native_revision=document.native_revision();out.undo_steps=stats.undo_steps;out.redo_steps=stats.redo_steps;out.history_bytes=stats.history_bytes
	return out
func _revision_for(_document:RefCounted)->int:
	var service:RefCounted=_service.get_ref()
	return service.revision() if service!=null else 0
func _capture_snapshot(document:RefCounted)->PackedByteArray:
	var service:RefCounted=_service.get_ref()
	return service.capture_projection(document,service._variants) if service!=null else PackedByteArray()
func _snapshot_header(document:RefCounted,bytes:PackedByteArray,current:int)->Array:
	return [current,2,bytes.size(),digest(bytes),_operation,_metadata(document,false)]
func _parse_header(fields:Array)->Dictionary:
	if fields.size()!=6 or not fields[5] is Dictionary:return {}
	var header:Dictionary=super._parse_header(fields.slice(0,5))
	if header.is_empty() or fields[1] not in [2,3]:return {}
	var metadata:Dictionary=fields[5]
	if not metadata.get("delta") is bool or metadata.delta!=(fields[1]==3) or not metadata.get("dirty") is bool:return {}
	var service:RefCounted=_service.get_ref()
	if service==null or (metadata.delta and not service.admit_projection(metadata)):return {}
	if metadata.delta:
		if not metadata.get("previous") is int or metadata.previous!=revision or header.revision!=revision+1:return {}
	else:
		for key:String in ["native_revision","undo_steps","redo_steps","history_bytes"]:
			if not metadata.get(key) is int or metadata[key]<0:return {}
		if metadata.undo_steps+metadata.redo_steps>128 or metadata.history_bytes>2097152:return {}
	header.metadata=metadata;return header
func _restore_snapshot(document:RefCounted,bytes:PackedByteArray,header:Dictionary)->bool:
	var meta:Dictionary=header.metadata
	var service:RefCounted=_service.get_ref()
	if service==null:return false
	if meta.delta:
		if not document.apply_projection(bytes,header.revision,meta.dirty):return false
		_stats.changes_applied+=1
	else:
		var candidate:Dictionary=service.prepare_projection(bytes)
		if candidate.is_empty() or candidate.revision!=header.revision or not service.admit_projection(meta,candidate.variants):return false
		var staged:RefCounted=document.prepare_projection(candidate.document,header.revision,meta.native_revision,meta.undo_steps,meta.redo_steps,meta.history_bytes,meta.dirty)
		if staged==null:return false
		var site:Dictionary=service.prepare_site_projection(candidate.placement,header.revision)
		if site.is_empty():return false
		var transaction:RefCounted=site.transaction
		if transaction!=null and not transaction.commit(true,document.projection_current.bind(staged)).ok:return false
		# The native final guard has run after arbitrary edit admission. No scene
		# callbacks occur between silent record installation and these pointer swaps.
		if not document.commit_projection(staged,false):return false
		service.accept_placement(candidate.placement,false);service.accept_variants(candidate.variants,false)
		service.accept_materials(site.get("materials"))
		service.accept_projection(meta)
		if transaction!=null:transaction.publish()
		document.changed.emit();service.notify_projection()
	service.accept_projection(meta)
	return true
