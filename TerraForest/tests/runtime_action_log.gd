# SPDX-License-Identifier: 0BSD
extends SceneTree
const Log=preload("res://addons/world_runtime/action_log.gd")
var failures:=0
var assertions:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,label:String)->void:
	assertions+=1
	if not ok:failures+=1
	print("PASS " if ok else "FAIL ",label)
func run()->void:
	var secret:="a".repeat(64)
	var text:=Log.line("session.join_requested",{"port":29871,"token":secret,"reason":"example "+secret,"nested":{"invitation":secret}})
	check(text.begins_with("PLAYER_ACTION "),"discrete actions have a recognizable log prefix")
	var row:Variant=JSON.parse_string(text.trim_prefix("PLAYER_ACTION "))
	check(row is Dictionary and row.event=="session.join_requested" and row.details.port==29871,"records preserve the action and useful scalar details")
	check(secret not in text and not row.details.has("token") and not row.details.has("nested"),"invitation fields, nested payloads and embedded credentials are excluded")
	check(row.pid==OS.get_process_id() and row.elapsed_ms>=0,"process and elapsed time distinguish host and client actions")
	var instance:=Log.new()
	check(instance is RefCounted and not instance.has_method("_process"),"action logging has no processing node or periodic callback")
	var many:Dictionary={}
	for i:int in range(100):many[str(i)]="x".repeat(4000)
	row=JSON.parse_string(Log.line("bounded",many).trim_prefix("PLAYER_ACTION "))
	check(row.details.size()==8 and str(row.details["0"]).length()==384,"diagnostic records bound field counts and text lengths")
	Log.record("test.action",{"ok":true})
	print("RUNTIME_ACTION_LOG assertions=",assertions," failures=",failures)
	quit(0 if failures==0 else 1)
