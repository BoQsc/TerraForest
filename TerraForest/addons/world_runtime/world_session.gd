# SPDX-License-Identifier: 0BSD
extends Node
signal presentation_changed(fullscreen:bool)
# Persistent host: scenes may change, the root Window and graphics device do not.
const Options=preload("res://addons/world_runtime/session_options.gd")
const MeshHandoff=preload("res://addons/world_runtime/generation_mesh_handoff.gd")
const Presentation=preload("res://addons/presentation/fullscreen_policy.gd")
var transitioning:=false
var cover:CanvasLayer
var last_error:=""
var stage_timings:Dictionary={}
var continue_started_ms:=0
var continue_consumed:=false
var startup_forest_preparation:Node
var _session_view:Dictionary={}
var _personal_arguments:=PackedStringArray()
var session_cache_directory:="user://session_worlds"
var _joining_context:RefCounted
var _joining_service:RefCounted
var _join_assets:RefCounted
var _join_assets_busy:=false
var _join_scene:PackedScene
var _join_forest:Node
var _join_scene_ms:=0
var _join_templates_ms:=0
var _public_view:Dictionary={}
var _public_cache:RefCounted
var _public_scene:WeakRef
var _public_closing:=false
var _join_dialog:ConfirmationDialog
var _join_fields:VBoxContainer
var _listed_server:Dictionary={}
var _join_message:Label
var _join_progress:ProgressBar
var _join_timer:Timer
var _join_pending:=false
var _join_started_ms:=0
var _join_failure_mode:=""
const RETRY_SECONDS:=[1,2,4]
var _destination:Dictionary={}
var _retry_number:=0
var _retry_generation:=0
var _return_offer:=""
var _retry_wait:=false
var _local_test_client:RefCounted
var _local_client_lease:RefCounted
signal public_join_changed(status:String)

func begin_public_join(address:String,port:int,token:String,provider_id:String="example.game_session",listed:bool=false,retrying:bool=false)->Dictionary:
	preload("res://addons/world_runtime/action_log.gd").record("session.join_requested",{"port":port,"provider":provider_id})
	if transitioning or _public_closing or _joining_context!=null or _public_cache!=null:return {"ok":false,"reason":"A world transition is already active"}
	if not address.is_valid_ip_address() or port<1024 or port>65535 or token.length()!=64 or not token.is_valid_hex_number(false):return {"ok":false,"reason":"Enter a server address, port and valid invitation"}
	var current:Node=get_tree().current_scene
	if current!=null and current.scene_file_path!="res://demo/worlds.tscn":return {"ok":false,"reason":"Join from the world browser"}
	last_error=""
	if not retrying:
		_forget_destination()
		_destination={"address":address,"port":port,"provider":provider_id,"listing":token if listed else ""}
	_join_pending=true;_join_started_ms=Time.get_ticks_msec();_join_failure_mode=""
	_joining_context=load("res://addons/tf_runtime/engine/world_context.gd").new("client")
	_joining_context.packages.discover_project()
	var activated:Dictionary=_joining_context.packages.activate(provider_id)
	if activated.ok:
		for entry:Dictionary in _joining_context.packages.entries("game.session"):
			if entry.id==provider_id:_joining_service=entry.value;break
	if _joining_service==null:
		_cancel_public_join("Session addon is unavailable");return {"ok":false,"reason":last_error}
	_joining_service.session_cache_directory=session_cache_directory
	# Only a scene owner with the installed regional reader can opt in. Keep
	# older providers and explicit full-source comparison runs on the base view.
	if "allow_regional_water" in _joining_service:
		_joining_service.allow_regional_water=ClassDB.class_exists("NativeWaterRegionIO") and ClassDB.class_has_method("NativeWaterRegionStore","prepare_public_root") and ClassDB.class_has_method("NativeRegionalWater","install_public_regions") and not ProjectSettings.get_setting("terraforest/test_public_water_regions",false)
	_joining_service.world_cache_ready.connect(_public_cache_ready)
	_joining_service.connection_failed.connect(_public_join_failed)
	_joining_service.changed.connect(_public_join_state_changed)
	var result:Dictionary
	if listed:result=_joining_service.begin_world_join(self,port,token,address,true)
	else:result=_joining_service.begin_world_join(self,port,token,address)
	if not result.ok:_cancel_public_join(result.reason);return result
	_set_join_busy(true)
	public_join_changed.emit("Connecting to host…");return result

func _forget_destination()->void:
	_destination={};_return_offer="";_retry_number=0;_retry_generation+=1;_retry_wait=false

func cancel_public_join()->void:
	if _retry_wait:
		_forget_destination()
		_join_pending=false;_set_join_busy(false)
		return
	# Closing a stale dialog must never become an active-session Leave action.
	if not _join_pending or (_joining_service!=null and _joining_service.mode=="joined"):return
	_forget_destination()
	_cancel_public_join("Join cancelled")
