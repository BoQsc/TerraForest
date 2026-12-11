# SPDX-License-Identifier: 0BSD
extends SceneTree
class Pump extends Node:
	var context:RefCounted
	func _physics_process(delta:float)->void:context.advance_simulation(delta)
var failures:=0
var times:Array[int]=[]
var draws:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,label:String)->void:
	print("PASS " if ok else "FAIL ",label)
	if not ok:failures+=1
func tick(_frame:int,_delta:float)->void:times.append(Time.get_ticks_usec())
func drawn()->void:draws+=1
func measure()->Dictionary:
	await create_timer(.2).timeout
	times.clear();draws=0
	var began:=Time.get_ticks_usec()
	while Time.get_ticks_usec()-began<1500000:await process_frame
	var gaps:Array[float]=[]
	for i in range(1,times.size()):gaps.append(float(times[i]-times[i-1])/1000.0)
	gaps.sort()
	return {"ticks":times.size(),"draws":draws,"p95_gap_ms":gaps[int(gaps.size()*.95)],"max_gap_ms":gaps.back()}
func run()->void:
	var preference:="user://pacing_"+str(Time.get_ticks_usec())+".cfg"
	var key:="terraforest/graphics_settings_path"
	var previous:Variant=ProjectSettings.get_setting(key,null)
	ProjectSettings.set_setting(key,preference)
	var options:=ConfigFile.new()
	options.set_value("graphics","fullscreen",false)
	options.set_value("other","keep",37)
	options.save(preference)
	var context=load("res://addons/tf_runtime/engine/world_context.gd").new("server")
	check(context.start_simulation(60,30),"ordinary shared physical clock acquired")
	context.physics_tick.connect(tick)
	var pump:=Pump.new();pump.context=context;root.add_child(pump)
	var pacer=load("res://addons/presentation/frame_pacing.gd").new();root.add_child(pacer)
	var canvas:=ColorRect.new();canvas.color=Color("23524b");canvas.size=Vector2(640,360);root.add_child(canvas)
	RenderingServer.frame_post_draw.connect(drawn)
	var original_cap:=Engine.max_fps
	pacer.apply(60,-1,60,false)
	check(Engine.max_fps==60 and RenderingServer.is_render_loop_enabled() and not pacer.is_processing(),"unfocused play defaults to the foreground cap without a redraw callback")
	pacer.apply(0,-1,0,false)
	check(Engine.max_fps==0 and not pacer.is_processing(),"turning off the background limit preserves an uncapped setting")
	check(pacer.has_method("set_background_limit"),"Graphics can opt into a persistent background frame limit")
	if pacer.has_method("set_background_limit"):
		check(pacer.set_background_limit(true)==OK,"opt in to background rendering at 15 FPS")
		var reopened=load("res://addons/presentation/frame_pacing.gd").new();root.add_child(reopened)
		reopened.apply(60,-1,0,false)
		check(reopened.limit_background and Engine.max_fps==15,"background limit survives reopening the game")
		reopened.apply(60,-1,0,true)
		check(Engine.max_fps==60,"opt-in never caps the focused game at 15 FPS")
		check(reopened.set_background_limit(false)==OK,"background limit can be turned off")
		reopened.apply(60,-1,60,false)
		check(Engine.max_fps==60 and not reopened.is_processing(),"disabling the limit restores ordinary rendering")
		reopened.free()
		options.load(preference)
		check(not options.get_value("graphics","fullscreen",true) and options.get_value("other","keep")==37 and not options.get_value("graphics","limit_background_fps",true),"frame preference preserves existing display and other settings")
	ProjectSettings.set_setting(key,previous)
	DirAccess.remove_absolute(preference)
	Engine.max_fps=original_cap
	pacer.apply(60,15,0,false)
	check(Engine.max_fps==15 and not pacer.is_processing() and RenderingServer.is_render_loop_enabled(),"offline background retains ordinary15FPS and no pacing callback")
	var baseline:Dictionary=await measure()
	pacer.apply(60,15,60,false)
	check(Engine.max_fps==60,"live session/loading keeps physical scheduling at60 while unfocused")
	var candidate:Dictionary=await measure()
	check(candidate.ticks>=80 and candidate.p95_gap_ms<35 and candidate.p95_gap_ms<baseline.p95_gap_ms*.65,"actual shared-clock burst interval is reduced without losing physical steps")
	if DisplayServer.get_name()!="headless":
		check(candidate.draws>=15 and candidate.draws<=27,"background draw count stays bounded near15Hz while simulation runs60Hz")
		check(not RenderingServer.is_render_loop_enabled() and DisplayServer.window_get_vsync_mode()==DisplayServer.VSYNC_DISABLED,"pacer owns manual rendering without presentation wait")
		var pixel:=root.get_texture().get_image().get_pixel(24,24)
		check(pixel.g>.2 and pixel.b>.15,"paced background viewport still renders actual scene content")
		root.mode=Window.MODE_MINIMIZED
		var minimized:Dictionary=await measure()
		check(minimized.ticks>=80 and minimized.p95_gap_ms<35 and minimized.draws==0,"minimized live window keeps simulation cadence without drawing hidden frames")
		root.mode=Window.MODE_WINDOWED
	pacer.apply(60,15,60,true)
	check(Engine.max_fps==60 and RenderingServer.is_render_loop_enabled() and not pacer.is_processing(),"focus return restores automatic rendering and disables helper callback")
	pacer.apply(60,15,0,false)
	check(Engine.max_fps==15 and RenderingServer.is_render_loop_enabled() and not pacer.is_processing(),"session/loading completion restores ordinary background behavior")
	RenderingServer.set_render_loop_enabled(false)
	pacer.apply(60,15,60,false)
	check(not pacer.is_processing() and not RenderingServer.is_render_loop_enabled(),"external disabled-rendering owner is respected")
	RenderingServer.set_render_loop_enabled(true)
	pacer.apply(60,15,60,false);pacer.free()
	check(RenderingServer.is_render_loop_enabled() and Engine.max_fps==original_cap,"world destruction restores rendering and prior process cap")
	print("SESSION_PACING ",JSON.stringify({"baseline":baseline,"candidate":candidate,"rendered":DisplayServer.get_name()!="headless"}))
	RenderingServer.frame_post_draw.disconnect(drawn)
	canvas.free();pump.free();context.physics_tick.disconnect(tick);context.close();context=null
	await process_frame
	quit(1 if failures else 0)
