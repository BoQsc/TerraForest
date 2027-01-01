# SPDX-License-Identifier: 0BSD
extends "res://addons/world_runtime/scene_task.gd"
# Engine-owned coordinator. Generation/persistence work runs in native APIs;
# this script manages isolated stages and user-visible status only.
const Launch=preload("res://demo/world_launch.gd")
var loading_started_ms:=0
var destination:=""
var recovery_mode:=false
var presentation_report:=""
var seed_value:=42
var generator:=19
var settlement_layout:="connected"
var world_options:Dictionary={}
var start_id:=""
var status_path:=""
var cancel_path:=""
var report:=""
var stage:=""
var child:=-1
var local_stage:Node
var external_stages:=false # CLI headless compatibility; never the player flow.
var phase:=""
var deadline:=0
var lease:RefCounted
var lease_owned:=false
var publish_worker:Thread
var metadata:Dictionary={}
var progress_detail:Dictionary={}
var next_progress_poll:=0
var review_generation:=false # Developer qualification only; never the player path.
var civic_review:=false
var capture_generation_ui:=false
func _begin()->void:_initialize() # Pre-cancelled requests still publish terminal status.
func _initialize()->void:
 Engine.max_fps=10 if external_stages else 60
 loading_started_ms=preload("res://addons/world_runtime/loading_timer.gd").requested_start()
 if loading_started_ms==0:loading_started_ms=preload("res://addons/world_runtime/loading_timer.gd").unix_milliseconds()
 for arg:String in PackedStringArray(ProjectSettings.get_setting("terraforest/session_arguments",OS.get_cmdline_user_args())):
  if arg=="--recover-publication":recovery_mode=true
  if arg=="--review-generation":review_generation=true
  if arg=="--capture-generation-ui":capture_generation_ui=true
  if arg=="--civic-review":civic_review=true
  if arg.begins_with("--destination="):destination=arg.trim_prefix("--destination=")
  if arg.begins_with("--seed="):seed_value=int(arg.trim_prefix("--seed="))
  if arg.begins_with("--settlement-layout="):settlement_layout=arg.trim_prefix("--settlement-layout=")
  if arg.begins_with("--generator="):generator=int(arg.trim_prefix("--generator="))
  if arg.begins_with("--status-file="):status_path=arg.trim_prefix("--status-file=")
  if arg.begins_with("--cancel-file="):cancel_path=arg.trim_prefix("--cancel-file=")
 if not Launch.valid_slot(destination) or seed_value<0 or seed_value>2147483647 or generator not in [13,17,19,20,21,22,23,24,25,26,27,28,29,30,31,32,33,34,35,36,37,38] or settlement_layout not in ["connected","road","settlement"]:finish("failed","Invalid generation settings");return
 var recipe:=preload("res://addons/world_runtime/world_recipe.gd").from_arguments(PackedStringArray(ProjectSettings.get_setting("terraforest/session_arguments",OS.get_cmdline_user_args())))
 if not recipe.ok or (not recipe.options.is_empty() and generator==13):finish("failed","Invalid custom world recipe");return
 world_options=recipe.options
 start_id=recipe.start_id
 var worlds:=ProjectSettings.globalize_path("user://worlds")
 DirAccess.make_dir_recursive_absolute(worlds)
 lease=ClassDB.instantiate("NativeWorldArchive")
 if not lease.acquire(worlds.path_join(destination+".prepare")):finish("failed","Another generation owns this destination");return
 lease_owned=true
 var identity:=Crypto.new().generate_random_bytes(16).hex_encode()
 stage="combined_stage_"+identity
 report="user://generation_reports/"+identity
 DirAccess.make_dir_recursive_absolute(report)
 metadata={"version":1,"destination":destination,"stage":stage,"seed":seed_value,"generator":generator,"settlement_layout":settlement_layout,"phases":[]}
 metadata["world_options"]=world_options
 if not start_id.is_empty():metadata["start_id"]=start_id
 if not cancel_path.is_empty() and FileAccess.file_exists(cancel_path):finish("cancelled","Cancelled before generation started");return
 if recovery_mode:
  status("recovering");publish_worker=Thread.new()
  if publish_worker.start(recover_world)!=OK:publish_worker=null;finish("failed","Cannot start recovery worker")
  return
 for suffix in [".trw",".trw.regions",".trw.models",".trw.water",".trw.terrain",".trw.baselines"]:
  if FileAccess.file_exists(worlds.path_join(destination+suffix)) or DirAccess.dir_exists_absolute(worlds.path_join(destination+suffix)):
   finish("failed","Destination already contains world data");return
 start_stage("creating")
