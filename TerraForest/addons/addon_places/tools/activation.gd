# SPDX-License-Identifier: 0BSD
extends RefCounted
## A saved editor selection and the baked gameplay data have separate owners.
const LIBRARY = "terraforest.places"
const WORKSHOP = "example.scene_workshop"
var flow:RefCounted
var host:RefCounted
var manager:Node

func change(id:String,on:bool)->bool:
	var pending:Dictionary=manager.enable(id) if on else manager.disable(id)
	if not flow.check(pending.get("ok",false),"addon transaction "+id+" "+str(pending)):return false
	var result:Dictionary=await manager.finished
	return flow.check(result.ok and result.get("active")==on and not result.get("restart_required",true)
		and host.is_active(id)==on,"live activation "+id+" "+str(result))

func verify(on:bool)->bool:
	var libraries:Array=host.entries("editor.library")
	var found:=0
	for library:Dictionary in libraries:
		if library.id!=LIBRARY:continue
		found+=1
		var place:Dictionary=library.value.describe(flow.entry.id)
		if not flow.check(place.get("id","")==flow.entry.id and not library.value.groups().is_empty(),"active authoring entry"):return false
	if not flow.check(found==int(on) and host.is_active(LIBRARY)==on,"active library count"):return false
	# "loaded" always records the initial residency. Record an explicit
	# post-action expectation when the review used a destructive tool.
	var counts:Dictionary=flow.report.get("after_edit",flow.report.loaded)
	for name:String in counts:
		var batch:Node3D=flow.game.structures.model(name)
		if not flow.check(batch!=null and batch.get_ids().size()==counts[name],"activation changed placement "+name):return false
	return flow.check(str(flow.game.generated_region.store.get_place_position(flow.entry.marker))==flow.report.marker
			and flow.game.structures.model_collections().size()==flow.report.models,"world preserved after editor switch")

func run(browser:RefCounted)->void:
	flow=browser
	host=flow.game.package_context.packages
	manager=flow.game.package_context.downloads
	if not flow.check(manager!=null and host.contains(LIBRARY) and host.contains(WORKSHOP),"bundled authoring packages"):return
	var before:bool=host.is_active(LIBRARY)
	flow.report.library_at_start=before
	if flow.request.has("expected_library") and not flow.check(before==flow.request.expected_library,"saved addon selection on Last World"):return
	if not verify(before):return
	if flow.request.mode=="switch":
		if not host.is_active(WORKSHOP) and not await change(WORKSHOP,true):return
		for target:bool in [not before,before,not before]:
			if not await change(LIBRARY,target):return
			await flow.tree.process_frame
			if not verify(target):return
	flow.report.library_at_exit=host.is_active(LIBRARY)
	print("PLACES LIBRARY ",before," -> ",flow.report.library_at_exit)
