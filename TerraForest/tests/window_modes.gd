extends SceneTree
const Policy=preload("res://addons/presentation/fullscreen_policy.gd")
func _initialize()->void:run.call_deferred()
func check_resizing()->int:
	var failures:=0
	var sizes:=[Vector2i(1280,720),Vector2i(1024,768),Vector2i(1573,901),Vector2i(1600,900)]
	for size:Vector2i in sizes:
		root.size=size
		for frame in 3:await process_frame
		await RenderingServer.frame_post_draw
		var pixels:=root.get_texture().get_image().get_size()
		var scale:=minf(float(root.size.x)/Policy.RESOLUTION.x,float(root.size.y)/Policy.RESOLUTION.y)
		var target:=Vector2i(Vector2(Policy.RESOLUTION)*scale)
		var ok:=root.content_scale_mode==Window.CONTENT_SCALE_MODE_CANVAS_ITEMS and root.snap_2d_vertices_to_pixel
		ok=ok and Vector2i(root.get_visible_rect().size)==Policy.RESOLUTION and pixels==target
		ok=ok and Policy.measurement(root).viewport==[pixels.x,pixels.y] and is_equal_approx(root.scaling_3d_scale,1.0)
		print("PASS " if ok else "FAIL ","native pixels inside the 16:9 layout window=",root.size," captured=",pixels," expected=",target)
		if not ok:failures+=1
	return failures

func run()->void:
	var failures:=0
	var original_id:=root.get_window_id()
	var original_handle:=DisplayServer.window_get_native_handle(DisplayServer.WINDOW_HANDLE,original_id)
	var path:="user://test_graphics_"+str(Time.get_ticks_usec())+".cfg"
	ProjectSettings.set_setting("terraforest/graphics_settings_path",path)
	Policy.apply(root)
	for cycle in 3:
		Policy.set_fullscreen(root,false,false)
		for frame in 5:await process_frame
		var mode:=DisplayServer.window_get_mode()
		var ok:=mode in [DisplayServer.WINDOW_MODE_WINDOWED,DisplayServer.WINDOW_MODE_MAXIMIZED] and not root.borderless
		print("PASS " if ok else "FAIL ","decorated windowed transition ",cycle," mode=",mode)
		if not ok:failures+=1
		Policy.set_fullscreen(root,true,false)
		for frame in 5:await process_frame
		ok=DisplayServer.window_get_mode()==DisplayServer.WINDOW_MODE_FULLSCREEN and root.get_window_id()==original_id and DisplayServer.window_get_native_handle(DisplayServer.WINDOW_HANDLE,original_id)==original_handle and DisplayServer.get_window_list().size()==1
		print("PASS " if ok else "FAIL ","fullscreen returns on the same native window ",cycle)
		if not ok:failures+=1
	Policy.set_fullscreen(root,false,true)
	Policy.set_fullscreen(root,true,false);Policy.apply(root)
	if not Policy.fullscreen_enabled() or DisplayServer.window_get_mode()!=DisplayServer.WINDOW_MODE_FULLSCREEN:failures+=1
	print("PASS " if Policy.fullscreen_enabled() else "FAIL ","non-persisted toggle survives stage policy without rereading older saved choice")
	Policy.set_fullscreen(root,false,true)
	var resized:=[0];var listener:=func():resized[0]+=1
	root.size_changed.connect(listener);Policy.apply(root)
	for frame in 3:await process_frame
	root.size_changed.disconnect(listener)
	print("PASS " if resized[0]==0 else "FAIL ","startup reapplies saved windowed preference without another resize or fullscreen roundtrip")
	if resized[0]!=0:failures+=1
	failures+=await check_resizing()
	var settings:=ConfigFile.new()
	var persisted:=settings.load(path)==OK and not bool(settings.get_value("graphics","fullscreen",true)) and DisplayServer.window_get_mode() in [DisplayServer.WINDOW_MODE_WINDOWED,DisplayServer.WINDOW_MODE_MAXIMIZED]
	print("PASS " if persisted else "FAIL ","windowed preference survives startup policy without touching player settings")
	if not persisted:failures+=1
	var boot_ok:bool=settings.get_value("display","window/size/mode",-1)==Window.MODE_WINDOWED and settings.get_value("display","window/size/window_width_override",0)==1280 and settings.get_value("display","window/size/window_height_override",0)==720
	print("PASS " if boot_ok else "FAIL ","windowed preference saves native boot mode and dimensions together")
	if not boot_ok:failures+=1
	Policy.set_fullscreen(root,true,true);Policy.apply(root)
	if DisplayServer.window_get_mode()!=DisplayServer.WINDOW_MODE_FULLSCREEN:failures+=1
	settings.load(path)
	boot_ok=settings.get_value("display","window/size/mode",-1)==Window.MODE_FULLSCREEN and settings.get_value("display","window/size/window_width_override",0)==1920 and settings.get_value("display","window/size/window_height_override",0)==1080
	print("PASS " if boot_ok else "FAIL ","fullscreen preference saves native boot mode and dimensions together")
	if not boot_ok:failures+=1
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("WINDOW_MODES failures=",failures);quit(1 if failures else 0)
