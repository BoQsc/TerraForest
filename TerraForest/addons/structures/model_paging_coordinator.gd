# SPDX-License-Identifier: 0BSD
extends Node
## Lifecycle glue only. Selection, storage, transfers and spatial indexing are native.
var terrain: Node3D
var structures: Node3D
var history: RefCounted
var focus: Callable
var operation := ""
var waiting_save := false
var last_state: Dictionary = {"active":false}
var save_completions := 0
var successful_saves := 0
var attached := false
const MAX_SNAPSHOT_REQUESTS:=2
var _snapshot_requests:Dictionary={}
var _legacy_snapshot:=false
const DEPARTURE_TICKS:=120
var _departure_ticks:=0

# Give departure collision first access to the eight shared admission slots.
# Keep the ordinary retirement radius, per-asset minimums and navigation
# interests. The independent visual horizon continues across the world.
func _arrival_radius(point:Vector3)->float:
	if _departure_ticks<DEPARTURE_TICKS:
		if not structures.is_collision_region_ready(AABB(point-Vector3(2,2,2),Vector3(4,5,4))):
			_departure_ticks+=1
			return 64.0
		_departure_ticks=DEPARTURE_TICKS
	return 384.0

func attach(world: Node3D, buildings: Node3D, journal: RefCounted, focus_source: Callable) -> bool:
	if attached or world.lifecycle_ready.is_valid() or world.backend.snapshot_ready.is_valid() or world.backend.snapshot_prepare.is_valid() or world.backend.snapshot_release.is_valid() or not focus_source.is_valid():
		return false
	terrain=world;structures=buildings;history=journal;focus=focus_source
	terrain.lifecycle_ready=ready_for
	terrain.backend.snapshot_ready=ready_for
	terrain.backend.snapshot_prepare=prepare_snapshot
	terrain.backend.snapshot_release=release_snapshot
	terrain.backend.snapshot_save_submitted.connect(_save_submitted)
	terrain.save_completed.connect(_save_completed)
	terrain.snapshot_restored.connect(_restored)
	process_priority=-5
	attached=true
	return true

func ready_for(kind: String) -> bool:
	if kind in ["save","checkpoint"]:
		if operation not in ["","save"] or waiting_save:return false
		# A manual save remains independently owned even when a join began
		# preparing first. Scoped checkpoint validation must not claim that save.
		if kind=="save" or _snapshot_requests.is_empty():_legacy_snapshot=true
		operation="save"
	else:
		if operation=="shutdown" and kind!="shutdown":return false
		operation=kind
		if waiting_save:return false
	if not structures.drain_model_paging():return false
	if kind in ["reload","reset","shutdown"]:
		if not structures.finish_model_paging():return false
		structures.stop_model_horizon()
		return true
	return true

func _prune_snapshot_requests()->void:
	for identity:int in _snapshot_requests.keys():
		if _snapshot_requests[identity].get_ref()==null:_snapshot_requests.erase(identity)
	if _snapshot_requests.is_empty() and not _legacy_snapshot and not waiting_save and operation=="save":operation="resume"
func prepare_snapshot(owner:Object)->bool:
	_prune_snapshot_requests()
	if not is_instance_valid(owner) or operation not in ["","save"] or waiting_save:return false
	var identity:=owner.get_instance_id()
	if not _snapshot_requests.has(identity):
		if _snapshot_requests.size()>=MAX_SNAPSHOT_REQUESTS:return false
		_snapshot_requests[identity]=weakref(owner)
	operation="save"
	return structures.drain_model_paging()
func release_snapshot(owner:Object)->bool:
	if not is_instance_valid(owner) or not _snapshot_requests.has(owner.get_instance_id()):return false
	_snapshot_requests.erase(owner.get_instance_id());_prune_snapshot_requests();return true

func _save_submitted() -> void:
	waiting_save=true

func _save_completed(success: bool) -> void:
	waiting_save=false
	_legacy_snapshot=false
	save_completions+=1
	if success:successful_saves+=1
	if operation=="save":operation="resume"

func _restored(_sections: Dictionary, _epoch: int) -> void:
	_departure_ticks=0
	if operation!="shutdown":operation=""

var last_process_us:int=0
func hold_location() -> bool:
	if operation not in ["","location"] or waiting_save:return false
	operation="location"
	return structures.drain_model_paging()

func release_location() -> void:
	if operation=="location":operation="resume"

func _process(_delta: float) -> void:
	var measured_begin:=Time.get_ticks_usec()
	_measured_step(_delta)
	last_process_us=Time.get_ticks_usec()-measured_begin

func _measured_step(_delta:float)->void:
	if not attached or terrain.stopping:return
	if not _snapshot_requests.is_empty():_prune_snapshot_requests()
	var archive: RefCounted=terrain.backend.snapshot_codec
	if terrain.world_ready and not terrain.closing and operation=="" and structures._model_scheduler==null:
		if not archive.region_read_stats().running and not archive.start_region_reads(16,64*1024*1024):return
		if not structures.collision_only and structures._model_horizon==null:
			if not structures.enable_model_horizon(archive):
				terrain.latest_error="Could not initialize whole-world object visuals"
				return
			if terrain.initial_loading:
				structures._model_horizon.prioritize_region(structures.arrival_visual_bounds(focus.call()))
		if not structures.enable_region_paging(archive):return
		if not structures.enable_model_paging(archive,history):return
	if structures._model_scheduler!=null:
		if structures._model_horizon!=null:structures._model_horizon.set_preparing(terrain.initial_loading)
		var point:Vector3=focus.call()
		if terrain.initial_loading and terrain.backend.regional_water and operation=="":
			var radius:=_arrival_radius(point)
			last_state=structures.step_model_paging(point,radius,512.0)
			last_state["arrival_radius"]=radius
		else:
			last_state=structures.step_model_paging(point)
	if operation=="resume":
		if structures._model_scheduler==null or structures.resume_model_paging():operation=""

func _exit_tree() -> void:
	if not attached or not is_instance_valid(terrain):return
	if not terrain.stopping and not ready_for("shutdown"):
		terrain.backend.disable_snapshot_writes("paging coordinator removed before transfers drained")
	if terrain.lifecycle_ready==ready_for:terrain.lifecycle_ready=Callable()
	if terrain.backend.snapshot_ready==ready_for:terrain.backend.snapshot_ready=Callable()
	if terrain.backend.snapshot_prepare==prepare_snapshot:terrain.backend.snapshot_prepare=Callable()
	if terrain.backend.snapshot_release==release_snapshot:terrain.backend.snapshot_release=Callable()
