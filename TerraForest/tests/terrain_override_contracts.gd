# SPDX-License-Identifier: 0BSD
extends SceneTree
var failures:=0
var checks:=0
func check(ok:bool,label:String)->void:
 checks+=1
 if not ok:failures+=1
 print("PASS " if ok else "FAIL ",label)
func _initialize()->void:run.call_deferred()
func run()->void:
 for spec:Array in [["water_player_world","BrushProfileBackend"],["destruction_transaction_feasibility","CohortBackend"],["terrain_queue_progress","HeldBackend"]]:
  var probe:=GDScript.new()
  probe.source_code='extends "res://tests/%s.gd".%s\nfunc _build_regions(_key:Vector3i,_epoch:int,selected:Array,foreground:bool=false,columns:bool=false,startup:bool=false)->Dictionary:\n return {"startup":startup,"foreground":foreground,"columns":columns,"selected":selected}\n' % spec
  var compiled:=probe.reload()==OK
  check(compiled,"compile actual nested override "+spec[0])
  if not compiled:continue
  var backend:RefCounted=probe.new()
  backend.local_terrain=true;backend.region_terrain=false;backend.profile_regions=false
  for startup:bool in [false,true]:
   var result:Dictionary=backend._build(Vector3i(0,0,64),false,1,false,[-32,0],true,startup)
   check(result=={"startup":startup,"foreground":true,"columns":true,"selected":[-32,0]},"actual override forwards native local-column arguments "+spec[0]+" startup="+str(startup))
  var default_result:Dictionary=backend._build(Vector3i(0,0,64),false,1,false,[],true)
  check(default_result.startup==false,"omitted startup remains false "+spec[0])
  backend=null
 print("TERRAIN_OVERRIDE_CONTRACTS checks=",checks," failures=",failures)
 quit(int(failures>0))
