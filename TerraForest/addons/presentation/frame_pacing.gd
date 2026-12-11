# SPDX-License-Identifier: 0BSD
extends Node
## Keep a live simulation/loading cadence independent of background redraws.
## The foreground/offline path has no process callback. No gameplay state here.
const Presentation=preload("fullscreen_policy.gd")
const BACKGROUND_FPS:=15
var limit_background:=false
var _manual:=false
var _period_us:=0
var _next_us:=0
var _last_us:=0
var _window:=-1
var _vsync:=DisplayServer.VSYNC_ENABLED
var _original_cap:=-1

func _init()->void:
	var settings:=ConfigFile.new()
	var path:=Presentation.settings_path()
	if not path.is_empty() and settings.load(path)==OK:
		limit_background=settings.get_value("graphics","limit_background_fps",false)==true
	process_mode=Node.PROCESS_MODE_ALWAYS
	process_priority=1000000
	set_process(false)

func set_background_limit(enabled:bool)->Error:
	var path:=Presentation.settings_path()
	if not path.is_empty():
		var settings:=ConfigFile.new()
		var status:=settings.load(path)
		if status!=OK and status!=ERR_FILE_NOT_FOUND:return status
		settings.set_value("graphics","limit_background_fps",enabled)
		status=settings.save(path)
		if status!=OK:return status
	limit_background=enabled
	return OK

func configure(active_cap:int,background_cap:int,minimum_update_hz:int=0)->void:
	apply(active_cap,background_cap,minimum_update_hz,Presentation.application_focused())

func apply(active_cap:int,background_cap:int,minimum_update_hz:int,focused:bool)->void:
	if _original_cap<0:_original_cap=Engine.max_fps
	# Explicit capture and benchmark caps take precedence over user preferences.
	if background_cap<0:
		background_cap=active_cap
		if limit_background and (active_cap==0 or active_cap>BACKGROUND_FPS):background_cap=BACKGROUND_FPS
	var desired:=active_cap if focused else background_cap
	var separate:=desired>0 and minimum_update_hz>desired
	Engine.max_fps=maxi(desired,minimum_update_hz) if desired>0 else 0
	if not separate or DisplayServer.get_name()=="headless":
		_release_rendering();return
	# Respect tools which already own disabled rendering; never draw on their behalf.
	if not _manual:
		if not RenderingServer.is_render_loop_enabled():return
		_window=get_window().get_window_id();_vsync=DisplayServer.window_get_vsync_mode(_window)
		RenderingServer.set_render_loop_enabled(false)
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED,_window)
		_manual=true;_last_us=Time.get_ticks_usec();_next_us=_last_us
	_period_us=maxi(1,int(1000000.0/desired))
	set_process(true)

func _process(_delta:float)->void:
	var now:=Time.get_ticks_usec()
	if now<_next_us:return
	var elapsed:=float(now-_last_us)/1000000.0
	_last_us=now
	# Skip missed redraws instead of queuing catch-up GPU work.
	_next_us=now+_period_us
	if DisplayServer.window_get_mode(_window)!=DisplayServer.WINDOW_MODE_MINIMIZED:
		RenderingServer.force_draw(true,elapsed)

func _release_rendering()->void:
	set_process(false)
	if not _manual:return
	_manual=false
	RenderingServer.set_render_loop_enabled(true)
	if _window in DisplayServer.get_window_list():DisplayServer.window_set_vsync_mode(_vsync,_window)
	_window=-1

func _exit_tree()->void:
	_release_rendering()
	if _original_cap>=0:Engine.max_fps=_original_cap
