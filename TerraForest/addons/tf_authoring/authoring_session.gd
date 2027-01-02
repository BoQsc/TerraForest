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
	# Only the installed local workshop owns these actions. Shared documents
	# use prepare_detached and retain their authority adapter and budgets.
	sources.include_carried=ClassDB.class_has_method("NativeAuthoringDocument",&"layout_on_floor")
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
	cancel_layout()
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
func select_objects_in_box(actor:int,box:AABB)->Dictionary:
	if not _admitted(actor) or _whole==null or not sources.include_carried:return {"ok":false,"reason":"Local draft required"}
	var indices:PackedInt32Array=ClassDB.class_call_static("NativeAuthoringDocument",&"models_in_box",_whole.capture_asset(),box)
	return select_view(AABB(),indices)
func repeat_objects(actor:int,count:Vector2i,spacing:Vector2,expected:int)->Dictionary:
	if not _admitted(actor) or _whole==null or not sources.include_carried:return {"ok":false,"reason":"Local draft required"}
	if expected!=_revision:return {"ok":false,"reason":"Draft changed. Select the objects again."}
	if not sources.dependencies_available(_whole.capture_asset()):return {"ok":false,"reason":"missing_dependency"}
	_busy=true
	return _whole_finished(ClassDB.class_call_static("NativeAuthoringDocument",&"repeat_models",_whole,count,spacing,_whole.revision()))

const FLOOR_MODEL:="architecture/metal_beam/v1"
const SurfaceTokens=preload("res://addons/volumetric_terrain/surface_tokens.gd")
var _layout:Dictionary={}
func _layout_access(actor:int,expected:int,mode:String)->String:
	if not _admitted(actor) or _whole==null or not sources.include_carried:return "Local workshop required."
	if expected!=_revision:return "Draft changed. Review it again."
	var game:Node=sources.world()
	if game==null or not game.has_method("place_authoring_variant") or game.motion_driver!=null or not game.session_menu.developer:
		return "World layouts require solo Developer mode."
	if mode not in ["ground","level","platform"]:return "Unknown placement mode."
	if mode=="platform" and not game.fly:return "Enable flight and move above a clear area first."
	if not game.session_menu.opened or game.loading_active or game.shutdown_requested or not game.terrain.world_ready or game.terrain.pending_edit or game.terrain.foreground_brush or game.player_life.dead or game.world_vehicle.driving or not game._foundation_placement.is_empty():
		return "Wait for a ready, idle world."
	return ""

func begin_layout(actor:int,expected:int,mode:String="ground")->Dictionary:
	var why:=_layout_access(actor,expected,mode)
	if not why.is_empty():return {"ok":false,"reason":why}
	if not _layout.is_empty():return {"ok":false,"reason":"Already preparing a layout."}
	var game:Node=sources.world()
	var draft:=capture_asset()
	var registry:Dictionary=game.structures.all_model_collections()
	var tx:RefCounted=ClassDB.instantiate("NativePrefabPlacement")
	var catalog:Dictionary=sources.model_catalog()
	var bounds:Dictionary={}
	var counts:Dictionary=tx.model_counts(draft)
	for key:String in counts:
		if not registry.has(key) or not catalog.has(key) or catalog[key].get("mount","floor")!="floor":
			return {"ok":false,"reason":"Missing model or unsupported mount · "+key}
		bounds[key]=catalog[key].bounds
	var view:Vector3=-game.camera.global_basis.z
	var turns:int=(1 if view.x<0 else 3) if absf(view.x)>absf(view.z) else (0 if view.z>0 else 2)
	var heading:Vector3=[Vector3.BACK,Vector3.LEFT,Vector3.FORWARD,Vector3.RIGHT][turns]
	var player:Vector3=game.player.global_position
	var total:int=draft.get_model_attachments().size()
	_layout={"tx":tx,"revision":expected,"epoch":game.terrain.epoch,"density":game.terrain.density_revision,"player":player,"count":total,"requested":total,"mode":mode}
	if mode!="platform":
		var survey:Dictionary=ClassDB.class_call_static("NativeAuthoringDocument",&"layout_anchors",draft,bounds,player,heading)
		if not survey.ok:cancel_layout();return survey
		var hints:PackedVector3Array=survey.centers if mode=="level" else PackedVector3Array()
		_layout.merge({"survey":survey,"bounds":bounds,"hints":hints,"offset":0,"items":[],"blocked":PackedByteArray(),
			"token":-1,"page":{},"reply":{},"deadline":Time.get_ticks_msec()+30000,"terrain":game.terrain,
			"surface":game.terrain.published_revision,"blocks":game.structures.blocks.survey_revision_id()})
		game.terrain.surface_batch_ready.connect(_surface_reply)
		game.terrain.density_batch_ready.connect(_density_reply)
		return {"ok":true,"status":"preparing"}
	if not registry.has(FLOOR_MODEL):cancel_layout();return {"ok":false,"reason":"Floor panels unavailable."}
	var plan:Dictionary=ClassDB.class_call_static("NativeAuthoringDocument",&"layout_on_floor",draft,bounds,FLOOR_MODEL)
	if not plan.ok:cancel_layout();return plan
	var target:Vector3=player+heading*17
	var offset:Vector3=[Vector3.ZERO,Vector3.RIGHT,Vector3(1,0,1),Vector3.BACK][turns]
	var origin:=Vector3i((target-offset).round())
	origin.y=floori(player.y)-1
	var result:=_prepare_layout(game,plan.asset,origin,turns)
	if not result.ok:cancel_layout()
	return result