func status(state:String,reason:String="")->void:
 if state not in ["creating","verifying"]:progress_detail={}
 phase=state
 if status_path.is_empty():return
 var value:Dictionary={"state":state,"loading_started_ms":loading_started_ms,"slot":destination,"report":ProjectSettings.globalize_path(report),"reason":reason,"progress":progress_detail,"coordinator_pid":OS.get_process_id(),"child_pid":child,"seed":seed_value,"generator":generator,"settlement_layout":settlement_layout,"staging_slot":stage,"status_file":status_path,"worker_active":publish_worker!=null,"validation":metadata.get("validation",{}),"publication":metadata.get("publication",{})}
 var pending:=status_path+".pending"
 var file:=FileAccess.open(pending,FileAccess.WRITE)
 if file!=null:
  file.store_string(JSON.stringify(value));file.close();DirAccess.rename_absolute(pending,status_path)
func start_stage(state:String)->void:
 progress_detail={}
 status(state)
 var folder:=report.path_join(state);DirAccess.make_dir_recursive_absolute(folder)
 var fitted:=generator in [17,19,20,21,22,23,24,25,26,27,28,29,30,31,32,33,34,35,36,37,38]
 var entry:="res://addons/world_runtime/prepare_terrain_world.gd" if review_generation else "res://addons/world_runtime/generate_world.gd"
 var args:=Launch.engine_prefix()+preload("res://addons/presentation/fullscreen_policy.gd").launch_arguments()+PackedStringArray(["--max-fps","60","--log-file",ProjectSettings.globalize_path(folder.path_join("engine.log")),"--script",entry if fitted else "res://addons/world_runtime/prepare_combined_world.gd","--","--world-slot="+stage,"--world-generator="+str(generator),"--world-seed="+str(seed_value),"--progress-file="+ProjectSettings.globalize_path(report.path_join(state+"_progress.json")),"--ground-cover","--actors","--vehicle-fleet","--checkpoint-layout=districts","--checkpoint-report="+ProjectSettings.globalize_path(report.path_join("checkpoint.json")),"--derived-cache=user://derived_046"])
 if fitted:
  if not start_id.is_empty():args.append("--world-start="+start_id)
  if not world_options.is_empty():args.append("--world-recipe="+Marshalls.raw_to_base64(preload("res://addons/world_runtime/world_recipe.gd").encode(world_options)))
  if settlement_layout=="connected":args.append("--central-market")
  if settlement_layout!="settlement":args.append("--regional-connection")
  args.append_array(PackedStringArray(["--preparation-output="+ProjectSettings.globalize_path(report),"--save-terrain-lots" if state=="creating" else "--reopen-terrain-lots"]))
 if state=="verifying":args.append_array(PackedStringArray(["--reopen-checkpoint","--gameplay-construction","--snapshot-readonly"]))
 args.append("--loading-started-ms="+str(loading_started_ms))
 if capture_generation_ui:args.append("--capture-generation-ui")
 if civic_review:args.append("--civic-review")
 if not cancel_path.is_empty():args.append("--cancel-file="+cancel_path)
 if external_stages:
  # Only the external CLI needs the process bridge. Normal play stays in this window.
  var runner=load("res://addons/world_runtime/check_process.gd")
  child=runner.start(args) if runner!=null else -1
  if child<0:finish("failed","Could not start generation stage");return
 else:
  var task_path:String="res://addons/world_runtime/generate_world_task.gd" if fitted else "res://addons/world_runtime/prepare_combined_world_task.gd"
  local_stage=preload("res://addons/world_runtime/scene_job.gd").new();add_child(local_stage)
  local_stage.start_path(task_path,preload("res://addons/world_runtime/session_options.gd").user_arguments(args),true,{"qualification":review_generation} if fitted else {})
  child=OS.get_process_id()
 metadata.phases.append({"stage":state,"pid":child,"mode":"external_cli" if external_stages else "same_window","arguments":args,"started_usec":Time.get_ticks_usec()})
 deadline=Time.get_ticks_msec()+(540000 if state=="creating" else 270000)
 persist_metadata()
