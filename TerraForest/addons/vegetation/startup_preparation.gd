# SPDX-License-Identifier: 0BSD
extends Node
## Own one private asset build until the scene consumes it or cancels startup.
const Assets=preload("res://addons/vegetation/assets.gd")
var assets:RefCounted
var worker:Thread
var started_us:=0
var needed_us:=0
var cancelled:=false
var cpu_only:=true
var stats:Dictionary={}
var transferring:=false

func transfer_to(owner:Node)->bool:
	if cancelled or not is_inside_tree() or not owner.is_inside_tree() or owner.get_tree()!=get_tree():return false
	transferring=true;reparent(owner);transferring=false
	return get_parent()==owner

func _exit_tree()->void:
	if not transferring:cancel()

func _notification(what:int)->void:
	if what==NOTIFICATION_PREDELETE and worker!=null and worker.is_started():worker.wait_to_finish()

func begin(prepare_cpu_only:bool=true)->bool:
	if started_us!=0 or cancelled:return false
	cpu_only=prepare_cpu_only
	assets=Assets.new();worker=Thread.new();started_us=Time.get_ticks_usec()
	if worker.start(_build)!=OK:worker=null;assets=null;return false
	return true

func _build()->Dictionary:
	var ok:bool=assets.prepare_data() if cpu_only else assets.build()
	return {"ok":ok,"finished_us":Time.get_ticks_usec()}

func _publish()->bool:
	return assets.publish_data() if cpu_only else true

func busy()->bool:
	return worker!=null and worker.is_alive()

func request()->void:
	if needed_us==0:needed_us=Time.get_ticks_usec()

func take()->RefCounted:
	if worker==null or cancelled:return null
	request()
	var result:Dictionary=worker.wait_to_finish();worker=null
	var publish_started:=Time.get_ticks_usec()
	var published:bool=result.ok and _publish()
	stats={"ok":result.ok,"build_ms":(result.finished_us-started_us)/1000.0,
		"overlap_ms":maxi(0,mini(needed_us,result.finished_us)-started_us)/1000.0,
		"remaining_ms":maxi(0,result.finished_us-needed_us)/1000.0,
		"ready_before_needed":result.finished_us<=needed_us,"cpu_only":cpu_only,
		"publish_ms":(Time.get_ticks_usec()-publish_started)/1000.0,"published":published}
	var prepared:RefCounted=assets if published else null
	assets=null
	return prepared

func cancel()->void:
	cancelled=true
	if worker!=null and worker.is_started():worker.wait_to_finish()
	worker=null;assets=null