func _prepare_layout(game:Node,asset:Resource,origin:Vector3i,turns:int)->Dictionary:
	var registry:Dictionary=game.structures.all_model_collections()
	var tx:RefCounted=_layout.tx
	var area:AABB=asset.placement_bounds(origin,turns)
	if area.position.x<0 or area.position.z<0 or area.position.y<0 or area.end.x>=2000 or area.end.z>=2000 or area.end.y>=256:
		return {"ok":false,"reason":"Choose a position inside the world."}
	if game.world_vehicle.overlaps_edit(area):return {"ok":false,"reason":"Move clear of the vehicle."}
	var shapes:=0
	var placed:Dictionary=tx.model_counts(asset)
	for key:String in placed:
		if not registry.has(key):return {"ok":false,"reason":"Unavailable model · "+key}
		var batch:Node3D=registry[key]
		var stats:Dictionary=batch.collision_stats()
		if not stats.enabled:return {"ok":false,"reason":"No solid collision · "+key}
		var total:int=batch.region_stats().logical_instances+placed[key]
		if total>2048 or total*stats.parts_per_body>16384:
			return {"ok":false,"reason":"Layout exceeds collision capacity · "+key}
		shapes+=stats.parts_per_body*int(placed[key])
	if shapes>16384:return {"ok":false,"reason":"Too many collision parts in one layout."}
	_layout.area=area
	_layout.identities=placed.keys()
	return tx.begin(game.structures.blocks,asset,origin,turns,registry,game.construction_protections())

func _surface_reply(token:int,points:PackedVector3Array,_normals:PackedVector3Array,epoch:int,revision:int)->void:
	if token!=_layout.get("token",-1):return
	_layout.reply={"points":points,"epoch":epoch,"revision":revision}

func _density_reply(reply:Dictionary)->void:
	if reply.token==_layout.get("token",-1):_layout.reply=reply

func _stop_survey()->void:
	var terrain:Node=_layout.get("terrain")
	if is_instance_valid(terrain):
		if terrain.surface_batch_ready.is_connected(_surface_reply):terrain.surface_batch_ready.disconnect(_surface_reply)
		if terrain.density_batch_ready.is_connected(_density_reply):terrain.density_batch_ready.disconnect(_density_reply)
	_layout.erase("survey")

