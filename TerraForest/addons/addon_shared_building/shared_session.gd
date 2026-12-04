# SPDX-License-Identifier: 0BSD
extends "res://addons/tf_runtime/api/state_provider.gd"
## Owns composition, admission and a detached authoritative editor. Remote views
## are separately owned and never replace the package's saved authoring state.
const Author=preload("res://addons/tf_authoring/authoring_session.gd")
const Dispatch=preload("res://addons/tf_runtime/engine/command_dispatch.gd")
const Definitions=preload("res://addons/tf_content/prefab_definition.gd")
const Replica=preload("building_replica.gd")
const SessionPanel=preload("shared_panel.gd")
const Catalog=preload("variant_catalog.gd")
const Placement=preload("placement_service.gd")
const Wire=preload("res://addons/addon_network_peer/wire.gd")
const Command=preload("res://addons/tf_runtime/api/command.gd")
const MAX_PEERS:=2
const MAX_MODELS:=16
const MAX_PACKAGES:=32
enum Mode {IDLE,HOST,CLIENT}
signal binding_changed
signal completed(operation:StringName,result:Dictionary)
signal placement_finished(ticket:String,result:Dictionary)
signal placement_started(result:Dictionary)
signal connection_failed(reason:String)
signal collision_view_changed
var mode:=Mode.IDLE
var writer_actor:=1
var writer_generation:=0
var content_generation:=0
var _revision:=0
var _catalog:RefCounted=Catalog.new()
var _variants:Array[Resource]=[]
var _variant_payloads:Dictionary={}
var _retained_content:Dictionary={}
var _received_variants:Array[Resource]=[]
var _scope:WeakRef
var _authority:RefCounted
var _projection:RefCounted
var _transport:WeakRef
var _previous_dispatcher:WeakRef
var _commands:RefCounted
var _host_actor:RefCounted
var _known_actors:Dictionary={1:true}
var _stream_actors:Dictionary={1:true}
var _next_actor:=2
var _closed:=false
var _transitioning:=false
var _replica:RefCounted
var _projection_key:=""
var _projection_source:Dictionary={}
var _admitted_source:Dictionary={}
var _remote_content_generation:=0
var _operations:Dictionary={}
var _host_request:=0
var _intent:Dictionary={}
var _placement:RefCounted=Placement.new()
var _remote_placement:Dictionary={}
var _site_reservation:=0
var _game_port:RefCounted
var _game_owner:WeakRef
var _game_readonly:=false
var _collision_cached:=false
var _collision_stamp:Dictionary={}
var _placement_events:Array[Dictionary]=[]
var _materials_view:RefCounted
var _placement_request:=false

func prepare(context:RefCounted)->bool:
	if _scope!=null or context==null or context.cancelled:return false
	if not ClassDB.class_exists("NativeStructurePatchTransaction") or not ClassDB.class_has_method("NativeAuthoringDocument",&"capture_change"):return false
	if not ClassDB.class_has_method("NativeAuthoringDocument",&"configure_state_budget") or not ClassDB.class_has_method("NativePrefabPlacement",&"commit_paid"):return false
	if not ClassDB.class_has_method("NativePlayerInventory",&"snapshot_view"):return false
	_scope=weakref(context);_authority=Author.new()
	identity=context.package_id+".session";schema_version=1
	if not _authority.prepare_detached(context):return false
	if context.world!=null:
		content_generation=context.world.packages.revision
		if not context.subscribe(context.world.packages.changed,_catalog_changed):return false
		var hud:Object=context.world.component("player_hud")
		if hud!=null and hud.has_signal("inventory_changed") and not context.subscribe(Signal(hud,&"inventory_changed"),_materials_changed):return false
	_authority.changed.connect(_document_changed)
	_placement.changed.connect(_placement_changed);_placement.finished.connect(_placement_finished)
	connection_failed.connect(_connection_refused)
	return _catalog.prepare(context) and context.provide_state(self) and context.provide("editor.session",context.package_id,self) and context.provide("construction.authority",context.package_id,self) and context.provide("session.domain",context.package_id,self)
func activate()->bool:return not _closed and _authority!=null and _authority.activate() and _catalog.activate()
func _connection_refused(_reason:String)->void:_transitioning=false;changed.emit()
func revision()->int:return _revision
func _document_changed()->void:_revision+=1;changed.emit()
func _result(value:Dictionary)->Dictionary:
	if value.get("ok",false):value["revision"]=_revision
	return value
func quiesce()->bool:
	var adapter:RefCounted=_adapter()
	var context:RefCounted=_context()
	var closing:bool=context!=null and context.world!=null and context.world.scene!=null and context.world.scene.get("shutdown_requested")==true
	return (not _transitioning or (closing and mode==Mode.IDLE and adapter==null)) and _placement.quiesce() and (_authority==null or _authority.quiesce()) and (adapter==null or adapter.quiesce())
func deactivate()->void:
	if not quiesce():return
	leave()
	_placement.close()
	if _authority!=null:_authority.deactivate()
	_catalog.deactivate();_variants.clear();_received_variants.clear()
	_authority=null;_scope=null;_closed=true
func authoritative_document()->RefCounted:return _authority
func projected_document()->RefCounted:return _projection
func replication()->RefCounted:return _replica
func title()->String:return "Shared building"
func create_panel()->Control:return SessionPanel.new(self) if not _closed else null
func builders()->PackedInt32Array:
	var actors:Array=_known_actors.keys();actors.sort();return PackedInt32Array(actors)
func local_actor()->int:
	var adapter:RefCounted=_adapter()
	return adapter.actor if mode==Mode.CLIENT and adapter!=null else 1
func can_write(actor:int,generation:int)->bool:
	return mode==Mode.HOST and not _closed and actor==writer_actor and generation==writer_generation and _known_actors.has(actor)
func _adapter()->RefCounted:return _transport.get_ref() if _transport!=null else null
func _context()->RefCounted:return _scope.get_ref() if _scope!=null else null
func _catalog_changed(revision:int)->void:
	# Capture still-live native owners before package teardown. Missing optional
	# content makes active operations unavailable, never the saved value records.
	if _placement.configured():_placement.capture_snapshot()
	var context:RefCounted=_context()
	if _placement.configured() and _placement.collections().size()!=_placement._collections.size() and context!=null and context.world!=null:
		var structures:Object=context.world.component("structures")
		if structures!=null:_placement.rebind_models(structures.all_model_collections())
	content_generation=revision
	_projection_key="";_projection_source.clear();_admitted_source.clear()
	for document:RefCounted in [_authority,_projection]:
		if document!=null:document.sources.invalidate_catalog();document.catalog_changed.emit()
	if _replica!=null:_replica.refresh()
	changed.emit()

