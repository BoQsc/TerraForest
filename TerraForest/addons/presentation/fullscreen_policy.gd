extends RefCounted
## Startup/UI policy only. No simulation work or per-frame loop.
const RESOLUTION := Vector2i(1920, 1080)
const ASPECT := Vector2i(16, 9)
const LAST_RECT := &"_terraforest_windowed_rect"
const SIZING_DRIVER := &"_terraforest_sizing_driver"
static var _drawing_resize := false
const SESSION_PREFERENCE := "terraforest/window_mode_preference"
static func settings_path()->String:return ProjectSettings.get_setting("terraforest/graphics_settings_path","user://graphics.cfg")

static func fullscreen_enabled()->bool:
	var preference:Dictionary=ProjectSettings.get_setting(SESSION_PREFERENCE,{})
	if preference.get("path") == settings_path():return bool(preference.fullscreen)
	var settings:=ConfigFile.new()
	if not settings_path().is_empty() and settings.load(settings_path())==OK:
		return bool(settings.get_value("graphics","fullscreen",true))
	return true

static func launch_arguments()->PackedStringArray:
	return PackedStringArray(["--fullscreen" if fullscreen_enabled() else "--windowed","--resolution","1920x1080" if fullscreen_enabled() else "1280x720"])

static func toggle(window:Window)->void:
	set_fullscreen(window,not fullscreen_enabled())

static func _boot_values(enabled:bool)->Dictionary:
	return {"window/size/mode":Window.MODE_FULLSCREEN if enabled else Window.MODE_WINDOWED,
		"window/size/window_width_override":1920 if enabled else 1280,
		"window/size/window_height_override":1080 if enabled else 720}

static func save_fullscreen_preference(enabled:bool)->Error:
	if settings_path().is_empty():return OK
	var settings:=ConfigFile.new();settings.load(settings_path())
	settings.set_value("graphics","fullscreen",enabled)
	var values:=_boot_values(enabled)
	for key:String in values:settings.set_value("display",key,values[key])
	# Godot reads these display keys before creating the native window/splash.
	# Keep them in the same file/write as the runtime preference.
	return settings.save(settings_path())

static func migrate_boot_settings()->Error:
	if settings_path().is_empty():return OK
	var settings:=ConfigFile.new()
	if settings.load(settings_path())!=OK:return OK
	var enabled:=bool(settings.get_value("graphics","fullscreen",true))
	var values:=_boot_values(enabled)
	for key:String in values:
		if settings.get_value("display",key,-1)!=values[key]:return save_fullscreen_preference(enabled)
	return OK

static func _attach_sizing_driver(window: Window) -> void:
	if window.has_meta(SIZING_DRIVER) or Engine.is_embedded_in_editor():
		return
	if DisplayServer.get_name() == "Windows" and ClassDB.class_exists("NativeWindowSizing"):
		var driver: RefCounted = ClassDB.instantiate("NativeWindowSizing")
		if driver.attach():
			window.set_meta(SIZING_DRIVER, driver)
			window.size_changed.connect(_draw_window_growth.bind(window))

static func _proportional(size: Vector2i) -> bool:
	return absi(size.x * ASPECT.y - size.y * ASPECT.x) <= ASPECT.x / 2

static func _draw_window_growth(window: Window) -> void:
	# Windows can expose the wider client before the next game frame. Only
	# draw when a locked, already visible window actually gained pixels.
	if _drawing_resize or window.mode != Window.MODE_WINDOWED or not window.visible:
		return
	if window.content_scale_aspect != Window.CONTENT_SCALE_ASPECT_IGNORE or not RenderingServer.is_render_loop_enabled():
		return
	var previous: Rect2i = window.get_meta(LAST_RECT, Rect2i())
	var size := window.size
	if not previous.has_area() or size.x <= previous.size.x or not _proportional(size):
		return
	# Godot 4.7 emits size_changed after sizing the viewport but before
	# attaching the new screen rectangle. Use that same rect for this draw.
	_drawing_resize = true
	RenderingServer.viewport_attach_to_screen(window.get_viewport_rid(), Rect2(Vector2.ZERO, Vector2(size)), window.get_window_id())
	RenderingServer.force_draw()
	_drawing_resize = false

static func _locked_size(requested: Vector2i, previous: Vector2i, limit: Vector2i) -> Vector2i:
	# Windows already constrained the proposed rectangle. Accept half a pixel
	# of height rounding so a native drag never triggers a second resize.
	if _proportional(requested) and requested.x <= limit.x and requested.y <= limit.y:
		return requested
	# Fallback for programmatic changes and platforms without native sizing.
	var ratio := Vector2(ASPECT)
	var units := Vector2(requested).dot(ratio) / ratio.length_squared()
	if requested.x == previous.x and requested.y != previous.y:
		units = requested.y / ratio.y
	elif requested.y == previous.y and requested.x != previous.x:
		units = requested.x / ratio.x
	var maximum := mini(limit.x / ASPECT.x, limit.y / ASPECT.y)
	return ASPECT * clampi(roundi(units), 1, maxi(maximum, 1))

static func _fit_window(window: Window) -> void:
	var current := Rect2i(window.position, window.size)
	var previous: Rect2i = window.get_meta(LAST_RECT, Rect2i())
	if not current.has_area():
		return
	if current.size == previous.size:
		if current.position != previous.position:
			window.set_meta(LAST_RECT, current)
		return
	var usable := DisplayServer.screen_get_usable_rect(window.current_screen)
	var frame := window.get_size_with_decorations() - current.size
	var inset := current.position - window.get_position_with_decorations()
	var target := _locked_size(current.size, previous.size, usable.size - frame)
	var origin := current.position
	# A left or top drag should leave the opposite edge in place.
	if previous.position.x != origin.x and previous.end.x == current.end.x:
		origin.x = current.end.x - target.x
	if previous.position.y != origin.y and previous.end.y == current.end.y:
		origin.y = current.end.y - target.y
	origin = origin.clamp(usable.position + inset, usable.end + inset - frame - target)
	window.set_meta(LAST_RECT, Rect2i(origin, target))
	if current.size != target:
		window.size = target
	if current.position != origin:
		window.position = origin