func _public_join_state_changed()->void:
	if not _join_pending or _joining_service==null or _public_closing or not _join_failure_mode.is_empty():return
	if _joining_service.mode in ["world_connecting","world_waiting","world_downloading"] and _join_assets==null and not _public_closing:
		_join_assets=load("res://addons/world_runtime/startup_resources.gd").new()
		_join_scene_ms=0;_join_templates_ms=0
		_join_assets_busy=true
		_warm_join_assets.call_deferred()
	if _joining_service.mode=="joined":
		_retry_number=0;_return_offer=""
		_join_pending=false;_set_join_busy(false)
		preload("res://addons/world_runtime/action_log.gd").record("session.join_ready",{
			"total_ms":Time.get_ticks_msec()-_join_started_ms,"cache_ready_ms":stage_timings.get("join_cache_ms",0),
			"scene_ready_ms":_join_scene_ms,"templates_ready_ms":_join_templates_ms,"bind_ms":stage_timings.get("session_bind_ms",0)})
		if _join_dialog!=null:_join_dialog.hide()
		public_join_changed.emit("Joined shared play")
	else:_refresh_join_progress()
func _warm_join_assets()->void:
	# All paths are installed locally. Threaded asset reads are bounded by the
	# startup loader. Scripts stay ordered on the main thread. A PackedScene
	# does not instantiate nodes, mount a cache or bind gameplay.
	if not _public_closing and not transitioning:
		# The forest worker reads installed image payloads only. Publication
		# stays with the scene after its verified cache handoff.
		_join_forest=load("res://addons/vegetation/startup_preparation.gd").new()
		add_child(_join_forest)
		if not _join_forest.begin(true):_release_join_forest()
		var ready:bool=await _join_assets.prepare(self,"res://demo/world.gd")
		if ready and not _public_closing and not transitioning:
			var path:="res://demo/world.tscn"
			_join_scene=load(path) as PackedScene
			_join_scene_ms=Time.get_ticks_msec()-_join_started_ms
			# Retain shared model inputs until the scene's factories consume
			# them. A short warm join can proceed directly to the usual loader.
			if _join_scene!=null and _public_cache==null and await _join_assets.prepare_authoring(self):
				_join_templates_ms=Time.get_ticks_msec()-_join_started_ms
	_join_assets_busy=false
func _release_join_forest()->void:
	if is_instance_valid(_join_forest):
		_join_forest.cancel();_join_forest.queue_free()
	_join_forest=null
func _public_join_failed(reason:String)->void:
	# The adapter can still be polling. Preserve the first failure before stop()
	# resets the session to idle and emits another change.
	if _public_closing or _joining_service==null or not _join_failure_mode.is_empty():return
	_join_failure_mode=_joining_service.mode
	if _join_failure_mode=="joined" and "resume_offer" in _joining_service:_return_offer=_joining_service.resume_offer
	_finish_failed_join.call_deferred(_joining_service,reason)
func _finish_failed_join(service:RefCounted,reason:String)->void:
	if service!=_joining_service:return
	var retry:=_can_reconnect(reason)
	var generation:=_retry_generation
	await _cancel_public_join(reason)
	if generation!=_retry_generation or _joining_service!=null or _public_closing:return
	if not retry:
		_forget_destination()
		return
	_retry_wait=true;_join_pending=true
	await get_tree().process_frame
	if generation!=_retry_generation:return
	_ensure_join_dialog()
	_join_fields.hide();_set_join_busy(true)
	_join_dialog.title="Reconnecting"
	if not _join_dialog.visible:_join_dialog.popup_centered(Vector2i(430,180))
	var delay:int=RETRY_SECONDS[_retry_number]
	_retry_number+=1
	_join_message.text="Connection lost. Retrying in %d s (attempt %d of %d)…"%[delay,_retry_number,RETRY_SECONDS.size()]
	await get_tree().create_timer(delay).timeout
	if generation!=_retry_generation:return
	_retry_wait=false;_join_pending=false
	var listed:bool=_return_offer.is_empty() or (_retry_number>1 and not _destination.listing.is_empty())
	var token:String=_destination.listing if listed else _return_offer
	var result:=begin_public_join(_destination.address,_destination.port,token,_destination.provider,listed,true)
	if not result.ok:
		_forget_destination();_set_join_busy(false)
		_join_message.text=result.reason

func _can_reconnect(reason:String)->bool:
	if _destination.is_empty() or _retry_number>=RETRY_SECONDS.size():return false
	if _join_failure_mode!="joined" and _retry_number==0:return false
	if reason not in ["Transport disconnected","Transport timeout","disconnected","timeout"]:return false
	return not _return_offer.is_empty() or not _destination.listing.is_empty()