func _bind_transport(retain_builders:bool=false)->Dictionary:
	var context:RefCounted=_context()
	if _closed or context==null or context.cancelled or mode!=Mode.IDLE:return {"ok":false,"reason":"session_unavailable"}
	if not _authority.quiesce():return {"ok":false,"reason":"local_work_pending"}
	if _transport!=null and not leave():return {"ok":false,"reason":"session_busy"}
	var adapters:Array=[]
	if _game_port!=null:adapters.append(_game_port)
	else:
		for entry:Dictionary in context.entries("transport.adapter"):
			var candidate:RefCounted=entry.value
			if candidate.has_method("acquire_document") and candidate.has_method("current_dispatcher"):adapters.append(candidate)
	if adapters.size()!=1:return {"ok":false,"reason":"one_transport_required"}
	var adapter:RefCounted=adapters[0]
	if not adapter.has_method("acquire_document") or not adapter.has_method("current_dispatcher") or not adapter.acquire_document(self):return {"ok":false,"reason":"transport_owned"}
	var previous:RefCounted=adapter.current_dispatcher()
	_commands=Dispatch.new();_host_actor=RefCounted.new()
	if not _commands.bind_actor(_host_actor,1) or not _register_operations() or not adapter.attach(_commands):
		_commands.close();_commands=null;_host_actor=null;adapter.release_document(self)
		return {"ok":false,"reason":"transport_busy"}
	_transport=weakref(adapter);_previous_dispatcher=weakref(previous) if previous!=null else null
	adapter.stopped.connect(_stopped);adapter.disconnected.connect(_disconnected)
	adapter.receipt.connect(_receipt)
	adapter.admitted.connect(_peer_admitted);_stream_actors={1:true}
	if not retain_builders:_known_actors={1:true};_next_actor=2
	writer_actor=1;writer_generation+=1
	return {"ok":true}
func host(parent:Node,port:int)->Dictionary:
	var context:RefCounted=_context()
	if _game_port==null and context!=null and context.world!=null and context.world.scene!=null and context.world.scene.get_meta("session_view",false):return {"ok":false,"reason":"Return to your saved world before hosting"}
	if mode!=Mode.IDLE or _authority==null or not _authority.quiesce():return {"ok":false,"reason":"local_work_pending"}
	if not _authority.configure_state_budget(_document_budget(_variants)):return {"ok":false,"reason":"aggregate_state_limit"}
	if _authority==null or not _authority.configure_changes(128*1024):return {"ok":false,"reason":"native_change_support_required"}
	if not _authority.complete_document() and not _authority.new_scene(1).ok:return {"ok":false,"reason":"complete_document_required"}
	var bound:=_bind_transport(true)
	if not bound.ok:_authority.configure_changes(0);return bound
	_transitioning=true
	_replica=Replica.new()
	var started:bool=_replica.configure(_adapter(),_authority,true,self) and (_adapter().start_domain(parent,true) if _game_port!=null else _adapter().start_server(parent,port))
	_transitioning=false
	if not started:leave();return {"ok":false,"reason":"server_start_refused"}
	mode=Mode.HOST;binding_changed.emit();changed.emit()
	if _placement._restored.get("sections",{}).has("site") and context!=null and context.world!=null and context.world.scene!=null:
		var site:Array=Wire.decode_value(_placement._restored.sections.site).value
		_grant_world_site(context.world.scene,site[0],site[1])
	return {"ok":true,"epoch":_adapter().epoch}
func join(parent:Node,port:int,token:String)->Dictionary:
	var context:RefCounted=_context()
	# A client projection must not enter the personal world's save stream.
	# Mutable worlds need the explicit world-session transition before admission.
	if _game_port==null and context!=null and context.world!=null and context.world.scene!=null:
		var terrain:Variant=context.world.scene.get("terrain")
		if terrain!=null and not terrain.backend.temporary and not terrain.backend.readonly_snapshot:
			if mode!=Mode.IDLE or _transitioning or not quiesce():return {"ok":false,"reason":"local_work_pending"}
			var loader:Node=parent.get_tree().root.get_node_or_null("WorldSession")
			if loader==null:return {"ok":false,"reason":"World scene loader unavailable"}
			var result:Dictionary=loader.open_session_view(context.world.scene,context.package_id,port,token)
			if result.get("ok",false):_transitioning=true;changed.emit()
			return result
	var bound:=_bind_transport()
	if not bound.ok:return bound
	_projection=Author.new()
	_transitioning=true
	_replica=Replica.new()
	_replica.updated.connect(_view_updated)
	var started:bool=_projection.prepare_detached(context) and _projection.configure_changes(128*1024) and _replica.configure(_adapter(),_projection,false,self) and (_adapter().start_domain(parent,false) if _game_port!=null else _adapter().start_client(parent,port,token))
	_transitioning=false
	if not started:
		leave();return {"ok":false,"reason":"client_start_refused"}
	mode=Mode.CLIENT;binding_changed.emit();changed.emit()
	return {"ok":true,"status":"connecting"}
func grant_builder(resume_actor:int=0)->Dictionary:
	var adapter:RefCounted=_adapter()
	if mode!=Mode.HOST or adapter==null:return {"ok":false,"reason":"host_required"}
	var actor:int=resume_actor if resume_actor>0 else _next_actor
	if actor<=1 or (resume_actor>0 and not _known_actors.has(actor)) or (resume_actor==0 and _known_actors.size()>MAX_PEERS):return {"ok":false,"reason":"builder_limit"}
	var token:String=adapter.grant(actor,resume_actor>0 and _stream_actors.has(actor))
	if token.is_empty():return {"ok":false,"reason":"admission_refused"}
	_known_actors[actor]=true
	if resume_actor==0:_next_actor+=1
	changed.emit();return {"ok":true,"actor":actor,"token":token}
## The physical session admits principals; this domain separately grants saved
## builder roles. Neither a peer number nor a player entity is a builder ID.
func bind_game_domain(owner:RefCounted,port:RefCounted,parent:Node,server:bool,role:int=0)->bool:
	if _game_port!=null or mode!=Mode.IDLE or owner==null or port==null or not port.is_domain_port():return false
	_game_port=port;_game_owner=weakref(owner);_game_readonly=not server and role<0
	var result:Dictionary=host(parent,1024) if server else join(parent,1024,"")
	if not result.ok:_game_port=null;_game_owner=null
	return result.ok
func end_game_domain(owner:RefCounted)->bool:
	if _game_owner==null or _game_owner.get_ref()!=owner:return false
	if not leave():return false
	_game_port=null;_game_owner=null;_game_readonly=false;return true