func _process(_delta:float)->void:
 if publish_worker!=null:
  if publish_worker.is_alive():
   if Time.get_ticks_msec()>=next_progress_poll:
    next_progress_poll=Time.get_ticks_msec()+500;status(phase)
   return
  var result:Dictionary=publish_worker.wait_to_finish();publish_worker=null
  if phase=="verifying" and not review_generation:
   metadata["validation"]=result
   if not result.get("ok",false):finish("failed",str(result.get("reason","Saved data verification failed")));return
   if not cancel_path.is_empty() and FileAccess.file_exists(cancel_path):finish("cancelled","Generation cancelled before publication");return
   begin_publication();return
  metadata["publication"]=result
  if not result.get("ok",false):finish("failed",str(result.get("reason","Publication failed")));return
  if recovery_mode:
   if not result.get("recovered",false):finish("failed","No completed interrupted publication exists for this world name");return
   var source:String=result.get("source","")
   if Launch.preparation_slot(source):
    presentation_report="user://generation_reports/"+source.trim_prefix("combined_stage_")
    var previous=JSON.parse_string(FileAccess.get_file_as_string(presentation_report.path_join("generation_plan_identity.json"))) if FileAccess.file_exists(presentation_report.path_join("generation_plan_identity.json")) else null
    if previous is Dictionary:seed_value=int(previous.get("seed",seed_value));generator=int(previous.get("generator",generator))
    var prior_run=JSON.parse_string(FileAccess.get_file_as_string(presentation_report.path_join("run.json"))) if FileAccess.file_exists(presentation_report.path_join("run.json")) else null
    if prior_run is Dictionary:settlement_layout=str(prior_run.get("settlement_layout","unknown"));world_options=prior_run.get("world_options",{})
    else:settlement_layout="unknown"
   metadata["seed"]=seed_value;metadata["generator"]=generator;metadata["settlement_layout"]=settlement_layout
   metadata["recovered_source"]=source
  publish_presentation()
  finish("ready");return
 if child<0:return
 if cancelled():
  if external_stages:OS.kill(child);child=-1;finish("cancelled","Unpublished staging retained for diagnosis");return
  local_stage.cancel()
 if Time.get_ticks_msec()>deadline:
  if external_stages:OS.kill(child);child=-1;finish("failed","Generation stage timed out; staging retained");return
  local_stage.cancel()
 if OS.is_process_running(child) if external_stages else not local_stage.done:
  if Time.get_ticks_msec()>=next_progress_poll:
   next_progress_poll=Time.get_ticks_msec()+500
   var observed:=preload("res://addons/world_runtime/generation_progress.gd").read(report.path_join(phase+"_progress.json"))
   if observed!=progress_detail:progress_detail=observed;status(phase)
  return
 var exit_code:int=OS.get_process_exit_code(child) if external_stages else local_stage.code;child=-1
 if not external_stages:local_stage.queue_free();local_stage=null
 if cancelled():finish("cancelled","Unpublished staging retained for diagnosis");return
 var log:=FileAccess.get_file_as_string(report.path_join(phase).path_join("engine.log")) if external_stages else ""
 var token:="TERRAIN_LOT_WORLD_REVIEW failures=0" if phase=="creating" else "TERRAIN_LOT_REOPEN failures=0"
 if generator in [17,19,20,21,22,23,24,25,26,27,28,29,30,31,32,33,34,35,36,37,38] and not review_generation:token="WORLD_GENERATED failures=0"
 if generator==13:token="COMBINED_PREPARATION failures=0"
 metadata.phases[-1]["exit_code"]=exit_code
 metadata.phases[-1]["elapsed_usec"]=Time.get_ticks_usec()-int(metadata.phases[-1].started_usec)
 metadata.phases[-1]["profile"]=preload("res://addons/world_runtime/generation_progress.gd").read(report.path_join(phase+"_progress.json"))
 if exit_code!=0 or (external_stages and (not token in log or "SCRIPT ERROR:" in log or "ERROR:" in log)):
  finish("failed","Generation or restoration check failed; see stage log");return
 if phase=="creating":
  if generator==13 or review_generation:start_stage("verifying");return
  status("verifying");persist_metadata();publish_worker=Thread.new()
  if publish_worker.start(verify_world)!=OK:publish_worker=null;finish("failed","Cannot start saved data verification")
  return
 begin_publication()
 return