func _survey_step(game:Node)->Dictionary:
	var job:=_layout
	var survey:Dictionary=job.survey
	if job.blocks!=game.structures.blocks.survey_revision_id() or job.surface!=game.terrain.published_revision:
		return {"ok":false,"reason":"Surface changed. Try again."}
	if Time.get_ticks_msec()>job.deadline:return {"ok":false,"reason":"Ground survey timed out. Try again."}
	var waiting:={"ok":true,"status":"preparing","prepared_models":job.offset,"surveyed":job.hints.size()}
	if job.token>=0:
		if job.reply.is_empty():return waiting
		var reply:Dictionary=job.reply
		job.token=-1;job.reply={}
		if reply.epoch!=job.epoch:return {"ok":false,"reason":"World changed during survey."}
		if job.hints.size()<job.requested:
			if reply.revision!=job.surface or reply.points.size()!=mini(64,job.requested-job.hints.size()):
				return {"ok":false,"reason":"Ground unavailable."}
			job.hints.append_array(reply.points)
		else:
			if reply.status!="ok" or reply.revision!=job.density:return {"ok":false,"reason":"Terrain changed. Try again."}
			var fit:Dictionary=ClassDB.class_call_static("NativeAuthoringDocument",&"fit_layout_page",game.structures.blocks,survey,job.page,reply.values,job.offset,job.mode=="level")
			if not fit.ok:return fit
			if not fit.items.is_empty():
				var mask:PackedByteArray=game.structures.overlap_mask(fit.volumes,AABB(Vector3.ZERO,Vector3.ONE))
				if mask.size()!=fit.items.size():return {"ok":false,"reason":"Placement area is still loading."}
				job.items.append_array(fit.items)
				job.blocked.append_array(mask)
			job.offset=fit.next
			job.page={}
	if job.offset==job.requested:
		var plan:Dictionary=ClassDB.class_call_static("NativeAuthoringDocument",&"finish_layout",job.items,job.blocked,job.bounds)
		if not plan.ok:return plan
		job.count=plan.count
		_stop_survey()
		return _prepare_layout(game,plan.asset,plan.origin,0)
	var token:int=SurfaceTokens.allocate()
	if job.hints.size()<job.requested:
		var start:int=job.hints.size()
		if game.terrain.request_surface_batch(survey.centers.slice(start,start+64),token):job.token=token
	else:
		if job.page.is_empty():
			job.page=ClassDB.class_call_static("NativeAuthoringDocument",&"layout_samples",survey.boxes,job.hints,job.offset,job.mode=="level")
			if not job.page.ok:return job.page
		if game.terrain.request_density_scan(job.page.points,token,0,true):job.token=token
	return waiting

func cancel_layout()->void:
	if _layout.is_empty():return
	_stop_survey()
	_layout.tx.cancel()
	_layout.clear()

func advance_layout(actor:int)->Dictionary:
	if _layout.is_empty():return {"ok":false,"reason":"No pending layout."}
	var why:=_layout_access(actor,_layout.revision,_layout.mode)
	if not why.is_empty():cancel_layout();return {"ok":false,"reason":why}
	var game:Node=sources.world()
	if game.terrain.epoch!=_layout.epoch or game.terrain.density_revision!=_layout.density or game.player.global_position!=_layout.player:
		cancel_layout();return {"ok":false,"reason":"Placement changed. Try again."}
	if _layout.has("survey"):
		var survey_step:=_survey_step(game)
		if not survey_step.ok:cancel_layout()
		return survey_step
	if game.world_vehicle.overlaps_edit(_layout.area):
		cancel_layout();return {"ok":false,"reason":"Move clear of the vehicle."}
	var tx:RefCounted=_layout.tx
	var step:Dictionary=tx.advance(256,64,1000)
	if not step.ok:cancel_layout();return step
	if step.status!="ready":return step
	var layout:=_layout
	_layout={}
	_busy=true
	var result:Dictionary=tx.commit(game.construction_protections())
	if result.ok:
		var registry:Dictionary=game.structures.all_model_collections()
		for key:String in layout.identities:registry[key].set_meta("dense_layout_collision",true)
		game.terrain.changed_since_save=true
		game.model_tool.history.clear_history()
		result.object_count=layout.count
		result.skipped=layout.requested-layout.count
		result.area=layout.area
	_busy=false
	return result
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