func game_bound()->bool:return _game_owner!=null and _game_owner.get_ref()!=null
func prepare_game_admission(owner:RefCounted,peer:int,role:int)->bool:
	if _game_owner==null or _game_owner.get_ref()!=owner or not quiesce() or not _intent.is_empty() or _replica==null or not _replica.peer_idle(peer):return false
	if mode==Mode.CLIENT:
		if not _game_port.reset_domain_admission(owner):return false
		_game_readonly=role<0
	return true
func admit_game_actor(owner:RefCounted,peer:int,resume_actor:int=0)->Dictionary:
	if _game_owner==null or _game_owner.get_ref()!=owner or mode!=Mode.HOST or _game_port==null:return {"ok":false,"reason":"Scoped game authority required"}
	if _game_port._peers.has(peer):
		var previous:int=_game_port._peers[peer].actor
		if not _game_port.reset_domain_admission(owner,peer):return {"ok":false,"reason":"Domain admission busy"}
		if not _known_actors.has(previous):_commands.retire_actor(previous);_stream_actors.erase(previous)
	if resume_actor<0:
		var reader:int=0x40000000+peer
		if not _game_port.admit_domain_actor(owner,peer,reader,_stream_actors.has(reader)):return {"ok":false,"reason":"View admission refused"}
		return {"ok":true,"actor":reader,"read_only":true}
	var actor:int=resume_actor if resume_actor>0 else _next_actor
	if actor<=1 or (resume_actor>0 and not _known_actors.has(actor)) or (resume_actor==0 and _known_actors.size()>MAX_PEERS):return {"ok":false,"reason":"builder_limit"}
	if not _game_port.admit_domain_actor(owner,peer,actor,_stream_actors.has(actor)):return {"ok":false,"reason":"domain_admission_refused"}
	_known_actors[actor]=true
	if resume_actor==0:_next_actor+=1
	changed.emit();return {"ok":true,"actor":actor,"read_only":false}
func _peer_admitted(_peer:int,actor:int,_last:int)->void:_stream_actors[actor]=true
func transfer_writer(actor:int)->Dictionary:
	if mode!=Mode.HOST or not _known_actors.has(actor):return {"ok":false,"reason":"host_grant_required"}
	if not quiesce():return {"ok":false,"reason":"session_busy"}
	if writer_actor!=actor:
		writer_actor=actor;writer_generation+=1;_authority.owner_actor=actor
		if _replica!=null:_replica.refresh()
		changed.emit()
	return {"ok":true,"writer":writer_actor,"generation":writer_generation}
func _disconnected(actor:int)->void:
	if _game_port!=null and not _known_actors.has(actor):
		_commands.retire_actor(actor);_stream_actors.erase(actor)
	if writer_actor==actor:
		writer_actor=1;writer_generation+=1;_authority.owner_actor=1
		# The adapter emits peer_left after disconnected. Refresh surviving peers
		# once that receiver's transfer row has been retired.
		if _replica!=null and not _transitioning:_replica.refresh.call_deferred()
		changed.emit()
func _stopped(_reason:String)->void:
	if not _intent.is_empty():_intent.reconnect=true
	mode=Mode.IDLE;writer_actor=1;writer_generation+=1
	_placement.cancel_pending("Transport stopped before publication")
	if _authority!=null:_authority.owner_actor=1
	if _authority!=null:_authority.configure_changes(0)
	if _transitioning:return
	binding_changed.emit();changed.emit()
func leave()->bool:
	if not quiesce():return false
	_transitioning=true
	var adapter:RefCounted=_adapter()
	if adapter!=null:
		if not adapter.stop():_transitioning=false;return false
		if _replica!=null:_replica.close()
		adapter.stopped.disconnect(_stopped);adapter.disconnected.disconnect(_disconnected)
		adapter.receipt.disconnect(_receipt)
		adapter.admitted.disconnect(_peer_admitted)
		if adapter.polled.is_connected(_placement_tick):adapter.polled.disconnect(_placement_tick)
		var previous:RefCounted=_previous_dispatcher.get_ref() if _previous_dispatcher!=null else null
		if previous!=null:adapter.attach(previous)
		adapter.release_document(self)
	_transport=null;_previous_dispatcher=null
	_replica=null;_projection_key="";_projection_source.clear();_admitted_source.clear()
	if _commands!=null:_commands.close()
	_commands=null;_host_actor=null
	_operations.clear();_host_request=0
	if _projection!=null:_projection.deactivate()
	_projection=null;mode=Mode.IDLE;writer_actor=1
	_received_variants.clear();_catalog.replace(_variants,"terraforest.runtime")
	if _authority!=null:_authority.owner_actor=1;_authority.configure_changes(0)
	if _authority!=null:_authority.configure_state_budget(Author.MAX_BYTES)
	_remote_placement.clear()
	_materials_view=null
	_transitioning=false
	binding_changed.emit();changed.emit();return true

func source_record(identity:String,candidates:Array[Resource]=[])->Dictionary:
	var context:RefCounted=_context()
	if context==null or context.cancelled or _authority==null:return {"ok":false,"reason":"session_unavailable"}
	var prepared:Dictionary
	if identity=="blank":
		var blank:Resource=ClassDB.instantiate("NativeBlockPrefab")
		prepared=_authority.sources.prepare_asset(blank,{"id":"blank","kind":"blank"})
	else:
		var variant:Resource=_find_variant(identity.trim_prefix("variant."),candidates) if identity.begins_with("variant.") else null
		prepared=_authority.sources.prepare_asset(variant,{"id":identity,"kind":"prefab","package":"terraforest.runtime"}) if variant!=null else _authority.sources.prepare(identity)
	if not prepared.ok:return prepared
	var definitions:Dictionary=Definitions.models(context)
	var bounds:Dictionary={};var meshes:Dictionary={};var requires:Dictionary={}
	var source:Dictionary=prepared.source.duplicate(true)
	var package:String=source.package
	var manifest:Dictionary=context.world.packages.manifest(package) if context.world!=null else {}
	if manifest.is_empty():return {"ok":false,"reason":"source_package_unavailable"}
	requires[package]=manifest.version
	for attachment:Dictionary in prepared.asset.get_model_attachments():
		var id:String=attachment.model
		if meshes.has(id):continue
		if meshes.size()>=MAX_MODELS or not definitions.has(id):return {"ok":false,"reason":"model_limit_or_missing"}
		var definition:Dictionary=definitions[id]
		var mesh:Mesh=definition.get("mesh")
		var fingerprint:=_mesh_signature(mesh)
		if fingerprint.is_empty():return {"ok":false,"reason":"model_content_unavailable"}
		bounds[id]=definition.bounds;meshes[id]=fingerprint;requires[definition.package]=definition.version
	if requires.size()>MAX_PACKAGES:return {"ok":false,"reason":"package_limit"}
	source.model_bounds=bounds
	var native:RefCounted=ClassDB.instantiate("NativeAuthoringDocument")
	var opened:Dictionary=native.open_source(prepared.asset,source)
	if not opened.ok:return opened
	return {"ok":true,"id":identity,"fingerprint":native.source_identity().revision,"models":meshes,"requires":requires}