func _join_failure_text(reason:String)->String:
	var phase:="connection"
	match _join_failure_mode:
		"world_waiting":phase="host preparation"
		"world_downloading":phase="world download"
		"world_available":phase="world loading"
		"connecting","preparing","ready":phase="compatibility checks"
		"catching_up":phase="world synchronization"
	var detail:=reason
	match reason:
		"native_mismatch":
			phase="compatibility checks"
			detail="Game libraries differ. Use the same game build on both computers."
		"physics_mismatch","codecs_mismatch","content_mismatch","session_protocol_mismatch":
			detail="Game versions or gameplay files differ (%s). Use the same build on both computers."%reason
		"Transport timeout","timeout":detail="Timed out waiting for the host. Check that the host is still online."
		"Transport disconnected","disconnected":detail="You were disconnected from the host."
	return "Join failed during %s.\n%s"%[phase,detail]
func _cancel_public_join(reason:String)->void:
	if _public_closing:return
	_public_closing=true
	if _join_timer!=null:
		_join_timer.stop()
		_join_progress.hide()
	if _join_pending and _joining_service!=null:
		if _join_failure_mode.is_empty():_join_failure_mode=_joining_service.mode
		if _joining_service.has_method("report_join_end"):_joining_service.report_join_end(reason)
		preload("res://addons/world_runtime/action_log.gd").record("session.join_ended",{
			"phase":_join_failure_mode,"total_ms":Time.get_ticks_msec()-_join_started_ms,"reason":reason})
	if _join_assets!=null:_join_assets.cancelled=true
	last_error=reason
	public_join_changed.emit(reason)
	if _join_pending and _join_message!=null and reason!="Join cancelled":
		_join_message.text=_join_failure_text(reason)
	# Retain the context/cache until any scene preparation has relinquished them.
	# The launch guard below prevents a cancelled browser operation opening an
	# unconfigured scene; an instantiated scene finishes setup before teardown.
	while transitioning or _join_assets_busy:await get_tree().process_frame
	if _joining_service!=null and _joining_service.has_method("join_end_pending"):
		while _joining_service.join_end_pending():await get_tree().process_frame
	_join_scene=null;_join_assets=null
	_release_join_forest()
	# A mounted world must drain its backend before its cache/connection closes.
	var game:Node=_public_scene.get_ref() if _public_scene!=null else null
	if is_instance_valid(game):
		game.shutdown_requested=true;game._cancel_edit_input();game._clear_motion()
		if not await game.terrain.shutdown_after_edits():_public_closing=false;return
		game.lakes.close_public_regions()
		_return_to_world_browser()
	_public_view.clear()
	if _joining_context!=null:_joining_context.close()
	_joining_context=null;_joining_service=null
	if _public_cache!=null:_public_cache.close();_public_cache=null
	_public_closing=false
	_join_pending=false;_set_join_busy(false)

func _public_cache_ready(_borrowed:RefCounted,metadata:Dictionary)->void:
	if _joining_service==null or _joining_context==null:return
	var joining:RefCounted=_joining_context
	var cache:RefCounted=_joining_service.take_world_cache()
	if cache==null:_cancel_public_join("World cache ownership unavailable");return
	_public_cache=cache
	var cache_ms:=Time.get_ticks_msec()-_join_started_ms
	while _join_assets_busy:await get_tree().process_frame
	if _joining_context!=joining or _public_closing:return
	_public_view={"context":_joining_context,"cache":cache,"minimum":metadata.minimum,"maximum":metadata.maximum,"spawn":metadata.spawn,"radius":_joining_service.initial_view_radius()}
	_public_view["regional_water"]=metadata.get("regional_water",false)
	public_join_changed.emit("Preparing the host's world…")
	if _joining_context!=joining or _public_closing:return
	var permitted:=func()->bool:return _joining_context==joining and not _public_closing
	var opened:bool=await open_world(PackedStringArray(["--","--world-slot=session","--snapshot-readonly","--session-view","--nearby-first","--gameplay-construction","--ground-cover","--actors"]),null,permitted)
	if _join_assets!=null:
		stage_timings["join_prepared_assets"]=_join_assets.retained.size()
		stage_timings["join_cache_ms"]=cache_ms
		stage_timings["join_scene_ms"]=_join_scene_ms
		stage_timings["join_templates_ms"]=_join_templates_ms
		_join_scene=null;_join_assets=null
	if _joining_context!=joining or _public_closing:return
	if not opened:
		_cancel_public_join("Host world could not be opened");return
	var game:Node=get_tree().current_scene;var deadline:int=Time.get_ticks_msec()+120000
	# Scene setup can block socket polling for multiple seconds. Start optional
	# regions now, before waiting for this scene's terrain and water demands.
	if not _joining_service.begin_world_streaming(game):
		_cancel_public_join("Host world streaming could not start");return
	var next_sample:=0
	var last_stage:=""
	while _joining_context==joining and not _public_closing and is_instance_valid(game) and game.loading_active and game.terrain.latest_error.is_empty() and Time.get_ticks_msec()<deadline:
		var now:=Time.get_ticks_msec()
		if now>=next_sample or (now>=next_sample-9000 and game.loading_stage_text!=last_stage):
			next_sample=now+10000
			last_stage=game.loading_stage_text
			var progress:Dictionary=_joining_service.join_progress()
			preload("res://addons/world_runtime/action_log.gd").record("session.join_preparing",{
				"total_ms":now-_join_started_ms,"stage":last_stage,"work":game.loading_work_text,
				"missing":progress.get("missing",-1),"requests":progress.get("pending",0),
				"scanning":progress.get("scanning",false),"wire_bytes":progress.received_bytes,"fps":Engine.get_frames_per_second()})
		await get_tree().process_frame
	if _joining_context!=joining or _public_closing:return
	if is_instance_valid(game) and not game.terrain.latest_error.is_empty():_cancel_public_join("Host world restoration failed: "+game.terrain.latest_error);return
	if not is_instance_valid(game) or game.loading_active:_cancel_public_join("Host world collision preparation timed out");return
	game.player_view.entry.finish()
	var bind_started:=Time.get_ticks_usec()
	var bound:Dictionary=_joining_service.finish_world_join(game)
	stage_timings["session_bind_ms"]=(Time.get_ticks_usec()-bind_started)/1000.0
	if not bound.ok:_cancel_public_join(bound.reason);return
	public_join_changed.emit("Joining shared play…")

