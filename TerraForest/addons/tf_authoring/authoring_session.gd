# SPDX-License-Identifier: 0BSD
extends "res://addons/tf_runtime/api/state_provider.gd"
## Small owned authoring document. Native blocks own edits, history, validation,
## asset capture and serialization. GUI and transport consume these same methods.
signal retired
signal catalog_changed
const Workspace=preload("building_workspace.gd")
const Sources=preload("prefab_sources.gd")
const MAX_BYTES:=1024*1024
const BuildingPack=preload("building_pack.gd")
var _pack:=BuildingPack.new()
var owner_actor:=1
var _document:Node3D
var _closed:=false
var _busy:=false
var _revision:=0
var _scope:WeakRef
var sources:RefCounted
var _whole:RefCounted
var _change_limit:=0
var _state_budget:=MAX_BYTES
var _remote_view:=false
var _clean_revision:=0
var _clean_state:=PackedByteArray()
class ProjectionCandidate:
	extends RefCounted
	var owner:int
	var previous:int
	var revision:int
	var dirty:bool
	var bytes:PackedByteArray
	var native:RefCounted
	var preview:Node3D
	func _notification(what:int)->void:
		if what==NOTIFICATION_PREDELETE and is_instance_valid(preview):preview.free()
var document:Node3D:
	get:return _document
func prepare(context:RefCounted)->bool:
	if not prepare_detached(context):return false
	if context.world!=null and not context.subscribe(context.world.packages.changed,func(_revision:int):sources.invalidate_catalog();catalog_changed.emit()):return false
	return context.provide_state(self) and context.provide("editor.tool",context.package_id,self)
## Reuse the complete native document without publishing another editor or save
## owner. A composition provider decides how its detached view is registered.
func prepare_detached(context:RefCounted)->bool:
	if context==null or context.cancelled or _scope!=null or _closed:return false
	identity=context.package_id+".scene";_scope=weakref(context)
	schema_version=2;sources=Sources.new(context)
	_document=ClassDB.instantiate("NativeBlockWorld")
	if _document==null:return false
	_document.set_process(false)
	_clean_state=_document.capture_snapshot()
	return _document.configure_history(2097152,128)
func material_catalog()->RefCounted:
	var scope:RefCounted=_scope.get_ref() if _scope!=null else null
	if scope==null or scope.cancelled:return null
	var entries:Array=scope.entries("material.catalog")
	return entries[0].value if entries.size()==1 else null
func title()->String:return "Scene workshop"
func activate()->bool:return not _closed and _document!=null
func quiesce()->bool:return not _busy and not _pack.busy()
func deactivate()->void:
	_pack.close()
	_closed=true;retired.emit()
	if is_instance_valid(_document):_document.free()
	_document=null
	_whole=null;sources=null
func _notification(what:int)->void:
	if what==NOTIFICATION_PREDELETE and is_instance_valid(_document):_document.free()
func revision()->int:return _revision
func dirty()->bool:return _revision!=_clean_revision
func complete_document()->bool:return _whole!=null
func source_identity()->Dictionary:return _whole.source_identity() if _whole!=null else {"kind":"legacy_blank","document_to_source":Transform3D.IDENTITY}
func history_stats()->Dictionary:return _whole.stats() if _whole!=null else _document.history_stats()
func document_stats()->Dictionary:return _whole.stats() if _whole!=null else _document.stats()
func capture_preview()->PackedByteArray:return _whole.capture_blocks() if _whole!=null else capture_state()
func model_buffers()->Dictionary:return _whole.model_buffers() if _whole!=null else {}
func pick_model(from:Vector3,to:Vector3)->Dictionary:return _whole.pick_model(from,to) if _whole!=null else {"index":-1}
func selected_parts()->Dictionary:return _whole.selection() if _whole!=null else {"cells":AABB(),"models":PackedInt32Array()}
## Optional composition support. Local authoring keeps its original limits and
## journal costs until an authority explicitly enables committed change export.
func configure_changes(byte_limit:int)->bool:
	if _closed or _busy or _remote_view or byte_limit<0 or byte_limit>MAX_BYTES or (byte_limit>0 and byte_limit<336):return false
	if _whole!=null and not _whole.configure_changes(byte_limit):return false
	_change_limit=byte_limit;return true
func native_revision()->int:return _whole.revision() if _whole!=null else -1
func configure_state_budget(byte_limit:int)->bool:
	if _closed or _busy or _remote_view or byte_limit<256 or byte_limit>MAX_BYTES:return false
	if _whole!=null and not _whole.configure_state_budget(byte_limit):return false
	_state_budget=byte_limit;return true