func matches_source(record:Dictionary)->bool:
	if not record.get("id") is String:return false
	var local:=source_record(record.id)
	return local.get("ok",false) and local==record
## Descriptor work is cached per content generation/source/model set. Ordinary
## edits transfer a native journal, not a freshly serialized full document.
func projection_descriptor(document:RefCounted)->Dictionary:
	if document==null or not document.complete_document():return {}
	var identity:Dictionary=document.source_identity()
	var keys:Array=document.model_buffers().keys();keys.sort()
	if keys.size()>MAX_MODELS:return {}
	var key:String=str(content_generation)+"|"+str(identity.get("revision",""))+"|"+str(keys)
	if key!=_projection_key:
		var record:=source_record(identity.get("asset",""))
		if not record.get("ok",false) or record.fingerprint!=identity.get("revision",""):return {}
		var context:RefCounted=_context()
		var definitions:Dictionary=Definitions.models(context)
		for id:String in keys:
			if not definitions.has(id):return {}
			var definition:Dictionary=definitions[id]
			var fingerprint:=_mesh_signature(definition.get("mesh"))
			if fingerprint.is_empty():return {}
			record.models[id]=fingerprint;record.requires[definition.package]=definition.version
		if record.requires.size()>MAX_PACKAGES:return {}
		if Wire.encode_value(record).is_empty():return {}
		_projection_key=key;_projection_source=record;_retained_content=record.duplicate(true)
		references=PackedStringArray(record.requires.keys())
	return {"source":_projection_source,"writer":writer_actor,"writer_generation":writer_generation,"content_generation":content_generation}
func admit_projection(metadata:Dictionary,candidates:Array[Resource]=[])->bool:
	if mode!=Mode.CLIENT or not metadata.get("source") is Dictionary:return false
	for key:String in ["writer","writer_generation","content_generation"]:
		if not metadata.get(key) is int or metadata[key]<0:return false
	if metadata.writer<1 or metadata.writer>MAX_PEERS+1:return false
	var record:Dictionary=metadata.source
	if record==_admitted_source:return true
	if not record.get("id") is String or not record.get("models") is Dictionary or not record.get("requires") is Dictionary or record.models.size()>MAX_MODELS or record.requires.size()>MAX_PACKAGES:return false
	var original:=source_record(record.id,candidates)
	if not original.get("ok",false) or original.get("fingerprint")!=record.get("fingerprint"):return false
	var context:RefCounted=_context()
	for package:Variant in record.requires:
		if not package is String or not record.requires[package] is String or context.world.packages.manifest(package).get("version")!=record.requires[package]:return false
	for package:String in original.requires:
		if record.requires.get(package)!=original.requires[package]:return false
	var definitions:Dictionary=Definitions.models(context)
	for id:Variant in record.models:
		if not id is String or not record.models[id] is String or not definitions.has(id) or _mesh_signature(definitions[id].get("mesh"))!=record.models[id]:return false
	_admitted_source=record.duplicate(true);return true
func accept_projection(metadata:Dictionary)->void:
	writer_actor=metadata.writer;writer_generation=metadata.writer_generation
	_remote_content_generation=metadata.content_generation
## The actual domain signatures identify admitted mutations. Argument types,
## defaults and operation names come from reflection; no parallel RPC schema or
## hand-maintained method registry is required.
func _register_operations()->bool:
	_operations.clear()
	for definition:Dictionary in get_script().get_script_method_list():
		var args:Array=definition.args
		if definition.name.begins_with("_") or args.size()<2 or definition.return.type!=TYPE_DICTIONARY:continue
		if args[0].name!="actor" or args[0].type!=TYPE_INT or args[-1].name!="admission" or args[-1].type!=TYPE_ARRAY:continue
		var handler:=Callable(self,definition.name)
		if not _commands.register(handler,revision,&"example.shared_building"):return false
		_operations[Dispatch.operation_for(handler,&"example.shared_building")]=true
	return not _operations.is_empty()
func _admitted(actor:int,admission:Array)->bool:
	var adapter:RefCounted=_adapter()
	if adapter==null or admission.size()!=3:return false
	for value:Variant in admission:
		if not value is int:return false
	return admission[0]==adapter.epoch and admission[2]==content_generation and can_write(actor,admission[1]) and _authority.quiesce()
func _available()->bool:return not projection_descriptor(_authority).is_empty()
func _refused()->Dictionary:return {"ok":false,"reason":"writer_epoch_or_content_unavailable"}
func open_source(actor:int,record:Dictionary,discard_dirty:bool,admission:Array)->Dictionary:
	if not _admitted(actor,admission) or not matches_source(record):return _refused()
	return _result(_authority.open_source(actor,record.id,discard_dirty))
func new_scene(actor:int,discard_dirty:bool,admission:Array)->Dictionary:
	if not _admitted(actor,admission):return _refused()
	return _result(_authority.new_scene(actor,discard_dirty))
func edit(actor:int,position:Vector3,word:int,admission:Array)->Dictionary:
	if not _admitted(actor,admission) or not _available():return _refused()
	return _result(_authority.edit(actor,position,word))
func apply_compound(actor:int,cells:PackedInt32Array,models:Array,dependencies:Dictionary,admission:Array)->Dictionary:
	if not _admitted(actor,admission) or not _available():return _refused()
	var definitions:Dictionary=Definitions.models(_context())
	for edit_value:Variant in models:
		if not edit_value is Dictionary:return {"ok":false,"reason":"invalid_model_edit"}
		var value:Variant=edit_value.get("value")
		if value==null:continue
		if not value is Dictionary or not value.get("model") is String:return {"ok":false,"reason":"invalid_model_value"}
		var id:String=value.model
		if not definitions.has(id) or dependencies.get(id)!=_mesh_signature(definitions[id].get("mesh")):return {"ok":false,"reason":"model_content_mismatch"}
	return _result(_authority.apply_compound(actor,cells,models))
func transform_parts(actor:int,cells:AABB,models:PackedInt32Array,offset:Vector3i,turns:int,duplicate:bool,erase:bool,admission:Array)->Dictionary:
	if not _admitted(actor,admission) or not _available():return _refused()
	var selected:Dictionary=_authority.select_parts(actor,cells,models)
	if not selected.ok:return selected
	return _result(_authority.transform_parts(actor,offset,turns,duplicate,erase))