func take_public_view(game:Node)->Dictionary:
	if _public_view.is_empty() or not is_instance_valid(game):return {}
	var result:Dictionary=_public_view;_public_view={};_public_scene=weakref(game)
	# The scene can borrow the same installed template inputs until open_world
	# returns. A cancelled or unfinished warm-up never substitutes for loading.
	if _join_assets!=null and _join_assets.authoring_prepared and not _join_assets.cancelled:
		result["template_inputs"]=_join_assets
	return result
func release_public_view(game:Node)->void:
	if _public_scene==null or _public_scene.get_ref()!=game:return
	# A node exits before its children: drain water I/O before releasing CAS.
	game.lakes.close_public_regions()
	_public_scene=null
	if _public_cache!=null:_public_cache.close();_public_cache=null
	_joining_context=null;_joining_service=null
signal session_view_finished(ok:bool,reason:String)
func open_session_view(game:Node,provider:String,port:int,token:String,capability:String="editor.session",address:String="127.0.0.1")->Dictionary:
	if transitioning or not _session_view.is_empty() or game!=get_tree().current_scene or game.loading_active or game.shutdown_requested:return {"ok":false,"reason":"World transition unavailable"}
	if provider.is_empty() or port<1024 or port>65535 or token.length()!=64 or not token.is_valid_hex_number(false):return {"ok":false,"reason":"Session admission unavailable"}
	if game.temporary_world and not game.terrain.backend.readonly_snapshot:return {"ok":false,"reason":"Save a prepared checkpoint before joining"}
	if capability not in ["editor.session","game.session"] or not address.is_valid_ip_address():return {"ok":false,"reason":"Session service unavailable"}
	_session_view={"provider":provider,"port":port,"token":token,"capability":capability,"address":address}
	_open_session_view.call_deferred(game)
	return {"ok":true,"pending":true,"status":"Saving your world before joining…"}
func checkpoint_session_view(game:Node)->bool:
	if not is_instance_valid(game) or game.loading_active or game.shutdown_requested or not game.terrain.world_ready or game.terrain.pending_edit:return false
	game.shutdown_requested=true;game._cancel_edit_input();game._clear_motion()
	var result:={"received":false,"ok":false}
	var listener:=func(ok:bool):result.received=true;result.ok=ok
	game.terrain.save_completed.connect(listener);game.terrain.save_world()
	var deadline:=Time.get_ticks_msec()+30000
	while not result.received and is_instance_valid(game) and game.terrain.latest_error.is_empty() and Time.get_ticks_msec()<deadline:await get_tree().process_frame
	if not is_instance_valid(game):return false
	game.terrain.save_completed.disconnect(listener)
	if not result.received or not result.ok:game.shutdown_requested=false;return false
	return true
