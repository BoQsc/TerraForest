extends SceneTree
const Policy=preload("res://addons/presentation/fullscreen_policy.gd")
func _initialize()->void:run.call_deferred()
func check_resizing()->int:
	var failures:=0
	var events:=[0]
	var count:=func():events[0]+=1
	root.size_changed.connect(count)
	# Change only one dimension in each of the first two drags. KEEP used to
	# swallow the second notification entirely when only the black bars moved.
	for pair in [[Vector2i(1280,720),Vector2i(1280,720)],
			[Vector2i(1024,720),Vector2i(1024,576)],
			[Vector2i(1024,768),Vector2i(1360,765)],
			[Vector2i(1573,901),Vector2i(1584,891)],
			[Vector2i(1600,900),Vector2i(1600,900)]]:
		root.size=pair[0]
		for frame in 3:await process_frame
		var settled:int=events[0]
		Policy.apply(root)
		for frame in 2:await process_frame
		await RenderingServer.frame_post_draw
		var pixels:=root.get_texture().get_image().get_size()
		var usable:=DisplayServer.screen_get_usable_rect(root.current_screen)
		var outer:=Rect2i(root.get_position_with_decorations(),root.get_size_with_decorations())
		var ok:=root.content_scale_mode==Window.CONTENT_SCALE_MODE_CANVAS_ITEMS and root.snap_2d_vertices_to_pixel
		ok=ok and Vector2i(root.get_visible_rect().size)==Policy.RESOLUTION and pixels==root.size
		ok=ok and root.get_final_transform().origin==Vector2.ZERO and pixels.x*9==pixels.y*16
		ok=ok and usable.encloses(outer) and events[0]==settled
		var available:=usable.size-(outer.size-root.size)
		if available.x>=1600 and available.y>=900:ok=ok and pixels==pair[1]
		ok=ok and Policy.measurement(root).viewport==[pixels.x,pixels.y] and is_equal_approx(root.scaling_3d_scale,1.0)
		print("PASS " if ok else "FAIL ","locked 16:9 request=",pair[0]," client=",root.size," captured=",pixels," outer=",outer)
		if not ok:failures+=1
	root.size_changed.disconnect(count)
	var corner:=root.position+root.size
	var drag:=Vector2i(89,52)
	root.position+=drag
	root.size-=drag
	for frame in 3:await process_frame
	var anchored:=root.position+root.size==corner and root.size.x*9==root.size.y*16
	print("PASS " if anchored else "FAIL ","top left resize keeps the opposite corner fixed")
	if not anchored:failures+=1
	var off_ratio:=0
	for step in 16:
		root.size=Vector2i(980+step*13,root.size.y)
		await RenderingServer.frame_post_draw
		if root.size.x*9!=root.size.y*16 or root.get_final_transform().origin!=Vector2.ZERO:off_ratio+=1
		await process_frame
	print("PASS " if off_ratio==0 else "FAIL ","continuous resize stays proportional at draw, off ratio=",off_ratio)
	if off_ratio:failures+=1
	if DisplayServer.get_name()=="Windows" and not Engine.is_embedded_in_editor():
		var attached:=root.has_meta(Policy.SIZING_DRIVER)
		print("PASS " if attached else "FAIL ","native sizing attached after mode changes")
		if not attached:failures+=1
		# Replay sizes accepted by Windows, including half-pixel rounding.
		# The fallback must never resize a second time or reflow the canvas.
		events[0]=0
		root.size_changed.connect(count)
		var corrections:=0
		for width in range(1001,1034):
			var expected:=Vector2i(width,roundi(width*9.0/16.0))
			root.size=expected
			await RenderingServer.frame_post_draw
			if root.size!=expected or root.get_final_transform().origin!=Vector2.ZERO or Vector2i(root.get_visible_rect().size)!=Policy.RESOLUTION:
				corrections+=1
			await process_frame
		root.size_changed.disconnect(count)
		var steady:bool=corrections==0 and events[0]==33
		print("PASS " if steady else "FAIL ","one-pixel resize events=",events[0]," size or layout mismatches=",corrections)
		if not steady:failures+=1
		failures+=await check_growth_redraw()
		root.mode=Window.MODE_MAXIMIZED
		for frame in 4:await process_frame
		var expanded:=root.content_scale_aspect==Window.CONTENT_SCALE_ASPECT_EXPAND and root.get_final_transform().origin==Vector2.ZERO
		root.mode=Window.MODE_WINDOWED
		for frame in 4:await process_frame
		var restored:=expanded and root.content_scale_aspect==Window.CONTENT_SCALE_ASPECT_IGNORE and Vector2i(root.get_visible_rect().size)==Policy.RESOLUTION
		print("PASS " if restored else "FAIL ","maximize expands and restore resumes the fixed layout")
		if not restored:failures+=1
	# The work area and title bar constrain both axes together.
	if Policy._locked_size(Vector2i(1280,720),Vector2i.ZERO,Vector2i(1200,680))!=Vector2i(1200,675):failures+=1
	return failures

func check_growth_redraw()->int:
	# A solid canvas makes an unpainted right or bottom edge unambiguous.
	var panel:=ColorRect.new()
	panel.color=Color("4b92be")
	root.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await RenderingServer.frame_post_draw
	await process_frame
	var draws:=[0]
	var count:=func():draws[0]+=1
	RenderingServer.frame_post_draw.connect(count)
	root.size=Vector2i(1120,630)
	# A forced draw blocks the resize handler and can slow down the drag.
	var extra_draws:int=draws[0]
	await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	var painted:=image.get_size()==root.size
	var center:=image.get_pixel(image.get_width()/2,image.get_height()/2)
	painted=painted and center.b>0.5 and center==image.get_pixel(image.get_width()-1,image.get_height()-1)
	await process_frame
	draws[0]=0
	root.size=Vector2i(1024,576)
	extra_draws+=draws[0]
	await process_frame
	draws[0]=0
	RenderingServer.set_render_loop_enabled(false)
	root.size=Vector2i(1152,648)
	RenderingServer.set_render_loop_enabled(true)
	extra_draws+=draws[0]
	RenderingServer.frame_post_draw.disconnect(count)
	panel.queue_free()
	await process_frame
	print("PASS " if painted else "FAIL ","growing window fills the last pixel on the next regular frame")
	print("PASS " if extra_draws==0 else "FAIL ","extra draws during growth, shrink or manual rendering=",extra_draws)
	return int(not painted)+int(extra_draws!=0)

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