func undo(actor:int,admission:Array)->Dictionary:
	if not _admitted(actor,admission) or not _available():return _refused()
	return _result(_authority.undo(actor))
func redo(actor:int,admission:Array)->Dictionary:
	if not _admitted(actor,admission) or not _available():return _refused()
	return _result(_authority.redo(actor))
func keep_draft(actor:int,admission:Array)->Dictionary:
	if not _admitted(actor,admission):return _refused()
	var result:Dictionary=_authority.keep_draft(actor)
	if result.ok:
		result["changed"]=false
		if _replica!=null:_replica.refresh()
	return _result(result)
func discard_changes(actor:int,admission:Array)->Dictionary:
	if not _admitted(actor,admission):return _refused()
	var previous:int=_authority.revision()
	var result:Dictionary=_authority.discard_changes(actor)
	if result.ok:result["changed"]=_authority.revision()!=previous
	return _result(result)
func create_workspace()->Control:
	var document:RefCounted=_projection if mode==Mode.CLIENT else _authority
	if mode==Mode.IDLE and document!=null and not document.complete_document() and not document.dirty():document.new_scene(document.owner_actor)
	return Author.Workspace.new(document,workspace_request,self) if document!=null else null
## One optional UI relay reuses the full existing workspace. Queries/camera stay
## direct; actual mutation callables supply names/types to the private dispatcher.
func workspace_request(handler:Callable,arguments:Array)->Variant:
	var document:RefCounted=_projection if mode==Mode.CLIENT else _authority
	if document==null or handler.get_object()!=document:return {"ok":false,"reason":"Workspace is unavailable"}
	if mode==Mode.IDLE:
		var local:Array=[document.owner_actor];local.append_array(arguments);return handler.callv(local)
	var method:StringName=handler.get_method()
	if method==document.select_parts.get_method():
		return document.select_view(arguments[0],arguments[1]) if arguments.size()==2 else {"ok":false,"reason":"Open a source first"}
	var values:Array=arguments.duplicate()
	if method==document.open_source.get_method() and values.size()==2:
		var record:=source_record(values[0])
		if not record.get("ok",false):return record
		values[0]=record
	elif method==document.open_asset.get_method() and values.size()==3:
		var found:Dictionary={}
		for entry:Dictionary in document.sources.sources():
			if entry.asset==values[0]:found=source_record(entry.id);break
		if not found.get("ok",false):return {"ok":false,"reason":"Choose an installed session prefab"}
		method=open_source.get_method();values=[found,values[2]]
	elif method==document.transform_parts.get_method():
		var selected:Dictionary=document.selected_parts();values=[selected.cells,selected.models]+values
	elif method==document.apply_compound.get_method() and values.size()==2:
		var definitions:Dictionary=Definitions.models(_context());var dependencies:Dictionary={}
		for edit_value:Variant in values[1]:
			if not edit_value is Dictionary or not edit_value.get("value") is Dictionary:continue
			var id:Variant=edit_value.value.get("model")
			if id is String and definitions.has(id):dependencies[id]=_mesh_signature(definitions[id].get("mesh"))
		values.append(dependencies)
	elif method==document.place_variant.get_method() and values.size()==1:
		if local_actor()!=writer_actor:return {"ok":false,"reason":"Only the granted writer can place this variant"}
		var inspected:Dictionary=Definitions.inspect(values[0],Definitions.models(_context()))
		if not inspected.get("ok",false):return inspected
		var current:Resource=resolve_variant(inspected.id,inspected.fingerprint)
		return document.sources.place(current) if current!=null else {"ok":false,"reason":"Variant changed; select the current definition"}
	elif method in [document.begin_export.get_method(),document.cancel_export.get_method(),document.poll_export.get_method(),document.offer_export.get_method()]:
		if mode!=Mode.HOST or writer_actor!=1:return {"ok":false,"reason":"Export from the host or local workshop"}
		var local:Array=[1];local.append_array(arguments);return handler.callv(local)
	var operation:=Callable(self,method)
	if not operation.is_valid():return {"ok":false,"reason":"Use the local workshop for this action"}
	return request(operation,values)
func request(handler:Callable,arguments:Array)->Dictionary:
	var adapter:RefCounted=_adapter()
	var operation:=Dispatch.operation_for(handler,&"example.shared_building")
	if adapter==null or handler.get_object()!=self or not _operations.has(operation) or not _intent.is_empty():return {"ok":false,"reason":"session_or_request_unavailable"}
	var document:RefCounted=_projection if mode==Mode.CLIENT else _authority
	if document==null or (mode==Mode.CLIENT and (_replica==null or not _replica.ready)):return {"ok":false,"reason":"view_unavailable"}
	var captured_epoch:int=adapter.epoch
	var values:Array=arguments.duplicate();values.append([captured_epoch,writer_generation,_remote_content_generation if mode==Mode.CLIENT else content_generation])
	var number:int=adapter.last_request+1 if mode==Mode.CLIENT else _host_request+1
	var command:=Command.new(number,operation,values,(_replica.revision if mode==Mode.CLIENT else _revision))
	if not command.snapshot().ok:return {"ok":false,"reason":"invalid_or_oversized_intent"}
	if mode==Mode.HOST:
		var result:Dictionary=_commands.execute(_host_actor,command)
		if result.ok:_host_request=number
		return result
	if mode!=Mode.CLIENT or not adapter.submit(command,captured_epoch):return {"ok":false,"reason":"transport_refused"}
	_intent={"command":command,"epoch":captured_epoch,"actor":adapter.actor,"operation":operation,"response":{},"reconnect":false,"token":arguments[-1] if handler==place else ""}
	return {"ok":true,"pending":true,"operation":operation,"changed":false,"revision":document.revision()}
func _receipt(number:int,result:Dictionary)->void:
	if _intent.is_empty() or _intent.command.request_id!=number:return
	if _adapter()==null or _adapter().epoch!=_intent.epoch:return
	_intent.response=result.duplicate(true);_finish_intent()
func _view_updated(_revision:int)->void:
	_finish_intent();changed.emit()