func _open_session_view(game:Node)->void:
	if game.terrain.backend.readonly_snapshot:
		game.shutdown_requested=true;game._cancel_edit_input();game._clear_motion()
	elif not await checkpoint_session_view(game):_session_view_failed(game,"Save did not complete; staying in your world");return
	var arguments:=Options.arguments().duplicate()
	_personal_arguments=arguments.duplicate()
	# Reuse this exact saved slot. Generation/automation flags cannot create or
	# replace a world during a role transition; admission tokens stay in memory.
	var next:=PackedStringArray()
	for argument:String in arguments:
		if argument.begins_with("--world-slot=") or argument.begins_with("--loading-started-ms=") or argument in ["--generation-handoff","--continue-last","--temporary","--session-view"]:continue
		next.append(argument)
	next.append_array(PackedStringArray(["--world-slot="+game.terrain.save_slot,"--snapshot-readonly","--session-view"]))
	if not await game.terrain.shutdown_after_edits():
		_personal_arguments=PackedStringArray()
		_session_view_failed(game,"Final save failed. Staying in your world.")
		return
	game._close_journal()
	var command:=PackedStringArray(["--"]);command.append_array(next)
	if not await open_world(command):_session_view_failed(get_tree().current_scene,"Read-only world could not be opened",true);return
	var view:=get_tree().current_scene;var deadline:=Time.get_ticks_msec()+180000
	while is_instance_valid(view) and view.loading_active and Time.get_ticks_msec()<deadline:await get_tree().process_frame
	if not is_instance_valid(view) or view.loading_active:_session_view_failed(view,"Read-only world is not ready");return
	var provider:RefCounted
	for entry:Dictionary in view.package_context.packages.entries(_session_view.capability):
		if entry.id==_session_view.provider:provider=entry.value;break
	if provider==null:_session_view_failed(view,"Session addon unavailable in the read-only world");return
	var game_session:bool=_session_view.capability=="game.session"
	var result:Dictionary=provider.join(get_tree().root,_session_view.port,_session_view.token,_session_view.address) if game_session else provider.join(get_tree().root,_session_view.port,_session_view.token)
	_session_view.clear()
	if not result.get("ok",false):_session_view_failed(view,result.get("reason","Session admission refused"));return
	view.session_menu.set_open(true);view.session_menu.show_page("Multiplayer" if game_session else "Authoring")
	session_view_finished.emit(true,"")
func _session_view_failed(game:Node,reason:String,retire_world:bool=false)->void:
	var identity:String=_session_view.get("provider","");_session_view.clear()
	last_error=reason
	if retire_world:
		# Shutdown has already released native owners. Never resume that scene as
		# playable after a failed handoff; the verified checkpoint remains on disk.
		if is_instance_valid(game):game.shutdown_requested=true
		transitioning=false;Options.reset();dismiss_continue();_return_to_world_browser()
	elif is_instance_valid(game):
		if game.get_meta("session_view",false):
			game.shutdown_requested=true;return_from_session_view.call_deferred(game)
			session_view_finished.emit(false,reason);return
		game.shutdown_requested=false
		for entry:Dictionary in game.package_context.packages.entries("editor.session"):
			if entry.id==identity:entry.value.connection_failed.emit(reason)
	session_view_finished.emit(false,reason)
func return_from_session_view(game:Node)->void:
	if transitioning or game!=get_tree().current_scene:return
	game.shutdown_requested=true;game._cancel_edit_input();game._clear_motion();game._close_journal()
	if not await game.terrain.shutdown_after_edits():last_error="Session view could not close safely";return
	if _personal_arguments.is_empty():Options.reset();_return_to_world_browser();return
	var arguments:=_personal_arguments;_personal_arguments=PackedStringArray()
	var command:=PackedStringArray(["--"]);command.append_array(arguments)
	if not await open_world(command):Options.reset();_return_to_world_browser()
func _return_to_world_browser()->void:get_tree().change_scene_to_file("res://demo/worlds.tscn")
func cancel_startup_preparation()->void:
	if is_instance_valid(startup_forest_preparation):
		startup_forest_preparation.cancel();startup_forest_preparation.queue_free()
	startup_forest_preparation=null
func take_forest_preparation(owner:Node)->Node:
	if not is_instance_valid(startup_forest_preparation):return null
	var job:=startup_forest_preparation;startup_forest_preparation=null
	# The coordinator suppresses cancellation only for this synchronous same-tree
	# ownership transfer. Ordinary scene removal still cancels and joins its worker.
	if not job.transfer_to(owner):job.cancel();job.queue_free();return null
	return job
func _exit_tree()->void:
	_forget_destination()
	_release_join_forest()
	cancel_startup_preparation()
	MeshHandoff.publish(null)
func _dedicated()->bool:
	var main:Script=get_tree().get_script()
	return main!=null and main.resource_path=="res://addons/world_runtime/dedicated_main.gd"

func _enter_tree()->void:
	public_join_changed.connect(func(status:String):preload("res://addons/world_runtime/action_log.gd").record("session.join_status",{"status":status}))
	if "--local-test-client" in OS.get_cmdline_user_args():
		_local_client_lease=ClassDB.instantiate("NativeWorldArchive")
		if _local_client_lease==null or not _local_client_lease.acquire(ProjectSettings.globalize_path("user://local_test_client")):
			push_warning("The local test client profile is already open");get_tree().quit();return
	if _dedicated():return
	# The host exists before browser, loading, generation and gameplay scenes.
	Presentation.migrate_boot_settings()
	Presentation.apply(get_window())
	if "--local-test-client" in OS.get_cmdline_user_args():Presentation.set_fullscreen(get_window(),false,false)
