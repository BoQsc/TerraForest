# SPDX-License-Identifier: 0BSD
extends "res://tests/shared_building_ensemble.gd"
## Five alternating identical local native workloads. The optional composition
## stays disconnected; process CPU/private counters are bracketed by the launcher.
const Author=preload("res://addons/tf_authoring/authoring_session.gd")
const Scope=preload("res://addons/tf_runtime/api/package_context.gd")
const EDITS:=10000 # Match M04's corpus; resolve the15.625ms process CPU tick.
func edits(document:RefCounted,count:int)->bool:
	for i:int in count:
		if not document.edit(1,Vector3(24,0,24),33 if i%2==0 else 0).ok:return false
	return true
func run()->void:
	role="cost"
	check(setup(),"paired cost fixture owns actual packages and the same native definitions")
	if service==null:finish();return
	# Complete-authoring phases are heavier than the legacy M04 cell control.
	# Prime the same native allocator/work path before either measured mode;
	# retain all earlier cold/ramp measurements without changing the5% gate.
	var warm_scope:=Scope.new(context.packages,"example.cost_warmup",98)
	var warm_document:=Author.new()
	check(warm_document.prepare_detached(warm_scope) and warm_document.open_asset(1,load("res://addons/structures/prefabs/doorway_wall.tres"),{"id":"cost_doorway"}).ok and edits(warm_document,100000),"complete native workload warms before either measured addon mode")
	warm_document.deactivate();warm_scope._revoke();warm_document=null
	var phase:=0
	for pair:int in 5:
		var expected:=PackedByteArray()
		for active:bool in ([false,true] if pair%2==0 else [true,false]):
			service=null
			check(context.packages.disable("example.shared_building").ok,"previous idle composition retires outside measured work")
			if active:check(context.packages.activate("example.shared_building").ok,"candidate activates through the ordinary manifest")
			var scope:=Scope.new(context.packages,"example.cost_control",99)
			var document:=Author.new()
			check(document.prepare_detached(scope) and document.open_asset(1,load("res://addons/structures/prefabs/doorway_wall.tres"),{"id":"cost_doorway"}).ok,"both modes use the identical complete native authoring path")
			if expected.is_empty():expected=document.capture_state()
			check(document.capture_state()==expected and edits(document,64),"equivalent native input and warm-up precede CPU counters")
			var nodes:=root.get_child_count()
			if active:
				for entry:Dictionary in context.packages.entries("editor.session"):
					if entry.id=="example.shared_building":service=entry.value
				check(service!=null and service._adapter()==null and service._replica==null and not service._placement.busy(),"active idle composition owns no socket, pump or recurring placement job")
			phase+=1
			write("phase_ready_"+str(phase),{"pair":pair,"active":active,"phase":phase})
			check(await wait_until(func()->bool:return not read("phase_go_"+str(phase)).is_empty()),"launcher starts exact process CPU phase")
			var started:=Time.get_ticks_usec()
			var valid:=edits(document,EDITS)
			write("phase_done_"+str(phase),{"pair":pair,"active":active,"phase":phase,"wall_usec":Time.get_ticks_usec()-started,"edits":EDITS,"valid":valid,"native_unchanged":document.capture_state()==expected,"idle_nodes_unchanged":root.get_child_count()==nodes})
			check(await wait_until(func()->bool:return not read("phase_next_"+str(phase)).is_empty()),"launcher closes measured CPU/private-memory boundary")
			check(valid and document.capture_state()==expected and root.get_child_count()==nodes,"measured edits preserve exact native data with no extra recurring node")
			document.deactivate();scope._revoke();document=null;await process_frame
	context.close();context=null;service=null;rig.free();rig=null
	await process_frame;finish()