func _finish_intent()->void:
	if _intent.is_empty():return
	var adapter:RefCounted=_adapter()
	if mode!=Mode.CLIENT or adapter==null or _replica==null or not _replica.ready:return
	if adapter.epoch!=_intent.epoch or adapter.actor!=_intent.actor:
		var recovered:Dictionary={}
		if not _intent.token.is_empty():
			for record:Dictionary in _remote_placement.get("outcomes",{}).values():
				if record.actor==_intent.actor and record.intent==_intent.token:recovered=record;break
		_intent.response={"ok":true,"changed":false,"revision":_replica.revision,"ticket":recovered.ticket,"status":recovered.status,"recovered":true} if not recovered.is_empty() else {"ok":false,"reason":"authority_changed_review_current_view","recovered":false}
	elif _intent.get("reconnect",false) and _intent.response.is_empty():
		# Retry only the exact captured command in its original authority epoch.
		# The dispatcher owns duplicate receipts; a new epoch is never replayed.
		if adapter.submit(_intent.command,_intent.epoch):_intent.reconnect=false
		return
	if _intent.response.is_empty():return
	var response:Dictionary=_intent.response
	if response.ok and (_replica==null or not _replica.ready or _replica.revision<response.revision):return
	var operation:StringName=_intent.operation
	_intent.clear();completed.emit(operation,response)
	if _placement_request and operation==Dispatch.operation_for(place,&"example.shared_building"):
		_placement_request=false
		var result:=response.duplicate(true)
		if result.get("ok",false):
			var terminal:Dictionary=_remote_placement.get("outcomes",{}).get(result.get("ticket",""),{})
			if not terminal.is_empty():result["status"]=terminal.status
		placement_started.emit(result)

func _find_variant(identity:String,candidates:Array[Resource]=[])->Resource:
	for assets:Array in [candidates,_received_variants if mode==Mode.CLIENT else _variants]:
		for asset:Resource in assets:
			if asset.get_meta("tf_variant_id","")==identity:return asset
	return null
func resolve_variant(identity:String,fingerprint:String)->Resource:
	var asset:=_find_variant(identity)
	if asset==null:return null
	var inspected:Dictionary=Definitions.inspect(asset,Definitions.models(_context()))
	return asset if inspected.get("ok",false) and inspected.fingerprint==fingerprint else null
func _variant_bytes(asset:Resource)->PackedByteArray:
	var identity:String=str(asset.get_meta("tf_variant_id",""))
	if _variant_payloads.has(identity):
		var retained:RefCounted=ClassDB.instantiate("NativeAuthoringDocument")
		if not retained.restore_state(_variant_payloads[identity]):return PackedByteArray()
		var candidate:RefCounted=ClassDB.instantiate("NativeAuthoringDocument")
		return _variant_payloads[identity] if candidate.open_source(asset,retained.source_identity()).ok and candidate.capture_state()==_variant_payloads[identity] else PackedByteArray()
	var available:Dictionary=Definitions.models(_context())
	var inspected:Dictionary=Definitions.inspect(asset,available)
	if not inspected.get("ok",false):return PackedByteArray()
	var bounds:Dictionary={}
	for item:Dictionary in asset.get_model_attachments():bounds[item.model]=available[item.model].bounds
	var native:RefCounted=ClassDB.instantiate("NativeAuthoringDocument")
	return native.capture_state() if native.open_source(asset,{"model_bounds":bounds}).ok else PackedByteArray()
func capture_projection(document:RefCounted,variants:Array[Resource])->PackedByteArray:
	if document==null or variants.size()>16:return PackedByteArray()
	var placement:PackedByteArray=_placement.capture_snapshot()
	if placement.is_empty():return PackedByteArray()
	var sections:Dictionary={"terrain":PackedByteArray(),"document":document.capture_state(),"session":Wire.encode_value([1,_revision,builders(),_retained_content]),"placement":placement}
	var total:int=sections.document.size()+placement.size()+256
	for i:int in variants.size():
		var bytes:=_variant_bytes(variants[i])
		if bytes.is_empty():return PackedByteArray()
		total+=bytes.size()+32
		if total>1024*1024:return PackedByteArray()
		sections["variant_"+str(i)]=bytes
	var packet:PackedByteArray=ClassDB.instantiate("NativeWorldArchive").encode(sections)
	return packet if packet.size()<=1024*1024 else PackedByteArray()
func prepare_projection(bytes:PackedByteArray)->Dictionary:
	if bytes.size()>1024*1024:return {}
	var decoded:Dictionary=ClassDB.instantiate("NativeWorldArchive").decode(bytes)
	if not decoded.get("ok",false):return {}
	var sections:Dictionary=decoded.sections
	if sections.size()<4 or sections.size()>20 or not sections.has("document") or not sections.has("session") or not sections.has("placement") or not sections.terrain.is_empty():return {}
	var decoded_session:Dictionary=Wire.decode_value(sections.session)
	if not decoded_session.get("ok",false) or not decoded_session.value is Array or decoded_session.value.size()!=4:return {}
	var info:Array=decoded_session.value
	if info[0]!=1 or not info[1] is int or info[1]<0 or not info[2] is PackedInt32Array or info[2].is_empty() or info[2].size()>3 or info[2][0]!=1:return {}
	if not info[3] is Dictionary or (not info[3].is_empty() and (not info[3].get("requires") is Dictionary or info[3].requires.size()>MAX_PACKAGES)):return {}
	for i:int in info[2].size():
		if info[2][i]<1 or info[2][i]>3 or (i>0 and info[2][i]<=info[2][i-1]):return {}
	var placement:Dictionary=_placement.prepare_snapshot(sections.placement)
	if placement.is_empty():return {}
	var variants:Array[Resource]=[];var identities:Dictionary={}
	var payloads:Dictionary={}
	for i:int in sections.size()-4:
		var key:="variant_"+str(i)
		if not sections.has(key):return {}
		var native:RefCounted=ClassDB.instantiate("NativeAuthoringDocument")
		if not native.restore_state(sections[key]):return {}
		var inspected:Dictionary=Definitions.identity(native.capture_asset())
		if not inspected.get("ok",false) or identities.has(inspected.id):return {}
		identities[inspected.id]=true;variants.append(native.capture_asset());payloads[inspected.id]=sections[key]
	return {"document":sections.document,"variants":variants,"payloads":payloads,"content":info[3],"revision":info[1],"builders":info[2],"placement":placement,"placement_bytes":sections.placement}
func accept_variants(variants:Array[Resource],notify:bool=true)->void:
	# Keep UI/catalog references stable across snapshots when the complete native
	# definition is unchanged. IDs alone cannot authorize different content.
	var available:Dictionary=Definitions.models(_context())
	for i:int in variants.size():
		var incoming:Dictionary=Definitions.inspect(variants[i],available)
		var previous:Resource=_find_variant(incoming.get("id",""))
		if previous!=null:
			var existing:Dictionary=Definitions.inspect(previous,available)
			if existing.get("ok",false) and incoming.get("ok",false) and existing.fingerprint==incoming.fingerprint:variants[i]=previous
	_received_variants=variants;_catalog.replace(variants,"terraforest.runtime",notify)
	if notify and _projection!=null:_projection.catalog_changed.emit()