func open_local_test_client()->Dictionary:
	if _local_test_client==null:_local_test_client=load("res://addons/world_runtime/local_test_client.gd").new()
	return _local_test_client.open()

func _ready()->void:
	if _dedicated():return
	if "--frame-trace" in OS.get_cmdline_user_args():
		var trace:Node=load("res://addons/world_runtime/frame_trace.gd").new()
		trace.name="FrameTrace";add_child(trace)
	get_tree().scene_changed.connect(_restore_presentation)
	get_window().focus_entered.connect(_restore_presentation.call_deferred)
	get_tree().scene_changed.connect(_attach_optional_audio)
	_attach_optional_audio.call_deferred()
	_attach_hub_tray()
	get_tree().scene_changed.connect(_attach_hub_tray)

func show_join_dialog()->void:
	preload("res://addons/world_runtime/action_log.gd").record("ui.join_dialog")
	if _join_pending:return
	_ensure_join_dialog()
	_listed_server.clear()
	_join_fields.show()
	_join_message.text=""
	_join_dialog.title="Join a shared world"
	_join_dialog.popup_centered(Vector2i(430,300))

func join_listed_server(row:Dictionary)->void:
	if _join_pending or not load("res://addons/hub/server_directory.gd").valid(row) or row.used>=row.capacity:return
	_ensure_join_dialog()
	_listed_server=row.duplicate()
	_join_fields.hide()
	_join_dialog.title="Join "+row.name
	_join_dialog.popup_centered(Vector2i(430,180))
	_join_listed()

func _join_listed()->void:
	var result:=begin_public_join(_listed_server.ip,_listed_server.port,_listed_server.id,"example.game_session",true)
	_join_message.text="Connecting to host…" if result.ok else result.reason

func _ensure_join_dialog()->void:
	if _join_dialog!=null:return
	_join_dialog=ConfirmationDialog.new();_join_dialog.title="Join a shared world";_join_dialog.ok_button_text="Join"
	_join_dialog.dialog_hide_on_ok=false
	add_child(_join_dialog)
	var fields:=VBoxContainer.new();_join_dialog.add_child(fields)
	_join_fields=VBoxContainer.new();fields.add_child(_join_fields)
	var address:=LineEdit.new();address.text="127.0.0.1";address.placeholder_text="Server IP address"
	var port:=SpinBox.new();port.min_value=1024;port.max_value=65535;port.value=29871
	var token:=LineEdit.new();token.placeholder_text="Host invitation";token.secret=true
	for pair:Array in [["Server address",address],["Port",port],["Invitation",token]]:
		var label:=Label.new();label.text=pair[0];_join_fields.add_child(label);_join_fields.add_child(pair[1])
	_join_message=Label.new();_join_message.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;fields.add_child(_join_message)
	_join_progress=ProgressBar.new();_join_progress.max_value=5;_join_progress.show_percentage=false;_join_progress.visible=false;fields.add_child(_join_progress)
	_join_timer=Timer.new();_join_timer.wait_time=0.25;_join_timer.timeout.connect(_refresh_join_progress);add_child(_join_timer)
	_join_dialog.confirmed.connect(func():
		if not _listed_server.is_empty():
			_join_listed()
			return
		var result:Dictionary=begin_public_join(address.text.strip_edges(),int(port.value),token.text.strip_edges())
		_join_message.text="Connecting…" if result.ok else result.reason
		if result.ok:token.clear())
	_join_dialog.canceled.connect(cancel_public_join)
	public_join_changed.connect(_show_join_status)
func _show_join_status(status:String)->void:
	if _join_message!=null:_join_message.text=status
func _set_join_busy(busy:bool)->void:
	if _join_dialog==null:return
	_join_dialog.get_ok_button().disabled=busy
	_join_progress.visible=busy
	if busy:_join_timer.start();_refresh_join_progress()
	else:_join_timer.stop()
static func transfer_caption(progress:Dictionary)->String:
	if progress.get("checking_cache",false):return "Checking local world files…"
	if progress.get("manifest_received",0)<progress.get("manifest_bytes",0):
		return "Receiving world index · %.1f / %.1f MiB"%[progress.manifest_received/1048576.0,progress.manifest_bytes/1048576.0]
	if progress.get("scanning",false):
		return "Checking local world files · %.1f MiB verified"%(progress.verified_bytes/1048576.0)
	var caption:="Receiving world · %.1f MiB received · %.1f MiB verified"%[progress.received_bytes/1048576.0,progress.verified_bytes/1048576.0]
	if progress.get("reused_bytes",0)>0:caption+="\n%.1f MiB reused from this computer"%(progress.reused_bytes/1048576.0)
	return caption
