# SPDX-License-Identifier: 0BSD
extends SceneTree
const Timing=preload("res://addons/world_runtime/loading_timer.gd")
var failures:=0
func check(ok:bool,message:String)->void:
 if not ok:failures+=1;push_error(message)
func _initialize()->void:run.call_deferred()
func run()->void:
 if "--world-handoff" in OS.get_cmdline_user_args():await world_handoff();return
 var timer=Timing.new();timer.reset(0)
 check(timer.snapshot(0).remaining_us==null,"startup has no invented ETA")
 timer.observe(20,2000000);timer.observe(40,4000000)
 var steady:Dictionary=timer.snapshot(4000000)
 check(steady.elapsed_us==4000000 and steady.remaining_us==6000000,"steady measured work predicts remaining duration")
 check(timer.snapshot(6000000).remaining_us==9000000,"a work pause revises the estimate instead of blindly counting down")
 check(timer.snapshot(14000000).estimate_state=="recalculating" and timer.snapshot(14000000).remaining_us==null,"stalled work withdraws stale estimate")
 timer.observe(60,16000000)
 check(timer.snapshot(16000000).estimate_state=="approximate","progress resumes estimation")
 timer.observe(10,17000000)
 check(timer.progress==60,"late observations cannot rewind measured work")
 timer.observe(100,20000000)
 check(timer.snapshot(30000000).elapsed_us==20000000 and timer.snapshot(30000000).remaining_us==0,"completion freezes total and zero remaining")
 timer.reset(0,94,40000000)
 check(timer.snapshot(0).elapsed_us==40000000 and timer.snapshot(0).remaining_us==null,"process handoff carries elapsed but does not treat 94 percent as new local work")
 timer.observe(95,2000000);timer.observe(96,4000000)
 check(timer.snapshot(4000000).elapsed_us==44000000 and timer.snapshot(4000000).remaining_us==8000000,"handoff estimates only newly measured remaining work")
 timer.stop("cancelling",5000000)
 check(timer.snapshot(8000000).elapsed_us==48000000 and timer.snapshot(8000000).remaining_us==null,"cancellation wait keeps elapsed running without ETA")
 timer.stop("cancelled",9000000)
 check(timer.snapshot(12000000).elapsed_us==49000000,"cancelled operation freezes elapsed")
 timer.reset(0);timer.stop("failed",3000000)
 check(timer.snapshot(9000000).remaining_us==null and timer.snapshot(9000000).elapsed_us==3000000,"failure freezes elapsed without claiming completion")
 timer.reset(0)
 for i in 91:timer.observe(i,1000000*i)
 check(timer.samples.size()<=32 and timer.snapshot(90000000).remaining_us==10000000,"rolling sample window stays bounded on a long operation")
 check(Timing.duration(65000000)=="01:05" and Timing.duration(3661000000)=="1:01:01" and Timing.duration(1,true)=="00:01","timer formatting preserves hours and avoids zero remaining before completion")
 check(Timing.carried_elapsed(Timing.unix_milliseconds()+1000)==0,"future handoff timestamp cannot create negative elapsed")
 # Exercise actual panels: generation -> resource cover -> gameplay. Same
 # process ownership transfers must retain the rate history as well as elapsed.
 var panel_script=preload("res://addons/world_runtime/loading_panel.gd")
 var generation=panel_script.new();root.add_child(generation)
 var cover=panel_script.new();root.add_child(cover)
 var gameplay=panel_script.new();root.add_child(gameplay)
 var now:=Time.get_ticks_usec()
 generation.timer.reset(now-4000000)
 generation.timer.observe(20,now-2000000);generation.timer.observe(40,now)
 var operation:RefCounted=generation.timer
 cover.continue_timing(operation,40)
 var transferred:Dictionary=cover.timing_snapshot()
 check(cover.timer==operation and transferred.elapsed_us>=4000000 and transferred.estimate_state=="approximate","cover carries the same elapsed origin and ETA history")
 gameplay.continue_timing(cover.timer,40)
 generation.free();cover.free()
 check(gameplay.timer==operation and gameplay.timing_snapshot().estimate_state=="approximate","destroying earlier panels preserves the operation and its estimate")
 gameplay.show_progress("Loading","A new stage",60)
 check(operation.progress==60 and gameplay.timing_snapshot().elapsed_us>=transferred.elapsed_us,"stage progress updates the existing operation clock")
 gameplay.reset()
 check(gameplay.timer!=operation and gameplay.timing_snapshot().elapsed_us<1000000 and operation.progress==60,"a later reload starts a fresh clock without mutating the completed handoff owner")
 gameplay.free()
 var registry=preload("res://addons/ui_sets/registry.gd")
 var catalog:Dictionary=registry.discover(["res://addons/ui_sets/sets"])
 check(catalog.size()==5,"all bundled loading adapters participate in the handoff contract")
 for id:String in catalog:
  check(registry.validate(catalog[id],true).is_empty(),"bundled loading adapter preserves timer handoffs: "+id)
 FileAccess.open("res://reports/loading_timer.json",FileAccess.WRITE).store_string(JSON.stringify({"failures":failures,"steady":steady,"scope":"Deterministic injected monotonic times: changing throughput, stalls, handoff, completion, failure/cancellation and bounded window. Rendered actual-world UI checked separately."},"  "))
 print("LOADING_TIMER failures=",failures);quit(1 if failures else 0)

func world_handoff()->void:
 # Ordinary persistent host and actual world scene; no saved-world allocation,
 # derived cache, capture or export. This does not benchmark cold generation.
 var session:Node=root.get_node("WorldSession")
 session.begin_continue()
 var operation:RefCounted=session.cover.panel.timer
 var now:=Time.get_ticks_usec()
 operation.reset(now-4000000);operation.observe(2,now-2000000);operation.observe(4,now)
 var opened:bool=await session.open_world(PackedStringArray(["--","--temporary","--no-derived-cache","--no-audio","--world-slot=check_loading_timer_%d"%Time.get_ticks_usec(),"--world-generator=12","--world-seed=1703"]))
 check(opened,"ordinary host opens an in-memory world")
 var game:Node=current_scene
 if opened and is_instance_valid(game):
  check(game.loading_panel.timer==operation and game.loading_panel.timing_snapshot().elapsed_us>=4000000,"Last World cover transfers the original timer through actual scene initialization")
  var prior:int=game.loading_panel.timing_snapshot().elapsed_us
  var deadline:=Time.get_ticks_msec()+60000
  var continuous:=true
  while game.loading_active and Time.get_ticks_msec()<deadline:
   var elapsed:int=game.loading_panel.timing_snapshot().elapsed_us
   continuous=continuous and elapsed>=prior and game.loading_panel.timer==operation
   prior=elapsed
   await process_frame
  check(continuous,"actual loading keeps one monotonic operation")
  check(not game.loading_active,"actual world reaches its unchanged readiness gate")
  if not game.loading_active:
   check(operation.status=="complete" and game.loading_panel.timing_snapshot().elapsed_us>=prior,"completion freezes the full operation total")
   game._begin_loading("New destination")
   var destination:RefCounted=game.loading_panel.timer
   check(destination!=operation,"a later destination is a new operation")
   game._begin_loading("Destination terrain data")
   check(game.loading_panel.timer==destination,"a repeated active initialization cannot restart the destination clock")
  game.shutdown_requested=true;await game.terrain.shutdown_after_edits()
  current_scene=null;game.free()
 preload("res://addons/world_runtime/session_options.gd").reset()
 await process_frame
 print("LOADING_TIMER failures=",failures);quit(1 if failures else 0)