func accept_placement(candidate:Dictionary,notify:bool=true)->void:
	var previous:Dictionary=_remote_placement.get("outcomes",{})
	_remote_placement=candidate
	_collision_cached=false
	for ticket:String in candidate.outcomes:
		var record:Dictionary=candidate.outcomes[ticket]
		if record.status in ["placed","refused"] and previous.get(ticket,{}).get("status")!=record.status:
			_placement_events.append(record.duplicate(true))
	if notify:notify_projection()
func notify_projection()->void:
	_catalog.changed.emit()
	if _projection!=null:_projection.catalog_changed.emit()
	var events:=_placement_events;_placement_events=[]
	for event:Dictionary in events:placement_finished.emit(event.ticket,event)
func prepare_site_projection(candidate:Dictionary,view_revision:int)->Dictionary:
	var sections:Dictionary=candidate.sections
	if not sections.has("site"):return {"transaction":null}
	var context:RefCounted=_context()
	if context==null or context.world==null:return {}
	if context.world.scene==null:return {"transaction":null}
	var structures:Object=context.world.component("structures")
	if structures==null:return {}
	var blocks:Node3D=structures.blocks
	var metadata:Dictionary=Wire.decode_value(sections.site)
	var model_keys:Array=metadata.value[2]
	var models:Dictionary={};var collections:Dictionary={};var states:Dictionary={}
	for i:int in model_keys.size():
		var key:String=model_keys[i]
		var collection:Node3D=structures.model(key)
		if collection==null:return {}
		collections[key]=collection;models[key]=sections["model_"+str(i)];states[key]=collection.placement_patch_state()
	var inventory:RefCounted=_inventory_owner()
	if inventory==null or not inventory.validate_snapshot(sections.inventory):return {}
	var materials:RefCounted=inventory.snapshot_view(sections.inventory,view_revision)
	if materials==null:return {}
	var transaction:RefCounted=ClassDB.instantiate("NativeStructurePatchTransaction")
	var state:Dictionary=blocks.cell_patch_state()
	if not transaction.begin(blocks,sections.cells,state.revision,state.epoch,collections,models,states).ok:return {}
	return {"transaction":transaction,"materials":materials}
func accept_materials(materials:RefCounted)->void:_materials_view=materials
func materials_view()->RefCounted:return _materials_view if mode==Mode.CLIENT else (_placement._inventory if _placement.configured() else null)
func owns_placement(asset:Resource)->bool:
	return mode!=Mode.IDLE and asset!=null and _find_variant(str(asset.get_meta("tf_variant_id","")))!=null
func request_placement(asset:Resource,at:Vector3i,turns:int)->Dictionary:
	if not owns_placement(asset):return {"ok":false,"reason":"Shared variant unavailable"}
	var inspected:Dictionary=Definitions.inspect(asset,Definitions.models(_context()))
	if not inspected.get("ok",false):return inspected
	var result:=request(place,[inspected.id,inspected.fingerprint,at,turns,Crypto.new().generate_random_bytes(16).hex_encode()])
	if result.get("pending",false):_placement_request=true
	else:placement_started.emit(result)
	return result
func grant_site()->Dictionary:
	var context:RefCounted=_context()
	var scene:Node=context.world.scene if context!=null and context.world!=null else null
	if mode!=Mode.HOST or scene==null:return {"ok":false,"reason":"Host world required"}
	var selection:Dictionary=scene.construction_selection()
	if not selection.get("ok",false):return selection
	return _grant_world_site(scene,selection.origin,selection.size)
func _grant_world_site(scene:Node,origin:Vector3i,size:Vector3i)->Dictionary:
	var all_models:Dictionary=scene.structures.all_model_collections();var selected:Dictionary={}
	for key:String in all_models:
		var collection:Node3D=all_models[key];var state:Dictionary=collection.placement_patch_state()
		var packet:PackedByteArray=collection.capture_placement_patch(origin,size,state.revision,state.owner)
		var members:Dictionary=collection.placement_patch_members(packet)
		if not members.get("ok",false):return {"ok":false,"reason":"Wait for model regions in this selection"}
		if not members.ids.is_empty():selected[key]=collection
	for asset:Resource in _variants:
		for attachment:Dictionary in asset.get_model_attachments():
			if not all_models.has(attachment.model):return {"ok":false,"reason":"Variant model unavailable"}
			selected[attachment.model]=all_models[attachment.model]
	return configure_site(scene.structures.blocks,selected,_inventory_owner(),origin,size,scene.construction_recipes(),scene.construction_protections,scene.construction_site_ready)
func _inventory_owner()->RefCounted:
	var context:RefCounted=_context()
	if context==null or context.world==null:return null
	var owner:Object=context.world.state_owner("player_loadout")
	if owner!=null:return owner
	# Published standalone M05 fixture/API compatibility; production resolves the
	# canonical capture owner above and does not construct a presentation facade.
	var hud:Object=context.world.component("player_hud")
	return hud.inventory if hud!=null else null
func _materials_changed()->void:
	if mode==Mode.HOST and _placement.configured() and not _placement._committing:_placement_changed()
func _publication_admitted(asset:Resource)->bool:
	if _variants.size()>=16:return false
	var candidate:Array[Resource]=_variants.duplicate();candidate.append(asset)
	var budget:=_document_budget(candidate)
	return budget>=256 and _authority.capture_state().size()<=budget and not capture_projection(_authority,candidate).is_empty()
func _document_budget(variants:Array[Resource])->int:
	var reserved:=1024
	for asset:Resource in variants:
		var bytes:=_variant_bytes(asset)
		if bytes.is_empty():return 0
		reserved+=bytes.size()+32
	return Author.MAX_BYTES-reserved-_site_reservation
func save_variant(actor:int,title:String,admission:Array)->Dictionary:
	if not _admitted(actor,admission) or not _available():return _refused()
	var published:Dictionary=_authority.sources.publish(_authority.capture_asset(),title,_authority.source_identity(),_publication_admitted)
	if not published.get("ok",false):return published
	var inspected:Dictionary=Definitions.inspect(published.asset,Definitions.models(_context()))
	# The original verified library write precedes this session publication. Its
	# admission callback already checked exactly this immutable native definition.
	_variants.append(published.asset);_revision+=1
	_variant_payloads[inspected.id]=_variant_bytes(published.asset)
	_authority.configure_state_budget(_document_budget(_variants))
	_authority.keep_draft(actor);_catalog.replace(_variants,"terraforest.runtime")
	_authority.catalog_changed.emit();_projection_key=""
	if _replica!=null:_replica.refresh()
	changed.emit()
	return {"ok":true,"changed":true,"revision":_revision,"id":inspected.id,"fingerprint":inspected.fingerprint}