func _refresh_join_progress()->void:
	if not _join_pending or _join_dialog==null or _joining_service==null or _public_closing or not _join_failure_mode.is_empty():return
	var progress:Dictionary=_joining_service.join_progress()
	var stage:=1;var caption:="Connecting to host"
	match progress.mode:
		"world_connecting":
			if progress.get("accepted",false):caption="Connected. Host is preparing the world"
		"world_waiting":caption="Host is preparing the world"
		"world_downloading":
			stage=2;caption=transfer_caption(progress)
		"world_available":
			stage=3;caption="Loading the host's world"
			var game:Node=get_tree().current_scene
			if game!=null and "startup_stage" in game:
				caption=game.loading_stage_text if game.startup_complete and game.loading_active else str(game.startup_stage)
		"connecting","preparing","ready":stage=4;caption="Verifying shared gameplay"
		"catching_up":stage=5;caption="Catching up with the host's latest changes"
	_join_progress.value=stage
	_join_message.text="Step %d of 5 · %s\nElapsed: %d seconds"%[stage,caption,(Time.get_ticks_msec()-_join_started_ms)/1000]
## Keeps the notification-area owner alive for the whole process: worlds must
## not lose the way back to the hub when the browser scene is replaced.
func _attach_hub_tray()->void:
	if get_tree().current_scene==null:return
	# Experimental and opt-in: do not create anything unless the player
	# enabled it (the hub scene honours the same setting).
	if not preload("res://addons/hub/settings.gd").tray_enabled():return
	var tray:Node=load("res://addons/hub/hub_window.gd").ensure(get_tree())
	if tray!=null and get_tree().current_scene.scene_file_path!="res://demo/worlds.tscn":tray.world_active()
func _restore_presentation()->void:
	Presentation.apply(get_window())
func _input(event:InputEvent)->void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_F11:
		Presentation.toggle(get_window())
		presentation_changed.emit(Presentation.fullscreen_enabled())
		get_viewport().set_input_as_handled()
func _attach_optional_audio()->void:
	var world:=get_tree().current_scene
	var path:="res://addons/audio_runtime/world_audio.gd"
	var args:=PackedStringArray(ProjectSettings.get_setting("terraforest/session_arguments",OS.get_cmdline_user_args()))
	if world==null or world.scene_file_path!="res://demo/world.tscn" or world.has_node("WorldAudio") or "--no-audio" in args or not ProjectSettings.get_setting("terraforest/audio",true) or not ResourceLoader.exists(path):return
	var adapter:Node3D=load(path).new();world.add_child(adapter);adapter.attach(world)
static func obtain(tree:SceneTree)->Node:
	var host:=tree.root.get_node_or_null("WorldSession")
	if host==null:
		host=load("res://addons/world_runtime/world_session.gd").new();host.name="WorldSession";tree.root.add_child.call_deferred(host)
	tree.root.gui_embed_subwindows=true
	return host
func take_continue_request(arguments:PackedStringArray)->bool:
	if continue_consumed or not last_error.is_empty() or "--continue-last" not in arguments:return false
	continue_consumed=true;return true
func begin_continue()->void:
	continue_started_ms=load("res://addons/world_runtime/loading_timer.gd").unix_milliseconds()
	if not is_instance_valid(cover):
		cover=load("res://addons/world_runtime/generation_screen.gd").new();add_child(cover)
	cover.panel.reset(continue_started_ms,0)
	cover.panel.show_progress("Loading your world","Finding last played world…",0)
	cover.cancel_button.hide()
func dismiss_continue()->void:
	continue_started_ms=0
	if is_instance_valid(cover):cover.queue_free();cover=null
func set_world_photograph(slot:String,directory:String="user://worlds")->void:
	if is_instance_valid(cover):cover.picture.texture=load("res://addons/world_runtime/world_presentation.gd").display_texture(slot,directory)