func capture_change(previous_native_revision:int)->PackedByteArray:
	return _whole.capture_change(previous_native_revision) if _whole!=null else PackedByteArray()
## A received view is deliberately detached from the saved authoritative draft.
## Native validation and history flags belong to the same candidate publication.
func restore_projection(bytes:PackedByteArray,view_revision:int,native_revision:int,undo_steps:int,redo_steps:int,history_bytes:int,dirty:bool=false,notify:bool=true)->bool:
	var candidate:=prepare_projection(bytes,view_revision,native_revision,undo_steps,redo_steps,history_bytes,dirty)
	return commit_projection(candidate,notify)
func prepare_projection(bytes:PackedByteArray,view_revision:int,native_revision:int,undo_steps:int,redo_steps:int,history_bytes:int,dirty:bool=false)->RefCounted:
	if _closed or _busy or view_revision<0:return null
	var candidate:RefCounted=ClassDB.instantiate("NativeAuthoringDocument")
	if not candidate.configure_state_budget(_state_budget) or not candidate.configure_changes(_change_limit) or not candidate.restore_projection(bytes,native_revision,undo_steps,redo_steps,history_bytes):return null
	var staged:=ProjectionCandidate.new()
	staged.owner=get_instance_id();staged.previous=_revision;staged.revision=view_revision;staged.dirty=dirty;staged.bytes=bytes;staged.native=candidate
	staged.preview=ClassDB.instantiate("NativeBlockWorld")
	if not staged.preview.restore_snapshot(candidate.capture_blocks()) or not staged.preview.configure_history(0,0):return null
	staged.preview.set_process(false);return staged
func projection_current(candidate:RefCounted)->bool:
	return candidate is ProjectionCandidate and not _closed and not _busy and candidate.owner==get_instance_id() and candidate.previous==_revision and candidate.native!=null and is_instance_valid(candidate.preview)
func commit_projection(candidate:RefCounted,notify:bool=true)->bool:
	if not projection_current(candidate):return false
	var old:=_document
	_whole=candidate.native;_document=candidate.preview;candidate.preview=null;_remote_view=true
	_revision=candidate.revision;_clean_revision=-1 if candidate.dirty else _revision;_clean_state=candidate.bytes
	old.free()
	if notify:changed.emit()
	return true
func apply_projection(bytes:PackedByteArray,view_revision:int,dirty:bool=false)->bool:
	if _closed or _busy or not _remote_view or _whole==null or view_revision!=_revision+1:return false
	_busy=true
	var result:Dictionary=_whole.apply_change(bytes,_whole.revision())
	if not result.ok:_busy=false;return false
	if not _document.restore_snapshot(_whole.capture_blocks()):_busy=false;return false
	_revision=view_revision;_clean_revision=-1 if dirty else _revision;_document.set_process(false);changed.emit();_busy=false;return true
func open_source(actor:int,identity:String,discard_dirty:bool=false)->Dictionary:
	if not _admitted(actor):return {"ok":false,"reason":"author_unavailable"}
	if dirty() and not discard_dirty:return {"ok":false,"reason":"dirty_document"}
	return _open_prepared(sources.prepare(identity))
func open_selection(actor:int,discard_dirty:bool=false)->Dictionary:
	if not _admitted(actor):return {"ok":false,"reason":"author_unavailable"}
	if dirty() and not discard_dirty:return {"ok":false,"reason":"dirty_document"}
	return _open_prepared(sources.capture_selection())
func open_asset(actor:int,asset:Resource,descriptor:Dictionary,discard_dirty:bool=false)->Dictionary:
	if not _admitted(actor):return {"ok":false,"reason":"author_unavailable"}
	if dirty() and not discard_dirty:return {"ok":false,"reason":"dirty_document"}
	return _open_prepared(sources.prepare_asset(asset,descriptor))
func _open_prepared(prepared:Dictionary)->Dictionary:
	if not prepared.get("ok",false):return prepared
	_busy=true
	var candidate:RefCounted=ClassDB.instantiate("NativeAuthoringDocument")
	if not candidate.configure_state_budget(_state_budget) or not candidate.configure_changes(_change_limit):_busy=false;return {"ok":false,"reason":"native_change_configuration_refused"}
	var result:Dictionary=candidate.open_source(prepared.asset,prepared.source)
	if not result.ok:_busy=false;return result
	if not _document.restore_snapshot(candidate.capture_blocks()):_busy=false;return {"ok":false,"reason":"native_projection_refused"}
	_whole=candidate;_document.configure_history(0,0)
	_clean_revision=_revision+1
	_clean_state=_whole.capture_state()
	return _finished(true,true)