func configure_site(blocks:Node3D,models:Dictionary,inventory:RefCounted,origin:Vector3i,size:Vector3i,recipes:Dictionary,protections:Callable,readiness:Callable)->Dictionary:
	if mode!=Mode.HOST or not quiesce():return {"ok":false,"reason":"host_quiescent_required"}
	# Reserve site bytes and the entire terminal-outcome allowance before any
	# authority job is admitted. Local workshop limits remain unchanged.
	if size.x<1 or size.y<1 or size.z<1 or size.x>64 or size.y>64 or size.z>64:return {"ok":false,"reason":"site_bounds"}
	var reservation:=128*1024+64*1024+2*size.x*size.y*size.z
	var budget:=_document_budget(_variants)+_site_reservation-reservation
	if not _authority.configure_state_budget(budget):return {"ok":false,"reason":"aggregate_state_limit"}
	var result:Dictionary=_placement.configure(blocks,models,inventory,origin,size,recipes,protections,readiness)
	if not result.ok:_authority.configure_state_budget(_document_budget(_variants))
	else:_site_reservation=reservation
	return result
func place(actor:int,definition:String,fingerprint:String,at:Vector3i,turns:int,intent:String,admission:Array)->Dictionary:
	if not _admitted(actor,admission):return _refused()
	var asset:=resolve_variant(definition,fingerprint)
	if asset==null:return {"ok":false,"reason":"definition_unavailable"}
	var result:Dictionary=_placement.begin(actor,intent,asset,fingerprint,at,turns,content_generation)
	if result.get("ok",false):
		result["changed"]=not result.get("duplicate",false);result["revision"]=_revision
		var adapter:RefCounted=_adapter()
		if _placement.busy() and not adapter.polled.is_connected(_placement_tick):adapter.polled.connect(_placement_tick)
		if _placement.busy():_placement._pending["writer_generation"]=writer_generation
	return result
func placement_outcome(actor:int,ticket:String,admission:Array)->Dictionary:
	if not _admitted(actor,admission):return _refused()
	var record:Dictionary=_placement.outcome(actor,ticket)
	return {"ok":true,"revision":_revision,"changed":false,"outcome":record} if not record.is_empty() else {"ok":false,"reason":"outcome_unavailable"}
func _placement_tick()->void:
	if _placement.busy() and _placement._pending.get("writer_generation",writer_generation)!=writer_generation:_placement.cancel_pending("Writer grant changed before publication")
	else:_placement.advance(content_generation)
	if not _placement.busy():
		var adapter:RefCounted=_adapter()
		if adapter!=null and adapter.polled.is_connected(_placement_tick):adapter.polled.disconnect(_placement_tick)
func _placement_changed()->void:
	_collision_cached=false
	_revision+=1
	if mode==Mode.HOST and _replica!=null and not _transitioning:_replica.refresh()
	changed.emit()
	collision_view_changed.emit()
## The actual committed native site/model packets define this view. The
## receiver fingerprints those exact admitted packets after its atomic install;
## process-local collider/owner counters cannot stand in for shared geometry.
func collision_view()->Dictionary:
	if _collision_cached:return _collision_stamp.duplicate()
	_collision_cached=true;_collision_stamp={}
	var sections:Dictionary={}
	if mode==Mode.CLIENT:sections=_remote_placement.get("sections",{})
	elif mode==Mode.HOST:
		var prepared:Dictionary=_placement.prepare_snapshot(_placement.capture_snapshot())
		sections=prepared.get("sections",{})
	if not sections.has("site"):return {}
	var geometry:Dictionary={}
	for key:String in sections:
		if key in ["site","cells"] or key.begins_with("model_"):geometry[key]=sections[key]
	_collision_stamp={"digest":preload("res://addons/world_runtime/world_services.gd").fingerprint(geometry)}
	return _collision_stamp.duplicate()
func _placement_finished(ticket:String,result:Dictionary)->void:placement_finished.emit(ticket,result)
func capture_state()->PackedByteArray:
	return PackedByteArray() if _closed or _placement._committing else capture_projection(_authority,_variants)
func validate_state(bytes:PackedByteArray,schema:int)->bool:
	if _closed or schema!=1:return false
	var candidate:=prepare_projection(bytes)
	return not candidate.is_empty() and _authority.validate_state(candidate.document,2)
func restore_state(bytes:PackedByteArray,schema:int)->bool:
	if mode!=Mode.IDLE or not quiesce() or _placement.configured() or not validate_state(bytes,schema):return false
	var candidate:=prepare_projection(bytes)
	if not _authority.restore_state(candidate.document,2) or not _placement.restore_snapshot(candidate.placement_bytes):return false
	_variants=candidate.variants;_variant_payloads=candidate.payloads;_retained_content=candidate.content;_revision=candidate.revision
	references=PackedStringArray(_retained_content.get("requires",{}).keys())
	var sections:Dictionary=candidate.placement.sections
	if sections.has("site"):
		var size:Vector3i=Wire.decode_value(sections.site).value[1]
		_site_reservation=128*1024+64*1024+2*size.x*size.y*size.z
	_known_actors.clear()
	for actor:int in candidate.builders:_known_actors[actor]=true
	_next_actor=candidate.builders[-1]+1
	_catalog.replace(_variants,"terraforest.runtime");changed.emit();return true

static func _mesh_signature(mesh:Mesh)->String:
	if mesh==null or mesh.get_script()!=null or mesh.get_surface_count()>32:return ""
	var hash:=HashingContext.new();hash.start(HashingContext.HASH_SHA256)
	hash.update(mesh.get_class().to_utf8_buffer())
	for surface:int in mesh.get_surface_count():
		# Native bulk arrays: no vertex/instance generation in the bridge.
		hash.update(var_to_bytes(mesh.surface_get_arrays(surface)))
		if mesh is PrimitiveMesh:hash.update(var_to_bytes(Mesh.PRIMITIVE_TRIANGLES))
		elif mesh.has_method("surface_get_primitive_type"):hash.update(var_to_bytes(mesh.call("surface_get_primitive_type",surface)))
		else:return ""
		var material:Material=mesh.surface_get_material(surface)
		if material!=null and not material.resource_path.is_empty():
			var path:String=material.resource_path.get_slice("::",0)
			if FileAccess.file_exists(path):hash.update(FileAccess.get_sha256(path).to_utf8_buffer())
	var path:String=mesh.resource_path.get_slice("::",0)
	if not path.is_empty() and FileAccess.file_exists(path):hash.update(FileAccess.get_sha256(path).to_utf8_buffer())
	return hash.finish().hex_encode()