static func _resize_window(window: Window) -> void:
	if window.mode == Window.MODE_WINDOWED and not Engine.is_embedded_in_editor() and DisplayServer.get_name() != "headless":
		_fit_window(window)
		# The client already follows 16:9. Absorb the fractional last pixel
		# without alternating the logical canvas between 1920 and 1921.
		if window.has_meta(SIZING_DRIVER):
			window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE
	elif window.mode == Window.MODE_MAXIMIZED:
		window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	_snap_scaled_ui(window)

static func _snap_scaled_ui(window: Window) -> void:
	# Fractional glyph edges blur small text. Preserve subpixel motion at 1:1.
	var scale := window.get_final_transform().get_scale()
	window.snap_2d_vertices_to_pixel = not scale.is_equal_approx(scale.round())

static func apply(window: Window) -> void:
	# Lay out in 1080p coordinates and rasterize at the actual display size.
	window.content_scale_size = RESOLUTION
	window.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	_attach_sizing_driver(window)
	# Defer the fallback until the OS has updated both size and position.
	var resize := _resize_window.bind(window)
	if not window.size_changed.is_connected(resize):
		window.size_changed.connect(resize, Object.CONNECT_DEFERRED)
	_snap_scaled_ui(window)
	window.scaling_3d_scale = 1.0
	if DisplayServer.get_name() != "headless":
		# Use Windows' composed fullscreen path, including on hybrid-GPU laptops.
		# Apply synchronization AFTER the window transition recreates presentation.
		# A stage/focus change must not restore a minimized application.
		if window.mode != Window.MODE_MINIMIZED:
			set_fullscreen(window,fullscreen_enabled(),false)
		restore_vsync()

static func set_fullscreen(window:Window,enabled:bool,persist:bool=true)->void:
	if DisplayServer.get_name()=="headless":return
	# Keep even non-persisted choices for the lifetime of this process. Reapplying
	# presentation during a scene change must not read an older disk preference.
	ProjectSettings.set_setting(SESSION_PREFERENCE,{"path":settings_path(),"fullscreen":enabled})
	var id:=window.get_window_id()
	var mode:=DisplayServer.WINDOW_MODE_FULLSCREEN if enabled else DisplayServer.WINDOW_MODE_WINDOWED
	# KEEP can miss changes confined to a letterbox margin. Use EXPAND for
	# unconstrained windows, including maximize and the portable fallback.
	if enabled:
		window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	elif not window.has_meta(SIZING_DRIVER):
		window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	if not enabled:window.borderless=false
	if DisplayServer.window_get_mode(id)!=mode and (enabled or DisplayServer.window_get_mode(id)!=DisplayServer.WINDOW_MODE_MAXIMIZED):
		window.mode=Window.MODE_FULLSCREEN if enabled else Window.MODE_WINDOWED
		if not enabled:
			window.borderless=false
			if DisplayServer.window_get_mode(id) in [DisplayServer.WINDOW_MODE_FULLSCREEN,DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]:
				window.mode=Window.MODE_MAXIMIZED
			var usable:=DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen(id))
			if DisplayServer.window_get_mode(id)==DisplayServer.WINDOW_MODE_WINDOWED:
				window.size=_locked_size(Vector2i(1280,720),Vector2i.ZERO,usable.size-Vector2i(80,80))
				window.position=usable.position+(usable.size-window.size)/2
	_resize_window(window)
	restore_vsync()
	if persist and not settings_path().is_empty():
		save_fullscreen_preference(enabled)

static func restore_vsync() -> void:
	# Focus returns from embedded dialogs too. Reapplying an unchanged mode can
	# stall presentation; only request a mode change when synchronization is off.
	if DisplayServer.get_name() != "headless" and DisplayServer.window_get_vsync_mode() != DisplayServer.VSYNC_ENABLED:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED)

static func measurement(window: Window) -> Dictionary:
	# Exclude the letterbox offset and keep the physical render size for benchmarks.
	var viewport := Vector2i(window.get_final_transform().basis_xform(window.get_visible_rect().size).round())
	var mode: int = DisplayServer.window_get_mode()
	var fullscreen: bool = mode in [DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]
	return {"viewport": [viewport.x, viewport.y], "window_size": [DisplayServer.window_get_size().x, DisplayServer.window_get_size().y], "fullscreen": fullscreen, "window_mode": mode, "render_scale": window.scaling_3d_scale, "headless": DisplayServer.get_name() == "headless", "fair_graphical_sample": viewport == RESOLUTION and fullscreen and is_equal_approx(window.scaling_3d_scale, 1.0)}

static func application_focused()->bool:
	# Embedded GUI focus is not OS application focus. A focused native dialog
	# also belongs to the application. Call after focus signals have settled.
	var focused:=DisplayServer.get_name()=="headless"
	if not focused:
		for id: int in DisplayServer.get_window_list():
			if DisplayServer.window_get_mode(id)!=DisplayServer.WINDOW_MODE_MINIMIZED and DisplayServer.window_is_focused(id):
				focused=true;break
	return focused

static func refresh_frame_cap(active_cap: int,background_cap: int) -> void:
	Engine.max_fps=active_cap if application_focused() else background_cap
