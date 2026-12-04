# SPDX-License-Identifier: 0BSD
extends Node
signal presentation_changed(fullscreen:bool)
# Persistent host: scenes may change, the root Window and graphics device do not.
const Options=preload("res://addons/world_runtime/session_options.gd")
const MeshHandoff=preload("res://addons/world_runtime/generation_mesh_handoff.gd")
const Presentation=preload("res://addons/presentation/fullscreen_policy.gd")
const HubWindow=preload("res://addons/hub/hub_window.gd")
var transitioning:=false
var cover:CanvasLayer
var last_error:=""
var stage_timings:Dictionary={}
var continue_started_ms:=0
var continue_consumed:=false
var startup_forest_preparation:Node
var _session_view:Dictionary={}
var _personal_arguments:=PackedStringArray()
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
	game._close_journal()
	if not await game.terrain.shutdown_after_edits():_session_view_failed(game,"World shutdown did not complete",true);return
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
	cancel_startup_preparation()
	MeshHandoff.publish(null)
func _dedicated()->bool:
	var main:Script=get_tree().get_script()
	return main!=null and main.resource_path=="res://addons/world_runtime/dedicated_main.gd"

func _enter_tree()->void:
	if _dedicated():return
	# The host exists before browser, loading, generation and gameplay scenes.
	Presentation.migrate_boot_settings()
	Presentation.apply(get_window())
func _ready()->void:
	if _dedicated():return
	if "--frame-trace" in OS.get_cmdline_user_args():
		var trace:=preload("res://addons/world_runtime/frame_trace.gd").new()
		trace.name="FrameTrace";add_child(trace)
	get_tree().scene_changed.connect(_restore_presentation)
	get_window().focus_entered.connect(_restore_presentation.call_deferred)
	get_tree().scene_changed.connect(_attach_optional_audio)
	_attach_optional_audio.call_deferred()
	_attach_hub_tray()
	get_tree().scene_changed.connect(_attach_hub_tray)
## Keeps the notification-area owner alive for the whole process: worlds must
## not lose the way back to the hub when the browser scene is replaced.
func _attach_hub_tray()->void:
	if get_tree().current_scene==null:return
	# Experimental and opt-in: do not create anything unless the player
	# enabled it (the hub scene honours the same setting).
	if not preload("res://addons/hub/settings.gd").tray_enabled():return
	var tray:Node=HubWindow.ensure(get_tree())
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
	continue_started_ms=preload("res://addons/world_runtime/loading_timer.gd").unix_milliseconds()
	if not is_instance_valid(cover):
		cover=preload("res://addons/world_runtime/generation_screen.gd").new();add_child(cover)
	cover.panel.reset(continue_started_ms,0)
	cover.panel.show_progress("Loading your world","Finding last played world…",0)
	cover.cancel_button.hide()
func dismiss_continue()->void:
	continue_started_ms=0
	if is_instance_valid(cover):cover.queue_free();cover=null
func set_world_photograph(slot:String,directory:String="user://worlds")->void:
	if is_instance_valid(cover):cover.picture.texture=preload("res://addons/world_runtime/world_presentation.gd").display_texture(slot,directory)
func open_world(command:PackedStringArray,timing:RefCounted=null)->bool:
	if transitioning:return false
	var arguments:=Options.user_arguments(command)
	if arguments.is_empty():last_error="World launch settings are missing";return false
	transitioning=true
	var generation:="--generation-handoff" in arguments
	# Keep preparation inputs alive until the new scene owns its resources.
	var warmed:Array[Resource]=preload("res://addons/world_runtime/generation_mesh_handoff.gd").consume_resources()
	var baseline:=94.0 if generation else 0.0
	var range:=.48 if generation else 8.0
	var started_ms:=continue_started_ms if continue_started_ms>0 else preload("res://addons/world_runtime/loading_timer.gd").unix_milliseconds()
	if timing==null and continue_started_ms>0 and is_instance_valid(cover):timing=cover.panel.timer
	for argument:String in arguments:
		if argument.begins_with("--loading-started-ms="):started_ms=int(argument.trim_prefix("--loading-started-ms="))
	if not is_instance_valid(cover):
		cover=preload("res://addons/world_runtime/generation_screen.gd").new();add_child(cover)
	for argument:String in arguments:
		if argument.begins_with("--world-slot="):set_world_photograph(argument.trim_prefix("--world-slot="));break
	if timing!=null:cover.panel.continue_timing(timing,baseline)
	else:cover.panel.reset(started_ms,baseline)
	cover.panel.show_progress("Loading your world","Loading game resources…",baseline)
	await get_tree().process_frame
	var path:="res://demo/world.tscn"
	var started:=Time.get_ticks_usec()
	var resources:=preload("res://addons/world_runtime/startup_resources.gd").new()
	resources.parallel_decode=resources.parallel_decode or "--parallel-world-startup" in arguments
	if not await resources.prepare(self,"res://demo/world.gd",func(done:int,total:int):cover.panel.show_progress("Loading your world","Loading game resources · %d / %d"%[done,total],baseline+float(done)/maxi(1,total)*range)):
		await _failed("Game resources could not be loaded");return false
	var scene:=load(path) as PackedScene
	stage_timings={"resources_ms":(Time.get_ticks_usec()-started)/1000.0}
	stage_timings["generation_retained_resources"]=warmed.size()
	stage_timings["parallel_decode"]=resources.parallel_decode
	stage_timings["resource_peak_pending"]=resources.peak_pending
	stage_timings["slowest_resource"]=resources.slowest
	if scene==null:await _failed("Game resources could not be loaded");return false
	Options.set_arguments(arguments)
	cancel_startup_preparation()
	if resources.parallel_decode:
		startup_forest_preparation=preload("res://addons/vegetation/startup_preparation.gd").new()
		add_child(startup_forest_preparation)
		if not startup_forest_preparation.begin(true):
			await _failed("Forest preparation could not be started");return false
	started=Time.get_ticks_usec()
	if get_tree().change_scene_to_packed(scene)!=OK:await _failed("World scene could not be opened");return false
	stage_timings["instantiate_ms"]=(Time.get_ticks_usec()-started)/1000.0;started=Time.get_ticks_usec()
	await get_tree().scene_changed
	var game:=get_tree().current_scene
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
func reject_world(game:Node,code:int)->void:
	cancel_startup_preparation()
	last_error="World initialization failed (%d). Previous saved data is protected."%code
	if is_instance_valid(game):game.shutdown_requested=true
	await get_tree().process_frame
	if is_instance_valid(game):game.terrain.shutdown()
	transitioning=false
	dismiss_continue()
	get_tree().change_scene_to_file("res://demo/worlds.tscn")