func new_scene(actor:int,discard_dirty:bool=false)->Dictionary:
	if not _admitted(actor):return {"ok":false,"reason":"author_unavailable"}
	if dirty() and not discard_dirty:return {"ok":false,"reason":"dirty_document"}
	var blank:Resource=ClassDB.instantiate("NativeBlockPrefab")
	return _open_prepared(sources.prepare_asset(blank,{"id":"blank","kind":"blank"}))
func apply_compound(actor:int,cells:PackedInt32Array,models:Array)->Dictionary:
	if not _admitted(actor) or _whole==null:return {"ok":false,"reason":"complete_document_required"}
	if not sources.dependencies_available(_whole.capture_asset()):return {"ok":false,"reason":"missing_dependency"}
	var definitions:Dictionary={};var available:Dictionary=sources.model_catalog()
	for edit:Variant in models:
		if not edit is Dictionary or not edit.get("value") is Dictionary:continue
		var key:Variant=edit.value.get("model")
		if typeof(key)==TYPE_STRING and available.has(key):definitions[key]=available[key].bounds
	_busy=true
	return _whole_finished(_whole.apply(cells,models,_whole.revision(),definitions))
func select_parts(actor:int,cells:AABB,models:PackedInt32Array)->Dictionary:
	if not _admitted(actor) or _whole==null:return {"ok":false,"reason":"complete_document_required"}
	return select_view(cells,models)
## Selection is view-local. Remote mutation intents carry its explicit values;
## selecting a received view never changes authority history or saved data.
func select_view(cells:AABB,models:PackedInt32Array)->Dictionary:
	if _closed or _busy or _whole==null:return {"ok":false,"reason":"complete_document_required"}
	return _whole.select(cells,models)
func transform_parts(actor:int,offset:Vector3i,turns:int,duplicate:bool=false,erase:bool=false)->Dictionary:
	if not _admitted(actor) or _whole==null:return {"ok":false,"reason":"complete_document_required"}
	if not sources.dependencies_available(_whole.capture_asset()):return {"ok":false,"reason":"missing_dependency"}
	_busy=true
	return _whole_finished(_whole.transform_selection(offset,turns,duplicate,erase,_whole.revision()))
func _whole_finished(result:Dictionary)->Dictionary:
	if not result.ok:_busy=false;return result
	if result.changed and not _document.restore_snapshot(_whole.capture_blocks()):
		_busy=false;return {"ok":false,"reason":"native_projection_refused"}
	return _finished(true,result.changed)
func save_variant(actor:int,title:String)->Dictionary:
	if not _admitted(actor):return {"ok":false,"reason":"author_unavailable"}
	_busy=true
	var result:Dictionary=sources.publish(capture_asset(),title,source_identity())
	if result.get("ok",false):_clean_revision=_revision;_clean_state=capture_state();catalog_changed.emit()
	_busy=false;return result
func place_variant(actor:int,asset:Resource)->Dictionary:
	if not _admitted(actor):return {"ok":false,"reason":"author_unavailable"}
	return sources.place(asset)
func saved_variants()->Array[Resource]:
	var library:RefCounted=sources.library() if sources!=null else null
	return library.assets.duplicate() if library!=null else []
func begin_export(actor:int,identities:PackedStringArray,identity:String,version:String,destination:String,original_rights:bool)->Dictionary:
	if not _admitted(actor):return {"ok":false,"reason":"author_unavailable"}
	var selected:Array[Resource]=[]
	for asset:Resource in saved_variants():
		if asset.get_meta("tf_variant_id","") in identities:selected.append(asset)
	if selected.size()!=identities.size():return {"ok":false,"reason":"Saved variant selection changed"}
	return _pack.begin(_scope.get_ref(),selected,identity,version,destination,original_rights)
func export_busy()->bool:return _pack.busy()
func poll_export(actor:int)->Dictionary:
	return _pack.poll() if actor==owner_actor and not _closed else {}
func cancel_export(actor:int)->void:
	if actor==owner_actor:_pack.cancel()
func offer_export(actor:int,archive:String)->Dictionary:
	if not _admitted(actor):return {"ok":false,"reason":"author_unavailable"}
	return sources.offer_export(archive)