func open_world(command:PackedStringArray,timing:RefCounted=null,permitted:Callable=Callable(),update:Dictionary={})->bool:
	if transitioning:return false
	var arguments:=Options.user_arguments(command)
	if arguments.is_empty():last_error="World launch settings are missing";return false
	transitioning=true
	var generation:="--generation-handoff" in arguments
	# Keep preparation inputs alive until the new scene owns its resources.
	var warmed:Array[Resource]=preload("res://addons/world_runtime/generation_mesh_handoff.gd").consume_resources()
	var baseline:=94.0 if generation else 0.0
	var range:=.48 if generation else 8.0
	var started_ms:int=continue_started_ms if continue_started_ms>0 else load("res://addons/world_runtime/loading_timer.gd").unix_milliseconds()
	if timing==null and continue_started_ms>0 and is_instance_valid(cover):timing=cover.panel.timer
	for argument:String in arguments:
		if argument.begins_with("--loading-started-ms="):started_ms=int(argument.trim_prefix("--loading-started-ms="))
	if not is_instance_valid(cover):
		cover=load("res://addons/world_runtime/generation_screen.gd").new();add_child(cover)
	for argument:String in arguments:
		if argument.begins_with("--world-slot="):
			if _public_view.is_empty():set_world_photograph(argument.trim_prefix("--world-slot="))
			break
	if timing!=null:cover.panel.continue_timing(timing,baseline)
	else:cover.panel.reset(started_ms,baseline)
	cover.panel.show_progress("Loading your world","Loading game resources…",baseline)
	await get_tree().process_frame
	var path:="res://demo/world.tscn"
	var started:=Time.get_ticks_usec()
	var scene:PackedScene=_join_scene if not _public_view.is_empty() else null
	var resources:RefCounted=_join_assets if scene!=null else load("res://addons/world_runtime/startup_resources.gd").new()
	resources.parallel_decode=resources.parallel_decode or "--parallel-world-startup" in arguments
	if scene==null:
		if not await resources.prepare(self,"res://demo/world.gd",func(done:int,total:int):cover.panel.show_progress("Loading your world","Loading game resources · %d / %d"%[done,total],baseline+float(done)/maxi(1,total)*range)):
			await _failed("Game resources could not be loaded");return false
		scene=load(path) as PackedScene
	if permitted.is_valid() and not permitted.call():await _failed("World launch cancelled");return false
	stage_timings={"resources_ms":(Time.get_ticks_usec()-started)/1000.0}
	stage_timings["generation_retained_resources"]=warmed.size()
	stage_timings["parallel_decode"]=resources.parallel_decode
	stage_timings["resource_peak_pending"]=resources.peak_pending
	stage_timings["slowest_resource"]=resources.slowest
	if scene==null:await _failed("Game resources could not be loaded");return false
	Options.set_arguments(arguments)
	cancel_startup_preparation()
	if not _public_view.is_empty() and is_instance_valid(_join_forest):
		startup_forest_preparation=_join_forest;_join_forest=null
		stage_timings["join_forest_ready"]=not startup_forest_preparation.busy()
	elif resources.parallel_decode:
		startup_forest_preparation=load("res://addons/vegetation/startup_preparation.gd").new()
		add_child(startup_forest_preparation)
		if not startup_forest_preparation.begin(true):
			await _failed("Forest preparation could not be started");return false
	started=Time.get_ticks_usec()
	if get_tree().change_scene_to_packed(scene)!=OK:await _failed("World scene could not be opened");return false
	stage_timings["instantiate_ms"]=(Time.get_ticks_usec()-started)/1000.0;started=Time.get_ticks_usec()
	await get_tree().scene_changed
	var game:=get_tree().current_scene
	# Pass the browser confirmation directly to this one launch. Never store
	# it in arguments, settings or a later Continue / multiplayer request.
	if not update.is_empty() and is_instance_valid(game) and game.scene_file_path==path:
		bind_world_update(game,update)
	while is_instance_valid(game) and game==get_tree().current_scene and not game.startup_complete:
		if is_instance_valid(cover):cover.panel.show_progress("Loading your world",game.startup_stage,baseline+range)
		await get_tree().process_frame
	if not is_instance_valid(game) or game!=get_tree().current_scene:
		cancel_startup_preparation();return false
	stage_timings["ready_ms"]=(Time.get_ticks_usec()-started)/1000.0
	warmed.clear()
	game.loading_panel.continue_timing(cover.panel.timer,baseline+range)
	# The game's loading UI now owns presentation; keep the cover across the gap.
	if is_instance_valid(cover):cover.queue_free();cover=null
	continue_started_ms=0;transitioning=false;return true
func _failed(reason:String)->void:
	cancel_startup_preparation()
	last_error=reason;transitioning=false;Options.reset()
	var scene:=get_tree().current_scene
	if is_instance_valid(scene) and scene.scene_file_path=="res://demo/worlds.tscn":scene.filter_list();scene.notice.text=reason
	dismiss_continue()
	await get_tree().process_frame

func bind_world_update(game:Node,update:Dictionary)->void:
	game.world_update=update
	game.world_update_failed.connect(func(message:String):
		if not is_instance_valid(game) or game!=get_tree().current_scene:return
		# A failed update must never enter play or publish the failed
		# attempt as a normal save on scene teardown.
		game.shutdown_requested=true
		game.terrain.backend.disable_snapshot_writes(message)
		reject_world.call_deferred(game,ERR_CANT_CREATE,message),CONNECT_ONE_SHOT)

func reject_world(game:Node,code:int,reason:String="")->void:
	cancel_startup_preparation()
	last_error=reason if not reason.is_empty() else "World initialization failed (%d). Previous saved data is protected."%code
	if is_instance_valid(game):game.shutdown_requested=true
	await get_tree().process_frame
	if is_instance_valid(game):game.terrain.shutdown()
	transitioning=false
	dismiss_continue()
	get_tree().change_scene_to_file("res://demo/worlds.tscn")