func verify_world()->Dictionary:
 return preload("res://addons/world_runtime/verify_generated_world.gd").verify(ProjectSettings.globalize_path("user://worlds/"+stage+".trw"),seed_value,generator,world_options)
func begin_publication()->void:
 status("publishing");persist_metadata();publish_worker=Thread.new()
 if publish_worker.start(publish_world)!=OK:publish_worker=null;finish("failed","Cannot start publication worker")
func persist_metadata()->void:
 if report.is_empty():return
 var file:=FileAccess.open(report.path_join("run.json"),FileAccess.WRITE)
 if file!=null:file.store_string(JSON.stringify(metadata,"  "));file.close()
func recover_world()->Dictionary:
 var archive=ClassDB.instantiate("NativeWorldPublication")
 return archive.recover_world(ProjectSettings.globalize_path("user://worlds"),destination)
func publish_world()->Dictionary:
 var archive=ClassDB.instantiate("NativeWorldPublication")
 var started:=Time.get_ticks_usec()
 var result:Dictionary=archive.clone_world(ProjectSettings.globalize_path("user://worlds"),stage,destination,-1,true)
 result["wall_us"]=Time.get_ticks_usec()-started
 return result
func publish_presentation()->void:
 var cache_source:String=str(metadata.get("recovered_source",stage))
 metadata["terrain_map_cache"]=preload("res://addons/world_runtime/survey_patch_cache.gd").promote(cache_source,destination)
 var source_report:=report if presentation_report.is_empty() else presentation_report
 var prefix:="user://worlds/"+destination
 var count:=0
 DirAccess.make_dir_recursive_absolute(prefix+".preview")
 for name:String in ["north","road","market"]:
  var image:=source_report.path_join("loading_"+name+".png")
  if FileAccess.file_exists(image) and DirAccess.copy_absolute(image,prefix+".preview/"+name+".png")==OK:count+=1
 var file:=FileAccess.open(prefix+".presentation.json",FileAccess.WRITE)
 if file!=null:file.store_string(JSON.stringify({"created":int(Time.get_unix_time_from_system()),"seed":seed_value,"generator":generator,"settlement_layout":settlement_layout,"world_options":world_options,"start_id":start_id,"preview_count":count}));file.close()
 var identity:=source_report.path_join("generation_plan_identity.json")
 if FileAccess.file_exists(identity):DirAccess.copy_absolute(identity,prefix+".generation.json")
func finish(state:String,reason:String="")->void:
 if state!="ready":preload("res://addons/world_runtime/generation_mesh_handoff.gd").publish(null)
 if not report.is_empty():
  var file:=FileAccess.open(report.path_join("run.json"),FileAccess.WRITE)
  if file!=null:file.store_string(JSON.stringify(metadata,"  "));file.close()
 status(state,reason)
 if lease_owned and lease!=null:
  lease.release();lease=null;lease_owned=false
  DirAccess.remove_absolute("user://worlds/"+destination+".prepare.lock")
 print("GENERATION_JOB state=",state," reason=",reason)
 quit(0 if state=="ready" else 2 if state=="cancelled" else 1)
func _finalize()->void:
 if external_stages and child>=0 and OS.is_process_running(child):OS.kill(child)
 if publish_worker!=null:publish_worker.wait_to_finish()