func keep_draft(actor:int)->Dictionary:
	if not _admitted(actor):return {"ok":false,"reason":"author_unavailable"}
	_clean_revision=_revision;_clean_state=capture_state();return {"ok":true,"revision":_revision}
func discard_changes(actor:int)->Dictionary:
	if not _admitted(actor):return {"ok":false,"reason":"author_unavailable"}
	var schema:=2 if _clean_state.slice(0,4).get_string_from_ascii()=="TFAD" else 1
	return {"ok":restore_state(_clean_state,schema),"revision":_revision}
func create_panel()->Control:return Workspace.new(self) if not _closed else null
func edit(actor:int,position:Vector3,word:int)->Dictionary:
	if not _admitted(actor):return {"ok":false,"reason":"author_unavailable"}
	if _whole!=null:
		if not position.is_finite() or position!=position.floor() or position.x< -4095 or position.x>4095 or position.y< -4095 or position.y>4095 or position.z< -4095 or position.z>4095 or word<0 or word>65535:return {"ok":false,"reason":"document_bounds_or_word"}
		return apply_compound(actor,PackedInt32Array([int(position.x),int(position.y),int(position.z),word]),[])
	if not position.is_finite() or position!=position.floor() or position.x<0 or position.y<0 or position.z<0 or position.x>=32 or position.y>=32 or position.z>=32:return {"ok":false,"reason":"document_bounds"}
	if word < -2147483648 or word > 2147483647:return {"ok":false,"reason":"invalid_word"}
	var before:int=_document.get_cell(Vector3i(position));_busy=true
	var ok:bool=_document.set_cells(PackedInt32Array([int(position.x),int(position.y),int(position.z),word]))
	return _finished(ok,ok and before!=_document.get_cell(Vector3i(position)))
func undo(actor:int)->Dictionary:
	if not _admitted(actor):return {"ok":false,"reason":"author_unavailable"}
	if _whole!=null:
		if not sources.dependencies_available(_whole.capture_asset()):return {"ok":false,"reason":"missing_dependency"}
		_busy=true;return _whole_finished(_whole.undo(_whole.revision()))
	_busy=true;var ok:bool=_document.undo();return _finished(ok,ok)
func redo(actor:int)->Dictionary:
	if not _admitted(actor):return {"ok":false,"reason":"author_unavailable"}
	if _whole!=null:
		if not sources.dependencies_available(_whole.capture_asset()):return {"ok":false,"reason":"missing_dependency"}
		_busy=true;return _whole_finished(_whole.redo(_whole.revision()))
	_busy=true;var ok:bool=_document.redo();return _finished(ok,ok)
func _admitted(actor:int)->bool:return not _closed and not _busy and not _remote_view and _document!=null and actor==owner_actor and actor>0
func _finished(ok:bool,mutated:bool)->Dictionary:
	_document.set_process(false)
	if mutated:_revision+=1;changed.emit()
	_busy=false
	return {"ok":true,"changed":mutated,"revision":_revision} if ok else {"ok":false,"reason":"native_edit_refused"}
func capture_asset()->Resource:
	if _whole!=null:return _whole.capture_asset()
	return _document.capture_prefab(Vector3i.ZERO,Vector3i(32,32,32)) if not _closed else null
func capture_state()->PackedByteArray:return _whole.capture_state() if _whole!=null else (_document.capture_snapshot() if _document!=null else PackedByteArray())
func validate_state(bytes:PackedByteArray,schema:int)->bool:
	if schema not in [1,2] or bytes.size()>MAX_BYTES or _document==null:return false
	if schema==2 and bytes.slice(0,4).get_string_from_ascii()=="TFAD":return ClassDB.instantiate("NativeAuthoringDocument").validate_state(bytes)
	return _document.validate_snapshot(bytes)
func restore_state(bytes:PackedByteArray,schema:int)->bool:
	if _closed or _busy or not validate_state(bytes,schema):return false
	if schema==2 and bytes.slice(0,4).get_string_from_ascii()=="TFAD":
		var candidate:RefCounted=ClassDB.instantiate("NativeAuthoringDocument")
		if not candidate.configure_state_budget(_state_budget) or not candidate.configure_changes(_change_limit) or not candidate.restore_state(bytes) or not _document.restore_snapshot(candidate.capture_blocks()):return false
		_whole=candidate;_document.configure_history(0,0)
	else:
		if not _document.restore_snapshot(bytes):return false
		_whole=null;_document.configure_history(2097152,128)
	_remote_view=false;_document.set_process(false);_revision+=1;_clean_revision=_revision;_clean_state=bytes;changed.emit();return true
